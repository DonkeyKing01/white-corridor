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
	func add_player(id:int,who:String,team:int,nation:int,units:Array):
		var p=_seat(id,who,units[0])
		var ok=Draft.recruit(self,p,team,nation,units[0],units)
		assert(ok)
		players.append(p)
		return p
	func host(ip:String,who:String):
		hosting=true
		bind_ip=ip
		nick=who
		my_id=1
		arena=g.arena
		duration=g.time_limit
		budget=2
		players.clear()
		add_player(1,nick,0,1,[19,2,3,17,6])
		state="lobby"
		status="等待好友加入"
	func join_room(ip:String,who:String):
		hosting=false
		address=ip
		nick=who
		players.clear()
		my_id=4
		arena=6
		budget=2
		duration=900
		add_player(1,"长路回声",0,1,[19,2,3,17,6])
		add_player(4,nick,1,2,[21,4,4,5,15,15])
		add_player(7,"North_Road",0,1,[2])
		add_player(9,"Courier-21",1,2,[4])
		state="lobby"
		status="已加入房间"
	func change_side():
		var p=player(my_id)
		if not p.captain:Draft.recruit(self,p,1-p.team,p.nation,p.profile)
	func launch():
		if can_start():state="loading"
	func close():
		closed+=1
		super.close()
	func latency_ms(_id:int)->int:return 147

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

func key(code:int,shift=false):
	var e=InputEventKey.new()
	e.keycode=code
	e.shift_pressed=shift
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
	var me=g.net.player(1)
	var initial=g.net.arena
	click(g.ui.rects[g.choices().find("战区")].end-Vector2(8,8))
	check(g.net.arena==(initial+1)%g.MAPS.size(),"map change")
	key(KEY_LEFT)
	check(g.net.arena==initial,"map restored")
	g.choose(form.READY)
	check(g.net.state=="lobby" and me.team==0 and me.ready and me.captain,"host seat and start guard")
	check(g.net.budget==2 and me.profile==19,"host starts with roster")
	click(g.ui.rects[form.KEEP].get_center())
	check(me.roster==[19],"keep occupied seats")
	g.choose(form.ROW+2)
	check(me.roster==[19,2],"manual plus")
	click(g.ui.rects[form.ROW].get_center(),MOUSE_BUTTON_WHEEL_UP)
	check(me.roster==[19,2,2],"wheel add")
	g.choose(form.ROW+1)
	check(me.roster==[19,2],"manual minus")
	g.choose(form.ROW)
	check(me.roster==[2,19] and me.profile==2,"select seat without changing team value")
	g.choose(form.ROW+4*3+2)
	check(me.roster==[2,19,19],"add heavy")
	g.choose(form.ROW+4*3+2)
	check(me.roster==[2,19,19] and not form.local_notice.is_empty(),"budget guard")
	g.choose(form.FILL)
	check(me.roster.size()>1 and me.profile==2,"automatic roster keeps seat")
	var profiles={}
	for nation in g.FleetData.EXTENDED_SIDES.size():
		for id in g.FleetData.pool(me.nation,true):
			await snap()
			click(g.ui.rects[form.SEAT].get_center(),MOUSE_BUTTON_WHEEL_DOWN)
			profiles[me.profile]=true
			check(me.roster[0]==me.profile and me.profile in g.FleetData.pool(me.nation,true),"own nation only")
			check(g.FleetData.spent(me.roster)<=g.FleetData.FUNDS[g.net.budget],"budget respected")
		g.choose(form.COMPOSE)
	check(profiles.size()==57 and me.nation==1,"all nine countries and vehicles")
	# Check the partial final page and both directions on each independent pager.
	g.net.add_player(5,"West_5",1,2,[4,5,21]).ready=true
	await snap()
	var before=me.roster.duplicate()
	key(KEY_PAGEUP)
	await snap("last_page")
	check(form.pages==[3,0] and me.roster==before,"page to final German vehicle without edit")
	check(g.choices()[form.ROW]=="驾驶"+g.FleetData.CODE[52],"last page model label")
	click(g.ui.rects[form.ROW].get_center())
	await snap()
	check(me.profile==52,"last page mouse pick")
	g.choose(form.KEEP)
	g.choose(form.ROW+2)
	check(me.roster==[52,52],"last page plus")
	g.choose(form.ROW+1)
	check(me.roster==[52],"last page minus")
	key(KEY_PAGEUP,true)
	await snap()
	check(form.pages==[3,2],"opponent keyboard page")
	click(form.page_boxes[1].get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	await snap()
	check(form.pages==[3,0],"opponent scroll")
	var pager=g.choices().find(form.OWN_PAGE)
	click(g.ui.rects[pager].get_center()+Vector2(65,0))
	await snap()
	check(form.pages==[0,0],"own mouse page wrap")
	key(KEY_LEFT)
	await snap()
	check(form.pages==[3,0],"keyboard page wrap")
	g.choose(form.ROW)
	g.net.player(5).ready=true
	await snap("ready")
	click(g.ui.rects[form.READY].get_center())
	await snap()
	check(g.net.state=="loading","host launch")
	g.net._started=Time.get_ticks_msec()-3150
	g.net._loaded[1]=true
	check(g.choices()==["关闭房间"] and g.net.loaded_count()==1,"host loading progress and Esc")
	await snap("sync_host")
	g.net.hosting=false
	g.net._load_complete=true
	g.net._sync_attempts=3
	check(g.choices()==["退出房间"] and "重试" in g.net.loading_hint(),"guest retry and Esc")
	await snap("sync_guest")
	g.net.hosting=true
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
	check(mine.team==1 and mine.captain and g.net.players.size()==4,"red guest captain")
	g.choose(form.READY)
	check(mine.ready,"guest ready")
	g.choose(form.SEAT)
	check(mine.ready and mine.profile==21,"ready locks choices")
	g.choose(form.READY)
	check(not mine.ready,"cancel ready")
	g.net.player(9).ready=true
	g.choose(form.KEEP)
	check(mine.roster==[21,4] and not g.net.player(9).ready,"keep crew and reset ready")
	g.choose(form.ROW+1)
	check(mine.roster.size()==2,"minimum human roster")
	g.choose(form.ROW+2)
	g.choose(form.ROW+3+2)
	check(mine.roster==[21,4,4,5],"multiple copies")
	g.net.my_id=9
	var member=g.net.player(9)
	await snap("member")
	g.choose(form.SEAT)
	check(member.slot==2 and member.profile==4,"second copy seat")
	g.choose(form.SEAT)
	check(member.slot==3 and member.profile==5,"third seat")
	g.choose(form.READY)
	check(member.ready,"member ready")
	g.choose(form.COMPOSE)
	check(member.team==1,"member ready locks side")
	g.choose(form.READY)
	g.choose(form.COMPOSE)
	check(member.team==0 and member.slot==2,"member can switch team")
	await snap("three")
	g.choose(form.COMPOSE)
	check(member.team==1,"member can return")
	g.net.my_id=4
	g.net.choose_team(2,[21,4,4,55],false)
	g.net.my_id=9
	await snap()
	key(KEY_PAGEUP)
	await snap("member_last")
	check(form.pages[1]==2,"member page")
	click(g.ui.rects[form.COPY+1].get_center())
	await snap()
	check(member.profile==55 and member.slot==3,"member chooses last-page free seat")
	g.choose(form.READY)
	key(KEY_PAGEDOWN)
	await snap()
	check(form.pages[1]==0 and member.ready and member.profile==55,"read-only paging preserves ready state")
	key(KEY_PAGEDOWN,true)
	await snap()
	check(form.pages[0]==1 and member.ready,"read-only opponent page")
	g.net.my_id=4
	g.net.add_player(10,"砂岩",0,1,[2])
	g.net.add_player(11,"北方旅人",1,2,[4]).ready=true
	g.net.add_player(12,"River_03",0,1,[2]).ready=true
	g.net.add_player(13,"冬日来信",1,2,[4])
	check(g.net.players.size()==8,"eight drivers")
	await snap("eight")
	key(KEY_G)
	await snap()
	check(g.mode=="garage","garage shortcut from lobby")
	key(KEY_ESCAPE)
	await snap()
	check(g.mode=="friends" and g.net.players.size()==8,"garage returns to room")
	check(g.ui.get_child_count()==child_count+1 and not g.hangar.name_field.visible,"one reusable garage nickname field")
	child_count=g.ui.get_child_count()
	click(g.ui.rects[g.choices().find(form.GARAGE)].get_center())
	await snap()
	check(g.mode=="garage","lobby garage button")
	key(KEY_ESCAPE)
	await snap()
	for p in g.net.players:p.code=(32 if p.team==0 else 61)+p.slot
	g.net.players[3].online=false
	var panel=Roster.new()
	panel.game=g
	g.ui.get_parent().add_child(panel)
	panel.size=g.ui.size
	g.ui.hide()
	await snap("roster")
	check(panel.rows.any(func(row):return row[0]==mine.nick and row[1]<panel.size.x*.5),"red guest sees own team on left")
	check(panel.rows.any(func(row):return row[0]=="离线"),"offline player")
	check(panel.rows.any(func(row):return row[0]=="147 ms"),"latency shown")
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
	print("FRIENDS UI 9 nations, 57 vehicles, paged rosters, 8 seats, budget, readiness, reconnect, errors=",errors)
	g.shutdown()
	if errors:quit(1)
