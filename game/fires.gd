extends RefCounted
## Indirect support called on a map position: naval gunfire on the straits and
## attack drones on the border. The host resolves every impact. A marker warns
## both sides before the first round lands, and smoke or movement defeats it.
const F=preload("res://fleet.gd")
const NAVAL:=0
const DRONE:=1
const REACH:=[540.,460.]
const COOLDOWN:=[36.,44.]
const BLAST:=9.5
const CLOSE:=46.
const DRONE_CLIMB:=46.
const DRONE_SPEED:=62.

class Mission:
	var kind:=0
	var at:=Vector3.ZERO
	var enemy:=false
	var owner=null
	var credited:=false
	var age:=0.
	var delay:=5.
	var shots:=[]
	var heavy:=false
	var from:=Vector3.ZERO
	var target=null
	var node:MeshInstance3D
	var ring:MeshInstance3D
	var span:=14.
	var live:=true

var g
var missions:Array[Mission]=[]
# Seconds until a warship's battery, or a side's drone team, is ready again.
var ready:={}
var _enemy_call:=0.
var _friend_call:=0.
var _rng:=RandomNumberGenerator.new()

func _init(game):
	g=game
	_rng.seed=g.roster_seed^0x51c3
	_enemy_call=_rng.randf_range(38.,60.)
	_friend_call=_rng.randf_range(38.,60.)

func kind()->int:
	if g.campaign or not g.skirmish:return -1
	if g.sea!=null:return NAVAL
	return DRONE if g.arena_loaded==9 else -1

# Every ship has its own battery timer. Drones share one crew per side.
func _battery(caller,at:Vector3):
	var best=null
	var closest:float=REACH[NAVAL]
	for v in g.units:
		if not v.naval or not v.alive or v.enemy!=caller.enemy or ready.get(v,0.)>0. or v.wear[1]==3:continue
		var d:float=v.position.distance_to(at)
		if d<closest:
			closest=d
			best=v
	return best

func wait(caller)->float:
	if kind()==DRONE:return ready.get(int(caller.enemy),0.)
	var least:=INF
	for v in g.units:
		if v.naval and v.alive and v.enemy==caller.enemy:least=minf(least,ready.get(v,0.))
	return least

func refusal(caller,at:Vector3)->String:
	var mode:=kind()
	if mode<0:return "本地图没有火力支援"
	if not caller.alive:return "座车复活后可呼叫支援"
	if caller.position.distance_to(at)<CLOSE and not caller.naval:return "目标过近，危及己车"
	if mode==DRONE:
		if ready.get(int(caller.enemy),0.)>0.:return "无人机准备中   %d s"%ceili(ready[int(caller.enemy)])
		return "" if caller.position.distance_to(at)<=REACH[DRONE] else "超出无人机航程"
	if wait(caller)==INF:return "己方舰艇均不在位"
	if wait(caller)>0.:return "舰炮装填中   %d s"%ceili(wait(caller))
	return "" if _battery(caller,at) else "目标超出舰炮射程"

func call_in(caller,at:Vector3,credited:=false)->String:
	var reason:=refusal(caller,at)
	if reason!="":return reason
	at.y=maxf(g.field.h(at.x,at.z),0. if kind()==NAVAL else -99.)
	var m:=Mission.new()
	m.kind=kind()
	m.at=at
	m.enemy=caller.enemy
	m.owner=caller
	m.credited=credited
	if m.kind==NAVAL:
		var ship=_battery(caller,at)
		ready[ship]=COOLDOWN[NAVAL]*(g.ops.convoy.battery(caller.enemy) if g.ops.convoy else 1.)
		m.heavy=ship.profile in F.HEAVY_SHIPS
		m.from=ship.position+Vector3.UP*4.
		m.delay=4.6
		m.span=17. if m.heavy else 13.
		for i in (6 if m.heavy else 5):
			var r:=sqrt(_rng.randf())*(m.span-3.)
			var q:=Vector2.from_angle(_rng.randf()*TAU)*r
			m.shots.append([q.x,q.y,m.delay+i*.46+_rng.randf_range(0.,.14)])
	else:
		ready[int(caller.enemy)]=COOLDOWN[DRONE]
		m.span=7.
		m.target=_nearest(at,not caller.enemy,16.)
		var home:Vector2=g.field.rival if caller.enemy else g.field.home
		var back:=(Vector2(caller.position.x,caller.position.z)*.55+home*.45)
		m.from=g.field.pos(back.x,back.y)+Vector3.UP*DRONE_CLIMB
		m.delay=clampf(m.from.distance_to(at)/DRONE_SPEED,3.4,7.5)
		m.shots=[[0.,0.,m.delay]]
	_show(m)
	missions.append(m)
	if g.net.hosting and g.net.state=="battle":
		var room=g.net.match_room
		room.emit(["strike",caller.code,m.kind,m.enemy!=false,room._vec(m.at),room._vec(m.from),m.delay,m.span,m.shots,m.target.code if m.target else -1])
	_announce(m)
	return ""

func _nearest(at:Vector3,enemy:bool,radius:float):
	var best=null
	var closest:=radius*radius
	for u in g.units:
		if not u.alive or u.enemy!=enemy:continue
		var d:float=u.position.distance_squared_to(at)
		if d<closest:
			closest=d
			best=u
	return best

func _announce(m:Mission):
	if not m.enemy:
		if m.owner==g.hero:g.event("舰炮支援已呼叫   /   %d 秒后落弹"%roundi(m.delay) if m.kind==NAVAL else "无人机已出动   /   %d 秒后到达"%roundi(m.delay),1,2.6)
	elif g.hero.alive and g.hero.position.distance_to(m.at)<m.span+26.:
		g.event("敌方舰炮来袭，立即离开红圈" if m.kind==NAVAL else "敌方无人机接近，放烟幕或离开红圈",2,3.)
		g.sound.play("radio",1.,1.19)

# Received by a guest: identical picture, no damage.
func mirror(d:Array):
	var caller=g.net.match_room.units.get(int(d[2]))
	if not caller:return
	var m:=Mission.new()
	m.kind=int(d[3])
	m.owner=caller
	m.enemy=caller.enemy
	m.at=Vector3(d[5][0],d[5][1],d[5][2])
	m.from=Vector3(d[6][0],d[6][1],d[6][2])
	m.delay=d[7]
	m.span=d[8]
	m.shots=d[9]
	m.target=g.net.match_room.units.get(int(d[10]))
	if m.kind==DRONE:ready[int(m.enemy)]=COOLDOWN[DRONE]
	else:
		var ship=_nearest(m.from,m.enemy,60.)
		if ship:ready[ship]=COOLDOWN[NAVAL]
	_show(m)
	missions.append(m)
	_announce(m)

func _show(m:Mission):
	m.ring=MeshInstance3D.new()
	var disc:=PlaneMesh.new()
	disc.size=Vector2.ONE*(m.span*2.5)
	disc.subdivide_width=14
	disc.subdivide_depth=14
	m.ring.mesh=disc
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://strike.gdshader")
	mat.set_shader_parameter("tint",Color("#e0452a") if m.enemy else Color("#f0c14a"))
	m.ring.material_override=mat
	m.ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.ring.position=m.at+Vector3.UP*1.1
	g.fx.add_child(m.ring)
	if m.kind==DRONE:
		m.node=MeshInstance3D.new()
		m.node.mesh=preload("res://armory.gd").drone()
		m.node.position=m.from
		m.node.scale=Vector3.ONE*1.7
		g.fx.add_child(m.node)

func _close(m:Mission):
	m.live=false
	if is_instance_valid(m.ring):m.ring.queue_free()
	if m.node and is_instance_valid(m.node):m.node.queue_free()

func advance(dt:float,authority:=true):
	for key in ready.keys():
		ready[key]=maxf(0.,ready[key]-dt)
	for m in missions:
		m.age+=dt
		if is_instance_valid(m.ring):
			m.ring.material_override.set_shader_parameter("progress",clampf(m.age/m.delay,0.,1.))
		if m.kind==DRONE and m.live:_fly(m,dt)
		for i in range(m.shots.size()-1,-1,-1):
			if m.age<m.shots[i][2]:continue
			var shot:Array=m.shots[i]
			m.shots.remove_at(i)
			_land(m,m.at+Vector3(shot[0],0.,shot[1]),authority)
			if g.mode!="play":return
		if m.shots.is_empty():_close(m)
	missions=missions.filter(func(m):return m.live)
	if authority and g.mode=="play":_command(dt)

# The drone tracks its mark until the last second, unless smoke hides it.
func _fly(m:Mission,dt:float):
	if m.target and m.target.alive and m.age<m.delay-.9:
		var p:Vector3=m.target.position
		if not _screened(p) and p.distance_to(m.at)<34.:
			m.at=m.at.move_toward(p,dt*8.5)
			m.ring.position=m.at+Vector3.UP*1.1
	var t:=clampf(m.age/m.delay,0.,1.)
	var before:Vector3=m.node.position
	var p:=m.from.lerp(m.at+Vector3.UP*1.4,t)
	var crest:=maxf(m.from.y,m.at.y+DRONE_CLIMB*.8)
	p.y=lerpf(crest,m.at.y+1.4,smoothstep(.62,1.,t))
	p.x+=sin(m.age*3.1)*1.1*(1.-t)
	m.node.position=p
	var way:=p-before
	if way.length_squared()>.0001:
		m.node.basis=Basis(Vector3.UP,atan2(-way.x,-way.z))*Basis(Vector3.RIGHT,-.32-.9*smoothstep(.7,1.,t))
		m.node.scale=Vector3.ONE*1.7

func _screened(p:Vector3)->bool:
	for c in g.clouds:
		if Vector2(c.pos.x-p.x,c.pos.z-p.z).length()<9.5:return true
	return false

func _land(m:Mission,p:Vector3,authority:bool):
	var wet:bool=g.field.has_method("wet") and g.field.wet(p.x,p.z)
	p.y=0. if wet else g.field.h(p.x,p.z)
	var d:=p.distance_to(g.hero.position)
	if m.kind==DRONE and _screened(p):
		# Without a picture the operator misses wide of the cloud.
		p+=Vector3(_rng.randf_range(7.,11.)*(1. if _rng.randf()>.5 else -1.),0.,_rng.randf_range(-8.,8.))
		p.y=g.field.h(p.x,p.z)
	if wet:
		g.fx.splash(p,1.7 if m.heavy else 1.25)
	else:
		g.fx.heavy_burst(p+Vector3.UP*.7,1.12 if m.heavy else (.86 if m.kind==NAVAL else .74))
		g.fx.scenery(p,Vector3.UP,Vector3.DOWN,"dirt")
		g.flight.marks.stamp(p,Vector3.UP,"dirt",g.field)
	g.sound.spatial("boom",d,g.pan(p))
	g.shake=maxf(g.shake,.95*(1.-smoothstep(4.,75.,d)))
	if not authority:return
	var top:=(58. if m.kind==DRONE else (36. if m.heavy else 21.))
	var reach:=7.5 if m.kind==DRONE else BLAST
	for u in g.units:
		if not u.alive or u.enemy==m.enemy and u!=m.owner and not g.friendly_fire:continue
		var gap:float=p.distance_to(u.position)-(1.6 if not u.naval else u.beam)
		if u.naval:
			var f:Vector3=u.forward()*u.span
			gap=p.distance_to(Geometry3D.get_closest_point_to_segment(p,u.position-f,u.position+f))-u.beam
		if gap>=reach or u==m.owner and u.enemy==m.enemy and not g.friendly_fire and gap>4.:continue
		if g.block_contact(p+Vector3.UP*2.2,u.position+u.core,true)!=null:continue
		var share:=1.-maxf(0.,gap)/reach
		var loss:=roundf(top*share/F.GUARD[u.profile]**.66)
		if loss<2.:continue
		_wound(m,u,p,loss)
		if g.mode!="play":return

func _wound(m:Mission,u,p:Vector3,loss:float):
	u.hp=maxf(0.,u.hp-loss)
	u.blink=.36
	u.stagger=maxf(u.stagger,.6)
	u.trauma+=1
	u.active=true
	var part:=_rng.randi_range(2,3) if m.kind==NAVAL else _rng.randi_range(0,3)
	u.part_hit(part,roundf(loss*.8))
	u.bump(u.position+Vector3.UP-p,2)
	var foe:bool=u.enemy!=m.enemy
	if u==g.hero:
		g.shake=1.2
		g.under_fire=2.3
		g.service=0.
		g.hit_dir=atan2(u.position.x-p.x,u.position.z-p.z)
		g.event(("舰炮命中" if m.kind==NAVAL else "无人机命中")+"   −%d"%loss,2)
	elif m.credited and foe:
		g.event(("舰炮命中   /   " if m.kind==NAVAL else "无人机命中   /   ")+F.CODE[u.profile]+"   −%d"%loss,1)
	if foe:
		u.spotted=4.
		u.last_seen=u.position
	if g.net.hosting and g.net.state=="battle":
		if g.net.match_room.remotes.has(u):g.net.match_room.remotes[u].hit=2.3
		g.net.match_room.emit(["struck",u.code,m.owner.code,m.kind,roundi(loss)])
	if u.hp<=0.:g.eliminate(u,m.owner,m.credited and foe,false)

# Computer commanders call support on a remembered contact near a relay. On a
# human side the player keeps the call, so the battery is never taken away.
func _command(dt:float):
	_enemy_call-=dt
	if _enemy_call<=0.:
		_enemy_call=_rng.randf_range(24.,40.)*(.8 if g.hard else 1.15)
		if not _human(true):_auto(true)
	_friend_call-=dt
	if _friend_call<=0.:
		_friend_call=_rng.randf_range(40.,60.)
		if not _human(false):_auto(false)

func _human(enemy:bool)->bool:
	if not enemy and not g.hero.enemy:return true
	if g.net.state=="battle":
		for p in g.net.players:
			if p.online and (p.team==1)==enemy:return true
	return false

func _auto(enemy:bool):
	var pick=null
	var caller=null
	var best:=-INF
	for u in g.units:
		if u.enemy!=enemy or not u.alive or not u.line or not is_instance_valid(u.target) or not u.target.alive:continue
		var t=u.target
		var value:float=_rng.randf()*30.-absf(t.speed)*7.
		for v in g.units:
			if v.enemy==enemy and v.alive and not v.naval and v.position.distance_squared_to(t.position)<30.*30.:value-=200.
			if v.enemy!=enemy and v.alive and v.position.distance_squared_to(t.position)<24.*24.:value+=18.
		if value>best:
			best=value
			pick=t
			caller=u
	if pick and best>-60.:call_in(caller,pick.position+pick.forward()*pick.speed*2.2)

func draw_map(ui,center:Vector2,scale1:float):
	for m in missions:
		var q:Vector2=center+Vector2(m.at.x,m.at.z)*scale1
		var tint:=Color("#c33a22") if m.enemy else Color("#a87812")
		ui.draw_arc(q,maxf(6.,m.span*scale1),0.,TAU,28,tint,2.,true)
		ui.draw_line(q-Vector2(11,0),q+Vector2(11,0),tint,1.6,true)
		ui.draw_line(q-Vector2(0,11),q+Vector2(0,11),tint,1.6,true)
