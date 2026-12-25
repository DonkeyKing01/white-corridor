extends SceneTree
## Render the actual preview, insertion chart and representative play cameras.
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

var g
func _initialize():run.call_deferred()

func snap(file):
	g.blackout=0.
	g.ui.queue_redraw()
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_environment("WC_SHOTS").path_join(file+".jpg")
	var result=root.get_texture().get_image().save_jpg(path,.93)
	print("View ",file," saved=",result," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func run():
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	await snap("menu")
	for id in [7,8]:
		g.free_setup={"own":id,"enemy":15-id,"map":id,"profile":23 if id==7 else 27}
		g.deployment(false)
		g.title_camera()
		await snap("roster"+str(id))
		g.choose(0)
		await snap("chart"+str(id))
		g.insertion.commit(g)
		g._enter_play()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		g.aim_camera(.2)
		await snap("play"+str(id))
		if id==7:
			g.redeploy(g.hero,g.field.pos(216,344),0.)
			g.hero.speed=6.
			g.hero.ground(g.field,.1)
			g.aim_camera(.3)
			await snap("crossing")
		else:
			g.redeploy(g.hero,g.field.pos(-192,249),0.)
			g.aim_camera(.3)
			await snap("street")
		g.hide_ui=true
		g.ui.visible=false
		g.camera.fov=58.
		g.camera.position=Vector3(299,85,343) if id==7 else Vector3(-124,58,314)
		g.camera.look_at(Vector3(193,3,159) if id==7 else Vector3(-194,2,196))
		await snap("view"+str(id))
		if id==8:
			for shot in [
				["office",Vector3(9,8,102),Vector3(-93,15,102)],
				["station",Vector3(-15,8,-102),Vector3(94,10,-102)],
				["beimen",Vector3(213,5,-201),Vector3(216,6,-227)],
				["ximen",Vector3(-224,4,96),Vector3(-240,8,51)],
				["avenue",Vector3(3,4,139),Vector3(-88,9,104)],
				["hazard",Vector3(-278,4,278),Vector3(-284,2,255)],
				["workshop",Vector3(-189,4,77),Vector3(-188,2,51)]]:
				g.camera.position=shot[1]
				g.camera.look_at(shot[2])
				await snap(shot[0])
			var site=g.field.city.sites[0]
			g.field.city.hit(g,g.field.blocks[site.block],{"owner":g.hero,"credited":true})
			await snap("closed")
			g.ui.visible=true
			g.hide_ui=false
			g.finish_battle(true,"试玩")
			await snap("victory")
		g.ui.visible=true
		g.open_menu()
	g.shutdown()
