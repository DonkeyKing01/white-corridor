extends SceneTree
## Run with --headless --path game --script ../tools/tests/campaign18.gd
## Controlled vehicle positions isolate the 16 objective state machines.
## drives18.gd repeats the tour using movement, player orders and live AI.
const Book=preload("res://chapters.gd")
const DT:=.25
var g
var op
var completed:=0
var medals:=0
var defenses:=0
var checks:=0
var failures:=0


func _initialize():
	if DisplayServer.get_name()!="headless":
		push_error("campaign18.gd requires --headless")
		quit(2)
		return
	_run.call_deferred()


func _check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		push_error("CAMPAIGN %s t=%.2f %s | %s | %s"%[
			op.kind,g.time,g.mode,label,op.mission_line()])
	return ok


func _prepare(side:int,index:int,veteran:=false):
	var mission:=Book.get_mission(side,index)
	g.campaign=true
	g.skirmish=true
	g.chapter=index
	g.own_side=side
	g.enemy_side=mission.enemy
	g.budget=mission.budget
	g.time_limit=mission.seconds
	g.roster_seed=194400+10*side+index
	g.free_profile=-1
	g.arena=mission.arena
	g.east=g.arena==1
	g.large=true
	g.defense=false
	g.hard=veteran
	seed(g.roster_seed)
	g.prepare(false)
	g.mode="play"
	g.aim_camera(.45)
	op=g.ops
	_check(op.kind==mission.kind and op.phase==0 and not op.medal_earned,"initial objective")
	_check(not mission.route.is_empty() and not mission.challenge.is_empty(),"briefing")
	_check(not op.stage_text().is_empty() and not op.mission_line().is_empty()
			and not op.hint_line().is_empty() and not op.challenge_line().is_empty(),"orders")
	_check(op.owner==[0,0,0,0] and g.units.size()==g.roster_own.size()+g.roster_enemy.size(),"initial roster")
	_check(not op.points_mode and op.score==[0,0],"skirmish rule leaked into chapter")
	for location in op.locations:
		_check(not g.path(g.hero.position,location).is_empty(),"no path to "+str(location))
	for u in g.units:
		u.position=g.field.pos(-410.+u.code*8.,-530. if u.enemy else 530.)
	_advance(1.)
	_check(g.mode=="play" and op.phase==0,"idle team advanced")


func _advance(seconds:float):
	for i in ceili(seconds/DT):
		if g.mode!="play":break
		g.time+=DT
		op.update(DT)
	if g.mode=="play":
		_check(not op.mission_line().is_empty() and op.objective_pos().is_finite(),"invalid active objective")


func _visit(i:int,seconds:=9.):
	g.hero.position=op.locations[i]
	_advance(seconds)


func _home(seconds:=1.):
	g.hero.position=op.point(op.BASE)
	_advance(seconds)


func _kill(target=null):
	if not target:
		for u in g.units:
			if u.enemy and u.alive:
				target=u
				break
	if not _check(target!=null and target.enemy and target.alive,"missing enemy"):return
	var old_score:int=op.score[0]
	g.eliminate(target,g.hero,true,false)
	_check(op.score[0]==old_score+1 and op.respawns.has(target),"kill credit or respawn queue")


func _defend(site:int,withhold:=false):
	if not _check(op.defending and op.defend_site==site,"defense did not start"):return
	var cfg:Array=Book.DEFENSE[op.kind]
	var extra:=int(g.hard)
	_check(op.wave_count==cfg[0]+extra and op.required_kills==cfg[2]+extra
			and op.wave_seconds==cfg[1],"wave configuration")
	_check(op.wave==1 and op.defense_kills==0,"wave or kill count carried over")
	var waves:=[]
	var seconds:float=op.wave_count*op.wave_seconds
	var start:float=g.time
	for i in int(seconds)+2:
		if not op.defending or g.mode!="play":break
		if not waves.has(op.wave):
			waves.append(op.wave)
			_check(not op.attack_sites.is_empty() and site not in op.attack_sites,"invalid wave approach")
		if not withhold and i%11==0:_kill()
		_advance(1.)
	_check(waves.size()==cfg[0]+extra and g.time-start>=seconds-2.,"wave timing "+str(waves))
	if withhold:
		_check(g.mode=="play" and op.defending and op.defense_kills==0,"clock alone completed defense")
		# Model a live AI contact outside the capture circle. The quota
		# alone must not end the last wave before incoming fire stops.
		var contact=g.units.back()
		contact.position=op.locations[site]+Vector3.RIGHT*70.
		contact.engaged=true
		contact.line=false
		_advance(1.)
		_check(op.pressure==0 and op.integrity==100.,"pressure through cover")
		contact.line=true
		_advance(1.)
		for i in op.required_kills:_kill()
		_advance(1.)
		_check(op.defending and op.pressure==1 and op.integrity<100.,"final wave ignored incoming fire")
		_kill(contact)
		_advance(1.)
	_check(g.mode!="loss" and (not op.defending or g.mode=="win"),"defense did not resolve")
	defenses+=1


func _rules(side:int,index:int):
	var initial:=failures
	_prepare(side,index)
	match op.kind:
		"anchor":
			_visit(0)
			_defend(0)
			_check(g.mode=="play" and op.north_site==2,"counterattack should target C")
			_visit(3)
			_check(g.mode=="play","wrong northern branch accepted")
			_visit(2)
		"parcel":
			_visit(1)
			_check(op.carrying and op.branch==1,"collection at B")
			_visit(3)
			_check(g.mode=="play","delivery skipped second southern relay")
			_visit(0)
			_visit(2)
		"pair":
			_visit(0)
			_visit(1)
			_check(g.mode=="play" and op.duty==0.,"two southern points counted as a pair")
			_visit(3)
			_advance(12.)
			_check(g.mode=="play","pair finished before 15 seconds")
			_advance(4.)
		"escort":
			_visit(0)
			_check(op.phase==0 and op.marked_unit.code==33,"rendezvous without liaison")
			var route:Vector3=op.marked_unit.destination
			op.issue(2,op.marked_unit.position)
			_check(op.posted!=null and op.posted!=op.marked_unit,"guard order diverted liaison")
			op.select_site(3)
			op.issue(3)
			_check(op.marked_unit.destination==route,"platoon order diverted liaison")
			op.marked_unit.position=op.locations[0]+Vector3.RIGHT*10.
			_advance(1.)
			_visit(2)
			_check(g.mode=="play","liaison left behind")
			op.marked_unit.position=op.locations[2]+Vector3.RIGHT*10.
			_advance(1.)
		"balance":
			_visit(1)
			var commander=op.marked_unit
			if not _check(commander!=null and commander.enemy,"missing commander"):return
			for u in g.units:
				if u.enemy and u!=commander and op.score[0]<4:_kill(u)
			_advance(1.)
			_check(g.mode=="play" and op.score[0]==4,"commander bypassed")
			_home()
			_kill(commander)
			_advance(1.)
			_check(g.mode=="play","missing report")
			_visit(1,1.)
		"inspect":
			_visit(1,11.)
			_check(not op.visited[1],"short inspection counted")
			_advance(3.)
			_visit(0,14.)
			_check(op.visited[0] and op.visited[1] and g.mode=="play","reports")
			_home()
		"link":
			_visit(1)
			_visit(2,40.)
			_check(op.duty==0. and g.mode=="play","cross-link accepted")
			_visit(3,36.)
			_check(g.mode=="play","line finished before 30 seconds")
			_advance(4.)
		"lamps":
			_visit(1)
			_visit(0)
			_visit(3)
			_defend(3)
		"station":
			_visit(0)
			_check(not op.defending,"wrong water tower")
			_visit(1)
			_defend(1)
		"power":
			_visit(0)
			_visit(1,25.)
			_check(op.duty==0.,"power without a northern connection")
			_visit(2)
			_visit(3)
			_check(g.mode=="play","power bypassed")
			_advance(35.)
		"survey":
			g.hero.speed=5.
			_visit(3,6.)
			_check(not op.visited[3],"moving too fast for survey")
			g.hero.speed=0.
			for i in [3,2]:
				g.hero.position=op.locations[i]+Vector3.RIGHT*62.
				_advance(5.25)
			_check(op.visited[2] and op.visited[3] and g.mode=="play","survey from outside the capture circles")
			_visit(1)
		"beacon":
			_visit(0)
			_visit(3,13.)
			_check(op.carrying and g.mode=="play","signal sent too soon")
			_advance(4.)
			_visit(0,1.)
			_check(g.mode=="play","retreat reused the pickup point")
			_visit(1)
		"aid":
			_visit(1)
			op.issue(6)
			_advance(3.)
			_home()
			_check(op.support_eta==0. and not op.defending,"interrupted delivery")
			_visit(1,1.)
			op.issue(6)
			_advance(11.75)
			_check(not op.defending,"supply arrived early")
			# Enemy arrival on the final tick must cancel even the refill.
			var enemy=g.units.back()
			var previous:Vector3=enemy.position
			enemy.position=op.locations[1]+Vector3.RIGHT*10.
			g.ammo=1
			_advance(DT)
			_check(op.phase==0 and op.support_eta==0. and g.ammo==1,"unsafe handover")
			enemy.position=previous
			_advance(DT)
			op.issue(6)
			_advance(12.25)
			_defend(1)
			_check(g.mode=="play","missing supply transfer")
			g.eliminate(g.hero,g.units.back(),false,false)
			op.choose_spawn(1)
			_advance(op.RETURN_DELAY+.25)
			_visit(0)
			_check(g.mode=="play" and op.phase==2 and not op.carrying,"supply loss or defense replay")
			_visit(1,1.)
			_check(op.carrying,"supply recollection")
			_visit(0)
		"rescue":
			_visit(1)
			_check(op.carrying,"missing crew")
			_visit(0)
			g.hero.position=op.point(op.BASE)+Vector3.RIGHT*45.
			_advance(1.)
			_check(g.mode=="play","evacuation outside the base")
			_home()
		"rally":
			_visit(0)
			_check(op.phase==0,"rally without teammate")
			g.units[1].position=op.locations[0]+Vector3.RIGHT*10.
			_advance(1.)
			_kill()
			g.units[1].position=op.locations[2]+Vector3.RIGHT*10.
			_visit(2,29.)
			_check(g.mode=="play","earlier kill counted in final counterattack")
			_kill()
			_kill()
			_advance(1.)
		"ferry":
			_visit(1)
			_defend(1)
			_check(g.mode=="play","first convoy ended mission")
			_visit(0)
			_defend(0)
			_check(g.mode=="play","second convoy ended before extraction")
			_home()
	if _check(g.mode=="win" and not op.draw,"mission incomplete"):completed+=1
	if _check(op.medal_earned,"challenge not awarded"):medals+=1
	print("CHAPTER %d.%d %s arena=%d %s t=%.2f medal=%s failures=%d"%[
		side,index,op.kind,g.arena,g.mode,g.time,op.medal_earned,failures-initial])


func _interruptions():
	# The test defeats real units and lets each respawn timer run.
	for pair in [[0,1],[4,1],[5,1]]:
		_prepare(pair[0],pair[1])
		_visit(1)
		_check(op.carrying,"no payload to interrupt")
		g.eliminate(g.hero,g.units.back(),false,false)
		_check(not op.carrying and op.phase==0,"cargo survived vehicle loss")
		op.choose_spawn(1)
		_advance(op.RETURN_DELAY+.25)
		_check(g.hero.alive and not op.carrying and g.mode=="play","payload restored on respawn")
		_visit(1)
		match op.kind:
			"parcel":
				_visit(0)
				_visit(3)
				_check(not op.medal_earned,"zero-death challenge awarded")
			"beacon":
				_visit(2,17.)
				_visit(0)
			"rescue":
				_home()
				_check(not op.medal_earned,"detour challenge awarded on direct route")
		_check(g.mode=="win","cannot resume delivery")
		await process_frame
	_prepare(1,1)
	var liaison=op.marked_unit
	liaison.position=op.locations[0]+Vector3.RIGHT*10.
	_visit(0)
	g.eliminate(liaison,g.units.back(),false,false)
	_visit(2,op.BOT_DELAY+1.)
	_check(op.phase==0 and g.mode=="play" and liaison.alive,"escort loss must reset rendezvous")
	liaison.position=op.locations[0]+Vector3.RIGHT*10.
	_visit(0,1.)
	liaison.position=op.locations[2]+Vector3.RIGHT*10.
	_visit(2,1.)
	_check(g.mode=="win" and not op.medal_earned,"replacement escort or medal")
	await process_frame


func _negative_cases():
	_prepare(0,0,true)
	_kill()
	_visit(1)
	_defend(1,true)
	_check(g.mode=="play" and op.north_site==3,"counterattack should target D")
	_visit(3)
	_check(g.mode=="win","veteran alternate route")
	await process_frame
	_prepare(0,0)
	_visit(0)
	var wave_left:float=op.wave_left
	var intruder=g.units.back()
	intruder.position=op.locations[0]+Vector3.RIGHT*10.
	_advance(5.)
	_check(op.contested[0] and op.wave_left==wave_left,"contested countdown")
	_home(90.)
	_check(g.mode=="loss" and op.integrity<=0. and not op.medal_earned and g.time<g.time_limit,"breached line")
	await process_frame
	_prepare(2,1)
	_visit(0)
	_visit(2,18.)
	var earned:float=op.duty
	intruder=g.units.back()
	intruder.position=op.locations[0]
	_advance(36.)
	_check(g.mode=="play" and op.owner[0]==-1 and op.duty==earned,"link advanced through invasion")
	_kill(intruder)
	_visit(0,17.)
	_advance(21.)
	_check(g.mode=="win" and not op.medal_earned,"broken link did not resume or awarded perfect medal")
	await process_frame
	_prepare(0,1)
	g.time=g.time_limit
	op.update(DT)
	_check(g.mode=="loss" and not op.draw and not op.medal_earned,"timeout")


func _run():
	g=load("res://battle.gd").new()
	root.add_child(g)
	g.build_world()
	for arena in g.MAPS.size():
		for side in Book.DATA.size():
			for i in Book.count(side):
				if Book.get_mission(side,i).arena==arena:
					_rules(side,i)
					await process_frame
	await _interruptions()
	await _negative_cases()
	_check(completed==16 and medals==16 and defenses==7,"incomplete coverage")
	print("CAMPAIGN chapters=%d/16 medals=%d/16 defenses=%d checks=%d failures=%d"%[
		completed,medals,defenses,checks,failures])
	for voice in g.sound.get_children():
		if voice is AudioStreamPlayer:voice.stop()
	op=null
	g.queue_free()
	await process_frame
	# The mixer runs in wall time even when the simulation is accelerated.
	var drain_until:=Time.get_ticks_msec()+400
	await create_timer(.30).timeout
	while Time.get_ticks_msec()<drain_until:await process_frame
	quit(0 if not failures else 1)
