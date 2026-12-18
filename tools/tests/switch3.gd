extends SceneTree
## Switches use real tank models and damage, with an isolated match and no open socket.
const F=preload("res://fleet.gd")
const Match=preload("res://friends_match.gd")
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

class Tape extends "res://friends.gd":
	var frames:Array[PackedByteArray]=[]
	func packet(_id:int,bytes:PackedByteArray,_fast:bool):frames.append(bytes)

var g
var s
var checks:=0
var failed:=0

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func key(code:int):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	g._input(e)

func start(blue:Array,red:Array):
	g.net.close()
	g.campaign=false
	g.skirmish=true
	g.large=true
	g.arena=0
	g.budget=0
	g.hard=false
	g.own_side=1
	g.enemy_side=2
	g.manual_enabled=true
	g.manual_unlimited=false
	g.manual_own.assign(blue)
	g.manual_enemy.assign(red)
	g.begin()
	for u in g.units:
		u.position=g.field.pos((u.code-50)*8.,-490. if u.enemy else 490.)
	g.hero.position=g.ops.locations[0]
	g.ops.owner[0]=1
	g.ops.owner[3]=-1
	g.ops.supply_site=0
	check(g.roster_own==blue and g.roster_enemy==red,"unexpected starting draft")

func total(enemy:=false)->int:
	var points:=0
	for u in g.units:
		if u.enemy==enemy:points+=F.COST[u.profile]
	return points

func live():
	start([2,19],[5,21])
	var u=g.hero
	var ai=g.units[1]
	u.speed=.8
	check(s.apply(g,u,19)!="","moving")
	u.speed=0.
	g.ops.contested[0]=true
	check(s.apply(g,u,19)!="","contested")
	g.ops.contested[0]=false
	g.under_fire=1.
	check(s.apply(g,u,19)!="","under fire")
	g.under_fire=0.
	u.kick()
	check(s.apply(g,u,19)!="","recoil")
	u.recoil_age=9.
	check(s.apply(g,u,4)!="","foreign")
	check(s.apply(g,u,3)!="","over budget")
	check(s.apply(g,ai,2)!="","AI request")
	check(total()==550 and u.profile==2,"invalid requests changed team")
	u.hp=u.max_hp*.43
	ai.hp=ai.max_hp*.24
	u.set_part(0,u.part_cap(0)*.48)
	u.set_part(2,0.)
	u.recover_left[2]=1.33
	ai.set_part(1,ai.part_cap(1)*.68)
	u.cooldown=12.75
	g.ammo=6
	g.smoke_charges=1
	var pos=u.position
	var other_pos=ai.position
	var code=u.code
	u.model.mark_contact(u.position,Vector3.UP,0,1)
	key(KEY_B)
	check(s._choice>=0,"keyboard could not open")
	key(KEY_ESCAPE)
	check(g.mode=="play" and s._choice<0 and u.profile==2,"cancel")
	check(s.apply(g,u,19)=="","swap")
	check(total()==550 and u.profile==19 and ai.profile==2,"swap costs")
	check(u.code==code and u.position==pos and ai.position==other_pos,"identity")
	check(is_equal_approx(u.hp/u.max_hp,.43) and is_equal_approx(ai.hp/ai.max_hp,.24),"health ratio")
	check(u.wear==[2,0,3,0] and is_equal_approx(u.recover_left[2],1.33) and ai.wear[1]==1,"damage")
	check(u.model._marks==[0,0] and u.model._profile==19 and u.shape==u.contact_cache[19],"model")
	check(u.cooldown>=12.75 and ai.cooldown>0. and g.ammo==6 and g.smoke_charges==1,"gear")
	check(s.apply(g,u,6)=="" and u.fixed and total()==325,"budget replacement")
	check(s.apply(g,u,19)=="" and total()==550,"using spare points")
	g.campaign=true
	check(s.apply(g,u,2)!="","campaign")
	g.campaign=false

func in_flight():
	start([2,19],[5,21])
	var gunner=g.units[1]
	var target=g.units[2]
	gunner.position=g.field.pos(0.,488.)
	gunner.yaw=0.
	gunner.ground(g.field,.01,true)
	target.position=g.field.pos(0.,466.)
	target.yaw=0.
	target.ground(g.field,.01,true)
	var reference=[]
	for pass_number in 2:
		target.restore_at(g.field.pos(0.,466.),0.,g.field)
		var from=target.to_global(Vector3(.1,1.06,8.))
		var dir=-target.global_basis.z
		g.shoot(gunner,dir)
		# Replay the same short, unobstructed segment against the rear plate.
		var shot=g.missiles.back()
		shot.node.position=from
		shot.origin=from
		shot.last=from
		if pass_number==1:
			check(s.apply(g,g.hero,19)=="" and gunner.profile==2,"AI switch after shot")
		g.process_shells(.055)
		check(g.missiles.is_empty() and target.hp<target.max_hp,"test shot penetrates")
		var damage=[target.hp,target.part_hp.duplicate()]
		if pass_number==0:reference=damage
		else:check(damage==reference,"shell retains original damage")

func respawn():
	start([2,19],[5,21])
	var h=g.hero
	g.eliminate(h,g.units.back(),false,false)
	var score=g.ops.score.duplicate()
	check(g.ops.choose_spawn(1),"spawn choice")
	key(KEY_B)
	for i in 5:
		if s._choice==19 or s._choice<0:break
		key(KEY_B)
	check(s._choice==19,"select next vehicle")
	key(KEY_ENTER)
	check(s.pending(g,h)==19 and h.profile==2 and not h.alive,"queue")
	check(g.ops.spawn_choice==1 and g.ops.respawns[h]==g.ops.RETURN_DELAY,"spawn preserved")
	g.ops._return(h)
	check(h.alive and h.profile==19 and total()==550 and g.units[1].profile==2,"respawn applied")
	check(g.ops.score==score and h.position.distance_to(g.ops.point(g.ops.BASE))<28.,"cost and location")
	check(h.hp==h.max_hp and h.cooldown>0. and s.pending(g,h)==-1,"new life")

func seats():
	start([2,2,3],[5,21])
	var h=g.hero
	var mate=g.units[1]
	var donor=g.units[2]
	var guest=g.units[3]
	g.net.hosting=true
	g.net.state="battle"
	g.net.players=[{"id":1,"code":32,"profile":2},{"id":2,"code":33,"profile":2},{"id":3,"code":61,"profile":5}]
	g.net.match_room=Match.new()
	g.net.match_room.setup(g.net)
	guest.remote_control=true
	var pilot=g.net.match_room.seats[guest.code]
	g.net.match_room.remotes[guest]=pilot
	guest.position=g.ops.locations[3]
	check(s.apply(g,guest,21)=="" and guest.profile==21 and total(true)==525,"red side")
	check(pilot.reload_time==guest.cooldown and pilot.reload_time>0.,"pilot reload")
	g.net.players.append({"id":4,"code":62,"profile":5,"online":false})
	check(s.apply(g,guest,5)=="" and g.units[4].profile==5 and total(true)==500,"offline human seat is protected")
	g.net.players.pop_back()
	h.die()
	g.ops.respawns[h]=5.
	mate.die()
	g.ops.respawns[mate]=4.
	check(s.apply(g,h,3)=="" and s.pending(g,h)==3,"reservation")
	check(s.apply(g,mate,3)=="" and s.pending(g,mate)==3,"remaining points")
	check(s.apply(g,h,17)!="","double spending prevented")
	g.ops._return(mate)
	g.ops._return(h)
	check(donor.profile==2 and total()==600 and h.profile==3 and mate.profile==3,"two simultaneous reservations")
	g.net.hosting=false
	check(s.apply(g,h,2)!="","guest cannot apply locally")
	s.sync_pending(g,h,2)
	check(s.pending(g,h)==2,"guest pending")
	s.sync_pending(g,h,-1)
	check(s.pending(g,h)==-1,"guest pending cleared")
	g.net.hosting=true
	g.net.close()

func snapshots():
	start([2,19],[5,21])
	var n=g.net
	var crew=[{"id":1,"code":32,"team":0,"profile":2,"online":true},{"id":3,"code":61,"team":1,"profile":5,"online":true}]
	n.players=crew.duplicate(true)
	n.hosting=true
	n.state="battle"
	n._loaded[3]=true
	n.match_room=Match.new()
	n.match_room.setup(n)
	n.match_room.attach(n.players[1])
	var guest=g.units[2]
	guest.position=g.ops.locations[3]
	guest.hp=guest.max_hp*.68
	guest.set_part(1,guest.part_cap(1)*.24)
	n.match_room.action(n.players[1],["action","swap",21.])
	n.match_room.push(true)
	check(guest.profile==21 and g.units[3].profile==5 and n.frames.size()==1,"packet contains live swap")
	guest.die()
	g.ops.respawns[guest]=3.
	n.match_room.action(n.players[1],["action","swap",5.])
	n.match_room.push(true)
	g.ops._return(guest)
	n.match_room.push(true)
	check(guest.alive and guest.profile==5 and n.frames.size()==3,"packet contains respawn")
	start([2,19],[5,21])
	n.my_id=3
	n.players=crew
	n.state="battle"
	n.match_room=Match.new()
	n.match_room.setup(n)
	var pilot=g.hero
	var ai=g.units[3]
	n.match_room.receive_world(n.frames[0])
	check(g.own_side==2 and pilot.profile==21 and ai.profile==5 and not pilot.enemy and not ai.enemy,"guest team mirror")
	check(pilot.model._profile==21 and ai.model._profile==5 and ai.shape==ai.contact_cache[5],"guest models and collision")
	check(is_equal_approx(pilot.hp/pilot.max_hp,.68) and pilot.wear[1]==2 and pilot.cooldown>0.,"guest health")
	n.match_room.receive_world(n.frames[1])
	check(not pilot.alive and s.pending(g,pilot)==5,"guest queue")
	n.match_room.receive_world(n.frames[2])
	n.match_room.receive_world(n.frames[1])
	check(pilot.alive and pilot.profile==5 and ai.profile==21 and s.pending(g,pilot)==-1,"guest revival and stale packet")
	n.close()

func run():
	seed(2603)
	g=Fixture.new()
	g.net=Tape.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	s=g.switcher
	live()
	in_flight()
	respawn()
	seats()
	snapshots()
	for player in g.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	g.queue_free()
	# Headless audio releases its voices on the wall clock.
	var drain=Time.get_ticks_msec()+500
	while Time.get_ticks_msec()<drain:await process_frame
	print("SWITCH3 checks=",checks," failed=",failed)
	quit(1 if failed else 0)
