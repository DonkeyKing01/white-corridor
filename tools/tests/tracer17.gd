extends SceneTree
## Compare the same visual proxy in third person and both optical views.
## Godot --windowed --position 30000,30000 --resolution 1280x720 --audio-driver Dummy --fixed-fps 60 --script <absolute path>/tools/tests/tracer17.gd
## Optional `-- before` loads the 1.6 source archive. `-- abs` isolates the projection sign fix.
const OUT="res://../checks/tracer17"
var camera=Camera3D.new()
var sprite=MeshInstance3D.new()
var material=ShaderMaterial.new()
var root_dir=OUT
var tests=0
var fails=0
var legacy=false

func _initialize():run.call_deferred()

func setup():
	if legacy:
		var archive=ZIPReader.new()
		var status=archive.open("res://../build/WhiteCorridor-1.6-Source.zip")
		assert(status==OK)
		var code=archive.read_file("game/fx/streak.gdshader").get_string_from_utf8()
		archive.close()
		assert(not code.is_empty())
		if OS.get_cmdline_user_args().has("abs"):
			code=code.replace("PROJECTION_MATRIX[1][1]","abs(PROJECTION_MATRIX[1][1])")
		material.shader=Shader.new()
		material.shader.code=code
	else:
		material.shader=preload("res://fx/streak.gdshader")
	sprite.mesh=QuadMesh.new()
	sprite.mesh.material=material
	sprite.extra_cull_margin=4.
	sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sprite)

func set_streak(head:Vector3,heading:Vector3) -> Vector2i:
	sprite.global_position=head
	if legacy:
		sprite.look_at(head+heading)
		return Vector2i.ZERO
	var step=(heading.normalized()*2.).limit_length(1.65)
	sprite.set_instance_shader_parameter("trail_delta",step)
	# Below four pixels the head and tail overlap. Check that they merge into one dot.
	var origin=camera.unproject_position(head)
	var delta=(camera.unproject_position(head-step)-origin)*Vector2(root.size)/(2.*origin)
	return Vector2i(delta.normalized().round()) if delta.length()>=4. else Vector2i.ZERO

func check(ok:bool,key:String,detail:String):
	if ok:return
	fails+=1
	push_error(key+"  "+detail)

func capture(key:String,save:bool,mode:int=0,expected_visible:bool=true,tail=Vector2i.ZERO):
	await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	if save:
		var status=img.save_png(root_dir.path_join(key+".png"))
		assert(status==OK)
	var center=Vector2i(img.get_size()/2)
	var baseline=img.get_pixel(7,7).r8
	var l=center.x
	var r=center.x-1
	var t=center.y
	var b=center.y-1
	var peak=0
	var count=0
	var saturated=0
	var region=Vector2i(586,155) if legacy else Vector2i(68,68)
	for y in range(center.y-region.y,center.y+region.y):
		for x in range(center.x-region.x,center.x+region.x):
			var col=img.get_pixel(x,y)
			peak=maxi(peak,col.r8)
			if col.r8<baseline+12:continue
			l=mini(l,x)
			r=maxi(r,x)
			t=mini(t,y)
			b=maxi(b,y)
			count+=1
			if col.r8>246:saturated+=1
	if count==0:print(key," invisible")
	else:print(key," size=",r-l+1,"x",b-t+1," px  x=",l-center.x,"..",r-center.x," area=",count," saturated=",saturated," peak=",peak)
	tests+=1
	if legacy:return
	check((count>0)==expected_visible,key,"unexpected visibility")
	if not expected_visible:return
	var cap=10 if mode==1 or tail==Vector2i.ZERO else 30
	check(maxi(r-l+1,b-t+1)<=cap,key,"glow footprint too large")
	check(saturated<10,key,"overexposed core")
	check(img.get_pixelv(center).r8>baseline+12,key,"missing or displaced head")
	if tail.x!=0:check((l+r+1-2*center.x)*tail.x>0,key,"horizontal direction reversed")
	if tail.y!=0:check((t+b+1-2*center.y)*tail.y>0,key,"vertical direction reversed")

func run():
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	assert(root.size==Vector2i(1280,720))
	if OS.get_cmdline_user_args().has("before"):root_dir=OUT+"-before"
	if OS.get_cmdline_user_args().has("abs"):root_dir=OUT+"-abs"
	legacy=root_dir!=OUT
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root_dir))
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(.25,.27,.29)
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_white=4.3
	env.tonemap_exposure=1.19
	env.glow_enabled=true
	env.glow_intensity=.36
	env.glow_bloom=.05
	env.glow_hdr_threshold=1.26
	camera.environment=env
	camera.near=.071
	camera.far=900.
	root.add_child(camera)
	camera.current=true
	setup()
	for i in 7:await process_frame
	for fov in [57.,18.,8.5]:
		camera.fov=fov
		for d in [5.,40.,180.]:
			for a in [0.,6.,90.,180.]:
				var dir=Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(-a))
				var tail=set_streak(Vector3.FORWARD*d,dir)
				await capture("fov%04.1f-depth%03d-angle%03d"%[fov,d,a],d<=40. and a<180. and not root_dir.ends_with("-abs"),0,true,tail)
	if not legacy:
		camera.fov=57.
		for heading in [Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3(1,1,0)]:
			set_streak(Vector3.FORWARD*40.,heading)
			await capture("direction-"+str(heading),false,0,true,Vector2i(-heading.x,heading.y))
		for d in [1.,450.]:
			set_streak(Vector3.FORWARD*d,Vector3.RIGHT)
			await capture("fade-%03d"%d,false,0,false)
		for mode in [1,2]:
			material.set_shader_parameter("tracer_mode",mode)
			for fov in [57.,18.,8.5]:
				camera.fov=fov
				for d in [5.,40.,180.]:
					set_streak(Vector3.FORWARD*d,Vector3.RIGHT)
					await capture("mode%d-fov%04.1f-depth%03d"%[mode,fov,d],mode==1 and d==40.,mode,mode==1)
	print("TRACER_QA ",tests," cases ",fails," failures")
	quit(1 if fails>0 else 0)
