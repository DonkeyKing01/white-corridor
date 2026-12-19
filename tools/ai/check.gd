extends SceneTree
## Godot --headless --path game --script <absolute path to tools/ai/check.gd>
## Flat test field, production pathfinder, vehicles, terrain probes and sight tests.

class Flat extends "res://field.gd":
	func h(_x:float,_z:float)->float: return 0.
	func lane_distance(_x,_z): return 1.
	func stamp(_p,_b): pass
	func crush(_p): return false

class FX extends RefCounted:
	func puff(_p,_exhaust=false): pass

class Sim extends "res://battle.gd":
	var shots := []
	var path_calls := 0
	var ai = preload("res://platoon_ai.gd").new()
	func setup():
		field.sun.free()
		field.weather.free()
		field.fences.free()
		field.free()
		field = Flat.new()
		add_child(field)
		field.add_child(field.sun)
		field.add_child(field.weather)
		field.add_child(field.fences)
		add_child(camera)
		add_child(sound)
		fx = FX.new()
		large = true
		valley_loaded = true
		index_world()
		hero = spawn(Vector3.ZERO,0.,false,32,-1)
	func npc(n:int,x:float,z:float,cmd:String):
		var foe := n>35
		var v=spawn(Vector3(x,0,z),PI if foe else 0.,foe,n,1)
		v.ally = not foe
		v.order = cmd
		v.destination = v.position
		v.patrol = v.position
		return v
	func shoot(u,_dir,_kind:int=RoundKind.AP):
		assert(u.target!=null and u.target.enemy!=u.enemy)
		shots.append([u.code,u.target.code,time])
	func path(a,b):
		path_calls+=1
		return super.path(a,b)
	func run(seconds:float):
		for i in roundi(seconds*30.):
			time += 1./30.
			var previous=path_calls
			for u in units:
				if u!=hero:
					ai.step(self,u,1./30.)
			assert(path_calls-previous<=2)

func _new():
	var g = Sim.new()
	root.add_child(g)
	g.setup()
	return g

func _initialize():
	call_deferred("_test")

func _test():
	seed(19441226)
	var g = _new()
	var ally = g.npc(33,-9.,68.,"follow")
	var wing = g.npc(34,8.,72.,"follow")
	var rear = g.npc(35,1.,85.,"follow")
	g.run(14.)
	for u in [ally,wing,rear]:
		var err = u.position.distance_to(g.ai._formation(g,u))
		print("Formation ",u.code," pos=",u.position," error=",err)
		assert(err<8.)
	g.field.blocks.append(AABB(Vector3(-10,-1,-53),Vector3(20,8,21)))
	g.index_world()
	for u in [ally,wing,rear]:
		u.order="push"
		u.destination=Vector3(0.,0.,-93.)
		u.next_move=0.
	g.run(24.)
	for u in [ally,wing,rear]:
		print("Push ",u.code," pos=",u.position," goal=",u.goal)
		assert(u.position.distance_to(u.destination)<20.)
		u.order="guard"
		u.destination=Vector3(-48.,0.,-102.)
		u.route.clear()
		u.next_move=0.
		u.think_timer=0.
		u.back_out=1.2
		u.hit_hold=4.
	g.run(.2)
	assert(ally.back_out<=0. and wing.back_out<=0. and rear.back_out<=0.)
	g.run(21.)
	for u in [ally,wing,rear]:
		print("Guard ",u.code," pos=",u.position)
		assert(u.position.distance_to(u.destination)<22.)
	g.free()
	g = _new()
	var scout = g.npc(55,0.,-193.,"guard")
	var hunter = g.npc(56,0.,-228.,"hunter")
	g.run(1.2)
	assert(not scout.line and not hunter.line)
	scout.position.z=-122.
	scout.destination=scout.position
	g.run(1.5)
	assert(scout.target==g.hero and scout.watching)
	assert(hunter.signal_time>0. and hunter.target==null)
	assert(hunter.last_known.distance_to(g.hero.position)<1.)
	g.clouds.append({"pos":Vector3(0.,1.,-72.)})
	g.run(8.)
	assert(not scout.engaged and not hunter.engaged and g.shots.is_empty())
	g.clouds.clear()
	g.run(7.)
	assert(not g.shots.is_empty())
	print("Contact and smoke interlock ",g.shots)
	g.free()
	g=_new()
	ally=g.npc(33,-15.,2.,"focus")
	var near=g.npc(41,20.,-54.,"guard")
	var far=g.npc(42,-32.,-118.,"guard")
	g.priority_target=far
	g.run(4.)
	assert(ally.target==far and near.spotted>0. and far.spotted>0.)
	print("Focus and spotting ",g.shots)
	assert(ally.attack_count>0)
	far.die()
	g.run(.8)
	assert(ally.order=="follow" and ally.target==near)
	g.free()
	g=_new()
	var patrol=g.npc(49,310.,260.,"patrol")
	patrol.destination=Vector3(310.,0.,202.)
	var changes:=0
	for i in 45:
		var was=patrol.destination
		g.run(1.)
		if patrol.destination!=was: changes+=1
	print("Patrol ",patrol.position," endpoint changes=",changes)
	assert(changes>=2)
	for i in 3:
		g.npc(33+i,-14.+14.*i,15.,"follow")
	for i in 17:
		var defender=g.npc(60+i,-330.+i*40.,-336.+i%3*40.,"guard")
		if i%4==0:
			defender.order="push"
			defender.destination=Vector3(-50.+i*8.,0.,-10.)
	var start:=Time.get_ticks_usec()
	g.run(15.)
	var elapsed:=Time.get_ticks_usec()-start
	var idle:=0
	for u in g.units:
		if not u.active: idle+=1
	print(g.units.size()," vehicles, ",idle," sleeping, ",elapsed/450000.," ms/tick averaged over 450 steps")
	assert(idle>=9)
	g.free()
	print("AI checks passed")
	quit()
