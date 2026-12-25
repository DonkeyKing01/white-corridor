extends SceneTree
## Headless integration test. Use the real menu, map, input and simulation.
## No profile, checkpoints, display capture or external input.
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

const HOME=[21,4,5,15,4,21,4,5,4,15,4,21]
const AWAY=[19,3,6,2,17,3,19,2,3,17,2,6]
var game
var failures:=0
var starts:=0
var map_clicks:=0

func _initialize():
	if DisplayServer.get_name()!="headless":
		push_error("insertion23.gd requires --headless")
		quit(2)
		return
	run.call_deferred()

func check(ok:bool,label:String)->bool:
	if not ok:
		failures+=1
		push_error("INSERTION23 arena=%s mode=%s %s"%[game.arena,game.mode,label])
	return ok

func key(code:int):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	game._input(e)
	e.pressed=false
	game._input(e)

func click(point:Vector2):
	var e:=InputEventMouseButton.new()
	e.position=point
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	game._input(e)
	e.pressed=false
	game._input(e)
	check(not game.firing and not game.trigger_held and game.pressed_for==0.,"pointer fired a shot")

func redraw():
	game.ui.queue_redraw()
	for i in 2:await process_frame

func flat(p:Vector3)->Vector2:
	return Vector2(p.x,p.z)

func pixel(q:Vector2)->Vector2:
	var paper:Rect2=game.insertion.paper
	return paper.get_center()+q*game.ui.map_scale*paper.size.y/game.ui.cartography.size.y

func safe(p:Vector3,label:String):
	if not check(p.is_finite(),label+" invalid position"):return
	var q:=flat(p)
	check(absf(q.x)<=game.insertion.SIDE and q.y<=game.insertion.REAR and (game.field.territory(q,false) if game.arena==7 else q.y>=65.),label+" outside friendly sector "+str(q))
	if game.arena==5:check(p.x>=game.field.shore(p.z)+9.999,label+" beyond coast")
	check(absf(game.field.h(p.x,p.z)-p.y)<.1,label+" off ground")
	var cell:=Vector2i(roundi(p.x/3.),roundi(p.z/3.))
	for x in range(-1,2):
		for z in range(-1,2):
			check(not game.grid.is_point_solid(cell+Vector2i(x,z)),label+" obstructed cell "+str(cell))
	for u in game.units:
		if u==game.hero:continue
		var distance:=q.distance_to(flat(u.position))
		if u.enemy:
			check(distance>=99.999,label+" enemy nearby "+str(distance))
		else:
			check(distance>=9.999,label+" overlapping teammate")

func open_plan(count:int)->bool:
	game.choose(0)
	if not check(game.mode=="insertion" and game.ops!=null,"expected pre-battle map"):return false
	var plan=game.insertion
	if not check(game.units.size()==count and plan.points.size()==4,"incomplete team or presets"):return false
	check(game.skirmish and not game.campaign and game.arena_loaded==game.arena,"wrong operation")
	check(plan.choice==0 and plan.target==0 and plan.position==plan.points[0],"default A")
	check(game.time==0. and game.ops.remaining==game.time_limit,"clock started early")
	return true

func rejected(q:Vector2):
	var plan=game.insertion
	var previous=[plan.choice,plan.position,plan.target]
	check(not plan.custom(game,q),"accepted invalid point "+str(q))
	check([plan.choice,plan.position,plan.target]==previous,"invalid point changed selection")
	check(not plan.note.is_empty(),"missing rejection reason")

func exercise_ui():
	var plan=game.insertion
	var snapshot:=[]
	var stream:int=game.ops._random.state
	for u in game.units:snapshot.append(u.position)
	for i in 4:game._process(.05)
	await redraw()
	check(game.time==0. and game.ops.remaining==game.time_limit and game.ops.score==[0,0],"battle progressed while choosing")
	for i in game.units.size():check(game.units[i].position==snapshot[i],"moving unit before confirmation")
	if not check(plan.boxes.size()==4 and plan.pins.size()==4 and plan.paper.has_area(),"missing map controls"):return
	check(plan.confirm.has_area() and plan.back.has_area() and not plan.confirm.intersects(plan.back),"action buttons")
	for i in 4:
		var p:Vector3=plan.points[i]
		safe(p,"preset "+str(i))
		for j in i:check(flat(p).distance_to(flat(plan.points[j]))>1.,"duplicate presets")
		plan.pick(game,i)
		check(plan.choice==i and plan.position==p and plan.target in range(4),"preset selection "+str(i))
		if i<2:check(plan.target==i,"front line target")
		check(plan.paper.has_point(plan.pins[i]) and pixel(flat(p)).distance_to(plan.pins[i])<2.,"map projection")
		click(plan.boxes[(i+1)%4].get_center())
		check(plan.choice==(i+1)%4,"list click")
		click(plan.pins[i])
		check(plan.choice==i,"map pin click")
	for i in [3,0,2,1]:
		key(KEY_1+i)
		check(plan.choice==i and plan.position==plan.points[i],"number key "+str(i+1))
	key(KEY_RIGHT)
	check(plan.choice==2,"right arrow")
	key(KEY_LEFT)
	check(plan.choice==1,"left arrow")
	check(not plan.pick(game,-1) and not plan.pick(game,4) and plan.choice==1,"invalid preset")
	for bad in [Vector2(-plan.SIDE-1.,300),Vector2(plan.SIDE+1.,300),Vector2(0,game.field.median(0.)+20.) if game.arena==7 else Vector2(0,64),Vector2(0,plan.REAR+1.),Vector2(0,-250),Vector2.INF]:
		rejected(bad)
	if game.arena==5:rejected(Vector2(-380,260))
	if game.arena==7:rejected(game.sea.home(false))
	var before=[plan.choice,plan.position,plan.target]
	click(pixel(Vector2(0,-340)))
	check([plan.choice,plan.position,plan.target]==before and game.mode=="insertion","enemy half click")
	# Move a real opponent onto a known free cell to isolate the safety radius.
	var enemy=game.units.back()
	var parked:Vector3=enemy.position
	enemy.position=plan.points[0]
	rejected(flat(plan.points[0]))
	enemy.position=plan.position
	game.choose(0)
	check(game.mode=="insertion" and not plan.note.is_empty(),"unsafe position accepted at confirmation")
	enemy.position=parked
	# Friendly overlaps may be rejected or moved to the nearest clear position.
	var friend=game.units[1]
	var previous:Vector3=friend.position
	friend.position=plan.points[0]
	if plan.custom(game,flat(plan.points[0])):
		safe(plan.position,"occupied friendly point")
	else:
		check([plan.choice,plan.position,plan.target]==before,"occupied point changed selection on rejection")
	friend.position=previous
	# Find a legal request away from the four pins, then replay via mouse input.
	for request in [Vector2(310,395),Vector2(135,440),Vector2(225,335),Vector2(378,173),Vector2(53,308)]:
		var point:=pixel(request)
		var close:=false
		for pin in plan.pins:
			if point.distance_to(pin)<32.:close=true
		if close or not plan.custom(game,request):continue
		check(plan.choice==4 and plan.target in range(4),"custom selection")
		safe(plan.position,"custom")
		plan.pick(game,0)
		click(point)
		check(plan.choice==4 and game.mode=="insertion","custom map click")
		check(flat(plan.position).distance_to(request)<=15.01,"click projected to wrong part of map")
		safe(plan.position,"map")
		check(game.ops._random.state==stream and game.ops.owner==[0,0,0,0],"planning changed AI stream or relay state")
		map_clicks+=1
		return
	check(false,"no custom point accepted")

func depart(method:int):
	var op=game.ops
	var seats=game.units.duplicate()
	var point:Vector3=game.insertion.position
	var target:int=game.insertion.target
	match method:
		1:key(KEY_ENTER)
		2:click(game.insertion.confirm.get_center())
		_:game.choose(0)
	if not check(game.mode=="play","confirmation did not start match"):return
	starts+=1
	check(game.ops==op and game.units==seats,"confirmation rebuilt prepared match")
	check(game.hero.position.distance_to(point)<.1,"spawn differs from preview")
	safe(game.hero.position,"spawn")
	check(op.selected==target and op.goal==op.locations[target],"objective differs from preview")
	check(op.spawn_choice==0 and op.score==[0,0] and op.deaths==0,"initial spawn counted as a respawn")
	check(game.time==0. and game.fired==0 and game.hero.alive and game.hero.hp==game.hero.max_hp,"initial state")
	for i in 5:game.simulation(1./30.,0.,0.,false,false,false)
	check(game.time>0. and op.remaining<game.time_limit and game.mode=="play","simulation failed to resume")

func skirmishes():
	game.free_setup={"own":2,"enemy":1,"map":0,"manual":true,"unlimited":true,"home":HOME,"away":AWAY,"seconds":180}
	game.choose(game.choices().find("自由作战"))
	for arena in game.MAPS.size():
		if arena!=0:game.deployment(false)
		if not check(game.mode=="deploy","missing deployment screen"):return
		game.arena=arena
		game.roster_seed=194423+arena
		game.refresh_team()
		if not open_plan(24):return
		await exercise_ui()
		if arena==0:
			game.choose(1)
			check(game.mode=="deploy" and game.roster_own==HOME and game.roster_enemy==AWAY,"back lost lineup")
			if not open_plan(24):return
			await redraw()
		if arena<4:game.insertion.pick(game,arena)
		else:check(game.insertion.choice==4,"lost custom point before departure")
		depart(arena%3)
		print("INSERTION23 12v12 arena=",arena," start=",game.hero.position," target=",game.ops.selected)
		await process_frame
	game.open_menu()
	game.free_setup={"own":1,"enemy":4,"map":4,"manual":true,"unlimited":true,"home":[19],"away":[20]}
	game.deployment(false)
	if not open_plan(2):return
	await redraw()
	click(game.insertion.back.get_center())
	if not check(game.mode=="deploy","back button"):return
	if not open_plan(2):return
	check(game.hero.profile==19 and game.units.back().profile==20,"duel seats")
	key(KEY_2)
	depart(1)
	key(KEY_ESCAPE)
	check(game.mode=="pause","pause after deployment")
	game.choose(game.choices().find("重新部署"))
	if not check(game.mode=="insertion" and game.units.size()==2,"redeploy skipped map"):return
	check(game.time==0. and game.ops.remaining==game.time_limit,"redeploy timer")
	await redraw()
	key(KEY_4)
	depart(2)
	check(game.fx.process_mode!=Node.PROCESS_MODE_DISABLED,"effects still paused")

func campaign():
	game.open_menu()
	game.tour_side=5
	game.choose(game.choices().find("战役模式"))
	check(game.mode=="chapter" and game.choices().size()==7,"campaign selection")
	game.choose(0)
	check(game.mode=="play" and game.campaign and game.ops!=null,"campaign intercepted")
	game.pause_game()
	game.choose(game.choices().find("重新部署"))
	check(game.mode=="play" and game.campaign,"campaign restart intercepted")
	game.open_menu()
	check(game.choices()==["自由作战","战役模式","操作手册","战地档案","设置","退出"],"home after campaign")
	game.choose(0)
	check(game.mode=="deploy" and game.choices().size()==15,"return to skirmish setup")
	check(game.roster_own==[19] and game.roster_enemy==[20],"campaign changed skirmish lineup")

func run():
	seed(194423)
	game=Fixture.new()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	check(game.mode=="menu","initial menu")
	await skirmishes()
	check(starts==game.MAPS.size()+2 and map_clicks==game.MAPS.size(),"incomplete map coverage")
	campaign()
	print("INSERTION23 starts=",starts," custom_maps=",map_clicks," failures=",failures)
	for player in game.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	game.queue_free()
	await create_timer(.25).timeout
	quit(1 if failures else 0)
