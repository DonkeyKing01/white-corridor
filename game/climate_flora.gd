extends RefCounted
# Warm-climate specimens for clustered instancing. Geometry, cutout masks and
# low detail variants all come from fixed seeds independent of gameplay.
const UP = Vector3.UP
const GOLD = 2.3999632
const BARK = 0.
const LEAF = 1.
const PINNA = 2.
const BLADE = 3.
const EARTH = 4.
const HERB = 5.
const PALM_BARK = 6.
var rng = RandomNumberGenerator.new()
var mat:ShaderMaterial
var library = {}
var verts = PackedVector3Array()
var colors = PackedColorArray()
var normals = PackedVector3Array()
var uv = PackedVector2Array()
var modes = PackedVector2Array()
var indices = PackedInt32Array()
var sprays:Texture2D
var plumes:Texture2D

func _r(a:float,b:float) -> float:
	return rng.randf_range(a,b)

func _rad(angle:float) -> Vector3:
	return Vector3(cos(angle),0.,sin(angle))

func _dab(img:Image,xy:Vector2,rad:int,c:Color):
	var x=roundi(xy.x)
	var y=roundi(xy.y)
	if x<=rad or x>=img.get_width()-rad-1 or y<=rad or y>=img.get_height()-rad-1:return
	if rad<1:
		img.set_pixel(x,y,c)
		return
	for j in range(-rad,rad+1):
		var k=floori(sqrt(float(rad*rad-j*j)))
		img.fill_rect(Rect2i(x-k,y+j,k*2+1,1),c)

func _line(img:Image,a:Vector2,b:Vector2,r:float,s:float,c:Color):
	var steps=maxi(1,ceili(a.distance_to(b)/maxf(.78,.46*(r+s))))
	for i in steps+1:
		var t=float(i)/steps
		_dab(img,a.lerp(b,t),roundi(lerpf(r,s,t)),c)

# One branch texture has veins, lit and shaded leaves and the negative
# space of a spray of actual twigs. R coverage, G lightness, B wood.
func _spray():
	var img=Image.create(256,256,false,Image.FORMAT_RGBA8)
	var bark=Color(1,.5,.92)
	var center=Vector2(128.,128.)
	for i in 18:
		var d=Vector2.from_angle(GOLD*i+_r(-.13,.13))
		var a=center+d*_r(1.,13.)
		var b=center+d*_r(51.,96.)
		_line(img,center,b,1.6,.2,bark)
		for j in 7:
			var s=(j+rng.randf())/7.
			var p=a.lerp(b,s)
			var q=p+d.rotated(_r(.21,1.26)*(1. if j%2 else -1.))*_r(13.,39.)
			_line(img,p,q,.93,.16,bark)
			var shade=_r(.11,.55)+s*.21
			for k in 10:
				var m=p.lerp(q,(k+rng.randf())*.1)
				var side=(q-p).normalized().rotated(_r(.28,1.48)*(1. if k%2 else -1.))
				var r=_r(1.27,2.68)
				var col=Color(1.,shade+_r(-.085,.29),0.)
				var l=m+side*r*_r(3.,5.)
				_dab(img,m.lerp(l,.23),roundi(.7*r),col)
				_dab(img,m.lerp(l,.52),roundi(r),col)
				_dab(img,m.lerp(l,.78),roundi(r*.74),col)
				_dab(img,l,1,col)
	img.generate_mipmaps()
	sprays=ImageTexture.create_from_image(img)

func _plume():
	var img=Image.create(512,256,false,Image.FORMAT_RGBA8)
	_line(img,Vector2(2,128),Vector2(506,128),5.,.9,Color(1,.58,.23))
	for side in [-1.,1.]:
		for i in 63:
			var t=(i+rng.randf())/63.
			var a=Vector2(46.+437.*t,128.)
			var w=sqrt(maxf(0.,sin(PI*(.075+.916*t))))*_r(.77,1.16)
			var b=a+Vector2(_r(48.,107.)*(1.-t*.84),side*107.*w)
			var q=a.lerp(b,.47)+Vector2(-_r(1.,11.),side*_r(2.,8.))
			var shade=_r(.28,.86)
			var r=_r(2.25,3.64)
			_line(img,a,q,1.65,r,Color(1.,shade,0.))
			_line(img,q,b,r,.47,Color(1.,shade+.075,0.))
	img.generate_mipmaps()
	plumes=ImageTexture.create_from_image(img)

func _vertex(a:Vector3,n:Vector3,c:Color,kind:float,u:float,v:float,bend:float):
	verts.push_back(a)
	normals.push_back(n)
	colors.push_back(c)
	uv.push_back(Vector2(u,v))
	modes.push_back(Vector2(kind,bend))

func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,kind:float=BARK,u=0.,v=1.,t=0.,w=1.,flex=0.):
	var n=(c-a).cross(b-a).normalized()
	var i=verts.size()
	_vertex(a,n,color,kind,u,t,flex*u)
	_vertex(b,n,color,kind,v,t,flex*v)
	_vertex(c,n,color,kind,v,w,flex*v)
	_vertex(d,n,color,kind,u,w,flex*u)
	indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))

func _tip(a:Vector3,b:Vector3,c:Vector3,col:Color,kind=EARTH):
	var n=(c-a).cross(b-a).normalized()
	var i=verts.size()
	_vertex(a,n,col,kind,0.,0.,0.)
	_vertex(b,n,col,kind,0.,1.,0.)
	var grass=kind==HERB
	_vertex(c,n,col*1.53 if grass else col,kind,1.,.5,.77 if grass else 0.)
	indices.append_array(PackedInt32Array([i,i+1,i+2]))

func _stem(a:Vector3,b:Vector3,r:float,s:float,c:Color,count:int=5,kind=BARK):
	var axis=(b-a).normalized()
	var ring=axis.cross(Vector3.RIGHT if absf(axis.x)<.9 else Vector3.FORWARD).normalized()
	var n=verts.size()
	for j in count:
		var radial=ring.rotated(axis,j*TAU/count)
		_vertex(a+radial*r,radial,c,kind,0.,0.,0.)
		_vertex(b+radial*s,radial,c,kind,0.,0.,0.)
		var i=n+2*j
		var q=n+2*((j+1)%count)
		indices.append_array(PackedInt32Array([i,i+1,q+1,i,q+1,q]))

func _finish(key:String,level:String="",error:float=.098):
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_INDEX]=indices
	var lods={}
	if level!="":
		var low=library[level].surface_get_arrays(0)
		var order:PackedInt32Array=low[Mesh.ARRAY_INDEX]
		for j in order.size(): order[j]+=verts.size()
		lods[error]=order
		verts.append_array(low[Mesh.ARRAY_VERTEX])
		normals.append_array(low[Mesh.ARRAY_NORMAL])
		colors.append_array(low[Mesh.ARRAY_COLOR])
		uv.append_array(low[Mesh.ARRAY_TEX_UV])
		modes.append_array(low[Mesh.ARRAY_TEX_UV2])
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_TEX_UV2]=modes
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lods)
	m.surface_set_material(0,mat)
	library[key]=m
	verts=PackedVector3Array()
	normals=PackedVector3Array()
	colors=PackedColorArray()
	uv=PackedVector2Array()
	modes=PackedVector2Array()
	indices=PackedInt32Array()

# Paired ribbons meet along the raised central vein and bend down at the
# tips. The mask is shared between coconut, date and fern pinnae.
func _fan(origin:Vector3,axis:Vector3,rise:float,drop:float,width:float,c:Color,steps:int,kind=PINNA):
	var across=axis.cross(UP).normalized()
	var twist=_r(-.36,.36)
	var turn=_r(-.19,.19)
	var start=origin
	var old=across
	for j in steps:
		var u=float(j)/steps
		var v=float(j+1)/steps
		var end=origin+axis*v+UP*(v*rise-v*v*drop)+across*turn*v*v
		var side=across.rotated(axis.normalized(),twist*v)
		var s0=sin(PI*u)*.59+.41 if kind==BLADE else 1.
		var s1=sin(PI*v)*.59+.41 if kind==BLADE else 1.
		for signum in [1.,-1.]:
			var a=start+(old*signum-UP*.46)*width*s0
			var b=end+(side*signum-UP*.46)*width*s1
			_face(start,end,b,a,c,kind,u,v,0. if kind==BLADE else .5,1. if signum>0. or kind==BLADE else 0.,1.4)
		start=end
		old=side

func _palm(date:bool,far:bool):
	var radius=.319 if date else .204
	var height=5.08 if date else 10.42
	var bow=Vector3(.16,0,.08) if date else Vector3(1.31,0,-.56)
	var col=Color(.155,.091,.047) if date else Color(.189,.146,.104)
	var base=Vector3.DOWN*.43
	var seg=2 if far else 9
	var r=radius*1.62
	for j in seg:
		var t=float(j+1)/seg
		var p=UP*height*t+bow*sin(t*2.25)
		var s=radius*(1.-.25*t+.34*pow(t,9.))
		_stem(base-UP*.044,p,r,s,col*_r(.82,1.13),4 if far else 9,PALM_BARK)
		base=p
		r=s
	if not far:
		for j in (34 if date else 17):
			var axis=_rad(j*GOLD)
			var a=base+axis*radius*.49-UP*_r(.08,.66)
			var b=a+axis*radius*1.23+UP*_r(.09,.38)
			_stem(a,b,radius*.46,radius*.28,col*_r(.43,.98),4)
			_tip(b,b+axis.cross(UP)*.086,b-UP*_r(.32,1.23),col*.74,BARK)
	var count=(15 if far else 34) if date else (12 if far else 23)
	var green=Color(.093,.158,.063) if date else Color(.071,.172,.028)
	for j in count:
		var f=float(j)/count
		var axis=_rad(GOLD*j+_r(-.17,.17))
		var extent=(3.73 if date else 5.18)*_r(.86,1.09)
		var length=extent*(.51+.54*sin((.062+.965*f)*PI))
		var rise=extent*(.34+1.25*f)
		var drop=extent*(1.12-.28*f)
		var c=green*_r(.76,1.33)*(.68+.59*f)
		if f<.13:c=c.lerp(Color(.212,.112,.029),.74)
		_fan(base-UP*(1.-f)*.31,axis*length,rise,drop,(.58 if date else .91)*(1.15 if far else 1.),c,2 if far else 5)

func _understory(banana:bool,far:bool):
	var green=Color(.086,.207,.019) if banana else Color(.066,.145,.033)
	if banana:
		_stem(Vector3.DOWN*.14,UP*1.64,.22,.15,Color(.126,.157,.033),4 if far else 7)
	var n=(10 if far else 17) if banana else (8 if far else 13)
	for j in n:
		var t=float(j)/n
		var axis=_rad(j*GOLD+_r(-.21,.21))
		var a=UP*(.89+.61*t) if banana else Vector3.DOWN*.13
		var p=a+axis*(.33 if banana else .12)+UP*(.29 if banana else .17)
		var size=_r(.84,1.17)
		var c=green*size*(.68+.83*t)
		if banana:
			if not far:_stem(a,p,.06,.033,c*.68,4)
			if j<3:c=Color(.177,.113,.033)
			_fan(p,axis*size*(2.24-1.21*t),size*(1.7+1.98*t),2.51-1.14*t,(.55 if far else .39)*size,c,2 if far else 5,BLADE)
		else:
			_fan(p,axis*(1.19-.58*t)*size,.79+.92*t,.81,.341 if far else .245,c,1 if far else 2)

# A crown grows in coarse whorls of arched limbs with shaded inner foliage.
# The endpoints of the limbs are shared between near and far detail.
func _tuft(center:Vector3,radius:float,shade:Color,count:int,stretch:float=1.):
	var phase=_r(-PI,PI)
	for j in count:
		var radial=_rad(phase+GOLD*j+_r(-.19,.19))
		var side=radial.cross(UP)
		var tilt=float(j)/count*1.71-.68
		var n=radial.rotated(side,tilt)
		var dir=side.rotated(n,_r(-1.52,1.52))
		var orth=n.cross(dir)
		var scale1=_r(.86,1.11)*radius
		var extent=scale1*(.87 if count>5 else .99)
		var core=center+n*scale1*(.46 if count>5 else .41)
		var col=shade*(_r(.77,1.17)+n.y*.21)
		var i=verts.size()
		for off in [Vector2(-1.,-1.),Vector2(1.,-1.),Vector2(1.,1.),Vector2(-1.,1.)]:
			var p=core+(dir*off.x+orth*off.y*stretch)*extent
			var normal=(p-center+n*scale1*.33).normalized()
			_vertex(p,normal,col,LEAF,.5+.5*off.x,.5+.5*off.y,1.17)
		indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))

func _tree(style:String,far:bool):
	var jungle=style=="jungle"
	var apple=style=="apple"
	var wood=Color(.073,.048,.025) if not jungle else Color(.093,.079,.051)
	var green=Color(.069,.113,.026) if not jungle else Color(.041,.121,.034)
	if apple:green=Color(.101,.176,.026)
	var stretch=.51 if apple else 1.
	var h=(6.26 if jungle else 3.38)*stretch
	var a=Vector3.DOWN*.37
	var joint=Vector3(-.16,h*.41,.24)
	var trunk=Vector3(.15,h,-.21)
	var radius=.421*stretch
	_stem(a,joint,radius*1.53,radius,wood,4 if far else 9)
	_stem(joint-UP*.108,trunk,radius,radius*.84,wood,4 if far else 9)
	if not far:
		for j in 8:
			var root=_rad(j*GOLD)
			_stem(joint-UP*.37,root*_r(.67,1.22)*stretch-UP*.22,radius*.47,radius*.27,wood*.74,4)
	var arms=8 if jungle else 10
	var sprays_at=[]
	for i in arms:
		var t=float(i)/arms
		var d=_rad(GOLD*i)
		var root=trunk.lerp(joint,_r(.12,.47)*(1.-t))
		var p=root+(d*_r(.78,1.61)+UP*(1.87+1.96*t))*stretch
		var b=trunk+(d*_r(2.92,3.8)*(1.23-.93*t)+UP*(2.12+4.31*t+_r(-.43,.73)))*stretch
		var thickness=radius*_r(.36,.59)
		sprays_at.append([root,p,b,d,t,thickness])
	for row in sprays_at:
		var root:Vector3=row[0]
		var p:Vector3=row[1]
		var b:Vector3=row[2]
		var d:Vector3=row[3]
		var t:float=row[4]
		var thickness:float=row[5]
		var c=green*(.52+.85*t)
		if far:
			_stem(root,b,thickness,.067*stretch,wood,3)
			_tuft(b,3.18*stretch,c,5)
			continue
		_stem(root,p,thickness,thickness*.78,wood,5)
		_stem(p,b,thickness*.78,.078*stretch,wood,4)
		_tuft(b,2.37*stretch,c*.84,8)
		for j in 3:
			var side=d.rotated(UP,(j-1)*1.36+_r(-.25,.31))
			var origin=p.lerp(b,_r(.37,.84))
			var end=b+(side*_r(.87,1.49)+UP*_r(-.26,1.4))*stretch
			_stem(origin,end,.098*stretch,.027*stretch,wood,3)
			_tuft(end,1.84*stretch,c*_r(.87,1.4),8)
		if jungle:
			# Thin trailing lianas anchor the underside of the canopy.
			for j in 2:
				var begin=b.lerp(p,_r(.21,.64))
				var mid=begin-UP*_r(1.07,2.26)+d*.19
				var end=mid-UP*_r(.87,1.98)-d*.21
				_stem(begin,mid,.056,.041,green*.45,3)
				_stem(mid,end,.041,.024,green*.36,3)
				_tuft(mid,.29,green*.74,4)
				_tuft(mid.lerp(end,.61),.22,green*.71,3)
		elif apple:
			for j in 9:
				var point=b+d*_r(.14,1.57)*stretch+UP*_r(-.5,.8)*stretch
				var ripe=Color(.39,.083,.022)*_r(.71,1.05)
				_stem(point-UP*.036,point+UP*.031,.046,.039,ripe,4)
	_tuft(trunk+UP*4.59*stretch,2.93*stretch,green*.79,6 if far else 13)

func _hedge(far:bool):
	# Sunken-lane boundary: a low bank topped by dense, irregular scrub.
	var earth=Color(.088,.058,.024)
	var moss=Color(.082,.107,.019)
	var prev=[]
	for j in 8:
		var x=-3.023+.865*j
		var y=_r(.76,.99)
		var row=[Vector3(x,-.54,-1.11),Vector3(x,y-.13,-.72),Vector3(x,y,.03),Vector3(x,y-.18,.64),Vector3(x,-.54,1.09)]
		if j:
			for k in 4:
				var c=moss if k in [1,2] else earth
				_face(prev[k],row[k],row[k+1],prev[k+1],c*_r(.73,1.31),EARTH)
		if j==0 or j==7:
			for k in range(1,4):_tip(row[0],row[k],row[k+1],earth)
		prev=row
	if far:
		for i in 7:
			var p=Vector3(-2.57+i*.857,1.55+_r(-.11,.11),0.)
			var c=Color(.071,.118,.021)*_r(.76,1.11)
			_tuft(p,1.18,c,7)
		return
	for i in 12:
		var x=-2.75+i*.50
		var b=Vector3(x, .64, _r(-.35,.35))
		var p=b+Vector3(_r(-.11,.11),_r(.74,1.22),_r(-.17,.17))
		_stem(b,p,.072,.032,earth,4)
		var c=Color(.071,.118,.021)*_r(.66,1.31)
		for side in [-1.,1.]:
			var q=b+Vector3(.09,_r(.24,.51),side*_r(.44,.66))
			_tuft(q,.69,c*.65,6)
		_tuft(p,.88,c,9)
		_tuft(p-UP*.51,.84,c*.71,6)
		_tuft(p+UP*.17,.54,c*1.23,5)

func _scrub(far:bool):
	for j in (6 if far else 14):
		var d=_rad(GOLD*j)
		var p=d*_r(.17,.61)+UP*_r(.27,.54)
		var c=Color(.157,.137,.046)*_r(.67,1.42)
		_stem(Vector3.DOWN*.13,p,.032,.013,Color(.126,.081,.039),3)
		if far:
			_tuft(p,.46,c,4)
			continue
		_tuft(p,.34,c,4)
		for k in 3:
			var v=d.rotated(UP,_r(-1.17,1.17))
			var side=v.cross(UP)*.022
			_tip(p-side,p+side,p+v*_r(.12,.23)+UP*_r(.07,.32),c,HERB)

func _herb(dry:bool,far:bool):
	var shade=Color(.329,.218,.07) if dry else Color(.103,.16,.029)
	var count=(15 if far else 33) if dry else (27 if far else 63)
	for j in count:
		var d=_rad(GOLD*j)
		var a=d*sqrt(rng.randf())*(.24 if dry else .59)-UP*.079
		var c=shade*_r(.48,1.43)
		var h=_r(.19,.54)*(.81 if dry else 1.)
		var tip=a+UP*h+d*_r(.059,.23)+Vector3(.12,.0,.014)*h
		var side=d.cross(UP)*_r(.013,.026)*(1.23 if far else 1.)
		_tip(a-side,a+side,tip,c,HERB)
		if far: continue
		if j%5==0:
			_tip(tip-side*.43,tip+side*.43,tip+UP*.11+d*.046,c*1.41,HERB)
		elif j%3==0:
			_tip(a-side,a+side,a.lerp(tip,.71)+side*6.,c*.79,HERB)

func _boulder(tan:bool):
	var color=Color(.224,.125,.048) if tan else Color(.145,.138,.111)
	var base=[]
	var middle=[]
	var top=[]
	var n=11
	for j in n:
		var side=_rad(TAU*j/n+_r(-.096,.096))*Vector3(1.67,1.,1.19)
		base.append(side*_r(.84,1.17)-UP*.59)
		middle.append(side*_r(.78,1.07)+UP*_r(.27,.69))
		top.append(side*_r(.46,.81)+UP*_r(.89,1.27)+Vector3(.24,0,.07))
	for j in n:
		var k=(j+1)%n
		for pair in [[base,middle],[middle,top]]:
			var low=pair[0]
			var high=pair[1]
			_tip(low[j],low[k],high[k],color*_r(.8,1.1))
			_tip(low[j],high[k],high[j],color*_r(.82,1.08))
		_tip(top[j],top[k],Vector3(-.31,1.39,.14),color*_r(.94,1.13))

func build(grain:Texture2D)->Dictionary:
	mat=ShaderMaterial.new()
	mat.shader=preload("res://flora19.gdshader")
	rng.seed=98721
	if sprays==null:_spray()
	if plumes==null:_plume()
	mat.set_shader_parameter("leaves",sprays)
	mat.set_shader_parameter("frond",plumes)
	mat.set_shader_parameter("grain",grain)
	library={}
	for ref in ["coconut","date","jungle","oak","apple"]:
		for far in [true,false]:
			rng.seed=32579+ref.hash()
			if ref=="coconut" or ref=="date":_palm(ref=="date",far)
			else:_tree(ref,far)
			if far:_finish(ref+"_far")
			else:_finish(ref,ref+"_far",.072 if ref=="apple" else .113)
	# Shorter plants fade first. Keep stems, the earthen bank and the
	# overall silhouette in a lighter index buffer as camera distance grows.
	for key in ["banana","fern","hedge","scrub","dry","grass"]:
		for far in [true,false]:
			rng.seed=23867+key.hash()
			match key:
				"banana","fern": _understory(key=="banana",far)
				"hedge": _hedge(far)
				"scrub": _scrub(far)
				"dry","grass": _herb(key=="dry",far)
			if far:_finish("low")
			else:
				_finish(key,"low",.073 if key in ["hedge","banana"] else .044)
				library.erase("low")
	rng.seed=873884
	_boulder(true)
	_finish("rock")
	_boulder(false)
	_finish("stone")
	return library
