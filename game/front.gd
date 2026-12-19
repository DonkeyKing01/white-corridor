extends Control

const Fleet=preload("res://fleet.gd")
const PAPER=Color("#f0ede1")
const DULL=Color("#bec5c2")
const GOLD=Color("#efba60")
const RUST=Color("#f4815d")
const CYAN=Color("#a8cbd2")
const INK=Color("#101718")
const DEEP=Color("#070f12")
const PART_STATE=["正常","轻伤","重伤","失效"]
const PART_TINT=[CYAN,GOLD,RUST,Color("#ff6269")]
const POINTS_RULE="战力积分＋据点控制"
const KILLS_RULE="纯击毁数"
const SITE_RULE="每方每点首占 +25，稳控每 10 秒 +5，争夺时暂停。"
const REG=preload("res://fonts/FieldBook.res")
const BOLD=preload("res://fonts/FieldBold.res")
const DISPLAY=preload("res://fonts/Anton-Regular.res")
var mono=SystemFont.new()
var game
var rects=[]
var friends_button=Rect2()
var garage_button=Rect2()
var W:float
var H:float
var C:Vector2
var left:float
var minus_x=0.
var option_centers=PackedFloat32Array()
var fades={}
var hair=Color(PAPER,.29)
var shield=Color(DEEP,.80)
var game_version=ProjectSettings.get_setting("application/config/version")

# The tactical map draws shared labels and panels on its own retained canvas.
var target_canvas:CanvasItem=self

func _ready():
	mono.font_names=PackedStringArray(["Consolas","Cascadia Mono","Courier New"])
	mouse_filter=MOUSE_FILTER_IGNORE
	for id in ["left","down","up"]:
		var tex=GradientTexture2D.new()
		tex.width=512 if id=="left" else 1
		tex.height=1 if id=="left" else 128
		var gradient=Gradient.new()
		gradient.offsets=PackedFloat32Array([0.,.25,.51,.76,1.])
		gradient.colors=PackedColorArray([Color(DEEP,.98),Color(DEEP,.88),Color(DEEP,.66),Color(DEEP,.24),Color(DEEP,0)])
		tex.gradient=gradient
		tex.fill_from=Vector2(0,1) if id=="up" else Vector2.ZERO
		tex.fill_to=Vector2.RIGHT if id=="left" else (Vector2.ZERO if id=="up" else Vector2.DOWN)
		fades[id]=tex

func hover(p):
	for i in rects.size():
		if rects[i].has_point(p):return i
	return -1

func on_minus(p):
	var i=hover(p)
	if i>=0 and i<option_centers.size():return p.x<option_centers[i]
	return p.x<minus_x

func text_at(s,x,y,fs=20,color=PAPER,font=REG,align=0,outline=0):
	var pos=Vector2(x,y)
	if align!=0:pos.x-=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x*(.5 if align==1 else 1.)
	pos=pos.round()
	if outline>0:target_canvas.draw_string_outline(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,outline,Color(.015,.024,.026,.73))
	target_canvas.draw_string(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)

func tracked(s,x,y,fs,spread,color=PAPER,font=BOLD):
	var at=x
	for ch in s:
		text_at(ch,at,y,fs,color,font)
		at+=font.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+spread

func panel(x,y,w,h,col):
	target_canvas.draw_rect(Rect2(x,y,w,h),col)

func fade(id,x,y,w,h,a=1.):
	draw_texture_rect(fades[id],Rect2(x,y,w,h),false,Color(1,1,1,a))

func line(x,y,s,t,col=hair,thick=1.):
	draw_line(Vector2(x,y),Vector2(s,t),col,thick,true)

func chevron(p,size1,col):
	var q=Vector2(size1,size1)
	draw_polyline(PackedVector2Array([p-q,p,p+Vector2(-size1,size1)]),col,2.,true)

func star(p,r,col):
	var shape=PackedVector2Array()
	for i in 10:shape.append(p+Vector2.UP.rotated(i*PI/5.)*r*(1. if i%2==0 else .403))
	draw_colored_polygon(shape,col)

func crest(p,s):
	draw_arc(p,21.*s,-1.39,4.5,60,PAPER,1.65*s,true)
	star(p,17.*s,PAPER)
	for i in 3:
		for sign2 in [-1,1]:
			draw_line(p+Vector2((25+i*.6)*sign2,-6+i*6)*s,p+Vector2((42-i*5)*sign2,-6+i*6)*s,GOLD,2.25*s,true)

func timer_label(seconds):
	return "%02d:%02d"%[floori(seconds/60.),floori(seconds)%60]

func hull_fraction(u)->float:
	return clampf(u.hp/u.max_hp,0.,1.)

func hull_points(u)->String:
	return "%d/%d"%[ceili(u.hp),u.max_hp]

func vehicle_stats(id,x,y,w,columns):
	var labels=["整车耐久","单发参考","极速","装填"]
	var cycle=Fleet.CYCLE[id]*(1.06 if game.hard else 1.)
	var values=["%d HP"%Fleet.HP[id],str(roundi(Fleet.BASE_DAMAGE*Fleet.HIT[id])),"%d km/h"%Fleet.SPEED[id],"%.2f s"%cycle]
	var ratios=[float(Fleet.HP[id])/Fleet.HP.max(),Fleet.HIT[id]/Fleet.HIT.max(),float(Fleet.SPEED[id])/Fleet.SPEED.max(),Fleet.CYCLE.min()/cycle]
	var step=(w+22.)/columns
	var width=step-22.
	for j in 4:
		var bx=x+step*(j%columns)
		var by=y+floori(float(j)/columns)*47
		text_at(labels[j],bx,by,16,DULL)
		text_at(values[j],bx+width,by,18,PAPER,mono,2)
		panel(bx,by+9,width,4,Color(PAPER,.21))
		panel(bx,by+9,width*ratios[j],4,CYAN if j%2==0 else GOLD)
	var d=Fleet.DAMAGE_RESPONSE[id]
	var note="单件轻伤   装填耗时 +%d%%   %s −%d%%   车速 −%d%%"%[roundi(100*d[0]),"摆速" if id in Fleet.FIXED else "转速",roundi(100*d[1]),roundi(100*d[2])]
	var row=y+(91 if columns==2 else 44)
	text_at("游戏防护分",x,row,16,CYAN,BOLD)
	var faces=[game.Contact.Face.FRONT,game.Contact.Face.LEFT,game.Contact.Face.REAR]
	for j in 3:
		var score=roundi(100.*Fleet.GUARD[id]*game.Contact.SHIELD[faces[j]])
		var pos=x+(j+1)*(step if columns==4 else 96.)
		text_at(["正面","侧面","背面"][j],pos,row,16,DULL)
		if columns==4:line(pos+43,row-6,pos+width-43,row-6,hair)
		text_at(str(score),pos+(width if columns==4 else 84.),row,18,PAPER,mono,2)
	text_at(note,x,row+28,16,DULL)
	if columns==4:text_at("失效需抢修包    /    停车长按 R 6 秒",x+w,row+28,16,DULL,REG,2)

func header(label,code,offset=0.):
	panel(left,68+offset,33,4,GOLD)
	tracked(code,left+49,77+offset,18,2.6,GOLD,mono)
	tracked(label,left-4,159+offset,54,4.,PAPER,BOLD)

func foot():
	if game.skirmish:
		text_at(("战役模式" if game.campaign else "自由作战")+"    /    "+game.MAPS[game.arena],left,H-39,16,Color(PAPER,.62),REG)
	else:
		text_at("WHITE CORRIDOR",left,H-39,16,Color(PAPER,.62),mono)

func entry(i,x,y,w,h,title,tag="",primary=false):
	var selected=game.cursor==i
	rects.append(Rect2(x,y,w,h))
	var col=GOLD if selected else PAPER
	if primary:
		panel(x,y,w,h,GOLD if selected else Color(PAPER,.91))
		panel(x+5,y+5,2,h-10,Color(INK,.43))
		tracked(title,x+24,y+h*.5+10,25,5.,INK,BOLD)
		text_at(tag,x+w-54,y+h*.5+6,17,Color(INK,.87),mono,2)
		chevron(Vector2(x+w-24,y+h*.5),8,INK)
	else:
		if selected:
			panel(x,y,w,h,Color(PAPER,.115))
			panel(x,y+5,3,h-10,GOLD)
		text_at(title,x+17,y+h*.5+8,21,col,BOLD)
		if tag!="":text_at(tag,x+w-18,y+h*.5+7,18,GOLD if selected else DULL,REG,2)
		else:chevron(Vector2(x+w-23,y+h*.5),5.,col if selected else hair)
		line(x,y+h,x+w,y+h,Color(PAPER,.17))

func _mode_mark(index,p,col):
	if index==0:
		draw_arc(p,15.,0,TAU,40,col,2.,true)
		draw_circle(p,3.,col)
		for axis in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			draw_line(p+axis*10.,p+axis*22.,col,2.,true)
	else:
		draw_line(p+Vector2(-13,-18),p+Vector2(-13,20),col,2.8,true)
		draw_colored_polygon(PackedVector2Array([p+Vector2(-12,-16),p+Vector2(0,-13),p+Vector2(16,-15),
			p+Vector2(10,-5),p+Vector2(15,3),p+Vector2(0,5),p+Vector2(-12,2)]),col)
		draw_line(p+Vector2(-20,20),p+Vector2(-5,20),col,2.5,true)

func _mode_entry(index,x,y,w,label,tag,detail,selection):
	var active=game.cursor==index
	var ink=INK if active else PAPER
	var accent=INK if active else GOLD
	rects.append(Rect2(x,y,w,126))
	panel(x,y,w,126,GOLD if active else Color(DEEP,.80))
	panel(x,y,4,126,INK if active else Color(GOLD,.84))
	if active:panel(x+8,y+7,1,112,Color(INK,.36))
	_mode_mark(index,Vector2(x+43,y+38),accent)
	text_at(label,x+82,y+49,30,ink,BOLD)
	text_at(tag,x+w-49,y+46,18,accent,BOLD,2)
	chevron(Vector2(x+w-24,y+38),7.,accent)
	text_at(detail,x+25,y+81,18,ink,REG)
	text_at(selection,x+25,y+110,17,Color(INK,.89) if active else CYAN,REG)

func garage_link(x,y):
	garage_button=Rect2(x,y,154,51)
	var hover_link=garage_button.has_point(get_local_mouse_position())
	draw_rect(garage_button,PAPER if hover_link else GOLD)
	panel(x+12,y+11,29,29,INK)
	text_at("G",x+27,y+33,20,PAPER,mono,1)
	text_at("车辆库",x+62,y+33,20,INK,BOLD)

func title():
	fade("left",0,0,W*.70,H)
	fade("up",0,H-240,W,240,.85)
	fade("down",0,0,W,136,.36)
	var x=left
	var y=C.y-450.
	var w=447.
	crest(Vector2(x+42,y+76),.97)
	tracked("二战装甲作战",x+105,y+73,21,2.,PAPER,BOLD)
	tracked("1939   /   1945",x+106,y+98,16,1.3,CYAN,mono)
	tracked("白色走廊",x-5,y+204,94,7.,PAPER,BOLD)
	tracked("WHITE CORRIDOR",x,y+272,54,2.6,GOLD,DISPLAY)
	panel(x+1,y+311,36,3,GOLD)
	text_at("九个阵营     /     57 款战车     /     七张地图",x+54,y+320,18,PAPER,REG)
	var names=game.choices()
	var plan=game.free_setup
	var own=clampi(plan.get("own",2),0,Fleet.EXTENDED_SIDES.size()-1)
	var enemy=clampi(plan.get("enemy",1),0,Fleet.EXTENDED_SIDES.size()-1)
	var map_id=clampi(plan.get("map",0),0,game.MAPS.size()-1)
	var versus=Fleet.EXTENDED_SIDES[own]+"  对  "+Fleet.EXTENDED_SIDES[enemy]+"    /    "+game.MAPS[map_id]
	_mode_entry(0,x,y+347,w,names[0],"单人 / 好友联机","单人最多 12 对 12，或与好友组队、对抗",versus)
	var side=game.tour_side
	var done=game.completed(side)
	var index=mini(done,game.Chapters.count(side)-1)
	var next_title=game.Chapters.get_mission(side,index).title
	var tour="上次阵营    "+Fleet.EXTENDED_SIDES[side]+"    /    第 %02d 章    "%[index+1]+next_title
	var progress="已完成  %d / 16"%game.campaign_progress()
	_mode_entry(1,x,y+485,w,names[1],progress,"巡访、接应与防守     /     ★  勋章  %d"%game.medal_count(),tour)
	for i in 4:
		entry(i+2,x,y+626+i*46,w,45,names[i+2],"F1" if i==0 else "")
	text_at("方向键或滚轮选择    /    Enter 确认",x+1,H-39,17,DULL)
	var end=W-left
	garage_link(end-154,y+48)
	text_at(Fleet.NAME[game.hero.profile],end,H-94,25,PAPER,BOLD,2,3)
	text_at("%.1f 吨     /     %d 人"%[Fleet.MASS[game.hero.profile],Fleet.CREW[game.hero.profile]],end,H-65,17,CYAN,REG,2,3)
	text_at(("ECO     /     " if game.stable_video else "")+"版本 "+game_version,end,H-37,16,DULL,REG,2)

func friendly_fire_on():
	return game.skirmish and not game.campaign and game.friendly_fire

func fire_rule(points:bool)->String:
	return "误杀扣除车价" if points else "击毁友车不计分"

func team_panel(x,y,w,side,ids,tint):
	panel(x,y,w,230,Color(DEEP,.88))
	panel(x,y,w,3,tint)
	text_at(Fleet.EXTENDED_SIDES[side]+"    /    "+str(ids.size())+" 辆",x+20,y+38,21,tint,BOLD)
	var cost=Fleet.spent(ids)
	var budget=Fleet.FUNDS[game.budget]
	var unlimited=game.manual_enabled and game.manual_unlimited
	var over=not unlimited and cost>budget
	var price="%d / 不限"%cost if unlimited else "%d / %d"%[cost,budget]
	text_at(price,x+w-18,y+38,18,RUST if over else PAPER,REG if unlimited else mono,2)
	# Only vehicles actually in this roster are listed. Use two columns
	# for mixed platoons so even twelve unique vehicles fit the panel.
	var pool=[]
	for id in ids:
		if id not in pool:pool.append(id)
	if pool.size()>6:
		for j in pool.size():
			var id=pool[j]
			var dy=y+69.+(j%6)*28.
			var x0=x+18.+floori(j/6.)*(w-18.)*.5
			var label=Fleet.CODE[id]
			var size1=clampi(floori(17.*128./maxf(1.,REG.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)),12,17)
			text_at(label,x0,dy,size1,PAPER,REG)
			text_at("×%d"%ids.count(id),x0+152.,dy,16,tint,BOLD,2)
		return
	var spacing=minf(35.,142./maxi(1,pool.size()-1))
	for j in pool.size():
		var id=pool[j]
		var dy=y+69+spacing*j
		var count=ids.count(id)
		text_at(Fleet.CODE[id],x+19,dy,17,PAPER if count>0 else DULL,BOLD if id in [Fleet.MAUS,Fleet.MINI] else mono)
		if id==Fleet.MAUS:text_at("原型车",x+73,dy,15,GOLD,REG)
		if id==Fleet.MINI:text_at("豆坦",x+88,dy,15,DULL,REG)
		text_at(str(Fleet.COST[id]),x+w-94,dy,17,DULL,mono,2)
		text_at("× "+str(count),x+w-17,dy,17,tint if count>0 else DULL,BOLD,2)

# Space shared by the model preview and the two flanking panels.
func preview_slot(story:bool)->Rect2:
	var top:=286.
	var bottom:=size.y-(307. if story else 305.)
	return Rect2(size.x-roundf(size.x*.065)-764.,top,764.,bottom-top)

func deployment():
	var story=game.mode=="chapter"
	var b=game.budget
	var side=game.own_side
	var chapter=game.chapter
	var done=game.completed(side) if story else 0
	var locked=story and chapter>done
	var mission=game.briefing() if story else {}
	var x=left
	var y=H*.5-450.
	var w=427.
	var slot:=preview_slot(story)
	var bx:=slot.position.x
	var pv=game.hero.profile
	fade("left",0,0,W*.65,H,.98)
	fade("up",0,H-357,W,357,.9)
	fade("down",0,0,W,216,.84)
	header("战役模式" if story else "自由作战","CAMPAIGN     /     16" if story else "SKIRMISH     /     PVE + LAN")
	if not story:
		garage_link(x+w+14,111)
		friends_button=Rect2(x+w-156,111,156,51)
		var over_link=friends_button.has_point(get_local_mouse_position())
		draw_rect(friends_button,PAPER if over_link else CYAN)
		panel(x+w-144,122,29,29,INK)
		text_at("L",x+w-129,144,20,PAPER,mono,1)
		text_at("好友联机",x+w-101,144,20,INK,BOLD)
	var items=game.choices()
	var manual=not story and game.manual_enabled
	var unlimited=manual and game.manual_unlimited
	var over=manual and not unlimited and maxi(Fleet.spent(game.roster_own),Fleet.spent(game.roster_enemy))>Fleet.FUNDS[b]
	var seat=Fleet.CODE[game.roster_own[0]]
	if game.free_profile<0 and not manual:seat="随机  ·  "+seat
	var values=[]
	if story:
		values=["",Fleet.EXTENDED_SIDES[side],"%02d  ·  %s"%[chapter+1,mission.title],seat,game.PAINTS[game.paint],"老兵" if game.hard else "标准",""]
	else:
		var budget=("手动 / " if manual else "")+("不限" if unlimited else "%d 点"%Fleet.FUNDS[b])
		values=["",game.MAPS[game.arena],Fleet.EXTENDED_SIDES[side],Fleet.EXTENDED_SIDES[game.enemy_side],seat,
			game.PAINTS[game.paint],game.PAINTS[game.rival_paint],budget,"",str(int(game.time_limit/60))+" 分钟",
			"老兵" if game.hard else "标准","开" if game.friendly_fire else "关",
			POINTS_RULE if game.points_mode else KILLS_RULE,"",""]
	option_centers.resize(items.size())
	for i in items.size():
		var top=193+y+i*64 if story else y+(186 if i==0 else 241+(i-1)*40)
		var h=60 if story else (50 if i==0 else 38)
		var label=items[i] if i else ("先完成前章" if locked else ("编队超预算" if over else ("开始行动" if story else "选择出发位置")))
		var info=values[i]
		if info!="":info="<   "+info+"   >"
		if i==0:info="ENTER"
		option_centers[i]=x+w-18.-.5*REG.get_string_size(info,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		entry(i,x,top,w,h,label,info,i==0 and not locked and not over)
	if story:
		text_at("本阵营已完成    %d / %d"%[done,game.Chapters.count(side)],x+14,687+y,18,GOLD,BOLD)
		for j in game.Chapters.count(side):
			var limit=x+14+j*132
			var awarded=game.has_medal(side,j)
			panel(limit,710+y,114,5,GOLD if awarded else CYAN if j<done else PAPER if j==done else hair)
			text_at(["已完成","开放","未解锁"][0 if j<done else (1 if j==done else 2)],limit,749+y,16,PAPER)
			if awarded:star(Vector2(limit+96,743+y),11.,GOLD)
		text_at("勋章挑战可选，重打会保留已获得的勋章。",x+14,803+y,17,DULL)
	else:
		var tip="双方随机编队。进入手动编队可逐辆调整。" if not manual else "手动编队已启用，双方各可编入 %d 辆。"%Fleet.MAX_TEAM
		match items[game.cursor]:
			"部署出发":tip="单人选点出发    /    按 L 与好友联机"
			"手动编队":tip="自选双方车型和数量，也可解除预算限制。"
			"我方阵营","对手阵营":tip="9 个阵营，57 款战车。扩展车库含战后与试验车型。"
			"我的座车":tip="可在我方编队内切换座车。" if manual else "切换座车可查看本阵营各车型的游戏数值。"
			"友军伤害":tip="开启后"+fire_rule(game.points_mode)+"，误伤不计个人命中。"
			"胜负规则":tip="时间到，总分高者胜。同分为平局。" if game.points_mode else "时间到，击毁敌车多者胜。同数为平局。"
		if over:tip="编队超预算，请调整车辆或更改预算。"
		text_at(tip,x+8,y+837,16,RUST if over else DULL)
	var preview=Fleet.EXTENDED_SIDES[game.enemy_side if game.preview_enemy else side]+("  ·  对手预览" if game.preview_enemy else "  ·  座车预览")
	text_at(preview+("     /     扩展车型     /     " if pv>=Fleet.GUEST else "     /     游戏数值     /     ")+game.PAINTS[game.rival_paint if game.preview_enemy else game.paint],W-left,73,18,GOLD,BOLD,2,3)
	text_at(Fleet.NAME[pv],W-left,120,35,PAPER,BOLD,2,4)
	text_at("%d 点    /    "%Fleet.COST[pv]+Fleet.NOTE[pv],W-left,154,19,PAPER,REG,2,4)
	panel(bx,slot.position.y-115,slot.size.x,115,Color(DEEP,.82))
	vehicle_stats(pv,bx+19,198,726.,4)
	if story:
		var py:=slot.end.y
		panel(bx,py,764,237,Color(DEEP,.88))
		panel(bx,py,3,237,GOLD)
		text_at("第 %02d 章    /    "%(chapter+1)+mission.title,bx+26,py+38,25,GOLD,BOLD)
		text_at(game.MAPS[game.arena]+"    /    对手 · "+Fleet.EXTENDED_SIDES[game.enemy_side]+"    /    "+timer_label(game.time_limit),bx+737,py+36,17,CYAN,REG,2)
		line(bx+26,py+54,bx+738,py+54)
		var body=mission.briefing
		var span=maxi(38,ceili(body.length()*.5))
		var fs=mini(18,floori(708./span))
		for j in range(0,body.length(),span):text_at(body.substr(j,span),bx+26,py+81+int(j/span)*25,fs,PAPER)
		text_at("目标    /    "+mission.goal,bx+26,py+141,19,CYAN,BOLD)
		text_at("流程    /    "+mission.route,bx+26,py+175,18,PAPER)
		text_at("★  勋章挑战    /    "+mission.challenge,bx+26,py+211,18,GOLD,BOLD)
		if game.has_medal(side,chapter):text_at("已获得",bx+737,py+211,17,GOLD,BOLD,2)
		text_at(game.THEATERS[game.arena]+"    /    "+game.LANDSCAPE[game.arena]+"    ·    架空战役",W-left,H-36,16,DULL,REG,2)
	else:
		team_panel(bx,slot.end.y,373,side,game.roster_own,CYAN)
		team_panel(bx+391,slot.end.y,373,game.enemy_side,game.roster_enemy,RUST)
		var rules="击毁敌车按车价得分。"+SITE_RULE if game.points_mode else "按全队击毁敌车数量决胜。据点可补给和复活，占领不计分。"
		if game.friendly_fire:rules+="  "+fire_rule(game.points_mode)+"。"
		text_at(rules,W-left,H-37,17,GOLD if game.friendly_fire else PAPER,REG,2)

func pause():
	overlay()
	var linked=game.get("net")!=null and game.net.state=="battle"
	header("联机继续中" if linked else "行动暂停","CAMPAIGN" if game.campaign else "SKIRMISH")
	text_at(game.MAPS[game.arena]+"    /    "+timer_label(game.time),left,209,22,GOLD)
	if game.campaign:
		var x=left+437.
		campaign_report(x,C.y-228.,minf(1020.,W-left-x))
	elif game.skirmish:
		var op=game.ops
		if friendly_fire_on():text_at("友军伤害开启    /    "+fire_rule(op.points_mode),left,246,18,RUST,BOLD)
		var x=left+437.
		var y=C.y-228.
		var w=minf(1020.,W-left-x)
		text_at(game.MAPS[game.arena],x,y-25,25,PAPER,BOLD)
		text_at("剩余时间    "+timer_label(ceili(op.remaining)),x+w,y-25,20,GOLD,BOLD,2)
		team_report(x,y,w)
		if linked:text_at("对局仍在进行，返回战斗后按住 N 查看玩家名册。",x,y+432,19,GOLD,BOLD)
	var names=game.choices()
	for i in names.size():entry(i,left,276+i*75,386,60,names[i],"ESC" if i==0 else "",i==0)
	foot()

func overlay(wide=false):
	panel(0,0,W,H,Color(DEEP,.57 if wide else .435))
	fade("left",0,0,W*(1.16 if wide else .73),H)

func settings():
	overlay(true)
	header("设置","PREFERENCES     /     ECO" if game.stable_video else "PREFERENCES")
	var items=game.choices()
	var values=["%d %%"%game.volume,"%.1f"%game.sensitivity,["流畅","标准","精细"][game.detail],"开" if game.fullscreen() else "关",["关闭","减弱","标准"][roundi(game.motion_intensity*2.)],["随难度","详细","沉浸"][game.feedback_mode],["自然","微光","关闭"][game.tracer_mode],str(game.fps_options[game.fps_index])+" FPS","关闭" if game.crew_volume==0 else "%d %%"%game.crew_volume,"开" if game.crew_captions else "关"]
	var w=655.
	minus_x=left+w-123
	for i in values.size():
		var y=167+i*50
		var active=i==game.cursor
		var col=GOLD if active else PAPER
		rects.append(Rect2(left,y,w,49))
		if active:panel(left,y,w,49,Color(PAPER,.105))
		text_at(items[i],left+20,y+34,22,col,BOLD)
		text_at("<",left+w-212,y+34,26,col,mono)
		text_at(">",left+w-40,y+34,26,col,mono)
		text_at(values[i],minus_x,y+33,21,col,REG,1)
		line(left,y+49,left+w,y+49)
	var help="单击左右箭头调整    /    F11 切换全屏"
	if game.cursor==5:help=["标准显示命中报告，老兵使用沉浸模式。两种难度均显示本车部件状态。","显示命中部位、受击面、耐久损失与落点材质。","隐藏命中卡片与击毁文字，保留本车部件状态、险情警报和战后统计。"][game.feedback_mode]
	if game.cursor==6:help=["短曳光沿飞行轨迹淡出，迎面时收成光点。","只显示微弱光点。","关闭空中曳光，保留声响、闪光和落点效果。"][game.tracer_mode]
	if game.cursor==7:help="限制战斗时的最高帧率。长时间游玩可选 30 或 45 FPS 降低负载。"
	if game.cursor==8:help="调整车内对讲音量。调至 0 可单独关闭语音。"
	if game.cursor==9:help="战斗中显示乘员的职务和汇报内容。关闭声音后仍可看字幕。"
	text_at(help,left,697,18,CYAN if game.cursor>=5 else DULL,REG)
	entry(values.size(),left,H-147,272,58,"返回","ESC",true)

func book():
	overlay(true)
	if game.mode=="history":
		vehicle_archive()
		return
	header("操作手册","FIELD  MANUAL     /     F1")
	var rows=[
		["W  S","前进 / 倒车"],["A  D","车体左转 / 右转"],["SPACE","制动"],["鼠标 / 按中键","瞄准 / 自由观察"],
		["左键 / E","开火，按住连射 / 切换 AP 与 HE"],["右键 / 滚轮","切换视野 / 调整倍率"],["C","视角转回车头"],
		["Q","释放烟幕"],["长按 R / X","停车抢修 6 秒 / 弃车 3 秒"],["按住 TAB","战术地图"],["H","隐藏或恢复界面"],["ESC","暂停 / 继续"]]
	for i in rows.size():
		var x=left+(i%2)*544
		var y=214+floori(i/2.)*51
		text_at(rows[i][0],x,y,20,GOLD,BOLD)
		text_at(rows[i][1],x+166,y,20,PAPER,REG)
		line(x,y+18,x+489,y+18,Color(PAPER,.2))
	text_at("左下角显示整车耐久和四个部件的独立耐久。",left,526,20,PAPER)
	for i in 4:
		var x=left+477+i*126
		panel(x,515,34,6,PART_TINT[i])
		text_at(PART_STATE[i],x+45,526,19,PART_TINT[i],BOLD)
	text_at("车体受损会拖慢装填，炮塔或战斗室受损会拖慢瞄准，履带受损会减速、跑偏。",left,557,18,PAPER)
	text_at("部件耐久减半转为重伤，归零后失效。停车长按 R 修理，松键、移动或中弹会中断。",left,586,18,GOLD,BOLD)
	text_at("抢修消耗 1 个抢修包，6 秒修好全部部件并回复整车耐久上限的 43%。无包时按 6 呼叫机动补给。",left,615,18,PAPER)
	text_at("己方安全据点补给 4 秒可补充抢修包、修复轻重伤并回复 22% 耐久。失效部件仍需手动修理。",left,644,18,CYAN)
	text_at("履带失效且抢修包用尽，可原地作战或长按 X 3 秒弃车。弃车计作阵亡，战役中可能导致任务失败。",left,673,18,CYAN)
	var dx=left+1072
	text_at("装甲排命令",dx,216,24,GOLD,BOLD)
	for j in 7:
		text_at(str(j+1)+"   "+["全排跟随","就地驻守","推进至选定据点","集火选定敌车","切换目标据点","呼叫机动补给","恢复自主行动"][j],dx,261+j*37,20,PAPER)
	text_at("地图左键选点，右键派驻",dx,531,19,GOLD)
	text_at("标准难度打开地图暂停战斗",dx,570,18,DULL)
	text_at("老兵难度打开地图战斗继续",dx,605,18,DULL)
	text_at("殉爆时按住 F 处置 1.25 秒",dx,640,18,GOLD)
	text_at("阵亡后按 0–5 选择复活点",dx,675,18,DULL)
	line(left,H-206,W-left,H-206)
	for i in 2:
		var x=left+305+i*551
		text_at("自由作战" if i==0 else "战役模式",x,H-163,22,GOLD,BOLD)
		var lines=["自选编队和出发位置。积分模式按车价计分，误杀扣车价。",SITE_RULE,"纯击毁数只计击毁的敌车。误伤均不计个人命中。"] if i==0 else [
			"七个阵营共 16 章，完成目标可开放本阵营下一章。","按 Esc 查看任务流程、当前阶段与战术建议。","★  勋章挑战可选，重打保留已获得的勋章。"]
		for j in 3:text_at(lines[j],x,H-126+j*31,17,PAPER)
	entry(0,left,H-139,269,56,"返回","ESC",true)

func vehicle_archive():
	var side=game.archive_side
	var all=Fleet.pool(side,true)
	var page_count=ceili(all.size()/6.)
	var page=posmod(game.archive_page,page_count)
	var ids=all.slice(page*6,page*6+6)
	var w=minf(W-2.*left,1490.)
	var off=C.y-450.
	header("战地档案","VEHICLE  REGISTER     /     57",off)
	text_at("方向键或滚轮切换阵营    /    PgUp · PgDn 翻页",left+w,off+148,18,CYAN,REG,2)
	var step=(w+8.)/Fleet.EXTENDED_SIDES.size()
	for i in Fleet.EXTENDED_SIDES.size():
		var x=left+i*step
		var y=off+199
		var active=side==i
		var hot=game.cursor==i
		rects.append(Rect2(x,y,step-8,53))
		panel(x,y,step-8,53,GOLD if active else Color(PAPER,.18 if hot else .075))
		text_at(Fleet.EXTENDED_SIDES[i],x+19,y+35,21,INK if active else PAPER,BOLD)
		text_at("%02d"%Fleet.pool(i,true).size(),x+step-26,y+35,18,INK if active else CYAN,mono,2)
		if hot and not active:panel(x,y+50,step-8,3,GOLD)
	var right=left+w
	var cols=[left+432,left+555,left+673,left+791,left+913]
	var captions=["车重","车组","极速","耐久","编队点数"]
	text_at("车型",left+20,off+303,18,GOLD,BOLD)
	for i in cols.size():text_at(captions[i],cols[i],off+303,18,GOLD,BOLD,2)
	text_at("车辆特点",left+970,off+303,18,GOLD,BOLD)
	for j in ids.size():
		var id=ids[j]
		var y=off+357+j*62
		panel(left,y-35,w,59,Color(DEEP,.65 if j%2==0 else .44))
		var label=Fleet.NAME[id]
		var fs=clampi(floori(21.*335./maxf(1.,BOLD.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)),14,21)
		text_at(label,left+20,y+3,fs,PAPER,BOLD)
		var specs=["%.1f 吨"%Fleet.MASS[id],"%d 人"%Fleet.CREW[id],"%d km/h"%Fleet.SPEED[id],str(Fleet.HP[id]),str(Fleet.COST[id])]
		for i in cols.size():text_at(specs[i],cols[i],y+2,18,CYAN if i>=2 else PAPER,REG,2)
		text_at(Fleet.NOTE[id],left+970,y+2,17,DULL)
	text_at("扩展车库含战后、试验及设想车型。数值按本作平衡调整。",right,off+755,18,CYAN,REG,2)
	text_at("战役沿用二战车表。参考来源见随附《说明与史料》。",right,off+793,17,DULL,REG,2)
	var start=Fleet.EXTENDED_SIDES.size()
	entry(start,left,off+738,118,56,"上页","",false)
	text_at("%d / %d"%[page+1,page_count],left+164,off+774,18,CYAN,mono,1)
	entry(start+1,left+212,off+738,118,56,"下页","",false)
	entry(start+2,left+353,off+738,196,56,"返回","ESC",true)

# The pause screen and debrief use the score snapshot from the same operation.
func team_report(x,y,w):
	var op=game.ops
	var points=op.points_mode
	var labels=["总击毁辆数","击毁价值","战损价值","据点得分","误杀扣分"]
	panel(x,y,w,390,Color(DEEP,.87))
	panel(x,y,w,3,Color(GOLD,.69))
	text_at(POINTS_RULE if points else KILLS_RULE,x+26,y+44,23,GOLD,BOLD)
	text_at("双方积分" if points else "双方击毁数",x+26,y+107,24,PAPER,BOLD)
	for j in labels.size():
		var baseline=y+160+j*39
		line(x+26,baseline-27,x+w-26,baseline-27,Color(PAPER,.15))
		text_at(labels[j],x+26,baseline,19,DULL)
	for side in 2:
		var edge=x+w*.64 if side==0 else x+w-26.
		var tint=CYAN if side==0 else RUST
		var nation=Fleet.EXTENDED_SIDES[game.own_side if side==0 else game.enemy_side]
		text_at(("我方    /    " if side==0 else "对手    /    ")+nation,edge,y+43,21,tint,BOLD,2)
		text_at(str(op.score[side]),edge,y+111,48,GOLD if op.score[side]>op.score[1-side] else PAPER,mono,2)
		panel(edge-53,y+121,53,3,tint)
		var sites=op.capture_points[side]+op.hold_points[side]
		var stats=[op.eliminations[side],op.destroyed_value[side],op.loss_value[side],sites,-op.penalties[side]]
		for j in stats.size():
			var baseline=y+160+j*39
			var color=RUST if stats[j]<0 else PAPER
			if not points and j>=3:color=DULL
			if points and j==3:
				text_at("首占 %d    稳控 %d"%[op.capture_points[side],op.hold_points[side]],edge-96,baseline,16,DULL,REG,2)
			text_at(str(stats[j]),edge,baseline,21,color,mono,2)
	line(x+26,y+338,x+w-26,y+338,hair)
	var summary="总分 = 击毁价值 + 据点得分 − 误杀扣分    /    战损价值仅作统计。" if points else "每击毁一辆敌车计 1 辆。车价仅作统计，击毁友车和占领据点均不计分。"
	text_at(summary,x+26,y+371,18,CYAN)

func campaign_report(x,y,w):
	if not game.campaign:return
	var op=game.ops
	var mission=game.briefing()
	var active=game.mode=="pause"
	var earned=game.has_medal(game.own_side,game.chapter)
	panel(x,y,w,390,Color(DEEP,.88))
	panel(x,y,w,3,GOLD)
	var side=Fleet.EXTENDED_SIDES[game.own_side]
	var progress="%s   /   第 %02d 章   /   已完成 %d 章"%[side,game.chapter+1,game.completed(game.own_side)]
	text_at(progress,x+28,y+41,18,CYAN,BOLD)
	var count="击毁    %s  %d   /   %d  %s"%[side,op.score[0],op.score[1],Fleet.EXTENDED_SIDES[game.enemy_side]]
	text_at(count,x+w-28,y+41,18,PAPER,REG,2)
	text_at(mission.title,x+27,y+99,36,GOLD,BOLD)
	var outcome="剩余时间    "+timer_label(ceili(op.remaining)) if active else game.defeated_by
	text_at(outcome,x+w-28,y+96,20,RUST if game.mode=="loss" else PAPER,BOLD,2)
	line(x+28,y+121,x+w-28,y+121)
	var labels=["行动目标","任务流程","当前行动" if active else "完成进度","战术建议"]
	var lines=[mission.goal,mission.route,op.mission_line(),op.hint_line()]
	for i in 4:
		var baseline=y+160+i*43
		text_at(labels[i],x+28,baseline,18,GOLD if i==2 else DULL,BOLD)
		text_at(lines[i],x+161,baseline,20,PAPER if i!=2 else GOLD,BOLD if i==2 else REG)
		if i==2:text_at(op.stage_text(),x+w-28,baseline,17,CYAN,BOLD,2)
	line(x+28,y+314,x+w-28,y+314)
	star(Vector2(x+41,y+346),13.,GOLD)
	text_at("勋章挑战",x+66,y+353,18,GOLD,BOLD)
	text_at(op.challenge_line(),x+161,y+353,19,PAPER)
	var status="本次获得" if op.medal_earned else "已获得" if earned else "可选挑战" if active else "未获得"
	text_at(status,x+w-28,y+353,18,GOLD if earned else DULL,BOLD,2)

func battle_result():
	var op=game.ops
	var dy=C.y-450.
	var x=left+437.
	var w=minf(1020.,W-left-x)
	var won=game.mode=="win"
	if game.campaign:header("任务完成" if won else "行动失利","CAMPAIGN   /   RESULT",dy)
	else:header("平局" if op.draw else ("作战胜利" if won else "行动失利"),"SKIRMISH   /   RESULT",dy)
	text_at(game.MAPS[game.arena],left,210+dy,23,DULL if op.draw else GOLD if won else RUST,BOLD)
	text_at("个人战绩    /    "+Fleet.CODE[game.hero.profile],left,279+dy,21,GOLD,BOLD)
	var metrics=[["作战时间",timer_label(game.time)],["击毁敌车",str(game.kills)],["阵亡",str(op.deaths)],
		["命中 / 发射","%d  /  %d"%[game.hits,game.fired]],["整车耐久",hull_points(game.hero)+" HP"]]
	for i in metrics.size():
		var row=328+dy+i*51
		text_at(metrics[i][0],left,row,20,DULL)
		text_at(metrics[i][1],left+362,row,23,PAPER,mono,2)
		line(left,row+16,left+363,row+16)
	if game.campaign:campaign_report(x,66+dy,w)
	else:team_report(x,66+dy,w)
	var col=(w-78.)/3.
	var y=510+dy
	var known=0
	for j in 3:
		var at=x+j*(col+39.)
		text_at(["命中记录","命中部位","受击面"][j],at,y,22,GOLD,BOLD)
		if j==2:text_at("贯穿数 / 命中数",at+col,y,17,DULL,REG,2)
		for i in (5 if j==2 else 4):
			var row=y+45+i*44
			var label:String
			var value:String
			match j:
				0:
					label="部分贯穿 / 破片" if i==1 else game.Contact.OUTCOME[3-i]
					value=str(game.hit_tally[3-i])
				1:
					label="炮塔 / 战斗室" if i==1 else game.ZONE_NAMES[i]
					value=str(game.part_tally[i])
				2:
					label=game.Contact.FACE_LABEL[i]
					known+=game.face_tally[i]
					value="%d / %d"%[game.face_full[i],game.face_tally[i]]
			text_at(label,at,row,19,DULL)
			text_at(value,at+col,row,21,PAPER,mono,2)
			if j==2:
				panel(at,row+11,col,3,Color(PAPER,.18))
				if game.face_tally[i]>0:panel(at,row+11,col*game.face_full[i]/game.face_tally[i],3,CYAN)
			else:line(at,row+12,at+col,row+12)
	text_at("引发殉爆    %d      /      解除险情    %d"%[game.bursts,game.alarms_saved],x,y+239,20,CYAN,BOLD)
	if game.hits>known:text_at("旧存档另有 %d 次命中缺少方向记录"%(game.hits-known),x,y+278,16,DULL)
	entry(0,left,601+dy,365,62,game.choices()[0],"ENTER",true)
	entry(1,left,677+dy,365,56,"返回标题","ESC")
	if game.choices().size()>2:entry(2,left,737+dy,365,56,game.choices()[2])
	foot()

func result():
	overlay(true)
	if game.skirmish:
		battle_result()
		return
	var won=game.mode=="win"
	header("任务完成" if won else "行动失利","RESULT")
	text_at(game.defeated_by,left,225,30,GOLD if won else RUST,BOLD)
	text_at(Fleet.NAME[game.hero.profile],left,273,21,PAPER)
	var metrics=[["作战时间",timer_label(game.time)],["击毁敌车",str(game.kills)],["命中 / 发射","%d  /  %d"%[game.hits,game.fired]],["整车耐久",hull_points(game.hero)+" HP"]]
	for i in metrics.size():
		var y=358+i*52
		text_at(metrics[i][0],left,y,20,DULL)
		text_at(metrics[i][1],left+362,y,23,PAPER,mono,2)
		line(left,y+16,left+363,y+16)
	text_at("命中记录",left+513,353,23,GOLD,BOLD)
	for j in 4:
		var i=3-j
		var y=400+j*43
		text_at("部分贯穿 / 破片" if i==2 else game.Contact.OUTCOME[i],left+513,y,19,DULL)
		text_at(str(game.hit_tally[i]),left+794,y,21,PAPER,mono,2)
		line(left+513,y+12,left+795,y+12)
	text_at("命中部位",left+891,353,23,GOLD,BOLD)
	for i in 4:
		var y=400+i*43
		text_at("炮塔 / 战斗室" if i==1 else game.ZONE_NAMES[i],left+891,y,19,DULL)
		text_at(str(game.part_tally[i]),left+1150,y,21,PAPER,mono,2)
		line(left+891,y+12,left+1151,y+12)
	text_at("引发殉爆    %d      /      解除险情    %d"%[game.bursts,game.alarms_saved],left+513,606,20,CYAN,BOLD)
	text_at("受击面    /    贯穿数与命中数",left+513,663,20,GOLD,BOLD)
	var known=0
	for i in 5:
		known+=game.face_tally[i]
		var x=left+513+i*131
		var n=game.face_tally[i]
		text_at(game.Contact.FACE_LABEL[i],x,704,18,DULL)
		text_at("%d / %d"%[game.face_full[i],n],x,737,21,PAPER,mono)
		panel(x,749,112,4,Color(PAPER,.18))
		if n>0:panel(x,749,112.*game.face_full[i]/n,4,CYAN)
	if game.hits>known:text_at("旧存档另有 %d 次命中缺少方向记录"%(game.hits-known),left+513,789,16,DULL)
	entry(0,left,601,365,62,game.choices()[0],"ENTER",true)
	entry(1,left,677,365,56,"返回标题","ESC")
	foot()

func _draw():
	W=size.x
	H=size.y
	C=size*.5
	left=roundf(W*.065)
	rects.clear()
	friends_button=Rect2()
	garage_button=Rect2()
	if game.mode!="friends":game.friends_ui.hide_inputs()
	option_centers.clear()
	match game.mode:
		"menu":title()
		"garage":game.hangar.draw(self)
		"chapter","deploy":deployment()
		"friends":game.friends_ui.draw(self,game)
		"insertion":preload("res://insertion_ui.gd").draw(self,game)
		"lineup":preload("res://lineup.gd").draw(self,game)
		"pause":pause()
		"history","guide":book()
		"settings":settings()
		"win","loss","draw":result()
		"play":
			battle()
			crew_caption()
			if Input.is_key_pressed(KEY_N) and game.net.state=="battle" and not game.show_map and game.hero.alive:
				game.friends_ui.roster(self,game)
			if game.skirmish and not game.campaign:game.switcher.draw(self,game)

func crew_caption():
	var channel=game.sound.crew
	if not channel.subtitles or channel.caption=="" or game.hide_ui or game.show_map or not game.hero.alive:return
	# The crew channel sits between the service bar and the command radio.
	var row=H-171
	var alpha=minf(1.,channel.caption_time*5.)
	var accent=RUST if channel.priority>=8 else CYAN
	var label_width=BOLD.get_string_size(channel.role,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+36.
	var width=label_width+REG.get_string_size(channel.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+30.
	var start=roundf(C.x-width*.5)
	panel(start,row,width,36,Color(DEEP,.86*alpha))
	panel(start,row,3,36,Color(accent,alpha))
	text_at(channel.role,start+18,row+25,17,Color(accent,alpha),BOLD)
	line(start+label_width,row+9,start+label_width,row+27,Color(PAPER,.33*alpha))
	text_at(channel.caption,start+label_width+15,row+25,19,Color(PAPER,alpha),REG)

func battle():pass
