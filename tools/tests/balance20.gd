extends SceneTree
## Headless coverage for authored game stats, independent per-unit state and role parity.
const F=preload("res://fleet.gd")
const C=preload("res://contact.gd")
const B=preload("res://battle.gd")
var g
var failures=0
var comparisons=0

func _initialize():
	run.call_deferred()

func check(ok:bool,rule:String):
	if not ok:
		if failures<8:push_error(rule)
		failures+=1

func matrix():
	var grazes=[0,0,0,0]
	var total=0
	for src in F.CODE.size():
		for dst in F.CODE.size():
			for region in 3:
				for band in 101:
					var v=Vector3(sqrt(maxf(0.,1.-pow(band*.01,2))),-band*.01,0.)
					var last=0
					for side in 4:
						var grade=C.grade(Vector3.UP,v,region,124.,F.POWER[src],F.GUARD[dst],side)
						if grade==0:grazes[side]+=1
						check(grade>=last and (side!=2 or grade==last),"direction ordering")
						if band<=24:check(grade==0,"grazing contact")
						if band>=39:check(grade>0,"normal contact")
						last=grade
						total+=1
	check(grazes[0]>grazes[1] and grazes[1]==grazes[2] and grazes[1]>grazes[3],"asymmetric glance bands")
	print("MATRIX ",total," evaluations | glances by side ",grazes)

func pools(u):
	for id in F.CODE.size():
		u.configure(id)
		check(u.hp==F.HP[id] and u.max_hp==u.hp and is_equal_approx(u.max_speed*3.6,F.SPEED[id]),"selection "+str(id))
		for i in 4:
			u.ready_gear()
			var cap=u.part_cap(i)
			check(u.part_hp[i]==cap and u.wear[i]==0,"fresh")
			u.part_hit(i,cap*.25)
			check(u.wear[i]==1 and u.part_hp[i]==cap*.75,"light")
			u.part_hit(i,cap*.25)
			check(u.wear[i]==2,"major")
			u.part_hit(i,cap)
			check(u.wear[i]==3 and u.part_hp[i]==0.,"failed")
			for k in 4:
				if k!=i:check(u.wear[k]==0 and u.part_hp[k]==u.part_cap(k),"isolated")
			u.cooldown=2.
			var fired=g.fired
			var pos=u.position
			var yaw=u.yaw
			var gun=u.model.gun.rotation
			var upper=u.model.turret.rotation
			if i==1:
				u.aim(u.position+Vector3(100,9,-100),.3)
				check(u.model.gun.rotation==gun and u.model.turret.rotation==upper,"locked upper "+str(id))
			u.tick(.1,1.,1.,false,g)
			if i==0:
				check(u.cooldown==2.,"reload paused")
				u.cooldown=0.
				g.fire_player()
				check(g.fired==fired,"ready lock")
			if i>=2:check(u.position==pos and u.yaw==yaw and u.speed==0. and u.turn==0.,"track immobilization")
			for j in 120:u.tick(.1,0.,0.,true,g)
			u.part_hit(i,10.)
			check(u.wear[i]==3 and u.part_hp[i]==0. and u.failed(),"failure persists after time and repeated hits")
			u.service_gear()
			check(u.wear[i]==3 and u.part_hp[i]==0.,"station cannot restore a failure")
			u.repair_gear(0)
			check(u.wear[i]==3 and u.part_hp[i]==0.,"no kit no repair")
			u.repair_gear(1)
			check(u.wear[i]==0 and not u.failed(),"kit restores function")
		u.hp=1.
		u.heal(.43)
		check(is_equal_approx(u.hp,1.+.43*u.max_hp),"proportional repair")
		u.restore_at(g.field.pos(0.,155.),0.,g.field)
		check(u.hp==u.max_hp and u.wear==[0,0,0,0] and not u.failed(),"pooled return")
	print("PARTS ",F.CODE.size()," profiles x 4 pools | thresholds, lockouts, repair, return")

func resolve(src,u,side:int,cosine:float):
	# Isolate loss from overkill clipping and alarms.
	u.hp=500.
	u.ready_gear()
	var point=u.position+Vector3.UP
	var normal=Vector3.UP
	var motion=Vector3(sqrt(1.-cosine*cosine),-cosine,0.)
	g.impact(u,src,point,[point,normal,0,side],motion,70.)
	return [500.-u.hp,u.part_hp[0],u.wear[0]]

func parity():
	var player=g.hero
	var enemy=g.units[1]
	var friend=g.units[2]
	friend.ally=true
	friend.enemy=false
	g.camera.position=Vector3(0,0,-500)
	for id in F.CODE.size():
		player.configure(id)
		enemy.configure(id)
		friend.configure(id)
		for side in 4:
			for cosine in [.22,.30,.55,1.]:
				g.hard=false
				g.large=false
				g.skirmish=false
				var loss=resolve(player,enemy,side,cosine)
				check(g.report.loss==roundi(loss[0]),"report vs actual loss")
				if cosine==.22:check(g.report.grade==0 and loss==[0.,enemy.part_cap(0),0],"zero damage glance")
				check(resolve(enemy,player,side,cosine)==loss,"classic AI")
				g.large=true
				g.hard=true
				check(resolve(friend,enemy,side,cosine)==loss,"allied AI")
				g.skirmish=true
				check(resolve(enemy,friend,side,cosine)==loss,"opponent AI")
				check(resolve(player,enemy,side,cosine)==loss,"player free play")
				comparisons+=4
	print("PARITY ",comparisons," actual impact comparisons across roles and modes")

func run():
	seed(200040)
	matrix()
	g=B.new()
	root.add_child(g)
	g.build_world()
	g.prepare()
	g.mode="play"
	pools(g.hero)
	parity()
	await create_timer(.16).timeout
	for p in g.sound.get_children():
		if p is AudioStreamPlayer:p.stop()
	g.Unit.contact_cache.clear()
	g.queue_free()
	await create_timer(.3).timeout
	print("BALANCE20 failures=",failures)
	quit(1 if failures else 0)
