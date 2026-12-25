extends SceneTree
## Both team perspectives on every map. No sockets, player settings or saves.
## godot --headless --path game --script "$PWD/tools/tests/duel_spawn.gd"
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

var game
var checks:=0
var failures:=0
var sides:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error("DUEL_SPAWN arena=%d %s"%[game.arena,label])

func _initialize():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	run.call_deferred()

func key(code:int):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	game.insertion.handle(game,e)

func click(p:Vector2):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=p
	e.pressed=true
	game.insertion.handle(game,e)

func flat(p:Vector3)->Vector2:
	return Vector2(p.x,p.z)

func redraw():
	game.ui.queue_redraw()
	await process_frame
	await process_frame

func inspect_team(north:bool,blue,red,ally):
	var panel=game.insertion
	var tank=red if north else blue
	var foe=blue if north else red
	var sign_z:float=-1. if north else 1.
	var first:=2 if north else 0
	var rng_before:int=game.ops._random.state
	# Validate from the host's perspective even for the red player's tank.
	var initial:Dictionary=panel.default_start(game,tank,north)
	check(not initial.is_empty(),"missing default")
	check(panel.default_start(game,tank,not north).is_empty(),"wrong team accepted")
	check(panel.validate_start(game,tank,Vector2(0,-300*sign_z),north).is_empty(),"opposing sector")
	check(panel.validate_start(game,foe,Vector2(0,300*sign_z),north).is_empty(),"wrong tank")
	var saved=game.net
	# One of the blue team pilots is a guest. Orientation follows the team.
	game.net={"state":"deploying","match_room":{"red":north},"hosting":false,
		"spawn_locked":false,"status":"选择己方出发位置","_stage_time":Time.get_ticks_msec()}
	game.hero=tank
	game.own_side=4 if north else 1
	for u in game.units:
		u.enemy=(u.code>=61)!=north
		u.ally=u!=tank and not u.enemy
	panel.open(game)
	await redraw()
	check(panel.north==north,"team side")
	check(panel.target==first and panel.choice==0,"default objective")
	check(panel.paper.has_area() and panel.pins.size()==4 and panel.boxes.size()==4,"UI")
	check(panel.confirm.has_area() and panel.back.has_area(),"buttons")
	check(initial.get("position")==panel.position,"server/client default")
	for i in 4:
		key(KEY_1+i)
		var p:Vector3=panel.position
		var q:=flat(p)
		var depth:=q.y*sign_z
		check(p.is_finite() and panel.choice==i and panel.points[i]==p,"shortcut %d"%i)
		check(absf(q.x)<=panel.SIDE and (game.field.territory(q,north) if game.arena==7 else depth>=65) and depth<=panel.REAR,"team boundary")
		check(panel.paper.has_point(panel.pins[i]),"map projection")
		if game.arena==5:check(q.x>=game.field.shore(q.y)+10.,"water margin")
		if i<2:check(panel.target==first+i,"preset objective")
		var result:Dictionary=panel.validate_start(game,tank,q,north)
		check(result.get("position")==p and result.get("target")==panel.target,"server/client target")
		if not result.is_empty():
			var heading:=Vector3.FORWARD.rotated(Vector3.UP,result.heading)
			var direction:=flat(game.ops.locations[panel.target])-q
			check(direction.length()<10. or flat(heading).dot(direction.normalized())>.999,"heading")
		check(panel.validate_start(game,tank,q+Vector2(.2,0),north).is_empty(),"off-grid")
		click(panel.boxes[(i+1)%4].get_center())
		check(panel.choice==(i+1)%4,"row click")
		click(panel.pins[i])
		check(panel.choice==i,"map click")
	var previous:Vector3=panel.position
	for q in [Vector2.INF,Vector2(NAN,0),Vector2(0,game.field.median(0.)+20.*sign_z) if game.arena==7 else Vector2(0,64*sign_z),Vector2(0,(panel.REAR+1.)*sign_z),
			Vector2(-panel.SIDE-1.,300*sign_z),Vector2(panel.SIDE+1.,300*sign_z),Vector2(0,-300*sign_z)]:
		check(not panel.custom(game,q) and panel.position==previous,"illegal custom point")
		check(panel.validate_start(game,tank,q,north).is_empty(),"server rejected boundary")
	if game.arena==5:
		check(not panel.custom(game,Vector2(-450,222*sign_z)),"water")
	if game.arena==7:
		var sea_point:Vector2=game.sea.home(north)
		check(not panel.custom(game,sea_point),"strait is navigable but not a start")
		check(panel.validate_start(game,tank,(sea_point/3.).round()*3.,north).is_empty(),"server accepted offshore spawn")
	for x in [173.,-195.,100.,325.]:
		var q:=Vector2(x,366*sign_z)
		if game.arena==7:q=game.field.hubs[5 if north else 4]+Vector2(x*.2,-30*sign_z)
		click(panel.paper.get_center()+q*game.ui.map_scale)
		if panel.choice==4:break
	check(panel.choice==4,"custom point")
	var selected:=flat(panel.position)
	var approved:Dictionary=panel.validate_start(game,tank,selected,north)
	check(approved.get("position")==panel.position and approved.get("target")==panel.target,"custom approval")
	var old:Vector3=ally.position
	ally.position=panel.position
	check(panel.validate_start(game,tank,selected,north).is_empty(),"friendly collision")
	var repaired:Dictionary=panel.default_start(game,tank,north,selected)
	check(not repaired.is_empty(),"collision fallback")
	if not repaired.is_empty():
		var moved:=flat(repaired.position).distance_to(selected)
		check(moved>=10. and moved<=48.01,"nearby fallback")
	ally.position=old
	old=foe.position
	foe.position=panel.position+Vector3.RIGHT*75.
	check(panel.validate_start(game,tank,selected,north).is_empty(),"enemy safety radius")
	foe.position=old
	game.net.spawn_locked=true
	game.net.status="等待其他车组"
	await redraw()
	key(KEY_1)
	click(panel.boxes[2].get_center())
	check(not panel.custom(game,flat(panel.points[0])) and not panel.pick(game,0),"confirmation lock")
	check(flat(panel.position)==selected,"locked point moved")
	panel.open(game)
	check(panel.position.is_finite(),"late rejoin loaded without a pin")
	if not repaired.is_empty():
		panel.apply_start(game,repaired.position,repaired.target)
		check(panel.position==repaired.position and game.ops.selected==repaired.target,"host correction")
	check(game.ops._random.state==rng_before and game.time==0. and game.ops.score==[0,0],"planning changed battle")
	game.net=saved
	game.hero=blue
	game.own_side=1
	for u in game.units:
		u.enemy=u.code>=61
		u.ally=u!=blue and not u.enemy
	sides+=1

func run():
	seed(2503)
	game=Fixture.new()
	game.net.prefs="user://duel-test-unused.cfg"
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.free_setup={"own":1,"enemy":4,"map":0,"manual":true,"unlimited":true,
		"home":[19,3,6,2,17,3,19,2,3,17,2,6],"away":[20,9,12,20,9,12,20,9,12,20,9,12],"seconds":180}
	for arena in game.MAPS.size():
		game.deployment(false)
		game.arena=arena
		game.roster_seed=250300+arena
		game.refresh_team()
		game.choose(0)
		check(game.mode=="insertion" and game.units.size()==24,"full formations")
		if game.units.size()!=24:break
		var units:={}
		for tank in game.units:units[tank.code]=tank
		await inspect_team(false,units[32],units[61],units[33])
		await inspect_team(true,units[32],units[61],units[62])
		print("DUEL_SPAWN arena=",arena," checks=",checks," failures=",failures)
		await process_frame
	check(sides==2*game.MAPS.size(),"all maps and teams")
	game.queue_free()
	await create_timer(.25).timeout
	print("DUEL_SPAWN teams=",sides," checks=",checks," failures=",failures)
	quit(1 if failures else 0)
