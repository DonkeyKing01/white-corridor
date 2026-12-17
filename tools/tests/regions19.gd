extends "menus18.gd"
func run():
	out_dir="res://../build/preview-1.9"
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.detail=2
	g.apply_settings()
	g.checking=true
	seed(195099)
	for id in [4,5,6]:
		g.tour_side=[3,4,0][id-4]
		g.tour_pick=[18,9,1][id-4]
		g.tour_paint=[2,1,0][id-4]
		home("战役模式")
		assert(g.mode=="chapter" and g.choices().size()==7)
		g.cursor=2
		assert(g.arena==id and g.arena_loaded==id)
		g.title_camera()
		var prefix=g.field.DIRS[id-4]
		await snap(prefix+"-chapter")
		g.choose(0)
		g.radio_time=0.
		assert(g.campaign and g.skirmish and g.arena_loaded==id)
		assert(g.field.weather.get_child_count()==0)
		assert(g.ops.locations.size()==4)
		for a in g.field.hubs:
			var p=g.field.pos(a.x,a.y)
			assert(not g.grid.is_point_solid(g.open_cell(p)))
			for b in g.field.hubs:
				if b==a:continue
				assert(g.path(p,g.field.pos(b.x,b.y)).size()>=2)
		for i in 66:g.simulation(.05,1.,0.,false,false,false)
		await snap(prefix)
		g.show_map=true
		await snap(prefix+"-map")
		g.show_map=false
		g.hide_ui=true
		if id!=5:assert(g.field.landmark_position!=Vector3.ZERO)
		for j in [0,1,2,3]:
			var target=g.ops.locations[j]
			var eye=target+Vector3(34.,32.,68.)
			if id!=5 and j==1:
				target=g.field.landmark_position+Vector3.UP*7.
				eye=target+Vector3(19.,1.,32.)
			elif id==5 and j==0:
				eye=g.field.pos(3.,374.)+Vector3.UP*19.
				target=g.field.pos(-150.,221.)
			elif id==4 and j==3:
				eye=g.field.pos(249.,54.)+Vector3.UP*13.
				target=g.field.pos(172.,-115.)
			g.camera.position=eye
			g.camera.fov=52.
			g.camera.look_at(target)
			await snap(prefix+"-vista-"+str(j))
		g.hide_ui=false
		print("REGION19 ",id," world ",g.field.get_child_count()," houses ",g.field.houses.size()," obstacles ",g.field.blocks.size()," trees ",g.field.tree_points.size())
		g.open_menu()
	home("自由作战")
	assert(g.mode=="deploy" and g.choices().size()==15)
	for choice in [4,5,6,0,1,2,3,4]:
		g.arena=choice
		g.refresh_team()
		assert(g.arena_loaded==choice)
		assert(g.field.weather.get_child_count()==int(choice<4))
		await process_frame
	g.cursor=1
	await snap("deploy")
	launch_free()
	assert(g.arena_loaded==4 and not g.campaign)
	g.open_menu()
	assert(g.mode=="menu" and g.choices()==HOME)
	assert(g.field.weather.get_child_count()==int(g.arena_loaded<4))
	print("PASS regions19")
	g.shutdown()
