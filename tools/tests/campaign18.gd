extends SceneTree
## Run with --headless --path game --script ../tools/tests/campaign18.gd
## Add -- drive to exercise normal movement, timing and the live AI as well.
const Book=preload("res://chapters.gd")
var g
var op
var completed:=0
var driven:=0

func _initialize():
	call_deferred("_run")


func _prepare(side:int,index:int):
	var mission=Book.get_mission(side,index)
	g.campaign=true
	g.skirmish=true
	g.chapter=index
	g.own_side=side
	g.enemy_side=mission.enemy
	g.budget=mission.budget
	g.time_limit=mission.seconds
	g.roster_seed=1834+side
	g.free_profile=-1
	g.arena=mission.arena
	g.east=g.arena==1
	g.large=true
	g.defense=false
	g.prepare(false)
	g.mode="play"
	g.aim_camera(.1)
	op=g.ops
	assert(op.kind==mission.kind and not op.mission_line().is_empty())
	assert(op.owner==[0,0,0,0] and g.units.size()==g.roster_own.size()+g.roster_enemy.size())
	for location in op.locations:
		assert(not g.path(g.hero.position,location).is_empty())


func _advance(seconds:float):
	for i in ceili(seconds*4.):
		if g.mode!="play":break
		g.time+=.25
		op.update(.25)
		assert(not op.mission_line().is_empty())


func _visit(i:int,seconds:float=9.):
	g.hero.position=op.locations[i]
	_advance(seconds)


func _score(n:int):
	for i in n:
		g.eliminate(g.units.back(),g.hero,true,false)
		_advance(10.25)


func _rules(side:int,index:int):
	_prepare(side,index)
	# Controlled positions isolate objective logic from bot route choices.
	for u in g.units:u.position=g.field.pos(-420.+u.code*6.,-530. if u.enemy else 530.)
	_advance(1.)
	assert(g.mode=="play")
	match op.kind:
		"anchor":_visit(0,23.)
		"parcel":
			_visit(0)
			assert(op.carrying)
			g.eliminate(g.hero,g.units.back(),false,false)
			assert(not op.carrying)
			_advance(8.25)
			_visit(0)
			_visit(1)
		"pair":
			_visit(0)
			_visit(2,21.)
		"escort":
			_visit(0,17.)
			assert(g.mode=="play" and op.duty==0.)
			g.units[1].position=op.locations[0]+Vector3.RIGHT*9.
			_advance(9.)
		"balance":
			_score(4)
			_visit(1)
		"inspect":
			_visit(1,14.)
			_visit(0,14.)
		"link":
			_visit(0)
			_visit(2,28.)
		"lamps":
			_visit(1)
			_visit(3)
			_visit(0,18.)
		"station":_visit(1,38.)
		"power":
			_visit(0)
			_visit(1,39.)
		"survey":
			for i in [0,2,3]:_visit(i,1.)
		"beacon":
			_visit(1)
			_visit(3,6.)
		"aid":
			_visit(0)
			op.issue(6)
			_visit(1,1.)
			assert(op.support_eta==0. and g.mode=="play")
			_visit(0)
			op.issue(6)
			_advance(12.25)
		"rescue":
			_visit(1)
			g.hero.position=g.field.pos(0.,510.)
			_advance(1.)
		"rally":
			_visit(0)
			g.units[1].position=op.locations[1]+Vector3.RIGHT*9.
			_visit(1)
		"ferry":
			_score(2)
			_visit(1,46.)
	assert(g.mode=="win" and not op.draw)
	completed+=1
	print("Chapter ",side,".",index," arena=",g.arena," roster=",g.units.size()," ",op.kind," passed")


func _drive(side:int,index:int,target:int):
	_prepare(side,index)
	var dest:Vector3=op.locations[target]
	var route:=PackedVector3Array()
	var step:=0
	var replan:=0.
	var tick:=0
	while g.mode=="play" and g.time<g.time_limit+1:
		var h=g.hero
		if replan<=g.time:
			route=g.path(h.position,dest)
			step=0
			replan=g.time+3.
		while step<route.size() and h.position.distance_to(route[step])<6.:step+=1
		var travel:Vector3=(route[step] if step<route.size() else dest)-h.position
		var angle:float=angle_difference(h.yaw,atan2(-travel.x,-travel.z))
		var park:bool=h.position.distance_to(dest)<27.
		if op.kind=="aid" and op._post()>=0 and op.support_eta<=0.:op.issue(6)
		g.simulation(.05,0. if park else clampf(1.-absf(angle),0.,1.),
				0. if park else clampf(angle*2.,-1.,1.),park,false,false)
		tick+=1
		if tick%20==0:await process_frame
	print("Drive ",op.kind," result=",g.mode," seconds=",g.time," teams=",op.score," ",op.mission_line())
	if g.mode=="win":driven+=1


func _run():
	seed(441818)
	g=load("res://battle.gd").new()
	root.add_child(g)
	g.build_world()
	for arena in g.MAPS.size():
		for side in 7:
			assert(Book.count(side)==(3 if side in [1,2] else 2))
			for i in Book.count(side):
				if Book.get_mission(side,i).arena==arena:
					_rules(side,i)
					await process_frame
	assert(completed==16)
	_prepare(0,1)
	g.time=g.time_limit
	op.update(.05)
	assert(g.mode=="loss" and not op.draw)
	print("All 16 objective checks and timeout passed")
	if "drive" in OS.get_cmdline_user_args():
		await _drive(0,0,0)
		await _drive(5,0,0)
		await _drive(3,0,1)
		print("Autonomous runs ",driven," / 3")
	for voice in g.sound.get_children():
		if voice is AudioStreamPlayer:voice.stop()
	g.queue_free()
	await create_timer(.25).timeout
	quit(0 if completed==16 else 1)
