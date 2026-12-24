extends RefCounted
## One cached draw per turret kit, plus a pair of pontoons only while crossing.
static var cache={}
const STEEL=Color("#464f46")
const BRASS=Color("#cfaf6d")
const CANVAS=Color("#887857")
var surface=SurfaceTool.new()

func _init():
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func _triangle(a:Vector3,b:Vector3,c:Vector3,tint:Color):
	surface.set_color(tint.srgb_to_linear())
	surface.set_normal((c-a).cross(b-a).normalized())
	for p in [a,b,c]:surface.add_vertex(p)

func _box(at:Vector3,size:Vector3,tint:Color):
	for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
		for side in [-1.,1.]:
			var n:Vector3=axis*side
			var u:Vector3=Vector3(n.z,n.x,n.y)
			var v:=u.cross(n)
			var a:Vector3=at+size*.5*(n-u-v)
			_triangle(a,a+size*u,a+size*(u+v),tint)
			_triangle(a,a+size*(u+v),a+size*v,tint)

func _seal(o:Vector3,side:float,r:float,rays:int,inner:float,tint:Color):
	var prev=o+Vector3.UP*r
	for i in range(1,rays*2+1):
		var theta:float=i*PI/rays
		var p:Vector3=o+Vector3(0,cos(theta),side*sin(theta))*r*(inner if i%2 else 1.)
		_triangle(o,p,prev,tint)
		prev=p

func _mesh()->ArrayMesh:
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.79
	surface.set_material(mat)
	return surface.commit()

static func turret(id:int)->ArrayMesh:
	if cache.has(id):return cache[id]
	var t=new()
	var i:=id-22
	var span:float=[.94,1.11,1.29,1.18,1.13,1.29][i]
	for side in [-1.,1.]:
		# Inset side plates keep the insignia visible when the hull turns.
		var p:=Vector3(side*span,.435,.13)
		t._box(p-Vector3(side*.105,0,0),Vector3(.212,.52,.78),STEEL)
		for z in [-.34,.34]:
			for y in [-.204,.204]:t._box(p+Vector3(0,y,z),Vector3(.025,.028,.028),BRASS)
		if id<25:
			t._seal(p+Vector3.RIGHT*side*.008,side,.242,5,.45,BRASS)
			t._seal(p+Vector3.RIGHT*side*.014,side,.206,5,.45,Color("#dc3b2f"))
		else:
			t._seal(p+Vector3.RIGHT*side*.008,side,.233,24,1.,Color("#184e98"))
			t._seal(p+Vector3.RIGHT*side*.013,side,.205,12,.54,Color("#f8f3dc"))
			t._seal(p+Vector3.RIGHT*side*.018,side,.112,20,1.,Color("#184e98"))
			t._seal(p+Vector3.RIGHT*side*.023,side,.089,20,1.,Color("#f8f3dc"))
	# Distinct baggage racks and spare track runs.
	var z:float=[1.17,1.44,1.47,1.27,1.37,1.49][i]
	var width:float=[1.05,1.55,1.88,1.16,1.65,2.04][i]
	t._box(Vector3(0,.20,z),Vector3(width,.09,.48),STEEL)
	for j in (i%3+2):
		var gap:float=width/(i%3+2)
		var x:float=(j+.5)*gap-width*.5
		t._box(Vector3(x,.39,z),Vector3(gap-.03,.33,.37),CANVAS if i%2 else Color("#5b6243"))
		for dx in [-.28,.28]:t._box(Vector3(x+gap*dx,.39,z),Vector3(.041,.36,.386),STEEL)
	if id in [24,27]:
		for j in 7:t._box(Vector3((j-3)*.218,.436,z+.23),Vector3(.194,.43,.082),Color("#3e4135"))
	cache[id]=t._mesh()
	return cache[id]

static func pontoons()->ArrayMesh:
	if cache.has("raft"):return cache.raft
	var t=new()
	for side in [-1.,1.]:
		var p=Vector3(side*1.82,0,0)
		t._box(p,Vector3(.65,.73,6.32),Color("#445b56"))
		t._box(p+Vector3.UP*.36,Vector3(.67,.08,6.37),Color("#8d9175"))
		for j in [-2.82,-1.43,0.,1.43,2.82]:
			t._box(p+Vector3(0,0,j),Vector3(.695,.86,.137),STEEL)
		t._box(p+Vector3(0,.15,-3.18),Vector3(.61,.42,.18),BRASS)
		t._box(p+Vector3(0,.27,3.17),Vector3(.51,.71,.48),STEEL)
	cache.raft=t._mesh()
	return cache.raft
