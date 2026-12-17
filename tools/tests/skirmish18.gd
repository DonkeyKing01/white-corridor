extends SceneTree
## Run with --headless --path game --script ../tools/tests/skirmish18.gd
## Add -- sim to run two 180-second autonomous matches on top of the checks.

var g


func _initialize():
	call_deferred("_run")


func _prepare(east:bool,own:int,other:int,budget:int):
	g.large=true
	g.east=east
	g.arena=1 if east else 0
	g.defense=false
	g.skirmish=true
	g.points_mode=false # Exercise the original eliminations-only option.
	g.own_side=own
	g.enemy_side=other
	g.budget=budget
	g.roster_seed=4418+own
	g.free_profile=-1
	g.time_limit=180
	g.prepare(false)
	g.mode="play"
	g.aim_camera(.1)
	assert(g.ops.locations.size()==4 and g.ops.score==[0,0])
	assert(g.units.size()==g.roster_own.size()+g.roster_enemy.size())
	assert(g.hero.profile==g.roster_own[0])
	for u in g.units:
		assert(u.alive and u.position.is_finite())
		assert(u.profile in g.FleetData.GROUPS[other if u.enemy else own])
		for v in g.units:
			if u!=v:assert(u.position.distance_squared_to(v.position)>60.)
	for p in g.ops.locations:
		assert(not g.path(g.hero.position,p).is_empty())


func _rules():
	var op=g.ops
	var h=g.hero
	var count:int=g.units.size()
	var friend=g.units[1]
	var foe=g.units.back()
	assert(friend.ally and foe.enemy)
	for i in 4:
		assert(op.available(i) and op.owner[i]==0 and op.selected==i)
		op.issue(5)
	op.issue(3)
	assert(op.assisted and friend.order=="push")
	op.issue(1)
	assert(friend.order=="follow")
	op.issue(2,op.locations[2])
	assert(op.posted and op.posted.order=="guard")
	op.issue(7)
	assert(not op.assisted and not op.posted)
	# Isolate the four circles from the opening formation.
	for u in g.units:
		u.position=g.field.pos(-420.+u.code*6.,-530. if u.enemy else 530.)
	g.ammo=2
	op.issue(6)
	assert(op.support_eta>0.)
	op.update(12.)
	assert(g.ammo==12 and op.support_eta==0.)
	h.position=op.locations[3]
	foe.position=op.locations[3]+Vector3.RIGHT*12.
	op.update(10.)
	assert(op.contested[3] and op.control[3]==0.)
	foe.position=op.locations[0]
	op.update(8.1)
	assert(op.owner==[-1,0,0,1])
	assert(op.owned==[false,false,false,true])
	foe.hp=32.
	foe.attack_count=op.LOAD
	assert(not op.has_ammo(foe))
	h.hp=41.
	h.part_hit(0,h.part_cap(0)*.6)
	g.supply=0
	g.ammo=0
	op.update(2.)
	assert(op.supply_site==3 and op.supply_time>0.)
	op.update(2.1)
	assert(h.hp>41. and h.damage=="" and g.ammo>0 and g.supply>0)
	assert(foe.hp>32. and op.has_ammo(foe))
	foe.position=op.locations[2]
	h.position=op.locations[0]
	op.update(16.1)
	assert(op.owner[0]==1 and op.owner[2]==-1)
	var id:int=h.get_instance_id()
	g.eliminate(h,foe,false,false)
	assert(not h.alive and op.score==[0,1] and g.mode=="play")
	assert(op.respawn_left>0. and op.deaths==1)
	g.eliminate(foe,h,true,false)
	assert(op.score==[1,1] and g.kills==1)
	op.defeated(foe,h,true)
	assert(op.score==[1,1])
	op.update(8.1)
	assert(h.alive and h.hp==h.max_hp and h.get_instance_id()==id and g.hero==h)
	assert(not foe.alive and op.respawn_left==0.)
	op.update(2.)
	assert(foe.alive and op.respawns.is_empty())
	for i in 12:
		g.eliminate(foe,friend,false,false)
		op.update(10.1)
		assert(foe.alive and g.units.size()==count and op.respawns.is_empty())
		for u in g.units:
			if u!=foe:assert(foe.position.distance_squared_to(u.position)>60.)
	assert(op.friendly_kills==12 and op.score==[13,1])
	assert(g.wreck_cells.is_empty())
	op.select_site(2)
	op.issue(3)
	friend.part_hit(2,100.)
	g.eliminate(friend,foe,false,false)
	op.update(10.1)
	assert(friend.alive and friend.order=="push" and friend.destination==op.locations[2])
	assert(friend.hp==friend.max_hp and friend.wear==[0,0,0,0])
	g.time=180.
	op.update(.01)
	assert(g.mode=="win" and not op.draw and op.remaining==0.)
	print("Skirmish rules passed | east=",g.east," vehicles=",count," | retake, resupply, team score, pooled return")


func _simulate():
	var count:int=g.units.size()
	var first:float=-1.
	var op=g.ops
	var directions:={}
	while g.mode=="play" and g.time<182.:
		g.simulation(.05,0.,0.,true,false,false)
		if first<0. and op.score[0]+op.score[1]>0:first=g.time
		for u in g.units:
			if u!=g.hero and u.alive:directions[u.squad]=true
		if int(g.time*20.)%20==0:
			g.fx._process(.1)
			await process_frame
	print("Skirmish simulation | east=",g.east," first score=",first," final=",op.score,
			" owned=",op.owner," result=",g.mode," units=",g.units.size())
	assert(g.mode!="play" and g.units.size()==count and first>0.)
	assert(directions.size()>=3)


func _run():
	seed(194418)
	g=load("res://battle.gd").new()
	root.add_child(g)
	g.build_world()
	for east in [false,true]:
		_prepare(east,2 if east else 0,1,0 if east else 2)
		_rules()
		await process_frame
		if "sim" in OS.get_cmdline_user_args():
			_prepare(east,3 if east else 2,4 if east else 1,1)
			await _simulate()
	_prepare(true,6,5,1)
	g.time=180.
	g.ops.update(.05)
	assert(g.ops.draw and g.mode=="draw")
	print("Skirmish timer tie passed")
	for voice in g.sound.get_children():
		if voice is AudioStreamPlayer:voice.stop()
	g.queue_free()
	await create_timer(.25).timeout
	quit()
