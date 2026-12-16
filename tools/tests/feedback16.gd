extends SceneTree
class Rig extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
var g
var u
var f

func _initialize():run.call_deferred()

func marker(p:Vector3,v:Vector3,own=true,ttl=0.):
	var obj=f.take()
	obj.position=p
	var b={"node":obj,"last":p,"origin":p,"vel":v,"age":ttl,"owner":u if own else g.units[4],"credited":own,"passed":false}
	g.missiles.append(b)
	return b

func probe(p:Vector3,kind:String):
	var n=f.marks._pool.size()
	marker(p+Vector3.UP*2.,Vector3.DOWN*22.)
	g.process_shells(.12)
	print(kind," > ",f.notice)
	assert(f.notice.begins_with(f.LABELS[kind]) and f.marks._pool.size()==n+1 and g.missiles.is_empty())

func run():
	g=Rig.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.checking=true
	g.east=true
	g.mission=3
	g.large=true
	g.prepare()
	g.mode="play"
	g.aim_camera(.1)
	u=g.hero
	f=g.flight
	var at=u.position+Vector3.UP*1.75
	for side in [-1.,1.]:
		var b=marker(at+Vector3(side*3.7,0.,-5.),Vector3.BACK*101.,false)
		var before=f.near_count
		g.process_shells(.03)
		assert(f.near_count==before)
		g.process_shells(.03)
		assert(f.near_count==before+1 and signf(f.side_pulse)==side)
		g.process_shells(.03)
		assert(f.near_count==before+1)
		b.age=3.
		g.process_shells(.03)
		g.advance_feedback(.4)
	assert(g.missiles.is_empty() and g.hits==0 and u.hp==u.max_hp)
	marker(at+Vector3.UP*46.,Vector3.UP*4.,true,3.)
	g.process_shells(.02)
	assert(f.notice==f.LABELS.air and f.marks._pool.is_empty() and f.spare.size()==1)
	print("PASS flyby left/right once, clean expiry, pooled tracer")
	var snow=g.field.pos(-31.,488.)
	probe(g.field.pos(-5.6,486.),"dirt")
	probe(snow,"snow")
	var before_ice=u.position
	u.position=g.field.pos(-29.,-27.)
	probe(g.field.pos(-29.,g.field.river_z(-29.)),"ice")
	u.position=before_ice
	var c=snow+Vector3.UP*7.
	g.sector_bounds.append(AABB(c-Vector3.ONE,Vector3.ONE*2.))
	g.sector_blocks.append([g.sector_bounds.back()])
	marker(c+Vector3.RIGHT*4.,Vector3.LEFT*100.)
	g.process_shells(.05)
	assert(f.notice.begins_with(f.LABELS.wall) and f.marks._pool.size()==4)
	g.sector_bounds.pop_back()
	g.sector_blocks.pop_back()
	var wreck=g.units[5]
	wreck.position=g.field.pos(0.,462.)
	wreck.yaw=PI
	wreck.ground(g.field,.02,true)
	wreck.die()
	marker(wreck.position+Vector3(0,1.2,5.),Vector3.FORWARD*99.)
	g.process_shells(.04)
	assert(f.notice.begins_with(f.LABELS.wreck) and g.hits==0 and g.missiles.is_empty())
	var p=at+Vector3.UP*50.
	for j in 7:marker(p+Vector3.RIGHT*j,Vector3.RIGHT*10.,false,3. if j%2==0 else 0.)
	g.process_shells(.03)
	assert(g.missiles.size()==3)
	for j in 3:assert(is_equal_approx(g.missiles[j].origin.x,p.x+j*2+1))
	g.process_shells(2.5)
	assert(g.missiles.is_empty() and f.spare.size()==7)
	print("PASS five materials, terrain and wall marks, mixed flight lifetimes")
	u.cooldown=2.
	g.simulation(.02,0.,0.,true,true,false)
	assert(f.click_pulse>0. and g.fired==0)
	for j in 18:g.simulation(.02,0.,0.,true,true,false)
	assert(f.click_pulse==0. and g.fired==0)
	for opt in 3:
		g.feedback_mode=opt
		g.hard=false
		assert(g.detail_reports()==(opt!=2))
		g.hard=true
		assert(g.detail_reports()==(opt==1))
	g.mode="settings"
	g.feedback_mode=0
	g.choose(5,-1)
	assert(g.feedback_mode==2)
	g.choose(5)
	assert(g.feedback_mode==0)
	g.prepare()
	assert(g.flight!=f and g.flight.remaining==0. and g.flight.marks._pool.is_empty())
	print("PASS held trigger, detailed and immersive settings, cleanup")
	g.shutdown()
