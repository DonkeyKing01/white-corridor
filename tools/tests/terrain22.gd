extends SceneTree
## Replay a loop through more than 8192 distinct navigation locations.
## Bin exact per-pass timing and check the returned heights against the real terrain.
const Battle=preload("res://battle.gd")
func _initialize():run.call_deferred()
func run():
	var g=Battle.new()
	root.add_child(g)
	g.add_child(g.field)
	g.field.setup()
	g.add_child(g.camera)
	g.add_child(g.sound)
	g.mode="deploy"
	g.large=true
	for world in [6,1,5]:
		g.arena=world
		g.east=world==1
		g.prepare(true)
		await process_frame
		var segments=[]
		var visited={}
		for j in range(-155,155,3):
			var start=Vector3(-312,0,j*3.)
			var end=Vector3(312,0,j*3.)
			var route:PackedVector3Array=g.path(start,end)
			for p in route:
				if p!=g.field.pos(p.x,p.z):push_error("Elevation mismatch")
				visited[p]=true
			if not route.is_empty():segments.append([start,end,route])
		var times=PackedInt64Array()
		var clears=0
		var total=0
		for k in 10:
			for segment in segments:
				var size=g.nav_heights.size()
				var t=Time.get_ticks_usec()
				var path=g.path(segment[0],segment[1])
				var us=Time.get_ticks_usec()-t
				if path!=segment[2]:
					push_error("Replay mismatch")
					quit(2)
					return
				if g.nav_heights.size()<size:clears+=1
				times.append(us)
				total+=us
		times.sort()
		print("TERRAIN22 ",world," visited=",visited.size()," queries=",times.size()," reset=",clears," mean_us=",total/times.size()," median=",times[times.size()/2]," p95=",times[times.size()*95/100]," max=",times[-1])
	g.Unit.contact_cache.clear()
	g.queue_free()
	await process_frame
	quit()
