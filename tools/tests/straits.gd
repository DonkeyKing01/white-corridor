extends SceneTree
## Offline integration tests. Same entry point for a test PCK and the editor.
const F=preload("res://fleet.gd")
const Wire=preload("res://fleet_wire.gd")
const Rooms=preload("res://room_rosters.gd")
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass
var g
var failures:=0
var checks:=0
var finished:=0

func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<12:push_error(label)

func packets():
	for id in range(22,F.TOTAL+1):
		var data:=PackedFloat32Array()
		data.resize(Wire.HEADER+Wire.STRIDE*2)
		data[Wire.HEADER+12]=id
		var buf:=Wire.encode(data)
		buf.resize(Wire.size_for(2))
		var decoded:=Wire.decode(buf,2)
		if id==F.TOTAL:check(decoded.is_empty(),"invalid profile accepted")
		else:check(not decoded.is_empty() and decoded[Wire.HEADER+12]==id,"profile round trip")
	for side in [7,8]:
		for budget in 3:
			for i in 64:
				var team=F.roster(side,budget,i,F.pool(side)[i%3])
				check(Rooms.valid({"budget":budget},side,team) and F.spent(team)==F.FUNDS[budget],"budget or seat")
				check(not Rooms.valid({"budget":budget},15-side,team),"foreign team")

func inspect_field():
	var f=g.field
	for u in g.units:
		check(u.naval==(f.is_sea and f.wet(u.position.x,u.position.z)) and u.position.is_finite(),"invalid deployment")
	for start in f.hubs:
		for target in f.hubs:
			if start==target:continue
			var path:PackedVector3Array=g.path(f.pos(start.x,start.y),f.pos(target.x,target.y))
			check(not path.is_empty() and Vector2(path[-1].x,path[-1].z).distance_to(target)<4.,"route to "+str(target))
	for i in f.blocks.size():
		var b:AABB=f.blocks[i]
		for j in i:
			if b.intersects(f.blocks[j]):check(false,"overlap "+str(b)+" "+str(f.blocks[j]))
	if f.is_sea:
		check(not g.insertion.custom(g,g.sea.home(false)),"offshore insertion")
		# Escorts change the wading pace. Keep them away, joint27.gd covers both.
		for ship in g.units:
			if ship.naval:ship.position=Vector3(600.,0.,-300.)
		for id in F.TOTAL:
			if F.naval(id):continue
			var u=g.hero
			u.configure(id)
			g.redeploy(u,f.pos(195.,45.),0.)
			check(u.afloat and u.floats.visible,"missing flotation "+str(id))
			for i in 100:u.tick(.1,1.,0.,false,g)
			check(u.afloat and is_equal_approx(u.speed,u.max_speed*.56),"water speed "+str(id))
			g.redeploy(u,f.pos(f.home.x,f.home.y),0.)
			check(not u.afloat and not u.floats.visible and not u.wake.visible,"land recovery")
	finished+=1
	print("Field ",g.MAPS[g.arena]," grid routes 30, blocks ",f.blocks.size())

func run():
	seed(7158)
	packets()
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.deployment(false)
	check(g.own_side==7 and g.enemy_side==8 and g.arena==7,"initial choices")
	for side in [7,8]:
		if side==8:
			g.deployment(false)
			g.adjust_team("战区",1)
			g.adjust_team("我方阵营",1)
			g.adjust_team("对手阵营",-1)
		check(g.arena==side and g.own_side==side and g.enemy_side==15-side,"cycle factions")
		for id in F.pool(side):
			g.free_profile=id
			g.refresh_team()
			var model=g.hero.model
			check(model._profile==id and is_instance_valid(model._kit),"vehicle kit")
			for paint in F.PAINTS.size():
				g.paint=paint
				g.refresh_team()
				for mat in model._materials:check(mat.get_shader_parameter("paint_id")==paint,"paint")
		g.choose(0)
		inspect_field()
		g.open_menu()
		await process_frame
	check(finished==2,"a section stopped early")
	print("STRAITS checks=",checks," failures=",failures)
	g.queue_free()
	await create_timer(.3).timeout
	quit(1 if failures else 0)
