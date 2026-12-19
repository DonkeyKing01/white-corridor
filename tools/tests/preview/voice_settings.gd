extends SceneTree
var g
var path=""
var errors=0
func _initialize():
	run.call_deferred()
func verify(ok,msg):
	if not ok:
		print("FAIL ",msg)
		errors+=1
func snap(key):
	g.ui.queue_redraw()
	for i in 6:await RenderingServer.frame_post_draw
	if path!="":root.get_texture().get_image().save_webp(path.path_join(key+".webp"),true,.97)
func run():
	path=OS.get_cmdline_user_args()[0]
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://voice250-test.cfg"
	g.checkpoint_file="user://voice250-testcp.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.grade.set_shader_parameter("blackout",0.)
	g.crew_volume=80
	g.crew_captions=true
	g.apply_settings()
	g.choose(g.choices().find("设置"))
	g.cursor=8
	await snap("voice")
	verify(g.ui.rects.size()==11,"setting count")
	g.choose(8,-1)
	g.choose(9)
	g.save_settings()
	g.crew_volume=10
	g.crew_captions=true
	g.load_settings()
	verify(g.crew_volume==70 and not g.crew_captions and g.sound.crew.speech_volume==70 and not g.sound.crew.subtitles,"settings persisted")
	g.choose(9)
	g.choose(8,1)
	g.choose(10)
	verify(g.mode=="menu","back")
	var h=g.hangar
	h.enter("garage")
	h.filter_pick(2,0)
	h.update(.01)
	h.name_field.text="松林_07"
	h.act("specs")
	await snap("heavy")
	h.filter_pick(4,0)
	h.update(.01)
	if not h.expanded:h.act("specs")
	await snap("arty")
	print("SETTINGS errors=",errors)
	g.shutdown()
