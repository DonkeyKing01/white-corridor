extends SceneTree

const OUT := "res://vehicle/"

func _initialize() -> void:
    var source_dir: String = get_script().resource_path.get_base_dir()
    var serials := OS.get_cmdline_user_args().has("--allied-numbers")
    var variants := OS.get_cmdline_user_args().has("--variants")
    var flint := OS.get_cmdline_user_args().has("--flint")
    var columns := OS.get_cmdline_user_args().has("--columns")
    var escorts := OS.get_cmdline_user_args().has("--escorts")
    var bonus := OS.get_cmdline_user_args().has("--bonus20")
    var liveries := ["slate_", "cedar_", "birch_"]
    if bonus:
        liveries = ["mammoth_", "sprout_", "taiga_"]
    elif escorts:
        liveries = ["rush_", "sand_", "elm_", "moss_", "oak_", "amber_", "fern_"]
    elif columns:
        liveries = ["thorn_", "swift_", "reed_", "dune_", "iris_"]
    elif flint:
        liveries = ["flint_"]
    elif not variants:
        liveries.append_array(["olive_", "winter_"])
    for livery in liveries:
        for part in ["hull", "turret", "gun"]:
            if escorts:
                if livery == "fern_" and part != "hull":
                    continue
                if livery != "fern_" and part != "turret" and not (livery == "amber_" and part == "hull"):
                    continue
            if serials and (livery != "olive_" or part == "gun"):
                continue
            var name_: String = livery + part
            # Each LOD is a complete set with matching material and motion channels.
            var arr := read_arrays(source_dir.path_join(name_ + ".raw"))
            var levels := {}
            for level in [1,2]:
                var low := read_arrays(source_dir.path_join(name_ + "_lod%d.raw" % level))
                var offset: int = arr[Mesh.ARRAY_VERTEX].size()
                for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
                    arr[slot].append_array(low[slot])
                var indices: PackedInt32Array = low[Mesh.ARRAY_INDEX]
                for j in indices.size():
                    indices[j] += offset
                levels[.030 if level == 1 else .096] = indices
            print(name_, " triangles ",arr[Mesh.ARRAY_INDEX].size()/3, " ",levels[.030].size()/3," ", levels[.096].size()/3)
            var mesh := ArrayMesh.new()
            mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], levels)
            if mesh.get_surface_count() != 1 or ResourceSaver.save(mesh, OUT + name_ + ".res", ResourceSaver.FLAG_COMPRESS) != OK:
                quit(1)
                return
            print("Saved %s" % name_)
    if serials or variants or flint or columns or escorts or bonus:
        quit()
        return
    var raw := FileAccess.get_file_as_bytes(source_dir.path_join("weather.raw"))
    var im := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBA8, raw)
    im.generate_mipmaps()
    var tex := ImageTexture.create_from_image(im)
    ResourceSaver.save(tex, OUT + "patina.res", ResourceSaver.FLAG_COMPRESS)
    quit()


func read_arrays(path: String) -> Array:
    var f := FileAccess.open(path, FileAccess.READ)
    var n := f.get_32()
    var faces := f.get_32()
    var arr := []
    arr.resize(Mesh.ARRAY_MAX)
    arr[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
    arr[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
    arr[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
    arr[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
    arr[Mesh.ARRAY_TEX_UV2] = f.get_buffer(n * 8).to_vector2_array()
    arr[Mesh.ARRAY_INDEX] = f.get_buffer(faces * 4).to_int32_array()
    return arr
