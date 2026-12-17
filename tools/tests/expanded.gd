extends SceneTree
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
var g
func _initialize():run.call_deferred()
func image(id):
	g.ui.queue_redraw()
	for i in 7:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../checks/"+id+".png")
	print("Saved ",id," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func run():
	g=Fixture.new()
	root.add_child(g)
	g.blackout=0.
	g.checking=true
	g.hard=false
	g.chosen=0
	g.hero.configure(0)
	await image("menu13")
	g.choose(g.choices().find("战地档案"))
	g.choose(g.choices().find("美国"))
	await image("history13")
	g.choose(g.choices().find("返回"))
	g.free_setup={"own":0,"enemy":1,"profile":0,"map":0}
	g.choose(g.choices().find("自由作战"))
	g.cursor=g.choices().find("我的座车")
	await image("jumbo13")
	g.choose(g.cursor)
	assert(g.hero.profile==1)
	await image("sherman13")
	g.choose(g.cursor,-1)
	g.choose(g.choices().find("返回标题"))
	g.choose(g.choices().find("操作手册"))
	await image("help13")
	g.choose(g.choices().find("返回"))
	g.choose(g.choices().find("自由作战"))
	g.choose(0)
	assert(g.mode=="insertion")
	g.choose(0)
	assert(g.mode=="play" and not g.campaign)
	g.blackout=0.
	g._process(.02)
	g.set_process(false)
	await image("platoon")
	g.show_map=true
	await image("valley-map")
	g.ui.map_click(g.ui.origin+g.ops.SITES[1]*.565,false)
	print("Target ",g.ops.selected," order ",g.ops.order)
	g.show_map=false
	for i in 50:g.simulation(.03,1,0,false,false,false)
	await image("column")
	g.open_menu()
	g.mission=2
	g.defense=true
	g.begin()
	g.blackout=0.
	g._process(.02)
	await image("defense")
	g.open_menu()
	g.mission=1
	g.defense=false
	g.begin()
	g.blackout=0.
	g._process(.02)
	await image("old13")
	g.show_map=true
	await image("map13")
	g.queue_free()
	await create_timer(.3).timeout
	quit()
