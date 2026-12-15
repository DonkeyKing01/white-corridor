extends SceneTree
## Autonomous player regression for the large cooperative battle.
## godot --headless --path game --script <absolute path>/tools/tests/frontline.gd
## Arguments after -- : B, hard, quiet, nosmoke, any numeric seeds.
## Steering, optics, firing, repairs and orders go through game controls.
## Navigation follows the same public path query available to the unit AI.
## An engagement is permitted only against a live hostile with clear line of sight.
const DT:=1./30.
const MAX_SECONDS:=570
var SITES:Array
const LABELS:=["A","B","C","D"]
const RADIUS:=40.
var game
var report:=true
var east:=false
var use_smoke:=true
var goal:=-1
var command_history: Array[int]=[]
var captures: Array[int]=[]
var capture_times: Array[float]=[]
var capture_stays: Array[float]=[]
var last_target
var settle:=0.
var repairs:=0
var smoke_uses:=0
var team_at_start:=0
var route:=PackedVector3Array()
var waypoint:=0
var replan:=0.
var reverse:=0.
var recovery_side:=1.
var recoveries:=0
var on_site:=0.
var contested:=0.
var travel:=0.
var last_position:=Vector3.ZERO
var travel_start:=Vector3.ZERO
var no_progress:=0.
var closerange:=false
var focus_enemy
var scope_failure:=0.
var stationary_wait:=0.
var last_score:=0
var pending_attempts:=0
var resume_route:=0.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game=load("res://battle.gd").new()
	var seeds:Array[int]=[]
	for arg in OS.get_cmdline_user_args():
		if arg=="hard":game.hard=true
		elif arg=="quiet":report=false
		elif arg.to_lower()=="b":east=true
		elif arg=="nosmoke":use_smoke=false
		elif arg.is_valid_int():seeds.append(int(arg))
	if seeds.is_empty():seeds.append(1944)
	game.large=true
	game.defense=false
	root.add_child(game)
	var started:=Time.get_ticks_msec()
	game.build_world()
	print("FRONTLINE world ready in %dms" % (Time.get_ticks_msec()-started))
	var wins:=0
	for fixed in seeds:
		if scenario(fixed):wins+=1
		await process_frame
	if seeds.size()>1:print("FRONTLINE SERIES %d/%d" % [wins,seeds.size()])
	await create_timer(.1).timeout
	for voice in game.sound.get_children():
		if voice is AudioStreamPlayer:voice.stop()
	await create_timer(.1).timeout
	game.queue_free()
	await create_timer(.25).timeout
	quit(0 if wins==seeds.size() else 1)

func horizontal(a:Vector3,b:Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func site_distance() -> float:
	return horizontal(game.hero.position,SITES[goal])

func count_allies() -> int:
	var result:=0
	for u in game.units:
		if u!=game.hero and u.ally and u.alive:result+=1
	return result

func log_state(what:String) -> void:
	if not report:return
	var p:Vector3=game.hero.position
	print("%6.2f %s point=%s pos=(%.1f,%.1f) remaining=%.1f allies=%d hp=%.1f kills=%d hits=%d/%d ammo=%d" % [
		game.time,what,LABELS[goal],p.x,p.z,site_distance(),count_allies(),game.hero.hp,
		game.kills,game.hits,game.fired,game.ammo])

func issue(next:int) -> void:
	goal=next
	command_history.append(next)
	route.clear()
	waypoint=0
	replan=0.
	reverse=0.
	contested=0.
	on_site=0.
	no_progress=0.
	closerange=false
	travel_start=game.hero.position
	game.ops.issue(3)
	log_state("order")

func visible_target():
	var h=game.hero
	var best:=10000.
	var chosen=null
	for u in game.units:
		if not u.enemy or not u.alive:continue
		var d:Vector3=u.position-h.position
		var distance:=d.length()
		if distance>184.:continue
		var rel:=absf(angle_difference(game.aim_yaw,atan2(-d.x,-d.z)))
		var cost:=distance+rel*13.-(57. if u==last_target else 0.)
		if cost>=best:continue
		if game.clear_view(h.position+Vector3.UP*2.08,u.position+Vector3.UP*1.57,h,u):
			chosen=u
			best=cost
	return chosen

func aim(target) -> bool:
	if target!=last_target:
		settle=.44
		scope_failure=0.
		last_target=target
	settle=maxf(0.,settle-DT)
	if target==null:
		if game.zoom>0:game.change_zoom(0)
		game.aim_yaw=rotate_toward(game.aim_yaw,game.hero.yaw,2.3*DT)
		game.aim_el=move_toward(game.aim_el,-.071,1.2*DT)
		return false
	if game.zoom==0:game.change_zoom(1)
	var diff:Vector3=target.position+Vector3.UP*1.57-game.camera_origin()
	var yaw:=atan2(-diff.x,-diff.z)
	var el:=clampf(atan2(diff.y,Vector2(diff.x,diff.z).length()),-.48,.42)
	game.aim_yaw=rotate_toward(game.aim_yaw,yaw,2.8*DT)
	game.aim_el=move_toward(game.aim_el,el,1.4*DT)
	var centered:=absf(angle_difference(game.aim_yaw,yaw))<.016
	if centered and not game.target_in_view:scope_failure+=DT
	else:scope_failure=0.
	if not (settle<=0. and centered and game.hero.cooldown<=0. and game.ammo>0):return false
	if not game.target_in_view or game.hero.deviation>.012 or absf(game.hero.speed)>1.3:return false
	# A friendly can cross the reticle while the turret turns.
	var start:Vector3=game.camera_origin()
	var pair=game.trace(start,start+game.view_dir()*260.,game.hero)
	return pair[1]!=null and pair[1].enemy and pair[1].alive

func move_input() -> Vector2:
	var h=game.hero
	var p:Vector3=h.position
	var dest:Vector3=SITES[goal]
	replan-=DT
	if site_distance()<26. and not closerange:
		return Vector2.ZERO
	if closerange:
		# Shift a few metres when another vehicle or a wreck obscures the circle.
		var phase:=floorf(contested/8.)*PI*.5
		dest+=Vector3(cos(phase),0,sin(phase))*11.
	if reverse>0.:
		reverse-=DT
		replan=0.
		return Vector2(-.9,.76*recovery_side)
	if h.stuck>.52 or no_progress>5.:
		reverse=1.44
		recovery_side*=-1.
		recoveries+=1
		no_progress=0.
		hint_route()
		return Vector2(-1.,.74*recovery_side)
	if route.is_empty() or replan<=0. or waypoint>=route.size():
		var terrain_dest:Vector3=game.field.pos(dest.x,dest.z)
		route=game.path(p,terrain_dest)
		waypoint=0
		replan=6.
	while waypoint<route.size() and horizontal(route[waypoint],p)<4.75:
		waypoint+=1
	var next:Vector3=route[waypoint] if waypoint<route.size() else dest
	var d:=next-p
	var gap:=angle_difference(h.yaw,atan2(-d.x,-d.z))
	var steering:=clampf(gap*2.27,-1.,1.)
	if horizontal(dest,p)<3. or absf(gap)>.91:return Vector2(0.,steering)
	var gas:=clampf(1.-absf(gap)*.87,.19,1.)
	if waypoint+1<route.size() and d.length()<11.:
		var following:=route[waypoint+1]-next
		if absf(angle_difference(h.yaw,atan2(-following.x,-following.z)))>.6:
			gas=minf(gas,.49)
	# A slow progress watchdog backs the driver out of temporary friendly queues.
	if horizontal(p,travel_start)>2.35:
		travel_start=p
		no_progress=0.
	else:no_progress+=DT
	return Vector2(gas,steering)

func hint_route() -> void:
	if report and recoveries<=8:
		var next:Vector3=route[waypoint] if waypoint<route.size() else SITES[goal]
		log_state("reverse toward (%.1f,%.1f)" % [next.x,next.z])

func operate(target) -> void:
	var h=game.hero
	# Use the same limited reserve command available from the HUD.
	if game.ops.reinforcements>0 and game.ops.support_eta<=0. and (game.ammo<=6 or (game.ops.posted==null and count_allies()==0)):
		game.ops.issue(6)
		log_state("reserve")
	if use_smoke and target!=null and h.hp<46. and game.supply>0 and game.smoke_charges>0 and game.smoke_cd<=0.:
		game.smoke()
		smoke_uses+=1
		log_state("smoke")
		target=null
		focus_enemy=null
	var repair:bool=target==null and h.hp<100. and game.supply>0 and (h.hp<66. or h.damage!="" or game.service>0.)
	# A persistent selection can hold the driver outside move_input(), where
	# the route watchdog normally runs. Give navigation a bounded turn.
	if target!=null and not repair and absf(h.speed)<.5:
		stationary_wait+=DT
		if stationary_wait>7.:
			stationary_wait=0.
			resume_route=4.
	else:stationary_wait=0.
	if resume_route>0.:
		resume_route-=DT
		target=null
	var fire:=aim(target)
	if game.hits!=last_score:
		last_score=game.hits
		pending_attempts=0
	if fire:
		pending_attempts+=1
		if pending_attempts<3:stationary_wait=0.
		else:pending_attempts=0
	var input:=Vector2.ZERO
	if not repair:
		if target==null or scope_failure>1.8 or game.ammo<=0:
			input=move_input()
		else:
			var d:Vector3=target.position-h.position
			var turn:=angle_difference(h.yaw,atan2(-d.x,-d.z))
			if absf(turn)>.33:input.y=clampf(turn*2.,-1.,1.)
	game.simulation(DT,input.x,input.y,input.x==0.,fire,repair,game.hero.danger_left>0. and game.hero.danger_left<4.9)

func observe() -> void:
	var p:Vector3=game.hero.position
	travel+=horizontal(p,last_position)
	last_position=p
	if site_distance()<=RADIUS:
		var blocked:=false
		for u in game.units:
			if u.enemy and u.alive and horizontal(u.position,SITES[goal])<=RADIUS:
				blocked=true
				break
		if blocked:
			contested+=DT
			on_site=0.
		else:
			on_site+=DT
			contested=0.
		closerange=contested>10.
	else:
		closerange=false
		contested=0.
		on_site=0.
	if game.ops.owned[goal] and not captures.has(goal):
		captures.append(goal)
		capture_times.append(snappedf(game.time,.1))
		capture_stays.append(snappedf(on_site,.1))
		log_state("captured")
	var selected:int=game.ops.selected
	if game.mode=="play" and selected!=goal and selected>=0 and selected<SITES.size():
		issue(selected)

func scenario(fixed:int) -> bool:
	command_history.clear()
	captures.clear()
	capture_times.clear()
	capture_stays.clear()
	goal=-1
	last_target=null
	focus_enemy=null
	settle=0.
	scope_failure=0.
	stationary_wait=0.
	last_score=0
	pending_attempts=0
	resume_route=0.
	travel=0.
	repairs=0
	smoke_uses=0
	recoveries=0
	recovery_side=1.
	seed(fixed)
	game.large=true
	game.defense=false
	game.mode="play"
	game.prepare(false)
	SITES=game.ops.locations
	last_position=game.hero.position
	team_at_start=count_allies()
	if east:game.ops.select_site(1)
	issue(game.ops.selected)
	var started:=Time.get_ticks_msec()
	for tick in range(MAX_SECONDS*30):
		if game.mode!="play":break
		if tick%6==0 or (focus_enemy!=null and not focus_enemy.alive):
			focus_enemy=visible_target()
		var hp:float=game.hero.hp
		var killed:int=game.kills
		var fired:int=game.fired
		var kits:int=game.supply
		operate(focus_enemy)
		observe()
		if game.kills!=killed:log_state("kill")
		if game.fired!=fired:log_state("shot")
		if game.hero.hp<hp:log_state("hit")
		if game.supply<kits:
			repairs+=1
			log_state("repair")
		if tick%750==749:log_state("progress")
	var expected:=[1 if east else 0,2,3]
	var won:bool=game.mode=="win" and game.hero.alive and team_at_start==3 and captures==expected
	log_state(game.mode+" "+game.defeated_by)
	print("FRONTLINE %s seed=%d hard=%s elapsed=%.1fs orders=%s captured=%s times=%s clear_stays=%s travel=%.1f allies=%d/%d kills=%d hits=%d/%d hp=%.1f repairs=%d smoke=%d recoveries=%d CPU=%dms" % [
		"PASS" if won else "FAIL",fixed,game.hard,game.time,str(command_history),str(captures),str(capture_times),
		str(capture_stays),travel,count_allies(),team_at_start,game.kills,game.hits,game.fired,
		game.hero.hp,repairs,smoke_uses,recoveries,Time.get_ticks_msec()-started])
	if not won and report:
		print("mode=",game.mode," reason=",game.defeated_by," owned=",game.ops.owned," selected=",game.ops.selected)
		for u in game.units:
			if u.alive or u==game.hero:
				print("unit %d ally=%s pos=%s active=%s stuck=%.2f line=%s hp=%.1f" % [u.code,u.ally,u.position,u.active,u.stuck,u.line,u.hp])
	return won
