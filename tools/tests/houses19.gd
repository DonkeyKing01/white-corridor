extends SceneTree
## Optional native snapshots in checks/houses19_*.png via -- pictures.
func _initialize():
	run.call_deferred()

func run():
	var field=load("res://field.gd").new()
	root.add_child(field)
	field.add_child(field.weather)
	field.add_child(field.fences)
	var n=FastNoiseLite.new()
	n.seed=104
	n.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency=.038
	n.fractal_octaves=5
	n.fractal_gain=.57
	var img=n.get_seamless_image(512,512,false,false,.23)
	img.generate_mipmaps()
	field.grain=ImageTexture.create_from_image(img)
	field.lighting()
	var stamp=Time.get_ticks_usec()
	var meshes=preload("res://climate_houses.gd").new().build(field.grain)
	var elapsed=(Time.get_ticks_usec()-stamp)/1000.
	for id in meshes:
		var bounds=meshes[id].get_aabb()
		print(id," ",bounds," triangles ",int(meshes[id].surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3))
		if bounds.position.y>-1.5 or bounds.end.y<.95 or not meshes[id].surface_get_material(0):
			quit(1)
			return
	print("houses19 ",meshes.size()," meshes in ",elapsed,"ms")
	if not "pictures" in OS.get_cmdline_user_args():
		quit(0 if meshes.size()==14 else 1)
		return
	field.sun.look_at(-Vector3(-.72,.89,.42))
	field.sun.light_color=Color("#ffefce")
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.fov=48.
	var ground=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(600,600)
	ground.material_override=StandardMaterial3D.new()
	ground.material_override.albedo_color=Color("#ae9670")
	root.add_child(ground)
	var node=MeshInstance3D.new()
	root.add_child(node)
	for id in meshes:
		node.mesh=meshes[id]
		var bounds=node.mesh.get_aabb()
		var h=bounds.end.y
		var r=max(h,bounds.size.x*.84)
		var mid=Vector3(0,h*.45,0)
		camera.position=mid+Vector3(.79,.275,1.29)*r
		camera.look_at(mid)
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../checks/houses19_"+id+".png")
	quit()

