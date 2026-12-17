extends SceneTree
class SceneUnderTest extends "res://main.gd":
	func _notification(w):pass
	func load_settings():pass
	func load_checkpoint():pass
	func save_settings():pass
	func write_checkpoint():pass
func _initialize():run.call_deferred()
func run():
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	AudioServer.set_bus_mute(0,true)
	var g=SceneUnderTest.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.checking=true
	g.detail=0
	g.apply_settings()
	Engine.max_fps=0
	for world in [6,0,5]:
		g.arena=world
		g.large=true
		g.skirmish=true
		g.roster_seed=194403
		g.mode="play"
		g.prepare(false)
		g.blackout=0.
		g.grade.set_shader_parameter("blackout",0.)
		g.aim_camera(.1)
		g.ui.queue_redraw()
		var objects=g.field.find_children("*","MultiMeshInstance3D",true,false)
		for factor in [2048,1024,512,2048]:
			RenderingServer.directional_shadow_atlas_set_size(factor,true)
			for i in 16:await process_frame
			var frames=PackedInt64Array()
			for i in 64:
				var t=Time.get_ticks_usec()
				await process_frame
				frames.append(Time.get_ticks_usec()-t)
			frames.sort()
			print("PROBE22 ",world," factor=",factor," p50=",frames[32]," p95=",frames[60]," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," items=",objects.size())
	g.shutdown()
