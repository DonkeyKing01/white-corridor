extends SceneTree
## One test process per player. Simulation clocks use real elapsed time.
class NoisySession extends "res://friends.gd":
	var missed_deploy:=false
	var planned={}
	var dropped_packets=0
	var next_probe:=0
	var rtts:=[]
	var link_ms:=[]
	var snap_gaps:=[]
	var last_snap:=0
	var shell_kinds:={}
	var suppress_inputs_until:=0
	func _client_port()->int:
		# Connect once. Creating a direct client before the relay socket
		# can leave a half-open ENet handshake occupying a server slot.
		return int(OS.get_environment("WC_TEST_PORT")) if OS.has_environment("WC_TEST_PORT") else PORT
	func _host_packet(id:int,d:Array):
		if d[0]=="qa_rtt":
			send(id,d)
			return
		super._host_packet(id,d)
	func _guest_packet(d:Array):
		if not missed_deploy and nick=="QA_1" and d[0]=="deploy" and state=="loading" and OS.get_cmdline_user_args().has("miss_deploy"):
			missed_deploy=true
			print("MISS_DEPLOY QA_1")
			return
		if d[0]=="qa_rtt":
			rtts.append(Time.get_ticks_msec()-int(d[1]))
			return
		if d[0]=="go" and state=="deploying" and nick=="QA_5" and OS.get_cmdline_user_args().has("late"):
			print("DELAY deployment 2200 ms")
			OS.delay_msec(2200)
		# Validate actual client projectile construction, not just receipt
		# of a packet. The initial trigger can arrive after selection changes.
		var fired=state=="battle" and d.size()==7 and d[0]=="event" and d[1]=="fired"
		var before=g.missiles.size() if fired else 0
		super._guest_packet(d)
		if fired and g.missiles.size()>before:
			var shot=g.missiles.back()
			var code=shot.owner.code
			if not shell_kinds.has(code):shell_kinds[code]=[]
			shell_kinds[code].append(shot.kind)
	func sample(now:int):
		var before=match_room.last_seq if match_room and not hosting else -1
		poll()
		if state!="battle" or hosting:
			last_snap=0
			return
		if match_room.last_seq!=before:
			if last_snap>0:snap_gaps.append(now-last_snap)
			last_snap=now
		if now>=next_probe:
			if has_method("latency_ms"):link_ms.append(call("latency_ms",1))
			send(1,["qa_rtt",now])
			next_probe=now+750
	func packet(id:int,bytes:PackedByteArray,fast:bool):
		if fast and Time.get_ticks_msec()<suppress_inputs_until:
			dropped_packets+=1
			return
		if fast and OS.get_cmdline_user_args().has("loss"):
			planned[id]=planned.get(id,0)+1
			if planned[id]%10==0:
				dropped_packets+=1
				return
		super.packet(id,bytes,fast)

class Fixture extends "res://main.gd":
	func _init():
		var prefix="user://qa-friend-%d-"%OS.get_process_id()
		settings_file=prefix+"field.cfg"
		checkpoint_file=prefix+"checkpoint.cfg"
		net=NoisySession.new()
		net.prefs=prefix+"room.cfg"
	func _notification(_what):pass
	func simulation(dt,gas,steer,brake,trigger,repair,emergency=false):
		super.simulation(dt,gas,steer,brake,trigger,repair,emergency)
		if OS.get_cmdline_user_args().has("pulse"):
			# Override after collisions and before network serialization.
			hero.position=field.pos(-28.,465.-7.*time)
			hero.yaw=0.
			hero.turn=0.
			hero.speed=7.

var g
var errors=0
var role=0
var total=0
var length=0
var recovered=false
var observed=false
var smoke_seen=false
var moved=false
var start=Vector3.ZERO
var fired_once=false
var pause_ok=false
var took_over=false
var dropped=false
var fresh=0
var respawned=false
var saw_dead=false
var jitter=false
var packed_army=false
var breach=false
var struck=false
var ram_seen=false
var half_seen=false
var ruin_seen=false
var offline_damage=false
var restored_sites=false
var breached=false
# Two outlying houses in the winter forest. Use the map key rather than
# assuming that a particular building always has the same insertion index.
const WALL=Vector2(278.,305.)
const RESERVE=Vector2(292.,301.)
var ordered=false
var swapped=false
var deployed=false
var choose_at:=0
var expected_swap:=-1
var formations=[[3,6,19,17,17],[5,4,21,15,15,15,15]]
var blackout=0
var hits_seen=false
var measured=false
var pulse=false
var taps:=0
var hold_until:=0
var ack_samples:=[]
var motion_error:=[]
var last_command:=0
var prev_fired:=0
var prev_z:=0.
var current_slot:=-1
var rounds:=false
var round_history:=[]
var he_sent:=false
var lobby_ack_file:=""

# Gate each process on an actual arrival in the lobby. Starting on a timer
# can put a slow-loading guest on the wrong side, particularly across WSL.
func signal_lobby():
	if lobby_ack_file.is_empty():return
	var marker=FileAccess.open(lobby_ack_file,FileAccess.WRITE)
	check(marker!=null,"open lobby marker")
	if marker:
		marker.store_line(str(role))
		marker.close()
	lobby_ack_file=""

func assigned_slot(index:int)->int:
	var slot=floori(index/2.)
	# The red captain trades with an AI after their first death. Keep the
	# donor free even with four humans on the team (KV-2, 212A or Type 94).
	if index%2==1 and slot>=(1 if packed_army else 2):slot+=1
	return slot

# An isolated bench: a constant-speed reference target, 140 ms short taps,
# and an uplink burst loss covering every other tap. Never used in a match.
func probe(n,m,now,dt,round_start):
	var t=now-round_start
	if role==0:
		var slot=floori((g.time-.45)/2.)
		if slot!=current_slot:
			current_slot=slot
			for pilot in m.seats.values():pilot.tank.cooldown=0.
		n.advance(dt,0.,0.,false,false,false,false)
		if rounds:
			var pilot=m.seats[61]
			if pilot.fired>round_history.size():
				round_history.append(pilot.last_shot_kind)
				check(pilot.last_shot_kind==pilot.fired%2,"tap retained ammunition "+str(pilot.fired))
		return
	if t>=1200+taps*2000 and 1200+taps*2000<length*1000-800:
		taps+=1
		if rounds:g.round_kind=taps%2
		hold_until=now+140
		last_command=now
		if taps%2==0:n.suppress_inputs_until=now+170
	g.aim_el=.18
	g.aim_yaw=PI*.5
	n.advance(dt,0.,0.,true,now<hold_until,false,false)
	if rounds and taps>0:g.round_kind=1-taps%2
	if g.fired>prev_fired:
		ack_samples.append(now-last_command)
		prev_fired=g.fired
	var z=m.units[32].position.z
	if t>1200 and dt>.005 and dt<.05:
		motion_error.append(snappedf(absf((prev_z-z)/dt-7.),.01))
	prev_z=z

func percentiles(data:Array)->Array:
	if data.is_empty():return []
	data.sort()
	return [data[ceili(data.size()*.5)-1],data[ceili(data.size()*.95)-1],data[ceili(data.size()*.99)-1],data[-1],data.size()]

func _initialize():
	var args=OS.get_cmdline_user_args()
	role=int(args[0])
	total=int(args[1])
	length=int(args[2])
	jitter=args.has("jitter")
	measured=args.has("measure")
	pulse=args.has("pulse")
	rounds=args.has("rounds")
	if rounds and not pulse and total<5:
		printerr("rounds requires at least 5 seats, or pulse mode")
		quit(2)
		return
	packed_army=args.has("full")
	breach=args.has("breach") or args.has("--breach")
	for arg in args:
		if arg.begins_with("--lobby-ack="):lobby_ack_file=arg.trim_prefix("--lobby-ack=")
	if total<2 or total>8 or role<0 or role>=total or (pulse and total!=2):
		printerr("Expected 2–8 seats, or two seats for pulse")
		quit(2)
		return
	if breach:
		if packed_army or pulse:
			printerr("breach uses its own formation and firing schedule")
			quit(2)
			return
		formations=[[38,31,56,23,23,23],[37,32,55,26,45]]
	elif packed_army:
		formations=[[9,20,9,9,9,9,9,9,9,9,9,9],[9,20,9,9,9,9,9,9,9,9,9,9]]
	run.call_deferred()

func check(ok,what):
	if not ok:
		errors+=1
		print("FAIL ",role," ",what)

func deploy_at(index:int)->Vector2:
	return Vector2([-336.,336.,-219.,219.][floori(index/2.)],495. if index%2==0 else -495.)

func verify_seats(n):
	var assigned=[]
	for member in n.players:
		var index=int(member.nick.trim_prefix("QA_"))
		var team=index%2
		var slot=assigned_slot(index)
		check(member.team==team and member.slot==slot and member.captain==(index<2),"crew allocation "+member.nick)
		check(member.code==(32 if team==0 else 61)+slot and member.code not in assigned,"unique tank "+member.nick)
		check(member.profile==formations[team][slot],"chosen profile "+member.nick)
		assigned.append(member.code)

func verify_formation(m,after_swap:bool):
	for team in 2:
		var expected=formations[team].duplicate()
		if team==1 and after_swap:
			var donor=1 if packed_army else 2
			expected[0]=formations[team][donor]
			expected[donor]=formations[team][0]
		var value=0
		for i in expected.size():
			var code=(32 if team==0 else 61)+i
			var u=m.units.get(code)
			check(u!=null and u.profile==expected[i],"vehicle at seat "+str(code))
			if u:value+=g.FleetData.COST[u.profile]
		check(value==1200,"live formation budget")

func damage_to(world,s,hp:int):
	world.damage(g,s.id,s.hp-hp,s.box.get_center(),Vector3.UP,world.Cause.AP,g.hero)

func observe_breach(m):
	var world=g.field.structures
	var first=world.sites[world.by_center[world.key(WALL.x,WALL.y)]]
	var second=world.sites[world.by_center[world.key(RESERVE.x,RESERVE.y)]]
	var half=roundi(first.cap*.5)
	var quarter=roundi(second.cap*.25)
	var a=m.units[32]
	var b=m.units[61]
	if role==0:
		if not struck and g.time>=.7:
			struck=true
			damage_to(world,first,half)
			damage_to(world,second,roundi(second.cap*.5))
			# Exercise the normal collision resolver once before any gunfire,
			# then release both throttles so the firing fixture stays in place.
			a.speed=5.
			b.speed=5.
			world.ram(g,a,b,Vector3.BACK,a.position.lerp(b.position,.5))
			a.speed=0.
			b.speed=0.
		if not breached and g.time>=6.5:
			breached=true
			damage_to(world,first,0)
		if took_over and not recovered and not offline_damage:
			offline_damage=true
			damage_to(world,second,quarter)
	if g.time<2.05 and a.hp>0. and a.hp<a.max_hp and b.hp>0. and b.hp<b.max_hp:ram_seen=true
	if first.hp==half and second.hp==roundi(second.cap*.5):half_seen=true
	var clear=first.hp==0 and first.rubble!=null and first.box not in g.nearby_blocks(first.box.get_center())
	if clear and not dropped:ruin_seen=true
	if clear and second.hp==quarter and second.box in g.nearby_blocks(second.box.get_center()):
		if role!=1 or recovered:restored_sites=true

func run():
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	Engine.max_fps=60
	g.deployment(false)
	g.hard=false
	g.arena=0
	g.time_limit=180
	g.points_mode=true
	g.friendly_fire=false
	g.budget=2
	g.own_side=0 if breach else (4 if packed_army else 1)
	g.enemy_side=4 if packed_army else 2
	g.mode="friends"
	var n=g.net
	var room=OS.get_environment("WC_TEST_ROOM") if OS.has_environment("WC_TEST_ROOM") else "127.0.0.1"
	var who="QA_"+str(role)
	check(not n.private_ip("0.0.0.0") and not n.private_ip("8.8.8.8") and n.private_ip("100.64.9.1"),"bind rules")
	check(not n.valid_name("Q Q") and n.valid_name("小队") and not n.valid_name(""),"name")
	if role==0:
		n.host(room,who)
		n.choose_team(g.own_side,formations[0],true)
		print("HOST_READY ",n.state," ",n.status)
	else:n.join_room(room,who)
	var deadline=Time.get_ticks_msec()+(length+46)*1000
	var last=Time.get_ticks_msec()
	var prev=""
	var once=false
	var round_start=0
	var ending=0
	var got_goal=false
	while Time.get_ticks_msec()<deadline:
		await process_frame
		var now=Time.get_ticks_msec()
		if jitter and role==2 and g.time>=4. and g.time<4.15 and blackout==0:
			blackout=now+530
		if now<blackout:continue
		var dt=minf(.0667,(now-last)/1000.)
		last=now
		if measured:n.sample(now)
		else:n.poll()
		if n.state!=prev:
			print(role," - ",n.state," ",n.status," ",g.time)
			prev=n.state
		if n.state=="idle":
			if dropped and not recovered:
				if now>fresh:
					n.join_room(room,who)
					recovered=true
				continue
			check(false,"lost room "+n.status)
			break
		if n.state=="lobby" and not recovered:
			signal_lobby()
			if role==0:
				if n.players.size()==total and n.can_start():
					n.launch()
			else:
				var me=n.player(n.my_id)
				if not me:continue
				if now<choose_at or me.ready:continue
				choose_at=now+350
				if me.captain:
					var nation=4 if packed_army else 2
					var same=me.nation==nation and me.roster==formations[1]
					n.choose_team(nation,formations[1],same)
				else:n.choose_seat(assigned_slot(role),true)
		elif n.state=="deploying":
			if not n.spawn_locked:
				if breach or total>=5:
					check(g.insertion.custom(g,deploy_at(role)),"individual starting position")
				check(g.insertion.position.is_finite(),"spawn picker")
				check(g.time<.01,"deployment does not advance game")
				n.confirm_start()
				deployed=true
		elif n.state=="battle":
			var m=n.match_room
			if not once:
				once=true
				round_start=now
				if OS.get_cmdline_user_args().has("late"):
					check(g.time<.01,"simulation held until deployment acknowledged")
				g.time_limit=length
				start=g.hero.position
				check(g.units.size()==formations[0].size()+formations[1].size() and n.players.size()==total,"roster")
				check(deployed and g.budget==2 and g.points_mode,"deployment and rules")
				verify_seats(n)
				verify_formation(m,false)
				for team in n._config.teams:check(g.FleetData.spent(team)==1200,"budget")
				if role==0:
					check(n.starts.size()==total,"all deployments")
					for who_start in n.players:
						var chosen=n.starts[who_start.code].position.z
						check(chosen>0 if who_start.team==0 else chosen<0,"team territory")
						if breach or total>=5:
							var assigned=n.starts[who_start.code].position
							var wanted=deploy_at(int(who_start.nick.right(1)))
							check(Vector2(assigned.x,assigned.z).distance_to(wanted)<=48.,"committed individual position")
				var mine=n.player(n.my_id)
				check(g.hero.profile==mine.profile and g.hero.code==mine.code,"profile")
				check(mine.team==(role%2),"team")
				expected_swap=9 if packed_army and mine.profile==20 else (20 if packed_army else 21)
				if breach:
					expected_swap=55
					check(g.FleetData.CODE.size()==57,"full catalog")
				check(not g.hero.enemy and not g.hero.ally,"perspective")
				if role==0:
					for i in n.players:
						var vehicle=m.units[i.code]
						var rank=int(i.nick.right(1))
						var x=-28.+floori(rank/2.)*15.
						g.redeploy(vehicle,g.field.pos(x,465. if rank%2==0 else 424.),0. if rank%2==0 else PI)
						vehicle.cooldown=.25
					start=g.hero.position
					g.aim_yaw=0.
			if breach:observe_breach(m)
			if pulse:
				probe(n,m,now,dt,round_start)
				continue
			if not ordered and g.time>1. and n.player(n.my_id).captain:
				ordered=true
				g.ops.issue(3)
			if role==0:
				for i in n.players:
					if i.id==1:continue
					if not i.online:
						took_over=not m.units[i.code].remote_control
					elif took_over and m.units[i.code].remote_control and i.nick=="QA_1":recovered=true
				if g.time>5. and not saw_dead:
					for i in n.players:
						if i.nick=="QA_1":
							var u=m.units[i.code]
							if u.alive:g.eliminate(u,g.hero,true,false)
							saw_dead=true
				if g.time>13.5 and saw_dead:
					for i in n.players:
						if i.nick=="QA_1" and m.units[i.code].alive:respawned=true
			if role==1 and g.time>4.5 and g.time<5. and g.hero.alive:g.change_zoom(1)
			if role==1 and not g.hero.alive:
				check(g.hero.model.visible,"wreck after zoom")
				if not saw_dead:
					n.send(1,["action","swap",expected_swap])
				saw_dead=true
				g.ops.choose_spawn(1)
			if role==1 and saw_dead and g.hero.alive:
				respawned=true
				if g.hero.profile==expected_swap:swapped=true
			if role==1 and g.time>14.5 and not dropped:
				if breach:check(ruin_seen,"watched the breach before disconnect")
				dropped=true
				n.close()
				g.deployment(false)
				g.mode="friends"
				fresh=now+1600
				continue
			# Throw smoke before gunfire: a killed crew cannot launch it, and a
			# respawn may replace all three charges before the next snapshot.
			if g.time>.45 and not observed and g.hero.alive and not smoke_seen:
				g.smoke()
				smoke_seen=true
			if g.smoke_charges<3:observed=true
			var tgt=null
			for i in n.players:
				if int(i.nick.right(1))==(role^1):tgt=m.units[i.code]
			if tgt and tgt.alive and g.hero.alive:
				var dir=(tgt.position+Vector3.UP*1.4-g.camera_origin()).normalized()
				g.aim_yaw=atan2(-dir.x,-dir.z)
				g.aim_el=asin(dir.y)
			var gas=1. if (g.time>2.5 and g.time<4.8) or (g.time>11. and not moved) else 0.
			if role==0 and not pause_ok and g.time>7.:
				var before=g.time
				g.pause_game()
				g._process(.03)
				check(g.time>before and g.mode=="pause","pause clock")
				g.resume()
				pause_ok=true
			if role==1 and g.time>length-.7 and g.mode=="play":g.pause_game()
			if g.mode=="pause":g._process(dt)
			else:
				var open_fire=2.05 if breach else 1.25
				var trigger:bool=g.time>open_fire and g.time<3.
				if rounds and role==4:
					# Shoot an HE round clear of the other players. Revert to AP
					# immediately after the trigger edge, before the first ACK.
					g.aim_el=.18
					g.round_kind=0 if he_sent else 1
					if he_sent:trigger=false
					if trigger:he_sent=true
				n.advance(dt,gas,0.,gas==0.,trigger,false,true)
			if g.fired>0:fired_once=true
			if g.hits>0:hits_seen=true
			if absf(g.hero.speed)>.5:moved=true
		if n.state=="result":
			if ending==0:
				ending=now+(3000 if measured and role==0 else 900)
				var m=n.match_room
				if pulse:
					print("PULSE ",JSON.stringify({"taps":taps,"fired":g.fired,"confirm_ms":percentiles(ack_samples),"speed_error":percentiles(motion_error)}))
					if role>0:check(g.fired==taps,"tap count")
				else:
					check(fired_once,"fire")
					verify_formation(m,true)
					check(moved,"movement")
					check(observed,"smoke")
					if role==0:check(took_over and recovered and respawned and pause_ok,"host takeover/respawn/rejoin/pause")
					if role==1:
						check(recovered and saw_dead and respawned,"guest respawn/rejoin")
						check(swapped and g.hero.profile==expected_swap,"swap and rejoin")
					if role==0:
						check(not g.ops.team_orders[0].is_empty() and not g.ops.team_orders[1].is_empty(),"both captains gave orders")
						check(n.match_room.max_packet<1100,"no fragmentation")
				if rounds and role==0:
					if pulse:
						check(round_history.size()>=2,"mixed ammunition received")
						print("ROUNDS ",JSON.stringify({"alternating":round_history}))
					else:
						var pilot=m.seats[34]
						check(pilot.fired==1 and pilot.last_shot_kind==1 and pilot.round_kind==0,"fired HE, selected AP")
						check(m.seats[61].last_shot_kind==0,"red captain AP")
						print("ROUNDS ",JSON.stringify({"seat":34,"fired":pilot.fired,"kind":pilot.last_shot_kind,"selected":pilot.round_kind}))
				elif rounds:
					if pulse:
						check(n.shell_kinds.get(61,[]).size()==taps,"received all alternating rounds")
						for i in n.shell_kinds.get(61,[]).size():
							check(n.shell_kinds[61][i]==(i+1)%2,"received correct tap ammunition")
					else:
						check(1 in n.shell_kinds.get(34,[]),"guest rendered HE shot")
						check(0 in n.shell_kinds.get(61,[]),"guest rendered AP shot")
				if breach:
					check(half_seen and ruin_seen,"site damage and breach replicated")
					check(ram_seen,"both sides received collision damage before gunfire")
					check(restored_sites,"lost wall and offline damage survived reconnect")
					check(role!=0 or offline_damage,"host damaged reserve house while guest was away")
					print("BREACH ",JSON.stringify({"role":role,"ram":ram_seen,"partial":half_seen,"rubble":ruin_seen,"restored":restored_sites,"seat_61":m.units[61].profile,"seat_63":m.units[63].profile,"seat_34":m.units[34].profile}))
				check(g.mode in ["win","loss","draw"],"result while paused")
				check(g.time>=length-.02 and g.ops.remaining<=.01,"final deadline")
				check(g.hits==g.hit_tally.reduce(func(x,y):return x+y,0),"hit report")
				print("RESULT ",JSON.stringify({"role":role,"score":g.ops.score,"hits":g.hits,"fired":g.fired,"kills":g.kills,"mode":g.mode,"deaths":g.ops.deaths,"tx":n.tx,"rx":n.rx,"frames":m.count_in,"gap":m.max_gap,"packet":m.max_packet,"dropped":n.dropped_packets,"errors":errors}))
				got_goal=true
			elif now>ending:
				check(not n.awaiting_result(),"final delivery")
				break
	if measured:print("METRICS ",JSON.stringify({"role":role,"rtt_ms":percentiles(n.rtts),"gap_ms":percentiles(n.snap_gaps),"link_ms":percentiles(n.link_ms),"rejoined":recovered,"wall_ms":Time.get_ticks_msec()-round_start}))
	check(got_goal,"timeout")
	n.close()
	for name in [g.settings_file,g.checkpoint_file,n.prefs]:
		if FileAccess.file_exists(name):DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	g.Unit.contact_cache.clear()
	for sound in g.sound.get_children():
		if sound is AudioStreamPlayer:sound.stop()
	g.queue_free()
	var drain=Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<drain:await process_frame
	quit(1 if errors>0 else 0)
