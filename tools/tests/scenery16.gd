extends SceneTree
## --headless --path game --script <...>/scenery16.gd
## Optional native renders with --fixed-fps 60 --resolution 1280x720
## --audio-driver Dummy --path game --script <...>/scenery16.gd -- --capture
const FX := preload("res://effects.gd")
const SURFACES := ["snow","dirt","wall","ice","wreck"]
var world := Node3D.new()
var cam := Camera3D.new()
var fx := FX.new()
var failed := false

func _initialize():
	run.call_deferred()

func check(ok:bool, message:String):
	if ok: return
	failed=true
	push_error(message)

func run():
	root.add_child(world)
	world.add_child(cam)
	cam.position=Vector3(0.,3.1,15.)
	cam.look_at(Vector3.UP*1.43)
	cam.fov=34.
	world.add_child(fx)
	fx.set_process(false)
	fx._rng.seed=19450111
	for i in SURFACES.size():
		var tag:String=SURFACES[i]
		var flat:=i in [0,1,3]
		var face:=Vector3.UP if flat else Vector3.BACK
		var p:=Vector3.ZERO if flat else Vector3.UP*1.95
		fx.scenery(p,face,Vector3(1.,-.21,-.82),tag)
		var kinds: Array=[]
		var chips:=0
		for b in fx._live:
			if b.kind not in kinds: kinds.append(b.kind)
			if b.kind>=FX.CLUMP: chips+=1
		check(kinds.has(FX.POWDER+i) and kinds.has(FX.CLUMP+i),tag+" palette")
		check(chips>15 and fx._live.size()<=100,tag+" near count")
		var first_velocity:=fx._live[0].v
		var hits:=0
		for t in 89:
			fx._process(.033)
			if t==4: check(fx._sprites.visible_instance_count>=20,tag+" visibility")
			for b in fx._live:
				if b.kind<FX.CLUMP: continue
				check(b.ground.distance_to(b.p)>-.0001,tag+" below ground")
				if b.drag==0.: hits+=1
		check(hits>0,tag+" settling")
		check(fx._live.is_empty(),tag+" expiration")
		fx.scenery(p,face,Vector3(1.,-.21,-.82),tag)
		check(first_velocity!=fx._live[0].v,tag+" variation")
		for t in 42: fx._process(.067)
		print("SCENERY ",tag," kinds=",kinds," fragments=",chips)
	# Same random sequence, mirrored direction. Totals must also mirror.
	var sums: Array[Vector3]=[]
	for d in [Vector3.LEFT,Vector3.RIGHT]:
		fx._rng.seed=91
		fx.scenery(Vector3.ZERO,Vector3.UP,d,"snow")
		var sum:=Vector3.ZERO
		for b in fx._live: sum+=b.v
		sums.append(sum)
		for t in 42: fx._process(.067)
	check(sums[0].x<-10. and sums[1].x>10.,"Directional bias")
	var far_point:=Vector3.FORWARD*400.
	cam.look_at(far_point)
	fx.scenery(far_point,Vector3.UP,Vector3.FORWARD,"ice")
	fx._process(.05)
	var far_count:=fx._sprites.visible_instance_count
	for t in 42: fx._process(.067)
	cam.fov=8.5
	fx.scenery(far_point,Vector3.UP,Vector3.FORWARD,"ice")
	fx._process(.05)
	check(far_count>0 and fx._sprites.visible_instance_count>far_count,"Optical detail")
	print("SCENERY 415m ",far_count," to ",fx._sprites.visible_instance_count," visible")
	for t in 42: fx._process(.067)
	for i in 135:
		fx.scenery(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,SURFACES[i%5])
	check(fx._live.size()<=FX.CAPACITY and fx.get_child_count()<=13,"Stress budget")
	for t in 89: fx._process(.033)
	check(fx._live.is_empty(),"Stress expiration")
	if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
		await captures()
	world.queue_free()
	await process_frame
	print("SCENERY16 ","failed" if failed else "passed")
	quit(1 if failed else 0)

func captures():
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://fx16"))
	var field=load("res://field.gd").new()
	world.add_child(field)
	field.add_child(field.weather)
	field.add_child(field.fences)
	var n:=FastNoiseLite.new()
	n.frequency=.042
	var texture:=n.get_seamless_image(512,512)
	texture.generate_mipmaps()
	field.grain=ImageTexture.create_from_image(texture)
	field.lighting()
	var floor_mesh:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(215.,215.)
	floor_mesh.mesh=plane
	var terrain:=ShaderMaterial.new()
	terrain.shader=preload("res://winter.gdshader")
	terrain.set_shader_parameter("grain",field.grain)
	floor_mesh.material_override=terrain
	world.add_child(floor_mesh)
	var houses:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=Vector3(14.,5.,3.)
	houses.mesh=box
	houses.position=Vector3(0.,2.5,-1.5)
	var plaster:=StandardMaterial3D.new()
	plaster.albedo_color=Color(.41,.36,.32)
	houses.material_override=plaster
	world.add_child(houses)
	var actor=load("res://vehicle.gd").new()
	world.add_child(actor)
	actor.build(false,32,4)
	actor.rotation.y=-1.52
	actor.position=Vector3.FORWARD*1.4
	cam.position=Vector3(5.2,3.3,14.)
	cam.fov=27.
	cam.look_at(Vector3.UP*1.88)
	fx.set_process(true)
	for i in 10: await process_frame
	for tag in SURFACES:
		actor.visible=tag=="wreck"
		houses.visible=tag=="wall"
		var flat:bool=tag in ["snow","dirt","ice"]
		var pos:=Vector3.ZERO if flat else Vector3.UP*1.43
		var normal:=Vector3.UP if flat else Vector3.BACK
		fx.scenery(pos,normal,Vector3(.93,-.12,-.71),tag)
		for i in (7 if tag=="wreck" else 17): await process_frame
		await RenderingServer.frame_post_draw
		var path:=ProjectSettings.globalize_path("user://fx16/"+tag+".png")
		check(root.get_texture().get_image().save_png(path)==OK,"Capture failed")
		print(path," particles=",fx._sprites.visible_instance_count)
		for i in 42: fx._process(.067)
