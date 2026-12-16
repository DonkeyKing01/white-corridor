extends SceneTree
## Headless route regression. Uses the real terrain and wreck footprint.
const Battle=preload("res://battle.gd")
var g
var failures:=0

func _initialize():
	run.call_deferred()

func check(ok:bool, message:String):
	if not ok:
		failures+=1
		push_error(message)

func sample(origin:Vector3,target:Vector3,label:String) -> Vector3:
	var timings:=PackedInt64Array()
	var route:PackedVector3Array
	for i in 13:
		var start:=Time.get_ticks_usec()
		route=g.path(origin,target)
		timings.append(Time.get_ticks_usec()-start)
	timings.sort()
	print("NAV24 ",g.arena," ",label," median_us=",timings[6]," max_us=",timings[-1])
	if route.is_empty():
		check(false,"Missing route: "+label)
		return Vector3.INF
	for i in route.size():
		var cell:=Vector2i(roundi(route[i].x/3.),roundi(route[i].z/3.))
		check(not g.grid.is_point_solid(cell),"Route crosses obstacle")
		if i>0:
			var previous:=Vector2i(roundi(route[i-1].x/3.),roundi(route[i-1].z/3.))
			check(previous.distance_squared_to(cell)<=2,"Discontinuous route")
			check(not g.grid.is_point_solid(Vector2i(previous.x,cell.y)) and not g.grid.is_point_solid(Vector2i(cell.x,previous.y)),"Diagonal crosses obstacle")
	return route[-1]

func test_enclosure():
	# A second wreck can seal more than one walkable cell at a time.
	var origin:=Vector2i(0,137)
	for x in range(-1,3):
		for y in range(-1,3):
			var cell:=origin+Vector2i(x,y)
			check(not g.grid.is_point_solid(cell),"Fixture needs clear ground")
			if x in [0,1] and y in [0,1] or (x==0 and y==2):continue
			g.grid.set_point_solid(cell)
			g.wreck_cells.append(cell)
	g._find_nav_pockets(0)
	var goal:Vector3=g.field.pos(0.,411.)
	check(g.open_cell(goal)==origin,"Pocket still has an exit")
	g.grid.set_point_solid(origin+Vector2i(0,2))
	g.wreck_cells.append(origin+Vector2i(0,2))
	g._find_nav_pockets(g.wreck_cells.size()-1)
	check(g._nav_pockets.size()==4,"Only the four enclosed cells should be excluded")
	var inside:Vector3=g.field.pos(3.,414.)
	check(sample(inside,goal,"connected_inside").is_equal_approx(goal),"Occupants inside a pocket retain local routes")
	check(not g._nav_pockets.has(g.open_cell(goal)),"An outside route must approach from outside")
	g.prepare(true)
	check(g._nav_pockets.is_empty(),"Stale enclosure after restart")

func run():
	seed(19450118)
	g=Battle.new()
	root.add_child(g)
	g.add_child(g.field)
	g.field.setup()
	g.add_child(g.camera)
	g.add_child(g.sound)
	g.mode="deploy"
	for setup in [[0,-39.,531.,-39.,525.,0.],[1,-138.,210.,-142.5,207.,90.],[-1,-72.,-30.,-76.5,-27.,90.]]:
		g.arena=setup[0]
		g.mode="deploy" if g.arena>=0 else "menu"
		g.large=g.arena>=0
		g.east=g.arena==1
		g.prepare(true)
		await process_frame
		var a:Vector3=g.field.pos(0.,510. if g.large else 163.)
		var b:Vector3=g.field.pos(setup[1],setup[2])
		var goal:Vector2i=g.open_cell(b)
		check(sample(a,b,"before").is_equal_approx(b),"Fixture target is obstructed")
		var u=g.spawn(g.field.pos(setup[3],setup[4]),deg_to_rad(setup[5]),true,77,1,2)
		var start:=Time.get_ticks_usec()
		g.wreck_obstacle(u)
		print("NAV24 ",g.arena," update_us=",Time.get_ticks_usec()-start)
		check(not g.grid.is_point_solid(goal),"Expected a walkable but sealed cell")
		check(g.open_cell(b)!=goal,"Spawn cell must be reachable after wreck")
		var last:=sample(a,b,"sealed")
		check(last.distance_to(b)<9. and not last.is_equal_approx(b),"Expected a reachable nearby tile")
		check(sample(b,b,"inside").is_equal_approx(b),"An occupant inside a pocket must stay inside")
		g.prepare(true)
		check(g.open_cell(b)==goal and g.wreck_cells.is_empty(),"Reset must restore the original destination")
		check(sample(a,b,"restored").is_equal_approx(b),"Route blocked after reset")
		if g.arena==0:test_enclosure()
		await process_frame
	g.Unit.contact_cache.clear()
	g.free()
	preload("res://effects.gd")._grain=null
	preload("res://ground_marks.gd")._art.clear()
	preload("res://village.gd").masonry=null
	print("NAV24 failures=",failures)
	quit(1 if failures else 0)
