extends RefCounted
## A deterministic site owns all its blockers and one mesh or one batched instance.
## The original layout remains immutable so a rematch can reuse the entire field.
const Collapse=preload("res://collapse.gd")
const STRENGTH={
	"crates":72,"drums":86,"hay":62,"timber":92,"lookout":155,"shed":165,
	"hut":230,"ruin":180,"barn":310,"farm":365,"adobe":345,"house":455,
	"balcony":490,"dome":600,"mill":510,"watertower":530,"gatehouse":700,
	"freight":395,"depot":565,"factory":870,"church":920,"stack":690,"manor":1050
}
const LABEL={
	"crates":"木箱","drums":"油桶","hay":"草垛","timber":"木障","lookout":"哨所","shed":"棚屋",
	"hut":"木屋","ruin":"残墙","barn":"谷仓","farm":"农舍","adobe":"土屋","house":"民房",
	"balcony":"楼房","dome":"穹顶屋","mill":"风车","watertower":"水塔","gatehouse":"门楼",
	"freight":"货运设施","depot":"仓库","factory":"厂房","church":"教堂","stack":"烟囱","manor":"庄园"
}
enum Cause { AP, HULL, HE, BLAST }
var sites=[]
var by_box={}
var by_center={}
var by_origin={}
var changed={}
var moving=[]
var map_dirty=false
var contact_locks={}

static func key(x,z)->Vector2i:
	return Vector2i(roundi(x*100.),roundi(z*100.))

func register(box:AABB,kind:String,node=null,extra=[],visual=Vector2.INF):
	var id=sites.size()
	var center=box.get_center()
	var boxes=[box]+extra
	var max_hp=STRENGTH[kind]
	var token=key(center.x,center.z)
	by_center[token]=id
	for part in boxes:by_box[part]=id
	var site={"id":id,"kind":kind,"boxes":boxes,"box":box,"hp":max_hp,"cap":max_hp,
		"node":node,"batch":null,"slot":-1,"pose":Transform3D.IDENTITY,"rubble":null,"last":center,"normal":Vector3.UP}
	if node:site.pose=node.transform
	else:by_origin[token if visual==Vector2.INF else key(visual.x,visual.y)]=id
	sites.append(site)

func bind_batch(batch,transforms):
	for i in transforms.size():
		var p=transforms[i].origin
		var id=by_origin.get(key(p.x,p.z),-1)
		if id<0:continue
		var s=sites[id]
		s.batch=batch
		s.slot=i
		s.pose=transforms[i]
		by_origin.erase(key(p.x,p.z))

func fallen_at(x,z)->bool:
	var id=by_center.get(key(x,z),-1)
	return id>=0 and sites[id].hp==0

func snapshot():
	var result=[]
	for id in changed:
		var s=sites[id]
		result.append([id,s.hp,s.last,s.normal,key(s.box.get_center().x,s.box.get_center().z)])
	return result

func restore(g,rows):
	if not rows is Array:return
	for row in rows:
		if not row is Array or row.size()!=5 or not row[0] is int or row[0]<0 or row[0]>=sites.size():continue
		if not row[1] is int or not row[2] is Vector3 or not row[3] is Vector3 or not row[4] is Vector2i:continue
		if not row[2].is_finite() or not row[3].is_finite():continue
		var s=sites[row[0]]
		if by_center.get(row[4],-1)!=s.id:continue
		apply_state(g,s.id,row[1],row[2],row[3],Cause.AP,null,0,true)

func reset(g):
	contact_locks.clear()
	moving.clear()
	var rebuild=false
	for id in changed:
		var s=sites[id]
		if s.rubble:
			s.rubble.restore()
			s.rubble=null
			rebuild=true
		s.hp=s.cap
	changed.clear()
	if rebuild:
		g.index_world()
		map_dirty=true

func advance(g,dt):
	if map_dirty:
		if "ui" in g and g.ui:g.ui.rebuild_map()
		map_dirty=false
	for i in range(moving.size()-1,-1,-1):
		if moving[i].advance(dt):moving.remove_at(i)
	# Hold a contact until the hulls separate. Repeated solver passes never farm damage.
	for pair in contact_locks.keys():
		var l=contact_locks[pair]
		if not is_instance_valid(l.a) or not l.a.alive or g.time<l.start:
			contact_locks.erase(pair)
			continue
		if g.time-l.start<.32:continue
		var separated=true
		if l.b!=null:
			if is_instance_valid(l.b) and l.b.alive:
				var gap=1.585*(l.a.hull_width+l.b.hull_width)+.28
				for i in [-1.,1.]:
					for j in [-1.,1.]:
						var diff=l.a.position+l.a.forward()*i*1.26*l.a.hull_length-l.b.position-l.b.forward()*j*1.26*l.b.hull_length
						if Vector2(diff.x,diff.z).length_squared()<gap*gap:separated=false
		else:
			for b in sites[l.id].boxes:
				for i in [-1.,0.,1.]:
					var p=l.a.position+l.a.forward()*i*1.42*l.a.hull_length
					var off=p-p.clamp(b.position,b.end)
					if Vector2(off.x,off.z).length()<1.53*l.a.hull_width+.28:separated=false
		if separated:contact_locks.erase(pair)

func authoritative(g)->bool:
	if g.net and g.net.state=="battle":return g.net.hosting and g.mode in ["play","pause"]
	return g.mode=="play"

func shell(g,b,pair)->bool:
	if not authoritative(g):return false
	var p:Vector3=pair[0]
	var direct=by_box.get(pair[3],-1) if pair[3]!=null else -1
	var he=b.get("kind",g.RoundKind.AP)==g.RoundKind.HE
	if direct<0 and not he:return false
	# Projectiles keep the firing profile when a player swaps tanks.
	var profile=b.get("profile",b.owner.profile)
	var alpha=roundi(g.FleetData.round_damage(profile,int(he)))
	var power=clampi(roundi(alpha*(6.4 if he else 3.2)),82,1070)
	var splash={}
	if he:
		# Use the nearest surface, including secondary wings and towers.
		# Resolve cover before removing any blocker affected by this explosion.
		var origin=g.blast_origin(p,b.vel)
		for box in g.nearby_blocks(p):
			var id=by_box.get(box,-1)
			if id<0 or id==direct:continue
			var touch=p.clamp(box.position,box.end)
			var d=touch.distance_to(p)
			if d>=6.:continue
			var delta=(touch-origin).normalized()
			if d>.2 and not g.blast_clear(origin,touch-delta*.055):continue
			var amount=roundi(power*.39*(1.-smoothstep(.3,6.,d)))
			if amount>0 and (not splash.has(id) or amount>splash[id][0]):
				splash[id]=[amount,touch,g.flight.obstacle_normal(box,touch)]
	for id in splash:
		var hit=splash[id]
		damage(g,id,hit[0],hit[1],hit[2],Cause.BLAST,b.owner)
	if direct>=0:
		damage(g,direct,power,p,g.flight.obstacle_normal(pair[3],p),Cause.HE if he else Cause.AP,b.owner)
	return direct>=0 or not splash.is_empty()

func damage(g,id,amount,p,n,cause,source,recoil=0):
	if not authoritative(g):return
	var s=sites[id]
	if s.hp<=0 or amount<=0:return
	var hp=maxi(0,s.hp-amount)
	apply_state(g,id,hp,p,n,cause,source,recoil)
	if g.net and g.net.state=="battle":g.net.match_room.structure_fx(id,hp,p,n,cause,source,recoil)

func apply_state(g,id,hp,p,n,cause,source,recoil,silent=false):
	if id<0 or id>=sites.size():return
	var s=sites[id]
	if hp<0 or hp>=s.hp:return
	changed[id]=true
	s.hp=hp
	s.last=p
	s.normal=n
	var distance=p.distance_to(g.hero.position)
	if not silent and distance<420.:
		g.fx.scenery(p,n,-n,"wall")
		g.sound.scenery("wall",distance,g.pan(p))
		if distance<14.:g.shake=maxf(g.shake,.37)
	if hp==0:
		g.clear_footprint(s.boxes)
		map_dirty=true
		s.rubble=Collapse.new()
		var animate=not silent and p.distance_to(g.camera.position)<355.
		s.rubble.start(g,s,p,animate)
		if animate:moving.append(s.rubble)
		if not silent:
			g.sound.spatial("boom",distance,g.pan(p))
			g.shake=maxf(g.shake,.74*(1.-smoothstep(4.,39.,distance)))
	elif distance<425. or silent:
		g.flight.marks.stamp(p,n,"wall",g.field,1.15+1.22*(1.-float(hp)/s.cap))
	if not silent and source==g.hero:
		var text=LABEL[s.kind]+("倒塌" if hp==0 else "受损  ·  %d / %d"%[hp,s.cap])
		if cause==Cause.HULL:
			text="撞毁  ·  "+LABEL[s.kind] if hp==0 else "撞击  ·  "+text
			if recoil>0:text+="    自身 −%d"%recoil
			g.sound.crew.collision("breach" if hp==0 else "wall")
		else:
			text=("穿甲弹  ·  " if cause==Cause.AP else "高爆弹  ·  ")+text
			if s.cap>=180:g.sound.crew.structure(hp==0)
		g.impact_message(text,1 if hp==0 else 0,float(hp)/s.cap)

# Normal approach speed only. Reverse impacts work without a special case.
# This is an arcade balance curve in game units, not a real collision model.
func hull_vs_wall(g,u,box,point,n)->bool:
	var id=by_box.get(box,-1)
	if id<0:return false
	var s=sites[id]
	if s.hp<=0:return true
	if not u.alive or not authoritative(g):return false
	var speed=-u.speed*u.forward().dot(n)
	var pair=Vector2i(g.units.find(u),-1-id)
	if speed<=3. or contact_locks.has(pair):return false
	contact_locks[pair]={"a":u,"b":null,"start":g.time,"id":id}
	var weight=clampf(g.FleetData.MASS[u.profile]/40.,.25,3.)
	var amount=roundi((speed*speed-9.)*4.40*pow(weight,.72))
	if amount<=0:return false
	var broken=amount>=s.hp
	var resistance=clampf(float(s.hp)/maxf(amount,1.),.13,1.)
	var fraction=clampf((speed*speed-16.)*.00081*resistance/sqrt(weight),0.,.26)
	var recoil=mini(ceili(u.hp),roundi(u.max_hp*fraction))
	u.speed*=lerpf(.86,.39,resistance) if broken else .12
	point.y=g.field.h(point.x,point.z)+minf(1.05,(box.size.y-2.)*.53)
	damage(g,id,amount,point,n,Cause.HULL,u,recoil)
	u.bump(n,2)
	hurt(g,u,null,recoil)
	return broken

func ram(g,u,v,n,at):
	if not u.alive or not v.alive or not authoritative(g):return
	var a=g.units.find(u)
	var b=g.units.find(v)
	var pair=Vector2i(mini(a,b),maxi(a,b))
	if contact_locks.has(pair):return
	var f=u.forward()
	var h=v.forward()
	var closing=-(f*u.speed-h*v.speed).dot(n)
	if closing<=3.:return
	contact_locks[pair]={"a":u,"b":v,"start":g.time,"id":-1}
	var ma=g.FleetData.MASS[u.profile]
	var mb=g.FleetData.MASS[v.profile]
	# Project a shared impulse on each vehicle's permitted direction of travel.
	var impulse=closing*.89/(1./ma+1./mb)
	u.speed=clampf(u.speed+impulse*f.dot(n)/ma,-minf(5.3,u.max_speed*.75),u.max_speed)
	v.speed=clampf(v.speed-impulse*h.dot(n)/mb,-minf(5.3,v.max_speed*.75),v.max_speed)
	if u.enemy==v.enemy and not (g.skirmish and not g.campaign and g.friendly_fire):return
	var severity=minf((closing*closing-9.)*.00104,.69)
	var bias=clampf(pow(ma/mb,.70),.36,2.78)
	var left=mini(ceili(u.hp),roundi(u.max_hp*minf(.88,severity/bias)))
	var right=mini(ceili(v.hp),roundi(v.max_hp*minf(.88,severity*bias)))
	if left+right<=0:return
	present_ram(g,u,v,at,n,left,right)
	if g.net and g.net.state=="battle":g.net.match_room.ram_fx(a,b,at,n,left,right)
	# Resolve both sides even when the first vehicle is destroyed.
	hurt(g,v,u,right)
	hurt(g,u,v,left)

func hurt(g,victim,source,loss):
	if not victim.alive or loss<=0:return
	victim.hp=maxf(0.,victim.hp-loss)
	victim.blink=.36
	victim.active=true
	victim.stagger=maxf(victim.stagger,.29)
	victim.hit_pause=maxf(victim.hit_pause,.65)
	if victim==g.hero:
		g.under_fire=maxf(g.under_fire,.65)
		g.service=0.
	elif victim.remote_control and g.net.state=="battle" and g.net.match_room.remotes.has(victim):
		var pilot=g.net.match_room.remotes[victim]
		pilot.hit=maxf(pilot.hit,.65)
		pilot.fixing=0.
	if victim.hp<=0.:g.eliminate(victim,source,source==g.hero and victim.enemy,false)

func present_ram(g,u,v,p,n,left,right):
	var mine=g.hero==u or g.hero==v
	u.bump(n,2)
	v.bump(-n,2)
	g.fx.contact(p,n,-n,1)
	g.sound.contact(2,p.distance_to(g.hero.position),g.pan(p),mine)
	if mine:
		var own=left if g.hero==u else right
		var other=right if g.hero==u else left
		var label="敌车" if u.enemy!=v.enemy else "友车"
		g.shake=maxf(g.shake,.7)
		g.under_fire=maxf(g.under_fire,.65)
		g.sound.crew.collision("ram")
		g.impact_message("撞击    "+label+" −%d    自身 −%d"%[other,own])
