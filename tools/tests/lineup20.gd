extends SceneTree
## Full setup, selection, gameplay, respawn and persistence roundtrip in a private profile.
const F=preload("res://fleet.gd")
const OUTPUT="res://../checks/v21/core/"
class Rig extends "res://main.gd":
	func _init():
		settings_file=ProjectSettings.globalize_path(OUTPUT+"lineup_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()])
	func load_checkpoint():pass
	func write_checkpoint():pass
	func begin():
		prepare()
		mode="play"
		cursor=0
		blackout=0.
		aim_camera(.25)
var g
var errors=0
var visual=false
func _initialize():run.call_deferred()
func check(valid:bool,desc:String):
	if valid:return
	errors+=1
	push_error("LINEUP "+desc)
func snap(id:String):
	g.grade.set_shader_parameter("blackout",0.)
	g.ui.queue_redraw()
	for i in 5:await process_frame
	if visual:
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OUTPUT+id+".png")==OK,"capture")
	if g.mode!="play":check(g.ui.rects.size()==g.choices().size(),"row count")
func select(label:String,step:int=1):
	var idx=g.choices().find(label)
	check(idx>=0,label)
	if idx<0:return
	g.cursor=idx
	g.choose(idx,step)
func action(item:Array):
	var idx=g.lineup.actions.find(item)
	check(idx>=0,"action "+str(item))
	if idx<0:return
	g.cursor=idx
	g.choose(idx)
func click(item:Array):
	var idx=g.lineup.actions.find(item)
	check(idx>=0 and idx<g.ui.rects.size(),"pointer target "+str(item))
	if idx<0 or idx>=g.ui.rects.size():return
	var e=InputEventMouseButton.new()
	e.position=g.ui.rects[idx].get_center()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	g._input(e)

func check_editor():
	for side in 2:
		var pool=F.pool(g.own_side if side==0 else g.enemy_side,true)
		check(g.lineup.pools[side]==pool,"editor pool")
		var seen=[]
		var pages=g.lineup.page_count(side)
		for page in pages:
			var rows=g.lineup.visible_ids(side)
			for id in F.CODE.size():
				check(g.lineup.actions.has(["plus",side,id])==(id in rows),"invalid addition action")
				if side==0:check(g.lineup.actions.has(["seat",side,id])==(id in rows),"invalid driver action")
			seen.append_array(rows)
			if pages>1:action(["page",side,1])
		check(seen.size()==pool.size() and pool.all(func(id):return seen.count(id)==1),"all vehicles reachable")
		while g.lineup.pages[side]!=0:action(["page",side,1])

func check_rosters():
	for id in g.roster_own:check(id in F.pool(g.own_side,true),"foreign vehicle in player team")
	for id in g.roster_enemy:check(id in F.pool(g.enemy_side,true),"foreign vehicle in opponent team")

func unlimited():
	for i in 3:
		if g.lineup.limit==3:break
		action(["limit"])
	check(g.lineup.limit==3,"free budget")

func preview(name1:String):
	check_rosters()
	g.cursor=g.choices().find("我的座车")
	g.title_camera()
	await snap(name1)

func launch_team():
	select("部署出发")
	check(g.mode=="insertion","missing starting position selection")
	g.insertion.pick(g,3)
	g.choose(0)
	check(g.mode=="play","starting position confirmation")

func duel(model:int,arena:int,name1:String):
	g.arena=arena
	g.paint=0
	g.refresh_team()
	select("手动编队")
	check_editor()
	action(["clear",0])
	action(["clear",1])
	action(["seat",0,model])
	action(["plus",1,19])
	action(["apply"])
	check(g.roster_own==[model] and g.roster_enemy==[19],"national duel")
	await preview(name1)
	launch_team()
	check(g.units.size()==2 and g.hero.profile==model and g.units[1].profile==19,"duel deployment")
	for i in 35:g.simulation(.05,1.,0.,false,false,false)
	g.radio_time=0.
	await snap(name1+"-play")

func run():
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))!=OK:
		push_error("Cannot create test directory")
		quit(1)
		return
	seed(442021)
	visual=DisplayServer.get_name()!="headless"
	if visual:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		DisplayServer.window_set_position(Vector2i(30000,30000))
	g=Rig.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.checking=false
	g.free_setup={"own":1,"enemy":2,"map":4,"budget":1,"profile":-1,"paint":2,"seconds":180}
	g.deployment(false)
	check(g.choices().find("友军伤害")==11 and "娱乐车型" not in g.choices(),"deployment controls")
	select("友军伤害")
	check(g.points_mode,"new setup defaults to points")
	select("胜负规则")
	check(not g.points_mode,"select kills only")
	select("手动编队")
	check_editor()
	await snap("editing21")
	click(["clear",0])
	click(["clear",1])
	click(["apply"])
	check(g.mode=="lineup" and g.lineup.problem()!="","reject empty")
	for i in 3:click(["plus",0,19])
	click(["plus",1,21])
	click(["apply"])
	check(g.mode=="lineup" and g.lineup.problem()!="","reject over cap")
	unlimited()
	click(["minus",0,19])
	click(["plus",0,17])
	click(["plus",0,6])
	click(["seat",0,19])
	for i in 2:action(["plus",1,4])
	action(["plus",1,5])
	g.cursor=g.choices().size()-2
	await snap("lineup21")
	click(["apply"])
	check(g.manual_enabled and g.manual_unlimited and g.friendly_fire,"flags")
	check(g.roster_own==[19,19,17,6] and g.roster_enemy==[21,4,4,5],"match lineup")
	await preview("maus21")
	select("手动编队")
	action(["clear",0])
	action(["back"])
	check(g.roster_own==[19,19,17,6],"cancel")
	g.open_menu()
	g.free_setup={}
	g.points_mode=true
	g.load_settings()
	g.deployment(false)
	check(g.manual_enabled and g.manual_unlimited and g.friendly_fire and g.free_profile==19,"load settings")
	check(not g.points_mode,"restore saved kills-only rule")
	select("胜负规则")
	check(g.roster_own==[19,19,17,6] and g.roster_enemy==[21,4,4,5],"load both teams")
	check_rosters()
	launch_team()
	check(g.units.size()==8 and g.hero.profile==19 and g.ops.points_mode,"spawn with points rule")
	for i in 35:g.simulation(.05,1.,0.,false,false,false)
	g.radio_time=0.
	await snap("maus21-play")
	g.eliminate(g.hero,g.units.back(),false,false)
	g.ops.owner[0]=1
	g.ops.owned[0]=true
	g.ops.control[0]=g.ops.CAPTURE
	check(g.ops.choose_spawn(2),"manual spawn choice")
	await snap("respawn21")
	g.ops.update(g.ops.RETURN_DELAY+.01)
	check(g.hero.alive and g.hero.profile==19 and g.hero.position.distance_to(g.ops.locations[0])<40.,"restore reserved seat")
	g.deployment(false)
	select("我方阵营")
	check(not g.manual_enabled and g.own_side==2 and 19 not in g.roster_own,"reset after nation change")
	select("对手阵营",-1)
	check(g.enemy_side==1 and 21 not in g.roster_enemy,"reset opponent")
	await duel(21,1,"kv2-21")
	g.deployment(false)
	select("我方阵营")
	select("我方阵营")
	check(not g.manual_enabled and g.own_side==4 and 21 not in g.roster_own,"Japan roster")
	await duel(20,5,"type94-21")
	g.deployment(false)
	select("手动编队")
	check_editor()
	unlimited()
	for i in 13:
		action(["plus",0,20])
		action(["plus",1,19])
	check(g.lineup.teams[0].size()==12 and g.lineup.teams[1].size()==12,"count cap")
	action(["apply"])
	check_rosters()
	launch_team()
	check(g.units.size()==24,"full teams")
	for i in 600:
		g.simulation(.05,1.,0.,false,i%20==0,false)
		if i%30==0:await process_frame
	for u in g.units:check(u.position.is_finite(),"finite simulation")
	await snap("manual21")
	g.deployment(false)
	select("重新抽签")
	check(not g.manual_enabled,"random again")
	check_rosters()
	g.open_menu()
	g.deployment(true)
	check(not g.manual_enabled and not g.friendly_fire,"regular campaign")
	check_rosters()
	check(DirAccess.remove_absolute(g.settings_file)==OK,"remove test settings")
	print("LINEUP21 pointer, validation, seating, config, cancel, duels, 24 vehicles, campaign isolation. Errors ",errors)
	g.settings_file=""
	g.checking=true
	g.loaded=false
	for p in g.sound.get_children():
		if p is AudioStreamPlayer:p.stop()
	g.Unit.contact_cache.clear()
	g.queue_free()
	await create_timer(.28).timeout
	quit(1 if errors else 0)
