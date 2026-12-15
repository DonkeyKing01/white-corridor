extends "valley_perf.gd"
# Fixed camera and repeatable game-space events. No input, saves or mouse capture.
# Native draws on measured frames. Advance the simulation between captures in batches.
const SAMPLES=270
var steps=0
var fx_cost=[]
var sim_cost=[]
var max_nodes=0
func tick_once():
	var start=Time.get_ticks_usec()
	g.simulation(STEP,0.,0.,true,false,false)
	var stop=Time.get_ticks_usec()
	g.fx._process(STEP)
	var done=Time.get_ticks_usec()
	if steps%900==0:print("SOAK_CLOCK ",steps/30,"s ",g.fx._live.size()," active ",get_node_count()," nodes")
	g.shake=maxf(0.,g.shake-STEP*3.17)
	g.flash=maxf(0.,g.flash-STEP*2.43)
	g.sound.update(STEP,0.,false,0.)
	steps+=1
	sim_cost.append((stop-start)*.001)
	fx_cost.append((done-stop)*.001)

func window(id):
	var frames=[]
	var draws=[]
	var active=[]
	sim_cost.clear()
	fx_cost.clear()
	for i in SAMPLES:
		var start=Time.get_ticks_usec()
		tick_once()
		g.ui.queue_redraw()
		await process_frame
		frames.append((Time.get_ticks_usec()-start)*.001)
		draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		active.append(g.fx._live.size())
	var r={"window":id,"steps":steps,"fires":g.fx._flames.size(),"nodes":get_node_count(),
		"stat_mb":snappedf(OS.get_static_memory_usage()/1048576.,.01),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"vram_mb":snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.,.01),
		"active":_percentile(active,.5),"draws":_percentile(draws,.5),
		"frame50":_percentile(frames,.5),"frame95":_percentile(frames,.95),"frame99":_percentile(frames,.99),
		"sim95":_percentile(sim_cost,.95),"fx50":_percentile(fx_cost,.5),"fx95":_percentile(fx_cost,.95)}
	print("SOAK17 ",JSON.stringify(r))
	assert(g.mode=="play" and r.draws>0)
	if id==2:max_nodes=get_node_count()
	elif id>2:assert(get_node_count()<=max_nodes+4)

func _run():
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	seed(RNG_SEED)
	g=TestMain.new()
	root.add_child(g)
	g.checking=true
	g.set_process(false)
	g.set_process_input(false)
	Engine.max_fps=0
	g.detail=1
	g.east=true
	g.mission=3
	g.large=true
	g.prepare()
	g.apply_settings()
	g.mode="play"
	g.grade.set_shader_parameter("blackout",0.)
	g.fx._rng.seed=RNG_SEED
	g.fx.set_process(false)
	g.aim_yaw=.02
	g.aim_el=-.068
	g.aim_camera(.1)
	print("SOAK_GPU ",RenderingServer.get_video_adapter_name()," ",root.size)
	# Same visual roster in both builds, with identical stationary sentries.
	for i in range(4,g.units.size()):
		var u=g.units[i]
		if u.profile==6:u.configure(2)
		u.order="guard"
		u.role="sentry"
		u.destination=u.position
		u.patrol=u.position
		u.line=false
		u.target=null
	g.ops.issue(2)
	await process_frame
	for i in 120:
		tick_once()
		g.ui.queue_redraw()
		await process_frame
	await window(0)
	# Fourteen actual wrecks created in waves. Three are visible.
	for group in 2:
		for i in 7:
			var n=group*7+i
			var u=g.units[4+n]
			if n in [0,1,7]:u.position=g.field.pos([-24.,21.,-9.][[0,1,7].find(n)],438.-n*9.)
			u.ground(g.field,STEP,true)
			g.eliminate(u,g.hero,true,false)
			for j in 14:
				tick_once()
				await process_frame
		for j in 240:
			tick_once()
			await process_frame
		await window(1+group)
	for group in 2:
		# 27000 simulation ticks total, 15 minutes of additional in-game time.
		for frame in 1350:
			for j in 10:tick_once()
			g.ui.queue_redraw()
			await process_frame
		await window(group+3)
	print("SOAK_DONE ",steps," ticks")
	for p in g.sound.get_children():
		if p is AudioStreamPlayer:p.stop()
	var finish=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<finish:
		await process_frame
		OS.delay_msec(12)
	quit()
