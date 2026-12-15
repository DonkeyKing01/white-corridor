extends SceneTree
# Check the same decal masks used in normal play. Run with Vulkan to save a
# controlled side-by-side preview, or headless for placement and pool checks.
const Marks=preload("res://ground_marks.gd")
class Ramp extends Node3D:
	func h(x:float,z:float)->float:return .12*x-.05*z

func _initialize():
	run.call_deferred()

func run():
	var visual=DisplayServer.get_name()!="headless"
	if visual:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		DisplayServer.window_set_position(Vector2i(30000,30000))
	var ramp=Ramp.new()
	root.add_child(ramp)
	var actor=MeshInstance3D.new()
	actor.mesh=BoxMesh.new()
	root.add_child(actor)
	var start=Time.get_ticks_usec()
	var marks=Marks.new()
	root.add_child(marks)
	print("Marks art setup ",(Time.get_ticks_usec()-start)/1000.," ms")
	start=Time.get_ticks_usec()
	for n in 500:
		var pt=Vector3(n,.9,12.)
		marks.stamp(pt,Vector3.UP,["snow","dirt","ice"][n%3],ramp)
		var item=marks._pool[n%Marks.CAPACITY]
		assert(item.texture_albedo and item.texture_normal)
		assert(item.cull_mask==Marks.FLOOR_MASK)
		assert(is_equal_approx(item.global_position.y,ramp.h(pt.x,pt.z)))
		assert(item.global_basis.y.dot(Vector3(-.12,1,.05).normalized())>.999)
		assert(absf(item.global_basis.determinant()-1.)<.00001)
	print("Marks 500 stamps ",(Time.get_ticks_usec()-start)/1000.," ms")
	assert(marks._pool.size()==Marks.CAPACITY and marks.get_child_count()==Marks.CAPACITY)
	marks.stamp(Vector3.ONE,Vector3.LEFT,"wall",ramp)
	var wall=marks._pool[500%Marks.CAPACITY]
	assert(wall.cull_mask==Marks.WALL_MASK and wall.global_basis.y.dot(Vector3.LEFT)>.999)
	assert(actor.layers==1)
	marks.free()
	actor.free()
	ramp.free()
	for file in ["field","valley","eastern"]:
		var map=load("res://"+file+".gd").new()
		root.add_child(map)
		map.setup()
		var paints=Marks.new()
		root.add_child(paints)
		paints.stamp(Vector3.ZERO,Vector3.UP,"snow",map)
		var bins=[0,0]
		for mesh in map.find_children("*","MeshInstance3D",true,false):
			assert((mesh.layers&1)!=0)
			if mesh.layers&Marks.FLOOR_MASK:bins[0]+=1
			if mesh.layers&Marks.WALL_MASK:bins[1]+=1
		print(file," receiving meshes ",bins)
		assert(bins[0]>0 and bins[1]>0)
		if visual and file=="eastern":
			var cam=Camera3D.new()
			root.add_child(cam)
			cam.current=true
			paints.stamp(map.pos(-4.,510.),Vector3.UP,"snow",map)
			paints.stamp(map.pos(0.,510.),Vector3.UP,"dirt",map)
			paints.stamp(map.pos(4.,510.),Vector3.UP,"ice",map)
			var center=map.pos(0.,510.)
			cam.position=center+Vector3(0.,5.8,7.4)
			cam.fov=39.
			cam.look_at(center)
			await snap("ground")
			center=map.pos(-29.,map.river_z(-29.))
			paints.stamp(center,Vector3.UP,"ice",map)
			cam.position=center+Vector3(-1.45,2.96,2.74)
			cam.look_at(center)
			await snap("ice")
			var site=map.houses[0]
			center=map.pos(site.x,site.y)+Vector3(0.,1.5,site.w*.5)
			paints.stamp(center,Vector3.BACK,"wall",map)
			cam.position=center+Vector3(1.85,.25,5.)
			cam.look_at(center)
			await snap("wall")
			cam.free()
		paints.free()
		map.free()
	print("PASS marks16 materials, pool wrap, slope, receiver layers")
	quit()

func snap(key):
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	var path="res://../checks/marks16-"+key+".png"
	assert(root.get_texture().get_image().save_png(path)==OK)
