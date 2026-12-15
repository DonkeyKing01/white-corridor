extends SceneTree

const VEHICLE := preload("res://vehicle.gd")
var cam := Camera3D.new()
var output := ProjectSettings.globalize_path("res://../checks/models14/")
var stage := Node3D.new()

func _initialize():
    go.call_deferred()

func photo(label_: String, target: Vector3, eye: Vector3, fov: float, crop := 0):
    cam.fov = fov
    cam.position = eye
    cam.look_at(target)
    for j in 5:
        await process_frame
    await RenderingServer.frame_post_draw
    var img := root.get_texture().get_image()
    if crop > 0:
        img = img.get_region(Rect2(img.get_width()/2-crop,img.get_height()/2-crop/2,crop*2,crop))
        img.resize(1200,600,Image.INTERPOLATE_NEAREST)
    img.save_png(output + label_ + ".png")
    print(label_, " primitives ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

func go():
    root.add_child(stage)
    root.size = Vector2i(1400,820)
    root.msaa_3d = Viewport.MSAA_2X
    stage.add_child(cam)
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("c5d3df")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("c2d2df")
    env.ambient_light_energy = .85
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.19
    env.tonemap_white = 4.3
    cam.environment = env
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-42,118,0)
    sun.light_color = Color("ffefcf")
    sun.light_energy = 1.76
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 180
    stage.add_child(sun)
    var ground := MeshInstance3D.new()
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color("a3a8a7")
    ground.mesh = PlaneMesh.new()
    ground.mesh.size = Vector2(1000,1000)
    ground.material_override = mat
    stage.add_child(ground)
    var model = VEHICLE.new()
    stage.add_child(model)
    model.build(true, 42)
    model.animate_drive(3.,6.,.572)
    var focus := Vector3(0,1.3,0)
    for id in [0,1,2,3,4,5]:
        model.set_profile(id)
        await photo("profile%d"%id,Vector3(0,1.36,-.44),Vector3(7.81,4.01,-6.18),31)
        await photo("rear%d"%id,Vector3(0,1.40,.41),Vector3(-4.72,4.04,7.56),33)
    model.set_profile(2)
    for d in [12,46,160]:
        await photo("detail%d"%d,focus,focus+Vector3(.8,.23,-.56)*d,65,min(600,ceil(3200./d)))
    # Reproduce the in-game winter haze and the two optical zoom settings.
    sun.free()
    cam.environment = null
    var field = preload("res://field.gd").new()
    stage.add_child(field)
    var noise := FastNoiseLite.new()
    noise.frequency = .038
    var cloud := noise.get_seamless_image(256,256,false,false,.23)
    cloud.generate_mipmaps()
    field.grain = ImageTexture.create_from_image(cloud)
    field.lighting()
    field.weather.free()
    field.fences.free()
    var grading := ColorRect.new()
    grading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    grading.material = ShaderMaterial.new()
    grading.material.shader = preload("res://grade.gdshader")
    root.add_child(grading)
    model.free()
    var fleet := []
    for id in range(2,6):
        model = VEHICLE.new()
        stage.add_child(model)
        model.build(true, 38 + id, id)
        fleet.append(model)
        model.position = Vector3((id-3.5)*7.3, 0, 0)
        model.rotation.y = -.81
        model.animate_drive(.41, 1.65, .83)
    for zoom in [57.,18.,8.5]:
        await photo("winter%d"%roundi(zoom),focus,Vector3(0,4,-141),zoom)
    ground.free()
    field.terrain()
    for unit in fleet:
        unit.position.y = field.h(unit.position.x,0)-.019
        unit.rotation.x = atan2(field.h(unit.position.x,-2.12)-field.h(unit.position.x,2.12),4.24)
    await photo("lineup",focus,Vector3(-2,5.9,-32),33)
    for i in 4:
        fleet[i].visible = i != 0
        fleet[i].position.x = 6.8*(i-2)
        fleet[i].position.y = field.h(fleet[i].position.x,0) - .022
        fleet[i].rotation.y = .625
    await photo("new_models",focus,Vector3(-2.0,5.1,-23.0),32.5)
    stage.free()
    grading.free()
    await process_frame
    quit()
