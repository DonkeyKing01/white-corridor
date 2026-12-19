extends SceneTree
## Two real ENet peers. Suppress exactly one application message *after*
## reliable delivery, leaving all other traffic and heartbeats intact.
## godot --headless --path game --script "$PWD/tools/tests/deploy_sync.gd"
const BLUE=[3,3,3,6,6,6]
const RED=[4,4,4,4,15,15,5]
const LOOPBACK="127.0.0.1"

class Session extends "res://friends.gd":
	var port:=0
	var skip:=""
	var skipped_at:=0
	var loads:=0
	var locked:=false
	var probe:=false
	var probe_received:=false
	var retained_driver:=false
	func _client_port()->int:return port
	func _load():
		loads+=1
		super._load()
	func ignore(tag:String)->bool:
		if tag!=skip or skipped_at!=0:return false
		skipped_at=Time.get_ticks_msec()
		return true
	func _host_packet(id:int,d:Array):
		if ignore(d[0]):return
		if probe and d[0]=="loaded" and state=="battle" and _loaded.has(id):
			# attach() resets the trigger deduplication sequence. A repeated
			# ready acknowledgement must preserve the active driver's state.
			probe_received=true
			var driver=match_room.seats[61]
			driver.tap_seen=41
			super._host_packet(id,d)
			retained_driver=match_room.seats[61]==driver and driver.tap_seen==41
			return
		super._host_packet(id,d)
	func _guest_packet(d:Array):
		if ignore(d[0]):return
		super._guest_packet(d)
		if d[0]=="lock" and d[1]:locked=true

class Game extends "res://main.gd":
	func _init():
		net=Session.new()
		net.prefs="user://sync-%d-%d.cfg"%[OS.get_process_id(),get_instance_id()]
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

var failures:=0

func _initialize():run.call_deferred()

func room(ui:bool):
	var g=Game.new()
	root.add_child(g)
	g.set_process(ui)
	g.set_process_input(false)
	g.deployment(false)
	g.mode="friends"
	g.arena=1
	g.budget=2
	g.time_limit=300
	return g.net

func connect_crew(h,c)->bool:
	# Bind an ephemeral port to isolate this test from regular lobby traffic.
	h.peer=ENetMultiplayerPeer.new()
	h.peer.set_bind_ip(LOOPBACK)
	if h.peer.create_server(0,2)!=OK:return false
	h.peer.peer_connected.connect(h._connected)
	h.peer.peer_disconnected.connect(h._lost)
	h.hosting=true
	h.my_id=1
	h.state="lobby"
	h.arena=1
	h.budget=2
	h.duration=300
	var leader=h._seat(1,"Host",BLUE[0])
	if not h.Draft.recruit(h,leader,0,1,BLUE[0],BLUE):return false
	h.players=[leader]
	c.g.roster_own.assign(RED)
	c.port=h.peer.host.get_local_port()
	c.join_room(LOOPBACK,"Guest")
	return c.state=="connecting"

func scenario(tag:String):
	var ui=tag in ["ui","deploy"]
	var h=room(ui)
	var c=room(ui)
	if tag=="on_field":h.skip=tag
	elif tag=="pick":h.skip="deploy"
	elif tag=="loaded":h.skip=tag
	else:c.skip=tag
	var ok=false
	var deadline=Time.get_ticks_msec()+8000
	var target=Vector3.INF
	var timed_out=tag in ["loading_timeout","deploy_timeout"]
	var connected=connect_crew(h,c)
	while connected and Time.get_ticks_msec()<deadline:
		await process_frame
		if not ui:
			h.poll()
			c.poll()
		if c.state=="idle" or h.state=="idle":
			ok=timed_out and c.state=="idle" and c.status.contains("部署同步超时") and c.g.mode=="friends"
			break
		if c.state=="lobby":
			var me=c.player(c.my_id)
			if me and not me.ready:
				if me.roster!=RED:c.choose_team(2,RED,false)
				elif ui:c.g.choose(c.g.friends_ui.READY)
				else:c.choose_team(2,RED,true)
		if h.can_start():
			if ui:h.g.choose(h.g.friends_ui.READY)
			else:h.launch()
			if tag=="late_load":
				# Move the room deadline past the new driver's arrival.
				h._started-=h.LOAD_WAIT_MS+10
				h.poll()
				if h.state!="deploying" or not h.player(c.my_id).online:break
				h._stage_time-=9000
		if c.state=="loading" and tag=="loading_timeout":
			# Heartbeats stay fresh. Only the phase clock times out.
			c._started-=c.LOAD_WAIT_MS+c.SYNC_GRACE_MS+10
			c._links[1]=Time.get_ticks_msec()
			c.poll()
			continue
		if c.state=="deploying" and not c.spawn_locked:
			if tag=="deploy_timeout":
				c._stage_time-=c.PICK_MS+c.SYNC_GRACE_MS+10
				c._links[1]=Time.get_ticks_msec()
				c.poll()
				continue
			if tag=="late_load" and Time.get_ticks_msec()-c._stage_time<8800:break
			target=c.g.insertion.position
			if ui:c.g.choose(0)
			else:c.confirm_start()
		# Hold the host on the map until the guest has its exact lock back.
		if h.state=="deploying" and not h.spawn_locked and c.locked:
			if ui:h.g.choose(0)
			else:h.confirm_start()
		if h.state=="battle":
			if not ui:h.advance(.016,0.,0.,true,false,false,false)
			if c.state=="battle" and c.match_room.count_in>=3 and h._arrivals.is_empty():
				if not h.probe:
					h.probe=true
					c.send(1,["loaded"])
					continue
				if not h.probe_received:continue
				ok=h.retained_driver and c.loads==1 and h.loads==1 and c.locked and h.starts.size()==2
				ok=ok and h.starts[61].position.is_equal_approx(target) and c.g.insertion.position.is_equal_approx(target)
				ok=ok and c.enhanced.has(1) and h.enhanced.has(c.my_id)
				ok=ok and c.g.units.size()==13 and c.g.arena==1 and c.g.time_limit==300 and c.g.budget==2
				break
		var dropped=maxi(h.skipped_at,c.skipped_at)
		if dropped>0:deadline=dropped+4000
	var skipped=maxi(h.skipped_at,c.skipped_at)
	var elapsed=Time.get_ticks_msec()-skipped if skipped else 0
	ok=ok and (skipped>0 or timed_out or tag in ["ui","baseline","late_load"]) and elapsed<=4000
	if not ok:failures+=1
	print("SYNC ",tag," ","PASS" if ok else "FAIL"," host=",h.state," guest=",c.state," loads=",c.loads," locked=",c.locked," retained=",h.retained_driver," elapsed_ms=",elapsed)
	for n in [c,h]:
		n.close()
		for node in n.g.sound.get_children():
			if node is AudioStreamPlayer:node.stop()
		n.g.queue_free()
	await process_frame

func run():
	seed(2603)
	for tag in ["baseline","ui","load","deploy","loaded","pick","lock","go","link","on_field","late_load","loading_timeout","deploy_timeout"]:
		await scenario(tag)
	var finish=Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<finish:await process_frame
	print("DEPLOY SYNC failures=",failures)
	quit(1 if failures else 0)
