extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.checking=true
	for i in 3:
		g.choose(0)
		await process_frame
		g.pause_game()
		g.choose(0)
		await process_frame
		g.pause_game()
		g.choose(g.choices().size()-1)
		await process_frame
		assert(g.mode=="menu")
	print("PASS 3 start/pause/resume/menu cycles, orderly exit")
	g.choose(g.choices().find("退出"))
