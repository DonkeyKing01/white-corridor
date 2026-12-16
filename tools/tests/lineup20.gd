extends SceneTree
## Full setup, selection, gameplay, respawn and persistence roundtrip in a private profile.
class Rig extends "res://main.gd":
	func _init():
		settings_file="user://test_lineup20_%d.cfg"%OS.get_process_id()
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
var output="res://../checks/v20/core/"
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
		check(root.get_texture().get_image().save_png(output+id+".png")==OK,"capture")
	if g.mode!="play":check(g.ui.rects.size()==g.choices().size(),"row count")
func select(label:String):
	var idx=g.choices().find(label)
	check(idx>=0,label)
	g.cursor=idx
	g.choose(idx)
func action(item:Array):
	var idx=g.lineup.actions.find(item)
	check(idx>=0,"action "+str(item))
	g.cursor=idx
	g.choose(idx)
func click(item:Array):
	var idx=g.lineup.actions.find(item)
	check(idx>=0,"pointer target")
	var e=InputEventMouseButton.new()
	e.position=g.ui.rects[idx].get_center()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	g._input(e)
func run():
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
	select("娱乐车型")
	select("友军伤害")
	select("手动编队")
	await snap("editing20")
	click(["clear",0])
	click(["clear",1])
	click(["apply"])
	check(g.mode=="lineup" and g.lineup.problem()!="","reject empty")
	for i in 3:click(["plus",0,19])
	click(["plus",1,20])
	click(["apply"])
	check(g.mode=="lineup" and g.lineup.problem()!="","reject over cap")
	action(["limit"])
	action(["limit"])
	check(g.lineup.limit==3,"free budget")
	click(["minus",0,19])
	click(["plus",0,17])
	click(["plus",0,6])
	click(["seat",0,19])
	for i in 2:action(["plus",1,4])
	action(["plus",1,5])
	g.cursor=g.choices().size()-2
	await snap("lineup20")
	click(["apply"])
	check(g.manual_enabled and g.manual_unlimited and g.friendly_fire and g.fun_pool,"flags")
	check(g.roster_own==[19,19,17,6] and g.roster_enemy==[20,4,4,5],"match lineup")
	g.title_camera()
	await snap("mouse20")
	select("手动编队")
	action(["clear",0])
	action(["back"])
	check(g.roster_own==[19,19,17,6],"cancel")
	g.open_menu()
	g.free_setup={}
	g.load_settings()
	g.deployment(false)
	check(g.manual_enabled and g.roster_own==[19,19,17,6] and g.friendly_fire,"load settings")
	select("部署出发")
	check(g.units.size()==8 and g.hero.profile==19,"spawn")
	g.radio_time=0.
	await snap("big20")
	g.eliminate(g.hero,g.units.back(),false,false)
	g.ops.owner[0]=1
	g.ops.owned[0]=true
	g.ops.choose_spawn(2)
	await snap("respawn20")
	g.open_menu()
	g.deployment(false)
	select("手动编队")
	action(["clear",0])
	action(["clear",1])
	action(["seat",0,20])
	action(["plus",1,19])
	action(["apply"])
	g.title_camera()
	await snap("mini20")
	select("部署出发")
	check(g.units.size()==2 and g.hero.profile==20 and g.units[1].profile==19,"duel")
	g.radio_time=0.
	await snap("tiny20")
	g.open_menu()
	g.deployment(false)
	select("手动编队")
	for i in 13:
		action(["plus",0,19])
		action(["plus",1,20])
	check(g.lineup.teams[0].size()==12 and g.lineup.teams[1].size()==12,"count cap")
	action(["apply"])
	select("部署出发")
	check(g.units.size()==24,"full teams")
	for i in 600:g.simulation(.05,1.,0.,false,i%20==0,false)
	for u in g.units:check(u.position.is_finite(),"finite simulation")
	g.open_menu()
	g.deployment(false)
	select("重新抽签")
	check(not g.manual_enabled,"random again")
	g.open_menu()
	g.deployment(true)
	check(not g.manual_enabled and not g.fun_pool and not g.friendly_fire,"regular campaign")
	print("LINEUP20 pointer, validation, seating, config, cancel, duel, 24 vehicles, campaign isolation. Errors ",errors)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.settings_file))
	g.settings_file=""
	g.checking=true
	g.loaded=false
	for p in g.sound.get_children():
		if p is AudioStreamPlayer:p.stop()
	g.Unit.contact_cache.clear()
	g.queue_free()
	await create_timer(.28).timeout
	quit(1 if errors else 0)
