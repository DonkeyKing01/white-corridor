extends SceneTree
# Offline import step. This avoids runtime procedural building construction.
func _initialize() -> void:
	var base: String = get_script().resource_path.get_base_dir()
	for name in DirAccess.get_files_at(base):
		if not name.ends_with(".raw"):
			continue
		var file := FileAccess.open(base.path_join(name), FileAccess.READ)
		var n := file.get_32()
		var ni := file.get_32()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(12*n).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(12*n).to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(8*n).to_vector2_array()
		arrays[Mesh.ARRAY_COLOR] = file.get_buffer(16*n).to_color_array()
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer(4*ni).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var path := base.path_join("../../game/village/"+name.get_basename()+".res").simplify_path()
		print(path," -> ", ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS))
	quit()
