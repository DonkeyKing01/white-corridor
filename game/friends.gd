extends RefCounted
## Private games use their own ENet peer. No scene RPC or remote object decoding.
const PORT=32445
const VERSION="WC26.P2"
const Draft=preload("res://room_rosters.gd")
var budget:=1
var spawn_locked:=false
var starts:={}
var _stage_time:=0
const ARRIVAL_LIMIT_MS=4000
const LOAD_WAIT_MS=35000
const PICK_MS=60000
const SYNC_GRACE_MS=7000
# Also covers rejoining drivers, who do not stop the simulation.
var _pending_go:={}
var _linked:={}
var _pending_pick:=Vector2.INF
var _reported_load:=0
var _sync_attempts:=0
var _load_complete:=false
var _arrivals:={}
var _arrival_deadline:=0
const MAX_PLAYERS=2*Draft.DRIVERS_PER_SIDE
const RECLAIM_SILENCE_MS=1800
const MATCH_OVER="本局已结束，请等待房主重新建房"
const FLEET=preload("res://fleet.gd")
const MatchRoom=preload("res://friends_match.gd")
var g
var state:="idle"
var hosting:=false
var status:=""
var nick:=""
var address:=""
var bind_ip:=""
var my_id:=0
var players:Array=[]
var arena:=0
var duration:=300
var peer:ENetMultiplayerPeer
var match_room
var prefs:="user://friends.cfg"
var _ticket:=""
var _keys:={}
var _links:={}
var _started:=0
var _last_beat:=0
var _hello:=false
var _revision:=0
var _formation_id:=0
var _lineup:=[]
var _loaded:={}
var enhanced:={}
var _config:={}
var _saved:={}
var _kick_list:={}
var _closing:={}
var _grace:=0
var tx:=0
var rx:=0

func setup(game):
	g=game
	var cfg=ConfigFile.new()
	if cfg.load(prefs)==OK:
		nick=str(cfg.get_value("room","nick","")).left(12)
		address=str(cfg.get_value("room","address","")).left(15)

func save_nickname(who:String)->bool:
	if state!="idle" or not valid_name(who):return false
	var cfg=ConfigFile.new()
	cfg.load(prefs)
	cfg.set_value("room","nick",who)
	if cfg.save(prefs)!=OK:return false
	nick=who
	return true

func _remember():
	var cfg=ConfigFile.new()
	cfg.load(prefs)
	cfg.set_value("room","nick",nick)
	cfg.set_value("room","address",address)
	if not hosting:
		var section=address+"-"+nick.to_lower()
		_ticket=str(cfg.get_value(section,"ticket",""))
		if _ticket.length()!=32:_ticket=Crypto.new().generate_random_bytes(16).hex_encode()
		cfg.set_value(section,"ticket",_ticket)
	cfg.save(prefs)

static func valid_name(s:String)->bool:
	if s.length()<1 or s.length()>12:return false
	for i in s.length():
		var c=s.unicode_at(i)
		if c in [45,95] or (c>=48 and c<=57) or (c>=65 and c<=90) or (c>=97 and c<=122) or (c>=0x4e00 and c<=0x9fff):continue
		return false
	return true

static func private_ip(ip:String)->bool:
	if not ip.is_valid_ip_address() or ip.contains(":"):return false
	var pieces=ip.split(".")
	if pieces.size()!=4:return false
	for part in pieces:
		if str(int(part))!=part:return false
	var a=int(pieces[0])
	var b=int(pieces[1])
	return ip=="127.0.0.1" or a==10 or (a==192 and b==168) or (a==172 and b>=16 and b<=31) or (a==100 and b>=64 and b<=127)

func addresses()->Array:
	var out=[]
	for ip in IP.get_local_addresses():
		if private_ip(ip) and ip!="127.0.0.1" and ip not in out:
			if ip.begins_with("100."):out.push_front(ip)
			else:out.append(ip)
	out.append("127.0.0.1")
	return out

func player(id:int):
	for p in players:
		if p.id==id:return p
	return null

func _seat(id:int,who:String,profile:int)->Dictionary:
	return {"id":id,"nick":who,"profile":profile,"team":0,"ready":id==1,"online":true,"captain":id==1,"slot":0,"nation":0,"roster":[profile],"code":0,"revision":0}

func _valid(s:String)->bool:
	if state!="idle":return false
	if not valid_name(s):
		status="昵称限 1 至 12 个汉字、字母、数字、短横线或下划线"
		return false
	return true

func host(ip:String,who:String):
	if not _valid(who):return
	if ip not in addresses():
		status="请选择本机可用的局域网或虚拟网地址"
		return
	peer=ENetMultiplayerPeer.new()
	peer.set_bind_ip(ip)
	# Allow a reconnect handshake per guest while old links time out.
	# _accept still caps the roster at MAX_PLAYERS including the host.
	if peer.create_server(PORT,MAX_PLAYERS*2)!=OK:
		peer=null
		status="建房失败，请检查所选地址与端口占用"
		return
	peer.peer_connected.connect(_connected)
	peer.peer_disconnected.connect(_lost)
	hosting=true
	bind_ip=ip
	nick=who
	my_id=1
	arena=g.arena
	duration=g.time_limit
	_remember()
	budget=clampi(g.budget,0,2)
	var leader=_seat(1,nick,g.roster_own[0])
	Draft.recruit(self,leader,0,g.own_side,leader.profile,g.roster_own)
	players=[leader]
	state="lobby"
	status="等待好友加入    /    UDP 32445"

# The QA relay overrides only the endpoint. Opening a second ENet client
# before polling can leave a pending handshake on the real server.
func _client_port()->int:return PORT

func join_room(ip:String,who:String):
	if not _valid(who):return
	if not private_ip(ip):
		status="请输入房主的局域网或 Tailscale IPv4 地址"
		return
	peer=ENetMultiplayerPeer.new()
	if peer.create_client(ip,_client_port())!=OK:
		peer=null
		status="连接失败，请检查地址"
		return
	address=ip
	nick=who
	_remember()
	state="connecting"
	_started=Time.get_ticks_msec()
	status="正在连接房主"
	_hello=false

func _connected(id:int):
	_links[id]=Time.get_ticks_msec()

func _lost(id:int):
	var attached=state=="battle" and _loaded.has(id)
	_links.erase(id)
	_kick_list.erase(id)
	_loaded.erase(id)
	_arrivals.erase(id)
	_pending_go.erase(id)
	_linked.erase(id)
	enhanced.erase(id)
	_closing.erase(id)
	var p=player(id)
	if not p or not p.online:return
	if state=="result":
		p.online=false
		return
	if state=="lobby":
		Draft.remove(self,p)
		_keys.erase(p.nick.to_lower())
	else:
		p.online=false
		if attached and match_room:match_room.release(p)
	_broadcast_room()

func close():
	if peer:
		if state!="result" and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
			if hosting:
				for p in players:
					if p.id!=1 and p.online:send(p.id,["bye","房主已关闭房间"])
			else:send(1,["leave"])
			peer.host.flush()
		peer.close()
		peer=null
	if match_room:
		match_room.clear()
		match_room=null
	if not _saved.is_empty():
		for k in _saved:g.set(k,_saved[k])
		_saved.clear()
	state="idle"
	status=""
	hosting=false
	players.clear()
	starts.clear()
	spawn_locked=false
	_links.clear()
	_keys.clear()
	_kick_list.clear()
	_loaded.clear()
	_arrivals.clear()
	_pending_go.clear()
	_linked.clear()
	_pending_pick=Vector2.INF
	_load_complete=false
	_reported_load=0
	_sync_attempts=0
	_arrival_deadline=0
	enhanced.clear()
	_closing.clear()
	_grace=0
	_config.clear()
	my_id=0
	_hello=false
	_revision=0
	_formation_id=0
	_lineup.clear()

func _fail(why:String):
	var go_back=g.mode!="friends" or state=="loading"
	close()
	if go_back:
		g.deployment(false)
		g.mode="friends"
		g.cursor=0
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	status=why

func send(id:int,data:Array,fast:=false):
	if peer==null or peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:return
	var bytes=JSON.stringify(data).to_utf8_buffer()
	if data[0]=="event" and enhanced.has(id):
		# Effects stay ordered with respect to other effects. A lost effect
		# must not hold up a room update, end score or rejoin.
		_transmit(id,bytes,false,1)
	else:packet(id,bytes,fast)

func packet(id:int,bytes:PackedByteArray,fast:bool):
	_transmit(id,bytes,fast,0)

func _transmit(id:int,bytes:PackedByteArray,fast:bool,channel:int):
	if hosting and not _links.has(id):return
	peer.set_target_peer(id)
	peer.transfer_channel=channel
	peer.transfer_mode=MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED if fast else MultiplayerPeer.TRANSFER_MODE_RELIABLE
	var result=peer.put_packet(bytes)
	if result==OK:tx+=bytes.size()
	elif state in ["loading","deploying"]:print("Deployment send failed, stage=",state," err=",result)

func latency_ms(id:int)->int:
	if not peer or not _links.has(id):return -1
	var link=peer.get_peer(id)
	if not link or link.get_state()!=ENetPacketPeer.STATE_CONNECTED:return -1
	return int(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func _broadcast_room():
	if state=="lobby":
		var lineup=[arena,duration,budget]
		for p in players:lineup.append([p.id,p.team,p.captain,p.nation,p.roster.duplicate()])
		if lineup!=_lineup:
			_lineup=lineup
			_formation_id+=1
			for p in players:
				if p.id!=1:p.ready=false
	for p in players:
		if p.id!=1 and p.online:send(p.id,["room",arena,duration,players,budget,_formation_id])

func _deny(id:int,why:String):
	send(id,["bye",why])
	_kick_list[id]=Time.get_ticks_msec()+500

func _accept(id:int,d:Array):
	if player(id):return
	if d.size()!=5 or d[1]!=VERSION:
		_deny(id,"版本不同，请使用同一版白色走廊")
		return
	if not d[2] is String or not valid_name(d[2]) or not d[3] is String or d[3].length()!=32 or not d[4] is float or d[4]<0 or d[4]>=FLEET.CODE.size():
		_deny(id,"昵称或车型无效")
		return
	var key=d[2].to_lower()
	for p in players:
		if p.nick.to_lower()!=key:continue
		if state in ["loading","deploying","battle"] and _keys.get(key)==d[3]:
			# A crashed client may never send leave. Only replace a silent driver
			# with the same ticket. A slow map load can legitimately stop polling.
			if p.online:
				var now=Time.get_ticks_msec()
				var quiet_ms=now-_links.get(p.id,now)
				if state!="battle" or not _loaded.has(p.id) or quiet_ms<RECLAIM_SILENCE_MS:
					_deny(id,"原车组仍在线或正在载入，请稍后重试")
					return
				_drop(p.id)
			p.id=id
			p.revision=0
			p.online=true
			_broadcast_room()
			send(id,["load",_config])
			g.message(p.nick+" 正在重新接入")
			return
		_deny(id,"昵称已占用，请换名或等待旧连接断开")
		return
	if state!="lobby":
		_deny(id,"本局已开始，仅原车组可重连")
		return
	if players.size()>=MAX_PLAYERS:
		_deny(id,"房间已满，最多 8 人")
		return
	var recruit=_seat(id,d[2],int(d[4]))
	var side=1 if Draft.members(self,1).size()<Draft.members(self,0).size() else 0
	var nation=g.enemy_side
	for i in FLEET.EXTENDED_GROUPS.size():
		if recruit.profile in FLEET.pool(i,true):nation=i
	# A captain may have kept only the human crew. Grow a shorthanded
	# roster only from unspent points, without replacing an occupied tank.
	if not _admit(recruit,side,nation):
		_deny(id,"双方车位已满，请队长增编或房主上调预算")
		return
	_keys[key]=d[3]
	players.append(recruit)
	_broadcast_room()

func _admit(recruit,preferred:int,nation:int)->bool:
	for team in [preferred,1-preferred]:
		if Draft.recruit(self,recruit,team,nation,recruit.profile):return true
		var crew=Draft.members(self,team)
		if crew.size()>=Draft.DRIVERS_PER_SIDE:continue
		var c=Draft.captain(self,team)
		if not c:continue
		var free=FLEET.FUNDS[budget]-FLEET.spent(c.roster)
		var add=Draft.cheapest(c.nation)
		if recruit.profile in FLEET.pool(c.nation,true) and FLEET.COST[recruit.profile]<=free:add=recruit.profile
		if FLEET.COST[add]>free:continue
		var team_roster=c.roster.duplicate()
		team_roster.append(add)
		if Draft.apply(self,c,c.nation,team_roster,false)=="" and Draft.recruit(self,recruit,team,nation,recruit.profile):return true
	return false

func configure(map_id:int,seconds:int,level:int)->String:
	if not hosting or state!="lobby":return "仅房主可调整房间设置"
	if map_id<0 or map_id>=g.MAPS.size() or seconds not in FLEET.TIMES or level<0 or level>=FLEET.FUNDS.size():return "房间设置无效"
	# Stage both sides first. A lower budget may remove AI seats, never
	# displace a driver or partially commit a failed change.
	var edits=[]
	for team in 2:
		var chief=Draft.captain(self,team)
		if not chief or FLEET.spent(chief.roster)<=FLEET.FUNDS[level]:continue
		var crew=Draft.members(self,team)
		var taken=crew.map(func(p):return p.slot)
		var ids=chief.roster.duplicate()
		for i in range(ids.size()-1,0,-1):
			if i not in taken:ids.remove_at(i)
			if FLEET.spent(ids)<=FLEET.FUNDS[level]:break
		if FLEET.spent(ids)>FLEET.FUNDS[level]:return "真人座车已超出该预算，请先调整座车"
		edits.append([chief,ids])
	arena=map_id
	duration=seconds
	budget=level
	for edit in edits:Draft.apply(self,edit[0],edit[0].nation,edit[1],false)
	_broadcast_room()
	return ""

func autofill(nation:int,profile:int):
	if nation<0 or nation>=FLEET.EXTENDED_GROUPS.size() or profile not in FLEET.pool(nation,true):return
	var me=player(my_id)
	if not me or not me.captain:return
	var count=Draft.members(self,me.team).size()
	var roster=FLEET.roster(nation,budget,randi(),profile,true)
	if roster.size()<count:
		# Repeating random rolls could reject affordable four-player lineups.
		var cheap=Draft.cheapest(nation)
		roster.clear()
		roster.append(profile)
		while roster.size()<FLEET.MAX_TEAM and FLEET.spent(roster)+FLEET.COST[cheap]<=FLEET.FUNDS[budget]:
			roster.append(cheap)
		if roster.size()<count:
			status="点数不足以保留全部玩家，请选择更便宜的座车或提高预算"
			return
	choose_team(nation,roster,false)

func choose_team(nation:int,roster:Array,ready:bool):
	if state!="lobby":return
	var me=player(my_id)
	if not me:return
	status=Draft.apply(self,me,nation,roster,ready)
	if status!="":return
	if hosting:_broadcast_room()
	else:
		_revision+=1
		send(1,["squad",nation,roster,ready,_formation_id,_revision])

func choose_seat(slot:int,ready:bool):
	if state!="lobby" or hosting:return
	var me=player(my_id)
	if not me:return
	status=Draft.pick(self,me,slot,ready)
	if status!="":return
	_revision+=1
	send(1,["seat",slot,ready,_formation_id,_revision])

func change_side():
	if state=="lobby" and not hosting:send(1,["side"])

func can_start()->bool:
	return hosting and state=="lobby" and players.size()>=2 and Draft.balanced(self)

func launch():
	if not can_start():return
	var blue=Draft.captain(self,0)
	var red=Draft.captain(self,1)
	for p in players:p.code=(32 if p.team==0 else 61)+p.slot
	_config={"arena":arena,"budget":budget,"time_limit":duration,"roster_seed":randi()&0x7fffffff,"hard":g.hard,"friendly_fire":g.friendly_fire,"points_mode":true,"paint":g.paint,"rival_paint":g.rival_paint,"own_side":blue.nation,"enemy_side":red.nation,"teams":[blue.roster,red.roster]}
	_broadcast_room()
	for p in players:
		if p.id!=1:send(p.id,["load",_config])
	peer.host.flush()
	_load()
	_loaded[1]=true

func _load():
	state="loading"
	_load_complete=false
	_sync_attempts=0
	_reported_load=0
	status="正在载入战区"
	_started=Time.get_ticks_msec()
	for k in _config:
		if k=="teams":continue
		_saved[k]=g.get(k)
		g.set(k,_config[k] if _config[k] is bool else int(_config[k]))
	g.skirmish=true
	g.large=true
	g.campaign=false
	g.defense=false
	g.east=g.arena==1
	g.prepare(false)
	match_room=MatchRoom.new()
	match_room.setup(self)
	g.mode="friends"
	g.cursor=0
	g.aim_camera(.1)
	_load_complete=true
	_last_beat=Time.get_ticks_msec()
	if not hosting:
		# Establish independent compression and effect channels before spawn.
		send(1,["link",1])
		send(1,["loaded"])
		peer.host.flush()
	_trace_stage("loaded")

func _trace_stage(action:String):
	print("Deployment ",action," role=","host" if hosting else "guest"," elapsed_ms=",Time.get_ticks_msec()-_started," retry=",_sync_attempts)

func loaded_count()->int:
	return _loaded.size() if hosting else _reported_load

func loading_hint()->String:
	var waiting=[]
	if hosting:
		for p in players:
			if p.online and not _loaded.has(p.id):waiting.append(p.nick)
		if waiting.size()>0:return "等待载入    "+str(waiting[0])+(" 等 %d 人"%waiting.size() if waiting.size()>1 else "")
	if not _load_complete:return "正在载入本机战场"
	return "本机已载入    /    正在同步出生点" if _sync_attempts<2 else "本机已载入    /    正在自动重试同步"

func draft():
	g.roster_own.assign(_config.teams[0])
	g.roster_enemy.assign(_config.teams[1])

func _open_spawns(locked:=false,remaining:=PICK_MS):
	_trace_stage("deploy")
	state="deploying"
	_stage_time=Time.get_ticks_msec()-PICK_MS+clampi(remaining,0,PICK_MS)
	_pending_pick=Vector2.INF
	spawn_locked=locked
	g.mode="insertion"
	g.cursor=0
	g.hide_ui=false
	g.fx.process_mode=Node.PROCESS_MODE_DISABLED
	g.insertion.open(g)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	status="等待其他车长部署" if locked else "选定出发位置，倒计时结束后自动部署"
	if hosting:
		for p in players:
			if p.id!=1 and p.online and _loaded.has(p.id):_send_map(p)

func confirm_start():
	if spawn_locked or state!="deploying":return
	var at=g.insertion.position
	if not at.is_finite():return
	spawn_locked=true
	status="等待其他车长部署"
	if hosting:_place(player(1),Vector2(at.x,at.z))
	else:
		status="正在确认出生点"
		_pending_pick=Vector2(at.x,at.z)
		send(1,["deploy",at.x,at.z])

func _send_map(p,repeat_map:=false):
	# Recovery copies use the independent snapshot lane. Do not wait behind
	# the same blocked reliable queue that carried the original invitation.
	var left=maxi(0,PICK_MS-(Time.get_ticks_msec()-_stage_time))
	send(p.id,["deploy",starts.has(p.code),left],repeat_map)
	if starts.has(p.code):_send_lock(p,repeat_map)

func _send_lock(p,retry:=false):
	var point=starts[p.code]
	send(p.id,["lock",true,"等待其他车长部署",point.position.x,point.position.z,point.target],retry)

# A retry must never reattach a driver, reset ammunition or discard input.
func _send_go(p):
	_pending_go[p.id]=Time.get_ticks_msec()
	if enhanced.has(p.id) and not _linked.has(p.id):send(p.id,["link",1])
	send(p.id,["go",match_room.seats[p.code].round_kind])

func _host_heartbeat(p,now:int):
	if state in ["loading","deploying","battle"] and not _loaded.has(p.id):
		# load is accepted in the lobby only. Remain on the reliable channel
		# so it is ordered after the seat assignment on a fresh connection.
		send(p.id,["load",_config])
	elif state=="loading":
		send(p.id,["ping",_loaded.size()])
	elif state=="deploying":
		# A Preview 2 guest must see the reliable link negotiation first.
		_send_map(p,_linked.has(p.id))
	elif state=="battle":
		if not _pending_go.has(p.id):return
		if now-_pending_go[p.id]>10000:
			_pending_go.erase(p.id)
			return
		send(p.id,["go",match_room.seats[p.code].round_kind],_linked.has(p.id))
	else:send(p.id,["ping"])

func _guest_heartbeat():
	if state=="loading" and _load_complete:
		_sync_attempts+=1
		if _sync_attempts in [2,5,15,30]:_trace_stage("waiting_for_deploy")
		send(1,["loaded"])
	elif state=="deploying" and _pending_pick.is_finite():
		send(1,["deploy",_pending_pick.x,_pending_pick.y],enhanced.has(1))
	else:send(1,["ping"])

func _place(p,q:Vector2):
	if starts.has(p.code):
		if p.id!=1 and p.online:_send_lock(p)
		return
	var tank=match_room.units[p.code]
	var north=p.team==1
	var point=g.insertion.validate_start(g,tank,q,north) if q.is_finite() else {}
	if point.is_empty():point=g.insertion.default_start(g,tank,north,q)
	var locked=not point.is_empty()
	var msg="等待其他车长部署" if locked else "附近有车辆或障碍，请换一个位置"
	if locked:
		starts[p.code]=point
		g.redeploy(tank,point.position,point.heading)
		if p.id==1:g.insertion.apply_start(g,point.position,point.target)
	if p.id==1:
		spawn_locked=locked
		status=msg
	elif p.online:
		if locked:_send_lock(p)
		else:send(p.id,["lock",false,msg])

func _go():
	_trace_stage("go")
	_pending_pick=Vector2.INF
	state="battle"
	spawn_locked=false
	g._enter_play()
	g.message("好友联机    /    N 查看车组    /    队长按 5 选点，3 推进，7 自主",4.)
	if hosting:
		# Acknowledging deployment is not enough: a delayed reliable "go"
		# can otherwise leave one crew on the map while the others fire.
		_arrival_deadline=Time.get_ticks_msec()+ARRIVAL_LIMIT_MS
		for p in players:
			if p.id!=1 and p.online and _loaded.has(p.id):
				_arrivals[p.id]=true
				match_room.attach(p)
				_send_go(p)
			elif p.id!=1:
				g.ops._dispatch(match_room.units[p.code],starts[p.code].target,false)
		match_room.push(true)

func _host_packet(id:int,d:Array):
	if d[0]=="hello":
		_accept(id,d)
		return
	var p=player(id)
	if not p:return
	match d[0]:
		"link":
			if d.size()==2 and d[1]==1 and state in ["loading","deploying","battle"] and not _loaded.has(id):
				enhanced[id]=true
				send(id,["link",1])
		"linked":
			if d.size()==1 and p.online and enhanced.has(id):_linked[id]=true
		"leave":
			_lost(id)
			_kick_list[id]=Time.get_ticks_msec()+100
		"squad","seat":
			if state!="lobby" or not d[-1] is float or d[-1]<=p.revision:return
			var reason="编队请求无效"
			p.revision=int(d[-1])
			if d.size()>=5 and d[-3] is bool and d[-3] and d[-2]!=_formation_id:
				reason="编队已变更，请核对后重新准备"
			elif d[0]=="squad" and d.size()==6 and d[1] is float and d[2] is Array and d[3] is bool:
				reason=Draft.apply(self,p,int(d[1]),d[2],d[3])
			elif d[0]=="seat" and d.size()==5 and d[1] is float and d[2] is bool:
				reason=Draft.pick(self,p,int(d[1]),d[2])
			if reason!="":send(id,["notice",reason])
			_broadcast_room()
		"side":
			if state!="lobby" or p.captain:return
			if not Draft.recruit(self,p,1-p.team,p.nation,p.profile):
				send(id,["notice","对方编队已满，每队最多 4 名真人"])
			_broadcast_room()
		"deploy":
			if state=="deploying" and p.online and _loaded.has(id) and d.size()==3 and d[1] is float and d[2] is float:
				_place(p,Vector2(d[1],d[2]))
		"loaded":
			if d.size()!=1 or not p.online or state not in ["loading","deploying","battle"] or _loaded.has(id):return
			_loaded[id]=true
			if state=="deploying":_send_map(p)
			if state=="battle":
				match_room.attach(p)
				_send_go(p)
				match_room.push(true)
		"on_field":
			if state=="battle" and _loaded.has(id) and d.size()==1:
				_arrivals.erase(id)
				_pending_go.erase(id)
		"action":
			if state=="battle" and _loaded.has(id):match_room.action(p,d)

func _guest_packet(d:Array):
	match d[0]:
		"link":
			if state in ["loading","deploying","battle"] and d.size()==2 and d[1]==1:
				enhanced[1]=true
				send(1,["linked"])
		"ping":
			if state=="loading" and d.size()==2 and d[1] is float:_reported_load=clampi(int(d[1]),0,players.size())
		"bye":_fail(str(d[1]))
		"swap_reply":
			if state=="battle" and d.size()==2:g.switcher.notice(str(d[1]))
		"notice":
			if d.size()==2:
				status=str(d[1])
				if state=="battle":g.event(status)
		"deploy":
			if state=="loading" and _load_complete and d.size()>=2 and d[1] is bool:
				var remaining=int(d[2]) if d.size()==3 and d[2] is float else PICK_MS
				_open_spawns(d[1],remaining)
		"lock":
			if state=="deploying" and d.size() in [3,6] and d[1] is bool:
				if not d[1] and not _pending_pick.is_finite():return
				_pending_pick=Vector2.INF
				spawn_locked=bool(d[1])
				status=str(d[2])
				if spawn_locked and d.size()==6:g.insertion.apply_start(g,g.field.pos(d[3],d[4]),int(d[5]))
		"room":
			if d.size()!=6 or not d[3] is Array:return
			if state=="lobby" and (arena!=int(d[1]) or duration!=int(d[2]) or budget!=int(d[4])):
				status="房主已更新对局设置，请重新确认编队"
			_formation_id=int(d[5])
			budget=clampi(int(d[4]),0,2)
			arena=int(d[1])
			duration=int(d[2])
			var previous:Variant=player(my_id)
			players=d[3]
			for p in players:
				for k in ["id","team","profile","code","nation","slot","revision"]:p[k]=int(p[k])
				for i in p.roster.size():p.roster[i]=int(p.roster[i])
				if p.id==my_id and previous and p.revision<_revision:
					for key in ["team","profile","ready","slot","roster","nation"]:p[key]=previous[key]
			if state=="connecting":
				state="lobby"
				status="已加入房间，选好座车后准备"
		"load":
			if state!="lobby" or d.size()!=2 or not d[1] is Dictionary:return
			_config=d[1]
			_load()
		"go":
			if state in ["loading","deploying"] and d.size()==2 and d[1] in [0,1,0.,1.]:
				g.round_kind=int(d[1])
				_go()
			elif state=="battle" and match_room.last_seq>=0:
				send(1,["on_field"])
		"site":
			if state in ["loading","deploying","battle"] and match_room:match_room.receive_site(d)
		"event":
			if state=="battle":match_room.effect(d)
		"final":
			if state=="loading":
				# Older hosts can finish while this client is still reloading.
				_fail(MATCH_OVER)
				return
			if state=="battle":
				if g.mode=="pause":g.mode="play"
				match_room.end_stats(d)
				g.ops.draw=g.ops.score[0]==g.ops.score[1]
				g.finish_battle(g.ops.score[0]>g.ops.score[1],"时间到   %d  /  %d"%g.ops.score)
				state="result"
				send(1,["received"])
				peer.host.flush()

func _receive(id:int,bytes:PackedByteArray):
	rx+=bytes.size()
	if bytes.is_empty() or bytes.size()>4096 or _kick_list.has(id):return
	if hosting and not _links.has(id):return
	if not hosting and id!=1:return
	_links[id]=Time.get_ticks_msec()
	if bytes[0]==0x57:
		if state!="battle":return
		if hosting:
			if _loaded.has(id) and player(id):match_room.receive_input(player(id),bytes)
		else:match_room.receive_world(bytes)
		return
	if bytes[0]!=91 or (hosting and bytes.size()>512):return
	var data=JSON.parse_string(bytes.get_string_from_utf8())
	if not data is Array or data.is_empty() or not data[0] is String:return
	if hosting:_host_packet(id,data)
	else:_guest_packet(data)

func ready_ack()->PackedByteArray:
	return JSON.stringify(["received"]).to_utf8_buffer()

func awaiting_result()->bool:
	return state=="result" and hosting and not _closing.is_empty() and Time.get_ticks_msec()<_grace

func poll():
	if not peer:return
	if state=="result":
		# Keep ENet alive for acknowledgements and retransmission, even when
		# the host is already reading their scorecard.
		if peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:return
		peer.poll()
		for i in mini(peer.get_available_packet_count(),128):
			var id=peer.get_packet_peer()
			var b=peer.get_packet()
			if hosting and b==ready_ack():_closing.erase(id)
			elif hosting and _links.has(id) and not player(id) and not _kick_list.has(id):
				_deny(id,MATCH_OVER)
		return
	peer.poll()
	var now=Time.get_ticks_msec()
	if not hosting:
		if peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
			_fail("连接已断开，可用原昵称和地址重新加入")
			return
		if not _hello and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
			my_id=peer.get_unique_id()
			send(1,["hello",VERSION,nick,_ticket,g.roster_own[0]])
			_hello=true
			_links[1]=now
	# A stalled guest can receive a whole backlog of superseded poses.
	# Collapse only adjacent ordered unreliable frames. Preserve control
	# messages, combat events and the reliable final snapshot in order.
	var pending=PackedByteArray()
	for i in mini(peer.get_available_packet_count(),128):
		var id=peer.get_packet_peer()
		var fast=not hosting and state=="battle" and id==1 and peer.get_packet_mode()==MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
		var bytes=peer.get_packet()
		if fast and bytes.size()>=4 and bytes[0]==0x57:
			rx+=pending.size()
			pending=bytes
			continue
		if not pending.is_empty():
			_receive(1,pending)
			pending=PackedByteArray()
		_receive(id,bytes)
		if not peer or state=="result":return
	if not pending.is_empty():_receive(1,pending)
	if not hosting:
		# Heartbeats prove the link is alive, not that the phase advanced.
		if (state=="loading" and now-_started>LOAD_WAIT_MS+SYNC_GRACE_MS) or (state=="deploying" and now-_stage_time>PICK_MS+SYNC_GRACE_MS):
			_trace_stage("timeout_"+state)
			_fail("部署同步超时，请用原昵称和地址重新加入")
			return
		var limit=40000 if state=="loading" else 10000
		if now-_links.get(1,_started)>limit:
			_fail("连接超时，核对双方共享权限、Preview 2 版本与房主 UDP 32445 入站")
			return
	elif state=="loading":
		# The room's original deadline must not disconnect someone who
		# has just rejoined. Late loaders get the remaining selection time.
		var ready=true
		for p in players:
			if p.online and not _loaded.has(p.id):ready=false
		if ready or now-_started>=LOAD_WAIT_MS:_open_spawns()
	elif state=="deploying":
		var all_ready=true
		for p in players:
			if starts.has(p.code):continue
			if not p.online or now-_stage_time>=PICK_MS:
				_place(p,Vector2.INF)
			if not starts.has(p.code):all_ready=false
		if all_ready:_go()
		elif now-_stage_time>PICK_MS+5000:
			_fail("战区没有安全部署点，请重新建房")
			return
	if now-_last_beat>1000:
		_last_beat=now
		if hosting:
			for id in _links.keys():
				if _kick_list.has(id):continue
				if now-_links[id]>(40000 if state=="loading" or (state in ["battle","deploying"] and not _loaded.has(id)) else 8000):
					_drop(id)
				elif state!="battle" or not _loaded.has(id) or _pending_go.has(id):
					var p=player(id)
					if p and p.online:_host_heartbeat(p,now)
		elif _hello and state!="battle":_guest_heartbeat()
	if hosting:
		for id in _kick_list.keys():
			if now>=_kick_list[id]:_drop(id)

func _drop(id:int):
	_lost(id)
	peer.disconnect_peer(id,true)

func advance(dt:float,gas:float,steer:float,brake:bool,trigger:bool,repair:bool,save:bool):
	if hosting:
		if not _arrivals.is_empty():
			if Time.get_ticks_msec()<_arrival_deadline:
				# Keep producing independent frames even while the clock is
				# held. A lost first snapshot cannot deadlock the next one.
				match_room.interval+=dt
				if match_room.interval>=1./MatchRoom.HZ:
					match_room.interval=fmod(match_room.interval,1./MatchRoom.HZ)
					match_room.push(false)
				return
			_arrivals.clear()
		g.simulation(dt,gas,steer,brake,trigger,repair,save)
		match_room.after_step(dt)
		if g.mode in ["win","draw","loss"]:
			for p in players:
				if p.id==1 or not p.online:continue
				_closing[p.id]=true
				if not _loaded.has(p.id):
					# load, go, the last full world and final share a reliable
					# channel. A late returner can finish without taking over AI.
					_loaded[p.id]=true
					send(p.id,["go",match_room.seats[p.code].round_kind])
			_grace=Time.get_ticks_msec()+2700
			match_room.finish()
			peer.host.flush()
			state="result"
	else:match_room.present(dt,gas,steer,brake,trigger,repair,save)
