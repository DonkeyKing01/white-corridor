extends RefCounted
## Shared controller. A contact comes from a clear line of sight. Reports
## contain a remembered point, never a live reference to an unseen opponent.

const EYE := Vector3(0., 2.17, 0.)
const CENTER := Vector3(0., 1.55, 0.)
const SIGHT := 180.
const RELAY := 124.
const SLOTS := [Vector2(-12., 10.), Vector2(12., 10.), Vector2(-12., -11.),Vector2(12.,-11.),Vector2(0.,-23.),Vector2(0.,22.),Vector2(24.,0.),Vector2(-24.,0.),Vector2(24.,-22.),Vector2(-24.,-22.),Vector2(24.,22.),Vector2(-24.,22.)]
const POSTS := [Vector3(-11.,0.,-6.),Vector3(11.,0.,-6.),Vector3(0.,0.,10.),Vector3(12.,0.,12.),Vector3(-12.,0.,12.),Vector3(0.,0.,-17.),Vector3(23.,0.,0.),Vector3(-23.,0.,0.),Vector3(21.,0.,-16.),Vector3(-21.,0.,-16.),Vector3(22.,0.,19.),Vector3(-22.,0.,19.)]
var _path_frame := -1.0
var _paths_left := 2


func _live(u) -> bool:
	return is_instance_valid(u) and u.alive


func _mark(game, rival) -> void:
	rival.spotted = 3.2 if game.hard else 4.8
	rival.last_seen = rival.position


func _focus(game, u):
	if not u.ally or u.order != "focus":
		return null
	var priority = game.priority_target
	if _live(priority) and priority.enemy:
		return priority
	u.order = "follow"
	u.next_move = 0.
	return null


func _observe(game, u) -> void:
	var wanted = _focus(game, u)
	var best = null
	var score := INF
	var contact = null
	var closest_report := RELAY * RELAY
	var near := false
	var observer: Vector3 = u.position + EYE
	for other in game.units:
		if other == u or not other.alive:
			continue
		var d2: float = u.position.distance_squared_to(other.position)
		if other.enemy == u.enemy:
			if other != game.hero and other.engaged and other.line and d2 < closest_report and other.signal_time > 2.:
				contact = other
				closest_report = d2
			continue
		if d2 > SIGHT * SIGHT:
			continue
		near = true
		var d := sqrt(d2)
		var weight := d
		if other == u.target:
			weight -= 22.
		if other == wanted:
			weight -= 310.
		if other.hp < .33*other.max_hp:
			weight -= 9.
		if u.enemy and weight >= score and other != game.hero:
			continue
		if not game.clear_view(observer, other.position + CENTER, u, other):
			continue
		if u.ally:
			_mark(game, other)
		elif other == game.hero:
			# The player can also see contacts directly without a surviving scout.
			if (not game.hard and (d < 86. or game.zoom > 0 or game.is_centered(u.position,.24))) or \
					(game.hard and game.zoom > 0 and game.is_centered(u.position,.15)):
				_mark(game, u)
		if weight < score:
			score = weight
			best = other

	if best != u.target:
		u.ready_time = 0.
		u.next_move = minf(u.next_move, .23)
	u.target = best
	u.line = best != null
	u.engaged = u.line
	u.watching = best == game.hero
	if best != null:
		u.last_known = best.position
		u.signal_time = 7.6 if u.order == "hunter" else 5.4
	elif wanted != null and wanted.spotted > 0.:
		u.last_known = wanted.last_seen
		u.signal_time = 5.1
	elif contact != null and u.signal_time <= 2.8:
		# Direct observers only. A report cannot be rebroadcast indefinitely.
		u.last_known = contact.last_known
		u.signal_time = 4.5
		u.next_move = minf(.25, u.next_move)
	elif wanted != null and u.signal_time <= 0.:
		u.order = "follow"
		u.next_move = 0.
	u.think_timer = randf_range(.19, .32) if near else randf_range(.48, .81)
	if u.distance > 260. and not near:
		u.think_timer = randf_range(.94, 1.32)


func _slot(game, u) -> int:
	var rank := 0
	for other in game.units:
		if other.ally and other.alive and other.code < u.code:
			rank += 1
	return rank%SLOTS.size()


func _formation(game, u) -> Vector3:
	var hero = game.hero
	var slot: Vector2 = SLOTS[_slot(game,u)]
	var f: Vector3 = hero.forward()
	var right := f.cross(Vector3.UP)
	var lead := clampf(hero.speed*.7, -3., 5.)
	return hero.position + right*slot.x + f*(slot.y + lead)


func _objective(game, u) -> Vector3:
	if u.ally and u.order == "follow":
		return _formation(game, u)
	if u.role == "sentry" and u.order == "guard" and u.patrol.distance_squared_to(u.destination)<50.*50.:
		return u.patrol
	if u.order == "patrol":
		if u.position.distance_squared_to(u.destination) < 7.*7.:
			var home: Vector3 = u.patrol
			u.patrol = u.destination
			u.destination = home
			u.next_move = 0.
		return u.destination
	if u.order == "hunter" or u.order == "focus":
		if u.ally and _live(game.priority_target) and game.priority_target.spotted>0.:
			return game.priority_target.last_seen
		if u.signal_time > 0.:
			return u.last_known
		if u.ally:
			return _formation(game, u)
	if u.ally:
		# Separate vehicles sent to a shared marker. Keep individually assigned
		# waypoints intact, including orders given far from the player's vehicle.
		for v in game.units:
			if v != u and v.ally and v.alive and v.order == u.order and v.destination.distance_squared_to(u.destination) < 9.:
				return u.destination + POSTS[_slot(game,u)]
	return u.destination


func _move_goal(game, u) -> Vector3:
	var post := _objective(game, u)
	if u.signal_time <= 0.:
		return post
	var to: Vector3 = u.last_known - u.position
	to.y = 0.
	var d := to.length()
	if d < .01:
		return post
	var dir := to / d
	var side := dir.cross(Vector3.UP) * (-1. if u.code%2 else 1.)
	var gap: float = u.position.distance_to(post)
	if u.order == "focus" and u.target != game.priority_target:
		return post
	# Command priorities survive a contact. Detached escorts return, defenders
	# stay within their sector, and counterattacks continue towards the marker.
	if u.order == "follow" and gap > 28.:
		return post
	if u.order == "guard" and gap > maxf(10., u.leash*.65):
		return post
	if u.order == "push" and (not u.line or d > 61.) and gap > 15.:
		return post
	if u.hp < .34*u.max_hp and u.line and d < 42.:
		return u.position - dir*13. + side*6.
	if not u.line:
		if u.order == "hunter" or u.order == "focus":
			return u.last_known + side*8.
		if u.order == "patrol":
			return u.position.lerp(u.last_known,.31) + side*10.
		return post
	if u.order == "follow" and d > 37.:
		return post
	if u.order == "guard":
		var shift := minf(13., maxf(4.,u.leash*.38))
		return post + side*shift if u.attack_count%2 == 1 else post
	if d < 25.:
		return u.position
	var approach := clampf(d-56., 0., 49.)
	var slide := 13. if u.attack_count%2 == 0 else -7.
	return u.position + dir*approach + side*slide


func _plan(game, u) -> void:
	if u.order == "patrol" and not u.line and u.position.distance_squared_to(u.destination)<7.*7.:
		u.next_move = 0.
	if u.next_move > 0. or u.back_out > 0.:
		return
	var goal: Vector3 = u.station if u.hit_hold > 0. else _move_goal(game, u)
	goal.x = clampf(goal.x, -475., 475.)
	goal.z = clampf(goal.z, -615., 615.)
	goal.y = game.field.h(goal.x, goal.z)
	var follow: bool = u.ally and u.order == "follow"
	var period := randf_range(.57,.92) if follow else randf_range(1.9,3.4)
	if u.position.distance_squared_to(goal) < 4.6*4.6:
		u.goal = goal
		u.waypoint = u.route.size()
		u.next_move = period
		return
	if u.waypoint < u.route.size() and u.goal.distance_squared_to(goal) < 6.*6. and not u.blocked:
		u.next_move = period
		return
	# Keep path requests bounded even when a wave spawns in one frame.
	if _path_frame != game.time:
		_path_frame = game.time
		_paths_left = 2
	if _paths_left <= 0:
		u.next_move = randf_range(.06,.21)
		return
	_paths_left -= 1
	u.nav(goal, game)
	u.next_move = period


func _drive(game, u, dt: float) -> void:
	# With no kit and a broken track, skip fruitless path requests. The
	# stationary crew can still observe, traverse and fire a functioning gun.
	if u.wear[2]==3 or u.wear[3]==3:
		u.tick(dt,0.,0.,true,game)
		return
	if u.hit_hold > 0.:
		u.hit_hold -= dt
		if u.hit_hold <= 0. or u.position.distance_squared_to(u.station)<5.*5.:
			u.hit_hold = 0.
			u.next_move = 0.
			u.route.clear()
	if u.stuck > .43 and u.back_out <= 0.:
		u.back_out = randf_range(1.05,1.62)
		u.stuck = 0.
		u.route.clear()
		u.next_move = 0.
		u.compass = 1. if randf() > .5 else -1.
	_plan(game, u)
	var gas := 0.
	var turn := 0.
	var halt := false
	var gap: float = u.position.distance_to(u.goal)
	var reform: bool = u.ally and u.order == "follow" and u.distance > 47.
	var committing: bool = u.order == "push" and gap > 20.
	if u.line and not reform and u.cooldown < 1.22 and u.ready_time > .75:
		halt = not committing or u.deviation < .22
	if u.back_out > 0.:
		u.back_out -= dt
		turn = .82 * u.compass
		gas = -.92
		halt = false
	elif u.line and u.hp < .34*u.max_hp and u.position.distance_to(u.last_known) < 32. and u.cooldown > 1.2:
		gas = -.88
		halt = false
	else:
		while u.waypoint < u.route.size():
			var gap2: float = u.position.distance_squared_to(u.route[u.waypoint])
			if gap2 > 3.55*3.55 and (u.waypoint+1>=u.route.size() or u.position.distance_squared_to(u.route[u.waypoint+1])>=gap2):
				break
			u.waypoint += 1
		var stopping := maxf(3.65,u.speed*u.speed/14.+.82)
		if u.waypoint < u.route.size() and gap > stopping and not halt:
			var v: Vector3 = u.route[u.waypoint]-u.position
			var ang: float = angle_difference(u.yaw, atan2(-v.x,-v.z))
			turn = clampf(ang*2.,-1.,1.)
			gas = clampf(1.-absf(ang)*.83,0.,1.) * clampf(gap/11.,.46,1.)
			if u.speed > 5.6:
				var ahead_index := mini(u.waypoint+3, u.route.size()-1)
				var farther: Vector3 = u.route[ahead_index]-u.position
				if absf(ang)>.54 or v.angle_to(farther)>.39:
					halt = true
			if absf(ang) > 1.15 and absf(u.speed) > 1.:
				halt = true
			# Local separation avoids repeatedly routing through another vehicle.
			var forward: Vector3 = u.forward()
			var right := forward.cross(Vector3.UP)
			for v2 in game.units:
				if u == v2 or u.position.distance_squared_to(v2.position) > 16.*16.:
					continue
				var off: Vector3 = v2.position-u.position
				var ahead := off.dot(forward)
				var lateral := off.dot(right)
				if ahead <= 0. or absf(lateral) > 4.7:
					continue
				var bend := 1. if lateral > .1 else -1.
				if u.hit_hold <= 0. and gap>8. and absf(v2.speed) < 2.2:
					# A stationary vehicle occupies walkable grid cells. Commit to
					# one side long enough to pass instead of steering back into it.
					u.station = v2.position - right*(bend*8.6) + forward*3.7
					u.hit_hold = 5.8
					u.next_move = 0.
				if ahead > 12.:
					continue
				turn = clampf(turn*.36 + bend*(1.3-ahead*.045),-1.,1.)
				gas = minf(gas,clampf((ahead-3.5)/7.,.19,.89))
				if ahead < 5.6 and absf(lateral)<3.4:
					u.stuck += dt*1.36
					halt = true
		else:
			halt = true
			if gap > 7. and u.waypoint >= u.route.size():
				u.next_move = minf(.52,u.next_move)
	u.tick(dt,gas,turn,halt,game)


func _engage(game, u, dt: float) -> void:
	if not u.line or not _live(u.target):
		u.ready_time = maxf(0.,u.ready_time-dt*1.2)
		if u.signal_time > 0.:
			u.aim(u.last_known + CENTER,dt*.72)
		elif absf(u.turn) < .2:
			u.aim(u.position + u.forward()*52. + CENTER,dt*.38)
		return
	if game.skirmish and not game.ops.has_ammo(u):return
	var rival = u.target
	var d: float = u.position.distance_to(rival.position)
	if d > SIGHT:
		u.line = false
		u.watching = false
		u.engaged = false
		u.think_timer = 0.
		return
	var point: Vector3 = rival.position + CENTER
	point += rival.forward() * rival.speed * d * (.0039 if u.enemy or game.skirmish else .0033)
	u.aim(point,dt)
	u.ready_time += dt
	var delay := (3.65 if game.hard else 4.36) if u.enemy else 2.86
	if game.skirmish:delay=2.84 if not game.hard else 2.48
	elif u.ally and u.order == "focus":
		delay = 2.1
	if u.wear[0]==3 or u.suppress > 0. or u.ready_time < delay or u.cooldown > 0. or u.stagger > 0. or u.outside_arc or u.deviation > .04:
		return
	var spread := .52 + d * (.012 if u.enemy or game.skirmish else .011) + absf(rival.speed)*.073 + absf(u.speed)*.085
	if u.attack_count == 0:
		spread *= 1.35 if u.enemy or game.skirmish else 1.12
	if (u.enemy or game.skirmish) and game.hard:
		spread *= .86
	var mark := point + Vector3(randfn(0.,spread),randfn(0.,spread*.55),randfn(0.,spread))
	var start: Vector3 = u.model.muzzle.global_position
	# Recheck immediately before a shot. Moving teammates and newly deployed
	# smoke can enter the line after the previous, lower frequency scan.
	if not game.clear_view(u.model.gun.global_position, rival.position + CENTER, u, rival):
		u.think_timer = 0.
		u.ready_time = maxf(0.,delay-.36)
		return
	var corridor:=AABB(start,Vector3.ZERO).expand(mark).expand(u.model.gun.global_position).grow(6.4)
	for friend in game.units:
		if friend != u and friend.enemy == u.enemy and friend.alive and corridor.has_point(friend.position):
			if friend.intersect(u.model.gun.global_position,start) != null or friend.intersect(start,mark) != null:
				u.ready_time = maxf(0.,delay-.35)
				return
	game.shoot(u,(mark-start).normalized(),game.ai_round(u,rival))
	u.cooldown = (randf_range(6.8,9.6) if u.enemy or game.skirmish else randf_range(6.5,8.8))*u.Fleet.CYCLE[u.profile]/4.
	if game.hard and (u.enemy or game.skirmish):
		u.cooldown *= .93
	u.cooldown *= u.cycle_scale()
	u.attack_count += 1
	u.next_move = minf(.2,u.next_move)
	if u.enemy and u.watching:
		_mark(game,u)


# Platoons, legacy enemies and the host's stand-in crews use the kits
# remaining on their vehicle. Only uninterrupted work spends a kit.
static func repair_step(game, u, dt:float) -> bool:
	if u.ai_kits<=0 or not u.failed():
		u.ai_fixing=0.
		return false
	if not u.alive or u==game.hero or u.remote_control:
		u.ai_fixing=0.
		return false
	# Service before the dormant/offscreen fast paths. Stop hull tracking on
	# casemates as well as turret movement, but keep braking and impact motion.
	u.active=true
	u.distance=u.position.distance_to(game.hero.position)
	u.spotted=maxf(0.,u.spotted-dt)
	u.signal_time=maxf(0.,u.signal_time-dt)
	u.brain=0.
	u.ready_time=0.
	u.line=false
	u.engaged=false
	u.watching=false
	u.following=false
	u.target=null
	if u.ai_fixing==0.:
		u.route.clear()
		u.waypoint=0
		u.back_out=0.
		u.hit_hold=0.
		u.stuck=0.
	var stopped=is_zero_approx(u.speed) and is_zero_approx(u.turn)
	var old:Vector3=u.position
	u.tick(dt,0.,0.,true,game)
	# A ram may displace a parked vehicle during tick. Work must be continuous.
	var moved=Vector2(old.x-u.position.x,old.z-u.position.z).length_squared()>.000001
	if not stopped or moved or u.suppress>0. or not u.can_repair(u.ai_kits,u.hit_pause):
		u.ai_fixing=0.
		return true
	u.ai_fixing+=dt
	if u.ai_fixing+.00001>=u.repair_seconds(u.ai_kits):
		u.repair_gear(u.ai_kits)
		u.ai_kits-=1
		u.ai_fixing=0.
		u.next_move=0.
		u.think_timer=0.
	return true


func step(game, u, dt: float) -> void:
	if not u.alive or u == game.hero or u.remote_control:
		u.ai_fixing=0.
		return
	if repair_step(game,u,dt):
		return
	# An explicit command clears the current path and both decision timers.
	if u.ally and u.route.is_empty() and u.next_move <= 0. and u.think_timer <= 0.:
		u.hit_hold = 0.
		u.back_out = 0.
		u.stuck = 0.
	u.distance = u.position.distance_to(game.hero.position)
	u.spotted = maxf(0.,u.spotted-dt)
	u.signal_time = maxf(0.,u.signal_time-dt)
	u.next_move -= dt
	u.think_timer -= dt
	if u.think_timer <= 0. or (u.line and not _live(u.target)):
		_observe(game,u)
	var idle: bool = not u.ally and not u.line and u.signal_time <= 0. and absf(u.speed)<.1 and \
			u.order in ["guard","hunter"] and u.position.distance_squared_to(_objective(game,u)) < 6.*6.
	u.active = not idle or u.distance < 185.
	if not u.active:
		if u.wear[0]<3:u.cooldown = maxf(0.,u.cooldown-dt)
		u.stagger = maxf(0.,u.stagger-dt)
		u.ready_time = 0.
		u.brain = 0.
		return
	# Driving can run less frequently behind the horizon. Spotting is scheduled
	# independently so a distant escort can still meet an approaching patrol.
	# Keep projected vehicles in sync with the rendered frame, including optics.
	var shown:bool=u.distance<440. and game.is_centered(u.position,1.12 if game.zoom==0 else .48)
	if u.distance > 72. and not shown:
		u.brain += dt
		var interval := .041 if u.distance < 176. or u.engaged else .12
		if u.brain < interval:
			return
		dt = minf(u.brain,.19)
	u.brain = 0.
	_drive(game,u,dt)
	if u.alive:_engage(game,u,dt)
