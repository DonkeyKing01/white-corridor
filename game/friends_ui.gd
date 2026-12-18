extends RefCounted
## Room setup uses the menu canvas. Only the two text inputs are native
## controls, so the OS supplies selection, IME, paste and keyboard shortcuts.
const Fleet=preload("res://fleet.gd")
const JOIN=["昵称","绑定地址","创建房间","房主地址","粘贴","加入房间","返回编队"]
const ROOM=["队伍","我的座车","准备","复制地址","开始对局","离开房间"]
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

func choices(g):
	match g.net.state:
		"idle":return JOIN
		"lobby":return ROOM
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
	if state==g.net.state:return
	state=g.net.state
	local_notice=""
	hide_inputs()
	if state=="idle":
		addresses=g.net.addresses()
		if addresses.is_empty():addresses=["127.0.0.1"]
		selected_ip=maxi(0,addresses.find(g.net.bind_ip))
		nick_edit.text=g.net.nick
		address_edit.text=g.net.address
		g.cursor=0 if nick_edit.text.is_empty() else 2
	elif state=="lobby":g.cursor=1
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
	elif state=="lobby":
		var me=_me(net)
		if me.is_empty():return
		match index:
			0:
				if not net.hosting:net.change(1-me.team,me.profile,false)
			1:net.change(me.team,posmod(me.profile+step,Fleet.NAME.size()),false)
			2:
				if not net.hosting:net.change(me.team,me.profile,not me.ready)
			3:
				DisplayServer.clipboard_set(net.bind_ip if net.hosting else net.address)
				local_notice="房主地址已复制"
			4:
				if net.hosting and net.can_start():net.launch()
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
			KEY_TAB,KEY_DOWN,KEY_UP:
				var back=e.keycode==KEY_UP or (e.keycode==KEY_TAB and e.shift_pressed)
				g.cursor=posmod(g.cursor+(-1 if back else 1),count)
			KEY_RIGHT,KEY_LEFT:
				var step=1 if e.keycode==KEY_RIGHT else -1
				if (state=="idle" and g.cursor==1) or (state=="lobby" and g.cursor in [0,1]):g.choose(g.cursor,step)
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
		if state=="idle" and index in [0,3]:return
		if e.button_index==MOUSE_BUTTON_LEFT:_blur()
		if index<0 or index>=count:return
		g.cursor=index
		var selector=(state=="idle" and index==1) or (state=="lobby" and index in [0,1])
		if e.button_index==MOUSE_BUTTON_LEFT:
			var box:Rect2=g.ui.rects[index]
			g.choose(index,-1 if selector and e.position.x<box.get_center().x else 1)
		elif selector and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			g.choose(index,1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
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
		ink=ui.DULL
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
	ui.text_at("可用左右键或滚轮切换局域网与 Tailscale 地址。",x+26,y+485,18,ui.DULL)
	_button(ui,g,2,Rect2(x+26,y+510,HALF-52,56),"建立好友房间",true)
	ui.text_at("房主的 IPv4 地址",x2+26,y+338,18,ui.DULL)
	_field(ui,g,3,address_edit,Rect2(x2+26,y+355,HALF-190,57))
	_button(ui,g,4,Rect2(x2+HALF-150,y+355,124,57),"粘贴")
	ui.text_at("与房主连接同一局域网或 Tailscale 网络。",x2+26,y+451,18,ui.PAPER)
	ui.text_at("掉线后可用原昵称和房主地址重新加入。",x2+26,y+485,18,ui.DULL)
	_button(ui,g,5,Rect2(x2+26,y+510,HALF-52,56),"加入好友房间")

func _group(ui,net,x,y,team:int,allied:bool,battle:bool):
	var players=[]
	for p in net.players:
		if p.team==team:players.append(p)
	var col=ui.CYAN if allied else ui.RUST
	var label=("我方" if allied else "对手") if battle else ("蓝队" if team==0 else "红队")
	ui.panel(x,y,HALF,309,Color(ui.DEEP,.93))
	ui.panel(x,y,HALF,3,col)
	ui.text_at(label,x+24,y+45,25,col,ui.BOLD)
	ui.text_at("%d 名玩家    /    4 辆"%players.size(),x+HALF-24,y+43,18,ui.DULL,ui.REG,2)
	for i in 4:
		var top=y+66+i*58
		ui.line(x+21,top,x+HALF-21,top,ui.hair)
		if i>=players.size():
			ui.text_at("AI",x+26,top+36,19,ui.DULL,ui.mono)
			ui.text_at("电脑补位",x+97,top+36,18,ui.DULL)
			continue
		var p=players[i]
		var own=p.id==net.my_id
		if own:
			ui.panel(x+21,top+1,HALF-42,56,Color(ui.GOLD,.11))
			ui.panel(x+21,top+1,3,56,ui.GOLD)
		var tag=str(p.get("code","—")) if battle else "房主" if p.id==1 else "我" if own else "队员"
		ui.text_at(tag,x+54,top+36,18,ui.GOLD if own else col,ui.BOLD,1)
		_text(ui,p.nick,x+97,top+36,223,19,ui.PAPER,names_font if names_font else ui.REG)
		_text(ui,Fleet.CODE[p.profile],x+337,top+36,156,18,col,ui.BOLD)
		var status="离线" if not p.online else "在线" if battle else "已准备" if p.ready else "未准备"
		var tone=ui.RUST if not p.online else ui.GOLD if p.ready or battle else ui.DULL
		if battle and p.online and not own and (net.hosting or p.id==1):
			var ms=net.latency_ms(p.id)
			if ms>=0:
				status="%d ms"%ms
				tone=ui.CYAN if ms<120 else ui.GOLD if ms<240 else ui.RUST
		ui.text_at(status,x+HALF-27,top+36,17,tone,ui.REG,2)

func _lobby(ui,g,x,y):
	var net=g.net
	var me=_me(net)
	var address=net.bind_ip if net.hosting else net.address
	ui.text_at("房主    "+address,x+W-193,y+75,21,ui.CYAN,ui.REG,2)
	_button(ui,g,3,Rect2(x+W-168,y+39,168,53),"复制地址")
	for i in 2:_group(ui,net,x+i*(HALF+26.),y+145,i,i==0,false)
	ui.text_at("我的队伍",x,y+498,18,ui.DULL)
	ui.text_at("我的座车    /    全部 22 款",x+285,y+498,18,ui.DULL)
	var valid=not me.is_empty()
	var blue=me.get("team",0)==0
	var ready=me.get("ready",false)
	var id=me.get("profile",0)
	var team="蓝队  ·  房主" if net.hosting else "蓝队" if blue else "红队"
	_button(ui,g,0,Rect2(x,y+515,267,59),team,false,valid and not net.hosting,not net.hosting)
	_button(ui,g,1,Rect2(x+285,y+515,518,59),Fleet.NAME[id] if valid else "等待同步",false,valid,true)
	var ready_text="房主已准备" if net.hosting else "取消准备" if ready else "准备"
	_button(ui,g,2,Rect2(x+821,y+515,192,59),ready_text,not ready,valid and not net.hosting)
	_button(ui,g,4,Rect2(x+1031,y+515,259,59),"开始对局" if net.hosting else "等待房主开始",true,net.hosting and net.can_start())
	ui.text_at("房主固定蓝队。加入蓝队协同作战，加入红队与房主对抗。左右键或滚轮可切换座车。",x,y+613,18,ui.DULL)

func _status(net)->String:
	if local_notice!="" and Time.get_ticks_msec()<notice_until:return local_notice
	if state=="lobby":
		if net.players.size()<2:return "等待好友加入    /    将上方房主地址发给好友。"
		if net.hosting and net.can_start():return "全员已准备，房主可开始对局。"
		var me=_me(net)
		if not me.get("ready",false):return "选好队伍和座车后点击准备。换队或换车会取消准备。"
		var ready=0
		for player in net.players:
			if player.online and player.ready:ready+=1
		if ready==net.players.size():return "全员已准备，等待房主开始。"
		return "已准备    %d / %d    ·    等待其他玩家准备。"%[ready,net.players.size()]
	if not net.status.is_empty():return net.status
	return "在自由作战页面设置地图和对战时长，再由房主创建房间。"

func draw(ui,g):
	_ensure_inputs(g)
	_sync(g)
	var net=g.net
	var x=ui.C.x-W*.5
	var y=ui.C.y-373.
	ui.panel(0,0,ui.W,ui.H,Color(ui.DEEP,.83))
	ui.fade("left",0,0,ui.W*.84,ui.H,.66)
	var labels=choices(g)
	ui.rects.resize(labels.size())
	ui.rects.fill(Rect2())
	var room=state=="lobby"
	ui.panel(x,y+8,32,4,ui.GOLD)
	ui.tracked("SKIRMISH    /    LAN",x+47,y+16,16,2.,ui.GOLD,ui.mono)
	ui.text_at("好友房间" if room else "好友联机",x-2,y+87,48,ui.PAPER,ui.BOLD)
	var arena=net.arena if room else g.arena
	var duration=net.duration if room else g.time_limit
	var details=g.MAPS[arena]+"    /    "+ui.timer_label(duration)+"    /    UDP 32445"
	ui.text_at(details,x+W,y+18,18,ui.CYAN,ui.BOLD,2)
	ui.text_at("2–4 人    /    4 对 4，空位由 AI 补齐",x+250,y+84,18,ui.DULL)
	ui.line(x,y+112,x+W,y+112)
	if state=="idle":_setup(ui,g,x,y)
	elif room:_lobby(ui,g,x,y)
	else:
		ui.text_at("正在连接房间" if state=="connecting" else "正在准备战场",ui.C.x,ui.C.y-10,32,ui.GOLD,ui.BOLD,1)
		ui.text_at("请等待房主与其他玩家完成同步",ui.C.x,ui.C.y+38,19,ui.DULL,ui.REG,1)
	var last=labels.size()-1
	_button(ui,g,last,Rect2(x,y+682,264,64),"Esc    "+labels[last])
	_text(ui,_status(net),x+301,y+722,W-302.,19,ui.GOLD,ui.REG)

func roster(ui,g):
	var me=_me(g.net)
	if me.is_empty():return
	var x=ui.C.x-W*.5
	var y=ui.C.y-156.
	ui.panel(x-19,y-84,W+38,456,Color(ui.DEEP,.91))
	ui.text_at("玩家名册",x,y-31,29,ui.PAPER,ui.BOLD)
	ui.text_at("车号    /    昵称    /    车型    /    连接状态与往返延迟",x+W,y-32,18,ui.CYAN,ui.REG,2)
	_group(ui,g.net,x,y,me.team,true,true)
	_group(ui,g.net,x+HALF+26,y,1-me.team,false,true)
	ui.text_at("松开 N 返回战斗",ui.C.x,y+349,18,ui.GOLD,ui.BOLD,1)
