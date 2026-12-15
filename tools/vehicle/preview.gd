extends SceneTree

var stage: Node3D
var cam: Camera3D
var model
var frames: Array = [
    [Vector3(3.91,4.51,7.88),Vector3(0,1.4,.4),false],
    [Vector3(.05,4.56,7.11),Vector3(0,1.39,0),false],
    [Vector3(-5.22,3.24,-7.316),Vector3(0,1.274,-.38),false],
    [Vector3(9.39,1.6,-.661),Vector3(0,1.52,-.47),false],
    [Vector3(-5.22,3.24,-7.316),Vector3(0,1.274,-.38),true],
    [Vector3(3.91,4.51,7.88),Vector3(0,1.4,.4),true],
]
func _initialize() -> void:
    call_deferred("go")

func go() -> void:
    stage = Node3D.new()
    root.add_child(stage)
    root.size = Vector2i(1280,800)
    root.msaa_3d = Viewport.MSAA_2X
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
    var grading := ColorRect.new()
    grading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    grading.material = ShaderMaterial.new()
    grading.material.shader = load("res://grade.gdshader")
    root.add_child(grading)
    cam = Camera3D.new()
    cam.fov = 34.
    stage.add_child(cam)
    var i := 0
    for fields in frames:
        if model: model.free()
        model = preload("res://vehicle.gd").new()
        stage.add_child(model)
        model.build(fields[2], (45 if i == 4 else 53) if fields[2] else 32)
        model.animate_drive(.63,1.24,.291)
        if i == 5:
            model.wreck()
        var tilt_x := atan2(field.h(0,-2.12)-field.h(0,2.12),4.24)
        var tilt_z := atan2(field.h(1.24,0)-field.h(-1.24,0),2.48)
        model.position.y = field.h(0,0)-.016
        model.rotation = Vector3(tilt_x,0,tilt_z)
        cam.position = fields[0]
        cam.look_at(fields[1])
        for j in range(5):
            await process_frame
        await RenderingServer.frame_post_draw
        var out_file: String = get_script().resource_path.get_base_dir().path_join("preview%d.png" % i)
        root.get_texture().get_image().save_png(out_file)
        print(out_file)
        i += 1
    quit()



