extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	seed(19441226)
	var g=load("res://battle.gd").new()
	root.add_child(g)
	g.add_child(g.field)
	g.field.add_child(g.field.sun)
	g.field.add_child(g.field.fences)
	g.field.add_child(g.field.weather)
	g.add_child(g.camera)
	g.add_child(g.sound)
	g.large=true
	g.hard="hard" in OS.get_cmdline_user_args()
	g.mode="play"
	g.prepare()
	seed(19441226)
	g.ops.issue(3)
	print("Valley loaded: ",g.units.size()," vehicles, ",g.field.blocks.size()," obstacles")
	var elapsed:=0
	for j in 8:
		var start:=Time.get_ticks_usec()
		for i in 200:
			g.simulation(.05,0.,0.,true,false,false)
		elapsed+=Time.get_ticks_usec()-start
		var positions=[]
		for u in g.units:
			if u.ally:positions.append([u.code,Vector2(u.position.x,u.position.z).round(),u.attack_count,roundi(u.hp)])
		print(roundi(g.time),"s / ",positions," AI kills=",g.ops.friendly_kills," ammo=",g.ammo)
		await process_frame
	print("Mean simulation ms: ",elapsed/1600000.)
	assert(g.fired==0)
	assert(g.ammo>=(28 if g.hard else 38))
	assert(g.ops.friendly_kills>0)
	if not g.hard:
		assert(g.ops.owned[0])
	g.queue_free()
	await process_frame
	await create_timer(.18).timeout
	quit()
