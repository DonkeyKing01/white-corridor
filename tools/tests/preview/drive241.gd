extends SceneTree
var errors=0
var cases=0
var g
func _initialize():run.call_deferred()
func check(ok,reason):
	if not ok:
		errors+=1
		push_error(reason)

func reset_seat(u,yaw:float):
	u.restore_at(g.field.pos(0.,510.),yaw,g.field)
	u.distance=250.

func run():
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://test-drive241.cfg"
	g.checkpoint_file="user://test-drive241-cp.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.hangar.enter("garage")
	g.hangar.filter_pick(2,0)
	g.hangar.name_field.text="机动测试"
	g.hangar.act("solo")
	for k in g.units.size():
		g.units[k].position=g.field.pos(190.+k*13.,320.)
	var stats=[]
	for id in range(57):
		var config=g.FleetData.drive_config(id)
		if id>=22:stats.append(config)
		check(config.top>config.back and config.back>0. and config.yaw>0. and config.moving>0. and config.moving<1.,"config "+str(id))
	var args=OS.get_cmdline_user_args()
	if args.size()>=2:
		var handle=FileAccess.open(args[0].path_join("mobility.json"),FileAccess.WRITE)
		handle.store_string(JSON.stringify(stats))
		handle.close()
	var remote=g.units[4]
	for u in [g.hero,remote]:
		u.remote_driver=u==remote
		for id in [22,29,36,43,50]:
			u.configure(id)
			var drive=g.FleetData.drive_config(id)
			print(g.FleetData.CODE[id],"   ",drive.top," / ",drive.back," km/h, yaw ",drive.yaw," remote ",u==remote)
			for heading in [0.,2.74]:
				for gas in [1.,-1.]:
					for key in [1.,-1.]:
						reset_seat(u,heading)
						var start=u.position
						for j in 36:u.tick(1./30.,gas,key,false,g)
						var delta=(u.position-start).rotated(Vector3.UP,-heading)
						check(delta.z*gas<-.15 and delta.x*key<-.01,"path %d gas %d key %d %s"%[id,gas,key,str(delta)])
						cases+=1
						if id==36 and heading==0. and u==g.hero:print("Tiger II travel   ",gas," ",key,"   ",delta)
			reset_seat(u,0.)
			u.tick(.05,0.,1.,false,g)
			check(u.speed==0. and u.turn>0.,"neutral pivot")
			reset_seat(u,0.)
			u.speed=3.
			u.tick(.05,-1.,1.,false,g)
			check(u.speed>0. and u.turn>0.,"still moving forward")
			reset_seat(u,0.)
			u.speed=-2.
			u.tick(.05,0.,1.,false,g)
			check(u.speed<0. and u.turn<0.,"coasting in reverse")
			reset_seat(u,0.)
			for j in 100:u.tick(.04,0.,1.,false,g)
			check(absf(u.turn-u.hull_yaw_rate*sqrt(.69 if g.field.lane_distance(u.position.x,u.position.z)>4.1 else 1.))<.002,"turn cap")
		u.position=g.field.pos(265.,120.)
	remote.remote_driver=false
	reset_seat(remote,0.)
	remote.tick(.05,-1.,1.,false,g)
	check(remote.turn>0.,"AI steering is already yaw")
	remote.configure(44)
	reset_seat(remote,0.)
	remote.remote_driver=true
	remote.following=true
	remote.swing=.8
	remote.speed=-.2
	remote.tick(.02,0.,0.,false,g)
	check(remote.assisting and remote.turn>0.,"fixed joint auto aim")
	remote.spot_left=6.
	remote.observed=true
	remote.revealed=true
	remote.die()
	check(not remote.revealed and not remote.observed and not remote.spot_left,"cleared on death")
	reset_seat(remote,0.)
	check(not remote.revealed and not remote.model.visible and not g.ui.mini_contact(remote),"clear on respawn")
	print("DRIVE241 cases=",cases," errors=",errors)
	g.shutdown()
