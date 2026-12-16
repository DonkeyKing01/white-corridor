extends SceneTree
# Regression for game geometry and reporting. No external physics data.
const CONTACT=preload("res://contact.gd")
const Unit=preload("res://unit.gd")
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass

func _initialize():run.call_deferred()

func geometry():
	var n=0
	for id in 6:
		var v=Unit.new()
		root.add_child(v)
		v.profile=id
		v.make(Vector3(12,-2,133),0.,false,32,0)
		for step in 8:
			v.rotation=Vector3(.13,step*PI/4.,-.20)
			for rotation1 in [0.,.64,1.57,-2.41]:
				v.model.turret.rotation.y=rotation1
				for zone in 3:
					var ref=v.model.turret if zone==1 else v.model.get_node("RunningGear")
					var start=[Vector3(0,1.12,8),Vector3(-10,.47,.12),Vector3(6,.5,0)][zone]
					var end=[Vector3(0,1.12,-8),Vector3(10,.47,.12),Vector3(0,.5,0)][zone]
					var a=ref.to_global(start)
					var b=ref.to_global(end)
					var hit=v.surface(a,b)
					assert(hit!=null and hit[2]==zone)
					assert(hit[1].is_normalized() and (b-a).dot(hit[1])<0)
					assert(v.intersect(a,b).distance_to(hit[0])<.001)
					var long_probe=v.surface(a+(a-b)*15.,b)
					assert(long_probe!=null and hit[0].distance_to(long_probe[0])<.001)
					n+=1
				assert(v.surface(v.to_global(Vector3(-9,3.9,0)),v.to_global(Vector3(9,3.9,0)))==null)
		v.free()
	var outcomes={}
	for i in range(0,101):
		for game_rating in [.6,.9,1.3]:
			var normal=Vector3.UP.rotated(Vector3.RIGHT,i*PI/200.)
			var a=CONTACT.grade(normal,Vector3.DOWN,0,90.,game_rating,1.)
			var b=CONTACT.grade(normal,Vector3.DOWN,0,90.,game_rating,1.)
			assert(a==b)
			outcomes[a]=true
	assert(outcomes.size()==4)
	print("PASS ",n," region checks + long sweeps, 192 clear probes, 303 deterministic grades, all four outcomes")

func run():
	geometry()
	seed(19450114)
	var g=Fixture.new()
	root.add_child(g)
	g.checking=true
	g.set_process(false)
	g.set_process_input(false)
	g.mission=3
	g.east=true
	g.large=true
	g.hard=false
	g.prepare(false)
	g.mode="play"
	g.blackout=0.
	g.radio_time=0.
	g.grade.set_shader_parameter("blackout",0.)
	var other=g.units[4]
	var rear=g.units[5]
	other.configure(3)
	other.position=g.field.pos(0.,466.)
	rear.position=g.field.pos(0.,452.)
	other.yaw=PI
	other.ground(g.field,.016,true)
	rear.ground(g.field,.016,true)
	var start=g.hero.position+Vector3.UP*1.45
	var finish=rear.position+Vector3.UP*1.45
	var close=g.trace(start,finish,g.hero,false)
	assert(close[1]==other and close[2]!=null)
	var wall=AABB(start.lerp(finish,.30)-Vector3.ONE,Vector3.ONE*2)
	g.sector_bounds.push_back(wall)
	g.sector_blocks.push_back([wall])
	var blocked=g.trace(start,finish,g.hero,false)
	assert(blocked[1]==null and blocked[2]==null and blocked[0].distance_to(start)<close[0].distance_to(start))
	g.sector_bounds.pop_back()
	g.sector_blocks.pop_back()
	g.change_zoom(1)
	for i in 10:
		var vec=other.position+Vector3.UP*1.42-g.camera_origin()
		g.aim_yaw=atan2(-vec.x,-vec.z)
		g.aim_el=atan2(vec.y,Vector2(vec.x,vec.z).length())
		g.aim_camera(.12)
	assert(g.seen_vehicle==other)
	g.fire_player()
	for i in 30:
		if g.missiles.is_empty():break
		g.process_shells(1./60.)
	assert(g.missiles.is_empty() and g.hits==1 and g.report_timer>0. and g.hit_tally[g.report.grade]==1)
	assert(g.report.type==3 and rear.hp==rear.max_hp)
	print("PASS nearest contact, occlusion, projectile, report ",g.report)
	if DisplayServer.get_name()!="headless":
		g.ui.queue_redraw()
		for i in 6:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../checks/contact14.png")
		g.finish_battle(false,"演示结束")
		g.ui.queue_redraw()
		for i in 3:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../checks/summary14.png")
	g.loaded=false
	for p in g.sound.get_children():
		if p is AudioStreamPlayer:p.stop()
	g.queue_free()
	await create_timer(.35).timeout
	quit()
