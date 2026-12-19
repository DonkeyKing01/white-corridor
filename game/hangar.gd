extends RefCounted
const C=preload("res://catalog.gd")
const DARK=Color("#091417")
const TEAL=Color("#92d8c9")
const GOLD=Color("#f2bf66")
const WHITE=Color("#f5f1e5")
const MUTED=Color("#bdc9c9")
const RUST=Color("#ffa182")
const HAIR=Color(.87,.94,.93,.18)
const ALIAS={36:"虎王",43:"莱茵金属",42:"鼠式",35:"黑豹",23:"斗牛犬",32:"",44:"",50:"黑豹自行火炮",41:""}
var g
var n
var role=1
var nation=0
var rows=[]
var pick=29
var angle=2.29
var elevation=4.06
var distance=1.0
var drag=false
var detail_view=-1
var expanded=false
var orbit=Vector2.ZERO
var magnifier=1.
var fill:OmniLight3D
var photo_env:Environment
var hover_id=""
var hot={}
var name_field
var ip_field
var repaint=0
var prior="menu"
var face=SystemFont.new()
var face_b=SystemFont.new()

func setup(game):
	g=game
	n=g.net
	fill=OmniLight3D.new()
	fill.name="GarageFill"
	fill.light_color=Color("#fff1de")
	fill.light_specular=.42
	fill.omni_range=8.
	fill.omni_attenuation=1.38
	fill.visible=false
	g.add_child(fill)
	face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","Arial"])
	face_b.font_names=face.font_names
	face_b.font_weight=700
	name_field=input_field("给自己取个名字",12)
	ip_field=input_field("100.x.y.z",15)
	name_field.text=n.nickname
	ip_field.text=n.last_host
	name_field.text_submitted.connect(submit_nickname)
	name_field.text_changed.connect(func(_value):
		if g.mode=="garage":n.notice=""
	)
	ip_field.text_submitted.connect(func(_t):act("join"))
	pick=n.car

func submit_nickname(_text):
	if not n.accept_name(name_field.text):return
	name_field.text=n.nickname
	if g.mode=="connect":ip_field.grab_focus()
	else:name_field.release_focus()

func input_field(label,limit):
	var f=LineEdit.new()
	g.ui.add_child(f)
	f.max_length=limit
	f.placeholder_text=label
	f.add_theme_font_override("font",face)
	f.add_theme_font_size_override("font_size",25)
	f.add_theme_color_override("font_color",WHITE)
	f.add_theme_color_override("font_placeholder_color",Color(MUTED,.88))
	f.add_theme_color_override("caret_color",GOLD)
	for state in ["normal","focus","read_only"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("#16282d")
		style.content_margin_left=19.
		style.content_margin_right=16.
		style.border_width_bottom=2
		style.border_color=GOLD if state=="focus" else HAIR
		f.add_theme_stylebox_override(state,style)
	f.clear_button_enabled=true
	f.visible=false
	return f

func hide_fields():
	if fill:fill.hide()
	if g.camera:g.camera.environment=null
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if name_field:
		name_field.hide()
		ip_field.hide()
		name_field.release_focus()
		ip_field.release_focus()

func enter(page):
	expanded=false
	detail_view=-1
	drag=false
	hover_id=""
	hot.clear()
	prior=g.mode
	g.mode=page
	g.blackout=0.
	n.notice=""
	hide_fields()
	if page=="connect":
		name_field.add_theme_font_size_override("font_size",25)
		name_field.editable=true
		n.local_ip=n.find_ip()
		name_field.show()
		ip_field.show()
		position_fields()
		if n.nickname.is_empty():name_field.grab_focus.call_deferred()
	elif page=="garage":
		if n.state=="idle":
			name_field.add_theme_font_size_override("font_size",19)
			name_field.editable=true
			if name_field.text.strip_edges().is_empty():name_field.text=n.nickname
			name_field.show()
			position_fields()
		pick=n.car
		role=C.get_row(pick).role
		nation=0
		rows=C.filter_ids(role,nation)
	if page in ["lobby","connect","garage"]:preview(n.car)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	update(0.)
	g.ui.queue_redraw()

func position_fields():
	if g.mode=="garage":
		name_field.position=Vector2(roundf(g.ui.size.x*.5-735),roundf(g.ui.size.y*.5+341))
		name_field.size=Vector2(319,50)
		return
	var left=roundf(g.ui.size.x*.5-700)
	var top=roundf(g.ui.size.y*.5-450)
	name_field.position=Vector2(left+68,top+273)
	ip_field.position=Vector2(left+68,top+410)
	name_field.size=Vector2(524,67)
	ip_field.size=Vector2(524,67)

func preview(id):
	if not n.valid_car(id):return
	pick=id
	g.hero.configure(id)
	g.hero.model.set_paint(repaint if g.mode=="garage" else 0)
	g.hero.model.turret.rotation=Vector3.ZERO
	g.hero.model.gun.rotation=Vector3.ZERO
	g.hero.model.visible=true
	g.hero.yaw=angle
	g.hero.ground(g.field,.01,true)
	g.ui.queue_redraw()

func update(_dt):
	if g.mode=="sync":return
	if g.mode=="garage" and detail_view<0:position_fields()
	var pointer=Input.CURSOR_POINTING_HAND if hover_id!="" else Input.CURSOR_ARROW
	if drag:pointer=Input.CURSOR_DRAG
	Input.set_default_cursor_shape(pointer)
	if g.mode=="connect":
		position_fields()
		name_field.editable=n.state=="idle"
		ip_field.editable=n.state=="idle"
	if g.mode=="lobby" and pick!=n.car:preview(n.car)
	var u=g.hero
	var q=u.position
	u.yaw=angle
	u.ground(g.field,.01,true)
	if g.mode=="garage" and detail_view>=0:
		inspection_camera(u)
		fill_light(u)
		return
	var f=u.framing
	var back=13.91*distance
	var shift=-2.52*distance
	if g.mode!="garage":
		back=12.0
		shift=-2.6
	var aim=.91 if g.mode=="garage" else 1.46
	var aspect=g.ui.size.x/maxf(1.,g.ui.size.y)
	if aspect>1.79:shift-=(aspect-1.78)*1.9
	g.camera.fov=35.0
	g.camera.position=q+Vector3(shift,elevation,back)*f
	g.camera.look_at(q+Vector3(shift,aim,0)*f)
	g.field.weather.position=g.camera.position+Vector3(0,4,-6)
	if g.mode=="garage":fill_light(u)

func fill_light(u):
	if photo_env==null:
		photo_env=g.field.env.duplicate()
		photo_env.glow_enabled=false
		photo_env.fog_density=.00095
		photo_env.ambient_light_color=Color("#cad5d8")
		photo_env.tonemap_exposure=1.14
	g.camera.environment=photo_env
	fill.visible=true
	fill.light_energy=3.8 if detail_view>=0 else 2.68
	var center=u.global_position+Vector3.UP*1.38
	fill.global_position=center+(g.camera.global_position-center).normalized()*4.4+Vector3.UP*.54-g.camera.global_basis.x*.69

func filter_pick(next_role,filter_index):
	role=next_role
	nation=filter_index
	rows=C.filter_ids(role,nation)
	if rows.is_empty():
		nation=0
		rows=C.filter_ids(role,nation)
	preview(rows[0])

func scroll(delta):
	if rows.is_empty():return
	preview(rows[posmod(rows.find(pick)+delta,rows.size())])

func action_at(p):
	for key in hot:
		if hot[key].has_point(p):return key
	return ""

func handle(e):
	if g.mode=="sync":return
	if g.mode=="garage" and detail_view>=0:
		inspect_input(e)
		return
	if g.mode=="garage" and name_field.visible:
		if e is InputEventKey and name_field.has_focus():
			if e.pressed and e.keycode==KEY_ESCAPE:name_field.release_focus()
			return
		if e is InputEventMouseButton and e.pressed:
			if name_field.get_rect().has_point(e.position):return
			if name_field.has_focus():name_field.release_focus()
	if e is InputEventKey and e.pressed:
		if e.keycode==KEY_ESCAPE:
			if g.mode=="garage" and expanded:
				act("specs")
				return
			act("back")
			return
		if g.mode=="connect":return
		if g.mode=="garage":
			match e.keycode:
				KEY_W,KEY_UP:scroll(-1)
				KEY_S,KEY_DOWN:scroll(1)
				KEY_A,KEY_LEFT:filter_pick(posmod(role-1,5),nation)
				KEY_D,KEY_RIGHT:filter_pick(posmod(role+1,5),nation)
				KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:filter_pick(e.keycode-KEY_1,0)
				KEY_ENTER,KEY_KP_ENTER:act("equip")
				KEY_R:act("reset")
				KEY_V:act("inspect")
		elif g.mode=="lobby" and e.keycode==KEY_ENTER and not e.echo:act("ready")
	if e is InputEventMouseMotion:
		hover_id=action_at(e.position)
		if drag and g.mode=="garage":
			angle=wrapf(angle-e.relative.x*.008,-PI,PI)
			elevation=clampf(elevation+e.relative.y*.022,1.28,8.06)
		return
	if e is InputEventMouseButton:
		if not e.pressed:
			drag=false
			return
		var key=action_at(e.position)
		if e.button_index==MOUSE_BUTTON_LEFT:
			if key!="":act(key)
			elif g.mode=="garage":drag=true
		elif g.mode=="garage" and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var d=1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if e.position.x<g.ui.size.x*.5-368:scroll(d)
			else:distance=clampf(distance+.065*d,.72,1.4)

func act(key):
	if key=="" or g.mode=="sync":return
	if n.state=="joining" and key!="back":return
	g.sound.play("click")
	if key.begins_with("role"):
		filter_pick(int(key.substr(4)),nation)
	elif key.begins_with("pick"):preview(int(key.substr(4)))
	else:
		match key:
			"filter","filter_back":
				var step=1 if key=="filter" else -1
				for i in range(1,C.NATIONS.size()+1):
					var f=posmod(nation+i*step,C.NATIONS.size())
					if not C.filter_ids(role,f).is_empty():
						filter_pick(role,f)
						break
			"specs","close_specs":
				expanded=not expanded
				drag=false
				g.ui.queue_redraw()
			"specs_panel":return
			"inspect":set_view(4 if pick==43 else 2 if pick in [36,29] else 0)
			"reset":
				angle=2.29
				elevation=4.06
				distance=1.
			"coat":
				repaint=posmod(repaint+1,5)
				preview(pick)
			"equip":
				if n.state=="idle" and n.good_name(name_field.text.strip_edges()):n.accept_name(name_field.text)
				n.car=pick
				n.save_local()
				if n.state=="room":
					n.select(pick,n.team,false)
					enter("lobby")
				else:enter("connect")
			"solo":
				if n.state!="idle":return
				if not n.accept_name(name_field.text):
					name_field.grab_focus()
					return
				name_field.text=n.nickname
				n.car=pick
				n.save_local()
				n.start(true)
			"back":
				if g.mode=="garage" and n.state=="room":
					enter("lobby")
				elif g.mode=="garage" and prior=="connect":enter("connect")
				elif g.mode=="lobby" or n.state=="joining":n.leave()
				else:g.open_menu()
			"garage":
				if n.state=="room" and not n.server:n.select(n.car,n.team,false)
				enter("garage")
			"refresh":
				n.local_ip=n.find_ip(n.local_options.size()>1)
				n.notice="已更新本机地址" if n.local_ip!="" else "尚未检测到 Tailscale，请先连接"
				if n.local_options.size()>1:n.notice="请选择与 Tailscale 菜单一致的本机地址"
			"host","loop","join":
				if not n.accept_name(name_field.text):
					name_field.grab_focus()
					return
				name_field.text=n.nickname
				if key=="join":n.join(ip_field.text)
				else:n.host(key=="loop")
			"ready":
				if n.server:n.start()
				elif n.members.has(n.local_id):n.select(n.car,n.team,not n.members[n.local_id].ready)
			"switch":
				if not n.server:n.select(n.car,1-n.team,false)
			"copy":
				DisplayServer.clipboard_set(n.address)
				n.notice="已复制房间地址"
			"arena_prev","arena_next":n.adjust(0,-1 if key=="arena_prev" else 1)
			"time_prev","time_next":n.adjust(1,-1 if key=="time_prev" else 1)
	g.ui.queue_redraw()

func t(u,str1,x,y,fs=21,col=WHITE,bold=false,align=0,stroke=0):
	u.text_at(str1,x,y,fs,col,face_b if bold else face,align,stroke)

func btn(u,key,x,y,w,h,title,lit=false,fs=20,disabled=false):
	var on=hover_id==key and not disabled
	if not disabled:hot[key]=Rect2(x,y,w,h)
	var tint=Color("#ffda92") if on else GOLD
	var base=Color("#395056") if on else Color("#203338")
	if on and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		tint=tint.darkened(.145)
		base=base.darkened(.16)
	u.panel(x,y,w,h,Color("#1c2b2e") if disabled else tint if lit else base)
	if not lit and not disabled:u.draw_rect(Rect2(x,y,w,h),Color(WHITE,.17 if not on else .4),false,1.)
	t(u,title,x+w*.5,y+h*.5+fs*.36,fs,Color(MUTED,.5) if disabled else DARK if lit else WHITE,true,1)

func chevron(u,key,x,y,flip=false):
	hot[key]=Rect2(x-23,y-22,46,44)
	var sign1=-1 if flip else 1
	var tone=GOLD if hover_id==key else WHITE
	u.draw_polyline(PackedVector2Array([Vector2(x-4*sign1,y-7),Vector2(x+3*sign1,y),Vector2(x-4*sign1,y+7)]),tone,2.,true)

func diamond(u,x,y,i,color):
	var size1=10.
	if i==3:
		u.draw_colored_polygon(PackedVector2Array([Vector2(x-11,y-8),Vector2(x+11,y-8),Vector2(x,y+10)]),color)
	elif i==4:u.panel(x-8,y-8,16,16,color)
	else:
		u.draw_colored_polygon(PackedVector2Array([Vector2(x-size1,y),Vector2(x,y-size1-2),Vector2(x+size1,y),Vector2(x,y+size1+2)]),color)
		if i>0:u.line(x-6,y+5,x+4,y-7,DARK,2.2)
		if i>1:u.line(x-2,y+9,x+8,y-3,DARK,2.2)

func draw(u):
	hot.clear()
	match g.mode:
		"garage":
			if detail_view>=0:inspect_ui(u)
			else:garage(u)
		"connect":connect_page(u)
		"lobby":lobby(u)
		"sync":
			u.panel(0,0,u.W,u.H,Color(DARK,.84))
			t(u,"正在同步战场",u.C.x,u.C.y,38,WHITE,true,1)
			t(u,"等待所有玩家完成加载",u.C.x,u.C.y+57,21,TEAL,false,1)

# Focused inspection stays in the garage. Use the game mesh and its live
# paint so the selected preset, custom finish and manual orbit always agree.
func set_view(index):
	detail_view=index
	orbit=Vector2.ZERO
	magnifier=1.
	drag=false
	hot.clear()
	hover_id=""
	if index>=0:hide_fields()
	elif n.state=="idle":
		name_field.show()
		position_fields()
	update(0.)
	g.ui.queue_redraw()

func inspection_camera(u):
	var face_point=Vector3(0,1.36,-.86)
	var vec=Vector3(-.92,.38,-.78)
	var span=11.55*u.framing
	var back=15.
	match detail_view:
		1:
			face_point=Vector3(0,1.26,-.86)
			vec=Vector3(-1.,.084,0.)
			span=10.38*u.framing
			back=19.
		2:
			face_point=Vector3(-1.41,.73,-.98)
			vec=Vector3(-1.,.106,-.177)
			span=5.21
			back=6.6
		3:
			face_point=u.model.turret.position+Vector3(0,.47,.098)
			vec=Vector3(-.98,.48,.44)
			span=5.25
			back=7.2
		4:
			face_point=u.model.turret.position+Vector3(0,.567,.201)
			vec=Vector3(.226,.874,1.)
			span=4.83
			back=6.24
	var target=u.model.to_global(face_point)
	var pitch=clampf(asin(vec.normalized().y)+orbit.y,.024,1.47)
	var flat=Vector3(vec.x,0,vec.z).normalized().rotated(Vector3.UP,orbit.x)
	var dir=flat*cos(pitch)+Vector3.UP*sin(pitch)
	g.camera.position=target+u.model.global_basis.orthonormalized()*dir*back
	g.camera.fov=rad_to_deg(2.*atan(span*.28125* magnifier/back))
	g.camera.look_at(target,Vector3.UP)
	g.field.weather.position=g.camera.position+Vector3(0,4,-6)

func inspect_input(e):
	var steps=5 if pick==43 else 4
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_ESCAPE,KEY_V:set_view(-1)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				if e.keycode-KEY_1<steps:set_view(e.keycode-KEY_1)
			KEY_R:set_view(detail_view)
			KEY_LEFT,KEY_A:orbit.x-=.097
			KEY_RIGHT,KEY_D:orbit.x+=.097
			KEY_UP,KEY_W:orbit.y=clampf(orbit.y+.06,-1.3,1.4)
			KEY_DOWN,KEY_S:orbit.y=clampf(orbit.y-.06,-1.3,1.4)
			KEY_EQUAL,KEY_KP_ADD:magnifier=maxf(.48,magnifier-.07)
			KEY_MINUS,KEY_KP_SUBTRACT:magnifier=minf(1.45,magnifier+.07)
	elif e is InputEventMouseMotion:
		hover_id=action_at(e.position)
		if drag:
			orbit.x-=e.relative.x*.007
			orbit.y=clampf(orbit.y+e.relative.y*.005,-1.3,1.4)
	elif e is InputEventMouseButton:
		if not e.pressed:
			drag=false
			return
		if e.button_index==MOUSE_BUTTON_LEFT:
			var key=action_at(e.position)
			if key.begins_with("view"):set_view(int(key.substr(4)))
			elif key=="close":set_view(-1)
			elif key=="reset":set_view(detail_view)
			elif key=="plus":magnifier=maxf(.48,magnifier-.14)
			elif key=="minus":magnifier=minf(1.45,magnifier+.14)
			else:drag=true
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:magnifier=minf(1.45,magnifier+.062)
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:magnifier=maxf(.48,magnifier-.062)

func inspect_ui(u):
	var d=C.get_row(pick)
	var views=["整车","侧面","轮组","炮塔"]
	if pick==43:views.append("战斗室")
	u.fade("down",0,0,u.W,142,.88)
	u.fade("up",0,u.H-164,u.W,164,.94)
	t(u,"细节预览",42,62,22,GOLD,true,0,2)
	t(u,"/    "+d.short+"     "+ALIAS.get(pick,""),165,63,26,WHITE,true,0,2)
	btn(u,"close",u.W-227,25,183,53,"返回车库   Esc",false,19)
	var bottom=u.H-89
	var x=u.C.x-(views.size()*144-10)*.5
	for j in views.size():
		btn(u,"view"+str(j),x+144*j,bottom,134,55,str(j+1)+"    "+views[j],j==detail_view,19)
	t(u,"拖动旋转   /   滚轮缩放   /   R 复位",42,bottom+34,18,WHITE,false,0,3)
	btn(u,"minus",u.W-325,bottom,55,55,"−",false,26)
	t(u,"%d%%"%roundi(100./magnifier),u.W-228,bottom+35,19,WHITE,true,1,3)
	btn(u,"plus",u.W-186,bottom,55,55,"+",false,26)
	btn(u,"reset",u.W-121,bottom,77,55,"复位",false,18)

func garage(u):
	var x=u.C.x-751.
	var y=u.C.y-450.
	var width=1502.
	var d=C.get_row(pick)
	u.fade("left",0,0,u.W*.46,u.H,.93)
	u.fade("down",0,0,u.W,u.H*.33,.85)
	u.fade("up",0,u.H-339,u.W,340,.99)
	u.panel(0,0,u.W,y+93,Color(DARK,.96))
	u.line(0,y+93,u.W,y+93,HAIR)
	t(u,"白色走廊",x,y+57,26,WHITE,true)
	t(u,"/   车库",x+128,y+57,23,GOLD)
	for i in 5:
		var tx=u.C.x-425+i*162.
		var key="role"+str(i)
		hot[key]=Rect2(tx,y+9,154,84)
		var active=i==role
		var color1=GOLD if active else WHITE if key==hover_id else MUTED
		if active or key==hover_id:u.panel(tx,y+4,154,88,Color(GOLD,.095 if active else .043))
		diamond(u,tx+32,y+48,i,color1)
		t(u,C.LABELS[i],tx+54,y+56,23,color1,true)
		if active:u.panel(tx,y+89,154,4,GOLD)
	btn(u,"back",x+width-143,y+24,143,46,"返回   Esc",false,18)
	var left=x
	var sy=y+127
	u.panel(left,sy,351,598,Color(DARK,.90))
	u.panel(left,sy,351,2,Color(GOLD,.96))
	t(u,C.LABELS[role]+"  /  %02d"%rows.size(),left+19,sy+44,21,WHITE,true)
	t(u,C.NATIONS[nation],left+248,sy+44,18,GOLD,true,1)
	chevron(u,"filter_back",left+176,sy+37,true)
	chevron(u,"filter",left+318,sy+37)
	for j in rows.size():
		var id=rows[j]
		var v=C.get_row(id)
		var key="pick"+str(id)
		var ly=sy+73+j*74
		hot[key]=Rect2(left,ly,351,72)
		var focus=id==pick
		u.line(left+18,ly,left+334,ly,HAIR)
		if focus or key==hover_id:u.panel(left,ly,351,73,Color(GOLD,.19 if focus else .09))
		if focus:
			u.panel(left,ly,4,73,GOLD)
			u.line(left+5,ly,left+350,ly,Color(GOLD,.53))
		t(u,v.tier,left+37,ly+44,18,GOLD if focus else MUTED,true,1)
		var title=v.short
		if id==36:title+="  虎王"
		if id==43:title="莱茵金属"
		t(u,title,left+74,ly+44,21 if title.length()<14 else 18,WHITE,true)
		t(u,v.nation,left+329,ly+43,17,TEAL if focus else MUTED,false,2)
	var main_x=x+387
	var w=width-387
	u.text_at(d.short if pick!=43 else "Rhm.-Borsig WT",main_x,y+183,60,WHITE,u.DISPLAY,0,3)
	var desc=d.nation+"     /     "+d.tier+" 级    "+C.LABELS[role]
	if ALIAS.get(pick,"")!="":desc+="     /     "+ALIAS[pick]
	t(u,desc,main_x+1,y+222,21,GOLD,true,0,3)
	t(u,"拖动旋转    滚轮缩放",x+width,y+140,17,WHITE,false,2,3)
	btn(u,"reset",x+width-292,y+157,115,48,"复位  R",false,17)
	btn(u,"inspect",x+width-167,y+157,167,48,"查看内舱  V" if pick==43 else "细节预览  V",false,18)
	if expanded:show_specs(u,main_x,y+553,d)
	u.panel(left,y+742,351,112,Color(DARK,.88))
	t(u,"玩家昵称",left+17,y+775,19,WHITE,true)
	if n.state=="room":
		t(u,"房间内",left+333,y+775,16,TEAL,false,2)
		t(u,n.nickname,left+17,y+826,22,GOLD,true)
	else:
		var alias_text=name_field.text.strip_edges()
		var invalid=not alias_text.is_empty() and not n.good_name(alias_text)
		var warning="含有不支持的字符" if invalid else "请先填写昵称" if alias_text.is_empty() and n.notice!="" else ""
		t(u,warning if warning!="" else "必填    %d / 12"%alias_text.length(),left+333,y+775,16,RUST if warning!="" else MUTED,false,2)
		if name_field.has_focus():
			u.panel(left+2,y+739,347,2,GOLD)
			t(u,"汉字、字母、数字、_ 和 -",left+3,y+880,16,TEAL,false,0,3)
	btn(u,"specs",main_x,y+794,198,60,"收起参数" if expanded else "车辆参数",false,19)
	var pos=Vector2(main_x+166,y+825)
	var k=1 if expanded else -1
	u.draw_polyline(PackedVector2Array([pos+Vector2(-7,-k*3),pos+Vector2(0,k*3),pos+Vector2(7,-k*3)]),GOLD,2.,true)
	btn(u,"coat",main_x+212,y+794,211,60,"涂装   "+g.PAINTS[repaint],false,18)
	if n.state!="room":btn(u,"solo",x+width-467,y+794,193,60,"单人试驾",false,21)
	btn(u,"equip",x+width-258,y+794,258,60,"选定并返回房间" if n.state=="room" else "选定并进入联机",true,21)


func show_specs(u,x,y,d):
	var w=638.
	var drive=g.FleetData.drive_config(pick)
	var top="战斗室" if pick in g.FleetData.FIXED else "炮塔"
	var rows_left=[
		["车体装甲","%d / %d / %d"%d.armor],
		[top+"装甲"+("  估算" if d.estimated else ""),"%d / %d / %d"%d.tower],
		[d.standard+"   穿深 / 伤害","%d mm   /   %d HP"%d.ap],
		["HE   穿深 / 伤害","%d mm   /   %d HP"%d.he],
		["换弹时间","%.2f s"%d.cycle],["百米散布","%.3f m"%d.spread],["瞄准时间","%.2f s"%d.aim],
		["峰值加速度","%.2f m/s²"%drive.accel]]
	var rows_right=[
		["耐久度","%d HP"%d.hp],["侦察距离","%d m"%d.scout],
		["引擎功率","%d hp"%d.engine],["车体转向","%.2f °/s"%drive.yaw],
		["前进 / 倒车","%.1f / %.1f km/h"%[drive.top,drive.back]],["车重","%.2f t"%d.mass],["单位功率","%.2f hp/t"%(d.engine/d.mass)],
		["炮管横移" if pick in g.FleetData.FIXED else "炮塔转速","%.2f °/s"%drive.slew]]
	u.panel(x,y,w,228,Color(DARK,.956))
	u.panel(x,y,w,2,GOLD)
	t(u,"装甲    前 / 侧 / 后   mm",x+19,y+27,16,GOLD,true)
	t(u,"实战参数   ·   "+C.LABELS[d.role],x+365,y+27,15,MUTED)
	hot["close_specs"]=Rect2(x+w-54,y,54,40)
	t(u,"×",x+w-24,y+30,26,GOLD if hover_id=="close_specs" else WHITE,true,1)
	hot["specs_panel"]=Rect2(x,y,w,228)
	u.line(x+18,y+38,x+w-18,y+38,HAIR)
	u.line(x+341,y+49,x+341,y+214,HAIR)
	for i in 8:
		var ty=y+58+i*22
		t(u,rows_left[i][0],x+19,ty,16,GOLD if i==1 and d.estimated else MUTED)
		t(u,rows_left[i][1],x+322,ty,16,TEAL if i<4 else WHITE,true,2)
		t(u,rows_right[i][0],x+365,ty,16,MUTED)
		t(u,rows_right[i][1],x+w-19,ty,16,TEAL if i<2 else WHITE,true,2)

func connect_page(u):
	var x=u.C.x-700
	var y=u.C.y-450
	u.fade("left",0,0,u.W*.75,u.H)
	u.fade("up",0,u.H-276,u.W,276)
	u.fade("down",0,0,u.W,180,.84)
	u.panel(x,y+64,660,772,Color(DARK,.91))
	u.panel(x,y+64,660,3,GOLD)
	t(u,"多人联机",x+64,y+154,50,WHITE,true)
	t(u,"Tailscale   /   2–8 人",x+590,y+150,22,TEAL,true,2)
	t(u,"玩家昵称",x+68,y+249,21,WHITE,true)
	var invalid=not name_field.text.is_empty() and not n.good_name(name_field.text.strip_edges())
	t(u,"只支持汉字、字母、数字、_ 和 -" if invalid else "必填    %d / 12"%name_field.text.length(),x+592,y+249,17,RUST if invalid else MUTED,false,2)
	t(u,"房主的 Tailscale IPv4",x+68,y+389,20,WHITE,true)
	t(u,"仅加入时填写",x+592,y+389,17,MUTED,false,2)
	btn(u,"host",x+68,y+510,251,67,"创建房间",false,22,n.state=="joining")
	btn(u,"join",x+341,y+510,251,67,"加入房间" if n.state!="joining" else "连接中…",true,22,n.state=="joining")
	u.line(x+68,y+610,x+592,y+610,HAIR)
	t(u,"本机地址",x+68,y+655,19,WHITE,true)
	var many=n.local_options.size()>1
	var empty_label="点切换选择地址" if many else "未连接 Tailscale"
	t(u,n.local_ip if n.local_ip!="" else empty_label,x+183,y+655,18,TEAL if n.local_ip!="" else GOLD)
	btn(u,"refresh",x+493,y+623,99,45,"切换" if many else "刷新",false,17,n.state=="joining")
	var tip="请核对本机地址与 Tailscale 菜单中的地址一致。" if OS.has_feature("macos") else "和好友连接同一虚拟网络，再输入房主地址。"
	t(u,tip,x+68,y+703,18,MUTED)
	t(u,n.notice,x+68,y+751,17,RUST if n.state=="idle" else GOLD,true)
	btn(u,"loop",x+68,y+770,171,43,"本机测试房间",false,16,n.state=="joining")
	btn(u,"back",x+461,y+770,131,43,"取消" if n.state=="joining" else "返回",false,17)
	t(u,"当前座车",x+733,y+690,19,GOLD,true,0,3)
	t(u,C.get_row(n.car).name,x+733,y+755,38,WHITE,true,0,4)
	t(u,C.get_row(n.car).nation+"    /    "+C.LABELS[C.get_row(n.car).role],x+733,y+801,21,MUTED,true,0,3)
	btn(u,"garage",x+1205,y+773,190,58,"更换座车",false,20,n.state=="joining")

func roster(u,x,y,w,h,compact=false):
	u.panel(x,y,w,h,Color(DARK,.934))
	u.panel(x,y,w,3,TEAL)
	u.draw_circle(Vector2(x+37,y+44),6,TEAL)
	t(u,"在线玩家",x+57,y+54,26,WHITE,true)
	t(u,"%d  /  8"%n.members.size(),x+w-30,y+53,24,TEAL,true,2)
	u.line(x+31,y+77,x+w-31,y+77,HAIR)
	for i in 4:
		t(u,["昵称","队伍","座车","状态"][i],x+[34,319,432,w-35][i],y+112,17,MUTED,false,2 if i==3 else 0)
	var j=0
	for pid in n.members:
		var m=n.members[pid]
		var yy=y+130+j*57
		var me=pid==n.local_id
		if me:u.panel(x+15,yy,w-30,54,Color(TEAL,.114))
		else:u.line(x+30,yy,x+w-30,yy,HAIR)
		var title=m.nick+("  ·  我" if me else "")
		t(u,title,x+33,yy+35,18 if title.length()>11 else 20,GOLD if me else WHITE,true)
		t(u,"蓝队" if m.team==0 else "红队",x+319,yy+35,19,u.CYAN if m.team==0 else RUST,true)
		t(u,C.get_row(m.car).short,x+432,yy+35,19,WHITE)
		var status="房主" if pid==1 else ("对局中" if compact else "已准备" if m.ready else "未准备")
		t(u,status,x+w-35,yy+35,18,GOLD if pid==1 else TEAL if m.ready else MUTED,true,2)
		j+=1
	if n.members.size()==1:t(u,"还没有其他玩家加入",x+w*.5,y+324,22,MUTED,false,1)
	if not compact:
		var footer=n.offline_note if n.note_time>0 else "空位由 AI 补齐，在线人数只统计真人玩家"
		t(u,footer,x+32,y+h-28,18,GOLD if n.note_time>0 else MUTED)

func lobby(u):
	var x=u.C.x-732
	var y=u.C.y-450
	u.panel(0,0,u.W,u.H,Color(DARK,.39))
	u.fade("up",0,u.H-300,u.W,300)
	u.fade("down",0,0,u.W,192)
	t(u,"联机大厅",x,y+90,45,WHITE,true)
	t(u,"本机测试" if n.address==n.LOOP else "Tailscale",x+242,y+85,22,GOLD,true)
	t(u,"房主地址    "+n.address,x+1154,y+78,21,MUTED,true,2)
	btn(u,"copy",x+1181,y+40,128,55,"复制地址",false,17)
	btn(u,"back",x+1323,y+40,141,55,"退出房间",false,17)
	roster(u,x,y+140,838,652)
	var a=x+864
	u.panel(a,y+140,600,652,Color(DARK,.91))
	u.panel(a,y+140,600,3,GOLD)
	t(u,"本局设置",a+36,y+202,28,WHITE,true)
	t(u,"自由作战",a+562,y+200,19,GOLD,false,2)
	for j in 2:
		var yy=y+271+j*78
		t(u,["战区","时长"][j],a+36,yy,19,MUTED)
		t(u,g.MAPS[n.map_index] if j==0 else "%d 分钟"%int(n.duration/60),a+363,yy,22,WHITE,true,1)
		if n.server:
			chevron(u,["arena_prev","time_prev"][j],a+170,yy-7,true)
			chevron(u,["arena_next","time_next"][j],a+546,yy-7)
		u.line(a+36,yy+26,a+560,yy+26,HAIR)
	t(u,"我的座车",a+36,y+428,18,GOLD,true)
	var row=C.get_row(n.car)
	t(u,row.name,a+36,y+482,31 if row.name.length()<21 else 26,WHITE,true)
	t(u,row.nation+"     /     "+row.tier+" 级    "+C.LABELS[row.role],a+36,y+518,20,MUTED)
	btn(u,"garage",a+36,y+548,247,55,"更换座车")
	btn(u,"switch",a+302,y+548,258,55,"房主固定蓝队" if n.server else "换至红队" if n.team==0 else "换至蓝队",false,19,n.server)
	t(u,"全员已准备" if n.ready_to_start() else "等待玩家准备" if n.server else "等待房主开始" if n.members[n.local_id].ready else "准备后等待房主开始",a+36,y+654,18,TEAL)
	btn(u,"ready",a+36,y+680,524,75,"开始对局" if n.server else "取消准备" if n.members[n.local_id].ready else "准备",true,24,n.server and not n.ready_to_start())
	t(u,n.notice,x,y+843,19,GOLD,true)
	t(u,"按住 N 查看对局中的在线名单",x+1464,y+843,18,MUTED,false,2)

func battle_overlay(u):
	if n.show_exit:
		u.panel(0,0,u.W,u.H,Color(DARK,.56))
		var x=u.C.x-256
		var y=u.C.y-120
		u.panel(x,y,512,240,Color(DARK,.96))
		t(u,"退出联机对局？",u.C.x,y+64,29,WHITE,true,1)
		t(u,"退出后将关闭房间，其他玩家也会断开。" if n.server else "退出后，你的座车由 AI 接管。",u.C.x,y+105,18,MUTED,false,1)
		btn(u,"stay",x+51,y+141,193,55,"继续   Esc")
		btn(u,"exit",x+268,y+141,193,55,"退出   Enter",true)
	elif Input.is_key_pressed(KEY_N):
		roster(u,u.C.x-416,u.C.y-308,832,616,true)
