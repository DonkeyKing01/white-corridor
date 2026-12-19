extends SceneTree
## Drive the actual garage canvas, controls, preview mesh, deployment and lobby.
## --headless --path game --script "$PWD/tools/tests/hangar.gd"
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass
	func _process(_dt):pass

var g
var h
var errors=0
var checks=0
var folder=""

func _initialize():
	if DisplayServer.get_name()!="headless":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--frames="):folder=a.trim_prefix("--frames=")
		if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
			push_error("Use --headless or add --frames=ABSOLUTE_DIR")
			quit(1)
			return
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	run.call_deferred()

func expect(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error("GARAGE "+label)

func press(code:int):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	g._input(e)

func click(rect:Rect2):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=rect.get_center()
	e.pressed=true
	g._input(e)

func snap(label=""):
	h.update()
	g.ui.queue_redraw()
	for i in 3:await process_frame
	if g.mode=="garage":
		expect(h.active and h.fill.visible and g.camera.environment!=null,label+" lighting")
		expect(h.name_field.visible==(not h.last_room and h.detail_view<0),label+" name field")
		for key in h.hot:
			var rect:Rect2=h.hot[key]
			expect(Rect2(Vector2.ZERO,g.ui.size).encloses(rect),label+" bounds "+key)
			expect(h.action_at(rect.get_center())==key,label+" target "+key)
	if label!="" and not folder.is_empty():
		await RenderingServer.frame_post_draw
		expect(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,label)

func run():
	g=Fixture.new()
	g.net.prefs="user://hangar-test.cfg"
	root.add_child(g)
	g.set_process_input(false)
	g.set_process(false)
	g.checking=true
	g.blackout=0.
	g.grade.set_shader_parameter("blackout",0.)
	h=g.hangar
	await snap("title")
	var original=g.hero.profile
	click(g.ui.garage_button)
	expect(g.mode=="garage" and h.prior=="menu","title entry")
	await snap()
	var children=g.ui.get_child_count()
	var seen=[]
	for category in 5:
		press(KEY_1+category)
		expect(h.role==category and h.nation==0,"category")
		var first=h.pick
		for i in h.rows.size():
			var id=h.pick
			expect(id not in seen and g.hero.profile==id and h.family(id)==category,"profile "+str(id))
			expect(id in g.FleetData.pool(h.side(id),true),"side "+str(id))
			seen.append(id)
			h.update()
			for part in g.hero.model._parts:
				for j in 8:
					var point=part.to_global(part.get_aabb().get_endpoint(j))
					var dst=g.camera.unproject_position(point)
					expect(Rect2(g.ui.size*.5+Vector2(-345,-226),Vector2(1074,513)).has_point(dst),"preset framing "+str(id))
			press(KEY_S)
		expect(h.pick==first,"scroll cycle")
		for nation in g.FleetData.EXTENDED_SIDES.size()+1:
			h.act("filter")
			expect(not h.rows.is_empty() and h.pick in h.rows,"nation skip empty")
	expect(seen.size()==57,"complete fleet")
	press(KEY_3)
	press(KEY_PAGEDOWN)
	expect(h.page==1,"next page")
	press(KEY_PAGEUP)
	expect(h.page==0,"previous page")
	h.preview(36)
	await snap("tiger")
	press(KEY_TAB)
	await snap("specs")
	press(KEY_ESCAPE)
	press(KEY_V)
	expect(h.detail_view==2,"wheel detail")
	await snap("wheel")
	press(KEY_ESCAPE)
	press(KEY_4)
	h.preview(43)
	press(KEY_V)
	await snap("interior")
	expect(h.detail_view==4,"open compartment")
	for j in 5:
		press(KEY_1+j)
		h.update()
		expect(h.detail_view==j and g.camera.transform.is_finite(),"inspection "+str(j))
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	expect(not h.active and g.mode=="menu" and g.hero.profile==original and g.camera.environment==null,"back")
	press(KEY_G)
	press(KEY_2)
	h.preview(29)
	h.name_field.text="Q-%"
	press(KEY_ENTER)
	expect(g.mode=="garage" and h.name_field.has_focus(),"validate nickname")
	press(KEY_3)
	expect(h.pick==29,"ignore shortcuts while typing")
	h.name_field.text="装甲_01"
	press(KEY_ESCAPE)
	press(KEY_C)
	var paint=h.repaint
	await snap("wz120")
	click(h.hot.equip)
	await snap("deploy")
	expect(g.net.nick=="装甲_01" and g.mode=="deploy" and g.own_side==7 and g.roster_own[0]==29 and g.paint==paint,"carry into skirmish")
	g.manual_enabled=true
	g.manual_own.assign([29,22])
	g.manual_enemy.assign([g.roster_enemy[0]])
	g.refresh_team()
	click(g.ui.garage_button)
	press(KEY_1)
	h.preview(22)
	press(KEY_ENTER)
	expect(g.mode=="deploy" and g.manual_enabled and g.roster_own==[22,29],"preserve manual roster")
	press(KEY_G)
	press(KEY_3)
	h.preview(36)
	h.act("solo")
	expect(g.mode=="insertion" and g.hero.profile==36 and g.hero.model._paint==paint,"drive deployment")
	g.choose(0)
	expect(g.mode=="play","test drive")
	g.pause_game()
	g.choose(g.choices().find("返回车库"))
	await snap()
	expect(g.mode=="garage" and h.pick==36 and not h.test_drive,"back from test drive")
	press(KEY_L)
	await snap()
	expect(g.mode=="friends" and g.net.state=="idle" and g.friends_ui.nick_edit.text=="装甲_01" and g.roster_own[0]==36,"join form")
	var n=g.net
	n.state="lobby"
	n.hosting=true
	n.my_id=1
	n.budget=2
	var p=n._seat(1,n.nick,36)
	n.Draft.recruit(n,p,0,1,36,[36,2,3,6])
	n.players=[p]
	await snap()
	press(KEY_G)
	await snap("captain")
	expect(h.last_room and h.pick==36,"captain garage")
	press(KEY_4)
	h.preview(49)
	press(KEY_ENTER)
	expect(g.mode=="friends" and p.nation==8 and p.profile==49,"captain cross-nation change")
	n.choose_team(1,[36,2,3,6],false)
	var mate=n._seat(8,"name",2)
	n.Draft.recruit(n,mate,0,1,2)
	n.players.append(mate)
	n.hosting=false
	n.my_id=8
	await snap()
	press(KEY_G)
	press(KEY_3)
	h.preview(36)
	press(KEY_ENTER)
	expect(g.mode=="garage" and h.seat_notice()!="","no stealing captain seat")
	h.preview(3)
	press(KEY_ENTER)
	expect(g.mode=="friends" and mate.slot==2 and mate.profile==3,"member selects free seat")
	press(KEY_G)
	n._fail("test disconnect")
	await snap()
	expect(not h.active and not h.fill.visible and g.camera.environment==null and g.mode=="friends","disconnect cleanup")
	expect(g.ui.get_child_count()==children+2,"reused controls")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(n.prefs))
	print("GARAGE profiles=",seen.size()," checks=",checks," errors=",errors)
	g.shutdown()
	if errors:quit(1)
