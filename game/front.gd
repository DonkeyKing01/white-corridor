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
	var values=["%d HP"%Fleet.HP[id],str(Fleet.sheet(id).ap[1]),"%.1f km/h"%Fleet.drive_config(id).top,"%.2f s"%cycle]
	var ratios=[float(Fleet.HP[id])/Fleet.HP.max(),Fleet.HIT[id]/Fleet.HIT.max(),Fleet.drive_config(id).top/(Fleet.SPEED.max()*Fleet.DRIVE[0].pace),Fleet.CYCLE.min()/cycle]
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
	text_at("车体装甲",x,row,16,CYAN,BOLD)
	var card=Fleet.sheet(id)
	for j in 3:
		var score=card.armor[j]
		var pos=x+(j+1)*(step if columns==4 else 96.)
		text_at(["正面","侧面","背面"][j],pos,row,16,DULL)
		if columns==4:line(pos+43,row-6,pos+width-43,row-6,hair)
		text_at(str(score),pos+(width if columns==4 else 84.),row,18,PAPER,mono,2)
	text_at(note,x,row+28,16,DULL)
	if columns==4:text_at("车体失效后   %.1f s   恢复至重伤"%d[3],x+w,row+28,16,DULL,REG,2)

func header(label,code,offset=0.):
	panel(left,68+offset,33,4,GOLD)
	tracked(code,left+49,77+offset,18,2.6,GOLD,mono)
	tracked(label,left-4,159+offset,54,4.,PAPER,BOLD)

func foot():
	if game.skirmish:
		text_at(("阵营战役" if game.campaign else "自由作战")+"    /    "+game.MAPS[game.arena],left,H-39,16,Color(PAPER,.62),REG)
		return
	text_at("VISTULA    /    WINTER OFFENSIVE" if game.east else "37TH TANK BATTALION    /    C CO.",left,H-39,16,Color(PAPER,.62),mono)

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

func title():
	fade("left",0,0,W*.67,H)
	fade("up",0,H-185,W,185,.73)
	fade("down",0,0,W,125,.32)
	var x=left
	var y=H*.5-450
	if game.east:
		if game.german():
			for s in [-1,1]:
				draw_polyline(PackedVector2Array([Vector2(x+10,77+y+9*s),Vector2(x+40,92+y+9*s),Vector2(x+70,77+y+9*s)]),PAPER if s<0 else GOLD,6.,true)
		else:
			star(Vector2(x+40,83+y),34,GOLD)
			star(Vector2(x+40,83+y),29,Color("#bf4737"))
		text_at("EASTERN FRONT",x+98,81+y,19,PAPER,mono)
		text_at("德军  /  南线反攻" if game.german() else "苏联红军  /  北站攻势",x+98,105+y,16,DULL)
	else:
		crest(Vector2(x+42,82+y),1.)
		text_at("4TH ARMORED DIVISION",x+104,81+y,19,PAPER,mono)
		text_at("美国陆军  /  第四装甲师",x+104,105+y,16,DULL)
	tracked("白色走廊",x-5,250+y,91,5.,PAPER,BOLD)
	tracked("VISTULA" if game.east else "BASTOGNE",x,334+y,76,10. if game.east else 3.4,GOLD,DISPLAY)
	panel(x+354,277+y,2,55,Color(GOLD,.69))
	text_at("45" if game.east else "44",x+373,332+y,62,GOLD,DISPLAY)
	panel(x+1,372+y,43,3,GOLD)
	tracked("1945.01    波兰  /  维斯瓦河畔" if game.east else "1944.12.26    比利时  /  阿瑟努瓦",x+58,380+y,17,1.,PAPER,REG)
	var w=393.
	var top=414+y
	entry(0,x,top,w,54,"经典行动","ENTER",true)
	entry(1,x,top+109,w,42,"战场","<    "+("东线  ·  " if game.east else "西线  ·  ")+game.MISSIONS[game.mission]+"    >")
	entry(2,x,top+151,w,42,"作战难度","<    老兵    >" if game.hard else "<    标准    >")
	var vehicle="三号突击炮  ·  G 型" if game.hero.fixed else Fleet.CODE[game.selected_profile()]+"   ·   "+"%.1f km/h"%Fleet.drive_config(game.selected_profile()).top
	if game.selected_profile()==Fleet.MAUS:vehicle="鼠式  ·  原型车"
	entry(3,x,top+193,w,42,("德军座车" if game.german() else "苏军座车") if game.east else "座车","<   "+vehicle+"   >")
	for i in range(4,8):
		entry(i,x,top+235+(i-4)*37,w,37,game.choices()[i])
	for i in 2:
		var xx=x+(w+7)*.5*i
		panel(xx,top+60,(w-7)*.5,44,Color(GOLD,.23) if game.cursor==8+i else Color(DEEP,.79))
		entry(8+i,xx,top+60,(w-7)*.5,44,["自由作战","阵营战役"][i])
		line(xx,top+103,xx+(w-7)*.5,top+103,GOLD,2.)
	var corner=W-left-464
	panel(corner,50+y,464,64,Color(DEEP,.85))
	entry(10,corner,50+y,207,64,"车辆库","35")
	entry(11,corner+207,50+y,257,64,"多人联机","Tailscale")
	line(corner,114+y,corner+464,114+y,GOLD,2.)
	var record=game.records.get(["valley_","","dusk_","south_" if game.german() else "east_"][game.mission]+("veteran" if game.hard else "regular"),0.)
	if game.can_resume():entry(12,x,top+389,w,42,"从检查点继续","X  /  "+game.ORDER[game.checkpoint.stage])
	else:
		var detail=["装甲排指挥   /   四处据点   /   1.19 km²","单车突围   /   三段任务   /   检查点","暮色防御   /   四波敌军   /   限区坚守","南线反攻   /   切换座车可更换阵营" if game.german() else "北站攻势   /   切换座车可更换阵营"][game.mission]
		if game.mission==0:detail="新战区   /   北非沙漠、太平洋丛林、诺曼底"
		if game.hero.fixed:detail="固定战斗室   /   停车跟随   /   中键自由观察"
		if game.selected_profile()==Fleet.MAUS:detail="鼠式为德国原型车，本次参战为架空设定。"
		if game.mission==1 and game.hard:detail="单车突围   /   三段任务   /   老兵"
		if game.cursor==8:detail="七图任选   /   手动或随机编队   /   限时比分"
		if game.cursor==9:detail="七国战役   /   东线、北非、太平洋与诺曼底"
		text_at(detail,x+8,827+y,17,GOLD)
	if game.cursor==3:
		var id=game.selected_profile()
		var base=W-left-418
		var py=H-379
		panel(base,py,418,285,Color(DEEP,.82))
		panel(base,py,3,285,GOLD)
		text_at(Fleet.NAME[id],base+22,py+41,26,PAPER,BOLD)
		text_at("%.1f 吨    /    %d 人    /    %d 点"%[Fleet.MASS[id],Fleet.CREW[id],Fleet.COST[id]],base+22,py+72,17,CYAN)
		text_at("游戏数值",base+394,py+72,16,DULL,REG,2)
		text_at(Fleet.NOTE[id],base+22,py+100,17,GOLD)
		line(base+22,py+116,base+393,py+116)
		vehicle_stats(id,base+22,py+146,372.,2)
	elif record>0:text_at("最快通关   "+timer_label(record),W-left,H-94,17,GOLD,REG,2)
	foot()
	text_at("VISTULA    /    POLAND" if game.east else "ASSENOIS    /    BELGIUM",W-left,H-65,17,PAPER,mono,2)
	text_at(("ECO     /     " if game.stable_video else "")+"联机预览     ·     版本 "+game_version,W-left,H-38,16,DULL,REG,2)

func friendly_fire_on():
	return game.skirmish and not game.campaign and game.friendly_fire

func fire_rule(points:bool)->String:
	return "误杀扣除车价" if points else "击毁友车不计分"

func team_panel(x,y,w,side,ids,tint):
	panel(x,y,w,230,Color(DEEP,.88))
	panel(x,y,w,3,tint)
	text_at(Fleet.SIDES[side]+"    /    "+str(ids.size())+" 辆",x+20,y+38,21,tint,BOLD)
	var cost=Fleet.spent(ids)
	var budget=Fleet.FUNDS[game.budget]
	var unlimited=game.manual_enabled and game.manual_unlimited
	var over=not unlimited and cost>budget
	var price="%d / 不限"%cost if unlimited else "%d / %d"%[cost,budget]
	text_at(price,x+w-18,y+38,18,RUST if over else PAPER,REG if unlimited else mono,2)
	var pool=Fleet.pool(side)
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

func deployment():
	var story=game.mode=="chapter"
	var b=game.budget
	var side=game.own_side
	var chapter=game.chapter
	var done=game.completed(side)
	var locked=story and chapter>done
	var mission=game.briefing() if story else {}
	var x=left
	var y=H*.5-450.
	var w=427.
	var bx=W-left-764.
	var pv=game.hero.profile
	fade("left",0,0,W*.65,H,.98)
	fade("up",0,H-357,W,357,.9)
	fade("down",0,0,W,216,.84)
	header("阵营战役" if story else "自由作战","CAMPAIGN     /     16" if story else "SKIRMISH     /     PVE")
	var items=game.choices()
	var manual=not story and game.manual_enabled
	var unlimited=manual and game.manual_unlimited
	var over=manual and not unlimited and maxi(Fleet.spent(game.roster_own),Fleet.spent(game.roster_enemy))>Fleet.FUNDS[b]
	var seat=Fleet.CODE[game.roster_own[0]]
	if game.free_profile<0 and not manual:seat="随机  ·  "+seat
	var values=[]
	if story:
		values=["",Fleet.SIDES[side],"%02d  ·  %s"%[chapter+1,mission.title],seat,game.PAINTS[game.paint],"老兵" if game.hard else "标准",""]
	else:
		var budget=("手动 / " if manual else "")+("不限" if unlimited else "%d 点"%Fleet.FUNDS[b])
		values=["",game.MAPS[game.arena],Fleet.SIDES[side],("对方" if game.net and game.net.garage_mode else Fleet.SIDES[game.enemy_side]),seat,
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
		text_at("解锁进度    %d / %d"%[done,game.Chapters.count(side)],x+14,687+y,18,GOLD,BOLD)
		for j in game.Chapters.count(side):
			var limit=x+14+j*132
			panel(limit,710+y,114,5,CYAN if j<done else (GOLD if j==done else hair))
			text_at(["已完成","开放","未解锁"][0 if j<done else (1 if j==done else 2)],limit,749+y,16,PAPER)
	else:
		var tip="双方随机编队。进入手动编队可逐辆调整。" if not manual else "手动编队已启用，双方各可编入 %d 辆。"%Fleet.MAX_TEAM
		match items[game.cursor]:
			"部署出发":tip="先选出发位置。可直接前往 A、B 点前沿。"
			"手动编队":tip="自选双方车型和数量，也可解除预算限制。"
			"我方阵营","对手阵营":tip="德国 · 鼠式原型车    日本 · 九四式    苏联 · KV-2"
			"我的座车":tip="可在我方编队内切换座车。" if manual else "切换座车可查看本阵营各车型的游戏数值。"
			"友军伤害":tip="开启后"+fire_rule(game.points_mode)+"，误伤不计个人命中。"
			"胜负规则":tip="时间到，总分高者胜。同分为平局。" if game.points_mode else "时间到，击毁敌车多者胜。同数为平局。"
		if over:tip="编队超预算，请调整车辆或更改预算。"
		text_at(tip,x+8,y+837,16,RUST if over else DULL)
	var preview=Fleet.SIDES[game.enemy_side if game.preview_enemy else side]+("  ·  对手预览" if game.preview_enemy else "  ·  座车预览")
	text_at(preview+"     /     游戏数值     /     "+game.PAINTS[game.rival_paint if game.preview_enemy else game.paint],W-left,73,18,GOLD,BOLD,2,3)
	text_at(Fleet.NAME[pv],W-left,120,35,PAPER,BOLD,2,4)
	text_at("%d 点    /    "%Fleet.COST[pv]+Fleet.NOTE[pv],W-left,154,19,PAPER,REG,2,4)
	panel(bx,171,764,115,Color(DEEP,.82))
	vehicle_stats(pv,bx+19,198,726.,4)
	if story:
		var py=H-307
		panel(bx,py,764,237,Color(DEEP,.88))
		panel(bx,py,3,237,GOLD)
		text_at("第 %02d 章    /    "%(chapter+1)+mission.title,bx+26,py+46,27,GOLD,BOLD)
		text_at(game.MAPS[game.arena]+"    /    对手 · "+("对方" if game.net and game.net.garage_mode else Fleet.SIDES[game.enemy_side])+"    /    "+timer_label(game.time_limit),bx+737,py+44,17,CYAN,REG,2)
		line(bx+26,py+68,bx+738,py+68)
		var body=mission.briefing
		for j in range(0,body.length(),34):text_at(body.substr(j,34),bx+26,py+105+int(j/34)*30,20,PAPER)
		text_at("目标    /    "+mission.goal,bx+26,py+193,20,CYAN,BOLD)
		text_at(game.THEATERS[game.arena]+"    /    "+game.LANDSCAPE[game.arena]+"    ·    架空战役",W-left,H-36,16,DULL,REG,2)
	else:
		team_panel(bx,H-305,373,side,game.roster_own,CYAN)
		team_panel(bx+391,H-305,373,game.enemy_side,game.roster_enemy,RUST)
		var rules="击毁敌车按车价得分。"+SITE_RULE if game.points_mode else "按全队击毁敌车数量决胜。据点可补给和复活，占领不计分。"
		if game.friendly_fire:rules+="  "+fire_rule(game.points_mode)+"。"
		text_at(rules,W-left,H-37,17,GOLD if game.friendly_fire else PAPER,REG,2)

func pause():
	overlay()
	header("行动暂停","FIELD  /  0%d"%[game.stage+1])
	text_at((game.ops.NAMES[game.ops.selected] if game.large else ("黄昏守备" if game.defense else game.ORDER[game.stage]))+"    /    "+timer_label(game.time),left,209,22,GOLD)
	if game.skirmish and not game.campaign:
		var op=game.ops
		if friendly_fire_on():text_at("友军伤害开启    /    "+fire_rule(op.points_mode),left,246,18,RUST,BOLD)
		var x=left+437.
		var y=C.y-228.
		var w=minf(1020.,W-left-x)
		text_at(game.MAPS[game.arena],x,y-25,25,PAPER,BOLD)
		text_at("剩余时间    "+timer_label(ceili(op.remaining)),x+w,y-25,20,GOLD,BOLD,2)
		team_report(x,y,w)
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
		text_at(items[i],left+20,y+34,22,col,game.hangar.face_b)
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
	text_at(help,left,697,18,CYAN if game.cursor>=5 else DULL,game.hangar.face)
	entry(values.size(),left,H-147,272,58,"返回","ESC",true)

func book():
	overlay(true)
	if game.mode=="guide":
		header("操作手册","FIELD  MANUAL     /     32")
		var rows=[
			["W  S","前进 / 倒车"],["A  D","左右转向，倒车时控制车尾"],["SPACE","制动"],["鼠标 / 按中键","瞄准 / 自由观察"],
			["左键","开火，按住可连续射击"],["右键 / 滚轮","普通 / 3 倍 / 7 倍"],["C","视角转回车头"],
			["Q  /  B","烟幕  /  切换穿甲弹和高爆弹"],["长按 R","停车 6 秒，恢复耐久上限的 43%"],["按住 TAB","战术地图"],["E  /  H","弹药与补给 / 隐藏界面"],["ESC","暂停 / 继续"]]
		for i in rows.size():
			var x=left+(i%2)*544
			var y=226+floori(i/2.)*60
			text_at(rows[i][0],x,y,21,GOLD,BOLD)
			text_at(rows[i][1],x+166,y,21,PAPER,REG)
			line(x,y+21,x+489,y+21,Color(PAPER,.2))
		text_at("左下角显示整车耐久和四个部件的独立耐久。",left,586,20,PAPER)
		for i in 4:
			var x=left+477+i*126
			panel(x,575,34,6,PART_TINT[i])
			text_at(PART_STATE[i],x+45,586,19,PART_TINT[i],BOLD)
		text_at("Z 医疗包恢复乘员，X 修理包修复部件和弹药架，G 灭火器扑灭油箱火情。三种工具分别冷却。",left,623,19,PAPER)
		text_at("开镜后红色越深，预计击穿率越低。实际命中位置会受散布影响。草丛内会降低对方发现你的距离。",left,660,19,PAPER)
		text_at("弹药架濒爆时长按 F 处置 1.25 秒，或按 X 修复。履带断裂后暂时停驶，倒计时结束可恢复行驶。",left,697,19,CYAN)
		if game.skirmish:text_at("在安全的己方据点补给 4 秒可修复全部部件、恢复耐久上限的 22%。按 7 让编队自主行动。",left,734,19,GOLD)
		elif game.east:text_at("三号突击炮  /  超出横向刻度时，停车让车体跟随，或按 A、D 手动转向。",left,734,19,GOLD)
		else:text_at("准星圆环随移动、转向和开火扩张。车体和炮塔各自判断受击方向。",left,734,19,GOLD)
		if game.mission in [0,3]:
			var dx=left+1072
			text_at("装甲排命令",dx,253,24,GOLD,BOLD)
			for j in 7:
				text_at(str(j+1)+"   "+["全排跟随","就地驻守","推进至选定据点","集火选定敌车","切换目标据点","呼叫机动补给" if game.skirmish else "呼叫援兵和补给","恢复自主行动" if game.skirmish else "派一辆友车留守"][j],dx,307+j*41,20,PAPER)
			text_at("按 7 恢复自主行动" if game.skirmish else "标准难度占领侧翼可自动留守",dx,607,17,DULL)
			text_at("地图左键选点，右键派驻",dx,649,19,GOLD)
			text_at("四处据点均可争夺" if game.skirmish else "攻占 D 后守备 22 秒" if game.east else "先占 A 或 B，再占 C 和 D",dx,693,19,DULL)
		if not game.campaign:
			text_at("自由作战按阵营编队。德国可选鼠式原型车，日本可选九四式（豆坦），苏联可选 KV-2。",left+314,H-112,17,DULL)
			text_at("战力积分    /    击毁加车价，误杀扣车价。"+SITE_RULE,left+314,H-82,17,GOLD)
			text_at("纯击毁数    /    只计击毁敌车的辆数。两种规则下，误伤友车均不计个人命中。",left+314,H-52,17,RUST if friendly_fire_on() else CYAN)
	else:
		header("战地档案","AFTER  ACTION     /     "+("VISTULA" if game.east else "ARDENNES"))
		text_at("波兰，1945 年 1 月" if game.east else "比利时，1944 年 12 月 26 日",left,239,28,GOLD,BOLD)
		var lines=[
			"巴斯托涅的守军已被围困数日。26 日下午，美军第 4 装甲师的先头部队",
			"从南面经阿瑟努瓦向北推进，与第 101 空降师的工兵会合。",
			"纵队打通了一条狭窄的公路。入夜后，沿线的村庄和林地仍在争夺之中。",
			"第 37 坦克营曾接收 M4A3E2，其中两辆配给 C 连。"]
		if game.east:
			lines=[
				"一月，苏军从维斯瓦河沿岸的桥头堡出发，向奥得河方向推进。",
				"本章虚构了一段支流上的遭遇战。清晨的风车还在转，北站已失去联系。",
				"从风车农庄或南货场打开通路，夺取冰河另一侧的桥头。",
				"最后一段铁路通向水塔。保住补给线，控制北站 22 秒。"]
			if game.german():
				lines[2]="德方的虚构反攻从北站出发，经西林或东侧坡地向南。"
				lines[3]="过桥后抵达南线公路，保持通路并守住 22 秒。"
		for i in lines.size():text_at(lines[i],left,299+i*46,22,PAPER)
		text_at("本章地图、编成和战斗数值为游戏创作。鼠式原型车参战为架空设定。" if game.east else "地图、车号、敌军编成与战斗数值均为游戏创作。",left,504,21,CYAN)
		line(left,545,left+890,545)
		text_at("史料索引",left,593,22,GOLD,BOLD)
		if game.east:
			text_at("THE SECOND WAR    /    FROM THE VISTULA TO THE ODER",left,637,19,DULL,mono)
			text_at("THE TANK MUSEUM   /    T-34/85    +    StuG III",left,674,19,DULL,mono)
		else:
			text_at("S. L. A. MARSHALL   /   BASTOGNE: THE FIRST EIGHT DAYS    /   CH. 21",left,637,19,DULL,mono)
			text_at("HUGH M. COLE        /   THE ARDENNES    /   CH. 24",left,674,19,DULL,mono)
		text_at("车型资料见随附《说明与史料》。极速、耐久和单发伤害均为游戏数值。",left,716,18,CYAN)
		var dx=left+973
		text_at("车辆档案    /    游戏极速",dx,239,23,GOLD,BOLD)
		var ids=Fleet.EAST if game.east else [0,1,2,3]
		var compact=ids.size()>5
		for j in ids.size():
			var i=ids[j]
			var y=280+j*81 if compact else 293+j*(92 if game.east else 112)
			text_at(Fleet.NAME[i],dx,y,20 if compact else 23,PAPER,BOLD)
			text_at(Fleet.summary(i),dx,y+(24 if compact else 31),17 if compact else 18,CYAN)
			text_at(Fleet.NOTE[i],dx,y+(46 if compact else 61),16 if compact else 17,DULL)
			var underline=y+(56 if compact else 77)
			line(dx,underline,dx+391,underline)
	entry(0,left,H-139,269,56,"返回","ESC",true)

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
		var nation=Fleet.SIDES[game.own_side if side==0 else game.enemy_side]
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

func skirmish_result():
	var op=game.ops
	var dy=C.y-450.
	var x=left+437.
	var w=minf(1020.,W-left-x)
	var won=game.mode=="win"
	header("平局" if op.draw else ("作战胜利" if won else "行动失利"),"SKIRMISH   /   RESULT",dy)
	text_at(game.MAPS[game.arena],left,210+dy,23,DULL if op.draw else GOLD if won else RUST,BOLD)
	text_at("个人战绩    /    "+Fleet.CODE[game.hero.profile],left,279+dy,21,GOLD,BOLD)
	var metrics=[["作战时间",timer_label(game.time)],["击毁敌车",str(game.kills)],["阵亡",str(op.deaths)],
		["命中 / 发射","%d  /  %d"%[game.hits,game.fired]],["整车耐久",hull_points(game.hero)+" HP"]]
	for i in metrics.size():
		var row=328+dy+i*51
		text_at(metrics[i][0],left,row,20,DULL)
		text_at(metrics[i][1],left+362,row,23,PAPER,mono,2)
		line(left,row+16,left+363,row+16)
	team_report(x,66+dy,w)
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
					label=game.Contact.OUTCOME[3-i]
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
	entry(2,left,737+dy,365,56,game.choices()[2])
	foot()

func result():
	overlay(true)
	if game.skirmish and not game.campaign:
		skirmish_result()
		return
	var won=game.mode=="win"
	var draw_match=game.skirmish and game.ops.draw
	header("平局" if draw_match else ("任务完成" if won else "行动失利"),("CAMPAIGN" if game.campaign else "SKIRMISH") if game.skirmish else ("CORRIDOR   /   "+("OPEN" if won else "CLOSED")))
	text_at(game.defeated_by,left,225,30,DULL if draw_match else (GOLD if won else RUST),BOLD)
	var story="车队可以上路了。巴斯托涅仍有一场硬仗。" if won else "第 %d 阶段    /    %s"%[game.stage+1,game.ORDER[game.stage]]
	if game.large:story="友军击毁 %d 辆    /    座车  %s"%[game.ops.friendly_kills,Fleet.CODE[game.hero.profile]]
	elif game.defense:story="守备战    /    第 %d 波"%game.wave
	if game.skirmish:
		story="%s  %d    /    %d  %s      ·      个人击毁 %d    阵亡 %d"%[("我方" if game.net and game.net.garage_mode else Fleet.SIDES[game.own_side]),game.ops.score[0],game.ops.score[1],("对方" if game.net and game.net.garage_mode else Fleet.SIDES[game.enemy_side]),game.kills,game.ops.deaths]
		if game.campaign:story=game.briefing().title+"     /     "+story
	text_at(story,left,273,21,PAPER)
	var metrics=[["作战时间",timer_label(game.time)],["击毁敌车",str(game.kills)],["命中 / 发射","%d  /  %d"%[game.hits,game.fired]],["整车耐久",hull_points(game.hero)+" HP"]]
	for i in metrics.size():
		var y=358+i*52
		text_at(metrics[i][0],left,y,20,DULL)
		text_at(metrics[i][1],left+362,y,23,PAPER,mono,2)
		line(left,y+16,left+363,y+16)
	text_at("穿甲弹",left+513,353,23,GOLD,BOLD)
	text_at("高爆命中  %d"%maxi(0,game.hits-game.hit_tally.reduce(func(a,b):return a+b,0)),left+794,353,18,PAPER,BOLD,2)
	for j in 4:
		var i=3-j
		var y=400+j*43
		text_at(game.Contact.OUTCOME[i],left+513,y,19,DULL)
		text_at(str(game.hit_tally[i]),left+794,y,21,PAPER,mono,2)
		line(left+513,y+12,left+795,y+12)
	text_at("穿甲弹命中部位",left+891,353,23,GOLD,BOLD)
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
	if game.net and game.net.garage_mode:return
	if game.skirmish:entry(2,left,737,365,56,game.choices()[2])
	elif not won and game.can_resume():entry(2,left,737,365,56,"从检查点继续","X")
	foot()

func _draw():
	W=size.x
	H=size.y
	C=size*.5
	left=roundf(W*.065)
	rects.clear()
	option_centers.clear()
	match game.mode:
		"menu":title()
		"chapter","deploy":deployment()
		"insertion":preload("res://insertion_ui.gd").draw(self,game)
		"lineup":preload("res://lineup.gd").draw(self,game)
		"pause":pause()
		"history","guide":book()
		"settings":settings()
		"win","loss","draw":result()
		"play":
			battle()
			if game.net and game.net.active:game.hangar.battle_overlay(self)
		"garage","connect","lobby","sync":game.hangar.draw(self)

func battle():pass
