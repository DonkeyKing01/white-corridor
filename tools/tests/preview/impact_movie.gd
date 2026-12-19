extends SceneTree
# Three staged setups, all shots and contacts go through the regular game solver.
const DT=1./30.
var g
var u
var v
var t=0.
var site
var take
var test=false
func _initialize():run.call_deferred()

func select_shot(i):
	var assets=g.field.structures.sites
	take=i
	g.feedback_time=0.
	g.round_kind=0
	g.report_timer=0.
	g.radio_time=0.
	g.under_fire=0.
	g.aim_el=-.1
	g.aim_yaw=0.
	g.zoom=0
	g.shake=0.
	g.flash=0.
	g.trigger_held=false
	g.kick_timer=3.
	u.configure(36 if i!=1 else 29)
	v.position=g.field.pos(317.,580.)
	if i<2:
		site=assets[13 if i==0 else 49]
		var c=site.box.get_center()
		u.restore_at(g.field.pos(c.x,site.box.end.z+(29. if i==0 else 25.)),0.,g.field)
		g.impact_message("虎王    /    穿甲弹与车身冲撞" if i==0 else "WZ-120    /    高爆弹",0)
		g.feedback_time=1.43
		if i==1:
			g.select_round(1)
			g.impact_message("WZ-120    /    高爆弹",0)
			g.feedback_time=1.43
	else:
		u.restore_at(g.field.pos(0.,505.),0.,g.field)
		v.configure(22)
		v.restore_at(g.field.pos(.45,469.),PI,g.field)
		v.model.visible=true
		g.impact_message("虎王    /    迎面撞击 WZ-131",0)
	g.scouting.refresh(g,0.,true)
	g.aim_camera(.01)
	for i1 in 18:aim(.12)

func aim(dt):
	var target=v.position+Vector3.UP*1.34
	if take<2:
		var box=site.box
		target=Vector3(box.get_center().x,box.position.y+4.45,box.end.z)
		if take==0:target.z-=smoothstep(3.,6.7,t)*15.
	var to=target-g.camera_origin()
	var yaw=atan2(-to.x,-to.z)
	var el=atan2(to.y,Vector2(to.x,to.z).length())
	if take==0:
		g.aim_yaw=-.37*(1.-smoothstep(-.2,1.66,t))-.48*smoothstep(3.32,7.95,t)+.40*smoothstep(8.3,10.26,t)
		g.aim_el=lerpf(el,-.22,smoothstep(2.6,6.6,t))-.115*smoothstep(7.23,9.53,t)
	elif take==1:
		g.aim_yaw=yaw-.28*(1.-smoothstep(0.,1.48,t))
		g.aim_el=el-.078*smoothstep(2.1,4.56,t)
	else:
		g.aim_yaw=-.24+.23*smoothstep(0.,1.4,t)-.89*smoothstep(1.86,5.8,t)
		g.aim_el=-.135-.14*smoothstep(.86,4.4,t)
	g.aim_camera(dt)
	return target

func run():
	seed(61017)
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://impact-movie.cfg"
	g.checkpoint_file="user://impact-movie-cp.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	test="--still" in OS.get_cmdline_user_args()
	g.volume=84
	g.crew_volume=85
	g.crew_captions=true
	g.detail=2
	g.apply_settings()
	g.hangar.enter("garage")
	g.hangar.filter_pick(2,0)
	g.hangar.name_field.text="松林_07"
	g.net.map_index=0
	g.hangar.act("solo")
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	g.blackout=0.
	g.focused=true
	g.motion_intensity=.52
	g.ui.mini_zoom=2
	u=g.hero
	v=g.units[4]
	for k in range(1,8):
		g.units[k].position=g.field.pos(k*55.-225.,580.+k*3.)
		g.units[k].ground(g.field,.05,true)
	g.grade.set_shader_parameter("blackout",0.)
	g.time=0.
	var r=g.sound.crew
	r.spoken.connect(func(id):print("LINE ",snappedf(g.time,.01)," ",id))
	for frame in 674:
		var start=0 if frame<328 else (328 if frame<483 else 483)
		t=(frame-start)*DT
		g.time=frame*DT
		if start==frame:select_shot(0 if start==0 else (1 if start==328 else 2))
		g.ops.remaining=float(g.time_limit)-g.time
		g.kick_timer+=DT
		g.hit_timer+=DT
		g.feedback_time=maxf(0.,g.feedback_time-DT)
		g.report_timer=maxf(0.,g.report_timer-DT)
		g.flash=move_toward(g.flash,0.,DT*2.43)
		g.shake=move_toward(g.shake,0.,DT*3.17)
		g.under_fire=move_toward(g.under_fire,0.,DT)
		g.advance_feedback(DT)
		u.condition.advance(g,u,DT)
		u.recover_parts(DT)
		var gas=(take==0 and t>2.13 and t<10.24) or (take==2 and t<4.46)
		u.tick(DT,1. if gas else 0.,0.,not gas,g)
		if take==2:
			var go=t>.62 and t<3.93
			v.tick(DT,1. if go else 0.,0.,not go,g)
		g.scouting.refresh(g,DT)
		var target=aim(DT)
		if frame==54 or frame==382:g.shoot(u,(target-u.model.gun.global_position).normalized())
		g.process_shells(DT)
		g.grade.set_shader_parameter("flash",g.flash*.71)
		g.grade.set_shader_parameter("damage",minf(1.,g.under_fire*.51))
		r.monitor(g,DT)
		g.sound.update(DT,absf(u.speed)/u.max_speed,false,0.)
		g.ui.queue_redraw()
		if frame%24==0:print("FRAME ",frame," ",snappedf(u.speed,.1)," z=",snappedf(u.position.z,.1)," ",site.hp," hp=",u.hp," ",v.hp)
		if test:
			if frame in [16,53,88,165,205,220,230,241,255,282,301,352,373,390,444,514,568,587,619,646]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0]+"/demo%d.jpg"%frame,.94)
		else:await RenderingServer.frame_post_draw
	print("IMPACT DEMO ",g.fired," hp=",u.hp," ",v.hp)
	g.shutdown()
