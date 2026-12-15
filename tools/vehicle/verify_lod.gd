extends SceneTree

const VEHICLE := preload("res://vehicle.gd")

func _initialize() -> void:
    verify.call_deferred()

func verify() -> void:
    var camera := Camera3D.new()
    root.add_child(camera)
    var vehicles := []
    for enemy in [false, true]:
        var unit := VEHICLE.new()
        root.add_child(unit)
        unit.position.x = 2.2 if enemy else -2.2
        unit.build(enemy, 28)
        unit.animate_drive(4.0, 5.0, .02)
        vehicles.append(unit)
    var success := true
    for pair in [[1,2],[0,3],[4,5]]:
        for i in 2:
            vehicles[i].set_profile(pair[i])
        var counts := []
        for shot in [[12., 65.], [45., 65.], [160., 65.], [45., 17.], [160., 8.5]]:
            camera.position = Vector3(0,2.7,shot[0])
            camera.fov = shot[1]
            camera.look_at(Vector3(0,1.2,0))
            for i in range(8):
                await process_frame
            var count := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
            print("profiles ",pair," ",shot, " primitives ",count)
            counts.append(count)
        success = success and counts[0] > counts[1] and counts[1] > counts[2] and counts[2] > 0 and counts[3] == counts[0] and counts[4] > counts[2]
    print("LOD verification ", "PASS" if success else "FAIL")
    quit(0 if success else 1)
