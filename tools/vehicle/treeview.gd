extends SceneTree

func _initialize():
	call_deferred("go")

func go():
	var stage = Node3D.new()
	root.add_child(stage)
	root.size = Vector2i(1440,900)
	var field = load("res://field.gd").new()
	stage.add_child(field)
	var n = FastNoiseLite.new()
	n.seed = 104
	n.frequency = .038
	n.fractal_octaves = 5
	n.fractal_gain = .57
	var img = n.get_seamless_image(512,512,false,false,.23)
	img.generate_mipmaps()
	field.grain = ImageTexture.create_from_image(img)
	field.lighting()
	field.terrain()
	field.weather.free()
	var t = Time.get_ticks_msec()
	field.biome.make(field,field.grain)
	print("time to build specimens ",Time.get_ticks_msec()-t)
	for i in range(5):
		print(i," tris ", field.biome.meshes[i].get_faces().size() / 3)
	field.rng.seed=264412
	field.forest()
	for row in [[0,0,0],[-6,-1,1],[6,-2,3],[12,-2,4],[-16,-21,2],[6,-12,1],[0,-15,0]]:
		field.biome.place(row[2],field.pos(row[0],row[1]),1.19)
	field.biome.compile()
	var grading := ColorRect.new()
	grading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grading.material = ShaderMaterial.new()
	grading.material.shader = load("res://grade.gdshader")
	root.add_child(grading)
	var cam = Camera3D.new()
	cam.fov=47
	stage.add_child(cam)
	var i=0
	for shot in [[Vector3(7,3.92,17),Vector3(1,5,0)],[Vector3(-1,2.76,5),Vector3(0,2.55,0)],[Vector3(-3,4,147),Vector3(0,2,80)],[Vector3(19,5,148),Vector3(36,3,115)]]:
		cam.position=shot[0]
		cam.look_at(shot[1])
		var start=Time.get_ticks_usec()
		for j in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		print("ms/frame ",(Time.get_ticks_usec()-start)/12000.)
		var out_file: String = get_script().resource_path.get_base_dir().path_join("trees%d.png" % i)
		root.get_texture().get_image().save_png(out_file)
		i+=1
	quit()
