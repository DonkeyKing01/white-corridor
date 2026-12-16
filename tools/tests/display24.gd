extends SceneTree
## Headless profile regression. Run once normally and once with -- --stable-video.
var failed:=false
func check(ok:bool,description:String):
	if not ok:
		failed=true
		push_error(description)
func _initialize():
	run.call_deferred()
func run():
	var native=OS.get_cmdline_user_args().has("--stable-video")
	var g=load("res://main.tscn").instantiate()
	var filename="user://video-test-%s.cfg"%OS.get_process_id()
	var test=ConfigFile.new()
	test.set_value("video","quality",1)
	test.set_value("video","fps_index",2)
	test.set_value("play","chapters",{"6":1})
	test.set_value("play","veteran",true)
	test.set_value("extension","tag","preserved")
	check(test.save(filename)==OK,"test settings write")
	g.settings_file=filename
	g.checkpoint_file=filename+".empty"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	check(g.stable_video==native,"launch profile")
	check(g.detail==(0 if native else 1),"quality isolation")
	check(g.cleared=={"6":1} and g.hard,"saved campaign")
	g.mode="play"
	g.focused=true
	g.frame_pacing()
	check(Engine.max_fps==(45 if native else 120),"initial limit")
	g.mode="settings"
	var caps=[]
	for i in g.fps_options.size():
		g.choose(7,1)
		caps.append(g.fps_options[g.fps_index])
	caps.sort()
	check(caps==([30,45,60] if native else [30,45,60,90,120]),"limits")
	g.fps_index=0 if native else 4
	g.save_settings()
	var readback=ConfigFile.new()
	check(readback.load(filename)==OK,"readback")
	check(readback.get_value("video","fps_index")== (2 if native else 4),"normal limit preserved")
	check(readback.get_value("extension","tag")=="preserved","unknown key preserved")
	check(readback.get_value("play","chapters")=={"6":1},"progress kept")
	if native:check(readback.get_value("stable_video","fps_index")==0,"ECO cap stored")
	g.load_settings()
	g.mode="play"
	g.frame_pacing()
	check(Engine.max_fps==(30 if native else 45),"restore limit")
	g.focused=false
	g.frame_pacing()
	check(Engine.max_fps==20,"background limit")
	g.open_menu()
	g.checking=true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(filename))
	print("DISPLAY24 eco=",native," options=",caps," status=",not failed)
	if failed:quit(1)
	else:g.shutdown()
