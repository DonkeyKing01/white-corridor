extends SceneTree
## Preview 2 selector, shared stocks, flight snapshots, splash cover and authority.
## Run with --headless --path game --script <absolute path>/tools/tests/rounds2.gd
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

class Recorder extends RefCounted:
	var reports=[]
	func burst_fx(source,at,count,total,affected,building,record):
		reports.append([source.code,at,count,total,affected,building,record])

const F=preload("res://fleet.gd")
const C=preload("res://contact.gd")
var g
var u
var ally
var v
var w
var checks:=0
var errors:=0
var folder=""

func check(ok,label):
	checks+=1
	if ok:return
	errors+=1
	if errors<20:printerr("FAIL ",label)

func _initialize():run.call_deferred()

func key(code,echo=false):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	e.echo=echo
	g._input(e)

func profiles():
	for id in F.NAME.size():
		var ap=F.round_power(id,0)
		var he=F.round_power(id,1)
		check(ap==F.POWER[id] and he>0. and he<ap,"penetration rating "+str(id))
		check(F.round_damage(id,0)==F.BASE_DAMAGE*F.HIT[id] and F.round_damage(id,1)>F.round_damage(id,0),"damage rating "+str(id))
		for target in F.NAME.size():
			for side in C.SHIELD.size():
				var a=C.grade(Vector3.UP,Vector3.DOWN,0,45.,ap,F.GUARD[target],side)
				var b=C.grade(Vector3.UP,Vector3.DOWN,0,45.,he,F.GUARD[target],side)
				check(a>=b,"armor order "+str(id)+"/"+str(target))

func line_up():
	u.restore_at(g.field.pos(0.,510.),0.,g.field)
	v.restore_at(g.field.pos(0.,475.),0.,g.field)
	w.restore_at(g.field.pos(3.4,475.),0.,g.field)
	ally.restore_at(g.field.pos(-3.4,475.),0.,g.field)
	u.cooldown=0.
	g.ops.respawns.clear()
	g.friendly_fire=false

func shot(owner):
	return {"owner":owner,"profile":owner.profile,"kind":g.RoundKind.HE,"origin":owner.position+Vector3.UP,
		"vel":Vector3.FORWARD*236.,"credited":owner==u}

func controls():
	check(g.round_kind==0,"AP on entry")
	g.select_round(7)
	check(g.round_kind==0,"invalid selector")
	g.show_map=true
	key(KEY_E)
	g.show_map=false
	check(g.round_kind==0,"blocked by map")
	key(KEY_E)
	key(KEY_E,true)
	check(g.round_kind==1,"E selects HE once")
	u.cooldown=1.5
	var stock=g.ammo
	g.fire_player()
	check(g.ammo==stock and g.missiles.is_empty(),"cooldown enforced")
	u.cooldown=0.
	var point=v.position+Vector3.UP*.89
	var origin=u.model.gun.global_position
	g.shoot(u,(point-origin).normalized())
	var cycle=u.cooldown
	check(g.missiles.size()==1 and g.missiles[0].kind==1 and cycle>0. and g.ammo==stock-1,"load HE")
	key(KEY_E)
	g.fire_player()
	check(g.round_kind==0 and u.cooldown==cycle and g.missiles.size()==1 and g.ammo==stock-1,"one stock, same cycle")
	var profile=u.profile
	u.profile=20
	for i in 35:g.process_shells(1./60.)
	u.profile=profile
	check(g.missiles.is_empty() and not v.alive,"shell kept original vehicle profile")
	check(w.hp<w.max_hp and ally.hp==ally.max_hp and u.hp==u.max_hp,"HE splash and friendly protection")
	check(g.hits==1 and g.fired==1 and g.kills==1 and g.report.get("he",false),"one hit per round")
	check(g.report.get("direct",false) and g.report.id==v.code,"direct report priority")
	check(g.ops.score[0]==F.COST[v.profile],"HE kill value")
	line_up()
	g.shoot(u,(v.position+Vector3.UP*.89-u.model.gun.global_position).normalized())
	key(KEY_E)
	for i in 35:g.process_shells(1./60.)
	check(v.hp<v.max_hp and w.hp==w.max_hp and g.ammo==stock-2 and not g.report.get("he",false),"AP remains single target after switching to HE")
	g.redeploy(u,g.field.pos(0.,510.),0.)
	check(g.round_kind==1 and g.ammo==30,"retain selection after respawn")
	u.alive=false
	key(KEY_E)
	u.alive=true
	check(g.round_kind==1,"no switching when dead")
	g.ammo=0
	u.cooldown=0.
	key(KEY_E)
	g.fire_player()
	check(g.ammo==0 and g.missiles.is_empty(),"no free rounds")
	g.ammo=30

func blasts():
	line_up()
	var at=v.position+Vector3.UP
	var previous=g.hits
	g.burst_round(shot(u),at,null)
	check(v.hp<v.max_hp and w.hp<w.max_hp and v.max_hp-v.hp>w.max_hp-w.hp,"distance falloff")
	check(g.hits==previous+1 and g.report.get("he",false) and not g.report.get("direct",true),"airburst recorded once")
	check(ally.hp==ally.max_hp and u.hp==u.max_hp,"no friendly damage")
	line_up()
	g.friendly_fire=true
	g.burst_round(shot(u),at,null)
	check(ally.hp<ally.max_hp and g.report.get("friendly_loss",0)>0,"friendly splash")
	line_up()
	g.friendly_fire=true
	var score=g.ops.score[0]
	ally.hp=1.
	v.position.x=30.
	w.position.x=35.
	previous=g.hits
	g.burst_round(shot(u),at,null)
	check(g.hits==previous and not ally.alive and g.ops.score[0]==score-F.COST[ally.profile],"friendly penalty and no credit")
	line_up()
	# A narrow wall between impact and the second vehicle blocks the same
	# blast, even if this round will later remove the obstruction.
	var box=AABB(at+Vector3(1.2,-3.,-1.),Vector3(.35,6.,2.))
	g.sector_bounds.append(box)
	g.sector_blocks.append([box])
	g.burst_round(shot(u),at,null)
	check(v.hp<v.max_hp and w.hp==w.max_hp,"occlusion")
	g.sector_bounds.pop_back()
	g.sector_blocks.pop_back()
	line_up()
	g.net.match_room=Recorder.new()
	g.net.state="battle"
	g.net.hosting=false
	g.burst_round(shot(u),at,null)
	check(v.hp==v.max_hp and g.net.match_room.reports.is_empty(),"guest never applies damage")
	g.net.hosting=true
	g.burst_round(shot(u),at,null)
	var seen=g.net.match_room.reports
	check(seen.size()==1 and seen[0][2]==2 and seen[0][4].size()==2 and seen[0][6].has("grade"),"one authority report for multiple targets")
	g.net.hosting=false
	g.net.state="idle"
	g.net.match_room=null
	line_up()
	u.cooldown=2.
	g.max_reload=4.
	var po=u.position+Vector3.UP
	g.burst_round(shot(v),po,u,[po,Vector3.FORWARD,0,C.Face.FRONT])
	check(g.under_fire>0. and u.wear[0]>=1 and is_equal_approx(u.cooldown/g.max_reload,.5),"armor blast damages loader and preserves reload fraction")
	check(g.hits==g.hit_tally.reduce(func(a,b):return a+b,0),"consistent hit tally")

func buildings():
	line_up()
	var sites=g.field.structures
	var wall
	for s in sites.sites:
		if s.kind=="house":
			wall=s
			break
	var box=wall.box
	var p=box.get_center()+Vector3.BACK*box.size.z*.5
	var b=shot(u)
	var pair=[p,null,null,box,false]
	sites.shell(g,{"owner":u,"kind":0},pair)
	var ap=wall.cap-wall.hp
	sites.reset(g)
	v.position=p+Vector3.FORWARD*1.5-Vector3.UP
	g.burst_round(b,p,null,null,pair)
	check(ap>0 and wall.cap-wall.hp>ap and v.hp==v.max_hp,"HE breaching with pre-destruction cover")
	sites.reset(g)
	var near=p+Vector3.BACK
	var blast=sites.shell(g,b,[near,null,null,null,true])
	check(blast and wall.hp>0 and wall.hp<wall.cap,"splash damages nearby buildings")
	sites.reset(g)

func decisions():
	line_up()
	check(g.ai_round(u,v)==1,"AI favors HE against thin protection")
	g.friendly_fire=true
	check(g.ai_round(u,v)==0,"AI avoids HE near friendlies")
	v.profile=F.MAUS
	g.friendly_fire=false
	v.yaw=PI
	check(g.ai_round(u,v)==0,"AI starts with AP on heavy armor")
	v.profile=F.MINI

func checkpoint():
	g.open_menu()
	g.skirmish=false
	g.large=false
	g.defense=false
	g.mission=1
	g.begin()
	check(g.round_kind==0,"new battle uses AP")
	key(KEY_E)
	g.ammo=9
	g.hero.cooldown=2.1
	g.reached_checkpoint()
	g.restore_checkpoint()
	check(g.round_kind==1 and g.ammo==9 and g.hero.cooldown==2.1,"save selector, ammunition and reload")
	g.checkpoint.erase("round_kind")
	g.restore_checkpoint()
	check(g.round_kind==0 and g.ammo==9,"legacy checkpoint")

func capture(label):
	if folder.is_empty():return
	g.grade.set_shader_parameter("blackout",0.)
	g.ui.queue_redraw()
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,label)

func run():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="):folder=a.trim_prefix("--frames=")
	seed(260022)
	profiles()
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.checking=true
	g.skirmish=true
	g.large=true
	g.arena=0
	g.budget=0
	g.hard=false
	g.own_side=1
	g.enemy_side=4
	g.manual_enabled=true
	g.manual_own.assign([3,2])
	g.manual_enemy.assign([20,12])
	g.points_mode=true
	g.begin()
	u=g.hero
	ally=g.units[1]
	v=g.units[2]
	w=g.units[3]
	line_up()
	g.aim_camera(.1)
	await capture("rounds_ap")
	controls()
	blasts()
	buildings()
	decisions()
	if not folder.is_empty():
		g.select_round(1)
		g.aim_camera(.1)
		await capture("rounds_he")
		g.hard=true
		g.change_zoom(1)
		g.aim_camera(.1)
		await capture("rounds_zoom")
		g.hard=false
		g.change_zoom(0)
		key(KEY_F1)
		await capture("rounds_help")
		key(KEY_ESCAPE)
	checkpoint()
	print("ROUNDS2 checks=",checks," errors=",errors)
	g.shutdown()
	if errors:quit(1)
