extends SceneTree
## Native CPU replay, run via perf18.ps1. The engine uses a fixed simulation
## step; wall-clock samples measure processing cost, never display FPS.
const Effects=preload("res://effects.gd")
const BASE_SEED=19450118
const METRICS=["tick","simulation","fx","view","sight","projectiles","objectives","dispatch"]
var g
var failures=0
var hz=20
var seconds=180
var rounds=10
var sample_frames=0
var totals={}
var ticks=0
var results=[]

class Replay extends "res://main.gd":
	var stats={}
	var shot_count=0
	var wreck_count=0
	var sight_checks=0
	func open_menu():pass
	func load_settings():pass
	func load_checkpoint():pass
	func save_settings():pass
	func write_checkpoint():pass

	func aim_camera(dt):
		var start=Time.get_ticks_usec()
		super.aim_camera(dt)
		stats.view=Time.get_ticks_usec()-start

	func clear_view(a,b,src,target):
		var start=Time.get_ticks_usec()
		var result=super.clear_view(a,b,src,target)
		stats.sight+=Time.get_ticks_usec()-start
		sight_checks+=1
		return result

	func process_shells(dt):
		var start=Time.get_ticks_usec()
		super.process_shells(dt)
		stats.projectiles=Time.get_ticks_usec()-start

	func objectives(dt):
		var start=Time.get_ticks_usec()
		super.objectives(dt)
		stats.objectives=Time.get_ticks_usec()-start

	func shoot(u,dir,kind:int=RoundKind.AP):
		shot_count+=1
		super.shoot(u,dir,kind)

	func eliminate(victim,source,credited,special):
		if victim.alive:wreck_count+=1
		super.eliminate(victim,source,credited,special)

func _initialize():
	run.call_deferred()

func check(ok:bool,detail:String):
	if ok:return
	failures+=1
	push_error(detail)

func describe(data:PackedInt64Array):
	data.sort()
	var n=data.size()
	var over=0
	var over_30=0
	for x in data:
		if x>16666:over+=1
		if x>33333:over_30+=1
	return {"p50_us":data[ceili(n*.5)-1],"p95_us":data[ceili(n*.95)-1],
		"p99_us":data[ceili(n*.99)-1],"worst_us":data[-1],"over_16ms":over,"over_33ms":over_30}

func burn_test(timed:bool):
	# Same fixed scene with permanent vs cooling emitters. All resources
	# are freed before a measured battle starts.
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	cam.fov=57.
	var fx=Effects.new()
	root.add_child(fx)
	fx.set_process(false)
	fx._rng.seed=BASE_SEED
	fx.fire(Vector3(0,0,-750),1.38)
	fx._process(.05)
	for i in 12:
		fx.fire(Vector3(9.*(i%4)-14.,0.,-43.-23.*(i/4)),1.,timed)
		fx.fire(Vector3(11.*i,0.,700.),1.,timed)
	var samples=PackedInt64Array()
	var early=0
	var mid=0
	for tick in 2800:
		var start=Time.get_ticks_usec()
		fx._process(.05)
		samples.append(Time.get_ticks_usec()-start)
		if tick in [399,1799,2799]:
			var live=fx._live.size()
			var row={"timed":timed,"second":(tick+1)/20,"sources":fx._flames.size(),
				"particles":live,"cpu":describe(samples.slice(-200))}
			print("BURN18 ",JSON.stringify(row))
			if tick==399:early=live
			if tick==1799:mid=live
	if timed:
		check(early>0 and mid>0 and mid<early,"gradual cooling")
		check(fx._flames.size()==1 and fx._live.is_empty(),"expired wrecks, including sleeping ones")
		for lamp in fx._lamps:check(not lamp.visible,"retired lamp")
		cam.position=Vector3(0,0,-710)
		fx._process(.05)
		check(fx._sprites.visible_instance_count>0,"permanent scenery missing")
	fx.free()
	cam.free()

func distant_test():
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	var fx=Effects.new()
	root.add_child(fx)
	fx.set_process(false)
	fx._rng.seed=BASE_SEED
	for i in 24:fx.fire(Vector3(5.*(i%6)-12.,0.,-221.-57.*(i/6)))
	for fov in [57.,8.5]:
		cam.fov=fov
		var samples=PackedInt64Array()
		for tick in 520:
			var start=Time.get_ticks_usec()
			fx._process(.05)
			if tick>=180:samples.append(Time.get_ticks_usec()-start)
		print("DISTANT18 ",JSON.stringify({"fov":fov,"live":fx._live.size(),"cpu":describe(samples)}))
		check(fx._sprites.visible_instance_count>=24,"distant fires vanished")
	fx.free()
	cam.free()

func run():
	for arg in OS.get_cmdline_user_args():
		var val=arg.get_slice("=",1).to_int() if arg.contains("=") else 0
		match arg.get_slice("=",0):
			"rounds":rounds=val
			"seconds":seconds=val
			"hz":hz=val
			"sample":sample_frames=val
	if OS.get_cmdline_user_args().has("distant"):
		distant_test()
		quit(1 if failures else 0)
		return
	if OS.get_cmdline_user_args().has("burn"):
		burn_test(false)
		burn_test(true)
		print("BURN_DONE failures=",failures)
		quit(1 if failures else 0)
		return
	seed(BASE_SEED)
	g=Replay.new()
	root.add_child(g)
	g.checking=true
	g.set_process(false)
	g.set_process_input(false)
	Engine.max_fps=0
	if not "skirmish" in g:
		push_error("Free mode integration required")
		quit(1)
		return
	# Reserve replay metrics before measuring live memory across restarts.
	var capacity=rounds*(sample_frames if sample_frames>0 else hz*(seconds+3))
	for key in METRICS:
		totals[key]=PackedInt64Array()
		totals[key].resize(capacity)
	for i in rounds:
		await battle(i)
		if failures:break
	if not results.is_empty():
		var report={"rounds":results.size(),"hz":hz,"seconds":seconds,
			"ticks":ticks,"sample_limit":sample_frames,"failures":failures,
			"shots":0,"wrecks":0,"respawns":0,"captures":0,"contested_ticks":0,"max_orphans":0}
		for row in results:
			for key in ["shots","wrecks","respawns","captures","contested_ticks"]:report[key]+=row[key]
			report.max_orphans=maxi(report.max_orphans,row.orphans)
		for key in METRICS:
			totals[key].resize(ticks)
			report[key]=describe(totals[key])
		print("ARENA18_TOTAL ",JSON.stringify(report))
	g.loaded=false
	for p in g.sound.get_children():
		if p is AudioStreamPlayer:p.stop()
	g.queue_free()
	await process_frame
	OS.delay_msec(250)
	quit(1 if failures else 0)

func battle(index:int):
	var dt=1./hz
	var round_seed=BASE_SEED+index*73
	seed(round_seed)
	g.skirmish=true
	var regional=OS.get_cmdline_user_args().has("regions")
	g.arena=[4,5,6][index%3] if regional else [1,0,2,3][index%4]
	g.east=g.arena==1
	g.mission=3 if g.east else 0
	g.large=true
	g.hard=false
	g.defense=false
	g.own_side=[3,4,0][index%3] if regional else 2
	g.enemy_side=[5,0,1][index%3] if regional else 1
	g.budget=2
	g.free_profile=-1
	g.roster_seed=round_seed
	g.time_limit=seconds
	g.shot_count=0
	g.wreck_count=0
	g.sight_checks=0
	g.stats={"sight":0}
	var retired=[]
	if index>0:
		for node in [g.fx,g.flight,g.hero,g.ops]:retired.append(weakref(node))
	var setup=Time.get_ticks_usec()
	g.prepare()
	g.mode="play"
	g.blackout=0.
	g.sound._rng.seed=round_seed
	g.fx._rng.seed=round_seed
	g.fx.set_process(false)
	g.aim_camera(.1)
	var setup_us=Time.get_ticks_usec()-setup
	await process_frame
	await process_frame
	for ref in retired:check(ref.get_ref()==null,"retained previous battle resource")
	var row={"index":index+1,"seed":round_seed,"arena":g.arena,"setup_us":setup_us,"opening_units":g.units.size(),
		"nodes_start":get_node_count(),"objects_start":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"memory_start_kib":OS.get_static_memory_usage()/1024,"peak_fires":0,"peak_live":0,
		"peak_units":g.units.size(),"peak_marks":0,"peak_missiles":0,"peak_nodes":get_node_count(),
		"captures":0,"contested_ticks":0}
	var owners=g.ops.owner.duplicate()
	var timings={}
	for key in METRICS:timings[key]=PackedInt64Array()
	var limit=sample_frames if sample_frames>0 else hz*(seconds+3)
	for frame in limit:
		if g.mode!="play":break
		g.stats={"sight":0,"view":0,"projectiles":0,"objectives":0}
		g.frames+=1
		var begin=Time.get_ticks_usec()
		g.simulation(dt,0.,0.,true,false,false)
		var sim_end=Time.get_ticks_usec()
		g.fx._process(dt)
		var fx_end=Time.get_ticks_usec()
		g.shake=maxf(0.,g.shake-dt*3.17)
		g.flash=maxf(0.,g.flash-dt*2.43)
		g.sound.update(dt,0.,false,0.)
		await process_frame
		var end=Time.get_ticks_usec()
		g.stats.tick=end-begin
		g.stats.simulation=sim_end-begin
		g.stats.fx=fx_end-sim_end
		g.stats.dispatch=end-fx_end
		for key in METRICS:
			timings[key].append(g.stats[key])
			totals[key][ticks]=g.stats[key]
		ticks+=1
		if true in g.ops.contested:row.contested_ticks+=1
		for i in owners.size():
			if owners[i]!=g.ops.owner[i]:
				owners[i]=g.ops.owner[i]
				if owners[i]!=0:row.captures+=1
		row.peak_nodes=maxi(row.peak_nodes,get_node_count())
		row.peak_fires=maxi(row.peak_fires,g.fx._flames.size())
		row.peak_live=maxi(row.peak_live,g.fx._live.size())
		row.peak_units=maxi(row.peak_units,g.units.size())
		row.peak_marks=maxi(row.peak_marks,g.flight.marks._pool.size())
		row.peak_missiles=maxi(row.peak_missiles,g.missiles.size())
	row.frames=timings.tick.size()
	row.elapsed=snappedf(g.time,.01)
	row.mode="draw" if g.ops.draw else g.mode
	row.shots=g.shot_count
	row.wrecks=g.wreck_count
	row.score=g.ops.score.duplicate()
	row.respawns=g.wreck_count-g.ops.respawns.size()
	row.sight_checks=g.sight_checks
	row.nodes_end=get_node_count()
	row.memory_end_kib=OS.get_static_memory_usage()/1024
	row.orphans=int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check(row.frames>0,"no simulation steps")
	check(row.peak_live<=Effects.CAPACITY and row.peak_marks<=48,"unbounded visual pool")
	if not sample_frames:
		check(g.mode in ["win","loss","draw"] and absf(g.time-seconds)<dt*2.,"round did not settle on time")
		check(row.shots>0 and row.score[0]+row.score[1]>0,"no scored exchanges")
		check(row.peak_units==row.opening_units,"roster grew after respawn")
		check(row.captures>0,"zero captured points")
	if row.frames==0:return
	var segment=maxi(1,row.frames/4)
	row.early_tick=describe(timings.tick.slice(0,segment))
	row.late_tick=describe(timings.tick.slice(-segment))
	for key in METRICS:
		row[key]=describe(timings[key])
	results.append(row)
	print("ARENA18 ",JSON.stringify(row))
