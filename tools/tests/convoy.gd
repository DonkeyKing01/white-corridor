extends SceneTree
## Full campaign regression, 30 Hz. Run from the repository root with:
## godot --headless --path game --script <absolute path>/tools/tests/convoy.gd
## Optional arguments after --: hard, move, smoke, quiet, any number of integer seeds.
## Default: regular difficulty, stationary engagements, seed 1944.
## Exit code 0 means every run captured two checkpoints, met the convoy and won.
## The script samples visible unit centers, so reported accuracy measures simulated
## aiming and collision behavior, not human player skill.
## The driver uses regular simulation inputs. No rewrites of position, damage, ammo,
## mission state, enemy behavior or timers are made during the run.
const Battle = preload("res://battle.gd")
const DT := 1.0 / 30.0
const TIME_LIMIT := 300
var game = Battle.new()
var last_target
var reaction := 0.0
var report := true
var checkpoints := []
var num_repairs := 0
var maneuvers := false
var use_smoke := false

func _initialize():
	call_deferred("run")

func status(what: String):
	if report:
		var p: Vector3 = game.hero.position
		print("%6.2f %s  stage=%d pos=(%.1f,%.1f) hp=%d kills=%d hits=%d/%d ammo=%d" % [
			game.time,what,game.stage+1,p.x,p.z,roundi(game.hero.hp),game.kills,game.hits,game.fired,game.ammo])

func choose():
	var hero = game.hero
	var seen = null
	var best := 135.0
	for u in game.units:
		if not u.enemy or not u.alive:
			continue
		var d: float = hero.position.distance_to(u.position)
		if d>135. or (u.squad>game.stage and not u.active):
			continue
		var score:= d - (42. if u==last_target else 0.)
		if score>=best:
			continue
		if game.clear_view(hero.position+Vector3.UP*2.07,u.position+Vector3.UP*1.58,hero,u):
			seen = u
			best = score
	return seen

func follow(target):
	var hero = game.hero
	if target != last_target:
		reaction = .45
		last_target = target
	reaction = maxf(0.,reaction-DT)
	if target!=null:
		if game.zoom==0:
			game.change_zoom(1)
		var diff: Vector3 = target.position+Vector3.UP*1.57-game.camera_origin()
		game.aim_yaw = rotate_toward(game.aim_yaw,atan2(-diff.x,-diff.z),2.9*DT)
		game.aim_el = move_toward(game.aim_el,atan2(diff.y,Vector2(diff.x,diff.z).length()),1.4*DT)
	else:
		if game.zoom>0:
			game.change_zoom(0)
		game.aim_yaw = rotate_toward(game.aim_yaw,hero.yaw,2.4*DT)
		game.aim_el = move_toward(game.aim_el,-.085,1.2*DT)
	return target!=null and reaction<=0 and hero.cooldown<=0. and game.target_in_view and hero.deviation<.012

func drive(target):
	var hero = game.hero
	var pos: Vector3 = hero.position
	var goal: Vector3 = game.Field.DEST[game.stage]
	var z := maxf(goal.z,pos.z-17.)
	var x: float = game.field.road(z)
	for u in game.units:
		if u==hero or u.alive:
			continue
		var ahead: float = pos.z-u.position.z
		if ahead > -3. and ahead < 22. and absf(u.position.x-x)<5.6:
			x = u.position.x + (6.7 if u.position.x<x else -6.7)
	var heading := atan2(pos.x-x,pos.z-z)
	var steering := clampf(angle_difference(hero.yaw,heading)*2.5,-1.,1.)
	var stop = target!=null or game.zone_range<game.RADII[game.stage]*.56
	if maneuvers and target!=null and hero.cooldown>1.55 and game.zone_range>25. and hero.position.distance_to(target.position)>45.:
		stop=false
	if use_smoke and target!=null and hero.hp<70. and game.supply>0 and game.smoke_charges>0 and game.smoke_cd<=0.:
		game.smoke()
		status("smoke")
		target=null
	var repair = target==null and game.supply>0 and hero.hp<=76.
	var brake = stop or repair
	var shoot = follow(target)
	game.simulation(DT,0. if brake else 1.,0. if brake else steering,brake,shoot,repair,game.hero.danger_left>0. and game.hero.danger_left<4.9)

func run():
	var args := OS.get_cmdline_user_args()
	var seeds: Array[int] = []
	for arg in args:
		if arg=="hard":game.hard=true
		elif arg=="quiet":report=false
		elif arg=="move":maneuvers=true
		elif arg=="smoke":use_smoke=true
		elif arg.is_valid_int():seeds.append(int(arg))
	if seeds.is_empty():seeds.append(1944)
	root.add_child(game)
	game.build_world()
	var wins := 0
	for fixed in seeds:
		if scenario(fixed):wins+=1
		await process_frame
	if seeds.size()>1:print("SERIES %d/%d" % [wins,seeds.size()])
	await create_timer(.1).timeout
	for player in game.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	await create_timer(.1).timeout
	game.queue_free()
	# Allow the dummy audio driver to discharge its in-flight samples.
	await create_timer(.25).timeout
	quit(0 if wins==seeds.size() else 1)

func scenario(fixed: int) -> bool:
	num_repairs=0
	checkpoints.clear()
	last_target=null
	reaction=0.
	seed(fixed)
	game.mode="play"
	game.prepare(false)
	status("start")
	var start := Time.get_ticks_msec()
	var target = null
	for tick in range(TIME_LIMIT*30):
		if game.mode!="play":break
		if tick%6==0 or (target!=null and not target.alive):
			target=choose()
		var stage: int=game.stage
		var hp: float=game.hero.hp
		var supply: int=game.supply
		var reinforced: bool=game.reinforced
		var kills: int=game.kills
		var fired: int=game.fired
		drive(target)
		if game.stage!=stage:
			checkpoints.append(game.ORDER[stage])
			status("captured "+checkpoints.back())
		if game.reinforced and not reinforced:
			checkpoints.append(game.ORDER[2])
			status("contact "+checkpoints.back())
		if game.kills!=kills:status("kill")
		if game.fired!=fired:status("shot")
		if game.hero.hp<hp:status("hit")
		if game.supply<supply:
			num_repairs+=1
			status("repair")
		if tick%600==599:status("progress")
	var success: bool=game.mode=="win" and checkpoints.size()==3 and game.hold>=25.
	status(game.mode+" "+game.defeated_by)
	print("CONVOY %s seed=%d hard=%s elapsed=%.1fs stage=%d contact=%s held=%.1fs kills=%d hits=%d/%d hp=%.1f repairs=%d CPU=%dms" % [
		"PASS" if success else "FAIL",fixed,game.hard,game.time,game.stage+1,game.reinforced,game.hold,
		game.kills,game.hits,game.fired,game.hero.hp,num_repairs,Time.get_ticks_msec()-start])
	if not success:
		for u in game.units:
			if u.alive or u==game.hero:
				print("unit %d pos=%s active=%s stuck=%.2f line=%s hp=%.1f" % [u.code,u.position,u.active,u.stuck,u.line,u.hp])
	return success
