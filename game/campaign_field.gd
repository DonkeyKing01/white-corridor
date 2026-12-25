extends "res://skirmish.gd"
## Time-limited field orders reuse the chapter roster, AI, path budget, vehicle
## damage and resupply rules. A wave never creates or relocates a live vehicle.
const Book=preload("res://chapters.gd")
var mission:Dictionary
var kind:String
var marked_unit
var defending:=false
var defend_site:=-1
var attack_sites:Array=[]
var integrity:=100.
var min_integrity:=100.
var wave:=0
var wave_count:=0
var wave_seconds:=0.
var wave_left:=0.
var required_kills:=0
var defense_kills:=0
var pressure:=0
var _initial_score:=0
var _push_at:=0.
var _checked_at:=0.
var _orders:Dictionary={}

class FieldOrder:
	var site:int
	var destination:Vector3
	var rally:Vector3
	var forming:=false
	var until:float
	var merge_at:float
	var escort:=false
	var breakthrough:=false

func _secure(i:int)->bool:
	# A lone enemy can be draining a point before ownership changes.
	return i>=0 and i<4 and owned[i] and not contested[i] and _foes[i]==0

func _inside()->int:
	if g.hero.alive:
		for i in 4:
			if g.hero.position.distance_squared_to(locations[i])<=RADIUS*RADIUS:return i
	return -1

func _post()->int:
	var site:=_inside()
	return site if _secure(site) else -1

func _held()->int:
	var count:=0
	for i in 4:
		if _secure(i):count+=1
	return count

func _base_range()->int:
	return ceili(Vector2(g.hero.position.x,g.hero.position.z).distance_to(BASE))

func _point_to(i:int):
	selected=i
	goal=locations[i]
	g.zone_range=g.hero.position.distance_to(goal)

func _field_order(u,site:int,seconds:float,source:int=-1,escort:bool=false,breakthrough:bool=false):
	var task:=FieldOrder.new()
	task.site=site
	task.escort=escort
	task.breakthrough=breakthrough
	task.until=g.time+seconds
	var destination:Vector2=BASE if site<0 else SITES[site]
	# Ambush the return road, leaving the rear base free for redeployment.
	if site<0 and source>=0:
		destination=BASE.lerp(SITES[1],.63)
	var offset:=Vector2.from_angle(_random.randf()*TAU)*_random.randf_range(4.,14.)
	task.destination=free_pos(destination+offset)
	if source>=0:
		var flank:Vector2=SITES[source]-destination
		var approach:=destination+flank.limit_length(137.)+offset
		task.rally=free_pos(approach)
		# Crews already in contact press the attack instead of turning back.
		task.forming=u.position.distance_squared_to(task.destination)>175.*175. and not u.engaged
		task.merge_at=g.time+24.
		var prior:FieldOrder=_orders.get(u)
		if prior and prior.site==site and prior.until>g.time:
			task.merge_at=minf(task.merge_at,prior.merge_at)
			task.forming=task.forming and prior.forming
	_orders[u]=task
	var crew:Crew=_crews[u]
	if u.alive and not crew.returning:_apply_task(u,crew,task)

func _apply_task(u,state:Crew,task:FieldOrder):
	if task.forming and (g.time>=task.merge_at or u.position.distance_squared_to(task.rally)<31.*31.):
		task.forming=false
	var dest:=task.rally if task.forming else task.destination
	# Guard prioritizes reaching an assigned position under fire. The lead
	# vehicles close the last 100 m while the second rank fires in support.
	var gap:float=u.position.distance_squared_to(dest)
	var press:bool=task.breakthrough and not task.forming and gap<105.*105.
	var command:="guard" if press or not u.enemy and gap<24.*24. else "push"
	if u.destination!=dest or u.order!=command:
		state.job=task.site
		state.hold_until=0.
		state.check_at=g.time+12.
		state.check_pos=u.position
		u.order=command
		u.destination=dest
		u.patrol=dest
		u.next_move=0.
		u.waypoint=0
		u.route.clear()
	elif g.time>=state.check_at:
		if not u.engaged and u.position.distance_squared_to(state.check_pos)<36. and u.position.distance_squared_to(dest)>40.*40.:
			# Retain the objective but change the approach if the road is blocked.
			task.forming=false
			var center:Vector2=SITES[task.site] if task.site>=0 else BASE
			task.destination=free_pos(center+Vector2.from_angle(_random.randf()*TAU)*16.)
		state.check_pos=u.position
		state.check_at=g.time+12.

func _decide(u,state:Crew):
	var task:FieldOrder=_orders.get(u)
	if task:
		if task.until<=g.time or (u.ally and not task.escort and (posted==u or assisted or staff.tasks.has(u))):
			_orders.erase(u)
			if not state.returning:state.job=-1
		elif not state.returning and u.attack_count-state.first_shot<LOAD-1:
			_apply_task(u,state,task)
			return
	super._decide(u,state)

func _staging(u)->Vector2:
	if u==marked_unit and kind=="escort":return BASE
	if u.enemy and defending:
		# Return through the announced approach only if the enemy still owns
		# a safe assembly area. Fall back to the normal deployment rules.
		for j in attack_sites.size():
			var site:int=attack_sites[(u.code+j)%attack_sites.size()]
			if spawn_status(site,true)==SpawnStatus.READY:return SITES[site]
	return super._staging(u)

func _wingman(site:int,seconds:float):
	if assisted:return
	var picked=null
	var best:=INF
	for u in _crews:
		if not u.ally or not u.alive or u==posted or u==marked_unit or staff.tasks.has(u) or _crews[u].returning:continue
		var gap:float=u.position.distance_squared_to(locations[site])
		if gap<best:
			best=gap
			picked=u
	if picked:_field_order(picked,site,seconds)

func _counterattack(site:int,sources:Array,count:int,seconds:float):
	# Match each approach with the nearest available crew. The team budget
	# bounds both the number of assignments and subsequent replans.
	var committed:=[]
	for rank in count:
		var source:int=sources[rank%sources.size()] if not sources.is_empty() else -1
		var center:Vector3=locations[site] if site>=0 else point(BASE)
		var aim:Vector3=center.lerp(locations[source],.45) if source>=0 else center
		var best:=INF
		var picked=null
		for u in _crews:
			if not u.enemy or not u.alive or u in committed or _crews[u].returning:continue
			var cost:float=u.position.distance_squared_to(aim)
			if cost<best:
				best=cost
				picked=u
		if not picked:break
		committed.append(picked)
		_field_order(picked,site,seconds,source,false,defending and rank<sources.size())

func _start_line(site:int):
	var rules:Array=Book.DEFENSE[kind]
	defending=true
	defend_site=site
	integrity=100.
	wave=0
	wave_count=int(rules[0])+int(g.hard)
	wave_seconds=float(rules[1])
	required_kills=int(rules[2])+int(g.hard)
	defense_kills=0
	pressure=0
	_checked_at=0.
	_initial_score=score[0]
	_next_wave()

func _next_wave():
	wave+=1
	wave_left=wave_seconds
	var front:=defend_site^2
	var side:=defend_site^1
	if wave==1:attack_sites=[front]
	elif wave==wave_count:attack_sites=[front,side,front^1] if g.hard else [front,side]
	elif wave==2:attack_sites=[front^1]
	else:attack_sites=[side,front^1]
	var restored:=0
	if wave>1:
		# Holding a second supply point makes the interval between assaults
		# useful, particularly A on the desert water-tower mission.
		if _held()>1:
			restored=mini(12,ceili(100.-integrity))
			integrity=minf(100.,integrity+12.)
		if _post()==defend_site:_refill()
	_wave_orders()
	var msg:="第 %d / %d 波   守住 %s   全队累计击毁 %d 辆"%[wave,wave_count,LETTERS[defend_site],required_kills]
	if restored>0:msg+="   防线 +%d%%"%restored
	g.message(msg,5.)

func _wave_orders():
	_push_at=g.time+(12. if g.hard else 16.)
	var strength:=mini(g.roster_enemy.size(),wave+1+int(g.hard)+int(kind=="station"))
	_counterattack(defend_site,attack_sites,strength,38.)
	_wingman(defend_site,24.)

func _hold_line(dt:float)->bool:
	defense_kills=score[0]-_initial_score
	var secure:=_secure(defend_site)
	# Approaching attackers can pin the defenders from just outside the
	# capture circle. Require an actual contact, even at close range.
	if g.time>=_checked_at:
		_checked_at=g.time+.4
		pressure=0
		for u in _crews:
			if not u.enemy or not u.alive or not u.engaged or not u.line:continue
			if u.position.distance_squared_to(locations[defend_site])<100.*100.:pressure+=1
	if not secure or pressure>0:
		var rate:=.18*mini(3,pressure)
		if not secure:rate+=.55 if contested[defend_site] else 1.6 if owned[defend_site] else 2.
		integrity=maxf(0.,integrity-dt*rate*(1.1 if g.hard else 1.))
		min_integrity=minf(min_integrity,integrity)
		if integrity<=0.:
			g.finish_battle(false,LETTERS[defend_site]+" 点防线崩溃")
			return false
	if g.time>=_push_at:_wave_orders()
	if not secure or _inside()!=defend_site:return false
	wave_left=maxf(0.,wave_left-dt)
	if wave_left>TIME_EPSILON:return false
	if wave<wave_count:
		_next_wave()
		return false
	if defense_kills<required_kills or pressure>0:return false
	defending=false
	attack_sites=[]
	for u in _orders.keys():
		_orders.erase(u)
		if u.alive and not _crews[u].returning:_crews[u].job=-1
	return true
