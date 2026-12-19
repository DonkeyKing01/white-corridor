extends SceneTree
## Headless regression for the real menu, input routing and saved preferences.
## The two unique files belong to this test, including during the first _ready.
const HOME=["自由作战","战役模式","操作手册","战地档案","设置","退出"]
const F=preload("res://fleet.gd")
const OLD_TEAM={"own":1,"enemy":4,"manual":true,"profile":19,"home":[19,3],"away":[20,20],
	"points":false,"friendly":true,"budget":2,"map":1,"seconds":180,"paint":2}
class Fixture extends "res://main.gd":
	func _init():
		var prefix="user://qa-two-modes-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
		settings_file=prefix+"-profile.cfg"
		checkpoint_file=prefix+"-checkpoint.cfg"
	func _notification(_what):pass

var g
var failures:=0
var checks:=0
var checkpoint_digest:=""

func _initialize():
	if DisplayServer.get_name()!="headless":
		push_error("twomodes24.gd requires --headless")
		quit(2)
		return
	run.call_deferred()

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		push_error("TWOMODES24 "+label+" mode="+str(g.mode))
	return ok

func seed_profile()->bool:
	var profile:=ConfigFile.new()
	profile.set_value("play","free_setup",OLD_TEAM)
	profile.set_value("play","tour_side",0)
	profile.set_value("play","chapters",{"2":2,"6":1})
	profile.set_value("play","records",{"valley_regular":123.})
	profile.set_value("play","eastern_profile",6)
	profile.set_value("legacy","extension","keep")
	if not check(profile.save(g.settings_file)==OK,"write private 2.3 profile"):return false
	var legacy:=ConfigFile.new()
	var seats:=[]
	for i in 6:seats.append([Vector3(0,0,60-i*12),0.,100.,"",0.])
	legacy.set_value("game","state",{"version":1,"stage":1,"time":25.,"ammo":19,"repairs":2,
		"smoke":3,"profile":1,"hits":1,"fired":2,"kills":0,"vehicles":seats})
	if not check(legacy.save(g.checkpoint_file)==OK,"write private checkpoint"):return false
	checkpoint_digest=FileAccess.get_sha256(g.checkpoint_file)
	return not checkpoint_digest.is_empty()

func press(code:int):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	g._input(e)
	e.pressed=false
	g._input(e)

func mouse(point:Vector2,button:int=MOUSE_BUTTON_LEFT):
	var e:=InputEventMouseButton.new()
	e.position=point
	e.button_index=button
	e.pressed=true
	g._input(e)
	e.pressed=false
	g._input(e)

func layout(screen:String,rows:int):
	g.ui.queue_redraw()
	for i in 3:await process_frame
	check(g.mode==screen and g.choices().size()==rows,"choices "+screen)
	if not check(g.ui.rects.size()==rows,"button count "+screen):return
	for i in rows:
		var box:Rect2=g.ui.rects[i]
		check(box.has_area() and Rect2(Vector2.ZERO,g.ui.size).encloses(box),"off-screen button "+str(i))
		check(g.ui.hover(box.get_center())==i,"hit test "+str(i))
		for j in i:check(not box.intersects(g.ui.rects[j]),"overlapping buttons %d/%d"%[i,j])

func navigation():
	await layout("menu",6)
	check(g.choices()==HOME and g.cursor==0,"initial home")
	check(g.checkpoint.get("stage")==1 and g.checkpoint.get("vehicles",[]).size()==6,"legacy checkpoint loaded")
	check(g.completed(2)==2 and g.completed(6)==1 and g.campaign_progress()==3 and g.medal_count()==0,"existing progress")
	# In 2.3 this combination offered an X shortcut and a seventh action.
	g.mission=1
	g.hard=false
	g.open_menu()
	await layout("menu",6)
	for i in 6:
		press(KEY_X)
		check(g.mode=="menu" and g.choices()==HOME and g.cursor==i,"obsolete X shortcut at "+str(i))
		press(KEY_DOWN)
	check(g.cursor==0,"wrap down")
	press(KEY_UP)
	check(g.cursor==5,"wrap up")
	press(KEY_ESCAPE)
	check(g.mode=="menu" and g.cursor==0,"escape returns from exit")
	mouse(Vector2.ZERO,MOUSE_BUTTON_WHEEL_DOWN)
	check(g.cursor==1,"wheel next")
	press(KEY_F1)
	check(g.mode=="guide","F1 manual")
	press(KEY_F1)
	check(g.mode=="menu" and g.cursor==1,"F1 restores selection")
	var pages=["guide","history","settings"]
	for i in 3:
		await layout("menu",6)
		if g.ui.rects.size()!=6:return
		mouse(g.ui.rects[i+2].get_center())
		await layout(pages[i],[1,12,11][i])
		if g.mode=="history":
			check(g.choices()==F.EXTENDED_SIDES+["上一页","下一页","返回"],"nine archive tabs")
			for side in 9:
				mouse(g.ui.rects[side].get_center())
				check(g.archive_side==side,"archive selection "+str(side))
			press(KEY_RIGHT)
			check(g.archive_side==0,"archive wraps")
			mouse(Vector2.ZERO,MOUSE_BUTTON_WHEEL_UP)
			check(g.archive_side==8,"archive wheel")
		press(KEY_ESCAPE)
		check(g.mode=="menu" and g.cursor==i+2,"return from "+pages[i])

func skirmish():
	g.open_menu()
	await layout("menu",6)
	if g.ui.rects.size()!=6:return
	mouse(g.ui.rects[0].get_center())
	await layout("deploy",15)
	check(g.manual_enabled and g.roster_own==[19,3] and g.roster_enemy==[20,20],"old formation")
	check(g.friendly_fire and not g.points_mode and g.paint==2 and g.arena==1,"old free settings")
	press(KEY_ENTER)
	if not check(g.mode=="insertion" and not g.campaign,"skirmish uses placement"):return
	press(KEY_ESCAPE)
	check(g.mode=="deploy","return to formation")
	g.choose(0)
	press(KEY_ENTER)
	if not check(g.mode=="play" and g.skirmish and not g.campaign,"free match"):return
	g.finish_battle(false,"QA")
	g.ended=1.
	press(KEY_X)
	check(g.mode=="loss" and not g.choices().has("从检查点继续"),"loss shortcut")
	g.choose(g.choices().find("返回标题"))
	check(g.mode=="menu" and g.cursor==0,"free mode focus")

func story():
	press(KEY_RIGHT)
	press(KEY_ENTER)
	await layout("chapter",7)
	if not check(g.mode=="chapter" and g.own_side==0 and g.chapter==0,"US campaign"):return
	check(not g.manual_enabled and not g.friendly_fire and not g.choices().has("胜负规则"),"campaign settings isolated")
	g.choose(0)
	if not check(g.mode=="play" and g.campaign and g.skirmish,"direct campaign start"):return
	press(KEY_F1)
	check(g.mode=="guide","in-match guide")
	press(KEY_ESCAPE)
	check(g.mode=="pause","guide to pause")
	press(KEY_ESCAPE)
	check(g.mode=="play","resume")
	# Chapter objectives have a separate simulation test. Exercise only the
	# end-of-chapter save and menu route here, with a synthetic victory.
	g.ops.medal_earned=true
	g.finish_battle(true,"QA")
	g.ended=1.
	check(g.completed(0)==1 and g.has_medal(0,0) and g.medal_count()==1,"new chapter and medal")
	g.choose(g.choices().find("下一章"))
	check(g.mode=="chapter" and g.chapter==1,"next chapter")
	press(KEY_ESCAPE)
	check(g.choices()==HOME and g.cursor==1,"campaign focus")
	g.cleared={}
	g.medals={}
	g.free_setup={}
	g.load_settings()
	check(g.campaign_progress()==4 and g.completed(0)==1 and g.completed(2)==2 and g.completed(6)==1,"chapter round trip")
	check(g.has_medal(0,0) and g.medal_count()==1,"medal round trip")
	check(g.free_setup.get("home")==[19,3] and g.free_setup.get("away")==[20,20],"free seats preserved")
	check(not g.free_setup.get("points",true) and g.free_setup.get("friendly",false),"free rules preserved")
	check(g.records.get("valley_regular")==123. and g.eastern_choice==6,"legacy fields")
	var copy:=ConfigFile.new()
	check(copy.load(g.settings_file)==OK and copy.get_value("legacy","extension","")=="keep","unknown profile key")
	check(FileAccess.get_sha256(g.checkpoint_file)==checkpoint_digest,"old checkpoint changed")

func run():
	seed(194424)
	g=Fixture.new()
	if not seed_profile():
		g.free()
		quit(1)
		return
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.ui.set_anchors_preset(Control.PRESET_TOP_LEFT)
	g.ui.size=Vector2(1600,900)
	await navigation()
	if failures==0:await skirmish()
	if failures==0:await story()
	g.checking=true
	for file in [g.settings_file,g.checkpoint_file]:
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(file))==OK,"private profile cleanup")
	print("TWOMODES24 checks=",checks," failures=",failures)
	for voice in g.sound.get_children():
		if voice is AudioStreamPlayer:voice.stop()
	g.queue_free()
	await create_timer(.25).timeout
	quit(int(failures!=0))
