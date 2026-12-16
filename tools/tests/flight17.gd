extends SceneTree
class Demo extends "res://main.gd":
	func _init():
		settings_file="user://flight_test_"+str(OS.get_process_id())+".cfg"
	func load_checkpoint():pass
	func write_checkpoint():pass
var game
func _initialize():run.call_deferred()
func run():
	game=Demo.new()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.mode="settings"
	game.choose(6,-1)
	assert(game.tracer_mode==2)
	game.eastern_choice=6
	game.save_settings()
	game.tracer_mode=0
	game.eastern_choice=4
	game.load_settings()
	assert(game.tracer_mode==2 and game.eastern_choice==6)
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(game.settings_file))==OK)
	game.checking=true
	game.east=true
	game.mission=3
	game.eastern_choice=4
	game.large=true
	game.prepare()
	assert(game.flight.mesh.material.get_shader_parameter("tracer_mode")==2)
	game.mode="play"
	game.aim_camera(.1)
	var u=game.hero
	var v=game.units[5]
	v.position=game.field.pos(0.,451.)
	v.yaw=PI
	v.ground(game.field,.1,true)
	var paths={}
	for hz in [30,60,120]:
		for option in 3:
			game.mode="settings"
			game.choose(6)
			game.mode="play"
			assert(game.tracer_mode==option and game.flight.mesh.material.get_shader_parameter("tracer_mode")==option)
			seed(775)
			var point=v.position+Vector3.UP*1.8
			u.cooldown=0.
			u.model.gun.rotation=Vector3.ZERO
			u.model.turret.rotation=Vector3.ZERO
			u.aim(point,2.)
			u.bloom=0.
			v.hp=v.max_hp
			v.trauma=0
			v.clear_alarm()
			v.ready_gear()
			game.fire_player()
			assert(game.missiles.size()==1)
			var bullet=game.missiles[0].node
			assert(bullet.visible==(option!=2))
			if option!=2:assert(bullet.get_instance_shader_parameter("trail_delta")==Vector3.ZERO)
			var path=[]
			for i in hz:
				var last=bullet.position
				game.process_shells(1./hz)
				if game.missiles.is_empty():break
				var segment=bullet.position-last
				if option!=2:assert(bullet.get_instance_shader_parameter("trail_delta").is_equal_approx(segment.limit_length(1.65)))
				path.append(bullet.position)
			assert(game.missiles.is_empty() and game.flight.spare.size()==1 and not bullet.visible)
			assert(game.report.get("type")==6 and game.report.zone==1)
			path.append([game.report.zone,game.report.grade,game.report.distance,game.report.loss])
			if option==0:paths[hz]=path
			else:assert(paths[hz]==path)
			print("FLIGHT ",hz," hz option ",option," resolved ",path.back())
	assert(game.hits==9)
	print("PASS config roundtrip, 9 flights, pool reuse, chamber report, stable per-rate outcomes")
	game.shutdown()
