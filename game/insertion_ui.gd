extends RefCounted
## The map stays at native resolution. Its center and scale are also used by
## the deployment controller to convert pointer positions to world X/Z.
const Fleet=preload("res://fleet.gd")
const ROWS=["A 点前沿","B 点前沿","中路集结","后方基地","自选位置"]
const NORTH_ROWS=["C 点前沿","D 点前沿","中路集结","北侧基地","自选位置"]
const SEA_ROWS=["A 点外海","B 点外海","中央航道","己方锚地","自选海域"]
const NORTH_SEA_ROWS=["C 点外海","D 点外海","中央航道","北侧锚地","自选海域"]
const WIDTH=646.
const BLUE=Color("#146c9f")
const RED=Color("#ae4329")
const INK=Color("#13272f")
const IVORY=Color("#f7f2dc")

static func draw(ui,game):
	var state=game.insertion
	var corner:Vector2=(ui.C-Vector2(645,375)).round()
	state.paper=Rect2(corner,Vector2(ui.cartography.size))
	state.pins.resize(4)
	state.boxes.resize(4)
	var center:Vector2=state.paper.get_center()
	var scale1:float=ui.map_scale
	for i in 4:
		var p:Vector3=state.points[i]
		state.pins[i]=center+Vector2(p.x,p.z)*scale1 if p.is_finite() else Vector2.INF
	var here:Vector3=state.position
	var current:=Vector2(here.x,here.z)
	var target:Vector2=game.ops.SITES[state.target]
	ui.panel(0,0,ui.W,ui.H,Color(ui.DEEP,1. if game.net.state=="deploying" else .93))
	_draw_chart(ui,game,center,scale1,current,target)
	_draw_orders(ui,game,corner+Vector2(644,0),current.distance_to(target))


static func _draw_chart(ui,game,center:Vector2,scale1:float,current:Vector2,target:Vector2):
	var state=game.insertion
	var paper:Rect2=state.paper
	ui.draw_rect(paper.grow(7),Color(ui.PAPER,.22),false,1.)
	ui.draw_texture_rect(ui.cartography.get_texture(),paper,false)
	# Match the deployment limits. Sample the coast on the same grid as the
	# cartography viewport so the ten-metre inland margin stays visible.
	var rim:=PackedVector2Array()
	var sign_z:float=-1. if state.north else 1.
	var zone:=RED if state.north else BLUE
	for v in [Vector2(state.SIDE,state.FRONT*sign_z),Vector2(state.SIDE,state.REAR*sign_z)]:
		rim.append(center+v*scale1)
	if game.arena==5:
		for depth in range(int(state.REAR),int(state.FRONT)-1,-5):
			var z:float=depth*sign_z
			rim.append(center+Vector2(maxf(-state.SIDE,game.field.shore(z)+state.WATER_MARGIN),z)*scale1)
	else:
		rim.append(center+Vector2(-state.SIDE,state.REAR*sign_z)*scale1)
		rim.append(center+Vector2(-state.SIDE,state.FRONT*sign_z)*scale1)
	if game.hero.naval:
		ui.draw_colored_polygon(rim,Color(zone,.20))
		game.field.draw_islands(ui,center,scale1)
		rim.append(rim[0])
		ui.draw_polyline(rim,zone,2.2,true)
	elif game.arena==7:
		game.field.draw_beaches(ui,center,scale1,state,zone)
	else:
		ui.draw_colored_polygon(rim,Color(zone,.36))
		rim.append(rim[0])
		ui.draw_polyline(rim,zone,2.2,true)
	if game.arena==8:game.field.city.chart(ui,center,scale1)
	var top:=paper.position
	var north:=top+Vector2(34,42)
	ui.text_at("N",north.x,north.y-9,20,INK,ui.BOLD,1)
	ui.draw_colored_polygon(PackedVector2Array([north,north+Vector2(-9,29),north+Vector2(0,23),north+Vector2(9,29)]),INK)
	var end:=paper.end.x-27.
	var start:=end-100.*scale1
	ui.text_at("100 m",(start+end)*.5,top.y+32,16,INK,ui.mono,1)
	ui.line(start,top.y+43,end,top.y+43,INK,2.)
	for tick in [start,end]:ui.line(tick,top.y+36,tick,top.y+45,INK,2.)

	var pin:=center+current*scale1
	var goal:=center+target*scale1
	if current.is_finite() and pin.distance_to(goal)>30.:
		ui.draw_dashed_line(pin,goal,INK,4.,7.)
		ui.draw_dashed_line(pin,goal,ui.GOLD,2.,7.)
	_draw_sites(ui,game,center,scale1,pin)
	for i in 4:
		var p:Vector2=state.pins[i]
		if not p.is_finite():continue
		var selected:bool=state.choice==i
		var focus:bool=not state.locked(game) and state.hot==i
		if selected or focus:
			ui.draw_circle(p,24.,INK)
			ui.draw_circle(p,22.,ui.GOLD if selected else IVORY)
		ui.draw_circle(p,18.,INK if selected else IVORY)
		ui.draw_circle(p,16.,ui.GOLD if selected else RED if state.north else ui.MAP_BLUE)
		ui.text_at(str(i+1),p.x,p.y+8.,22,INK if selected else IVORY,ui.BOLD,1)
	if state.choice==4 and current.is_finite():
		# A custom point has a distinct silhouette even on a small display.
		ui.draw_circle(pin,21.,INK)
		ui.draw_circle(pin,19.,ui.GOLD)
		ui.draw_circle(pin,16.,INK)
		var diamond:=PackedVector2Array()
		for d in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			diamond.append(pin+d*13.)
		ui.draw_colored_polygon(diamond,ui.GOLD)
		ui.draw_circle(pin,4.,INK)


static func _draw_sites(ui,game,center:Vector2,scale1:float,pin:Vector2):
	var state=game.insertion
	var op=game.ops
	var occupied:Array[Rect2]=[]
	if game.arena==8:
		for s in [-1.,1.]:
			var center_zone:Vector2=center+game.field.city.OFFICE*scale1*s
			occupied.append(Rect2(center_zone-Vector2(36,14),Vector2(72,28)))
	for p in state.pins:
		if p.is_finite():occupied.append(Rect2(p-Vector2(25,25),Vector2(50,50)))
	if state.choice==4 and pin.is_finite():occupied.append(Rect2(pin-Vector2(22,22),Vector2(44,44)))
	for i in 4:
		var at:Vector2=center+op.SITES[i]*scale1
		var is_goal:bool=i==state.target
		var color:Color=ui.GOLD if is_goal else IVORY
		var span:float=ui.BOLD.get_string_size(op.NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+47.
		# Move only the nameplate when a custom pin is near a site. The
		# dot and all four selectable positions stay on the exact coordinates.
		var box:=Rect2(at-Vector2(span*.5,48),Vector2(span,28))
		for offset in [Vector2(0,-35),Vector2(0,-60),Vector2(0,35),Vector2(-span*.5-29,0),Vector2(span*.5+29,0),Vector2(0,-88)]:
			var option:=Rect2(at+offset-Vector2(span*.5,14),Vector2(span,28))
			if not state.paper.encloses(option):continue
			var free:=true
			for other in occupied:
				if other.intersects(option):
					free=false
					break
			if free:
				box=option
				break
		occupied.append(box.grow(3))
		ui.draw_line(at,box.get_center(),INK,1.6,true)
		ui.draw_circle(at,7.,INK)
		ui.draw_circle(at,4.5,color)
		ui.draw_rect(box,INK)
		ui.panel(box.position.x+2,box.position.y+2,25,24,color)
		ui.text_at(op.LETTERS[i],box.position.x+14,box.position.y+21,17,INK,ui.BOLD,1)
		ui.text_at(op.NAMES[i],box.position.x+36,box.position.y+21,17,color,ui.BOLD)


static func _draw_orders(ui,game,corner:Vector2,distance:float):
	var state=game.insertion
	var online:bool=game.net.state=="deploying"
	var locked:bool=state.locked(game)
	var rows:=NORTH_ROWS if state.north else ROWS
	if game.hero.naval:rows=NORTH_SEA_ROWS if state.north else SEA_ROWS
	var side:Color=ui.RUST if state.north else ui.CYAN
	var first:=2 if state.north else 0
	var x:=corner.x
	var y:=corner.y
	var end:=x+WIDTH
	ui.panel(x,y+6,33,4,ui.GOLD)
	ui.tracked("SKIRMISH   /   DEPLOYMENT",x+49,y+15,16,2.,ui.GOLD,ui.mono)
	ui.text_at(game.MAPS[game.arena],end,y+16,20,ui.CYAN,ui.BOLD,2)
	ui.text_at("选择出发位置",x-3,y+81,48,ui.PAPER,ui.BOLD)
	if online:
		var seconds:=clampi(60-floori((Time.get_ticks_msec()-game.net._stage_time)*.001),0,60)
		ui.text_at("红队   /   北侧" if state.north else "蓝队   /   南侧",end-100,y+76,23,side,ui.BOLD,2)
		ui.text_at("%02d s"%seconds,end,y+76,23,ui.GOLD if seconds>10 else ui.RUST,ui.mono,2)
	ui.text_at("座车",x,y+125,19,ui.DULL)
	ui.text_at(Fleet.SIDES[game.own_side]+"    /    "+Fleet.NAME[game.hero.profile],x+68,y+126,22,ui.PAPER,ui.BOLD)
	ui.line(x,y+148,end,y+148)
	ui.text_at("快捷部署",x,y+180,18,side,ui.BOLD)
	ui.text_at("选点已锁定" if locked else "数字 1–4 或方向键切换",end,y+180,18,ui.DULL,ui.REG,2)
	var tips=["靠近"+game.ops.NAMES[first],"靠近"+game.ops.NAMES[first+1],"向两翼机动","从后方跟进"]
	if game.arena==7:tips[2]="入水自动展开浮具"
	if game.hero.naval:tips=["掩护"+game.ops.NAMES[first]+"登陆","掩护"+game.ops.NAMES[first+1]+"登陆","截击敌方舰艇","编队出航"]
	if game.arena==9:tips[2]="沿河谷公路推进"
	if game.arena==8:tips[2]="车站前大道" if state.north else "总统府前大道"
	for i in 4:
		var box:=Rect2(x,y+196+i*67,WIDTH,59)
		state.boxes[i]=box
		var available:bool=state.pins[i].is_finite()
		var selected:bool=state.choice==i and available
		var hot:bool=not locked and state.hot==i and available
		var tone:Color=ui.GOLD if selected else side if available else ui.DULL
		var top:=box.position.y
		ui.draw_rect(box,Color(tone,.16 if selected or hot else .075))
		if selected or hot:
			ui.draw_rect(box,Color(tone,.85 if selected else .52),false,1.5)
			ui.panel(x,top,4.,box.size.y,tone)
		ui.panel(x+19,top+13,34,33,tone if available else Color(tone,.35))
		ui.text_at(str(i+1),x+36,top+37,22,ui.INK,ui.mono,1)
		ui.text_at(rows[i],x+78,top+38,22,ui.PAPER if available else ui.DULL,ui.BOLD)
		ui.text_at(tips[i] if available else "暂不可用",x+266,top+37,19,ui.DULL)
		if selected:ui.text_at("已选",end-24,top+37,19,ui.GOLD,ui.BOLD,2)
	ui.line(x,y+481,end,y+481)
	ui.text_at("当前选点",x,y+518,17,ui.DULL)
	ui.text_at("建议目标",x+217,y+518,17,ui.DULL)
	ui.text_at("直线距离",end,y+518,17,ui.DULL,ui.REG,2)
	ui.text_at(rows[state.choice] if state.choice>=0 else "待选",x,y+561,27,ui.GOLD,ui.BOLD)
	ui.text_at(game.ops.LETTERS[state.target]+"   "+game.ops.NAMES[state.target],x+217,y+561,26,ui.PAPER,ui.BOLD)
	ui.text_at("%d m"%roundi(distance) if is_finite(distance) else "—",end,y+561,29,ui.PAPER,ui.mono,2)
	ui.panel(x,y+600,16,16,RED if state.north else BLUE)
	var hint:="左键点击地图红色区域，自选出发位置。" if state.north else "左键点击地图蓝色区域，自选出发位置。"
	if game.hero.naval:hint="左键点击有色海域，自选舰位。浮标网以内为锚地。"
	if locked:hint="位置已确认，所有车组就绪后同时出发。"
	elif game.arena==8:hint="绿区禁入　黄菱易爆　橙菱倒塌　红叉封路"
	ui.text_at(hint,x+31,y+615,19,side)
	var note:String=state.note
	if locked:note=""
	var alert:=not note.is_empty()
	if not alert:
		if online and not game.net.status.is_empty():
			note=game.net.status.replace("60 秒后自动部署","倒计时结束后自动部署")
		else:note="金色标记为当前选点，虚线指向建议目标。"
	var fs:=18
	while fs>14 and ui.REG.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>WIDTH-31:fs-=1
	ui.draw_circle(Vector2(x+8,y+645),7.,ui.RUST if alert else ui.GOLD)
	ui.text_at(note,x+31,y+652,fs,ui.RUST if alert else ui.DULL)
	state.back=Rect2(x,y+684,230,66)
	state.confirm=Rect2(x+244,y+684,WIDTH-244,66)
	ui.draw_rect(state.back,Color(ui.PAPER,.19 if state.hot==6 else .08))
	ui.draw_rect(state.back,Color(ui.PAPER,.78 if state.hot==6 else .27),false,1.)
	ui.text_at("Esc    退出房间" if online else "Esc    返回编队",state.back.get_center().x,y+725,22,ui.PAPER,ui.BOLD,1)
	ui.draw_rect(state.confirm,Color(ui.GOLD,.13) if locked else ui.PAPER if state.hot==5 else ui.GOLD)
	var action:="等待其他车组" if locked else "Enter    确认位置" if online else "Enter    确认出发"
	ui.text_at(action,state.confirm.get_center().x,y+726,24,ui.GOLD if locked else ui.INK,ui.BOLD,1)
