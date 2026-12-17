extends SceneTree
## Draw the same scene against either project. Use -- --stable-video --frames=ABSOLUTE_DIR.
## --headless checks transitions without reading the framebuffer.
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _input(_e):pass
	func _process(_dt):pass

var g
var folder=""
var headless=DisplayServer.get_name()=="headless"
var failed=false

func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):folder=arg.trim_prefix("--frames=")
	if not headless:
		if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
			push_error("Give --frames=ABSOLUTE_DIR for the frame comparison")
			quit(1)
			return
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		DisplayServer.window_set_position(Vector2i(30000,30000))
	run.call_deferred()

func frame(label):
	g.aim_camera(.2)
	g.ui.queue_redraw()
	for i in 3:await process_frame
	if not headless:
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		if image.save_png(folder.path_join(label+".png"))!=OK:
			push_error(label)
			failed=true
	print("FRAME22 ",label)

func run():
	seed(220506)
	g=Fixture.new()
	root.add_child(g)
	g.checking=true
	g.set_process(false)
	g.set_process_input(false)
	g.skirmish=true
	g.large=true
	g.own_side=1
	g.enemy_side=2
	g.manual_enabled=true
	g.manual_unlimited=true
	g.manual_own.resize(12)
	g.manual_enemy.resize(12)
	g.manual_own.fill(2)
	g.manual_enemy.fill(4)
	g.mission=0
	g.arena=0
	g.mode="play"
	g.prepare()
	g.blackout=0.
	g.grade.set_shader_parameter("blackout",0.)
	g.radio_time=0.
	for u in g.units:
		if u.enemy:
			u.spotted=1.
			u.last_seen=u.position
	await frame("driver")
	g.change_zoom(1)
	await frame("scope")
	g.hard=true
	g.change_zoom(2)
	await frame("veteran")
	g.show_map=true
	await frame("map_live")
	g.ops.selected=1
	g.ops.owner[0]=1
	g.ops.owned[0]=true
	g.ops.control[0]=8.
	g.ops.score[0]=2
	g.hard=false
	await frame("map_paused")
	g.show_map=false
	await frame("scope_return")
	g.hide_ui=true
	await frame("hidden")
	if failed:quit(1)
	else:g.shutdown()
