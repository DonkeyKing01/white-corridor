extends SceneTree
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
var g
const OUT="res://../build/preview-1.7/"

func _initialize():run.call_deferred()

func snap(id):
	g.ui.queue_redraw()
	for i in 6:await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var err=root.get_texture().get_image().save_png(OUT+id+".png")
		assert(err==OK)
	print("UI16 ",id," ",g.ui.rects.size())

func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_position(Vector2i(30000,30000))
	g=Fixture.new()
	root.add_child(g)
	g.checking=true
	g.set_process(false)
	g.set_process_input(false)
	g.grade.set_shader_parameter("blackout",0.)
	g.choose(g.choices().find("设置"))
	g.cursor=5
	g.choose(5,-1)
	await snap("settings")
	assert(g.feedback_mode==2 and g.ui.rects.size()==9)
	g.cursor=6
	g.choose(6)
	assert(g.tracer_mode==1)
	await snap("tracer-settings")
	g.choose(8)
	assert(g.mode=="menu")
	g.choose(g.choices().find("操作手册"))
	assert(g.mode=="guide")
	await snap("guide")
	g.choose(0)
	g.mission=3
	g.east=true
	g.large=true
	g.feedback_mode=1
	g.prepare()
	g.mode="play"
	g.radio_time=0.
	g.aim_camera(.18)
	g.hero.wear=[2,3,2,1]
	for i in 5:
		var u=g.units[i+4]
		var p=u.position+Vector3.UP
		g.fired+=1
		g.impact(u,g.hero,p,[p,Vector3.UP,i%2,i],Vector3.DOWN,100.)
	assert(g.face_tally==[1,1,1,1,1] and g.hits==5)
	await snap("status")
	g.finish_battle(false,"演示结束")
	await snap("summary")
	assert(g.ui.rects.size()==2)
	print("PASS settings, manual, wear and summary")
	g.shutdown()
