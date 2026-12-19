extends SceneTree
var g
var n
var arg
var root_path
var screen=false
var t0=0
var started=-1
var checking=false
var saved=false
var count=0
var sync_checked=false
var after_drop=false
var done=false
var host_last=0
var extra=false
var new_round=false
func _initialize():
	work.call_deferred()
func snap(key):
	if not screen:return
	for j in 5:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(root_path.path_join(key+".jpg"),.96)
func work():
	var args=OS.get_cmdline_user_args()
	root_path=args[0]
	arg=args[1]
	count=int(args[2])
	screen=args.has("photo")
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://qa_network_"+arg+".cfg"
	root.add_child(g)
	g.set_process_input(false)
	g.set_process(false)
	g.blackout=0.
	g.grade.set_shader_parameter("blackout",0.)
	g.hangar.enter("connect")
	n=g.net
	if screen:g.detail=2
	g.apply_settings()
	Engine.max_fps=60
	t0=Time.get_ticks_msec()
	print("TEST ",arg," name rejection ",not n.accept_name(" ")," ",not n.accept_name("abc/<"))
	if arg=="host":
		n.accept_name("雪原来客")
		n.car=36
		if not n.host(true):print("FAIL ",n.notice);quit(1);return
		print("HOST READY ",n.address)
	else:
		var i=int(arg)
		n.accept_name(["雪原来客","松林","青石","North04","琥珀","冰河","琉璃","Raven"][i])
		n.car=[36,29,43,22,50,40,32,46][i]
		if not n.join(n.LOOP):print("FAIL ",n.notice);quit(1);return
	var prev=""
	var moved=false
	var oldpos=Vector3.ZERO
	var st=0
	var applied=false
	var tried=false
	var disconnected=false
	var since=0
	var at_ready=-1
	while true:
		await process_frame
		var now=Time.get_ticks_msec()
		var dt=minf(.05,root.get_process_delta_time())
		if now-t0>70000:print("FAIL timeout ",n.state," ",n.notice);quit(1);return
		n.poll(dt)
		if n.state!=prev:
			print(arg," STATE ",n.state," members ",n.members.size()," notice ",n.notice)
			prev=n.state
		if n.state=="idle":
			if arg=="0" and n.notice.contains("昵称"):print("PASS duplicate rejected")
			elif done or sync_checked:print("PASS closed after match")
			else:print("FAIL idle ",n.notice)
			break
		g.ui.queue_redraw()
		if n.state=="room":
			g.hangar.update(dt)
			if n.server:
				if n.members.size()==count and n.ready_to_start() and at_ready<0:
					at_ready=now
					print("ROOM READY ",n.members)
				if at_ready>0 and now-at_ready>1000 and n.ready_to_start():
					await snap("lobby")
					n.start()
			elif not applied:
				n.select(n.car,0 if int(arg)%2 else 1,true)
				applied=true
		if n.state=="play":
			if started<0:
				started=now
				oldpos=g.hero.position
				print("MY SEAT ",g.hero.profile," ",n.team," ",g.hero.code," ",oldpos," ",g.units.size())
			var elapsed=now-started
			n.step(dt,1.0 if elapsed<3000 else 0.,.15 if elapsed<1200 else 0.,elapsed>=3000,elapsed>820 and elapsed<1100,false,false)
			if not moved and elapsed>2500:
				moved=true
				print("MOVE ",g.hero.position.distance_to(oldpos)," shots ",g.fired," ammo ",g.ammo," frames ",n.last_frame," roster ",n.members.size())
				if g.hero.position.distance_to(oldpos)<.01:print("FAIL no movement")
				if n.server:await snap("battle")
			if n.server and elapsed>3400 and not tried:
				tried=true
				var driver=n.drivers.keys()[0]
				print("DRIVER ",driver.code," remote ",driver.remote_driver," moving ",driver.position," stats ",n.inputs[n.drivers[driver]].fired)
				g.eliminate(driver,g.hero,false,false)
				g.ops.score=[4,2]
				g.ops.respawns[driver]=.9
			if elapsed>5600 and not sync_checked:
				sync_checked=true
				print("SYNC ",g.ops.score," alive ",g.hero.alive," time ",g.time," count ",n.members.size()," respawn ",g.ops.deaths," roster ",n.seats.size())
				if g.ops.score!=([4,2] if n.team==0 else [2,4]) or not g.hero.alive:print("FAIL bad replication")
			if elapsed>6400 and not n.server and int(arg)==count-1 and count>=3:
				print("PASS testing disconnect")
				n.close()
				break
			if n.server and elapsed>8950 and not extra:
				extra=true
				print("AFTER DEPARTURE ",n.members.size()," humans  ",n.drivers.size()," remote drivers")
				g.time=g.time_limit-.1
		if n.state=="result":
			if not done:
				done=true
				since=now
				print("RESULT ",g.mode," ",g.ops.score,"  ",n.members.size())
			if now-since>1350:
				print("PASS ",arg)
				break
	n.close()
	g.shutdown()
