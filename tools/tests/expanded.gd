extends SceneTree
var g
func _initialize():run.call_deferred()
func image(id):
	g.ui.queue_redraw()
	for i in 7:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../checks/"+id+".png")
	print("Saved ",id," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.blackout=0.
	g.checking=true
	g.hard=false
	g.chosen=0
	g.hero.configure(0)
	await image("menu13")
	g.mode="history"
	await image("history13")
	g.mode="menu"
	g.cursor=3
	await image("jumbo13")
	g.choose(3)
	assert(g.hero.profile==1)
	await image("sherman13")
	g.choose(3)
	g.mode="guide"
	await image("help13")
	g.mode="menu"
	g.mission=0
	g.choose(0)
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
	g.choose(0)
	g.blackout=0.
	g._process(.02)
	await image("defense")
	g.open_menu()
	g.mission=1
	g.choose(0)
	g.blackout=0.
	g._process(.02)
	await image("old13")
	g.show_map=true
	await image("map13")
	g.queue_free()
	await create_timer(.3).timeout
	quit()
