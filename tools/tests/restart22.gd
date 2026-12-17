extends SceneTree
## Headless lifecycle check using only battle.gd. Record IDs, never keep instances
## alive in the test. Re-enter the same menu before every object count.
const LOOPS:=15
const SEED:=442211
var game
var refs:={}
var watched:=0
var failed:=false
var first_orphans:=0

func _initialize():
	run.call_deferred()

func watch(obj,label:String):
	refs[obj.get_instance_id()]=label
	watched+=1

func watch_round():
	watch(game.ops,"ops")
	watch(game.ops.ai,"ai")
	if game.skirmish:
		for crew in game.ops._crews.values():watch(crew,"crew")
	watch(game.field,"field")
	watch(game.grid,"grid")
	watch(game.fx,"fx")
	watch(game.flight,"flight")
	for u in game.units:
		watch(u,"unit")
		watch(u.model,"model")

func count_live()->Dictionary:
	var live:={}
	for id in refs:
		if is_instance_id_valid(id):live[refs[id]]=live.get(refs[id],0)+1
	if live.size()>0:failed=true
	refs.clear()
	return live

func counters(tag:String):
	var orphans=int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans>first_orphans:failed=true
	print("RESTART22 ",tag,
		" objects=",int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		" nodes=",int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		" orphan=",orphans,
		" resources=",int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		" static_kib=",int(Performance.get_monitor(Performance.MEMORY_STATIC))/1024,
		" watched=",watched," retained=",count_live())

func stop_sound():
	game.sound.clear_pending()
	for s in game.sound.get_children():
		if s is AudioStreamPlayer:s.stop()

func run():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	first_orphans=int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	game=load("res://battle.gd").new()
	root.add_child(game)
	game.build_world()
	game.manual_own.assign([19,17,2,6,3,2,17,3,6,2,17,2])
	game.manual_enemy.assign([21,4,15,5,21,4,5,4,4,15,4,5])
	for i in LOOPS:
		var mode=i%3
		seed(SEED)
		game.large=true
		game.skirmish=mode>0
		game.campaign=mode==2
		game.manual_enabled=mode==1
		game.manual_unlimited=true
		game.own_side=1
		game.enemy_side=2
		game.arena=[0,4,3][mode]
		game.roster_seed=SEED
		game.time_limit=180
		game.prepare(false)
		game.mode="play"
		game.aim_camera(.1)
		await process_frame
		for tick in 240:
			game.simulation(.05,0.,0.,true,tick%140==0,false)
			if tick%30==0:await process_frame
		watch_round()
		game.finish_battle(false,"Test")
		stop_sound()
		game.mode="menu"
		game.skirmish=false
		game.campaign=false
		game.large=false
		game.prepare(true)
		await create_timer(.15).timeout
		await process_frame
		counters("%02d-%s"%[i+1,["operation","skirmish","campaign"][mode]])
	stop_sound()
	watch(game,"battle")
	game.queue_free()
	await create_timer(.30).timeout
	counters("freed")
	quit(1 if failed else 0)
