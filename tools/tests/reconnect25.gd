extends SceneTree
## Deterministic host tests. ENet only binds an ephemeral loopback port.
## --headless --path game --script "$PWD/tools/tests/reconnect25.gd"
const TICKET="0123456789abcdef0123456789abcdef"

class Game extends RefCounted:
	var switcher=preload("res://switch_tank.gd").new()
	var mode="play"
	var round_kind=0
	var cursor=1
	var unloaded=false
	func deployment(_story):unloaded=true
	var roster_own=[5]
	var ops={"score":[0,0],"draw":false}
	var final_seen=false
	func message(_text,_seconds=0.):pass
	func simulation(_dt,_gas,_steer,_brake,_trigger,_repair,_save):mode="win"
	func _enter_play():mode="play"
	func finish_battle(win,_reason):mode="win" if win else "loss"

class Match extends "res://friends_match.gd":
	var releases=0
	var attachments=0
	func attach(_player):attachments+=1
	func release(_player):releases+=1
	func after_step(_dt):pass
	func _world()->PackedFloat32Array:
		var a=PackedFloat32Array()
		a.resize(HEADER+2*STRIDE)
		a[1]=1.
		a[4]=750.
		a[5]=450.
		return a
	func receive_world(bytes:PackedByteArray):
		var world=Wire.decode(bytes,2)
		n.g.ops.score=[int(world[4]),int(world[5])]
	func end_stats(d:Array):n.g.final_seen=d.size()==7
	func init_fixture(room):
		n=room
		g=n.g
		op={"respawns":{}}
		var pilot=Driver.new()
		pilot.tank={"code":61,"abandoning":0.,"cooldown":0.,"danger_left":0.,"suppress":0.,"part_hp":[1.,1.,1.,1.]}
		seats[61]=pilot

class Host extends "res://friends.gd":
	var packets=[]
	var drops=[]
	func _drop(id:int):
		drops.append(id)
		_lost(id)
	func packet(id:int,b:PackedByteArray,fast:bool):
		var kind="world" if b[0]==0x57 else JSON.parse_string(b.get_string_from_utf8())[0]
		packets.append([id,kind,fast])
	func hello(id:int,ticket:String):
		_connected(id)
		_receive(id,JSON.stringify(["hello",VERSION,"Guest",ticket,5]).to_utf8_buffer())

class Guest extends "res://friends.gd":
	func connect_to_host(port:int):
		g=Game.new()
		g.mode="friends"
		nick="Guest"
		_ticket=TICKET
		_started=Time.get_ticks_msec()
		state="connecting"
		peer=ENetMultiplayerPeer.new()
		return peer.create_client("127.0.0.1",port)==OK
	func _load():
		# Simulate a slow client that has not sent its loaded acknowledgement.
		state="loading"
		match_room=Match.new()
		match_room.init_fixture(self)

var errors=0
func check(ok:bool,label:String):
	if not ok:
		errors+=1
		print("FAIL ",label)

func fixture(wire=false):
	var n=preload("res://friends.gd").new() if wire else Host.new()
	n.peer=ENetMultiplayerPeer.new()
	n.peer.set_bind_ip("127.0.0.1")
	n.peer.peer_connected.connect(n._connected)
	n.peer.peer_disconnected.connect(n._lost)
	var result=n.peer.create_server(0,4)
	if result!=OK:
		push_error("Could not initialize an ephemeral loopback peer")
		quit(2)
		return
	n.hosting=true
	n.g=Game.new()
	n.state="battle"
	n.players=[n._seat(1,"Host",3),n._seat(2,"Guest",5)]
	n.players[1].code=61
	n.players[1].team=1
	n._keys.guest=TICKET
	n._connected(2)
	n._loaded={1:true,2:true}
	n.match_room=Match.new()
	n.match_room.init_fixture(n)
	return n

func test_replacement():
	var n=fixture()
	n.hello(3,TICKET)
	check(n.player(2)!=null and n.packets==[[3,"bye",false]],"active guest stays in the seat")
	n._links[2]=Time.get_ticks_msec()-2100
	n.packets.clear()
	n.hello(4,TICKET.reverse())
	check(n.player(2)!=null and n.packets==[[4,"bye",false]],"stale connection still requires the original ticket")
	n.packets.clear()
	n.hello(5,TICKET)
	check(n.player(5)!=null and n.player(5).code==61 and n.player(5).team==1,"hard drop can reconnect with its ticket after 2.1s")
	check(n.drops==[2] and not n._links.has(2) and not n._loaded.has(2),"retire stale link before replacing ID")
	check(n.packets==[[5,"room",false],[5,"load",false]],"send original room and load to new ID")
	n._lost(2)
	n._host_packet(5,["loaded"])
	n._host_packet(5,["loaded"])
	check(n.match_room.releases==1 and n.match_room.attachments==1,"late disconnect and duplicate loaded are idempotent")
	n.close()

func test_leave_and_loading():
	var n=fixture()
	n._host_packet(2,["leave"])
	n._drop(2)
	n._lost(2)
	check(n.match_room.releases==1,"leave, kick and ENet disconnect release AI only once")
	n.hello(3,TICKET)
	n._lost(3)
	check(n.match_room.releases==1,"second loss during reloading keeps AI in control")
	n.close()
	n=fixture()
	n.state="loading"
	n._loaded.erase(2)
	n._links[2]=Time.get_ticks_msec()-2100
	n.hello(4,TICKET)
	check(n.player(2)!=null and n.packets==[[4,"bye",false]],"preserve slow map loading")
	n.packets.clear()
	n._lost(2)
	n.hello(3,TICKET)
	check(n.player(3)!=null and n.packets==[[3,"room",false],[3,"load",false]],"offline guest rejoins during initial loading")
	n._host_packet(3,["loaded"])
	n._go()
	check(n.match_room.attachments==1 and n.match_room.releases==0,"no redundant AI takeover during initial loading")
	n.close()

func test_arrivals():
	var n=fixture()
	n._go()
	n.advance(.06,0.,0.,true,false,false,false)
	check(n.state=="battle" and n.g.mode=="play" and n._arrivals.has(2),"hold simulation for first full world")
	n._host_packet(3,["on_field"])
	check(n._arrivals.has(2),"unknown guest cannot release the barrier")
	n._host_packet(2,["on_field"])
	n.advance(.016,0.,0.,true,false,false,false)
	check(n.state=="result","first acknowledged world starts simulation")
	n.close()
	n=fixture()
	n._go()
	n._arrival_deadline=Time.get_ticks_msec()
	n.advance(.016,0.,0.,true,false,false,false)
	check(n.state=="result" and n._arrivals.is_empty(),"arrival timeout releases simulation")
	n.close()
	n=fixture()
	n._go()
	n._lost(2)
	check(n._arrivals.is_empty(),"disconnect releases missing guest")
	n.close()

func test_final(reloading:bool):
	var n=fixture()
	if reloading:
		n._lost(2)
		n.hello(3,TICKET)
	n.packets.clear()
	n.advance(.016,0.,0.,true,false,false,false)
	var id=3 if reloading else 2
	var expected=[[id,"world",false],[id,"final",false]]
	if reloading:expected.push_front([id,"go",false])
	check(n.packets==expected,"reliable end sequence (reloading=%s), got %s"%[reloading,n.packets])
	check(n.awaiting_result() and n._closing.has(id),"await final acknowledgement on current ID")
	n._lost(id)
	check(not n.awaiting_result(),"disconnect clears pending acknowledgement")
	n.close()

func test_wire():
	var h=fixture(true)
	var port=h.peer.host.get_local_port()
	var old=ENetMultiplayerPeer.new()
	check(old.create_client("127.0.0.1",port)==OK,"start first client")
	var deadline=Time.get_ticks_msec()+2000
	while h._links.size()<2 and Time.get_ticks_msec()<deadline:
		old.poll()
		h.poll()
		OS.delay_msec(2)
	var old_id=old.get_unique_id()
	check(h._links.has(old_id),"establish original link")
	h._links.erase(2)
	h._loaded.erase(2)
	h.players[1].id=old_id
	h._loaded[old_id]=true
	# Keep the socket open but emulate two seconds without game traffic.
	h._links[old_id]=Time.get_ticks_msec()-2100
	h.match_room.seats[61].round_kind=1
	var guest=Guest.new()
	check(guest.connect_to_host(port),"start replacement client")
	deadline=Time.get_ticks_msec()+2000
	while Time.get_ticks_msec()<deadline:
		h.poll()
		if h.state=="battle" and h.players[1].id!=old_id:
			h.advance(.016,0.,0.,true,false,false,false)
		guest.poll()
		if guest.state=="result" and h._closing.is_empty():break
		OS.delay_msec(2)
	check(h.match_room.releases==1 and h._closing.is_empty(),"retired connection and final ACK over ENet")
	check(guest.g.round_kind==1,"restore selected HE during late rejoin")
	check(guest.state=="result" and guest.g.final_seen and guest.g.mode=="win" and guest.g.ops.score==[750,450],"receive final score while reloading")
	guest.close()
	old.close()
	guest=Guest.new()
	check(guest.connect_to_host(port),"start post-match client")
	deadline=Time.get_ticks_msec()+2000
	while guest.state!="idle" and Time.get_ticks_msec()<deadline:
		h.poll()
		guest.poll()
		OS.delay_msec(2)
	check(guest.status==h.MATCH_OVER,"late hello receives end notice")
	guest.close()
	h.close()
	guest.state="loading"
	guest._guest_packet(["final",[],[],[],[],0,0])
	check(guest.state=="idle" and guest.status==h.MATCH_OVER and guest.g.unloaded and guest.g.mode=="friends" and guest.g.cursor==0,"room cleanup when match ends during load")
	print("ENet loopback port ",port)

func _initialize():
	test_replacement()
	test_leave_and_loading()
	test_arrivals()
	test_final(false)
	test_final(true)
	test_wire()
	print("RECONNECT25 ", "PASS" if errors==0 else "FAIL", " errors=",errors)
	quit(0 if errors==0 else 1)
