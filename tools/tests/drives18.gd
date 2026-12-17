extends "frontline.gd"
## Headless driving trial, e.g. -- parcel escort or -- hard 1 2 3 to
## repeat the full tour with independent simulation seeds. Omit seeds
## for trial 0. Add B for the eastern branch, verbose for a route trace,
## or profile=4 to select a specific vehicle in compatible chapters.
## Add sample for a win-rate survey. A normal defeat then counts as a
## completed trial, while a hang or missing result still fails the run.
## The driver reads orders from the campaign marker and uses normal controls.
## No teleports, forced kills, inventory changes or direct mission state edits.
const Book=preload("res://chapters.gd")
const BASE_ID:=4
const RADIO_ID:=5

var op
var tick:=0
var seen
var phase_seen:=-1
var step_log:=[]
var verbose:=false
var pause_left:=0.
var advance_until:=0.
var peak_wave:=0
var preferred:=-1
var invalid:=0


func _destination()->int:
	if east and op.phase==0 and op.kind in ["anchor","pair","power","link","ferry"]:return 1
	var next:Vector3=op.objective_pos()
	for i in RADIO_ID:
		if horizontal(next,SITES[i])<1.:return i
	# The command vehicle reports an intermittent map position.
	if horizontal(next,SITES[RADIO_ID])>8.:
		SITES[RADIO_ID]=next
		replan=0.
	return RADIO_ID


func _order():
	var next:=_destination()
	if goal==next and phase_seen==op.phase:return
	phase_seen=op.phase
	goal=next
	route.clear()
	waypoint=0
	replan=0.
	reverse=0.
	no_progress=0.
	contested=0.
	closerange=false
	travel_start=game.hero.position
	if goal<BASE_ID:
		op.select_site(goal)
		# Leave a single car on the supply line before committing the platoon.
		if goal>=2 and op.kind in ["link","pair","power"] and op.branch>=0 and op.posted==null:
			op.issue(2,op.locations[op.branch])
		op.issue(3)
	else:op.issue(1)
	step_log.append("%d/%s@%d"%[op.phase,"ABCDHQ"[goal],int(game.time)])
	if verbose:
		print("ROUTE ",op.kind," ",step_log.back()," player=",game.hero.position,
			" goal=",SITES[goal]," order=",op.mission_line()," posts=",op.owner)


func _pilot():
	var h=game.hero
	if not h.alive:
		goal=-1
		seen=null
		last_target=null
		pause_left=0.
		game.simulation(DT,0.,0.,true,false,false)
		return
	if goal<0 or phase_seen!=op.phase or tick%15==0:_order()
	if op.kind=="aid" and op.phase==0 and op._post() in [0,1] and op.support_eta<=0.:op.issue(6)
	peak_wave=maxi(peak_wave,op.wave)
	if tick%6==0 or seen and not seen.alive:seen=visible_target()
	var fire:=aim(seen)
	var distance:=site_distance()
	var inside:=goal<BASE_ID and distance<36.
	var axes:=Vector2.ZERO
	# Stop to survey or fire. Resume driving between shots and release
	# a blocked aim after a short wait even if the target is still visible.
	var scout:bool=op.kind=="survey" and goal in [2,3] and distance<69.
	var can_fire:bool=seen!=null and h.cooldown<.45 and game.ammo>0
	if can_fire and game.time>=advance_until and not inside:
		pause_left+=DT
		if fire or pause_left>5.:
			advance_until=game.time+4.
			pause_left=0.
	elif not can_fire:pause_left=0.
	var repair:bool=seen==null and game.supply>0 and game.under_fire<=0. and (
		h.wear.has(3) or h.hp<h.max_hp*.45 or game.service>0.)
	if not repair and not scout and (inside or not can_fire or game.time<advance_until):
		axes=move_input()
	if axes==Vector2.ZERO and h.fixed and seen:
		var towards:Vector3=seen.position-h.position
		var error:=angle_difference(h.yaw,atan2(-towards.x,-towards.z))
		axes.y=clampf(error*2.,-1.,1.)
	game.simulation(DT,axes.x,axes.y,axes.x==0.,fire,repair,h.danger_left>0.)


func _single(side:int,index:int,trial:int)->bool:
	var mission:=Book.get_mission(side,index)
	game.campaign=true
	game.skirmish=true
	game.large=true
	game.defense=false
	game.own_side=side
	game.chapter=index
	game.enemy_side=mission.enemy
	game.arena=mission.arena
	game.east=game.arena==1
	game.budget=mission.budget
	game.roster_seed=194400+side*10+index
	game.free_profile=preferred if preferred in game.FleetData.pool(side) else -1
	game.time_limit=mission.seconds
	seed(game.roster_seed+trial*1000)
	game.prepare(false)
	game.mode="play"
	game.aim_camera(.45)
	op=game.ops
	SITES=op.locations.duplicate()
	SITES.append(op.point(op.BASE))
	SITES.append(Vector3.ZERO)
	phase_seen=-1
	goal=-1
	seen=null
	last_target=null
	recoveries=0
	recovery_side=1.
	tick=0
	peak_wave=0
	pause_left=0.
	advance_until=0.
	step_log.clear()
	if verbose:print("ROSTER ",op.kind," home=",game.roster_own," away=",game.roster_enemy)
	var n:int=game.units.size()
	while game.mode=="play" and tick<=int((mission.seconds+2.)/DT):
		_pilot()
		tick+=1
		if tick%90==0:await process_frame
		if verbose and tick%900==0:
			print("STATE t=",int(game.time)," pos=",game.hero.position,
				" hp=",game.hero.hp," remaining=",snappedf(site_distance(),.1) if goal>=0 else -1.,
				" wave=",op.wave," line=",int(op.integrity)," team=",op.score," objective=",op.mission_line())
	var ok:bool=game.units.size()==n and game.mode in ["win","loss"] and not op.draw
	if not ok:
		invalid+=1
		push_error("DRIVE invalid end state "+op.kind)
	print("DRIVE %d.%d %s trial=%d hard=%s arena=%d %s t=%.1f/%d deaths=%d kills=%d team=%s posts=%s hp=%d recoveries=%d wave=%d line=%d medal=%s profile=%d steps=%s | %s | %s"%[
		side,index,op.kind,trial,game.hard,game.arena,game.mode,game.time,game.time_limit,op.deaths,game.kills,
		op.score,op.owner,int(game.hero.hp),recoveries,peak_wave,int(op.integrity),op.medal_earned,
		game.hero.profile,",".join(step_log),op.mission_line(),game.defeated_by])
	await process_frame
	return ok and game.mode=="win"


func run():
	if DisplayServer.get_name()!="headless":
		push_error("drives18.gd requires --headless")
		quit(2)
		return
	report=false
	game=load("res://battle.gd").new()
	root.add_child(game)
	game.build_world()
	var flags:=[]
	var trials:Array[int]=[]
	var sample:=false
	for arg in OS.get_cmdline_user_args():
		if arg=="hard":game.hard=true
		elif arg=="verbose":verbose=true
		elif arg=="sample":sample=true
		elif arg=="B":east=true
		elif arg.begins_with("profile="):preferred=int(arg.get_slice("=",1))
		elif arg.is_valid_int():trials.append(int(arg))
		else:flags.append(arg)
	if trials.is_empty():trials.append(0)
	var wins:=0
	var attempts:=0
	var started:=Time.get_ticks_msec()
	for arena in game.MAPS.size():
		for side in Book.DATA.size():
			for index in Book.count(side):
				var mission:=Book.get_mission(side,index)
				if mission.arena!=arena or not flags.is_empty() and mission.kind not in flags:continue
				for trial in trials:
					attempts+=1
					if await _single(side,index,trial):wins+=1
	print("DRIVES %d / %d wins in %.2f seconds, invalid=%d"%[wins,attempts,(Time.get_ticks_msec()-started)*.001,invalid])
	for voice in game.sound.get_children():
		if voice is AudioStreamPlayer:voice.stop()
	op=null
	game.queue_free()
	await process_frame
	var drain_until:=Time.get_ticks_msec()+400
	await create_timer(.30).timeout
	while Time.get_ticks_msec()<drain_until:await process_frame
	quit(0 if attempts>0 and invalid==0 and (sample or wins==attempts) else 1)
