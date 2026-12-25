extends RefCounted
## Squad list on the battle screen, squad cards and planned routes on the map,
## and the pointer actions that go with them.
const Staff=preload("res://staff.gd")
const Fleet=preload("res://fleet.gd")
# On the dark panels and on the paper map.
const TINT=[Color("#74c0ff"),Color("#9bd97f"),Color("#dba9ff")]
const CHART=[Color("#1463b5"),Color("#2c7a2d"),Color("#7a35ad")]
const MARK:=14.

static func _state(ui,st:Dictionary)->Array:
	if st.alive==0:return ["待复活",ui.DULL]
	if st.engaged:return ["交战",ui.GOLD]
	if st.returning:return ["补给",ui.CYAN]
	if st.stance<0:return ["混编",ui.DULL]
	return [Staff.STANCES[st.stance],ui.DULL]

static func strip(ui,g):
	var x:float=ui.W-364.
	var y:=lanes(ui,g,x,186.)
	ui.strip_bottom=y
	var s=g.ops.staff
	if s==null or s.squads.is_empty() or not g.hero.alive:return
	for k in 3:
		var st:Dictionary=s.status(k)
		if st.total==0:continue
		var on:bool=s.scope==k
		ui.panel(x,y,326,27,Color(ui.DEEP,.86 if on else .57))
		ui.panel(x,y,27,27,Color(TINT[k],1. if st.alive>0 else .4))
		ui.text_at(Staff.TAGS[k],x+13.5,y+20,17,ui.INK,ui.BOLD,1)
		ui.text_at("%d/%d"%[st.alive,st.total],x+37,y+20,15,ui.PAPER,ui.mono)
		ui.text_at(st.text,x+84,y+20,16,ui.GOLD if on else ui.PAPER,ui.BOLD if on else ui.REG)
		var tag:=_state(ui,st)
		ui.text_at(tag[0],x+316,y+20,15,tag[1],ui.REG,2)
		ui.panel(x+27,y+25,299,2,Color(ui.PAPER,.14))
		ui.panel(x+27,y+25,299*st.health,2,ui.RUST if st.health<.4 else TINT[k])
		if on:ui.draw_rect(Rect2(x,y,326,27),ui.GOLD,false,1.5)
		y+=30.
	if s.scope==Staff.PICKED and not s.picked.is_empty():
		ui.panel(x,y,326,27,Color(ui.DEEP,.86))
		ui.draw_rect(Rect2(x,y,326,27),ui.GOLD,false,1.5)
		var u=s.picked[0]
		var task=s.tasks.get(u)
		var name1:String=Fleet.CODE[u.profile]+"   " if s.picked.size()==1 else ""
		ui.text_at(s.title(),x+10,y+20,16,ui.GOLD,ui.BOLD)
		ui.text_at(name1+(s.describe(task) if task else s.platoon()),x+316,y+20,15,ui.PAPER,ui.REG,2)
		y+=30.
	if s.scope!=Staff.ALL:
		# The recipient returns to the platoon when this line runs out.
		ui.panel(x,y-2,326.*clampf(s.linger/Staff.LINGER,0.,1.),2,ui.GOLD)
	if s.leads():ui.text_at("X 分队    T 单车    Z 姿态",x+316,y+17,14,ui.DULL,ui.REG,2,3)
	ui.strip_bottom=y+24.

static func _sway(ui,c,i:int)->Array:
	if c.held[i]:return ["争夺",ui.GOLD]
	return [["无人","我方","敌方"][c.owner[i]],[ui.DULL,ui.CYAN,ui.RUST][c.owner[i]]]

# Who holds each stretch of water: a short row under the score.
static func lanes(ui,g,x:float,y:float)->float:
	var c=g.ops.convoy if g.skirmish else null
	if c==null or not c.active:return y
	ui.panel(x,y,326,27,Color(ui.DEEP,.57))
	ui.text_at("制海",x+10,y+19,15,ui.DULL)
	for i in 3:
		var left:=x+55.+i*91.
		var tag:=_sway(ui,c,i)
		ui.text_at(c.names[i].left(2),left,y+18,15,ui.PAPER)
		ui.text_at(tag[0],left+80,y+18,15,tag[1],ui.BOLD,2)
		ui.panel(left,y+23,80,2,Color(ui.PAPER,.14))
		ui.panel(left,y+23,80.*absf(c.hold[i]),2,ui.CYAN if c.hold[i]>0. else ui.RUST)
	return y+30.

# ------------------------------------------------------------- tactical map

static func waters(ui,g):
	var c=g.ops.convoy if g.skirmish else null
	if c==null or not c.active:return
	for i in 3:
		var at:Vector2=ui.map_to(c.lanes[i].x,c.lanes[i].y)
		var tone:Color=[Color("#1f4c58"),ui.MAP_BLUE,ui.MAP_RED][c.owner[i]]
		var r:float=c.REACH*ui.map_scale
		if c.owner[i]!=0:ui.draw_circle(at,r,Color(tone,.13))
		for k in 24:ui.draw_arc(at,r,TAU*k/24.,TAU*(k+.55)/24.,5,Color(tone,.9),2.,true)
		if c.hold[i]!=0. and c.owner[i]==0 or c.held[i]:
			ui.draw_arc(at,r-5.,-PI*.5,-PI*.5+TAU*absf(c.hold[i]),40,ui.MAP_BLUE if c.hold[i]>0. else ui.MAP_RED,3.,true)
		ui.text_at(c.names[i],at.x,at.y+5,15,tone,ui.BOLD,1)
	# Range at which a friendly ship can serve a tank.
	for v in g.units:
		if v.naval and v.alive and not v.enemy and c.load_of(v)>0:
			ui.draw_arc(ui.map_to(v.position.x,v.position.z),c.range_of(v)*ui.map_scale,0.,TAU,32,Color(ui.MAP_BLUE,.5),1.3,true)

static func water_rows(ui,g,x:float,y:float):
	var c=g.ops.convoy
	for i in 3:
		var left:=x+i*160.
		var tag:=_sway(ui,c,i)
		ui.text_at(c.names[i],left,y,17,ui.PAPER,ui.BOLD)
		ui.text_at(tag[0],left+150,y,16,tag[1],ui.REG,2)
		ui.panel(left,y+7,150,3,ui.hair)
		ui.panel(left,y+7,150.*absf(c.hold[i]),3,ui.CYAN if c.hold[i]>0. else ui.RUST)


static func cards(ui,g,x:float,y:float,width:float,height:float):
	var s=g.ops.staff
	s.cards.clear()
	s.stance_boxes.clear()
	if s.squads.is_empty():return
	var w:=(width-16.)/3.
	var mouse:Vector2=ui.get_local_mouse_position()
	for k in 3:
		var box:=Rect2(x+k*(w+8.),y,w,height)
		var st:Dictionary=s.status(k)
		s.cards.append(box if st.total>0 or s.scope==Staff.PICKED else Rect2())
		var on:bool=s.scope==k
		var hot:bool=box.has_point(mouse)
		var tone:Color=TINT[k]
		ui.draw_rect(box,Color(tone,.24 if on else .16 if hot else .09))
		ui.draw_rect(box,ui.GOLD if on else Color(tone,.55 if hot else .3),false,2. if on else 1.)
		ui.panel(box.position.x,y,28,26,tone)
		ui.text_at(Staff.TAGS[k],box.position.x+14,y+20,17,ui.INK,ui.BOLD,1)
		if st.total==0:
			ui.text_at("无车辆",box.position.x+38,y+20,15,ui.DULL)
			s.stance_boxes.append(Rect2())
			continue
		ui.text_at("%d/%d"%[st.alive,st.total],box.position.x+38,y+20,15,ui.PAPER,ui.mono)
		var tag:=_state(ui,st)
		if st.alive==0 or st.engaged or st.returning:ui.text_at(tag[0],box.end.x-8,y+20,15,tag[1],ui.BOLD,2)
		var fs:=17
		while fs>12 and ui.BOLD.get_string_size(st.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>w-18.:fs-=1
		ui.text_at(st.text,box.position.x+9,y+46,fs,ui.GOLD if on else ui.PAPER,ui.BOLD)
		var strip1:=Rect2(box.position.x+1,box.end.y-23,w-2,22)
		s.stance_boxes.append(strip1)
		ui.draw_rect(strip1,Color(ui.PAPER,.2 if strip1.has_point(mouse) else .07))
		ui.text_at("姿态   "+("混编" if st.stance<0 else Staff.STANCES[st.stance]),strip1.get_center().x,strip1.end.y-6,14,ui.PAPER,ui.REG,1)

static func arrow(ui,a:Vector2,b:Vector2,tint:Color,start:float,gap:float):
	var way:=a.direction_to(b)
	if a.distance_to(b)<start+gap+8.:return
	a+=way*start
	b-=way*gap
	ui.draw_line(a,b,Color(ui.PAPER,.75),5.,true)
	ui.draw_dashed_line(a,b,tint,2.6,9.)
	var wing:=way.orthogonal()*5.5
	ui.draw_colored_polygon(PackedVector2Array([b+way*4.,b-way*9.+wing,b-way*9.-wing]),tint)

static func routes(ui,g):
	var s=g.ops.staff
	if s==null:return
	for r in s.routes():
		var tint:Color=CHART[r.squad]
		var at:Vector2=ui.map_to(r.from.x,r.from.y)
		if r.units.size()>1:
			for u in r.units:ui.draw_line(ui.map_to(u.position.x,u.position.z),at,Color(tint,.34),1.2,true)
		for i in range(r.task.leg,r.task.legs.size()):
			var p:Vector3=r.task.legs[i]
			var q:Vector2=ui.map_to(p.x,p.y)
			arrow(ui,at,q,tint,7. if i==r.task.leg else 24. if r.task.legs[i-1].z>=0 else 8.,27. if p.z>=0 else 8.)
			if p.z<0. and at.distance_to(q)>14.:
				ui.draw_circle(q,6.5,ui.PAPER)
				ui.draw_circle(q,5.,tint)
			at=q
	if s.scope!=Staff.ALL:
		for u in s.crew():
			if not u.alive:continue
			var q:Vector2=ui.map_to(u.position.x,u.position.z)
			ui.draw_arc(q,12.,0.,TAU,24,ui.INK,4.,true)
			ui.draw_arc(q,12.,0.,TAU,24,ui.GOLD,2.4,true)
	if s.drag.is_finite():
		var mouse:Vector2=ui.get_local_mouse_position()
		if s.drag.distance_to(mouse)>9.:
			var box:=Rect2(s.drag,Vector2.ZERO).expand(mouse)
			ui.draw_rect(box,Color(CHART[0],.16))
			ui.draw_rect(box,CHART[0],false,1.6)

static func tint(g,u,fallback:Color)->Color:
	var s=g.ops.staff if g.skirmish else null
	return CHART[s.squads[u]] if s and s.squads.has(u) else fallback

static func tag(g,u)->String:
	var s=g.ops.staff if g.skirmish else null
	return Staff.TAGS[s.squads[u]] if s and s.squads.has(u) else ""

static func pointer(ui,g,e):
	var s=g.ops.staff
	var p:Vector2=e.position
	if not s.leads() or s.squads.is_empty():
		if e.pressed:ui.map_click(p,e.button_index==MOUSE_BUTTON_RIGHT)
		return
	if e.button_index==MOUSE_BUTTON_RIGHT:
		if not e.pressed:return
		for k in s.cards.size():
			if s.cards[k].has_point(p):
				s.enlist(k)
				return
		ui.map_click(p,true,e.shift_pressed)
		return
	if e.pressed:
		for k in s.cards.size():
			if s.stance_boxes[k].has_point(p):
				var keep:=[s.scope,s.picked]
				s.scope=k
				s.key(KEY_Z)
				if keep[0]!=k:
					s.scope=keep[0]
					s.picked=keep[1]
				return
			if s.cards[k].has_point(p):
				if s.scope==k:s.select([])
				else:s.select(s.members(k))
				# A squad of one vehicle is still a squad.
				if s.scope==Staff.PICKED:
					s.scope=k
					s.picked=[]
				return
		var best=null
		var closest:=MARK*MARK
		for u in s.roster():
			if not u.alive:continue
			var gap:float=p.distance_squared_to(ui.map_to(u.position.x,u.position.z))
			if gap<closest:
				best=u
				closest=gap
		if best:s.select([best],e.shift_pressed)
		else:s.drag=p
		return
	if not s.drag.is_finite():return
	var from:Vector2=s.drag
	s.drag=Vector2.INF
	if from.distance_to(p)<=9.:
		ui.map_click(p,false,e.shift_pressed)
		return
	var box:=Rect2(from,Vector2.ZERO).expand(p)
	s.select(s.roster().filter(func(u):return u.alive and box.has_point(ui.map_to(u.position.x,u.position.z))),e.shift_pressed)
