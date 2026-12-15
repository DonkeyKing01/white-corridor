extends SceneTree
# Verify all artwork independently of map placement. A native Vulkan run
# also emits contact prints to the local checks directory.
const Flora=preload("res://climate_flora.gd")
const Field=preload("res://field.gd")
var field
var camera
var library
func _initialize():
	run.call_deferred()

func _place(key:String,x:float,z:float,scale1:float=1.,rotation:float=0.):
	var inst=MeshInstance3D.new()
	inst.mesh=library[key]
	inst.position=Vector3(x,0.,z)
	inst.scale=Vector3.ONE*scale1
	inst.rotation.y=rotation
	field.add_child(inst)

func _view(key:String,x:float,height:float,z:float,tilt:float):
	camera.position=Vector3(x,height,z)
	camera.rotation=Vector3(tilt,0.,0.)
	for j in 6:await process_frame
	var img=root.get_texture().get_image()
	img.save_png("res://../checks/flora19-"+key+".png")

func run():
	var noise=FastNoiseLite.new()
	noise.seed=104
	noise.frequency=.038
	var img=noise.get_seamless_image(512,512,false,false,.23)
	img.generate_mipmaps()
	var grain=ImageTexture.create_from_image(img)
	var start=Time.get_ticks_usec()
	library=Flora.new().build(grain)
	print("First build ",(Time.get_ticks_usec()-start)/1000.," ms")
	start=Time.get_ticks_usec()
	var duplicate=Flora.new().build(grain)
	print("Repeat build ",(Time.get_ticks_usec()-start)/1000.," ms")
	for key in library:
		var m=library[key]
		var data=m.surface_get_arrays(0)
		var vertices=data[Mesh.ARRAY_VERTEX]
		var count=data[Mesh.ARRAY_INDEX].size()/3
		print(key," triangles ",count," size ",m.get_aabb().size)
		assert(count>0 and m.surface_get_material(0)!=null)
		assert(vertices==duplicate[key].surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		for x in vertices:assert(x.is_finite())
		for i in data[Mesh.ARRAY_INDEX]:assert(i>=0 and i<vertices.size())
		for n in data[Mesh.ARRAY_NORMAL]: assert(n.is_normalized())
	print("PASS flora ",library.size())
	if DisplayServer.get_name()=="headless":
		quit()
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	if "in-situ" in OS.get_cmdline_user_args():
		await map_samples()
		quit()
		return
	field=Field.new()
	root.add_child(field)
	field.add_child(field.weather)
	field.add_child(field.fences)
	field.grain=grain
	field.lighting()
	field.env.fog_density=.0019
	field.sun.look_at(Vector3(-.3,-.66,-.28))
	field.sun.light_color=Color("fff1dd")
	camera=Camera3D.new()
	camera.fov=47
	field.add_child(camera)
	var floor1=MeshInstance3D.new()
	floor1.mesh=PlaneMesh.new()
	floor1.mesh.size=Vector2(256,256)
	floor1.material_override=StandardMaterial3D.new()
	floor1.material_override.albedo_color=Color("796948")
	field.add_child(floor1)
	_place("date",-11.,0.)
	_place("coconut",-2.,0.)
	_place("banana",7.,2.)
	_place("fern",3.,2.)
	_place("scrub",-8.,6.)
	_place("rock",-5.,4.)
	_place("jungle",10.,-7.)
	_place("jungle_far",1.,-29.,1.3)
	_place("oak",41.,0.)
	_place("apple",53.,0.)
	_place("oak_far",62.,-19.,1.2)
	for i in 4:
		_place("hedge",34.+i*6.,5.)
	_place("stone",56.,3.)
	for i in 60:
		_place("grass",35.+i*.3,6.+sin(i*GOLD),.92,i*.23)
		_place("dry",-12.+i*.22,4.+sin(i*GOLD),.92,i*.23)
	await _view("tropics",0.,3.,22.,.16)
	await _view("normandy",46.,3.,23.,.13)
	await _view("hedge",44.,1.67,11.,.02)
	await _view("island",5.,1.45,8.,.07)
	await _view("dry",-7.,.84,10.,-.027)
	quit()

const GOLD=2.3999632

# Optional -- in-situ records the same plants in their actual draw batches.
func map_samples():
	for district in [4,5,6]:
		field=load("res://climate.gd").new(district)
		root.add_child(field)
		field.setup()
		camera=Camera3D.new()
		camera.fov=49.
		field.add_child(camera)
		for j in 2:
			var q=Vector2(0,510) if j==0 else [Vector2(8,51),Vector2(-74,94),Vector2(-237,20)][district-4]
			var ground=field.pos(q.x,q.y)
			var view="field-%d-%d"%[district,j]
			await _view(view,ground.x,ground.y+3.5,ground.z,-.065)
			var times=[]
			for n in 64:
				var start=Time.get_ticks_usec()
				await process_frame
				times.append((Time.get_ticks_usec()-start)*.001)
			times.sort()
			print(view," render ms med ",times[32]," p95 ",times[60]," tris ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," draw ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		field.free()
		await process_frame
