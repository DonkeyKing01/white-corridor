extends SceneTree
var g
var errors=0
var trials=0
var u
var v
var z
func _initialize():run.call_deferred()
func check(ok,what):
	trials+=1
	if not ok:
		printerr("FAIL ",what)
		errors+=1

func lineup(speed,other=0.,angle=PI):
	u.restore_at(g.field.pos(0.,510.),0.,g.field)
	var gap=1.585*(u.hull_width+v.hull_width)+1.26*(u.hull_length+v.hull_length)
	v.restore_at(g.field.pos(0.,510.-gap-.08),angle,g.field)
	u.speed=speed
	v.speed=other
	g.time+=.42
	g.field.structures.contact_locks.clear()
func drive():
	g.try_move(u,u.position+Vector3.FORWARD*.12)
func shoot_at(s,kind):
	var c=s.box.get_center()
	var target=Vector3(c.x,s.box.position.y+4.1,c.z)
	u.restore_at(g.field.pos(c.x,s.box.end.z+16.),0.,g.field)
	g.round_kind=kind
	g.shoot(u,(target-u.model.gun.global_position).normalized())
	for i in 30:g.process_shells(1./60.)
func verify_map(m):
	var f=g.field
	var sites=f.structures
	var count=sites.sites.size()
	print("MAP ",m," count=",count," unbound=",sites.by_origin.size()," houses=",f.houses.size())
	check(count>10 and sites.by_origin.is_empty(),"bindings "+str(m))
	for s in sites.sites:
		check((s.node!=null or s.batch!=null) and s.hp==s.cap,"model "+str(m)+" "+s.kind+" "+str(s.box.get_center()))
		for box in s.boxes:check(sites.by_box.get(box,-1)==s.id and box in g.nearby_blocks(box.get_center()),"index before")
	var selected=-1
	var compound=false
	for s in sites.sites:
		if s.batch and selected==-1:selected=s.id
		if s.boxes.size()>1 and not compound:
			sites.damage(g,s.id,3000,s.box.get_center(),Vector3.UP,1,u)
			for b in s.boxes:check(not b in g.nearby_blocks(b.get_center()),"composite blocker")
			compound=true
	if m==6:check(compound,"bocage compound")
	if selected!=-1:
		var s=sites.sites[selected]
		var pose=s.pose
		var old=s.batch.get_instance_transform(s.slot)
		sites.damage(g,s.id,3000,s.box.get_center(),Vector3.UP,1,u)
		sites.advance(g,2.)
		check(not s.box in g.nearby_blocks(s.box.get_center()) and s.hp==0 and s.rubble!=null,"batched collapse")
		if DisplayServer.get_name()!="headless":check(not s.batch.get_instance_transform(s.slot).is_equal_approx(old),"hide")
		sites.reset(g)
		if DisplayServer.get_name()!="headless":check(s.batch.get_instance_transform(s.slot).is_equal_approx(pose),"restore")
		check(s.box in g.nearby_blocks(s.box.get_center()),"restore blocker")
func run():
	seed(260021)
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://impact-qa.cfg"
	g.checkpoint_file="user://impact-qa-cp.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.hangar.enter("garage")
	g.hangar.filter_pick(2,0)
	g.hangar.name_field.text="撞击测试"
	g.net.map_index=0
	g.hangar.act("solo")
	u=g.hero
	v=g.units[4]
	v.configure(22)
	var sites=g.field.structures
	check(u.profile==36 and v.enemy!=u.enemy,"Tiger II vs WZ-131")
	lineup(2.94)
	drive()
	check(u.hp==u.max_hp and v.hp==v.max_hp,"parking")
	lineup(8.,7.,0.)
	drive()
	check(u.hp==u.max_hp and v.hp==v.max_hp,"following")
	lineup(9.)
	drive()
	var delta1=u.max_hp-u.hp
	var delta2=v.max_hp-v.hp
	print("RAM ",u.profile," ",v.profile," losses ",delta1," ",delta2)
	check(delta1>0 and delta2/v.max_hp>delta1/u.max_hp,"relative mass")
	for i in 120:
		g.time+=.0167
		sites.advance(g,.0167)
		u.speed=9.
		drive()
	check(delta1==u.max_hp-u.hp and delta2==v.max_hp-v.hp,"contact latch")
	v.position.z-=7.
	sites.advance(g,.1)
	check(sites.contact_locks.is_empty(),"separate")
	lineup(9.,9.)
	drive()
	check(v.max_hp-v.hp>delta2*2.,"head-on closing speed")
	lineup(9.)
	sites.ram(g,u,v,Vector3.RIGHT,u.position)
	check(v.hp==v.max_hp,"glancing")
	lineup(-5.,0.,0.)
	v.position.z=1020.-v.position.z
	g.try_move(u,u.position+Vector3.BACK*.12)
	check(v.hp<v.max_hp,"reverse")
	lineup(9.)
	v.enemy=false
	g.friendly_fire=false
	drive()
	check(v.hp==v.max_hp and u.hp==u.max_hp,"friendlies immune")
	lineup(9.)
	g.friendly_fire=true
	drive()
	check(v.hp<v.max_hp,"friendly fire")
	v.enemy=true
	g.friendly_fire=false
	lineup(9.)
	v.hp=1.
	var kills=g.kills
	drive()
	check(not v.alive and g.kills==kills+1 and g.ops.respawns.has(v),"ram elimination")
	v.position=g.field.pos(55.,350.)
	verify_map(0)
	var options=[]
	for item in sites.sites:
		var point=item.box.get_center()
		if item.kind not in ["house","barn","farm","hut"] or not item.node:continue
		var a1=point+Vector3.BACK*(item.box.size.z*.5+.4)
		var open=true
		for offset in [-2.,0.,2.]:
			if g.block_contact(a1+Vector3.RIGHT*offset,a1+Vector3.RIGHT*offset+Vector3.BACK*45.)!=null:open=false
		if open:
			print("OPEN ",item.kind," ",point," ",item.id)
			if item.kind=="house":options.append(item)
	var s=options[0]
	var sibling=options[1]
	var b=s.box
	var c=b.get_center()
	var a=c+Vector3.BACK*5.
	var end=c+Vector3.FORWARD*5.
	var cell=Vector2i(roundi(c.x/3.),roundi(c.z/3.))
	check(g.grid.is_point_solid(cell) and g.block_contact(a,end)!=null,"intact LOS")
	for i in 50:g.trace(a,end,u)
	check(s.hp==s.cap,"passive aim")
	shoot_at(s,0)
	print("AP ",s.hp,"/",s.cap)
	check(s.hp<s.cap and s.hp>0 and sibling.hp==sibling.cap,"AP direct only")
	var saved=sites.snapshot()
	var partial=s.hp
	var wall_p=g.field.pos(c.x,b.end.z+1.42*u.hull_length+1.53*u.hull_width+.03)
	u.restore_at(wall_p,0.,g.field)
	u.speed=2.
	g.try_move(u,u.position+Vector3.FORWARD*.1)
	check(s.hp==partial and u.hp==u.max_hp,"slow wall")
	u.speed=u.max_speed
	g.try_move(u,u.position+Vector3.FORWARD*.15)
	print("HULL ",s.hp," recoil=",u.max_hp-u.hp," speed=",u.speed)
	check(s.hp==0 and u.hp<u.max_hp and u.speed>0.,"breach")
	check(g.block_contact(a,end)==null and not g.grid.is_point_solid(cell) and not b in g.nearby_blocks(c),"clear LOS and path")
	check(sites.fallen_at(c.x,c.z),"map")
	for i in 120:sites.advance(g,.0167)
	check(not s.node.visible and sites.moving.is_empty(),"settle")
	var rubble=sites.snapshot()
	sites.reset(g)
	check(s.hp==s.cap and s.node.visible and g.grid.is_point_solid(cell) and g.block_contact(a,end)!=null,"reset")
	sites.restore(g,saved)
	check(s.hp==partial and s.node.visible,"checkpoint partial")
	sites.reset(g)
	sites.restore(g,rubble)
	check(s.hp==0 and not s.node.visible and g.block_contact(a,end)==null,"checkpoint rubble")
	sites.reset(g)
	shoot_at(s,1)
	print("HE ",s.hp)
	check(s.hp==0,"HE direct")
	sites.reset(g)
	var blast=Vector3(c.x,b.position.y+3.,b.end.z+1.)
	sites.shell(g,{"owner":u,"kind":1,"vel":Vector3.DOWN},[blast,null,null,null,true])
	check(s.hp<s.cap and s.hp>0 and sibling.hp==sibling.cap,"HE near miss and falloff")
	sites.reset(g)
	for m in range(1,7):
		g.east=m==1
		g.select_field(true,m)
		verify_map(m)
		await process_frame
	g.east=false
	g.select_field(false)
	verify_map(-1)
	print("IMPACT260 checks ",trials," errors=",errors)
	g.shutdown()
