extends RefCounted
## The map stays at native resolution. Its center and scale are also used by
## the deployment controller to convert pointer positions to world X/Z.
const Fleet=preload("res://fleet.gd")
const Command=preload("res://staff_ui.gd")
const Staff=preload("res://staff.gd")
const ROWS=["A 点前沿","B 点前沿","中路集结","后方基地","自选位置"]
const NORTH_ROWS=["C 点前沿","D 点前沿","中路集结","后方基地","自选位置"]
const SEA_ROWS=["A 点外海","B 点外海","中央航道","己方锚地","自选海域"]
const NORTH_SEA_ROWS=["C 点外海","D 点外海","中央航道","己方锚地","自选海域"]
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
	if game.arena==7:
		game.field.draw_zone(ui,center,scale1,state.north,game.hero.naval,zone)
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
	_draw_plan(ui,game,center,scale1,current)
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


# Where each squad assembles and the relays it visits in order.
static func _draw_plan(ui,game,center:Vector2,scale1:float,current:Vector2):
	var state=game.insertion
	var staff=game.ops.staff
	if staff==null or not current.is_finite():return
	var side1:=int(state.north)
	var plan=state.orders()
	var beside:=0
	for k in 3:
		var row:Array=plan.rows[k]
		var list:Array=staff.members(k,side1)
		if row[0]==Staff.FREE or list.is_empty():continue
		var tint:Color=Command.CHART[k]
		var from:Vector2=staff.staging(row,side1,current)
		var fleet:bool=list.all(func(u):return u.naval)
		if fleet and game.sea:from=game.sea.home(state.north)
		var at:Vector2=center+from*scale1
		if row[0]==Staff.FOLLOW:
			at+=Vector2(-34+34*beside,34)
			beside+=1
		else:
			at.x+=[-13.,0.,13.][k]
			var last:=at
			for i in row[2].size():
				var q:Vector2=center+game.ops.SITES[plan.seen(row[2][i],side1)]*scale1+Vector2([-7.,0.,7.][k],0)
				Command.arrow(ui,last,q,tint,14.,13.)
				last=q
		ui.draw_circle(at,13.,ui.PAPER)
		ui.draw_circle(at,11.5,tint)
		ui.text_at(Staff.TAGS[k],at.x,at.y+6,15,ui.PAPER,ui.BOLD,1)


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
	ui.text_at("出发位置与作战方案",x-2,y+63,36,ui.PAPER,ui.BOLD)
	if online:
		var seconds:=clampi(60-floori((Time.get_ticks_msec()-game.net._stage_time)*.001),0,60)
		ui.text_at("红队" if state.north else "蓝队",end-88,y+61,21,side,ui.BOLD,2)
		ui.text_at("%02d s"%seconds,end,y+61,23,ui.GOLD if seconds>10 else ui.RUST,ui.mono,2)
	ui.text_at("座车",x,y+95,17,ui.DULL)
	ui.text_at(Fleet.SIDES[game.own_side]+"    /    "+Fleet.NAME[game.hero.profile],x+50,y+96,19,ui.PAPER,ui.BOLD)
	ui.line(x,y+110,end,y+110)
	ui.text_at("出发位置",x,y+138,18,side,ui.BOLD)
	ui.text_at("选点已锁定" if locked else "数字 1–4 或点击地图有色区域",end,y+138,16,ui.DULL,ui.REG,2)
	var tips=["靠近"+game.ops.NAMES[first],"靠近"+game.ops.NAMES[first+1],"向两翼机动","从后方跟进"]
	if game.arena==7:tips[2]="入水自动展开浮具"
	if game.hero.naval:tips=["掩护"+game.ops.NAMES[first]+"登陆","掩护"+game.ops.NAMES[first+1]+"登陆","截击敌方舰艇","编队出航"]
	if game.arena==9:tips[2]="沿河谷公路推进"
	if game.arena==8:tips[2]="车站前大道" if state.north else "总统府前大道"
	for i in 4:
		var box:=Rect2(x+(i%2)*(WIDTH*.5+4.),y+150+(i/2)*50,WIDTH*.5-4.,43)
		state.boxes[i]=box
		var available:bool=state.pins[i].is_finite()
		var selected:bool=state.choice==i and available
		var hot:bool=not locked and state.hot==i and available
		var tone:Color=ui.GOLD if selected else side if available else ui.DULL
		var top:=box.position.y
		var bx:=box.position.x
		ui.draw_rect(box,Color(tone,.16 if selected or hot else .075))
		if selected or hot:ui.draw_rect(box,Color(tone,.85 if selected else .52),false,1.5)
		ui.panel(bx+8,top+8,27,27,tone if available else Color(tone,.35))
		ui.text_at(str(i+1),bx+21.5,top+28,19,ui.INK,ui.mono,1)
		ui.text_at(rows[i],bx+46,top+29,18,ui.PAPER if available else ui.DULL,ui.BOLD)
		ui.text_at(tips[i] if available else "暂不可用",box.end.x-10,top+28,15,ui.GOLD if selected else ui.DULL,ui.REG,2)
	_draw_squads(ui,game,x,y+258.,end)
	var note:String=state.note
	if locked:note=""
	var alert:=not note.is_empty()
	if not alert:
		if locked:note="位置已确认，所有车组就绪后同时出发。"
		elif online and not game.net.status.is_empty():
			note=game.net.status.replace("60 秒后自动部署","倒计时结束后自动部署")
		elif game.arena==8:note="绿区禁入　黄菱易爆　橙菱倒塌　红叉封路"
		elif game.hero.naval:note="点击有色海域可自选舰位。"
		else:note="金色标记为出发点。"
	var goal:="建议目标  %s  %s"%[game.ops.LETTERS[state.target],game.ops.NAMES[state.target]]
	if is_finite(distance):goal+="   %d m"%roundi(distance)
	ui.text_at(goal,end,y+669,16,ui.PAPER,ui.BOLD,2)
	var room:float=WIDTH-31.-ui.BOLD.get_string_size(goal,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x-14.
	var fs:=17
	while fs>12 and ui.REG.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>room:fs-=1
	ui.draw_circle(Vector2(x+8,y+663),6.,ui.RUST if alert else RED if state.north else BLUE)
	ui.text_at(note,x+25,y+669,fs,ui.RUST if alert else side)
	state.back=Rect2(x,y+690,230,60)
	state.confirm=Rect2(x+244,y+690,WIDTH-244,60)
	ui.draw_rect(state.back,Color(ui.PAPER,.19 if state.hot==6 else .08))
	ui.draw_rect(state.back,Color(ui.PAPER,.78 if state.hot==6 else .27),false,1.)
	ui.text_at("Esc    退出房间" if online else "Esc    返回编队",state.back.get_center().x,y+727,21,ui.PAPER,ui.BOLD,1)
	ui.draw_rect(state.confirm,Color(ui.GOLD,.13) if locked else ui.PAPER if state.hot==5 else ui.GOLD)
	var action:="等待其他车组" if locked else "Enter    确认位置与方案" if online else "Enter    确认出发"
	ui.text_at(action,state.confirm.get_center().x,y+728,23,ui.GOLD if locked else ui.INK,ui.BOLD,1)

static func _button(ui,box:Rect2,label:String,tone:Color,on:bool,hot:bool,fs:=16):
	ui.draw_rect(box,Color(tone,.92 if on else .27 if hot else .11))
	ui.draw_rect(box,Color(tone,.95 if hot else .45),false,1.)
	ui.text_at(label,box.get_center().x,box.position.y+box.size.y*.5+fs*.36,fs,ui.INK if on else ui.PAPER,ui.BOLD,1)

# Five ready plans on top, then one row for every squad. A click changes one
# field; a right click steps back or, on the map, adds the nearest relay.
static func _draw_squads(ui,game,x:float,y:float,end:float):
	var state=game.insertion
	var staff=game.ops.staff
	var side1:=int(state.north)
	var plan=state.orders()
	var open:bool=state.leads and not state.locked(game)
	var hot:Array=state.hot_order if open else []
	state.chips.clear()
	state.cards.clear()
	state.task_boxes.clear()
	state.stance_boxes.clear()
	state.site_boxes.clear()
	state.seats.clear()
	ui.line(x,y,end,y)
	ui.text_at("作战方案",x,y+28,18,ui.GOLD,ui.BOLD)
	if staff==null or staff.roster(side1).is_empty():
		ui.text_at("单车出战，没有可指挥的友车。",x,y+76,19,ui.DULL)
		return
	ui.text_at("Q / E 切换" if open else "由队长制定" if not state.leads else "方案已锁定",end,y+28,16,ui.DULL,ui.REG,2)
	if plan.preset==plan.CUSTOM:ui.text_at(plan.NAMES[plan.CUSTOM],x+92,y+28,16,ui.PAPER,ui.BOLD)
	var w:=(WIDTH-32.)/5.
	for i in 5:
		var box:=Rect2(x+i*(w+8.),y+40,w,36)
		if open:state.chips.append(box)
		_button(ui,box,plan.NAMES[i],ui.GOLD,plan.preset==i,hot==["plan",i,0],17)
	ui.text_at(plan.note(side1),x,y+99,16,ui.PAPER)
	for k in 3:
		var row:Array=plan.rows[k]
		var list:Array=staff.members(k,side1)
		list.sort_custom(func(a,b):return a.code<b.code)
		var tone:Color=Command.TINT[k]
		var top:=y+112.+k*92.
		var card:=Rect2(x,top,WIDTH,86)
		state.cards.append(card)
		ui.draw_rect(card,Color(tone,.13 if state.active==k and open else .06))
		ui.panel(x,top,4,86,tone)
		ui.panel(x+14,top+9,31,31,tone)
		ui.text_at(Staff.TAGS[k],x+29.5,top+32,20,ui.INK,ui.BOLD,1)
		var ships:bool=not list.is_empty() and list.all(func(u):return u.naval)
		ui.text_at("%d %s"%[list.size(),"舰" if ships else "车"] if not list.is_empty() else "空",x+55,top+31,16,ui.PAPER if not list.is_empty() else ui.DULL)
		var task_box:=Rect2(x+112,top+8,104,33)
		state.task_boxes.append(task_box)
		var verb:String={Staff.FREE:"自主行动",Staff.PUSH:"推进",Staff.GUARD:"驻守",Staff.FOLLOW:"跟随座车"}[row[0]]
		_button(ui,task_box,verb,tone,false,hot==["task",k,0])
		var letters:Array[Rect2]=[]
		for i in 4:
			var box:=Rect2(x+226+i*45,top+8,40,33)
			letters.append(box)
			var order:int=row[2].find(plan.seen(i,side1))
			_button(ui,box,game.ops.LETTERS[i],tone,order>=0,hot==["site",k,i],18)
			if row[2].size()>1 and order>=0:
				ui.draw_circle(box.position+Vector2(38,3),8.,ui.INK)
				ui.text_at(str(order+1),box.position.x+38,box.position.y+8,13,ui.GOLD,ui.BOLD,1)
		state.site_boxes.append(letters)
		var stance_box:=Rect2(x+414,top+8,84,33)
		state.stance_boxes.append(stance_box)
		_button(ui,stance_box,Staff.STANCES[row[1]],tone,false,hot==["stance",k,0])
		var brief:=["受损早撤","","猛攻不停"][row[1]] as String
		ui.text_at(brief,end-12,top+30,15,ui.DULL,ui.REG,2)
		if list.is_empty():
			ui.text_at("点其他队的车辆可调入本队",x+14,top+69,15,ui.DULL)
			continue
		var chip:=minf(126.,(WIDTH-20.)/list.size()-6.)
		for i in list.size():
			var u=list[i]
			var box:=Rect2(x+14+i*(chip+6.),top+50,chip,27)
			state.seats.append([box,u])
			var on:bool=hot.size()==3 and hot[0]=="seat" and hot[2]==u
			ui.draw_rect(box,Color(ui.PAPER,.2 if on else .07))
			var name1:String=str(u.code)+"  "+Fleet.CODE[u.profile]
			var fs:=14
			while fs>11 and ui.REG.get_string_size(name1,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>chip-10.:fs-=1
			if ui.REG.get_string_size(name1,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>chip-10.:name1=str(u.code)
			ui.text_at(name1,box.get_center().x,top+68,fs,ui.PAPER,ui.REG,1)
	if hot.size()==3 and hot[0]=="seat":
		ui.text_at("点击换队，右键反向",x+WIDTH*.5,y+396,13,ui.DULL,ui.REG,1)
