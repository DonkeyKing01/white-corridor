extends RefCounted
# Batched winter vegetation. Each mesh is a little specimen in local space.
var verts=PackedVector3Array()
var colors=PackedColorArray()
var normals=PackedVector3Array()
var rng=RandomNumberGenerator.new()
var mat:ShaderMaterial
var meshes={}
var batches={}
var field:Node3D
var opaque:ShaderMaterial
var _limbs=PackedInt32Array()
var _timber={}

func randf2(a,b):
	return rng.randf_range(a,b)

func tri(a:Vector3,b:Vector3,c:Vector3,t:Color):
	verts.push_back(a)
	verts.push_back(b)
	verts.push_back(c)
	var n=(c-a).cross(b-a).normalized()
	for k in 3:
		colors.push_back(t)
		normals.push_back(n)

func quad(a,b,c,d,t):
	tri(a,b,c,t)
	tri(c,d,a,t)

func limb(a:Vector3,b:Vector3,f:float,g:float,t:Color,sides:int=5):
	var dir=(b-a).normalized()
	var axis=dir.cross(Vector3.FORWARD if abs(dir.z)<.91 else Vector3.UP).normalized()
	for i in sides:
		var m=axis.rotated(dir,i*TAU/sides)
		var n=axis.rotated(dir,(i+1)*TAU/sides)
		quad(a+m*f,b+m*g,b+n*g,a+n*f,t)

func finish(id):
	var arr=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=verts
	arr[Mesh.ARRAY_NORMAL]=normals
	arr[Mesh.ARRAY_COLOR]=colors
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	mesh.surface_set_material(0,opaque if id in [5,6,7,8,9] else mat)
	if id in [3,4]:
		_timber[id]=_limbs
		_limbs=PackedInt32Array()
	meshes[id]=mesh
	verts=PackedVector3Array()
	normals=PackedVector3Array()
	colors=PackedColorArray()

func place(id,pos:Vector3,ang=0.,scl=Vector3.ONE):
	var patch=152. if id==2 else 78.
	var k=Vector3i(id,floori(pos.x/patch),floori(pos.z/patch))
	if not batches.has(k): batches[k]=[]
	batches[k].append(Transform3D(Basis(Vector3.UP,ang).scaled_local(scl),pos))

# A single tiny, mipmapped branch mask is shared by every spruce. The colour
# channels hold coverage, needle lightness and the amount of retained snow.
func _pine_disc(img:Image, xy:Vector2, radius:int, c:Color):
	var x=roundi(xy.x)
	var y=roundi(xy.y)
	if x<radius or x>=512-radius or y<radius or y>=256-radius:return
	if radius<1:
		img.set_pixel(x,y,c)
		return
	for j in range(-radius,radius+1):
		var w=floori(sqrt(float(radius*radius-j*j)))
		img.fill_rect(Rect2i(x-w,y+j,w*2+1,1),c)

func _pine_stroke(img:Image, p:Vector2, q:Vector2, r:int, c:Color):
	var samples=maxi(1,ceili(p.distance_to(q)/maxf(.82,r*.73)))
	for j in samples+1:
		_pine_disc(img,p.lerp(q,float(j)/samples),r,c)

func _pine_mask():
	var img=Image.create(512,256,false,Image.FORMAT_RGBA8)
	var sprigs=[]
	var axis=Vector2(4,128)
	_pine_stroke(img,axis,Vector2(489,128),4,Color(1,.25,.28))
	for i in 25:
		for s in [-1.,1.]:
			var t=(i+randf2(.04,.95))/25.
			var a=axis+Vector2(t*467.,randf2(-4.,4.))
			var spread=randf2(.65,1.09)*pow(1.-t,.57)
			var b=a+Vector2(randf2(47.,144.)*pow(1.-t,.56)+11.,s*spread*101.)
			var snow=randf2(.19,1.)
			_pine_stroke(img,a,b,3,Color(1,.4,snow*.68))
			for j in 10:
				var phase=(j+rng.randf())/10.
				var f=a.lerp(b,phase)
				var d=(b-a).normalized().rotated(randf2(.23,.98)*(1 if j%2==0 else -1))
				var e=f+d*(randf2(13.,39.)*(1.18-.63*phase)*(.36+.64*spread))
				var k=randf2(.25,.85)
				_pine_stroke(img,f,e,1,Color(1,k,snow*.25))
				for l in 12:
					var rh=l/12.
					var g=f.lerp(e,rh)
					var z=g+d.rotated(randf2(.23,1.33)*(1 if l%2==0 else -1))*randf2(5.,15.)
					_pine_stroke(img,g,z,0,Color(1,randf2(.35,1.),snow*rh*.65))
			sprigs.append([a,b,snow])
	for pair in sprigs:
		var a:Vector2=pair[0]
		var b:Vector2=pair[1]
		for i in 17:
			var k=(i+rng.randf())/17.
			var u=a.lerp(b,k)
			var r=randf2(4.,13.)*(1.-.66*k)
			var amount=clampf(pair[2]*1.27+randf2(-.17,.16),.07,1.)
			_pine_disc(img,u+Vector2(randf2(-3.,3.),randf2(-3.,3.)),roundi(r),Color(1,randf2(.48,.91),amount))
			for j in 3:
				var edge=u+Vector2.from_angle(rng.randf()*TAU)*r*randf2(.74,1.4)
				_pine_disc(img,edge,rng.randi_range(1,4),Color(1,randf2(.47,.93),amount*.81))
	img.generate_mipmaps()
	mat.set_shader_parameter("sprig",ImageTexture.create_from_image(img))

# For tree cards, vertex colour carries UV and winter tint. A compact
# sentinel in alpha leaves fences, grass and stone on their old path.
func _pine_face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,u:float,v:float,side:float,shade:float):
	var n=(c-a).cross(b-a).normalized()
	var uv0=Color(u,.5,shade,.052)
	var uv1=Color(v,.5,shade,.052)
	var uv2=Color(v,side,shade,.052)
	var uv3=Color(u,side,shade,.052)
	verts.append_array(PackedVector3Array([a,b,c,c,d,a]))
	colors.append_array(PackedColorArray([uv0,uv1,uv2,uv2,uv3,uv0]))
	for i in 6:normals.push_back(n)

func _pine_spray(a:Vector3,b:Vector3,c:Vector3,side:Vector3,width:float,value:float,simple:bool):
	var sag=randf2(.27,.84)
	for s in [-1.,1.]:
		var spread=(side*s-Vector3.UP*sag)*width
		var shade=clampf(value+randf2(-.076,.076),.09,1.)
		var v=.5+.5*s
		if simple:
			_pine_face(a,c,c+spread,a+spread,0.,1.,v,shade)
		else:
			_pine_face(a,b,b+spread,a+spread*.86,0.,.54,v,shade)
			_pine_face(b,c,c+spread*.74,b+spread,.54,1.,v,shade)

func pine(id,faraway):
	if id==0:
		_pine_mask()
		var twigs=Image.create(512,256,false,Image.FORMAT_RGBA8)
		_twig_draw(twigs,Vector2(4,128),Vector2(155,0),4)
		twigs.generate_mipmaps()
		mat.set_shader_parameter("twig",ImageTexture.create_from_image(twigs))
	var bark=Color(.059,.041,.024,.136)
	limb(Vector3.DOWN*.5,Vector3.UP*12.29,.198,.018,bark,6)
	var num=41 if faraway else 94
	var rise=2.02 if id==0 else 2.24
	for j in num:
		var t=float(j)/num
		var dir=Vector3.FORWARD.rotated(Vector3.UP,j*2.4+randf2(-.24,.24))
		var side=dir.cross(Vector3.UP)
		var w=randf2(.72,1.25)*pow(1.-t,.76)*(2.89 if id==0 else 2.63)+.166
		var a=Vector3.UP*(rise+t*(12.35-rise)+randf2(-.11,.11))
		var droop=w*randf2(.21,.43)+.143
		var b=a+dir*w*.55-Vector3.UP*droop*randf2(.61,.88)
		var c=a+dir*w+side*randf2(-.22,.22)-Vector3.UP*droop
		var value=randf2(.33,.88)*(.66+.34*t)
		if not faraway:
			limb(a,b,.041*(1.-t)+.012,.017,bark,3)
		_pine_spray(a,b,c,side,w*(.547 if faraway else .348)+.072,value,faraway)
		if faraway:continue
		for s in [-1.,1.]:
			var f=a.lerp(b,randf2(.39,.95))
			var twig_dir=(dir*.7+s*side*randf2(.35,.83)).normalized()
			var g=f+twig_dir*w*randf2(.29,.54)-Vector3.UP*randf2(.2,.57)
			var tilt=twig_dir.cross(Vector3.UP).rotated(twig_dir,randf2(.44,1.37)*s)
			_pine_spray(f,f.lerp(g,.5),g,tilt,.164+w*.131,value*.86,true)
	for k in 4:
		var s=Vector3.FORWARD.rotated(Vector3.UP,k*.912)
		_pine_spray(Vector3.UP*11.24,Vector3.UP*12.,Vector3.UP*12.93,s,.37,.83,true)
	finish(id)

func _twig_draw(img:Image,a:Vector2,axis:Vector2,steps:int):
	var b=a+axis
	var joint=a.lerp(b,.51)+axis.orthogonal()*randf2(-.13,.13)
	var width=maxi(0,steps-1)
	_pine_stroke(img,a,joint,width,Color.WHITE)
	_pine_stroke(img,joint,b,width,Color.WHITE)
	if steps==0:return
	var forward=Vector2.RIGHT
	for j in 3:
		var side=0. if j==0 else (1. if j==1 else -1.)
		var d=axis.rotated(randf2(-.13,.13)+side*randf2(.47,1.17))
		var start=b if j==0 else a.lerp(joint,randf2(.22,1.16))
		_twig_draw(img,start,(d.lerp(forward*d.length(),.31))*randf2(.5,.81),steps-1)

# Continuous tapered rings preserve joint silhouettes against the winter sky.
func _bark_curve(a:Vector3,joint:Vector3,b:Vector3,radius:float,c:Color,count:int):
	var axis=(b-a).normalized()
	var radial=axis.cross(Vector3.FORWARD if abs(axis.z)<.91 else Vector3.UP).normalized()
	var level=Vector3.UP*radius*.12
	for i in count:
		var m=radial.rotated(axis,i*TAU/count)
		var n=radial.rotated(axis,(i+1)*TAU/count)
		var cm=c
		cm.a=.136
		var p=joint+m*radius*.801
		var q=joint+n*radius*.801
		var u=b+m*radius*.58
		var v=b+n*radius*.58
		quad(a+m*radius,p,q,a+n*radius,cm)
		quad(p,u,v,q,cm)
		tri(u,v,b+level,cm)

func branch(a:Vector3,axis:Vector3,radius:float,depth:int):
	var b=a+axis
	var c=Color(.062,.043,.03)*randf2(.61,1.24)
	c.a=.136
	var up=Vector3.UP
	var joint=a.lerp(b,.5)
	if depth>=2:
		joint+=Vector3.FORWARD.rotated(up,rng.randf()*TAU)*axis.length()*.064
		var first=verts.size()
		_bark_curve(a,joint,b,radius,c,7 if depth>=4 else 4)
		_limbs.append_array(PackedInt32Array(range(first,verts.size())))
	else:
		limb(a-axis.normalized()*radius*.72,b,radius,radius*.43,c,3)
	if depth==0:
		var v=(b-a).normalized()
		var side=v.cross(Vector3.FORWARD if absf(v.z)<.91 else up).normalized()
		var base=b.lerp(a,.51)
		var tip=b+v*axis.length()*1.24+up*.16
		for q in 2:
			var broad=side.rotated(v,q*1.498)*(tip-base).length()*.413
			var uv0=Color(0.,0.,0.,.088)
			var uv1=Color(1.,0.,0.,.088)
			var uv2=Color(1.,1.,0.,.088)
			var uv3=Color(0.,1.,0.,.088)
			verts.append_array(PackedVector3Array([base-broad,tip-broad,tip+broad,tip+broad,base+broad,base-broad]))
			colors.append_array(PackedColorArray([uv0,uv1,uv2,uv2,uv3,uv0]))
			var n=v.cross(broad).normalized()
			for k in 6:normals.push_back(n)
		return
	for i in (3 if depth>=3 else 2):
		var r=Vector3.FORWARD.rotated(up,rng.randf()*TAU)
		var d=axis.normalized()+r*randf2(.54,1.39)+up*randf2(-.22,.46)
		var start=b if i==0 else b.lerp(joint,randf2(.24,.96))
		var stem=d.normalized()*axis.length()*randf2(.59,.83)
		branch(start-d.normalized()*radius*.25,stem,radius*randf2(.45,.66),depth-1)

# The projected pixel error accounts for FOV so binocular and close views
# automatically keep extra detail. Spruces share a distant cutout atlas.
func _silhouette():
	var img=Image.create(512,256,false,Image.FORMAT_RGBA8)
	var saved=rng.state
	rng.seed=197731
	_pine_stroke(img,Vector2(2,128),Vector2(498,128),3,Color(1,.11,.03))
	for i in range(195):
		var t=i/195.
		var x=67.+422.*t
		var side=1. if i%2==1 else -1.
		var length=randf2(.73,1.25)*pow(1.-t,.78)*95.+4.
		var root=Vector2(x,128)
		var tip=root+Vector2(-randf2(.31,.71)*length,side*length)
		var brightness=randf2(.24,.79)
		var cover=randf2(.13,.92)
		_pine_stroke(img,root,tip,2,Color(1,brightness,cover))
		for j in 11:
			var r=(j+rng.randf())*.091
			var start=root.lerp(tip,r)
			var h=(.32+.68*(1.-r))*randf2(7.,26.)*(1.-t*.7)
			var end=start+Vector2(-h,randf2(-.15,.65)*side*h)
			_pine_stroke(img,start,end,1,Color(1,brightness*.7,cover*.29))
			_pine_disc(img,start,roundi(h*.27),Color(1,brightness,cover))
	rng.state=saved
	img.generate_mipmaps()
	mat.set_shader_parameter("silhouette",ImageTexture.create_from_image(img))
	for j in 2:
		var x=Vector3.RIGHT.rotated(Vector3.UP,PI*.5*j)*3.35
		var a=Vector3.DOWN*.13
		var b=Vector3.UP*13.12
		var n=x.cross(Vector3.UP).normalized()
		verts.append_array(PackedVector3Array([a-x,b-x,b+x,b+x,a+x,a-x]))
		var u=Color(0,0,0,.204)
		var v=Color(1,0,0,.204)
		var w=Color(1,1,0,.204)
		var z=Color(0,1,0,.204)
		colors.append_array(PackedColorArray([u,v,w,w,z,u]))
		for i in 6:normals.push_back(n)
	finish(10)

func _append_lod(data,low):
	var added=low[Mesh.ARRAY_VERTEX].size()
	var offset=data[Mesh.ARRAY_VERTEX].size()
	for attribute in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR]:
		var values=data[attribute]
		values.append_array(low[attribute])
		data[attribute]=values
	return PackedInt32Array(range(offset,offset+added))

func _forest_lods():
	_silhouette()
	for id in 5:
		var data=meshes[id].surface_get_arrays(0)
		var size=data[Mesh.ARRAY_VERTEX].size()
		data[Mesh.ARRAY_INDEX]=PackedInt32Array(range(size))
		var levels={}
		if id<3:
			if id<2:
				levels[.056]=_append_lod(data,meshes[2].surface_get_arrays(0))
			levels[.154]=_append_lod(data,meshes[10].surface_get_arrays(0))
		else:
			var wood=PackedInt32Array()
			var boughs=_timber[id]
			for i in range(0,size,3):
				if data[Mesh.ARRAY_COLOR][i].a<.11:continue
				wood.append_array(PackedInt32Array([i,i+1,i+2]))
			levels[.064]=wood
			levels[.132]=boughs
		data[Mesh.ARRAY_TANGENT]=null
		var replacement=ArrayMesh.new()
		replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],levels)
		replacement.surface_set_material(0,mat)
		meshes[id]=replacement

func make(field_node,noise_tex):
	field=field_node
	rng.seed=482650
	mat=ShaderMaterial.new()
	mat.shader=preload("res://woodland.gdshader")
	mat.set_shader_parameter("grain",noise_tex)
	opaque=ShaderMaterial.new()
	opaque.shader=preload("res://understory.gdshader")
	opaque.set_shader_parameter("grain",noise_tex)
	for i in 3:pine(i,i==2)
	for i in 2:
		branch(Vector3.DOWN*.47,Vector3(randf2(-.22,.17),4.3,.22),.365,5)
		finish(3+i)
	_forest_lods()
	for j in 24:
		var d=Vector3.FORWARD.rotated(Vector3.UP,rng.randf()*TAU)
		var p=d*rng.randf()*.66-Vector3.UP*.08
		var h=randf2(.21,.73)
		var c=Color(.275,.163,.065)*randf2(.53,1.81)
		var tip=p+Vector3.UP*h+d*h*.48
		var side=d.cross(Vector3.UP)*.034
		tri(p-side,p+side,tip,c)
		tri(p+side,tip,tip+Vector3.UP*.12+d*.16,c*1.4)
	finish(5)
	var wood=Color(.138,.087,.052)
	for p in [0.,3.]:
		var q=Vector3(0,0,p)
		limb(q-Vector3.UP*.35,q+Vector3.UP*1.38,.092,.076,wood)
		limb(q+Vector3.UP*1.37,q+Vector3.UP*1.43,.096,.034,Color(.66,.78,.86))
	for h in [.46,1.03]:
		limb(Vector3(0,h,0),Vector3(0,h,3.05),.071,.071,wood,4)
		limb(Vector3(0,h+.058,0),Vector3(0,h+.058,3.05),.044,.044,Color(.6,.72,.8),4)
	finish(6)
	limb(Vector3.DOWN*.5,Vector3.UP*8.9,.148,.091,wood,8)
	for h in [7.55,8.34]:
		limb(Vector3(-1.35,h,0),Vector3(1.35,h,0),.089,.089,wood,4)
		limb(Vector3(-1.35,h+.064,0),Vector3(1.35,h+.064,0),.054,.054,Color(.65,.74,.85),4)
		for x in [-1.09,-.7,.7,1.09]:
			limb(Vector3(x,h,0),Vector3(x,h+.245,0),.065,.085,Color(.145,.18,.16))
	finish(7)
	for i in 9:
		var a=TAU*i/9.
		var b=TAU*(i+1)/9.
		var p=Vector3(cos(a),0,sin(a))
		var q=Vector3(cos(b),0,sin(b))
		var v=p*.62+Vector3.UP*(.34+.13*sin(a*3.))
		var w=q*.62+Vector3.UP*(.34+.13*sin(b*3.))
		quad(p-Vector3.UP*.24,q-Vector3.UP*.24,w,v,Color(.15,.145,.13))
		tri(v,w,Vector3.UP*.57,Color(.61,.69,.73))
	finish(8)

func cable(a,b):
	for j in [Vector3(-1.09,8.56,0),Vector3(1.09,8.56,0),Vector3(.7,7.77,0)]:
		for s in 12:
			var p=a.lerp(b,s/12.)+j-Vector3.UP*sin(PI*s/12.)*.85
			var q=a.lerp(b,(s+1.)/12.)+j-Vector3.UP*sin(PI*(s+1.)/12.)*.85
			limb(p,q,.016,.016,Color(.018,.017,.015),3)

func compile():
	if verts.size()>0:
		finish(9)
		place(9,Vector3.ZERO)
	for k in batches:
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=meshes[k.x]
		mm.instance_count=batches[k].size()
		var inst=MultiMeshInstance3D.new()
		inst.multimesh=mm
		for i in mm.instance_count:mm.set_instance_transform(i,batches[k][i])
		if k.x>=11 and k.x not in [15,23,26,34,37,38]:
			field.structures.bind_batch(mm,batches[k])
			inst.layers|=1<<19
		if k.x in [2,5,9]:
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k.x in [5,8]:
			inst.visibility_range_end=94.
			inst.visibility_range_end_margin=13.
		field.add_child(inst)
	batches.clear()
