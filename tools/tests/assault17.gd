extends SceneTree
## Native regression, run with Godot --headless --path game --script <absolute path>.
## All commands below are injected through game methods, with isolated preferences.

class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass

const Fleet=preload("res://fleet.gd")
const STEP=1./60.
var g
var failures=0

func _initialize():
	if DisplayServer.get_name()!="headless":
		push_error("Run assault17.gd with --headless")
		quit(2)
		return
	run.call_deferred()

func check(condition:bool,rule:String):
	if not condition:
		failures+=1
		push_error("ASSAULT17 "+rule)

func menu():
	g.free_setup={"map":1,"own":1,"enemy":0,"profile":-1}
	g.choose(g.choices().find("自由作战"))
	var map_id=g.choices().find("战区")
	var vehicle_id=g.choices().find("我的座车")
	g.cursor=vehicle_id
	check(g.mode=="deploy" and g.arena_loaded==1,"Eastern Front preview")
	for side in [1,2]:
		if side==2:g.choose(g.choices().find("我方阵营"))
		var pool=Fleet.pool(side,true)
		for direction in [1,-1]:
			for i in pool.size():
				g.choose(vehicle_id,direction)
				var expected=pool[i if direction>0 else -i-1]
				var u=g.hero
				check(g.free_profile==expected and u.profile==expected,"seat cycle")
				check(u.fixed==(expected in Fleet.FIXED),"fixed cabin follows profile")
				check(not u.following and not u.outside_arc and not u.assisting,"reset follow state")
				check(u.model.gun.position==u.model.gun_home and u.model.gun.rotation.is_zero_approx(),"reset moving joint")
				if u.fixed:
					check(is_zero_approx(u.model.turret.rotation.y),"fixed preview pose")
					u.aim(u.to_global(Vector3(-40,1.8,0)),1.)
					u.model.gun.position.z+=.2
				else:
					check(is_equal_approx(u.model.turret.rotation.y,-.27),"rotating preview pose")
			g.choose(vehicle_id,direction)
			check(g.free_profile==-1,"cycle through random seat")
	g.choose(g.choices().find("我方阵营"),-1)
	for i in Fleet.pool(1,true).size():
		g.choose(vehicle_id)
		if g.free_profile==Fleet.STUG:break
	check(g.hero.fixed and g.hero.profile==Fleet.STUG,"assault selection")
	g.choose(map_id,-1)
	check(g.arena_loaded==0 and g.hero.profile==Fleet.STUG,"preserve western seat")
	g.choose(map_id)
	check(g.arena_loaded==1 and g.hero.fixed,"preserve eastern seat")
	g.choose(g.choices().find("返回标题"))
	print("ASSAULT17 national seat cycle + profile reset")

func deploy(profile:int):
	# Isolate the fixed legacy formations used by the AI and transfer tests.
	g.mission=3
	g.east=true
	g.eastern_choice=profile
	g.large=true
	g.hard=false
	g.prepare()
	g.mode="play"
	g.aim_camera(.1)
	check(g.hero.profile==profile and g.ops.friends().size()==3,"east deployment")
	check(not g.scanning and not g.show_map and g.missiles.is_empty() and g.fired==0,"fresh deployment")
	var allies=[]
	var enemies=[]
	for u in g.units:
		if u.ally:allies.append(u.profile)
		if u.enemy:enemies.append(u.profile)
		check(u.fixed==(u.profile==Fleet.STUG),"unit uses correct mount")
	if profile in [4,5]:
		check(not g.german() and allies==[4,4,4],"Soviet escorts")
		check(enemies.count(Fleet.STUG)==2 and enemies.has(2) and enemies.has(3),"German defenders")
	else:
		check(g.german() and allies==[2,Fleet.STUG,2],"German escorts")
		check(enemies.has(4) and enemies.has(5) and enemies.all(func(i):return i in [4,5]),"Soviet defenders")
	print("ASSAULT17 deployment ",profile," allies ",allies," enemies ",enemies)

func contacts(u):
	var a=u.to_global(Vector3(5,1.78,-.4))
	var b=u.to_global(Vector3(0,1.78,-.4))
	var hit=u.surface(a,b)
	check(hit!=null and hit[2]==1 and g.zone_label(1,hit[3],u.profile)=="战斗室右侧","cabin contact label")
	for direction in [-1.,1.]:
		u.aim(u.to_global(Vector3(40*direction,1.8,-2)),1.)
		var after=u.surface(a,b)
		check(after!=null and hit!=null and after[0].is_equal_approx(hit[0]) and after[3]==hit[3],"fixed collision frame")
		check(u.outside_arc and is_equal_approx(u.model.gun.rotation.y,-direction*Fleet.ARC),"left and right local stops")
		check(u.model.turret.rotation.is_zero_approx(),"cabin stays fixed")
	var high=u.surface(u.to_global(Vector3(5,2.3,0)),u.to_global(Vector3(0,2.3,0)))
	check(high==null,"lower silhouette")
	var hull=u.surface(u.to_global(Vector3(0,1.16,-5)),u.to_global(Vector3(0,1.16,0)))
	check(hull!=null and hull[2]==0,"separate hull contact")

func controls():
	var u=g.hero
	contacts(u)
	var start=u.yaw
	var ammo=g.ammo
	g.fire_player()
	check(g.ammo==ammo and g.missiles.is_empty() and u.cooldown==0.,"outside stop suppresses fire")
	var target=u.to_global(Vector3(-51,1.78,-29))
	u.aim(target,STEP)
	g.reticle=target
	var saved=Vector2(g.aim_yaw,g.aim_el)
	g.free_look(true)
	g.aim_yaw-=1.7
	for frame in 15:
		g.aim_camera(STEP)
		u.tick(STEP,0.,0.,true,g)
	check(u.outside_arc and not u.assisting and is_zero_approx(angle_difference(start,u.yaw)) and u.swing>0.,"free look holds aim and hull")
	g.free_look(false)
	check(Vector2(g.aim_yaw,g.aim_el)==saved,"restore view")
	g.show_map=true
	u.tick(STEP,0.,0.,false,g)
	check(not u.assisting and is_zero_approx(angle_difference(start,u.yaw)),"map inhibits assistance")
	g.show_map=false
	u.tick(STEP,1.,0.,false,g)
	check(not u.assisting and u.speed>0.,"throttle overrides assistance")
	u.tick(STEP,0.,-1.,true,g)
	check(not u.assisting and u.turn<0.,"manual steering overrides assistance")
	var assisted=false
	for frame in 250:
		u.aim(target,STEP)
		u.tick(STEP,0.,0.,true,g)
		assisted=assisted or u.assisting
	check(assisted and angle_difference(start,u.yaw)>.5,"automatic hull rotation from rest across yaw wrap")
	check(not u.outside_arc and not u.following and not u.assisting and u.deviation<.01,"follow settles inside sector")
	g.fire_player()
	check(g.ammo==ammo-1 and g.fired==1 and u.cooldown>0. and g.missiles.size()==1,"fire after alignment")
	u.ground(g.field,STEP)
	var delta_pos=u.model.gun.position-u.model.gun_home
	check(delta_pos.length()>.01 and delta_pos.normalized().dot(u.model.gun.basis.z)>.999,"local recoil")
	for frame in 65:u.ground(g.field,STEP)
	check(u.model.gun.position==u.model.gun_home and is_zero_approx(u.recoil),"exact recoil reset")
	print("ASSAULT17 contacts + controls + recoil")

func ai_fire(enemy:bool):
	# Use the actual operation controller on a clear stretch of the southern road.
	var unit=g.units.filter(func(v):return v.fixed and v.enemy==enemy and v!=g.hero).front()
	var other=g.hero if enemy else g.units.filter(func(v):return v.enemy).front()
	other.position=g.field.pos(0.,493.)
	other.ground(g.field,STEP,true)
	unit.position=g.field.pos(0.,477.)
	unit.yaw=PI*.5
	unit.ground(g.field,STEP,true)
	unit.order="guard"
	unit.role="sentry"
	unit.patrol=unit.position
	unit.destination=unit.position
	unit.think_timer=0.
	var assisted=false
	var outside=false
	for frame in 420:
		g.time+=STEP
		g.ops.ai.step(g,unit,STEP)
		assisted=assisted or unit.assisting
		outside=outside or unit.outside_arc
		if unit.attack_count>0:break
	check(outside and assisted and unit.target==other,"AI acquires target and turns")
	check(unit.attack_count==1 and not unit.outside_arc and unit.cooldown>0. and unit.deviation<.041,"AI aligned shot")
	check(g.missiles.size()==1 and g.missiles[0].owner==unit and g.fired==0,"AI shot ownership")
	print("ASSAULT17 AI enemy=",enemy," target=",unit.target.code if unit.target else 0," elapsed=",g.time)

func transfer():
	var old=g.hero
	for u in g.ops.friends():
		if not u.fixed:u.hp=42.
	g.change_zoom(1)
	g.eliminate(old,g.units[4],false,false)
	check(not old.alive and g.hero.fixed and g.hero.code==34 and not g.hero.ally,"take over fixed escort")
	check(g.mode=="play" and g.zoom==0 and g.hero.model.visible and g.max_reload>=Fleet.CYCLE[Fleet.STUG],"transfer view and cooldown")
	check(g.ops.friends().size()==2,"transferred unit removed from escorts")
	print("ASSAULT17 takeover")

func run():
	seed(1744)
	g=Fixture.new()
	root.add_child(g)
	g.checking=true
	g.set_process(false)
	g.set_process_input(false)
	await process_frame
	menu()
	deploy(Fleet.STUG)
	controls()
	deploy(4)
	ai_fire(true)
	deploy(3)
	ai_fire(false)
	transfer()
	g.loaded=false
	# Give the dummy mixer one tick to register the just-created voices.
	await create_timer(.12).timeout
	for player in g.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	g.queue_free()
	await process_frame
	await create_timer(.25).timeout
	print("ASSAULT17 ", "PASS" if failures==0 else "FAIL", " failures=",failures)
	quit(0 if failures==0 else 1)
