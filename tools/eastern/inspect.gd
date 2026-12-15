extends SceneTree
func _initialize():
	call_deferred("go")
func go():
	var t=Time.get_ticks_msec()
	var field=preload("res://eastern.gd").new()
	root.add_child(field)
	field.setup()
	print("Time ",Time.get_ticks_msec()-t,"ms, houses ",field.houses.size()," blocks ",field.blocks.size()," wood points ",field.tree_points.size()," nodes ",field.get_child_count())
	for center in field.SITES_XZ:
		var margin=INF
		for box in field.blocks:
			var p=Vector2(clampf(center.x,box.position.x,box.end.x),clampf(center.y,box.position.z,box.end.z))
			margin=minf(margin,center.distance_to(p))
		print("Objective ", center," height ",field.h(center.x,center.y)," clearance ",margin)
		assert(margin>=30.)
	var route_margin=INF
	var slope=0.
	var err=0.
	var distance=0.
	for line in field.lanes():
		for i in range(1,line.size()):
			var a=line[i-1]
			var b=line[i]
			var count=ceili(a.distance_to(b))
			distance+=a.distance_to(b)
			for j in count:
				var q=a.lerp(b,float(j)/count)
				if absf(q.x)>480. or absf(q.y)>620.:continue
				err=maxf(err,field.lane_distance(q.x,q.y))
				var grad=Vector2(field.h(q.x+.5,q.y)-field.h(q.x-.5,q.y),field.h(q.x,q.y+.5)-field.h(q.x,q.y-.5))
				slope=maxf(slope,grad.length())
				for box in field.blocks:
					var p=Vector2(clampf(q.x,box.position.x,box.end.x),clampf(q.y,box.position.z,box.end.z))
					route_margin=minf(route_margin,p.distance_to(q))
	for landmark in [Vector2(-227,196),Vector2(-161,-463),Vector2(272,186),Vector2(293,201)]:
		var has_collision=false
		for box in field.blocks:
			if box.has_point(field.pos(landmark.x,landmark.y)):has_collision=true
		print("Landmark ",landmark," collision ",has_collision)
		assert(has_collision)
	print("Min lane clearance ",route_margin," max slope ",slope," max error ",err," road length ",distance)
	assert(route_margin>8.)
	assert(err<.5)
	var nav=AStarGrid2D.new()
	nav.region=Rect2i(-160,-206,321,413)
	nav.cell_size=Vector2(3.,3.)
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for box in field.blocks:
		var r=Rect2(box.position.x,box.position.z,box.size.x,box.size.z).grow(2.36)
		for x in range(floori(r.position.x/3.),ceili(r.end.x/3.)+1):
			for z in range(floori(r.position.y/3.),ceili(r.end.y/3.)+1):
				if nav.is_in_bounds(x,z) and r.has_point(Vector2(x,z)*3.):nav.set_point_solid(Vector2i(x,z))
	var ok=0
	for j in field.SITES_XZ.size():
		for k in range(j):
			var a=Vector2i((field.SITES_XZ[j]/3.).round())
			var b=Vector2i((field.SITES_XZ[k]/3.).round())
			var route=nav.get_id_path(a,b,false)
			if not route.is_empty() and route.back()==b:ok+=1
	print("A* interconnected pairs ",ok)
	assert(ok==10)
	if DisplayServer.get_name()=="headless":
		quit()
		return
	var cam=Camera3D.new()
	field.add_child(cam)
	var views=[
		[Vector3(0,6,534),Vector3(-16,5,381),59],
		[Vector3(-186,6,251),Vector3(-227,9,196),56],
		[Vector3(226,6,197),Vector3(272,3,158),56],
		[Vector3(33,5,31),Vector3(45,3,-42),57],
		[Vector3(-83,7,-398),Vector3(-142,13,-477),57],
		[Vector3(-47,17,25),Vector3(32,2,-32),55],
		[Vector3(-181,6,253),Vector3(-227,8,196),51],
		[Vector3(38,6,33),Vector3(42,4,-30),59]
	]
	field.weather.visible=false
	var i=0
	for view in views:
		field.dusk(i>=6)
		var c=view[0]
		var target=view[1]
		cam.position=field.pos(c.x,c.z)+Vector3.UP*c.y
		cam.look_at(field.pos(target.x,target.z)+Vector3.UP*target.y)
		cam.fov=view[2]
		for j in 9:await process_frame
		var samples=[]
		var last=Time.get_ticks_usec()
		for j in 12:
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			samples.append((now-last)/1000.)
			last=now
		samples.sort()
		print("view ",i," primitives ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," median ",samples[6])
		root.get_texture().get_image().save_png(get_script().resource_path.get_base_dir().path_join("eastern%d.png"%i))
		i+=1
	quit()
