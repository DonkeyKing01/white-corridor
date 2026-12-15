extends SceneTree

const VEHICLE := preload("res://vehicle.gd")
var camera := Camera3D.new()
var model := VEHICLE.new()
var success := true

func _initialize() -> void:
    verify.call_deferred()

func check(ok: bool, reason: String) -> void:
    if not ok:
        push_error(reason)
        success = false

func snapshot(label_: String, target: Vector3, eye: Vector3, fov: float) -> int:
    camera.position = eye
    camera.look_at(target)
    camera.fov = fov
    for frame in 6:
        await process_frame
    await RenderingServer.frame_post_draw
    var count := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
    if not label_.is_empty():
        var pic := root.get_texture().get_image()
        var path: String = get_script().resource_path.get_base_dir().path_join("preview_flint_" + label_ + ".png")
        check(pic.save_png(path) == OK, "Cannot save " + path)
    return count

func verify() -> void:
    root.add_child(model)
    model.build(false, 27, 6)
    for id in [6, 0, 3, 6, 2, 4, 5, 1, 6]:
        model.set_profile(id)
        var home := Vector3(0, .38, -1.22) if id == 6 else Vector3(0, .46, -.94)
        var pivot := Vector3(0, 1.76, -1.50) if id == 6 else Vector3(0, 2.10, -1.22)
        check(model.gun_home == home and model.gun.position == home, "Joint offset for %d" % id)
        check(model.gun.rotation.is_zero_approx() and model.turret.rotation.is_zero_approx(), "Rotation for %d" % id)
        check(model.muzzle.global_position.is_equal_approx(pivot-Vector3(0,0,2.926)), "Marker for %d" % id)
        for i in range(3):
            var part: MeshInstance3D = model._parts[i]
            var mat: ShaderMaterial = part.material_override
            var offset: Vector3 = mat.get_shader_parameter("offset")
            check(part.global_position.is_equal_approx(offset), "Patina offset for %d" % id)
            check(mat.get_shader_parameter("style") == id, "Style for %d" % id)
            check(part.mesh.get_surface_count() == 1, "Batch count for %d" % id)
            if i < 2:
                check(mat.get_shader_parameter("scar_count") == 0, "Stale contact on %d" % id)
                model.mark_contact(part.global_position, Vector3.RIGHT, i, 2)
        model.turret.rotation.y = .16
        model.gun.rotation = Vector3(.04,-.1,0)
        model.gun.position.z += .17
    model.set_profile(3)
    model.set_profile(6)
    check(model._parts[0].scale == Vector3.ONE, "Body width")
    check(model.gun.mesh.resource_path.ends_with("flint_gun.res"), "Mesh assignment")
    if DisplayServer.get_name() == "headless":
        camera.free()
        print("Flint profile verification ", "PASS" if success else "FAIL")
        quit(0 if success else 1)
        return
    root.add_child(camera)
    root.msaa_3d = Viewport.MSAA_2X
    var focus := Vector3(0, 1.13, -.4)
    var counts := []
    for shot in [[12.,65.], [45.,65.], [160.,65.], [45.,17.], [160.,8.5]]:
        counts.append(await snapshot("", focus, Vector3(0,2.7,shot[0]), shot[1]))
    print("Flint LODs and zoom ", counts)
    check(counts[0] > counts[1] and counts[1] > counts[2] and counts[2] > 0, "LOD steps")
    check(counts[0] == counts[3] and counts[4] > counts[2], "Zoom detail")
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("c5d3df")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("c2d2df")
    env.ambient_light_energy = .85
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.19
    env.tonemap_white = 4.3
    camera.environment = env
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-42,118,0)
    sun.light_color = Color("ffefcf")
    sun.light_energy = 1.76
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 180
    root.add_child(sun)
    var floor_ := MeshInstance3D.new()
    floor_.mesh = PlaneMesh.new()
    floor_.mesh.size = Vector2(1000,1000)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color("939da2")
    floor_.material_override = mat
    root.add_child(floor_)
    model.animate_drive(2.5,5.8,.69)
    await snapshot("front", focus, Vector3(7.81,4.01,-6.18),28)
    await snapshot("side", focus, Vector3(-10.8,2.35,-1.44),27)
    await snapshot("distant", focus, focus+Vector3(113,19,-99),65)
    await snapshot("zoom", focus, focus+Vector3(113,19,-99),8.5)
    sun.rotation_degrees.y = -32
    await snapshot("rear", Vector3(0,1.17,.41), Vector3(-4.72,4.04,7.56),31)
    model.gun.rotation.y = .181
    model.gun.position = model.gun_home + model.gun.basis.z * .204
    await snapshot("top", Vector3(0,1.17,-.35), Vector3(0,10.9,3.6),46)
    print("Flint native verification ", "PASS" if success else "FAIL")
    quit(0 if success else 1)
