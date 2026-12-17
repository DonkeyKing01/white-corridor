extends SceneTree
## Headless scoring regression using live units, capture circles and match clocks.
## The menu, simulation and results stay in memory for the entire run.
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

var game
var op
var failures:=0
var matches:=0
var cases:=0
var scenario:="menu"

func _initialize():
	if DisplayServer.get_name()!="headless":
		push_error("scoring23.gd requires --headless")
		quit(2)
		return
	run.call_deferred()

func check(ok:bool,label:String)->bool:
	cases+=1
	if not ok:
		failures+=1
		push_error("SCORING23 %s | %s"%[scenario,label])
	return ok

func choose(label:String)->bool:
	var row:int=game.choices().find(label)
	if not check(row>=0,"missing "+label+" in "+game.mode):return false
	game.choose(row)
	return true

func expect(field:String,expected:Array):
	var actual=op.get(field)
	check(actual==expected,"%s expected %s got %s"%[field,expected,actual])

func park():
	for i in game.units.size():
		var u=game.units[i]
		u.position=game.field.pos((i-7)*13.,-535. if u.enemy else 535.)

func begin_match(label:String,weighted:bool)->bool:
	scenario=label
	if game.mode!="deploy":
		game.ended=1.
		if not choose("调整编队"):return false
	if game.points_mode!=weighted:choose("胜负规则")
	if not check(game.points_mode==weighted and game.friendly_fire,"menu rules"):return false
	game.choose(0)
	if not check(game.mode=="insertion" and game.ops!=null,"missing placement"):return false
	op=game.ops
	game.choose(0)
	if not check(game.mode=="play" and game.ops==op and game.units.size()==15,"roster or start"):return false
	check(op.points_mode==weighted,"mode snapshot")
	for i in 15:
		var u=game.units[i]
		check(u.enemy==(i>=3) and u.profile==(19 if i<3 else 20),"roster seat "+str(i))
	for field in ["score","eliminations","destroyed_value","loss_value","capture_points","hold_points","penalties"]:
		expect(field,[0,0])
	park()
	matches+=1
	return true

func snapshot()->Array:
	return [op.score,op.eliminations,op.destroyed_value,op.loss_value,op.capture_points,
		op.hold_points,op.penalties,op.deaths,op.friendly_kills,game.kills,op.respawns.size()].duplicate(true)

func defeat(victim,source):
	if not check(victim.alive and source.alive,"inactive vehicle in fixture"):return
	var credited:bool=source==game.hero and victim.enemy
	victim.alive=false
	op.defeated(victim,source,credited)
	check(op.respawns.has(victim),"missing respawn timer")
	var once:=snapshot()
	op.defeated(victim,source,credited)
	check(snapshot()==once,"duplicate death counted twice")

func finish(result:String):
	var before:=snapshot()
	game.time=float(game.time_limit)
	op.update(.05)
	check(game.mode==result and op.draw==(result=="draw"),"expected "+result+" got "+game.mode)
	check(before==snapshot(),"timeout changed score")
	print("SCORING23 ",scenario," eliminations=",op.eliminations," score=",op.score," result=",game.mode)

func unequal_rosters(weighted:bool):
	if not begin_match("value" if weighted else "kills",weighted):return
	# A late configuration change must not alter the assembled match.
	game.points_mode=not weighted
	var seats=game.units
	for i in 8:defeat(seats[i+3],game.hero if i<5 else seats[1])
	for i in [1,2,0]:defeat(seats[i],seats[14])
	check(op.points_mode==weighted and game.kills==5 and op.friendly_kills==3,"snapshot or personal credits")
	expect("eliminations",[8,3])
	expect("destroyed_value",[800,1200])
	expect("loss_value",[1200,800])
	expect("penalties",[0,0])
	expect("score",[800,1200] if weighted else [8,3])
	finish("loss" if weighted else "win")
	game.points_mode=weighted

func friendly_and_return():
	if not begin_match("friendly and return",true):return
	var ally=game.units[1]
	var source=game.units[2]
	var enemy=game.units[3]
	var other=game.units[4]
	defeat(ally,game.hero)
	defeat(other,enemy)
	defeat(game.hero,source)
	expect("penalties",[800,100])
	expect("loss_value",[800,100])
	expect("destroyed_value",[0,0])
	expect("eliminations",[0,0])
	expect("score",[-800,-100])
	check(game.kills==0 and op.deaths==1,"friendly-fire attribution")
	op.update(op.RETURN_DELAY+.01)
	check(game.hero.alive and not ally.alive and not other.alive,"individual respawn delays")
	op.update(op.BOT_DELAY-op.RETURN_DELAY+.01)
	check(ally.alive and other.alive and op.respawns.is_empty(),"pooled vehicles did not return")
	expect("score",[-800,-100])
	defeat(ally,enemy)
	defeat(other,game.hero)
	expect("eliminations",[1,1])
	expect("destroyed_value",[100,400])
	expect("loss_value",[1200,200])
	expect("penalties",[800,100])
	expect("score",[-700,300])
	check(game.kills==1 and op.deaths==1,"second life credit")
	finish("loss")

func control_for(seconds:float):
	# Quarter-second ticks keep the neutral boundary and the full capture
	# boundary separate, including when both teams change places.
	for i in roundi(seconds*4.):op._control(.25)

func contested_relay():
	if not begin_match("relay turnover",true):return
	var home=game.hero
	var away=game.units[3]
	var a:Vector3=op.locations[0]
	var home_park:Vector3=home.position
	var away_park:Vector3=away.position
	home.position=a
	control_for(op.CAPTURE-.25)
	expect("score",[0,0])
	control_for(.25)
	check(op.owner[0]==1,"A not captured")
	expect("capture_points",[25,0])
	control_for(9.)
	away.position=a+Vector3.RIGHT*12.
	control_for(11.)
	check(op.contested[0] and op.owner[0]==1,"contested A")
	expect("hold_points",[0,0])
	home.position=home_park
	control_for(2.)
	check(not op.contested[0] and op.owner[0]==1 and op.control[0]<op.CAPTURE,"one-sided intrusion")
	expect("hold_points",[0,0])
	away.position=away_park
	home.position=a
	control_for(3.5)
	expect("hold_points",[5,0])
	control_for(5.)
	home.position=home_park
	away.position=a
	control_for(op.CAPTURE)
	check(op.owner[0]==0,"A did not become neutral")
	# Regain a neutral site without an intervening enemy capture.
	away.position=away_park
	home.position=a
	control_for(op.CAPTURE+5.)
	expect("capture_points",[25,0])
	expect("hold_points",[5,0])
	control_for(5.25)
	expect("hold_points",[10,0])
	control_for(6.)
	home.position=home_park
	away.position=a
	control_for(2.*op.CAPTURE+5.)
	check(op.owner[0]==-1,"A did not change hands")
	expect("capture_points",[25,25])
	expect("hold_points",[10,0])
	control_for(5.25)
	expect("hold_points",[10,5])
	away.position=away_park
	home.position=a
	control_for(2.*op.CAPTURE)
	check(op.owner[0]==1,"A not retaken")
	expect("capture_points",[25,25])
	expect("score",[35,30])
	finish("win")

func simultaneous_sites():
	if not begin_match("independent relay clocks",true):return
	var roster:=[0,1,3,4]
	for i in 4:game.units[roster[i]].position=op.locations[i]
	control_for(op.CAPTURE)
	expect("capture_points",[50,50])
	control_for(20.25)
	expect("hold_points",[20,20])
	expect("score",[70,70])
	park()
	op._control(29.75)
	expect("hold_points",[50,50])
	expect("score",[100,100])
	finish("draw")

func deadline():
	if not begin_match("last scoring tick",true):return
	# A starts 250 ms before B. At the time limit only A reaches 10 s.
	game.hero.position=op.locations[0]
	op._control(.25)
	game.units[3].position=op.locations[1]
	op._control(op.CAPTURE+9.5)
	expect("score",[25,25])
	game.time=float(game.time_limit)+.25
	op.update(.5)
	expect("hold_points",[5,0])
	expect("score",[30,25])
	check(game.mode=="win" and not op.draw,"deadline did not determine result")
	op.update(30.)
	expect("score",[30,25])

func equal_value():
	if not begin_match("equal value",true):return
	for i in 4:defeat(game.units[3+i],game.hero)
	defeat(game.units[1],game.units.back())
	expect("eliminations",[4,1])
	expect("score",[400,400])
	finish("draw")

func kills_tie():
	if not begin_match("kills only tie",false):return
	game.hero.position=op.locations[0]
	control_for(op.CAPTURE+20.)
	check(op.owner[0]==1,"kills-only capture disabled")
	defeat(game.units[1],game.hero)
	defeat(game.units[3],game.units[4])
	expect("score",[0,0])
	expect("eliminations",[0,0])
	expect("capture_points",[0,0])
	expect("hold_points",[0,0])
	expect("penalties",[0,0])
	defeat(game.units[4],game.hero)
	defeat(game.units[2],game.units[5])
	expect("loss_value",[800,200])
	expect("eliminations",[1,1])
	expect("score",[1,1])
	finish("draw")

func campaign():
	scenario="campaign"
	game.open_menu()
	game.points_mode=true
	var saved_team:Dictionary=game.free_setup.duplicate(true)
	game.tour_side=1
	game.cleared["1"]=2
	if not choose("战役模式"):return
	check(game.mode=="chapter" and not game.choices().has("胜负规则"),"skirmish setting in campaign")
	game.choose(0)
	op=game.ops
	if not check(game.mode=="play" and game.campaign and op.kind=="balance","campaign chapter"):return
	check(not op.points_mode,"campaign inherited value scoring")
	park()
	game.hero.position=op.locations[0]
	for i in int((op.CAPTURE+11.)*4.):
		game.time+=.25
		op.update(.25)
	if not check(op.owner[0]==1 and op.marked_unit!=null and op.marked_unit.enemy,"missing radio contact"):return
	expect("score",[0,0])
	expect("capture_points",[0,0])
	expect("hold_points",[0,0])
	var foes:=[]
	for u in game.units:
		if u.enemy and u!=op.marked_unit:foes.append(u)
	if not check(foes.size()>=3,"campaign enemy count"):return
	# The commander counts as one elimination. A bot's kill also counts
	# towards the team quota, but only the player can turn in the report.
	defeat(op.marked_unit,game.hero)
	defeat(foes[0],game.hero)
	defeat(foes[1],game.units[1])
	op.update(.05)
	check(game.mode=="play" and op.score==[3,0],"chapter awarded before four kills")
	game.hero.position=op.point(op.BASE)
	defeat(foes[2],game.hero)
	op.update(.05)
	expect("score",[4,0])
	expect("eliminations",[4,0])
	check(game.mode=="play" and game.kills==3 and op.friendly_kills==1,"return or team tally")
	game.hero.position=op.locations[0]
	op.update(.05)
	check(game.mode=="win" and op.score==[4,0] and op.medal_earned,"four-kill campaign objective")
	check(game.points_mode and game.free_setup==saved_team,"campaign changed free battle preferences")

func run():
	seed(194423)
	game=Fixture.new()
	if "net" in game:game.net.prefs="user://scoring23-%d.cfg"%OS.get_process_id()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	# A saved lineup from before the mode selector has no scoring preference.
	game.free_setup={"own":1,"enemy":4,"manual":true,"map":0,"budget":2,"seconds":180,
		"home":[19,19,19],"away":[20,20,20,20,20,20,20,20,20,20,20,20]}
	choose("自由作战")
	var menu:Array=game.choices()
	var ff:int=menu.find("友军伤害")
	if check(ff>=0 and menu.find("胜负规则")==ff+1 and "points_mode" in game,"deployment rule placement"):
		check(game.points_mode and not game.friendly_fire,"default rules")
		choose("胜负规则")
		check(not game.points_mode and not game.friendly_fire,"toggle kills")
		choose("胜负规则")
		choose("友军伤害")
		check(game.points_mode and game.friendly_fire,"independent rule switches")
		unequal_rosters(true)
		await process_frame
		friendly_and_return()
		await process_frame
		contested_relay()
		await process_frame
		simultaneous_sites()
		await process_frame
		deadline()
		await process_frame
		equal_value()
		await process_frame
		unequal_rosters(false)
		await process_frame
		kills_tie()
		await process_frame
		campaign()
	check(matches==8,"incomplete match coverage")
	print("SCORING23 matches=",matches," checks=",cases," failures=",failures)
	for player in game.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	op=null
	game.queue_free()
	# The headless audio mixer drains on the wall clock. A long setup
	# frame can consume a SceneTree timer before the voices are released.
	await process_frame
	var drain_until:=Time.get_ticks_msec()+400
	await create_timer(.30).timeout
	while Time.get_ticks_msec()<drain_until:await process_frame
	quit(1 if failures else 0)
