extends SceneTree
var g
var h
var n
var directory=""
var errors=0
func _initialize():
	run.call_deferred()
func check(ok,label):
	if not ok:
		printerr("FAIL ",label)
		errors+=1
func snap(key):
	g.ui.queue_redraw()
	if directory=="":return
	for i in range(4):await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	check(img.save_webp(directory.path_join(key+".webp"),true,.95)==OK,key)
func press(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	g._input(e)
	e.pressed=false
	g._input(e)
func run():
	var args=OS.get_cmdline_user_args()
	if args.size()>=2:directory=args[0]
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://test_details.cfg"
	g.checkpoint_file="user://test_details_checkpoint.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.detail=2
	g.apply_settings()
	h=g.hangar
	n=g.net
	h.enter("garage")
	h.filter_pick(3,0)
	h.update(.01)
	await snap("garage")
	h.name_field.text="  "
	h.act("solo")
	check(g.mode=="garage" and n.state=="idle","empty name")
	h.name_field.text="123!"
	h.act("solo")
	check(g.mode=="garage" and n.state=="idle","bad name")
	h.name_field.text="松林_07"
	h.name_field.grab_focus()
	press(KEY_W)
	check(h.pick==43,"no shortcut while editing")
	h.submit_nickname(h.name_field.text)
	check(n.nickname=="松林_07","custom nickname")
	press(KEY_V)
	check(h.detail_view==4 and not h.name_field.visible,"interior")
	await snap("inside")
	press(KEY_ESCAPE)
	check(h.detail_view<0 and h.name_field.visible,"exit")
	for index in [2,1]:
		h.filter_pick(index,0)
		h.update(.01)
		press(KEY_V)
		check(h.detail_view==2,"wheel view")
		await snap("wheels"+str(h.pick))
		press(KEY_4)
		h.update(.01)
		await snap("upper"+str(h.pick))
		press(KEY_ESCAPE)
	h.act("equip")
	check(h.name_field.text==n.nickname and g.mode=="connect","nickname persists")
	h.name_field.release_focus()
	h.update(.01)
	await snap("connect")
	h.act("garage")
	h.filter_pick(2,0)
	h.act("solo")
	check(g.mode=="play" and n.state=="solo" and n.members[1].nick=="松林_07","solo")
	g.blackout=0.
	g.focused=true
	g.radio_time=0.
	g.aim_camera(.15)
	await snap("AP")
	check(g.round_kind==0,"AP selection")
	var initial=g.ammo
	g.hero.cooldown=0.
	g.fire_player()
	check(g.ammo==initial-1 and g.missiles.back().kind==0,"AP counted")
	var cd=g.hero.cooldown
	press(KEY_B)
	g.fire_player()
	check(g.hero.cooldown==cd and g.ammo==initial-1 and g.missiles.back().kind==0,"swap preserves cooldown and earlier AP")
	g.hero.cooldown=0.
	g.feedback_time=0.
	await snap("HE")
	g.fire_player()
	check(g.ammo==initial-2 and g.missiles.back().kind==1,"HE counted")
	press(KEY_B)
	var he=g.missiles.back()
	check(he.kind==1 and g.round_kind==0,"HE in flight independent")
	var target=g.units[4]
	var other=g.units[5]
	var far=g.units[6]
	var ally=g.units[1]
	other.position=target.position+Vector3.RIGHT*3.
	ally.position=target.position+Vector3.BACK*3.
	far.position=target.position+Vector3.RIGHT*11.
	var last=g.hits
	g.burst_round(he,target.position+Vector3.UP,target)
	check(target.hp<target.max_hp and other.hp<other.max_hp and far.hp==far.max_hp,"HE area")
	check(ally.hp==ally.max_hp and g.hits==last+1,"HE team and count")
	for step in 85:g.process_shells(.038)
	check(g.missiles.is_empty(),"pool")
	g.ammo=0
	g.hero.cooldown=0.
	press(KEY_B)
	g.fire_player()
	check(g.missiles.size()==0 and g.ammo==0,"zero ammo")
	print("DETAIL TEST errors=",errors)
	g.shutdown()
