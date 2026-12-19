extends RefCounted
## Room setup uses the menu canvas. Only the two text inputs are native
## controls, so the OS supplies selection, IME, paste and keyboard shortcuts.
const Fleet=preload("res://fleet.gd")
const JOIN=["昵称","绑定地址","创建房间","房主地址","粘贴","加入房间","返回编队"]
const COMPOSE=0
const SEAT=1
const READY=2
const COPY=3
const FILL=4
const KEEP=5
const ROW=6
const PAGE_SIZE=5
const OWN_PAGE="我方翻页"
const OTHER_PAGE="对方翻页"
const GARAGE="车辆库"
const SETTINGS=["战区","对战时长","双方预算"]
const W=1290.
const HALF=632.
var nick_edit:LineEdit
var address_edit:LineEdit
var names_font:Font
var addresses=[]
var selected_ip=0
var state=""
var previous_cursor=0
var local_notice=""
var notice_until=0
var status_seen=""
# Only the five models visible on a page are navigable. Page changes never
# update a roster or invalidate a ready player.
var pages=[0,0]
var focus_keys=[[],[]]
var page_boxes=[Rect2(),Rect2()]

func _visible(nation:int,team:int)->Array:
	var pool=Fleet.pool(nation,true)
	var start=clampi(pages[team],0,_page_count(nation)-1)*PAGE_SIZE
	return pool.slice(start,start+PAGE_SIZE)

func _page_count(nation:int)->int:
	return ceili(float(Fleet.pool(nation,true).size())/PAGE_SIZE)

func _follow_seats(net):
	var me=_me(net)
	if me.is_empty():return
	for team in 2:
		var crew=_crew(net,team)
		if crew.is_empty():
			focus_keys[team]=[]
			pages[team]=0
			continue
		var player=me if team==me.team else crew[0]
		var key=[player.id,player.nation,player.profile]
		if key!=focus_keys[team]:
			focus_keys[team]=key
			var row=Fleet.pool(player.nation,true).find(player.profile)
			pages[team]=maxi(0,floori(float(row)/PAGE_SIZE))

func _page_of(g,index:int)->int:
	if state!="lobby":return -1
	var me=_me(g.net)
	if me.is_empty():return -1
	var labels=choices(g)
	if index<0 or index>=labels.size():return -1
	match labels[index]:
		OWN_PAGE:return me.team
		OTHER_PAGE:return 1-me.team
	return -1

func _turn_page(g,team:int,step:int):
	var net=g.net
	var crew=_crew(net,team)
	if crew.is_empty():return
	var count=_page_count(crew[0].nation)
	if count<=1:return
	pages[team]=posmod(pages[team]+step,count)
	g.cursor=choices(g).find(OWN_PAGE if team==_me(net).team else OTHER_PAGE)
	g.ui.queue_redraw()

func choices(g):
	match g.net.state:
		"idle":return JOIN
		"lobby":
			var me=_me(g.net)
			var items=["阵营" if me.get("captain",false) else "换队","我的座车","前往部署" if g.net.hosting else "准备","复制地址"]
			if me.get("captain",false):
				items.append_array(["自动编队","仅留玩家"])
				for id in _visible(me.nation,me.team):
					items.append_array(["驾驶"+Fleet.CODE[id],"减少","增加"])
			elif not me.is_empty():
				for id in _visible(me.nation,me.team):items.append("驾驶"+Fleet.CODE[id])
			if not me.is_empty():
				if _page_count(me.nation)>1:items.append(OWN_PAGE)
				var others=_crew(g.net,1-me.team)
				if not others.is_empty() and _page_count(others[0].nation)>1:items.append(OTHER_PAGE)
			if g.net.hosting:items.append_array(SETTINGS)
			items.append(GARAGE)
			items.append("离开房间")
			return items
		"loading":return ["关闭房间" if g.net.hosting else "退出房间"]
		_:return ["返回编队"]

func _make_input(g,label:String,limit:int,index:int)->LineEdit:
	var edit=LineEdit.new()
	edit.placeholder_text=label
	edit.max_length=limit
	edit.caret_blink=true
	edit.add_theme_font_override("font",names_font if index==0 else g.ui.mono)
	edit.add_theme_font_size_override("font_size",22)
	edit.add_theme_color_override("font_color",g.ui.PAPER)
	edit.add_theme_color_override("font_placeholder_color",Color(g.ui.DULL,.81))
	edit.add_theme_color_override("caret_color",g.ui.GOLD)
	edit.add_theme_color_override("selection_color",Color("#39617a"))
	for key in ["normal","focus"]:
		var bg=StyleBoxFlat.new()
		bg.bg_color=Color("#102127")
		bg.content_margin_left=15.
		bg.content_margin_right=15.
		bg.set_border_width_all(2 if key=="focus" else 1)
		bg.border_color=g.ui.GOLD if key=="focus" else Color(g.ui.CYAN,.45)
		edit.add_theme_stylebox_override(key,bg)
	edit.visible=false
	g.ui.add_child(edit)
	edit.focus_entered.connect(_focus.bind(g,index))
	edit.text_submitted.connect(_submitted.bind(g,index))
	return edit

func _focus(g,index:int):
	g.cursor=index
	g.ui.queue_redraw()

func _submitted(_text:String,g,index:int):
	_blur()
	g.cursor=2 if index==0 else 5
	g.ui.queue_redraw()

func _ensure_inputs(g):
	if is_instance_valid(nick_edit) and nick_edit.get_parent()==g.ui:return
	var font=SystemFont.new()
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","Arial"])
	names_font=font
	nick_edit=_make_input(g,"输入昵称",12,0)
	address_edit=_make_input(g,"输入房主的 IPv4 地址",15,3)

func _blur():
	if nick_edit.has_focus():nick_edit.release_focus()
	if address_edit.has_focus():address_edit.release_focus()

func hide_inputs():
	if is_instance_valid(nick_edit) and nick_edit.visible:
		_blur()
		nick_edit.hide()
		address_edit.hide()

func _sync(g):
	if state==g.net.state:
		if state=="lobby":
			_follow_seats(g.net)
			if g.cursor>=choices(g).size():g.cursor=SEAT
			if g.net.status!=status_seen:
				status_seen=g.net.status
				if not status_seen.is_empty():_notice(status_seen)
		return
	state=g.net.state
	local_notice=""
	status_seen=g.net.status
	hide_inputs()
	if state=="idle":
		addresses=g.net.addresses()
		if addresses.is_empty():addresses=["127.0.0.1"]
		selected_ip=maxi(0,addresses.find(g.net.bind_ip))
		nick_edit.text=g.net.nick
		address_edit.text=g.net.address
		g.cursor=0 if nick_edit.text.is_empty() else 2
	elif state=="lobby":
		focus_keys=[[],[]]
		_follow_seats(g.net)
		g.cursor=COMPOSE
	else:g.cursor=0
	g.ui.queue_redraw()

func open(g):
	previous_cursor=g.cursor
	_ensure_inputs(g)
	state=""
	g.mode="friends"
	g.menu_time=0.
	g.sound.play("click")
	_sync(g)

func _leave(g):
	hide_inputs()
	g.net.close()
	state=""
	if g.skirmish:g.deployment(false)
	else:
		g.mode="deploy"
		g.cursor=previous_cursor
		g.refresh_team()
	g.ui.queue_redraw()

func _me(net)->Dictionary:
	for p in net.players:
		if p.id==net.my_id:return p
	return {}

func _notice(msg):
	local_notice=msg
	notice_until=Time.get_ticks_msec()+2700

func _crew(net,team:int)->Array:
	var result=[]
	for p in net.players:
		if p.team==team:
			if p.captain:result.push_front(p)
			else:result.append(p)
	return result

func _locked(net,p)->bool:
	return p.ready and not net.hosting

# A crew can choose only an empty seat or its current seat. Copies of the
# same model have separate slot numbers and may be occupied simultaneously.
func _free(net,p,slot:int)->bool:
	if slot<=0 or slot>=p.roster.size():return false
	for other in net.players:
		if other.team==p.team and other.id!=p.id and other.slot==slot:return false
	return true

func _cycle_seat(net,p,step:int,profile:int=-1):
	if p.captain:
		var options=Fleet.pool(p.nation,true)
		if profile<0:profile=options[posmod(options.find(p.profile)+step,options.size())]
		if profile==p.profile:return
		var team=p.roster.duplicate()
		var slot=team.find(profile)
		if slot>0:
			team[slot]=team[0]
			team[0]=profile
			net.choose_team(p.nation,team,false)
		elif Fleet.spent(team)-Fleet.COST[p.profile]+Fleet.COST[profile]<=Fleet.FUNDS[net.budget]:
			team[0]=profile
			net.choose_team(p.nation,team,false)
		else:
			net.autofill(p.nation,profile)
		return
	for i in range(1,p.roster.size()):
		var slot=posmod(p.slot+step*i,p.roster.size())
		if _free(net,p,slot) and (profile<0 or p.roster[slot]==profile):
			net.choose_seat(slot,false)
			return
	_notice("暂无可选车位，请队长调整编队")

func _adjust(net,p,profile:int,step:int):
	var team=p.roster.duplicate()
	if step>0:
		if team.size()>=Fleet.MAX_TEAM:
			_notice("编队已满    /    每队最多 %d 辆"%Fleet.MAX_TEAM)
			return
		if Fleet.spent(team)+Fleet.COST[profile]>Fleet.FUNDS[net.budget]:
			_notice("剩余点数不足，请先移除一辆车")
			return
		team.append(profile)
	else:
		var slot=team.rfind(profile)
		if slot<1 or team.size()<=_crew(net,p.team).size():
			_notice("请保留队长座车和每名玩家的车位")
			return
		team.remove_at(slot)
	net.choose_team(p.nation,team,false)

func _setting(g,index:int)->int:
	if state!="lobby" or not g.net.hosting:return -1
	var labels=choices(g)
	return SETTINGS.find(labels[index]) if index>=0 and index<labels.size() else -1

func _in_rows(g,index:int)->bool:
	var me=_me(g.net)
	return me.get("captain",false) and index>=ROW and index<ROW+3*_visible(me.nation,me.team).size()

func _configure(g,setting:int,step:int):
	var net=g.net
	var map_id=net.arena
	var seconds=net.duration
	var level=net.budget
	match setting:
		0:map_id=posmod(map_id+step,g.MAPS.size())
		1:seconds=Fleet.TIMES[posmod(Fleet.TIMES.find(seconds)+step,Fleet.TIMES.size())]
		2:
			# Skip unaffordable lower budgets so browsing never gets stuck.
			for offset in range(1,Fleet.FUNDS.size()):
				var next=posmod(level+step*offset,Fleet.FUNDS.size())
				var msg=net.configure(map_id,seconds,next)
				if msg=="":
					_notice("预算已更新，请双方队长核对编队")
					return
			_notice("当前真人座车超出较低预算，请先调整座车")
			return
	_notice(net.configure(map_id,seconds,level))

func _edit(g,index:int,step:int):
	var net=g.net
	var me=_me(net)
	if me.is_empty():return
	var page_team=_page_of(g,index)
	if page_team>=0:
		_turn_page(g,page_team,step)
		return
	if index==COPY:
		DisplayServer.clipboard_set(net.bind_ip if net.hosting else net.address)
		_notice("房主地址已复制")
		return
	if index==READY:
		if net.hosting:
			if net.can_start():net.launch()
			else:_notice("双方队长就位后，等待所有队员准备")
		elif me.captain:net.choose_team(me.nation,me.roster.duplicate(),not me.ready)
		else:net.choose_seat(me.slot,not me.ready)
		return
	if _locked(net,me):
		_notice("已锁定，请先取消准备")
		return
	if choices(g)[index]==GARAGE:
		g.hangar.enter(g)
		return
	var setting=_setting(g,index)
	if setting>=0:
		_configure(g,setting,step)
		return
	var options=_visible(me.nation,me.team)
	if index==COMPOSE:
		if me.captain:
			var nation=posmod(me.nation+step,Fleet.EXTENDED_SIDES.size())
			net.autofill(nation,Fleet.pool(nation,true)[0])
		else:net.change_side()
	elif index==SEAT:_cycle_seat(net,me,step)
	elif not me.captain:
		var option=index-COPY-1
		if option>=0 and option<options.size():_cycle_seat(net,me,step,options[option])
	elif index==FILL:net.autofill(me.nation,me.profile)
	elif index==KEEP:
		var team=[]
		for player in _crew(net,me.team):team.append(player.profile)
		net.choose_team(me.nation,team,false)
	elif index>=ROW:
		var row=floori((index-ROW)/3.)
		if row>=options.size():return
		match (index-ROW)%3:
			0:_cycle_seat(net,me,step,options[row])
			1:_adjust(net,me,options[row],-1)
			2:_adjust(net,me,options[row],1)

func act(g,index:int,step:int=1):
	_ensure_inputs(g)
	_sync(g)
	var net=g.net
	if index==choices(g).size()-1:
		_leave(g)
		return
	local_notice=""
	if state=="idle":
		match index:
			0,3:
				var edit=nick_edit if index==0 else address_edit
				edit.grab_focus()
				edit.select_all()
			1:selected_ip=posmod(selected_ip+step,addresses.size())
			2:net.host(addresses[selected_ip],nick_edit.text.strip_edges())
			4:
				var copied=DisplayServer.clipboard_get().strip_edges()
				if copied.is_valid_ip_address() and not copied.contains(":"):address_edit.text=copied
				else:local_notice="剪贴板中没有有效的 IPv4 地址"
			5:net.join_room(address_edit.text.strip_edges(),nick_edit.text.strip_edges())
	elif state=="lobby":_edit(g,index,step)
	if local_notice!="":notice_until=Time.get_ticks_msec()+2500
	if g.mode=="friends":_sync(g)
	g.ui.queue_redraw()

func handle(g,e):
	_ensure_inputs(g)
	_sync(g)
	var count=choices(g).size()
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			_leave(g)
			return
		if nick_edit.has_focus() or address_edit.has_focus():
			if e.keycode!=KEY_TAB:return
			_blur()
		match e.keycode:
			KEY_G:
				if state!="lobby":return
				g.choose(choices(g).find(GARAGE))
			KEY_PAGEUP,KEY_PAGEDOWN:
				if state!="lobby":return
				var me=_me(g.net)
				if me.is_empty():return
				_turn_page(g,1-me.team if e.shift_pressed else me.team,1 if e.keycode==KEY_PAGEDOWN else -1)
			KEY_TAB,KEY_DOWN,KEY_UP:
				var back=e.keycode==KEY_UP or (e.keycode==KEY_TAB and e.shift_pressed)
				g.cursor=posmod(g.cursor+(-1 if back else 1),count)
			KEY_RIGHT,KEY_LEFT:
				var step=1 if e.keycode==KEY_RIGHT else -1
				if (state=="idle" and g.cursor==1) or (state=="lobby" and (g.cursor in [COMPOSE,SEAT] or _page_of(g,g.cursor)>=0 or _setting(g,g.cursor)>=0)):g.choose(g.cursor,step)
				elif state=="lobby" and _in_rows(g,g.cursor):
					var action=g.cursor-(g.cursor-ROW)%3+(1 if step<0 else 2)
					g.choose(action)
				else:g.cursor=posmod(g.cursor+step,count)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:g.choose(g.cursor)
			_:return
		g.get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion:
		if nick_edit.has_focus() or address_edit.has_focus():return
		var index=g.ui.hover(e.position)
		if index<0 or index>=count or g.cursor==index:return
		g.cursor=index
	elif e is InputEventMouseButton and e.pressed:
		var index=g.ui.hover(e.position)
		if state=="lobby" and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var me=_me(g.net)
			if not me.is_empty():
				var other=1-me.team
				if page_boxes[other].has_point(e.position):
					_turn_page(g,other,1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
					return
				if (not me.captain or e.shift_pressed) and page_boxes[me.team].has_point(e.position):
					_turn_page(g,me.team,1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
					return
		if state=="idle" and index in [0,3]:return
		if e.button_index==MOUSE_BUTTON_LEFT:_blur()
		if index<0 or index>=count:return
		g.cursor=index
		var selector=(state=="idle" and index==1) or (state=="lobby" and (index in [COMPOSE,SEAT] or _page_of(g,index)>=0 or _setting(g,index)>=0))
		if e.button_index==MOUSE_BUTTON_LEFT:
			var box:Rect2=g.ui.rects[index]
			g.choose(index,-1 if selector and e.position.x<box.get_center().x else 1)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if selector:g.choose(index,1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
			elif state=="lobby" and _in_rows(g,index):
				g.choose(index-(index-ROW)%3+(2 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1))
	else:return
	g.ui.queue_redraw()

func _text(ui,text,x,y,width,fs,color,font,align=0):
	var s:String=text
	while fs>15 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width:fs-=1
	if font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width:
		while s.length()>1 and font.get_string_size(s+"...",HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width:
			s=s.left(s.length()-1)
		s+="..."
	ui.text_at(s,x,y,fs,color,font,align)

func _button(ui,g,id,rect:Rect2,label:String,primary=false,enabled=true,selector=false,font=null):
	ui.rects[id]=rect
	var active=g.cursor==id
	var accent=ui.GOLD if primary or active else ui.CYAN
	var fill=accent if primary else Color(accent,.19 if active else .085)
	var ink=ui.INK if primary else accent if active else ui.PAPER
	if not enabled:
		fill=Color(ui.PAPER,.045)
		ink=Color(ui.DULL,.42) if label in ["−","+"] else ui.DULL
	if active and enabled and primary:fill=ui.PAPER
	ui.draw_rect(rect,fill)
	if not primary or not enabled:
		ui.draw_rect(rect,Color(accent,.98 if active else .26),false,2. if active else 1.)
	var mid:=rect.get_center()
	if selector and enabled:
		ui.text_at("<",rect.position.x+23,mid.y+7,22,accent,ui.mono,1)
		ui.text_at(">",rect.end.x-23,mid.y+7,22,accent,ui.mono,1)
	_text(ui,label,mid.x,mid.y+8,rect.size.x-(86 if selector else 24),22,ink,font if font else ui.BOLD,1)

func _field(ui,g,id,edit:LineEdit,rect:Rect2):
	ui.rects[id]=rect
	edit.position=rect.position
	edit.size=rect.size
	edit.show()
	if g.cursor==id:ui.draw_rect(rect.grow(2),ui.GOLD,false,2.)

func _address_kind(ip:String)->String:
	if ip.begins_with("127."):return "本机"
	if ip.begins_with("100.") and ip.get_slice_count(".")==4:
		var block=int(ip.get_slice(".",1))
		if block>=64 and block<=127:return "Tailscale 网段"
	return "局域网"

func _setup(ui,g,x,y):
	var x2=x+HALF+26.
	ui.text_at("我的昵称",x,y+181,21,ui.PAPER,ui.BOLD)
	_field(ui,g,0,nick_edit,Rect2(x+118,y+143,440,58))
	ui.text_at("1–12 个汉字、英文字母、数字、短横线或下划线。",x+592,y+180,18,ui.DULL)
	for i in 2:
		var at=x if i==0 else x2
		ui.panel(at,y+236,HALF,355,Color(ui.DEEP,.82))
		ui.panel(at,y+236,HALF,3,ui.GOLD if i==0 else ui.CYAN)
		ui.text_at("创建房间" if i==0 else "加入房间",at+26,y+293,29,ui.PAPER,ui.BOLD)
		ui.text_at("HOST" if i==0 else "JOIN",at+HALF-26,y+290,18,ui.GOLD if i==0 else ui.CYAN,ui.mono,2)
	var ip:String=addresses[selected_ip]
	ui.text_at("选择本机绑定地址",x+26,y+338,18,ui.DULL)
	ui.text_at(_address_kind(ip),x+HALF-26,y+338,18,ui.GOLD,ui.BOLD,2)
	_button(ui,g,1,Rect2(x+26,y+355,HALF-52,57),ip,false,true,true,ui.mono)
	var loopback=ip.begins_with("127.")
	ui.text_at("本机地址仅供同一台电脑使用。" if loopback else "将所选地址发给同一网络中的好友。",x+26,y+451,18,ui.GOLD if loopback else ui.PAPER)
	ui.text_at("异地对战请将房主的 Tailscale 设备共享给队友。",x+26,y+485,18,ui.DULL)
	_button(ui,g,2,Rect2(x+26,y+510,HALF-52,56),"建立好友房间",true)
	ui.text_at("房主的 IPv4 地址",x2+26,y+338,18,ui.DULL)
	_field(ui,g,3,address_edit,Rect2(x2+26,y+355,HALF-190,57))
	_button(ui,g,4,Rect2(x2+HALF-150,y+355,124,57),"粘贴")
	ui.text_at("分属两个 Tailscale 网络时，互开房间需双向共享。",x2+26,y+451,18,ui.PAPER)
	ui.text_at("断线后在原设备上用原昵称重新加入。",x2+26,y+485,18,ui.DULL)
	_button(ui,g,5,Rect2(x2+26,y+510,HALF-52,56),"加入好友房间")

func _group(ui,net,x,y,team:int,allied:bool):
	var players=_crew(net,team)
	var col=ui.CYAN if allied else ui.RUST
	ui.panel(x,y,HALF,309,Color(ui.DEEP,.93))
	ui.panel(x,y,HALF,3,col)
	if players.is_empty():return
	var captain=players[0]
	var cost=Fleet.spent(captain.roster)
	if net.match_room and not net.match_room.units.is_empty():
		cost=0
		for tank in net.match_room.units.values():
			if (tank.code>=61)==(team==1):cost+=Fleet.COST[tank.profile]
	ui.text_at(("我方" if allied else "对手")+"    /    "+Fleet.EXTENDED_SIDES[captain.nation],x+24,y+45,25,col,ui.BOLD)
	ui.text_at("%d 名玩家    /    %d 辆    /    %d 点"%[players.size(),captain.roster.size(),cost],x+HALF-24,y+43,18,ui.DULL,ui.REG,2)
	for i in players.size():
		var p=players[i]
		var own=p.id==net.my_id
		var top=y+61+i*47
		ui.line(x+21,top,x+HALF-21,top,ui.hair)
		if own:
			ui.panel(x+21,top+1,HALF-42,45,Color(ui.GOLD,.11))
			ui.panel(x+21,top+1,3,45,ui.GOLD)
		ui.text_at(str(p.code),x+53,top+30,18,ui.GOLD if own else col,ui.BOLD,1)
		_text(ui,p.nick,x+85,top+30,218,19,ui.PAPER,names_font if names_font else ui.REG)
		var current=net.match_room.units.get(p.code) if net.match_room else null
		_text(ui,Fleet.CODE[current.profile if current else p.profile],x+319,top+30,161,18,col,ui.BOLD)
		var status="离线" if not p.online else "队长" if p.captain else "在线"
		var tone=ui.RUST if not p.online else ui.GOLD if p.captain else ui.DULL
		if p.online and not own and (net.hosting or p.id==1):
			var ms=net.latency_ms(p.id)
			if ms>=0:
				status="%d ms"%ms
				tone=ui.CYAN if ms<120 else ui.GOLD if ms<240 else ui.RUST
		ui.text_at(status,x+HALF-27,top+30,17,tone,ui.REG,2)
	ui.line(x+21,y+252,x+HALF-21,y+252,ui.hair)
	ui.text_at("队长    /    "+str(captain.code),x+24,y+286,18,ui.DULL,ui.REG)
	ui.text_at("AI    × %d"%(captain.roster.size()-players.size()),x+HALF-24,y+286,18,col,ui.BOLD,2)

# Both panels can be paged. Only the left roster is editable, even on red.
func _panel(ui,g,x,y,me,team:int):
	var net=g.net
	var mine=me.team==team
	var col=ui.CYAN if team==0 else ui.RUST
	var crew=_crew(net,team)
	var limit=Fleet.FUNDS[net.budget]
	page_boxes[team]=Rect2()
	var caption=("我方" if mine else "对方")+"   /   "+("蓝队" if team==0 else "红队")
	ui.panel(x,y,HALF,524,Color(ui.DEEP,.90))
	ui.panel(x,y,HALF,3,col)
	ui.text_at(caption,x+21,y+38,22,col,ui.BOLD)
	if crew.is_empty():
		ui.text_at("%d 点"%limit,x+HALF-20,y+38,20,ui.DULL,ui.BOLD,2)
		ui.line(x+21,y+56,x+HALF-21,y+56,ui.hair)
		ui.text_at("等待对方队长",x+HALF*.5,y+245,28,ui.PAPER,ui.BOLD,1)
		ui.text_at("将房主地址私发给好友",x+HALF*.5,y+293,19,ui.DULL,ui.REG,1)
		return
	var chief=crew[0]
	var nation=chief.nation
	var members=chief.roster
	var spent=Fleet.spent(members)
	var cap=mine and me.captain
	var editable=mine and not _locked(net,me)
	var ai=members.size()-crew.size()
	ui.text_at("%d 辆    /    AI × %d"%[members.size(),ai],x+194,y+36,18,ui.DULL)
	ui.text_at("%d / %d 点"%[spent,limit],x+HALF-21,y+38,21,ui.RUST if spent>limit else ui.PAPER,ui.BOLD,2)
	ui.panel(x+21,y+50,HALF-42,4,Color(ui.PAPER,.15))
	ui.panel(x+21,y+50,(HALF-42)*minf(1.,float(spent)/limit),4,col)
	if mine:
		var team_label=Fleet.EXTENDED_SIDES[nation] if cap else Fleet.EXTENDED_SIDES[nation]+"  /  换队"
		var vehicle=("座车   " if cap else "%02d 号位   "%(me.slot+1))+Fleet.CODE[me.profile]
		_button(ui,g,COMPOSE,Rect2(x+21,y+70,199,47),team_label,false,editable,cap)
		_button(ui,g,SEAT,Rect2(x+234,y+70,HALF-255,47),vehicle,false,editable,true)
	else:
		ui.text_at(Fleet.EXTENDED_SIDES[nation],x+28,y+101,23,ui.PAPER,ui.BOLD)
		ui.text_at("队长座车    /    "+Fleet.CODE[chief.profile],x+HALF-28,y+101,19,col,ui.BOLD,2)
	var pool=_visible(nation,team)
	if _page_count(nation)>1:
		var page_id=choices(g).find(OWN_PAGE if mine else OTHER_PAGE)
		var counter="%d / %d"%[pages[team]+1,_page_count(nation)]
		_button(ui,g,page_id,Rect2(x+217,y+378,198,36),counter,false,true,true,ui.mono)
		page_boxes[team]=Rect2(x+21,y+130,HALF-42,243)
	for i in pool.size():
		var profile=pool[i]
		var count=members.count(profile)
		var price=Fleet.COST[profile]
		var top=y+130.+i*48.
		var selected=profile==(me.profile if mine else chief.profile)
		var pick=ROW+i*3 if cap else COPY+1+i
		var hover=mine and editable and g.cursor==pick
		var humans=0
		for player in crew:
			if player.profile==profile:humans+=1
		if selected or hover:
			ui.panel(x+21,top,HALF-42,46,Color(ui.GOLD if mine else col,.19 if hover else .10))
			ui.panel(x+21,top,3,46,ui.GOLD if mine else col)
		else:ui.line(x+21,top,x+HALF-21,top,ui.hair)
		if mine:
			ui.rects[pick]=Rect2(x+21,top,421 if cap else HALF-42,46)
		var tint=ui.GOLD if hover or (selected and mine) else ui.PAPER if count>0 else ui.DULL
		_text(ui,Fleet.CODE[profile],x+32,top+30,146,19,tint,ui.BOLD)
		ui.text_at("%d 点"%price,x+252,top+29,17,ui.DULL,ui.REG,2)
		if cap:
			var badge="座车" if selected else "驾驶" if hover else ""
			if badge!="":ui.text_at(badge,x+287,top+29,17,ui.GOLD,ui.BOLD)
			if humans>0:ui.text_at("%d 人"%humans,x+428,top+29,17,ui.DULL,ui.REG,2)
			_button(ui,g,pick+1,Rect2(x+455,top+4,49,38),"−",false,editable and ai>0 and count>int(selected))
			ui.text_at(str(count),x+533,top+31,21,ui.PAPER if count else ui.DULL,ui.BOLD,1)
			_button(ui,g,pick+2,Rect2(x+562,top+4,49,38),"+",false,editable and members.size()<Fleet.MAX_TEAM and price<=limit-spent)
		else:
			if mine:
				var tag="驾驶中" if selected else "可选 %d"%(count-humans) if count>humans else "已满" if count else "未编入"
				ui.text_at(tag,x+316,top+29,17,ui.GOLD if selected else col if count>humans else ui.DULL,ui.REG)
			elif count:
				var drivers="%d 人"%humans if humans else ""
				if count>humans:drivers+=("   /   " if humans else "")+"AI × %d"%(count-humans)
				ui.text_at(drivers,x+316,top+29,17,ui.DULL,ui.REG)
			ui.text_at("× %d"%count,x+HALF-32,top+30,20,col if count else ui.DULL,ui.BOLD,2)
	ui.line(x+21,y+375,x+HALF-21,y+375,ui.hair)
	ui.text_at("成员    /    %d 人"%crew.size(),x+23,y+402,17,col,ui.BOLD)
	ui.text_at("余 %d 点"%(limit-spent),x+HALF-23,y+402,17,ui.GOLD if mine and spent<limit else ui.DULL,ui.REG,2)
	for i in crew.size():
		var p=crew[i]
		var row_y=y+435.+i*26.
		var selected=p.id==net.my_id
		ui.text_at("队长" if p.captain else "%02d 号位"%(p.slot+1),x+23,row_y,16,ui.GOLD if selected else col,ui.BOLD)
		_text(ui,p.nick,x+111,row_y,227,18,ui.PAPER,names_font)
		_text(ui,Fleet.CODE[p.profile],x+356,row_y,147,17,ui.DULL,ui.REG)
		ui.text_at("房主" if p.id==1 else "已准备" if p.ready else "编队中",x+HALF-23,row_y,17,col if p.ready else ui.DULL,ui.BOLD,2)

func _lobby(ui,g,x,y):
	var net=g.net
	var me=_me(net)
	if me.is_empty():return
	var labels=choices(g)
	if net.hosting:
		var first=labels.find(SETTINGS[0])
		_button(ui,g,first,Rect2(x+223,y+39,244,53),g.MAPS[net.arena],false,true,true)
		_button(ui,g,first+1,Rect2(x+478,y+39,136,53),"%d 分"%int(net.duration/60),false,true,true)
		_button(ui,g,first+2,Rect2(x+625,y+39,177,53),"%d 点"%Fleet.FUNDS[net.budget],false,true,true)
	_button(ui,g,labels.find(GARAGE),Rect2(x+655,y+667,164,56),"G   车辆库",false,not _locked(net,me))
	var address=net.bind_ip if net.hosting else net.address
	ui.text_at("房主    "+address,x+W-193,y+75,21,ui.CYAN,ui.REG,2)
	_button(ui,g,COPY,Rect2(x+W-168,y+39,168,53),"复制地址")
	_panel(ui,g,x,y+124,me,me.team)
	_panel(ui,g,x+HALF+26,y+124,me,1-me.team)
	if me.captain:
		var editable=not _locked(net,me)
		_button(ui,g,FILL,Rect2(x+216,y+667,193,56),"自动编队",false,editable)
		_button(ui,g,KEEP,Rect2(x+423,y+667,209,56),"仅留玩家",false,editable and me.roster.size()>_crew(net,me.team).size())
	else:
		ui.text_at("在本队空位中选择座车",x+238,y+702,19,ui.DULL)
	var status="前往部署" if net.hosting else "取消准备" if me.ready else "准备就绪"
	var ready=0
	for p in net.players:
		if p.ready:ready+=1
	ui.text_at("准备   %d / %d"%[ready,net.players.size()],x+W-313,y+703,20,ui.DULL,ui.BOLD,2)
	_button(ui,g,READY,Rect2(x+W-281,y+667,281,56),status,not _locked(net,me),not net.hosting or net.can_start())

func _status(net)->String:
	if local_notice!="" and Time.get_ticks_msec()<notice_until:return local_notice
	if state=="lobby":
		var me=_me(net)
		if me.is_empty():return "正在同步编队"
		if _locked(net,me):return "车位已锁定。等待房主前往部署，双方各自确认出生位置。可继续翻页查看编队。"
		if net.hosting and net.can_start():return "已就绪。点击前往部署，双方各自选择出生位置。"
		if not me.captain:return "点击车型或左右切换空位，准备后锁定。队长调整编队后请重新准备。"
		return "点击车型选择座车，使用 − / + 调整数量。换阵营或换车超出预算时自动重新编队。"
	if not net.status.is_empty():return net.status
	return "房主在自由作战页面选择战区、时长和双方预算。每队一名队长，其他玩家驾驶队内车辆。"

func draw(ui,g):
	_ensure_inputs(g)
	_sync(g)
	var net=g.net
	var x=ui.C.x-W*.5
	var room=state=="lobby"
	var y=ui.C.y-(390. if room else 373.)
	ui.panel(0,0,ui.W,ui.H,Color(ui.DEEP,.83))
	ui.fade("left",0,0,ui.W*.84,ui.H,.66)
	var labels=choices(g)
	ui.rects.resize(labels.size())
	ui.rects.fill(Rect2())
	ui.panel(x,y+8,32,4,ui.GOLD)
	ui.tracked("SKIRMISH    /    PVP",x+47,y+16,16,2.,ui.GOLD,ui.mono)
	ui.text_at("对战编队" if room else "好友对战",x-2,y+87,48,ui.PAPER,ui.BOLD)
	var arena=net.arena if room else g.arena
	var duration=net.duration if room else g.time_limit
	var details=g.MAPS[arena]+"    /    "+ui.timer_label(duration)+"    /    UDP 32445"
	if room and net.hosting:details="房主可调整战区、时长和预算    /    UDP 32445"
	ui.text_at(details,x+W,y+18,18,ui.CYAN,ui.BOLD,2)
	var budget=Fleet.FUNDS[net.budget if room else g.budget]
	if room and net.hosting:
		ui.text_at("玩家  %d / 8    ·    每队最多 4 人"%net.players.size(),x+322,y+18,17,ui.CYAN,ui.BOLD)
	else:ui.text_at("2–8 人    /    每方 %d 点"%budget,x+250,y+84,18,ui.DULL)
	ui.line(x,y+108,x+W,y+108)
	if state=="idle":_setup(ui,g,x,y)
	elif room:_lobby(ui,g,x,y)
	elif state=="loading":
		var elapsed=maxi(0,Time.get_ticks_msec()-net._started)
		var loaded=net.loaded_count()
		var total=net.players.size()
		ui.text_at("正在同步出生点",ui.C.x,ui.C.y-48,32,ui.GOLD,ui.BOLD,1)
		_text(ui,net.loading_hint(),ui.C.x,ui.C.y+1,830,21,ui.PAPER,names_font if net.hosting else ui.REG,1)
		var detail="车组已载入  %d / %d"%[loaded,total] if loaded>0 else "等待房主确认"
		ui.text_at(detail+"     /     已等待 %d 秒"%floori(elapsed*.001),ui.C.x,ui.C.y+54,18,ui.CYAN,ui.BOLD,1)
	else:
		ui.text_at("正在连接房间",ui.C.x,ui.C.y-10,32,ui.GOLD,ui.BOLD,1)
		ui.text_at("请等待房主与其他玩家完成同步",ui.C.x,ui.C.y+38,19,ui.DULL,ui.REG,1)
	var last=labels.size()-1
	if room:
		_button(ui,g,last,Rect2(x,y+667,202,56),"Esc   离开房间")
		var paged=OWN_PAGE in labels or OTHER_PAGE in labels
		_text(ui,_status(net),x,y+765,W-465 if paged else W,19,ui.GOLD,ui.REG)
		if paged:ui.text_at("PgUp / PgDn   我方翻页     + Shift   对方翻页",x+W,y+765,17,ui.DULL,ui.REG,2)
	else:
		_button(ui,g,last,Rect2(x,y+682,264,64),"Esc    "+labels[last])
		var msg=_status(net)
		if state=="loading":
			msg="系统会自动重试。关闭房间将断开所有玩家。" if net.hosting else "系统会自动重试。退出后可用原昵称和地址重新加入。"
		_text(ui,msg,x+301,y+722,W-302.,19,ui.GOLD,ui.REG)

func roster(ui,g):
	var me=_me(g.net)
	if me.is_empty():return
	var x=ui.C.x-W*.5
	var y=ui.C.y-156.
	ui.panel(x-19,y-84,W+38,456,Color(ui.DEEP,.91))
	ui.text_at("玩家名册",x,y-31,29,ui.PAPER,ui.BOLD)
	ui.text_at("车号    /    昵称    /    车型    /    连接状态与往返延迟",x+W,y-32,18,ui.CYAN,ui.REG,2)
	_group(ui,g.net,x,y,me.team,true)
	_group(ui,g.net,x+HALF+26,y,1-me.team,false)
	var stats="松开 N 返回战斗"
	if not g.net.hosting and g.net.match_room:
		var room=g.net.match_room
		stats="同步间隔波动 %d ms    /    画面缓冲 %d ms    /    距上次同步 %d ms    /    "%[roundi(room.gap_jitter*1000),roundi(room.buffered_delay*1000),roundi(room.since_snap*1000)]+stats
	ui.text_at(stats,ui.C.x,y+349,18,ui.GOLD,ui.BOLD,1)
