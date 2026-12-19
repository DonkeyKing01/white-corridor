extends RefCounted
## Host simulates every tank, shell, capture and respawn. Clients supply controls only.
## Inputs and self-contained snapshots share ENet's ordered, unreliable stream.
## Spawn barrier, combat feedback, session changes and end scores are reliable.
const HZ=20.
const INPUT_HZ=30.
const Wire=preload("res://fleet_wire.gd")
const STRIDE=Wire.STRIDE
const HEADER=Wire.HEADER
const LOCAL=Wire.LOCAL
var history:Array[PackedFloat32Array]=[]
var gap_jitter:=0.
var buffered_delay:=.03
var last_controls:=Vector2.ZERO
var last_brake:=false
const TAP_COPIES=10
const TAP_MAX_AGE=13 # host ticks at 20 Hz, including the last snapshot's return trip
var n
var g
var op
var units:={}
var remotes:={}
var seats:={}
var red:=false
var sequence:=0
var last_seq:=-1
var interval:=0.
var pending_fire:=false
var trigger_down:=false
var tap_sequence:=-100
# The current selector and the trigger edge travel independently. Repeated
# copies must use the round at click time even after the user has switched.
const SELECTED_HE=16
const TAPPED_HE=32
const ABANDON=64
var last_abandon:=false
var last_kind:=0
var tap_kind:=0
var tap_world:=-1
var tap_aim:=Vector3.ZERO
var since_snap:=0.
var last_snap_ms:=-1
var pose_clock:=0.
var clock_error:=0.
var last_world:=PackedFloat32Array()
var seen:={}
var spot_time:=0.
var count_in:=0
var count_out:=0
var max_gap:=0.
var max_packet:=0

class Driver:
	var tank
	var order:=PackedFloat32Array()
	var seq:=-1
	var tap_seen:=-1
	var tap_pending:=false
	var tap_aim:=Vector3.ZERO
	var last:=0
	var round_kind:=0
	var last_shot_kind:=-1
	var tap_kind:=0
	var ammo:=30
	var supply:=2
	var smoke:=3
	var smoke_cd:=0.
	var fixing:=0.
	var hit:=0.
	var reload_time:=0.
	var refill:=0.
	var dock:=-1
	var support:=0.
	var drops:=2
	var aiming:=Vector3.ZERO
	var spawn:=0
	var kills:=0
	var deaths:=0
	var hits:=0
	var fired:=0
	var bursts:=0
	var saved:=0
	var tally:=[0,0,0,0]
	var parts:=[0,0,0,0]
	var faces:=[0,0,0,0,0]
	var full:=[0,0,0,0,0]
	func reset():
		ammo=30
		supply=2
		smoke=3
		smoke_cd=0.
		fixing=0.
		hit=0.
		refill=0.
		dock=-1
		spawn=0
		if support>0.:drops+=1
		support=0.
		order.clear()
		tap_pending=false
		reload_time=tank.Fleet.CYCLE[tank.profile]

func setup(session):
	n=session
	g=n.g
	op=g.ops
	for u in g.units:units[u.code]=u
	for p in n.players:
		if p.id==1:continue
		var pilot=Driver.new()
		pilot.tank=units[p.code]
		pilot.reset()
		seats[p.code]=pilot
	if not n.hosting:
		var me=n.player(n.my_id)
		red=me.team==1
		g.hero=units[me.code]
		for u in g.units:
			u.enemy=(u.code>=61)!=red
			u.ally=u!=g.hero and not u.enemy
		g.aim_yaw=g.hero.yaw
		g.aim_el=-.045
		g.max_reload=g.FleetData.CYCLE[g.hero.profile]
		if red:
			var nation=g.enemy_side
			g.enemy_side=g.own_side
			g.own_side=nation
			op.select_site(2)
			op.home_marker=op._north
		g.priority_target=null
		g.hostile_count=g.roster_own.size() if red else g.roster_enemy.size()
	g.message("正在同步战区")

func clear():
	for u in remotes:
		if is_instance_valid(u):u.remote_control=false
	remotes.clear()
	seats.clear()
	units.clear()
	n=null
	g=null
	op=null

func attach(p):
	var pilot=seats[p.code]
	var u=pilot.tank
	u.ai_fixing=0.
	u.abandoning=0.
	pilot.supply=u.ai_kits
	pilot.hit=u.hit_pause
	u.remote_control=true
	pilot.order.clear()
	pilot.seq=-1
	pilot.tap_seen=-1
	pilot.tap_pending=false
	pilot.last=Time.get_ticks_msec()
	remotes[u]=pilot
	u.distance=u.position.distance_to(g.hero.position)
	u.target=null
	u.route.clear()
	u.following=false
	u.line=false
	u.engaged=false
	u.watching=false
	u.signal_time=0.
	u.active=true
	if u.alive:pilot.reload_time=maxf(pilot.reload_time,u.cooldown)
	sync_sites(p.id)

func release(p):
	if not seats.has(p.code) or not remotes.has(units.get(p.code)):return
	var u=units[p.code]
	u.ai_kits=seats[p.code].supply
	u.abandoning=0.
	seats[p.code].fixing=0.
	seats[p.code].order.clear()
	remotes.erase(u)
	u.remote_control=false
	if u.alive:
		op._dispatch(u,op._choose(u,false),false)
		op._crews[u].orders_at=0.
	g.message(p.nick+" 掉线，友车由电脑接管" if not u.enemy else p.nick+" 掉线，对手由电脑接管")

func receive_input(p,bytes:PackedByteArray):
	var extra=bytes.size()==56 and n.enhanced.has(p.id)
	if (bytes.size()!=36 and not extra) or bytes[1]!=0x43 or not seats.has(p.code):return
	var pilot=seats[p.code]
	var data=bytes.to_float32_array()
	for v in data:
		if not is_finite(v) or absf(v)>16000000.:return
	var flags=int(data[4])
	if data[1]<=pilot.seq or data[4]!=flags or flags<0 or flags>127 or (not extra and flags&TAPPED_HE):return
	var aim=Vector3(data[5],data[6],data[7])
	if aim.distance_squared_to(pilot.tank.position)>500.*500.:return
	pilot.seq=int(data[1])
	pilot.last=Time.get_ticks_msec()
	pilot.order=data
	pilot.round_kind=int((flags&SELECTED_HE)!=0)
	pilot.aiming=aim
	# A brief press can be followed by a release in the very same poll.
	# Preserve the edge for one physics step, even if its first copies were lost.
	if extra:
		var edge=int(data[9])
		var age=sequence-int(data[10])
		if edge>pilot.tap_seen and edge<=pilot.seq and edge>pilot.seq-TAP_COPIES:
			pilot.tap_seen=edge
			var target=Vector3(data[11],data[12],data[13])
			if age>=0 and age<=TAP_MAX_AGE and pilot.tank.alive and target.distance_squared_to(pilot.tank.position)<=500.*500.:
				pilot.tap_pending=true
				pilot.tap_aim=target
				pilot.tap_kind=int((flags&TAPPED_HE)!=0)
	elif int(data[4])&2 and pilot.tank.alive:
		pilot.tap_pending=true
		pilot.tap_aim=aim
		pilot.tap_kind=pilot.round_kind
	count_in+=1

func _held(pilot,flag:int)->bool:
	return not pilot.order.is_empty() and (int(pilot.order[4])&flag)!=0 and Time.get_ticks_msec()-pilot.last<350

func action(p,d:Array):
	if d.size()<2 or not d[1] is String:return
	if d[1]=="swap" and d.size()==3 and d[2] is float:
		var u=seats[p.code].tank
		var reason=g.switcher.apply(g,u,int(d[2]))
		n.send(p.id,["swap_reply",reason if reason!="" else ("换车已确认" if u.alive else "已更新复活车型")])
		return
	if d[1]=="order" and d.size()==6 and p.captain:
		for i in range(2,6):
			if not d[i] is float or not is_finite(d[i]):return
		op.command_side(p,int(d[2]),int(d[3]),Vector2(d[4],d[5]))
		return
	if d[1]=="smoke":
		if d.size()!=3 or not d[2] is float or not is_finite(d[2]):return
	elif d.size()!=2:return
	var pilot=seats[p.code]
	var u=pilot.tank
	if not u.alive:return
	if d[1]=="smoke" and pilot.smoke>0 and pilot.smoke_cd<=0.:
		var pos=u.position+Vector3.FORWARD.rotated(Vector3.UP,d[2])*6.5
		pos.y=g.field.h(pos.x,pos.z)
		pilot.smoke-=1
		pilot.smoke_cd=16.
		g.fx.smoke(pos)
		g.clouds.append({"pos":pos+Vector3.UP*2.,"t":12.})
		emit(["smoke",u.code,_vec(pos)])
	elif d[1]=="supply" and pilot.drops>0 and pilot.support<=0. and (pilot.ammo<30 or pilot.supply<2 or pilot.smoke<3):
		pilot.drops-=1
		pilot.support=12.

func _fill(pilot):
	pilot.ammo=mini(30,pilot.ammo+10)
	pilot.smoke=mini(3,pilot.smoke+1)
	pilot.supply=mini(2,pilot.supply+1)

func service(pilot,spot:int,dt:float):
	var u=pilot.tank
	if pilot.dock!=spot:pilot.refill=0.
	pilot.dock=spot
	if spot>=0 and pilot.fixing<=0. and (u.hp<u.max_hp or u.needs_service() or pilot.ammo<30 or pilot.supply<2 or pilot.smoke<3):
		pilot.refill+=dt
		if pilot.refill>=op.REFILL:
			u.heal(.22)
			pilot.reload_time*=u.service_gear()
			_fill(pilot)
			pilot.refill=0.
	else:pilot.refill=0.

func drive(u,dt):
	var pilot=remotes[u]
	var data=pilot.order
	var active=not data.is_empty() and Time.get_ticks_msec()-pilot.last<350
	var throttle=clampf(data[2],-1.,1.) if active else 0.
	var steer=clampf(data[3],-1.,1.) if active else 0.
	u.distance=u.position.distance_to(g.hero.position)
	u.spotted=maxf(0.,u.spotted-dt)
	u.tick(dt,throttle,steer,not active or _held(pilot,1),g)
	if not u.alive:return
	var tapped=active and pilot.tap_pending
	pilot.tap_pending=false
	if active:u.aim(pilot.tap_aim if tapped else pilot.aiming,dt)
	pilot.smoke_cd=maxf(0.,pilot.smoke_cd-dt)
	pilot.hit=maxf(0.,pilot.hit-dt)
	if pilot.support>0.:
		pilot.support=maxf(0.,pilot.support-dt)
		if pilot.support<=0.:_fill(pilot)
	if _held(pilot,4) and u.can_repair(pilot.supply,pilot.hit):
		pilot.fixing+=dt
		if pilot.fixing+.00001>=u.repair_seconds(pilot.supply):
			pilot.fixing=0.
			var before=u.cycle_scale()
			u.repair_gear(pilot.supply)
			pilot.reload_time*=u.cycle_scale()/before
			if pilot.supply>0:
				pilot.supply-=1
				u.heal(.43)
	else:pilot.fixing=0.
	if g.abandon_step(u,pilot.supply,_held(pilot,ABANDON),dt):return
	if (tapped or _held(pilot,2)) and u.cooldown<=0. and u.wear[0]<3 and pilot.ammo>0 and u.suppress<=0. and pilot.fixing<=0. and not u.outside_arc:
		var a=u.aim_spread()
		var dir=(-u.model.gun.global_basis.z+Vector3(randfn(0,a),randfn(0,a),randfn(0,a))).normalized()
		pilot.ammo-=1
		pilot.fired+=1
		pilot.reload_time=g.FleetData.CYCLE[u.profile]*(1.06 if g.hard else 1.)*u.cycle_scale()
		u.cooldown=pilot.reload_time
		pilot.last_shot_kind=pilot.tap_kind if tapped else pilot.round_kind
		g.shoot(u,dir,pilot.last_shot_kind)

func _vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func _v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])

func emit(a:Array):
	for p in n.players:
		if p.online and p.id!=1 and n._loaded.has(p.id):n.send(p.id,["event"]+a)

# Structural state travels reliably on the room channel. A reconnect only
# needs the changed sites, including those that are still standing.
func sync_sites(id:int):
	var world=g.field.structures
	for key in world.changed:
		var s=world.sites[key]
		n.send(id,["site",key,s.hp,_vec(s.last),_vec(s.normal),0,-1,0,true])

func structure_fx(id,hp,p,normal,cause,source,recoil):
	var message=["site",id,hp,_vec(p),_vec(normal),cause,source.code if source else -1,recoil,false]
	for member in n.players:
		if member.online and member.id!=1 and n._loaded.has(member.id):n.send(member.id,message)

func _finite_vec(v)->bool:
	if not v is Array or v.size()!=3:return false
	for x in v:
		if typeof(x) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(x):return false
	return true

func receive_site(d:Array):
	if d.size()!=9 or not _finite_vec(d[3]) or not _finite_vec(d[4]) or not d[8] is bool:return
	for key in [1,2,5,6,7]:
		if typeof(d[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(d[key]):return
	g.field.structures.apply_state(g,int(d[1]),int(d[2]),_v(d[3]),_v(d[4]),int(d[5]),units.get(int(d[6])),int(d[7]),d[8])

func ram_fx(a,b,p,normal,left,right):
	emit(["ram",g.units[a].code,g.units[b].code,_vec(p),_vec(normal),left,right])

func contact(v,u,pos,normal,vel,result,region,zone,face,dmg,travel,effect):
	if u and u.enemy!=v.enemy:seen[v]=[g.time+4.,v.position]
	if remotes.has(v):
		remotes[v].hit=2.3
		remotes[v].fixing=0.
	if remotes.has(u) and u.enemy!=v.enemy:
		var pilot=remotes[u]
		pilot.hits+=1
		pilot.tally[result]+=1
		pilot.parts[zone]+=1
		pilot.faces[face]+=1
		if result==3:pilot.full[face]+=1
	emit(["impact",v.code,u.code,_vec(pos),_vec(normal),_vec(vel),result,region,zone,face,roundi(dmg),roundi(travel),effect,v.hp<=0.])

# One HE detonation can mark multiple targets but scores at most one hit.
# Damage is private to each driver, the aiming report goes to the shooter.
func burst_fx(source,at,count,total,affected,building,record:Dictionary={}):
	for code in affected:
		var victim=units.get(code)
		if not victim:continue
		if victim.enemy!=source.enemy:seen[victim]=[g.time+4.,victim.position]
		if remotes.has(victim) and affected[code]>0:
			remotes[victim].hit=2.3
			remotes[victim].fixing=0.
	if remotes.has(source) and count>0 and record.has('grade'):
		var pilot=remotes[source]
		pilot.hits+=1
		pilot.tally[record.grade]+=1
		pilot.parts[record.zone]+=1
		pilot.faces[record.facing]+=1
		if record.grade==3:pilot.full[record.facing]+=1
	for p in n.players:
		if p.id==1 or not p.online or not n._loaded.has(p.id):continue
		var own=p.code==source.code
		n.send(p.id,["event","burst",source.code,_vec(at),count if own else 0,total if own else 0,affected.get(p.code,0),building,record if own else {}])

func down(v,u,special):
	if remotes.has(v):
		var pilot=remotes[v]
		pilot.deaths+=1
		pilot.spawn=0
		pilot.fixing=0.
		op.respawns[v]=op.RETURN_DELAY
	if remotes.has(u) and u.enemy!=v.enemy:
		remotes[u].kills+=1
		if special:remotes[u].bursts+=1
	emit(["down",v.code,u.code if u else -1,special,_vec(v.position)])

func _spot():
	for target in g.units:
		if not target.alive:
			seen.erase(target)
			continue
		for viewer in g.units:
			if viewer.enemy==target.enemy or not viewer.alive or viewer.position.distance_squared_to(target.position)>250.*250.:continue
			if g.clear_view(viewer.position+Vector3.UP*2.1,target.position+Vector3.UP*1.4,viewer,target):
				var expiry=g.time+3.2
				if seen.has(target):expiry=maxf(expiry,seen[target][0])
				seen[target]=[expiry,target.position]
				break

func after_step(dt):
	interval+=dt
	spot_time-=dt
	if spot_time<=0.:
		spot_time=.24
		_spot()
	# Give the local commander the same contact information as the guests.
	for tank in g.units:
		if not tank.enemy:continue
		var mark=seen.get(tank)
		tank.spotted=maxf(0.,mark[0]-g.time) if mark and tank.alive else 0.
		if tank.spotted>0.:tank.last_seen=mark[1]
	for u in remotes:
		var pilot=remotes[u]
		if not u.alive and not pilot.order.is_empty():
			var key=int(pilot.order[8])
			pilot.spawn=key if key>=0 and key<=5 else 0
	if interval>=1./HZ:
		interval=fmod(interval,1./HZ)
		push(false)

func _world()->PackedFloat32Array:
	sequence+=1
	var a=PackedFloat32Array([0.,sequence,g.time,op.remaining])
	for pair in [op.score,op.eliminations,op.destroyed_value,op.loss_value,op.capture_points,op.hold_points,op.penalties]:
		a.append(pair[0])
		a.append(pair[1])
	for i in 4:a.append_array(PackedFloat32Array([op.owner[i],op.control[i],op.occupied[i],op._foes[i]]))
	for u in g.units:
		var mark=seen.get(u)
		var known=mark!=null and g.time<mark[0]
		a.append_array(PackedFloat32Array([u.position.x,u.position.z,u.yaw,u.speed,u.turn,u.model.turret.rotation.y,u.model.gun.rotation.x,u.model.gun.rotation.y,u.hp,mark[0]-g.time if known else 0.,mark[1].x if known else 0.,mark[1].z if known else 0.,u.profile]))
	return a

func push(reliable:bool):
	var common=Wire.encode(_world())
	for p in n.players:
		if p.id==1 or not p.online or not n._loaded.has(p.id):continue
		var driver=seats[p.code]
		var u=driver.tank
		var a=PackedFloat32Array()
		a.append_array(PackedFloat32Array([driver.ammo,driver.supply,driver.smoke,driver.smoke_cd,driver.fixing,driver.hit,driver.reload_time,u.cooldown,op.respawns.get(u,0.),driver.fired,driver.hits,driver.kills,driver.deaths,u.danger_left,u.suppress,driver.refill,driver.dock,driver.support,driver.drops]))
		a.append_array(PackedFloat32Array(u.part_hp))
		a.append(g.switcher.pending(g,u))
		a.append(u.abandoning)
		assert(a.size()==LOCAL)
		var bytes=common.duplicate()
		bytes.append_array(a.to_byte_array())
		if not reliable and n.enhanced.has(p.id):
			# Independent lossless frames. No dependency on a previous delta.
			var packed=bytes.compress(FileAccess.COMPRESSION_FASTLZ)
			if not packed.is_empty() and packed.size()+2<bytes.size():
				bytes=PackedByteArray([0x57,0x5a])
				bytes.append_array(packed)
		n.packet(p.id,bytes,not reliable)
		count_out+=1
		max_packet=maxi(bytes.size(),max_packet)

func finish():
	push(true)
	for p in n.players:
		if p.id==1 or not p.online:continue
		var pilot=seats[p.code]
		n.send(p.id,["final",pilot.tally,pilot.parts,pilot.faces,pilot.full,pilot.bursts,pilot.saved])

func end_stats(d:Array):
	for i in 4:
		var row=[g.hit_tally,g.part_tally,g.face_tally,g.face_full][i]
		for j in row.size():row[j]=int(d[1+i][j])
	g.bursts=int(d[5])
	g.alarms_saved=int(d[6])

func receive_world(bytes:PackedByteArray):
	var size=Wire.size_for(g.units.size())
	if bytes.size()>=4 and bytes.size()<size and bytes[1]==0x5a and n.enhanced.has(1):
		bytes=bytes.slice(2).decompress(size,FileAccess.COMPRESSION_FASTLZ)
	var a=Wire.decode(bytes,g.units.size())
	if a.is_empty():return
	for v in a:
		if not is_finite(v):return
	if a[1]<=last_seq:return
	var initial=last_seq<0
	last_seq=int(a[1])
	var now=Time.get_ticks_msec()
	if last_snap_ms>=0:
		var gap=(now-last_snap_ms)*.001
		max_gap=maxf(max_gap,gap)
		var variation=minf(.16,absf(gap-(a[2]-last_world[2])))
		gap_jitter=lerpf(gap_jitter,variation,.18 if variation>gap_jitter else .045)

	last_snap_ms=now
	# A filtered presentation clock keeps a late/early datagram from changing
	# the rendered speed of every tank. Reset on prolonged gaps and rejoins.
	if initial or absf(pose_clock-a[2])>.32:
		pose_clock=a[2]
		history.clear()
		clock_error=0.
	else:
		clock_error=lerpf(clock_error,clampf(a[2]-pose_clock,-.065,.065),.12)
	history.append(a)
	if history.size()>5:history.pop_front()
	count_in+=1
	since_snap=0.
	last_world=a
	g.time=a[2]
	op.remaining=a[3]
	var j=4
	for pair in [op.score,op.eliminations,op.destroyed_value,op.loss_value,op.capture_points,op.hold_points,op.penalties]:
		pair[0]=int(a[j+int(red)])
		pair[1]=int(a[j+1-int(red)])
		j+=2
	for i in 4:
		op.owner[i]=int(a[j])*(-1 if red else 1)
		op.owned[i]=op.owner[i]==1
		op.control[i]=a[j+1]*(-1. if red else 1.)
		op.progress[i]=absf(op.control[i])
		op.occupied[i]=int(a[j+2+int(red)])
		op._foes[i]=int(a[j+3-int(red)])
		op.contested[i]=op.occupied[i]>0 and op._foes[i]>0
		j+=4
	g.hostile_count=0
	for u in g.units:
		if u.profile!=int(a[j+12]):g.switcher.sync_profile(g,u,int(a[j+12]))
		var x=a[j]
		var z=a[j+1]
		var at=g.field.pos(x,z)
		var alive=a[j+8]>0.
		var new_life=initial or alive!=u.alive
		var reset=new_life or u.position.distance_squared_to(at)>100.
		if reset:
			if alive and not u.alive:g.redeploy(u,at,a[j+2])
			u.position=at
			u.yaw=a[j+2]
			u.ground(g.field,.01,true)
			u.model.turret.rotation.y=a[j+5]
			u.model.gun.rotation=Vector3(a[j+6],a[j+7],0.)
			if not alive and u.alive:u.die()
			if u==g.hero and new_life:
				tap_sequence=-100
				trigger_down=false
				pending_fire=false
				u.model.visible=true
				g.zoom=0
				g.scanning=false
				g.aim_yaw=u.yaw if initial or alive else g.aim_yaw
				g.show_map=false
				op._reset_spawn()
				if g.mode=="play":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if alive else Input.MOUSE_MODE_VISIBLE
				g.firing=false
				g.pressed_for=0.
		u.speed=a[j+3]
		u.turn=a[j+4]
		u.hp=a[j+8]
		if u.enemy and alive:
			g.hostile_count+=1
			u.spotted=a[j+9]
			if u.spotted>0.:u.last_seen=g.field.pos(a[j+10],a[j+11])
		j+=STRIDE
	var h=g.hero
	g.ammo=int(a[j])
	g.supply=int(a[j+1])
	g.smoke_charges=int(a[j+2])
	g.smoke_cd=a[j+3]
	g.service=a[j+4]
	g.under_fire=a[j+5]
	g.max_reload=a[j+6]
	if h.cooldown>0. and a[j+7]<=0. and h.alive:g.sound.play("load",1.,.73)
	h.cooldown=a[j+7]
	op.respawn_left=a[j+8]
	if not h.alive:
		op.respawns[h]=op.respawn_left
		op._check_spawn()
	else:op.respawns.erase(h)
	g.fired=int(a[j+9])
	g.hits=int(a[j+10])
	g.kills=int(a[j+11])
	op.deaths=int(a[j+12])
	h.danger_left=a[j+13]
	h.suppress=a[j+14]
	op.supply_time=a[j+15]
	op.supply_site=int(a[j+16])
	op.support_eta=a[j+17]
	op.reinforcements=int(a[j+18])
	h.load_parts(Array(a.slice(j+19,j+23)))
	g.switcher.sync_pending(g,h,int(a[j+23]))
	h.abandoning=a[j+24]
	g.zone_range=h.position.distance_to(op.locations[op.selected])
	if initial and n.peer:
		n.send(1,["on_field"])
		n.peer.host.flush()

func _pose(dt):
	if last_world.is_empty():return
	var a=last_world
	# Slew rather than jump when a burst arrives. Clock and delay changes
	# together should account for at most a few percent of vehicle speed.
	var correction=clampf(clock_error*dt*1.8,-dt*.022,dt*.022)
	clock_error-=correction
	pose_clock+=dt+correction
	# Smooth other vehicles against a short history. Leave the local turret,
	# camera, damage and score on the most recent authoritative tick.
	buffered_delay=move_toward(buffered_delay,clampf(.018+1.55*gap_jitter,.018,.106),dt*.014)
	var at=pose_clock-buffered_delay
	var left=history[0]
	var right=a
	for frame in history:
		if frame[2]<=at:left=frame
		if frame[2]>=at:
			right=frame
			break
	var mix=clampf((at-left[2])/maxf(.001,right[2]-left[2]),0.,1.)
	var ahead=clampf(at-a[2],0.,.195)
	var lead=clampf(pose_clock-a[2]+.035,0.,.175)
	var j=HEADER
	for u in g.units:
		if u.alive:
			var own=u==g.hero
			var blend=1.-exp(-dt*(31. if own else 34.))
			var pos=Vector3(a[j],u.position.y,a[j+1])
			var yaw=a[j+2]
			var future=lead if own else ahead
			if not own and at<=a[2] and left[j+8]>0. and right[j+8]>0. and left[j+12]==a[j+12] and right[j+12]==a[j+12] and absf(left[j]-a[j])<8. and absf(left[j+1]-a[j+1])<8.:
				pos.x=lerpf(left[j],right[j],mix)
				pos.z=lerpf(left[j+1],right[j+1],mix)
				yaw=lerp_angle(left[j+2],right[j+2],mix)
			pos+=Vector3.FORWARD.rotated(Vector3.UP,yaw)*u.speed*future
			u.position=u.position.lerp(pos,blend)
			u.yaw=lerp_angle(u.yaw,yaw+u.turn*future,blend)
			u.ground(g.field,dt)
			u.model.animate_drive(u.speed-u.turn*1.3,u.speed+u.turn*1.3,dt)
			if u!=g.hero:
				u.model.turret.rotation.y=lerp_angle(u.model.turret.rotation.y,a[j+5],blend)
				u.model.gun.rotation.x=lerpf(u.model.gun.rotation.x,a[j+6],blend)
				u.model.gun.rotation.y=lerpf(u.model.gun.rotation.y,a[j+7],blend)
			u.distance=u.position.distance_to(g.hero.position)
			if u.distance<78. and u.position.distance_squared_to(u.last_print)>.057:
				g.field.stamp(u.position,u.basis)
				u.last_print=u.position
			if absf(u.speed)>.1:g.field.crush(u.position)
		j+=STRIDE

func present(dt,gas,steer,brake,trigger,repair,save):
	interval+=dt
	since_snap=(Time.get_ticks_msec()-last_snap_ms)*.001 if last_snap_ms>=0 else since_snap+dt
	var firing=trigger and not g.scanning and g.hero.alive
	var pressed=firing and not trigger_down
	trigger_down=firing
	pending_fire=pending_fire or firing
	g.kick_timer+=dt
	g.hit_timer+=dt
	g.hero.blink=maxf(0.,g.hero.blink-dt)
	g.advance_feedback(dt)
	g.report_timer=maxf(0.,g.report_timer-dt)
	g.radio_time=maxf(0.,g.radio_time-dt)
	g.feedback_time=maxf(0.,g.feedback_time-dt)
	_pose(dt)
	g.process_shells(dt)
	if g.hero.alive:g.aim_camera(dt)
	else:
		g.camera.position=g.hero.position+Vector3.UP*7.+Vector3.BACK.rotated(Vector3.UP,g.aim_yaw)*12.
		g.camera.look_at(g.hero.position+Vector3.UP*1.2)
		g.camera.fov=51.
	if since_snap>1.:g.message("同步中，等待房主信号",1.)
	var changed=last_controls!=Vector2(gas,steer) or last_brake!=brake or last_kind!=g.round_kind or last_abandon!=g.abandon_held
	if pressed or changed or interval>=1./INPUT_HZ:
		last_controls=Vector2(gas,steer)
		last_brake=brake
		last_kind=g.round_kind
		last_abandon=g.abandon_held
		interval=0. if pressed or changed else fmod(interval,1./INPUT_HZ)
		sequence+=1
		var flags=int(brake)+int(pending_fire)*2+int(repair)*4+int(save)*8+last_kind*SELECTED_HE+int(last_abandon)*ABANDON
		var target=g.held_aim if g.scanning else g.reticle
		if not g.hero.alive:target=g.hero.position
		var controls=PackedFloat32Array([0.,sequence,gas,steer,flags,target.x,target.y,target.z,op.spawn_choice])
		if pressed and n.enhanced.has(1) and last_seq>=0:
			tap_sequence=sequence
			tap_world=last_seq
			tap_kind=last_kind
			tap_aim=target
		if sequence-tap_sequence<TAP_COPIES:
			controls[4]+=tap_kind*TAPPED_HE
			controls.append_array(PackedFloat32Array([tap_sequence,tap_world,tap_aim.x,tap_aim.y,tap_aim.z]))
		var packet=controls.to_byte_array()
		packet[0]=0x57
		packet[1]=0x43
		n.packet(1,packet,true)
		if pressed or changed:n.peer.host.flush()
		count_out+=1
		pending_fire=false

func _clear_tracer(shooter):
	# Effects are reliable and ordered, so the oldest matching shot ends first.
	for i in g.missiles.size():
		if g.missiles[i].owner==shooter:
			g.flight.store_tracer(g.missiles[i].node)
			g.missiles.remove_at(i)
			return

func effect(d:Array):
	if d.size()<3:return
	var u=units.get(int(d[2]))
	if not u:return
	match d[1]:
		"ram":
			if d.size()!=8 or not _finite_vec(d[4]) or not _finite_vec(d[5]):return
			var other=units.get(int(d[3]))
			if other and other!=u:g.field.structures.present_ram(g,u,other,_v(d[4]),_v(d[5]),int(d[6]),int(d[7]))
		"burst":
			if d.size()!=9 or not _finite_vec(d[3]) or not d[8] is Dictionary:return
			var report:Dictionary=d[8]
			for key in ["grade","zone","facing","part","id","type","loss","distance","friendly_loss"]:
				if report.has(key):report[key]=int(report[key])
			_clear_tracer(u)
			g.burst_presentation(_v(d[3]),u,int(d[4]),int(d[5]),int(d[6]),bool(d[7]),report)
		"fired":
			if d.size()!=7 or not _finite_vec(d[3]) or not _finite_vec(d[4]) or d[6] not in [0,1,0.,1.]:return
			var kind=int(d[6])
			var pos=_v(d[3])
			var dir=_v(d[4])
			var impulse=g.FleetData.IMPULSE[u.profile]
			g.fx.cannon(pos,dir,impulse)
			g.sound.cannon(u.profile,u.position.distance_to(g.hero.position),g.pan(pos),u==g.hero,kind)
			u.kick()
			var node=g.flight.take(kind)
			g.flight.pose_tracer(node,pos,Vector3.ZERO)
			g.missiles.append({"node":node,"kind":kind,"last":pos,"origin":pos,"vel":dir*d[5],"age":0.,"owner":u,"credited":u==g.hero,"passed":false})
			if u==g.hero:
				g.kick_timer=0.
				g.kick_size=impulse
				g.kick_side=sin(g.fired*2.399+u.profile)
				g.shake=.76*impulse
				g.flash=.19*impulse
				g.report_timer=0.
				g.flight.pressure=maxf(g.flight.pressure,.51*impulse)
		"impact":
			var shooter=units[int(d[3])]
			_clear_tracer(shooter)
			var pos=_v(d[4])
			var normal=_v(d[5])
			var vel=_v(d[6])
			var grade=int(d[7])
			var region=int(d[8])
			var zone=int(d[9])
			var face=int(d[10])
			u.bump(vel,grade)
			u.model.mark_contact(pos,normal,region,grade)
			g.fx.contact(pos,normal,vel,grade)
			g.sound.contact(grade,pos.distance_to(g.hero.position),g.pan(pos),u==g.hero)
			if u==g.hero:
				g.hit_timer=0.
				g.hit_dir=atan2(vel.x,vel.z)
				g.shake=1.35 if grade>=2 else .7
				g.flash=.16 if grade>=2 else .09
				g.hit_sway=clampf(vel.normalized().dot(g.camera.basis.x),-1.,1.)*g.shake
				u.blink=.36 if grade>=2 else 0.
				g.event(g.Contact.OUTCOME[grade]+"   /   "+g.zone_label(zone,face,u.profile)+("   −%d"%int(d[11]) if d[11]>0 else ""),1 if grade<2 else 2)
			elif shooter==g.hero and u.enemy:
				g.sound.crew.confirmation(grade,bool(d[14]))
				g.report={"id":u.code,"grade":grade,"part":region,"zone":zone,"type":u.profile,"facing":face,"loss":int(d[11]),"distance":int(d[12]),"effect":d[13],"down":d[14]}
				g.report_timer=2.9
				g.flight.grade_timer=.32
		"down":
			var pos=_v(d[5])+Vector3.UP*1.6
			g.fx.blast(pos,"hit" if d[4] else "kill")
			if d[4]:g.secondaries.append({"at":pos,"left":.38})
			else:g.sound.spatial("boom",pos.distance_to(g.hero.position),g.pan(pos))
			g.fx.fire(pos,1.15 if d[4] else .86,true)
			if int(d[3])==g.hero.code and u.enemy:
				if g.report.get("id",-1)==u.code:
					g.report.down=true
					g.report.effect="弹药殉爆" if d[4] else "击毁"
				g.event("击毁   /   "+g.FleetData.CODE[u.profile],1)
		"smoke":
			g.fx.smoke(_v(d[3]))
			if u==g.hero:g.event("烟幕展开   /   12 s")
