extends RefCounted
const C=preload("res://catalog.gd")
const DARK=Color("#091417")
const TEAL=Color("#92d8c9")
const GOLD=Color("#f2bf66")
const WHITE=Color("#f5f1e5")
const MUTED=Color("#bdc9c9")
const RUST=Color("#ffa182")
const HAIR=Color(.87,.94,.93,.18)
var g
var n
var role=1
var nation=0
var rows=[]
var pick=29
var angle=2.29
var elevation=.19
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
var repaint=0
var prior="menu"
var face=SystemFont.new()
var face_b=SystemFont.new()

# Garage and detail inspection adapted from LeslieChung156's PR #1.
# All selectors resolve to the same profile IDs used by the battle and lobby.
const Fleet=preload("res://fleet.gd")
const WWII_ROLES=[2,1,1,2,1,2,3,2,1,1,1,1,1,3,2,4,3,1,1,2,0,2]
const PAGE=8
var active=false
var test_drive=false
var saved={}
var page=0
var notice=""
var last_room=false

func family(id:int)->int:
	return WWII_ROLES[id] if id<Fleet.GUEST else C.ROWS[id-Fleet.GUEST].role

func side(id:int)->int:
	for i in Fleet.EXTENDED_GROUPS.size():
		if id in Fleet.EXTENDED_GROUPS[i]:return i
	return -1

func filter_ids(kind:int,country:int)->Array:
	var result=[]
	for i in Fleet.NAME.size():
		if family(i)==kind and (country==0 or side(i)+1==country):result.append(i)
	return result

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
	name_field=input_field("可选，联机时使用",12)
	name_field.add_theme_font_size_override("font_size",20)
	name_field.text_submitted.connect(func(_value):
		if accept_name():name_field.release_focus()
	)
	name_field.text_changed.connect(func(_value):
		notice=""
		g.ui.queue_redraw()
	)

func accept_name()->bool:
	if last_room:return true
	var who=name_field.text.strip_edges()
	if who.is_empty():return true
	if who!=n.nick and not n.save_nickname(who):
		notice="请用汉字、字母、数字、短横线或下划线"
		g.ui.queue_redraw()
		return false
	name_field.text=n.nick
	return true

func enter(game):
	if game.mode not in ["menu","deploy","friends"]:return
	g=game
	n=g.net
	last_room=g.mode=="friends"
	var me=g.friends_ui._me(n) if last_room else {}
	if last_room and (n.state!="lobby" or me.is_empty() or g.friends_ui._locked(n,me)):return
	if not is_instance_valid(fill):setup(game)
	prior=g.mode
	var u=g.hero
	saved={"id":u.profile,"yaw":u.yaw,"turret":u.model.turret.rotation,"gun":u.model.gun.rotation,"paint":u.model._paint,"cursor":g.cursor}
	expanded=false
	detail_view=-1
	reset()
	notice=""
	hover_id=""
	hot.clear()
	active=true
	g.mode="garage"
	g.blackout=0.
	g.friends_ui.hide_inputs()
	name_field.text=n.nick
	name_field.visible=not last_room
	if prior=="menu":
		pick=int(g.free_setup.get("profile",-1))
		if pick<0 or pick>=Fleet.NAME.size():pick=u.profile
		repaint=clampi(g.free_setup.get("paint",0),0,g.PAINTS.size()-1)
	elif last_room:
		pick=me.profile
		repaint=g.paint if me.team==0 else g.rival_paint
	else:
		pick=g.roster_own[0]
		repaint=g.paint
	role=family(pick)
	nation=0
	rows=filter_ids(role,nation)
	preview(pick)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	update()
	g.ui.queue_redraw()

# The network can switch to loading or dismiss a room from the polling step.
# Never write the showroom's snapshot into a freshly spawned match vehicle.
func release():
	if not active:return
	active=false
	hot.clear()
	name_field.release_focus()
	name_field.hide()
	fill.hide()
	g.camera.environment=null
	photo_env=null
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func back():
	release()
	g.mode=prior
	g.cursor=saved.cursor
	var u=g.hero
	u.configure(saved.id)
	u.model.set_paint(saved.paint)
	u.model.turret.rotation=saved.turret
	u.model.gun.rotation=saved.gun
	u.yaw=saved.yaw
	u.ground(g.field,.01,true)
	if last_room:
		g.friends_ui._sync(g)
		g.cursor=clampi(g.cursor,0,g.choices().size()-1)
	g.title_camera()
	g.ui.queue_redraw()

func reset():
	drag=false
	angle=2.29
	elevation=.19
	distance=1.

func preview(id):
	pick=id
	page=floori(float(rows.find(pick))/PAGE)
	g.hero.configure(id)
	g.hero.model.set_paint(repaint)
	g.hero.model.turret.rotation=Vector3.ZERO
	g.hero.model.gun.rotation=Vector3.ZERO
	hot.clear()
	notice=""
	g.ui.queue_redraw()

func update():
	if not active:return
	if g.mode!="garage":
		release()
		return
	if last_room and n.state!="lobby":
		release()
		g.mode="friends"
		g.ui.queue_redraw()
		return
	if name_field.visible:
		name_field.position=(g.ui.size*.5+Vector2(-734,344)).round()
		name_field.size=Vector2(317,45)
	var pointer=Input.CURSOR_POINTING_HAND if hover_id!="" else Input.CURSOR_ARROW
	if drag:pointer=Input.CURSOR_DRAG
	Input.set_default_cursor_shape(pointer)
	var u=g.hero
	if u.yaw!=angle:
		u.yaw=angle
		u.ground(g.field,.01,true)
	if detail_view>=0:inspection_camera(u)
	else:
		var size:Vector2=g.ui.size
		var slot=Rect2(size.x*.5-344.,size.y*.5-225.,1072.,511.)
		var yaw=atan((slot.get_center().x-size.x*.5)/(size.y*1.5))
		g.frame_vehicle(slot,Basis.from_euler(Vector3(-elevation,yaw,0.)),distance)
		g.field.weather.position=g.camera.position+Vector3(0,4,-6)
	fill_light(u)

func input_field(label,limit):
	var f=LineEdit.new()
	g.ui.add_child(f)
	f.max_length=limit
	f.focus_mode=Control.FOCUS_CLICK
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
	rows=filter_ids(role,nation)
	if rows.is_empty():
		nation=0
		rows=filter_ids(role,nation)
	preview(rows[0])

func scroll(delta):
	if rows.is_empty():return
	preview(rows[posmod(rows.find(pick)+delta,rows.size())])

func action_at(p):
	for key in hot:
		if hot[key].has_point(p):return key
	return ""

func handle(e):
	if detail_view>=0:
		inspect_input(e)
		return
	if name_field.visible:
		if e is InputEventKey and name_field.has_focus():
			if e.pressed and e.keycode==KEY_ESCAPE:name_field.release_focus()
			return
		if e is InputEventMouseButton and e.pressed:
			if name_field.get_rect().has_point(e.position):return
			name_field.release_focus()
	if e is InputEventKey and e.pressed:
		if e.echo and e.keycode not in [KEY_W,KEY_S,KEY_UP,KEY_DOWN]:return
		match e.keycode:
			KEY_ESCAPE:act("specs" if expanded else "back")
			KEY_W,KEY_UP:scroll(-1)
			KEY_S,KEY_DOWN:scroll(1)
			KEY_A,KEY_LEFT:filter_pick(posmod(role-1,5),nation)
			KEY_D,KEY_RIGHT:filter_pick(posmod(role+1,5),nation)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:filter_pick(e.keycode-KEY_1,0)
			KEY_ENTER,KEY_KP_ENTER:act("equip")
			KEY_R:act("reset")
			KEY_V:act("inspect")
			KEY_L:act("link")
			KEY_C:act("coat")
			KEY_TAB:act("specs")
			KEY_PAGEUP:act("prev")
			KEY_PAGEDOWN:act("next")
	if e is InputEventMouseMotion:
		var key=action_at(e.position)
		if key!=hover_id:
			hover_id=key
			g.ui.queue_redraw()
		if drag:
			angle=wrapf(angle-e.relative.x*.008,-PI,PI)
			elevation=clampf(elevation+e.relative.y*.004,.04,1.18)
	elif e is InputEventMouseButton:
		if not e.pressed:
			if e.button_index==MOUSE_BUTTON_LEFT:drag=false
			return
		var key=action_at(e.position)
		if e.button_index==MOUSE_BUTTON_LEFT:
			if key!="":act(key)
			elif e.position.x>g.ui.size.x*.5-380.:drag=true
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var d=1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if e.position.x<g.ui.size.x*.5-368:scroll(d)
			else:distance=clampf(distance+.065*d,.58,1.55)

func seat_notice()->String:
	var me=g.friends_ui._me(n)
	if me.is_empty():return "正在同步，请稍候"
	if g.friends_ui._locked(n,me):return "请先返回房间取消准备"
	if me.captain:
		var remaining=Fleet.FUNDS[n.budget]-Fleet.COST[pick]
		var cheapest=Fleet.COST[pick]
		for id in Fleet.pool(side(pick),true):cheapest=mini(cheapest,Fleet.COST[id])
		if remaining<cheapest*(g.friends_ui._crew(n,me.team).size()-1):
			return "剩余点数不足以为每位队友保留座位"
		return ""
	if me.profile==pick:return ""
	for slot in range(1,me.roster.size()):
		if me.roster[slot]==pick and g.friends_ui._free(n,me,slot):return ""
	return "该车型暂无空位，请与队长协调编队"

func select_room():
	notice=seat_notice()
	if notice!="":return
	var me=g.friends_ui._me(n)
	if pick!=me.profile:
		if me.nation!=side(pick):n.autofill(side(pick),pick)
		else:g.friends_ui._cycle_seat(n,me,1,pick)
		if me.profile!=pick:
			notice=n.status if n.status!="" else "请检查编队剩余点数"
			return
	back()
	g.cursor=g.friends_ui.SEAT

func equip(action:String):
	if last_room:
		if action=="equip":select_room()
		return
	if not accept_name():
		name_field.grab_focus()
		return
	back()
	if prior=="menu":g.deployment(false)
	if g.manual_enabled and pick in g.manual_own:
		g.manual_own.erase(pick)
		g.manual_own.push_front(pick)
	else:
		g.manual_enabled=false
		g.manual_unlimited=false
	if g.enemy_side==side(pick):g.enemy_side=g.own_side
	g.own_side=side(pick)
	g.free_profile=pick
	g.paint=repaint
	g.cursor=4
	g.refresh_team()
	if action=="link":g.friends_ui.open(g)
	elif action=="solo":
		test_drive=true
		g.adjust_team("部署出发",1)
	else:g.save_settings()

func act(key):
	if key=="" or key=="specs_panel":return
	g.sound.play("click")
	if key.begins_with("role"):filter_pick(int(key.substr(4)),nation)
	elif key.begins_with("pick"):preview(int(key.substr(4)))
	else:
		match key:
			"filter","filter_back":
				var step=1 if key=="filter" else -1
				var count=Fleet.EXTENDED_SIDES.size()+1
				for i in range(1,count+1):
					var f=posmod(nation+i*step,count)
					if not filter_ids(role,f).is_empty():
						filter_pick(role,f)
						break
			"prev","next":
				var pages=ceili(float(rows.size())/PAGE)
				if pages>1:preview(rows[posmod(page+(1 if key=="next" else -1),pages)*PAGE])
			"specs","close_specs":
				expanded=not expanded
				drag=false
			"inspect":set_view(4 if pick==43 else 2 if pick in [36,29] else 0)
			"reset":reset()
			"coat":
				repaint=posmod(repaint+1,g.PAINTS.size())
				g.hero.model.set_paint(repaint)
			"equip","solo","link":equip(key)
			"back":back()
	g.ui.queue_redraw()

func draw(u):
	hot.clear()
	if detail_view>=0:inspect_ui(u)
	else:garage(u)

func set_view(index):
	detail_view=index
	orbit=Vector2.ZERO
	magnifier=1.
	drag=false
	hot.clear()
	hover_id=""
	name_field.visible=index<0 and not last_room
	update()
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
	if e is InputEventKey and e.echo and e.keycode in [KEY_ESCAPE,KEY_V]:return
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
	var views=["整车","侧面","轮组","战斗室" if pick in Fleet.FIXED else "炮塔"]
	if pick==43:views.append("战斗室")
	u.fade("down",0,0,u.W,142,.88)
	u.fade("up",0,u.H-164,u.W,164,.94)
	t(u,"细节预览",42,62,22,GOLD,true,0,2)
	t(u,"/    "+Fleet.NAME[pick],165,63,26,WHITE,true,0,2)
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
	var label=Fleet.EXTENDED_SIDES[nation-1] if nation>0 else "全部车系"
	t(u,label,left+248,sy+44,18,GOLD,true,1)
	chevron(u,"filter_back",left+176,sy+37,true)
	chevron(u,"filter",left+318,sy+37)
	for j in mini(PAGE,rows.size()-page*PAGE):
		var id=rows[page*PAGE+j]
		var key="pick"+str(id)
		var ly=sy+70+j*59
		hot[key]=Rect2(left,ly,351,58)
		var focus=id==pick
		u.line(left+18,ly,left+334,ly,HAIR)
		if focus or key==hover_id:u.panel(left,ly,351,58,Color(GOLD,.19 if focus else .09))
		if focus:
			u.panel(left,ly,4,58,GOLD)
			u.line(left+5,ly,left+350,ly,Color(GOLD,.53))
		t(u,Fleet.EXTENDED_SIDES[side(id)],left+43,ly+36,17,TEAL if focus else MUTED,true,1)
		t(u,Fleet.CODE[id],left+81,ly+36,19 if Fleet.CODE[id].length()<14 else 17,WHITE,true)
		t(u,"%d 点"%Fleet.COST[id],left+329,ly+36,16,GOLD if focus else MUTED,false,2)
	u.line(left+18,sy+543,left+334,sy+543,HAIR)
	var count=ceili(float(rows.size())/PAGE)
	btn(u,"prev",left+13,sy+550,81,38,"上一页",false,16,count<2)
	t(u,"%d   /   %d"%[page+1,count],left+176,sy+576,18,MUTED,true,1)
	btn(u,"next",left+257,sy+550,81,38,"下一页",false,16,count<2)
	var main_x=x+387
	var title=Fleet.NAME[pick]
	var font_size=clampi(int(760./maxf(1.,face_b.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,48).x)*48.),30,48)
	t(u,title,main_x,y+166,font_size,WHITE,true,0,4)
	var desc=Fleet.EXTENDED_SIDES[side(pick)]+"    /    "+C.LABELS[role]+"    /    %d 点    /    %.1f 吨    /    %d 人"%[Fleet.COST[pick],Fleet.MASS[pick],Fleet.CREW[pick]]
	t(u,desc,main_x+1,y+208,20,GOLD,true,0,3)
	t(u,"拖动旋转    滚轮缩放",x+width,y+140,17,WHITE,false,2,3)
	btn(u,"reset",x+width-292,y+157,115,48,"复位  R",false,17)
	btn(u,"inspect",x+width-167,y+157,167,48,"查看内舱  V" if pick==43 else "细节预览  V",false,18)
	if expanded:show_specs(u,main_x,y+502)
	u.panel(left,y+742,351,112,Color(DARK,.88))
	t(u,"玩家昵称",left+17,y+775,19,WHITE,true)
	var reason=notice
	if last_room:
		var me=g.friends_ui._me(n)
		t(u,"队长" if me.get("captain",false) else "队员",left+333,y+775,16,TEAL,false,2)
		t(u,n.nick,left+17,y+826,22,GOLD,true)
		if reason=="":reason=seat_notice()
	else:
		t(u,"联机使用    %d / 12"%name_field.text.length(),left+333,y+775,16,TEAL,false,2)
	var hint="1–5 选择车种     /     W、S 切换座车     /     PgUp、PgDn 翻页"
	if last_room:hint="房间内的涂装仅供预览    /    队长调整阵营时将自动编队"
	elif g.free_setup.get("manual",false) and pick not in g.free_setup.get("home",[]):
		hint="选定当前座车会切换到自动编队"
	t(u,reason if reason!="" else hint,main_x,y+765,18,RUST if reason!="" else MUTED,true,0,3)
	btn(u,"specs",main_x,y+794,174,60,"收起参数   Tab" if expanded else "车辆参数   Tab",false,18)
	btn(u,"coat",main_x+186,y+794,208,60,"涂装   "+g.PAINTS[repaint],false,18)
	if not last_room:
		btn(u,"solo",x+width-612,y+794,166,60,"单人试驾",false,20)
		btn(u,"link",x+width-434,y+794,182,60,"好友联机   L",false,20)
	btn(u,"equip",x+width-240,y+794,240,60,"选定并返回房间" if last_room else "带入编队   Enter",true,20,last_room and seat_notice()!="")

func show_specs(u,x,y):
	var w=858.
	var armored=[]
	for f in [g.Contact.Face.FRONT,g.Contact.Face.LEFT,g.Contact.Face.REAR]:
		armored.append(roundi(100.*Fleet.GUARD[pick]*g.Contact.SHIELD[f]))
	var cycle=Fleet.CYCLE[pick]*(1.06 if g.hard else 1.)
	var stats=[
		["整车耐久","%d HP"%Fleet.HP[pick]],
		["防护分    前 / 侧 / 后","%d / %d / %d"%armored],
		["AP    穿透分 / 伤害","%d / %d HP"%[roundi(100.*Fleet.round_power(pick,0)),roundi(Fleet.round_damage(pick,0))]],
		["HE    穿透分 / 伤害","%d / %d HP"%[roundi(100.*Fleet.round_power(pick,1)),roundi(Fleet.round_damage(pick,1))]],
		["装填时间","%.2f s"%cycle],
		["部件    车体 / 上部 / 单履带","%d / %d / %d"%Fleet.PARTS[pick]],
		["停车长按 R 抢修","1 个抢修包 / 6 s"],
		["前进 / 倒车","%d / %.1f km/h"%[Fleet.SPEED[pick],minf(5.3*3.6,Fleet.SPEED[pick]*.75)]],
		["起步加速度","%.2f m/s²"%(2.6*g.hero.response)],
		["原地转向","%.1f °/s"%rad_to_deg(.82*Fleet.TURN[pick])],
		["炮管横移" if pick in Fleet.FIXED else "炮塔转速","%.1f °/s"%(41.*Fleet.TURN[pick])],
		["火炮形式","固定战斗室" if pick in Fleet.FIXED else "旋转炮塔"]]
	u.panel(x,y,w,236,Color(DARK,.96))
	u.panel(x,y,w,2,GOLD)
	t(u,"游戏参数    /    "+("老兵" if g.hard else "标准")+"难度",x+20,y+33,19,GOLD,true)
	t(u,"平整道路    /    全车完好    /    伤害按直接贯穿计算",x+w-75,y+32,16,MUTED,false,2)
	hot["close_specs"]=Rect2(x+w-54,y,54,45)
	t(u,"×",x+w-26,y+33,26,GOLD if hover_id=="close_specs" else WHITE,true,1)
	hot["specs_panel"]=Rect2(x,y,w-54,236)
	u.line(x+18,y+48,x+w-18,y+48,HAIR)
	u.line(x+w*.5,y+60,x+w*.5,y+220,HAIR)
	for i in stats.size():
		var col=x+floori(float(i)/6.)*w*.5
		var ty=y+76+i%6*28
		t(u,stats[i][0],col+21,ty,17,MUTED)
		t(u,stats[i][1],col+w*.5-21,ty,18,TEAL if i in [0,2,3,7] else WHITE,true,2)
