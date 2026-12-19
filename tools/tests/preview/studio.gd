extends SceneTree
# Render the same set of actual game meshes in both projects. No post retouching.
var stage=Node3D.new()
var camera=Camera3D.new()
var vehicle
func _initialize():
	go.call_deferred()
func sun(from,energy,tint,shade=false):
	var light=DirectionalLight3D.new()
	stage.add_child(light)
	light.position=from
	light.look_at(Vector3.ZERO)
	light.light_color=Color(tint)
	light.light_energy=energy
	light.shadow_enabled=shade
	light.light_angular_distance=1.1
	light.directional_shadow_max_distance=35.
	light.shadow_normal_bias=.56
	light.shadow_bias=.035
func go():
	var args=OS.get_cmdline_user_args()
	var path=args[0]
	var version=args[1]
	root.add_child(stage)
	root.msaa_3d=Viewport.MSAA_4X
	root.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("343c40")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e2e8ee")
	env.ambient_light_energy=.39
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.96
	env.tonemap_white=4.5
	env.ssao_enabled=true
	env.ssao_radius=.56
	env.ssao_intensity=3.4
	env.ssao_power=1.6
	env.ssao_light_affect=.62
	var world=WorldEnvironment.new()
	world.environment=env
	stage.add_child(world)
	var ground=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(3000.,3000.)
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""shader_type spatial;
	varying vec3 p;
	void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
	void fragment(){
		float d=length(p.xz*vec2(1.0,.65));
		float light=1.-smoothstep(1.2,12.,d);
		vec3 floor_color=mix(vec3(.012,.019,.022),vec3(.048,.060,.062),light);
		float occlusion=mix(.17,1.,smoothstep(.78,1.40,length(p.xz/vec2(1.78,3.2))));
		ALBEDO=floor_color*occlusion;
		ROUGHNESS=1.;
		SPECULAR=.05;
	}"""
	plane.material=mat
	ground.mesh=plane
	stage.add_child(ground)
	sun(Vector3(-6.,8.,-5.),1.6,"ffefda",true)
	sun(Vector3(3.,4.,6.),1.15,"d2ebff")
	sun(Vector3(-8.,1.,1.),.48,"e0edff")
	stage.add_child(camera)
	camera.current=true
	vehicle=load("res://vehicle.gd").new()
	stage.add_child(vehicle)
	vehicle.build(false,32,36)
	vehicle.set_climate(0)
	for i in 6:await RenderingServer.frame_post_draw
	for id in [36,29,43]:
		if args.size()>2 and not args.has(str(id)):continue
		vehicle.set_profile(id)
		var a=preload("res://atelier.gd").build(id)
		print("profile ",id," vertices ",a[0].surface_get_array_len(0)," + ",a[1].surface_get_array_len(0)," + ",a[2].surface_get_array_len(0))
		var z=-.60 if id==36 else -.53 if id==29 else -.25
		var offset=Vector3(.05,1.35 if id==36 else 1.12,z-.38)
		await shoot(path,version,id,0,offset,Vector3(-.85,.36,-.70),11.25,16.)
		await shoot(path,version,id,1,Vector3(0,1.41 if id==36 else 1.12,-1.08 if id==36 else -.99 if id==29 else -.47),Vector3(-1.,.103,0.),10.58,19.)
		await shoot(path,version,id,2,Vector3(-1.5,.678,-.98),Vector3(-1.,.105,-.21),4.93,7.7)
		await shoot(path,version,id,3,Vector3(0,2.23 if id==36 else 1.74 if id==29 else 1.65,0.24 if id==43 else -.085),Vector3(-1.,.52,.52),4.81,7.7)
		await shoot(path,version,id,4,Vector3(0,1.19,-.10),Vector3(.51,.62,.86),9.32,13.)
		if id==43:
			await shoot(path,version,id,5,Vector3(0,1.671,.222),Vector3(.21,.78,1.),4.13,6.38)
			await shoot(path,version,id,6,Vector3(0,1.631,.261),Vector3(-.239,1.52,.59),4.51,6.85)
	preload("res://atelier.gd").cache.clear()
	quit()
func shoot(path,version,id,index,point,direction,width,dist):
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL if index==1 else Camera3D.PROJECTION_PERSPECTIVE
	camera.size=width*9./16.
	camera.position=point+direction.normalized()*dist
	camera.look_at(point,Vector3.UP)
	camera.fov=rad_to_deg(2.*atan(width*.5*9./16./dist))
	for i in 5:await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	var result=pic.save_webp(path.path_join("%s_%d_%d.webp"%[version,id,index]),true,.95)
	if result!=OK:printerr("Render write failed ",result)
