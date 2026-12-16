extends SceneTree
# Check map spatial queries against the original exhaustive loop, then
# exercise the normal player selection, vehicle physics and platoon orders.
func _initialize():
	run.call_deferred()

func run():
	var g=load("res://main.tscn").instantiate()
	g.settings_file="user://qa_fleet20.cfg"
	root.add_child(g)
	g.checking=true
	g.hard=false
	g.set_process(false)
	g.chosen=0
	g.hero.configure(0)
	var seed_rng=RandomNumberGenerator.new()
	seed_rng.seed=19441226
	for map in [1,0]:
		g.mission=map
		g.choose(0)
		var tests=0
		for i in 1800:
			var a=Vector3(seed_rng.randf_range(-g.limits.x,g.limits.x),seed_rng.randf_range(-2.,8.),seed_rng.randf_range(-g.limits.y,g.limits.y))
			var b=a+Vector3.FORWARD.rotated(Vector3.UP,seed_rng.randf_range(0.,TAU))*seed_rng.randf_range(.1,430.)
			b.y=seed_rng.randf_range(-2.,8.)
			var closest=null
			for box in g.field.blocks:
				var contact=box.intersects_segment(a,b if closest==null else closest)
				if contact!=null:closest=contact
			var grouped=g.block_contact(a,b)
			assert((closest==null)==(grouped==null))
			assert((closest==null)==(g.block_contact(a,b,true)==null))
			if closest!=null:
				assert(closest.distance_to(grouped)<.002)
				tests+=1
		print("PASS ",g.MISSIONS[map]," groups ",g.sector_bounds.size()," blocks ",g.field.blocks.size()," contacts ",tests," / 1800")
		if map==1:g.open_menu()
	assert(g.units.size()==18)
	for u in g.units:
		assert(u.profile in [2,3] if u.enemy else u.profile==(0 if u==g.hero else 1))
		assert(is_equal_approx(u.max_speed*3.6,u.Fleet.SPEED[u.profile]))
	var hero=g.hero
	var response=[]
	for id in [0,1]:
		hero.configure(id)
		hero.position=g.field.pos(0.,510.)
		hero.yaw=0.
		hero.speed=0.
		for i in 180:
			hero.tick(1./30.,1.,0.,false,g)
			if i==29:response.append(hero.speed)
		print("ROAD ",hero.Fleet.NAME[id]," 1 second=",response[id]," m/s 6 seconds=",hero.speed*3.6," km/h")
		assert(absf(hero.speed*3.6-hero.Fleet.SPEED[id])<.01)
	assert(response[0]<response[1])
	g.ops.issue(7)
	var guard=g.ops.posted
	assert(guard and guard.order=="guard")
	g.ops.issue(3)
	assert(guard.order=="guard")
	g.ops.issue(1)
	assert(g.ops.posted==null and guard.order=="follow")
	g.ops.capture(0)
	assert(g.ops.posted!=null and g.ops.selected==2)
	g.ops.issue(1)
	g.hero.die()
	assert(g.ops.takeover() and g.hero.profile==1 and g.hero!=hero)
	g.open_menu()
	g.choose(g.choices().find("座车"))
	g.choose(0)
	assert(g.hero.profile==1 and g.units.size()==18)
	g.open_menu()
	g.hard=true
	g.choose(0)
	assert(g.units.size()==22)
	print("PASS FLEET road limits, inertia, order, auto post, recall, transfer and rosters")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.settings_file))
	g.loaded=false
	for p in g.sound.get_children():
		if p is AudioStreamPlayer:p.stop()
	g.queue_free()
	await create_timer(.4).timeout
	quit()
