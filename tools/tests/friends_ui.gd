extends SceneTree
## Menu integration with a deterministic local substitute for the network peer.
## --headless --path game --script "$PWD/tools/tests/friends_ui.gd"
## For graphical review, append -- --frames=ABSOLUTE_DIR on a selected adapter.
class FakeSession extends "res://friends.gd":
	var closed=0
	func setup(game):
		g=game
		nick="车长_32"
		address="192.168.1.20"
	func addresses()->Array:
		return ["127.0.0.1","192.168.1.20","100.95.30.11"]
	func host(ip:String,who:String):
		hosting=true
		bind_ip=ip
		nick=who
		my_id=1
		arena=g.arena
		duration=g.time_limit
		players=[_seat(1,nick,g.roster_own[0])]
		state="lobby"
		status="等待好友加入"
	func join_room(ip:String,who:String):
		hosting=false
		address=ip
		nick=who
		players=[_seat(1,"长路回声",19),_seat(4,nick,7),_seat(7,"North_Road",5),_seat(9,"Courier-21",21)]
		players[2].team=1
		players[2].ready=true
		players[3].team=1
		my_id=4
		arena=6
		duration=900
		state="lobby"
		status="已加入房间"
	func change(team:int,profile:int,ready:bool):
		var p=player(my_id)
		p.team=team
		p.profile=profile
		p.ready=ready or hosting
	func launch():
		if can_start():state="loading"
	func close():
		closed+=1
		super.close()

class Rig extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass
	func _process(_dt):pass

class Roster extends "res://front.gd":
	var rows=[]
	func text_at(s,x,y,fs=20,color=PAPER,font=REG,align=0,outline=0):
		rows.append([s,x,y])
		super.text_at(s,x,y,fs,color,font,align,outline)
	func _draw():
		C=size*.5
		rows.clear()
		game.friends_ui.roster(self,game)

var g
var errors=0
var folder=""

func _initialize():
	if DisplayServer.get_name()!="headless":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--frames="):folder=a.trim_prefix("--frames=")
		if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
			push_error("Use --headless or choose a capture directory with --frames=ABSOLUTE_DIR")
			quit(1)
			return
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		DisplayServer.window_set_position(Vector2i(30000,30000))
	run.call_deferred()

func check(ok:bool,label:String):
	if not ok:
		errors+=1
		push_error("FRIENDS UI "+label)

func key(code:int):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	g._input(e)

func click(p:Vector2,button=MOUSE_BUTTON_LEFT):
	var e=InputEventMouseButton.new()
	e.position=p
	e.button_index=button
	e.pressed=true
	g._input(e)

func snap(label=""):
	g.ui.queue_redraw()
	for i in 3:await process_frame
	if g.ui.visible:
		check(g.ui.rects.size()==g.choices().size(),label+" controls")
		for i in g.ui.rects.size():
			var box:Rect2=g.ui.rects[i]
			check(box.has_area() and Rect2(Vector2.ZERO,g.ui.size).encloses(box),label+" bounds "+str(i))
			check(g.ui.hover(box.get_center())==i,label+" hit "+str(i))
			for j in i:check(not box.intersects(g.ui.rects[j]),label+" overlap")
	if not folder.is_empty() and not label.is_empty():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,label)

func run():
	seed(25001)
	g=Rig.new()
	g.net=FakeSession.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.checking=true
	g.blackout=0.
	g.grade.set_shader_parameter("blackout",0.)
	var form=g.friends_ui
	g.choose(1)
	await snap()
	key(KEY_L)
	check(g.mode=="chapter" and g.ui.friends_button.size==Vector2.ZERO,"campaign isolation")
	key(KEY_ESCAPE)
	g.choose(0)
	await snap("deploy")
	check(g.ui.rects.size()==15 and g.ui.friends_button.has_area(),"standalone button")
	var roster=g.roster_own.duplicate()
	key(KEY_L)
	await snap("friends")
	check(g.mode=="friends" and form.nick_edit.visible and form.address_edit.visible,"L and native edits")
	check(form.nick_edit.text==g.net.nick and form.address_edit.text==g.net.address,"field values")
	var child_count=g.ui.get_child_count()
	g.choose(0)
	check(form.nick_edit.has_focus(),"nickname focus")
	form.nick_edit.text="北线装甲车队第三突击连长"
	form.nick_edit.text_submitted.emit(form.nick_edit.text)
	click(g.ui.rects[1].get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	check(form.selected_ip==1,"LAN address")
	key(KEY_RIGHT)
	check(form.selected_ip==2,"Tailscale address")
	click(g.ui.rects[2].get_center())
	await snap("host")
	check(g.net.hosting and g.net.bind_ip=="100.95.30.11","bind")
	check(not form.nick_edit.visible and not form.address_edit.visible,"fields hidden")
	g.choose(0)
	g.choose(2)
	g.choose(4)
	check(g.net.state=="lobby" and g.net.players[0].team==0 and g.net.players[0].ready,"host seat and start guard")
	g.net.players.append(g.net._seat(5,"West_5",10))
	g.net.players[1].ready=true
	g.choose(4)
	await snap()
	check(g.net.state=="loading","host launch")
	key(KEY_ESCAPE)
	await snap()
	check(g.mode=="deploy" and g.net.state=="idle" and g.roster_own==roster,"cancel and retain lineup")
	click(g.ui.friends_button.get_center())
	await snap()
	form.address_edit.text="192.168.1.29"
	click(g.ui.rects[5].get_center())
	await snap("guest")
	check(not g.net.hosting and g.net.address=="192.168.1.29","join")
	var mine=g.net.player(g.net.my_id)
	g.choose(0)
	g.choose(2)
	check(mine.team==1 and mine.ready,"guest switch and ready")
	g.choose(2)
	check(not mine.ready,"cancel ready")
	var profiles={}
	for i in 22:
		g.choose(1)
		profiles[mine.profile]=true
	check(profiles.size()==22,"all vehicles")
	g.choose(2)
	g.choose(1,-1)
	check(not mine.ready,"vehicle change cancels readiness")
	g.choose(4)
	check(g.net.state=="lobby","guest launch guard")
	for p in g.net.players:p.code=(32 if p.team==0 else 61)+p.id
	g.net.players[3].online=false
	var panel=Roster.new()
	panel.game=g
	g.ui.get_parent().add_child(panel)
	panel.size=g.ui.size
	g.ui.hide()
	await snap("roster")
	check(panel.rows.any(func(row):return row[0]==mine.nick and row[1]<panel.size.x*.5),"red guest sees own team on left")
	check(panel.rows.any(func(row):return row[0]=="离线"),"offline player")
	panel.queue_free()
	g.ui.show()
	g.net.close()
	g.net.status="与房主的连接中断"
	await snap("reconnect")
	check(form.address_edit.visible and form.address_edit.text=="192.168.1.29","reconnect address")
	g.choose(g.choices().size()-1)
	for i in 4:
		await snap()
		key(KEY_L)
		await snap()
		key(KEY_ESCAPE)
	check(g.mode=="deploy" and g.ui.get_child_count()==child_count and g.net.closed>=6,"reuse controls and close")
	print("FRIENDS UI 22 vehicles, host, guest, red team, reconnect, errors=",errors)
	g.shutdown()
	if errors:quit(1)
