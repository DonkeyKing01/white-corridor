extends SceneTree
## Launch through valley_perf.ps1. Production scene, simulation, AI, HUD and
## effects run one 1/30-second tick per rendered frame. No hardware input.
const RNG_SEED := 19441226
const STEP := 1./30.
const WARM := 42
const SAMPLE := 100
var g
var failure := false

# Keep the production main scene and its startup, overriding only interactive
# menu and disk persistence hooks. In particular, never call begin()/resume().
class TestMain extends "res://main.gd":
	func open_menu(): pass
	func load_settings(): pass
	func load_checkpoint(): pass
	func save_settings(): pass
	func write_checkpoint(): pass

func _initialize() -> void:
	_run.call_deferred()


func _percentile(data: Array, fraction: float) -> float:
	data.sort()
	return snappedf(data[ceili(data.size()*fraction)-1],.001)


func _encounter() -> void:
	# Move three existing opponents to fixed points in the opening valley.
	# Keep the order of battle intact. The real AI handles the encounter.
	var points := [Vector2(4,424),Vector2(-19,401),Vector2(28,390)]
	var i := 0
	for u in g.units:
		if not u.enemy:
			continue
		var point: Vector2 = points[i]
		u.position = g.field.pos(point.x,point.y)
		u.last_print = u.position
		u.patrol = u.position
		u.destination = u.position
		u.order = "guard"
		u.role = "sentry"
		u.yaw = PI
		u.route.clear()
		u.next_move = 0.
		u.think_timer = 0.
		u.target = null
		u.ground(g.field,STEP,true)
		i += 1
		if i == points.size():
			break
	g.aim_yaw = -.061
	g.aim_el = -.046
	g.aim_camera(STEP)


func _shots() -> int:
	var shots: int = g.fired
	for u in g.units:
		if u != g.hero:
			shots += u.attack_count
	return shots


func _segment(label: String, battle: bool) -> void:
	var frames := []
	var sim := []
	var draws := []
	var tris := []
	var before := 0
	var z_start := 0.
	var road_limit: float = g.hero.max_speed if "max_speed" in g.hero else 10.8 * 1.27
	if not battle:g.hero.speed=6.0
	for i in WARM+SAMPLE:
		if i == WARM:
			before = _shots()
			z_start = g.hero.position.z
		# A pace controller keeps the camera path comparable across speed changes.
		var gas := 6.0/road_limit if not battle else 0.
		var start := Time.get_ticks_usec()
		g.simulation(STEP,gas,0.,battle,battle and i==WARM+14,false)
		var cpu := Time.get_ticks_usec()-start
		g.frames += 1
		g.flash = move_toward(g.flash,0.,STEP*2.43)
		g.shake = move_toward(g.shake,0.,STEP*3.17)
		g.grade.set_shader_parameter("flash",g.flash)
		g.grade.set_shader_parameter("damage",minf(1.,g.under_fire*.64))
		g.sound.update(STEP,absf(g.hero.speed)/10.8,false,0.)
		g.ui.queue_redraw()
		await process_frame
		if i >= WARM:
			frames.append((Time.get_ticks_usec()-start)*.001)
			sim.append(cpu*.001)
			draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			tris.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var result := {
		"phase":label, "frames":SAMPLE, "warmup":WARM, "step_hz":30,
		"frame_ms_p50":_percentile(frames,.5), "frame_ms_p95":_percentile(frames,.95),
		"simulation_ms_p50":_percentile(sim,.5), "simulation_ms_p95":_percentile(sim,.95),
		"draws_p50":_percentile(draws,.5), "draws_p95":_percentile(draws,.95),
		"primitives_p50":_percentile(tris,.5), "primitives_p95":_percentile(tris,.95),
		"z_start":snappedf(z_start,.01), "z_end":snappedf(g.hero.position.z,.01),
		"shots":_shots()-before,"vehicles":g.units.size(),"seed":RNG_SEED
	}
	if g.mode!="play" or result.draws_p50<=0 or (battle and result.shots<2) or (not battle and absf(z_start-g.hero.position.z)<8.):
		failure = true
		push_error("Invalid segment: "+label)
	print("VALLEY_PERF ",JSON.stringify(result))


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	seed(RNG_SEED)
	g = TestMain.new()
	root.add_child(g)
	g.checking = true
	g.set_process(false)
	g.set_process_input(false)
	Engine.max_fps = 0
	g.detail = 0 if OS.get_cmdline_user_args().has("smooth") else 1
	g.hard = false
	g.mission = 0
	if OS.get_cmdline_user_args().has("east"):
		g.east=true
		g.mission=3
	g.defense = false
	g.large = true
	g.prepare(false)
	g.apply_settings()
	g.mode = "play"
	g.blackout = 0.
	g.grade.set_shader_parameter("blackout",0.)
	g.aim_camera(STEP)
	if "_rng" in g.fx:
		g.fx._rng.seed = RNG_SEED
	seed(RNG_SEED)
	await process_frame
	print("VALLEY_DEVICE ",RenderingServer.get_video_adapter_name()," render=",root.size," scale=",root.scaling_3d_scale)
	if root.size != Vector2i(1280,720):
		failure = true
		push_error("Benchmark requires 1280x720 output")
	await _segment("convoy",false)
	_encounter()
	await _segment("contact",true)
	g.loaded = false
	for p in g.sound.get_children():
		if p is AudioStreamPlayer:p.stop()
	await process_frame
	g.queue_free()
	# The dummy sound driver drains in real time, despite --fixed-fps.
	var until := Time.get_ticks_msec()+280
	while Time.get_ticks_msec()<until:
		await process_frame
		OS.delay_msec(15)
	quit(1 if failure else 0)
