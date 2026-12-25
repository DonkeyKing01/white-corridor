extends SceneTree
## Opening plans, squad orders, map selection, sea control and repair ships.
const F=preload("res://fleet.gd")
const Plan=preload("res://plan.gd")
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass
var g
var failures:=0
var checks:=0
var sections:=[]
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<30:push_error("COMMAND28 "+label)

func open(own:int,foe:int,map:int,home:Array,away:Array,seat:int):
	g.free_setup={"own":own,"enemy":foe,"map":map,"manual":true,"unlimited":true,"home":home,"away":away,"seconds":300}
	g.deployment(false)
	g.free_profile=seat
	g.refresh_team()
	g.choose(0)
	check(g.mode=="insertion","insertion screen "+str(map))

func start():
	g.insertion.commit(g)
	g._enter_play()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func redraw():
	g.ui.queue_redraw()
	await process_frame
	await process_frame

func press(code:int):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	if g.mode=="insertion":g.insertion.handle(g,e)
	else:g.ops.staff.key(code)

func mouse(p:Vector2,button:=MOUSE_BUTTON_LEFT,down:=true,shift:=false):
	var e:=InputEventMouseButton.new()
	e.button_index=button
	e.position=p
	e.pressed=down
	e.shift_pressed=shift
	if g.mode=="insertion":g.insertion.handle(g,e)
	else:g.ui.map_pointer(e)

func click(p:Vector2,button:=MOUSE_BUTTON_LEFT,shift:=false):
	mouse(p,button,true,shift)
	mouse(p,button,false,shift)

func plans():
	var p:=Plan.new()
	check(p.preset==0 and p.rows.all(func(r):return r[0]==Plan.FREE),"default plan is autonomous")
	for i in 5:
		p.use(i)
		p.aim(1)
		var q:=Plan.new()
		check(q.decode(JSON.parse_string(JSON.stringify(p.encode()))) and q.rows==p.rows and q.preset==i,"round trip "+str(i))
		for t in 2:check(not p.note(t).is_empty(),"note")
	for bad in [null,[],[0,[],[]],[9,p.rows,[]],[1,[[3,1,[]],[7,1,[]],[7,1,[]]],[]],[1,[[3,1,[0,0]],[7,1,[]],[7,1,[]]],[]],[1,[[7,3,[]],[7,1,[]],[7,1,[]]],[]],[1,[[7,1,[2]],[7,1,[]],[7,1,[]]],[]],[1,p.rows,[[30,1]]],[1.5,p.rows,[]]]:
		check(not Plan.new().decode(bad),"accepted plan "+str(bad))
	p.use(0)
	p.toggle_site(0,2)
	p.toggle_site(0,1)
	check(p.rows[0]==[Plan.PUSH,1,[2,1]] and p.preset==Plan.CUSTOM,"click order")
	p.toggle_site(0,2)
	p.toggle_site(0,1)
	check(p.rows[0][0]==Plan.FREE,"empty list frees the squad")
	sections.append("plans")

# The deployment screen, by mouse and keyboard, on every kind of map.
func deployment(map:int,own:int,foe:int,home:Array,away:Array):
	open(own,foe,map,home,away,home[0])
	var state=g.insertion
	var staff=g.ops.staff
	var before:=[g.ops._random.state,g.ops.owner.duplicate(),g.units.map(func(u):return u.position)]
	await redraw()
	check(state.chips.size()==5 and state.cards.size()==3 and state.boxes.size()==4 and state.confirm.has_area(),"screen parts %d"%map)
	check(state.cards[2].end.y<state.confirm.position.y,"rows above the buttons")
	var total:=0
	for k in 3:total+=staff.members(k).size()
	check(total==home.size()-1 and state.seats.size()==total,"every vehicle has one squad")
	for i in 5:
		click(state.chips[i].get_center())
		check(state.plan.preset==i,"preset click")
		await redraw()
	press(KEY_E)
	check(state.plan.preset==0,"next preset wraps")
	press(KEY_Q)
	check(state.plan.preset==4,"previous preset wraps")
	press(KEY_1)
	check(state.choice==0,"digits still pick the start")
	click(state.task_boxes[0].get_center())
	check(state.plan.preset==Plan.CUSTOM and state.plan.rows[0][0]==Plan.FREE and state.active==0,"task button")
	click(state.site_boxes[0][2].get_center())
	click(state.site_boxes[0][0].get_center())
	check(state.plan.rows[0]==[Plan.PUSH,1,[2,0]],"relay buttons")
	click(state.stance_boxes[0].get_center())
	check(state.plan.rows[0][1]==2,"stance button")
	await redraw()
	var seat=state.seats[0]
	var from:int=staff.squads[seat[1]]
	click(seat[0].get_center())
	check(staff.squads[seat[1]]==(from+1)%3,"move a vehicle")
	await redraw()
	mouse(state.cards[1].position+Vector2(20,24))
	check(state.active==1,"select a row")
	var q:Vector2=state.paper.get_center()+g.ops.SITES[3]*g.ui.map_scale
	mouse(q,MOUSE_BUTTON_RIGHT)
	check(3 in state.plan.rows[1][2],"right click on the chart")
	state.hot_order=["seat",0,seat[1]]
	await redraw()
	check([g.ops._random.state,g.ops.owner,g.units.map(func(u):return u.position)]==before,"planning touched the battle")
	state.use_plan(g,1)
	start()
	check(g.free_setup.has("plan") and Plan.new().decode(g.free_setup.plan),"plan remembered")
	for k in 3:
		for u in staff.members(k):
			var task=staff.tasks.get(u)
			check(task!=null and task.key==state.plan.rows[k][0],"plan became orders %d"%k)
			if not u.naval:
				check(not g.grid.is_point_solid(Vector2i(roundi(u.position.x/3.),roundi(u.position.z/3.))),"staged in the open")
				if map==7:check(g.field.sand(u.position.x,u.position.z)>=5.,"staged ashore")
	sections.append("deploy%d"%map)

func orders():
	open(8,7,7,[26,27,26,27,26,30,31],[23,24,23,24,23,28,29],26)
	g.insertion.use_plan(g,0)
	start()
	var staff=g.ops.staff
	check(staff.tasks.is_empty(),"autonomous start has no tasks")
	check(staff.members(0).size()==2 and staff.members(1).size()==2 and staff.members(2).size()==2 and staff.members(2).all(func(u):return u.naval),"ships form squad C")
	# Keys. The whole platoon is the default recipient and comes back by itself.
	check(staff.scope==staff.ALL and not staff.issue(3),"platoon scope passes")
	press(KEY_X)
	check(staff.scope==0 and staff.title()=="甲队","X picks the first squad")
	g.ops.select_site(2)
	g.ops.issue(3)
	for u in staff.members(0):check(staff.tasks[u].key==3 and staff.tasks[u].legs[0].z==2.,"squad push")
	for u in staff.members(1):check(not staff.tasks.has(u),"other squad left alone")
	check(staff.status(0).text=="推进 C","status text "+staff.status(0).text)
	press(KEY_Z)
	check(staff.members(0).all(func(u):return u.stance==2) and staff.members(1).all(func(u):return u.stance==1),"stance of one squad")
	for i in 230:staff.tick(.05)
	check(staff.scope==staff.ALL,"scope returns to the platoon")
	press(KEY_X)
	press(KEY_X)
	press(KEY_X)
	check(staff.scope==2,"X reaches squad C")
	press(KEY_X)
	check(staff.scope==staff.ALL,"X ends on the platoon")
	# A platoon order replaces squad orders; follow-up steps add to it.
	g.ops.issue(1)
	check(staff.tasks.is_empty(),"platoon order clears details")
	await redraw()
	check(g.ui.strip_bottom>250.,"squad list drawn")
	# One vehicle under the sight.
	var mate=staff.members(1)[0]
	g.redeploy(mate,g.field.pos(g.hero.position.x,g.hero.position.z-40.),0.)
	g.camera.position=g.hero.position+Vector3(0,6,12)
	g.camera.look_at(mate.position+Vector3.UP*1.4)
	var to:Vector3=mate.position+Vector3.UP*1.4-g.camera.position
	g.aim_yaw=atan2(-to.x,-to.z)
	g.aim_el=asin(to.normalized().y)
	press(KEY_T)
	check(staff.scope==staff.PICKED and staff.picked==[mate],"T picks the aimed vehicle")
	g.ops.issue(2)
	check(staff.tasks[mate].key==2 and staff.tasks[mate].legs[0].z==float(staff.EXACT),"hold in place")
	press(KEY_T)
	check(staff.scope==1,"second T picks its squad")
	staff.reset_scope()
	sections.append("orders")

func chart():
	var staff=g.ops.staff
	var ui=g.ui
	g.ops.issue(7)
	g.show_map=true
	await redraw()
	check(staff.cards.size()==3 and staff.stance_boxes.size()==3,"squad cards")
	click(staff.cards[1].position+Vector2(60,40))
	check(staff.scope==1,"card selects a squad")
	var site:Vector2=ui.map_to(g.ops.SITES[3].x,g.ops.SITES[3].y)
	var next:Vector2=ui.map_to(g.ops.SITES[2].x,g.ops.SITES[2].y)
	click(site)
	click(next,MOUSE_BUTTON_LEFT,true)
	for u in staff.members(1):
		var legs:Array=staff.tasks[u].legs
		check(legs.size()==2 and legs[0].z==3. and legs[1].z==2.,"shift adds a second relay "+str(legs))
	await redraw()
	check(staff.routes().size()==1 and staff.status(1).text=="推进 D → C","route and text "+staff.status(1).text)
	click(ui.map_to(0.,-140.),MOUSE_BUTTON_RIGHT)
	for u in staff.members(1):check(staff.tasks[u].key==2 and staff.tasks[u].legs[0].z==float(staff.GROUND),"right click guards a point")
	var stance:int=staff.members(0)[0].stance
	click(staff.stance_boxes[0].get_center())
	check(staff.members(0)[0].stance==posmod(stance+1,3) and staff.scope==1,"stance strip keeps the selection")
	# Box selection, then change squad.
	var u=staff.members(0)[0]
	var at:Vector2=ui.map_to(u.position.x,u.position.z)
	for v in staff.roster():
		if v!=u:v.position=g.field.pos(560.,250.) if not v.naval else v.position
	mouse(at-Vector2(16,16))
	check(staff.drag.is_finite(),"drag started")
	await redraw()
	mouse(at+Vector2(16,16),MOUSE_BUTTON_LEFT,false)
	check(staff.scope==staff.PICKED and staff.picked==[u],"box selection")
	click(staff.cards[1].position+Vector2(60,40),MOUSE_BUTTON_RIGHT)
	check(staff.squads[u]==1 and staff.tasks[u].key==2,"joins the squad and its task")
	click(ui.map_to(700.,560.))
	check(staff.scope==staff.ALL,"empty click deselects")
	click(site)
	click(site)
	check(g.ops.order=="push" and staff.tasks.is_empty(),"double click still pushes the platoon")
	g.show_map=false
	sections.append("chart")

func water():
	var c=g.ops.convoy
	check(c!=null and c.names.size()==3,"convoy rules")
	for i in 3:
		check(g.field.sand(c.lanes[i].x,c.lanes[i].y)<-40.,"lane in deep water")
		for j in i:check(c.lanes[i].distance_to(c.lanes[j])>2.*c.REACH,"lanes overlap")
	var ours=g.units.filter(func(u):return u.naval and not u.enemy)
	var theirs=g.units.filter(func(u):return u.naval and u.enemy)
	for u in ours+theirs:u.position=Vector3(0,0,560)
	c.advance(1.)
	check(c.hold==[0.,0.,0.],"empty lanes stay neutral")
	ours[0].position=Vector3(c.lanes[0].x,0,c.lanes[0].y)
	for i in 120:c.advance(.1)
	check(c.owner==[1,0,0] and c.count(1)==1 and c.battery(false)<1. and c.battery(true)==1.,"one ship takes a lane")
	theirs[0].position=ours[0].position+Vector3(60,0,0)
	for i in 200:c.advance(.1)
	check(c.owner[0]==1 and c.held[0],"contested lane keeps its owner")
	ours[0].position=Vector3(0,0,560)
	for i in 300:c.advance(.1)
	check(c.owner[0]==-1,"the last ship there takes it")
	c.owner[0]=1
	c.hold[0]=1.
	theirs[0].position=Vector3(0,0,560)
	var tank=g.units.filter(func(u):return not u.naval and not u.enemy and u!=g.hero)[0]
	g.redeploy(tank,g.field.pos(c.lanes[0].x,c.lanes[0].y),0.)
	check(g.sea.escorted(tank),"escort by sea control")
	c.owner[0]=0
	check(not g.sea.escorted(tank),"no escort without it")
	# Repairs at a ship: slower, capped, limited, and only when halted.
	var h=g.hero
	var beach:Vector2=Vector2.INF
	for r in range(0,400,4):
		var q:=Vector2(30.+r*.2,70.-r*.35)
		if g.field.sand(q.x,q.y)<4.:
			beach=q
			break
	check(beach.is_finite(),"test beach")
	g.redeploy(h,g.field.pos(beach.x,beach.y),0.)
	var ship=ours[0]
	ship.position=Vector3(beach.x,0,beach.y-55.)
	ship.speed=0.
	h.speed=0.
	h.stagger=0.
	h.danger_left=0.
	h.hp=h.max_hp*.30
	g.ammo=1
	g.supply=0
	g.service=0.
	check(g.ops._dock(h,0)==c.SHIP,"ship alongside")
	h.speed=6.
	check(g.ops._dock(h,0)==-1,"moving tank gets nothing")
	h.speed=0.
	var time:=0.
	var at:Vector3=h.position
	while c.load_of(ship)>0 and time<60.:
		ship.position=Vector3(beach.x,0,beach.y-55.)
		h.position=at
		h.speed=0.
		g.ops._hero_circles=0
		g.ops._service(.1)
		time+=.1
	check(absf(time-19.5)<.8,"three loads take %.1f s"%time)
	check(absf(h.hp/h.max_hp-.69)<.02,"three patches %.2f"%(h.hp/h.max_hp))
	check(g.ammo>1 and g.supply==0,"shells but no repair kits")
	check(g.ops._dock(h,0)==-1,"empty ship")
	ship.position=Vector3(g.sea.home(false).x,0,g.sea.home(false).y)
	for i in 80:c.advance(.1)
	check(c.load_of(ship)==1,"restock at the anchorage")
	h.hp=h.max_hp*.69
	check(c.patch(h)<=.011,"repairs stop at the cap")
	# Computer crews use the same service.
	var state=g.ops._crews[tank]
	c.stores.clear()
	g.redeploy(h,g.field.pos(g.field.home.x,g.field.home.y),0.)
	g.redeploy(tank,g.field.pos(beach.x,beach.y+30.),0.)
	tank.hp=tank.max_hp*.2
	tank.engaged=false
	ship.position=Vector3(beach.x,0,beach.y-70.)
	ship.engaged=false
	g.ops.owner.fill(-1)
	g.ops._decide(tank,state)
	check(state.tender==ship and state.returning and Vector2(tank.destination.x,tank.destination.z).distance_to(Vector2(ship.position.x,ship.position.z))<62.,"damaged crew heads for the ship")
	tank.position=g.field.pos(beach.x,beach.y)
	tank.speed=0.
	tank.danger_left=0.
	for i in 400:
		ship.position=Vector3(beach.x,0,beach.y-55.)
		tank.position=g.field.pos(beach.x,beach.y)
		tank.speed=0.
		g.time+=.1
		g.ops._service(.1)
	check(tank.hp>=tank.max_hp*.58 and state.tender==null,"crew served %.2f"%(tank.hp/tank.max_hp))
	# The meeting point lies by the ship, far from the middle of the map too.
	c.stores.clear()
	c.expected.clear()
	state.tender=null
	state.returning=false
	ship.position=Vector3(c.lanes[2].x,0,c.lanes[2].y)
	g.redeploy(tank,g.field.pos(c.lanes[2].x-170.,c.lanes[2].y+20.),0.)
	tank.hp=tank.max_hp*.25
	tank.engaged=false
	g.ops._decide(tank,state)
	check(state.tender==ship and Vector2(tank.destination.x,tank.destination.z).distance_to(c.lanes[2])<62.,"meeting point "+str(tank.destination))
	# A new hull arrives with full stores.
	c.stores[ship]=0
	c.relaunch(ship)
	check(c.load_of(ship)==c.STORES,"stores after a respawn")
	await redraw()
	g.show_map=true
	await redraw()
	g.show_map=false
	sections.append("water")

# Rules for messages from another computer.
func requests():
	var staff=g.ops.staff
	g.ops.issue(7)
	var units:={}
	for u in g.units:units[u.code]=u
	var saved=g.net
	g.net={"state":"idle","match_room":{"units":units,"red":true},"hosting":true,"players":[],"my_id":1}
	var chief:={"code":32,"team":0,"captain":true}
	var mine:float=staff.members(0)[0].code
	var good:=["action","part",3.,[mine],0.,[1.,1.,2.],false]
	staff.request(chief,good)
	check(staff.tasks.has(units[int(mine)]),"valid request")
	staff.tasks.clear()
	for bad in [[2,9.],[3,"x"],[3,[61.]],[3,[null]],[4,5.],[5,[]],[5,[1.,1.]],[5,[NAN,1.,2.]],[5,[1.,1.,7.]],[5,[9000.,1.,-1.]],[6,1.]]:
		var d:=good.duplicate(true)
		d[bad[0]]=bad[1]
		staff.request(chief,d)
		check(staff.tasks.is_empty(),"accepted request "+str(bad))
	staff.request({"code":33,"team":0,"captain":false},good)
	check(staff.tasks.is_empty(),"only captains command")
	# A red guest sees both columns mirrored.
	var c=g.ops.convoy
	c.receive(["sea",[1.,-.5,0.],[1.,0.,0.],[0.,1.,0.],[[float(units.keys()[5]),1.]]])
	check(c.owner==[-1,0,0] and c.hold==[-1.,.5,0.] and c.held[1],"mirrored sea control")
	for bad in [["sea"],["sea",[1.,1.],[0.,0.,0.],[0.,0.,0.],[]],["sea",[1.,1.,"a"],[0.,0.,0.],[0.,0.,0.],[]],["sea",[1.,1.,1.],[0.,0.,0.],[0.,0.,0.],5.]]:c.receive(bad)
	check(c.owner==[-1,0,0],"malformed sea message")
	g.net=saved
	sections.append("requests")

func run():
	seed(28)
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	plans()
	await deployment(7,8,7,[26,27,26,27,30,31,30],[23,24,23,24,28,29,28])
	g.open_menu()
	await deployment(7,7,8,[23,24,23,24,28,29,28],[26,27,26,27,30,31,30])
	g.open_menu()
	await deployment(9,9,10,[32,33,32,33,32,33,32],[34,35,34,35,34,35,34])
	g.open_menu()
	await deployment(0,2,1,[4,5,15,21,4,5,15,21,4,5,15,21],[2,3,6,17,2,3,6,17,2,3,6,17])
	g.open_menu()
	await orders()
	await chart()
	await water()
	requests()
	var last:WeakRef=weakref(g.ops)
	var chief:WeakRef=weakref(g.ops.staff)
	open(8,7,7,[26,27,26,27,30,31],[23,24,23,24,28,29],26)
	await process_frame
	check(last.get_ref()==null and chief.get_ref()==null,"a finished battle stays in memory")
	check(sections.size()==9,"a section stopped early: "+str(sections))
	print("COMMAND28 checks=",checks," failures=",failures," ",sections)
	g.queue_free()
	await create_timer(.3).timeout
	quit(1 if failures else 0)
