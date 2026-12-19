extends SceneTree
## Extended roster regression. No game settings are read or sockets opened.
## godot --headless --path game --script "$PWD/tools/tests/extended_fleet.gd"
const F=preload("res://fleet.gd")
const Unit=preload("res://unit.gd")
const Art=preload("res://atelier.gd")
const Change=preload("res://switch_tank.gd")
const Contact=preload("res://contact.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error("EXTENDED_FLEET "+label)

func _initialize():run.call_deferred()

func formations():
	var all_ids=[]
	check(F.SIDES.size()==7 and F.EXTENDED_SIDES.size()==9,"separate sets of sides")
	check(F.GUEST==22 and F.CODE.size()==57 and F.Catalog.ROWS.size()==35,"stable code range")
	for table in [F.MASS,F.NAME,F.POWER,F.GUARD,F.HIT,F.CYCLE,F.SPEED,F.HP,F.TURN,F.START,F.PARTS,F.DAMAGE_RESPONSE,F.SOUND,F.IMPULSE,F.SETTLE,F.CREW,F.COST,F.NOTE]:
		check(table.size()==57,"profile table length")
	for nation in F.EXTENDED_SIDES.size():
		var options=F.pool(nation,true)
		check(not options.is_empty(),"empty side %s"%nation)
		if nation<F.SIDES.size():
			check(options.slice(0,F.pool(nation).size())==F.pool(nation),"preserve campaign pool")
			for v in F.pool(nation):check(v<22,"legacy pool")
		for id in options:
			all_ids.append(id)
			check(F.COST[id]>=100 and F.COST[id]%25==0 and F.COST[id]<=400,"cost %s"%id)
			check(F.HP[id] in range(40,270) and F.BASE_DAMAGE*F.HIT[id]<=135.,"damage scale %s"%id)
			check(F.CYCLE[id]>=1. and F.CYCLE[id]<12. and F.GUARD[id]>.5,"combat scale %s"%id)
			if id>=F.GUEST:
				var row=F.Catalog.get_row(id)
				check(row.nation==["美系","德系","苏系","英系","日系","意系","法系","中系","瑞典系"][nation],"side %s"%id)
				check(F.Catalog.filter_ids(row.role).has(id),"filter %s"%id)
			for limit in F.FUNDS.size():
				var seed_value=id*17+limit
				var lineup=F.roster(nation,limit,seed_value,id,true)
				check(lineup[0]==id and lineup.size()<=F.MAX_TEAM and F.spent(lineup)<=F.FUNDS[limit],"lineup %s"%id)
				check(lineup==F.roster(nation,limit,seed_value,id,true),"determinism")
				for pick in lineup:check(pick in options,"roster membership")
	all_ids.sort()
	check(all_ids==range(57),"every profile belongs to one nation")
	check(F.CODE[17]!=F.CODE[35] and F.CODE[19]!=F.CODE[42],"alternate builds")
	check(F.roster(8,0,0,-1,true)==[49,49],"single-model pool")

func casts(u,id):
	var found=0
	var tracks=0
	var upper=0
	for ray in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
		var count=0
		for level in [.51,.78,.98,1.16,u.model.turret.position.y+.26]:
			var center=u.position+Vector3.UP*level
			var hit=u.surface(center+ray*10.,center-ray*10.)
			if hit==null:continue
			count+=1
			check(hit[0].is_finite() and hit[1].is_normalized() and hit[1].dot(ray)>=-.001,"surface %s"%id)
			check(hit[2] in [0,1,2] and hit[3] in range(5),"classified %s"%id)
			var grade=Contact.grade(hit[1],-ray,hit[2],120.,F.POWER[id],F.GUARD[id],hit[3])
			check(grade in range(4),"grade %s"%id)
			u.model.mark_contact(hit[0],hit[1],hit[2],grade)
			if hit[2]==2:tracks+=1
			if hit[2]==1:upper+=1
		if count>0:found+=1
	check(found==4,"body from each side %s"%id)
	if id>=F.GUEST:
		check(tracks>0,"visible running gear %s"%id)
		check(upper>0,"upper assembly %s"%id)
		check(u.shape.fine.size()==2 and u.model._parts[0].mesh==Art.build(id)[0],"shared mesh %s"%id)

func run():
	formations()
	var u=Unit.new()
	root.add_child(u)
	u.make(Vector3.ZERO,0.,false,32,0)
	var g={"net":{"state":"idle"},"hero":u,"hard":false}
	var swap=Change.new()
	u.hp=u.max_hp*.6
	u.set_part(0,u.part_cap(0)*.25)
	u.set_part(2,0.)
	var recovery=u.recover_left[2]
	for id in range(1,58):
		var k=id%57
		swap.sync_profile(g,u,k)
		check(u.profile==k and u.model._profile==k and u.shape==Unit.contact_cache[k],"profile %s"%k)
		check(u.fixed==(k in F.FIXED) and u.max_speed>0. and u.response>0.,"vehicle control %s"%k)
		check(is_equal_approx(u.hp/u.max_hp,.6) and u.wear[0]==2 and u.wear[2]==3 and u.recover_left[2]==recovery,"crew hold %s"%k)
		check(u.model.muzzle.global_position.is_finite() and u.model.muzzle.global_position.z<-1.,"gun vector %s"%k)
		check(u.model._parts.size()==3 and u.model._parts[2].mesh.get_surface_count()>0,"three surfaces %s"%k)
		u.model.set_paint(id%5)
		u.model.set_climate(id%7)
		u.model.animate_drive(.2,-.25,.016)
		casts(u,k)
		u.aim(Vector3(40,1.55,-40),.25)
		check(is_finite(u.deviation) and (not u.fixed or absf(u.model.gun.rotation.y)<=F.ARC+.001),"gun arc %s"%k)
	check(Art.cache.size()==35 and Unit.contact_cache.size()==57,"cached all models and contacts")
	u.free()
	Unit.contact_cache.clear()
	Art.cache.clear()
	print("EXTENDED_FLEET 57 vehicles, 9 nations, 3 budgets, checks=",checks," failures=",failures)
	quit(1 if failures else 0)
