extends SceneTree
## Headless replay: identical fixed-step camera, fires and stamp churn every run.
const FX=preload("res://effects.gd")
const Marks=preload("res://ground_marks.gd")
const DT=1./60.
var fx=FX.new()
var cam=Camera3D.new()
var failures=0

class Terrain extends Node3D:
	func h(x:float,z:float)->float:
		return x*.01-z*.03

func _initialize():
	run.call_deferred()

func check(ok:bool,detail:String):
	if ok:return
	failures+=1
	push_error(detail)

func tick(frames:int):
	for frame in frames:fx._process(DT)

func sample(label:String):
	tick(510)
	var times=PackedInt64Array()
	for frame in 360:
		var start=Time.get_ticks_usec()
		fx._process(DT)
		times.append(Time.get_ticks_usec()-start)
	times.sort()
	var lit=0
	for light in fx.get_children():
		if light is OmniLight3D and light.visible:lit+=1
	print(label," median_us=",times[180]," p95_us=",times[342]," p99_us=",times[356],
		" live=",fx._live.size()," visible=",fx._sprites.visible_instance_count,
		" lamps=",fx.get_child_count()-1," on=",lit)
	check(fx._live.size()+fx._spare.size()<=FX.CAPACITY,"particle budget")
	check(fx._sprites.visible_instance_count<=fx._live.size(),"visible count")
	check(lit<=FX.BURN_LIGHTS,"persistent light budget")
	if label in ["24 behind plus seven distant","all out of range","distant scenery"]:
		check(lit==0 and fx._live.is_empty(),"hidden sources kept running")

func run():
	root.add_child(cam)
	cam.current=true
	cam.fov=57.
	root.add_child(fx)
	fx.set_process(false)
	fx._rng.seed=191201
	for i in 7:
		fx.fire(Vector3(i*13.-39.,0.,-700.),1.38)
	print("first frame live=",fx._live.size())
	sample("distant scenery")
	for i in 24:
		fx.fire(Vector3((i%6)*9.-23.,0.,55.+(i/6)*42.))
	sample("24 behind plus seven distant")
	cam.rotation.y=PI
	var turn=Time.get_ticks_usec()
	tick(1)
	print("turn us=",Time.get_ticks_usec()-turn," visible=",fx._sprites.visible_instance_count)
	check(fx._sprites.visible_instance_count>=24,"smoke lost on camera turn")
	tick(2)
	sample("turned to face fires")
	check(fx._sprites.visible_instance_count>=24,"missing persistent fires")
	cam.position=Vector3(0.,0.,33.)
	sample("near and mid distance")
	cam.rotation.y=0.
	cam.position=Vector3(0.,0.,-402.)
	sample("returned to scenery")
	check(fx._sprites.visible_instance_count>=7,"distant scenery did not resume")
	cam.position=Vector3(0.,0.,-1000.)
	sample("all out of range")
	for round_id in 50:
		for i in 25:
			fx._light_burst(cam.position+Vector3.FORWARD*10.,4.,8.,.18)
		check(fx._bursts.size()==FX.FLASH_LIGHTS,"flash budget")
		tick(6)
		check(fx._bursts[0].lamp.visible and fx._bursts[0].lamp.light_energy<8.,"flash fade")
		tick(6)
		for f in fx._bursts:check(not f.lamp.visible,"expired light stayed on")
	check(fx.get_child_count()<=1+FX.FLASH_LIGHTS+FX.BURN_LIGHTS,"light nodes grew")
	var terrain=Terrain.new()
	root.add_child(terrain)
	var marks=Marks.new()
	root.add_child(marks)
	var tags=["snow","dirt","ice","wall"]
	var start=Time.get_ticks_usec()
	for n in 5000:
		var tag=tags[(n/200)%4]
		marks.stamp(Vector3(n%49,0.,n%139),Vector3.LEFT if tag=="wall" else Vector3.UP,tag,terrain)
	print("5000 stamps us=",Time.get_ticks_usec()-start," slots=",marks.get_child_count())
	check(marks._pool.size()==Marks.CAPACITY and marks.get_child_count()==Marks.CAPACITY,"decal capacity")
	marks.free()
	terrain.free()
	fx.free()
	cam.free()
	print("LONG_FX failures=",failures)
	quit(1 if failures else 0)
