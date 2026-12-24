extends Node3D
## Short-lived presentation in game space. All emissions use the simulation clock.
const LABELS={"sand":"沙地","grass":"草地","earth":"红土","beach":"沙滩","snow":"雪地","dirt":"路面","ice":"冰面","wall":"障碍物","wreck":"残骸","air":"落点未确认","water":"水面"}
var marks
var mesh=QuadMesh.new()
var tracer_mode=0
var spare=[]
var notice=""
var remaining=0.
var near_count=0
var pass_cd=0.
var click_pulse=0.
var side_pulse=0.
var pressure=0.
var grade_timer=0.

func _ready():
	var m=ShaderMaterial.new()
	m.shader=preload("res://fx/streak.gdshader")
	mesh.material=m
	marks=load("res://ground_marks.gd").new()
	add_child(marks)
	marks._register(get_parent().field)

func set_tracer_mode(mode:int):
	tracer_mode=mode
	for child in get_children():
		if child is MeshInstance3D and not spare.has(child):child.visible=mode!=2
	mesh.material.set_shader_parameter("tracer_mode",mode)

func pose_tracer(obj:MeshInstance3D,head:Vector3,step:Vector3):
	obj.position=head
	if tracer_mode!=2:obj.set_instance_shader_parameter("trail_delta",step.limit_length(1.65))

func take():
	var obj
	if spare.is_empty():
		obj=MeshInstance3D.new()
		obj.mesh=mesh
		obj.extra_cull_margin=4.
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(obj)
	else:
		obj=spare.pop_back()
	obj.visible=tracer_mode!=2
	return obj

func store_tracer(obj):
	if spare.size()>=32:
		obj.queue_free()
		return
	obj.visible=false
	spare.append(obj)

func advance(dt):
	remaining=maxf(0.,remaining-dt)
	pass_cd=maxf(0.,pass_cd-dt)
	click_pulse=maxf(0.,click_pulse-dt)
	grade_timer=maxf(0.,grade_timer-dt)
	pressure*=exp(-dt*5.8)
	side_pulse*=exp(-dt*7.5)

func note(kind:String,meters:float):
	notice=LABELS[kind]
	if meters>=0.:notice+="    /    %d m"%roundi(meters)
	remaining=1.45

func passage(g,b,point:Vector3):
	if b.passed or not b.owner.enemy:return
	var ear:Vector3=g.hero.position+Vector3.UP*1.75
	var step:Vector3=point-b.last
	if step.length_squared()<.000001:return
	# Trigger precisely once when the closest point falls inside this step.
	var t:float=(ear-b.last).dot(step)/step.length_squared()
	if t<0. or t>1.:return
	b.passed=true
	var offset:Vector3=b.last+step*t-ear
	var dist=offset.length()
	if dist>8. or pass_cd>0.:return
	var weight=1.-smoothstep(1.,8.5,dist)
	var side=clampf(offset.dot(g.camera.global_basis.x)/maxf(1.,dist),-1.,1.)
	g.sound.pass_by(side,weight)
	g.shake=maxf(g.shake,.11+.39*weight)
	pressure=maxf(pressure,.19+.36*weight)
	side_pulse=side*weight
	pass_cd=.09
	near_count+=1

func ground_kind(g,p:Vector3)->String:
	if g.arena_loaded>=4:return "dirt"
	if g.east_loaded and absf(p.z-g.field.river_z(p.x))<17. and p.y< -1.8:return "ice"
	if g.valley_loaded:return "dirt" if g.field.lane_distance(p.x,p.z)<4. else "snow"
	var d=minf(absf(p.x-g.field.road(p.z)),minf(absf(p.z+47.-p.x*.074)*1.22,absf(p.z-55.+p.x*.24)*1.35))
	return "dirt" if d<3.5 else "snow"

func terrain_normal(field,p:Vector3)->Vector3:
	return Vector3(field.h(p.x-.27,p.z)-field.h(p.x+.27,p.z),.54,
		field.h(p.x,p.z-.27)-field.h(p.x,p.z+.27)).normalized()

func obstacle_normal(box:AABB,p:Vector3)->Vector3:
	var rel=(p-box.get_center())/box.size
	var axis=rel.abs().max_axis_index()
	var n=Vector3.ZERO
	n[axis]=1. if rel[axis]>=0. else -1.
	return n

func scenery(g,b,pair):
	var p:Vector3=pair[0]
	var dist=p.distance_to(g.hero.position)
	var kind:String
	var normal:Vector3
	if pair[1]!=null:
		kind="wreck"
		normal=pair[2][1]
		pair[1].model.mark_contact(p,normal,pair[2][2],1)
	elif pair[3]!=null:
		kind="wall"
		normal=obstacle_normal(pair[3],p)
	elif g.field.has_method("wet") and g.field.wet(p.x,p.z):
		g.fx.splash(Vector3(p.x,.05,p.z),1.25 if g.FleetData.HIT[b.get("profile",b.owner.profile)]>.8 else .8)
		g.sound.scenery("snow",dist,g.pan(p))
		if dist<14.:g.shake=maxf(g.shake,.3*(1.-dist/14.))
		if b.credited:note("water",p.distance_to(b.origin))
		return
	else:
		kind=ground_kind(g,p)
		normal=terrain_normal(g.field,p)
	g.fx.scenery(p,normal,b.vel.normalized(),kind)
	g.sound.scenery(kind,dist,g.pan(p))
	if kind!="wreck" and dist<425.:marks.stamp(p,normal,kind,g.field)
	if dist<11.:
		var level=1.-smoothstep(0.,11.,dist)
		g.shake=maxf(g.shake,.15+.55*level)
		pressure=maxf(pressure,.6*level)
	if b.credited:
		if kind=="dirt" and g.arena_loaded>=4 and g.field.lane_distance(p.x,p.z)>4.:
			if g.arena_loaded==4:kind="sand"
			elif g.arena_loaded==5:kind="beach" if p.x<g.field.shore(p.z)+44. else "earth"
			else:kind="grass"
		note(kind,p.distance_to(b.origin))
