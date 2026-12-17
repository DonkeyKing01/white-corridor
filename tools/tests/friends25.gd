extends SceneTree
## One test process per player. Simulation clocks use real elapsed time.
class NoisySession extends "res://friends.gd":
	var planned={}
	var dropped_packets=0
	func packet(id:int,bytes:PackedByteArray,fast:bool):
		if fast and OS.get_cmdline_user_args().has("loss"):
			planned[id]=planned.get(id,0)+1
			if planned[id]%10==0:
				dropped_packets+=1
				return
		super.packet(id,bytes,fast)

class Fixture extends "res://main.gd":
	func _init():
		var prefix="user://qa-friend-%d-"%OS.get_process_id()
		settings_file=prefix+"field.cfg"
		checkpoint_file=prefix+"checkpoint.cfg"
		net=NoisySession.new()
		net.prefs=prefix+"room.cfg"
	func _notification(_what):pass

var g
var errors=0
var role=0
var total=0
var length=0
var recovered=false
var observed=false
var smoke_seen=false
var moved=false
var start=Vector3.ZERO
var fired_once=false
var pause_ok=false
var took_over=false
var dropped=false
var fresh=0
var respawned=false
var saw_dead=false
var jitter=false
var coop=false
var blackout=0
var hits_seen=false

func _initialize():
	var args=OS.get_cmdline_user_args()
	role=int(args[0])
	total=int(args[1])
	length=int(args[2])
	jitter=args.has("jitter")
	coop=args.has("coop")
	run.call_deferred()

func check(ok,what):
	if not ok:
		errors+=1
		print("FAIL ",role," ",what)

func run():
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	Engine.max_fps=60
	g.deployment(false)
	g.hard=false
	g.arena=0
	g.time_limit=180
	g.points_mode=true
	g.friendly_fire=coop
	g.mode="friends"
	var n=g.net
	var room="127.0.0.1"
	var who="QA_"+str(role)
	check(not n.private_ip("0.0.0.0") and not n.private_ip("8.8.8.8") and n.private_ip("100.64.9.1"),"bind rules")
	check(not n.valid_name("Q Q") and n.valid_name("小队") and not n.valid_name(""),"name")
	if role==0:
		n.host(room,who)
		n.change(0,3,true)
		print("HOST_READY ",n.state," ",n.status)
	else:n.join_room(room,who)
	var deadline=Time.get_ticks_msec()+(length+46)*1000
	var last=Time.get_ticks_msec()
	var prev=""
	var once=false
	var round_start=0
	var ending=0
	var got_goal=false
	while Time.get_ticks_msec()<deadline:
		await process_frame
		var now=Time.get_ticks_msec()
		if jitter and role==2 and g.time>=4. and g.time<4.15 and blackout==0:
			blackout=now+530
		if now<blackout:continue
		var dt=minf(.0667,(now-last)/1000.)
		last=now
		n.poll()
		if n.state!=prev:
			print(role," - ",n.state," ",n.status," ",g.time)
			prev=n.state
		if n.state=="idle":
			if dropped and not recovered:
				if now>fresh:
					n.join_room(room,who)
					recovered=true
				continue
			check(false,"lost room "+n.status)
			break
		if n.state=="lobby" and not recovered:
			if role==0:
				if n.players.size()==total and n.can_start():
					n.launch()
			else:
				var me=n.player(n.my_id)
				if not me:continue
				var team=1 if role%2 and not coop else 0
				var car=[3,5,6,19][role]
				if me.team!=team or me.profile!=car:
					n.change(team,car,false)
					n.change(me.team,me.profile,true)
				elif not me.ready:n.change(team,car,true)
		elif n.state=="battle":
			var m=n.match_room
			if not once:
				once=true
				round_start=now
				g.time_limit=length
				start=g.hero.position
				check(g.units.size()==8 and n.players.size()==total,"roster")
				check(g.hero.profile==[3,5,6,19][role],"profile")
				check(not g.hero.enemy and not g.hero.ally,"perspective")
				if role==0:
					for i in n.players:
						var vehicle=m.units[i.code]
						var rank=int(i.nick.right(1))
						var x=-28.+floori(rank/2.)*15.
						g.redeploy(vehicle,g.field.pos(x,465. if rank%2==0 else 424.),0. if rank%2==0 else PI)
						vehicle.cooldown=.25
					start=g.hero.position
					g.aim_yaw=0.
			if role==0:
				for i in n.players:
					if i.id==1:continue
					if not i.online:
						took_over=not m.units[i.code].remote_control
					elif took_over and m.units[i.code].remote_control and i.nick=="QA_1":recovered=true
				if g.time>5. and not saw_dead:
					for i in n.players:
						if i.nick=="QA_1":
							var u=m.units[i.code]
							if u.alive:g.eliminate(u,g.hero,true,false)
							saw_dead=true
				if g.time>13.5 and saw_dead:
					for i in n.players:
						if i.nick=="QA_1" and m.units[i.code].alive:respawned=true
			if role==1 and g.time>4.5 and g.time<5. and g.hero.alive:g.change_zoom(1)
			if role==1 and not g.hero.alive:
				check(g.hero.model.visible,"wreck after zoom")
				saw_dead=true
				g.ops.choose_spawn(1)
			if role==1 and saw_dead and g.hero.alive:respawned=true
			if role==1 and g.time>14.5 and not dropped:
				dropped=true
				n.close()
				g.deployment(false)
				g.mode="friends"
				fresh=now+1600
				continue
			if g.time>2.2 and not observed and g.hero.alive and not smoke_seen:
				g.smoke()
				smoke_seen=true
			if g.smoke_charges<3:observed=true
			var tgt=null
			for i in n.players:
				if int(i.nick.right(1))==(role^1):tgt=m.units[i.code]
			if tgt and tgt.alive and g.hero.alive:
				var dir=(tgt.position+Vector3.UP*1.4-g.camera_origin()).normalized()
				g.aim_yaw=atan2(-dir.x,-dir.z)
				g.aim_el=asin(dir.y)
			var gas=1. if (g.time>2.5 and g.time<4.8) or (g.time>11. and not moved) else 0.
			if role==0 and not pause_ok and g.time>7.:
				var before=g.time
				g.pause_game()
				g._process(.03)
				check(g.time>before and g.mode=="pause","pause clock")
				g.resume()
				pause_ok=true
			if role==1 and g.time>length-.7 and g.mode=="play":g.pause_game()
			if g.mode=="pause":g._process(dt)
			else:n.advance(dt,gas,0.,gas==0.,g.time>1.25 and g.time<3.,false,true)
			if g.fired>0:fired_once=true
			if g.hits>0:hits_seen=true
			if absf(g.hero.speed)>.5:moved=true
		if n.state=="result":
			if ending==0:
				ending=now+900
				var m=n.match_room
				check(fired_once,"fire")
				check(moved,"movement")
				check(observed,"smoke")
				if role==0:check(took_over and recovered and respawned and pause_ok,"host takeover/respawn/rejoin/pause")
				if role==1:check(recovered and saw_dead and respawned,"guest respawn/rejoin")
				check(g.mode in ["win","loss","draw"],"result while paused")
				check(g.time>=length-.02 and g.ops.remaining<=.01,"final deadline")
				check(g.hits==g.hit_tally.reduce(func(x,y):return x+y,0),"hit report")
				print("RESULT ",JSON.stringify({"role":role,"score":g.ops.score,"hits":g.hits,"fired":g.fired,"kills":g.kills,"mode":g.mode,"deaths":g.ops.deaths,"tx":n.tx,"rx":n.rx,"frames":m.count_in,"gap":m.max_gap,"packet":m.max_packet,"dropped":n.dropped_packets,"errors":errors}))
				got_goal=true
			elif now>ending:
				check(not n.awaiting_result(),"final delivery")
				break
	check(got_goal,"timeout")
	n.close()
	for name in [g.settings_file,g.checkpoint_file,n.prefs]:
		if FileAccess.file_exists(name):DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	g.Unit.contact_cache.clear()
	for sound in g.sound.get_children():
		if sound is AudioStreamPlayer:sound.stop()
	g.queue_free()
	var drain=Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<drain:await process_frame
	quit(1 if errors>0 else 0)
