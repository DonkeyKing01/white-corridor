extends "res://front.gd"
const Command=preload("res://staff_ui.gd")

const FOG=Color("#e0e2d7")
const MAP_BG=Color("#d6d1b9")
const MAP_INK=Color("#403f33")
const MAP_RED=Color("#a33a27")
const MAP_BLUE=Color("#1c4b60")
const TAGGED_MODELS=[3,5,Fleet.STUG,Fleet.MAUS,Fleet.MINI,Fleet.KV2]
const MAP_DIRECTIONS=["北","东北","东","东南","南","西南","西","西北"]
var map_scale=1.82
var origin:Vector2
var cartography:SubViewport
var scope_face=Node2D.new()
var map_face=Node2D.new()
var map_key=-1
# One read of the mission's suggested position per redraw. In particular,
# tracking a hostile objective must never reveal its current world transform.
var _mission_point:Vector3
var _mission_sites:Array
var _mission_site:int
var _mission_range:int
var _mission_turn:float
var _mission_bearing:String
var _mission_tag:String

func _draw():
	# The glass is a static layer behind the moving indications and map overlay.
	map_face.visible=game.mode=="play" and game.large and game.show_map and game.hero.alive
	scope_face.visible=game.mode=="play" and game.zoom>0 and game.hero.alive and (not game.hide_ui or game.show_map) and not map_face.visible
	super._draw()

func _ready():
	super._ready()
	scope_face.visible=false
	scope_face.show_behind_parent=true
	scope_face.draw.connect(_paint_scope)
	resized.connect(scope_face.queue_redraw)
	add_child(scope_face)
	map_face.visible=false
	map_face.show_behind_parent=true
	map_face.draw.connect(_paint_sites)
	resized.connect(map_face.queue_redraw)
	add_child(map_face)
	cartography=SubViewport.new()
	cartography.size=Vector2i(574,750)
	cartography.disable_3d=true
	cartography.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(cartography)
	var surface=Node2D.new()
	cartography.add_child(surface)
	surface.draw.connect(paint_map.bind(surface))
	surface.queue_redraw()

func rebuild_map():
	map_key=-1
	map_scale=.565*minf(480./game.limits.x,620./game.limits.y) if game.valley_loaded else 1.82
	cartography.render_target_update_mode=SubViewport.UPDATE_ONCE
	cartography.get_child(0).queue_redraw()

func paint_map(brush):
	var temp=origin
	origin=Vector2(287,375)
	var paper=Rect2(origin-Vector2(287,375),Vector2(574,750))
	brush.draw_rect(paper,[Color("#e2c48e"),Color("#c5caa8"),Color("#cbd0a3"),Color("#55939c"),Color("#c3bda9"),Color("#c9cba2")][game.arena_loaded-4] if game.arena_loaded>=4 else MAP_BG)
	if game.valley_loaded:
		var cols:=int(game.limits.x/100.)+1
		var rows:=int(game.limits.y/100.)+1
		for j in range(-cols,cols+1):
			var p=map_to(j*100,0)
			brush.draw_line(Vector2(p.x,0),Vector2(p.x,750),Color(MAP_INK,.23))
		for j in range(-rows,rows+1):
			var p=map_to(0,j*100)
			brush.draw_line(Vector2(0,p.y),Vector2(574,p.y),Color(MAP_INK,.23))
		if game.arena_loaded==7:
			game.field.draw_islands(brush,origin,map_scale)
			if game.sea and not game.campaign:game.sea.draw_chart(brush,origin,map_scale,Color("#1f4c58"))
		if game.arena_loaded==9:game.field.chart(brush,origin,map_scale)
		if game.arena_loaded==5:
			var water=PackedVector2Array()
			for z in range(-675,677,5):water.append(map_to(game.field.shore(z),z))
			brush.draw_polyline(water,Color("#f9e5b1"),13.,true)
			water.append(map_to(-518,675))
			water.append(map_to(-518,-675))
			brush.draw_colored_polygon(water,Color("#70a9ac"))
		if game.arena_loaded==6:
			for hedge in game.field.hedges:
				var v=hedge.get_center()
				var half=hedge.size*.5
				brush.draw_line(map_to(v.x-half.x,v.y-half.y),map_to(v.x+half.x,v.y+half.y),Color("#617852"),2.5,true)
		if game.arena_loaded==4:
			for rock in game.field.outcrops:
				brush.draw_rect(Rect2(map_to(rock.position.x,rock.position.y),rock.size*map_scale),Color("#a5754a"))
			for x in range(-510,510,12):
				var pt=map_to(x,game.field.rail_z(x))
				brush.draw_line(pt,pt+Vector2(7.,.714),Color("#684832"),1.7)
				brush.draw_line(pt+Vector2(0,-3),pt+Vector2(0,3),Color("#795f48"),1.6)
		if game.east_loaded:
			var ice=PackedVector2Array()
			var rail=PackedVector2Array()
			for j in range(-665,667,6):
				ice.append(map_to(j,game.field.river_z(j)))
				rail.append(map_to(game.field._rail_x(j),j))
			brush.draw_polyline(ice,Color("#859da1"),21.,true)
			brush.draw_polyline(ice,Color("#b3cace"),18.,true)
			brush.draw_polyline(rail,Color("#74695e"),2.,true)
			for j in range(0,rail.size(),3):
				brush.draw_line(rail[j]+Vector2(-3,0),rail[j]+Vector2(3,0),Color("#655c51"),1.7)
		for p in game.field.tree_points:
			if game.arena_loaded!=9 and absf(p.x)<game.limits.x+13. and absf(p.y)<game.limits.y+24.:brush.draw_circle(map_to(p.x,p.y),4.,Color(.19,.35,.23,.25))
		for b in game.field.houses:
			var span=Vector2(b.z,b.w)*map_scale
			brush.draw_rect(Rect2(map_to(b.x,b.y)-span*.5,span),Color("#655c4b"))
		for lane in game.field.lanes():
			var road=PackedVector2Array()
			for v in lane:road.append(map_to(v.x,v.y))
			var broad:float=clampf(map_scale/.565,.55,1.)
			brush.draw_polyline(road,Color("#887459"),5.5*broad,true)
			brush.draw_polyline(road,Color("#f5edda"),3.7*broad,true)
		if game.arena_loaded==8:game.field.city.chart(brush,origin,map_scale)
		origin=temp
		return
	for j in range(-5,6):
		var p=map_to(j*25,0)
		brush.draw_line(Vector2(p.x,0),Vector2(p.x,750),Color(MAP_INK,.26))
	for j in range(-8,9):
		var p=map_to(0,j*25)
		brush.draw_line(Vector2(0,p.y),Vector2(574,p.y),Color(MAP_INK,.26))
	for p in game.field.tree_points:
		if absf(p.x)<151. and absf(p.y)<199.:
			brush.draw_circle(map_to(p.x,p.y),7.,Color(.22,.32,.21,.22))
	for b in game.field.houses:
		if absf(b.y)<199.:
			var size1=Vector2(b.z,b.w)*map_scale
			brush.draw_rect(Rect2(map_to(b.x,b.y)-size1*.5,size1),Color("#776c5a"))
	for j in [10.,5.]:
		var color=Color("#816e53") if j>6 else Color("#ece3ce")
		var road=PackedVector2Array()
		for z in range(-204,205,3):road.append(map_to(game.field.road(z),z))
		brush.draw_polyline(road,color,j,true)
		brush.draw_line(map_to(-155,-58.5),map_to(155,-35.5),color,j*.75,true)
		brush.draw_line(map_to(-155,92.2),map_to(155,17.8),color,j*.75,true)
	origin=temp

func battle():
	var hero=game.hero
	if game.hide_ui and not game.show_map and hero.alive:return
	if game.campaign:_mission_snapshot()
	if game.large and game.show_map and hero.alive:
		big_map()
		if hero.danger_left>0.:alarm(hero)
		return
	if not hero.alive:
		if not game.skirmish:return
		fade("down",0,0,W,216,.8)
		fade("up",0,H-226,W,226,.9)
		arena_order()
		preload("res://respawn20.gd").draw(self,game)
		return
	if game.zoom>0:optic()
	else:
		fade("down",0,0,W,166,.77)
		fade("up",0,H-179,W,179,.84)
	var quiet=game.zoom>0 and not game.detail_reports()
	if quiet:
		field_optic()
	else:
		compass()
		order()
		status()
		pointers()
		if not game.scanning:crosshair()
		else:text_at("自由观察    /    松开中键回正",C.x,114,19,GOLD,BOLD,1,5)
	if hero.fixed and not game.scanning:traverse(quiet)
	if game.under_fire>0.:
		var a=game.aim_yaw-game.hit_dir-PI*.5
		draw_arc(C,126.,a-.37,a+.37,25,Color(RUST,minf(1.,game.under_fire)),7.,true)
	if game.radio_time>0:
		var alpha=minf(1.,game.radio_time*1.8)
		var s=game.radio
		var w=REG.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
		# Stay clear of the damage panel in the lower left corner.
		var mid:=maxf(C.x,529.+w*.5 if game.zoom==0 else 0.)
		panel(mid-w*.5-57,H-130,w+94,40,Color(DEEP,.78*alpha))
		for i in 5:
			var y=3+absf(sin(game.time*10.+i*2.))*7.
			line(mid-w*.5-41+i*5,H-110-y,mid-w*.5-41+i*5,H-110+y,Color(GOLD,alpha),2.)
		text_at(s,mid+11,H-102,19,Color(PAPER,alpha),REG,1)
	if game.detail_reports():
		if game.report_timer>0.:hit_card()
		elif game.flight.remaining>0.:
			var t=minf(1.,game.flight.remaining*3.3)
			var x=W-344
			var y=C.y+53
			panel(x,y,308,46,Color(DEEP,.73*t))
			panel(x,y,3,46,Color(DULL,.87*t))
			text_at(game.flight.notice,x+16,y+30,18,Color(PAPER,t),BOLD)
	if hero.danger_left>0. and not game.show_map:alarm(hero)
	if game.feedback_time>0.:
		var clr=[PAPER,GOLD,RUST][game.severity]
		text_at(game.feedback,C.x,(H-29 if game.campaign else H-62) if quiet else C.y+105,19 if quiet else 22,clr,BOLD,1,6)
	if game.service>0:
		text_at("抢修中   %.1f s"%(6.-game.service),C.x,H-197,19,GOLD,BOLD,1,5)
		panel(C.x-94,H-181,188,5,shield)
		panel(C.x-94,H-181,188*game.service/6.,5,GOLD)
	if game.large and game.zoom==0:
		var keys="1 跟随    2 驻守    3 推进    4 集火    5 选点    6 补给    7 自主    TAB 地图" if game.skirmish else "1 跟随    2 驻守    3 推进    4 集火    5 选点    6 增援    7 留守    TAB 地图"
		if game.campaign:keys="1 跟随    2 驻守    3 推进    4 集火    5 换指令点    6 补给    7 自主    TAB 地图"
		if game.net.state=="battle":keys="N 车组    B 换车    5 切换目标    6 补给    Q 烟幕    TAB 地图"
		if game.skirmish and game.ops.fires and game.ops.fires.kind()>=0:keys="G 舰炮    "+keys if game.sea else "G 无人机    "+keys
		text_at(keys,C.x,H-40,17,PAPER,REG,1,4)
	elif game.time<20 and game.zoom==0:
		text_at("W A S D   驾驶       右键   放大       左键   开火       F1   操作手册",C.x,H-41,17,PAPER,REG,1,4)
	elif game.zoom==0:
		text_at("按住 TAB 查看地图    /    C 回正视角",C.x,H-38,16,DULL,REG,1,4)
	if game.show_map:
		tactical_map()
		if hero.danger_left>0.:alarm(hero)

func alarm(u):
	var x=C.x-183.
	var y=114.
	var pulse=.8+.15*cos(game.time*11.)
	panel(x,y,366,81,Color(DEEP,.89))
	panel(x,y,4,81,Color(RUST,pulse))
	text_at("殉爆警报",x+19,y+31,21,RUST,BOLD)
	text_at("%.1f s"%u.danger_left,x+345,y+31,23,PAPER,mono,2)
	text_at("长按 F   紧急处置",x+20,y+63,18,PAPER,BOLD)
	panel(x+186,y+53,159,6,Color(PAPER,.24))
	panel(x+186,y+53,159*minf(1.,u.suppress/u.RESPONSE),6,CYAN)
	panel(x+4,y+79,362*u.danger_left/u.WINDOW,2,RUST)

func hit_card():
	var stamp=game.report
	var alpha=minf(1.,game.report_timer*3.)
	var col=[DULL,DULL,GOLD,CYAN][stamp.grade]
	if stamp.down:col=RUST
	var x=W-334.
	var y=C.y+79.
	var tall=stamp.effect!=""
	var span=110 if tall else 85
	panel(x-12,y-30,308,span,Color(DEEP,.86*alpha))
	panel(x-12,y-30,3,span,Color(col,alpha))
	var accent=game.flight.grade_timer/.32
	if accent>0.:panel(x-9,y-30,305*accent,2,Color(col,accent))
	var nameplate=game.Contact.OUTCOME[stamp.grade]+"  /  "+game.zone_label(stamp.zone,stamp.facing,stamp.type)
	text_at(nameplate,x+4,y,19,Color(col,alpha),BOLD)
	text_at(Fleet.CODE[stamp.type]+"   "+str(stamp.distance)+" m",x+4,y+30,16,Color(PAPER,alpha),REG)
	if stamp.loss>0:text_at("−%d"%stamp.loss,x+219,y+30,17,Color(GOLD,alpha),BOLD,2)
	if tall:text_at(stamp.effect,x+4,y+62,16,Color(RUST if stamp.down else GOLD,alpha),BOLD)
	var center=Vector2(x+250,y+span*.5-29)
	draw_set_transform(center)
	for i in [2,3,0,1]:
		var tint=Color(col,alpha) if stamp.zone==i else Color(DULL,.26*alpha)
		if Fleet.naval(stamp.type):
			if i==0:draw_colored_polygon(_ship_plan(34.,11.),tint)
			elif i==1:
				for mount_y in [-15.,12.]:
					draw_circle(Vector2(0,mount_y),6.5,Color(DEEP,alpha))
					draw_circle(Vector2(0,mount_y),5.,tint)
			else:panel(-9 if i==2 else 4,17,5,13,tint)
		elif i==0:panel(-12,-20,24,40,tint)
		elif i==1:
			if stamp.type in Fleet.FIXED:
				panel(-10,-14,20,22,Color(DEEP,alpha))
				panel(-8,-12,16,18,tint)
			else:
				draw_circle(Vector2.ZERO,10,Color(DEEP,alpha))
				draw_circle(Vector2.ZERO,8,tint)
			panel(-1.5,-29,3,27,tint)
		else:panel(-20 if i==2 else 14,-22,6,44,tint)
	# The diagram is local to the contacted part, including a rotated turret.
	var rim=Color(PAPER,alpha)
	if stamp.facing==game.Contact.Face.FLAT:
		draw_circle(Vector2.ZERO,4.,rim)
	else:
		draw_set_transform(center,[0.,-PI*.5,PI*.5,PI][stamp.facing])
		draw_polyline(PackedVector2Array([Vector2(-10,-36),Vector2(0,-30),Vector2(10,-36)]),rim,3.,true)
	draw_set_transform(Vector2.ZERO)

func compass():
	var top=44.
	var heading=fposmod(-rad_to_deg(game.aim_yaw),360.)
	for i in range(floori(heading/5.)-8,floori(heading/5.)+9):
		var offset=i*5.-heading
		var x=C.x+offset*6.85
		var alpha=1.-smoothstep(25.,42.,absf(offset))
		var col=Color(PAPER,alpha)
		line(x,top,x,top+(12 if i%3==0 else 6),col,1.6)
		if i%3==0:
			var t=str(posmod(i*5,360))
			if i%9==0:t=["N","NE","E","SE","S","SW","W","NW"][posmod(roundi(i/9.),8)]
			text_at(t,x,top-6,18,col,mono,1,2)
	draw_colored_polygon(PackedVector2Array([Vector2(C.x,51),Vector2(C.x-5,62),Vector2(C.x+5,62)]),GOLD)
	text_at("%03d°"%posmod(roundi(heading),360),C.x,84,18,GOLD,mono,1,3)

func order():
	if game.large:
		large_order()
		return
	if game.defense:
		panel(36,32,4,81,GOLD)
		text_at("黄昏守备    /    第 %d 波"%game.wave,56,57,24,PAPER,BOLD,0,4)
		var line1="路口 36 m 内坚守    /    敌车 %d"%game.hostile_count
		if game.intermission>0:line1="下一波  %.1f s    /    长按 R 抢修"%game.intermission
		if game.outside>0:line1="返回路口    %.1f s"%(12.-game.outside)
		text_at(line1,56,89,19,RUST if game.outside>0 else GOLD,BOLD,0,4)
		for j in 4:panel(56+j*63,104,54,5,GOLD if j<game.wave else hair)
		text_at(timer_label(game.time),W-39,56,25,PAPER,mono,2,4)
		text_at("Q 烟幕掩护    /    R 抢修",W-39,89,16,DULL,REG,2,4)
		return
	var i=game.stage
	panel(36,32,4,81,GOLD)
	text_at("0%d  /  03    %s"%[i+1,game.ORDER[i]],56,57,24,PAPER,BOLD,0,4)
	var status_text="清除敌车   × %d"%game.hostile_count
	if game.hostile_count==0:status_text="进入集结区" if game.zone_range>=game.RADII[i] else "正在控制路口"
	if game.reinforced:
		status_text="守住林口   %02d s    /    敌车  %d"%[maxi(0,ceili(25.-game.hold)),game.hostile_count]
		if game.zone_range>game.RADII[i]:status_text="返回林口，继续坚守"
	text_at(status_text,56,87,19,GOLD,BOLD,0,4)
	panel(57,104,260,4,Color(PAPER,.32))
	panel(57,104,260*clampf(game.hold/(25. if i==2 else 2.5),0.,1.),4,GOLD)
	text_at(timer_label(game.time),W-39,57,26,PAPER,mono,2,4)
	text_at("老兵   /   32" if game.hard else "标准   /   32",W-40,86,16,DULL,REG,2,3)

func _ship_plan(half:float,wide:float)->PackedVector2Array:
	return PackedVector2Array([Vector2(0,-half),Vector2(wide*.62,-half*.62),Vector2(wide,-half*.15),Vector2(wide,half*.72),
		Vector2(wide*.78,half),Vector2(-wide*.78,half),Vector2(-wide,half*.72),Vector2(-wide,-half*.15),Vector2(-wide*.62,-half*.62)])

# Plan view: hull, two mounts and both engine rooms. The mount that bears is
# drawn bright; both are bright when a broadside is ready.
func _ship_dial(u,b:Vector2):
	draw_set_transform(b,game.aim_yaw-u.yaw)
	draw_colored_polygon(_ship_plan(45.,13.),INK)
	draw_colored_polygon(_ship_plan(42.5,11.),Color(PART_TINT[u.wear[0]],.76))
	for s in [-1,1]:panel(s*5.5-3.,16,6,19,PART_TINT[u.wear[2 if s<0 else 3]])
	panel(-5,-8,10,16,Color(INK,.55))
	for fore in [true,false]:
		var mount=u.model.turret if fore else u.model.aft
		var bears:bool=(u.model.lead==u.model.gun)==fore or u.broadside
		var tone=PART_TINT[u.wear[1]] if bears else Color(DULL,.75)
		draw_set_transform(b+Vector2(0,-23 if fore else 11).rotated(game.aim_yaw-u.yaw),game.aim_yaw-u.yaw-mount.rotation.y)
		draw_circle(Vector2.ZERO,7.,INK,true,-1.,true)
		draw_circle(Vector2.ZERO,5.2,tone,true,-1.,true)
		panel(-1.4,-21,2.8,18,tone)

func hull_dial(u,fraction,health_color):
	var b=Vector2(102,H-150)
	draw_circle(b,56,Color(DEEP,.58),true,-1.,true)
	draw_arc(b,52.,PI*.7,PI*2.3,66,Color(PAPER,.26),4.,true)
	draw_arc(b,52.,PI*.7,PI*.7+PI*1.6*fraction,66,health_color,4.,true)
	if u.naval:
		_ship_dial(u,b)
		draw_set_transform(Vector2.ZERO)
		text_at("%02d"%roundi(absf(u.speed)*3.6),b.x,H-62,40,PAPER,DISPLAY,1)
		text_at(("R  " if u.speed<-.1 else "")+"KM/H",b.x,H-42,16,DULL,mono,1)
		return
	draw_set_transform(b,game.aim_yaw-u.yaw)
	panel(-13,-23,26,46,Color(PART_TINT[u.wear[0]],.76))
	for s in [-1,1]:
		panel(s*16.-3.5,-26,7,52,PART_TINT[u.wear[2 if s<0 else 3]])
		for i in 7:panel(s*16.-3.,-23+i*7.,6,1.4,Color(INK,.75))
	var upper=PART_TINT[u.wear[1]]
	if u.fixed:
		panel(-12,-19,24,27,INK)
		panel(-10,-17,20,23,upper)
		draw_set_transform(b+Vector2.UP.rotated(game.aim_yaw-u.yaw)*14.,game.aim_yaw-u.azimuth)
		panel(-2,-30,4,32,upper)
	else:
		draw_set_transform(b,game.aim_yaw-u.azimuth)
		draw_circle(Vector2.ZERO,13.,INK,true,-1.,true)
		draw_circle(Vector2.ZERO,10.,upper,true,-1.,true)
		panel(-2,-44,4,38,upper)
	draw_set_transform(Vector2.ZERO)
	text_at("%02d"%roundi(absf(u.speed)*3.6),b.x,H-62,40,PAPER,DISPLAY,1)
	text_at(("R  " if u.speed<-.1 else "")+"KM/H",b.x,H-42,16,DULL,mono,1)

func damage_note(u,compact):
	var labels=PackedStringArray()
	if u.wear[0]>0:
		labels.append("装填锁定" if u.wear[0]==3 else "装填耗时+%d%%"%roundi(100.*(u.cycle_scale()-1.)))
	if u.wear[1]>0:
		labels.append("瞄准锁定" if u.wear[1]==3 else ("摆速" if u.fixed else "转速")+"−%d%%"%roundi(100.*(1.-u.slew_scale())))
	if u.wear[2]+u.wear[3]>0:
		var drift="" if compact or u.wear[2]==u.wear[3] else ("  左偏" if u.wear[2]>u.wear[3] else "  右偏")
		labels.append(("舰艇停机" if u.naval else "车辆停驶") if u.grip_scale()==0. else ("航速" if u.naval else "车速")+"−%d%%"%roundi(100.*(1.-u.grip_scale()))+drift)
	return (" / " if compact else "   /   ").join(labels)

func vehicle_status(u):
	var compact=game.zoom>0
	var x=52. if compact else 171.
	var right=x+273.
	var w=right+16.-36.
	var fraction=hull_fraction(u)
	var health_color=RUST if fraction<.38 else (GOLD if fraction<.70 else PAPER)
	panel(36,H-223,w,195,Color(DEEP,.79))
	if compact:
		panel(x,H-186,273,3,Color(PAPER,.24))
		panel(x,H-186,273*fraction,3,health_color)
	else:
		hull_dial(u,fraction,health_color)
		line(x,H-185,right,H-185)
	text_at(Fleet.CODE[u.profile],x,H-195,18,PAPER,BOLD)
	text_at("HP "+hull_points(u),right,H-195,19,health_color,mono,2)
	for i in 4:
		var y=H-161+i*27
		var part="车体装填" if i==0 else ("战斗室" if i==1 and u.fixed else game.ZONE_NAMES[i])
		if u.naval:part="供弹装填" if i==0 else game.SHIP_ZONES[i]
		var stage=u.wear[i]
		var color=PART_TINT[stage]
		var cap=u.part_cap(i)
		var points=u.part_hp[i]
		var label="%.1f s"%maxf(.1,u.recover_left[i]) if stage==3 else "%d/%d"%[ceili(points),cap]
		text_at(part,x,y,16,PAPER if stage==0 else color,BOLD)
		panel(x+76,y-10,70,7,Color(color,.26))
		if points>0.:panel(x+76,y-10,maxf(1.,70.*clampf(points/cap,0.,1.)),7,color)
		text_at(PART_STATE[stage],x+158,y,16,color,BOLD)
		text_at(label,right,y,17,color if stage>0 else DULL,mono,2)
	line(x,H-68,right,H-68)
	var hint="长按 R   抢修  %d"%game.supply
	if u.danger_left>0.:hint="长按 F   紧急处置"
	elif game.supply<=0:hint="抢修物资已耗尽"
	elif game.under_fire>0. and (u.hp<u.max_hp or u.damage!=""):hint="抢修等待   %.1f s"%game.under_fire
	text_at(hint,x,H-42,16,GOLD if u.damage!="" or u.danger_left>0. else DULL,REG)
	if compact:text_at("%d km/h"%roundi(u.speed*3.6),right,H-42,16,DULL,mono,2)
	elif u.naval:
		if u.broadside:text_at("侧舷齐射",right,H-42,16,GOLD,BOLD,2)
		elif game.skirmish and game.ops.convoy:text_at("补给物资  %d"%game.ops.convoy.load_of(u),right,H-42,16,CYAN if game.ops.convoy.load_of(u)>0 else DULL,REG,2)
	elif u.afloat:text_at("护航渡海" if u.escorted else "渡海中",right,H-42,16,CYAN if u.escorted else GOLD,BOLD,2)
	elif u.linked:text_at("同盟协同",right,H-42,16,CYAN,BOLD,2)
	elif u==game.hero and game.skirmish and game.ops.convoy and absf(u.speed)>=1.5 and game.ops.convoy.patch(u)>.005 and game.ops.convoy.tender(u):
		text_at("停车可由舰艇抢修",right,H-42,16,GOLD,BOLD,2)
	if u.damage!="":
		var tint=PART_TINT[u.wear.max()]
		panel(36,H-258,w,34,Color(DEEP,.87))
		panel(36,H-258,3,34,tint)
		text_at(damage_note(u,compact),36+w*.5,H-235,16,tint,BOLD,1)

func reload_progress(u):
	return 1.-clampf(u.cooldown/maxf(.1,game.max_reload),0.,1.)

func status():
	var u=game.hero
	vehicle_status(u)
	var x=W-46
	var locked=u.wear[0]==3
	var ready=u.cooldown<=0. and not locked
	var txt="就绪" if ready else ("闭锁   %.1f s"%u.cooldown if u.cooldown<1.1 else "装填   %.1f s"%u.cooldown)
	if locked:txt="失效   %.1f s"%maxf(.1,u.recover_left[0])
	if u.outside_arc and ready:txt="超出范围"
	if game.ammo==0:txt="弹药耗尽"
	if u.suppress>0.:txt="处置中"
	var pulse=game.flight.click_pulse/.27
	if pulse>0.:
		panel(x-251,H-129,161,36,Color(RUST,.32*pulse))
	text_at(txt,x-100,H-101,20,PART_TINT[3] if locked else RUST if pulse>.3 else (PAPER if ready else GOLD),BOLD,2,4)
	text_at("%02d"%game.ammo,x,H-100,50,PAPER,DISPLAY,2,4)
	for i in 3:
		var bx=x-86+i*9.
		panel(bx,H-122,5,19,Color(PAPER,1. if game.ammo>i else .26))
		line(bx+2.5,H-128,bx+2.5,H-122,PAPER,3.)
	panel(x-242,H-84,242,5,Color(PAPER,.35))
	panel(x-242,H-84,242*reload_progress(u),5,PART_TINT[3] if locked else PAPER if ready else GOLD)
	var smoke_text="Q   烟幕  %d"%game.smoke_charges
	if game.smoke_cd>0:smoke_text+="    %.0f s"%game.smoke_cd
	text_at(smoke_text,x,H-43,18,DULL,REG,2,3)
	_support_note(x)

# Key G: naval gunfire on the straits, attack drones on the border.
func _support_note(x:float):
	if not game.skirmish or not game.ops.fires:return
	var kind:int=game.ops.fires.kind()
	if kind<0:return
	var left:float=game.ops.fires.wait(game.hero)
	var ready:=left<=0.
	var label:="舰炮支援" if kind==0 else "攻击无人机"
	var tail:="就绪" if ready else ("舰艇不在位" if left==INF else "%d s"%ceili(left))
	panel(x-242,H-176,242,34,Color(DEEP,.72))
	panel(x-242,H-176,3,34,GOLD if ready else DULL)
	text_at("G",x-226,H-152,18,GOLD if ready else DULL,mono)
	text_at(label,x-204,H-153,17,PAPER if ready else DULL,BOLD)
	text_at(tail,x-12,H-153,17,GOLD if ready else DULL,BOLD,2)

func screen(p):
	return game.camera.unproject_position(p)

func optic_radius():
	# Keep room for the two instrument columns with canvas_items / expand.
	return minf(size.y*.475,size.x*.5-360.)

func marker_visible(v):
	if v.x<30. or v.x>W-30. or v.y<145. or v.y>H-130.:return false
	if game.zoom>0:return v.distance_to(C)<optic_radius()-36.
	if game.campaign and v.x<505. and v.y<(235. if game.ops.defending else 205.):return false
	if v.x<224. and v.y<213. and friendly_fire_on():return false
	if game.skirmish and v.x>W-390. and v.y<strip_bottom+22.:return false
	return v.x>492. or v.y<H-270.

func _mission_snapshot():
	var op=game.ops
	_mission_point=op.objective_pos()
	_mission_tag=op.objective_tag()
	_mission_sites=op.objective_sites()
	_mission_site=-1
	if not _mission_point.is_finite():
		_mission_range=-1
		_mission_bearing="等待位置"
		return
	var target:=Vector2(_mission_point.x,_mission_point.z)
	for site in _mission_sites:
		if target.distance_squared_to(op.SITES[site])<1.:
			_mission_site=site
			break
	var delta:=target-Vector2(game.hero.position.x,game.hero.position.z)
	_mission_range=roundi(delta.length())
	var bearing:=atan2(delta.x,-delta.y)
	_mission_turn=wrapf(bearing+game.aim_yaw,-PI,PI)
	var degrees:=posmod(roundi(rad_to_deg(bearing)),360)
	var cardinal=MAP_DIRECTIONS[posmod(roundi(degrees/45.),8)]
	_mission_bearing="%s  %03d°    %d m"%[cardinal,degrees,_mission_range] if _mission_range>2 else "%d m"%_mission_range

func _mission_pointer():
	if _mission_range<=2:return
	var p:=_mission_point+Vector3.UP*4.1
	var q:Vector2=screen(p)
	var edge:bool=game.camera.is_position_behind(p) or q.x<68. or q.x>W-68.
	if edge:q=Vector2(68. if _mission_turn<0. else W-68.,C.y)
	# Leave the upper panels, the alarm and the reticle clear. The arrow at
	# the edge indicates the direction to turn when the point is behind us.
	q.y=clampf(q.y-76.,250.,C.y-120.)
	draw_circle(q,20.,Color(DEEP,.78))
	draw_set_transform(q,PI*.25)
	draw_rect(Rect2(-13,-13,26,26),GOLD,false,2.,true)
	draw_set_transform(Vector2.ZERO)
	if _mission_site>=0:
		text_at(game.ops.LETTERS[_mission_site],q.x,q.y+6,18,GOLD,mono,1)
	else:
		star(q,9.,GOLD)
	if edge:
		var sign1:float=-1. if _mission_turn<0. else 1.
		draw_set_transform(q+Vector2(36.*sign1,0.),PI if sign1<0. else 0.)
		chevron(Vector2.ZERO,8.,GOLD)
		draw_set_transform(Vector2.ZERO)
	text_at("%d m"%_mission_range,q.x,q.y-28,17,PAPER,mono,1,5)

func _order_pointer():
	var dest=game.ops.locations[game.ops.selected] if game.large else game.Field.DEST[game.stage]
	var p=game.field.pos(dest.x,dest.z)+Vector3.UP*4.1
	var diff=p-game.hero.position
	var a=angle_difference(game.aim_yaw,atan2(-diff.x,-diff.z))
	var q=screen(p)
	var edge=game.camera.is_position_behind(p) or q.x<75. or q.x>W-75.
	if edge:q=Vector2(77 if a>0. else W-77,C.y)
	q.y=clampf(q.y-52.,196. if q.x<411. else 139.,C.y-87.)
	if q.x<224. and friendly_fire_on():q.y=maxf(232.,q.y)
	if game.skirmish and q.x>W-410.:q.y=maxf(strip_bottom+44.,q.y)
	if game.zoom==0 and (not game.defense or game.zone_range>26.):
		var col=GOLD
		draw_circle(q,21.,Color(DEEP,.68))
		draw_set_transform(q,PI/4.)
		draw_rect(Rect2(-13,-13,26,26),col,false,2.,true)
		draw_set_transform(Vector2.ZERO)
		text_at(game.ops.LETTERS[game.ops.selected] if game.large else ["A","B","C"][game.stage],q.x,q.y+6,18,col,mono,1)
		if edge:chevron(q+Vector2(27,0),7.,col) if a<0 else line(q.x-26,q.y,q.x-36,q.y,GOLD,4.)
		text_at("%d m"%roundi(game.zone_range),q.x,q.y-31,17,PAPER,mono,1,5)

func pointers():
	if game.campaign:
		if game.zoom==0:_mission_pointer()
	else:_order_pointer()
	if game.large:platoon_symbols()
	if game.hard:return
	for u in game.units:
		if not u.enemy or u.spotted<=0 or not u.alive or game.camera.is_position_behind(u.last_seen):continue
		var v=screen(u.last_seen+Vector3.UP*(u.eye.y+5. if u.naval else 3.25))
		if not marker_visible(v):continue
		var t=Color("#e56a42",minf(1.,u.spotted))
		if u==game.priority_target:draw_arc(v,18.,0.,TAU,24,RUST,2.,true)
		var mark=PackedVector2Array([v+Vector2(-10,-13),v+Vector2(0,-5),v+Vector2(10,-13)])
		draw_polyline(mark,Color(DEEP,.77),5.,true)
		draw_polyline(mark,t,3.,true)
		if game.zoom==0:
			var tagged=u.profile in TAGGED_MODELS
			var mark_text=(Fleet.CODE[u.profile]+"  " if tagged else "")+str(roundi(u.distance))
			var center=clampf(v.x,70.,W-70.) if tagged else v.x
			text_at(mark_text,center,v.y-20,15,GOLD if u.profile==3 else PAPER,BOLD if tagged else mono,1,4)

func _paint_scope():
	# CanvasItem retains these commands until the viewport changes size.
	var center=size*.5
	var r=optic_radius()
	var ink2=Color("#0a0e0e")
	for sign1 in [-1.,1.]:
		var poly=PackedVector2Array()
		for i in 97:
			var a=PI*i/96.
			poly.append(center+Vector2(sign1*sin(a),-cos(a))*r)
		poly.append(Vector2(center.x,size.y))
		poly.append(Vector2(center.x+sign1*size.x*.5,size.y))
		poly.append(Vector2(center.x+sign1*size.x*.5,0))
		poly.append(Vector2(center.x,0))
		scope_face.draw_colored_polygon(poly,ink2)
	for i in 9:scope_face.draw_arc(center,r-i*4.,0.,TAU,164,Color(ink2,.72-i*.08),4.5,true)
	scope_face.draw_arc(center,r+8.,0.,TAU,164,Color(PAPER,.24),1.,true)
	for i in 72:
		var d=Vector2.UP.rotated(i*PI/36.)
		scope_face.draw_line(center+d*(r-4),center+d*(r-(18 if i%3==0 else 10)),Color(ink2,.81),1.8,true)
	for s in [-1,1]:
		_scope_line(center.x+16*s,center.y,center.x+(r-18)*s,center.y,ink2,1.3)
		_scope_line(center.x+224*s,center.y,center.x+(r-18)*s,center.y,ink2,4.)
		for i in range(1,12):
			var x=center.x+18*i*s
			var l=11 if i%3==0 else 5.
			_scope_line(x,center.y-l,x,center.y+l,ink2,1.6)
		_scope_line(center.x,center.y+s*18,center.x,center.y+s*(r-20),Color(ink2,.9),1.1)
	for i in 5:
		var y=center.y+38+i*16
		_scope_line(center.x-5-i*2,y,center.x+5+i*2,y,ink2,1.1)

func _scope_line(x,y,x2,y2,color,width):
	scope_face.draw_line(Vector2(x,y),Vector2(x2,y2),color,width,true)

func optic():
	var r=optic_radius()
	if not game.detail_reports():return
	text_at("视野   ×"+("3" if game.zoom==1 else "7"),C.x-r-44,C.y-6,20,GOLD,BOLD,2)
	text_at("滚轮调节倍率",C.x-r-44,C.y+27,17,DULL,REG,2)
	text_at("目视距离",C.x+r+44,C.y-6,17,DULL)
	text_at("%03d m"%mini(415,roundi(game.aim_range)),C.x+r+44,C.y+30,26,PAPER,mono)

	if game.seen_vehicle and game.seen_vehicle.enemy and not game.hard:
		text_at(Fleet.CODE[game.seen_vehicle.profile],C.x+r+44,C.y-47,21,PAPER,BOLD)

func field_optic():
	# Keep the glass clear. Vehicle warnings, reload and orders remain available.
	var u=game.hero
	var brass=Color("#c8b78b")
	var x=C.x-optic_radius()-46.
	var right=C.x+optic_radius()+46.
	var ink=Color("#12140f")
	for i in 4:
		var dir=Vector2.UP.rotated(i*PI*.5)
		draw_line(C+dir*5,C+dir*17,ink,1.44,true)
	draw_circle(C,1.8,ink,true,-1.,true)
	if game.large:platoon_symbols()
	if game.skirmish:
		text_at(timer_label(ceili(game.ops.remaining)),x,C.y-89,20,GOLD,mono,2)
		if game.campaign:
			text_at("%d   /   %d"%game.ops.score,x,C.y-59,19,PAPER,mono,2)
		else:
			text_at("积分" if game.ops.points_mode else "击毁数",x-77,C.y-89,17,CYAN,BOLD,2)
			text_at("%d / %d"%game.ops.score,x,C.y-59,19,PAPER,mono,2)
		if friendly_fire_on():text_at("友军伤害开启",x,C.y-124,17,RUST,BOLD,2)
		if game.campaign:_mission_panel(true)
	text_at("×3" if game.zoom==1 else "×7",x,C.y-5,22,brass,mono,2)
	text_at("%02d"%game.ammo,right,C.y-7,24,brass,mono)
	var locked=u.wear[0]==3
	panel(right,C.y+6,103,3,Color(DULL,.27))
	panel(right,C.y+6,103*reload_progress(u),3,PART_TINT[3] if locked else RUST if game.flight.click_pulse>0. else brass)
	if locked:text_at("失效   %.1f s"%maxf(.1,u.recover_left[0]),right,C.y+37,16,PART_TINT[3],BOLD)
	elif u.cooldown>0.:text_at("%.1f s"%u.cooldown,right,C.y+37,16,DULL,mono)
	if u.wear[1]==3:text_at("瞄准锁定",x,C.y+24,16,PART_TINT[3],BOLD,2)
	elif not u.fixed and u.deviation>.024:text_at("炮塔转动中",x,C.y+24,16,brass,REG,2)
	vehicle_status(u)

func traverse(quiet):
	var u=game.hero
	var x=C.x-optic_radius()-104 if quiet else C.x
	var y=C.y+68 if quiet else C.y+145
	var tone=GOLD if u.outside_arc else (DULL if quiet else PAPER)
	line(x-51,y,x+51,y,Color(DEEP,.8),4.)
	line(x-51,y,x+51,y,Color(tone,.68),1.4)
	for i in [-2,-1,0,1,2]:
		var h=6 if i%2==0 else 3
		line(x+i*25,y-h,x+i*25,y+h,Color(DEEP,.7),3.7)
		line(x+i*25,y-h,x+i*25,y+h,tone,1.6)
	var a=x-50.*u.model.gun.rotation.y/Fleet.ARC
	draw_circle(Vector2(a,y),5.,DEEP)
	draw_circle(Vector2(a,y),3.6,tone)
	if u.outside_arc and u.wear[1]<3 and u.grip_scale()>0.:
		var side=-signf(u.swing)
		var q=Vector2(x+side*63,y)
		draw_polyline(PackedVector2Array([q+Vector2(-side*6,-5),q,q+Vector2(-side*6,5)]),GOLD,2.4,true)
		var label="车体跟随" if u.assisting else ("A  左转" if side<0. else "D  右转")
		text_at(label,x,y+28,17,GOLD,BOLD,1,4)

func crosshair():
	var locked=game.hero.wear[0]==3
	var ready=game.hero.cooldown<=0 and not locked
	var p=C
	var col=PAPER if game.zoom==0 else INK
	for i in 4:
		var dir=Vector2.UP.rotated(i*PI*.5)
		if game.zoom==0:draw_line(p+dir*7,p+dir*21,Color(DEEP,.85),4.,true)
		draw_line(p+dir*7,p+dir*20,col,2.,true)
	draw_circle(C,2.6,Color("#bd5125"),true,-1.,true)
	if not game.camera.is_position_behind(game.actual_hit):
		var v=screen(game.actual_hit)
		var r=12.+minf(43.,game.hero.aim_spread()*(1450. if game.zoom==0 else 2090.))
		if v.distance_to(C)<(optic_radius()-60 if game.zoom>0 else H*.42):
			draw_arc(v,r,0,TAU,52,Color(DEEP,.81),3.85,true)
			draw_arc(v,r,0,TAU,52,PART_TINT[3] if locked else Color(PAPER,.89) if ready else Color(GOLD,.58),1.65,true)
			if not ready and not locked:draw_arc(v,r+5.,-PI*.5,TAU*reload_progress(game.hero)-PI*.5,48,GOLD,2.6,true)
		elif locked:text_at("装填锁定",C.x,C.y+52,16,PART_TINT[3],BOLD,1,4)
		elif game.hero.wear[1]==3:text_at("瞄准锁定",C.x,C.y+52,16,PART_TINT[3],BOLD,1,4)
		elif not ready:text_at("装填中",C.x,C.y+52,16,GOLD,BOLD,1,4)
		elif not game.hero.fixed:text_at("炮塔转动中",C.x,C.y+52,16,GOLD,BOLD,1,4)
	if game.hero.blink>0.:draw_arc(C,41.,0,TAU,50,Color(RUST,game.hero.blink*1.6),3.)

func map_to(x,z):return origin+Vector2(x,z)*map_scale

func tactical_map():
	panel(0,0,W,H,Color(DEEP,.85))
	origin=C+Vector2(-199,0)
	draw_texture(cartography.get_texture(),origin-Vector2(287,375))
	var north=origin+Vector2(247,-330)
	text_at("N",north.x,north.y-15,19,MAP_INK,BOLD,1)
	draw_colored_polygon(PackedVector2Array([north+Vector2(0,-10),north+Vector2(8,17),north+Vector2(0,10),north+Vector2(-8,17)]),MAP_INK)
	var bar=origin+Vector2(-263,345)
	draw_line(bar,bar+Vector2(91,0),MAP_INK,3.)
	for j in 3:draw_line(bar+Vector2(45.5*j,-6),bar+Vector2(45.5*j,2),MAP_INK,2.)
	text_at("50 m",bar.x+100,bar.y+4,15,MAP_INK,mono)
	for i in 3:
		if game.defense and i!=1:continue
		var p=game.Field.DEST[i]
		var pt=map_to(p.x,p.z)
		var col=MAP_BLUE if i<=game.stage else Color(MAP_INK,.7)
		draw_arc(pt,(36. if game.defense else game.RADII[i])*map_scale,0,TAU,48,col,2.,true)
		panel(pt.x+48,pt.y-37,104,28,Color(MAP_BG,.84))
		text_at(["A","B","C"][i]+"  "+game.ORDER[i],pt.x+53,pt.y-16,17,col,BOLD)
	for u in game.units:
		if u.enemy and (not u.alive or u.spotted>0):
			var seen=u.last_seen if u.alive else u.position
			var p=map_to(seen.x,seen.z)
			draw_set_transform(p,PI*.25)
			draw_rect(Rect2(-6,-6,12,12),MAP_RED if u.alive else Color(MAP_INK,.42),u.alive)
			draw_set_transform(Vector2.ZERO)
	var player=map_to(game.hero.position.x,game.hero.position.z)
	draw_circle(player,16.,Color(PAPER,.85))
	draw_set_transform(player,-game.hero.yaw)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-15),Vector2(-10,11),Vector2(0,6),Vector2(10,11)]),MAP_BLUE)
	draw_set_transform(Vector2.ZERO)
	draw_line(player,player+Vector2.UP.rotated(-game.aim_yaw)*48,MAP_BLUE,2.,true)
	var x=origin.x+354
	text_at("作战地图",x,158,44,PAPER,BOLD)
	text_at("ASSENOIS    /    26 DEC 1944",x,201,20,GOLD,mono)
	line(x,227,x+374,227)
	if game.defense:
		text_at("守住教堂路口   /   %d 波，共 4 波"%game.wave,x,297,21,GOLD,BOLD)
		for j in 4:text_at(["保持在蓝圈内，半径 36 米","离开区域 12 秒会失守","两波之间有 11 秒补给时间","按 Q 释放烟幕，停车按住 R 抢修"][j],x,356+j*43,19,PAPER)
	for i in 3:
		if game.defense:break
		var y=294+i*94
		var t=["穿过农场岔路","肃清钟楼附近的敌车","会合后守住林口 25 秒"][i]
		text_at(["A","B","C"][i]+"   "+game.ORDER[i],x,y,23,GOLD if i==game.stage else PAPER,BOLD)
		text_at("已控制" if game.stage>i else t,x+38,y+35,18,DULL)
	line(x,571,x+374,571)
	text_at("上北下南     /     每格 25 米",x,614,18,PAPER)
	text_at("蓝色箭头   本车      红菱形   最后目击",x,650,18,PAPER)
	text_at("老兵模式   战斗继续" if game.hard else "标准模式   战斗暂停",x,735,18,GOLD,BOLD)
	text_at("松开按键返回",x,771,18,DULL)

func _mission_text(s:String,x:float,y:float,width:float,fs:int,color:Color,font:Font=BOLD):
	var span:=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	if span>width:fs=maxi(13,floori(fs*width/span))
	text_at(s,x,y,fs,color,font)

func _defense_line(x:float,y:float,width:float):
	var op=game.ops
	var integrity:=clampf(op.integrity,0.,100.)
	var tint:=RUST if integrity<35. or op.pressure>0 else GOLD if integrity<65. else CYAN
	var approaches:=PackedStringArray()
	for site in op.attack_sites:
		var delta:Vector2=op.SITES[site]-op.SITES[op.defend_site]
		var direction:int=posmod(roundi(atan2(delta.x,-delta.y)/(PI*.25)),8)
		approaches.append(MAP_DIRECTIONS[direction]+op.LETTERS[site])
	var alert:=("受压  " if op.pressure>0 else "来袭  ")+"  ".join(approaches) if not approaches.is_empty() else "待命"
	var end:=x+width
	var bar_width:=width-112.-maxf(86.,BOLD.get_string_size(alert,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	text_at("防线  %d%%"%ceili(integrity),x,y,16,tint,BOLD)
	panel(x+96,y-11,bar_width,7,Color(PAPER,.23))
	panel(x+96,y-11,bar_width*integrity*.01,7,tint)
	text_at(alert,end,y,16,RUST if not approaches.is_empty() else DULL,BOLD,2)

func _mission_panel(quiet:bool):
	var op=game.ops
	# The veteran scope has a dedicated, dark left margin. Keep its glass
	# clear even with a moving objective, a defense wave and a damage report.
	var w:=366. if quiet else 402. if game.zoom>0 else 443.
	var x:=54.
	var right:=35.+w-16.
	var height:=103. if quiet else 142.
	if op.defending:height+=31.
	if not quiet:panel(35,25,w,height,Color(DEEP,.74))
	panel(35,25,4,height,GOLD)
	text_at("战役模式",x,51,16,GOLD,BOLD)
	text_at(op.stage_text(),right,51,17,CYAN,BOLD,2)
	if not quiet:
		_mission_text(op.mission.title,x+90.,52.,right-x-201.,20,PAPER)
	_mission_text(op.mission_line(),x,84.,right-x,16 if quiet else 18,PAPER)
	var pin:=Vector2(x+10.,111.)
	if _mission_range>2:
		draw_set_transform(pin,_mission_turn)
		draw_colored_polygon(PackedVector2Array([Vector2(0,-12),Vector2(8,9),Vector2(0,5),Vector2(-8,9)]),GOLD)
		draw_set_transform(Vector2.ZERO)
	else:star(pin,9.,GOLD)
	var range_width:=BOLD.get_string_size(_mission_bearing,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	_mission_text(_mission_tag,x+31.,117.,right-x-range_width-44.,17,GOLD)
	text_at(_mission_bearing,right,117,16,GOLD,BOLD,2)
	if not quiet:
		for i in 4:
			var bx:=x+i*64.
			var tint=CYAN if op.owner[i]>0 else RUST if op.owner[i]<0 else DULL
			panel(bx,131,56,24,Color(PAPER,.09))
			if i in _mission_sites:
				panel(bx,130,56,2,GOLD if i==_mission_site else PAPER)
			text_at(op.LETTERS[i]+(" !" if op.contested[i] else ""),bx+28,149,17,tint,mono,1)
			panel(bx,155,56*absf(op.control[i])/8.,3,CYAN if op.control[i]>0 else RUST)
		text_at("指令点  "+op.LETTERS[op.selected],right,150,16,CYAN,BOLD,2)
	if op.defending:_defense_line(x,149. if quiet else 187.,right-x)

func arena_order():
	var op=game.ops
	var focus=op.selected
	if game.campaign:_mission_panel(false)
	else:
		var current=op.LETTERS[focus]+"   "+op.NAMES[focus]
		panel(35,31,4,107,GOLD)
		text_at("自由作战    /    "+game.MAPS[game.arena],55,55,23,PAPER,BOLD,0,4)
		var hint="自由选点    /    "+current
		if op.contested[focus]:hint=current+"    /    争夺中"
		text_at(hint,55,88,18,GOLD,BOLD,0,4)
		if friendly_fire_on():
			panel(35,147,145,32,Color(DEEP,.81))
			panel(35,147,4,32,RUST)
			text_at("友军伤害开启",55,169,17,RUST,BOLD)
		for j in 4:
			var x=55+j*73
			var tone=CYAN if op.owner[j]>0 else (RUST if op.owner[j]<0 else DULL)
			panel(x,103,64,28,Color(DEEP,.7))
			panel(x,130,64*absf(op.control[j])/8.,4,CYAN if op.control[j]>0 else RUST)
			if j==focus:line(x,102,x+64,102,GOLD,2.)
			text_at(op.LETTERS[j]+(" !" if op.contested[j] else ""),x+32,124,18,tone,mono,1)
	var x=W-38
	panel(x-326,31,326,110,Color(DEEP,.66))
	if game.campaign:
		text_at(Fleet.SIDES[game.own_side],x-307,64,20,CYAN,BOLD)
		text_at("%02d   /   %02d"%op.score,x-163,65,24,PAPER,mono,1)
		text_at(Fleet.SIDES[game.enemy_side],x-17,64,20,RUST,BOLD,2)
		text_at("击毁",x-180,114,16,CYAN,BOLD,1)
	else:
		# Two fixed number columns leave the center mark and nation names in
		# place when a signed score gains a digit.
		var ours=str(op.score[0])
		var theirs=str(op.score[1])
		var digits=maxi(ours.length(),theirs.length())
		var fs=25 if digits<=4 else 21 if digits==5 else 18 if digits==6 else 16
		text_at(Fleet.SIDES[game.own_side],x-307,63,17,CYAN,BOLD)
		text_at(ours,x-177,64,fs,PAPER,mono,2)
		text_at("/",x-163,64,20,DULL,mono,1)
		text_at(theirs,x-149,64,fs,PAPER,mono)
		text_at(Fleet.SIDES[game.enemy_side],x-17,63,17,RUST,BOLD,2)
		text_at("积分" if op.points_mode else "击毁",x-180,114,16,CYAN,BOLD,1)
	line(x-307,78,x-18,78)
	text_at(timer_label(ceili(op.remaining)),x-307,119,30,GOLD,mono)
	text_at("个人击毁  %d"%game.kills,x-17,115,17,PAPER,BOLD,2)
	var supply="机动补给  %d"%op.reinforcements
	if op.support_eta>0:supply="补给  %d s"%ceili(op.support_eta)
	panel(x-326,142,326,37,Color(DEEP,.57))
	var staff=op.staff
	if staff.scope!=staff.ALL:text_at("指挥  "+staff.title(),x-307,167,17,GOLD,BOLD)
	else:text_at("全排  "+staff.platoon(),x-307,167,17,DULL)
	text_at(supply,x-17,167,17,DULL,REG,2)
	if op.supply_site>=0 and game.hero.alive and op.supply_time>0. and game.service<=0.:
		var whole:float=op.refill_time(op.supply_site)
		var where:String="锚地" if op.supply_site==4 else "己舰" if op.supply_site==5 else op.LETTERS[op.supply_site]
		var what:="舰艇抢修" if op.supply_site==5 else "舰艇补给" if game.hero.naval else "据点补给"
		text_at(where+"    "+what+"    %.1f s"%maxf(0.,whole-op.supply_time),C.x,H-192,17,CYAN,BOLD,1,4)
		panel(C.x-95,H-178,190,4,Color(DEEP,.79))
		panel(C.x-95,H-178,190.*op.supply_time/whole,4,CYAN)
	if not game.show_map:Command.strip(self,game)

func large_order():
	if game.skirmish:
		arena_order()
		return
	var op=game.ops
	var i=op.selected
	phases(op,i)
	text_at(timer_label(game.time),W-39,55,25,PAPER,mono,2,4)
	text_at("第 %d 号车   /   %s"%[game.hero.code,"老兵" if game.hard else "标准"],W-39,82,17,DULL,REG,2,3)
	var friends=op.friends()
	var x=W-240
	panel(x,110,205,60+friends.size()*29,Color(DEEP,.64))
	text_at("装甲排    /    "+op.ORDERS[op.order],x+13,136,18,CYAN,BOLD)
	for j in friends.size():
		var u=friends[j]
		var y=163+j*29
		text_at(str(u.code),x+13,y,17,PAPER,mono)
		panel(x+47,y-11,71,6,Color(PAPER,.22))
		var health=hull_fraction(u)
		panel(x+47,y-11,71*health,6,RUST if health<.40 else CYAN)
		text_at("交战" if u.engaged else op.ORDERS.get(u.order,"待命"),x+187,y,16,GOLD if u.engaged else DULL,REG,2)
	var reserve="增援  "+("%.0f s"%op.support_eta if op.support_eta>0 else str(op.reinforcements))
	var sentry=str(op.posted.code)+" 号车" if op.posted and op.posted.alive else "—"
	text_at(reserve+"    留守  "+sentry,x+13,156+friends.size()*29,15,PAPER)

func phases(op,i):
	panel(36,32,4,86,GOLD)
	text_at(op.LETTERS[i]+"    /    "+op.NAMES[i],55,57,24,PAPER,BOLD,0,4)
	var summary="先占 A 或 B，再占 C 和 D"
	if op.owned[0] or op.owned[1]:summary="控制"+op.NAMES[2]+("，打通南线" if game.german() else "，打通北线")
	if op.owned[2]:summary="夺取"+op.NAMES[3]+"，保持补给线"
	if op.owned[2] and not (op.owned[0] or op.owned[1]):summary="补给线中断，夺回 A 或 B"
	if op.occupied[i]>0:summary="正在占领    %d%%"%mini(100,roundi(op.progress[i]*12.5))
	if op.contested[i]:summary="争夺中    /    清除圈内守军"
	if op.owned[i]:summary="已控制    /    按 5 切换目标"
	if game.east and op.owned[3] and op.owned[2] and (op.owned[0] or op.owned[1]):
		summary=(op.station+"争夺" if op.contested[3] else (op.station+"守备" if op.occupied[3]>0 else "返回"+op.station))+"   %02d / 22 s"%int(op.victor)
	text_at(summary,55,87,18,GOLD,BOLD,0,4)
	for j in 4:
		var x=55+j*69
		panel(x,102,61,22,Color(DEEP,.66))
		panel(x,122,61*minf(1.,op.progress[j]/8.),3,CYAN)
		text_at(op.LETTERS[j],x+31,119,16,CYAN if op.owned[j] else (GOLD if i==j else PAPER),mono,1)

func platoon_symbols():
	var op=game.ops
	var shown=PackedVector2Array()
	for u in op.friends():
		if u.distance>(460. if u.naval else 215.) or game.camera.is_position_behind(u.position):continue
		var v=screen(u.position+Vector3.UP*(u.eye.y+5. if u.naval else 3.38))
		if not marker_visible(v):continue
		# Separate stacked teammate markers without shifting their horizontal bearings.
		var anchor=v
		var clear=false
		for row in 4:
			v.y=anchor.y-26.*row
			if row>0 and not marker_visible(v):break
			clear=true
			for p in shown:
				if absf(p.x-v.x)<39. and absf(p.y-v.y)<25.:
					clear=false
					break
			if clear:break
		if not clear:continue
		if v.y!=anchor.y:line(v.x,v.y+2,v.x,anchor.y,Color(CYAN,.42))
		shown.append(v)
		var tint:=GOLD if game.campaign and op.marked_unit==u else CYAN
		var label:="+"+str(u.code)
		if game.skirmish and op.staff.squads.has(u):
			var staff=op.staff
			tint=Command.TINT[staff.squads[u]]
			label=staff.TAGS[staff.squads[u]]+str(u.code)
			if staff.scope!=staff.ALL and u in staff.crew():
				tint=GOLD
				var bar:=Rect2(v.x-24,v.y-24,48,28)
				draw_rect(bar,Color(GOLD,.9),false,1.6)
		text_at(label,v.x,v.y-7,16,tint,BOLD,1,4)
		panel(v.x-15,v.y-3,30*hull_fraction(u),3,tint)

var strip_bottom:=186.

func map_pointer(e):
	Command.pointer(self,game,e)

func map_click(p,right_click,append:=false):
	var off=p-origin
	var q=off/map_scale
	if absf(q.x)>game.limits.x or absf(q.y)>game.limits.y:return
	var op=game.ops
	var staff=op.staff if game.skirmish else null
	if right_click:
		if staff and staff.scope!=staff.ALL:
			staff.issue(2,Vector3(q.x,0.,q.y),append)
			return
		if game.arena_loaded==5 and q.x<game.field.shore(q.y)+5.:return
		op.issue(2,op.free_pos(q))
	else:
		var best=90.
		var i=-1
		for j in 4:
			var d=q.distance_to(op.SITES[j])
			if d<best:
				i=j
				best=d
		if i>=0:
			op.select_site(i)
			if staff and staff.issue(3,null,append):return
			if op.selected==i and (game.net.state!="battle" or game.net.player(game.net.my_id).captain):op.issue(3)
		elif staff:staff.select([])

# World position under the pointer while the big map is open.
func map_point():
	var q=(get_local_mouse_position()-origin)/map_scale
	if absf(q.x)>game.limits.x or absf(q.y)>game.limits.y:return null
	return game.field.pos(q.x,q.y)

func _paint_sites():
	if not map_face.visible:return
	var op=game.ops
	origin=size*.5+Vector2(-228,0)
	target_canvas=map_face
	panel(0,0,size.x,size.y,Color(DEEP,.91))
	map_face.draw_texture(cartography.get_texture(),origin-Vector2(287,375))
	text_at("N",origin.x-260,origin.y-334,23,MAP_INK,BOLD,1)
	for i in 4:
		var p=op.SITES[i]
		var at=map_to(p.x,p.y)
		var stroke=MAP_BLUE if op.owned[i] else MAP_RED
		if game.skirmish and op.owner[i]==0:stroke=Color("#655536")
		if not op.available(i):stroke=Color("#66695b")
		map_face.draw_circle(at,23.,Color(stroke,.13))
		map_face.draw_arc(at,23.,0,TAU,32,stroke,2.6,true)
		if i==op.selected:
			if game.campaign:map_face.draw_arc(at,33.,0,TAU,48,MAP_BLUE,2.5,true)
			else:map_face.draw_arc(at,30.,0,TAU,44,MAP_INK,2.,true)
		panel(at.x-56,at.y-57,112,25,Color(MAP_BG,.92))
		text_at(op.LETTERS[i]+"  "+op.NAMES[i],at.x,at.y-38,17,stroke,BOLD,1)
	target_canvas=self

func _map_bearing(start:Vector2,end:Vector2,attack:bool):
	# These are bearings, not drivable paths. Keep the arrows short of the
	# destination and leave room for the nameplates on the north side.
	var direction:=start.direction_to(end)
	var gap:=60. if direction.y>.62 else 36.
	var tail:=(60. if direction.y<-.62 else 36.) if attack else 17.
	if start.distance_to(end)<tail+gap+10.:return
	var first:=start+direction*tail
	var last:=end-direction*gap
	var tint:=RUST if attack else GOLD
	draw_dashed_line(first,last,Color(INK,.80),5.,8.)
	draw_dashed_line(first,last,tint,2.6,8.)
	var wing:=direction.orthogonal()*6.
	var tip:=PackedVector2Array([last-direction*10.+wing,last,last-direction*10.-wing])
	draw_polyline(tip,INK,6.,true)
	draw_polyline(tip,tint,3.,true)

func _map_brackets(at:Vector2,radius:float,primary:bool):
	for i in 4:
		var a:=i*PI*.5
		draw_arc(at,radius,a-.42,a+.42,10,INK,6.,true)
		draw_arc(at,radius,a-.42,a+.42,10,GOLD if primary else PAPER,3.5 if primary else 2.5,true)

func _mission_map_marks(hero_pos:Vector2):
	var op=game.ops
	var home:Vector2=map_to(op.home_marker.x,op.home_marker.y) if game.skirmish else map_to(op.BASE.x,op.BASE.y)
	draw_circle(home,8.,MAP_BLUE)
	text_at("出发地",home.x+19,home.y+5,16,MAP_BLUE,BOLD)
	if op.defending and op.defend_site>=0:
		var defense:Vector2=origin+op.SITES[op.defend_site]*map_scale
		for site in op.attack_sites:
			_map_bearing(origin+op.SITES[site]*map_scale,defense,true)
	if _mission_range>=0:
		var goal:Vector2=map_to(_mission_point.x,_mission_point.z)
		_map_bearing(hero_pos,goal,false)
		if _mission_site<0:_map_brackets(goal,16.,true)
	for site in _mission_sites:
		_map_brackets(origin+op.SITES[site]*map_scale,27.,site==_mission_site)

func _mission_map_panel():
	var op=game.ops
	var x:=C.x+200.
	var y:=C.y-375.
	var width:=500.
	var right:=x+width
	panel(x,y+4,29,4,GOLD)
	text_at("战役模式",x+42,y+13,17,GOLD,BOLD)
	text_at(game.MAPS[game.arena],right,y+13,17,DULL,REG,2)
	_mission_text(op.mission.title,x,y+59.,width-145.,34,PAPER)
	text_at(op.stage_text(),right,y+57,20,CYAN,BOLD,2)
	text_at("击毁",x,y+101,17,DULL,BOLD)
	text_at(Fleet.SIDES[game.own_side],x+62,y+101,18,CYAN,BOLD)
	text_at("%02d  /  %02d"%op.score,x+198,y+102,22,PAPER,mono,1)
	text_at(Fleet.SIDES[game.enemy_side],x+342,y+101,18,RUST,BOLD,2)
	text_at(timer_label(ceili(op.remaining)),right,y+102,24,GOLD,mono,2)

	panel(x,y+123,width,151,Color(PAPER,.065))
	panel(x,y+123,4,151,GOLD)
	_mission_text(_mission_tag,x+17,y+155.,width-210.,21,GOLD)
	text_at(_mission_bearing,right-16,y+155,17,GOLD,BOLD,2)
	_mission_text(op.mission_line(),x+17.,y+193.,width-34.,20,PAPER)
	_mission_text(op.hint_line(),x+17.,y+226.,width-34.,18,CYAN,REG)
	if op.defending:_defense_line(x+17.,y+258.,width-34.)
	else:text_at("上北下南    /    每格 100 米    /    虚线指示方位",x+17,y+258,16,DULL)
	var challenge:String=op.challenge_line()
	if not challenge.is_empty():
		star(Vector2(x+11.,y+298.),10.,GOLD)
		_mission_text(challenge,x+34.,y+305.,width-34.,17,GOLD)
	line(x,y+324,right,y+324)
	text_at("任务目标",x,y+354,17,GOLD,BOLD)
	text_at("备选据点",x+122,y+354,17,PAPER,BOLD)
	text_at("蓝圈   指令点 "+op.LETTERS[op.selected],right,y+354,17,CYAN,BOLD,2)
	for j in 4:
		var py:=y+393.+j*42.
		var tone=CYAN if op.owner[j]>0 else RUST if op.owner[j]<0 else DULL
		var main_site:bool=j==_mission_site
		var incoming:bool=op.defending and j in op.attack_sites
		var role:=""
		if op.defending and j==op.defend_site:role="守点"
		elif main_site:role="目标"
		elif incoming:role="来袭"
		elif j in _mission_sites:role="备选"
		var ink=GOLD if main_site else RUST if incoming else PAPER
		if role!="":
			panel(x,py-21,51,27,Color(ink,.16))
			text_at(role,x+25,py,16,ink,BOLD,1)
		text_at(op.LETTERS[j]+"   "+op.NAMES[j],x+66,py,19,ink,BOLD)
		panel(x+238,py-10,133,5,hair)
		panel(x+238,py-10,133*absf(op.control[j])/8.,5,CYAN if op.control[j]>0 else RUST)
		text_at("争夺中" if op.contested[j] else ["中立","我方补给","对方控制"][op.owner[j]],right,py,18,tone,REG,2)
	line(x,y+541,right,y+541)
	Command.cards(self,game,x,y+552.,width,78.)
	text_at("左键  点队卡、点车或框选，再点据点推进      Shift  追加",x,y+655,16,PAPER)
	text_at("右键  前往驻守      1 跟随  2 驻守  3 推进  4 集火  7 自主",x,y+681,16,PAPER)
	var terrain="方块为友车，红菱形为敌车最后目击位置。"
	if game.arena_loaded>=4:
		terrain=["棕色块是岩脊，北部铁路沿线可通行","蓝色海域为边界，西岸沙滩可通行","深绿线是树篱，留白处可通行","舰艇独占虚线圈内水道即取得制海权","绿区禁入，黄菱易爆，橙菱倒塌，红叉封路","深色河道走桥梁，浅色溪流可涉水"][game.arena_loaded-4]
	text_at(terrain,x,y+707,17,DULL)
	text_at("松开地图键返回   /   "+("战斗继续" if game.hard or game.net.state=="battle" else "战斗暂停"),x,y+744,18,GOLD,BOLD)

func big_map():
	var op=game.ops
	origin=C+Vector2(-228,0)
	# Three bits per site encode its tint. Vehicle markers, orders, score and
	# capture bars still update independently every frame on the parent.
	var key=op.selected+1
	if game.campaign:key+=8
	for i in 4:
		key=(key<<3)|int(op.owned[i])|(int(game.skirmish and op.owner[i]==0)<<1)|(int(not op.available(i))<<2)
	if key!=map_key:
		map_key=key
		map_face.queue_redraw()

	var hero_pos=map_to(game.hero.position.x,game.hero.position.z)
	if game.campaign:_mission_map_marks(hero_pos)
	for u in game.units:
		if u==game.hero or not u.alive or (u.enemy and u.spotted<=0.):continue
		var p=u.last_seen if u.enemy else u.position
		var q=map_to(p.x,p.z)
		if game.campaign and u==op.marked_unit:
			draw_arc(q,10.,0.,TAU,20,INK,5.,true)
			draw_arc(q,10.,0.,TAU,20,GOLD,2.5,true)
		if u.naval:
			draw_set_transform(q,-u.yaw)
			draw_colored_polygon(_ship_plan(13.,5.),PAPER)
			draw_colored_polygon(_ship_plan(11.,3.6),MAP_RED if u.enemy else Command.tint(game,u,MAP_BLUE))
		else:
			draw_set_transform(q,PI*.25 if u.enemy else 0.)
			draw_rect(Rect2(-5,-5,10,10),MAP_RED if u.enemy else Command.tint(game,u,MAP_BLUE))
		draw_set_transform(Vector2.ZERO)
		if not u.enemy:
			var left_side=u.position.x<game.hero.position.x
			var px=q.x+(-10 if left_side else 10)
			var py=q.y+(-4 if u.position.z<game.hero.position.z else 15)
			text_at(Command.tag(game,u)+str(u.code),px,py,15,Command.tint(game,u,MAP_BLUE),BOLD,2 if left_side else 0)
	if game.skirmish:
		Command.waters(self,game)
		Command.routes(self,game)
	if game.skirmish and game.ops.fires:game.ops.fires.draw_map(self,origin,map_scale)
	draw_set_transform(hero_pos,-game.hero.yaw)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-13),Vector2(-10,11),Vector2(0,6),Vector2(10,11)]),Color("#087fa3"))
	draw_set_transform(Vector2.ZERO)
	if game.campaign:
		_mission_map_panel()
		return
	var x=origin.x+348
	if game.skirmish:
		var start=map_to(op.home_marker.x,op.home_marker.y) if game.skirmish else map_to(op.BASE.x,op.BASE.y)
		draw_circle(start,8.,MAP_BLUE)
		text_at("出发地",start.x+15,start.y+5,16,MAP_BLUE,BOLD)
		var dy=C.y-450.
		text_at(game.MAPS[game.arena],x,138+dy,43,PAPER,BOLD)
		text_at(Fleet.SIDES[game.own_side],x,183+dy,19,CYAN,BOLD)
		text_at(str(op.score[0]),x+160,184+dy,22,PAPER,mono,2)
		text_at("/",x+176,184+dy,20,DULL,mono,1)
		text_at(str(op.score[1]),x+192,184+dy,22,PAPER,mono)
		text_at(Fleet.SIDES[game.enemy_side],x+350,183+dy,19,RUST,BOLD,2)
		text_at(timer_label(ceili(op.remaining)),x+475,184+dy,24,GOLD,mono,2)
		line(x,209+dy,x+475,209+dy)
		var sea1:bool=op.convoy!=null and op.convoy.active
		if sea1:Command.water_rows(self,game,x,407+dy)
		for j in 4:
			var py=(244+j*38 if sea1 else 254+j*47)+dy
			var tone=CYAN if op.owner[j]>0 else (RUST if op.owner[j]<0 else DULL)
			text_at(op.LETTERS[j]+"    "+op.NAMES[j],x,py,21,GOLD if j==op.selected else PAPER,BOLD)
			panel(x+180,py-10,132,4,hair)
			panel(x+180,py-10,132*absf(op.control[j])/8.,4,CYAN if op.control[j]>0 else RUST)
			text_at("争夺中" if op.contested[j] else ["中立","我方补给","对方控制"][op.owner[j]],x+470,py,19,tone,REG,2)
		line(x,432+dy,x+475,432+dy)
		text_at(POINTS_RULE+"    /    击毁加车价" if op.points_mode else KILLS_RULE+"    /    击毁敌车多者胜",x,462+dy,19,GOLD,BOLD)
		if friendly_fire_on():text_at("友军伤害开启    /    "+fire_rule(op.points_mode),x,488+dy,16,RUST,BOLD)
		else:text_at(SITE_RULE if op.points_mode else "据点可补给和复活，占领不计分。",x,488+dy,16,PAPER)
		var online:bool=game.net.state=="battle"
		var alone:bool=op.staff.squads.is_empty()
		var leads:bool=op.staff.leads()
		Command.cards(self,game,x,506+dy,475.,84.)
		if alone:
			text_at("单车出战，没有可指挥的友车。",x,548+dy,18,DULL)
			text_at("左键点据点设为目标。B 换车，阵亡按 0–5 选复活点。",x,618+dy,16,PAPER)
		elif not leads:
			text_at("友军由队长指挥。左键点据点设为自己的目标。",x,618+dy,16,PAPER)
			text_at("B 换车，阵亡按 0–5 选复活点。",x,644+dy,16,DULL)
		else:
			text_at("左键  点队卡、点车或框选来指定对象，再点据点推进",x,618+dy,16,PAPER)
			text_at("右键  前往该处驻守，未指定时派最近一辆",x,644+dy,16,PAPER)
			text_at("Shift  追加下一步      右键队卡  把所选车编入该队",x,670+dy,16,PAPER)
		var line1:="1 跟随   2 驻守   3 推进   4 集火   5 选点   6 补给   7 自主"
		if online:line1="1 跟随   2 驻守   3 推进   7 自主   6 补给   N 车组   B 换车" if leads else "5 选点   6 补给   N 车组   B 换车   Q 烟幕"
		if game.ops.fires and game.ops.fires.kind()>=0:line1+="   G 舰炮" if game.ops.fires.kind()==0 else "   G 无人机"
		text_at(line1,x,699+dy,16,GOLD)
		if game.arena_loaded>=4:
			text_at(["棕色块是岩脊，北部铁路沿线可通行","蓝色海域为边界，西岸沙滩可通行","深绿线是树篱，留白处可通行","舰艇独占虚线圈内水道即取得制海权","绿区禁入，黄菱易爆，橙菱倒塌，红叉封路","深色河道走桥梁，浅色溪流可涉水"][game.arena_loaded-4],x,726+dy,18,DULL)
		text_at("松开地图键返回   /   "+("战斗继续" if game.hard or game.net.state=="battle" else "战斗暂停"),x,768+dy,18,PAPER)
		return
	text_at("维斯瓦河畔" if game.east else "山谷会战",x,136,45,PAPER,BOLD)
	text_at("1.19 km²    /    每格 100 米    /    上北下南",x,174,18,GOLD)
	line(x,200,x+471,200)
	var rewards=["追加预备队","补给和抢修包","开放"+op.NAMES[3],"守备 22 秒" if game.east else "连通补给线"]
	for i in 4:
		var y=247+i*54
		var col=GOLD if op.selected==i else PAPER
		text_at(op.LETTERS[i]+"    "+op.NAMES[i],x,y,21,col,BOLD)
		text_at(rewards[i],x+159,y,18,DULL)
		text_at("已控制" if op.owned[i] else ("争夺" if op.contested[i] else ("可进攻" if op.available(i) else "未开放")),x+468,y,18,CYAN if op.owned[i] else col,REG,2)
	line(x,442,x+471,442)
	text_at("先占 A 或 B，经 C 前往 D 守备 22 秒。" if game.east else "先占 A 或 B，随后控制 C 和 D。",x,485,21,PAPER,BOLD)
	text_at("左键点据点    选定并下令全排推进",x,535,18,PAPER)
	text_at("右键点地图    派一辆友车单独驻守",x,570,18,PAPER)
	text_at("1 跟随    2 驻守    3 推进    4 集火",x,612,18,GOLD)
	text_at("5 换目标    6 增援    7 派车留守",x,647,18,GOLD)
	if op.posted and op.posted.alive:
		var flag=map_to(op.assignment.x,op.assignment.z)
		draw_arc(flag,11.,0,TAU,24,MAP_BLUE,3.,true)
		text_at(str(op.posted.code)+" 驻守",flag.x+17,flag.y+4,15,MAP_BLUE,BOLD)
	text_at("方块为友车，菱形为敌车最后目击位置",x,711,18,DULL)
	text_at("松开地图键返回   /   "+("战斗继续" if game.hard or game.net.state=="battle" else "战斗暂停"),x,779,19,PAPER)
	if game.radio_time>0:text_at(game.radio,x,824,16,CYAN)

