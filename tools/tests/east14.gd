extends "frontline.gd"
## Use the same driver, orders, timeout and success criteria as the valley.
## -- quiet 1944          route A, Soviet medium
## -- B heavy quiet 1944  route B, Soviet heavy
## -- tiger quiet 1944    route A, German heavy
## -- B panzer quiet 1944 route B, German medium
## Other seeds and hard/nosmoke options are handled by frontline.gd.

func scenario(fixed:int) -> bool:
	game.east=true
	var flags:=OS.get_cmdline_user_args()
	game.eastern_choice=4
	if flags.has("heavy"):game.eastern_choice=5
	elif flags.has("tiger"):game.eastern_choice=3
	elif flags.has("panzer"):game.eastern_choice=2
	elif flags.has("stug"):game.eastern_choice=6
	if "mission" in game:game.mission=3
	print("EAST route=%s profile=%d" % ["B" if east else "A",game.eastern_choice])
	var completed:=super.scenario(fixed)
	var defended:bool=game.ops.station_wave and game.ops.victor>=game.ops.HOLD_EAST
	print("EAST final defense %.2f seconds, final wave spawned=%s" % [game.ops.victor,game.ops.station_wave])
	return completed and defended

func issue(next:int) -> void:
	if command_history.is_empty():
		var counts:={}
		var soviet:bool=not game.german()
		var hostile:=[2,3,6] if soviet else [4,5]
		var ally:=4 if soviet else 2
		for vehicle in game.units:
			counts[vehicle.profile]=counts.get(vehicle.profile,0)+1
			if vehicle.enemy:assert(vehicle.profile in hostile)
			elif vehicle.ally:assert(vehicle.profile==(6 if not soviet and vehicle.code==34 else ally))
		print("EAST roster=",counts," sites=",game.ops.locations)
		assert(game.east and game.hero.profile==game.eastern_choice)
		assert(counts.has(hostile[0]) and counts.has(hostile[1]) and counts.has(ally))
		assert(counts.has(6))
		assert(game.ops.locations.size()==4)
	super.issue(next)
