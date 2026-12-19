extends SceneTree
## Godot --headless --path game --script <absolute path>/tools/tests/ai_repair2.gd
## Exercise real platoon orders, braking, legacy enemies and network seat handoff.
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

const AI=preload("res://platoon_ai.gd")
const Match=preload("res://friends_match.gd")
const DT=.05
var g
var u
var v
var checks:=0
var errors:=0

func _initialize():run.call_deferred()

func check(ok,label):
	checks+=1
	if ok:return
	errors+=1
	if errors<18:printerr("FAIL ",label)

func step(tank,n:int):
	for i in n:
		g.time+=DT
		tank.hit_pause=maxf(0.,tank.hit_pause-DT)
		g.ops.ai.step(g,tank,DT)

func reset():
	g.hero.restore_at(g.field.pos(0.,510.),0.,g.field)
	u.restore_at(g.field.pos(12.,510.),0.,g.field)
	v.restore_at(g.field.pos(12.,465.),PI,g.field)

func braking():
	reset()
	check(u.fixed and u.ally and v.enemy,"casemate ally and opposing tank")
	u.target=v
	u.line=true
	u.watching=true
	u.following=true
	u.ready_time=10.
	u.swing=.44
	u.assisting=true
	u.speed=7.
	u.turn=.4
	u.order="push"
	u.destination=g.field.pos(0.,380.)
	u.hp=41.
	u.cooldown=3.
	u.wear=[3,1,0,0]
	check(u.ai_kits==2,"two initial kits")
	step(u,1)
	check(u.speed>0. and u.speed<7. and u.ai_fixing==0.,"brake before starting work")
	for i in 120:
		if u.speed==0. and u.turn==0.:break
		step(u,1)
	check(u.speed==0. and u.turn==0. and u.ai_fixing==0.,"full stop")
	var position=u.position
	var heading=u.yaw
	var joint=u.model.gun.rotation
	step(u,119)
	check(u.failed() and is_equal_approx(u.ai_fixing,5.95),"full six seconds of stopped work")
	check(u.position.is_equal_approx(position) and u.yaw==heading and u.model.gun.rotation==joint,"stationary and no hull follow or aiming")
	check(u.cooldown==3. and u.attack_count==0 and g.missiles.is_empty(),"disabled loader and no firing")
	step(u,1)
	check(not u.failed() and u.wear==[0,0,0,0] and u.ai_fixing==0. and u.ai_kits==1,"one kit restores all parts")
	check(u.hp==41. and u.order=="push","no hull heal, orders retained")
	check(u.next_move==0. and u.think_timer==0.,"resume path and observation")
	step(u,4)
	check(u.next_move>0. and u.cooldown<3. and u.wear[0]==0,"normal AI and reloading resume")
	u.wear=[2,0,0,0]
	check(not AI.repair_step(g,u,DT) and u.ai_kits==1,"heavy damage does not consume kits")

func pressure():
	reset()
	v.wear=[0,0,3,3]
	v.hp=84.
	v.target=g.hero
	v.line=true
	v.ready_time=10.
	var joint=v.model.turret.rotation
	step(v,110)
	check(v.failed() and v.ai_fixing>5. and v.model.turret.rotation==joint and g.missiles.is_empty(),"track repair blocks ready gun")
	v.part_hit(2,40.)
	step(v,1)
	check(v.ai_fixing==0. and v.hit_pause>0.,"repeat impact on a failed track interrupts")
	for i in 10:
		v.part_hit(3,5.)
		step(v,36)
	check(v.ai_fixing==0. and v.failed() and v.hp==84.,"continuous fire prevents work and healing")
	v.hit_pause=0.
	step(v,90)
	v.danger_left=2.
	step(v,1)
	check(v.ai_fixing==0. and v.failed(),"cook-off takes priority")
	v.clear_alarm()
	step(v,30)
	v.suppress=.45
	step(v,1)
	check(v.ai_fixing==0. and v.failed(),"active suppression interrupts")
	v.suppress=0.
	step(v,119)
	check(v.failed() and v.wear[2]==3 and v.wear[3]==3,"interrupted time not retained")
	step(v,1)
	check(v.wear==[0,0,0,0] and v.hp==84. and v.ai_kits==1,"one kit repairs both tracks, interrupted attempts free")
	v.part_hit(3,999.)
	step(v,120)
	check(v.failed() and v.ai_fixing<6. and v.hp==84.,"fresh failure requires a fresh cease-fire and repair")
	step(v,48)
	check(not v.failed() and v.wear[3]==0 and v.hp==84. and v.ai_kits==0,"last kit used")
	v.set_part(3,0.)
	var origin=v.position
	step(v,320)
	check(v.failed() and v.ai_kits==0 and v.ai_fixing==0. and v.position.is_equal_approx(origin),"no kit, no movement or automatic recovery")
	check(v.attack_count>0,"immobilized gun can return fire")
	v.set_part(0,0.)
	v.cooldown=0.
	var shots=v.attack_count
	step(v,240)
	check(v.attack_count==shots and v.failed(),"failed loader cannot fire")
	var crew=g.ops._crews[v]
	crew.circles=1
	crew.orders_at=g.time+12.
	g.ops.owner[0]=-1
	g.ops._service(g.ops.REFILL)
	check(v.ai_kits==1 and v.wear[0]==3 and v.wear[3]==3,"safe depot supplies kit but cannot bypass failures")
	var after_depot=v.hp
	step(v,119)
	check(v.failed() and v.ai_fixing>5.9,"resupply requires a new repair")
	step(v,1)
	check(not v.failed() and v.ai_kits==0 and v.hp==after_depot,"repaired after resupply")

func dormant():
	reset()
	v.restore_at(g.field.pos(0.,-510.),0.,g.field)
	v.order="guard"
	v.active=false
	v.wear=[0,3,0,0]
	step(v,120)
	check(v.wear[1]==0 and v.ai_kits==1 and v.distance>900.,"dormant sentry repairs off camera")
	v.wear=[0,3,0,0]
	step(v,60)
	v.die()
	step(v,245)
	check(v.ai_fixing==0. and not v.alive and v.hp==0.,"no work after death")
	v.restore_at(g.field.pos(12.,465.),PI,g.field)
	check(not v.failed() and v.ai_fixing==0. and v.ai_kits==2 and v.hit_pause==0.,"clean respawn")
	g.hero.wear=[3,0,0,0]
	step(g.hero,245)
	check(g.hero.failed() and g.hero.ai_fixing==0.,"player excluded")

func handoff():
	reset()
	var session=g.net
	var player=session._seat(2,"B",v.profile)
	player.team=1
	player.code=v.code
	session.hosting=true
	session.state="battle"
	session.players=[player]
	var m=Match.new()
	session.match_room=m
	m.setup(session)
	m.attach(player)
	v.wear=[0,3,0,0]
	step(v,245)
	check(v.remote_control and v.failed() and v.ai_fixing==0.,"human-controlled seat excluded")
	var pilot=m.seats[v.code]
	pilot.fixing=4.
	pilot.supply=1
	m.release(player)
	step(v,80)
	check(not v.remote_control and v.ai_kits==1 and pilot.fixing==0. and is_equal_approx(v.ai_fixing,4.),"disconnect starts independent AI repair")
	m.attach(player)
	check(v.remote_control and v.ai_fixing==0. and pilot.fixing==0. and v.failed(),"reconnect cancels incomplete work")
	step(v,245)
	check(v.failed() and v.ai_fixing==0.,"reconnected player must repair manually")
	m.release(player)
	step(v,120)
	m.attach(player)
	check(v.wear[1]==0 and pilot.supply==0 and pilot.fixing==0.,"completed repair and remaining inventory follow the seat")
	m.release(player)
	v.set_part(2,0.)
	step(v,125)
	m.attach(player)
	check(v.failed() and v.ai_fixing==0. and pilot.supply==0,"repeated handoff cannot mint kits")
	m.clear()
	session.players.clear()
	session.match_room=null
	session.state="idle"
	session.hosting=false

func old_mission():
	g.open_menu()
	g.mission=1
	g.skirmish=false
	g.large=false
	g.defense=false
	g.begin()
	var enemy=g.units[1]
	enemy.wear=[0,3,0,0]
	enemy.active=false
	for i in 119:g.simulation(DT,0.,0.,true,false,false)
	check(enemy.failed() and enemy.attack_count==0 and enemy.ai_fixing>5.9,"legacy mission waits for active repair")
	g.simulation(DT,0.,0.,true,false,false)
	check(not enemy.failed() and enemy.wear[1]==0 and enemy.ai_kits==1,"legacy mission recovers without a platoon controller")

func run():
	seed(262012)
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.checking=true
	g.skirmish=true
	g.large=true
	g.arena=0
	g.budget=0
	g.own_side=1
	g.enemy_side=2
	g.manual_enabled=true
	g.manual_own.assign([3,6])
	g.manual_enemy.assign([5])
	g.begin()
	u=g.units[1]
	v=g.units[2]
	braking()
	pressure()
	dormant()
	handoff()
	old_mission()
	print("AI_REPAIR2 checks=",checks," errors=",errors)
	g.shutdown()
	if errors:quit(1)
