extends RefCounted
# Large skirmish manager. World coordinates are in the X/Z plane.
var NAMES=["西坡锯木场","东部补给站","教堂村","北山关口"]
var SITES=[Vector2(-250,210),Vector2(245,135),Vector2(0,-100),Vector2(0,-465)]
const LETTERS=["A","B","C","D"]
var BASE:=Vector2(0,510)
const ORDERS={"follow":"跟随","guard":"驻守","push":"推进","focus":"集火","patrol":"巡逻","hunter":"搜索"}
const RADIUS=40.
var g
var ai
var selected=0
var posted=null
var assignment=Vector3.ZERO
var owned=[false,false,false,false]
var progress=[0.,0.,0.,0.]
var contested=[false,false,false,false]
var occupied=[0,0,0,0]
var objectives=[]
var reinforcements=2
var order="follow"
var goal=Vector3.ZERO
var reload_timer=0.
var call_time=0.
var report_time=0.
var counter_time=-1.
var counter_id=-1
var countered=[false,false,false,false]
var friendly_kills=0
var side_score=0
var active_site=-1
var grade_timer=0.
var enemy_id=40
var support_eta=0.
var next_ally=36
var locations=[]
var count_timer=0.
var victor=0.
var station_wave=false
var station="北站"
const HOLD_EAST=22.
var rescue=0.
var backup_cd=0.
var sector=-1
var assault=0.

func point(q):
	return g.field.pos(q.x,q.y)

func free_pos(q):
	var k=g.open_cell(point(q))
	return g.field.pos(k.x*3.,k.y*3.)

func friend_at(q,code,profile=-1):
	var u=g.spawn(free_pos(q),PI if g.german() else .0,false,code,-1,profile)
	u.ally=true
	u.order="follow"
	u.role="escort"
	u.active=true
	u.destination=u.position
	u.patrol=u.position
	return u

func enemy_at(q,destination,command,site,profile=2):
	var p=free_pos(q)
	var dir=point(destination)-p
	enemy_id+=1
	if g.german():profile=5 if profile==3 else 4
	var u=g.spawn(p,atan2(-dir.x,-dir.z) if dir.length()>1. else PI,true,enemy_id,site,profile)
	u.order=command
	u.role="sentry" if command=="guard" else "rover"
	u.patrol=p
	u.destination=point(destination)
	u.leash=97. if command=="guard" else 161.
	u.active=true
	u.distance=p.distance_to(g.hero.position)
	return u

func setup(game):
	g=game
	if g.german():
		NAMES=["西林岔路","东侧坡地","冰河桥头","南线公路"]
		SITES=[Vector2(-157,-293),Vector2(129,-348),Vector2(38,-95),Vector2(0,510)]
		station="南线"
	elif g.east:
		NAMES=["风车农庄","南货场","冰河桥头","北站水塔"]
		SITES=[Vector2(-190,255),Vector2(215,180),Vector2(38,-95),Vector2(-78,-445)]
	ai=load("res://platoon_ai.gd").new()
	g.ammo=28 if g.hard else 38
	g.supply=2 if g.hard else 3
	g.smoke_charges=4
	reinforcements=1 if g.hard else 2
	g.aim_el=-.051
	for i in 4:locations.append(point(SITES[i]))
	if g.german():
		friend_at(Vector2(-89,-512),33)
		friend_at(Vector2(-66,-512),34,g.FleetData.STUG)
		friend_at(Vector2(-88,-535),35)
	else:
		friend_at(Vector2(-12,499),33)
		friend_at(Vector2(12,499),34)
		friend_at(Vector2(-12,521),35)
	for i in 4:
		var q=SITES[i]
		enemy_at(q+Vector2(-12,-11),q,"guard",i,3 if i>=2 else 2)
		enemy_at(q+Vector2(17,8),q,"guard",i,g.FleetData.STUG if g.east and i in [0,2] else 2)
		if i>=2:enemy_at(q+Vector2(-6,-55),q+Vector2(5,75),"patrol",i)
		if g.hard:enemy_at(q+Vector2(31,-31),q,"guard",i)
	if g.german():
		enemy_at(Vector2(-54,-356),Vector2(-72,-417),"patrol",0,3)
		enemy_at(Vector2(-127,-217),Vector2(136,-203),"patrol",1)
		enemy_at(Vector2(-182,-125),Vector2(236,-98),"patrol",2)
		enemy_at(Vector2(-104,368),Vector2(116,341),"patrol",3)
		g.message("从北站向南，先占西林岔路或东侧坡地。过桥后守住南线 22 秒。",8.)
	elif g.east:
		enemy_at(Vector2(8,342),Vector2(28,403),"patrol",0,3)
		enemy_at(Vector2(-125,189),Vector2(140,162),"patrol",1)
		enemy_at(Vector2(-182,-125),Vector2(236,-98),"patrol",2)
		enemy_at(Vector2(-166,-345),Vector2(136,-387),"patrol",3)
		g.message("先占风车农庄或南货场。经冰河桥头北上，守住北站 22 秒。",8.)
	else:
		enemy_at(Vector2(12,308),Vector2(21,403),"patrol",0)
		enemy_at(Vector2(-122,182),Vector2(128,141),"patrol",1)
		enemy_at(Vector2(-270,-128),Vector2(252,-113),"patrol",2)
		enemy_at(Vector2(-207,-328),Vector2(182,-320),"patrol",3)
		g.message("先占锯木场或补给站，再经教堂村向北。按 5 切换目标，3 下令推进。",8.)
	goal=locations[0]
	g.zone_range=goal.distance_to(g.hero.position)

func available(i):
	if i<2:return true
	if i==2:return owned[0] or owned[1]
	return owned[2]

func select_site(i):
	if not available(i):
		g.event("先占侧翼据点" if i==2 else "先控制"+NAMES[2])
		return
	selected=i
	goal=locations[i]
	g.zone_range=goal.distance_to(g.hero.position)
	g.sound.play("click")
	g.event(LETTERS[i]+"   /   "+NAMES[i],1)

func cycle():
	for k in range(1,5):
		var i=(selected+k)%4
		if available(i) and not owned[i]:
			select_site(i)
			return

func friends():
	var f=[]
	for u in g.units:
		if u.ally and u.alive:f.append(u)
	return f

func post_guard(p,announce=true):
	var available_units=friends()
	if available_units.is_empty():
		g.message("没有可调动的友车。",2.5)
		return
	available_units.sort_custom(func(a,b):return a.position.distance_squared_to(p)<b.position.distance_squared_to(p))
	if posted and posted.alive:
		posted.order="follow"
		posted.next_move=0.
	posted=available_units[0]
	assignment=p
	posted.order="guard"
	posted.destination=p
	posted.next_move=0.
	posted.think_timer=0.
	posted.route=PackedVector3Array()
	posted.waypoint=0
	if announce:g.message("%d 号车单独驻守。按 1 召回全排。"%posted.code,3.)

# The spotted enemy closest to the line of sight.
func aimed_foe():
	var target=null
	var angle=.18
	for foe in g.units:
		if not foe.enemy or not foe.alive or foe.spotted<=0.:continue
		var a=g.view_dir().angle_to(foe.position+Vector3.UP*1.4-g.camera.position)
		if a<angle:
			target=foe
			angle=a
	return target

func issue(key,marker=null):
	if key in [7,8]:
		post_guard(locations[selected])
		return
	if key==2 and marker!=null:
		post_guard(marker)
		return
	if key==1:posted=null
	if key==5:
		cycle()
		return
	if key==6:
		support()
		return
	var command=["","follow","guard","push","focus"][key]
	var destination=locations[selected] if key==3 else g.hero.position
	if marker!=null:destination=marker
	if key==4:
		var target=aimed_foe()
		if target==null:
			g.event("将准星移向已发现的敌车")
			return
		g.priority_target=target
		destination=target.position
	else:g.priority_target=null
	order=command
	for u in friends():
		if u==posted:continue
		u.order=command
		u.destination=destination
		u.next_move=0.
		u.think_timer=0.
		u.route=PackedVector3Array()
		u.waypoint=0
	var label=["","全排跟随，保持队形。","就地驻守，守住当前区域。","全排向 "+NAMES[selected]+" 推进。","集中攻击标记目标。"][key]
	if marker!=null:label="命令已收到，向地图标记移动并驻守。"
	g.message(label,3.8)

func support():
	if reinforcements<=0:
		g.event("预备队已用尽")
		return
	if support_eta>0.:
		g.event("增援途中   %d s"%ceili(support_eta))
		return
	if friends().size()>=3 and g.supply>=2 and g.ammo>15:
		g.event("编队满员，补给充足")
		return
	reinforcements-=1
	support_eta=12.
	g.message("后方已收到请求。增援预计 12 秒后到达。",4.)

func supply_drop():
	var list=friends()
	var h=g.hero
	var q=Vector2(h.position.x,h.position.z)
	var count=0
	for i in mini(2,3-list.size()):
		var off=Vector2(-14 if i==0 else 14,49).rotated(-h.yaw)
		var unit=friend_at((q+off).clamp(Vector2(14,10)-g.limits,g.limits-Vector2(14,10)),next_ally)
		next_ally+=1
		unit.destination=locations[selected]
		count+=1
	g.supply+=1
	g.ammo+=8
	g.smoke_charges+=1
	g.message("增援已到，补充 %d 辆友车和一批物资。"%count)

func takeover():
	if g.hard or rescue>0.:return false
	var list=friends()
	if list.is_empty():return false
	list.sort_custom(func(a,b):return a.hp>b.hp)
	var old=g.hero
	old.model.visible=true
	g.hero=list[0]
	if posted==g.hero:posted=null
	g.hero.ally=false
	g.max_reload=maxf(g.hero.cooldown,g.hero.Fleet.CYCLE[g.hero.profile])
	g.hero.distance=0.
	g.hero.reload_cue=g.hero.cooldown<1.1
	g.reset_view_effects()
	g.zoom=0
	g.scanning=false
	g.aim_yaw=g.hero.yaw
	g.aim_el=-.047
	g.service=0.
	g.ammo=maxi(10,g.ammo)
	g.aim_camera(.06)
	rescue=7.
	g.message("座车被毁。指挥权转移至 %d 号车。"%g.hero.code,5.5)
	return true

func capture(i):
	owned[i]=true
	progress[i]=8.
	g.ammo+=6
	g.smoke_charges+=1
	if i==0:
		reinforcements+=1
		g.supply+=1
	if i==1:
		g.ammo+=8
		g.supply+=2
	g.hero.heal(.18)
	for u in friends():
		if u.position.distance_to(locations[i])<95.:
			u.heal(.28)
			u.ready_gear()
	g.message(NAMES[i]+"已控制。"+["预备队增加一个名额。","已取得额外补给。","向"+NAMES[3]+"前进。","道路已开放。"][i],5.)
	if i<2 and not g.hard and (not posted or not posted.alive) and friends().size()>=2:
		post_guard(locations[i],false)
		g.event("%d 号车留守    /    按 1 召回"%posted.code,1,4.)
	if not countered[i] and i<3:
		countered[i]=true
		counter_time=12.
		counter_id=i
	if i<3:
		if not owned[0] and not owned[1]:select_site(0)
		elif owned[2]:select_site(3)
		else:select_site(2)
		if order=="push":order="guard"
	if i==3 and g.east:
		g.message("守住"+station+" 22 秒。争夺期间暂停计时。",5.)
		if not station_wave:
			station_wave=true
			for side in [-1,1]:
				enemy_at(SITES[3]+Vector2(96*side,71 if g.german() else -83),SITES[3],"push",3)

func counter():
	var i=counter_id
	var q=SITES[i]
	var v=[Vector2(-152,26),Vector2(151,-34),Vector2(-155,-12)][i]
	enemy_at(q+v,q,"push",i)
	if i==2 or g.hard:enemy_at(q-v,q,"push",i)
	g.message("敌方增援正向"+NAMES[i]+"移动。可在地图上派车留守。",4.)
	counter_id=-1
	counter_time=-1.

func update(dt):
	rescue=maxf(0.,rescue-dt)
	g.zone_range=g.hero.position.distance_to(locations[selected])
	if support_eta>0.:
		support_eta-=dt
		if support_eta<=0.:supply_drop()
	if counter_time>0.:
		counter_time-=dt
		if counter_time<=0.:counter()
	if g.priority_target and not g.priority_target.alive:
		g.priority_target=null
		if order=="focus":issue(1)
	g.hostile_count=0
	for u in g.units:
		if u.enemy and u.alive:g.hostile_count+=1
	for i in 4:
		if not available(i) and not owned[i]:continue
		var us=0
		var them=0
		var center=locations[i]
		for u in g.units:
			if not u.alive or u.position.distance_squared_to(center)>RADIUS*RADIUS:continue
			if u.enemy:them+=1
			else:us+=1
		contested[i]=us>0 and them>0
		occupied[i]=us
		if them==0 and us>0 and not owned[i]:
			progress[i]+=dt*(1.+.14*mini(3,us-1))
			if progress[i]>=8.:capture(i)
		elif owned[i] and them>0 and us==0:
			progress[i]=maxf(0.,progress[i]-dt*.23)
			if progress[i]<=0.:
				owned[i]=false
				g.message(NAMES[i]+"失守。重新控制一条补给线。")
				if (not owned[0] and not owned[1]) or not available(selected):select_site(i if available(i) else 0)
		elif owned[i] and them==0:progress[i]=minf(8.,progress[i]+dt)
		elif not owned[i] and us==0:progress[i]=maxf(0.,progress[i]-dt*.38)
	if owned[3] and owned[2] and (owned[0] or owned[1]):
		if not g.east:
			g.finish_battle(true,"北部通道已开放")
		elif occupied[3]>0 and not contested[3]:
			victor+=dt
			if victor>=HOLD_EAST:g.finish_battle(true,station+"守备完成")
	elif not owned[3]:victor=0.
	if g.ammo==0 and support_eta<=0. and reinforcements<=0 and friends().is_empty() and g.missiles.is_empty():
		g.finish_battle(false,"装甲排失去战斗力")
