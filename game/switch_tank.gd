extends RefCounted
## A player keeps the same vehicle number, crew, location and damage history.
## The host reserves a donor or unspent points until a dead player's return.
const F=preload("res://fleet.gd")
var _requests:={}
var _choice:=-1
var _was_alive:=false
var _note:=""
var _note_until:=0

func reset():
	_requests.clear()
	_choice=-1
	_note=""
	_note_until=0

func pending(_g,u)->int:
	return _requests[u.code].profile if _requests.has(u.code) else -1

func sync_pending(g,u,id:int):
	if pending(g,u)==id:return
	if id>=0 and id<F.CODE.size():
		_requests[u.code]={"profile":id,"donor":-1,"cost":0,"enemy":u.enemy}
	else:_requests.erase(u.code)

func _player(g,u)->bool:
	if u==g.hero or u.remote_control:return true
	if g.net.state=="battle":
		for p in g.net.players:
			if p.code==u.code:return true
	return false

func _nation(g,u)->int:
	return g.enemy_side if u.enemy else g.own_side

func _balance(g,u)->int:
	if g.net.state=="idle" and g.manual_enabled and g.manual_unlimited:return -1
	var available:int=F.FUNDS[g.budget]
	for v in g.units:
		if v.enemy==u.enemy:available-=F.COST[v.profile]
	for code in _requests:
		var r=_requests[code]
		if code!=u.code and r.enemy==u.enemy:available-=r.cost
	return maxi(available,0)

func _reserved(code:int,except:int)->bool:
	for key in _requests:
		if key!=except and _requests[key].donor==code:return true
	return false

func _plan(g,u,id:int)->Dictionary:
	if id not in F.pool(_nation(g,u),g.theater()):return {}
	# A crew only changes between ship and tank ashore, after a loss.
	var transfer:bool=F.naval(id)!=F.naval(u.profile)
	if transfer and u.alive:return {}
	var donor=null
	if id!=u.profile:
		for v in g.units:
			if v.enemy!=u.enemy or v.profile!=id or _player(g,v) or _reserved(v.code,u.code) or transfer and v.alive:continue
			# Prefer an empty seat, otherwise the healthiest available donor.
			if not donor or not v.alive or v.hp/v.max_hp>donor.hp/donor.max_hp:donor=v
			if not v.alive:break
	var extra:int=0 if donor else maxi(0,F.COST[id]-F.COST[u.profile])
	var left:=_balance(g,u)
	if left>=0 and extra>left:return {}
	return {"profile":id,"donor":donor.code if donor else -1,"cost":extra,"enemy":u.enemy}

func _blocked(g,u)->String:
	if not u.alive:return "" if g.ops.respawns.has(u) else "等待复活倒计时"
	if absf(u.speed)>.35 or absf(u.turn)>.1:return "停车后才能换车"
	var pilot=g.net.match_room.remotes.get(u) if g.net.hosting and g.net.match_room else null
	var hit:float=pilot.hit if pilot else g.under_fire
	var fixing:float=pilot.fixing if pilot else g.service
	if hit>0. or u.recoil_age<1. or u.stagger>0. or u.suppress>0. or u.danger_left>0. or fixing>0.:
		return "脱离战斗并结束维修后换车"
	if u.naval:return "" if g.sea and g.sea.dock(u)==4 else "返回己方锚地停船后换舰"
	for i in 4:
		if u.position.distance_squared_to(g.ops.locations[i])>g.ops.RADIUS*g.ops.RADIUS:continue
		if g.ops.spawn_status(i,u.enemy)==g.ops.SpawnStatus.READY:return ""
		return "需要控制据点并清除附近敌车"
	return "驶入安全的己方据点停车，或在阵亡后换车"

func apply(g,u,id:int)->String:
	if not g.skirmish or g.campaign or not g.ops or g.ops.remaining<=0.:return "仅自由作战可更换车辆"
	if g.net.state!="idle" and (not g.net.hosting or g.net.state!="battle"):return "等待房主确认"
	if u not in g.units or not _player(g,u):return "座车不可用"
	if id==u.profile:
		_requests.erase(u.code)
		return ""
	var reason:=_blocked(g,u)
	if reason!="":return reason
	if u.alive and F.naval(id)!=F.naval(u.profile):return "舰艇与坦克只能在阵亡后互换"
	var plan:=_plan(g,u,id)
	if plan.is_empty():return "该车型不可用，请检查阵营与编队余点"
	if not u.alive:
		_requests[u.code]=plan
		return ""
	return _exchange(g,u,plan)

func _exchange(g,u,plan:Dictionary)->String:
	if plan.donor>=0:
		var donor=null
		for v in g.units:
			if v.code==plan.donor:donor=v
		if not donor or _player(g,donor) or donor.enemy!=u.enemy or donor.profile!=plan.profile:
			return "预留座车不可用"
		sync_profile(g,donor,u.profile)
	sync_profile(g,u,plan.profile)
	return ""

func on_return(g,u):
	if not _requests.has(u.code):return
	var plan=_requests[u.code]
	_requests.erase(u.code)
	var reason:=_exchange(g,u,plan)
	if reason!="" and u==g.hero:g.event(reason,2)

func sync_profile(g,u,id:int):
	if id==u.profile or id<0 or id>=F.CODE.size():return
	var health:float=u.hp/u.max_hp
	var transfer:bool=F.naval(id)!=F.naval(u.profile)
	var parts:=[]
	var timers:Array=u.recover_left.duplicate()
	for i in 4:parts.append(u.part_hp[i]/u.part_cap(i))
	u.configure(id)
	u.hp=health*u.max_hp if u.alive else 0.
	for i in 4:
		u.set_part(i,parts[i]*u.part_cap(i))
		if u.wear[i]==3:u.recover_left[i]=timers[i]
	if transfer and not u.alive:u.model.visible=false
	u.speed=clampf(u.speed,-minf(u.max_speed*.75,5.3),u.max_speed)
	u.recoil_age=9.
	u.recoil=0.
	# Switching is never a faster way to reload.
	var cycle:float=F.CYCLE[id]*u.cycle_scale()*(1.06 if g.hard else 1.)
	u.cooldown=maxf(u.cooldown,cycle)
	u.reload_cue=false
	if u==g.hero:
		if transfer:g.ammo=F.rounds(id)
		g.ammo=mini(g.ammo,F.rounds(id))
		g.max_reload=u.cooldown
		g.zoom=0
		g.scanning=false
		g.aim_yaw=u.yaw
		g.aim_el=-.045
		g.firing=false
		g.pressed_for=0.
		g.trigger_held=false
		g.quiet=.3
		u.model.visible=true
	if g.net.state=="battle":
		for p in g.net.players:
			if p.code==u.code:p.profile=id
		if g.net.hosting and g.net.match_room:
			var pilot=g.net.match_room.seats.get(u.code)
			if pilot:
				pilot.reload_time=u.cooldown
				pilot.ammo=F.rounds(id) if transfer else mini(pilot.ammo,F.rounds(id))
				pilot.order.clear()
				pilot.tap_pending=false

func _step(g,step:int):
	var pool:=F.pool(g.own_side,g.theater())
	var start:int=pool.find(_choice if _choice>=0 else g.hero.profile)
	for k in range(1,pool.size()+1):
		var id:int=pool[posmod(start+k*step,pool.size())]
		if id==g.hero.profile and pending(g,g.hero)<0:continue
		if not _plan(g,g.hero,id).is_empty():
			_choice=id
			_was_alive=g.hero.alive
			return
	_choice=-1
	notice("编队余点不足，且没有可交换的友军车型")

func notice(s:String):
	_note=s
	_note_until=Time.get_ticks_msec()+2100

func handle(g,e)->bool:
	if not g.skirmish or g.campaign or not g.ops or g.mode!="play":return false
	if g.hero.alive and (g.hide_ui or g.show_map or Input.is_key_pressed(KEY_N)):
		_choice=-1
		return false
	if _choice>=0 and _was_alive!=g.hero.alive:_choice=-1
	if not e is InputEventKey or not e.pressed or e.echo:return false
	if _choice<0 and e.keycode!=KEY_B:return false
	match e.keycode:
		KEY_B,KEY_RIGHT,KEY_LEFT:
			_note_until=0
			_step(g,-1 if e.keycode==KEY_LEFT else 1)
		KEY_ESCAPE:_choice=-1
		KEY_ENTER,KEY_KP_ENTER:
			if g.net.state=="battle" and not g.net.hosting:
				g.net.send(1,["action","swap",_choice])
				notice("已请求换车，等待房主确认")
			else:
				var reason:=apply(g,g.hero,_choice)
				if reason!="":notice(reason)
				elif g.hero.alive:notice("已更换为 "+F.CODE[_choice])
			_choice=-1
		_:return false
	return true

func draw(ui,g):
	if not g.skirmish or g.campaign or not g.ops:return
	var u=g.hero
	if _choice>=0 and _was_alive!=u.alive:_choice=-1
	if u.alive and (g.hide_ui or g.show_map or Input.is_key_pressed(KEY_N)):return
	var x:float=ui.C.x-348.
	var y:float=100. if u.alive else ui.C.y-386.
	if _choice<0:
		var hint:=""
		if not u.alive:
			var queued:=pending(g,u)
			hint=("下次出车   "+F.CODE[queued] if queued>=0 else "复活座车   "+F.CODE[u.profile])+"      /      B  换车"
		elif g.ops.supply_site>=0:hint="B    更换座车"
		if _note_until>Time.get_ticks_msec():hint=_note
		if hint!="":
			var w:float=ui.BOLD.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+44.
			ui.panel(ui.C.x-w*.5,y,w,38,Color(ui.DEEP,.90))
			ui.text_at(hint,ui.C.x,y+26,19,ui.GOLD,ui.BOLD,1)
		return
	var plan:=_plan(g,u,_choice)
	var warning:=_blocked(g,u)
	var tag:="停车换车" if u.alive else "复活换车"
	if plan.is_empty():warning="车型已被预留"
	elif _choice==u.profile:tag="取消换车"
	elif plan.donor>=0:tag+="    /    与 %d 号车交换"%plan.donor
	else:tag+="    /    使用编队预算"
	ui.panel(x,y,696,126,Color(ui.DEEP,.97))
	ui.panel(x,y,4,126,ui.GOLD)
	ui.text_at(tag,x+22,y+30,17,ui.CYAN,ui.BOLD)
	ui.text_at("B  切换     Enter  确认     Esc  关闭",x+674,y+30,17,ui.PAPER,ui.REG,2)
	ui.line(x+20,y+44,x+675,y+44,ui.hair)
	ui.text_at(F.NAME[_choice],x+22,y+80,25,ui.GOLD,ui.BOLD)
	ui.text_at("%d 点   /   %d HP   /   %d km/h"%[F.COST[_choice],F.HP[_choice],F.SPEED[_choice]],x+674,y+79,19,ui.PAPER,ui.REG,2)
	var hint:="保留当前耐久比例和部件损伤，换车后重新装填" if u.alive else "复活倒计时继续，换车与复活点可分别选择"
	ui.text_at(warning if warning!="" else hint,x+22,y+110,17,ui.RUST if warning!="" else ui.DULL,ui.REG)
