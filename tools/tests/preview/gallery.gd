extends SceneTree
var g
var h
var dir
func _initialize():
	work.call_deferred()
func save_pic(key,quality=.93):
	for i in 3:await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	if key.begins_with("v_"):pic.save_webp(dir.path_join(key+".webp"),true,quality)
	else:pic.save_jpg(dir.path_join(key+".jpg"),.96)
func work():
	dir=OS.get_cmdline_user_args()[0]
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://qa_gallery.cfg"
	root.add_child(g)
	g.detail=2
	g.apply_settings()
	g.blackout=0.
	g.set_process_input(false)
	h=g.hangar
	h.enter("garage")
	for j in 9:await RenderingServer.frame_post_draw
	for i in range(22,57):
		h.filter_pick(int((i-22)/7),0)
		h.angle=2.29
		h.elevation=4.06
		h.distance=1.
		h.preview(i)
		h.update(.01)
		await save_pic("bay_%d"%i)
		print(i," ",g.FleetData.NAME[i])
		g.ui.hide()
		g.set_process(false)
		var u=g.hero
		var q=u.position
		var f=u.framing
		for j in 3:
			u.yaw=[2.28,1.525,-.62][j]
			u.ground(g.field,.01,true)
			g.camera.fov=36.5
			var off=[-.66,-.81,.35][j]
			g.camera.position=q+Vector3(off,[3.89,2.24,5.21][j],[10.6,10.37,10.33][j])*f
			g.camera.look_at(q+Vector3(off,1.36,0.)*f)
			await save_pic("v_%02d_%d"%[i,j],.86)
		g.ui.show()
		g.set_process(true)
	g.shutdown()
