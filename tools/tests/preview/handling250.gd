extends SceneTree
var g
var errors=0
var trials=0
var log_ids=[]
const F=preload("res://fleet.gd")
func _initialize():run.call_deferred()
func check(ok,label):
	trials+=1
	if not ok:
		errors+=1
		printerr("FAIL ",label)
func get_time(u,hz):
	u.reset_inertia()
	u.speed=0.
	var demand=minf(20./3.6,u.max_speed*.90)
	var frames=0
	while u.speed<demand and frames<hz*22:
		u.transmission(1./hz,1.,0.,false,1.,1.,1.)
		frames+=1
	return float(frames)/hz
func advance(t):
	var r=g.sound.crew
	for i in roundi(t*60.):
		r.monitor(g,1./60.)
		g.sound.update(1./60.,0.,false,0.)
func run():
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://wc_handling250.cfg"
	g.checkpoint_file="user://wc_handling250_cp.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.hangar.enter("garage")
	g.hangar.filter_pick(1,0)
	g.hangar.name_field.text="试驾"
	g.hangar.act("solo")
	var u=g.hero
	var r=g.sound.crew
	var row=[]
	for id in 57:
		u.configure(id)
		var cfg=F.drive_config(id)
		var a=get_time(u,30)
		var b=get_time(u,120)
		check(absf(a-b)<.055 and a>0. and a<12.,"time step "+str(id))
		for i in 900:u.transmission(1./30.,1.,0.,false,1.,1.,1.)
		check(absf(u.speed-u.max_speed)<.01,"top speed "+str(id))
		u.speed=0.
		u.reset_inertia()
		for i in 15:u.transmission(1./30.,1.,0.,false,1.,1.,1.)
		var run=u.speed
		u.speed=0.
		u.reset_inertia()
		u.incline=.14
		for i in 15:u.transmission(1./30.,1.,0.,false,1.,.69,.63)
		check(u.speed<run*.6,"driver and terrain "+str(id))
		u.transmission(.04,1.,0.,false,1.,1.,0.)
		check(u.speed==0. and u.pedal==0.,"broken track "+str(id))
		u.speed=7.
		var stopping=0
		while u.speed>0. and stopping<100:
			u.transmission(1./30.,-1.,0.,false,1.,1.,1.)
			stopping+=1
		check(u.speed==0. and stopping<80,"brake before reverse "+str(id))
		for i in 270:u.transmission(1./30.,-1.,0.,false,1.,1.,1.)
		check(absf(u.speed+u.reverse_speed)<.05,"reverse speed "+str(id))
		var target=F.ARC if u.fixed else PI*.75
		var y=0.
		u.reset_inertia()
		var max_sweep=0.
		var smooth=true
		for i in 900:
			var next=u.slew_step(y,target,u.traverse_cap,1./60.)
			if next<y-.00001 or next>target+.00001:smooth=false
			max_sweep=maxf(max_sweep,(next-y)*60.)
			y=next
		check(smooth and absf(y-target)<.0002 and max_sweep<=u.traverse_cap+.0003,"slew "+str(id))
		check(u.slew_step(.09,-.25,0.,.04)==.09,"jammed "+str(id))
		if id>=22:
			var d=F.Catalog.get_row(id)
			row.append([d.short,d.mass,d.engine,cfg.accel,b,cfg.slew,u.fixed])
			if id in [22,29,36,42,43,50]:print("PERF ",row[-1])
	for role in 5:
		check(F.traverse_rate(23.,role,false)>F.traverse_rate(50.,role,false) and F.traverse_rate(50.,role,false)>F.traverse_rate(90.,role,false),"weight "+str(role))
	var args=OS.get_cmdline_user_args()
	if args.size()>1:
		var out=FileAccess.open(args[0].path_join("drive_test.json"),FileAccess.WRITE)
		out.store_string(JSON.stringify(row))
		out.close()
	check(r.voices.size()==63 and r.sounds.size()==16,"voice and effects bank")
	for clip in r.voices.values():check(clip!=null and clip.get_length()>.2 and clip.get_length()<4.,"audio duration")
	for clip in r.sounds.values():check(clip!=null and clip.get_length()>.1,"effect")
	u.configure(29)
	u.restore_at(g.field.pos(0.,510.),0.,g.field)
	r.reset()
	r.configure(80,true)
	r.spoken.connect(func(id):log_ids.append(id))
	advance(2.6)
	u.speed=3.
	advance(1.5)
	u.speed=-1.2
	advance(1.95)
	u.speed=0.
	advance(2.)
	g.sound.cannon(29,0.,0.,true,0)
	advance(.35)
	r.confirmation(3,false)
	advance(2.7)
	u.part_hit(3,300.)
	advance(.15)
	check(r.current=="right","broken right")
	u.condition.afflict(g,u,null,false,4)
	advance(.05)
	check(r.current=="burn","emergency preemption")
	g.use_kit(2)
	g.use_kit(1)
	advance(5.4)
	u.condition.afflict(g,u,null,false,2)
	advance(2.1)
	g.use_kit(0)
	advance(2.)
	for id in ["ready","go","reverse","fire","penetrated","right","burn","out","repair","injured2","medic"]:check(id in log_ids,"line "+id)
	# If a fire starts within the firing sound, the alarm wins.
	# Never announce a stale shot after extinguishing.
	var prior=log_ids.size()
	g.sound.cannon(29,0.,0.,true,1)
	u.condition.afflict(g,u,null,false,4)
	advance(.46)
	check(r.current=="burn" and log_ids.size()==prior+1,"emergency replaces simultaneous fire call")
	advance(2.9)
	check("hefire" not in log_ids.slice(prior),"no stale shot after warning")
	u.condition.extinguish()
	advance(1.7)
	var n=log_ids.size()
	for i in 90:r.say("spot",4,8.,1.)
	advance(2.)
	check(log_ids.size()==n+1,"duplicate messages")
	r.configure(0,true)
	r.say("rack",9)
	advance(.17)
	check(not r.radio.playing and r.caption!="","silent subtitles")
	var left=r.remaining
	g.mode="pause"
	advance(.3)
	check(r.remaining==left,"pause")
	g.mode="play"
	r.configure(80,true)
	g.sound.clear_pending()
	check(r.pending.is_empty() and r.caption=="" and r.seat==null and not r.radio.playing,"new battle")
	print("HEARD ",log_ids)
	print("HANDLING250 checks ",trials," errors=",errors)
	g.shutdown()
