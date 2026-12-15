extends "res://front.gd"

const FOG=Color("#e0e2d7")
const MAP_BG=Color("#d6d1b9")
const MAP_INK=Color("#403f33")
const MAP_RED=Color("#a33a27")
const MAP_BLUE=Color("#1c4b60")
var map_scale=1.82
var origin:Vector2
var cartography:SubViewport
func _ready():
	super._ready()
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
	map_scale=.565 if game.valley_loaded else 1.82
	cartography.render_target_update_mode=SubViewport.UPDATE_ONCE
	cartography.get_child(0).queue_redraw()

func paint_map(brush):
	var temp=origin
	origin=Vector2(287,375)
	var paper=Rect2(origin-Vector2(287,375),Vector2(574,750))
	brush.draw_rect(paper,[Color("#e2c48e"),Color("#c5caa8"),Color("#cbd0a3")][game.arena_loaded-4] if game.arena_loaded>=4 else MAP_BG)
	if game.valley_loaded:
		for j in range(-5,6):
			var p=map_to(j*100,0)
			brush.draw_line(Vector2(p.x,0),Vector2(p.x,750),Color(MAP_INK,.23))
		for j in range(-6,7):
			var p=map_to(0,j*100)
			brush.draw_line(Vector2(0,p.y),Vector2(574,p.y),Color(MAP_INK,.23))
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
			if absf(p.x)<493 and absf(p.y)<644:brush.draw_circle(map_to(p.x,p.y),4.,Color(.19,.35,.23,.25))
		for b in game.field.houses:
			var span=Vector2(b.z,b.w)*map_scale
			brush.draw_rect(Rect2(map_to(b.x,b.y)-span*.5,span),Color("#655c4b"))
		for lane in game.field.lanes():
			var road=PackedVector2Array()
			for v in lane:road.append(map_to(v.x,v.y))
			brush.draw_polyline(road,Color("#887459"),5.5,true)
			brush.draw_polyline(road,Color("#f5edda"),3.7,true)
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
	if game.hide_ui and not game.show_map:return
	var hero=game.hero
	if game.large and game.show_map:
		big_map()
		if hero.danger_left>0.:alarm(hero)
		return
	if game.skirmish and not hero.alive:
		fade("down",0,0,W,216,.8)
		fade("up",0,H-226,W,226,.9)
		arena_order()
		panel(C.x-237,C.y-49,474,123,Color(DEEP,.86))
		panel(C.x-237,C.y-49,474,3,RUST)
		text_at("座车被毁    /    %.1f 秒后复活"%game.ops.respawn_left,C.x,C.y+3,25,PAPER,BOLD,1)
		text_at("从安全的己方据点或基地重新出发",C.x,C.y+44,19,DULL,REG,1)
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
		panel(C.x-w*.5-57,H-130,w+94,40,Color(DEEP,.78*alpha))
		for i in 5:
			var y=3+absf(sin(game.time*10.+i*2.))*7.
			line(C.x-w*.5-41+i*5,H-110-y,C.x-w*.5-41+i*5,H-110+y,Color(GOLD,alpha),2.)
		text_at(s,C.x+11,H-102,19,Color(PAPER,alpha),REG,1)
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
		text_at(game.feedback,C.x,H-62 if quiet else C.y+105,19 if quiet else 22,clr,BOLD,1,6)
	if game.service>0:
		text_at("抢修中   %.1f s"%(6.-game.service),C.x,H-197,19,GOLD,BOLD,1,5)
		panel(C.x-94,H-181,188,5,shield)
		panel(C.x-94,H-181,188*game.service/6.,5,GOLD)
	if game.large and game.zoom==0:
		text_at("1 跟随    2 驻守    3 推进    4 集火    5 选点    6 补给    7 自主    TAB 地图" if game.skirmish else "1 跟随    2 驻守    3 推进    4 集火    5 选点    6 增援    7 留守    TAB 地图",C.x,H-40,17,PAPER,REG,1,4)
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
	text_at(Fleet.CODE[stamp.type]+"   "+str(stamp.distance)+" m",x+4,y+30,17,Color(PAPER,alpha),mono)
	if stamp.loss>0:text_at("−%d"%stamp.loss,x+197,y+30,17,Color(GOLD,alpha),BOLD,2)
	if tall:text_at(stamp.effect,x+4,y+62,16,Color(RUST if stamp.down else GOLD,alpha),BOLD)
	var center=Vector2(x+250,y+span*.5-29)
	draw_set_transform(center)
	for i in [2,3,0,1]:
		var tint=Color(col,alpha) if stamp.zone==i else Color(DULL,.26*alpha)
		if i==0:panel(-12,-20,24,40,tint)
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

func status():
	var u=game.hero
	var b=Vector2(106,H-96)
	var health_color=RUST if u.hp<38. else (GOLD if u.hp<70. else PAPER)
	draw_circle(b,66,Color(DEEP,.58),true,-1.,true)
	draw_arc(b,61.,PI*.7,PI*2.3,66,Color(PAPER,.32),5.,true)
	draw_arc(b,61.,PI*.7,PI*.7+PI*1.6*u.hp*.01,66,health_color,5.,true)
	draw_set_transform(b,game.aim_yaw-u.yaw)
	var colors=[]
	var labels=PackedStringArray()
	for i in 4:
		colors.append(RUST if u.wear[i]==3 else (GOLD if u.wear[i]>0 else (Color(PAPER,.68) if i==0 else PAPER)))
		if u.wear[i]>0 and i<2:labels.append(["装填耗时 +","摆动速度 −" if u.fixed else "炮塔转速 −"][i]+str(16*u.wear[i])+"%")
	if u.wear[2]+u.wear[3]>0:
		labels.append(("左偏" if u.wear[2]>u.wear[3] else ("右偏" if u.wear[3]>u.wear[2] else "双履带"))+" 车速 −%d%%"%roundi(100.*(1.-u.grip_scale())))
	panel(-13,-23,26,46,colors[0])
	for s in [-1,1]:
		panel(s*16.-3.5,-26,7,52,colors[2 if s<0 else 3])
		for i in 7:panel(s*16.-3.,-23+i*7.,6,1.4,Color(INK,.75))
	if u.fixed:
		panel(-12,-19,24,27,INK)
		panel(-10,-17,20,23,colors[1])
		draw_set_transform(b+Vector2.UP.rotated(game.aim_yaw-u.yaw)*14.,game.aim_yaw-u.azimuth)
		panel(-2,-30,4,32,colors[1])
	else:
		draw_set_transform(b,game.aim_yaw-u.azimuth)
		draw_circle(Vector2.ZERO,13.,INK,true,-1.,true)
		draw_circle(Vector2.ZERO,10.,colors[1],true,-1.,true)
		panel(-2,-44,4,38,colors[1])
	draw_set_transform(Vector2.ZERO)
	text_at(str(ceili(u.hp))+"%",b.x,b.y+56,17,health_color,mono,1)
	var status_text="车组正常" if labels.is_empty() else "  ·  ".join(labels)
	if labels.size()>1:
		var top=H-150-(labels.size()-1)*25.
		panel(185,top-23,206,40+25*labels.size(),Color(DEEP,.63))
		text_at(u.Fleet.CODE[u.profile],197,top,17,PAPER,BOLD,0,3)
		for i in labels.size():text_at(labels[i],197,top+27+i*25,17,GOLD,BOLD,0,3)
	else:text_at(u.Fleet.CODE[u.profile]+"   /   "+status_text,197,H-124,18,PAPER if labels.is_empty() else GOLD,BOLD,0,4)
	text_at("%02d"%roundi(absf(u.speed)*3.6),196,H-71,48,PAPER,DISPLAY,0,3)
	text_at(("R  " if u.speed<-.1 else "")+"KM/H",258,H-75,18,DULL,mono,0,3)
	var hint="长按 R   抢修  %d"%game.supply
	if u.danger_left>0.:hint="长按 F   紧急处置"
	elif game.under_fire>0. and game.supply>0 and (u.hp<100. or u.damage!=""):hint="抢修等待   %.1f s"%game.under_fire
	text_at(hint,197,H-40,17,GOLD if u.damage!="" else DULL,REG,0,4)
	var x=W-46
	var ready=u.cooldown<=0.
	var txt="就绪" if ready else ("闭锁   %.1f s"%u.cooldown if u.cooldown<1.1 else "装填   %.1f s"%u.cooldown)
	if u.outside_arc and ready:txt="超出范围"
	if game.ammo==0:txt="弹药耗尽"
	if u.suppress>0.:txt="处置中"
	var pulse=game.flight.click_pulse/.27
	if pulse>0.:
		panel(x-251,H-129,161,36,Color(RUST,.32*pulse))
	text_at(txt,x-100,H-101,20,RUST if pulse>.3 else (PAPER if ready else GOLD),BOLD,2,4)
	text_at("%02d"%game.ammo,x,H-100,50,PAPER,DISPLAY,2,4)
	for i in 3:
		var bx=x-86+i*9.
		panel(bx,H-122,5,19,Color(PAPER,1. if game.ammo>i else .26))
		line(bx+2.5,H-128,bx+2.5,H-122,PAPER,3.)
	panel(x-242,H-84,242,5,Color(PAPER,.35))
	panel(x-242,H-84,242*(1.-u.cooldown/game.max_reload),5,PAPER if ready else GOLD)
	var smoke_text="Q   烟幕  %d"%game.smoke_charges
	if game.smoke_cd>0:smoke_text+="    %.0f s"%game.smoke_cd
	text_at(smoke_text,x,H-43,18,DULL,REG,2,3)

func screen(p):
	return game.camera.unproject_position(p)

func pointers():
	var dest=game.ops.locations[game.ops.selected] if game.large else game.Field.DEST[game.stage]
	var return_home=game.campaign and game.ops.kind=="rescue" and game.ops.carrying
	if return_home:dest=game.field.pos(game.ops.BASE.x,game.ops.BASE.y)
	var p=game.field.pos(dest.x,dest.z)+Vector3.UP*4.1
	var diff=p-game.hero.position
	var a=angle_difference(game.aim_yaw,atan2(-diff.x,-diff.z))
	var q=screen(p)
	var edge=game.camera.is_position_behind(p) or q.x<75. or q.x>W-75.
	if edge:q=Vector2(77 if a>0. else W-77,C.y)
	q.y=clampf(q.y-52.,139.,C.y-87.)
	if game.zoom==0 and (not game.defense or game.zone_range>26.):
		var col=GOLD
		draw_circle(q,21.,Color(DEEP,.68))
		draw_set_transform(q,PI/4.)
		draw_rect(Rect2(-13,-13,26,26),col,false,2.,true)
		draw_set_transform(Vector2.ZERO)
		text_at("出" if return_home else game.ops.LETTERS[game.ops.selected] if game.large else ["A","B","C"][game.stage],q.x,q.y+6,18,col,mono,1)
		if edge:chevron(q+Vector2(27,0),7.,col) if a<0 else line(q.x-26,q.y,q.x-36,q.y,GOLD,4.)
		text_at("%d m"%roundi(game.hero.position.distance_to(dest) if return_home else game.zone_range),q.x,q.y-31,17,PAPER,mono,1,5)
	if game.large:platoon_symbols()
	if game.hard:return
	for u in game.units:
		if not u.enemy or u.spotted<=0 or not u.alive or game.camera.is_position_behind(u.last_seen):continue
		var v=screen(u.last_seen+Vector3.UP*3.25)
		if v.x<30 or v.x>W-30 or v.y<115 or v.y>H-130:continue
		if game.zoom and v.distance_to(C)>H*.44:continue
		var t=Color("#e56a42",minf(1.,u.spotted))
		if u==game.priority_target:draw_arc(v,18.,0.,TAU,24,RUST,2.,true)
		var mark=PackedVector2Array([v+Vector2(-10,-13),v+Vector2(0,-5),v+Vector2(10,-13)])
		draw_polyline(mark,Color(DEEP,.77),5.,true)
		draw_polyline(mark,t,3.,true)
		if game.zoom==0:
			var mark_text=(Fleet.CODE[u.profile]+"  " if u.profile in [3,5,Fleet.STUG] else "")+str(roundi(u.distance))
			text_at(mark_text,v.x,v.y-20,15,GOLD if u.profile==3 else PAPER,mono,1,4)

func optic():
	var r=H*.475
	var ink2=Color("#0a0e0e")
	for sign1 in [-1.,1.]:
		var poly=PackedVector2Array()
		for i in 97:
			var a=PI*i/96.
			poly.append(C+Vector2(sign1*sin(a),-cos(a))*r)
		poly.append(Vector2(C.x,H))
		poly.append(Vector2(C.x+sign1*W*.5,H))
		poly.append(Vector2(C.x+sign1*W*.5,0))
		poly.append(Vector2(C.x,0))
		draw_colored_polygon(poly,ink2)
	for i in 9:draw_arc(C,r-i*4.,0.,TAU,164,Color(ink2,.72-i*.08),4.5,true)
	draw_arc(C,r+8.,0.,TAU,164,Color(PAPER,.24),1.,true)
	for i in 72:
		var d=Vector2.UP.rotated(i*PI/36.)
		draw_line(C+d*(r-4),C+d*(r-(18 if i%3==0 else 10)),Color(ink2,.81),1.8,true)
	for s in [-1,1]:
		line(C.x+16*s,C.y,C.x+(r-18)*s,C.y,ink2,1.3)
		line(C.x+224*s,C.y,C.x+(r-18)*s,C.y,ink2,4.)
		for i in range(1,12):
			var x=C.x+18*i*s
			var l=11 if i%3==0 else 5.
			line(x,C.y-l,x,C.y+l,ink2,1.6)
		line(C.x,C.y+s*18,C.x,C.y+s*(r-20),Color(ink2,.9),1.1)
	for i in 5:
		var y=C.y+38+i*16
		line(C.x-5-i*2,y,C.x+5+i*2,y,ink2,1.1)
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
	var x=C.x-H*.475-46.
	var right=C.x+H*.475+46.
	var ink=Color("#12140f")
	for i in 4:
		var dir=Vector2.UP.rotated(i*PI*.5)
		draw_line(C+dir*5,C+dir*17,ink,1.44,true)
	draw_circle(C,1.8,ink,true,-1.,true)
	if game.large:platoon_symbols()
	if game.skirmish:
		text_at(timer_label(ceili(game.ops.remaining)),x,C.y-89,20,GOLD,mono,2)
		text_at("%d   /   %d"%game.ops.score,x,C.y-59,19,PAPER,mono,2)
		if game.campaign:text_at(game.ops.mission_line(),C.x,H-57,18,GOLD,BOLD,1,4)
	text_at("×3" if game.zoom==1 else "×7",x,C.y-5,22,brass,mono,2)
	text_at(Fleet.CODE[u.profile],x,C.y+24,16,DULL,mono,2)
	text_at("%02d"%game.ammo,right,C.y-7,24,brass,mono)
	var fraction=1.-clampf(u.cooldown/maxf(.1,game.max_reload),0.,1.)
	panel(right,C.y+6,103,3,Color(DULL,.27))
	panel(right,C.y+6,103*fraction,3,RUST if game.flight.click_pulse>0. else brass)
	if u.cooldown>0.:text_at("%.1f s"%u.cooldown,right,C.y+37,16,DULL,mono)
	if not u.fixed and u.deviation>.024:text_at("炮塔转动中",x,C.y+61,16,brass,REG,2)
	if u.hp<100. or u.damage!="":
		text_at("车体  %d%%"%ceili(u.hp),x,H-202,17,RUST if u.hp<36 else DULL,BOLD,2)
		var n=0
		for i in 4:
			if u.wear[i]>0:
				text_at(["装填受阻","摆动迟滞" if u.fixed else "炮塔迟滞","左履带受损","右履带受损"][i],x,H-173+n*25,16,RUST if u.wear[i]==3 else brass,REG,2)
				n+=1

func traverse(quiet):
	var u=game.hero
	var x=C.x-H*.475-104 if quiet else C.x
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
	if u.outside_arc:
		var side=-signf(u.swing)
		var q=Vector2(x+side*63,y)
		draw_polyline(PackedVector2Array([q+Vector2(-side*6,-5),q,q+Vector2(-side*6,5)]),GOLD,2.4,true)
		var label="车体跟随" if u.assisting else ("A  左转" if side<0. else "D  右转")
		text_at(label,x,y+28,17,GOLD,BOLD,1,4)

func crosshair():
	var ready=game.hero.cooldown<=0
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
		if v.distance_to(C)<H*.42:
			draw_arc(v,r,0,TAU,52,Color(DEEP,.81),3.85,true)
			draw_arc(v,r,0,TAU,52,Color(PAPER,.89) if ready else Color(GOLD,.58),1.65,true)
			if not ready:draw_arc(v,r+5.,-PI*.5,TAU*(1.-game.hero.cooldown/game.max_reload)-PI*.5,48,GOLD,2.6,true)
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

func arena_order():
	var op=game.ops
	var focus=op.selected
	var current=op.LETTERS[focus]+"   "+op.NAMES[focus]
	panel(35,31,4,107,GOLD)
	text_at(game.briefing().title if game.campaign else "自由作战    /    "+game.MAPS[game.arena],55,55,23,PAPER,BOLD,0,4)
	var hint="自由选点    /    "+current
	if op.contested[focus]:hint=current+"    /    争夺中"
	if game.campaign:hint=op.mission_line()
	text_at(hint,55,88,18,GOLD,BOLD,0,4)
	for j in 4:
		var x=55+j*73
		var tone=CYAN if op.owner[j]>0 else (RUST if op.owner[j]<0 else DULL)
		panel(x,103,64,28,Color(DEEP,.7))
		panel(x,130,64*absf(op.control[j])/8.,4,CYAN if op.control[j]>0 else RUST)
		if j==focus:line(x,102,x+64,102,GOLD,2.)
		text_at(op.LETTERS[j]+(" !" if op.contested[j] else ""),x+32,124,18,tone,mono,1)
	var x=W-38
	panel(x-326,31,326,110,Color(DEEP,.66))
	text_at(Fleet.SIDES[game.own_side],x-307,64,20,CYAN,BOLD)
	text_at("%02d   /   %02d"%op.score,x-163,65,24,PAPER,mono,1)
	text_at(Fleet.SIDES[game.enemy_side],x-17,64,20,RUST,BOLD,2)
	line(x-307,78,x-18,78)
	text_at(timer_label(ceili(op.remaining)),x-307,119,30,GOLD,mono)
	text_at("个人击毁  %d"%game.kills,x-17,115,17,PAPER,BOLD,2)
	var supply="机动补给  %d"%op.reinforcements
	if op.support_eta>0:supply="补给  %d s"%ceili(op.support_eta)
	text_at(("自主行动" if not op.assisted else op.ORDERS.get(op.order,"行动中"))+"    /    "+supply,x,169,17,DULL,REG,2,3)
	if op.supply_site>=0 and game.hero.alive and op.supply_time>0. and game.service<=0.:
		text_at(op.LETTERS[op.supply_site]+"    据点补给    %.1f s"%maxf(0.,4.-op.supply_time),C.x,H-192,17,CYAN,BOLD,1,4)
		panel(C.x-95,H-178,190,4,Color(DEEP,.79))
		panel(C.x-95,H-178,190.*op.supply_time/4.,4,CYAN)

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
		panel(x+47,y-11,71*u.hp*.01,6,RUST if u.hp<40 else CYAN)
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
	for u in op.friends():
		if u.distance>215. or game.camera.is_position_behind(u.position):continue
		var v=screen(u.position+Vector3.UP*3.38)
		if v.y<145. or v.y>H-123. or (game.zoom and v.distance_to(C)>H*.42):continue
		text_at("+"+str(u.code),v.x,v.y-7,16,CYAN,BOLD,1,4)
		panel(v.x-15,v.y-3,30*u.hp*.01,3,CYAN)

func map_click(p,right_click):
	var off=p-origin
	if absf(off.x)>270 or absf(off.y)>352:return
	var q=off/map_scale
	var op=game.ops
	if right_click:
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
			if op.selected==i:op.issue(3)

func big_map():
	var op=game.ops
	origin=C+Vector2(-228,0)
	panel(0,0,W,H,Color(DEEP,.91))
	draw_texture(cartography.get_texture(),origin-Vector2(287,375))
	text_at("N",origin.x-260,origin.y-334,23,MAP_INK,BOLD,1)
	for i in 4:
		var p=op.SITES[i]
		var at=map_to(p.x,p.y)
		var stroke=MAP_BLUE if op.owned[i] else MAP_RED
		if game.skirmish and op.owner[i]==0:stroke=Color("#655536")
		if not op.available(i):stroke=Color("#66695b")
		draw_circle(at,23.,Color(stroke,.13))
		draw_arc(at,23.,0,TAU,32,stroke,2.6,true)
		if i==op.selected:draw_arc(at,30.,0,TAU,44,MAP_INK,2.,true)
		panel(at.x-56,at.y-57,112,25,Color(MAP_BG,.92))
		text_at(op.LETTERS[i]+"  "+op.NAMES[i],at.x,at.y-38,17,stroke,BOLD,1)
	for u in game.units:
		if u==game.hero or not u.alive or (u.enemy and u.spotted<=0.):continue
		var p=u.last_seen if u.enemy else u.position
		var q=map_to(p.x,p.z)
		draw_set_transform(q,PI*.25 if u.enemy else 0.)
		draw_rect(Rect2(-5,-5,10,10),MAP_RED if u.enemy else MAP_BLUE)
		draw_set_transform(Vector2.ZERO)
		if not u.enemy:
			var left_side=u.position.x<game.hero.position.x
			var px=q.x+(-10 if left_side else 10)
			var py=q.y+(-4 if u.position.z<game.hero.position.z else 15)
			text_at(str(u.code),px,py,15,MAP_BLUE,mono,2 if left_side else 0)
	var hero_pos=map_to(game.hero.position.x,game.hero.position.z)
	draw_set_transform(hero_pos,-game.hero.yaw)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-13),Vector2(-10,11),Vector2(0,6),Vector2(10,11)]),Color("#087fa3"))
	draw_set_transform(Vector2.ZERO)
	var x=origin.x+348
	if game.skirmish:
		var start=map_to(op.BASE.x,op.BASE.y)
		draw_circle(start,8.,MAP_BLUE)
		text_at("出发地",start.x+15,start.y+5,16,MAP_BLUE,BOLD)
		text_at(game.MAPS[game.arena],x,138,43,PAPER,BOLD)
		text_at("%s   %d    /    %d   %s       %s"%[Fleet.SIDES[game.own_side],op.score[0],op.score[1],Fleet.SIDES[game.enemy_side],timer_label(ceili(op.remaining))],x,184,22,GOLD,BOLD)
		line(x,209,x+475,209)
		for j in 4:
			var py=254+j*47
			var tone=CYAN if op.owner[j]>0 else (RUST if op.owner[j]<0 else DULL)
			text_at(op.LETTERS[j]+"    "+op.NAMES[j],x,py,21,GOLD if j==op.selected else PAPER,BOLD)
			panel(x+180,py-10,132,4,hair)
			panel(x+180,py-10,132*absf(op.control[j])/8.,4,CYAN if op.control[j]>0 else RUST)
			text_at("争夺中" if op.contested[j] else ["中立","我方补给","对方控制"][op.owner[j]],x+470,py,19,tone,REG,2)
		line(x,432,x+475,432)
		text_at(op.mission_line() if game.campaign else "限时结束，全队累计击毁数高者胜。",x,478,20,GOLD,BOLD)
		if game.campaign:text_at(game.briefing().goal,x,514,17,PAPER)
		text_at("己方据点可补给，失去座车后自动复活。",x,558,18,DULL)
		text_at("左键点据点下令推进，右键派车驻守。",x,599,18,PAPER)
		text_at("1 跟随    2 驻守    3 推进    4 集火",x,645,18,GOLD)
		text_at("5 换目标    6 补给    7 自主行动",x,683,18,GOLD)
		if game.arena_loaded>=4:
			text_at(["铁路横穿北部，沿线可通行","蓝色海域为边界，西岸沙滩可通行","深绿线是树篱，留白处可通行"][game.arena_loaded-4],x,726,18,DULL)
		text_at("松开地图键返回   /   "+("战斗继续" if game.hard else "战斗暂停"),x,768,18,PAPER)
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
	text_at("松开地图键返回   /   "+("战斗继续" if game.hard else "战斗暂停"),x,779,19,PAPER)
	if game.radio_time>0:text_at(game.radio,x,824,16,CYAN)

