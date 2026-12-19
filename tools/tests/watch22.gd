extends SceneTree
## Isolated fault injection. A 4.5 s sleep is intentional and stays out of game code.
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
func _initialize():run.call_deferred()
func run():
	var dir=ProjectSettings.globalize_path("res://../checks/v22/watch/%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)
	var g=Fixture.new()
	root.add_child(g)
	g.set_process_input(false)
	g.frame_watch=preload("res://frame_watch.gd").new()
	if not g.frame_watch.begin(dir,"test"):
		quit(1)
		return
	for i in 10:await process_frame
	var previous=g.frame_watch.mark("checkpoint")
	OS.delay_msec(4500)
	g.frame_watch.mark(previous)
	for i in 32:await process_frame
	g.frame_watch.finish()
	var report=FileAccess.get_file_as_string(dir.path_join("frame-watch-a.log"))
	print(report)
	if "stall" not in report or "resume" not in report or "exit" not in report or "phase=between task=checkpoint" not in report or "task=idle" not in report:
		push_error("Missing stall trace")
		quit(2)
		return
	for i in 2:
		var watch=preload("res://frame_watch.gd").new()
		if not watch.begin(dir,"rotate-test"):
			quit(1)
			return
		watch.finish()
	if DirAccess.get_files_at(dir).size()!=2:
		quit(3)
		return
	print("PASS watch22 bounded sessions, stall, recovery, shutdown")
	g.shutdown()
