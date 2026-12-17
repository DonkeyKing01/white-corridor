extends SceneTree
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
func _initialize():run.call_deferred()
func run():
	var g=Fixture.new()
	root.add_child(g)
	g.checking=true
	for i in 3:
		var campaign=i==1
		g.choose(g.choices().find("战役模式" if campaign else "自由作战"))
		assert(g.mode==("chapter" if campaign else "deploy"))
		g.choose(0)
		if not campaign:
			assert(g.mode=="insertion")
			g.choose(0)
		assert(g.mode=="play" and g.campaign==campaign)
		await process_frame
		g.pause_game()
		g.choose(0)
		await process_frame
		g.pause_game()
		g.choose(g.choices().size()-1)
		await process_frame
		assert(g.mode=="menu" and g.choices().size()==6 and g.cursor==int(campaign))
	print("PASS 3 start/pause/resume/menu cycles, orderly exit")
	g.choose(g.choices().find("退出"))
