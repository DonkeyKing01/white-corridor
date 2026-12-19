extends SceneTree
var g
func _initialize():
	run.call_deferred()
func click(pos):
	for flag in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=flag
		e.position=pos
		root.push_input(e,true)
		await process_frame
func tap(code,character):
	for flag in [true,false]:
		var e=InputEventKey.new()
		e.pressed=flag
		e.keycode=code
		e.physical_keycode=code
		e.unicode=character
		root.push_input(e,true)
		await process_frame
func run():
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://test_input.cfg"
	g.checkpoint_file="user://test_input_checkpoint.cfg"
	root.add_child(g)
	g.hangar.enter("garage")
	var h=g.hangar
	h.filter_pick(3,0)
	for i in 8:await RenderingServer.frame_post_draw
	await click(h.name_field.get_rect().get_center())
	print("Nickname focus ",h.name_field.has_focus())
	await tap(KEY_W,119)
	await tap(KEY_A,97)
	await tap(KEY_S,115)
	await tap(KEY_D,100)
	await tap(KEY_3,51)
	await tap(KEY_ENTER,13)
	for i in 4:await RenderingServer.frame_post_draw
	print("Typed ",h.name_field.text," selected ",h.pick," saved ",g.net.nickname)
	if g.net.nickname!="wasd3" or h.pick!=43 or not h.hot.has("inspect"):
		print("FAIL name or selection")
	else:
		await click(h.hot["inspect"].get_center())
		for i in 4:await RenderingServer.frame_post_draw
		print("View ",h.detail_view)
		await click(h.hot["close"].get_center())
		for i in 4:await RenderingServer.frame_post_draw
		await click(h.hot["solo"].get_center())
		print("State ",g.mode," nickname ",g.net.nickname)
		await tap(KEY_B,98)
		print("Selected ",g.round_kind)
		if g.mode=="play" and g.round_kind==1 and g.net.nickname=="wasd3":print("PASS keyboard, click and nickname")
		else:print("FAIL start")
	g.shutdown()
