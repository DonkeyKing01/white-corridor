extends SceneTree
## Each faction drives the same six AI slots from both ends of every field.
## The Kinmen teams include two ships. WC_MAP selects one field, WC_TRIALS the
## number of rosters per run and WC_SAMPLE offsets the random seeds.
## The player is an observer outside the roster. Use full game damage & scoring.
const Battle=preload("res://battle.gd")
const Skirmish=preload("res://skirmish.gd")
const Fleet=preload("res://fleet.gd")
var g
var failures:=0
var result:=[0,0,0]
var totals:=[0,0]

func _initialize():run.call_deferred()

func sample(arena:int,side:int,trial:int):
	var key=89000+arena*100+trial+int(OS.get_environment("WC_SAMPLE"))*1000
	seed(key)
	g.large=true
	g.skirmish=true
	g.points_mode=true
	g.arena=arena
	g.own_side=side
	var pair:int=19 if arena==9 else 15
	g.enemy_side=pair-side
	g.budget=1
	g.roster_seed=key
	g.time_limit=180
	g.manual_enabled=true
	g.manual_own.clear()
	g.manual_enemy.clear()
	var order:Array={7:[1,3,0,2,4,1],8:[0,1,2,2,1,0],9:[0,1,0,1,0,1]}[arena]
	var home:Array=Fleet.pool(side,arena)
	var away:Array=Fleet.pool(pair-side,arena)
	for i in 6:
		var slot:int=order[(trial+i)%6]
		g.manual_own.append(home[slot])
		g.manual_enemy.append(away[slot])
	g.prepare(false)
	g.mode="play"
	var op=g.ops
	var lead=g.hero
	g.hero=g.spawn(Vector3(g.limits.x-30.,0,g.limits.y-30.),0.,false,99,-1,1)
	g.units.erase(g.hero)
	g.hero.visible=false
	lead.ally=true
	op._crews[lead]=Skirmish.Crew.new()
	# The opposing first vehicle starts forward, and so does a player's.
	if arena!=8 and not lead.naval:
		var spot:Vector3=op._space(g.field.ashore(op.SITES[trial%2].lerp(op.SITES[trial%2^2],.12),op.SITES[trial%2]),lead)
		if spot.is_finite():g.redeploy(lead,spot,g.field.facing(false))
	# Start each opposing pair in rotationally symmetric positions.
	for i in 6:
		var friend=g.units[i]
		var foe=g.units[i+6]
		var p:Vector3=friend.position
		var target:int=(i+trial)%2+(2 if i>=3 else 0)
		# The surveyed fields have no symmetry: keep their own start lines.
		if arena==8 and not foe.naval:g.redeploy(foe,g.field.pos(-p.x,-p.z),PI)
		op._dispatch(friend,target,false)
		op._dispatch(foe,3-target,false)
	var water=0
	var sway:=[0,0]
	for t in 3601:
		if g.mode!="play":break
		g.simulation(.05,0.,0.,true,false,false)
		if t%20==0:
			for u in g.units:
				if u.alive and u.afloat:water+=1
			if op.convoy:
				for i in 2:sway[i]+=op.convoy.count(1-2*i)
			g.fx._process(.1)
			await process_frame
	var points:Array=op.score.duplicate()
	var kills:Array=op.eliminations.duplicate()
	if side in [8,10]:
		points.reverse()
		kills.reverse()
	if op.convoy:print("SEA lane seconds ",sway," loads ",op.convoy.served)
	var winner:int=0 if points[0]>points[1] else (1 if points[1]>points[0] else 2)
	result[winner]+=1
	for i in 2:totals[i]+=points[i]
	print("MATCH ",arena," ",trial," ",side," | first second ",points," kills ",kills," | afloat ",water," | ",g.mode)
	if g.mode=="play" or points[0]+points[1]==0 or (arena==7 and water==0):failures+=1
	g.hero.queue_free()
	await process_frame

func run():
	g=Battle.new()
	root.add_child(g)
	g.build_world()
	var maps:Array=[int(OS.get_environment("WC_MAP"))] if OS.has_environment("WC_MAP") else [7,8,9]
	var trials:=int(OS.get_environment("WC_TRIALS")) if OS.has_environment("WC_TRIALS") else 12
	for id in maps:
		for trial in trials:
			for side in ([9,10] if id==9 else [7,8]):await sample(id,side,trial)
		print("STANDINGS ",id," wins/draw ",result," combined ",totals)
		totals=[0,0]
		result=[0,0,0]
	g.queue_free()
	await create_timer(.3).timeout
	print("MATCHES failures=",failures)
	quit(1 if failures else 0)
