extends SceneTree
## Fixed 30 Hz replay with real AI, object pools, camera, audio scheduler and HUD.
## --fixed-fps 30 --disable-vsync --audio-driver Dummy -- --stable-video 1200 6 2
## Add score-check to enable friendly fire and reconcile both teams each tick.
## Arguments: --stable-video or regular, seconds, arena, repetitions without process restart. No saves or real input.
class Rig extends "res://main.gd":
	var path_us:=0
	var path_count:=0
	var longest:=0
	var path_max:=0
	var path_total:=0
	var path_calls:=0
	var knocks:=0
	var revives:=0
	func load_settings():pass
	func load_checkpoint():pass
	func save_settings():pass
	func write_checkpoint():pass
	func _notification(what):pass
	func path(a,b):
		var t=Time.get_ticks_usec()
		var result=super.path(a,b)
		var usec=Time.get_ticks_usec()-t
		path_us+=usec
		path_total+=usec
		path_count+=1
		path_calls+=1
		longest=maxi(longest,usec)
		path_max=maxi(path_max,usec)
		return result
	func eliminate(victim,source,credited,special):
		knocks+=1
		super.eliminate(victim,source,credited,special)
	func redeploy(u,p:Vector3,heading:float):
		revives+=1
		super.redeploy(u,p,heading)
	func reset_session(seconds,world):
		seed(194403)
		roster_seed=194403
		own_side=2
		enemy_side=1
		manual_enabled=true
		manual_unlimited=true
		manual_own.assign([4,5,21,4,15,4,4,5,4,21,15,4])
		manual_enemy.assign([2,3,17,6,2,19,6,2,17,3,2,6])
		skirmish=true
		campaign=false
		large=true
		arena=world
		east=world==1
		mission=3 if east else 0
		time_limit=seconds
		mode="play"
		prepare()
		blackout=0.
		ended=0.
		aim_camera(.15)
		fx._rng.seed=124
		sound._rng.seed=125
		knocks=0
		revives=0
		path_total=0
		path_calls=0
		path_max=0
		path_us=0
		path_count=0
		longest=0
	func frame(dt):
		var t=Time.get_ticks_usec()
		frames+=1
		shake=move_toward(shake,0.,dt*3.17)
		flash=move_toward(flash,0.,dt*2.43)
		quiet=move_toward(quiet,0.,dt)
		simulation(dt,1. if fmod(time,92.)<51. else -.55,.28 if fmod(time,33.)<5. else -.04,false,true,true,true)
		var elapsed=Time.get_ticks_usec()-t
		var danger=0.
		for u in units:
			if u.enemy and u.alive and u.active and u.watching:danger=maxf(danger,1.-u.distance/230.)
		sound.update(dt,(absf(hero.speed)+absf(hero.turn)*4.)/hero.max_speed,false,danger)
		grade.set_shader_parameter("blackout",0.)
		grade.set_shader_parameter("damage",minf(1.,under_fire*.64)+(.23 if hero.hp<hero.max_hp*.35 else 0.))
		grade.set_shader_parameter("flash",flash*(.38+.62*motion_intensity))
		grade.set_shader_parameter("pressure",flight.pressure*motion_intensity)
		grade.set_shader_parameter("pulse_side",flight.side_pulse*motion_intensity)
		ui.queue_redraw()
		return elapsed
func _initialize():run.call_deferred()
func metrics(a:PackedInt64Array):
	var arr=a.duplicate()
	arr.sort()
	var n=arr.size()
	var sum=0
	var slow=0
	var stall=0
	for v in arr:
		sum+=v
		if v>=33334:slow+=1
		if v>=80000:stall+=1
	return [n,sum/n,arr[n/2],arr[n*95/100],arr[n*99/100],arr[-1],slow,stall]
func run():
	var args=OS.get_cmdline_user_args()
	var secs=int(args[1])
	var world=int(args[2])
	var repeats=int(args[3])
	var audit:=args.has("score-check")
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		DisplayServer.window_set_position(Vector2i(30000,30000))
	AudioServer.set_bus_mute(0,true)
	seed(194403)
	var g=Rig.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.checking=true
	g.hard=true
	g.detail=1 if args.has("regular") else 0
	g.fps_index=1
	g.feedback_mode=1
	g.apply_settings()
	Engine.max_fps=0
	await process_frame
	print("START22 ",ProjectSettings.get_setting("application/config/version")," arena=",world," seconds=",secs," gpu=",RenderingServer.get_video_adapter_name()," size=",root.size," scale=",root.scaling_3d_scale)
	for match_id in repeats:
		g.friendly_fire=audit
		g.reset_session(secs,world)
		if args.has("atlas2048") and DisplayServer.get_name()!="headless":
			RenderingServer.directional_shadow_atlas_set_size(2048,true)
		if g.units.size()!=24:
			push_error("Wrong roster")
			quit(2)
			return
		for i in 12:await process_frame
		var totals=PackedInt64Array()
		var steps=PackedInt64Array()
		var sub=PackedInt64Array()
		var peak=0
		var frame=0
		var ko=0
		var rs=0
		while g.mode=="play" and frame<secs*30+5:
			var start=Time.get_ticks_usec()
			var cpu=g.frame(1./30.)
			if audit:
				var op=g.ops
				for j in 2:
					var total=op.destroyed_value[j]+op.capture_points[j]+op.hold_points[j]-op.penalties[j]
					if op.score[j]!=total or op.loss_value[j]!=op.destroyed_value[1-j]+op.penalties[j] or op.capture_points[j]>100 or op.hold_points[j]>20*floori((g.time+0.000001)/10.):
						push_error("Ledger mismatch %s at %.3f s"%[str(op.score),g.time])
						quit(3)
						return
				if op.eliminations[0]!=g.kills+op.friendly_kills:
					push_error("Player/AI kill count mismatch")
					quit(3)
					return
			await process_frame
			var duration=Time.get_ticks_usec()-start
			frame+=1
			if frame>60:
				totals.append(duration)
				steps.append(cpu)
				sub.append(duration)
			if duration>=80000 or cpu>15000 or g.longest>7500:
				print("SLOW22 ",match_id," ",frame," wall=",duration," sim=",cpu," paths=",g.path_count," astar=",g.path_us," maxpath=",g.longest," KO=",g.knocks-ko," spawn=",g.revives-rs," fx=",g.fx._live.size())
			g.path_count=0
			g.path_us=0
			g.longest=0
			ko=g.knocks
			rs=g.revives
			peak=maxi(peak,g.fx._live.size())
			if frame%900==0:
				print("SAMPLE22 ",match_id," ",frame/30," mem=",OS.get_static_memory_usage()/1024," nodes=",get_node_count()," objects=",int(Performance.get_monitor(Performance.OBJECT_COUNT))," nav=",g.nav_heights.size()," ko=",ko," spawn=",rs," peakfx=",peak," frame=",metrics(sub))
				sub.clear()
		if audit:
			var o=g.ops
			print("SCORE23 frames=",frame," kills=",o.eliminations," value=",o.destroyed_value," losses=",o.loss_value," captures=",o.capture_points," held=",o.hold_points," penalties=",o.penalties)
		print("FINISH22 match=",match_id," frame=",metrics(totals)," sim=",metrics(steps)," paths=",g.path_calls," path_us=",g.path_total," longest=",g.path_max," score=",g.ops.score," ko=",ko," spawn=",rs," result=",g.mode," t=",g.time)
		if g.mode not in ["win","loss","draw"] or g.units.size()!=24:
			push_error("Invalid result")
			quit(1)
			return
		for i in 6:await process_frame
	print("PASS22")
	g.shutdown()
