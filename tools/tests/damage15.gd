extends SceneTree
# Functional checks exercise the game's actual motion, aim, timer and hit paths.
class Rig extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func write_checkpoint():pass
	func load_checkpoint():pass

var g
var u
const DT=1./60.
func _initialize():
	run.call_deferred()

func home():
	u.position=g.field.pos(0.,510.)
	u.last_print=u.position
	u.yaw=0.
	u.speed=0.
	u.turn=0.
	u.ground(g.field,DT,true)
	u.model.turret.rotation.y=0.
	u.model.gun.rotation.x=0.
	u.ready_gear()

func drive(l:int,r:int,direction=1.):
	home()
	u.wear=[0,0,l,r]
	for j in 120:u.tick(DT,direction,0.,false,g)
	return Vector2(u.speed,rad_to_deg(u.yaw))

func swivel(level:int):
	home()
	u.wear=[0,level,0,0]
	var at=u.to_global(Vector3(-100,3.,0))
	for j in 60:u.aim(at,DT)
	return rad_to_deg(u.model.turret.rotation.y)

func synthetic_hit(v,source,zone):
	var at=v.to_global(Vector3(-1 if zone==2 else 1,1.,0))
	var synthetic=[at,Vector3.UP,mini(2,zone)]
	g.impact(v,source,at,synthetic,Vector3.DOWN,20.)

func run():
	seed(417)
	g=Rig.new()
	root.add_child(g)
	g.checking=true
	g.set_process(false)
	g.set_process_input(false)
	g.east=true
	g.mission=3
	g.large=true
	g.eastern_choice=4
	g.hard=false
	g.prepare()
	g.mode="play"
	u=g.hero
	for profile in 6:
		u.configure(profile)
		var undamaged=drive(0,0)
		var left=drive(2,0)
		var right=drive(0,2)
		var both=drive(3,3)
		var back=drive(2,0,-1.)
		assert(undamaged.x>left.x and left.x>both.x)
		assert(is_zero_approx(undamaged.y) and left.y>0. and right.y<0. and back.y<0.)
		assert(absf(left.y+right.y)<.01 and absf(both.y)<.01)
		var normal=swivel(0)
		var slow=swivel(2)
		assert(absf(slow/normal-u.slew_scale())<.002 and is_zero_approx(swivel(3)))
		home()
		u.cooldown=0.
		g.fire_player()
		var full:float=u.cooldown
		assert(is_equal_approx(full,u.Fleet.CYCLE[profile]))
		var rounds:int=g.fired
		u.tick(DT,0.,0.,false,g)
		assert(u.model.gun.position.z>-.94 and u.recoil>0.)
		for k in 60:u.tick(DT,0.,0.,false,g)
		assert(is_equal_approx(u.recoil,0.) and is_equal_approx(u.model.gun.position.z,-.94))
		u.cooldown=0.
		u.wear=[3,0,0,0]
		g.fire_player()
		assert(g.fired==rounds and u.cooldown==0.)
		for j in 600:u.tick(DT,0.,0.,true,g)
		assert(u.wear[0]==3 and u.failed())
		g.under_fire=0.
		g.supply=0
		var hp=u.hp
		g.maintain(11.9,true)
		assert(u.failed())
		g.maintain(.2,false)
		g.maintain(11.9,true)
		assert(u.failed())
		g.maintain(60.,true)
		assert(u.wear[0]==3 and u.hp==hp and g.supply==0 and g.service==0.)
		g.supply=1
		g.maintain(5.9,true)
		assert(u.failed())
		g.maintain(.1,true)
		assert(u.wear[0]==0 and g.supply==0)
		g.fire_player()
		assert(is_equal_approx(u.cooldown,full*u.cycle_scale()))
		print("PASS ",u.Fleet.CODE[profile]," speed t2 ",snappedf(undamaged.x,.01)," / L2 ",snappedf(left.x,.01)," / both3 ",snappedf(both.x,.01)," yaw L2/R2 ",snappedf(left.y,.01),"/",snappedf(right.y,.01)," slew ",snappedf(normal,.01),"/",snappedf(slow,.01)," cycle ",full,"/",snappedf(u.cooldown,.01))
		for j in floori(full*.5/DT):u.tick(DT,0.,0.,false,g)
		g.fire_player()
		assert(g.fired==rounds+1 and u.cooldown>0.)
		for j in ceili(full*.5/DT)+2:u.tick(DT,0.,0.,false,g)
		assert(u.cooldown==0. and u.reload_cue)
	g.prepare()
	u=g.hero
	var foe=g.units[4]
	foe.configure(2)
	u.cooldown=2.
	g.max_reload=4.
	for i in 4:
		u.hp=u.max_hp
		synthetic_hit(u,foe,i)
		assert(u.wear[i]>0)
	assert(u.cooldown>2. and is_equal_approx(u.cooldown/g.max_reload,.5))
	print("PASS concurrent hits ",u.wear," reload in progress ",u.cooldown,"/",g.max_reload)
	u.hp=u.max_hp
	g.under_fire=0.
	var supplies=g.supply
	g.maintain(6.,true)
	assert(u.wear==[0,0,0,0] and is_equal_approx(u.cooldown,2.) and g.supply==supplies-1)
	g.start_alarm(u,foe,false)
	g.advance_alarms(.81,true)
	g.advance_alarms(.1,false)
	assert(is_zero_approx(u.suppress))
	for i in 80:g.advance_alarms(DT,true)
	assert(u.alive and g.alarms_saved==1 and g.hot_units.is_empty())
	var enemy=g.units[5]
	g.start_alarm(enemy,u,true)
	enemy.auto_save=false
	for i in 340:g.advance_alarms(DT,false)
	assert(not enemy.alive and g.kills==1 and g.bursts==1 and g.secondaries.size()==1)
	g.advance_feedback(.4)
	assert(g.secondaries.is_empty())
	g.advance_alarms(8.,false)
	assert(g.kills==1 and g.bursts==1)
	g.start_alarm(u,foe,false)
	g.advance_alarms(6.,false)
	assert(not u.alive and g.hero!=u and g.mode=="play")
	print("PASS repair even at full hp, interrupted / completed F, delayed kill and credit, takeover")
	g.large=false
	g.east=false
	g.mission=1
	g.prepare()
	assert(g.hot_units.is_empty() and g.secondaries.is_empty())
	g.stage=1
	g.hero.wear=[1,2,3,0]
	g.hero.part_hit(1,2.)
	g.maintain(.41,false)
	g.hero.hp=g.hero.max_hp*.72
	g.hero.cooldown=2.3
	g.max_reload=5.
	var pools=g.hero.part_hp.duplicate()
	g.part_tally=[9,8,7,6]
	g.start_alarm(g.hero,g.units[2],false)
	g.advance_alarms(.3,true)
	g.reached_checkpoint()
	# Old snapshots sometimes contained a nearly expired recovery timer.
	# The zero part pool must survive migration, waiting and a second save.
	g.checkpoint.vehicles[0][5]["recover_left"]=[0.,0.,.001,0.]
	g.restore_checkpoint()
	assert(g.hero.wear==[1,2,3,0] and g.part_tally==[9,8,7,6])
	assert(g.hero.part_hp==pools and g.hero.failed())
	assert(is_equal_approx(g.hero.hp,.72*g.hero.max_hp) and g.hero.cooldown==2.3 and g.max_reload==5.)
	assert(g.hot_units.size()==1 and g.hero.danger_source==g.units[2] and is_equal_approx(g.hero.suppress,.3))
	for state in g.checkpoint.vehicles:
		state[2]=60.
		state[5].erase("max_hp")
		state[5].erase("part_hp")
	g.restore_checkpoint()
	assert(is_equal_approx(g.hero.hp,g.hero.max_hp*.60))
	assert(g.hero.wear==[1,2,3,0] and g.hero.part_hp[2]==0.)
	for state in g.checkpoint.vehicles:state.resize(5)
	g.restore_checkpoint()
	assert(g.hero.damage=="crew" and g.hot_units.is_empty())
	g.start_alarm(g.hero,g.units[3],false)
	g.advance_alarms(6.,false)
	assert(g.mode=="loss" and g.defeated_by.contains("殉爆"))
	g.advance_feedback(.5)
	assert(g.secondaries.is_empty())
	print("PASS legacy and new checkpoints + loss and secondary effect")
	g.shutdown()
