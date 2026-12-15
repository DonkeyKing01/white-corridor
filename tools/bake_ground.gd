extends SceneTree
func _initialize():
	var field=preload("res://field.gd").new()
	var ground=field.make_ground_mesh()
	var err=ResourceSaver.save(ground,"res://terrain.res",ResourceSaver.FLAG_COMPRESS)
	field.sun.free()
	field.weather.free()
	field.free()
	print("Ground cache status ",err)
	quit(err)
