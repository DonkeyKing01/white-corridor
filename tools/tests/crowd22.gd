extends SceneTree
## Fixed 24-vehicle crowd. Compare all 4320 resolved positions per fixture by hash.
func _initialize():run.call_deferred()
func run():
	var g=preload("res://battle.gd").new()
	root.add_child(g)
	g.add_child(g.field)
	g.field.setup()
	g.limits=Vector2(480,620)
	g.nearby[Vector2i.ZERO]=[AABB(Vector3(1,-1,1),Vector3(4,5,4))]
	for id in 24:
		var u=g.Unit.new()
		u.profile=id%22
		u.hull_width=.68 if id==20 else (1.28 if id==19 else 1.)
		u.hull_length=.59 if id==20 else (1.36 if id==19 else 1.)
		u.yaw=sin(id*1.73)*3.
		u.alive=id%9!=1
		g.add_child(u)
		g.units.append(u)
	for width in [32.,8.,4.2]:
		for i in 24:g.units[i].position=Vector3(i%6-2,0,i/6-1)*width
		var samples=PackedVector3Array()
		var inputs=PackedVector3Array()
		for j in 180:
			for u in g.units:inputs.append(u.position+Vector3(cos(j*.32),0,sin(j*.47))*.72)
		samples.resize(inputs.size())
		var times=PackedInt64Array()
		for trial in 9:
			var start=Time.get_ticks_usec()
			var index=0
			for j in 180:
				for u in g.units:
					samples[index]=g.try_move(u,inputs[index])
					index+=1
			if trial>0:times.append(Time.get_ticks_usec()-start)
		times.sort()
		print("CROWD22 spacing=",width," us=",times[4]," min=",times[0]," hash=",hash(samples))
	for u in g.units:u.model.free()
	g.camera.free()
	g.sound.free()
	g.queue_free()
	await process_frame
	quit()
