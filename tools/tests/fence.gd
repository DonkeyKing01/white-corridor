extends SceneTree
var mode = "play"
var field = preload("res://field.gd").new()
var snapshots: bool
func _initialize():
	call_deferred("run")

func photograph(tag):
	if snapshots:
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(get_script().resource_path.get_base_dir()+"/"+tag+".png")

func run():
	snapshots=DisplayServer.get_name()!="headless"
	root.add_child(field)
	field.setup()
	var f=field.fences
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.fov=48
	var p=field.pos(-10,99)
	cam.position=p+Vector3(6,2.7,4)
	cam.look_at(p+Vector3.UP*.82)
	f.set_process(false)
	await photograph("before")
	print("original=",f._timbers.size()," cells=",f._cells.size()," visible=",f._beams.visible_instance_count)
	var start:=Time.get_ticks_usec()
	for i in 100000:field.crush(Vector3(1.9,.7,fmod(i,328.)-164.))
	print("100000 fast rejections ",Time.get_ticks_usec()-start,"us")
	var first:=bool(field.crush(p))
	var repeated:=bool(field.crush(p))
	assert(first and not repeated)
	print("break ",first," repeated ",repeated," visible=",f._beams.visible_instance_count)
	f.set_process(false)
	print("flight=",f._flying.size()," chips=",f._chips.size())
	f._process(.22)
	await photograph("breaking")
	for i in 120:f._process(1./60.)
	await photograph("settled")
	print("flight=",f._flying.size()," chips=",f._chips.size())
	field.restore_fences()
	await photograph("restored")
	print("reset=",f._beams.visible_instance_count)
	var total=0
	for w in f._timbers:
		if field.crush(w.a):total+=1
	print("all=",total," visible=",f._beams.visible_instance_count," capacity=",f._beams.instance_count)
	for j in 140:f._process(1./60.)
	assert(f._beams.visible_instance_count==f._beams.instance_count)
	assert(f._flying.is_empty() and f._chips.is_empty())
	print("all settled ",f._flying.size()," ",f._chips.size())
	field.restore_fences()
	assert(f._beams.visible_instance_count==f._timbers.size())
	print("restored=",f._beams.visible_instance_count," broken again=",field.crush(p))
	field.restore_fences()
	assert(f._flying.is_empty() and f._chips.is_empty())
	assert(not f.is_processing())
	print("PASS: repeat contact, full capacity, settlement and redeployment")
	quit()
