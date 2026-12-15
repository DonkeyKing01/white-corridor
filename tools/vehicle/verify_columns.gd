extends SceneTree

const Model := preload("res://vehicle.gd")
const Fleet := preload("res://fleet.gd")
const Contact := preload("res://contact.gd")
var model := Model.new()
var camera := Camera3D.new()
var errors := 0

func _initialize():
    verify.call_deferred()

func check(condition: bool, message: String):
    if not condition:
        push_error(message + " profile " + str(model._profile))
        errors += 1

func geometry(id: int):
    model.set_profile(id)
    var fixed := id in Fleet.FIXED
    var shape := Contact.new(id)
    var upper: Vector3 = model.turret.position + shape.top_center
    var pivot := Vector3(0, 1.76, -1.50) if fixed else Vector3(0, 2.10, -1.22)
    check(model.gun.global_position.is_equal_approx(pivot), "Rest pivot")
    check(model.muzzle.global_position.is_equal_approx(pivot-Vector3(0,0,2.926)), "Marker")
    check(model._profile == id and model._parts.size() == 3, "Mesh setup")
    for i in range(3):
        var part := model._parts[i]
        var mat := model._materials[i]
        var grain: Vector3 = mat.get_shader_parameter("offset")
        check(grain.is_equal_approx(part.position if i < 2 else pivot), "Surface grain")
        check(part.mesh.get_surface_count() == 1, "Batch count")
        check(part.mesh.get_aabb().has_volume(), "Mesh bounds")
        check(mat.get_shader_parameter("style") == id, "Livery")
    var cast = shape.cast(model,upper+Vector3.RIGHT*6.,upper)
    check(cast!=null and cast[2]==1 and cast[3]==Contact.Face.RIGHT, "Upper contact")
    if fixed:
        var box_: AABB = model.turret.mesh.get_aabb()
        check(absf(box_.position.y)<.002 and box_.end.y<1.04 and box_.end.y>.75, "Low roof")
        check(model.turret.position.is_equal_approx(Vector3(0,1.38,-.28)), "Cabin offset")
        for axis in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.UP]:
            var hit = shape.cast(model,upper+axis*6.,upper)
            var expected: float = 1.49 if axis.z else (1.26 if axis.x else .38)
            check(hit!=null and hit[2]==1 and absf(hit[0].distance_to(upper)-expected)<.001, "Cabin planes")
        model.gun.rotation.y = Fleet.ARC
        var rotated = shape.cast(model,upper+Vector3.RIGHT*6.,upper)
        check(rotated[0].is_equal_approx(cast[0]), "Stationary cabin")
    for preset in range(5):
        model.set_paint(preset)
        for mat in model._materials:
            check(mat.get_shader_parameter("paint_id") == preset, "Camo assignment")
    model.animate_drive(3.5,5.1,.067)
    model.mark_contact(cast[0],cast[1],1,2)
    model.gun.position.z += .13
    model.turret.rotation.y = .18
    model.rotation.x = .036
    model.wreck()
    model.visible = false
    model.revive()
    check(model.visible and not model._destroyed and model._distance.is_zero_approx(), "Restore motion")
    check(model._marks == [0,0] and model._lean.is_zero_approx(), "Clear surface damage")
    check(model.rotation.is_zero_approx() and model.turret.rotation.is_zero_approx(), "Reset pose")
    check(model.gun.position == model.gun_home and model.gun.rotation.is_zero_approx(), "Reset pivot")
    for mat in model._materials:
        check(not mat.get_shader_parameter("charred") and mat.get_shader_parameter("paint_id")==4,"Keep finish")
    model.set_paint(0)

func studio():
    root.msaa_3d = Viewport.MSAA_2X
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("b4c9d8")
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
    sun.directional_shadow_max_distance = 100
    root.add_child(sun)
    var floor_ := MeshInstance3D.new()
    floor_.mesh = PlaneMesh.new()
    floor_.mesh.size = Vector2(1000,1000)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color("89959d")
    floor_.material_override = mat
    root.add_child(floor_)

func picture(id:int,paint:int):
    model.set_profile(id)
    model.set_paint(paint)
    model.animate_drive(1.62,2.08,.41)
    camera.position = Vector3(7.81,4.01,-6.18)
    camera.fov = 29.
    camera.look_at(Vector3(0,1.29,-.51))
    await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func sheet(ids:Array, cols:int, destination:String):
    var size := Vector2i(480,270)
    var rows := ceili(float(ids.size())/cols)
    var sheet_image := Image.create_empty(cols*size.x,rows*size.y,false,Image.FORMAT_RGBA8)
    for i in ids.size():
        var pic:Image = await picture(ids[i][0], ids[i][1])
        pic.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
        pic.convert(Image.FORMAT_RGBA8)
        sheet_image.blit_rect(pic, Rect2i(Vector2i.ZERO,size), Vector2i(i%cols,i/cols)*size)
    var folder: String = get_script().resource_path.get_base_dir()
    check(sheet_image.save_png(folder.path_join("preview_"+destination+".png"))==OK,"Save sheet")

func verify():
    root.add_child(model)
    root.add_child(camera)
    model.build(false,32)
    check(Fleet.NAME.size()==Model.MODELS.size(),"Roster length")
    var profiles := []
    for id in Fleet.NAME.size():
        geometry(id)
        profiles.append([id,0])
    if DisplayServer.get_name()!="headless":
        # Draw just the vehicle before adding studio lighting and shadows.
        for id in range(7,12):
            model.set_profile(id)
            var counts := []
            for z in [10.,31.,123.]:
                camera.position = Vector3(0,2.7,z*root.size.y/640.)
                camera.fov = 65.
                camera.look_at(Vector3(0,1.2,0))
                for frame in 3: await process_frame
                counts.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
            print("Columns LOD ",id," ",counts)
            check(counts[0]>counts[1] and counts[1]>counts[2] and counts[2]>0,"Mesh LOD")
        studio()
        profiles.append([7,3])
        await sheet(profiles,4,"columns")
        await sheet([[8,0],[8,1],[8,2],[8,3],[8,4],[6,4]],2,"paint")
    print("Columns ", "PASS" if errors==0 else "FAIL", " profiles=",Fleet.NAME.size()," paints=5 errors=",errors)
    quit(0 if errors==0 else 1)
