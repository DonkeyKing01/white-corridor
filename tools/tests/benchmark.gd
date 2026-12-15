extends SceneTree
var g
func _initialize():run.call_deferred()
func sample(label):
	var samples=[]
	for i in 126:
		g.ui.queue_redraw()
		var p=Time.get_ticks_usec()
		await process_frame
		if i>=26:samples.append((Time.get_ticks_usec()-p)*.001)
	samples.sort()
	print("TEST ",label," median ",snappedf(samples[50],.01)," ms  p95 ",snappedf(samples[94],.01)," ms  draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.detail=1
	g.hard=false
	g.apply_settings()
	g.set_process(false)
	g.blackout=0.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	seed(1944)
	g.begin()
	g.blackout=0.
	for i in 33:g.simulation(.03,0,0,true,false,false)
	g.aim_camera(.01)
	g.fx.set_process(false)
	print("BENCH device=",RenderingServer.get_video_adapter_name()," viewport=",root.size)
	await sample("road")
	g.show_map=true
	await sample("map")
	g.show_map=false
	g.change_zoom(1)
	g.aim_camera(.01)
	await sample("zoom")
	g.queue_free()
	await create_timer(.3).timeout
	quit()
