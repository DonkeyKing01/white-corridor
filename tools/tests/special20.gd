extends SceneTree
## godot --headless --path game --script ../tools/tests/special20.gd
## No settings, checkpoint, or campaign progress files are opened.
const Fleet=preload("res://fleet.gd")
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass

var game
var failures:=0

func _initialize():
	run.call_deferred()

func check(ok:bool,what:String):
	if ok:return
	failures+=1
	if failures<12:push_error(what)

func choose(label:String,step:int=1):
	var row:int=game.choices().find(label)
	check(row>=0,"Missing action: "+label)
	if row>=0:game.choose(row,step)

func rosters():
	var cases:=0
	for nation in Fleet.SIDES.size():
		var normal=Fleet.pool(nation,false)
		var extended=Fleet.pool(nation,true)
		check(normal==Fleet.GROUPS[nation] and extended==normal+[19,20],"Bad pool %d"%nation)
		for id in Fleet.SPECIAL:check(id not in normal,"Special in normal pool")
		for budget in Fleet.FUNDS.size():
			for fun in [false,true]:
				var allowed=Fleet.pool(nation,fun)
				for seat in [-1,Fleet.MAUS,Fleet.MINI,normal[0]]:
					for j in 8:
						var team=Fleet.roster(nation,budget,j,seat,fun)
						check(not team.is_empty() and team.size()<=Fleet.MAX_TEAM,"Invalid draft size")
						check(Fleet.spent(team)<=Fleet.FUNDS[budget],"Over budget")
						check(team==Fleet.roster(nation,budget,j,seat,fun),"Unstable seeded draw")
						if seat in allowed:check(team[0]==seat,"Reservation lost")
						for id in team:check(id in allowed,"Outside pool")
						cases+=1
	print("SPECIAL20 draft | ",cases," combinations across 7 nations and all budgets")

func deploy(friendly:bool):
	game.free_setup={"own":0,"enemy":1,"map":4,"budget":2,"seconds":180}
	game.deployment(false)
	check(not game.fun_pool and not game.friendly_fire,"Free mode defaults")
	choose("娱乐车型")
	choose("我的座车",-1)
	check(game.hero.profile==Fleet.MINI,"Mini preview")
	choose("我的座车",-1)
	check(game.hero.profile==Fleet.MAUS,"Maus preview")
	choose("娱乐车型")
	check(game.free_profile==-1 and game.hero.profile in Fleet.GROUPS[0],"Stale seat after toggling off")
	choose("娱乐车型")
	choose("我的座车",-1)
	choose("友军伤害")
	if not friendly:choose("友军伤害")
	check(game.friendly_fire==friendly and game.fun_pool,"Independent toggles")
	# Retain a real seeded random roster with both special models on both teams.
	for j in 512:
		var home=Fleet.roster(0,2,j,Fleet.MINI,true)
		var away=Fleet.roster(1,2,j^0x6dbcd72a,-1,true)
		if Fleet.MAUS in home and Fleet.MAUS in away and Fleet.MINI in away:
			game.roster_seed=j
			break
	game.refresh_team()
	var own=game.roster_own.duplicate()
	var rival=game.roster_enemy.duplicate()
	for id in Fleet.SPECIAL:check(id in own and id in rival,"Missing profile %d"%id)
	choose("部署出发")
	check(game.skirmish and not game.campaign and game.mode=="play","Free deployment")
	check(own==game.roster_own and rival==game.roster_enemy and game.hero.profile==Fleet.MINI,"Preview changed")
	for u in game.units:
		check(u.model._profile==u.profile and u.hp==Fleet.HP[u.profile],"Model or health mismatch")
		check(u.position.is_finite() and u.alive,"Bad initial unit")

func unit(id:int,enemy:bool):
	for u in game.units:
		if u.profile==id and u.enemy==enemy:return u
	return null

# Synthetic local contact through the live game collision dispatcher.
func contact(source,target):
	var p:Vector3=target.global_position
	var a:=p+Vector3.UP*6.
	var hit=game.trace(a,p,source)
	check(hit[1]==target and hit[2]!=null,"Same-team collision missed")
	if hit[1]==target:game.impact(target,source,hit[0],hit[2],p-a,6.,source==game.hero)

func protected_pair(source,target):
	var hp:float=target.hp
	var parts=target.part_hp.duplicate()
	contact(source,target)
	check(hp==target.hp and parts==target.part_hp and target.alive,"Protected teammate took damage")

func check_team_loss(source,target):
	var op=game.ops
	var points=op.score.duplicate()
	var kills:int=game.kills
	var hits:int=game.hits
	var assists:int=op.friendly_kills
	var count:int=game.units.size()
	var deaths:int=op.deaths
	var identity:int=target.get_instance_id()
	var parts=target.part_hp.duplicate()
	var health:float=target.hp
	contact(source,target)
	check(target.hp<health and target.part_hp!=parts,"Friendly damage missing")
	for step in 48:
		if not target.alive:break
		contact(source,target)
	check(not target.alive and op.respawns.has(target),"Missing redeployment after friendly elimination")
	check(op.deaths==deaths+int(target==game.hero),"Player death count")
	check(op.score==points and game.kills==kills and game.hits==hits and op.friendly_kills==assists,"Team damage awarded points")
	op.update((op.RETURN_DELAY if target==game.hero else op.BOT_DELAY)+.01)
	check(target.alive and target.hp==target.max_hp and target.wear==[0,0,0,0],"Player or bot did not recover")
	check(target.get_instance_id()==identity and game.units.size()==count,"Pooled deployment changed identity")
	check(op.respawns.is_empty(),"Uncleared respawn")

func friendly_rules():
	deploy(false)
	protected_pair(game.hero,unit(Fleet.MAUS,false))
	protected_pair(unit(Fleet.MAUS,false),game.hero)
	protected_pair(unit(Fleet.MAUS,true),unit(Fleet.MINI,true))
	deploy(true)
	var ally=unit(Fleet.MAUS,false)
	check_team_loss(game.hero,ally)
	check_team_loss(ally,game.hero)
	check_team_loss(unit(Fleet.MAUS,true),unit(Fleet.MINI,true))
	var rival=unit(Fleet.MINI,true)
	game.eliminate(rival,game.hero,true,false)
	check(game.kills==1 and game.ops.score==[1,0],"Opponent points lost")
	print("SPECIAL20 contact | both sides, player and AI, protection, damage, zero friendly score, restored units")

func live_match():
	deploy(true)
	var count:int=game.units.size()
	var frame:=0
	while game.mode=="play" and game.time<181.:
		game.simulation(.05,0.,0.,true,false,false)
		frame+=1
		if frame%24==0:await process_frame
	check(game.mode in ["win","loss","draw"] and game.ops.remaining==0.,"Match did not finish")
	check(game.ops.score[0]+game.ops.score[1]>0,"Match saw no scoring activity")
	check(game.units.size()==count,"Unexpected unit growth")
	for u in game.units:check(u.position.is_finite(),"Invalid match transform")
	print("SPECIAL20 full match | ",game.roster_own," vs ",game.roster_enemy,"  time=",game.time," score=",game.ops.score," result=",game.mode)

func campaign():
	game.ended=1.
	choose("返回标题")
	choose("阵营战役")
	check(game.mode=="chapter" and not game.fun_pool and not game.friendly_fire,"Flags leaked to campaign")
	for item in ["娱乐车型","友军伤害","手动编队"]:check(item not in game.choices(),"Free setting on story screen")
	choose("部署出发")
	check(game.campaign and game.skirmish,"Story deployment failed")
	for u in game.units:
		check(u.profile in Fleet.GROUPS[game.enemy_side if u.enemy else game.own_side],"Special model in campaign")
	protected_pair(game.hero,game.units[1])
	print("SPECIAL20 chapter | normal teams, teammates protected")

func run():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	seed(442020)
	rosters()
	game=Fixture.new()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	friendly_rules()
	await live_match()
	campaign()
	print("SPECIAL20 failures=",failures)
	for player in game.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	game.queue_free()
	await create_timer(.25).timeout
	quit(1 if failures else 0)
