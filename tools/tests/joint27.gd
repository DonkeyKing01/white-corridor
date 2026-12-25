extends SceneTree
## Ship and tank rules on the straits, and the surveyed Sudzha field.
const F=preload("res://fleet.gd")
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass
var g
var failures:=0
var checks:=0
# The release engine ends a failing function without a word, so count the ends.
var finished:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<25:push_error("JOINT27 "+label)

func open(own:int,foe:int,map:int,home:Array,away:Array,seat:int):
	g.free_setup={"own":own,"enemy":foe,"map":map,"manual":true,"unlimited":true,"home":home,"away":away,"seconds":300}
	g.deployment(false)
	g.free_profile=seat
	g.refresh_team()
	g.choose(0)
	check(g.mode=="insertion","insertion screen "+str(map))
	g.insertion.commit(g)
	g._enter_play()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func straits():
	open(7,8,7,[29,28,23,24],[31,30,26,27],29)
	var sea=g.sea
	check(sea!=null and g.hero.naval,"player commands a ship")
	for u in g.units:check(u.naval==g.field.wet(u.position.x,u.position.z),"start surface %d"%u.profile)
	check(g.field.inverted and g.ops.BASE.y<0. and g.ops.NAMES[0]=="澳头","China starts on the mainland")
	for foe in [false,true]:
		check(sea.berths[int(foe)].size()>=12,"berths")
		for site in g.ops.SITES:
			var port:Vector2=sea.home(foe)
			var path=sea.path(Vector3(port.x,0,port.y),g.field.pos(site.x,site.y),foe)
			check(path.size()>1,"sea route")
			for p in path:
				check(g.field.sand(p.x,p.z)<0.,"route aground "+str(p))
				check(Vector2(p.x,p.z).distance_to(sea.home(not foe))>sea.GUARD,"route through the nets "+str(p))
	# A ship never takes an island, and a hull never climbs a beach.
	var ship=g.hero
	ship.position=Vector3(200,0,-120)
	ship.yaw=0.
	for i in 400:ship.tick(.05,1.,0.,false,g)
	check(g.field.wet(ship.position.x,ship.position.z),"ship stopped by the shore")
	var beach:float=g.field.sand(ship.position.x,ship.position.z)
	check(beach<-3. and beach>-26. and ship.position.z<-150.,"ship did not reach the beach "+str(ship.position))
	check(1 not in g.ops.owner,"ship captured an island")
	# The nets turn a hostile ship away.
	var net:Vector2=sea.home(true)
	ship.position=Vector3(net.x,0,net.y-sea.GUARD-60.)
	ship.yaw=PI
	ship.speed=8.
	for i in 300:ship.tick(.05,1.,0.,false,g)
	check(Vector2(ship.position.x,ship.position.z).distance_to(net)>sea.GUARD-1.5,"ship inside the enemy anchorage")
	# Escort.
	var tank=g.units.filter(func(u):return not u.naval and not u.enemy)[0]
	for u in g.units:
		if u.naval and not u.enemy and u!=ship:u.position=Vector3(600,0,-300)
	for near in [false,true]:
		g.redeploy(tank,g.field.pos(190,40),0.)
		ship.position=Vector3(240,0,0) if near else Vector3(600,0,-300)
		tank.link_check=0.
		for i in 120:tank.tick(.05,1.,0.,false,g)
		check(tank.afloat and tank.escorted==near,"escort state "+str(near))
		check(absf(tank.speed/tank.max_speed-(.80 if near else .56)*.83)<.02 or absf(tank.speed/tank.max_speed-(.80 if near else .56))<.02,"wading pace %.2f"%(tank.speed/tank.max_speed))
	# Fire support.
	var fires=g.ops.fires
	var foe=g.units.filter(func(u):return u.enemy and not u.naval)[0]
	var spot:Vector2=g.ops.SITES[2]
	g.redeploy(foe,g.field.pos(spot.x,spot.y),0.)
	ship.position=Vector3(-250,0,60)
	var hp=foe.hp
	check(fires.kind()==0 and fires.call_in(ship,foe.position,true)=="","naval mission accepted")
	for i in 200:
		fires.advance(.05,true)
		if not foe.alive:break
	check(foe.hp<hp or not foe.alive,"naval shells had no effect")
	check(fires.wait(ship)>0. or g.units.any(func(u):return u.naval and not u.enemy and fires.ready.get(u,0.)<=0.),"battery timer")
	for u in g.units:
		if u.naval and not u.enemy:u.alive=false
	check(fires.refusal(tank,foe.position)!="","support without ships")
	finished+=1
	g.open_menu()

func sudzha():
	open(9,10,9,[33,32,33,32],[34,35,34,35],33)
	var f=g.field
	check(g.arena_loaded==9 and f.site_names.size()==4,"field")
	for a in f.hubs:
		for b in f.hubs:
			if a==b:continue
			var path:PackedVector3Array=g.path(f.pos(a.x,a.y),f.pos(b.x,b.y))
			check(not path.is_empty() and Vector2(path[-1].x,path[-1].z).distance_to(b)<4.,"road to "+str(b))
			for p in path:check(f.bank(p.x,p.z)>0. or f._deck(p.x,p.z)!=null,"route through deep water "+str(p))
	# Every deck is continuous, level across, and joins dry land.
	for d in f._decks:
		var last:=INF
		for i in range(-20,21):
			var q:Vector2=d[0]+d[1]*d[2]*i/20.*1.12
			var y:float=f.h(q.x,q.y)
			check(y>.5,"deck under water at "+str(q))
			if last<INF:check(absf(y-last)<1.2,"step on bridge %.2f at %s"%[y-last,q])
			last=y
	# A tank driven at a river stops on the bank, from any side.
	var rng:=RandomNumberGenerator.new()
	rng.seed=27
	var tried:=0
	for i in 4000:
		var q:=Vector2(rng.randf_range(-640,640),rng.randf_range(-800,800))
		var gap:float=f.bank(q.x,q.y)
		if gap<5. or gap>12. or f._deck(q.x,q.y,20.)!=null or g.nearby_blocks(f.pos(q.x,q.y)).size()>0:continue
		var u=g.hero
		g.redeploy(u,f.pos(q.x,q.y),rng.randf()*TAU)
		for k in 100:u.tick(.05,1.,0.,false,g)
		check(f.bank(u.position.x,u.position.z)>.6 or f._deck(u.position.x,u.position.z,8.)!=null,"tank in the river at "+str(u.position))
		tried+=1
		if tried==60:break
	check(tried==60,"river samples")
	# Allied nations side by side, then apart.
	var a=g.hero
	var b=g.units.filter(func(u):return not u.enemy and u.profile==32)[0]
	g.redeploy(a,f.pos(-300,640),0.)
	g.redeploy(b,f.pos(-280,650),0.)
	check(g.partnered(a),"joint column")
	g.redeploy(b,f.pos(210,335),0.)
	for u in g.units:
		if u!=a and not u.enemy:u.position=f.pos(210,335)
	check(not g.partnered(a),"joint column at a distance")
	# Drones: a hit in the open, a miss through smoke.
	var foe=g.units.filter(func(u):return u.enemy)[0]
	var fires=g.ops.fires
	var harm:=[]
	for smoked in [false,true]:
		g.redeploy(foe,f.pos(-300,380),0.)
		fires.ready.clear()
		g.clouds.clear()
		if smoked:g.screen(foe,0.)
		if smoked:for c in g.clouds:c.pos=foe.position
		check(fires.call_in(a,foe.position,true)=="","drone accepted")
		var hp=foe.hp
		for i in 200:fires.advance(.05,true)
		harm.append(hp-foe.hp)
	check(harm[0]>10. and harm[1]<harm[0]*.5,"smoke against drones "+str(harm))
	check(fires.refusal(a,foe.position)!="" ,"drone timer")
	finished+=1
	print("Sudzha blocks ",f.blocks.size()," bridges ",f._decks.size()," drone ",harm)

func rosters():
	for side in [7,8]:
		check(F.pool(side,7).any(func(id):return F.naval(id)) and not F.pool(side).any(func(id):return F.naval(id)),"ships only at sea")
	for side in [9,10]:
		var pool=F.pool(side)
		check(pool.size()==2,"two tanks per alliance")
		for n in 200:
			for budget in 3:check(F.roster(side,budget,n).all(func(id):return id in pool),"alliance draft")

func run():
	seed(27)
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	rosters()
	straits()
	await process_frame
	sudzha()
	check(finished==2,"a section stopped early")
	print("JOINT27 checks=",checks," failures=",failures)
	g.queue_free()
	await create_timer(.3).timeout
	quit(1 if failures else 0)
