extends RefCounted
## Orders below platoon level. The number keys address one recipient: the whole
## platoon, a squad, or hand-picked vehicles. A vehicle without an order of its
## own obeys the platoon order and otherwise chooses a relay itself.
const F=preload("res://fleet.gd")
const FOLLOW:=1
const GUARD:=2
const PUSH:=3
const FOCUS:=4
const FREE:=7
const STANCE:=9
const ENLIST:=10
const ALL:=-1
const PICKED:=3
const TAGS=["甲","乙","丙"]
const STANCES=["稳健","均衡","强攻"]
const STANCE_NOTES=["远距离交火，受损提前后撤","边打边进，重伤后撤","行进间不停车，濒毁才后撤"]
# Hull fraction at which a vehicle leaves for repairs.
const RETIRE=[.58,.40,.20]
const RETIRE_SHIP=[.55,.38,.20]
const LINGER:=10.
const MAX_LEGS:=6
# Third component of a leg: a relay, open ground or an exact position.
const GROUND:=-1
const EXACT:=-2

class Task:
	var key:=7
	var legs:Array[Vector3]=[]
	var leg:=0
	# Vehicles that received the same order share a stamp.
	var stamp:=0
	var squad:=-1
	var shift:=0
	var prior=null

	func copy()->Task:
		var t:=Task.new()
		t.key=key
		t.legs=legs.duplicate()
		t.stamp=stamp
		t.squad=squad
		return t

var g
# A weak link: the operation owns this object, and a strong one would keep every
# finished battle in memory.
var _op:WeakRef
var op:
	get:return _op.get_ref()
# Roster half that this computer commands. 1 only for a red guest.
var side:=0
var squads:={}
var tasks:={}
var charges:=[[null,null,null],[null,null,null]]
var scope:=ALL
var picked:Array=[]
var linger:=0.
var dirty:=false
# What the captain told the whole team, for display on a guest.
var team_key:=0
var team_site:=-1
var drag:=Vector2.INF
var cards:Array[Rect2]=[]
var stance_boxes:Array[Rect2]=[]
var _stamp:=0
var _brief_at:=0.

func _init(operation):
	_op=weakref(operation)
	g=op.g

static func team(u)->int:
	return int(u.code>=61)

static func rank(u)->int:
	return u.code-(61 if u.code>=61 else 32)

# ------------------------------------------------------------- squads

# Deal by value so that every squad gets its share of the heavy vehicles and,
# in an alliance, of both nations. Ships form a squad of their own.
static func deal(list:Array)->Dictionary:
	var tanks:=[]
	var ships:=[]
	for u in list:(ships if u.naval else tanks).append(u)
	var by_value:=func(a,b):
		if F.COST[a.profile]!=F.COST[b.profile]:return F.COST[a.profile]>F.COST[b.profile]
		return a.profile<b.profile if a.profile!=b.profile else a.code<b.code
	tanks.sort_custom(by_value)
	ships.sort_custom(by_value)
	var out:={}
	var rooms:=3 if ships.is_empty() else 2
	for i in tanks.size():out[tanks[i]]=i%rooms
	for i in ships.size():out[ships[i]]=i%3 if tanks.is_empty() else 2
	return out

func _seated(u)->bool:
	if g.net.state=="idle":return u==g.hero
	for p in g.net.players:
		if p.code==u.code:return true
	return false

func assemble():
	squads.clear()
	tasks.clear()
	for t in 2:
		# A computer opponent has no use for squads. A room may have a captain on each side.
		if t==1 and g.net.state!="loading":continue
		var list:=[]
		for u in op._crews:
			if team(u)==t and not _seated(u):list.append(u)
		squads.merge(deal(list))

func enroll(plan,t:int):
	var list:=[]
	for u in squads:
		if team(u)==t:list.append(u)
	var fresh:=deal(list)
	for u in list:squads[u]=plan.moves.get(rank(u),fresh[u])

func dismiss(u):
	squads.erase(u)
	tasks.erase(u)

func members(k:int,t:=-1)->Array:
	if t<0:t=side
	var out:=[]
	for u in squads:
		if squads[u]==k and team(u)==t:out.append(u)
	return out

func roster(t:=-1)->Array:
	if t<0:t=side
	return squads.keys().filter(func(u):return team(u)==t)

# ------------------------------------------------------------- recipient

func crew()->Array:
	if scope==ALL:return roster()
	if scope<PICKED:return members(scope)
	return picked.filter(func(u):return squads.has(u))

func _refresh():
	linger=LINGER
	if g.sound:g.sound.play("click")

func reset_scope():
	scope=ALL
	picked=[]

func leads()->bool:
	if g.net.state!="battle":return true
	var me=g.net.player(g.net.my_id)
	return me!=null and me.captain

func _refused()->bool:
	if leads():return false
	g.event("由队长指挥友军，按 5 切换目标")
	return true

func cycle():
	if _refused():return
	var from:=scope if scope<PICKED else ALL
	picked=[]
	for i in range(1,5):
		var next:=posmod(from+1+i,4)-1
		if next==ALL or not members(next).is_empty():
			scope=next
			break
	_refresh()

func select(list:Array,extend:=false):
	var next:Array=crew().duplicate() if extend and scope!=ALL else []
	for u in list:
		if not squads.has(u) or team(u)!=side:continue
		if extend and u in next and list.size()==1:next.erase(u)
		elif u not in next:next.append(u)
	picked=next
	scope=ALL if next.is_empty() else PICKED
	for k in 3:
		var whole:=members(k)
		if scope==PICKED and whole.size()==next.size() and whole.size()>1 and whole.all(func(u):return u in next):
			scope=k
			picked=[]
			break
	_refresh()

# Press once for the vehicle under the sight, again for the squad around it.
func pick_aimed():
	if _refused():return
	var best=null
	var angle:=.13 if g.zoom==0 else .06
	for u in roster():
		if not u.alive:continue
		var a:float=g.view_dir().angle_to(u.position+Vector3.UP*1.4-g.camera.position)
		if a<angle:
			best=u
			angle=a
	if best==null:
		g.event("将准星移向友车，再按 T")
		return
	if scope==PICKED and picked==[best] and members(squads[best]).size()>1:
		scope=squads[best]
		picked=[]
	else:
		scope=PICKED
		picked=[best]
	_refresh()

func tick(dt:float):
	if not g.show_map:
		drag=Vector2.INF
		if scope!=ALL:
			linger-=dt
			if linger<=0. or not g.hero.alive:reset_scope()
	if scope!=ALL and crew().is_empty():reset_scope()

func title()->String:
	if scope==ALL:return "全排"
	if scope<PICKED:return TAGS[scope]+"队"
	return "%d 号车"%picked[0].code if picked.size()==1 else "所选 %d 车"%picked.size()

# ------------------------------------------------------------- commands

func relay(i:int)->Vector3:
	return Vector3(op.SITES[i].x,op.SITES[i].y,i)

func key(code:int):
	if not g.hero.alive or squads.is_empty():return
	match code:
		KEY_X:cycle()
		KEY_T:
			if not g.show_map:pick_aimed()
		KEY_Z:
			if _refused():return
			var list:=crew()
			if list.is_empty():return
			var next:=posmod(list[0].stance+1,3)
			_send(STANCE,list,next,[],false)
			linger=LINGER
			g.message(title()+"  "+STANCES[next]+"。"+STANCE_NOTES[next]+"。",3.)

# Returns false when the order concerns the whole platoon.
func issue(k:int,marker=null,append:=false)->bool:
	if scope==ALL and not append or k not in [FOLLOW,GUARD,PUSH,FOCUS,FREE]:return false
	var list:=crew()
	if list.is_empty():
		reset_scope()
		return false
	if _refused() or not g.hero.alive:return true
	var legs:=[]
	if k==PUSH:legs=[relay(op.selected)]
	elif k==GUARD and marker!=null:legs=[Vector3(marker.x,marker.z,EXACT if list.size()==1 else GROUND)]
	elif k==FOCUS:
		if g.net.state=="battle":
			g.event("1 跟随   2 驻守   3 推进   7 自主")
			return true
		var foe=op.aimed_foe()
		if foe==null:
			g.event("将准星移向已发现的敌车")
			return true
		g.priority_target=foe
	_send(k,list,scope if scope<PICKED else -1,legs,append)
	linger=LINGER
	g.sound.play("click")
	g.message(title()+"  "+_reply(k,legs,append)+"。",3.)
	return true

func _reply(k:int,legs:Array,append:bool)->String:
	match k:
		FOLLOW:return "跟随座车"
		GUARD:
			if legs.is_empty():return "原地驻守"
			return "追加路径点" if append else "前往标记驻守"
		PUSH:return ("随后推进 " if append else "推进 ")+op.LETTERS[op.selected]+"  "+op.NAMES[op.selected]
		FOCUS:return "集火选定敌车，完成后恢复原任务"
	return "自主行动"

func enlist(k:int):
	if scope!=PICKED or _refused():return
	var list:=crew()
	if list.is_empty():return
	_send(ENLIST,list,k,[],false)
	g.message("%s 编入%s队。"%[title(),TAGS[k]],3.)
	scope=k
	picked=[]
	_refresh()

# A guest only asks. The host checks the sender and the values.
func _send(k:int,list:Array,value:int,legs:Array,append:bool):
	if g.net.state=="battle" and not g.net.hosting:
		var codes:=[]
		var flat:=[]
		for u in list:codes.append(u.code)
		for p in legs:flat.append_array([snappedf(p.x,.1),snappedf(p.y,.1),int(p.z)])
		g.net.send(1,["action","part",k,codes,value,flat,append])
		return
	carry(k,list,value,legs,append)

# Validate a request from another computer. Never trust its codes or points.
func request(p,d:Array):
	if d.size()!=7 or not p.captain or not d[2] is float or not d[3] is Array or not d[4] is float or not d[5] is Array or not d[6] is bool:return
	var k:=int(d[2])
	var value:=int(d[4])
	if k not in [FOLLOW,GUARD,PUSH,FREE,STANCE,ENLIST] or value<-1 or value>2:return
	if k in [STANCE,ENLIST] and value<0:return
	if d[3].size()>12 or d[5].size()>3 or d[5].size()%3!=0:return
	if k==PUSH and d[5].size()!=3:return
	var lead=g.net.match_room.units.get(p.code)
	if not lead or not lead.alive:return
	var legs:=[]
	for i in range(0,d[5].size(),3):
		for j in 3:
			if not d[5][i+j] is float or not is_finite(d[5][i+j]):return
		var s:=int(d[5][i+2])
		if s<EXACT or s>3 or absf(d[5][i])>g.limits.x or absf(d[5][i+1])>g.limits.y-8.:return
		legs.append(relay(s) if s>=0 else Vector3(d[5][i],d[5][i+1],s))
	if k==PUSH and legs[0].z<0:return
	var list:=[]
	for code in d[3]:
		if not code is float:return
		var u=g.net.match_room.units.get(int(code))
		if u and squads.has(u) and team(u)==p.team and u not in list:list.append(u)
	if not list.is_empty():carry(k,list,value,legs,d[6])

func carry(k:int,list:Array,value:int,legs:Array,append:bool):
	dirty=true
	match k:
		STANCE:
			for u in list:u.stance=value
		ENLIST:
			for u in list:
				squads[u]=value
				_inherit(u)
		_:order(list,k,legs,append,value)

func order(list:Array,k:int,legs:Array,append:=false,whole:=-1):
	_stamp+=1
	dirty=true
	var t:=team(list[0])
	var first:Task=null
	for u in list:
		if not op._crews.has(u):continue
		var next:=Task.new()
		var now:Task=tasks.get(u)
		if append and now==null:now=_platoon_task(t)
		if append and now and now.key in [GUARD,PUSH] and not now.legs.is_empty() and now.legs.size()-now.leg<MAX_LEGS:
			next=now.copy()
			next.legs=now.legs.slice(now.leg)
			# A vehicle that held its ground sets out from there.
			next.key=k
		next.stamp=_stamp
		next.squad=whole
		if next.legs.is_empty():next.key=k
		for p in legs:next.legs.append(p)
		if k==GUARD and legs.is_empty():next.legs=[Vector3(u.position.x,u.position.z,EXACT)]
		if k==FOCUS:next.prior=now if now and now.key!=FOCUS else (now.prior if now else null)
		if op.posted==u:op.posted=null
		if k==FREE and not _platoon_active(t):tasks.erase(u)
		else:tasks[u]=next
		_wake(u)
		if first==null:first=next
	if whole>=0 and k!=FOCUS:charges[t][whole]=null if k==FREE or first==null or first.key==GUARD and legs.is_empty() else first.copy()

# The platoon order as a task, so that a further leg can follow it.
func _platoon_task(t:int)->Task:
	var at:=Vector3.INF
	var k:=GUARD
	if g.net.state=="battle":
		var cmd:Dictionary=op.team_orders[t]
		k=cmd.get("key",0)
		if k in [GUARD,PUSH]:at=Vector3(cmd.at.x,cmd.at.y,op.SITES.find(cmd.at))
	elif op.assisted and op.order in ["push","guard"]:
		k=PUSH if op.order=="push" else GUARD
		var site:int=op.locations.find(op._marker)
		at=relay(site) if site>=0 else Vector3(op._marker.x,op._marker.z,GROUND)
	if not at.is_finite():return null
	var out:=Task.new()
	out.key=k
	out.legs=[at]
	return out

func _wake(u):
	var state=op._crews.get(u)
	if not state:return
	state.returning=false
	state.job=-1
	state.orders_at=0.
	u.next_move=0.

func _platoon_active(t:int)->bool:
	if g.net.state=="battle":return not op.team_orders[t].is_empty()
	return op.assisted

# A new order for the platoon replaces everything below it.
func clear(t:=0):
	for u in tasks.keys():
		if team(u)==t:tasks.erase(u)
	charges[t]=[null,null,null]
	dirty=true

func _inherit(u):
	var standing=charges[team(u)][squads[u]]
	if standing:tasks[u]=standing.copy()
	else:tasks.erase(u)
	_wake(u)

# A replacement crew rejoins its squad. A personal errand ends with the vehicle.
func lost(u):
	if not squads.has(u):return
	dirty=true
	var t:Task=tasks.get(u)
	if t and t.squad<0:_inherit(u)

func release_focus():
	for u in tasks.keys():
		if tasks[u].key!=FOCUS:continue
		var back=tasks[u].prior
		if back:tasks[u]=back
		else:tasks.erase(u)
		_wake(u)
	dirty=true

# ------------------------------------------------------------- execution

func leader(u):
	if g.net.state!="battle":return g.hero
	for p in g.net.players:
		if p.team==team(u) and p.captain:return g.net.match_room.units.get(p.code)
	return null

func _afloat(p:Vector3,foe:=false)->Vector3:
	var q:Vector2=g.sea.near_water(Vector2(p.x,p.z),foe)
	return Vector3(q.x,0.,q.y)

func _reached(u,p:Vector3)->bool:
	var i:=int(p.z)
	if i>=0:return op.owner[i]==(-1 if u.enemy else 1) and not op.contested[i]
	return Vector2(u.position.x,u.position.z).distance_to(Vector2(p.x,p.y))<(62. if u.naval else 24.)

func _go(u,state,job:int,command:String,spot:Vector3,slack:float):
	if state.job==job and u.order==command and u.destination.distance_squared_to(spot)<=slack*slack:return
	state.job=job
	state.hold_until=0.
	u.order=command
	u.destination=spot
	u.patrol=spot
	u.leash=22.
	u.route.clear()
	u.waypoint=0
	u.next_move=0.

# Returns false while the vehicle should act on its own.
func drive(u,state,t:Task)->bool:
	if t.key==FOCUS:
		if g.priority_target==null or not g.priority_target.alive:return false
		if u.order!="focus":
			var seen:Vector3=g.priority_target.last_seen
			_go(u,state,-1,"focus",_afloat(seen) if u.naval else seen,1.)
		return true
	if t.key==FOLLOW:
		var lead=leader(u)
		if lead==null or not lead.alive or lead==u:return false
		if not u.naval and g.net.state!="battle":
			if u.order!="follow" or state.job>=0:_go(u,state,-1,"follow",lead.position,0.)
			return true
		_hold(u,state,Vector2(lead.position.x,lead.position.z),t,"push",-1)
		return true
	if t.legs.is_empty():return false
	while t.leg<t.legs.size()-1 and _reached(u,t.legs[t.leg]):
		t.leg+=1
		dirty=true
	var p:=t.legs[t.leg]
	var last:=t.leg==t.legs.size()-1
	var command:="guard" if t.key==GUARD or last and _reached(u,p) else "push"
	_hold(u,state,Vector2(p.x,p.y),t,command,int(p.z))
	return true

func _hold(u,state,at:Vector2,t:Task,command:String,site:int):
	if u.naval:
		if site>=0:
			if state.job!=site or u.order!=command and u.order=="focus":_go(u,state,site,command,g.sea.post(u,site),1.)
			return
		var slot:=Vector2.ZERO if site==EXACT else Vector2.from_angle(u.code*2.4+t.shift*1.7)*34.
		var water:Vector2=g.sea.near_water(at+slot,u.enemy)
		_go(u,state,-1,"push",Vector3(water.x,0.,water.y),45.)
		return
	var offset:=Vector2.ZERO if site==EXACT and t.shift==0 else Vector2.from_angle(u.code*2.4+t.shift*1.7)*(9.+float(u.code%4)*2.)
	var spot:Vector3=op.free_pos((at+offset).clamp(Vector2(10,10)-g.limits,g.limits-Vector2(10,10)))
	if site<0 and u.position.distance_squared_to(spot)<144.:command="guard"
	_go(u,state,site if site>=0 else -1,command,spot,7.)

# ------------------------------------------------------------- opening plan

# Squads with a task assemble on the road to their first relay, at the same
# distances the automatic deployment uses. Escorts start around their leader.
func staging(row:Array,t:int,lead:Vector2)->Vector2:
	if row[2].is_empty():return lead
	var near:int=row[2][0]&1
	var home:Vector2=op._north if t==1 else op.BASE
	var first:Vector2=op.SITES[near^2 if t==1 else near]
	if row[2][0]<2:return g.field.ashore(home.lerp(first,.68),first)
	return g.field.ashore(first.lerp(op.SITES[near if t==1 else near^2],.12),first)

func launch(plan,t:int,lead:Vector3):
	enroll(plan,t)
	for k in 3:
		var row:Array=plan.rows[k]
		var list:=members(k,t)
		for u in list:u.stance=row[1]
		if row[0]==FREE or list.is_empty():continue
		var legs:=[]
		for s in row[2]:legs.append(relay(s^2 if t==1 else s))
		order(list,row[0],legs,false,k)
		var from:=staging(row,t,Vector2(lead.x,lead.z))
		var face:=Vector2(legs[0].x,legs[0].y) if not legs.is_empty() else Vector2(from.x,0.)
		for u in list:
			if u.naval:continue
			var p:Vector3=op._space(from,u)
			if not p.is_finite():continue
			g.redeploy(u,p,atan2(p.x-face.x,p.z-face.y))
			op._crews[u].check_pos=p
	dirty=true

# ------------------------------------------------------------- reports

func platoon()->String:
	if g.net.state=="battle":
		var k:=team_key
		var i:=team_site
		if g.net.hosting:
			var cmd:Dictionary=op.team_orders[side]
			k=cmd.get("key",0)
			i=op.SITES.find(cmd.at) if k==PUSH else -1
		return {FOLLOW:"跟随队长",GUARD:"驻守标记",PUSH:"推进 "+(op.LETTERS[i] if i>=0 else "")}.get(k,"自主")
	return op.ORDERS.get(op.order,"自主") if op.assisted else "自主"

func describe(t:Task)->String:
	match t.key:
		FOLLOW:return "跟随"
		FOCUS:return "集火"
		FREE:return "自主"
	var stops:=PackedStringArray()
	for i in range(t.leg,t.legs.size()):
		var s:=int(t.legs[i].z)
		if s>=0:stops.append(op.LETTERS[s])
	var verb:="驻守" if t.key==GUARD else "推进"
	if stops.is_empty():return "驻守原地" if t.legs.size()==1 and t.legs[0].z==EXACT else verb+"标记"
	return verb+" "+" → ".join(stops)

func status(k:int)->Dictionary:
	var out:={"total":0,"alive":0,"health":0.,"engaged":false,"returning":false,"stance":1,"mixed":false,"text":""}
	var stamp:=-1
	var stances:={}
	for u in members(k):
		out.total+=1
		stances[u.stance]=true
		var t:Task=tasks.get(u)
		var mark:=t.stamp if t else 0
		if stamp<0:
			stamp=mark
			out.text=describe(t) if t else platoon()
		elif stamp!=mark:out.mixed=true
		if not u.alive:continue
		out.alive+=1
		out.health+=u.hp/u.max_hp
		out.engaged=out.engaged or u.engaged
		var state=op._crews.get(u)
		out.returning=out.returning or state!=null and state.returning
	if out.mixed:out.text="分头行动"
	out.stance=stances.keys()[0] if stances.size()==1 else -1
	if out.total>0:out.health/=out.total
	return out

# Legs still ahead, one line for every group that shares an order.
func routes()->Array:
	var groups:={}
	for u in tasks:
		if team(u)!=side or not u.alive or tasks[u].legs.is_empty():continue
		var id:=str(tasks[u].stamp)+"/"+str(tasks[u].leg)
		if not groups.has(id):groups[id]={"from":Vector2.ZERO,"count":0,"task":tasks[u],"squad":squads.get(u,0),"units":[]}
		groups[id].from+=Vector2(u.position.x,u.position.z)
		groups[id].count+=1
		groups[id].units.append(u)
	for id in groups:groups[id].from/=groups[id].count
	return groups.values()

# ------------------------------------------------------------- room

# Tell teammates, and nobody else, who is doing what.
func brief():
	if not dirty or g.time<_brief_at:return
	dirty=false
	_brief_at=g.time+.25
	for t in 2:
		var rows:=[]
		for u in roster(t):
			var job:Task=tasks.get(u)
			var flat:=[]
			if job:
				for p in job.legs:flat.append_array([roundi(p.x),roundi(p.y),int(p.z)])
			rows.append([u.code,squads[u],u.stance,job.key if job else 0,job.stamp if job else 0,job.leg if job else 0,flat])
		var cmd:Dictionary=op.team_orders[t]
		var k:int=cmd.get("key",0)
		var data:=["staff",k,op.SITES.find(cmd.at) if k==PUSH else -1,rows]
		for p in g.net.players:
			if p.id!=1 and p.team==t and p.online and g.net._loaded.has(p.id):g.net.send(p.id,data)

func receive(d:Array):
	if d.size()!=4 or not d[3] is Array:return
	team_key=int(d[1])
	team_site=int(d[2])
	tasks.clear()
	for row in d[3]:
		var u=g.net.match_room.units.get(int(row[0]))
		if not u:continue
		squads[u]=int(row[1])
		u.stance=int(row[2])
		if int(row[3])==0:continue
		var t:=Task.new()
		t.key=int(row[3])
		t.stamp=int(row[4])
		t.leg=int(row[5])
		for i in range(0,row[6].size(),3):t.legs.append(Vector3(row[6][i],row[6][i+1],row[6][i+2]))
		tasks[u]=t
