extends Node3D
## Static and fractured beams share a single MultiMesh. Only airborne fragments
## are touched after impact. A second, transient batch draws splinters and snow.
const CELL := 6.0
const RADIUS := 1.77
const DOWN := 9.81
const MAX_CHIPS := 168

class Timber:
	var a: Vector3
	var b: Vector3
	var size: Vector2
	var tint: float
	var support := false
	var snapped := false

class Fragment:
	var slot: int
	var start: Vector3
	var end: Vector3
	var from_q: Quaternion
	var to_q: Quaternion
	var span: Vector3
	var spin: float
	var duration: float
	var time := 0.0

class Chip:
	var start: Vector3
	var speed: Vector3
	var size: Vector3
	var tint: Color
	var duration: float
	var time := 0.0

var _timbers: Array[Timber] = []
var _flying: Array[Fragment] = []
var _chips: Array[Chip] = []
var _cells := {}
var _posts := {}
var _beams: MultiMesh
var _dust: MultiMesh
var _rng := RandomNumberGenerator.new()
var _field: Node3D
var _used := 0

const SURFACE := """
shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec4 attr;
void vertex() {
	attr=INSTANCE_CUSTOM;
	local=VERTEX;
	// The middle of a snapped board reveals light, splintered end-grain.
	if (attr.z!=0.0 && attr.y<.5) {
		float bite=fract(sin(dot(floor(VERTEX.xy*7.0+.5),vec2(8.27,16.91))+attr.x)*736.81);
		float edge=smoothstep(.2,.45,VERTEX.z*attr.z);
		VERTEX.z-=attr.z * edge * bite * .098;
	}
}
void fragment() {
	vec3 lumber=vec3(.123,.076,.042);
	if(attr.y>.5) {
		ALBEDO=(attr.y>1.5?vec3(.62,.69,.76):vec3(.43,.235,.091))*attr.x;
	} else {
		vec3 normal=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
		vec2 uv=vec2((local.x+local.y)*.36+attr.x,local.z*.05);
		float wood=texture(grain,uv).r;
		float age=texture(grain,local.xz*.6+local.y*.3+attr.x).r;
		vec3 brown=lumber*attr.x*(.38+wood*.7+age*.47);
		float fresh=smoothstep(.425,.49,local.z*attr.z);
		brown=mix(brown,vec3(.46,.26,.105)*(.47+wood),fresh);
		float crest=mix(local.y,local.z,step(1.45,attr.w));
		float drift=attr.w>1.45 ? smoothstep(.445,.49,crest+age*.083-.041) : smoothstep(.31,.45,crest+age*.24-.12);
		float ice=max(drift,smoothstep(.55,.85,normal.y+age*.38-.22))*min(1.,attr.w);
		ALBEDO=mix(brown,vec3(.62,.71,.78)*(.72+age*.51),ice);
	}
	SPECULAR=.16;
	ROUGHNESS=.93;
}
"""

func _ready() -> void:
	_field = get_parent()
	set_process(false)

func _insert(a:Vector3,b:Vector3,support:bool) -> void:
	var wood := Timber.new()
	wood.a=a
	wood.b=b
	wood.support=support
	wood.size=Vector2(.173,.168) if support else Vector2(.094,.16)
	wood.tint=.78+.47*absf(sin(a.z*4.51+a.x*1.02+a.y*6.73))
	var index:=_timbers.size()
	_timbers.append(wood)
	# Pre-expand the cells once. A moving sample needs just one lookup.
	var x0:=floori((a.x-RADIUS-.09)/CELL)
	var x1:=floori((a.x+RADIUS)/CELL)
	var z0:=floori((a.z-RADIUS)/CELL)
	var z1:=floori((b.z+RADIUS)/CELL)
	for x in range(x0,x1+1):
		for z in range(z0,z1+1):
			var cell:=Vector2i(x,z)
			if not _cells.has(cell):_cells[cell]=[]
			_cells[cell].append(index)

func add_span(a:Vector3,b:Vector3) -> void:
	# Adjacent spans share their posts. Rail grades follow the sloping field.
	for p in [a,b]:
		var key:=Vector2i(roundi(p.x),roundi(p.z))
		if _posts.has(key):continue
		_posts[key]=true
		_insert(p-Vector3.UP*.245,p+Vector3.UP*1.398,true)
	for h in [.47,1.05]:
		var off:=Vector3(.081,h,0.)
		_insert(a+off,b+off,false)

func _batch(mesh:Mesh,count:int,material:Material,dust:bool) -> MultiMesh:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=mesh
	mm.instance_count=count
	mm.visible_instance_count=0
	var obj:=MultiMeshInstance3D.new()
	obj.multimesh=mm
	obj.material_override=material
	obj.name="WoodChips" if dust else "SplitRails"
	if dust:obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	return mm

func compile(grain:Texture2D) -> void:
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=SURFACE
	mat.set_shader_parameter("grain",grain)
	var board:=BoxMesh.new()
	board.subdivide_height=2
	board.subdivide_width=2
	_beams=_batch(board,_timbers.size()*2,mat,false)
	# Eight irregular triangular facets keep the liberated powder and wood
	# chips angular without turning them into a shower of little cubes.
	var shards:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var ring:=[Vector3(.48,-.14,.08),Vector3(.02,-.02,.54),Vector3(-.58,.1,-.08),Vector3(.02,.15,-.48)]
	for i in 4:
		for face in [[Vector3(.03,.57,.1),ring[i],ring[(i+1)%4]],[Vector3(-.11,-.41,.02),ring[(i+1)%4],ring[i]]]:
			var n:Vector3=(face[2]-face[0]).cross(face[1]-face[0]).normalized()
			for v in face:
				shards.append(v)
				normals.append(n)
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=shards
	arr[Mesh.ARRAY_NORMAL]=normals
	var fragment:=ArrayMesh.new()
	fragment.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	_dust=_batch(fragment,MAX_CHIPS,mat,true)
	_posts.clear()
	restore()

func _orientation(d:Vector3) -> Basis:
	return Basis.looking_at(-d,Vector3.FORWARD if absf(d.normalized().y)>.94 else Vector3.UP)

func _fixed(index:int,a:Vector3,b:Vector3,s:Vector2,color:Color) -> void:
	var basis:=_orientation(b-a).scaled_local(Vector3(s.x,s.y,a.distance_to(b)))
	_beams.set_instance_transform(index,Transform3D(basis,(a+b)*.5))
	_beams.set_instance_custom_data(index,color)

func restore() -> void:
	if not _beams:return
	set_process(false)
	_rng.seed=47612
	_flying.clear()
	_chips.clear()
	_used=_timbers.size()
	for i in _used:
		var w:=_timbers[i]
		w.snapped=false
		_fixed(i,w.a,w.b,w.size,Color(w.tint,0.,0.,2. if w.support else 1.))
	_beams.visible_instance_count=_used
	_dust.visible_instance_count=0

func _launch(index:int,a:Vector3,b:Vector3,w:Timber,sign_z:float,direction:Vector3) -> void:
	var piece:=Fragment.new()
	var axis:=b-a
	piece.start=(a+b)*.5
	piece.slot=index
	piece.span=Vector3(w.size.x,w.size.y,axis.length())
	var shove:=direction.rotated(Vector3.UP,_rng.randf_range(-.67,.67))
	var travel:=_rng.randf_range(.66,1.79) if w.support else _rng.randf_range(1.16,2.96)
	var landing:=piece.start+shove*travel
	var flat:=shove if w.support else Vector3.BACK
	flat=flat.rotated(Vector3.UP,_rng.randf_range(-1.09,1.09))
	var left:=landing-flat*axis.length()*.5
	var right:=landing+flat*axis.length()*.5
	left.y=_field.h(left.x,left.z)
	right.y=_field.h(right.x,right.z)
	piece.end=(left+right)*.5+Vector3.UP*(.092 if w.support else .068)
	piece.from_q=_orientation(axis).get_rotation_quaternion()
	var rest:=_orientation(right-left).rotated((right-left).normalized(),PI*.5+_rng.randf_range(-.19,.19))
	piece.to_q=rest.get_rotation_quaternion()
	piece.spin=_rng.randf_range(-1.15,1.15)
	var lift:=_rng.randf_range(1.35,3.12)
	piece.duration=(lift+sqrt(maxf(.03,lift*lift+2.*DOWN*(piece.start.y-piece.end.y))))/DOWN
	_beams.set_instance_custom_data(index,Color(w.tint,0.,sign_z,.19))
	_flying.append(piece)
	_render(piece,0.)

func _render(piece:Fragment,dt:float) -> bool:
	piece.time+=dt
	var t:=minf(1.,piece.time/piece.duration)
	var ease:=t*(1.58-.58*t)
	var p:=piece.start.lerp(piece.end,t)
	p.y+=.5*DOWN*piece.duration*piece.duration*t*(1.-t)
	# A short damped bounce leaves the board flush with the local slope.
	var bounce:=clampf((piece.time-piece.duration)/.185,0.,1.)
	p.y+=sin(PI*bounce)*.071
	var rot:=Basis(piece.from_q.slerp(piece.to_q,ease))
	rot=rot.rotated(rot.z,piece.spin*sin(PI*t)+.12*sin(PI*bounce))
	_beams.set_instance_transform(piece.slot,Transform3D(rot.scaled_local(piece.span),p))
	return bounce>=1.

func _scatter(at:Vector3,direction:Vector3) -> void:
	for i in 13:
		if _chips.size()>=MAX_CHIPS:return
		var chip:=Chip.new()
		var ice:=i%3!=0
		chip.tint=Color(_rng.randf_range(.67,1.3),2. if ice else 1.,0.,0.)
		chip.start=at
		chip.size=(Vector3(.055,.039,.053) if ice else Vector3(.023,.042,.222))*_rng.randf_range(.68,1.63)
		chip.speed=direction.rotated(Vector3.UP,_rng.randf_range(-1.36,1.36))*_rng.randf_range(.86,4.1)
		chip.speed.y=_rng.randf_range(.9,3.68)
		chip.duration=_rng.randf_range(.41,.82)
		_chips.append(chip)

func crush(p:Vector3) -> bool:
	var cell:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
	if not _cells.has(cell):return false
	var changed:=false
	for index in _cells[cell]:
		var w:=_timbers[index]
		if w.snapped:continue
		var dx:=w.a.x-(0. if w.support else .081)-p.x
		var dz:=clampf(p.z,w.a.z,w.b.z)-p.z
		if dx*dx+dz*dz>RADIUS*RADIUS or absf(w.a.y-p.y)>3.2:continue
		w.snapped=true
		changed=true
		var push:=Vector3(dx,0,dz).normalized() if absf(dx)+absf(dz)>.02 else Vector3.RIGHT
		var joint:=w.a.lerp(w.b,_rng.randf_range(.39,.61))
		if w.support:
			joint=w.a+Vector3.UP*_rng.randf_range(.37,.52)
			_fixed(index,w.a,joint,w.size,Color(w.tint,0.,1.,0.))
		else:
			_launch(index,w.a,joint,w,1.,push)
		_launch(_used,joint,w.b,w,-1.,push)
		_used+=1
		_scatter(joint,push)
	if changed:
		_beams.visible_instance_count=_used
		set_process(true)
	return changed

func _process(dt:float) -> void:
	if _field.get_parent().get("mode") in ["pause","guide","history","settings"]:return
	var count:=0
	for piece in _flying:
		if not _render(piece,dt):
			_flying[count]=piece
			count+=1
	_flying.resize(count)
	count=0
	for chip in _chips:
		chip.time+=dt
		if chip.time>=chip.duration:continue
		var t:=chip.time
		var p:=chip.start+t*chip.speed+Vector3.DOWN*(.5*DOWN*t*t)
		var size:=chip.size*(1.-smoothstep(.66,1.,t/chip.duration))
		var rot:=Basis(chip.speed.normalized(),t*10.).scaled_local(size)
		_dust.set_instance_transform(count,Transform3D(rot,p))
		_dust.set_instance_custom_data(count,chip.tint)
		_chips[count]=chip
		count+=1
	_chips.resize(count)
	_dust.visible_instance_count=count
	if count==0 and _flying.is_empty():set_process(false)
