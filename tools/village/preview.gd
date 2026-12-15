extends SceneTree
## Optional integration previews. Run this scene tree using --path game.
func _initialize():
	call_deferred("preview")

func preview():
	var field = preload("res://field.gd").new()
	root.add_child(field)
	field.setup()
	var cam := Camera3D.new()
	cam.fov=53
	root.add_child(cam)
	var base: String = get_script().resource_path.get_base_dir()
	var index = 0
	for pair in [
		[Vector3(2,5,-15),Vector3(-20,7,-69)],
		[Vector3(-3,4,-48),Vector3(-25,7,-72)],
		[Vector3(2.,6.,-14.),Vector3(16,4,-27)],
		[Vector3(-7.,5,-46),Vector3(-14,3,-32)],
		[Vector3(14,4,-42),Vector3(25,3,-61)]
	]:
		cam.position=pair[0]
		cam.look_at(pair[1])
		field.weather.global_position=cam.global_position
		for j in range(7):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(base.path_join("test"+str(index)+".png"))
		index+=1
	quit()
