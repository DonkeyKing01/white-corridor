extends Node3D

const Vehicle=preload("res://vehicle.gd")
const Fleet=preload("res://fleet.gd")
const Contact=preload("res://contact.gd")
static var contact_cache={}
var shape
var sheet={}
var condition=preload("res://condition.gd").new()
var focus=0.

func effective_scout()->float:
	return scout_range*(.68 if condition.injured_at(2) else 1.)

func aim_seconds()->float:
	return sheet.aim*(1.55 if condition.injured_at(3) else 1.)
var profile=0
var fixed=false
var symmetric=false
var remote_driver=false
var outside_arc=false
var following=false
var swing=0.
var assisting=false
var max_speed=0.
var reverse_speed=0.
var hull_yaw_rate=0.
var moving_turn=1.
var acceleration=2.6
var spool_time=.22
var pedal=0.
var braking=6.6
var incline=0.
var traverse_cap=0.
var traverse_rate=0.
var spinup=.2
var surface_grip=1.
# Horizontal footprint and chase camera scale, in game space.
const PROFILE_SIZES={
	Fleet.MAUS:Vector3(1.28,1.36,1.32),
	Fleet.MINI:Vector3(.68,.59,.77),
	Fleet.KV2:Vector3(1.08,1.13,1.17),
}
var hull_width=1.
var hull_length=1.
var framing=1.
var response=1.
var model=Vehicle.new()
var enemy=false
var ally=false
var order="guard"
var destination=Vector3.ZERO
var role=""
var target
var think_timer=0.
var patrol=Vector3.ZERO
var engaged=false
var leash=75.
var last_known=Vector3.ZERO
var signal_time=0.
var squad=0
var code=0
var max_hp:float=Fleet.HP[0]
var hp:float=max_hp
var speed=0.
var yaw=0.
var turn=0.
var roll=0.
var nod=0.
var cooldown=0.
# Stages are derived from four independent numeric pools during play.
var part_hp:Array=[0.,0.,0.,0.]
var recover_left:Array=[0.,0.,0.,0.]
var wear:Array=[0,0,0,0]:
	set(levels):
		for i in 4:
			var stage=clampi(levels[i],0,3)
			wear[i]=stage
			part_hp[i]=roundf(part_cap(i)*[1.,.73,.32,0.][stage])
			recover_left[i]=downtime(i) if stage==3 else 0.
var damage:String:
	get:
		if wear[0]>0:return "crew"
		if wear[1]>0:return "ring"
		return "drive" if wear[2]+wear[3]>0 else ""
	set(value):
		var legacy=[0,0,0,0]
		if value=="crew":legacy[0]=2
		if value=="ring":legacy[1]=2
		if value=="drive":legacy[2]=2
		wear=legacy
var danger_left=0.
var danger_source=null
var danger_player=false
var danger_handled=false
var suppress=0.
var trauma=0
var auto_save=false
var recoil_age=9.
var recoil_strength=1.
var bloom=0.
var reload_cue=false
const WINDOW=5.5
const RESPONSE=1.25

func part_cap(part:int)->float:
	return Fleet.PARTS[profile][mini(part,2)]

func downtime(part:int)->float:
	return Fleet.DAMAGE_RESPONSE[profile][3]*[1.,.85,.78,.78][part]

func heal(fraction:float):
	hp=minf(max_hp,hp+max_hp*fraction)

func set_part(part:int,points:float):
	var cap=part_cap(part)
	part_hp[part]=clampf(points,0.,cap)
	var left=part_hp[part]
	wear[part]=0 if left>=cap else (1 if left>cap*.5 else (2 if left>0. else 3))
	recover_left[part]=downtime(part) if left<=0. else 0.
	if part>=2 and left<=0.:
		speed=0.
		turn=0.

func load_parts(vals:Array,timers:Array):
	for i in 4:
		set_part(i,vals[i])
		if wear[i]==3:recover_left[i]=clampf(timers[i],.001,downtime(i))

func part_hit(part:int,loss:float):
	# Repeated hits cannot restart the lockout on an already failed part.
	if wear[part]==3:return
	var before=cycle_scale()
	set_part(part,part_hp[part]-loss)
	if part==0:cooldown*=cycle_scale()/before

func recover_parts(dt:float):
	for i in 4:
		if recover_left[i]<=0.:continue
		recover_left[i]=maxf(0.,recover_left[i]-dt)
		if recover_left[i]<=0.:set_part(i,roundf(part_cap(i)*.32))

func cycle_scale()->float:
	# Keep the reload fraction unchanged when a lockout ends at stage 2.
	return 1.+Fleet.DAMAGE_RESPONSE[profile][0]*mini(2,wear[0])+(.38 if condition.injured_at(1) else 0.)+(.45 if condition.rack else 0.)

func slew_scale()->float:
	return 0. if wear[1]==3 else 1.-Fleet.DAMAGE_RESPONSE[profile][1]*wear[1]

func grip_scale()->float:
	var worse=maxi(wear[2],wear[3])
	if worse==3:return 0.
	return (1.-Fleet.DAMAGE_RESPONSE[profile][2]*(worse+.4*mini(wear[2],wear[3])))*(.63 if condition.injured_at(0) else 1.)

func aim_spread()->float:
	return sheet.spread*.01*(1.+(1.-focus)*1.9)+absf(speed)*.00072+absf(turn)*.007+.003*bloom

var bump_age=1.
var push=Vector2.ZERO

func bump(direction:Vector3,result:int):
	var local=basis.inverse()*direction.normalized()
	var weight=[.009,.017,.026,.039][result]/Fleet.IMPULSE[profile]
	push=Vector2(local.z,-local.x)*weight
	bump_age=0.

func kick():
	focus=0.
	recoil_age=0.
	recoil_strength=Fleet.IMPULSE[profile]
	bloom=1.55*recoil_strength
	recoil=recoil_strength
	reload_cue=false

func ready_gear():
	var old=cycle_scale()
	wear=[0,0,0,0]
	cooldown*=cycle_scale()/old

func clear_alarm():
	danger_left=0.
	suppress=0.
	danger_source=null
	danger_player=false

var stagger=0.
var active=false
var spotted=0.
var spot_left=0.
var observed=false
var scout_range=0.
var concealed=false
var revealed=false
var last_seen=Vector3.ZERO
var ready_time=0.
var next_move=0.
var goal=Vector3.ZERO
var station=Vector3.ZERO
var route=PackedVector3Array()
var waypoint=0
var last_print=Vector3.ZERO
var last_fx=0.
var recoil=0.
var stuck=0.
var alive=true
var attack_count=0
var watching=false
var brain=0.
var line=true
var distance=0.
var azimuth=0.
var deviation=0.
var origin=Vector3.ZERO
var compass=0.
var blink=0.
var hit_hold=0.
var blocked=false
var back_out=0.
var fence_cd=0.

func make(p:Vector3,ang:float,is_enemy:bool,number:int,group:int):
	enemy=is_enemy
	code=number
	squad=group
	position=p
	origin=p
	station=p
	last_print=p
	yaw=ang
	add_child(model)
	model.build(is_enemy,number,profile)
	configure(profile)
	rotation.y=yaw
	active=not enemy
	brain=randf()*.14

func configure(id:int):
	profile=id
	sheet=Fleet.sheet(id)
	scout_range=Fleet.scout_radius(id)
	condition.reset()
	focus=0.
	revealed=false
	observed=false
	spot_left=0.
	spotted=0.
	concealed=false
	max_hp=Fleet.HP[id]
	hp=max_hp
	wear=[0,0,0,0]
	fixed=id in Fleet.FIXED
	outside_arc=false
	following=false
	assisting=false
	swing=0.
	var drive=Fleet.drive_config(id)
	max_speed=drive.top/3.6
	reverse_speed=drive.back/3.6
	hull_yaw_rate=deg_to_rad(drive.yaw)
	moving_turn=drive.moving
	acceleration=drive.accel
	braking=drive.braking
	spool_time=drive.ramp
	traverse_cap=deg_to_rad(drive.slew)
	spinup=drive.spinup
	reset_inertia()
	var size:Vector3=PROFILE_SIZES.get(id,Vector3.ONE)
	if id>=Fleet.GUEST:size=Vehicle.Atelier.size_for(id)
	hull_width=size.x
	hull_length=size.y
	framing=size.z
	response=drive.response
	if not contact_cache.has(id):contact_cache[id]=Contact.new(id)
	shape=contact_cache[id]
	model.set_profile(id)

func forward():
	return Vector3.FORWARD.rotated(Vector3.UP,yaw)

func die():
	condition.reset()
	alive=false
	model.visible=true
	revealed=false
	observed=false
	spot_left=0.
	spotted=0.
	concealed=false
	model.rotation=Vector3.ZERO
	hp=0.
	speed=0.
	model.wreck()
	if not fixed:model.turret.rotation.y+=randf_range(-.26,.26)

# The ground mesh is static. Keep exactly one sample per unit, valid only at
# the same coordinates and heading. Body springs still advance on every tick.
var _terrain_id:=0
var _terrain_xz:=Vector2.INF
var _terrain_heading:=INF
var _terrain_pitch:=0.
var _terrain_bank:=0.
var _terrain_height:=0.

func ground(field,dt:float,instant=false):
	var p=position
	var xz=Vector2(p.x,p.z)
	var id:int=field.get_instance_id()
	if instant or _terrain_id!=id or xz!=_terrain_xz or yaw!=_terrain_heading:
		_terrain_id=id
		_terrain_xz=xz
		_terrain_heading=yaw
		var f=forward()
		var r=f.cross(Vector3.UP)
		var a=p+f*2.12
		var b=p-f*2.12
		var c=p+r*1.24
		var d=p-r*1.24
		_terrain_pitch=atan2(field.h(a.x,a.z)-field.h(b.x,b.z),4.24)
		_terrain_bank=atan2(field.h(c.x,c.z)-field.h(d.x,d.z),2.48)
		_terrain_height=field.h(p.x,p.z)-.016
	var rate=1. if instant else 1.-exp(-dt*9.)
	incline=_terrain_pitch
	position.y=_terrain_height
	basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,lerpf(rotation.x,_terrain_pitch+nod+recoil*.04,rate))*Basis(Vector3.BACK,lerpf(rotation.z,_terrain_bank+roll,rate))
	if bump_age<.82:
		bump_age+=dt
		var spring=sin(23.*bump_age)*exp(-6.6*bump_age) if bump_age<.82 else 0.
		model.rotation=Vector3(push.x,0.,push.y)*spring
	if recoil_age<1.:
		recoil_age+=dt
		var age=recoil_age/Fleet.SETTLE[profile]
		recoil=recoil_strength*exp(-age*2.55)*cos(age*3.4)
		model.gun.position=model.gun_home+model.gun.basis.z*recoil_strength*.30*(1.-exp(-age*24.))*exp(-1.6*age)
		if recoil_age>=1.:
			recoil=0.
			model.gun.position=model.gun_home
	nod=move_toward(nod,0.,.12*dt)

func aim(target:Vector3,dt:float)->float:
	var turret=model.turret
	var gun=model.gun
	var p=turret.to_local(target)-model.gun_home if fixed else to_local(target)-turret.position
	var want=atan2(-p.x,-p.z)
	var speed_r=traverse_cap*slew_scale()
	if not remote_driver and (enemy or (symmetric and ally)):speed_r*=28./41.
	var joint=gun if fixed else turret
	var before=joint.rotation.y
	if fixed:
		# Start beyond a stop, then continue partway toward center so the
		# controller never toggles back and forth near a sector boundary.
		swing=want
		outside_arc=absf(want)>Fleet.ARC+.001
		if outside_arc:following=true
		elif absf(want)<Fleet.ARC*.48:following=false
		want=clampf(want,-Fleet.ARC,Fleet.ARC)
	joint.rotation.y=slew_step(before,want,speed_r,dt)
	var q=turret.to_local(target)-gun.position
	var elev=clampf(atan2(q.y,Vector2(q.x,q.z).length()),-.28,.37)
	var prev=gun.rotation.x
	gun.rotation.x=move_toward(gun.rotation.x,elev,dt*.39*slew_scale())
	var movement=absf(angle_difference(before,joint.rotation.y))+absf(gun.rotation.x-prev)
	if movement>.065*dt or absf(speed)>.5 or absf(turn)>.06:
		focus=maxf(0.,focus-movement*2.4-dt*.52)
	else:focus=minf(1.,focus+dt/aim_seconds())
	if remote_driver or (not enemy and not ally):
		var sweep=minf(1.,movement/maxf(.0001,dt))
		bloom=lerpf(bloom,sweep,1.-exp(-dt/(.078 if sweep>bloom else Fleet.SETTLE[profile])))
	azimuth=wrapf(yaw+joint.rotation.y,-PI,PI)
	deviation=(-gun.global_basis.z).angle_to(target-gun.global_position)
	return deviation

func reset_inertia():
	pedal=0.
	traverse_rate=0.
	incline=0.
	surface_grip=1.

func slew_step(before:float,want:float,cap:float,dt:float)->float:
	# Brake for the remaining angle. Tiny corrections converge without hunting.
	var error=angle_difference(before,want)
	if cap<=0. or absf(error)<.00008:
		traverse_rate=0.
		return before if cap<=0. else want
	var rise=cap/spinup
	var demand=signf(error)*minf(cap,sqrt(2.*rise*absf(error)))
	traverse_rate=clampf(move_toward(traverse_rate,demand,rise*dt),-cap,cap)
	var delta=traverse_rate*dt
	if delta*error>0. and absf(delta)>=absf(error):
		traverse_rate=0.
		return want
	return clampf(before+delta,-Fleet.ARC,Fleet.ARC) if fixed else wrapf(before+delta,-PI,PI)

func transmission(dt:float,gas:float,steer:float,brake:bool,pace:float,road:float,condition_grip:float):
	surface_grip=road
	if condition_grip<=0.:
		speed=0.
		pedal=0.
		return
	var input=clampf(gas,-1.,1.)
	var opposing=input*speed<0.
	var target=input*(max_speed if input>0. else reverse_speed)*road*condition_grip*pace
	var downhill=clampf(sin(incline)*signf(speed),-.28,.28)
	if brake or opposing:
		# Reversing first brakes to rest. Braking is separate from engine power.
		pedal=0.
		speed=move_toward(speed,0.,dt*braking*(1. if brake else .79)*sqrt(road))
	elif absf(input)<.001 or absf(target)<=absf(speed):
		pedal=move_toward(pedal,0.,dt*4.5)
		var drag=1.46+absf(speed)*.082+downhill*2.4+(1.-road)*2.15
		speed=move_toward(speed,target,dt*drag)
	else:
		var old_pedal=pedal
		pedal=move_toward(pedal,absf(input),dt/spool_time)
		var torque=.23+.77*(pedal+old_pedal)*.5
		var fraction=clampf(absf(speed)/maxf(.01,absf(target)),0.,1.)
		var pull=acceleration*(1.-.79*fraction*fraction)*torque
		pull*=clampf(1.-sin(incline)*signf(input)*1.8,.55,1.23)
		pull*=condition_grip*sqrt(road)*(1.-.16*minf(absf(steer),1.))
		if input<0.:pull*=.84
		speed=move_toward(speed,target,dt*pull)

func tick(dt:float,throttle:float,steer:float,brake:bool,game):
	var offroad=game.field.lane_distance(position.x,position.z)>4.1 if game.large else absf(position.x-game.field.road(position.z))>4.1
	var terrain_grip=.69
	if offroad and game.arena_loaded>=4:
		terrain_grip=.78 if game.arena_loaded==4 else (.65 if game.arena_loaded==5 else .83)
	var grip=(terrain_grip if offroad else 1.)*grip_scale()
	var old=speed
	var pace=1. if remote_driver else .83 if symmetric and (enemy or ally) else ((.66 if game.large else .57) if enemy else 1.)
	var traction=grip_scale()
	transmission(dt,throttle,steer,brake,pace,terrain_grip if offroad else 1.,traction)
	if absf(old)>.2:nod=clampf(nod+(speed-old)*.014,-.032,.026)
	assisting=false
	if fixed and following and grip>0. and wear[1]<3 and absf(steer)<.001 and absf(throttle)<.001 and absf(speed)<.4:
		var allowed=true if remote_driver else line and is_instance_valid(self.target) and self.target.alive if enemy or ally else not (game.scanning or game.show_map or game.service>0.)
		if allowed:
			assisting=true
			steer=clampf((swing-signf(swing)*Fleet.ARC*.37)*3.5-turn*.46,-1.,1.)
	# Driver keys specify the path of travel. AI navigation and the fixed-gun
	# assist already supply a signed hull yaw and must not be flipped.
	if speed<0. and not assisting and (self==game.hero or remote_driver):
		steer=-steer
	var omega=steer*hull_yaw_rate*lerpf(1.,moving_turn,clampf(absf(speed)/max_speed,0.,1.))*sqrt(grip)
	# A slow belt makes the vehicle pull sideways. Bias reverses when backing up.
	var pull=(wear[2]-wear[3])*.046*clampf(speed/4.5,-1.,1.)
	if grip==0.:
		turn=0.
		speed=0.
	else:turn=move_toward(turn,omega+pull,dt*2.6*response*sqrt(traction))
	roll=speed*turn*.004
	yaw=wrapf(yaw+turn*dt,-PI,PI)
	var move=forward()*speed*dt
	var q=game.try_move(self,position+move)
	if not alive:return
	blocked=q.distance_squared_to(position)<move.length_squared()*.12 and absf(speed)>.29
	if blocked:
		stuck+=dt
		speed*=.75
	else:
		stuck=maxf(0.,stuck-dt*.48)
	position=q
	fence_cd=maxf(0.,fence_cd-dt)
	if absf(speed)>.1 or absf(turn)>.12:
		var broken=false
		for offset in [-1.55,0.,1.55]:
			if game.field.crush(position+forward()*offset):broken=true
		if broken and fence_cd<=0.:
			fence_cd=.27
			game.sound.play("debris",-minf(23.,distance*.21),.7,game.pan(position))
			if not enemy:game.shake=maxf(game.shake,.23)
	ground(game.field,dt)
	model.animate_drive(speed-turn*1.3,speed+turn*1.3,dt)
	if distance<78. and position.distance_squared_to(last_print)>.057:
		game.field.stamp(position,basis)
		last_print=position
	last_fx-=dt
	if last_fx<0 and distance<96.:
		last_fx=.12 if absf(speed)>1. else .39
		if absf(speed)>1.:
			for j in [-1,1]:
				game.fx.puff(to_global(Vector3(j*1.21,.16,2.26*signf(speed))))
		game.fx.puff(to_global(Vector3(.84,1.12,2.96)),true)
	stagger=move_toward(stagger,0.,dt)
	blink=move_toward(blink,0.,dt)
	if cooldown>0 and wear[0]<3:
		cooldown=maxf(0.,cooldown-dt)
		if not enemy and not ally:
			if not reload_cue and cooldown<=1.1 and cooldown>0.:
				reload_cue=true
				game.sound.reload_stage(profile)
			if cooldown<=0.:game.sound.play("load")

func surface(a:Vector3,b:Vector3):
	var center=position+global_basis.y*1.4
	if Geometry3D.get_closest_point_to_segment(center,a,b).distance_squared_to(center)>(34. if profile==Fleet.MAUS else 23.04):return null
	return shape.cast(model,a,b)

func intersect(a:Vector3,b:Vector3):
	var hit=surface(a,b)
	return hit[0] if hit!=null else null

func nav(dest,game):
	route=game.path(position,dest)
	waypoint=0
	goal=dest
	next_move=randf_range(4.,7.)

func think(game,dt:float):
	var player=game.hero
	var diff=player.position-position
	distance=diff.length()
	if not active:
		if squad<=game.stage and distance<155.:active=true
		elif distance<57.:active=true
		else:return
	brain-=dt
	next_move-=dt
	if brain<=0:
		brain=.17+randf()*.14
		line=game.scouting.sees(game,self,player)
		if next_move<=0. or stuck>.5:
			if stuck>.5:back_out=1.25
			stuck=0.
			var after=player.position+Vector3(4.8*(-1 if code%2==1 else 1),0,-6.)
			if line and distance>30.:
				after=position.lerp(player.position,.23)+Vector3(randf_range(-5.,5.),0.,randf_range(-1.,1.))
			if line and distance<=30.:after=position
			nav(after,game)
	var run=0.
	var steer=0.
	var wait=line and (distance<45. or (cooldown<1.2 and distance<125.))
	if not wait and route.size()>0:
		while waypoint<route.size() and position.distance_to(route[waypoint])<3.6:waypoint+=1
		if waypoint<route.size():
			var v=route[waypoint]-position
			var ang=angle_difference(yaw,atan2(-v.x,-v.z))
			steer=clampf(ang*2.,-1.,1.)
			run=clampf(1.-absf(ang)*.8,0.,1.)
		else:next_move=minf(next_move,.18)
	if back_out>0. and not wait:
		back_out-=dt
		run=-.96
		steer=.63 if code%2==0 else -.63
		next_move=.1
	tick(dt,run,steer,wait,game)
	if not alive:return
	if line and not game.scouting.in_range(self,player):line=false
	if not line:
		ready_time=maxf(0.,ready_time-dt*1.1)
		watching=false
		aim(player.position+Vector3.UP*1.6,dt*.36)
		return
	var aim_point=player.position+Vector3.UP*1.42
	aim_point+=player.forward()*player.speed*distance/180.*.76
	aim(aim_point,dt)
	ready_time+=dt
	watching=true
	if wear[0]<3 and deviation<.041 and cooldown<=0. and ready_time>(3.66 if game.hard else 4.35) and stagger<=0. and suppress<=0. and game.scouting.sees(game,self,player):
		var scatter=.53+distance*(.007+aim_spread())+abs(player.speed)*.077
		if game.hard:scatter*=.93
		if attack_count==0:scatter*=1.54
		var miss=Vector3(randfn(0,scatter),randfn(0,scatter*.59),randfn(0,scatter))
		var dir=(aim_point+miss-model.muzzle.global_position).normalized()
		game.shoot(self,dir)
		cooldown=(randf_range(6.6,9.3) if game.hard else randf_range(6.8,9.6))*Fleet.CYCLE[profile]/4.*cycle_scale()
		attack_count+=1
		next_move=0.


# Reuse the seat and its three mesh instances. All references to this unit
# (formation, HUD, targets and scorekeeper) keep the same identity.
func restore_at(p:Vector3,heading:float,field):
	condition.reset()
	focus=0.
	revealed=false
	observed=false
	spot_left=0.
	spotted=0.
	concealed=false
	model.revive()
	model.visible=not enemy
	model.rotation=Vector3.ZERO
	hp=max_hp
	alive=true
	active=true
	ready_gear()
	clear_alarm()
	danger_handled=false
	trauma=0
	auto_save=false
	attack_count=0
	target=null
	line=false
	engaged=false
	watching=false
	last_known=p
	last_seen=p
	signal_time=0.
	ready_time=0.
	stagger=0.
	blink=0.
	think_timer=0.
	brain=0.
	stuck=0.
	next_move=0.
	blocked=false
	back_out=0.
	hit_hold=0.
	fence_cd=0.
	last_fx=0.
	route.clear()
	waypoint=0
	origin=p
	station=p
	patrol=p
	goal=p
	destination=p
	position=p
	last_print=p
	yaw=heading
	rotation=Vector3(0,heading,0)
	turn=0.
	speed=0.
	reset_inertia()
	nod=0.
	roll=0.
	azimuth=heading
	swing=0.
	outside_arc=false
	assisting=false
	following=false
	deviation=0.
	recoil=0.
	recoil_age=9.
	bump_age=1.
	bloom=0.
	cooldown=0.
	reload_cue=false
	ground(field,.01,true)
