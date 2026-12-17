extends SceneTree
## godot --headless --path game --script ../tools/tests/spawn20.gd
## Exercise the actual menu, HUD and game rules without reading or writing a profile.
const Overlay=preload("res://respawn20.gd")
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass

var game
var op
var failures:=0

func _initialize():
	run.call_deferred()

func check(ok:bool,what:String):
	if ok:return
	failures+=1
	push_error(what)

func prepare(story:bool):
	game.tour_side=5
	game.free_setup={"own":0,"enemy":1,"map":6,"budget":1}
	game.deployment(story)
	if story:
		game.cleared["5"]=1
		game.chapter=1
	game.roster_seed=442023
	game.refresh_team()
	game.choose(0)
	if not story:
		check(game.mode=="insertion","Missing starting position selection")
		game.insertion.pick(game,3)
		game.choose(0)
	op=game.ops
	check(game.mode=="play" and game.campaign==story,"Deployment failed")
	check(not op.choose_spawn(1),"Live player changed deployment")
	park()
	for i in 4:claim(i,1)

func park():
	for u in game.units:
		if u==game.hero:continue
		u.position=game.field.pos((u.code-50)*9.,-530. if u.enemy else 530.)

func claim(i:int,side:int):
	op.owner[i]=side
	op.control[i]=op.CAPTURE*side
	op.owned[i]=side==1
	op.contested[i]=false

func down():
	game.eliminate(game.hero,game.units.back(),false,false)
	check(not game.hero.alive and op.spawn_choice==0 and op.respawn_left==op.RETURN_DELAY,"Death did not reset deployment")

func arrive(at:Vector2):
	var id:int=game.hero.get_instance_id()
	var score=op.score.duplicate()
	var sites=op.hold_points.duplicate()
	var captures=op.capture_points.duplicate()
	var deaths:int=op.deaths
	op.update(op.respawn_left+.01)
	check(game.hero.alive and id==game.hero.get_instance_id(),"Player not restored in place")
	for side in 2:
		var change=op.hold_points[side]-sites[side]+op.capture_points[side]-captures[side]
		check(op.score[side]==score[side]+change and op.deaths==deaths,"Deployment affected score")
	check(game.hero.position.distance_to(op.point(at))<17.,"Unexpected destination %s, wanted %s"%[game.hero.position,at])
	check(op.respawn_left==0. and op.spawn_choice==0 and op.spawn_boxes.is_empty() and op.spawn_markers.is_empty(),"Stale selection or hit area")
	check(game.hero.hp==game.hero.max_hp and game.ammo==op.PLAYER_LOAD,"Missing player refill")

func check_geometry():
	var ui=game.ui
	var old_center=ui.C
	for size in [Vector2(1600,900),Vector2(1600,1200),Vector2(2100,900)]:
		ui.C=size*.5
		var map=Overlay.layout(ui,op)
		var usable=Rect2(0,190,size.x,size.y-190)
		check(usable.encloses(map),"Map clips at %s"%size)
		for key in 6:
			var box:Rect2=op.spawn_boxes[key]
			check(usable.encloses(box) and not box.intersects(map),"Row overlaps or clips")
			check(op.spawn_at(box.get_center())==key,"List hit test")
			if key>0:
				var pin:Vector2=op.spawn_markers[key-1]
				check(map.has_point(pin) and op.spawn_at(pin)==key,"Map hit test")
		check(op.spawn_at(Vector2.ZERO)==-1,"Blank area activated")
	ui.C=old_center
	Overlay.layout(ui,op)

func click(p:Vector2):
	var event=InputEventMouseButton.new()
	event.position=p
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	game._input(event)
	event.pressed=false
	game._input(event)
	check(not game.firing and game.pressed_for==0.,"Pointer selection leaked into gameplay")

func free_rules():
	down()
	var target:int=op.selected
	game.show_map=true
	game.hide_ui=true
	game.ui.queue_redraw()
	for j in 3:await process_frame
	check(op.spawn_boxes.size()==6 and op.spawn_markers.size()==5,"HUD did not draw on death")
	check_geometry()
	for i in 5:
		click(op.spawn_markers[i])
		check(op.spawn_choice==i+1,"Map pointer did not select spawn")
	for i in 6:
		click(op.spawn_boxes[i].get_center())
		check(op.spawn_choice==i,"Row pointer did not select spawn")
	game.show_map=false
	game.hide_ui=false
	check(not op.choose_spawn(-1) and not op.choose_spawn(6),"Out-of-range choice")
	for key in 6:
		var event=InputEventKey.new()
		event.keycode=KEY_0+key
		event.pressed=true
		game._input(event)
		check(op.spawn_choice==key,"Cannot select key %d"%key)
	check(op.selected==target,"Deployment changed order target")
	op.update(7.9)
	check(not game.hero.alive and op.spawn_choice==5,"Respawned before timer")
	arrive(op.SITES[3])
	down()
	check(op.choose_spawn(1),"Cannot choose base")
	arrive(op.BASE)
	down()
	op.selected=2
	check(op.choose_spawn(3) and op.choose_spawn(0),"Cancel to auto")
	arrive(op.SITES[2])
	down()
	claim(0,0)
	claim(1,-1)
	op.contested[2]=true
	game.units.back().position=op.locations[3]+Vector3.RIGHT*99.
	check(op.choose_spawn(1),"Base unavailable")
	for i in 4:check(not op.choose_spawn(i+2) and op.spawn_choice==1,"Blocked point accepted %d"%i)
	check(not op.spawn_note.is_empty(),"Missing rejection feedback")
	game.units.back().position=op.locations[3]+Vector3.RIGHT*101.
	check(op.choose_spawn(5),"Point should reopen")
	game.units.back().position=op.locations[3]+Vector3.RIGHT*65.
	op.update(.02)
	check(op.spawn_choice==0 and not op.spawn_note.is_empty(),"Enemy arrival did not invalidate selection")
	arrive(op.SITES[2])
	park()
	down()
	check(op.choose_spawn(5),"Safe point unavailable")
	claim(3,-1)
	# Lose the point during the final simulation tick.
	arrive(op.SITES[2])
	down()
	claim(2,0)
	arrive(op.BASE)
	down()
	claim(1,1)
	claim(2,1)
	check(op.choose_spawn(3),"Could not reselect after death")
	var ally=game.units[1]
	ally.position=op.locations[2]
	check(op._staging(ally)==op.SITES[2],"Player preference leaked to teammate")
	arrive(op.SITES[1])
	print("SPAWN20 free | menu, HUD, timeout, all keys, 3 aspects, status, late fallback and AI")

func run():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	seed(194420)
	game=Fixture.new()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	prepare(false)
	await free_rules()
	prepare(true)
	check(op.kind=="rescue","Unexpected campaign chapter")
	op.carrying=true
	down()
	check(not op.carrying and op.selected==1,"Campaign did not reset interrupted transport")
	check(op.choose_spawn(2),"Campaign disabled deployment")
	arrive(op.SITES[0])
	check(op.selected==1 and not op.carrying,"Campaign goal changed")
	print("SPAWN20 campaign | mission remains active, failures=",failures)
	for player in game.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	game.queue_free()
	await create_timer(.25).timeout
	quit(1 if failures else 0)
