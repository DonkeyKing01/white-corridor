extends "menus18.gd"
## Fixed step, no frame cap. Measure intervals between rendered gameplay frames,
## excluding map activation and shader warmup. No player config or mouse capture.
func run():
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.checking=true
	g.detail=1
	g.apply_settings()
	Engine.max_fps=0
	seed(4191944)
	g.deployment(false)
	for id in [4,5,6]:
		g.arena=id
		g.own_side=[3,4,0][id-4]
		g.enemy_side=[5,0,1][id-4]
		g.free_profile=-1
		g.budget=2
		g.roster_seed=194401+id
		g.refresh_team()
		launch_free()
		g.grade.set_shader_parameter("blackout",0.)
		assert(g.skirmish and g.arena_loaded==id)
		assert(g.sound._weather==g.sound.CLIMATE_BEDS[id])
		var samples=PackedInt64Array()
		var start=Time.get_ticks_usec()
		for i in 372:
			g.simulation(1./60.,1.,-.04 if id==5 else 0.,false,false,false)
			g.sound.update(1./60.,absf(g.hero.speed)/g.hero.max_speed,false,0.)
			g.ui.queue_redraw()
			await process_frame
			var done=Time.get_ticks_usec()
			if i>=72:samples.append(done-start)
			start=done
		samples.sort()
		print("REGION_FRAME ",id," units ",g.units.size()," frames ",samples.size()," median ",samples[149]," p95 ",samples[284]," p99 ",samples[296]," max ",samples[-1]," us")
		g.deployment(false,true)
	g.open_menu()
	assert(g.sound._weather=="wind")
	print("PASS vulkan19")
	g.shutdown()
