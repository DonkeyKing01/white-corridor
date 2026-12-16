extends RefCounted
## Region-specific architecture. All surfaces of a given building share one
## material and index buffer. +Z faces the street, origin is on the ground.
enum {PLASTER, STONE, WOOD, TILE, REED, GLASS, METAL}
const TIMBER=0x64462e
const IRON=0x363832
const LIME=0xd8c5a1
const DARK=0x1e1b17
const SLATE=0x55585c
const WALL=0xb8a784
const CANE=0x876444
const PALM=0xba9959
const BLUE=0x3f6c73
const RIGHT=Vector3.RIGHT
const UP=Vector3.UP
const BACK=Vector3.BACK
const SIGNS=[-1.,1.]
var _vertices=PackedVector3Array()
var _normals=PackedVector3Array()
var _tones=PackedColorArray()
var _indices=PackedInt32Array()
var _frame=Transform3D.IDENTITY
var _sail_first=0
var _color_lookup={}
static var _library:Dictionary={}

func build(grain:Texture2D)->Dictionary:
	if not _library.is_empty():
		return _library
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://houses19.gdshader")
	mat.set_shader_parameter("stone",preload("res://village/limestone.png"))
	mat.set_shader_parameter("timber",preload("res://village/timber.png"))
	mat.set_shader_parameter("stucco",preload("res://village/render.png"))
	mat.set_shader_parameter("grain",grain)
	for kind in ["farm","barn","church","adobe","balcony","dome","hut","depot","lookout","hay","drums","crates","watertower","mill"]:
		_library[kind]=_mesh(kind,mat)
	return _library

# The specialised silhouettes are only built when that map is first entered.
func landmark(kind:String)->ArrayMesh:
	return _mesh(kind,_library["farm"].surface_get_material(0))

func _mesh(kind:String,mat:Material)->ArrayMesh:
	_frame=Transform3D.IDENTITY
	call("_"+kind)
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_vertices
	data[Mesh.ARRAY_NORMAL]=_normals
	data[Mesh.ARRAY_COLOR]=_tones
	if kind=="mill":
		var weights=PackedVector2Array()
		weights.resize(_vertices.size())
		for index in range(_sail_first,weights.size()):weights[index]=Vector2.RIGHT
		data[Mesh.ARRAY_TEX_UV2]=weights
	data[Mesh.ARRAY_INDEX]=_indices
	var model=ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	model.surface_set_material(0,mat)
	if kind=="mill":model.custom_aabb=AABB(Vector3(-9.7,-1.8,-4.5),Vector3(19.4,23.6,9.7))
	_vertices.clear()
	_normals.clear()
	_tones.clear()
	_indices.clear()
	return model

func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,hue:int,kind:int):
	var n=_frame.basis*(b-a).cross(c-a).normalized()
	var code=hue*10+kind
	if not _color_lookup.has(code):
		var rgb=Color.hex(hue*256+255).srgb_to_linear()
		rgb.a=.1*kind
		_color_lookup[code]=rgb
	var t:Color=_color_lookup[code]
	var i=_vertices.size()
	_vertices.append(_frame*a)
	_vertices.append(_frame*b)
	_vertices.append(_frame*c)
	for j in 3:
		_normals.append(n)
		_tones.append(t)
	_indices.append(i)
	_indices.append(i+2)
	_indices.append(i+1)
	if c!=d:
		_vertices.append(_frame*d)
		_normals.append(n)
		_tones.append(t)
		_indices.append(i)
		_indices.append(i+3)
		_indices.append(i+2)

func _plane(p:Vector3,x:Vector3,y:Vector3,hue:int,kind:int):
	_face(p-x-y,p+x-y,p+x+y,p-x+y,hue,kind)

func _panel(x,y,z,w,h,color,kind=PLASTER):
	_plane(Vector3(x,y,z),RIGHT*(w*.5),UP*(h*.5),color,kind)

func _box(x,y,z,w,h,d,color,kind=PLASTER,axes=Basis.IDENTITY):
	var a:Vector3=axes.x*(.5*w)
	var b:Vector3=axes.y*(.5*h)
	var c:Vector3=axes.z*(.5*d)
	var p=Vector3(x,y,z)
	_plane(p+c,a,b,color,kind)
	_plane(p-c,-a,b,color,kind)
	_plane(p+b,c,a,color,kind)
	_plane(p-b,-c,a,color,kind)
	_plane(p+a,b,c,color,kind)
	_plane(p-a,-b,c,color,kind)

func _brace(x1,y1,x2,y2,z,w,hue=TIMBER):
	var delta=Vector2(x2-x1,y2-y1)
	_box((x1+x2)*.5,(y1+y2)*.5,z,w,delta.length(),w,hue,WOOD,Basis(BACK,delta.angle()-PI*.5))

func _frustum(x,z,y1,y2,r1,r2,hue,kind=PLASTER,sides=12,cap=true):
	var o=Vector3(x,y1,z)
	var t=Vector3(x,y2,z)
	for i in sides:
		var u=Vector2.from_angle(TAU*i/sides)
		var v=Vector2.from_angle(TAU*(i+1)/sides)
		var a=Vector3(u.x,0,u.y)
		var b=Vector3(v.x,0,v.y)
		_face(o+b*r1,o+a*r1,t+a*r2,t+b*r2,hue,kind)
		if cap and r2>0.:
			_face(t,t+b*r2,t+a*r2,t+a*r2,hue,kind)

func _front(z:float,angle:float):
	var basis=Basis(UP,angle)
	_frame=Transform3D(basis,basis.z*z)

func _sides(w:float,d:float,side:int):
	_front((w if side%2 else d)*.5,side*PI*.5)

# Gable ridge lies along X. The roof eave extends outside the wall.
func _gable(w,d,eave,peak,wall,kind,tint=SLATE,cover=TILE,over=.38):
	for s in SIGNS:
		var a=Vector3(w*s*.5,eave,-d*s*.5)
		var b=Vector3(w*s*.5,peak,0)
		var c=Vector3(w*s*.5,eave,d*s*.5)
		_face(a,b,c,c,wall,kind)
		var pitch=atan2(peak-eave,d*.5)
		var h=peak-eave+over*tan(pitch)
		var l=d*.5+over
		var axes=Basis(RIGHT,pitch*s)
		_box(0,peak-h*.5,s*l*.5,w+over*2,.23,sqrt(h*h+l*l),tint,cover,axes)
		_box(0,peak-h-.09,s*l,w+over*2+.04,.21,.14,TIMBER,WOOD)
		for u in SIGNS:
			_box((w*.5+over)*u,peak-h*.5-.02,s*l*.5,.16,.31,sqrt(h*h+l*l),TIMBER,WOOD,axes)
	_box(0,peak+.08,0,w+over*2+.18,.19,.28,tint,cover)

# Raised woven roofs with overhung eaves and a raised ridgepole.
func _fringe(a:Vector3,b:Vector3):
	var count=roundi(a.distance_to(b)*8.)
	var normal=UP.cross((b-a).normalized())
	for j in count:
		var t=sin(j*27.25)*.5+.5
		var left=a.lerp(b,float(j)/count)
		var right=a.lerp(b,float(j+1)/count)
		var tail=left.lerp(right,t)-UP*(.25+.23*t)+normal*(.17+.065*t)
		var u=left.lerp(right,.06)-UP*(.18+.18*t)+normal*.188
		_face(left,right,tail,u,0xb88d4b if j%2 else 0x9d7042,REED)

func _thatch(w,d,eave,peak,ridge):
	for s in SIGNS:
		var a=Vector3(-w*.5*s,eave,s*d*.5)
		var b=Vector3(w*.5*s,eave,s*d*.5)
		var c=Vector3(ridge*.5*s,peak,0)
		var h=Vector3(-ridge*.5*s,peak,0)
		var t=Vector3(w*.5*s,eave,-s*d*.5)
		_face(a,b,c,h,PALM,REED)
		_face(b,t,c,c,0xb08b53,REED)
		_face(a,h,c,b,0x745130,REED)
		_face(b,c,t,t,0x71502c,REED)
		_box(0,eave-.09,s*d*.5,w,.26,.26,PALM,REED)
		_box(s*w*.5,eave-.09,0,.24,.26,d,PALM,REED)
		_fringe(b+BACK*s*.142,a+BACK*s*.142)
		_fringe(t+RIGHT*s*.142,b+RIGHT*s*.142)
	_box(0,peak,0,ridge+.8,.22,.26,CANE,WOOD)

func _arch(x,y,z,w,h,fill,edge,kind=PLASTER,rim=.17):
	var r=w*.5
	_panel(x,y+h*.5,z,w,h,fill,kind)
	for s in SIGNS:
		_box(x+s*(r+rim*.5),y+h*.5,.047,rim,h,.146+2.*z,edge)
	var o=Vector3(x,y+h,z)
	for i in 12:
		var a=Vector3(cos(i*PI/12.),sin(i*PI/12.),0)
		var b=Vector3(cos((i+1)*PI/12.),sin((i+1)*PI/12.),0)
		_face(o,o+a*r,o+b*r,o+b*r,fill,kind)
		var p=o+BACK*.12
		_face(p+a*r,p+a*(r+rim),p+b*(r+rim),p+b*r,edge,PLASTER)
		_face(o+a*r,p+a*r,p+b*r,o+b*r,edge,PLASTER)
		var q=o-BACK*(z+.01)
		_face(q+b*(r+rim),p+b*(r+rim),p+a*(r+rim),q+a*(r+rim),edge,PLASTER)

func _door(x,y,w,h,hue,trim):
	_panel(x,y+h*.5,.024,w+.12,h+.13,DARK)
	_box(x,y+h*.5,.068,w,h,.055,hue,WOOD)
	for j in SIGNS:
		_box(x+j*(w*.5+.12),y+h*.5,.09,.15,h+.1,.19,trim)
		_panel(x,y+h*.5+h*.32*j,.102,w,.095,IRON)
	_box(x,y+h+.14,.09,w+.52,.23,.22,trim)
	_box(x+w*.33,y+h*.46,.15,.13,.08,.12,0xbc9153)

func _window(x,y,w,h,shutter=0):
	_panel(x,y,.026,w+.24,h+.25,LIME)
	_panel(x,y,.052,w+.1,h+.08,DARK)
	_panel(x,y,.078,w,h,0x272a2e,GLASS)
	_panel(x,y,.10,.065,h,0x8b8578)
	_panel(x,y+.05,.102,w,.057,0x8b8578)
	_box(x,y-h*.5-.11,.11,w+.42,.16,.27,WALL)
	if shutter:
		for j in SIGNS:
			var u=x+j*(w*.76+.135)
			_box(u,y,.082,w*.45,h+.12,.178,shutter,WOOD)
			for k in SIGNS:
				_panel(u,y+h*.34*k,.18,w*.45,.092,IRON)


# Normandy: coursed rubble, timber panels, steep slate and a belfry.
func _farm():
	_box(0,1.43,0,12,6.14,8,0xdad0b8)
	_box(0,-.43,0,12.17,2.42,8.17,WALL,STONE)
	_box(0,2.85,0,12.2,.22,8.18,0x584332,WOOD)
	_box(0,4.36,0,12.24,.19,8.21,TIMBER,WOOD)
	_gable(12.,8.,4.5,7.43,0xdacfaf,PLASTER)
	for i in 4:
		_sides(12.,8.,i)
		var span=5.91 if i%2==0 else 3.92
		for s in SIGNS:
			_box(span*s,2.59,.078,.25,3.64,.18,TIMBER,WOOD)
			var x=span*.61*s
			_window(x,1.68,1.15,1.57,0x45605d if i%2==0 else 0x656949)
			_box(span*s*.31,2.59,.078,.17,3.58,.18,TIMBER,WOOD)
			_brace(span*s*.31,2.91,span*s*.52,4.33,.11,.145)
			_brace(span*s,2.91,span*s*.73,4.33,.11,.145)
		_window(0,3.58,.93,.95)
		if i%2:
			_window(0,5.52,.84,1.)
			for s in SIGNS:_box(1.27*s,5.36,.066,.144,1.78,.17,TIMBER,WOOD)
		else:
			_door(0,0,1.35,2.38,0x465e56,WALL)
			_box(0,-.075,.29,1.98,.44,.74,WALL,STONE)
	_frame=Transform3D.IDENTITY
	for s in SIGNS:
		_box(5.09*s,7.03,.45,.94,2.34,.82,0x9b7054,STONE)
		_box(5.09*s,8.17,.45,1.16,.23,1.,WALL)
		for j in SIGNS:
			_frustum(5.09*s+j*.23,.45,8.23,8.58,.135,.165,0x8e5946,PLASTER,8)

func _barn():
	_box(0,1.49,0,14,6.26,9,0xa18c70,STONE)
	_box(0,3.83,0,14.13,1.6,9.12,0x6e5440,WOOD)
	_gable(14.,9.,4.62,7.91,0x7b6551,WOOD,0x965438)
	for i in 4:
		_sides(14.,9.,i)
		if i%2:
			for s in SIGNS:_window(s*2.42,1.99,1.27,.98)
			_panel(0,5.39,.034,1.91,1.94,DARK)
			_panel(0,5.39,.051,1.82,1.8,TIMBER,WOOD)
			for s in SIGNS:_brace(-.91,5.39-.9*s,.91,5.39+.9*s,.09,.117,0x947858)
		else:
			_panel(0,1.77,.093,4.86,4.07,DARK)
			for s in SIGNS:
				_box(1.167*s,1.63,.13,2.29,4.05,.054,0x78523a,WOOD)
				_box(s*2.52,1.77,.17,.24,4.49,.31,TIMBER,WOOD)
				_window(s*4.86,1.99,1.28,.84)
				for j in SIGNS:
					_brace(1.167*s-1.02,1.74+1.78*j,1.167*s+1.02,1.74-1.78*j,.189,.127,0x4d3424)
			_box(0,3.96,.22,5.58,.23,.34,TIMBER,WOOD)

func _church():
	_frame.basis=Basis(UP,PI*.5)
	_box(1.4,2.47,0,15.2,8.22,9.46,WALL,STONE)
	_frame.origin=Vector3(0,0,-1.4)
	_gable(15.2,9.46,6.58,10.42,WALL,STONE,0x424c59)
	for s in SIGNS:
		_front(4.73,s*PI*.5)
		for i in 5:
			var x=s*(i*3.48-5.6)
			_box(x,2.15,.28,.48,7.55,.62,0xb5a791,STONE)
			_box(x,5.92,.26,.61,.21,.75,LIME)
			if i==4:continue
			x+=s*1.74
			_arch(x,2.06,.039,1.19,2.92,0x252e36,LIME,GLASS)
			_panel(x,3.77,.105,.09,3.39,WALL)
			_panel(x,3.64,.103,1.2,.1,WALL)
	_front(9.,PI)
	_arch(0,1.72,.04,1.98,4.,0x353531,LIME,GLASS)
	for s in SIGNS:_arch(s*2.57,1.72,.04,1.14,3.37,0x222c32,LIME,GLASS)
	_frame=Transform3D.IDENTITY
	_box(0,5.76,6.59,4.84,14.8,4.82,WALL,STONE)
	for h in [5.68,9.19,12.91]:
		_box(0,h,6.59,5.21,.31,5.21,LIME)
	for i in 4:
		_sides(4.84,4.84,i)
		_frame.origin.z+=6.59
		for s in SIGNS:
			_arch(.83*s,9.7,.049,1.06,1.79,DARK,LIME)
			for j in 5:_panel(.83*s,9.97+j*.32,.116,1.07,.152,0x574a39)
			_box(2.28*s,6.48,.05,.35,12.69,.16,0xc5b697,STONE)
		if i==0:
			_arch(0,-.5,.09,2.57,3.35,TIMBER,LIME,WOOD,.38)
			_panel(0,1.86,.17,.075,4.21,DARK)
			for y in [.63,2.49]:_panel(0,y,.19,2.57,.13,IRON)
		if i!=2:
			# Clock with a stone rim and two fixed iron hands.
			for j in 24:
				var a=Vector3(cos(j*TAU/24.),sin(j*TAU/24.),0.)
				var b=Vector3(cos((j+1)*TAU/24.),sin((j+1)*TAU/24.),0.)
				var p=Vector3(0,7.44,.086)
				_face(p,p+a*1.22,p+b*1.22,p+b*1.22,LIME,PLASTER)
				if j%2==0:_panel(a.x,7.44+a.y,.11,.1,.13,IRON)
			_brace(-.4,7.89,0,7.44,.17,.103,IRON)
			_brace(.73,7.81,0,7.44,.17,.093,IRON)
	_frame=Transform3D.IDENTITY
	_frame.origin=Vector3(0,0,6.59)
	_frame.basis=Basis(UP,PI*.25)
	_frustum(0,0,13.,14.18,4.,2.75,0x494d54,TILE,4)
	_frustum(0,0,14.09,19.58,2.03,.064,0x373f47,TILE,8)
	_box(0,19.86,0,.122,1.46,.122,IRON)
	_frame.basis=Basis.IDENTITY
	_box(0,20.14,0,.918,.122,.12,IRON)


# North Africa: irregular parapets, weathered lime, shaded loggias and rugs.
func _terrace(w,d,h,hue):
	_box(0,(h-1.64)*.5,0,w,h+1.64,d,hue)
	_box(0,-.71,0,w+.12,1.85,d+.12,0xa5825f,STONE)
	for i in 4:
		_sides(w,d,i)
		var span=w if i%2==0 else d
		_box(0,h+.29,-.15,span,.59,.3,hue)
		_box(0,h+.58,-.15,span+.029,.09,.39,0xe9c89b)
		_box(0,h-.04,.034,span+.19,.19,.14,0xeac79a)
		for j in int(span):
			_box((j-(int(span)-1)*.5)*.95,h-.34,.09,.153,.154,.35,TIMBER,WOOD)
	_frame=Transform3D.IDENTITY

func _screen(x,y,hue):
	_panel(x,y,.021,1.32,1.39,0xead4a7)
	_panel(x,y,.051,1.02,1.16,DARK)
	for i in 4:_panel(x-.37+.247*i,y,.081,.053,1.17,0x534439)
	_box(x,y-.68,.078,1.53,.13,.29,0xe5d5af)
	_box(x+.796,y,.067,.51,1.29,.146,hue,WOOD)
	for j in SIGNS:_panel(x+.796,y+.43*j,.15,.51,.055,DARK)

func _rug(x,y,z,w,h,hue):
	_panel(x,y,z,w,h,hue,REED)
	for j in SIGNS:
		_panel(x,y+.36*h*j,z+.012,w,.107,LIME)
		_panel(x,y+.28*h*j,z+.012,w,.053,DARK)
		_panel(x,y+.22*h*j,z+.012,w,.049,LIME)
		_panel(x+w*.43*j,y,z+.013,.042,h,0xc69a64)
	for i in 3:
		var u=x+w*(i-1)*.26
		var p=Vector3(u,y,z+.015)
		_face(p-Vector3(.12*w,0,0),p-UP*.22,p+Vector3(.12*w,0,0),p+UP*.22,LIME,PLASTER)
		_panel(u,y,z+.023,.09,.185,hue)

func _adobe():
	_terrace(10.,8.,3.41,0xd4a772)
	for i in 4:
		_sides(10.,8.,i)
		if i%2==0:
			_arch(0,-.3,.063,1.64,2.16,BLUE,LIME,WOOD,.24)
			_panel(0,1.18,.104,.048,2.96,IRON)
			for j in SIGNS:
				_panel(0,1.23+j*.76,.105,1.65,.099,IRON)
				_screen(j*3.,1.68,BLUE)
			_box(0,-.13,.27,2.58,.47,.72,0xb59872,STONE)
		else:
			for j in 3:_screen((j-1)*2.42,1.73,0x73794e)
	_frame=Transform3D.IDENTITY
	_box(-2.92,3.89,-1.6,.71,1.31,.72,0xc69867)
	_box(-2.92,4.58,-1.6,.9,.18,.86,WALL)
	_rug(2.64,3.47,4.31,1.61,1.11,0x9d4931)
	_box(2.64,4.033,3.91,1.61,.037,.82,0x9d4931)

func _balcony():
	_terrace(12.,9.,6.83,0xd7b686)
	for i in 4:
		_sides(12.,9.,i)
		if i%2:
			for s in SIGNS:
				_screen(s*2.05,1.77,BLUE)
				_screen(s*2.05,5.11,0x896145)
			_box(0,3.34,.05,9.28,.25,.226,0xe9c599)
			continue
		_arch(0,-.31,.07,1.8,2.11,0x715536,LIME,WOOD)
		_arch(0,3.34,.052,1.34,1.8,BLUE,LIME,WOOD)
		for s in SIGNS:
			_screen(s*3.65,1.82,0x83553f)
			_screen(s*3.91,5.22,BLUE)
			_box(s*2.96,4.99,1.21,.146,3.59,.146,TIMBER,WOOD)
			_box(s*2.96,4.31,.59,.096,.114,1.21,CANE,WOOD)
			_box(s*2.96,2.79,.61,.18,1.5,.179,TIMBER,WOOD,Basis(RIGHT,.78))
		_box(0,3.27,.636,6.29,.27,1.44,TIMBER,WOOD)
		_box(0,6.48,.723,6.52,.18,1.624,CANE,WOOD)
		_box(0,4.31,1.24,6.09,.14,.13,0x5f4128,WOOD)
		for j in 25:
			_box((j-12)*.236,3.82,1.22,.069,.94,.069,CANE,WOOD)
		_box(-1.17,4.39,1.22,1.87,.06,.29,0x9d4431)
		_rug(-1.17,3.79,1.36,1.87,1.21,0x9d4431)
		_box(1.04,4.39,1.22,1.08,.06,.29,BLUE)
		_rug(1.04,3.94,1.36,1.08,.91,BLUE)

func _dome():
	_terrace(12.,12.,5.3,0xd5ad78)
	_frustum(0,0,5.3,6.84,4.42,4.21,0xe7c492,PLASTER,16)
	_frustum(0,0,6.72,6.98,4.35,4.35,WALL,PLASTER,16)
	for i in 7:
		var a=i*PI/14.
		var b=(i+1)*PI/14.
		_frustum(0,0,6.95+3.9*sin(a),6.95+3.9*sin(b),4.12*cos(a),0. if i==6 else 4.12*cos(b),0xf1d9ac,PLASTER,24,false)
	_frustum(0,0,10.79,11.22,.19,.08,0x876741,PLASTER,8)
	for i in 4:
		_sides(12.,12.,i)
		for j in 3:
			var x=(j-1)*3.66
			_arch(x,-.41,.11,2.71,2.86,0x423326,0xefd1a6,WOOD,.32)
			_panel(x,1.76,.18,.126,4.07,DARK)
			_box(x,4.54,.202,.638,.38,.36,0xc58f5d)
			_box(x,2.49,.235,3.24,.205,.336,LIME)
			for s in SIGNS:_panel(x+s*.66,1.26,.17,1.25,.09,TIMBER)
		_box(0,4.97,.108,12.41,.24,.329,0xf0cc90)
		if i%2:
			for j in 19:
				_box((j-9)*.54,2.79,1.07,.541,.064,2.26,0x9c3f27 if j%2 else LIME,PLASTER,Basis(RIGHT,.23))
				_panel((j-9)*.54,2.41,2.17,.545,.34,0x993f25 if j%2 else LIME)
			for s in SIGNS:
				_box(s*4.86,.49,2.03,.13,4.29,.13,TIMBER,WOOD)
			_box(0,2.454,2.03,10.15,.11,.14,TIMBER,WOOD)


# Paired square market towers. Keep the street open from ground to sky.
func _gatehouse():
	_terrace(9.,9.,12.6,0xcd8950)
	_box(0,3.77,0,9.23,.23,9.23,0x9d5638)
	_box(0,9.64,0,9.26,.32,9.26,0x904633)
	_box(0,9.89,0,9.32,.14,9.32,LIME)
	for i in 4:
		_sides(9.,9.,i)
		for j in 6:
			var x=-3.75+1.5*j
			_box(x,13.61,-.28,.89,1.17,.61,0xe0a96c)
			_box(x,14.21,-.28,.99,.14,.69,0xe6c492)
		for j in [-2.66,0.,2.66]:
			_arch(j,10.42,.053,.87,.7,DARK,0xecc798,WOOD,.14)
			_box(j,10.36,.11,1.36,.12,.42,0x904633)
		for s in SIGNS:
			_box(s*4.1,4.12,.056,.78,11.52,.31,0xd89255)
			_screen(s*2.24,6.4,BLUE)
			_box(s*2.16,8.39,.166,1.32,.25,.42,TIMBER,WOOD)
		if i%2==0:
			_arch(0,-.6,.12,3.04,2.32,0x3a5f64,0xf0d29e,WOOD,.38)
			_panel(0,1.58,.16,.08,3.25,DARK)
			for y in [.57,2.05]:_panel(0,y,.165,3.01,.11,IRON)
			_rug(0,6.7,.16,1.57,3.72,0xa14731)
		else:
			_box(0,2.26,.093,1.4,.31,.34,0xe4b577)
			_panel(0,1.69,.08,.72,.88,DARK)

# A long, low transshipment shed with a deep shade over the loading doors.
func _freight():
	_box(0,1.42,0,18.,6.9,8.,0xa2724d,STONE)
	_box(0,-.59,0,18.43,2.93,8.61,WALL,STONE)
	_gable(18.,8.,4.87,6.94,0xc79a71,PLASTER,0x735444,METAL,.61)
	for i in 4:
		_sides(18.,8.,i)
		if i%2:
			_window(0,3.29,3.2,1.57)
			for s in SIGNS:_box(s*3.8,1.84,.06,.35,6.04,.42,TIMBER,WOOD)
		else:
			for x in [-6.,0.,6.]:
				_box(x,2.34,.1,4.23,3.11,.13,0x505b54,WOOD)
				for side in SIGNS:
					_brace(x-2.,2.34+side*1.47,x+2.,2.34-side*1.47,.2,.141)
					_box(x+side*2.22,2.42,.16,.18,3.43,.26,TIMBER,WOOD)
			_box(0,4.28,.86,18.23,.16,1.89,0x786c56,METAL,Basis(RIGHT,.19))
			_box(0,.11,.48,18.36,1.31,.97,0x8b7865,STONE)

# Twin slate turrets frame a raised limestone manor on the carriage loop.
func _manor():
	_box(0,2.95,0,21.,10.6,11.,0xd9c4a0)
	_box(0,-.65,0,21.32,3.31,11.36,WALL,STONE)
	_gable(21.,11.,8.25,13.,0xcbb282,STONE,0x465365,TILE,.43)
	for h in [1.04,4.46,8.19]:_box(0,h,0,21.47,.27,11.55,0xd4caac,STONE)
	for side in SIGNS:
		var x=side*9.8
		_frustum(x,2.86,-2.31,10.76,3.24,3.08,0xbda786,STONE,16)
		for h in [1.,4.49,9.96,10.48]:
			_frustum(x,2.86,h,h+.25,3.41,3.41,0xe5d5b1,STONE,16)
		_frustum(x,2.86,10.67,11.6,3.74,2.86,0x435064,TILE,16)
		_frustum(x,2.86,11.59,17.09,2.91,.16,0x425268,TILE,16)
		_frustum(x,2.86,17.,18.31,.19,.048,IRON,PLASTER,8)
		_box(6.35*side,12.51,-.7,1.18,3.46,1.,0x995e4a,STONE)
		_box(6.35*side,14.25,-.7,1.32,.31,1.2,0xc59071)
		for j in 3:
			_frame.basis=Basis(UP,side*(j*PI*.25+PI/16.))
			_frame.origin=Vector3(x,0.,2.86)+_frame.basis.z*3.13
			for h in [2.8,6.16,8.71]:_window(0,h,.93,1.63)
		_frame=Transform3D.IDENTITY
	for i in [0,2]:
		_sides(21.,11.,i)
		_arch(0,.67,.14,2.04,2.15,0x40504c,0xe9d4a9,WOOD,.27)
		_panel(0,2.29,.21,.063,3.06,IRON)
		for t in 4:_box(0,.09+t*.18,.52-t*.125,3.32-t*.19,.22,1.23-t*.25,WALL,STONE)
		for j in range(-2,3):
			var x=j*2.68
			if j:_window(x,2.62,1.24,2.03)
			_window(x,6.17,1.24,2.13,0x526660 if j else 0)
			if j%2==0:
				_box(x,9.16,-.93,1.69,1.96,2.21,0xe0d0ae,STONE)
				_frame.origin+=_frame.basis.z*.19
				_window(x,9.21,1.,1.31)
				_frame.origin-=_frame.basis.z*.19
				for s in SIGNS:_box(x+s*.51,10.4,-.86,1.28,.18,2.36,SLATE,TILE,Basis(BACK,-s*.55))

# Pacific: raised plank floors, deep palm-leaf eaves and timber bracing.
func _piles(w,d,height):
	for i in 5:
		for j in 3:
			var x=(i-2)*w*.244
			var z=(j-1)*d*.479
			_box(x,(height-1.64)*.5,z,.26,height+1.64,.26,0x59432e,WOOD)
	_box(0,height-.12,0,w+.12,.26,d+.15,TIMBER,WOOD)

func _slatted(x,y,w,h):
	_panel(x,y,.022,w+.25,h+.26,TIMBER,WOOD)
	_panel(x,y,.049,w,h,DARK)
	for j in 5:
		_box(x,y+(j-2)*h*.195,.137,w+.03,h*.09,.192,CANE,WOOD,Basis(RIGHT,.36))

func _hut():
	_piles(9.,7.,1.07)
	_box(0,2.23,-.49,8.42,2.32,5.26,0x9b7b45,REED)
	for i in 4:
		_sides(8.42,5.26,i)
		_frame.origin.z-=.49
		var extent=4.13 if i%2==0 else 2.55
		for j in range(-2,3):
			if j==0 and i==0:continue
			_box(j*extent*.5,2.27,.065,.146,2.61,.14,TIMBER,WOOD)
		for y in [1.23,3.16]:_box(0,y,.078,extent*2.,.14,.13,CANE,WOOD)
		if i==0:
			_door(0,1.06,1.33,1.96,TIMBER,CANE)
		for j in SIGNS:
			_slatted(j*extent*.68,2.3,1.29,.83)
	_frame=Transform3D.IDENTITY
	for j in SIGNS:
		for x in [1.02,2.76,4.28]:
			_box(j*x,2.1,3.36,.136,2.17,.146,TIMBER,WOOD)
		for y in [1.44,1.87]:
			_box(j*2.65,y,3.36,3.35,.13,.131,CANE,WOOD)
		_box(j*.88,.24,3.91,.15,2.18,.19,TIMBER,WOOD,Basis(RIGHT,-.54))
	for i in 6:
		_box(0,.94-i*.235,3.59+i*.168,1.69,.104,.25,CANE,WOOD)
	_thatch(10.26,8.42,3.25,5.46,4.3)

func _depot():
	_piles(14.,9.,.63)
	_box(0,2.59,0,14.,3.92,9.,0x8c6b47,WOOD)
	_gable(14.,9.,4.55,6.95,0x73543a,WOOD,0x737975,METAL,.65)
	for i in 4:
		_sides(14.,9.,i)
		if i%2:
			for j in SIGNS:
				_slatted(j*2.27,2.95,2.78,1.28)
				_brace(j*4.27,4.61,0,6.68,.16,.173)
			_slatted(0,5.33,1.24,.81)
		else:
			_panel(0,2.34,.084,5.15,3.47,DARK)
			for j in SIGNS:
				_box(j*2.28,2.27,.147,2.51,3.29,.093,0x715339,WOOD)
				_slatted(j*5.14,2.96,1.92,1.19)
				for u in SIGNS:_brace(j*2.28-1.15,2.27+u*1.48,j*2.28+1.15,2.27-u*1.48,.221,.144,CANE)
			_box(0,3.99,.31,7.54,.164,.94,0x565755,METAL,Basis(RIGHT,.14))
			_box(0,.15,.86,4.46,.17,2.,TIMBER,WOOD,Basis(RIGHT,.42))
		var extent=4.41 if i%2 else 6.9
		for j in [-1.,-.52,.52,1.]:
			_box(j*extent,2.48,.104,.157,4.11,.171,TIMBER,WOOD)
		_box(0,4.16,.136,extent*2,.156,.181,TIMBER,WOOD)
		if i%2:_box(0,1.67,.115,extent*2,.21,.129,TIMBER,WOOD)

func _lookout():
	for i in 4:
		_front(1.97,i*PI*.5)
		_box(1.97,4.71,0,.37,12.7,.37,TIMBER,WOOD)
		for j in 3:
			var y=j*3.02
			_box(0,y+.07,.17,4.24,.227,.231,TIMBER,WOOD)
			for s in SIGNS:
				_brace(-1.96*s,y,1.96*s,y+3.12,s*.18,.189,CANE)
		for j in [-1.22,0.,1.22]:_box(j,10.51,.36,.14,2.7,.136,TIMBER,WOOD)
		_box(0,9.67,.42,4.79,1.19,.11,CANE,WOOD)
		for j in [9.24,10.26,11.5]:_box(0,j,.47,4.98,.18,.18,TIMBER,WOOD)
		for j in SIGNS:_brace(j*1.94,10.79,j*1.17,11.48,.41,.112)
	_frame=Transform3D.IDENTITY
	_box(0,9,0,5.,.3,5.,TIMBER,WOOD)
	_thatch(6.26,6.14,11.64,13.31,1.39)
	for s in SIGNS:_box(.43*s,3.84,-1.06,.117,10.36,.117,CANE,WOOD)
	for i in 25:_box(0,i*.36,-1.06,.84,.097,.104,CANE,WOOD)

func _hay():
	for i in 3:
		for j in range(3-i):
			var x=(j-(2-i)*.5)*1.03
			var y=.18+i*.688
			_box(x,y,0,1.,.67,1.99,0xd1a45a if j%2 else 0xc59042,REED)
			for s in SIGNS:
				_box(x,y,.53*s,1.014,.69,.054,0x786034)
	_box(0,-.824,0,2.96,1.484,1.93,0xb68637,REED)

func _drums():
	for i in 6:
		var x=(i%3-1)*.674
		var z=.34 if i<3 else -.34
		var hue=[0x69584a,0x833f28,0x4a5647,0x62543a,0x53584e,0x7b412e][i]
		_frustum(x,z,-1.6,.966,.307,.307,hue,PLASTER,14,false)
		_frustum(x,z,.968,.98,.29,.29,hue,PLASTER,14)
		for y in [.028,.314,.675,.957]:
			_frustum(x,z,y-.019,y+.02,.326,.326,IRON,PLASTER,14,y>.94)
		_frustum(x+.153,z,.976,1.015,.061,.061,IRON,PLASTER,8)
		_frustum(x,z,.414,.58,.314,.314,LIME if i%2 else IRON,PLASTER,14,false)

func _crates():
	for i in 6:
		var x=(i%2-.5)*1.26 if i<4 else 0.
		var z=.495 if i in [0,1,4] else -.495
		var y=.35 if i<4 else 1.31
		_box(x,y,z,1.19,.91,.914,0x896642 if i%2 else 0xae895b,WOOD)
		for u in SIGNS:
			_box(x+u*.51,y,z,.111,.96,.967,TIMBER,WOOD)
			_brace(x-.514,y-.36,x+.514,y+.36,z+u*.467,.089,CANE)
			_box(x,y+u*.378,z,1.236,.123,.966,CANE,WOOD)
	_box(0,-.81,0,2.43,1.469,1.94,0x73553a,WOOD)


# Elevated water cistern. The folded steel skin sits on a concrete trestle.
func _watertower():
	var concrete=0xb8a481
	var paint=0x54706f
	var rust=0x76402a
	for i in 4:
		_front(2.34,i*PI*.5)
		_box(2.34,-.51,0,1.42,2.26,1.42,0x947858,STONE)
		_box(2.34,.73,0,1.18,.29,1.18,concrete)
		_box(2.34,5.57,0,.63,9.72,.63,concrete)
		_box(2.34,9.94,0,.98,.77,.98,concrete)
		for y in [1.06,5.38,9.76]:
			_box(0,y,0,4.69,.38,.48,0xa58b69)
		for k in 2:
			var y=1.06+4.32*k
			for s in SIGNS:
				_box(0,y+2.16,.11*s,.17,6.37,.105,0x633e2b,PLASTER,Basis(BACK,s*.827))
	_frame=Transform3D.IDENTITY
	_frustum(0,0,-1.69,9.11,.54,.44,0x66584a,PLASTER,12,false)
	for h in [.5,3.49,6.33,8.95]:
		var r=.621-h*.01
		_frustum(0,0,h-.09,h+.09,r,r,IRON,PLASTER,12,false)
	_frustum(0,0,8.79,10.27,.42,2.87,0x654b3b,PLASTER,20,false)
	# Octagonal deck with a railed catwalk.
	_frustum(0,0,10.1,10.47,4.43,4.43,concrete,PLASTER,16)
	_frame.basis=Basis(RIGHT,PI)
	_frustum(0,0,-10.4,-10.1,4.39,4.39,0x867156,PLASTER,16)
	_frame=Transform3D.IDENTITY
	for i in 16:
		_front(4.27,TAU*(i+.5)/16.)
		_box(.85,11.04,0,.073,1.24,.073,IRON)
		if i!=0:
			for h in [11.04,11.61]:_box(0,h,0,1.74,.071,.071,IRON)
		_box(0,13.16,-.545,.076,4.38,.064,0x4a4c43)
	_front(0,TAU*.5/16.)
	for s in SIGNS:
		_box(.384*s,5.02,4.57,.104,13.09,.101,IRON)
		_box(.384*s,10.31,4.39,.11,.11,.57,rust)
	for i in 30:_box(0,i*.342,4.57,.76,.053,.071,0x865f45)
	_frame=Transform3D.IDENTITY
	_frustum(0,0,10.47,10.98,3.13,3.8,rust,PLASTER,16,false)
	_frustum(0,0,10.98,15.36,3.8,3.8,paint,PLASTER,16,false)
	_frustum(0,0,12.25,13.57,3.811,3.811,0xddd3b4,PLASTER,16,false)
	for h in [11.,12.23,13.58,15.23]:
		_frustum(0,0,h-.045,h+.044,3.871,3.871,0x514539,PLASTER,16,false)
	_frustum(0,0,15.25,15.44,3.93,3.93,0x534a3d,PLASTER,16,false)
	_frustum(0,0,15.44,16.32,3.93,.38,0x875438,METAL,16)
	_frustum(0,0,16.28,16.68,.34,.34,IRON,PLASTER,12)
	_frustum(0,0,16.68,16.79,.53,.02,0x745442,PLASTER,12)

# A four-sail stone mill. Face frames follow the batter of the tapered drum.
func _mill():
	_frame.basis=Basis(UP,PI/16.)
	_frustum(0,0,-1.68,13.79,4.09,3.29,0xb4a587,STONE,16)
	for y in [.58,4.27,8.12,13.56]:
		var radius=4.126-.052*y
		_frustum(0,0,y-.104,y+.105,radius,radius,0x9d8b70,PLASTER,16,false)
	for i in 8:
		_front(4.*cos(PI/16.),TAU*i/8.)
		_frame.basis*=Basis(RIGHT,-.051)
		if i==0 or i==4:
			_arch(0,-.79,.075,1.46,2.9,0x564333,LIME,WOOD,.215)
			_panel(0,1.31,.107,.067,2.94,IRON)
			for y in [.5,1.92]:_panel(0,y,.119,1.41,.096,IRON)
		elif i%2==0:
			_window(0,2.2,.78,1.28)
		if i%2:
			_window(0,6.26,.83,1.44)
		elif i!=0:
			_window(0,10.37,.78,1.37)
		for side in SIGNS:
			_box(side*.94,13.47,.164,.17,.34,.625,TIMBER,WOOD)
	_frame=Transform3D.IDENTITY
	_frustum(0,0,13.73,14.,3.8,3.8,TIMBER,WOOD,20)
	_frustum(0,0,14.,16.92,3.85,.157,0x444b52,TILE,20)
	_frustum(0,0,16.91,17.54,.175,.033,IRON,PLASTER,8)
	# Axle and plank-bearing spars.
	_sail_first=_vertices.size()
	_frame=Transform3D(Basis(RIGHT,PI*.5),Vector3(0,11.86,0))
	_frustum(0,0,3.,4.68,.55,.475,0x44322b,WOOD,12)
	_frustum(0,0,4.62,4.79,.356,.356,IRON,PLASTER,12)
	_frustum(0,0,4.76,4.84,.132,.132,0x876b4e,PLASTER,8)
	for i in 4:
		_frame=Transform3D(Basis(BACK,.654+PI*.5*i),Vector3(0,11.86,4.34))
		_box(0,4.58,0,.24,8.91,.266,0x523721,WOOD)
		for y in [.71,2.02,8.63]:_box(0,y,0,.29,.149,.301,IRON)
		_box(-1.75,5.73,.266,.115,6.29,.087,TIMBER,WOOD)
		_box(-.88,5.73,.124,.08,6.28,.081,TIMBER,WOOD)
		for j in 16:
			var y=2.59+j*.42
			_box(-.82,y,.132,2.18,.089,.107,0x694d3a,WOOD,Basis(UP,.15))
		# Canvas tensioned between ribs; darker rolled bindings along the ends.
		for j in range(2,14):
			var y=2.59+j*.42
			var tint=0xd4bf94 if j<13 else 0xb19b74
			var left=Vector3(-1.663,y,.32)
			var right=Vector3(-.157,y,.094)
			var bulge=BACK*(.032+.011*sin(j*2.3))+UP*.197
			var rise=UP*.42
			for shift in [Vector3.ZERO,bulge]:
				var next=bulge if shift==Vector3.ZERO else rise
				_face(left+shift,right+shift,right+next,left+next,tint,PLASTER)
				_face(right+shift,left+shift,left+next,right+next,tint,PLASTER)
		for y in [3.48,8.42]:
			_box(-.91,y,.246,1.516,.068,.03,0x9c7849,PLASTER,Basis(UP,.15))

