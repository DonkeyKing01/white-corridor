extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var scene := Node3D.new()
	root.add_child(scene)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.position = Vector3(1,4,22)
	cam.look_at(Vector3(0,3,0))
	cam.fov = 39.
	var field = load("res://field.gd").new()
	scene.add_child(field)
	field.add_child(field.weather)
	var grain := FastNoiseLite.new()
	grain.frequency = .042
	var image := grain.get_seamless_image(512,512)
	image.generate_mipmaps()
	field.grain = ImageTexture.create_from_image(image)
	field.lighting()
	var plane := MeshInstance3D.new()
	var m := PlaneMesh.new()
	m.size = Vector2(160.,160.)
	plane.mesh = m
	var terrain := ShaderMaterial.new()
	terrain.shader = preload("res://winter.gdshader")
	terrain.set_shader_parameter("grain",field.grain)
	plane.material_override = terrain
	scene.add_child(plane)
	for i in 4:
		var obj := MeshInstance3D.new()
		var m2 := BoxMesh.new()
		m2.size = Vector3(4,1.8,3.1)
		obj.mesh = m2
		obj.position = Vector3(-9+i*6,.9,-1 if i<2 else -12)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(.26,.27,.22)
		obj.material_override = mat
		scene.add_child(obj)
	var effects = load("res://effects.gd").new()
	scene.add_child(effects)
	effects.fire(Vector3(-9,1.73,0),1.3)
	effects.smoke(Vector3(8,0,-7))
	for i in 90:
		effects._process(.033)
	effects.blast(Vector3(-3,1.8,0),"kill")
	effects.blast(Vector3(4,0,3),"snow")
	effects.blast(Vector3(8,2,5),"shot")
	effects.blast(Vector3(-7,1,8),"hit")
	effects.puff(Vector3(0,.9,11),true)
	effects.puff(Vector3(1,.3,12))
	effects.set_process(false)
	effects._process(.108)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../tools/audio/burst.png")
	for i in 9:
		effects._process(.042)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../tools/audio/after.png")
	for i in 36:
		effects._process(.042)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../tools/audio/smoke.png")
	for i in 300:
		effects._process(.043)
	print("Remaining fire plume particles: ",effects._live.size())
	assert(effects._live.size()<90)
	for i in 12:
		effects.fire(Vector3((i%4)*15.-23.,1.5,-11.-int(i/4)*20.))
	for i in 165:
		effects._process(.048)
	var begin := Time.get_ticks_usec()
	for i in 120:
		effects._process(.016)
	print("13-fire CPU cost ",(Time.get_ticks_usec()-begin)/120000.0,
			" ms per tick / ",effects._visible.size()," visible")
	scene.queue_free()
	await process_frame
	quit()
