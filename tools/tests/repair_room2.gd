extends SceneTree
## Two independent battle scenes. Only the lobby is bypassed. Input, reliable
## snapshots, compressed snapshots and combat reports travel over loopback ENet.
## godot --headless --path game --script "$PWD/tools/tests/repair_room2.gd"
const Match=preload("res://friends_match.gd")
# Binary fractions give exact samples immediately before and at 6 s.
const DT=1./16.
const SECOND=16

class Game extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

var host
var guest
var room
var driver
var tank
var checks:=0
var failures:=0
var snapshots:=0

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func arena():
	var game=Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.campaign=false
	game.skirmish=true
	game.large=true
	game.arena=0
	game.time_limit=300
	game.budget=0
	game.hard=false
	game.own_side=1
	game.enemy_side=2
	game.manual_enabled=true
	game.manual_own.assign([3])
	game.manual_enemy.assign([4])
	game.begin()
	return game

func connect_crew()->bool:
	var h=host.net
	var c=guest.net
	h.peer=ENetMultiplayerPeer.new()
	h.peer.set_bind_ip("127.0.0.1")
	h.peer.peer_connected.connect(h._connected)
	if h.peer.create_server(0,2)!=OK:return false
	c.peer=ENetMultiplayerPeer.new()
	if c.peer.create_client("127.0.0.1",h.peer.host.get_local_port())!=OK:return false
	var deadline=Time.get_ticks_msec()+2000
	while h._links.is_empty() and Time.get_ticks_msec()<deadline:
		c.peer.poll()
		h.peer.poll()
		OS.delay_msec(1)
	var id=c.peer.get_unique_id()
	if not h._links.has(id):return false
	h.hosting=true
	h.my_id=1
	h._loaded[id]=true
	h.enhanced[id]=true
	c.my_id=id
	c._hello=true
	c._connected(1)
	c.enhanced[1]=true
	for session in [h,c]:
		session.players=[session._seat(1,"Host",3),session._seat(id,"Driver",4)]
		session.players[0].code=32
		session.players[1].code=61
		session.players[1].team=1
		session.state="battle"
		session.match_room=Match.new()
		session.match_room.setup(session)
	room=h.match_room
	room.attach(h.player(id))
	driver=room.seats[61]
	tank=driver.tank
	tank.restore_at(host.field.pos(0.,-450.),PI,host.field)
	tank.remote_control=true
	check(guest.hero.code==61 and tank!=guest.hero and tank.enemy and not guest.hero.enemy,"separate red-team client")
	snapshot(true)
	return true

func snapshot(reliable:=false):
	room.push(reliable)
	host.net.peer.host.flush()
	var deadline=Time.get_ticks_msec()+1000
	while guest.net.match_room.last_seq<room.sequence and Time.get_ticks_msec()<deadline:
		guest.net.poll()
		host.net.poll()
		OS.delay_msec(1)
	snapshots+=1
	check(guest.net.match_room.last_seq==room.sequence,"missing snapshot "+str(snapshots))
	check(guest.hero.wear==tank.wear and guest.hero.part_hp==tank.part_hp,"replicated part pools")
	check(guest.supply==driver.supply and guest.ammo==driver.ammo,"replicated inventory")
	check(is_equal_approx(guest.service,driver.fixing) and is_equal_approx(guest.under_fire,driver.hit),"replicated repair and hit timers")
	check(is_equal_approx(guest.hero.hp,tank.hp) and is_equal_approx(guest.hero.cooldown,tank.cooldown),"replicated health and reload")
	check(is_equal_approx(guest.max_reload,driver.reload_time),"replicated reload scale")

func controls(repair:bool,gas:=0.,steer:=0.,fire:=false):
	var prev=driver.seq
	guest.aim_yaw=PI*.5
	guest.aim_el=.12
	guest.net.advance(DT,gas,steer,gas==0.,fire,repair,false)
	guest.net.peer.host.flush()
	var deadline=Time.get_ticks_msec()+500
	while driver.seq==prev and Time.get_ticks_msec()<deadline:
		host.net.poll()
		guest.net.poll()
		OS.delay_msec(1)
	check(driver.seq>prev and room._held(driver,4)==repair,"host received R state")

func steps(count:int):
	# Advance normal simulation time, retaining a fresh driver's input
	# between snapshots. The stale-input test deliberately skips this.
	for i in count:
		driver.last=Time.get_ticks_msec()
		host.simulation(DT,0.,0.,true,false,false,false)

func immobilized():
	controls(true)
	steps(SECOND)
	check(driver.fixing==0. and driver.supply==2,"intact tank does not use a kit")
	tank.hp=tank.max_hp*.4
	tank.cooldown=4.
	for k in [0,1,2]:tank.part_hit(k,tank.part_cap(k))
	driver.reload_time=host.FleetData.CYCLE[tank.profile]*tank.cycle_scale()
	var blocked=tank.cooldown
	var pos=tank.position
	var yaw=tank.yaw
	var turret=tank.model.turret.rotation.y
	var gun=tank.model.gun.rotation.x
	controls(false,1.,1.,true)
	steps(20*SECOND)
	check(tank.wear==[3,3,3,0] and is_equal_approx(tank.cooldown,blocked),"failed parts stay failed after 20 s")
	check(tank.position.distance_to(pos)<.01 and absf(angle_difference(tank.yaw,yaw))<.001,"failed track prevents motion and steering")
	check(is_equal_approx(turret,tank.model.turret.rotation.y) and is_equal_approx(gun,tank.model.gun.rotation.x),"failed ring blocks aiming")
	check(driver.fired==0 and driver.fixing==0.,"no firing or unattended repair")
	tank.cooldown=0.
	steps(1)
	check(driver.fired==0,"failed loader blocks a loaded shot")
	tank.cooldown=blocked
	snapshot()

func interrupted():
	controls(true)
	steps(2*SECOND)
	check(driver.fixing==2.,"remote repair started")
	snapshot()
	controls(false)
	steps(1)
	check(driver.fixing==0. and driver.supply==2,"release R loses progress")
	controls(true)
	steps(SECOND)
	driver.last=Time.get_ticks_msec()-500
	room.drive(tank,DT)
	check(driver.fixing==0.,"silent guest cannot keep repairing")
	controls(true)
	steps(SECOND)
	room.contact(tank,host.hero,tank.position,Vector3.UP,Vector3.BACK,2,0,0,0,5.,100.,"")
	check(driver.fixing==0. and driver.hit>0.,"AP impact interrupts repair")
	steps(SECOND)
	check(driver.fixing==0. and driver.supply==2,"recent hit blocks repair")
	snapshot()
	steps(2*SECOND)
	check(driver.fixing>0.,"repair possible again after hit delay")
	room.burst_fx(host.hero,tank.position,1,8,{tank.code:8},false)
	check(driver.fixing==0. and driver.hit>0.,"HE impact interrupts repair")
	controls(false)
	steps(3*SECOND)
	tank.danger_left=1.
	controls(true)
	room.drive(tank,DT)
	check(driver.fixing==0. and driver.supply==2,"active emergency blocks repair")
	tank.clear_alarm()

func with_kit():
	var hp=tank.hp
	var cycle=tank.cooldown/tank.cycle_scale()
	controls(true)
	steps(6*SECOND-1)
	check(driver.fixing==6.-DT and driver.supply==2 and tank.wear[0]==3,"no early kit consumption")
	snapshot()
	steps(1)
	check(driver.fixing==0. and driver.supply==1 and tank.hp>hp,"kit repairs at six seconds")
	check(tank.wear==[0,0,0,0] and is_equal_approx(cycle,tank.cooldown),"full repair restores components and reload fraction")
	snapshot(true)
	var turret=tank.model.turret.rotation.y
	controls(false,1.,1.)
	steps(SECOND)
	check(tank.speed>.36 and absf(tank.turn)>.01 and tank.cooldown<cycle,"drive, steering and reload resume")
	check(absf(angle_difference(turret,tank.model.turret.rotation.y))>.01,"turret resumes")
	tank.set_part(1,0.)
	controls(true,1.)
	steps(SECOND)
	check(driver.fixing==0. and driver.supply==1,"moving blocks R")
	controls(true,0.,1.)
	steps(2*SECOND)
	check(absf(tank.speed)<.01 and absf(tank.turn)>.05 and driver.fixing==0.,"pivoting blocks R")
	controls(false)
	steps(2*SECOND)
	tank.set_part(1,tank.part_cap(1))
	controls(false,0.,0.,true)
	steps(1)
	check(driver.fired==1 and driver.ammo==29,"repaired loader can fire again")
	snapshot()
	check(guest.fired==1,"guest sees confirmed shot after repair")

func without_kit():
	tank.hp=tank.max_hp*.31
	var hp=tank.hp
	tank.wear=[3,3,1,3]
	driver.supply=0
	snapshot()
	controls(true)
	steps(3*SECOND)
	check(driver.fixing==0. and driver.supply==0,"no-kit hold cannot show repair progress")
	snapshot()
	steps(17*SECOND)
	check(driver.fixing==0. and driver.supply==0,"holding R without a kit never starts repair")
	check(tank.wear==[3,3,1,3] and tank.hp==hp,"no timer clears failures or heals hull without a kit")
	snapshot()
	controls(false,1.,1.)
	steps(SECOND)
	check(tank.speed==0. and tank.turn==0. and guest.hero.wear[3]==3,"right track still immobilizes driver")

func depot():
	controls(false)
	driver.ammo=8
	driver.smoke=1
	tank.position=host.ops.locations[3]
	host.ops.owner[3]=-1
	host.ops.control[3]=-host.ops.CAPTURE
	var refill=roundi(host.ops.REFILL*SECOND)
	var home=host.hero.position
	host.hero.position=tank.position+Vector3(18.,0.,0.)
	steps(refill)
	check(host.ops.contested[3] and driver.refill==0. and driver.supply==0,"contested depot cannot supply kits")
	host.hero.position=home
	steps(refill-1)
	check(driver.dock==3 and driver.refill>0. and driver.supply==0,"service progress belongs to remote driver")
	snapshot()
	check(guest.ops.supply_site==3 and is_equal_approx(guest.ops.supply_time,driver.refill),"guest sees depot progress")
	steps(1)
	check(driver.supply==1 and driver.ammo>8 and driver.smoke>1,"depot replenishes supplies")
	check(tank.wear==[3,3,0,3],"depot services minor damage and leaves failed components locked")
	snapshot()
	controls(true)
	steps(6*SECOND-1)
	check(driver.supply==1 and driver.refill==0. and tank.wear[3]==3,"manual repair prevents simultaneous automatic refill")
	steps(1)
	check(driver.supply==0 and tank.wear==[0,0,0,0],"depot kit requires manual repair")
	snapshot(true)

func abandonment():
	tank.position=host.field.pos(0.,-450.)
	guest.abandon_held=true
	host.damage_part(tank,2,tank.part_cap(2),host.hero)
	driver.supply=1
	controls(false)
	steps(4*SECOND)
	check(tank.alive and tank.abandoning==0.,"kit prevents surrender")
	driver.supply=0
	steps(2*SECOND)
	snapshot()
	check(guest.can_abandon() and guest.abandon_time==2.,"authoritative abandonment timer")
	guest.abandon_held=false
	controls(false)
	steps(1)
	check(tank.abandoning==0. and tank.alive,"release cancels abandonment")
	guest.abandon_held=true
	controls(false)
	steps(3*SECOND-1)
	check(tank.alive and tank.abandoning==3.-DT,"no premature destruction")
	var credit=host.kills
	var last=host.ops.destroyed_value[0]
	steps(1)
	check(not tank.alive and host.ops.respawns.has(tank) and driver.deaths==1,"abandon starts ordinary respawn")
	check(host.kills==credit+1 and host.ops.destroyed_value[0]==last+host.FleetData.COST[tank.profile],"credit immobilizer once")
	snapshot(true)
	check(not guest.hero.alive and guest.ops.deaths==1 and guest.ops.respawn_left>0.,"guest sees death and return timer")
	steps(ceili(host.ops.RETURN_DELAY*SECOND)+4)
	snapshot(true)
	check(guest.hero.alive and guest.supply==2 and not guest.hero.failed() and guest.abandon_time==0.,"respawn resets all impairments")
	var own=host.hero
	host.supply=0
	own.set_part(1,0.)
	check(not host.can_abandon(),"turret damage cannot abandon")
	own.set_part(3,0.)
	var score=host.ops.destroyed_value[1]
	check(host.abandon_step(own,0,true,3.) and not own.alive,"host can abandon")
	check(host.ops.destroyed_value[1]==score+host.FleetData.COST[own.profile],"unattributed abandonment still counts for opponent")

func run():
	seed(2602)
	host=arena()
	guest=arena()
	var linked=connect_crew()
	check(linked,"ephemeral loopback ENet connected")
	if linked:
		immobilized()
		interrupted()
		with_kit()
		without_kit()
		depot()
		abandonment()
	for game in [guest,host]:
		game.net.close()
		for player in game.sound.get_children():
			if player is AudioStreamPlayer:player.stop()
		game.queue_free()
	var drain=Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<drain:await process_frame
	print("REPAIR ROOM checks=",checks," snapshots=",snapshots," failures=",failures)
	quit(1 if failures else 0)
