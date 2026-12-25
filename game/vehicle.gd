extends Node3D

# Three shared, prebatched meshes per vehicle. The two track belts and all
# road wheels are driven by signed distances in the vertex shader.
const PATINA := preload("res://vehicle/patina.gdshader")
const GRAIN := preload("res://vehicle/patina.res")
const OLIVE := [preload("res://vehicle/olive_hull.res"), preload("res://vehicle/olive_turret.res"), preload("res://vehicle/olive_gun.res")]
const WINTER := [preload("res://vehicle/winter_hull.res"), preload("res://vehicle/winter_turret.res"), preload("res://vehicle/winter_gun.res")]
const SLATE := [preload("res://vehicle/slate_hull.res"), preload("res://vehicle/slate_turret.res"), preload("res://vehicle/slate_gun.res")]
const CEDAR := [preload("res://vehicle/cedar_hull.res"), preload("res://vehicle/cedar_turret.res"), preload("res://vehicle/cedar_gun.res")]
const BIRCH := [preload("res://vehicle/birch_hull.res"), preload("res://vehicle/birch_turret.res"), preload("res://vehicle/birch_gun.res")]
const FLINT := [preload("res://vehicle/flint_hull.res"), preload("res://vehicle/flint_turret.res"), preload("res://vehicle/flint_gun.res")]
const THORN := [preload("res://vehicle/thorn_hull.res"), preload("res://vehicle/thorn_turret.res"), preload("res://vehicle/thorn_gun.res")]
const SWIFT := [preload("res://vehicle/swift_hull.res"), preload("res://vehicle/swift_turret.res"), preload("res://vehicle/swift_gun.res")]
const REED := [preload("res://vehicle/reed_hull.res"), preload("res://vehicle/reed_turret.res"), preload("res://vehicle/reed_gun.res")]
const DUNE := [preload("res://vehicle/dune_hull.res"), preload("res://vehicle/dune_turret.res"), preload("res://vehicle/dune_gun.res")]
const IRIS := [preload("res://vehicle/iris_hull.res"), preload("res://vehicle/iris_turret.res"), preload("res://vehicle/iris_gun.res")]
const MODELS := [
    OLIVE, OLIVE, WINTER, SLATE, CEDAR, BIRCH, FLINT,
    THORN, SWIFT, REED, DUNE, IRIS,
    [REED[0], preload("res://vehicle/rush_turret.res"), REED[2]],
    [FLINT[0], preload("res://vehicle/sand_turret.res"), FLINT[2]],
    [THORN[0], preload("res://vehicle/elm_turret.res"), THORN[2]],
    [FLINT[0], preload("res://vehicle/moss_turret.res"), FLINT[2]],
    [OLIVE[0], preload("res://vehicle/oak_turret.res"), OLIVE[2]],
    [preload("res://vehicle/amber_hull.res"), preload("res://vehicle/amber_turret.res"), SLATE[2]],
    [preload("res://vehicle/fern_hull.res"), OLIVE[1], OLIVE[2]],
    [preload("res://vehicle/mammoth_hull.res"), preload("res://vehicle/mammoth_turret.res"), preload("res://vehicle/mammoth_gun.res")],
    [preload("res://vehicle/sprout_hull.res"), preload("res://vehicle/sprout_turret.res"), preload("res://vehicle/sprout_gun.res")],
    [preload("res://vehicle/taiga_hull.res"), preload("res://vehicle/taiga_turret.res"), preload("res://vehicle/taiga_gun.res")],
    [REED[0], preload("res://vehicle/rush_turret.res"), REED[2]],
    CEDAR, [CEDAR[0], BIRCH[1], BIRCH[2]],
    SWIFT, [SWIFT[0], OLIVE[1], OLIVE[2]], [OLIVE[0], BIRCH[1], SLATE[2]],
]
# Warships and modern tanks are generated at true size, so no donor scaling.
const Armory := preload("res://armory.gd")
const Fleet=preload("res://fleet.gd")
const MAMMOTH := 19
const SPROUT := 20
const TAIGA := 21
const BODY_WIDTH := [
    1.0, 1.0, 1.0, 1.085, .983, 1.043, 1.0,
    1.045, 1.006, .915, .925, .963,
    .945, .934, 1.016, .967, 1.023, 1.072, 1.0, 1.28, .68, 1.08,
    .945, .983, 1.046, .902, .951, 1.08,
    1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0,
]
const LOW_CABIN := preload("res://fleet.gd").FIXED
# Mid-tone value of each enamel, for preserving baked occlusion when repainting.
const BASE_TONE := [
    .402, .402, .412, .362, .306, .269, .345,
    .342, .414, .396, .519, .363, .396, .345, .342, .345, .402, .362, .402, .368, .384, .336,
    .396, .306, .306, .414, .414, .402,
    .400, .400, .400, .400, .400, .400, .400, .400,
]

var _kit: MeshInstance3D
var _parts: Array[MeshInstance3D] = []
var _enemy := false
var _profile := -1
var turret: Node3D
var gun: Node3D
var gun_home: Vector3
var muzzle: Marker3D
# The mount that currently bears. Tanks always use their own gun.
var lead: Node3D
var lead_muzzle: Marker3D
var aft: MeshInstance3D
var aft_gun: MeshInstance3D
var aft_muzzle: Marker3D
var naval := false
var _materials: Array[ShaderMaterial] = []
var _distance := Vector2.ZERO
var _track_factor := 1.0
var _destroyed := false
var _paint := 0
var _whip := false
var _lean := Vector2.ZERO
var _last_speed := 0.0
var _flex := Vector2.ZERO
# Two small paint histories (body, rotating upper mesh). No extra meshes or
# per-frame transforms. Entries survive movement, LOD changes and wrecking.
const SCAR_LIMIT := 4
const SCAR_RADIUS := [.19, .23, .32, .41]
var _centers: Array[PackedVector4Array] = []
var _axes: Array[PackedVector4Array] = []
var _marks := [0, 0]

func build(enemy: bool, number: int, profile: int = -1) -> void:
    _enemy = enemy
    var hull := MeshInstance3D.new()
    hull.name = "RunningGear"
    add_child(hull)
    turret = MeshInstance3D.new()
    turret.name = "Turret"
    add_child(turret)
    gun = MeshInstance3D.new()
    gun.name = "Mantlet"
    turret.add_child(gun)
    muzzle = Marker3D.new()
    muzzle.name = "FlashOrigin"
    muzzle.position = Vector3(0.0, 0.0, -2.926)
    gun.add_child(muzzle)
    lead = gun
    lead_muzzle = muzzle
    _parts = [hull, turret, gun]
    for i in range(3):
        var mat := ShaderMaterial.new()
        mat.shader = PATINA
        mat.set_shader_parameter("patina", GRAIN)
        mat.set_shader_parameter("variation", float(number % 47) * 0.3131)
        var digits := Vector2(absi(number) % 100 / 10, absi(number) % 10)
        mat.set_shader_parameter("unit_digits", digits)
        _parts[i].material_override = mat
        # The shader animates geometry beyond the still mesh's bounds.
        _parts[i].extra_cull_margin = .48 if i == 1 else .20
        _materials.append(mat)
    set_profile(profile)

func set_profile(profile: int) -> void:
    # Appearance follows the selected model, independently of the player's side.
    var chosen := profile if profile >= 0 and profile < Fleet.TOTAL else (2 if _enemy else 1)
    if chosen == _profile:
        return
    _profile = chosen
    clear_contacts()
    _distance = Vector2.ZERO
    _materials[0].set_shader_parameter("travel", _distance)
    var meshes: Array = MODELS[chosen] if chosen < MODELS.size() else Armory.parts(chosen)
    naval = Fleet.naval(chosen)
    _reset_pose()
    var offsets: Array[Vector3] = [Vector3.ZERO, turret.position, turret.position + gun_home]
    _whip = chosen in [0, 1, 18]
    for i in _parts.size():
        _parts[i].mesh = meshes[i]
        _materials[i].set_shader_parameter("offset", offsets[i])
        _materials[i].set_shader_parameter("winter_coat", chosen == 2 or chosen == 3)
        _materials[i].set_shader_parameter("style", chosen)
        _materials[i].set_shader_parameter("paint_id", _paint)
        _materials[i].set_shader_parameter("base_tone", BASE_TONE[chosen])
    if _kit:
        _kit.free()
        _kit = null
    if chosen >= Fleet.STRAITS_FIRST and chosen < MODELS.size():
        _kit = MeshInstance3D.new()
        _kit.mesh = preload("res://straits_kit.gd").turret(chosen)
        turret.add_child(_kit)
        _kit.visibility_range_end = 152.
    _fit_aft()
    set_finish(chosen == 0)

func _reset_pose() -> void:
    # The low cabin and the rotating upper bodies have different rest poses.
    # Keep chip projection and surface grain aligned with each mesh's origin.
    var low := _profile in LOW_CABIN
    turret.position = Vector3(0.0, 1.38 if low else 1.64, -0.28)
    gun_home = Vector3(0.0, .38, -1.22) if low else Vector3(0.0, .46, -.94)
    muzzle.position.z = -2.926
    if _profile == MAMMOTH:
        turret.position = Vector3(0, 2.03, 1.08)
        gun_home = Vector3(0, .676, -1.46)
        muzzle.position.z = -4.774
    elif _profile == SPROUT:
        turret.position = Vector3(0, 1.245, -.21)
        gun_home = Vector3(0, .351, -.595)
        muzzle.position.z = -1.341
    elif _profile == TAIGA:
        turret.position = Vector3(0, 1.70, -.37)
        gun_home = Vector3(0, .87, -1.12)
        muzzle.position.z = -2.41
    elif _profile >= MODELS.size():
        var plan := Armory.layout(_profile)
        turret.position = plan.fore if Fleet.naval(_profile) else plan.turret_at
        gun_home = plan.gun_home
        muzzle.position.z = -plan.muzzle
        if aft:
            aft.rotation = Vector3(0., PI, 0.)
            aft_gun.rotation = Vector3.ZERO
    lead = gun
    lead_muzzle = muzzle
    gun.position = gun_home
    turret.rotation = Vector3.ZERO
    gun.rotation = Vector3.ZERO
    _lean = Vector2.ZERO
    _flex = Vector2.ZERO
    _last_speed = 0.0
    _materials[1].set_shader_parameter("lean", _lean)

# A second mount shares the forward turret's meshes and paint.
func _fit_aft() -> void:
    if not naval:
        if aft: aft.visible = false
        return
    if not aft:
        aft = MeshInstance3D.new()
        aft.name = "AftMount"
        add_child(aft)
        aft_gun = MeshInstance3D.new()
        aft.add_child(aft_gun)
        aft_muzzle = Marker3D.new()
        aft_gun.add_child(aft_muzzle)
        aft.material_override = _materials[1]
        aft_gun.material_override = _materials[2]
    var plan := Armory.layout(_profile)
    aft.visible = true
    aft.mesh = turret.mesh
    aft_gun.mesh = gun.mesh
    aft.position = plan.aft
    aft.rotation = Vector3(0., PI, 0.)
    aft_gun.position = gun_home
    aft_muzzle.position.z = -plan.muzzle

# Compact pose shared by snapshots. Ships use the third channel for the aft
# mount, casemates for the barrel's own swing.
func swing() -> float:
    return aft.rotation.y if naval and aft else gun.rotation.y

func pose_guns(yaw: float, pitch: float, extra: float, blend := 1.0) -> void:
    turret.rotation.y = lerp_angle(turret.rotation.y, yaw, blend)
    gun.rotation.x = lerpf(gun.rotation.x, pitch, blend)
    if naval and aft:
        aft.rotation.y = lerp_angle(aft.rotation.y, extra, blend)
        aft_gun.rotation.x = gun.rotation.x
    else:
        gun.rotation.y = lerpf(gun.rotation.y, extra, blend)

func set_climate(region: int) -> void:
    for mat in _materials:
        mat.set_shader_parameter("region", region)

func set_paint(index: int) -> void:
    _paint = clampi(index, 0, Fleet.PAINTS.size()-1)
    for mat in _materials:
        mat.set_shader_parameter("paint_id", _paint)

func revive() -> void:
    if _kit: _kit.visible = true
    _destroyed = false
    visible = true
    rotation = Vector3.ZERO
    _reset_pose()
    _distance = Vector2.ZERO
    _materials[0].set_shader_parameter("travel", _distance)
    clear_contacts()
    for mat in _materials:
        mat.set_shader_parameter("charred", false)

func clear_contacts() -> void:
    _centers.clear()
    _axes.clear()
    for part in 2:
        _marks[part] = 0
        _materials[part].set_shader_parameter("scar_count", 0)
        var blank := PackedVector4Array()
        blank.resize(SCAR_LIMIT)
        _centers.append(blank)
        _axes.append(blank.duplicate())

func mark_contact(world_point: Vector3, normal: Vector3, region: int, grade: int) -> void:
    var part := 1 if region == 1 else 0
    var mesh := _parts[part]
    var point := mesh.to_local(world_point)
    # Inverse of the normal matrix also handles the independent body scales.
    var axis := (mesh.global_basis.transposed() * normal).normalized()
    var level := clampi(grade, 0, 3)
    var slot: int = _marks[part] % SCAR_LIMIT
    _centers[part][slot] = Vector4(point.x, point.y, point.z, (.42 if naval else 1.0) / SCAR_RADIUS[level])
    _axes[part][slot] = Vector4(axis.x, axis.y, axis.z, float(level))
    _marks[part] += 1
    var material := _materials[part]
    material.set_shader_parameter("scar_centers", _centers[part])
    material.set_shader_parameter("scar_axes", _axes[part])
    material.set_shader_parameter("scar_count", mini(SCAR_LIMIT, _marks[part]))

func set_finish(heavy: bool) -> void:
    var width: float = BODY_WIDTH[_profile]
    # Only the lower mesh is stretched. Pivots and marker axes remain unit
    # scale, and returning to an earlier profile restores all three axes.
    var body := Vector3(width * (1.065 if heavy and _profile <= 1 else 1.0), 1., 1.)
    if _profile == MAMMOTH:
        body = Vector3(width, 1.24, 1.36)
    elif _profile == SPROUT:
        body = Vector3(width, .76, .59)
    elif _profile == TAIGA:
        body = Vector3(width, 1.04, 1.13)
    _parts[0].scale = body
    _track_factor = 1. / body.z
    for mat in _materials:
        mat.set_shader_parameter("field_wash", heavy)

func animate_drive(left_mps: float, right_mps: float, dt: float) -> void:
    if _destroyed or naval:
        return
    if _whip:
        var speed := (left_mps + right_mps) * .5
        var desired := Vector2((right_mps - left_mps)*.019, speed*.0023 + (speed - _last_speed)*.092)
        _last_speed = speed
        var step := minf(dt, .0625)
        _flex += (desired - _lean) * 72.0 * step
        _flex *= exp(-4.3*step)
        _lean = (_lean + _flex*step).limit_length(.092)
        _materials[1].set_shader_parameter("lean", _lean.rotated(turret.rotation.y))
    if is_zero_approx(left_mps) and is_zero_approx(right_mps):
        return
    _distance += Vector2(left_mps, right_mps) * dt * _track_factor
    _materials[0].set_shader_parameter("travel", _distance)

func wreck() -> void:
    if _kit: _kit.visible = false
    _destroyed = true
    for mat in _materials:
        mat.set_shader_parameter("charred", true)
    gun.rotation.x = -0.129
    if aft: aft_gun.rotation.x = -0.21



