extends SceneTree
var errors=0
var g

func _initialize():
	run.call_deferred()

func check(ok,label):
	if not ok:
		errors+=1
		push_error(label)

func run():
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://check24damage.cfg"
	g.checkpoint_file="user://check24damage_cp.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.hangar.enter("garage")
	g.hangar.filter_pick(2,0)
	g.hangar.name_field.text="测试_24"
	g.hangar.act("solo")
	var a=g.hero
	var b=g.units[4]
	b.configure(36)
	b.position=g.field.pos(0.,461.)
	b.yaw=PI-.32
	b.ground(g.field,.05,true)
	b.model.turret.rotation.y=.19
	var from=a.model.gun.global_position
	var to=b.position+Vector3.UP*2.38
	var q=b.surface(from,to)
	check(q!=null,"triangle query")
	if q:
		var card=g.Contact.contest(a,b,q,to-from,0)
		var success=0
		var total=0
		var before=b.hp
		seed(90857)
		for j in 9000:
			if g.Contact.roll(card):total+=1
		check(absf(total/90.-card.chance)<1.9,"host odds")
		for j in 36:
			b.hp=before
			g.impact(b,a,q[0],q,to-from,49.,true)
			check(g.report.armor==card.armor and g.report.chance==card.chance,"same card")
			if g.report.grade==3:
				check(before-b.hp==a.sheet.ap[1],"AP loss")
				success+=1
			else:check(b.hp==before,"denied AP")
			if b in g.hot_units:g.hot_units.erase(b)
			b.clear_alarm()
			b.condition.reset()
			b.ready_gear()
		check(success>1 and success<35,"mixed outcomes")
		print("Host outcome check ",success,"/36   sample ",total/90.," expected ",card.chance)
		var he={"owner":a,"credited":true,"vel":to-from}
		var primary=0
		var residual=0
		for j in 80:
			b.hp=before
			g.burst_round(he,q[0],b,q)
			var diff=before-b.hp
			if diff==a.sheet.he[1]:primary+=1
			elif diff==roundf(.32*a.sheet.he[1]):residual+=1
			if b in g.hot_units:g.hot_units.erase(b)
			b.clear_alarm()
			b.condition.reset()
			b.ready_gear()
		check(primary+residual==80 and primary>0 and residual>0,"HE loss")
		print("HE full ",primary," reduced ",residual)
	b.condition.afflict(g,b,a,true,4)
	b.hp=1.
	b.condition.advance(g,b,1.)
	check(not b.alive and b.condition.fire==0.,"fire KO")
	var c=a.condition
	c.afflict(g,a,b,false,0)
	check(a.grip_scale()<1.,"driver")
	c.afflict(g,a,b,false,1)
	check(a.cycle_scale()>1.,"loader")
	c.afflict(g,a,b,false,2)
	check(a.effective_scout()<a.scout_range,"commander")
	c.afflict(g,a,b,false,3)
	check(a.aim_seconds()>a.sheet.aim,"gunner")
	c.afflict(g,a,b,false,4)
	c.afflict(g,a,b,false,5)
	g.use_kit(0)
	check(c.injured==0 and c.rack and c.fire>0.,"isolated medicine")
	g.use_kit(1)
	check(not c.rack and c.fire>0.,"isolated parts")
	g.use_kit(2)
	check(c.fire<=0.,"isolated extinguisher")
	g.redeploy(a,a.position,0.)
	check(c.timers==[40.,45.,55.] and not c.rack,"respawn retains timers")
	print("DAMAGE24 errors=",errors)
	g.shutdown()
