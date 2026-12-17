extends SceneTree
class Fixture extends "res://main.gd":
	func _init():
		checkpoint_file="user://qa_restore_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	func load_settings():pass
	func save_settings():pass
func _initialize():run.call_deferred()
func run():
	var g=Fixture.new()
	root.add_child(g)
	g.hard=false
	g.mission=1
	g.chosen=1
	g.begin()
	g.units[1].die()
	g.units[2].die()
	g.kills=2
	g.hits=5
	g.hit_tally=[1,1,1,2]
	g.face_tally=[2,1,0,1,1]
	g.face_full=[0,1,0,1,0]
	g.hero.position=g.field.pos(-5,55)
	g.hold=2.49
	g.objectives(.02)
	assert(g.can_resume() and g.stage==1)
	g.open_menu()
	g.checkpoint.clear()
	g.load_checkpoint()
	assert(g.can_resume())
	assert(g.choices().size()==6 and not g.choices().has("从检查点继续"))
	var old_key=InputEventKey.new()
	old_key.keycode=KEY_X
	old_key.pressed=true
	g._input(old_key)
	assert(g.mode=="menu")
	# Test the old save format directly, independent of playable menu routes.
	g.chosen=0
	g.restore_checkpoint()
	assert(g.hero.profile==1 and g.chosen==1)
	assert(g.hit_tally==[1,1,1,2])
	assert(g.face_tally==[2,1,0,1,1] and g.face_full==[0,1,0,1,0])
	assert(g.stage==1 and g.kills==2 and g.mode=="play")
	assert(not g.units[1].alive and not g.units[2].alive)
	assert(g.hero.position.distance_to(g.field.pos(-5,55))<.5)
	g.hard=true
	assert(not g.can_resume())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.checkpoint_file))
	print("PASS captured A, resumed B after disk reload, preserved wrecks and counters, veteran lock")
	g.checking=true
	g.shutdown()
