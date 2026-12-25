extends Node3D

var blocks:Array[AABB]=[]
var houses=[]
var tree_points=[]
var rng=RandomNumberGenerator.new()
var sun=DirectionalLight3D.new()
var env=Environment.new()
var weather=Node3D.new()
var biome=preload("res://biome.gd").new()
var grain
var fences=preload("res://props.gd").new()
var village
const TRACK_CAPACITY := 2600 # Two stamps per sample.
var tracks=MultiMesh.new()
var printed:=0 # Next pair in the ring.
var ashes=[]
const EXTENT=Vector2(142,191)
# Large fields carry their own driving limit and rear bases.
var extent:=Vector2(480,620)
var home:=Vector2(0,510)
var rival:=Vector2(0,-510)
# True when the first team starts in the north.
var inverted:=false

# An assembly point on dry land, moved towards the objective if need be.
func ashore(q:Vector2,_site:Vector2)->Vector2:
	return q

func facing(foe:bool)->float:
	return PI if foe!=inverted else 0.
const DEST=[Vector3(-5,0,55), Vector3(0,0,-47), Vector3(3,0,-150)]

func road(z):
	return 3.8*sin(z*.024)-2.1*cos(z*.044)

func h(x:float,z:float)->float:
	var side=smoothstep(8.,74.,absf(x))
	var distant=smoothstep(134.,364.,Vector2(x,z*.66).length())
	return .82*sin(z*.026)+.33*sin(z*.063+x*.016)+.45*sin(x*.054)+side*(1.5*sin(x*.078+z*.056)+.92*sin(z*.103)+.28*sin(x*.211+z*.173)) + distant*(36.+15.*sin(x*.023-z*.017)+8.*cos(z*.046+x*.023)+3.4*sin(x*.075+z*.058))

func pos(x,z):
	return Vector3(x,h(x,z),z)

func setup():
	rng.seed=264412
	var n=FastNoiseLite.new()
	n.seed=104
	n.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency=.038
	n.fractal_octaves=5
	n.fractal_gain=.57
	var img=n.get_seamless_image(512,512,false,false,.23)
	img.generate_mipmaps()
	grain=ImageTexture.create_from_image(img)
	lighting()
	terrain()
	biome.make(self,grain)
	architecture()
	forest()
	add_child(fences)
	scatter()
	fences.compile(grain)
	biome.compile()
	make_tracks()
	add_child(weather)
	snow()
	signpost(road(131)+5.6,131,"BASTOGNE")
	signpost(road(18)-6.4,18,"ASSENOIS")
	signpost(road(-78)+5.7,-78,"BASTOGNE")

func lighting():
	var sky=Sky.new()
	var m=ShaderMaterial.new()
	m.shader=preload("res://sky.gdshader")
	m.set_shader_parameter("grain",grain)
	var light_dir=Vector3(-.52,.34,-.87).normalized()
	m.set_shader_parameter("sun",light_dir)
	sky.sky_material=m
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#afc4d9")
	env.ambient_light_energy=.78
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled=true
	env.fog_light_color=Color("#b5c1c8")
	env.fog_light_energy=.95
	env.fog_density=.0042
	env.fog_sun_scatter=.28
	env.fog_sky_affect=.12
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_white=4.3
	env.tonemap_exposure=1.19
	env.ssao_enabled=RenderingServer.get_current_rendering_method()=="forward_plus"
	env.ssao_radius=1.3
	env.ssao_intensity=2.5
	env.ssao_detail=.67
	env.glow_enabled=true
	env.glow_intensity=.36
	env.glow_bloom=.05
	env.glow_hdr_threshold=1.26
	var world=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	sun.light_energy=2.35
	sun.light_color=Color("#ffdbab")
	sun.shadow_enabled=true
	sun.shadow_bias=.022
	sun.shadow_normal_bias=.85
	sun.directional_shadow_max_distance=158.
	sun.directional_shadow_blend_splits=true
	sun.light_angular_distance=.68
	add_child(sun)
	sun.look_at(-light_dir,Vector3.UP)

func dusk(on:bool):
	sun.light_energy=.58 if on else 2.35
	sun.light_color=Color("#94b4e5" if on else "#ffdbab")
	env.ambient_light_color=Color("#7794bc" if on else "#afc4d9")
	env.ambient_light_energy=.62 if on else .78
	env.fog_light_energy=.43 if on else .95
	env.fog_light_color=Color("#7790ae" if on else "#b5c1c8")
	env.fog_sun_scatter=.02 if on else .28
	env.fog_density=.0054 if on else .0042
	env.background_energy_multiplier=.175 if on else 1.
	env.sky.sky_material.set_shader_parameter("dusk",1. if on else 0.)
	env.glow_intensity=.64 if on else .36

func make_ground_mesh():
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	var vertices=PackedVector3Array()
	var normals=PackedVector3Array()
	var indices=PackedInt32Array()
	const GRID=152
	for j in range(-GRID,GRID+1):
		for i in range(-GRID,GRID+1):
			var z=j*1.45+signi(j)*pow(maxi(0,absi(j)-131),2.)*1.02
			var x=i*1.25+signi(i)*pow(maxi(0,absi(i)-115),2.)*.36
			vertices.append(pos(x,z))
			normals.append(Vector3(h(x-.5,z)-h(x+.5,z),1.,h(x,z-.5)-h(x,z+.5)).normalized())
			if i<GRID and j<GRID:
				var p=vertices.size()-1
				var q=p+GRID*2+1
				indices.append_array(PackedInt32Array([p,p+1,q,p+1,q+1,q]))
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func terrain():
	var mesh=load("res://terrain.res") if ResourceLoader.exists("res://terrain.res") else make_ground_mesh()
	var ground=MeshInstance3D.new()
	ground.mesh=mesh
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://winter.gdshader")
	mat.set_shader_parameter("grain",grain)
	ground.material_override=mat
	add_child(ground)

func block(x,z,w,d,top):
	var root=pos(x,z)
	blocks.append(AABB(root-Vector3(w*.5,2.,d*.5),Vector3(w,top+2.,d)))

func architecture():
	if ResourceLoader.exists("res://village.gd") and ResourceLoader.exists("res://village/church0.res"):
		village=load("res://village.gd").new()
		add_child(village)
	# Farm, fork, main village and aid station
	for row in [
		[-28,128,1,1],[-24,109,0,1],[29,87,3,0],[45,85,1,0],
		[-33,76,0,0],[-51,78,1,0],[-29,44,3,1],[20,65,0,3],
		[-39,6,1,1],[27,11,0,3],[30,-4,3,0],
		[-15,-14,0,1],[-30,-19,0,0],[-14,-32,3,1],[16,-27,0,3],[34,-29,1,0],
		[-39,-33,1,2],[-62,-36,0,0],[53,-32,0,0],[68,-30,3,0],
		[-23,-71,2,2],[-47,-62,0,2],[-63,-65,0,2],[-79,-64,1,2],
		[19,-61,3,3],[32,-61,0,2],[51,-60,3,2],[21,-77,0,3],
		[-20,-94,0,1],[31,-114,1,3],[-41,-122,3,0],
		[-28,-167,0,1],[-50,-164,1,0],[46,-178,3,3],
		[81,114,1,3],[100,115,0,0],[-103,8,0,1],[89,-112,1,2],
		[-57,-237,0,0],[-27,-240,1,0],[30,-254,2,0],[58,-250,0,0]
	]:
		var x=row[0]
		var z=row[1]
		var kind=row[2]
		var w=[10.,14.,12.,10.][kind]
		var d=[8.,9.,20.,8.][kind]
		if row[3]%2==1:
			var t=w
			w=d
			d=t
		block(x,z,w,d,5.8 if kind!=3 else 2.6)
		houses.append(Vector4(x,z,w,d))
		if village:
			var obj=village.house(kind,houses.size())
			add_child(obj)
			obj.position=pos(x,z)-Vector3.UP*.085
			obj.rotation.y=-row[3]*PI*.5+rng.randf_range(-.08,.08)
		if kind==3:ashes.append(pos(x,z)+Vector3.UP*1.45)

func tree(x,z,faraway=false,forced=-1):
	if abs(x-road(z))<6.1 or abs(z+47.-x*.074)<5. or abs(z-55.+x*.24)<5.:return
	if abs(x)<20 and z>135.:return
	if abs(x)<12.8 and z<116.:return
	var p=pos(x,z)
	for b in houses:
		if abs(b.x-x)<b.z*.5+1.7 and abs(b.y-z)<b.w*.5+1.7:return
	var id=rng.randi_range(0,1) if rng.randf()>.26 else rng.randi_range(3,4)
	if forced>=0:id=forced
	if faraway:id=2
	var scale1=rng.randf_range(.57,1.46)
	biome.place(id,p,rng.randf()*TAU,Vector3.ONE*scale1)
	if not faraway:
		tree_points.append(Vector2(x,z))
		if scale1>1.15 and absf(x)<110.:block(x,z,.41,.41,5.3)

func forest():
	for i in 2000:
		var x=rng.randf_range(-385,385)
		var z=rng.randf_range(-430,430)
		if abs(x)>146 or abs(z)>200:tree(x,z,true)
	for row in [[-98,130,55,79],[58,155,28,45],[101,38,37,65],[-76,-39,38,37],[-89,-127,51,79],[76,-145,44,58],[-16,-201,29,17],[33,-205,24,28]]:
		for j in 95:
			var x=row[0]+rng.randf_range(-row[2],row[2])
			var z=row[1]+rng.randf_range(-row[3],row[3])
			tree(x,z,abs(x)>112)
	for i in 86:
		tree(rng.randf_range(-105.,105.),rng.randf_range(-184.,154.))
	for row in [[-11,134,4],[15,122,3],[18,127,1],[-14,118,0],[26,142,0],[-14,86,4],[16,42,3],[-19,25,4],[-11,-117,0],[12,-119,1],[-14,-126,3],[15,-109,4],[-28,152,1],[22,162,3]]:
		tree(row[0],row[1],false,row[2])

func scatter():
	for j in 4800:
		var z=rng.randf_range(-200,203)
		var x=rng.randf_range(-130,130) if j<3230 else road(z)+(1 if j%2==0 else -1)*rng.randf_range(3.8,8.)
		if abs(x-road(z))<3.4:continue
		var scale1=rng.randf_range(.26,1.05)
		var id=5 if rng.randf()>.14 else 8
		if id==8:scale1*=.52
		biome.place(id,pos(x,z),rng.randf()*TAU,Vector3.ONE*scale1)
	for row in [[-10,91,15],[12,106,19],[-16,7,9],[14,-8,12],[-10,-142,12],[12,-163,14],[15,57,11],[-22,-98,4]]:
		for j in row[2]:
			if rng.randf()<.16:continue
			var p=pos(row[0],row[1]+j*3.)
			fences.add_span(p,pos(p.x,p.z+3.))
	var last
	for j in 14:
		var z=192.-j*31.
		var p=pos(road(z)+7.,z)
		biome.place(7,p)
		if last:biome.cable(last,p)
		last=p

func crush(p:Vector3) -> bool:
	return fences.crush(p)

func restore_fences() -> void:
	fences.restore()

func box(parent,size,where,color):
	var mesh=BoxMesh.new()
	mesh.size=size
	var obj=MeshInstance3D.new()
	obj.mesh=mesh
	var m=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=.87
	obj.material_override=m
	parent.add_child(obj)
	obj.position=where
	return obj

func signpost(x,z,caption):
	var node=Node3D.new()
	add_child(node)
	node.position=pos(x,z)
	node.rotation.y=-.24 if x>0 else .23
	box(node,Vector3(.13,2.85,.12),Vector3.UP*1.32,Color("#463b2c"))
	box(node,Vector3(3.1,.66,.11),Vector3.UP*2.1,Color("#302e26"))
	box(node,Vector3(3.,.56,.012),Vector3(0,2.1,.063),Color("#d0c7a9"))
	box(node,Vector3(3.14,.07,.17),Vector3.UP*2.44,Color("#e6eef4"))
	var text=Label3D.new()
	text.text=caption
	text.pixel_size=.0065
	text.font_size=65
	text.outline_size=0
	text.modulate=Color("#2a2c25")
	text.position=Vector3(0,2.1,.072)
	node.add_child(text)

func make_tracks():
	var i=MultiMeshInstance3D.new()
	var mesh=PlaneMesh.new()
	mesh.size=Vector2(.62,.197)
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(.084,.052,.038,.57)
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material=m
	tracks.transform_format=MultiMesh.TRANSFORM_3D
	tracks.mesh=mesh
	tracks.instance_count=TRACK_CAPACITY
	# Moving a pair shouldn't require a new aggregate bound over all old marks.
	# All routes, including the outskirts of both large maps, lie in this volume.
	var reach:=Vector2(maxf(496.,extent.x+16.),maxf(636.,extent.y+16.))
	tracks.custom_aabb=AABB(Vector3(-reach.x,-48,-reach.y),Vector3(2.*reach.x,176,2.*reach.y))
	tracks.visible_instance_count=0
	i.multimesh=tracks
	i.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)

func stamp(p:Vector3,basis:Basis) -> void:
	var offset:=basis.x*1.24
	var left:=p-offset
	var right:=p+offset
	left.y=h(left.x,left.z)+.041
	right.y=h(right.x,right.z)+.041
	tracks.set_instance_transform(printed,Transform3D(basis,left))
	tracks.set_instance_transform(printed+1,Transform3D(basis,right))
	printed+=2
	if tracks.visible_instance_count<TRACK_CAPACITY:
		tracks.visible_instance_count=printed
	if printed==TRACK_CAPACITY:
		printed=0

func snow():
	var flakes=GPUParticles3D.new()
	weather.add_child(flakes)
	var mat=ParticleProcessMaterial.new()
	mat.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents=Vector3(18.,7.,18.)
	mat.direction=Vector3(.63,-1.,-.16)
	mat.spread=15.
	mat.gravity=Vector3(.07,-.14,0.)
	mat.initial_velocity_min=1.14
	mat.initial_velocity_max=2.1
	mat.scale_min=.4
	mat.scale_max=1.3
	var flake=QuadMesh.new()
	flake.size=Vector2(.021,.031)
	var white=ShaderMaterial.new()
	white.shader=preload("res://fx/flake.gdshader")
	flake.material=white
	flakes.draw_pass_1=flake
	flakes.process_material=mat
	flakes.amount=1570
	flakes.lifetime=5.4
	flakes.preprocess=3.4
	flakes.visibility_aabb=AABB(Vector3(-32,-26,-32),Vector3(64,52,64))
	flakes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
