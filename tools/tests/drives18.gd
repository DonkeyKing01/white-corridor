extends "frontline.gd"
## --headless --path game --script ../tools/tests/drives18.gd
## Optional mission keys after -- select a subset, e.g. -- parcel rescue
## Reuse the campaign QA driver's input, route recovery and camera helpers.
## No direct moves, scores, captures, inventory changes or forced outcomes.
const Book=preload("res://chapters.gd")

var op
var sent:=-1
var tick:=0
var seen


func _destination() -> int:
	match op.kind:
		"parcel":return 1 if op.carrying else 0
		"inspect":return 1 if op.visited[0] else 0
		"lamps":
			if op.visited.count(true)>=3 and op._post()>=0:return op._post()
			for i in [1,2,0,3]:
				if not op.visited[i]:return i
		"survey":
			for i in [0,2,3]:
				if not op.visited[i]:return i
		"balance","station":return 1
		"beacon":
			# Repeatedly taking the same approach can strand the driver. Both
			# relay sites accept the signal, so switch routes on redeployment.
			return (op.deaths%2)+(2 if op.carrying else 0)
		"rescue":return 4 if op.carrying else 1
	return 0


func _pilot():
	var h=game.hero
	if not h.alive:
		goal=-1
		seen=null
		sent=-1
		game.simulation(DT,0.,0.,true,false,false)
		return
	var desired:=_destination()
	if goal!=desired:
		goal=desired
		if goal<4:op.select_site(goal)
		route.clear()
		waypoint=0
		replan=0.
		reverse=0.
		no_progress=0.
		travel_start=h.position
	if op.kind=="aid" and op._post()>=0 and op.support_eta<=0.:op.issue(6)
	if op.kind=="beacon" and op.carrying and sent<0:
		op.issue(3)
		sent=goal
	if op.kind=="escort" and sent<0:
		op.issue(3)
		sent=0
	if op.kind=="link" and sent!=2 and op._post()==0:
		op.select_site(2)
		op.issue(3)
		sent=2
	if op.kind=="rally" and sent<0 and op._held()>=2 and op._post()>=0:
		op.issue(1)
		sent=1
	if tick%6==0 or seen and not seen.alive:seen=visible_target()
	var fire:=aim(seen)
	var axes:=move_input()
	if axes==Vector2.ZERO and h.fixed and seen:
		var towards:Vector3=seen.position-h.position
		var error:=angle_difference(h.yaw,atan2(-towards.x,-towards.z))
		axes.y=clampf(error*2.,-1.,1.)
	game.simulation(DT,axes.x,axes.y,axes.x==0.,fire,false,h.danger_left>0.)


func _single(side:int,index:int) -> bool:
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
	game.free_profile=-1
	game.time_limit=mission.seconds
	seed(game.roster_seed)
	game.prepare(false)
	game.mode="play"
	game.aim_camera(.1)
	op=game.ops
	SITES=op.locations.duplicate()
	SITES.append(op.point(op.BASE))
	sent=-1
	goal=-1
	seen=null
	last_target=null
	recoveries=0
	tick=0
	var n:int=game.units.size()
	while game.mode=="play" and game.time<=game.time_limit+1.:
		_pilot()
		tick+=1
		if tick%30==0:await process_frame
	assert(game.units.size()==n)
	print("DRIVE %d.%d %s arena=%d %s t=%.1f deaths=%d kills=%d team=%s points=%s left=%.0f m recoveries=%d | %s"%[
		side,index,op.kind,game.arena,game.mode,game.time,op.deaths,game.kills,op.score,
		op.owner,site_distance(),recoveries,op.mission_line()])
	await process_frame
	return game.mode=="win"


func run():
	report=false
	game=load("res://battle.gd").new()
	root.add_child(game)
	game.build_world()
	var flags:=OS.get_cmdline_user_args()
	var wins:=0
	var attempts:=0
	var started:=Time.get_ticks_msec()
	for arena in game.MAPS.size():
		for side in 7:
			for index in Book.count(side):
				var mission:=Book.get_mission(side,index)
				if mission.arena!=arena or not flags.is_empty() and mission.kind not in flags:continue
				attempts+=1
				if await _single(side,index):wins+=1
	print("DRIVES %d / %d wins in %.2f seconds"%[wins,attempts,(Time.get_ticks_msec()-started)*.001])
	for voice in game.sound.get_children():
		if voice is AudioStreamPlayer:voice.stop()
	game.queue_free()
	await create_timer(.25).timeout
	quit(0 if wins==attempts and attempts>0 else 1)
