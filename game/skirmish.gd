extends "res://operation.gd"
## The initial roster doubles as the respawn pool for the entire match.
const REFILL := 4.
# Tank stowage. Warships carry more, see FleetData.rounds and magazine.
const LOAD := 12
const PLAYER_LOAD := 30
const RETURN_DELAY := 8.
const BOT_DELAY := 10.
const CAPTURE := 8.
const FIRST_CAPTURE := 25
const HOLD_PERIOD := 10.
const HOLD_REWARD := 5
const TIME_EPSILON := .0000001
const SAFE_RADIUS := 100.
enum SpawnStatus { READY, NEUTRAL, ENEMY, CONTESTED, NEARBY }

# All pairs use [player's team, opposing team]. Campaign objectives use
# eliminations, regardless of the last selected skirmish rule.
var points_mode := false
var score := [0,0]
var eliminations := [0,0]
var destroyed_value := [0,0]
var loss_value := [0,0]
var capture_points := [0,0]
var hold_points := [0,0]
var penalties := [0,0]
var _captured_mask := [0,0]
var _hold_time := [0.,0.,0.,0.]
var owner := [0,0,0,0]
var control := [0.,0.,0.,0.]
var respawns := {}
var respawn_left := 0.
# Deployment is a one-life preference, separate from movement orders.
# Keys 0 / 1 are automatic / home. Keys 2–5 map to relays A–D.
var spawn_choice := 0
var spawn_boxes:Array[Rect2]=[]
var spawn_markers:Array[Vector2]=[]
var spawn_note := ""
var remaining := 0.
var supply_site := -1
var supply_time := 0.
var deaths := 0
var draw := false
var assisted := false
var _random := RandomNumberGenerator.new()
var home_marker:=Vector2(0.,510.)
var _north := Vector2(0.,-510.)
var _crews := {}
var _marker := Vector3.ZERO
var _foes:=[0,0,0,0]
var _hero_circles:=0
var team_orders:=[{},{}]
# Squads, individual orders and the opening plan.
var staff

class Crew:
	var circles:=0
	var job := -1
	var orders_at := 0.
	var first_shot := 0
	var returning := false
	var dock := -1
	var wait := 0.
	var hold_until := 0.
	var check_at := 0.
	var check_pos := Vector3.ZERO
	var tender = null


func setup(game):
	g=game
	if "switcher" in g:g.switcher.reset()
	points_mode=not g.campaign and g.points_mode
	_random.seed=g.roster_seed
	ai=preload("res://platoon_ai.gd").new()
	remaining=float(g.time_limit)
	order="patrol"
	BASE=g.field.home
	_north=g.field.rival
	home_marker=BASE
	if g.arena>=4:
		NAMES=g.field.site_names.duplicate() if g.arena>=7 else g.field.PLACES[g.arena-4].duplicate()
		SITES=g.field.hubs.slice(0,4)
	elif g.arena==2:
		NAMES=["西林场","南哨站","北货场","东村口"]
		SITES=[Vector2(-286,80),Vector2(12,248),Vector2(2,-245),Vector2(295,-64)]
	elif g.arena==3:
		NAMES=["南路口","东高地","西农庄","北林口"]
		SITES=[Vector2(-108,219),Vector2(306,115),Vector2(-304,-122),Vector2(116,-230)]
	elif g.east:
		_north=Vector2(-78,-510)
		NAMES=["风车农庄","南货场","西河湾","东铁路"]
		SITES=[Vector2(-190,255),Vector2(215,180),Vector2(-301,-73),Vector2(289,-132)]
	else:
		NAMES=["锯木场","东补给站","西林路口","东山路口"]
		SITES=[Vector2(-250,210),Vector2(245,135),Vector2(-300,-129),Vector2(307,-115)]
	for q in SITES:
		locations.append(point(q))
	goal=locations[0]
	g.zone_range=g.hero.position.distance_to(goal)
	_provision()
	g.hostile_count=g.roster_enemy.size()
	for enemy in [false,true]:
		var roster:Array=g.roster_enemy if enemy else g.roster_own
		var first:=0 if enemy else 1
		var wing:=_random.randi_range(0,1)
		for j in range(first,roster.size()):
			# In a duel both commanders deploy separately. Give the first
			# escort on each side the same starting rank.
			var slot:=j-1 if g.net.state=="loading" else j-first
			var home:=posmod(slot+wing,2)+(2 if enemy else 0)
			var away:=home ^ 2
			var staging:Vector2=_north if enemy else BASE
			# One escort starts with the player. Advance groups open each
			# route while the two rear groups secure their first relay.
			if slot<0:
				staging=_north
			elif slot==0:
				staging+=Vector2(-12 if wing==0 else 12,9 if enemy else -9)
			elif slot==1:
				staging=staging.lerp(SITES[home],.68)
			else:
				staging=SITES[home].lerp(SITES[away],_random.randf_range(.04,.20))
			var target:=home if slot<2 else away
			var ship:bool=g.sea!=null and g.FleetData.naval(roster[j])
			if slot>0 and not ship:staging=g.field.ashore(staging,SITES[home])
			var p:Vector3=g.sea.berth(null,enemy) if ship else _space(staging,null)
			if not p.is_finite():p=_space(_north if enemy else BASE,null)
			var code:=61+j if enemy else 32+j
			var u=g.spawn(p,g.field.facing(enemy),enemy,code,target,roster[j])
			u.ally=not enemy
			_crews[u]=Crew.new()
			_dispatch(u,target,false)
	staff=preload("res://staff.gd").new(self)
	staff.assemble()
	fires=preload("res://fires.gd").new(g)
	if g.sea!=null:convoy=preload("res://convoy.gd").new(g)
	if g.sea!=null and not g.campaign:
		g.message("舰艇控制水道，掩护坦克渡海。受损坦克停在己方舰艇旁可抢修补弹。按 G 呼叫舰炮。",8.)
	elif g.arena==9:
		g.message("准星指向目标，按 G 呼叫无人机。两国战车相距 70 米以内，装填加快。",7.)
	elif points_mode:
		g.message("击毁按车价计分。每处首占 +25，控制每 10 秒 +5，争夺暂停。",6.)
	else:
		g.message("限时对战，击毁数决定胜负。四处据点均可补给。按 7 让友军自主行动。",6.)


# Off-map support on key G: naval gunfire or attack drones.
var fires
# Sea control and repair ships, on the straits only.
var convoy

func _provision():
	g.ammo=g.FleetData.rounds(g.hero.profile)
	g.supply=2
	g.smoke_charges=3
	g.smoke_cd=0.
	g.service=0.
	g.max_reload=g.FleetData.CYCLE[g.hero.profile]


func available(i):
	return i>=0 and i<4


func cycle():
	select_site((selected+1)%4)


func command_side(p,key:int,site:int,at:Vector2):
	if not p or not p.captain or key not in [1,2,3,7] or site<0 or site>=4:return
	if not at.is_finite() or absf(at.x)>g.limits.x or absf(at.y)>g.limits.y-8.:return
	var lead=g.net.match_room.units.get(p.code)
	if not lead or not lead.alive:return
	staff.clear(p.team)
	team_orders[p.team]={} if key==7 else {"key":key,"leader":lead,"at":SITES[site] if key==3 else at}
	for u in _crews:
		if int(u.enemy)!=p.team or u.remote_control:continue
		if not _crews[u].returning:_crews[u].job=-1
		_crews[u].orders_at=0.
	var info={1:"跟随队长",2:"驻守标记",3:"推进至 "+LETTERS[site],7:"自主行动"}[key]
	for mate in g.net.players:
		if mate.team==p.team and mate.online:
			if mate.id==1:g.event("小队命令  /  "+info)
			else:g.net.send(mate.id,["notice","小队命令  /  "+info])

func issue(key,marker=null):
	if staff and staff.issue(key,marker):return
	if g.net.state=="battle":
		if key==5:cycle()
		elif key==6:
			if g.net.hosting:support()
			else:g.net.send(1,["action","supply"])
		elif key in [1,2,3,7]:
			var me=g.net.player(g.net.my_id)
			if not me or not me.captain:
				g.event("由队长指挥友军，按 5 切换目标")
				return
			var pos=g.hero.position if marker==null else marker
			if g.net.hosting:command_side(me,key,selected,Vector2(pos.x,pos.z))
			else:g.net.send(1,["action","order",key,selected,pos.x,pos.z])
		else:g.event("1 跟随   2 驻守   3 推进   7 自主")
		return
	if key==7:
		staff.clear()
		_autonomy()
		g.message("各车自主选择据点。",2.8)
		return
	if key==6:
		support()
		return
	if key==5:
		cycle()
		return
	if not g.hero.alive:return
	if key==2 and marker!=null or key==8:
		super.issue(key,marker)
		if posted:staff.tasks.erase(posted)
		return
	if key<1 or key>4:return
	if key==4 and aimed_foe()==null:
		g.event("将准星移向已发现的敌车")
		return
	super.issue(key,marker)
	staff.clear()
	assisted=true
	_marker=marker if marker!=null else (locations[selected] if key==3 else g.hero.position)
	for u in friends():
		_crews[u].returning=false
		_crews[u].job=-1


func _autonomy():
	order="patrol"
	assisted=false
	posted=null
	g.priority_target=null
	for u in friends():
		if not _crews[u].returning:_crews[u].job=-1
		_crews[u].orders_at=0.


func support():
	if not g.hero.alive:return
	if support_eta>0.:
		g.event("补给途中    %d s"%ceili(support_eta))
	elif reinforcements<=0:
		g.event("机动补给已用尽，前往己方据点")
	elif g.supply>=2 and g.ammo>=g.FleetData.rounds(g.hero.profile) and g.smoke_charges>=3:
		g.event("车内补给充足")
	else:
		reinforcements-=1
		support_eta=12.
		g.message("机动补给将在 12 秒后到达。",3.)


func supply_drop():
	_refill()
	g.event("机动补给已到达",1)


func _refill():
	var full:int=g.FleetData.rounds(g.hero.profile)
	g.ammo=mini(full,g.ammo+ceili(full/3.))
	g.supply=mini(2,g.supply+1)
	g.smoke_charges=mini(3,g.smoke_charges+1)


func defeated(victim,source,credited):
	if respawns.has(victim):return
	var lost:=int(victim.enemy)
	var value:int=g.FleetData.COST[victim.profile]
	loss_value[lost]+=value
	if source!=null and source.enemy!=victim.enemy:
		var side:=1-lost
		eliminations[side]+=1
		destroyed_value[side]+=value
		score[side]+=value if points_mode else 1
		if victim.enemy:
			if credited:
				g.kills+=1
				if g.detail_reports():
					g.event("击毁   /   "+g.FleetData.CODE[victim.profile]+("   +%d"%value if points_mode else ""),1,2.3)
			else:friendly_kills+=1
	elif points_mode and g.friendly_fire and source!=null and source!=victim:
		penalties[lost]+=value
		score[lost]-=value
		if lost==0:g.event("误杀友车   /   "+g.FleetData.CODE[victim.profile]+"   −%d"%value,2,3.)
	if victim==posted:posted=null
	if g.priority_target==victim:
		if order=="focus" or not assisted:_autonomy()
		g.priority_target=null
		staff.release_focus()
	staff.lost(victim)
	if victim==g.hero:
		deaths+=1
		_reset_spawn()
		respawn_left=RETURN_DELAY
		supply_time=0.
		supply_site=-1
		if support_eta>0.:
			support_eta=0.
			reinforcements+=1
		if assisted:_autonomy()
	respawns[victim]=RETURN_DELAY if victim==g.hero else BOT_DELAY


func _space(center:Vector2,returning) -> Vector3:
	var phase:=_random.randf()*TAU
	for i in 80:
		var offset:=Vector2.from_angle(phase+2.4*i)*sqrt(float(i))*7.
		var p:Vector3=free_pos((center+offset).clamp(Vector2(10,10)-g.limits,g.limits-Vector2(10,10)))
		var cell:=Vector2i(roundi(p.x/3.),roundi(p.z/3.))
		if g.grid.is_point_solid(cell):continue
		if g.arena==7 and g.field.sand(p.x,p.z)<5.:continue
		var valid:=true
		for other in g.units:
			if other!=returning and p.distance_squared_to(other.position)<64.:
				valid=false
				break
		if valid:return p
	return Vector3.INF


func _reset_spawn():
	spawn_choice=0
	spawn_note=""
	spawn_boxes.clear()
	spawn_markers.clear()


func spawn_at(p:Vector2)->int:
	for key in spawn_boxes.size():
		if spawn_boxes[key].has_point(p):return key
	# The rear base is the first map pin. Automatic has no fixed position.
	for i in spawn_markers.size():
		if p.distance_squared_to(spawn_markers[i])<=24.*24.:return i+1
	return -1


func spawn_status(i:int,enemy:bool=false)->int:
	if contested[i]:return SpawnStatus.CONTESTED
	if owner[i]==0:return SpawnStatus.NEUTRAL
	if owner[i]!=(-1 if enemy else 1):return SpawnStatus.ENEMY
	for v in g.units:
		if v.alive and v.enemy!=enemy and v.position.distance_squared_to(locations[i])<SAFE_RADIUS*SAFE_RADIUS:
			return SpawnStatus.NEARBY
	return SpawnStatus.READY


func choose_spawn(key:int)->bool:
	if key<0 or key>5 or g.mode!="play" or g.hero.alive or not respawns.has(g.hero):return false
	if key>=2 and spawn_status(key-2)!=SpawnStatus.READY:
		spawn_note=LETTERS[key-2]+" 点暂不可用，请选择蓝色据点或后方基地"
		return false
	spawn_choice=key
	spawn_note=""
	return true


func _check_spawn():
	if spawn_choice>=2 and spawn_status(spawn_choice-2)!=SpawnStatus.READY:
		spawn_note=LETTERS[spawn_choice-2]+" 点已不可用，已恢复自动选择"
		spawn_choice=0


func _staging(u)->Vector2:
	var staging:Vector2=_north if u.enemy else BASE
	if u.remote_control:
		var choice=g.net.match_room.remotes[u].spawn
		if choice==1:return staging
		if choice>=2 and spawn_status(choice-2,u.enemy)==SpawnStatus.READY:return SITES[choice-2]
	if u==g.hero:
		_check_spawn()
		if spawn_choice==1:return BASE
		if spawn_choice>=2:return SITES[spawn_choice-2]
	var destination:Vector3=locations[selected] if u==g.hero else u.position
	var best:=INF
	for i in 4:
		if spawn_status(i,u.enemy)!=SpawnStatus.READY:continue
		var cost:float=destination.distance_to(locations[i])+_random.randf()*38.
		if cost<best:
			best=cost
			staging=SITES[i]
	return staging


func _return(u):
	var next:int=g.switcher.pending(g,u) if "switcher" in g else -1
	var ship:bool=g.sea!=null and g.FleetData.naval(next if next>=0 else u.profile)
	var p:Vector3=g.sea.berth(u,u.enemy) if ship else _space(_staging(u),u)
	if not p.is_finite() and not ship:p=_space(_north if u.enemy else BASE,u)
	if not p.is_finite():
		respawns[u]=.5
		return
	respawns.erase(u)
	g.redeploy(u,p,g.field.facing(u.enemy))
	if convoy:convoy.relaunch(u)
	if "switcher" in g:g.switcher.on_return(g,u)
	if u==g.hero:
		respawn_left=0.
		_reset_spawn()
		g.event("重新部署完成",1)
	else:
		_crews[u]=Crew.new()
		_crews[u].first_shot=u.attack_count
		if g.net.hosting and g.net.match_room and g.net.match_room.seats.has(u.code):
			g.net.match_room.seats[u.code].reset()
		if not u.remote_control:_decide(u,_crews[u])


func _dispatch(u,i:int,restock:bool):
	var state:Crew=_crews[u]
	state.job=i
	state.returning=restock
	state.hold_until=0.
	u.active=true
	u.squad=i
	u.order="guard" if restock else "push"
	u.role="rover"
	u.leash=22.
	u.route.clear()
	u.waypoint=0
	u.next_move=0.
	u.think_timer=_random.randf_range(.02,.18)
	if u.naval and g.sea:
		var spot:Vector3=g.sea.post(u,i,90.) if i>=0 else g.sea.berth(u,u.enemy)
		if not spot.is_finite():
			var port:Vector2=g.sea.home(u.enemy)
			spot=Vector3(port.x,0.,port.y)
		u.destination=spot
		u.patrol=spot
		state.check_pos=u.position
		state.check_at=g.time+15.
		return
	var q:Vector2=SITES[i] if i>=0 else (_north if u.enemy else BASE)
	var offset:=Vector2.from_angle(_random.randf()*TAU)*_random.randf_range(4.,18.)
	u.destination=free_pos(q+offset)
	u.patrol=u.destination
	state.check_pos=u.position
	state.check_at=g.time+15.


func _choose(u,restock:bool) -> int:
	var side:=-1 if u.enemy else 1
	var best:=INF
	var picked:=-1
	# Count live teammates once per decision. A fresh snapshot reflects orders
	# issued earlier in this tick, deaths and returns without a long-lived cache.
	var assigned:=Vector4i.ZERO
	if not restock:
		for v in _crews:
			if v==u or v.remote_control or not v.alive or v.enemy!=u.enemy or v.naval!=u.naval:continue
			var crew:Crew=_crews[v]
			if crew.job>=0 and crew.job<4:assigned[crew.job]+=1
	for i in 4:
		if restock and (owner[i]!=side or contested[i]):continue
		var cost:float=u.position.distance_to(locations[i])
		if not restock:
			cost+=_random.randf_range(-73.,73.)
			if owner[i]==side and not contested[i]:cost+=1200.
			if contested[i]:cost-=96.
			cost+=72.*assigned[i]
		if cost<best:
			best=cost
			picked=i
	return picked


func has_ammo(u) -> bool:
	return u.attack_count-_crews[u].first_shot<g.FleetData.magazine(u.profile)

# Warships cannot take a relay. They screen crossings, cover contested
# beaches and hold a firing position until the shore is secure.
func _station(u)->int:
	var side:=-1 if u.enemy else 1
	var best:=INF
	var picked:=0
	for i in 4:
		var cost:float=u.position.distance_to(locations[i])*.6+_random.randf_range(0.,120.)
		if contested[i]:cost-=260.
		elif owner[i]==side:cost+=240.
		for v in g.units:
			if v.naval and v!=u and v.alive and v.enemy==u.enemy and _crews.has(v) and _crews[v].job==i:cost+=190.
			if not v.naval and v.alive and v.enemy==u.enemy and v.position.distance_squared_to(locations[i])<240.*240.:cost-=(55. if v.afloat else 25.)+(85. if v.hp<v.max_hp*.6 else 0.)
		if cost<best:
			best=cost
			picked=i
	if convoy==null:return picked
	for i in convoy.lanes.size():
		var lane:Vector2=convoy.lanes[i]
		var cost:float=u.position.distance_to(Vector3(lane.x,0.,lane.y))*.6+_random.randf_range(20.,140.)
		if convoy.owner[i]==side:cost+=240.
		if convoy.held[i]:cost-=120.
		for v in g.units:
			if v==u or not v.alive or v.enemy!=u.enemy:continue
			if v.naval and _crews.has(v) and _crews[v].job==convoy.LANE+i:cost+=190.
			if v.afloat and not v.naval and Vector2(v.position.x,v.position.z).distance_squared_to(lane)<200.*200.:cost-=70.
		if cost<best:
			best=cost
			picked=convoy.LANE+i
	return picked

func _captain(u,state:Crew):
	var side:=-1 if u.enemy else 1
	var spent:int=u.attack_count-state.first_shot
	if state.returning:
		if state.job>=0 and (owner[state.job]!=side or contested[state.job]):_dispatch(u,-1,true)
		return
	if spent>=g.FleetData.magazine(u.profile)-1 or u.hp<u.max_hp*staff.RETIRE_SHIP[u.stance]:
		_dispatch(u,-1 if u.hp<u.max_hp*staff.RETIRE_SHIP[u.stance] else _choose(u,true),true)
		return
	var task=staff.tasks.get(u)
	if task and task.key!=staff.FREE and staff.drive(u,state,task):return
	# Heave to while a damaged tank comes alongside.
	if convoy and convoy.expected.get(u,0.)>g.time:
		if u.destination.distance_squared_to(u.position)>30.*30.:
			u.destination=u.position
			u.next_move=0.
		state.hold_until=g.time+4.
		return
	var cmd:Dictionary=team_orders[int(u.enemy)] if g.net.state=="battle" else {}
	var goal:=Vector2.INF
	if task:pass
	elif not cmd.is_empty() and cmd.leader!=u:
		goal=cmd.at
		if cmd.key==1 and cmd.leader.alive:goal=Vector2(cmd.leader.position.x,cmd.leader.position.z)
	elif u==posted:goal=Vector2(assignment.x,assignment.z)
	elif u.ally and assisted:
		goal=Vector2(_marker.x,_marker.z)
		if order=="follow" and g.hero.alive:goal=Vector2(g.hero.position.x,g.hero.position.z)
	if goal.is_finite():
		var slot:=Vector2.from_angle(u.code*2.4)*34.
		var spot:Vector2=g.sea.near_water(goal+slot,u.enemy)
		if state.job>=0 or u.destination.distance_squared_to(Vector3(spot.x,0.,spot.y))>45.*45.:
			state.job=-1
			u.destination=Vector3(spot.x,0.,spot.y)
			u.next_move=0.
		return
	if state.job<0:
		_dispatch(u,_station(u),false)
		return
	if state.hold_until==0.:
		if u.position.distance_squared_to(u.destination)<40.*40.:state.hold_until=g.time+_random.randf_range(16.,30.)
	elif g.time>=state.hold_until and not u.engaged:_dispatch(u,_station(u),false)


func _decide(u,state:Crew):
	if u.naval and g.sea:
		_captain(u,state)
		return
	var side:=-1 if u.enemy else 1
	var i:=state.job
	var task=staff.tasks.get(u)
	if g.time>=state.check_at:
		var held:bool=u.position.distance_squared_to(state.check_pos)<36. and u.position.distance_squared_to(u.destination)>42.*42.
		state.check_pos=u.position
		state.check_at=g.time+15.
		# A new approach clears a dead end without moving the vehicle directly.
		if held and not u.engaged and task and not state.returning:
			u.hit_hold=0.
			u.back_out=0.
			u.route.clear()
			u.next_move=0.
			task.shift+=1
		elif held and not u.engaged and (state.returning or i>=0 and u!=posted and (u.enemy or not assisted)):
			u.hit_hold=0.
			u.back_out=0.
			_dispatch(u,_choose(u,state.returning),state.returning)
			return
	if state.tender:
		if _alongside(u,state):return
		state.tender=null
		state.returning=false
		state.job=-1
		i=-1
	if state.returning:
		if i>=0 and (owner[i]!=side or contested[i]) or i<0 and side in owner:
			var next:=_choose(u,true)
			if i!=next:_dispatch(u,next,true)
		return
	if u.attack_count-state.first_shot>=g.FleetData.magazine(u.profile)-1 or u.hp<u.max_hp*staff.RETIRE[u.stance] and not u.engaged:
		var back:=_choose(u,true)
		state.tender=convoy.refuge(u,minf(320.,.9*u.position.distance_to(locations[back]) if back>=0 else 320.)) if convoy else null
		if state.tender and _alongside(u,state):return
		_dispatch(u,back,true)
		return
	# On the coast a lighter hit is worth a short stop beside a ship.
	if convoy and not u.engaged and u.hp<u.max_hp*.60 and u.stance<2:
		state.tender=convoy.refuge(u,190.)
		if state.tender and _alongside(u,state):return
	if task and task.key!=staff.FREE and staff.drive(u,state,task):return
	if not task and g.net.state=="battle" and not team_orders[int(u.enemy)].is_empty() and team_orders[int(u.enemy)].leader!=u:
		var cmd=team_orders[int(u.enemy)]
		var goal:Vector2=cmd.at
		if cmd.key==1 and cmd.leader.alive:goal=Vector2(cmd.leader.position.x,cmd.leader.position.z)
		var point:Vector3=free_pos(goal+Vector2.from_angle(u.code*2.4)*(9.+float(u.code%4)*2.))
		var new_order="guard" if cmd.key==2 or u.position.distance_squared_to(point)<144. else "push"
		if state.job>=0 or u.order!=new_order or u.destination.distance_squared_to(point)>49.:
			state.job=-1
			u.order=new_order
			u.destination=point
			u.route.clear()
			u.waypoint=0
			u.next_move=0.
		return
	if not task and (u==posted or u.ally and assisted):
		var command:String="guard" if u==posted else order
		# A pooled vehicle can keep the previous order name even after
		# restore_at resets its waypoint to the respawn position.
		var goal:Vector3=assignment if u==posted else _marker
		if u.order!=command or i>=0 or (command in ["push","guard"] and u.destination!=goal):
			u.order=command
			u.destination=goal
			u.next_move=0.
			u.waypoint=0
			u.route.clear()
			state.job=-1
		return
	if i<0:
		_dispatch(u,_choose(u,false),false)
	elif owner[i]==side:
		if state.hold_until==0.:
			u.order="guard"
			state.hold_until=g.time+_random.randf_range(5.,14.)
		elif g.time>=state.hold_until and not contested[i]:
			_dispatch(u,_choose(u,false),false)
	elif u.order!="push":
		u.order="push"
		state.hold_until=0.


# Bring a damaged tank to the beach next to a ship, or out to her.
func _alongside(u,state:Crew)->bool:
	var ship=state.tender
	if not ship.alive or convoy.load_of(ship)<=0 or u.hp>=u.max_hp*(convoy.CAP-.02) or ship.position.distance_to(u.position)>420.:return false
	state.returning=true
	state.job=-1
	convoy.expected[ship]=g.time+2.
	if u.position.distance_to(ship.position)<convoy.range_of(ship)-14.:
		if u.destination.distance_squared_to(u.position)>36.:
			u.destination=u.position
			u.next_move=0.
		return true
	var from:=Vector2(ship.position.x,ship.position.z)
	var to:=Vector2(u.position.x,u.position.z)
	var spot:Vector3=free_pos(from+(to-from).limit_length(48.))
	if u.destination.distance_squared_to(spot)>30.*30.:
		u.order="guard"
		u.destination=spot
		u.route.clear()
		u.waypoint=0
		u.next_move=0.
	return true


func _control(dt:float):
	# A single position snapshot supplies capture and service. Membership is
	# geometric only: ownership and contest state can change during this pass.
	occupied.fill(0)
	_foes.fill(0)
	for u in g.units:
		if not u.alive:continue
		var p:Vector3=u.position
		var counts:Array=_foes if u.enemy else occupied
		var circles:=0
		for i in 4:
			if p.distance_squared_to(locations[i])>RADIUS*RADIUS:continue
			counts[i]+=1
			circles|=1<<i
		if u==g.hero:_hero_circles=circles
		else:
			var crew:Crew=_crews.get(u)
			if crew:crew.circles=circles
	for i in 4:
		var us:int=occupied[i]
		var foes:int=_foes[i]
		contested[i]=us>0 and foes>0
		if contested[i]:continue
		var lead:=signi(us-foes)
		var secured:=dt
		if lead==0:
			control[i]=move_toward(control[i],owner[i]*CAPTURE,dt*.4)
		else:
			var rate:=1.+.15*mini(3,us+foes-1)
			if points_mode and lead!=owner[i]:
				# A step can cross neutral and secure a point. Only the
				# part after full capture contributes to holding time.
				secured=maxf(0.,dt-(CAPTURE-lead*control[i])/rate)
			control[i]=move_toward(control[i],lead*CAPTURE,dt*rate)
			if points_mode:
				if absf(control[i])<TIME_EPSILON:control[i]=0.
				elif absf(lead*CAPTURE-control[i])<TIME_EPSILON:control[i]=lead*CAPTURE
		var previous:int=owner[i]
		if control[i]*previous<=0.:owner[i]=0
		if absf(control[i])>=CAPTURE:owner[i]=int(signf(control[i]))
		owned[i]=owner[i]==1
		progress[i]=absf(control[i])
		var bonus:=false
		if points_mode:
			if previous!=owner[i]:_hold_time[i]=0.
			if owner[i]!=0 and (lead==0 or lead==owner[i]):
				bonus=_score_site(i,previous!=owner[i],secured)
		if previous!=owner[i] and (previous==1 or owner[i]==1):
			var label:="   失守"
			if owned[i]:label="   首占 +%d"%FIRST_CAPTURE if bonus else "   已控制"
			g.event(LETTERS[i]+"  "+NAMES[i]+label,1 if owned[i] else 2)


func _score_site(i:int,acquired:bool,seconds:float)->bool:
	var side:=0 if owner[i]==1 else 1
	var first:bool=acquired and (_captured_mask[side] & (1<<i))==0
	if first:
		_captured_mask[side]|=1<<i
		capture_points[side]+=FIRST_CAPTURE
		score[side]+=FIRST_CAPTURE
	_hold_time[i]+=seconds
	if _hold_time[i]+TIME_EPSILON>=HOLD_PERIOD:
		var periods:=floori((_hold_time[i]+TIME_EPSILON)/HOLD_PERIOD)
		_hold_time[i]=maxf(0.,_hold_time[i]-periods*HOLD_PERIOD)
		hold_points[side]+=periods*HOLD_REWARD
		score[side]+=periods*HOLD_REWARD
	return first


func _dock(u,circles:int) -> int:
	if u.naval and g.sea:return g.sea.dock(u)
	if u.stagger>0. or u.danger_left>0.:return -1
	if circles:
		var side:=-1 if u.enemy else 1
		for i in 4:
			if circles & (1<<i) and owner[i]==side and not contested[i]:
				return i
	return convoy.SHIP if convoy and convoy.ready(u) else -1

# Seconds for one round of repairs and ammunition.
func refill_time(spot:int)->float:
	return convoy.SERVE if convoy and spot==convoy.SHIP else REFILL

# A ship passes shells across the rail, but has no spare repair kits.
func _served(u,spot:int):
	if convoy and spot==convoy.SHIP:convoy.spend(u)


# A beach party can only patch a hull. The anchorage has a workshop.
func _mend(u,spot:int)->float:
	if convoy and spot==convoy.SHIP:return convoy.patch(u)
	return .11 if u.naval and spot<4 else .22

func _service(dt:float):
	var h=g.hero
	if h.alive:
		var spot:=_dock(h,_hero_circles)
		if spot!=supply_site:supply_time=0.
		supply_site=spot
		var aboard:bool=convoy!=null and spot==convoy.SHIP
		if spot>=0 and g.service<=0. and (h.damage!="" or g.ammo<g.FleetData.rounds(h.profile) or (_mend(h,spot)>.005 if aboard else h.hp<h.max_hp or g.supply<2 or g.smoke_charges<3)):
			supply_time+=dt
			if supply_time>=refill_time(spot):
				h.heal(_mend(h,spot))
				g.max_reload/=h.cycle_scale()
				h.ready_gear()
				var kits:int=g.supply
				_refill()
				if aboard:g.supply=kits
				_served(h,spot)
				supply_time=0.
				g.event(["锚地补给完成","舰艇补给完成"][spot-4] if spot>=4 else "据点补给完成",1)
		else:supply_time=0.
	g.hostile_count=0
	for u in _crews:
		if not u.alive:continue
		if u.enemy:g.hostile_count+=1
		var state:Crew=_crews[u]
		var spot:=_dock(u,state.circles)
		if u.remote_control:
			g.net.match_room.service(g.net.match_room.remotes[u],spot,dt)
			continue
		if not u.naval and state.returning and state.job<0 and state.tender==null and u.position.distance_squared_to(u.destination)<900. and u.stagger<=0. and u.danger_left<=0.:
			spot=4
		if spot!=state.dock:state.wait=0.
		state.dock=spot
		if spot>=0 and (state.returning or u.hp<u.max_hp or u.damage!="" or u.attack_count>state.first_shot):
			state.wait+=dt
			if state.wait>=refill_time(spot):
				u.heal(_mend(u,spot))
				u.ready_gear()
				_served(u,spot)
				state.first_shot=u.attack_count
				state.wait=0.
				if state.returning and u.hp>=u.max_hp*.80:
					state.returning=false
					state.job=-1
					state.orders_at=0.
					u.order="patrol"
		if g.time>=state.orders_at:
			state.orders_at=g.time+_random.randf_range(.49,.92)
			_decide(u,state)


func update(dt):
	if remaining<=0.:return
	remaining=maxf(0.,float(g.time_limit)-g.time)
	if remaining<=0.:
		if points_mode:_control(maxf(0.,dt+float(g.time_limit)-g.time))
		_timeout()
		return
	if not respawns.is_empty():
		for u in respawns.keys():
			respawns[u]-=dt
			if respawns[u]<=0.:_return(u)
		respawn_left=respawns.get(g.hero,0.)
	g.zone_range=g.hero.position.distance_to(locations[selected])
	if support_eta>0.:
		support_eta=maxf(0.,support_eta-dt)
		if support_eta<=0.:supply_drop()
	fires.advance(dt)
	_control(dt)
	if convoy:convoy.advance(dt)
	if spawn_choice>=2:_check_spawn()
	_service(dt)


func _timeout():
	draw=score[0]==score[1]
	g.finish_battle(score[0]>score[1],("平局" if draw else "时间到")+"   %d  /  %d"%score)
