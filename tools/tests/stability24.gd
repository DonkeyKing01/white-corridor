extends SceneTree
## Full frame replay. Uses the main process, UI, sound and effects without player saves.
## --fixed-fps 30 --disable-vsync -- valley ferry sample     (180 frames/map after warmup)
## --rendering-method mobile -- --stable-video valley realtime   (real time, Intel launcher flags)
## --headless --fixed-fps 30 -- valley ferry rally classic east
## All reported frame times are in microseconds. Headless timings exclude rendering.
class TestGame extends "res://main.gd":
	var pace=0
	var totals=PackedInt64Array()
	var max_step=0
	var max_path=0
	var last=0
	var stalls=0
	var eliminations=0
	var skip_loop=false
	func load_settings():pass
	func load_checkpoint():pass
	func save_settings():pass
	func write_checkpoint():pass
	func _notification(what):pass
	func begin():
		prepare()
		mode="play"
		blackout=0.
		cursor=0
		ended=0.
		aim_camera(.15)
	func path(a,b):
		var t=Time.get_ticks_usec()
		var r=super.path(a,b)
		max_path=maxi(max_path,Time.get_ticks_usec()-t)
		return r
	func eliminate(victim,source,credited,special):
		eliminations+=1
		super.eliminate(victim,source,credited,special)
	func simulation(dt,_gas,_steer,_brake,_trigger,_repair,_emergency=false):
		var moving= fmod(time,92.)<51.
		var turn=.28 if fmod(time,33.)<5. else -.04
		var t=Time.get_ticks_usec()
		super.simulation(dt,1. if moving else -.55,turn,false,true,true,true)
		max_step=maxi(max_step,Time.get_ticks_usec()-t)
	func _process(dt):
		if skip_loop or not loaded:return
		var t=Time.get_ticks_usec()
		if last>0:
			var diff=t-last
			totals.append(diff)
			if diff>80000:
				print("STALL t=",snappedf(time,.01)," frame_ms=",diff/1000.," sim_max=",max_step," path_max=",max_path)
				stalls+=1
		last=t
		super._process(dt)
		if time>=pace:
			pace=int(time)+10
			print("AT ",int(time)," wall=",Time.get_ticks_msec()," mode=",mode," KO=",eliminations," fx=",fx._live.size()," nodes=",get_tree().get_node_count()," max_step=",max_step," max_path=",max_path," mem=",OS.get_static_memory_usage()/1048576)
	func report_frames():
		totals.sort()
		var n=totals.size()
		print("STATS frames=",n," p50=",totals[n/2]," p95=",totals[n*95/100]," p99=",totals[n*99/100]," max=",totals[-1]," stalls=",stalls," max_step=",max_step," path=",max_path," end=",mode," t=",time," KO=",eliminations)
		totals.clear()
		pace=0
		max_path=0
		max_step=0
		eliminations=0
		last=0
		stalls=0
func _initialize():
	run.call_deferred()
func run():
	var args=OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		DisplayServer.window_set_position(Vector2i(30000,30000))
	AudioServer.set_bus_mute(0,true)
	seed(194403)
	var g=TestGame.new()
	g.skip_loop=true
	root.add_child(g)
	g.set_process_input(false)
	g.checking=true
	g.hard=true
	g.detail=0 if g.stable_video else 1
	g.fps_index=1 if g.stable_video else 2
	g.feedback_mode=1
	g.apply_settings()
	Engine.max_fps=g.fps_options[g.fps_index] if args.has("realtime") else 0
	await process_frame
	for scene in args:
		if scene not in ["valley","ferry","rally","east","classic","desert"]:continue
		var story=scene in ["rally","ferry"]
		g.tour_side=6
		g.free_setup={"own":2,"enemy":1,"map":0,"budget":1,"profile":-1,"paint":4,"seconds":180}
		g.deployment(story)
		if story:g.chapter=1 if scene=="ferry" else 0
		if scene=="desert":g.arena=4
		if scene=="east":g.arena=1
		g.roster_seed=194403
		g.refresh_team()
		g.skirmish=scene!="classic"
		g.campaign=story
		g.large=true
		g.east=g.arena==1
		g.mission=3 if g.east else 0
		g.begin()
		g.ui.queue_redraw()
		g.fx._rng.seed=124
		g.sound._rng.seed=125
		print("START ",scene," units=",g.units.size()," limit=",g.time_limit," gpu=",RenderingServer.get_video_adapter_name())
		for j in 6:await process_frame
		if args.has("screenshot") and DisplayServer.get_name()!="headless":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../checks/hang24"))
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://../checks/hang24/"+scene+("_eco" if g.stable_video else "_standard")+".png")
		g.skip_loop=false
		if args.has("sample"):
			for j in 65:await process_frame
			g.totals.clear()
			g.stalls=0
			for j in 180:await process_frame
			print("DRAW ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		else:
			while g.mode=="play" and g.time<610.:
				await process_frame
			for j in 75:await process_frame
		g.skip_loop=true
		g.report_frames()
		if not args.has("sample") and g.mode=="play":
			push_error("Timed replay exceeded limit")
			quit(1)
			return
		g.open_menu()
		for j in 9:await process_frame
	print("DONE")
	g.shutdown()
