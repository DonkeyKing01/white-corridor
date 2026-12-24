extends Node3D
## Map-only surface painting for Forward+. The same small set of stamps is
## shared by every battle. No camera-facing geometry or per-frame callbacks.
const CAPACITY := 48
const FLOOR_MASK := 1 << 18
const WALL_MASK := 1 << 19
const PIXELS := 128
const DIAMETER := {"snow": 3.3, "dirt": 2.9, "ice": 4.1, "wall": 1.6}
const FLOOR_SHADERS := ["res://straits_ground.gdshader","res://climate_ground.gdshader","res://winter.gdshader","res://valley/roads.gdshader","res://eastern/roads.gdshader"]
static var _art: Dictionary = {}
var _pool: Array[Decal] = []
var _next := 0
var _field_id := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 716093
	if _art.is_empty():
		for kind in DIAMETER:
			_art[kind] = _paint(kind)
	var parent := get_parent()
	if parent and "field" in parent and parent.field is Node:
		_register(parent.field)


func _register(field: Node) -> void:
	_field_id = field.get_instance_id()
	if field.has_meta(&"_marks16"): return
	# Additional receiver bits keep decals off actors and separate ground
	# from walls, even when a footprint straddles a building or a moving unit.
	for mesh in field.find_children("*","MeshInstance3D",true,false):
		var mat = mesh.material_override
		var floor_tile: bool = mat is ShaderMaterial and mat.shader and mat.shader.resource_path in FLOOR_SHADERS
		mesh.layers |= FLOOR_MASK if floor_tile or mesh.mesh is PlaneMesh else WALL_MASK
	# Only opaque architecture and solid prop batches receive wall marks.
	if "biome" in field and field.biome:
		var models = field.biome.meshes
		for batch in field.find_children("*","MultiMeshInstance3D",true,false):
			if not batch.multimesh: continue
			var mesh_id = models.find_key(batch.multimesh.mesh)
			if mesh_id in [11,12,13,14,16,17,21,22,23,24,25,27,28]:
				batch.layers |= WALL_MASK
	field.set_meta(&"_marks16",true)


func stamp(p: Vector3, normal: Vector3, material: String, field) -> void:
	if not DIAMETER.has(material) or not p.is_finite(): return
	if field is Node and _field_id != field.get_instance_id():
		_register(field)
	var wall := material=="wall"
	var up := normal.normalized()
	if not wall:
		# Follow the smooth local tangent. The renderer projects onto actual
		# triangles, including low-detail terrain and curved banks.
		const R := .42
		p.y = field.h(p.x,p.z)
		up = Vector3(field.h(p.x-R,p.z)-field.h(p.x+R,p.z),2.*R,
			field.h(p.x,p.z-R)-field.h(p.x,p.z+R)).normalized()
	if not up.is_finite() or up.length_squared()<.9: return
	var axis := up.cross(Vector3.RIGHT if absf(up.x)<.8 else Vector3.FORWARD).normalized()
	var orientation := Basis(axis,up,axis.cross(up)).rotated(up,_rng.randf()*TAU)
	var diameter: float = DIAMETER[material]*_rng.randf_range(.87,1.15)
	var entry: Decal
	if _pool.size()<CAPACITY:
		entry = Decal.new()
		entry.distance_fade_enabled = true
		entry.distance_fade_begin = 150.
		entry.distance_fade_length = 55.
		entry.upper_fade = .4
		entry.lower_fade = .4
		add_child(entry)
		_pool.append(entry)
	else:
		entry = _pool[_next]
	_next = (_next+1)%CAPACITY
	# A stamp on the same surface only changes its size and placement. Keep
	# the existing texture pair registered with the renderer's decal atlas.
	var textures: Array = _art[material]
	if entry.texture_albedo!=textures[0]:
		entry.cull_mask = WALL_MASK if wall else FLOOR_MASK
		entry.normal_fade = .48 if wall else .31
		entry.texture_albedo = textures[0]
		entry.texture_normal = textures[1]
	entry.size = Vector3(diameter,2.1 if wall else .78,diameter*_rng.randf_range(.80,1.14))
	entry.global_transform = Transform3D(orientation,p-up*.11 if wall else p)


# Offset, branched fine lines around glassy or chipped centres. Integer
# coordinates and short strokes keep the texture generation cost bounded.
static func _fractures(img: Image, rng: RandomNumberGenerator, ice: bool) -> void:
	var count := 13 if ice else 7
	var half := PIXELS*.5
	var edge := Color("#d9f5ff") if ice else Color("#211e1c")
	var dark := Color("#182c38") if ice else Color("#635242")
	for i in count:
		var heading := TAU*(i+rng.randf_range(-.3,.3))/count
		var reach := rng.randf_range(.48,.93)*half
		var point := Vector2(half,half)+Vector2.from_angle(heading)*half*.12
		for j in 7:
			var dir := Vector2.from_angle(heading+rng.randf_range(-.46,.46))
			var start := point
			point += dir*reach/8.
			var steps := ceili(start.distance_to(point)*1.7)
			for k in steps:
				var loc := Vector2i(start.lerp(point,float(k)/steps))
				var a := (.94 if ice else .65)*(1.-j*.124)
				img.set_pixelv(loc+Vector2i(1,0),Color(dark,a*.71))
				img.set_pixelv(loc,Color(edge,a))
			if j==2 or j==4:
				var branch := dir.rotated(rng.randf_range(.5,1.12)*(1. if i%2 else -1.))
				for k in 10:
					img.set_pixelv(Vector2i(point+branch*k),Color(edge,.42-.036*k))


static func _paint(kind: String) -> Array:
	var img := Image.create(PIXELS,PIXELS,false,Image.FORMAT_RGBA8)
	var normals := Image.create(PIXELS,PIXELS,false,Image.FORMAT_RGBA8)
	normals.fill(Color(.5,.5,1.))
	var rng := RandomNumberGenerator.new()
	rng.seed = 211+kind.hash()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi_range(100,13000)
	noise.frequency = .091
	noise.fractal_octaves = 4
	var ice := kind=="ice"
	var wall := kind=="wall"
	var snow := kind=="snow"
	var core := Color("#242327")
	var rim := Color("#b0a79c")
	var grit := Color("#574a42")
	if snow:
		core = Color("#322c2b")
		rim = Color("#e2ebf3")
		grit = Color("#695549")
	elif ice:
		core = Color("#142735")
		rim = Color("#cce8f9")
		grit = Color("#6f98ad")
	elif not wall:
		core = Color("#211e1d")
		rim = Color("#886c55")
		grit = Color("#584337")
	var half := PIXELS*.5
	for y in PIXELS:
		for x in PIXELS:
			var uv := (Vector2(x,y)+Vector2(.5,.5)-Vector2(half,half))/half
			var dist := uv.length()
			if dist>.97: continue
			var n := noise.get_noise_2d(x,y)
			var grain := rng.randf()
			var angle := uv.angle()
			var fan := .033*sin(13.*angle)+.058*sin(7.*angle)+.095*sin(19.*angle+n*.66)
			var radius := dist*(1.+fan+.40*n+.14*(grain-.5)) + .066*n
			if ice: radius *= 1.62
			elif wall: radius *= 1.27
			var ash := smoothstep(.18,.53,radius+.18*n)
			var crust := smoothstep(.38,.545,radius)*(1.-smoothstep(.54,.68,radius))
			var alpha := 1.-smoothstep(.3,.73,radius)
			alpha = maxf(alpha,crust*(.7+.23*n))*(1.-smoothstep(.74,.96,dist))
			var base := core.lerp(grit,ash).lerp(rim,crust*(.79+.21*grain))
			var gain := .64+grain*.54+n*.44
			img.set_pixel(x,y,Color(base*gain,alpha))
			var slope := smoothstep(.14,.43,radius)-1.47*smoothstep(.48,.69,radius)
			var norm := uv.normalized()*(slope*.46+n*.35+grain*.23-.11)
			normals.set_pixel(x,y,Color(.5-.5*norm.x,.5+.5*norm.y,sqrt(maxf(.0,1.-norm.length_squared()))))
	for i in 135:
		var at := Vector2(half,half)+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.23,.90)*half
		var size := 2 if i%9==0 else 1
		var tone := rim if i%3==0 or ice else grit
		for j in range(-size,size+1):
			for k in range(-size,size+1):
				if j*j+k*k<=size*size and rng.randf()<.79:
					img.set_pixel(int(at.x)+j,int(at.y)+k,Color(tone,rng.randf_range(.23,.85)))
	if ice or wall:_fractures(img,rng,ice)
	img.fix_alpha_edges()
	img.generate_mipmaps()
	normals.generate_mipmaps(true)
	return [ImageTexture.create_from_image(img),ImageTexture.create_from_image(normals)]
