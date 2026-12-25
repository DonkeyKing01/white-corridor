extends Node3D

const Vehicle=preload("res://vehicle.gd")
const Fleet=preload("res://fleet.gd")
const Contact=preload("res://contact.gd")
static var contact_cache={}
var shape
var profile=0
var fixed=false
var symmetric=false
var remote_control=false
var outside_arc=false
var following=false
var swing=0.
var assisting=false
var max_speed=0.
# Horizontal footprint and chase camera scale, in game space.
const PROFILE_SIZES={
	Fleet.MAUS:Vector3(1.28,1.36,1.32),
	Fleet.MINI:Vector3(.68,.59,.77),
	Fleet.KV2:Vector3(1.08,1.13,1.17),
	22:Vector3(.945,1.,1.),23:Vector3(.983,1.,1.),24:Vector3(1.046,1.,1.03),
	25:Vector3(.902,1.,1.),26:Vector3(.951,1.,1.),27:Vector3(1.08,1.,1.04),
	28:Vector3(1.55,3.2,2.05),29:Vector3(2.1,5.4,3.0),30:Vector3(1.6,3.3,2.1),31:Vector3(2.1,5.5,3.05),
	32:Vector3(1.10,1.13,1.10),33:Vector3(1.18,1.26,1.18),34:Vector3(1.14,1.18,1.14),35:Vector3(1.10,1.13,1.10),
}
const EYE=Vector3(0.,2.17,0.)
const CORE=Vector3(0.,1.55,0.)
# Warships steer by rudder, keep way on and never leave the water.
var naval=false
var eye=EYE
var core=CORE
var sight=180.
var bulk=6.4
var reach2=23.04
var span=0.
var beam=0.
var broadside=false
var aim_at=Vector3.ZERO
var sink_age=0.
var escorted=false
var linked=false
var link_check=0.
var _swell=0.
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
# 0 careful, 1 balanced, 2 bold. Only the player's side changes it.
var stance:=1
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
	return 1.+Fleet.DAMAGE_RESPONSE[profile][0]*mini(2,wear[0])

func slew_scale()->float:
	return 0. if wear[1]==3 else 1.-Fleet.DAMAGE_RESPONSE[profile][1]*wear[1]

func grip_scale()->float:
	var worse=maxi(wear[2],wear[3])
	if worse==3:return 0.
	return 1.-Fleet.DAMAGE_RESPONSE[profile][2]*(worse+.4*mini(wear[2],wear[3]))

func aim_spread()->float:
	return .00105+absf(speed)*.00084+absf(turn)*.0084+.004*bloom

var bump_age=1.
var push=Vector2.ZERO

func bump(direction:Vector3,result:int):
	var local=basis.inverse()*direction.normalized()
	var weight=[.009,.017,.026,.039][result]/Fleet.IMPULSE[profile]
	push=Vector2(local.z,-local.x)*weight
	bump_age=0.

func kick():
	recoil_age=0.
	recoil_strength=Fleet.IMPULSE[profile]
	bloom=1.55*recoil_strength
	recoil=recoil_strength
	reload_cue=false

func ready_gear():
	cooldown/=cycle_scale()
	wear=[0,0,0,0]

func clear_alarm():
	danger_left=0.
	suppress=0.
	danger_source=null
	danger_player=false

var stagger=0.
var active=false
var spotted=0.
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
	max_hp=Fleet.HP[id]
	hp=max_hp
	wear=[0,0,0,0]
	fixed=id in Fleet.FIXED
	outside_arc=false
	following=false
	assisting=false
	swing=0.
	max_speed=Fleet.SPEED[id]/3.6
	var size:Vector3=PROFILE_SIZES.get(id,Vector3.ONE)
	hull_width=size.x
	hull_length=size.y
	framing=size.z
	response=sqrt(31.6/Fleet.MASS[id])*Fleet.START[id]
	if not contact_cache.has(id):contact_cache[id]=Contact.new(id)
	shape=contact_cache[id]
	model.set_profile(id)
	naval=Fleet.naval(id)
	broadside=false
	sink_age=0.
	if naval:
		var plan=preload("res://armory.gd").layout(id)
		eye=Vector3(0.,plan.eye,0.)
		core=Vector3(0.,plan.core,0.)
		span=plan.length*.45
		beam=plan.beam*.5
		sight=300.
		reach2=pow(plan.length*.5+3.,2.)
		bulk=plan.length*.5+3.
	else:
		eye=EYE
		core=CORE
		span=0.
		beam=0.
		sight=180. if id<32 else 210.
		reach2=34. if id==Fleet.MAUS else (27. if id>=32 else 23.04)
		bulk=6.4
	if floats:
		floats.queue_free()
		wake.queue_free()
		floats=null
		wake=null

func forward():
	return Vector3.FORWARD.rotated(Vector3.UP,yaw)

func die():
	alive=false
	sink_age=0.
	escorted=false
	linked=false
	broadside=false
	if wake:wake.visible=false
	model.rotation=Vector3.ZERO
	hp=0.
	speed=0.
	model.wreck()
	if not fixed:model.turret.rotation.y+=randf_range(-.26,.26)
	spotted=0.

# The ground mesh is static. Keep exactly one sample per unit, valid only at
# the same coordinates and heading. Body springs still advance on every tick.
var floats:MeshInstance3D
var wake:MeshInstance3D
var afloat:=false
var _terrain_id:=0
var _terrain_xz:=Vector2.INF
var _terrain_heading:=INF
var _terrain_pitch:=0.
var _terrain_bank:=0.
var _terrain_height:=0.

# Hulls ride the swell and heel out of a turn. The model never touches the
# sea bed: water movement keeps every hull point clear of the shoals.
func _float(dt:float):
	_swell+=dt
	var phase=_swell*(.92 if span<12. else .61)+code*1.7
	position.y=.045*sin(phase*1.13)*(1. if span<12. else .6)
	var pitch=(.016 if span<12. else .007)*sin(phase)+minf(.030,absf(speed)*.0016)*signf(speed)+nod*.5+recoil*.006
	var bank=(.024 if span<12. else .012)*sin(phase*.77+.9)-speed*turn*(.012 if span<12. else .008)
	basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,lerpf(rotation.x,pitch,1.-exp(-dt*4.)))*Basis(Vector3.BACK,lerpf(rotation.z,bank,1.-exp(-dt*3.)))
	afloat=true
	if not wake:
		wake=MeshInstance3D.new()
		wake.mesh=PlaneMesh.new()
		wake.mesh.size=Vector2(beam*11.,span*5.2)
		wake.material_override=ShaderMaterial.new()
		wake.material_override.shader=preload("res://ship_wake.gdshader")
		wake.material_override.set_shader_parameter("hull",Vector2(beam/(beam*5.5),span*2.05/(span*5.2)))
		wake.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wake.visibility_range_end=520.
		wake.top_level=true
		add_child(wake)
	wake.visible=alive and absf(speed)>.8
	if wake.visible:
		var heading=yaw+(PI if speed<0. else 0.)
		wake.global_transform=Transform3D(Basis(Vector3.UP,heading),Vector3(position.x,.10,position.z)+Vector3.BACK.rotated(Vector3.UP,heading)*span*1.55)
		wake.material_override.set_shader_parameter("strength",clampf(absf(speed)*.085,0.,1.))

# A lost ship lists, settles by the stern and disappears before it returns.
func founder(dt:float):
	if not naval or alive:return
	sink_age+=dt
	var t=smoothstep(0.,9.,sink_age)
	model.rotation.z=(.52 if code%2 else -.52)*smoothstep(.4,6.,sink_age)
	model.rotation.x=-.24*t
	model.position.y=-t*(beam*2.4+3.2)
	if sink_age>9.4:model.visible=false

func _springs(dt:float):
	if bump_age<.82:
		bump_age+=dt
		var spring=sin(23.*bump_age)*exp(-6.6*bump_age) if bump_age<.82 else 0.
		model.rotation=Vector3(push.x,0.,push.y)*spring*(.22 if naval else 1.)
	if recoil_age<1.:
		recoil_age+=dt
		var age=recoil_age/Fleet.SETTLE[profile]
		recoil=recoil_strength*exp(-age*2.55)*cos(age*3.4)
		var slide=recoil_strength*.30*(1.-exp(-age*24.))*exp(-1.6*age)
		if recoil_age>=1.:
			recoil=0.
			slide=0.
		model.gun.position=model.gun_home+model.gun.basis.z*slide
		if naval:model.aft_gun.position=model.gun_home+model.aft_gun.basis.z*(slide if broadside or model.lead==model.aft_gun else 0.)
	nod=move_toward(nod,0.,.12*dt)

func ground(field,dt:float,instant=false):
	if naval and "is_sea" in field and field.is_sea:
		_float(dt)
		_springs(dt)
		return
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
	position.y=_terrain_height
	afloat=field.has_method("sand") and field.is_sea and _terrain_height<-.10
	if afloat and not floats:
		floats=MeshInstance3D.new()
		floats.mesh=preload("res://straits_kit.gd").pontoons()
		add_child(floats)
		wake=MeshInstance3D.new()
		wake.mesh=PlaneMesh.new()
		wake.mesh.size=Vector2(11.,9.)
		wake.material_override=ShaderMaterial.new()
		wake.material_override.shader=preload("res://straits_wake.gdshader")
		wake.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wake.visibility_range_end=185.
		add_child(wake)
	if floats:
		wake.visible=afloat and absf(speed)>1.
		if wake.visible:
			wake.position=Vector3(0.,-position.y+.095,signf(speed)*6.)
			wake.rotation.y=PI if speed<0. else 0.
			wake.material_override.set_shader_parameter("strength",clampf(absf(speed)*.21,0.,1.))
		floats.visible=afloat
		if afloat:
			floats.scale=Vector3(hull_width,1.,hull_length)
			floats.position.y=-position.y-.08
	basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,lerpf(rotation.x,_terrain_pitch+nod+recoil*.04,rate))*Basis(Vector3.BACK,lerpf(rotation.z,_terrain_bank+roll,rate))
	_springs(dt)

# The forward mount cannot train through the bridge. The aft mount covers the
# quarters, and both bear together only on a broad arc either side.
const FORE_ARC=2.42
const AFT_ARC=2.50
func _aim_mounts(target:Vector3,dt:float)->float:
	aim_at=target
	var rate=deg_to_rad(30. if not remote_control and (enemy or (symmetric and ally)) else 43.)*Fleet.SLEW[profile]*slew_scale()*dt
	var before=model.turret.rotation.y
	var p=to_local(target)
	var q=p-model.turret.position
	var want=atan2(-q.x,-q.z)
	swing=want
	var fore=absf(want)<=FORE_ARC
	model.turret.rotation.y=move_toward(before,clampf(want,-FORE_ARC,FORE_ARC),rate)
	q=p-model.aft.position
	var astern=wrapf(atan2(-q.x,-q.z)-PI,-PI,PI)
	var stern_ready=absf(astern)<=AFT_ARC
	var held=wrapf(model.aft.rotation.y-PI,-PI,PI)
	model.aft.rotation.y=PI+move_toward(held,clampf(astern,-AFT_ARC,AFT_ARC),rate)
	model.lead=model.gun if fore else model.aft_gun
	model.lead_muzzle=model.muzzle if fore else model.aft_muzzle
	outside_arc=not fore and not stern_ready
	var before_x=model.gun.rotation.x
	for pair in [[model.turret,model.gun],[model.aft,model.aft_gun]]:
		var v=pair[0].to_local(target)-pair[1].position
		var elev=clampf(atan2(v.y,Vector2(v.x,v.z).length()),-.30,.42)
		pair[1].rotation.x=move_toward(pair[1].rotation.x,elev,dt*.45*slew_scale())
	if remote_control or (not enemy and not ally):
		var movement=absf(angle_difference(before,model.turret.rotation.y))+absf(model.gun.rotation.x-before_x)
		var sweep=minf(1.,movement/maxf(.0001,dt))
		bloom=lerpf(bloom,sweep,1.-exp(-dt/(.078 if sweep>bloom else Fleet.SETTLE[profile])))
	azimuth=wrapf(yaw+(model.turret if fore else model.aft).rotation.y,-PI,PI)
	deviation=(-model.lead.global_basis.z).angle_to(target-model.lead.global_position)
	var other=model.aft_gun if fore else model.gun
	broadside=fore and stern_ready and (-other.global_basis.z).angle_to(target-other.global_position)<.05
	return deviation

func aim(target:Vector3,dt:float)->float:
	if naval and model.aft:return _aim_mounts(target,dt)
	var turret=model.turret
	var gun=model.gun
	var p=turret.to_local(target)-model.gun_home if fixed else to_local(target)-turret.position
	var want=atan2(-p.x,-p.z)
	var speed_r=deg_to_rad(28. if not remote_control and (enemy or (symmetric and ally)) else 41.)*Fleet.TURN[profile]*slew_scale()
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
	joint.rotation.y=rotate_toward(before,want,dt*speed_r)
	var q=turret.to_local(target)-gun.position
	var elev=clampf(atan2(q.y,Vector2(q.x,q.z).length()),-.28,.37)
	var prev=gun.rotation.x
	gun.rotation.x=move_toward(gun.rotation.x,elev,dt*.39*slew_scale())
	if remote_control or (not enemy and not ally):
		var movement=absf(angle_difference(before,joint.rotation.y))+absf(gun.rotation.x-prev)
		var sweep=minf(1.,movement/maxf(.0001,dt))
		bloom=lerpf(bloom,sweep,1.-exp(-dt/(.078 if sweep>bloom else Fleet.SETTLE[profile])))
	azimuth=wrapf(yaw+joint.rotation.y,-PI,PI)
	deviation=(-gun.global_basis.z).angle_to(target-gun.global_position)
	return deviation

# Twin screws give some turn at rest. Most of the helm needs way on, and a
# ship glides on for a while after the engines stop.
func _sail(dt:float,throttle:float,steer:float,brake:bool,game):
	var grip=grip_scale()
	var old=speed
	var pace=.86 if symmetric and (enemy or ally) and not remote_control else 1.
	var drive=clampf(throttle,-1.,1.)
	var target=drive*(max_speed if drive>0. else max_speed*.36)*(0. if grip==0. else .35+.65*grip)*pace
	var effort=4.1 if brake else (3.7 if target*speed<0. else (2.5 if absf(drive)>.01 else .95))
	speed=move_toward(speed,0. if brake else target,dt*effort*response)
	nod=clampf(nod+(speed-old)*.010,-.030,.030)
	var way=.30+.70*clampf(absf(speed)/(max_speed*.42),0.,1.)
	var omega=clampf(steer,-1.,1.)*Fleet.TURN[profile]*way*lerpf(1.,.78,absf(speed)/max_speed)*sqrt(maxf(.12,grip))
	omega+=(wear[2]-wear[3])*.020*clampf(speed/6.,-1.,1.)
	turn=move_toward(turn,omega,dt*.95*response*(1.25 if absf(omega)<absf(turn) else 1.))
	yaw=wrapf(yaw+turn*dt,-PI,PI)
	var move=forward()*speed*dt
	var q=game.sea.sail(self,position+move,dt) if game.sea else position
	blocked=Vector2(q.x-position.x,q.z-position.z).length_squared()<move.length_squared()*.12 and absf(speed)>.4
	if blocked:
		stuck+=dt
		speed*=exp(-dt*3.)
	else:stuck=maxf(0.,stuck-dt*.48)
	position=q
	ground(game.field,dt)
	last_fx-=dt
	if last_fx<0. and distance<260.:
		last_fx=.10 if absf(speed)>2. else .34
		game.fx.puff(to_global(preload("res://armory.gd").layout(profile).funnel),true)
	_reload(dt,game)

func _reload(dt:float,game):
	stagger=move_toward(stagger,0.,dt)
	blink=move_toward(blink,0.,dt)
	if cooldown>0 and wear[0]<3:
		cooldown=maxf(0.,cooldown-dt*(LINK_RATE if linked else 1.))
		if not enemy and not ally:
			if not reload_cue and cooldown<=1.1 and cooldown>0. and Fleet.CYCLE[profile]>2.:
				reload_cue=true
				game.sound.reload_stage(profile)
			if cooldown<=0. and Fleet.CYCLE[profile]>2.:game.sound.play("load")

# Allies of different nations fighting side by side load faster.
const LINK_RATE=1.12

func tick(dt:float,throttle:float,steer:float,brake:bool,game):
	link_check-=dt
	if link_check<=0.:
		link_check=.41
		escorted=afloat and not naval and game.sea!=null and game.sea.escorted(self)
		linked=game.skirmish and game.arena_loaded==9 and game.partnered(self)
	if naval and game.sea:
		_sail(dt,throttle,steer,brake,game)
		return
	var offroad=game.field.lane_distance(position.x,position.z)>4.1 if game.large else absf(position.x-game.field.road(position.z))>4.1
	var terrain_grip=.69
	if offroad and game.arena_loaded>=4:
		terrain_grip=.78 if game.arena_loaded==4 else (.65 if game.arena_loaded==5 else .83)
	var grip=(terrain_grip if offroad else 1.)*grip_scale()
	if afloat:grip=(.80 if escorted else .56)*grip_scale()
	if game.arena_loaded==9 and offroad and game.field.shallow(position.x,position.z):grip=.52*grip_scale()
	var old=speed
	var pace=.83 if symmetric and (enemy or ally) else ((.66 if game.large else .57) if enemy else 1.)
	if remote_control:pace=1.
	var target=clampf(throttle,-1.,1.)*(max_speed if throttle>0 else minf(5.3,max_speed*.75))*grip*pace
	var drag=(7.4 if brake else (4.5 if target*speed<0. else 2.6))
	var traction=grip_scale() if not brake and absf(target)>absf(old) else 1.
	speed=move_toward(speed,0. if brake else target,dt*drag*response*traction)
	if absf(old)>.2:nod=clampf(nod+(speed-old)*.014,-.032,.026)
	assisting=false
	if fixed and following and grip>0. and wear[1]<3 and absf(steer)<.001 and absf(throttle)<.001 and absf(speed)<.4:
		var allowed=line and is_instance_valid(self.target) and self.target.alive if enemy or ally else not (game.scanning or game.show_map or game.service>0.)
		if remote_control:allowed=true
		if allowed:
			assisting=true
			steer=clampf((swing-signf(swing)*Fleet.ARC*.37)*3.5-turn*.46,-1.,1.)
	var omega=steer*Fleet.TURN[profile]*lerpf(.82,.47,absf(speed)/max_speed)*sqrt(grip)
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
	if not afloat and distance<78. and position.distance_squared_to(last_print)>.057:
		game.field.stamp(position,basis)
		last_print=position
	last_fx-=dt
	if last_fx<0 and distance<96.:
		last_fx=.12 if absf(speed)>1. else .39
		if not afloat and absf(speed)>1.:
			for j in [-1,1]:
				game.fx.puff(to_global(Vector3(j*1.21,.16,2.26*signf(speed))))
		game.fx.puff(to_global(Vector3(.84,1.12,2.96)),true)
	_reload(dt,game)

func surface(a:Vector3,b:Vector3):
	var center=position+global_basis.y*1.4
	if Geometry3D.get_closest_point_to_segment(center,a,b).distance_squared_to(center)>reach2:return null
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
	spotted=move_toward(spotted,0.,dt)
	if brain<=0:
		brain=.17+randf()*.14
		line=distance<156. and game.clear_view(position+Vector3.UP*2.22,player.position+Vector3.UP*1.78,self,player)
		if line:
			if not game.hard and (distance<85. or game.zoom>0 or game.is_centered(position,.22)):
				spotted=4.8
				last_seen=position
			if game.hard and game.zoom>0 and game.is_centered(position,.12):
				spotted=3.
				last_seen=position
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
	if wear[0]<3 and deviation<.041 and cooldown<=0. and ready_time>(3.66 if game.hard else 4.35) and stagger<=0. and suppress<=0.:
		var scatter=.53+distance*.011+abs(player.speed)*.077
		if game.hard:scatter*=.93
		if attack_count==0:scatter*=1.54
		var miss=Vector3(randfn(0,scatter),randfn(0,scatter*.59),randfn(0,scatter))
		var dir=(aim_point+miss-model.muzzle.global_position).normalized()
		game.shoot(self,dir)
		cooldown=(randf_range(6.6,9.3) if game.hard else randf_range(6.8,9.6))*Fleet.CYCLE[profile]/4.*cycle_scale()
		attack_count+=1
		spotted=3.5
		last_seen=position
		next_move=0.


# Reuse the seat and its three mesh instances. All references to this unit
# (formation, HUD, targets and scorekeeper) keep the same identity.
func restore_at(p:Vector3,heading:float,field):
	model.revive()
	model.visible=true
	model.rotation=Vector3.ZERO
	model.position=Vector3.ZERO
	sink_age=0.
	escorted=false
	linked=false
	link_check=0.
	broadside=false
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
	spotted=0.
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
