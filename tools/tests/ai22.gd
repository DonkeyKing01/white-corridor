extends SceneTree
## Same script may run against either project with --headless --path ... --script
## <absolute path>/ai22.gd -- [ground|relay|orders|live]. No profile or GUI code.
const SEED=442211
const DT=.05
const REPS=5
const Skirmish=preload("res://skirmish.gd")
var game
var failed=false

class Probe:
	var field
	var samples:=0
	func h(x:float,z:float)->float:
		samples+=1
		return field.h(x,z)

# Count property reads separately so instrumentation cannot bias timings.
class Occupant:
	var position_reads:=0
	var alive_reads:=0
	var enemy:=false
	var stagger:=0.
	var danger_left:=0.
	var position:Vector3:
		get:
			position_reads+=1
			return Vector3.ZERO
	var alive:bool:
		get:
			alive_reads+=1
			return true

class Formation:
	var units=[]
	var hero
	var hostile_count:=0
	var time:=0.

func probes():
	var op=Skirmish.new()
	var team=Formation.new()
	op.g=team
	op.locations=game.ops.locations.duplicate()
	op.owner=[1,1,-1,-1]
	op.control=[8.,8.,-8.,-8.]
	op._random.seed=SEED
	for i in 24:
		var u=Occupant.new()
		u.enemy=i>=12
		team.units.append(u)
		if i==0:team.hero=u
		else:
			var crew=Skirmish.Crew.new()
			crew.orders_at=INF
			crew.job=i%4
			op._crews[u]=crew
	op._control(DT)
	op._service(DT)
	var reads:=0
	for u in team.units:
		reads+=u.position_reads
		u.alive_reads=0
	op._choose(team.units[1],false)
	var checks:=0
	for u in team.units:checks+=u.alive_reads
	check(team.hostile_count==12 and op.occupied==[0,0,0,0],"Probe formation")
	print("AI22 probes relay_position_reads=",reads," teammate_checks_per_order=",checks)

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	if not ok:
		failed=true
		push_error(label)

func prepare():
	seed(SEED)
	game.large=true
	game.skirmish=true
	game.manual_enabled=true
	game.manual_unlimited=true
	game.manual_own.assign([19,17,2,6,3,2,17,3,6,2,17,2])
	game.manual_enemy.assign([21,4,15,5,21,4,5,4,4,15,4,5])
	game.own_side=1
	game.enemy_side=2
	game.arena=4
	game.roster_seed=SEED
	game.time_limit=180
	game.prepare(false)
	game.mode="play"
	game.aim_camera(.1)
	check(game.units.size()==24,"24 live units required")

func report(label:String,times:Array,work:int,digest:int):
	times.sort()
	print("AI22 ",label," work=",work," median_us=",times[REPS/2]," sample_us=",times," digest=",digest)

func ground():
	var p=Probe.new()
	p.field=game.field
	var calls=0
	var times=[]
	var digest=0
	var initial=[]
	for u in game.units:initial.append([u.position,u.yaw])
	# A deterministic parking / turning / moving / parking cycle. Springs and
	# lean still evolve on stationary ticks. The counter wraps the real field.
	for run_id in REPS+1:
		var field=game.field if run_id else p
		for i in 24:
			var u=game.units[i]
			u.position=initial[i][0]
			u.yaw=initial[i][1]
			u.rotation=Vector3(0,u.yaw,0)
			u.recoil=0.
			u.recoil_age=9.
			u.model.gun.position=u.model.gun_home
			u.nod=.02
			u.roll=.004
			u.ground(field,DT,true)
		p.samples=0
		var transforms=[]
		var t=Time.get_ticks_usec()
		for frame in 600:
			for i in 24:
				var u=game.units[i]
				var phase=(frame+i*7)%120
				if phase<24:u.position.x+=.2
				elif phase<36:u.yaw+=.03
				if phase==56:
					u.nod=.011
					u.kick()
				u.ground(field,DT)
				if frame%29==0:transforms.append(u.transform)
		var elapsed=Time.get_ticks_usec()-t
		if not run_id:calls=p.samples
		if run_id:times.append(elapsed)
		if run_id:check(digest==hash(transforms),"Repeatable suspension")
		digest=hash(transforms)
	report("ground",times,600*24,digest)
	print("AI22 ground height calls=",calls)

func relay():
	var op=game.ops
	var times=[]
	var digest=0
	# Four circles include neutral, contested and both owned states, plus
	# units at the exact radius. Move the formation every few frames.
	for run_id in REPS+1:
		op.owner.fill(0)
		op.control.fill(0.)
		op.owned.fill(false)
		op.contested.fill(false)
		op.supply_site=-1
		op.supply_time=0.
		var states=[]
		var t=Time.get_ticks_usec()
		for frame in 2400:
			if frame%240==0:
				game.ammo=7
				for i in 24:
					var u=game.units[i]
					var index=(i%2+frame/240+(2 if u.enemy else 0))%4
					u.position=op.locations[index]+Vector3.RIGHT*([0.,40.,40.01,63.,112.,145.][(i/2+frame/240)%6])
					if i%11==0:u.position=op.locations[(frame/240)%4]
					u.hp=u.max_hp*.75
					u.stagger=.25 if i%9==1 else 0.
					if u!=game.hero:
						var crew=op._crews[u]
						crew.wait=0.
						crew.dock=-1
						crew.orders_at=INF
			op._control(DT)
			op._service(DT)
			if frame%47==0:
				states.append(hash([op.owner,op.occupied,op.contested,op.control,op.supply_site,op.supply_time,game.ammo,game.hero.hp]))
				for u in op._crews:
					var crew=op._crews[u]
					states.append(hash([crew.dock,crew.wait,u.hp]))
		var elapsed=Time.get_ticks_usec()-t
		if run_id:times.append(elapsed)
		if run_id:check(digest==hash(states),"Repeatable capture and supply")
		digest=hash(states)
	report("relay",times,2400,digest)

func orders():
	var op=game.ops
	var times=[]
	var digest=0
	var units=op._crews.keys()
	for run_id in REPS+1:
		for i in units.size():
			units[i].alive=true
			op._crews[units[i]].job=i%4
		op._random.seed=SEED
		op.owner=[1,-1,0,0]
		op.contested=[false,false,true,false]
		var choices=PackedInt32Array()
		var t=Time.get_ticks_usec()
		for k in 12000:
			var u=units[k%units.size()]
			if k%37==0:
				op._crews[u].job=(k%5)-1
				u.alive=k%3!=0
			choices.append(op._choose(u,k%7==0))
		var elapsed=Time.get_ticks_usec()-t
		if run_id:times.append(elapsed)
		if run_id:check(digest==hash(choices),"Repeatable orders")
		digest=hash(choices)
	report("orders",times,12000,digest)

func live():
	var frames=[]
	var states=[]
	var alive=0
	for i in 1800:
		var t=Time.get_ticks_usec()
		game.simulation(DT,0.,0.,true,false,false)
		frames.append(Time.get_ticks_usec()-t)
		if i%20==0:
			var op=game.ops
			states.append(hash([op.owner,op.control,op.score,op.contested,op.supply_site]))
			for u in game.units:
				states.append(hash([u.profile,u.alive,u.position,u.yaw,u.hp,u.order,u.destination,u.attack_count]))
				if u.alive:alive+=1
			await process_frame
	frames.sort()
	check(game.units.size()==24 and alive>0 and game.mode=="play","Live match regression")
	print("AI22 24x90s frames=",frames.size()," p50_us=",frames[900]," p95_us=",frames[1710]," p99_us=",frames[1782]," max_us=",frames.back()," total_us=",frames.reduce(func(a,b):return a+b,0)," score=",game.ops.score," live=",alive," digest=",hash(states))

func run():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	var requested=OS.get_cmdline_user_args()
	game=load("res://battle.gd").new()
	root.add_child(game)
	game.build_world()
	for key in ["ground","relay","orders","live","probes"]:
		if not requested.is_empty() and key not in requested:continue
		prepare()
		await process_frame
		match key:
			"ground":ground()
			"relay":relay()
			"orders":orders()
			"live":await live()
			"probes":probes()
	for player in game.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	game.queue_free()
	await create_timer(.28).timeout
	quit(1 if failed else 0)
