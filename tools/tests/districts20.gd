extends SceneTree
## Off-screen game views for a visual check of each changed district.
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass

const OUT="res://../checks/v20/districts"
const VIEWS={
	0:[Vector3(-7,5,321),Vector3(27,18,63)],
	1:[Vector3(26,7,373),Vector3(-37,13,63)],
	2:[Vector3(-6,8,386),Vector3(-46,17,59)],
	3:[Vector3(-24,6,356),Vector3(33,8,76)],
	4:[Vector3(0,3,396),Vector3(7,14,67)],
	6:[Vector3(0,4,390),Vector3(0,13,66)]
}

func _initialize():run.call_deferred()

func run():
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var g=Fixture.new()
	root.add_child(g)
	g.set_process_input(false)
	g.set_process(false)
	g.checking=true
	g.hide_ui=true
	g.ui.visible=false
	g.grade.set_shader_parameter("blackout",0.)
	g.mode="play"
	g.large=true
	g.skirmish=true
	g.roster_seed=744
	for arena in VIEWS:
		g.arena=arena
		g.east=g.arena==1
		g.prepare()
		await process_frame
		var p=VIEWS[arena][0]
		var target=g.field.pos(p.x,p.z)+Vector3.UP*p.y
		g.camera.position=target+VIEWS[arena][1]
		g.camera.fov=50.
		g.camera.look_at(target)
		g.field.weather.position=g.camera.position+Vector3.UP*4.
		for i in 9:await process_frame
		await RenderingServer.frame_post_draw
		var shot=root.get_texture().get_image()
		var err=shot.save_png(OUT.path_join("arena%d.png"%arena))
		assert(err==OK)
		print("VIEW ",arena," ",g.MAPS[arena]," ",shot.get_size())
	g.shutdown()
