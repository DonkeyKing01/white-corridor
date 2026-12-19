extends SceneTree
class Fixture extends "res://main.gd":
	func _init():
		settings_file="user://menus18_"+str(OS.get_process_id())+".cfg"
	func load_checkpoint():pass
	func write_checkpoint():pass
	func begin():
		prepare()
		aim_camera(.15)
		mode="play"
		blackout=0.
		cursor=0

var g
var out_dir="res://../build/preview-1.8"
func _initialize():run.call_deferred()
func launch_free():
	assert(g.mode=="deploy")
	g.choose(g.choices().find("部署出发"))
	assert(g.mode=="insertion")
	g.insertion.pick(g,3)
	g.choose(0)
	assert(g.mode=="play")

func snap(label):
	g.grade.set_shader_parameter("blackout",0.)
	g.grade.set_shader_parameter("edge",.25)
	g.ui.queue_redraw()
	for i in 5:await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(out_dir.path_join(label+".png"))==OK)
	print("UI18 ",label," ",g.mode," ",g.ui.rects.size()," choices ",g.choices().size())
	assert(g.mode=="play" or g.ui.rects.size()==g.choices().size())
func run():
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.detail=2
	g.apply_settings()
	g.cursor=8
	await snap("home")
	g.choose(8)
	g.roster_seed=31288
	g.cursor=2
	g.choose(2,-1)
	g.enemy_side=2
	g.free_profile=6
	g.arena=2
	g.paint=4
	g.cursor=5
	g.refresh_team()
	await snap("free")
	g.cursor=6
	g.choose(6,1)
	await snap("rival")
	g.cursor=4
	g.refresh_team()
	var a=g.roster_own.duplicate()
	var b=g.roster_enemy.duplicate()
	launch_free()
	assert(g.skirmish and not g.campaign and g.hero.profile==6 and g.arena_loaded==2)
	assert(g.roster_own==a and g.roster_enemy==b and g.hero.model._paint==4)
	g.radio_time=0.
	await snap("forest")
	g.show_map=true
	await snap("forest-map")
	g.show_map=false
	g.eliminate(g.hero,g.units.back(),false,false)
	await snap("respawn")
	for j in 180:g.simulation(.05,0.,0.,true,false,false)
	assert(g.hero.alive)
	g.ops.score[0]=g.ops.score[1]
	g.time=g.time_limit-.001
	g.ops.update(.02)
	g.simulation(.01,0.,0.,true,false,false)
	assert(g.mode=="draw")
	g.ended=1.
	await snap("score")
	g.choose(2)
	assert(g.mode=="deploy")
	g.choose(g.choices().find("返回标题"))
	assert(g.mode=="menu" and not g.skirmish)
	g.choose(9)
	g.cursor=2
	await snap("campaign")
	g.choose(2)
	g.choose(0)
	assert(g.mode=="chapter")
	await snap("locked")
	g.choose(2,-1)
	g.choose(0)
	assert(g.campaign and g.skirmish)
	g.radio_time=0.
	await snap("campaign-play")
	g.finish_battle(true,"剧情进度保存测试")
	g.ended=1.
	assert(g.completed(g.own_side)==1)
	g.choose(0)
	assert(g.chapter==1 and g.mode=="chapter")
	g.choose(0)
	g.radio_time=0.
	await snap("ridge")
	g.show_map=true
	await snap("ridge-map")
	g.show_map=false
	g.pause_game()
	g.choose(4)
	g.choose(6)
	g.cursor=6
	await snap("settings")
	g.choose(7,-1)
	g.choose(8)
	g.cleared.clear()
	g.load_settings()
	assert(g.completed(2)==1 and g.fps_index==1 and g.free_setup.profile==6)
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(g.settings_file))==OK)
	g.checking=true
	print("PASS menus18 saved campaign, teams, both maps, respawn, result")
	g.shutdown()
