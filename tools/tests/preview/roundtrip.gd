extends SceneTree
var g
var n
var who
var st
var exit_time=0
var start_time=0
var initial
var initial_yaw=0.
var tracked=false
var expired=false
var held=false
var old=""
var moved=false
var result=false
var seen_ap=false
var seen_he=false
var pressed=false
var states=0
var kits=0
var radio_ids=[]
var acoustic_trace=""
var wall_stage=0
var saw_partial=false
var saw_open=false
var saw_ram=false
var saw_loss=false
var ram_started=false
func _initialize():
	run.call_deferred()
func tap(p):
	var e=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	g._input(e)
	e.pressed=false
	g._input(e)
func key(k,on):
	var e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=on
	Input.parse_input_event(e)
func run():
	who=OS.get_cmdline_user_args()[0]
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://qa_user_"+who+".cfg"
	root.add_child(g)
	n=g.net
	g.crew_volume=80
	g.crew_captions=true
	g.sound.crew.configure(80,true)
	g.sound.crew.spoken.connect(func(line):radio_ids.append(line))
	n.shot_presented.connect(func(profile,kind):
		if profile==29 and kind==0:seen_ap=true
		if profile==43 and kind==1:seen_he=true
	)
	g.focused=true
	g.hangar.enter("connect")
	g.hangar.name_field.text="青石_01" if who=="host" else "旅人B9"
	st=Time.get_ticks_msec()
	if who=="host":
		g.hangar.act("loop")
		print("LIVE HOST READY")
	else:
		g.hangar.ip_field.text=n.LOOP
		g.hangar.act("join")
	while Time.get_ticks_msec()-st<53000:
		await process_frame
		if g.mode!=old:
			print("UI ",who," ",g.mode," ",n.state," ",n.members.size()," ",n.notice)
			old=g.mode
		if n.state=="room":
			if who!="host" and not held:
				held=true
				g.hangar.act("garage")
				g.hangar.act("role3")
				g.hangar.act("pick43")
				g.hangar.act("equip")
				await create_timer(.25).timeout
				g.hangar.act("ready")
			if who=="host" and n.members.size()==2 and n.ready_to_start():
				g.hangar.act("ready")
		if n.state=="play":
			if start_time==0:
				start_time=Time.get_ticks_msec()
				initial=g.hero.position
				print("active ",g.hero.profile," ",initial)
				initial_yaw=g.hero.yaw
				key(KEY_S,true)
				key(KEY_D if who=="host" else KEY_A,true)
			var delta=Time.get_ticks_msec()-start_time
			var deck=g.sound.crew
			var trace=deck.current+str(deck.pending.map(func(m):return m.id))
			if trace!=acoustic_trace:
				print("INTERCOM TRACE ",delta," / ",snappedf(deck.clock,.01)," ",trace)
				acoustic_trace=trace
			if not pressed and delta>750:
				pressed=true
				if who!="host":
					var e=InputEventKey.new()
					e.keycode=KEY_B
					e.pressed=true
					g._input(e)
				g.aim_el=-.065
				g.pressed_for=.31
			# Separate normal firing from the subsequent emergency.
			if who=="host" and delta>3250 and states==0:
				var remote=n.drivers.keys()[0]
				# Two brief contacts out of normal sight range, one for each side.
				g.hero.spot_left=2.2
				remote.spot_left=2.2
				remote.part_hit(3,1000.)
				remote.condition.afflict(g,remote,g.hero,true,0)
				remote.condition.afflict(g,remote,g.hero,true,4)
				remote.condition.afflict(g,remote,g.hero,true,5)
				states=1
			if who!="host" and g.hero.condition.mask()==17 and g.hero.condition.fire>0. and g.hero.wear[3]==3 and states==0:
				states=1
				for k in 3:g.use_kit(k)
				print("INJURY replicated, requesting three kits")
			if states==1:
				var unit=n.drivers.keys()[0] if who=="host" else g.hero
				if unit.condition.timers.min()>0. and unit.condition.mask()==0 and unit.condition.fire==0 and unit.wear[3]==0:
					states=2
					print("KIT PASS ",who," ",unit.condition.timers)
			var opponent=n.drivers.keys()[0] if who=="host" else g.units[0]
			if opponent.enemy and opponent.spotted>0. and opponent.spotted<=2.21 and not opponent.observed and g.ui.mini_contact(opponent):
				tracked=true
			if tracked and not opponent.revealed and opponent.spotted==0. and not g.ui.mini_contact(opponent):expired=true
			if not moved and delta>2300:
				key(KEY_S,false)
				key(KEY_D if who=="host" else KEY_A,false)
				var delta_pos=(g.hero.position-initial).rotated(Vector3.UP,-initial_yaw)
				print("Reverse ",who," local ",delta_pos)
				if delta_pos.z<=0. or delta_pos.x*(1. if who=="host" else -1.)<=0.:print("FAIL reverse")
				key(KEY_TAB,true)
				print("delta ",g.hero.position.distance_to(initial)," elapsed ",g.time)
				moved=true
				if g.hero.position.distance_to(initial)<.03:print("FAIL controls")
			if delta>2700 and g.show_map:key(KEY_TAB,false)
			# Stage two impacts away from the spawn area, while normal traffic
			# and both seats' control/crew scripts are still active.
			var sites=g.field.structures
			var s=sites.sites[13]
			var point=s.box.get_center()
			if who=="host" and delta>4310 and wall_stage==0:
				sites.damage(g,13,120,point,Vector3.BACK,sites.Cause.AP,g.hero)
				wall_stage=1
			if s.hp==s.cap-120 and g.block_contact(point+Vector3.BACK*6.,point-Vector3.BACK*6.)!=null:saw_partial=true
			if who=="host" and delta>5550 and wall_stage==1:
				sites.damage(g,13,900,point,Vector3.BACK,sites.Cause.HE,g.hero)
				wall_stage=2
			if s.hp==0 and not s.box in g.nearby_blocks(point) and g.block_contact(point+Vector3.BACK*5.,point-Vector3.BACK*5.)==null:
				var pos=g.field.pos(point.x,point.z)
				saw_open=g.try_move(g.hero,pos).distance_to(pos)<.001 and not g.grid.is_point_solid(Vector2i(roundi(point.x/3.),roundi(point.z/3.)))
			if who=="host" and delta>6950 and not ram_started:
				ram_started=true
				var other=n.drivers.keys()[0]
				var a=g.hero
				var b=other
				a.speed=7.
				b.speed=0.
				sites.ram(g,a,b,-a.forward(),a.position+Vector3.UP)
			if g.feedback.contains("撞击") and g.feedback.contains("自身"):saw_ram=true
			if delta>7000 and g.hero.hp<g.hero.max_hp:saw_loss=true
			if delta>9050 and who=="host" and not result:
				result=true
				print("Host saw both shots ",seen_ap," ",seen_he)
				if not seen_ap or not seen_he:print("FAIL AP/HE transport")
				g.time=g.time_limit
		if n.state=="result":
			if exit_time==0:
				exit_time=Time.get_ticks_msec()
				print("IMPACT ",who," partial=",saw_partial," open=",saw_open," ram=",saw_ram," hp=",saw_loss)
				if not saw_partial or not saw_open or not saw_ram or not saw_loss:print("FAIL destruction or ram replication")
				print("INTERCOM ",who," ",radio_ids)
				if ("fire" if who=="host" else "hefire") not in radio_ids:print("FAIL local gun voice ",who)
				if who!="host":
					for msg in ["burn","out","repair","medic"]:
						if msg not in radio_ids:print("FAIL kit voice ",msg)
				print("SIGHT ",who," tracked ",tracked," expired ",expired)
				if not tracked or not expired:print("FAIL spot transport")
				if states!=2:print("FAIL damaged crew, fire or kit transport ",who,states)
				print("SHOT TEST ",who," AP=",seen_ap," HE=",seen_he," ammo=",g.ammo," fired=",g.fired," selection=",g.round_kind)
				if not seen_ap or not seen_he or g.fired!=1 or g.ammo!=29 or g.round_kind!=(0 if who=="host" else 1):print("FAIL player state")
			if Time.get_ticks_msec()-exit_time>1500:
				g.choose(0)
				print("PASS result return ",g.mode," net ",n.state)
				break
	if g.mode!="garage":print("FAIL final state ",g.mode)
	g.shutdown()
