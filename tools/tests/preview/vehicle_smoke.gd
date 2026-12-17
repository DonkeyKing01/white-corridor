extends SceneTree
var failures=0
func check(ok,case):
	if not ok:
		printerr("FAIL ",case)
		failures+=1
func _initialize():
	work.call_deferred()
func work():
	var g=load("res://main.tscn").instantiate()
	g.settings_file="user://wc-qa.cfg"
	g.checkpoint_file="user://wc-qa-check.cfg"
	root.add_child(g)
	g.set_process_input(false)
	g.set_process(false)
	var h=g.hangar
	var n=g.net
	var c=g.FleetData.Catalog
	g.choose(g.choices().find("车辆库"))
	check(g.mode=="garage","showroom menu")
	var seen=[]
	var cts={}
	for cls in range(5):
		h.act("role"+str(cls))
		check(h.rows.size()==7,"seven")
		for id in h.rows:
			seen.append(id)
			var d=c.get_row(id)
			h.act("pick"+str(id))
			h.update(.01)
			check(g.hero.profile==id and g.hero.max_hp==d.hp,d.name+" seat")
			var tune=g.FleetData.DRIVE[cls]
			check(is_equal_approx(g.hero.max_speed*3.6,snappedf(d.speed*tune.pace,.1)),d.name+" speed")
			check(absf(g.hero.reverse_speed*3.6-minf(tune.reverse,g.hero.max_speed*3.6*.43))<.051,d.name+" reverse")
			check(absf(rad_to_deg(g.hero.hull_yaw_rate)-d.turn*tune.yaw)<.006,d.name+" hull turn")
			check(is_equal_approx(g.hero.moving_turn,tune.moving),d.name+" moving turn")
			check(absf(g.FleetData.TURN[id]*.82*180/PI-d.turn)<.001,d.name+" turn")
			check(is_equal_approx(g.FleetData.CYCLE[id],d.cycle),d.name+" time")
			check(g.hero.model._parts[0].mesh.get_surface_count()>0,d.name+" mesh")
			check(g.hero.model.turret.mesh.get_surface_count()>0,d.name+" upper")
			cts[d.nation]=true
		for i in range(c.NATIONS.size()):
			var v=c.filter_ids(cls,i)
			for id in v:check(c.get_row(id).role==cls and (i==0 or c.get_row(id).nation==c.NATIONS[i]),"filter")
	check(seen.size()==35 and cts.size()==8,"counts")
	print("35 vehicles and 8 lines checked")
	h.enter("connect")
	h.name_field.text=" "
	h.act("loop")
	check(not n.online and n.state=="idle","empty")
	check(not n.good_name("a  ") and not n.good_name("word/") and n.good_name("山河_A12"),"names")
	check(n.tail_ip("100.64.1.2") and n.tail_ip("100.127.255.254") and not n.tail_ip("100.128.1.2") and not n.tail_ip("1.2.3.4"),"Tailscale address scope")
	check(n.accept_name("测试玩家"),"name")
	check(not n.join("8.8.8.8"),"blocked off-network")
	h.act("back")
	for id in seen:
		g.hangar.enter("garage")
		h.preview(id)
		n.map_index=int((id-22)/5)
		h.act("solo")
		check(g.hero.profile==id and n.state=="solo","start")
		check(g.units.size()==8,"AI")
		for u in g.units:check(u.profile>=22,"lineup")
		for i in range(17):g.simulation(.04,1.,.5,false,i==2,false)
		check(g.hero.position.is_finite(),"position")
		if (id-22)%5==0:
			print("Arena ",n.map_index," driving ",id," at ",g.hero.position)
			g.time=g.time_limit
			g.simulation(.04,0.,0.,true,false,false)
			check(g.mode in ["loss","draw","win"],"end")
		g.open_menu()
		check(g.mode=="menu" and not n.garage_mode,"menu")
		await process_frame
	print("SOLO QA 35/35 7 maps failures=",failures)
	g.shutdown()
