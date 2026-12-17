extends Node
## Tailscale-only IP rooms. There is no Internet lobby, IP discovery service
## or global player directory. The local loopback endpoint is for testing.
const C=preload("res://catalog.gd")
signal shot_presented(profile:int,kind:int)
const PORT=32445
const LIMIT=8
const VERSION=26000
const HOST=1
const LOOP="127.0.0.1"
const TIMES=[180,300,600,900,1200]
var g
var nickname=""
var last_host=""
var address=""
var local_ip=""
var local_options=[]
var state="idle"
var notice=""
var server=false
var local_id=0
var members={}
var team=0
var car=29
var map_index=0
var duration=300
var timer=0.
var countdown=0.
var active=false
var online=false
var waiting={}
var handshakes={}
var input_tick=0.
var trigger_was_down=false
var snapshot_tick=0.
var inputs={}
var drivers={}
var targets={}
var seats={}
var current_frame=0
var last_frame=-1
var test=false
var quitting=false
var show_exit=false
var local_old_hard=false
var offline_note=""
var note_time=0.
var garage_mode=false


func setup(game):
	g=game
	# No client-to-client RPC route. Every input goes through the host.
	multiplayer.server_relay=false
	test=OS.get_cmdline_user_args().has("--qa")
	if not test:
		var cfg=ConfigFile.new()
		if cfg.load("user://crew.cfg")==OK:
			nickname=str(cfg.get_value("local","name",""))
			last_host=str(cfg.get_value("local","last",""))
			var stored=int(cfg.get_value("local","car",car))
			if valid_car(stored):car=stored
	local_ip=find_ip()
	multiplayer.peer_disconnected.connect(_departure)
	multiplayer.peer_connected.connect(_peer)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_lost)

static func valid_car(value:int)->bool:
	return value>=C.BASE and value<C.BASE+C.ROWS.size()

static func tail_ip(ip:String)->bool:
	if not ip.is_valid_ip_address() or ip.contains(":"):return false
	var pieces=ip.split(".")
	return pieces.size()==4 and pieces[0]=="100" and int(pieces[1])>=64 and int(pieces[1])<=127

# macOS often reports Tailscale as utunN. Never consider ordinary Wi-Fi,
# Ethernet or a generic VPN without a matching local address. Do not bind "*".
static func tunnel_options(interfaces,mac:bool)->Array:
	var named=[]
	var tunnels=[]
	for nic in interfaces:
		var label=str(nic.name).to_lower()
		var branded=(label+" "+str(nic.friendly).to_lower()).contains("tailscale")
		var utun=mac and label.begins_with("utun") and label.substr(4).is_valid_int()
		if not branded and not utun:continue
		var target=named if branded else tunnels
		for raw in nic.addresses:
			var ip=str(raw)
			if tail_ip(ip) and ip not in target:target.append(ip)
	var found=named if not named.is_empty() else tunnels
	found.sort()
	return found

static func pick_endpoint(options:Array,previous:String,cycle:bool)->String:
	if options.is_empty():return ""
	if options.size()==1:return options[0]
	if cycle:return options[(options.find(previous)+1)%options.size()]
	return previous if previous in options else ""

func find_ip(cycle=false)->String:
	local_options=tunnel_options(IP.get_local_interfaces(),OS.has_feature("macos"))
	return pick_endpoint(local_options,local_ip,cycle)

static func good_name(value:String)->bool:
	var re=RegEx.new()
	re.compile("^[a-zA-Z0-9_\\-\\x{3400}-\\x{9fff}]{1,12}$")
	return re.search(value)!=null and value==value.strip_edges()

func save_local():
	if test:return
	var cfg=ConfigFile.new()
	cfg.set_value("local","name",nickname)
	cfg.set_value("local","last",last_host)
	cfg.set_value("local","car",car)
	cfg.save("user://crew.cfg")

func accept_name(value:String)->bool:
	var clean=value.strip_edges()
	if not good_name(clean):
		notice="请输入 1 至 12 个汉字、字母、数字、下划线或短横线"
		return false
	nickname=clean
	notice=""
	save_local()
	return true

func host(loop=false)->bool:
	if state!="idle" or not accept_name(nickname):return false
	local_ip=find_ip()
	address=LOOP if loop else local_ip
	if address=="":
		notice="请点切换，选中本机 Tailscale 地址" if local_options.size()>1 else "未发现 Tailscale IPv4，请连接后重试"
		return false
	var p=ENetMultiplayerPeer.new()
	p.set_bind_ip(address)
	var err=p.create_server(PORT,LIMIT-1,5)
	if err!=OK:
		notice="创建失败，请检查 Tailscale 连接和 UDP 端口 32445"
		return false
	multiplayer.multiplayer_peer=p
	server=true
	online=true
	state="room"
	local_id=HOST
	team=0
	members={HOST:entry(nickname,0,car,true)}
	notice="本机测试房间，仅本机可加入" if loop else "房间已建立，邀请好友输入此地址"
	g.mode="lobby"
	g.hangar.hide_fields()
	return true

func join(ip:String)->bool:
	if state!="idle" or not accept_name(nickname):return false
	address=ip.strip_edges()
	if address!=LOOP and not tail_ip(address):
		notice="请填写房主的 Tailscale IPv4 地址"
		return false
	var p=ENetMultiplayerPeer.new()
	if address!=LOOP:
		local_ip=find_ip()
		if local_ip=="":
			notice="请点切换，选中本机 Tailscale 地址" if local_options.size()>1 else "请先在这台电脑上连接 Tailscale"
			return false
		p.set_bind_ip(local_ip)
	if p.create_client(address,PORT,5)!=OK:
		notice="无法连接该地址"
		return false
	state="joining"
	server=false
	countdown=12.
	notice="正在连接房主…"
	multiplayer.multiplayer_peer=p
	return true

func close():
	quitting=true
	var was_active=garage_mode
	state="idle"
	online=false
	active=false
	garage_mode=false
	server=false

	show_exit=false
	notice=""
	if multiplayer.multiplayer_peer!=null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	if was_active:g.hard=local_old_hard
	for d in [members,waiting,handshakes,inputs,drivers,targets,seats]:d.clear()
	local_id=0
	team=0
	quitting=false

func _failed():
	if state=="joining":leave.call_deferred("未连接到房主，请核对地址、版本和网络")

func _lost():
	if state=="result":return
	if not quitting and not server and state!="idle":leave.call_deferred("房主已离线，房间已关闭")

func leave(reason=""):
	if quitting:return
	close()
	g.open_menu()
	g.hangar.enter("connect")
	notice=reason

func _connected():
	if server or state!="joining":return
	local_id=multiplayer.get_unique_id()
	_register.rpc_id(HOST,VERSION,nickname,car)

func _peer(pid):
	if server:
		handshakes[pid]=Time.get_ticks_msec()+9000

func _departure(pid):
	if state=="result":return
	if not server or quitting:return
	handshakes.erase(pid)
	if not members.has(pid):return
	offline_note=members[pid].nick+" 已离线"
	note_time=5.
	members.erase(pid)
	waiting.erase(pid)
	if active and seats.has(pid):
		var u=g.units[seats[pid]]
		drivers.erase(u)
		inputs.erase(pid)
		seats.erase(pid)
		u.remote_driver=false
		u.ally=not u.enemy
		u.order="patrol"
		if g.ops._crews.has(u):g.ops._crews[u].orders_at=0.
		g.message(offline_note+"，AI 已接管",3.)
	_send_room()
	if state=="loading" and waiting.is_empty():_go()

func entry(n:String,t:int,id:int,ready:bool)->Dictionary:
	return {"nick":n,"team":t,"car":id,"ready":ready}

@rpc("any_peer","call_remote","reliable",0)
func _register(version:int,nick:String,id:int):
	if not server:return
	var pid=multiplayer.get_remote_sender_id()
	if not handshakes.has(pid):return
	var error=""
	if state!="room":error="对局已经开始"
	elif version!=VERSION:error="游戏版本不同"
	elif members.size()>=LIMIT:error="房间已满"
	elif not good_name(nick) or not valid_car(id):error="昵称或车辆无效"
	for m in members.values():
		if m.nick.to_lower()==nick.to_lower():error="昵称已有人使用，请换一个"
	if error!="":
		_reject.rpc_id(pid,error)
		handshakes[pid]=Time.get_ticks_msec()+1200
		return
	handshakes.erase(pid)
	var blue=0
	for m in members.values():blue+=int(m.team==0)
	members[pid]=entry(nick,1 if blue*2>members.size() else 0,id,false)
	_send_room()

@rpc("authority","call_remote","reliable",0)
func _reject(reason:String):
	if state=="joining":leave.call_deferred(reason)

func _send_room():
	if not server:return
	for peer_id in members:
		if peer_id!=HOST:_room.rpc_id(peer_id,members,map_index,duration,offline_note if note_time>0. else "")

@rpc("authority","call_remote","reliable",0)
func _room(roster:Dictionary,arena:int,limit:int,note:String):
	if server or state=="idle" or not roster.has(local_id):return
	members=roster
	map_index=arena
	duration=limit
	team=members[local_id].team
	car=members[local_id].car
	if state=="joining":
		state="room"
		online=true
		g.mode="lobby"
		g.hangar.hide_fields()
		notice="已加入房间"
		if address!=LOOP:last_host=address
		save_local()
	if note!="":
		offline_note=note
		note_time=5.
		if active:g.message(note+"，AI 已接管",3.)

func select(id:int,side:int,ready:bool):
	if state!="room" or not valid_car(id):return
	if server:
		car=id
		members[HOST]=entry(nickname,0,id,true)
		_send_room()
	else:_select.rpc_id(HOST,id,side,ready)

@rpc("any_peer","call_remote","reliable",0)
func _select(id:int,side:int,ready:bool):
	var pid=multiplayer.get_remote_sender_id()
	if not server or state!="room" or not members.has(pid) or not valid_car(id) or side not in [0,1]:return
	members[pid]=entry(members[pid].nick,side,id,ready)
	_send_room()

func adjust(level:int,step:int):
	if state=="room" and not server:return
	if level==0:map_index=posmod(map_index+step,g.MAPS.size())
	else:duration=TIMES[posmod(TIMES.find(duration)+step,TIMES.size())]
	if server:
		for pid in members:members[pid].ready=pid==HOST
		_send_room()

func ready_to_start()->bool:
	if not server or state!="room":return false
	for m in members.values():
		if not m.ready:return false
	return true

func start(solo=false):
	if solo and (state!="idle" or not good_name(nickname)):return
	if not solo and not ready_to_start():
		notice="等待其他玩家准备"
		return
	if solo:
		local_id=HOST
		team=0
		members={HOST:entry(nickname,0,car,true)}
	var rosters=[[],[]]
	var ids=[[],[]]
	for pid in members:
		var m=members[pid]
		rosters[m.team].append(m.car)
		ids[m.team].append(pid)
	var per_team=maxi(4,maxi(ids[0].size(),ids[1].size()))
	var seed_value=randi()&0x3fffffff
	for t in 2:
		while rosters[t].size()<per_team:
			var n=rosters[t].size()
			var role=[1,2,0,3,1,2,0,4][n]
			rosters[t].append(C.BASE+role*7+posmod(seed_value+3*n+2*t,7))
		for j in ids[t].size():seats[ids[t][j]]=t*per_team+j
	var spec={"teams":rosters,"players":seats,"map":map_index,"limit":duration,"seed":seed_value}
	if not solo:
		multiplayer.multiplayer_peer.refuse_new_connections=true
		for pid in members:
			if pid!=HOST:
				waiting[pid]=true
				_boot.rpc_id(pid,spec)
	_build(spec)
	if solo:
		state="solo"
		g.mode="play"
	elif waiting.is_empty():_go()

@rpc("authority","call_remote","reliable",0)
func _boot(spec:Dictionary):
	if state!="room" or server:return
	if not spec.has("players") or not spec.players.has(local_id):return
	if spec.teams.size()!=2 or spec.teams[0].size()!=spec.teams[1].size() or spec.teams[0].size() not in range(4,9):return
	for lineup in spec.teams:
		for id in lineup:
			if not valid_car(id):return
	if spec.map not in range(g.MAPS.size()) or spec.limit not in TIMES:return
	_build(spec)
	_loaded.rpc_id(HOST)

func _build(spec:Dictionary):
	state="loading"
	countdown=35.
	g.hangar.hide_fields()
	seats=spec.players.duplicate()
	garage_mode=true
	local_old_hard=g.hard
	g.hard=false
	g.classic_map=g.mission
	g.skirmish=true
	g.campaign=false
	g.arena=spec.map
	g.time_limit=spec.limit
	g.roster_seed=spec.seed
	g.roster_own.assign(spec.teams[0])
	g.roster_enemy.assign(spec.teams[1])
	g.paint=g.hangar.repaint if not online else 0
	g.rival_paint=0
	g.friendly_fire=false
	g.east=g.arena==1
	g.mission=3 if g.east else 0
	g.large=true
	g.defense=false
	g.own_side=0
	g.enemy_side=1
	g.begin()
	active=online
	current_frame=0
	trigger_was_down=false
	last_frame=-1
	received=[-1,-1]
	last_personal=-1
	g.mode="sync"
	if online:
		if server:
			for pid in seats:
				if pid==HOST:continue
				var u=g.units[seats[pid]]
				u.remote_driver=true
				u.active=true
				u.ally=not u.enemy
				drivers[u]=pid
				inputs[pid]=fresh(u)
		else:
			g.hero=g.units[seats[local_id]]
			for u in g.units:
				if team==1:u.enemy=not u.enemy
				u.ally=not u.enemy and u!=g.hero
				u.active=true
			g.hero.model.visible=true
			for u in g.units:g.scouting.apply(g,u,u.position)
			g.aim_yaw=g.hero.yaw
			g.max_reload=g.FleetData.CYCLE[g.hero.profile]
			g.aim_camera(.05)
		g.message("联机对局   /   按住 N 查看在线玩家，Esc 打开菜单",4.)

@rpc("any_peer","call_remote","reliable",0)
func _loaded():
	if not server or state!="loading":return
	waiting.erase(multiplayer.get_remote_sender_id())
	if waiting.is_empty():_go()

func _go():
	if server:_run.rpc()
	_run()

@rpc("authority","call_remote","reliable",0)
func _run():
	if state!="loading":return
	state="play"
	g.mode="play"
	g.quiet=.35
	g.blackout=.65
	arrow_mouse()

func arrow_mouse():
	if g.mode=="play":
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if g.hero.alive and not show_exit and not g.show_map and not g.tray else Input.MOUSE_MODE_VISIBLE

func fresh(u):
	return {"v":PackedFloat32Array([0,0,1,u.yaw,-.043,0,0,0,0,0,0]),"choice":0,"tick":-1000.0,"ammo":30,"kills":0,"hits":0,
		"deaths":0,"fired":0,"supply":2,"service":0.,"smoke":3,"cd":0.,"spawn":0,"latched":false,"tally":[0,0,0,0],"parts":[0,0,0,0],
		"faces":[0,0,0,0,0],"full":[0,0,0,0,0]}

func poll(dt):
	note_time=maxf(0.,note_time-dt)
	if server:
		for pid in handshakes.keys():
			if Time.get_ticks_msec()>handshakes[pid]:
				handshakes.erase(pid)
				if pid in multiplayer.get_peers():multiplayer.multiplayer_peer.disconnect_peer(pid,true)
	if state in ["joining","loading"]:
		countdown-=dt
		if countdown<=0:leave("连接超时，请检查房主是否在线")


# Only input crosses from a client into simulation. All transforms, cooldowns,
# scoring, AI, spawn decisions and end-of-match results belong to the host.
func step(dt,gas,steer,brake,trigger,repair,emergency):
	if show_exit or not g.focused:
		gas=0.
		steer=0.
		brake=true
		trigger=false
		repair=false
		emergency=false
	if server:
		g.simulation(dt,gas,steer,brake,trigger,repair,emergency)
		snapshot_tick-=dt
		if snapshot_tick<=0. and state=="play":
			snapshot_tick=.05
			broadcast()
	elif state=="play":
		input_tick-=dt
		if input_tick<=0. or (trigger and not trigger_was_down):
			input_tick=.033
			_drive.rpc_id(HOST,PackedFloat32Array([gas,steer,float(brake),g.aim_yaw,g.aim_el,g.zoom,float(trigger and not g.scanning),float(repair),float(emergency),g.ops.spawn_choice,g.round_kind]))
		trigger_was_down=trigger
		replica(dt)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _drive(v:PackedFloat32Array):
	var pid=multiplayer.get_remote_sender_id()
	if state!="play" or not server or not inputs.has(pid) or v.size()!=11 or v[10] not in [0.,1.]:return
	for f in v:
		if not is_finite(f):return
	var data=inputs[pid]
	v[0]=clampf(v[0],-1.,1.)
	v[1]=clampf(v[1],-1.,1.)
	v[3]=clampf(v[3],-PI,PI)
	v[4]=clampf(v[4],-.48,.42)
	v[5]=clampf(roundf(v[5]),0,2)
	v[9]=clampf(roundf(v[9]),0,5)
	data.v=v
	data.tick=g.time
	if v[6]>.5 and not data.latched:
		data.latched=true
		data.choice=int(v[10])
	if not g.units[seats[pid]].alive:data.spawn=int(v[9])

func has_action(u,slot:int)->bool:
	var d=inputs[drivers[u]]
	return g.time-d.tick<.30 and d.v[slot]>.5

func remote_step(u,dt):
	var data=inputs[drivers[u]]
	var v=data.v
	var recent=g.time-data.tick<.30
	u.distance=u.position.distance_to(g.hero.position)
	u.tick(dt,v[0] if recent else 0.,v[1] if recent else 0.,not recent or v[2]>.5,g)
	if not u.alive:return
	data.cd=maxf(0.,data.cd-dt)
	if recent and v[7]>.5 and data.supply>0 and u.stagger<=0 and absf(u.speed)<.36 and u.danger_left<=0. and (u.hp<u.max_hp or u.damage!=""):
		data.service+=dt
		if data.service>=6.:
			data.supply-=1
			data.service=0.
			u.heal(.43)
			u.ready_gear()
	else:data.service=0.
	var origin=g.eye_for(u,v[3],v[4],int(v[5]))
	var forward=Basis(Vector3.UP,v[3])*Basis(Vector3.RIGHT,v[4])*Vector3.FORWARD
	var mark=g.trace(origin,origin+forward*415.,u,true,true)
	u.aim(mark[0],dt)
	if recent and (data.latched or v[6]>.5) and data.ammo>0 and data.service<=0 and u.cooldown<=0 and not u.outside_arc and u.wear[0]<3 and u.suppress<=0:
		g.shoot(u,g.player_vector(u),data.choice if data.latched else int(v[10]))
		data.ammo-=1
		data.fired+=1
		u.cooldown=g.FleetData.CYCLE[u.profile]*u.cycle_scale()
	data.latched=false

func remote_service(u,crew,spot,dt):
	var d=inputs[drivers[u]]
	if spot!=crew.dock:crew.wait=0.
	crew.dock=spot
	if spot>=0 and d.service<=0. and (u.hp<u.max_hp or u.damage!="" or d.ammo<30 or d.smoke<3 or d.supply<2):
		crew.wait+=dt
		if crew.wait>=g.ops.REFILL:
			u.heal(.22)
			u.ready_gear()
			d.ammo=30
			d.smoke=3
			d.supply=2
			crew.wait=0.
	else:crew.wait=0.

func spawn_site(u):
	var key=inputs[drivers[u]].spawn
	if key==1:return g.ops._north if u.enemy else g.ops.BASE
	if key>=2 and g.ops.spawn_status(key-2,u.enemy)==0:return g.ops.SITES[key-2]
	return null

func revived(u):
	var pid=drivers[u]
	var old=inputs[pid]
	var d=fresh(u)
	for k in ["hits","kills","deaths","fired","faces","tally","parts","full"]:d[k]=old[k]
	inputs[pid]=d
	u.active=true
	u.ally=not u.enemy

func fallen(victim,source):
	if drivers.has(victim):
		var d=inputs[drivers[victim]]
		d.deaths+=1
		d.service=0.
	if drivers.has(source) and source.enemy!=victim.enemy:inputs[drivers[source]].kills+=1

func request_kit(index:int):
	_kit_req.rpc_id(HOST,index)

@rpc("any_peer","call_remote","reliable",0)
func _kit_req(index:int):
	var pid=multiplayer.get_remote_sender_id()
	if not server or state!="play" or not inputs.has(pid) or index not in [0,1,2]:return
	var u=g.units[seats[pid]]
	if not u.alive:return
	var result=g.kit_message(u,index)
	if u.condition.timers[index]==u.condition.DELAY[index] and index==1:inputs[pid].service=0.
	_kit_ack.rpc_id(pid,result)

@rpc("authority","call_remote","reliable",0)
func _kit_ack(note:String):
	if not server and state=="play":g.event(note,1,1.65)

func send_smoke():
	if server:g.smoke()
	else:_cloud_req.rpc_id(HOST)

@rpc("any_peer","call_remote","reliable",0)
func _cloud_req():
	var pid=multiplayer.get_remote_sender_id()
	if not server or state!="play" or not inputs.has(pid):return
	var d=inputs[pid]
	var u=g.units[seats[pid]]
	if not u.alive or d.smoke<=0 or d.cd>0.:return
	d.smoke-=1
	d.cd=16.
	var p=u.position+Vector3.FORWARD.rotated(Vector3.UP,d.v[3])*6.5
	p.y=g.field.h(p.x,p.z)
	g.fx.smoke(p)
	g.clouds.append({"pos":p+Vector3.UP*2.,"t":12.})
	_cloud.rpc(p)

@rpc("authority","call_remote","reliable",0)
func _cloud(p:Vector3):
	if active:g.fx.smoke(p)

func label(idx:int)->String:
	for pid in seats:
		if seats[pid]==idx and members.has(pid):return members[pid].nick
	return ""

func send_shot(u,dir,kind):
	if server and active:
		shot_presented.emit(u.profile,kind)
		_presentation.rpc(g.units.find(u),u.model.muzzle.global_position,dir,kind)

@rpc("authority","call_remote","reliable",3)
func _presentation(i:int,p:Vector3,dir:Vector3,kind:int):
	if not active or i<0 or i>=g.units.size():return
	var u=g.units[i]
	g.fx.cannon(p,dir,g.FleetData.IMPULSE[u.profile])
	u.kick()
	g.sound.cannon(u.profile,u.position.distance_to(g.hero.position),g.pan(p),u==g.hero,kind)
	shot_presented.emit(u.profile,kind)
	var tracer=g.flight.take(kind)
	g.flight.pose_tracer(tracer,p,Vector3.ZERO)
	g.missiles.append({"kind":kind,"node":tracer,"dir":dir,"age":0.,"owner":u})
	if u==g.hero:
		g.kick_timer=0.
		g.kick_size=g.FleetData.IMPULSE[u.profile]
		g.shake=.72
		g.flash=.16

# Damage is always computed on the host. These reliable events share the
# shot channel, and carry remaining HP so a duplicate cannot deal damage.
func structure_fx(id,hp,p,n,cause,source,recoil):
	if active and server:_structure.rpc(id,hp,p,n,cause,g.units.find(source),recoil)

@rpc("authority","call_remote","reliable",3)
func _structure(id:int,hp:int,p:Vector3,n:Vector3,cause:int,i:int,recoil:int):
	if not active or i<0 or i>=g.units.size():return
	var source=g.units[i]
	if cause==g.field.structures.Cause.AP:
		for b in g.missiles:
			if b.owner==source and b.kind==g.RoundKind.AP:b.age=4.
	g.field.structures.apply_state(g,id,hp,p,n,cause,source,recoil)

func ram_fx(a,b,p,n,left,right):
	if active and server:_ram.rpc(a,b,p,n,left,right)

@rpc("authority","call_remote","reliable",3)
func _ram(a:int,b:int,p:Vector3,n:Vector3,left:int,right:int):
	if not active or mini(a,b)<0 or maxi(a,b)>=g.units.size():return
	g.field.structures.present_ram(g,g.units[a],g.units[b],p,n,left,right)

func send_burst(p,source,count,total,affected,hit_building=false):
	if not server or not active:return
	if count>0 and drivers.has(source):inputs[drivers[source]].hits+=1
	_burst.rpc(p,g.units.find(source),count,total,affected,hit_building)

@rpc("authority","call_remote","reliable",3)
func _burst(p:Vector3,i:int,count:int,total:int,affected:Dictionary,hit_building:bool):
	if not active or i<0 or i>=g.units.size():return
	var source=g.units[i]
	for b in g.missiles:
		if b.owner==source and b.kind==g.RoundKind.HE:b.age=4.
	var received_hp=affected.get(g.units.find(g.hero),0)
	if received_hp>0:g.under_fire=2.3
	g.burst_presentation(p,source,count,total,received_hp,hit_building)

func hit_fx(p,victim,source,grade,zone,facing,card,loss,effect):
	if not server or not active:return
	if drivers.has(source) and source.enemy!=victim.enemy:
		var d=inputs[drivers[source]]
		d.hits+=1
		d.tally[grade]+=1
		d.parts[zone]+=1
		d.faces[facing]+=1
		if grade==3:d.full[facing]+=1
	_hit.rpc(p,g.units.find(victim),g.units.find(source),grade,zone,facing,card.chance,card.armor,card.angle,loss,effect)

@rpc("authority","call_remote","reliable",3)
func _hit(p:Vector3,i:int,j:int,grade:int,zone:int,facing:int,odds:int,armor:int,angle:float,loss:int,effect:String):
	if not active or i<0 or i>=g.units.size() or j<0 or j>=g.units.size():return
	g.fx.blast(p,"hit")
	g.sound.contact(grade,p.distance_to(g.hero.position),g.pan(p),g.hero==g.units[i])
	if g.hero==g.units[i]:g.under_fire=.7
	if g.hero==g.units[j]:
		var victim=g.units[i]
		g.report={"id":victim.code,"grade":grade,"part":mini(2,zone),"zone":zone,"type":victim.profile,"facing":facing,
			"loss":loss,"chance":odds,"armor":armor,"angle":angle,"distance":roundi(p.distance_to(g.hero.position)),
			"down":effect in ["击毁","弹药殉爆"],"effect":effect}
		if victim.enemy:g.sound.crew.confirmation(grade,g.report.down)
		g.report_timer=2.9
		g.flight.grade_timer=.32
	for b in g.missiles:
		if b.owner==g.units[j]:b.age=4.

# Two short unreliable packets per frame for a full 8+8 room.
# Per-side frame counters reject stale data even after packet reordering.
var received=[-1,-1]
const STRIDE=34
func broadcast():
	current_frame+=1
	var op=g.ops
	var n=g.roster_own.size()
	for side in 2:
		var buf=PackedFloat32Array([current_frame,side,g.time,op.remaining,op.score[0],op.score[1]])
		for i in 4:buf.append_array(PackedFloat32Array([op.owner[i],op.control[i],float(op.contested[i])]))
		for j in n:
			var u=g.units[n*side+j]
			buf.append_array(PackedFloat32Array([u.position.x,u.position.y,u.position.z,u.yaw,u.speed,u.turn,u.hp,u.cooldown,
				u.model.turret.rotation.y,u.model.gun.rotation.y,u.model.gun.rotation.x,u.danger_left,u.suppress,
				op.respawns.get(u,0.),int(u.observed)+2*int(u.concealed),u.rotation.x,u.rotation.z,u.blink,u.stagger]))
			for k in 4:buf.append(u.part_hp[k])
			for k in 4:buf.append(u.recover_left[k])
			var c=u.condition
			buf.append_array(PackedFloat32Array([c.mask(),c.fire,c.timers[0],c.timers[1],c.timers[2],u.focus,u.spot_left]))
		_positions.rpc(buf)
	for pid in inputs:
		var d=inputs[pid]
		var c=op._crews[g.units[seats[pid]]]
		_private_state.rpc_id(pid,PackedFloat32Array([current_frame,d.ammo,d.kills,d.hits,d.deaths,d.fired,d.smoke,d.cd,d.service,d.supply,c.dock,c.wait]))

@rpc("authority","call_remote","unreliable",2)
func _positions(buf:PackedFloat32Array):
	if state!="play" or server or buf.size()!=18+g.roster_own.size()*STRIDE:return
	var side=int(buf[1])
	if side not in [0,1] or buf[0]<=received[side]:return
	received[side]=int(buf[0])
	var op=g.ops
	if int(buf[0])>last_frame:
		last_frame=int(buf[0])
		g.time=buf[2]
		op.remaining=buf[3]
		op.score=[int(buf[4+team]),int(buf[5-team])]
		for i in 4:
			op.owner[i]=int(buf[6+3*i])*(1-2*team)
			op.control[i]=buf[7+3*i]*(1-2*team)
			op.owned[i]=op.owner[i]==1
			op.progress[i]=absf(op.control[i])
			op.contested[i]=buf[8+3*i]>.5
	for j in g.roster_own.size():
		var u=g.units[g.roster_own.size()*side+j]
		var a=18+STRIDE*j
		var at=Vector3(buf[a],buf[a+1],buf[a+2])
		if u.alive and buf[a+6]<=0.:
			u.die()
			u.model.visible=true
			g.fx.blast(at+Vector3.UP,"kill")
			if u==g.hero:
				g.zoom=0
				g.shade_contacts()
				g.scanning=false
				g.show_map=false
				g.tray=false
				g.firing=false
				g.pressed_for=0.
				op._reset_spawn()
				arrow_mouse()
		elif not u.alive and buf[a+6]>0.:
			g.redeploy(u,at,buf[a+3])
			op.respawns.erase(u)
			if u==g.hero:
				op._reset_spawn()
				arrow_mouse()
		if not u.alive:op.respawns[u]=buf[a+13]
		if u==g.hero:op.respawn_left=buf[a+13]
		u.speed=buf[a+4]
		u.turn=buf[a+5]
		u.hp=buf[a+6]
		u.cooldown=buf[a+7]
		u.danger_left=buf[a+11]
		u.suppress=buf[a+12]
		u.observed=(int(buf[a+14])&1)!=0
		u.spot_left=clampf(buf[a+33],0.,g.scouting.HOLD_SECONDS)
		u.concealed=(int(buf[a+14])&2)!=0
		g.scouting.apply(g,u,at)
		var c=u.condition
		c.injured=int(buf[a+27])&15
		c.rack=(int(buf[a+27])&16)!=0
		c.fire=buf[a+28]
		for k in 3:c.timers[k]=buf[a+29+k]
		u.focus=buf[a+32]
		u.blink=buf[a+17]
		u.stagger=buf[a+18]
		u.load_parts(Array(buf.slice(a+19,a+23)),Array(buf.slice(a+23,a+27)))
		if u==g.hero:g.max_reload=g.FleetData.CYCLE[u.profile]*u.cycle_scale()
		targets[u]=[at,buf[a+3],buf[a+8],buf[a+9],buf[a+10],buf[a+15],buf[a+16]]

var last_personal=-1
@rpc("authority","call_remote","unreliable",2)
func _private_state(d:PackedFloat32Array):
	if state!="play" or d.size()!=12 or int(d[0])<=last_personal:return
	last_personal=int(d[0])
	g.ammo=int(d[1])
	g.kills=int(d[2])
	g.hits=int(d[3])
	g.ops.deaths=int(d[4])
	g.fired=int(d[5])
	g.smoke_charges=int(d[6])
	g.smoke_cd=d[7]
	g.service=d[8]
	g.supply=int(d[9])
	g.ops.supply_site=int(d[10])
	g.ops.supply_time=d[11]

func replica(dt):
	g.kick_timer+=dt
	g.hit_timer+=dt
	g.feedback_time=maxf(0.,g.feedback_time-dt)
	g.report_timer=maxf(0.,g.report_timer-dt)
	g.radio_time=maxf(0.,g.radio_time-dt)
	g.under_fire=maxf(0.,g.under_fire-dt)
	g.advance_feedback(dt)
	for u in targets:
		var s=targets[u]
		var k=1.0-exp(-dt*21.)
		if u.position.distance_squared_to(s[0])>64.:k=1.
		u.position=u.position.lerp(s[0],k)
		u.yaw=lerp_angle(u.yaw,s[1],k)
		u.basis=Basis(Vector3.UP,u.yaw)*Basis(Vector3.RIGHT,s[5])*Basis(Vector3.BACK,s[6])
		u.model.turret.rotation.y=lerp_angle(u.model.turret.rotation.y,s[2],k)
		u.model.gun.rotation.y=lerp_angle(u.model.gun.rotation.y,s[3],k)
		u.model.gun.rotation.x=lerpf(u.model.gun.rotation.x,s[4],k)
		u.distance=u.position.distance_to(g.hero.position)
		if u.alive:
			if u.condition.fire>0. and u.model.visible and fmod(g.time,.19)<dt:g.fx.warning(u.position+Vector3.UP*1.95)
			u.model.animate_drive(u.speed-u.turn*1.3,u.speed+u.turn*1.3,dt)
			if u.distance<80. and u.position.distance_squared_to(u.last_print)>.06:
				g.field.stamp(u.position,u.basis)
				u.last_print=u.position
			if absf(u.speed)>.1 and u.distance<150.:
				for side in [-1.55,0.,1.55]:g.field.crush(u.position+u.forward()*side)
	for b in g.missiles.duplicate():
		b.age+=dt
		if b.age>1.85:
			g.flight.store_tracer(b.node)
			g.missiles.erase(b)
		else:
			var offset=b.dir*dt*236.
			g.flight.pose_tracer(b.node,b.node.position+offset,offset)
	g.zone_range=g.hero.position.distance_to(g.ops.locations[g.ops.selected])
	if g.hero.alive:g.aim_camera(dt)
	else:
		g.camera.position=g.hero.position+Vector3.UP*7.+Vector3.BACK.rotated(Vector3.UP,g.aim_yaw)*12.
		g.camera.look_at(g.hero.position+Vector3.UP*1.2)
		g.camera.fov=51.

func finish():
	if server and state=="play":
		broadcast()
		for pid in inputs:
			var d=inputs[pid]
			_finish.rpc_id(pid,g.ops.score,g.time,[d.kills,d.deaths,d.hits,d.fired,d.tally,d.parts,d.faces,d.full])
	state="result"
	show_exit=false

@rpc("authority","call_remote","reliable",0)
func _finish(scores:Array,seconds:float,summary:Array):
	if state!="play":return
	g.time=seconds
	g.kills=summary[0]
	g.ops.deaths=summary[1]
	g.hits=summary[2]
	g.fired=summary[3]
	g.hit_tally=summary[4]
	g.part_tally=summary[5]
	g.face_tally=summary[6]
	g.face_full=summary[7]
	g.ops.score=[scores[team],scores[1-team]]
	g.ops.draw=scores[0]==scores[1]
	g.ops.remaining=0.
	g.finish_battle(g.ops.score[0]>g.ops.score[1],"时间到   %d  /  %d"%g.ops.score)
