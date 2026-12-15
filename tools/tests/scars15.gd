extends SceneTree

const Vehicle = preload("res://vehicle.gd")

func _initialize():
    run.call_deferred()

func run():
    var model = Vehicle.new()
    root.add_child(model)
    model.build(true, 32, 0)
    var samples := 0
    for profile in 6:
        model.set_profile(profile)
        assert(model._marks == [0,0])
        model.position = Vector3(-109.,2.,307.)
        model.rotation = Vector3(.17,1.72,-.13)
        for slot in 9:
            model.turret.rotation.y = PI * slot * .1
            for region in [0,1,2]:
                var part := 1 if region == 1 else 0
                var mesh: MeshInstance3D = model._parts[part]
                var point := Vector3(1.22, .46, .11 * slot)
                var axis := Vector3(.9,.3,.2).normalized()
                var index: int = model._marks[part] % Vehicle.SCAR_LIMIT
                model.mark_contact(mesh.to_global(point), (mesh.global_basis.inverse().transposed()*axis).normalized(), region, slot%4)
                var mat: ShaderMaterial = mesh.material_override
                var center: Vector4 = mat.get_shader_parameter("scar_centers")[index]
                var face: Vector4 = mat.get_shader_parameter("scar_axes")[index]
                assert(Vector3(center.x,center.y,center.z).distance_to(point)<.0001)
                assert(Vector3(face.x,face.y,face.z).distance_to(axis)<.0001)
                assert(face.w == slot%4)
                assert(mat.get_shader_parameter("scar_count")==mini(model._marks[part],Vehicle.SCAR_LIMIT))
                samples += 1
    model.clear_contacts()
    assert(model._marks == [0,0])
    print("PASS ",samples," local cosmetic contacts, ring wrap, scaled hull, independent turret and reset")
    if DisplayServer.get_name() != "headless":
        model.transform = Transform3D.IDENTITY
        model.turret.rotation.y = 0.
        model.set_profile(3)
        var cam := Camera3D.new()
        root.add_child(cam)
        cam.position = Vector3(6.6,2.47,-2.53)
        cam.fov = 28.
        cam.look_at(Vector3(0.,1.38,0.))
        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-39.,117.,0.)
        sun.light_energy = 1.5
        root.add_child(sun)
        for i in 4:
            model.mark_contact(model.turret.to_global(Vector3(1.23,.49,-.54+.384*i)),Vector3.RIGHT,1,i)
            model.mark_contact(model.to_global(Vector3(1.43,1.39,-1.84+i*1.13)),Vector3.RIGHT,0,3-i)
        for j in 5:
            await process_frame
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://../checks/scars15.png")
    quit()
