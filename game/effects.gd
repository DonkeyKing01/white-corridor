extends Node3D
## One depth-ordered batch for the whole field. Local RNG isolates cosmetic events.
const CAPACITY := 2500
const MAX_DEPTH := 430.
const WIND := Vector3(1.8, 0.0, -0.65)
var _rng := RandomNumberGenerator.new()
var _sprites := MultiMesh.new()
# Full-buffer writes are cheap in dense views. Sparse views update individual
# instances so one puff does not require copying the whole field.
const BULK_MIN := 128
const STRIDE := 16
var _packed := PackedFloat32Array()
var _live: Array[Billow] = []
var _spare: Array[Billow] = []
# Sort integer depth/index pairs in native code. The low 12 bits cover CAPACITY.
var _visible := PackedInt64Array()
const SLOT_BITS := 12
const SLOT_MASK := (1 << SLOT_BITS) - 1
var _flames: Array[Burn] = []
var _next_retirement := INF
const BURN_LIGHTS := 8
const FLASH_LIGHTS := 12
const BURN_STEP := .055
var _nearby := PackedInt64Array()
var _lamps: Array[OmniLight3D] = []
var _bursts: Array[Flash] = []
static var _grain: ImageTexture
var _clock := 0.0
# Keep every effect, including delayed bursts and their trails, in one batch.
const COOL_SPARK := 9
const GLINT := 10
const JET := 11
const ROLL := 12
const VAPOR := 13
const TRAIL := 14
# The shader uses matching consecutive IDs for the five dust and chip finishes.
const POWDER := 15
const CLUMP := 20
enum Surface { SNOW, DIRT, WALL, ICE, WRECK }
const SURFACES := {"snow":Surface.SNOW, "dirt":Surface.DIRT, "wall":Surface.WALL,
		"ice":Surface.ICE, "wreck":Surface.WRECK}

class Billow:
	var kind: int
	var p: Vector3
	var v: Vector3
	var acc: Vector3
	var drag: float
	var duration: float
	var age := 0.0
	var seed: float
	var width: float
	var growth: float
	var aspect: float
	var opacity: float
	var rotation_seed: float
	var shape: Vector3
	var custom: Color
	var covers_view := false
	var ground: Plane

	# Execute the hot loop on the particle itself. Direct reads and writes of
	# its typed members avoid repeated Object property lookups from the batch.
	# Negative keys are never sorted: -2 retires the slot, -1 keeps it hidden.
	func advance(dt: float, origin: Vector3, facing: Basis, max_x: float, max_y: float) -> int:
		age += dt
		if age>=duration: return -2
		if age<0.: return -1
		var step := minf(age,dt)
		v += (acc-v*drag)*minf(.15,step)
		p += v*step
		if kind>=CLUMP and drag>0.:
			var gap := ground.distance_to(p)
			if gap<0.:
				p -= ground.normal*gap
				if v.dot(ground.normal)<-1.81:
					v = v.bounce(ground.normal)*(.34 if kind==CLUMP+Surface.ICE else .21)
				else:
					v = Vector3.ZERO
					acc = Vector3.ZERO
					drag = 0.
					duration = minf(duration,age+.27)
		var delta := origin-p
		var depth := delta.dot(facing.z)
		if depth<.045 or depth>MAX_DEPTH or (depth*max_y>47. and width<.068): return -1
		var margin := (width+growth*age/duration)*maxf(.55,aspect*.55)
		var dx := absf(delta.dot(facing.x))
		if dx>max_x*depth+margin: return -1
		var dy := absf(delta.dot(facing.y))
		if dy>max_y*depth+margin: return -1
		# Count dense smoke centers large enough to fill a zoomed-in view.
		covers_view = kind==4 and age>.4 and age<duration*.8 and \
				Vector2(dx+max_x*depth,dy+max_y*depth).length_squared()<margin*margin*.47
		var phase := age / duration
		var size := width+growth*phase
		var height := size*aspect
		var angle := rotation_seed*(1.+phase)
		if kind>=CLUMP:
			angle *= 1.+minf(phase,.86)*7.
		elif kind>=POWDER:
			if aspect>1.4:
				# Fresh sprays follow their projected velocity, then spread out.
				angle = atan2(-v.dot(facing.x),v.dot(facing.y))
				height = lerpf(height,size,smoothstep(.12,.76,phase))
			elif aspect<.65:
				angle *= .17
		elif kind==2 or kind==COOL_SPARK or kind==JET or kind==TRAIL:
			angle = atan2(-v.dot(facing.x),v.dot(facing.y))
			if kind==2 or kind==COOL_SPARK:
				# Sparks retain a visible edge in the distance, thin at high magnification.
				var distance_scale := depth*max_y*.003
				size = minf(size,maxf(size*.39,distance_scale))
				height *= .68+seed*.41
			elif kind==TRAIL:
				height *= 1.-.48*phase
		elif kind==7:
			angle *= .166
		elif kind==3:
			angle *= 1.+phase*5.
		# The shader expands each width/height/angle triple in camera space.
		shape = Vector3(size,angle,height)
		custom = Color(kind,phase,seed,opacity)
		return int((MAX_DEPTH+1.-depth)*65536.) << SLOT_BITS

class Burn:
	var p: Vector3
	var size: float
	var timer := 0.0
	var sequence := 0
	var sleeping := 0.0
	var retires := INF
	var brief := false
	var heat := 1.0

class Flash:
	var lamp: OmniLight3D
	var left := 0.0
	var duration: float
	var energy: float


func _ready() -> void:
	_rng.randomize()
	if not _grain:
		var noisefield := FastNoiseLite.new()
		noisefield.seed = 903
		noisefield.frequency = .033
		noisefield.fractal_octaves = 6
		noisefield.fractal_gain = .59
		var image := noisefield.get_seamless_image(256, 256)
		image.generate_mipmaps()
		_grain = ImageTexture.create_from_image(image)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://fx/billow.gdshader")
	mat.set_shader_parameter("grain", _grain)
	var world=get_parent()
	if world and "arena_loaded" in world:mat.set_shader_parameter("region",world.arena_loaded)
	var plane := QuadMesh.new()
	plane.material = mat
	_sprites.transform_format = MultiMesh.TRANSFORM_3D
	_sprites.use_custom_data = true
	_sprites.mesh = plane
	_sprites.instance_count = CAPACITY
	_packed.resize(CAPACITY*STRIDE)
	_packed.fill(0.)
	# Constant terms of a 3x4 identity, except X/Y overwritten by each sprite.
	for i in CAPACITY:_packed[i*STRIDE+10]=1.
	_sprites.visible_instance_count = 0
	_sprites.custom_aabb = AABB(Vector3(-1200,-200,-1200),Vector3(2400,800,2400))
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = _sprites
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)


func _rand(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _ring(radius: float) -> Vector3:
	var angle := _rand(0.,TAU)
	return Vector3(cos(angle)*radius, 0., sin(angle)*radius)


func _emit(kind: int, p: Vector3, v: Vector3, acc: Vector3, drag: float,
		duration: float, width: float, growth: float, aspect:=1., alpha:=1., delay:=0.,
		ground:=Plane()) -> void:
	if _live.size() >= CAPACITY:
		return
	var b: Billow = _spare.pop_back() if not _spare.is_empty() else Billow.new()
	b.age = -delay
	b.kind = kind
	b.p = p
	b.v = v
	b.acc = acc
	b.drag = drag
	b.duration = duration
	b.seed = _rng.randf()
	b.rotation_seed = (b.seed-.5)*(.71 if kind==1 else 3.19)
	b.width = width
	b.growth = growth
	b.aspect = aspect
	b.opacity = alpha
	if kind>=CLUMP: b.ground = ground
	_live.append(b)


func _lamp(p: Vector3, size: float, energy: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = Color(1.,.51,.18)
	light.omni_range = size
	light.omni_attenuation = 1.31
	light.light_energy = energy
	light.distance_fade_enabled = true
	light.distance_fade_begin = 115.
	light.distance_fade_length = 35.
	light.position = p
	add_child(light)
	return light


func _light_burst(p: Vector3, size: float, energy: float, duration: float,
		color:=Color(1.,.51,.18)) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(p) > 22500.: return
	var flash: Flash
	for item in _bursts:
		if item.left<=0.:
			flash = item
			break
	if not flash:
		if _bursts.size()>=FLASH_LIGHTS: return
		flash = Flash.new()
		flash.lamp = _lamp(p,size,energy)
		_bursts.append(flash)
	flash.lamp.position = p
	flash.lamp.omni_range = size
	flash.lamp.light_energy = energy
	flash.lamp.light_color = color
	flash.lamp.visible = true
	flash.energy = energy
	flash.left = duration
	flash.duration = duration


# Reduce the number of particles, preserving the brightest shapes under load.
# A narrow lens gets full detail even when the camera is well back.
func _lod(p: Vector3) -> int:
	var cam := get_viewport().get_camera_3d()
	if not cam: return 1
	var to := p - cam.global_position
	if to.length_squared()>MAX_DEPTH*MAX_DEPTH: return 0
	if to.dot(cam.global_basis.z)>18. or _live.size()>2048: return 4
	var extent := to.length()*tan(deg_to_rad(cam.fov)*.5)
	return 1 if extent<28. else (2 if extent<64. else 4)


func _snow_fan(p: Vector3, along: Vector3, k: float, lod: int) -> void:
	var ground := p - Vector3.UP*1.7
	var parent := get_parent()
	if parent and "field" in parent and parent.field and parent.field.has_method("h"):
		if parent.field.has_method("wet") and parent.field.wet(p.x,p.z): return
		ground.y = parent.field.h(p.x,p.z) + .16
	var count := 16 / lod
	for i in count:
		var axis := along.rotated(Vector3.UP,(i+_rand(-.32,.32))*TAU/count)
		var v := axis*_rand(6.,14.)*k + Vector3.UP*_rand(.35,1.28)
		_emit(7,ground+axis*_rand(.18,.9),v,WIND*.72,2.4,_rand(.7,1.47),
				_rand(1.22,2.19)*k,_rand(1.75,3.4)*k,.47,.72,_rand(.026,.079))
		if lod==1:
			_emit(7,ground+axis*1.06,v*1.6,Vector3.DOWN*5.,2.1,_rand(.33,.71),
					.18,.24,.55,.85,.046)


func cannon(p: Vector3, dir: Vector3, strength: float) -> void:
	var lod := _lod(p)
	if lod==0: return
	var k := clampf(strength,.75,1.45)
	var front := dir.normalized()
	var flank := front.cross(Vector3.UP).normalized()
	if flank == Vector3.ZERO: flank = Vector3.RIGHT
	var cam := get_viewport().get_camera_3d()
	var near_lens := cam and cam.fov<24. and cam.global_position.distance_squared_to(p)<36.
	# The player also gets screen-space glare. Retain the scene silhouette in optics.
	var exposure := .066 if near_lens else 1.
	var center := p+front*.47
	_light_burst(center,12.*k,17.*k,.22*k,Color(1.,.62,.29))
	_emit(8,center,front*3.,Vector3.ZERO,1.,.115*k,3.9*k,1.1*k,1.,.82*exposure)
	# Short bright core. Side plumes move clear of the sight independently.
	_emit(JET,center,front*7.,Vector3.ZERO,3.1,.146*k,1.17*k,.86*k,2.12,exposure)
	for side in [-1.,1.]:
		var ray: Vector3 = (flank*side+front*.22).normalized()
		for i in (1 if near_lens else 3):
			var jet := ray*_rand(6.,15.) + front*_rand(.72,5.) + Vector3.UP*_rand(-1.6,2.)
			_emit(JET,center+ray*.35,jet*k,Vector3.ZERO,3.2,_rand(.12,.21)*k,
					_rand(.46,.84)*k,_rand(.29,.71),1.93,.93*exposure)
		for i in (2 if near_lens else maxi(2,7/lod)):
			var puff := ray*_rand(3.,10.) + front*_rand(-1.,6.) + Vector3.UP*_rand(-1.,2.)
			_emit(VAPOR,center+ray*_rand(.14,.71),puff*k,WIND+Vector3.UP,2.55,
					_rand(.81,1.9),_rand(.58,1.42)*k,_rand(1.12,2.62)*k,.87,.82,_rand(.015,.08))
	for i in (2 if near_lens else maxi(3,8/lod)):
		var gust := front*_rand(4.,14.) + _ring(1.6) + Vector3.UP*_rand(.8,3.)
		_emit(5,center,gust*k,WIND+Vector3.UP*.7,1.58,_rand(.48,.97),.62*k,
				_rand(.92,2.32)*k,1.,.38 if near_lens else .65)
	for i in 12/lod:
		var chip := front*_rand(4.,14.)+_ring(_rand(1.,9.))+Vector3.UP*_rand(-2.,2.)
		_emit(2,center,chip*k,Vector3.DOWN*9.,2.,_rand(.15,.46),.023,0.,_rand(4.,11.))
	if lod==1 and not near_lens:
		# A thinner, cooler wisp hangs above the last flash as the vehicle moves on.
		var drift := WIND*.77+flank*_rand(-.54,.54)
		for i in 5:
			var f := float(i)/4.
			var v := front*lerpf(.42,2.35,f)+Vector3.UP*_rand(.38,.91)
			_emit(VAPOR,p+front*f*.81,v,drift+Vector3.UP*.83,.92,_rand(.91,1.53),
					.29*k,.84*k,1.64,.57,.124+(1.-f)*.19)
	_snow_fan(p,flank,k,lod)


func contact(p: Vector3, normal: Vector3, dir: Vector3, grade: int) -> void:
	var lod := _lod(p)
	if lod==0: return
	var face := normal.normalized()
	if face==Vector3.ZERO: face=Vector3.UP
	var point := p+face*.13
	var sweep := dir.normalized().bounce(face)
	if grade==0:
		# An icy glint with a narrow, rapidly departing tail.
		_light_burst(point,4.6,4.5,.117,Color(.73,.88,1.))
		_emit(GLINT,point,sweep*1.9,Vector3.ZERO,1.,.134,1.81,.83,.69,.77)
		_emit(COOL_SPARK,point,sweep*39.,Vector3.DOWN*6.,.87,.32,.079,0.,23.)
		for i in 22/lod:
			var chip := sweep*_rand(8.,32.) + _ring(_rand(1.,5.)) + Vector3.UP*_rand(-2.,5.)
			_emit(COOL_SPARK,point,chip,Vector3.DOWN*9.,1.48,
					_rand(.15,.48),_rand(.021,.049),0.,_rand(5.,17.))
		for i in 6/lod:
			_emit(7,point,sweep*_rand(.6,8.)+_ring(.84),WIND,2.,_rand(.34,.67),
					.27,.76,1.,.53)
		return
	# The other three results progress from a blunt silver burst to a smoky flash.
	var k := .52+grade*.25
	var scatter := grade==1
	_light_burst(point,4.8*k,7.*k,.18*k,Color(1.,.86,.62) if scatter else Color(1.,.41,.12))
	_emit(GLINT if scatter else 8,point,face*1.2,Vector3.ZERO,1.,.14*k,2.46*k,1.14*k,1.,.68)
	for i in 32/lod:
		var chip := _ring(_rand(2.,9.)) + Vector3.UP*_rand(-5.,8.)
		chip = chip.slide(face)+face*_rand(1.,4. if scatter else 10.)
		_emit(COOL_SPARK if scatter and i%2==0 else 2,point,chip*k,Vector3.DOWN*13.,
				1.4,_rand(.2,.62),_rand(.023,.051),0.,_rand(3.,10.))
	for i in maxi(2,9/lod):
		var v := face*_rand(.25,3.)+_ring(1.24)+Vector3.UP*_rand(.46,2.6)
		var smoke_type := VAPOR if scatter else (5 if grade==2 else 0)
		_emit(smoke_type,point,v*k,WIND*.56,1.5,_rand(.5,1.3)*k,.44*k,
				_rand(.67,1.42)*k,1.14,.76)
	if scatter: return
	for i in (8 if grade==2 else 16)/lod:
		var v := face*_rand(1.,6.)+_ring(3.4)+Vector3.UP*_rand(-1.,5.)
		_emit(3,point,v,Vector3.DOWN*16.,.73,_rand(.31,.8),_rand(.023,.096),0.,1.94)
	for i in maxi(2,(4 if grade==2 else 8)/lod):
		var plume := face*_rand(1.9,6.)+_ring(1.69)+Vector3.UP*_rand(-1.,3.)
		_emit(JET,point,plume,Vector3.UP,3.3,_rand(.15,.3)*k,
				_rand(.3,.6)*k,.41*k,1.51,.73)


# One local plane per impact keeps tumbling fragments on the ground without
# per-particle scene queries. On a wall or wreck, find the floor at its foot.
func _landing(p: Vector3, face: Vector3) -> Plane:
	if face.y>.61: return Plane(face,p)
	var parent := get_parent()
	var floor_y := p.y-1.48
	if parent and "field" in parent and parent.field and parent.field.has_method("h"):
		floor_y = minf(p.y,parent.field.h(p.x,p.z))
	return Plane(Vector3.UP,floor_y)


func scenery(p: Vector3, normal: Vector3, direction: Vector3, material: String) -> void:
	var lod := _lod(p)
	# Leave room for a simultaneous vehicle hit when a volley lands.
	if lod==0 or _live.size()>CAPACITY-128: return
	var surface: int = SURFACES.get(material,Surface.SNOW)
	var snow := surface==Surface.SNOW
	var dirt := surface==Surface.DIRT
	var ice := surface==Surface.ICE
	var wreck := surface==Surface.WRECK
	var flat := snow or dirt or ice
	var face := normal.normalized()
	if face==Vector3.ZERO: face=Vector3.UP
	var tangent := direction.normalized().slide(face)
	var drift := tangent*_rand(1.67,4.62)
	if tangent.length_squared()<.001:
		tangent = face.cross(Vector3.RIGHT if absf(face.y)>.8 else Vector3.UP)
	var along := tangent.normalized().rotated(face,_rand(-.21,.21))
	var side := along.cross(face)
	var center := p+face*.093
	var strength := _rand(.88,1.14)
	var lift: float = [1.16,1.,.74,.58,.41][surface]*strength
	var gust := WIND*_rand(.68,1.32)
	var kind := POWDER+surface
	var cam := get_viewport().get_camera_3d()
	var near_lens := cam and p.distance_to(cam.global_position)*tan(deg_to_rad(cam.fov)*.5)<1.9
	var cloud_lod := maxi(2,lod) if near_lens else lod

	# Low sheets skim the snow and ice. Against a wall they peel off and fall.
	var skirts := maxi(3,(12 if flat else 8)/cloud_lod)
	for i in skirts:
		var radial := along.rotated(face,(i+_rand(-.38,.38))*TAU/skirts)
		var speed := _rand(3.7,9.31)*(1.34 if ice else (1. if flat else .61))
		var v := radial*speed + drift*.52 + face*(_rand(.31,1.02) if flat else _rand(1.,3.2))
		var acc := gust*.58 + Vector3.DOWN*(.48 if flat else 2.16)
		_emit(kind,center+radial*_rand(.01,.42),v,acc,1.93,
				_rand(.77,1.62),_rand(.87,1.67),_rand(1.41,3.41),
				.46 if flat else .89,.66,_rand(.014,.092))

	# Uneven, elongated sprays break into slower drifting clouds. Vary the
	# spread once per impact as well as within each plume.
	var fans := maxi(2,(_rng.randi_range(5,8) if flat else 4)/cloud_lod)
	var fan_span := _rand(1.59,2.97)
	for i in fans:
		var a := ((i+_rand(.16,.84))/fans-.5)*fan_span
		var d := along*cos(a)+side*sin(a)
		var throw_v := d*_rand(2.,8.)*(1.42 if ice else .91) + drift*.65
		var jet := face*_rand(6.1,13.1)*lift + throw_v
		var start := center+d*_rand(.01,.37)
		var delay := _rand(0.,.059)
		var fall := Vector3.DOWN*(1.8 if snow else 4.3)
		_emit(kind,start,jet,gust*.53+fall,2.04,_rand(.51,.98),
				_rand(.38,.94),_rand(.87,1.66),_rand(1.93,3.26),.85,delay)
		if cloud_lod==1:
			_emit(kind,start,jet*.56,gust*.66+fall,1.91,_rand(.64,1.32),
					_rand(.56,1.01),_rand(.98,1.68),1.58,.73,delay+.026)
		var rise := Vector3.UP*(1.2 if wreck else .32)
		_emit(kind,start,jet*.32+rise,gust+fall*.24,1.24,
				_rand(1.51,2.59) if not ice else _rand(.81,1.64),
				_rand(.75,1.44),_rand(1.38,2.91),1.09,.73,delay+.041)
	# The dense core appears immediately, before the slower edges rise.
	_emit(POWDER+Surface.DIRT if snow else kind,center,face*2.36+drift*.58,
			gust*.65,1.12,_rand(.69,1.13),1.19,1.85,1.06,.81)

	# Lightweight fragments share the same projected batch as the smoke.
	var ground := _landing(p,face)
	var chips := (27 if wreck else 44)/lod
	for i in chips:
		var radial := along.rotated(face,_rand(-PI,PI))
		var v := radial*_rand(1.3,8.6) + drift + face*_rand(2.8,12.)*lift
		var size := _rand(.038,.18)*strength
		var stretch := _rand(1.59,3.28) if ice else _rand(.79,1.81)
		if lod>1: size=maxf(size,.097)
		var gravity := Vector3.DOWN*_rand(12.,16.6)
		_emit(CLUMP+surface,center+radial*.088,v,gust*.37+gravity,
				_rand(.34,.66),_rand(1.31,2.18),size,0.,stretch,1.,_rand(0.,.076),ground)

	if wreck:
		_light_burst(center,4.1,4.8,.13)
		_emit(8,center,face,Vector3.ZERO,0.,.139,1.64,.87,1.,.69)
		for i in 22/lod:
			var chip := face*_rand(1.1,5.9)+along*_rand(-5.,11.)+side*_rand(-9.,9.)
			_emit(2,center,chip+drift,Vector3.DOWN*12.,1.17,
					_rand(.32,.92),_rand(.023,.06),0.,_rand(5.,12.))
	elif ice:
		_emit(GLINT,center,face*1.6,Vector3.ZERO,0.,.12,1.81,.93,.5,.57)
		for i in 12/lod:
			var glint := face*_rand(.3,2.3)+along*_rand(3.,13.)+side*_rand(-8.,8.)
			_emit(COOL_SPARK,center,glint+drift,Vector3.DOWN*8.,1.84,
					_rand(.12,.34),.033,0.,_rand(3.,8.),.61)


func warning(p: Vector3) -> void:
	# Short pulses follow the moving unit. Old pulses drift free and expire.
	var lod := _lod(p)
	if lod==0: return
	var center := p+_ring(_rand(.02,.34))
	var rise := Vector3.UP*_rand(1.54,2.62)+_ring(.56)
	_emit(0,center+Vector3.UP*.26,rise,WIND,.74,_rand(.85,1.14),
			.63,1.16,1.23,.79)
	_emit(1,center,rise*.72,WIND*.57,.43,_rand(.26,.43),.64,.39,1.74,.97)
	for i in maxi(1,4/lod):
		_emit(2,center,rise*1.42+_ring(1.49),WIND-Vector3.UP*2.2,.81,
				_rand(.4,.81),_rand(.022,.049),0.,_rand(2.,5.))


func cookoff(p: Vector3) -> void:
	var lod := _lod(p)
	if lod==0: return
	var up := Vector3.UP
	_light_burst(p+up,26.,47.,.96)
	_emit(8,p+up,up*5.,Vector3.ZERO,1.,.31,9.,6.)
	_emit(8,p+up*2.,up*4.,Vector3.ZERO,1.,.36,7.,6.,1.,.71,.175)
	# Lift the core first. The rolling edges swell and darken above it.
	for i in maxi(10,24/lod):
		var lane := _ring(_rand(.1,1.29))
		var v := lane*_rand(1.,6.) + up*_rand(7.,22.)
		var delay := _rand(.0,.246)
		_emit(JET,p+lane,v,WIND+up*2.7,2.53,_rand(.41,.94),_rand(.9,2.2),
				_rand(1.74,3.33),_rand(1.16,2.09),.98,delay)
		_emit(ROLL,p+lane+up*.75,v*.88,WIND+up,1.49,_rand(2.67,5.12),
				_rand(1.56,3.23),_rand(3.35,7.07),1.06,.89,delay+.094)
	# A handful of asymmetric streaks leave staggered smoke knots in their wake.
	var rays := maxi(4,9/lod)
	for i in rays:
		var axis := Vector3.RIGHT.rotated(up,(i+_rand(-.42,.42))*TAU/rays)
		var dart := axis*_rand(6.,18.) + up*_rand(9.,25.)
		var delay := _rand(0.,.165)
		var start := p+up+axis*_rand(.38,1.)
		_emit(2,start,dart,-up*11.,.63,_rand(.63,1.19),.086,0.,9.,1.,delay)
		for j in (7 if lod==1 else 4):
			var t := (j+.5)*.071
			var trail := start+dart*(t*(1.-.31*t))-up*5.3*t*t
			_emit(TRAIL,trail,dart*.12,WIND*.39,1.8,_rand(.69,1.66),
					.99-t,1.28,clampf(dart.length()*.18,2.,4.),.71,delay+t)
	for i in 66/lod:
		var v := _ring(_rand(1.,18.))+up*_rand(-1.,19.)
		_emit(2 if i%3 else 3,p+up,v,-up*13.,.89,_rand(.63,2.27),
				_rand(.032,.073) if i%3 else _rand(.07,.23),0.,_rand(4.,12.) if i%3 else 2.09)
	_snow_fan(p,Vector3.RIGHT,1.68,lod)


func blast(p: Vector3, kind: String) -> void:
	var kill := kind == "kill"
	var shot := kind == "shot"
	var snow := kind == "snow"
	if not snow:
		var strength := 2.55 if kill else (1.0 if shot else .57)
		_light_burst(p, 10. * strength, 13. * strength, .31 * strength)
		_emit(8,p,Vector3.ZERO,Vector3.ZERO,0.,.13*strength,5.*strength,3.*strength)
		for i in (24 if kill else 10):
			var v := _ring(_rand(.8,5.)) + Vector3.UP*_rand(-1.,5.)
			_emit(1,p,v*strength,Vector3.UP,3.5,_rand(.19,.39)*strength,
					.66*strength,_rand(.45,1.32)*strength)
		for i in (62 if kill else (16 if shot else 43)):
			var v := _ring(_rand(1.,12.)) + Vector3.UP*_rand(-3.1,10.)
			_emit(2,p,v*sqrt(strength),Vector3.DOWN*11.,1.25,_rand(.24,.94),
					_rand(.017,.046),0.,_rand(3.,9.))
	if snow or kill:
		for i in (100 if kill else 68):
			var v := _ring(_rand(.25,6.)) + Vector3.UP*_rand(1.,12.)
			_emit(3,p,v*(1.52 if kill else 1.),Vector3.DOWN*15.,.59,
					_rand(.52,2.13),_rand(.035,.157),0.,_rand(.74,2.21))
	if snow or shot or kill:
		for i in 16:
			var dir := _ring(1.)
			var v := dir*_rand(2.,10.) + Vector3.UP*_rand(.2,1.)
			var h := Vector3.DOWN*1.14 if shot else Vector3.ZERO
			_emit(7,p+h+dir*_rand(.01,.96),v,WIND*.63,1.65,_rand(.66,1.87),
					_rand(.64,1.42),_rand(.9,2.25),.59,.68)
	for i in (28 if kill else (16 if snow else 8)):
		var v := _ring(_rand(.17,4.)) + Vector3.UP*_rand(.9,7. if snow else 3.)
		var type := 0 if kill else (7 if snow and i%3==0 else 5)
		_emit(type,p,v,WIND*.38,.87,_rand(2.,4.6) if kill else _rand(.8,2.48),
				_rand(.45,1.44),_rand(2.,4.4) if kill else _rand(.68,2.16),1.15)


# Heavy naval shells and drones: a broad flash, a leaning column of soil and a
# dark cloud that hangs over the crater for a few seconds.
func heavy_burst(p: Vector3, strength := 1.) -> void:
	var lod := _lod(p)
	if lod==0 or _live.size()>CAPACITY-90: return
	var up := Vector3.UP
	var k := strength
	_light_burst(p, 21.*k, 27.*k, .42)
	_emit(8,p,Vector3.ZERO,Vector3.ZERO,0.,.17,9.5*k,5.*k)
	for i in 14/lod:
		_emit(1,p,(_ring(_rand(.6,5.))+up*_rand(.5,8.))*k,up,3.1,_rand(.26,.55),1.3*k,_rand(1.1,2.7)*k)
	for i in 34/lod:
		_emit(2,p,_ring(_rand(2.,15.))+up*_rand(3.,17.),Vector3.DOWN*11.,1.05,_rand(.5,1.4),_rand(.03,.075),0.,_rand(3.,8.))
	for i in 18/lod:
		var lift := _rand(7.,19.)
		_emit(7,p+_ring(_rand(0.,.9)*k),(up*lift+_ring(_rand(.3,3.4)))*k,Vector3.DOWN*8.,1.5,
				_rand(1.1,2.1),_rand(.7,1.4)*k,_rand(1.5,3.1)*k,.82,.8,_rand(0.,.08))
	for i in 12/lod:
		var axis := _ring(1.)
		_emit(7,p+axis*_rand(.3,1.3),axis*_rand(5.,13.)*k+up*_rand(.4,1.8),WIND*.6,1.8,
				_rand(1.1,2.4),_rand(.9,1.8)*k,_rand(1.6,3.2)*k,.62,.7)
	for i in 9/lod:
		_emit(0,p+up*_rand(.4,2.2),_ring(_rand(.2,2.2))+up*_rand(1.4,5.),WIND*.4,.8,
				_rand(2.6,5.2),_rand(1.2,2.3)*k,_rand(2.6,4.8)*k,.9)


# A shell strikes open water: a tall white column, a ring of spray and drops
# that fall back. The vapour kinds here stay white on every regional palette.
func splash(p: Vector3, strength := 1.) -> void:
	var lod := _lod(p)
	if lod==0 or _live.size()>CAPACITY-90: return
	var up := Vector3.UP
	var k := strength
	for i in maxi(4,13/lod):
		var v := up*_rand(9.,21.)*k+_ring(_rand(.1,1.7))
		_emit(18,p+_ring(_rand(.0,.4)*k),v,Vector3.DOWN*11.,1.15,_rand(.9,1.6),
				_rand(.45,.95)*k,_rand(1.,2.1)*k,_rand(1.5,2.9),.86,_rand(0.,.10))
	var spokes := maxi(6,14/lod)
	for i in spokes:
		var axis := Vector3.RIGHT.rotated(up,(i+_rand(-.4,.4))*TAU/spokes)
		_emit(18,p+axis*.6*k,axis*_rand(3.,7.5)*k+up*_rand(1.,3.),Vector3.DOWN*3.,1.9,
				_rand(.7,1.5),_rand(.7,1.3)*k,_rand(1.4,2.7)*k,.62,.7,_rand(.02,.12))
	for i in 30/lod:
		var v := _ring(_rand(1.,6.5))*k+up*_rand(5.,16.)*k
		_emit(3,p,v,Vector3.DOWN*15.,.5,_rand(.6,1.6),_rand(.04,.12),0.,1.7,.8)


func fire(p: Vector3, scale_factor: float = 1.0, wreck := false, life := 0.) -> void:
	var f := Burn.new()
	f.p = p
	f.size = scale_factor
	f.brief = life>0. and life<65.
	if wreck:
		# Simulation time also advances while a source is outside the frustum.
		f.retires = _clock + (life if life>0. else _rand(106.,120.))
		_next_retirement = minf(_next_retirement,f.retires)
	# The camera may still be on the previous map when a battle is being set up.
	if _clock == 0.: f.sleeping = 6.1
	_flames.append(f)


func _wake(f: Burn, lod: int, period: int) -> void:
	# Reconstruct only the missing part of the plume. A few older smoke
	# samples span the whole column even after a sudden camera turn.
	var steps := int(f.sleeping/BURN_STEP)
	f.sleeping = 0.
	var stride := maxi(12,period)
	for i in range(2,steps+1,stride):
		var begin := _live.size()
		_stoke(f,lod,i<19,true)
		for j in range(begin,_live.size()):
			var b := _live[j]
			b.age = i*BURN_STEP
			if b.age>=b.duration:continue
			var terminal := b.acc/b.drag
			var decay := exp(-b.drag*b.age)
			b.p += terminal*b.age+(b.v-terminal)*(1.-decay)/b.drag
			b.v = terminal+(b.v-terminal)*decay


func _stoke(f: Burn, lod: int, flame: bool, plume: bool) -> void:
	var spark := flame and lod==1 and f.sequence%2==0
	if not flame and not plume: return
	var k := f.size*(.52+.48*f.heat)
	var center := f.p+_ring(_rand(.0,.78)*k)
	var v := _ring(_rand(.1,.56))+Vector3.UP*_rand(1.37,2.9)
	if flame:
		_emit(1,center,v*k,(WIND*.94+Vector3.UP*1.4)*k,.38,
				_rand(maxf(.47,lod*BURN_STEP+.06),1.09),(_rand(.69,1.58)+.12*(lod-1))*k,
				_rand(.01,.41)*k,_rand(1.28,1.93),f.heat)
	if spark:
		_emit(2,center,(v*1.33+_ring(.91))*k,(WIND+Vector3.UP*.55)*k,.34,
				_rand(.73,1.65),_rand(.018,.043)*k,0.,2.68,f.heat)
	if plume:
		_emit(0,center+Vector3.UP*.62*k,v*k,(WIND+Vector3.UP*1.15)*k,.43,
				_rand(4.8,7.84),(_rand(1.22,2.11)+.1*(lod-1))*k,_rand(3.,6.2)*k,1.11,.86*sqrt(f.heat))


func _fires(dt: float, origin: Vector3, facing: Basis, max_x: float, max_y: float) -> void:
	if _clock>=_next_retirement:
		_next_retirement = INF
		for i in range(_flames.size()-1,-1,-1):
			var expires := _flames[i].retires
			if expires<=_clock:_flames.remove_at(i)
			else:_next_retirement = minf(_next_retirement,expires)
	_nearby.clear()
	for i in _flames.size():
		var f := _flames[i]
		var delta := origin-f.p
		var depth := delta.dot(facing.z)
		# Leave room for rising smoke, light spill, and camera pans. Existing
		# billows finish normally when their source moves out of view.
		var pad := 32.*f.size + .16*maxf(0.,depth)
		if depth < -32.*f.size or depth > MAX_DEPTH+32.*f.size or \
				absf(delta.dot(facing.x)) > max_x*maxf(0.,depth)+pad or \
				absf(delta.dot(facing.y)) > max_y*maxf(0.,depth)+pad:
			f.sleeping = minf(6.1,f.sleeping+dt)
			continue
		var d2 := delta.length_squared()
		if f.retires<INF: f.heat = smoothstep(0.,65. if not f.brief else 9.,f.retires-_clock)
		if d2<22500. and f.heat>.08:
			_nearby.append((int(d2)<<16)|i)
		var lod := 1 if d2<729. else (2 if d2<2704. else (4 if d2<18496. else 7))
		# Beyond 210 and 320 units let wider, longer-lived shapes carry the
		# silhouette. Optical views retain the original billow cadence.
		if max_y>.23 and d2>44100.:lod = 10 if d2<102400. else 12
		var period := 2 + (2*lod if lod>=4 and max_y>.23 else lod)
		if f.sleeping>.2:
			_wake(f,lod,period)
			# A pan can wake a whole village together. Stagger subsequent
			# emissions so those sources don't all spike on the same frames.
			f.sequence = i*13
			f.timer = fmod(i*.618,1.)*BURN_STEP
		else:
			f.sleeping = 0.
		f.timer -= minf(dt,.13)
		while f.timer <= 0.:
			f.timer += BURN_STEP*(1.+(1.-f.heat)*3.)
			_stoke(f,lod,f.sequence%lod==0,f.sequence%period==0)
			f.sequence += 1
	_nearby.sort()
	var count := mini(_nearby.size(),BURN_LIGHTS)
	for i in count:
		var f := _flames[_nearby[i]&65535]
		var p := f.p+Vector3.UP*f.size
		if i>=_lamps.size():_lamps.append(_lamp(p,7.7*f.size,6.))
		var lamp := _lamps[i]
		if lamp.position!=p:
			lamp.position = p
			lamp.omni_range = 7.7*f.size
		if not lamp.visible:lamp.show()
		lamp.light_energy = (5.7 + sin(_clock*17.+f.p.z)*1.22 + sin(_clock*29.+f.p.x)*.81)*f.size*f.heat*f.heat
	for i in range(count,_lamps.size()):
		if _lamps[i].visible:_lamps[i].hide()


func smoke(p: Vector3) -> void:
	for i in 43:
		var dir := _ring(1.)
		var v := dir*_rand(.11,3.7)+Vector3.UP*_rand(.25,2.55)
		_emit(4,p+Vector3.UP*_rand(.35,1.41)+dir*_rand(.11,1.05),v,WIND*.018,
				.88,_rand(10.9,12.18),_rand(2.,3.58),_rand(2.4,4.1),.9,1.0)


func puff(p: Vector3, exhaust: bool = false) -> void:
	var v := _ring(.26) + Vector3.UP*(.64 if exhaust else .24)
	_emit(6 if exhaust else 7,p,v,WIND*.81,.86,_rand(.62,1.34),
			.37 if exhaust else .51,_rand(.53,1.05),.91 if exhaust else .64,.77)


func _process(dt: float) -> void:
	_clock += dt
	for flash in _bursts:
		if flash.left<=0.:continue
		flash.left -= dt
		if flash.left<=0.:
			flash.lamp.hide()
			continue
		var fade := flash.left/flash.duration
		flash.lamp.light_energy = flash.energy*fade*fade*fade*fade
	var cam := get_viewport().get_camera_3d()
	var origin := cam.global_position if cam else Vector3.ZERO
	var facing := cam.global_basis if cam else Basis.IDENTITY
	var max_y := tan(deg_to_rad(cam.fov)*.5) if cam else 1.
	var view := get_viewport().get_visible_rect().size
	var max_x := max_y*view.x/maxf(1.,view.y)
	if not _flames.is_empty():_fires(dt,origin,facing,max_x,max_y)
	if _live.is_empty():return
	var count := 0
	var drawn := 0
	var covering := 0
	_visible.resize(_live.size())
	for b in _live:
		var key := b.advance(dt,origin,facing,max_x,max_y)
		if key == -2:
			_spare.append(b)
			continue
		if _live[count] != b:
			_live[count] = b
		count += 1
		if key<0: continue
		if b.covers_view: covering += 1
		_visible[drawn] = key | (count-1)
		drawn += 1
	_live.resize(count)
	_visible.resize(drawn)
	_visible.sort()
	var first := 0
	if covering >= 4:
		# Four near, opaque billows already hide everything behind them.
		var layers := 0
		for j in range(drawn-1,-1,-1):
			var front := _live[_visible[j] & SLOT_MASK]
			if front.kind==4 and front.covers_view:
				layers += 1
				if layers==4:
					first = j
					break
	if drawn-first>=BULK_MIN:
		# MultiMesh 3D buffer = three transform rows followed by custom RGBA.
		for i in range(first,drawn):
			var b := _live[_visible[i] & SLOT_MASK]
			var shape := b.shape
			var pos := b.p
			var custom := b.custom
			var offset := (i-first)*STRIDE
			_packed[offset] = shape.x
			_packed[offset+3] = pos.x
			_packed[offset+4] = shape.y
			_packed[offset+5] = shape.z
			_packed[offset+7] = pos.y
			_packed[offset+11] = pos.z
			_packed[offset+12] = custom.r
			_packed[offset+13] = custom.g
			_packed[offset+14] = custom.b
			_packed[offset+15] = custom.a
		_sprites.buffer = _packed
	else:
		for i in range(first,drawn):
			var b := _live[_visible[i] & SLOT_MASK]
			var shape := b.shape
			var frame := Basis(Vector3(shape.x,shape.y,0.),Vector3(0.,shape.z,0.),Vector3.BACK)
			_sprites.set_instance_transform(i-first,Transform3D(frame,b.p))
			_sprites.set_instance_custom_data(i-first,b.custom)
	_sprites.visible_instance_count = drawn-first
