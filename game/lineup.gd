extends RefCounted
## A scratch roster. Only Apply commits the two sides and their budget.
const F=preload("res://fleet.gd")
var teams=[]
var pools=[]
var limit=1
var actions=[]
var warning=""
const ROWS=5
var pages:=[0,0]

func open(g):
	teams=[g.roster_own.duplicate(),g.roster_enemy.duplicate()]
	pools=[F.pool(g.own_side,true),F.pool(g.enemy_side,true)]
	limit=3 if g.manual_enabled and g.manual_unlimited else g.budget
	warning=""
	pages=[0,0]
	for side in 2:
		if g.manual_enabled and not teams[side].is_empty():
			pages[side]=floori(maxi(0,pools[side].find(teams[side][0]))/float(ROWS))
	rebuild()
	g.cursor=0
	g.mode="lineup"

func visible_ids(side:int)->Array:
	var start=pages[side]*ROWS
	return pools[side].slice(start,start+ROWS)

func page_count(side:int)->int:
	return ceili(pools[side].size()/float(ROWS))

func rebuild():
	actions=[["limit"]]
	for side in 2:
		actions.append(["clear",side])
		for id in visible_ids(side):
			if side==0:actions.append(["seat",side,id])
			actions.append(["minus",side,id])
			actions.append(["plus",side,id])
		if page_count(side)>1:
			actions.append(["page",side,-1])
			actions.append(["page",side,1])
	actions.append(["apply"])
	actions.append(["back"])

func problem()->String:
	for side in 2:
		var tag="我方" if side==0 else "对手"
		if teams[side].is_empty():return tag+"至少需要一辆车"
		if limit<3 and F.spent(teams[side])>F.FUNDS[limit]:
			return tag+"超出预算 %d 点，减少数量或切换预算"%[F.spent(teams[side])-F.FUNDS[limit]]
	return ""

func horizontal(g,step):
	var action=actions[g.cursor]
	if action[0]=="limit":act(g,g.cursor,step)
	elif action[0]=="page":act(g,actions.find(["page",action[1],step]),step)
	elif action[0] in ["plus","minus","seat"]:
		var op="plus" if step>0 else "minus"
		g.cursor=actions.find([op,action[1],action[2]])
		act(g,g.cursor,step)
	else:g.cursor=posmod(g.cursor+step,actions.size())

func act(g,index:int,step:int):
	var a=actions[index]
	warning=""
	match a[0]:
		"limit":limit=posmod(limit+step,4)
		"clear":teams[a[1]].clear()
		"page":
			pages[a[1]]=posmod(pages[a[1]]+a[2],page_count(a[1]))
			rebuild()
			g.cursor=actions.find(a)
		"plus","minus","seat":
			var roster=teams[a[1]]
			var id=a[2]
			if a[0]=="minus":
				var slot=roster.rfind(id)
				if slot>=0:roster.remove_at(slot)
				return
			if a[0]=="seat" and id in roster:
				roster.erase(id)
				roster.push_front(id)
				return
			if roster.size()>=F.MAX_TEAM:
				warning="每队最多 %d 辆，请先移除一辆"%F.MAX_TEAM
				return
			if a[0]=="seat":roster.push_front(id)
			else:roster.append(id)
		"apply","back":
			if a[0]=="apply":
				warning=problem()
				if warning!="":return
				g.manual_enabled=true
				g.manual_unlimited=limit==3
				if limit<3:g.budget=limit
				g.manual_own.assign(teams[0])
				g.manual_enemy.assign(teams[1])
				g.free_profile=teams[0][0]
			g.mode="deploy"
			g.cursor=g.choices().find("手动编队")
			g.refresh_team()
			if a[0]=="apply":g.save_settings()

static func button(ui,g,x,y,w,h,text,accent,lit=false,fs=18):
	var hot=ui.rects.size()==g.cursor
	ui.rects.append(Rect2(x,y,w,h))
	ui.panel(x,y,w,h,ui.PAPER if hot else accent if lit else Color(accent,.13))
	ui.text_at(text,x+w*.5,y+h*.5+fs*.37,fs,ui.INK if hot or lit else accent,ui.BOLD,1)

static func draw(ui,g):
	var editor=g.lineup
	var x0=ui.C.x-698.
	var y0=ui.C.y-412.
	ui.panel(0,0,ui.W,ui.H,Color(ui.DEEP,.86))
	ui.tracked("SKIRMISH    /    ROSTER",x0,y0+24,15,3,ui.GOLD)
	ui.text_at("手动编队",x0,y0+87,47,ui.PAPER,ui.BOLD)
	ui.text_at("每方  1 至 12 辆    /    点击座车标记选择驾驶车型",x0+240,y0+79,20,ui.DULL)
	var label="不限点数" if editor.limit==3 else "%d 点"%F.FUNDS[editor.limit]
	button(ui,g,x0+1074,y0+31,322,61,"双方预算     ‹   "+label+"   ›",ui.GOLD,false,21)
	for side in 2:
		var x=x0+side*712.
		var y=y0+125.
		var tint=ui.CYAN if side==0 else ui.RUST
		var team=editor.teams[side]
		var cost=F.spent(team)
		var over=editor.limit<3 and cost>F.FUNDS[editor.limit]
		ui.panel(x,y,684,540,Color(ui.DEEP,.86))
		ui.panel(x,y,684,3,tint)
		ui.text_at(("我方    /    " if side==0 else "对手    /    ")+F.EXTENDED_SIDES[g.own_side if side==0 else g.enemy_side],x+22,y+51,25,tint,ui.BOLD)
		ui.text_at("%d 辆     ·     %d 点"%[team.size(),cost],x+549,y+50,23,ui.RUST if over else ui.PAPER,ui.BOLD,2)
		button(ui,g,x+576,y+17,88,45,"清空",ui.DULL)
		var i=0
		for id in editor.visible_ids(side):
			var top=y+80.+i*75.
			var count=team.count(id)
			var seat=side==0 and team.size()>0 and team[0]==id
			if count>0:ui.panel(x,top,684,72,Color(tint,.085))
			ui.line(x+20,top,x+664,top,ui.hair)
			ui.text_at(F.CODE[id],x+22,top+31,22,ui.PAPER if count>0 else ui.DULL,ui.BOLD)
			ui.text_at("%d 点     %d HP     %d km/h     单发 %d"%[F.COST[id],F.HP[id],F.SPEED[id],roundi(F.BASE_DAMAGE*F.HIT[id])],x+22,top+57,16,ui.DULL)
			if side==0:button(ui,g,x+350,top+13,126,46,"我的座车" if seat else "设为座车",ui.GOLD,seat,17)
			button(ui,g,x+498,top+12,48,48,"−",tint,false,25)
			ui.text_at(str(count),x+581,top+44,23,tint if count else ui.DULL,ui.BOLD,1)
			button(ui,g,x+616,top+12,48,48,"+",tint,false,25)
			i+=1
		if editor.page_count(side)>1:
			button(ui,g,x+20,y+470,114,48,"‹  上页",tint)
			ui.text_at("第 %d / %d 页     ·     共 %d 款"%[editor.pages[side]+1,editor.page_count(side),editor.pools[side].size()],x+342,y+503,18,ui.PAPER,ui.BOLD,1)
			button(ui,g,x+550,y+470,114,48,"下页  ›",tint)
	ui.text_at("选中车型后，按左右键可连续增减。按 Esc 放弃本次调整。",x0,y0+724,19,ui.DULL)
	var msg=editor.warning if editor.warning!="" else editor.problem()
	ui.text_at(msg if msg!="" else "扩展车库含战后与试验车型。战役沿用二战车表。",x0,y0+776,21,ui.RUST if msg!="" else ui.CYAN,ui.BOLD)
	button(ui,g,x0+1134,y0+701,262,79,"应用编队",ui.GOLD,editor.problem()=="",24)
	button(ui,g,x0+914,y0+701,198,79,"取消",ui.PAPER,false,22)
