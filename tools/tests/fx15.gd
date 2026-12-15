extends SceneTree
## Run with --headless --path game --script .../tools/tests/fx15.gd.
## For optional renderer checks use --fixed-fps 60 --audio-driver Dummy
## --resolution 1280x720 and append -- --capture. Output in user://fx15.
const Effects=preload("res://effects.gd")
var scene := Node3D.new()
var cam := Camera3D.new()
var fx
var failed := false

func _initialize():
	run.call_deferred()

func check(value: bool, message: String):
	if value: return
	failed=true
	push_error(message)

func run():
	root.add_child(scene)
	scene.add_child(cam)
	cam.position=Vector3(0.,3.6,16.)
	cam.look_at(Vector3(0.,1.82,0.))
	cam.fov=39.
	fx=Effects.new()
	scene.add_child(fx)
	fx.set_process(false)
	fx._rng.seed=19450112
	var p:=Vector3.UP*1.79
	for grade in 4:
		fx.contact(p,Vector3.BACK,Vector3(8.,.1,-4.),grade)
		fx._process(.033)
		check(fx._sprites.visible_instance_count>4,"Empty impact %d"%grade)
		var signature: Array=[]
		for b in fx._live:
			if b.kind not in signature: signature.append(b.kind)
		check([9,13,5,0][grade] in signature,"Incorrect contact style %d"%grade)
		for i in 80: fx._process(.033)
		check(fx._live.is_empty(),"Impact retained particles")
	for i in 20:
		fx.warning(p)
		fx._process(.07)
		fx._process(.07)
	check(fx._live.size()<40 and fx._sprites.visible_instance_count>0,"Warning pulse budget")
	for i in 37: fx._process(.033)
	check(fx._live.is_empty(),"Warning lingered")
	fx.cookoff(p)
	fx._process(.016)
	var initial: int=fx._sprites.visible_instance_count
	check(initial<fx._live.size(),"Secondary stages were not queued")
	for i in 20: fx._process(.016)
	check(fx._sprites.visible_instance_count>initial,"Missing late burst")
	for i in 175: fx._process(.04)
	check(fx._live.is_empty(),"Secondary effects did not expire")
	var remote:=p+Vector3.FORWARD*178.
	fx.cannon(remote,Vector3.FORWARD,1.)
	fx._process(.03)
	var low: int=fx._sprites.visible_instance_count
	for i in 80: fx._process(.033)
	cam.fov=8.5
	cam.look_at(remote)
	fx.cannon(remote,Vector3.FORWARD,1.)
	fx._process(.03)
	check(fx._sprites.visible_instance_count>low,"Missing optical detail")
	cam.fov=39.
	cam.look_at(p)
	for i in 80: fx._process(.033)
	for i in 22:
		fx.cannon(p+Vector3.RIGHT*(i-11),Vector3.FORWARD,1.3)
		fx.contact(p,Vector3.UP,Vector3.DOWN,i%4)
		fx.cookoff(p)
	fx._process(.048)
	check(fx._live.size()<=fx.CAPACITY and fx.get_child_count()<=13,"Over budget")
	print("FX15 stress ",fx._live.size()," particles, ",fx.get_child_count()-1," lights")
	for i in 200: fx._process(.033)
	check(fx._live.is_empty(),"Particles leaked")
	fx.free()
	if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
		await captures()
	scene.queue_free()
	await process_frame
	print("FX15 ","failed" if failed else "passed")
	quit(1 if failed else 0)

func save_shot(id:String,frames:int):
	for i in frames: await process_frame
	await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path("user://fx15/"+id+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Unable to save "+path)
	print(path," particles=",fx._sprites.visible_instance_count)

func captures():
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://fx15"))
	var field = load("res://field.gd").new()
	scene.add_child(field)
	field.add_child(field.weather)
	field.add_child(field.fences)
	var grain := FastNoiseLite.new()
	grain.frequency=.042
	var image:=grain.get_seamless_image(512,512)
	image.generate_mipmaps()
	field.grain=ImageTexture.create_from_image(image)
	field.lighting()
	var floor_mesh:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(240.,240.)
	floor_mesh.mesh=plane
	var terrain:=ShaderMaterial.new()
	terrain.shader=preload("res://winter.gdshader")
	terrain.set_shader_parameter("grain",field.grain)
	floor_mesh.material_override=terrain
	scene.add_child(floor_mesh)
	var actor=load("res://vehicle.gd").new()
	scene.add_child(actor)
	actor.build(false,32,4)
	actor.rotation.y=-1.32
	fx=Effects.new()
	scene.add_child(fx)
	fx._rng.seed=19450112
	cam.position=Vector3(3.1,3.5,13.)
	cam.fov=31.
	cam.look_at(Vector3(1.8,1.81,0.))
	for n in 10: await process_frame
	fx.cannon(actor.muzzle.global_position,-actor.muzzle.global_basis.z,1.17)
	await save_shot("flash",4)
	await save_shot("gust",17)
	for n in 120: await process_frame
	cam.fov=21.
	cam.look_at(Vector3.UP*1.45)
	for grade in 4:
		fx.contact(Vector3(.3,1.34,1.45),Vector3.BACK,Vector3(.89,.22,-.23),grade)
		await save_shot("contact%d"%grade,6)
		for n in 90: await process_frame
	cam.fov=39.
	cam.position=Vector3(1.,3.45,23.)
	cam.look_at(Vector3.UP*5.84)
	fx.blast(Vector3.UP*1.65,"kill")
	fx.fire(Vector3.UP*1.6)
	for n in 59: await process_frame
	fx.cookoff(Vector3.UP*1.6)
	await save_shot("burst",12)
	await save_shot("jets",21)
	await save_shot("smoke",54)
	cam.fov=8.5
	cam.position=Vector3(0.,2.46,103.)
	cam.look_at(Vector3.UP*1.5)
	fx.cannon(cam.position-cam.global_basis.z*3.9-Vector3.UP*.38,-cam.global_basis.z,1.27)
	await save_shot("optic-flash",4)
	await save_shot("optic-clear",12)
