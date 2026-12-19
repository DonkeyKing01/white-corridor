extends "res://front.gd"

const FOG=Color("#e0e2d7")
const MAP_BG=Color("#d6d1b9")
const MAP_INK=Color("#403f33")
const MAP_RED=Color("#a33a27")
const MAP_BLUE=Color("#1c4b60")
const TAGGED_MODELS=[3,5,Fleet.STUG,Fleet.MAUS,Fleet.MINI,Fleet.KV2]
var map_scale=1.82
var origin:Vector2
var cartography:SubViewport
var inset:SubViewport
var scope_face=Node2D.new()
var map_face=Node2D.new()
var map_key=-1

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
	cartography=terrain_layer(false)
	inset=terrain_layer(true)

func terrain_layer(small:bool)->SubViewport:
	var layer=SubViewport.new()
	layer.size=Vector2i(574,750)
	layer.disable_3d=true
	layer.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(layer)
	var surface=Node2D.new()
	layer.add_child(surface)
	surface.draw.connect(paint_map.bind(surface,small))
	surface.queue_redraw()
	return layer

func rebuild_map():
	map_key=-1
	map_scale=.565 if game.valley_loaded else 1.82
	for layer in [cartography,inset]:
		layer.render_target_update_mode=SubViewport.UPDATE_ONCE
		layer.get_child(0).queue_redraw()

func paint_map(brush,small=false):
	var temp=origin
	origin=Vector2(287,375)
	var paper=Rect2(origin-Vector2(287,375),Vector2(574,750))
	var land=[Color("#e2c48e"),Color("#c5caa8"),Color("#cbd0a3")][game.arena_loaded-4] if game.arena_loaded>=4 else MAP_BG
	if small:land=Color("#66594c") if game.arena_loaded==4 else Color("#405354")
	brush.draw_rect(paper,land)
	var grid_ink=Color("#afc6bf",.27) if small else Color(MAP_INK,.23)
	var vegetation=Color("#193d31",.75) if small else Color(.19,.35,.23,.25)
	var house=Color("#121f24") if small else Color("#655c4b")
	if game.valley_loaded:
		for j in range(-5,6):
			var p=map_to(j*100,0)
			brush.draw_line(Vector2(p.x,0),Vector2(p.x,750),grid_ink)
		for j in range(-6,7):
			var p=map_to(0,j*100)
			brush.draw_line(Vector2(0,p.y),Vector2(574,p.y),grid_ink)
		if game.arena_loaded==5:
			var water=PackedVector2Array()
			for z in range(-675,677,5):water.append(map_to(game.field.shore(z),z))
			brush.draw_polyline(water,Color("#f9e5b1"),13.,true)
			water.append(map_to(-518,675))
			water.append(map_to(-518,-675))
			brush.draw_colored_polygon(water,Color("#28627d") if small else Color("#70a9ac"))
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
			brush.draw_polyline(ice,Color("#377896") if small else Color("#859da1"),21.,true)
			brush.draw_polyline(ice,Color("#427b8f") if small else Color("#b3cace"),18.,true)
			brush.draw_polyline(rail,Color("#74695e"),2.,true)
			for j in range(0,rail.size(),3):
				brush.draw_line(rail[j]+Vector2(-3,0),rail[j]+Vector2(3,0),Color("#655c51"),1.7)
		for p in game.field.tree_points:
			if absf(p.x)<493 and absf(p.y)<644:brush.draw_circle(map_to(p.x,p.y),5.3 if small else 4.,vegetation)
		for b in game.field.houses:
			if game.field.structures.fallen_at(b.x,b.y):continue
			var span=Vector2(b.z,b.w)*map_scale
			brush.draw_rect(Rect2(map_to(b.x,b.y)-span*.5,span),house)
		for lane in game.field.lanes():
			var road=PackedVector2Array()
			for v in lane:road.append(map_to(v.x,v.y))
			brush.draw_polyline(road,Color("#243637") if small else Color("#887459"),7.4 if small else 5.5,true)
			brush.draw_polyline(road,Color("#b9aa8b") if small else Color("#f5edda"),4.2 if small else 3.7,true)
		origin=temp
		return
	for j in range(-5,6):
		var p=map_to(j*25,0)
		brush.draw_line(Vector2(p.x,0),Vector2(p.x,750),grid_ink)
	for j in range(-8,9):
		var p=map_to(0,j*25)
		brush.draw_line(Vector2(0,p.y),Vector2(574,p.y),grid_ink)
	for p in game.field.tree_points:
		if absf(p.x)<151. and absf(p.y)<199.:
			brush.draw_circle(map_to(p.x,p.y),7.,vegetation)
	for b in game.field.houses:
		if game.field.structures.fallen_at(b.x,b.y):continue
		if absf(b.y)<199.:
			var size1=Vector2(b.z,b.w)*map_scale
			brush.draw_rect(Rect2(map_to(b.x,b.y)-size1*.5,size1),house)
	for j in [10.,5.]:
		var color=Color("#816e53") if j>6 else Color("#ece3ce")
		if small:color=Color("#263738") if j>6 else Color("#c5b999")
		var road=PackedVector2Array()
		for z in range(-204,205,3):road.append(map_to(game.field.road(z),z))
		brush.draw_polyline(road,color,j,true)
		brush.draw_line(map_to(-155,-58.5),map_to(155,-35.5),color,j*.75,true)
		brush.draw_line(map_to(-155,92.2),map_to(155,17.8),color,j*.75,true)
	origin=temp

# Separate north-up projection. The static terrain drawing is shared with
# Tab but the crop, markers and pointer transform are entirely independent.
var mini_zoom=1
const MAP_ALLY=Color("#81eee0")
const MAP_CONTACT=Color("#ff5e48")
const MAP_SELF=Color("#ffdc81")

func mini_frame()->Rect2:
	var w=158. if game.defense else 192.
	var y=127. if game.defense else (78. if friendly_fire_on() else 32.)
	return Rect2(36.,y,w,roundf(w*750./574.))

func mini_source()->Rect2:
	var extent=Vector2(cartography.size)
	var size1=extent/float(mini_zoom)
	var at=extent*.5+Vector2(game.hero.position.x,game.hero.position.z)*map_scale
	return Rect2((at-size1*.5).clamp(Vector2.ZERO,extent-size1),size1)

func mini_point(p:Vector3,frame:Rect2,crop:Rect2)->Vector2:
	var texel=Vector2(cartography.size)*.5+Vector2(p.x,p.z)*map_scale
	return frame.position+(texel-crop.position)*frame.size/crop.size

func edge_distance(r:Rect2,p:Vector2,d:Vector2)->float:
	var len1=9999.
	if absf(d.x)>.00001:len1=minf(len1,((r.end.x if d.x>0. else r.position.x)-p.x)/d.x)
	if absf(d.y)>.00001:len1=minf(len1,((r.end.y if d.y>0. else r.position.y)-p.y)/d.y)
	return maxf(0.,len1)

func mini_contact(u)->bool:
	return u!=game.hero and u.alive and (not u.enemy or u.spotted>0.)

func minimap():
	var h=game.hero
	var frame=mini_frame()
	var crop=mini_source()
	var bounds=frame.grow(-5.)
	var here=mini_point(h.position,frame,crop)
	var k=map_scale*frame.size.x/crop.size.x
	var forward=Vector2.UP.rotated(-game.aim_yaw)
	var fov=deg_to_rad(clampf(game.camera.fov,12.,72.)*.5)
	var cone=PackedVector2Array([here])
	var band=PackedVector2Array()
	var radius=h.effective_scout()*k
	draw_rect(frame.grow(4.),Color(DEEP,.93))
	draw_texture_rect_region(inset.get_texture(),frame,crop)
	draw_rect(frame,Color("#08191c",.06))
	# Clip the sight sector and range circle to the minimap edge.
	for i in 21:
		var d=forward.rotated(fov*(i*.1-1.))
		cone.append(here+d*minf(radius,edge_distance(frame,here,d)))
	draw_colored_polygon(cone,Color(MAP_SELF,.22))
	draw_line(here,cone[1],Color(MAP_SELF,.67),1.,true)
	draw_line(here,cone[-1],Color(MAP_SELF,.67),1.,true)
	for i in 97:
		var q=here+Vector2.UP.rotated(TAU*i/96.)*radius
		if frame.has_point(q):band.append(q)
		if not frame.has_point(q) or i==96:
			if band.size()>1:draw_polyline(band,Color(PAPER,.48),1.3,true)
			band.clear()
	draw_rect(frame,Color(PAPER,.41),false,1.)
	var north=frame.position+Vector2(13,22)
	text_at("N",north.x,north.y,17,PAPER,mono,1,4)
	var length=100 if game.valley_loaded else 25
	if mini_zoom>1:length=int(length/2.) if game.valley_loaded else 10
	var x=frame.position.x
	var y=frame.end.y
	panel(x-4,y+3,frame.size.x+8,25,Color(DEEP,.88))
	line(x+6,y+16,x+6+length*k,y+16,CYAN,2.)
	for t in [x+6,x+6+length*k]:line(t,y+12,t,y+20,CYAN,1.5)
	text_at("%d m"%length,x+14+length*k,y+21,14,PAPER,mono)
	text_at("−  %d×  +"%mini_zoom,frame.end.x-4,y+21,15,CYAN,mono,2)
	var end=here+forward*minf(edge_distance(frame,here,forward),43.)
	draw_line(here,end,MAP_SELF,1.4,true)
	var groups=[[],[]]
	for u in game.units:
		if mini_contact(u):groups[int(u.enemy)].append(u)
	for group in groups:
		for u in group:
			var mark=mini_point(u.last_seen if u.enemy else u.position,frame,crop)
			if not frame.has_point(mark):continue
			mark=mark.clamp(bounds.position,bounds.end)
			if u.enemy:
				# The red arc counts down only after the last observer loses sight.
				draw_set_transform(mark,PI*.25)
				draw_rect(Rect2(-5.,-5.,10.,10.),DEEP)
				draw_rect(Rect2(-3.85,-3.85,7.7,7.7),MAP_CONTACT)
				draw_set_transform(Vector2.ZERO)
				if not u.observed:
					draw_arc(mark,8.4,-PI*.5,-PI*.5+TAU*u.spot_left/game.scouting.HOLD_SECONDS,28,Color("#ffb08d"),2.,true)
				else:draw_circle(mark,1.45,PAPER,true,-1.,true)
			else:
				draw_rect(Rect2(mark-Vector2(4.2,4.2),Vector2(8.4,8.4)),DEEP)
				draw_rect(Rect2(mark-Vector2(3,3),Vector2(6,6)),MAP_ALLY)
	draw_set_transform(here,-h.yaw)
	var pts=PackedVector2Array([Vector2(0,-6.),Vector2(5.5,5.5),Vector2(0,3.),Vector2(-5.5,5.5),Vector2(0,-6.)])
	draw_polyline(pts,DEEP,3.2,true)
	pts.resize(4)
	draw_colored_polygon(pts,MAP_SELF)
	draw_set_transform(Vector2.ZERO)

func battle():
	var hero=game.hero
	if game.hide_ui and not game.show_map and hero.alive:return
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
	if not quiet:compass()
	order()
	status()
	contacts()
	if not game.show_map:minimap()
	if not game.scanning:crosshair()
	else:text_at("自由观察    /    松开中键回正",C.x,114,19,GOLD,BOLD,1,5)
	if game.zoom>0:glass_data()
	quickbar(hero)
	if hero.fixed and not game.scanning:traverse(false)
	if game.under_fire>0.:
		var a=game.aim_yaw-game.hit_dir-PI*.5
		draw_arc(C,126.,a-.37,a+.37,25,Color(RUST,minf(1.,game.under_fire)),7.,true)
	var channel=game.sound.crew
	if channel.subtitles and channel.caption!="" and not game.tray:
		var row=H-161 if game.radio_time<=0. else H-208
		if game.service>0. and game.radio_time>0.:row-=50.
		var a=minf(1.,channel.caption_time*5.)
		var accent=RUST if channel.priority>=8 else MAP_ALLY
		var left_width=game.hangar.face_b.get_string_size(channel.role,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+42.
		var width=left_width+game.hangar.face.get_string_size(channel.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+38.
		var start=C.x-width*.5
		panel(start,row,width,39,Color(DEEP,.89*a))
		panel(start,row,3,39,Color(accent,a))
		for i in 4:
			var mag=3.+absf(sin(game.time*14.+i*1.9))*6.
			line(start+13+i*4,row+19-mag,start+13+i*4,row+19+mag,Color(accent,a),2.)
		text_at(channel.role,start+34,row+26,17,Color(accent,a),game.hangar.face_b)
		line(start+left_width+4,row+10,start+left_width+4,row+29,Color(PAPER,.33*a))
		text_at(channel.caption,start+left_width+17,row+27,19,Color(PAPER,a),game.hangar.face)
	if game.radio_time>0:
		var alpha=minf(1.,game.radio_time*1.8)
		var s=game.radio
		var w=REG.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
		panel(C.x-w*.5-57,H-161,w+94,40,Color(DEEP,.78*alpha))
		for i in 5:
			var y=3+absf(sin(game.time*10.+i*2.))*7.
			line(C.x-w*.5-41+i*5,H-141-y,C.x-w*.5-41+i*5,H-141+y,Color(GOLD,alpha),2.)
		text_at(s,C.x+11,H-133,19,Color(PAPER,alpha),REG,1)
	if game.detail_reports():
		if game.report_timer>0.:hit_card()
		elif game.flight.remaining>0.:
			var t=minf(1.,game.flight.remaining*3.3)
			var x=W-344
			var y=C.y+126 if game.zoom>0 else C.y+53
			panel(x,y,308,46,Color(DEEP,.73*t))
			panel(x,y,3,46,Color(DULL,.87*t))
			text_at(game.flight.notice,x+16,y+30,18,Color(PAPER,t),BOLD)
	if hero.danger_left>0. and not game.show_map:alarm(hero)
	if game.feedback_time>0.:
		var clr=[PAPER,GOLD,RUST][game.severity]
		if game.impact_fraction>=-1.:
			var size1=18 if quiet else 20
			var w=ceilf(BOLD.get_string_size(game.feedback,HORIZONTAL_ALIGNMENT_LEFT,-1,size1).x)+44.
			var x=C.x-w*.5
			var y=C.y-147.
			var opacity=clampf(game.feedback_time*4.,0.,1.)
			panel(x,y,w,44,Color(DEEP,.88*opacity))
			panel(x,y,3.,44,Color(GOLD,opacity))
			if game.impact_fraction>0.:
				panel(x,y+44,w,3,Color(DEEP,.64*opacity))
				panel(x,y+44,w*game.impact_fraction,3,Color(GOLD,opacity))
			text_at(game.feedback,C.x,y+29,size1,Color(clr,opacity),BOLD,1)
		else:text_at(game.feedback,C.x,C.y+105,19 if quiet else 22,clr,BOLD,1,6)
	if game.service>0:
		text_at("抢修中   %.1f s"%(6.-game.service),C.x,H-197,19,GOLD,BOLD,1,5)
		panel(C.x-94,H-181,188,5,shield)
		panel(C.x-94,H-181,188*game.service/6.,5,GOLD)
	if game.net and game.net.active and game.zoom==0:
		text_at("N   在线玩家       5   选点       TAB   地图       Esc   菜单",C.x,H-40,17,PAPER,REG,1,4)
	elif game.large and game.zoom==0:
		text_at("1 跟随    2 驻守    3 推进    4 集火    5 选点    6 补给    7 自主    TAB 地图" if game.skirmish else "1 跟随    2 驻守    3 推进    4 集火    5 选点    6 增援    7 留守    TAB 地图",C.x,H-40,17,PAPER,REG,1,4)
	elif game.time<20 and game.zoom==0:
		text_at("W A S D   驾驶       右键   放大       左键   开火       F1   操作手册",C.x,H-41,17,PAPER,REG,1,4)
	elif game.zoom==0:
		text_at("按住 TAB 查看地图    /    C 回正视角",C.x,H-38,16,DULL,REG,1,4)
	if game.show_map:
		tactical_map()
		if hero.danger_left>0.:alarm(hero)
	if game.tray:inventory()

func alarm(u):
	var x=C.x-183.
	var y=114.
	var pulse=.8+.15*cos(game.time*11.)
	panel(x,y,366,81,Color(DEEP,.89))
	panel(x,y,4,81,Color(RUST,pulse))
	text_at("弹药架濒爆    /    X 修复",x+19,y+31,21,RUST,BOLD)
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
	var y=C.y+139. if game.zoom>0 else C.y+79.
	var tall=stamp.effect!=""
	var span=110 if tall else 85
	panel(x-12,y-30,308,span,Color(DEEP,.86*alpha))
	panel(x-12,y-30,3,span,Color(col,alpha))
	var accent=game.flight.grade_timer/.32
	if accent>0.:panel(x-9,y-30,305*accent,2,Color(col,accent))
	var nameplate=game.Contact.OUTCOME[stamp.grade]+"  /  "+game.zone_label(stamp.zone,stamp.facing,stamp.type)
	if stamp.has("chance"):nameplate+="  %d%%"%stamp.chance
	text_at(nameplate,x+4,y,19,Color(col,alpha),BOLD)
	text_at(Fleet.CODE[stamp.type]+"   "+str(stamp.distance)+" m",x+4,y+30,16,Color(PAPER,alpha),REG)
	if stamp.loss>0:text_at("−%d"%stamp.loss,x+219,y+30,17,Color(GOLD,alpha),BOLD,2)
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
	text_at(timer_label(game.time),W-39,57,26,PAPER,mono,2,4)
	text_at("老兵   /   32" if game.hard else "标准   /   32",W-40,86,16,DULL,REG,2,3)

func hull_dial(u,fraction,health_color):
	var b=Vector2(102,H-150)
	draw_circle(b,56,Color(DEEP,.58),true,-1.,true)
	draw_arc(b,52.,PI*.7,PI*2.3,66,Color(PAPER,.26),4.,true)
	draw_arc(b,52.,PI*.7,PI*.7+PI*1.6*fraction,66,health_color,4.,true)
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
		labels.append("车辆停驶" if u.grip_scale()==0. else "车速−%d%%"%roundi(100.*(1.-u.grip_scale()))+drift)
	return (" / " if compact else "   /   ").join(labels)

func vehicle_status(u):
	var compact=game.zoom>0
	var x=52. if compact else 171.
	var right=x+273.
	var w=right+16.-36.
	var fraction=hull_fraction(u)
	var health_color=RUST if fraction<.38 else (GOLD if fraction<.70 else Color('#9ce8cc'))
	panel(36,H-223,w,195,Color(DEEP,.79))
	if compact:
		panel(x,H-186,273,3,Color(PAPER,.24))
		panel(x,H-186,273*fraction,3,health_color)
	else:
		hull_dial(u,fraction,health_color)
		panel(x,H-187,273,5,Color(PAPER,.28))
		panel(x,H-187,273*fraction,5,health_color)
	text_at(Fleet.CODE[u.profile],x,H-195,16 if Fleet.CODE[u.profile].length()>13 else 18,PAPER,BOLD)
	text_at(hull_points(u)+" HP",right,H-195,17,health_color,mono,2)
	for i in 4:
		var y=H-161+i*27
		var part="车体装填" if i==0 else ("战斗室" if i==1 and u.fixed else game.ZONE_NAMES[i])
		var stage=u.wear[i]
		var color=PART_TINT[stage]
		var cap=u.part_cap(i)
		var points=u.part_hp[i]
		var label="%.1f s"%maxf(.1,u.recover_left[i]) if stage==3 else "%d/%d"%[ceili(points),cap]
		text_at(part,x,y,16,PAPER if stage==0 else color,BOLD)
		panel(x+76,y-10,70,7,Color(color,.26))
		if points>0.:panel(x+76,y-10,maxf(1.,70.*clampf(points/cap,0.,1.)),7,color)
		text_at("断裂" if i>1 and stage==3 else PART_STATE[stage],x+158,y,16,color,BOLD)
		text_at(label,right,y,17,color if stage>0 else DULL,mono,2)
	line(x,H-68,right,H-68)
	var hint="长按 R   抢修  %d"%game.supply
	if u.danger_left>0.:hint="长按 F   紧急处置"
	elif game.supply<=0:hint="抢修物资已耗尽"
	elif game.under_fire>0. and (u.hp<u.max_hp or u.damage!=""):hint="抢修等待   %.1f s"%game.under_fire
	text_at(hint,x,H-42,16,GOLD if u.damage!="" or u.danger_left>0. else DULL,REG)
	if compact:text_at("%d km/h"%roundi(u.speed*3.6),right,H-42,16,DULL,mono,2)
	if u.damage!="":
		var tint=PART_TINT[u.wear.max()]
		panel(36,H-258,w,34,Color(DEEP,.87))
		panel(36,H-258,3,34,tint)
		text_at(damage_note(u,compact),36+w*.5,H-235,16,tint,BOLD,1)

func reload_progress(u):
	return 1.-clampf(u.cooldown/maxf(.1,game.max_reload),0.,1.)

func round_display(x,y):
	var he=game.round_kind==game.RoundKind.HE
	var tone=Color("#ffa36f") if he else CYAN
	panel(x,y,244,39,Color(DEEP,.90))
	panel(x,y,4,39,tone)
	var standard=game.hero.sheet.standard
	text_at("HE   高爆弹" if he else standard+("   破甲弹" if standard=="HEAT" else "   穿甲弹"),x+14,y+26,18,tone,game.hangar.face_b)
	panel(x+150,y+8,25,23,Color(PAPER,.15))
	text_at("B",x+162,y+26,17,PAPER,BOLD,1)
	text_at("切换",x+186,y+26,17,PAPER,REG)

func status():
	var u=game.hero
	vehicle_status(u)
	var x=W-46
	round_display(x-244,H-199)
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

func screen(p):
	return game.camera.unproject_position(p)

func optic_radius():
	# Keep room for the two instrument columns with canvas_items / expand.
	return minf(size.y*.475,size.x*.5-360.)

func contacts():
	var used:Array[Rect2]=[mini_frame().grow_individual(6,6,6,31)]
	var queue=game.units.duplicate()
	if game.seen_vehicle in queue:
		queue.erase(game.seen_vehicle)
		queue.push_front(game.seen_vehicle)
	for u in queue:
		if u==game.hero or not u.alive or (u.enemy and u.spotted<=0.):continue
		var p=u.position+Vector3.UP*1.64*u.framing
		if game.camera.is_position_behind(p):continue
		var anchor=screen(p)
		if absf(anchor.x-C.x)>C.x or anchor.y>H or anchor.y<0:continue
		if u!=game.seen_vehicle and not game.clear_view(game.camera.position,p,game.hero,u):continue
		var pt=screen(p+Vector3.UP*1.76*u.framing)
		var nick=game.net.label(game.units.find(u)) if game.net and game.net.active else ""
		var label=nick if nick!="" else Fleet.CODE[u.profile]
		var retained=u.enemy and not u.observed
		var width=clampf(ceil(game.hangar.face_b.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)+108.,174.,330.)
		if retained:width+=42.
		pt.y=clampf(minf(anchor.y-46.,pt.y-18.),121.,H-185.)
		pt.x=clampf(pt.x,width*.5+12.,W-width*.5-12.)
		var chosen=Rect2()
		for i in 4:
			var v=pt-Vector2(0,i*42.)
			if game.zoom>0 and v.distance_to(C)>optic_radius()-48.:break
			var box=Rect2(v.x-width*.5,v.y-23,width,35)
			if box.position.y<86. or (box.end.x>W-379 and box.position.y<218.):continue
			if box.end.x<465 and box.end.y>H-297:continue
			var free=true
			for old in used:
				if old.intersects(box):free=false
			if free:
				chosen=box
				break
		if not chosen.has_area():continue
		used.append(chosen)
		var x=chosen.position.x
		var y=chosen.position.y
		var tint=Color("#ff775e") if u.enemy else Color("#83e4d4")
		panel(x,y,width,35,Color(DEEP,.86))
		text_at(label,x+8,y+20,16,PAPER,game.hangar.face_b)
		if retained:text_at("%ds"%ceili(u.spot_left),x+width-98,y+20,15,GOLD,mono,2)
		text_at(hull_points(u),x+width-8,y+20,16,tint,mono,2)
		panel(x+5,y+26,width-10.,5,Color(PAPER,.22))
		panel(x+5,y+26,(width-10.)*hull_fraction(u),5,tint)
		if u==game.priority_target:panel(x-4,y,3,35,GOLD)

const KITS_ART=[
	preload("res://hud/medical.svg"),
	preload("res://hud/repair.svg"),
	preload("res://hud/fire.svg")
]

func kit_icon(c,index:int,center:Vector2,side:float):
	var remaining:float=c.timers[index]
	var tint=Color.WHITE if remaining<=0. else Color(.44,.47,.51,.58)
	draw_texture_rect(KITS_ART[index],Rect2(center-Vector2.ONE*(side*.5),Vector2.ONE*side),false,tint)
	if remaining>0.:
		draw_circle(center,side*.5,Color(DEEP,.54),true,-1.,true)
		draw_arc(center,side*.52,0.,TAU,56,Color(DULL,.25),2.,true)
		draw_arc(center,side*.52,-PI*.5,TAU*(1.-remaining/c.DELAY[index])-PI*.5,56,GOLD,2.8,true)
		text_at(str(ceili(remaining)),center.x,center.y+7,20,PAPER,mono,1,3)

func kit_key(x,y,k,tone):
	panel(x,y,24,25,Color(tone,.10))
	draw_rect(Rect2(x,y,24,25),Color(tone,.54),false,1.)
	text_at(k,x+12,y+19,18,tone,mono,1)

func slot_rect(i:int)->Rect2:
	if i<2:return Rect2(C.x-348+i*354,C.y-95,342,110)
	return Rect2(C.x-348+(i-2)*236,C.y+36,224,101)

func kit_pick(p:Vector2)->int:
	for i in 5:
		if slot_rect(i).has_point(p):return i
	return -1

func inventory():
	var u=game.hero
	var c=u.condition
	var hover_slot=kit_pick(get_local_mouse_position())
	var x=C.x-375
	var y=C.y-190
	panel(0,0,W,H,Color(DEEP,.49))
	panel(x,y,750,383,Color("#0b171b",.98))
	line(x,y,x+750,y,Color(GOLD,.88),2.)
	text_at("弹药与补给",x+28,y+46,27,PAPER,game.hangar.face_b)
	text_at("库存  %02d    /    两种弹药共用"%game.ammo,x+722,y+43,17,GOLD,game.hangar.face,2)
	text_at("%s    ·    百米散布 %.3f m    ·    瞄准 %.2f s    ·    侦察 %d m"%[Fleet.CODE[u.profile],u.sheet.spread,u.aim_seconds(),roundi(u.effective_scout())],x+29,y+76,17,DULL,game.hangar.face)
	for i in 5:
		var box=slot_rect(i)
		var bx=box.position.x
		var by=box.position.y
		var lit=hover_slot==i
		var chosen=i==game.round_kind
		var tint=GOLD if lit else (CYAN if chosen else DULL)
		draw_rect(box,Color(tint,.18 if lit or chosen else .073))
		draw_rect(box,Color(tint,.92 if lit or chosen else .21),false,2. if chosen else 1.)
		if i<2:
			var stats=u.sheet.ap if i==0 else u.sheet.he
			var kind="穿甲弹" if i==0 else "高爆弹"
			if i==0 and u.sheet.standard=="HEAT":kind="破甲弹"
			text_at((u.sheet.standard if i==0 else "HE")+"   "+kind,bx+18,by+34,22,tint if chosen else PAPER,game.hangar.face_b)
			text_at("已选" if chosen else "选择",bx+323,by+32,17,tint,game.hangar.face_b,2)
			text_at("穿深  %d mm      伤害  %d HP"%stats,bx+19,by+66,18,PAPER,game.hangar.face)
			text_at("直接命中" if i==0 else "直接命中与范围伤害",bx+19,by+94,16,DULL,game.hangar.face)
		else:
			var k=i-2
			var valid=c.needed(u,k)
			var cd=c.timers[k]
			var tag="冷却中" if cd>0. else ("点击使用" if valid else "无需使用")
			var accent=GOLD if cd<=0. and valid else (DULL if cd>0. else CYAN)
			if valid and cd<=0.:
				panel(bx+2,by+1,box.size.x-4,box.size.y-2,Color(GOLD,.06))
				panel(bx,by,box.size.x,3,GOLD)
			kit_icon(c,k,Vector2(bx+37.,by+50.),54.)
			kit_key(bx+75,by+12,c.KEYS[k],accent)
			text_at(tag,bx+110,by+31,17,accent,game.hangar.face_b)
			text_at(c.EFFECT[k],bx+75,by+60,16,PAPER,game.hangar.face)
			text_at(("剩余 %.1f s"%cd) if cd>0. else "冷却 %d s"%c.DELAY[k],bx+75,by+85,15,DULL,game.hangar.face)
	var help="点击选择    ·    B 快速换弹    ·    E 或 Esc 收起"
	if hover_slot>=2:
		var index=hover_slot-2
		help=c.KITS[index]+"    /    "+c.EFFECT[index]
	text_at(help,x+29,y+364,17,DULL,game.hangar.face)
	text_at("战斗继续",x+721,y+364,16,RUST,game.hangar.face_b,2)

func quickbar(u):
	var c=u.condition
	var y=H-116
	var x=C.x-216
	panel(x,y,432,56,Color(DEEP,.92))
	panel(x,y,3,56,GOLD)
	kit_key(x+14,y+16,"E",GOLD)
	text_at("弹药与补给",x+48,y+34,17,GOLD,game.hangar.face_b)
	for i in 3:
		var bx=x+144+i*96
		var usable=c.timers[i]<=0. and c.needed(u,i)
		if usable:
			panel(bx,y,96,56,Color(GOLD,.155))
			panel(bx+2,y,92,3,GOLD)
		line(bx,y+8,bx,y+48,Color(PAPER,.23))
		kit_key(bx+9,y+16,c.KEYS[i],GOLD if usable else DULL)
		kit_icon(c,i,Vector2(bx+62,y+28),42.)
	var state="草丛隐蔽" if u.concealed else "无遮挡"
	if u.revealed:
		state+="  ·  已暴露" if u.observed else ("  ·  暴露 %d s"%ceili(u.spot_left))
	var tone=RUST if u.revealed else (Color("#9ae1ad") if u.concealed else CYAN)
	var lx=36.
	var ly=H-(331 if u.damage!="" else 292)
	var w=305. if game.zoom>0 else 424.
	if c.injured!=0 or c.rack or c.fire>0.:
		var tags=[]
		if c.fire>0.:tags.append("油箱起火 %.1f s"%c.fire)
		if c.rack:tags.append("弹药架受损")
		for j in 4:
			if c.injured_at(j):tags.append(c.CREW[j]+"受伤")
		for j in range(0,tags.size(),2):
			panel(lx,ly+28,w,31,Color(DEEP,.92))
			panel(lx,ly+28,3,31,RUST)
			text_at("   /   ".join(tags.slice(j,j+2)),lx+15,ly+50,16,Color("#ff9375"),game.hangar.face_b)
			ly-=32
	panel(lx,ly+28,w,34,Color(DEEP,.84))
	text_at("侦察 %d m"%roundi(u.effective_scout()),lx+16,ly+51,16,CYAN,game.hangar.face_b)
	text_at(state,lx+w-16,ly+51,16,tone,game.hangar.face_b,2)

func aim_tint()->Color:
	if game.zoom==0 or game.prediction.is_empty():return PAPER
	return Color("#fa262d").lerp(Color("#ffdfcc"),game.prediction.chance*.01)

func sight_rectangle()->Rect2:
	return Rect2(C.x+optic_radius()+38.,C.y-34.,246,44)

func glass_data():
	var u=game.hero
	var x=C.x-optic_radius()-44
	var y=C.y-112
	text_at("×3" if game.zoom==1 else "×7",x,y,38,PAPER,DISPLAY,2)
	text_at("距离    %03d m"%mini(415,roundi(game.aim_range)),x,y+39,18,CYAN,game.hangar.face_b,2)
	var info="已瞄准" if u.focus>.999 else "瞄准中   %d%%"%int(u.focus*100.)
	text_at(info,x,y+73,17,GOLD,game.hangar.face_b,2)
	panel(x-144,y+88,144,4,Color(PAPER,.21))
	panel(x-144,y+88,144*u.focus,4,GOLD)
	var q=game.prediction
	var box=sight_rectangle()
	var rx=box.position.x
	var ry=box.position.y
	var shade=aim_tint()
	if not q.is_empty():
		text_at("%d%%"%q.chance,rx,ry-22,44,shade,DISPLAY)
		text_at("预计击穿",rx+236,ry-29,18,PAPER,game.hangar.face_b,2)
		for i in 12:panel(rx+i*20,ry-13,17,5,Color("#fa262d").lerp(Color("#ffdfcc"),i/11.))
		var meter=rx+237.*q.chance*.01
		line(meter,ry-17,meter,ry-4,PAPER,2.5)
		draw_circle(C,4.,shade)
	var over=game.sight_cursor and box.has_point(get_local_mouse_position())
	draw_rect(box,Color("#2b4142") if over else Color(PAPER,.078))
	text_at("收起参数" if game.sight_info else "瞄准参数",rx+12,ry+29,17,GOLD if game.sight_info else PAPER,game.hangar.face_b)
	text_at("点击" if game.sight_cursor else "Alt + 单击",rx+204,ry+29,15,DULL,game.hangar.face,2)
	text_at("−" if game.sight_info else "+",rx+226,ry+30,22,GOLD,mono,1)
	if not game.sight_info:return
	if not q.is_empty():
		text_at(q.zone+("   ·   估算" if q.estimated else ""),rx,ry+75,18,PAPER,game.hangar.face_b)
		text_at("装甲 %d mm    入射角 %d°"%[q.armor,roundi(q.angle)],rx,ry+104,17,DULL,game.hangar.face)
		text_at("红色越深，击穿率越低",rx,ry+132,16,DULL,game.hangar.face)
	else:text_at("准星移至可见敌车后显示",rx,ry+75,16,DULL,game.hangar.face)
	text_at("百米散布    %.3f m"%u.sheet.spread,x,y+119,16,DULL,game.hangar.face,2)
	text_at("瞄准时间    %.2f s"%u.aim_seconds(),x,y+146,16,DULL,game.hangar.face,2)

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
	pass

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
		var r=clampf(9.+game.hero.aim_spread()*H/(2.*tan(deg_to_rad(game.camera.fov)*.5)),12.,144.)
		if v.distance_to(C)<(optic_radius()-60 if game.zoom>0 else H*.42):
			draw_arc(v,r,0,TAU,52,Color(DEEP,.81),3.85,true)
			var tone=aim_tint() if not game.prediction.is_empty() else (Color(PAPER,.89) if ready else Color(GOLD,.58))
			draw_arc(v,r,0,TAU,64,PART_TINT[3] if locked else tone,3.2 if game.zoom>0 else 1.8,true)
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

func arena_order():
	var op=game.ops
	if friendly_fire_on():text_at("友军伤害开启",39,56,17,RUST,BOLD,0,4)
	if game.campaign:text_at(op.mission_line(),C.x,107,17,GOLD,BOLD,1,4)
	var x=W-38
	panel(x-326,31,326,110,Color(DEEP,.66))
	var own_label="我方" if game.net and game.net.garage_mode else Fleet.SIDES[game.own_side]
	var enemy_label="对方" if game.net and game.net.garage_mode else Fleet.SIDES[game.enemy_side]
	if game.campaign:
		text_at(own_label,x-307,64,20,CYAN,BOLD)
		text_at("%02d   /   %02d"%op.score,x-163,65,24,PAPER,mono,1)
		text_at(enemy_label,x-17,64,20,RUST,BOLD,2)
	else:
		# Two fixed number columns leave the center mark and nation names in
		# place when a signed score gains a digit.
		var ours=str(op.score[0])
		var theirs=str(op.score[1])
		var digits=maxi(ours.length(),theirs.length())
		var fs=25 if digits<=4 else 21 if digits==5 else 18 if digits==6 else 16
		text_at(own_label,x-307,63,17,CYAN,BOLD)
		text_at(ours,x-177,64,fs,PAPER,mono,2)
		text_at("/",x-163,64,20,DULL,mono,1)
		text_at(theirs,x-149,64,fs,PAPER,mono)
		text_at(enemy_label,x-17,63,17,RUST,BOLD,2)
		text_at("积分" if op.points_mode else "击毁",x-180,114,16,CYAN,BOLD,1)
	line(x-307,78,x-18,78)
	text_at(timer_label(ceili(op.remaining)),x-307,119,30,GOLD,mono)
	text_at("个人击毁  %d"%game.kills,x-17,115,17,PAPER,BOLD,2)
	if game.net and game.net.active:
		panel(x-326,142,326,37,Color(DEEP,.66))
		text_at(game.net.nickname,x-307,167,17,PAPER,BOLD)
		text_at("N   在线  %d"%game.net.members.size(),x-17,167,17,CYAN,BOLD,2)
		return
	if game.net and game.net.garage_mode:
		panel(x-326,181,326,34,Color(DEEP,.66))
		text_at(game.net.nickname,x-307,205,17,PAPER,BOLD)
		text_at("单人试驾",x-17,205,17,CYAN,BOLD,2)
	var supply="机动补给  %d"%op.reinforcements
	if op.support_eta>0:supply="补给  %d s"%ceili(op.support_eta)
	panel(x-326,142,326,37,Color(DEEP,.57))
	text_at("自主行动" if not op.assisted else op.ORDERS.get(op.order,"行动中"),x-307,167,17,DULL)
	text_at(supply,x-17,167,17,DULL,REG,2)
	if op.supply_site>=0 and game.hero.alive and op.supply_time>0. and game.service<=0.:
		text_at(op.LETTERS[op.supply_site]+"    据点补给    %.1f s"%maxf(0.,4.-op.supply_time),C.x,H-192,17,CYAN,BOLD,1,4)
		panel(C.x-95,H-178,190,4,Color(DEEP,.79))
		panel(C.x-95,H-178,190.*op.supply_time/4.,4,CYAN)

func large_order():
	if game.skirmish:
		arena_order()
		return
	var op=game.ops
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
		if i==op.selected:map_face.draw_arc(at,30.,0,TAU,44,MAP_INK,2.,true)
		panel(at.x-56,at.y-57,112,25,Color(MAP_BG,.92))
		text_at(op.LETTERS[i]+"  "+op.NAMES[i],at.x,at.y-38,17,stroke,BOLD,1)
	target_canvas=self

func big_map():
	var op=game.ops
	origin=C+Vector2(-228,0)
	# Three bits per site encode its tint. Vehicle markers, orders, score and
	# capture bars still update independently every frame on the parent.
	var key=op.selected+1
	for i in 4:
		key=(key<<3)|int(op.owned[i])|(int(game.skirmish and op.owner[i]==0)<<1)|(int(not op.available(i))<<2)
	if key!=map_key:
		map_key=key
		map_face.queue_redraw()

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
		var home=op._north if game.net and game.net.active and game.net.team==1 else op.BASE
		var start=map_to(home.x,home.y)
		draw_circle(start,8.,MAP_BLUE)
		text_at("出发地",start.x+15,start.y+5,16,MAP_BLUE,BOLD)
		var dy=0. if game.campaign else C.y-450.
		var own_label="我方" if game.net and game.net.garage_mode else Fleet.SIDES[game.own_side]
		var enemy_label="对方" if game.net and game.net.garage_mode else Fleet.SIDES[game.enemy_side]
		text_at(game.MAPS[game.arena],x,138+dy,43,PAPER,BOLD)
		if game.campaign:
			text_at("%s   %d    /    %d   %s       %s"%[own_label,op.score[0],op.score[1],enemy_label,timer_label(ceili(op.remaining))],x,184,22,GOLD,BOLD)
		else:
			text_at(own_label,x,183+dy,19,CYAN,BOLD)
			text_at(str(op.score[0]),x+160,184+dy,22,PAPER,mono,2)
			text_at("/",x+176,184+dy,20,DULL,mono,1)
			text_at(str(op.score[1]),x+192,184+dy,22,PAPER,mono)
			text_at(enemy_label,x+350,183+dy,19,RUST,BOLD,2)
			text_at(timer_label(ceili(op.remaining)),x+475,184+dy,24,GOLD,mono,2)
		line(x,209+dy,x+475,209+dy)
		for j in 4:
			var py=254+j*47+dy
			var tone=CYAN if op.owner[j]>0 else (RUST if op.owner[j]<0 else DULL)
			text_at(op.LETTERS[j]+"    "+op.NAMES[j],x,py,21,GOLD if j==op.selected else PAPER,BOLD)
			panel(x+180,py-10,132,4,hair)
			panel(x+180,py-10,132*absf(op.control[j])/8.,4,CYAN if op.control[j]>0 else RUST)
			text_at("争夺中" if op.contested[j] else ["中立","我方补给","对方控制"][op.owner[j]],x+470,py,19,tone,REG,2)
		line(x,432+dy,x+475,432+dy)
		if game.campaign:
			text_at(op.mission_line(),x,478,20,GOLD,BOLD)
			text_at(game.briefing().goal,x,514,17,PAPER)
		else:
			text_at(POINTS_RULE+"    /    击毁加车价" if op.points_mode else KILLS_RULE+"    /    击毁敌车多者胜",x,468+dy,20,GOLD,BOLD)
			text_at(SITE_RULE if op.points_mode else "据点可补给和复活，占领不计分。",x,497+dy,17,PAPER)
			if friendly_fire_on():text_at("友军伤害开启    /    "+fire_rule(op.points_mode),x,526+dy,17,RUST,BOLD)
		text_at("开局选出发位置，阵亡按 0–5 选复活点。",x,558+dy,18,DULL)
		if game.net and game.net.active:
			text_at("联机对局继续计时，松开地图键返回。",x,612+dy,19,PAPER)
			text_at("5   切换据点      N   在线玩家",x,662+dy,19,GOLD)
			return
		text_at("左键点据点下令推进，右键派车驻守。",x,599+dy,18,PAPER)
		text_at("1 跟随    2 驻守    3 推进    4 集火",x,645+dy,18,GOLD)
		text_at("5 换目标    6 补给    7 自主行动",x,683+dy,18,GOLD)
		if game.arena_loaded>=4:
			text_at(["棕色块是岩脊，北部铁路沿线可通行","蓝色海域为边界，西岸沙滩可通行","深绿线是树篱，留白处可通行"][game.arena_loaded-4],x,726+dy,18,DULL)
		text_at("松开地图键返回   /   "+("战斗继续" if game.hard else "战斗暂停"),x,768+dy,18,PAPER)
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
