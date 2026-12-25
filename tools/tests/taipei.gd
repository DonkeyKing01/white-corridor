extends SceneTree
## Integration checks against the actual shell sweep, obstacles, pathfinder and mixer.
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

var g
var failures:=0
var checks:=0

func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<12:push_error(label)

func shot(start:Vector3,end:Vector3):
	var node=g.flight.take()
	g.flight.pose_tracer(node,start,Vector3.ZERO)
	g.missiles.append({"node":node,"last":start,"origin":start,"vel":(end-start)*10.,
		"age":0.,"owner":g.hero,"credited":true,"passed":false})
	g.process_shells(.1)
	check(g.missiles.is_empty(),"projectile not intercepted")

func verify_audio():
	var bank=g.sound
	for side in [7,8]:
		g.own_side=side
		g.enemy_side=15-side
		for won in [false,true]:
			g.mode="play"
			g.ops.draw=false
			g.finish_battle(won,"test")
			var expected:String="march" if (side==7)==won else "plum"
			var v=bank._ending
			var tune:bool=bank.has_anthem(7 if expected=="march" else 8)
			if not tune:expected="win" if won else "loss"
			check(v!=null and v.playing and v.stream==bank._samples.get(expected),"wrong music "+expected)
			if tune:check(v.stream is AudioStreamMP3 and not v.stream.loop and v.stream.get_length()>15.,"short victory")
			check(v.pitch_scale==1.,"pitch")
			bank.clear_pending()
			check(bank._ending==null,"replay")
	g.mode="play"
	g.ops.draw=true
	g.finish_battle(false,"test")
	check(bank._ending==null and g.mode=="draw","tie plays victory")
	bank.result("loss",2)
	check(bank._ending.stream==bank._samples.loss,"unrelated nation")
	bank.update(.2,0.,false,0.)
	bank.update(.2,0.,true,0.)
	await create_timer(.54).timeout
	check(bank._ending==null and not bank._voices.back().playing,"audio persisted on menu")

func run():
	seed(1236)
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.free_setup={"own":7,"enemy":8,"map":8,"profile":23}
	g.deployment(false)
	g.choose(0)
	var f=g.field
	var city=f.city
	check(city.sites.size()==22 and city.zones.size()==2,"building count")
	check(not g.insertion.custom(g,Vector2(-96,102)),"civic spawn")
	check(not g.insertion._inside(g,Vector2(96,-102),true),"station spawn")
	g.insertion.commit(g)
	g._enter_play()
	var before=f.blocks.duplicate()
	for s in [1.,-1.]:
		var a:Vector3=Vector3(0,2,102)*s
		a.y=2.
		var b:Vector3=a-Vector3.RIGHT*56.*s
		check(g.trace(a,b,g.hero)[3] in city.zones,"zone did not block shell")
		shot(a,b)
		check(g.grid.is_point_solid(Vector2i(-32,34)*int(s)),"zone walkable")
	check(city.snapshot().is_empty(),"zone damaged")
	var workshop=city.sites[0]
	var place=Vector3(-198,0,51)
	g.redeploy(g.hero,place,0.)
	var cell=Vector2i(-66,17)
	check(not g.grid.is_point_solid(cell),"lane initially obstructed")
	shot(Vector3(-188,2,74),Vector3(-188,2,51))
	check(workshop.state==city.RUIN and city.pending.size()==1,"deferred closure")
	city.settle(g)
	check(not g.grid.is_point_solid(cell),"occupied road blocked prematurely")
	g.redeploy(g.hero,Vector3(-192,0,87),0.)
	city.settle(g)
	check(workshop.state==city.CLOSED and city.pending.is_empty(),"closure not committed")
	check(g.grid.is_point_solid(cell) and g.block_contact(place+Vector3(0,1,14),place+Vector3.UP)!=null,"lane collision")
	var foe=g.units.filter(func(u):return u.enemy)[0]
	var friend=g.units.filter(func(u):return u.ally and not u.enemy)[0]
	g.redeploy(foe,Vector3(-291,0,255),0.)
	g.redeploy(friend,Vector3(-284,0,245),0.)
	var life:float=foe.hp
	shot(Vector3(-284,2,279),Vector3(-284,2,255))
	check(foe.hp<life and foe.hp>life-34.,"explosion damage")
	check(friend.hp==friend.max_hp and g.hero.hp==g.hero.max_hp,"splash friendly fire or range")
	var after:float=foe.hp
	city.hit(g,before[city.sites[1].block],{"owner":g.hero,"credited":true})
	check(foe.hp==after,"repeat explosion")
	g.friendly_fire=true
	g.redeploy(friend,Vector3(377,0,153),0.)
	g.redeploy(g.hero,Vector3(388,0,164),0.)
	g.redeploy(foe,Vector3(388,0,133),0.)
	var stock:float=foe.hp
	shot(Vector3(388,2,139),Vector3(388,2,153))
	check(friend.hp<friend.max_hp and g.hero.hp<g.hero.max_hp,"enabled friendly fire and self-damage")
	check(foe.hp==stock,"outside blast radius")
	g.friendly_fire=false
	g.redeploy(friend,Vector3(0,0,396),0.)
	g.redeploy(foe,Vector3(0,0,-440),0.)
	for site in city.sites:
		city.hit(g,before[site.block],{"owner":g.hero,"credited":true})
		check(site.state==(city.RUIN if site.fuel else city.CLOSED),"unexpected final state "+str(site.road))
	for i in f.blocks.size():
		for j in i:
			if f.blocks[i].intersects(f.blocks[j]):check(false,"debris overlap "+str(f.blocks[i])+" "+str(f.blocks[j]))
	for start in f.hubs:
		for target in f.hubs:
			if start==target:continue
			var line=g.path(f.pos(start.x,start.y),f.pos(target.x,target.y))
			check(not line.is_empty() and Vector2(line[-1].x,line[-1].z).distance_to(target)<4.,"blocked hub "+str(target))
	var data=city.snapshot()
	var destroyed=f.blocks.duplicate()
	check(data.size()==44,"room state missing")
	g.prepare(false)
	check(f.blocks==before and city.snapshot().is_empty() and not g.grid.is_point_solid(cell),"reset")
	city.apply(g,JSON.parse_string(JSON.stringify(data)),false)
	check(f.blocks==destroyed and g.grid.is_point_solid(cell),"room snapshot")
	city.apply(g,[0,1],true)
	check(city.sites[0].state==city.CLOSED,"stale duplicate")
	g.prepare(false)
	await verify_audio()
	print("TAIPEI checks=",checks," failures=",failures)
	g.queue_free()
	await create_timer(.3).timeout
	quit(1 if failures else 0)
