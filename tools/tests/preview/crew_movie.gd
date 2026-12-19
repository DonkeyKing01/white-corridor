extends SceneTree
# Controlled encounter for a 30 fps Godot MovieWriter capture. Damage states
# are staged, but movement, shots, captions, sounds and repairs are game code.
const RATE=30
const DT=1./RATE
var g
var t=0.
var heard=[]
var errors=0

func _initialize():
	run.call_deferred()

func run():
	seed(32766)
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://crew_movie_250.cfg"
	g.checkpoint_file="user://crew_movie_cp.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.volume=82
	g.crew_volume=85
	g.crew_captions=true
	g.detail=2
	g.apply_settings()
	g.hangar.enter("garage")
	g.hangar.filter_pick(1,0)
	g.hangar.name_field.text="松林_07"
	g.hangar.act("solo")
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	g.blackout=0.
	g.focused=true
	g.radio_time=0.
	g.motion_intensity=.5
	g.aim_camera(.05)
	g.ui.mini_zoom=2
	var u=g.hero
	var v=g.units[4]
	var locations=[Vector2.ZERO,Vector2(-147,433),Vector2(105,378),Vector2(196,269),Vector2.ZERO,Vector2(111,272),Vector2(-190,294),Vector2(215,179)]
	for k in range(1,8):
		g.units[k].position=g.field.pos(locations[k].x,locations[k].y)
		g.units[k].ground(g.field,.05,true)
	u.restore_at(g.field.pos(0.,510.),0.,g.field)
	v.configure(43)
	v.restore_at(g.field.pos(0.,452.),PI-.63,g.field)
	v.model.turret.rotation.y=.61
	g.aim_yaw=-.64
	g.aim_el=-.159
	g.scouting.refresh(g,0.,true)
	var r=g.sound.crew
	r.spoken.connect(func(id):
		print("LINE ",snappedf(t,.01)," ",id," / ",r.caption)
		heard.append(id))
	g.grade.set_shader_parameter("blackout",0.)
	g.time=0.
	g.aim_camera(.04)
	for frame in 786:
		t=frame*DT
		g.time=t
		g.ops.remaining=maxf(0.,float(g.time_limit)-t)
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
		u.tick(DT,1. if t>2.34 and t<5.05 else (-1. if t>22.8 and t<25.5 else 0.),0.,(t>=5.05 and t<6.49) or t>=25.5,g)
		v.ground(g.field,DT)
		g.scouting.refresh(g,DT)
		if frame==166 or frame==585:g.change_zoom(1)
		if frame==250 or frame==665:g.change_zoom(0)
		var aim=v.position+Vector3.UP*1.47
		var to=aim-g.camera_origin()
		g.aim_yaw=lerpf(-.64,atan2(-to.x,-to.z),smoothstep(0.,3.36,t))
		g.aim_el=lerpf(-.159,atan2(to.y,Vector2(to.x,to.z).length()),smoothstep(.28,4.97,t))
		if t>8.40 and t<19.12:
			var d=smoothstep(8.4,10.52,t)*(1.-smoothstep(16.3,19.12,t))
			g.aim_yaw-=.61*d
			g.aim_el=lerpf(g.aim_el,-.243,d)
		if t>22.3:
			g.aim_yaw+=.45*smoothstep(22.3,25.95,t)
			g.aim_el=lerpf(g.aim_el,-.217,smoothstep(22.3,25.95,t))
		g.aim_camera(DT)
		if frame==208 or frame==609:
			if u.cooldown>.01:errors+=1
			g.shoot(u,(aim-u.model.gun.global_position).normalized())
		if frame==297:
			g.sound.cannon(v.profile,57.,-.25,false)
		if frame==305:
			var p=u.to_global(Vector3(-1.48,.76,-.75))
			g.fx.blast(p,"hit")
			g.sound.contact(3,0.,-.92,true)
			u.part_hit(2,999.)
			u.hp-=204
			u.blink=.35
			g.under_fire=1.32
			g.shake=.74
			g.flash=.12
			g.event("左履带断裂   /   −204 HP",2,1.3)
		if frame==369:g.use_kit(1)
		if frame==426:
			g.sound.contact(3,0.,.39,true)
			u.condition.afflict(g,u,v,false,4)
			g.shake=.54
			g.feedback_time=0.
		if frame==494:g.use_kit(2)
		if frame==563:g.select_round(1)
		g.process_shells(DT)
		g.grade.set_shader_parameter("flash",g.flash*.71)
		g.grade.set_shader_parameter("damage",minf(1.,g.under_fire*.64))
		r.monitor(g,DT)
		g.sound.update(DT,absf(u.speed)/u.max_speed,false,0.)
		g.ui.queue_redraw()
		if frame%120==0:print("FRAME ",frame," ",u.profile," ",u.speed," ",v.hp)
		await RenderingServer.frame_post_draw
	for id in ["go","fire","left","repair","burn","out","loaded","hefire","reverse"]:
		if not id in heard:
			print("MISSING ",id)
			errors+=1
	print("CREW DEMO errors=",errors," shots=",g.fired," hits=",g.hits," heard=",heard.size())
	g.shutdown()
