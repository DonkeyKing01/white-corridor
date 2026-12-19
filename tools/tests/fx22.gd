extends SceneTree
## CPU-only, fixed-step renderer preparation. No campaign or user data.
## Run the same --script against a baseline and the project under test.
const FX := preload("res://effects.gd")
const SEED := 19450222
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,reason:String):
	if not ok:
		push_error(reason)
		failures+=1

func timing(us:PackedInt64Array):
	us.sort()
	var total:=0
	for n in us:total+=n
	return [total/us.size(),us[us.size()/2],us[ceili(us.size()*.95)-1],us[ceili(us.size()*.99)-1],us[-1]]

func digest(f,signature:int)->int:
	# Capture the full ordered simulation state, including delayed bursts,
	# visible depth keys, lamps, random stream and sleeping wrecks.
	var h=hash([signature,f._rng.state,f._sprites.visible_instance_count,f._visible])
	for b in f._live:
		h=hash([h,b.p,b.v,b.age,b.kind,b.opacity,b.width,b.duration,b.growth,b.aspect,b.seed])
	for flame in f._flames:
		h=hash([h,flame.p,flame.heat,flame.timer,flame.sequence,flame.sleeping])
	for lamp in f._lamps:
		h=hash([h,lamp.position,lamp.light_energy,lamp.visible])
	return h

func exercise(label:String,frames:int,dt:float):
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	camera.fov=57.
	var f=FX.new()
	root.add_child(f)
	f.set_process(false)
	f._rng.seed=SEED
	var dense=label=="burst"
	var endgame=label=="long"
	var ticks:=PackedInt64Array()
	var signature:=0
	var visible:=0
	var live:=0
	var peak:=0
	var peak_drawn:=0
	var busy_frames:=0
	var dense_frames:=0
	var sparse_sprites:=0
	var timings:=[PackedInt64Array(),PackedInt64Array(),PackedInt64Array()]
	var anchor=Vector3(0,1,-28)
	if dense:
		for j in 26:f.smoke(Vector3((j%7-3)*2.,0,-18.-4.*(j/7)))
	if endgame:
		for i in 12:
			f.fire(Vector3(9.*(i%4)-14.,0.,-43.-23.*(i/4)),1.,true)
			f.fire(Vector3(11.*i,0.,700.),1.,true)
	for i in frames:
		if dense:
			if i%37==0:f.cookoff(anchor)
			if i%7==0:f.scenery(anchor,Vector3.UP,Vector3(0,-.3,-1.),["wall","snow","ice","dirt","wreck"][(i/7)%5])
			if i%11==0:f.cannon(anchor,Vector3.FORWARD,.91)
			if i%13==0:f.contact(anchor,Vector3.BACK,Vector3.FORWARD,i%4)
			if i%19==0:f.smoke(anchor)
			if i%240==140:camera.rotation.y=PI
			if i%240==180:camera.rotation.y=0.
			if i%240==195:camera.fov=8.5
			if i%240==234:camera.fov=57.
		elif endgame:
			if i<800 and i%36==0:
				var p=Vector3((i%19)-9,1.,-13.-i%79)
				f.fire(p,1.05,true)
				f.blast(p,"kill")
			if i%720==335:camera.rotation.y=PI
			if i%720==402:camera.rotation.y=0.
		else:
			if i%12==0:f.puff(anchor,true)
			if i%16==0:f.puff(anchor)
		var t=Time.get_ticks_usec()
		f._process(dt)
		var elapsed=Time.get_ticks_usec()-t
		var drawn=f._sprites.visible_instance_count
		if i>=30:
			ticks.append(elapsed)
			if drawn>0:busy_frames+=1
			if drawn>=128:dense_frames+=1
			else:sparse_sprites+=drawn
			timings[0 if drawn==0 else (1 if drawn<128 else 2)].append(elapsed)
			visible+=drawn
			live+=f._live.size()
			peak=maxi(peak,f._live.size())
			peak_drawn=maxi(peak_drawn,drawn)
		check(drawn>=0 and drawn<=f._live.size() and f._live.size()+f._spare.size()<=FX.CAPACITY,"particle budget")
		if i%71==0 or i==frames-1:signature=digest(f,signature)
	var by_count:=[]
	for group in timings:by_count.append(timing(group) if group.size()>0 else [])
	print("FX22 ",JSON.stringify({"name":label,"frames":ticks.size(),"active":busy_frames,
		"dense_frames":dense_frames,"sparse_sprites":sparse_sprites,
		"total_us_mean_p50_p95_p99_max":timing(ticks),"visible_bands":by_count,"live":live,
		"drawn":visible,"peak_live":peak,"peak_drawn":peak_drawn,"state":signature}))
	if endgame and frames>=3500:
		check(f._flames.is_empty() and f._live.is_empty() and f._sprites.visible_instance_count==0,"wreck retirement")
		for lamp in f._lamps:check(not lamp.visible,"lingering lamp")
	f.free()
	camera.free()

func transitions():
	# Explicit boundary cases. Headless Godot has no MultiMesh readback,
	# so inspect the CPU upload array before the graphics server receives it.
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	camera.fov=57.
	var f=FX.new()
	root.add_child(f)
	f.set_process(false)
	f._rng.seed=SEED
	var zero:=Vector3.ZERO
	for count in [127,128,129]:
		while f._live.size()<count:
			var point:=Vector3(.25,.5,-4.-.1*f._live.size())
			f._emit(4,point,zero,zero,0.,2.,1.,2.,.9,.75)
		f._process(.01)
		check(f._sprites.visible_instance_count==count,"submit threshold")
		if count>=128 and "_packed" in f:
			for i in count:
				var b=f._live[count-1-i]
				var phase:float=b.age/b.duration
				var width:float=b.width+b.growth*phase
				var angle:float=(b.seed-.5)*3.19*(1.+phase)
				var expected:=PackedFloat32Array([width,0.,0.,b.p.x,angle,width*b.aspect,0.,b.p.y,
					0.,0.,1.,b.p.z,4.,phase,b.seed,b.opacity])
				check(f._packed.slice(16*i,16*i+16)==expected,"ordered transform and custom channels")
	camera.rotation.y=PI
	f._process(.01)
	check(f._sprites.visible_instance_count==0,"turn away")
	camera.rotation.y=0.
	camera.fov=8.
	for i in 6:f._emit(4,Vector3.FORWARD,zero,zero,0.,2.,8.,0.)
	f._process(.5)
	check(f._sprites.visible_instance_count==4,"opaque layers")
	f._process(2.)
	check(f._sprites.visible_instance_count==0 and f._live.is_empty(),"empty after sparse submission")
	f.free()
	camera.free()

func run():
	var brief="--quick" in OS.get_cmdline_user_args()
	exercise("quiet",360 if brief else 1800,1./60.)
	exercise("burst",150 if brief else 720,1./60.)
	exercise("long",200 if brief else 3600,1./20.)
	transitions()
	FX._grain=null
	print("FX22 failures=",failures)
	quit(1 if failures else 0)
