extends SceneTree

var g
var counter=0
func _initialize():run.call_deferred()

func image(id):
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../checks/"+id+".png")
	print("Captured ",id,"   ",Engine.get_frames_per_second()," fps  ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws")

func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 39:await process_frame
	g.blackout=0.
	await image("menu")
	for page in ["settings","history","guide"]:
		g.mode=page
		await image(page)
	g.mode="menu"
	g.begin()
	g.blackout=0.
	await image("battle")
	g.show_map=true
	g.set_process(false)
	g.ui.queue_redraw()
	await image("map")
	g.show_map=false
	g.change_zoom(1)
	var u=g.units[1]
	var d=u.position+Vector3.UP*1.5-g.camera_origin()
	g.aim_yaw=atan2(-d.x,-d.z)
	g.aim_el=atan2(d.y,Vector2(d.x,d.z).length())
	for i in 24:g.simulation(.03,0,0,true,false,false)
	g.ui.queue_redraw()
	await image("scope")
	g.fire_player()
	for i in 23:g.simulation(.025,0,0,true,false,false)
	g.ui.queue_redraw()
	await image("impact")
	g.pause_game()
	g.ui.queue_redraw()
	await image("pause")
	g.resume()
	g.finish_battle(false,"座车被毁")
	g.set_process(true)
	await image("result")
	g.queue_free()
	await create_timer(.24).timeout
	quit()
