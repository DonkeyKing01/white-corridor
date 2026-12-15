extends SceneTree
## Standalone four-wave village defense regression. From the repository root:
## godot --headless --path game --script <absolute path>/tools/tests/dusk.gd
## After -- supply any seeds, hard, quiet, static, or smoke.
## This drives the same 30 Hz gameplay controls as convoy.gd. Only visible vehicles
## can be selected. The test never resets HP, resources, cooldowns or positions.
const DT := 1.0/30.0
const LIMIT := 360
const CENTER := Vector3(0.,0.,-47.)
const PATROL := [Vector3(0,0,-10),Vector3(0,0,9),Vector3(11,0,1),Vector3(-8,0,-1)]
var game
var report := true
var mobile := true
var use_smoke := false
var last_target
var reaction := 0.
var no_contact := 0.
var patrol_index := 0
var repairs := 0
var max_radius := 0.
var waves: Array[int] = []
var times: Array[float] = []
var previous_shot := -1.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game=load("res://battle.gd").new()
	var seeds: Array[int] = []
	for arg in OS.get_cmdline_user_args():
		if arg=="hard":game.hard=true
		elif arg=="quiet":report=false
		elif arg=="static":mobile=false
		elif arg=="smoke":use_smoke=true
		elif arg.is_valid_int():seeds.append(int(arg))
	if seeds.is_empty():seeds.append(1944)
	root.add_child(game)
	game.build_world()
	var wins:=0
	for fixed in seeds:
		if scenario(fixed):wins+=1
		await process_frame
	if seeds.size()>1:print("DUSK SERIES %d/%d" % [wins,seeds.size()])
	# Let the audio thread receive the queued play/stop events before teardown.
	await create_timer(.1).timeout
	for voice in game.sound.get_children():
		if voice is AudioStreamPlayer:voice.stop()
	await create_timer(.1).timeout
	game.queue_free()
	await create_timer(.25).timeout
	quit(0 if wins==seeds.size() else 1)

func radius() -> float:
	var p:Vector3=game.hero.position-CENTER
	return Vector2(p.x,p.z).length()

func alive_count() -> int:
	var count:=0
	for u in game.units:
		if u.enemy and u.alive:count+=1
	return count

func log_state(label:String) -> void:
	if not report:return
	print("%6.2f %s wave=%d survivors=%d radius=%.1f hp=%d kills=%d hits=%d/%d ammo=%d" % [
		game.time,label,game.wave,alive_count(),radius(),roundi(game.hero.hp),
		game.kills,game.hits,game.fired,game.ammo])

func record_wave() -> void:
	var current:int=game.wave
	if current>=1 and current<=4 and not waves.has(current):
		waves.append(current)
		times.append(snappedf(game.time,.1))
		log_state("contact")

func visible_target():
	var h=game.hero
	var closest=null
	var best:=10000.
	for u in game.units:
		if not u.enemy or not u.alive:continue
		var diff:Vector3=u.position-h.position
		var span:=diff.length()
		if span>147.:continue
		var delta:=absf(angle_difference(game.aim_yaw,atan2(-diff.x,-diff.z)))
		var cost:=span+delta*16.-(58. if u==last_target else 0.)
		if cost>=best:continue
		if game.clear_view(h.position+Vector3.UP*2.08,u.position+Vector3.UP*1.57,h,u):
			closest=u
			best=cost
	return closest

func aim(target) -> bool:
	if target!=last_target:
		last_target=target
		reaction=.45
	reaction=maxf(0.,reaction-DT)
	if target==null:
		if game.zoom>0:game.change_zoom(0)
		game.aim_yaw=rotate_toward(game.aim_yaw,game.hero.yaw,2.4*DT)
		game.aim_el=move_toward(game.aim_el,-.075,1.2*DT)
		return false
	if game.zoom==0:game.change_zoom(1)
	var v:Vector3=target.position+Vector3.UP*1.57-game.camera_origin()
	var bearing:=atan2(-v.x,-v.z)
	var lift:=clampf(atan2(v.y,Vector2(v.x,v.z).length()),-.48,.42)
	game.aim_yaw=rotate_toward(game.aim_yaw,bearing,2.9*DT)
	game.aim_el=move_toward(game.aim_el,lift,1.4*DT)
	return reaction<=0. and game.hero.cooldown<=0. and game.target_in_view and game.hero.deviation<.012 and absf(angle_difference(game.aim_yaw,bearing))<.018

func controls(target) -> void:
	var h=game.hero
	var gas:=0.
	var steer:=0.
	var zone:=radius()
	if use_smoke and target!=null and h.hp<44. and game.supply>0 and game.smoke_charges>0 and game.smoke_cd<=0.:
		game.smoke()
		log_state("smoke")
		target=null
	var repair:bool=target==null and game.supply>0 and h.hp<100. and (game.intermission>6.1 or h.hp<=75. or h.damage!="" or game.service>0.)
	if target!=null:
		no_contact=0.
		var to_enemy:Vector3=target.position-h.position
		var gap:=angle_difference(h.yaw,atan2(-to_enemy.x,-to_enemy.z))
		if mobile and absf(gap)>.18:steer=clampf(gap*2.3,-1.,1.)
	else:
		no_contact+=DT
		# Wait at the crossing. Clear a blocked view by moving a few metres
		# along either road if the approaching group has stalled behind wrecks.
		if mobile and not repair and ((no_contact>12. and alive_count()>0) or zone>18.):
			var goal:Vector3=CENTER if zone>18. else CENTER+PATROL[patrol_index]
			var d:Vector3=goal-h.position
			var gap:=angle_difference(h.yaw,atan2(-d.x,-d.z))
			steer=clampf(gap*2.4,-1.,1.)
			if Vector2(d.x,d.z).length()<3. or h.stuck>.65:
				patrol_index=(patrol_index+1)%PATROL.size()
				no_contact=3.
			elif absf(gap)<.55:gas=.58
	var fire:=aim(target)
	game.simulation(DT,gas,steer,gas==0.,fire,repair,game.hero.danger_left>0. and game.hero.danger_left<4.9)

func scenario(fixed:int) -> bool:
	waves.clear()
	times.clear()
	last_target=null
	reaction=0.
	no_contact=0.
	patrol_index=0
	max_radius=0.
	repairs=0
	previous_shot=-1.
	seed(fixed)
	game.mode="play"
	game.defense=true
	game.prepare(false)
	record_wave()
	max_radius=radius()
	var started:=Time.get_ticks_msec()
	var target=null
	for step in range(30*LIMIT):
		if game.mode!="play" or max_radius>35.:break
		if step%6==0 or (target!=null and not target.alive):
			target=visible_target()
		var hp:float=game.hero.hp
		var kills:int=game.kills
		var shots:int=game.fired
		var supply:int=game.supply
		controls(target)
		max_radius=maxf(max_radius,radius())
		record_wave()
		if game.kills!=kills:log_state("kill")
		if game.fired!=shots:
			previous_shot=game.time
			log_state("shot")
		if game.hero.hp<hp:log_state("hit")
		if game.supply<supply:
			repairs+=1
			log_state("repair")
		if step%600==599:log_state("progress")
	var ok:bool=game.mode=="win" and waves==[1,2,3,4] and alive_count()==0 and game.hero.alive and max_radius<=35.
	log_state(game.mode+" "+game.defeated_by)
	print("DUSK %s seed=%d hard=%s elapsed=%.1fs wave_times=%s survivors=%d max_radius=%.1f kills=%d hits=%d/%d hp=%.1f repairs=%d CPU=%dms" % [
		"PASS" if ok else "FAIL", fixed, game.hard,game.time,str(times),alive_count(),max_radius,game.kills,game.hits,game.fired,
		game.hero.hp,repairs,Time.get_ticks_msec()-started])
	if not ok and report:
		print("mode=",game.mode," reason=",game.defeated_by," last shot=",previous_shot," waves=",waves)
		for u in game.units:
			if u.alive or u==game.hero:
				print("unit %d pos=%s active=%s stuck=%.2f line=%s hp=%.1f" % [u.code,u.position,u.active,u.stuck,u.line,u.hp])
	return ok
