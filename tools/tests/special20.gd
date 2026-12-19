extends SceneTree
## godot --headless --path game --script ../tools/tests/special20.gd
## No settings, checkpoint, or campaign progress files are opened.
const Fleet=preload("res://fleet.gd")
const NATIONAL={19:1,20:4,21:2}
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
		var allowed=Fleet.pool(nation)
		check(allowed==Fleet.GROUPS[nation],"Bad pool %d"%nation)
		for id in NATIONAL:
			check(allowed.count(id)==int(nation==NATIONAL[id]),"Wrong nation for %d"%id)
		for budget in Fleet.FUNDS.size():
			for seat in [-1,19,20,21,allowed[0]]:
				for j in 16:
					var team=Fleet.roster(nation,budget,j,seat)
					check(not team.is_empty() and team.size()<=Fleet.MAX_TEAM,"Invalid draft size")
					check(Fleet.spent(team)<=Fleet.FUNDS[budget],"Over budget")
					check(team==Fleet.roster(nation,budget,j,seat),"Unstable seeded draw")
					if seat in allowed:check(team[0]==seat,"Reservation lost")
					for id in team:check(id in allowed,"Outside pool")
					cases+=1
	print("SPECIAL21 draft | ",cases," combinations across 7 nations and all budgets")

func verify_teams():
	for id in game.roster_own:check(id in Fleet.pool(game.own_side,game.mode!="chapter" and not game.campaign),"Foreign own vehicle")
	for id in game.roster_enemy:check(id in Fleet.pool(game.enemy_side,game.mode!="chapter" and not game.campaign),"Foreign opponent")

func pick(id:int):
	for i in Fleet.pool(game.own_side,game.mode!="chapter" and not game.campaign).size()+1:
		if game.free_profile==id:break
		choose("我的座车")
	check(game.free_profile==id and game.hero.profile==id and game.roster_own[0]==id,"Preview %d"%id)
	verify_teams()

func verify_launch(id:int):
	var own=game.roster_own.duplicate()
	var rival=game.roster_enemy.duplicate()
	var free_mode=game.mode=="deploy"
	choose("部署出发")
	if free_mode:
		check(game.mode=="insertion","Missing starting position selection")
		game.insertion.pick(game,3)
		game.choose(0)
	check(game.skirmish and game.mode=="play","Deployment")
	check(own==game.roster_own and rival==game.roster_enemy and game.hero.profile==id,"Preview changed")
	verify_teams()
	for u in game.units:
		check(u.profile in Fleet.pool(game.enemy_side if u.enemy else game.own_side,free_mode),"Foreign model in game")
		check(u.model._profile==u.profile and u.hp==Fleet.HP[u.profile],"Model or health mismatch")
		check(u.position.is_finite() and u.alive,"Bad initial unit")

func national_modes():
	# A current-version draft must reject foreign seats, even after a team switch.
	game.free_setup={"own":0,"enemy":4,"profile":19,"manual":true,"home":[19],"away":[21]}
	choose("自由作战")
	check(not game.manual_enabled and game.free_profile==-1,"Invalid saved formation survived")
	verify_teams()
	for id in NATIONAL:
		var side=NATIONAL[id]
		game.free_setup={"own":side,"enemy":0,"map":4,"profile":-1}
		game.deployment(false)
		check("娱乐车型" not in game.choices() and game.choices().size()==15 and game.choices().find("友军伤害")==11,"Free mode actions")
		pick(id)
		choose("我方阵营")
		verify_teams()
		check(game.free_profile==-1 and id not in game.roster_own,"Free seat crossed nation")
		choose("我方阵营",-1)
		pick(id)
		verify_launch(id)
		check(not game.campaign,"Wrong free mode")
		game.open_menu()
		game.tour_side=side
		game.tour_pick=-1
		choose("战役模式")
		check(game.mode=="chapter" and game.choices().size()==7 and not game.friendly_fire,"Flags leaked to campaign")
		for item in ["娱乐车型","友军伤害","手动编队","胜负规则"]:check(item not in game.choices(),"Free setting on story screen")
		pick(id)
		choose("参战阵营")
		verify_teams()
		check(game.free_profile==-1 and id not in game.roster_own,"Story seat crossed nation")
		choose("参战阵营",-1)
		pick(id)
		verify_launch(id)
		check(game.campaign and not game.manual_enabled,"Story deployment failed")
		protected_pair(game.hero,game.units[1])
		game.open_menu()
		await process_frame
	print("SPECIAL21 national selection | 3 profiles, free and campaign, side changes, stale settings")

func deploy(friendly:bool):
	game.free_setup={"own":1,"enemy":2,"map":4,"budget":2,"seconds":180}
	game.deployment(false)
	check(not game.friendly_fire,"Free mode defaults")
	pick(19)
	choose("友军伤害")
	if not friendly:choose("友军伤害")
	check(game.friendly_fire==friendly,"Friendly-fire toggle")
	# Use a legal seeded draw with two distinct profiles per side.
	for j in 512:
		var home=Fleet.roster(1,2,j,19,true)
		var away=Fleet.roster(2,2,j^0x6dbcd72a,-1,true)
		if 17 in home and 21 in away and 4 in away:
			game.roster_seed=j
			break
	game.refresh_team()
	check(17 in game.roster_own and 21 in game.roster_enemy and 4 in game.roster_enemy,"Missing test models")
	verify_launch(19)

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
	var side:=int(target.enemy)
	var penalty:int=op.penalties[side]
	var value:int=Fleet.COST[target.profile]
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
	points[side]-=value
	check(op.score==points and op.penalties[side]==penalty+value,"Wrong friendly fire penalty")
	check(game.kills==kills and game.hits==hits and op.friendly_kills==assists,"Team damage credited a kill")
	op.update((op.RETURN_DELAY if target==game.hero else op.BOT_DELAY)+.01)
	check(target.alive and target.hp==target.max_hp and target.wear==[0,0,0,0],"Player or bot did not recover")
	check(target.get_instance_id()==identity and game.units.size()==count,"Pooled deployment changed identity")
	check(op.respawns.is_empty(),"Uncleared respawn")

func friendly_rules():
	deploy(false)
	protected_pair(game.hero,unit(17,false))
	protected_pair(unit(17,false),game.hero)
	protected_pair(unit(21,true),unit(4,true))
	deploy(true)
	var ally=unit(17,false)
	check_team_loss(game.hero,ally)
	check_team_loss(ally,game.hero)
	check_team_loss(unit(21,true),unit(4,true))
	var rival=unit(4,true)
	var prior=game.ops.score.duplicate()
	prior[0]+=Fleet.COST[rival.profile]
	game.eliminate(rival,game.hero,true,false)
	check(game.kills==1 and game.ops.score==prior and game.ops.eliminations==[1,0],"Opponent points lost")
	print("SPECIAL21 contact | both sides, player and AI, protection, damage, friendly fire penalties, restored units")

func live_match():
	deploy(true)
	var count:int=game.units.size()
	var frame:=0
	while game.mode=="play" and game.time<181.:
		game.simulation(.05,0.,0.,true,false,false)
		frame+=1
		if frame%24==0:await process_frame
	check(game.mode in ["win","loss","draw"] and game.ops.remaining==0.,"Match did not finish")
	var op=game.ops
	check(op.destroyed_value[0]+op.destroyed_value[1]>0,"Match saw no scored kills")
	for team in 2:
		check(op.score[team]==op.destroyed_value[team]+op.capture_points[team]+op.hold_points[team]-op.penalties[team],"Match total mismatch")
		check(op.loss_value[team]==op.destroyed_value[1-team]+op.penalties[team],"Match loss value mismatch")
	check(game.units.size()==count,"Unexpected unit growth")
	for u in game.units:check(u.position.is_finite(),"Invalid match transform")
	print("SPECIAL21 full match | ",game.roster_own," vs ",game.roster_enemy,"  time=",game.time," score=",game.ops.score," result=",game.mode)
	game.ended=1.
	choose("返回标题")
	choose("战役模式")
	check(game.mode=="chapter" and not game.friendly_fire,"Friendly fire leaked to story")
	verify_launch(game.roster_own[0])
	protected_pair(game.hero,game.units[1])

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
	await national_modes()
	friendly_rules()
	await live_match()
	print("SPECIAL21 failures=",failures)
	for player in game.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	game.queue_free()
	await create_timer(.25).timeout
	quit(1 if failures else 0)
