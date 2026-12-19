extends "res://campaign_field.gd"
## A mission chooses its recommendations. The player's platoon orders stay
## independent, so an order to defend the rear never moves the objective.
const PHASES={
	"anchor":3,"parcel":3,"pair":3,"escort":2,"balance":3,
	"inspect":3,"link":3,"lamps":3,"station":2,"power":3,
	"survey":3,"beacon":3,"aid":3,"rescue":2,"rally":3,"ferry":5,
}
const SOUTH=[0,1]
const NORTH=[2,3]
const ALL=[0,1,2,3]
const SURVEY_RADIUS=80.
const SURVEY_SPEED=3.
var phase:=0
var branch:=-1
var north_site:=-1
var medal_earned:=false
var carrying:=false
var visited:=[false,false,false,false]
var duty:=0.
var _inspection:=[0.,0.,0.,0.]
var _aid_site:=-1
var _personal_kill:=false
var _knocked_out:=false
var _contact:=Vector3.ZERO
var _radio_at:=0.
var _escort_safe:=true
var _issuing_order:=false
var _unbroken:=true
var _best_held:=0
var _detour:=false
var _repaired:=false
var _rally_score:=0
var _next_threat:=0.
var _home:Vector3
var _won:=false

func setup(game):
	super.setup(game)
	mission=Book.get_mission(g.own_side,g.chapter)
	kind=mission.kind
	_home=point(BASE)
	if kind in ["station","rescue"]:_point_to(1)
	elif kind=="survey":_point_to(2)
	if kind=="escort":
		for u in _crews:
			if u.ally:
				marked_unit=u
				_field_order(u,0,remaining,-1,true)
				break
	elif kind=="station":_wingman(1,70.)
	elif kind=="rally":_wingman(_recommended(SOUTH),70.)
	g.radio=mission.title+"    /    "+mission_line()
	g.radio_time=6.

func _timeout():
	g.finish_battle(false,"时间到   /   "+mission.title)

func _phase(next:int,message:String):
	phase=next
	duty=0.
	if not assisted:
		var next_site:=_recommended(objective_sites())
		if next_site>=0:_point_to(next_site)
	if not message.is_empty():g.message(message,5.)

func _line(site:int,next:int):
	_start_line(site)
	_phase(next,"")

func defeated(victim,source,credited,abandoned:=false):
	if respawns.has(victim):return
	super.defeated(victim,source,credited,abandoned)
	if victim==marked_unit:
		if kind=="balance":
			_knocked_out=source!=null and not source.enemy
			_personal_kill=_knocked_out and credited
			marked_unit=null
			if _knocked_out:g.message("指挥车已击毁。全队累计击毁四辆后返回己方站。",4.)
		elif kind=="escort":
			_escort_safe=false
			_field_order(marked_unit,0,remaining,-1,true)
			_phase(0,"联络车损失。替补车将从基地出发，返回 A 会合。")
	if victim!=g.hero:return
	_aid_site=-1
	if carrying:
		carrying=false
		if kind=="aid" and phase==2:
			_phase(2,"转运中断。防线仍在，回原站领取剩余物资。")
			return
		_detour=false
		branch=-1
		north_site=-1
		_phase(0,"运送中断。重新部署后回到接应点。")
		if kind=="rescue":_point_to(1)

func issue(key,marker=null):
	# The liaison follows the convoy route even when the player sends the
	# rest of the platoon ahead or posts a single tank to cover a flank.
	_issuing_order=true
	super.issue(key,marker)
	_issuing_order=false

func friends():
	var units:Array=super.friends()
	if _issuing_order and kind=="escort":units.erase(marked_unit)
	return units

func supply_drop():
	# The skirmish clock expires before control is sampled. Let _aid verify
	# that this last tick of the handover was secure before issuing supplies.
	if kind=="aid" and _aid_site>=0:return
	super.supply_drop()

func support():
	if kind!="aid" or phase>0:
		super.support()
		return
	if not g.hero.alive or _aid_site>=0:return
	var post:=_post()
	if post not in SOUTH:
		g.event("先到己方 A 或 B 站")
		return
	_aid_site=post
	reinforcements-=1
	support_eta=12.
	g.message(LETTERS[post]+" 收到请求。请留在圈内直到交接完成。",4.)

func _aid(dt:float,post:int)->bool:
	if phase==0:
		if _aid_site<0:return false
		if post!=_aid_site:
			support_eta=0.
			_aid_site=-1
			reinforcements+=1
			g.event("交接中断   /   重新按 6 呼叫",2)
		elif support_eta<=0.:
			branch=_aid_site
			_aid_site=-1
			super.supply_drop()
			_line(branch,1)
	elif phase==1:
		if _hold_line(dt):
			carrying=true
			_phase(2,"追兵已退。把剩余物资送到 "+LETTERS[1-branch]+"。")
	elif not carrying:
		if post==branch:
			carrying=true
			_phase(2,"已重新装车。把物资送到 "+LETTERS[1-branch]+"。")
	else:return post==1-branch
	return false

func _defense(dt:float,post:int)->bool:
	if defending:
		if not _hold_line(dt):return false
		if kind=="anchor":
			north_site=branch^2
			_wingman(north_site,65.)
			_phase(2,"防守完成。沿原线路反攻 "+LETTERS[north_site]+"。")
		elif kind=="ferry":
			if phase==1:
				_wingman(1-branch,70.)
				_phase(2,"第一批已撤离。换防 "+LETTERS[1-branch]+"。")
			else:_phase(4,"最后一班渡船已离岸。返回南部基地。")
		else:return true
		return false
	match kind:
		"anchor":
			if phase==0 and post in SOUTH:
				branch=post
				_line(post,1)
			elif phase==2:return post==north_site
		"station":
			if post==1:_line(post,1)
		"lamps":
			if phase==0:
				if post in SOUTH:visited[post]=true
				if visited[0] and visited[1]:_phase(1,"南站已接通。前往 C 或 D 建立前哨。")
			elif post in NORTH:
				north_site=post
				visited[post]=true
				_line(post,2)
		"ferry":
			if phase==0 and post in SOUTH:
				branch=post
				_line(post,1)
			elif phase==2 and post==1-branch:_line(post,3)
			elif phase==4:return g.hero.alive and _base_range()<=40
	return false

func _transport(dt:float,post:int)->bool:
	if phase==0 and post in SOUTH:
		branch=post
		carrying=true
		if kind=="parcel":
			_phase(1,"已取到邮袋。送往 "+LETTERS[1-branch]+" 转交。")
		else:_phase(1,"已装载信号弹。到 C 或 D 发射。")
	elif phase==1 and kind=="parcel" and post==1-branch:
		_counterattack(post,[post^2],2,42.)
		_phase(2,"译文到手。送到 C 或 D 任一观察所。")
	elif phase==1 and kind=="beacon" and post in NORTH:
		# A single station must complete the transmission.
		if north_site!=post:
			north_site=post
			duty=0.
		duty+=dt
		if duty+TIME_EPSILON>=8.:
			carrying=false
			_counterattack(1-branch,[post],2,55.)
			_phase(2,"信号已发出。从 "+LETTERS[1-branch]+" 突围。")
	elif phase==2:
		return post in NORTH if kind=="parcel" else post==1-branch
	return false

func _rescue(post:int)->bool:
	if phase==0:
		if post==1:
			carrying=true
			_counterattack(-1,[0,1],2,45.)
			_phase(1,"车组已上车。直返南部基地，或绕道 A 整修。")
		return false
	if post==0 and not _detour:
		_detour=true
		if not _repaired:
			_repaired=true
			g.max_reload*=g.hero.service_gear()
			g.hero.heal(1.)
			_refill()
			g.event("补给完成   /   长按 R 修复失效部件" if g.hero.failed() else "整修完成   /   护送车组返回基地",1)
	return carrying and g.hero.alive and _base_range()<=40

func _escort(post:int)->bool:
	if not marked_unit or not marked_unit.alive:return false
	var target:=0 if phase==0 else 2
	if post!=target or marked_unit.position.distance_squared_to(locations[target])>RADIUS*RADIUS:return false
	if phase==1:return true
	_field_order(marked_unit,2,remaining,-1,true)
	_counterattack(2,[3],2,58.)
	_phase(1,"已和 %d 号联络车会合。掩护它进入 C。"%marked_unit.code)
	return false

func _hunt(post:int)->bool:
	if phase==0:
		if post not in SOUTH:return false
		branch=post
		_phase(1,"监听站上线。指挥车每 9 秒发报一次。")
	if phase==1:
		if not _knocked_out:
			if not marked_unit:
				var nearest:=INF
				for u in _crews:
					if not u.alive or not u.enemy:continue
					var dist:float=u.position.distance_squared_to(g.hero.position)
					if dist<nearest:
						nearest=dist
						marked_unit=u
				_radio_at=0.
			if marked_unit:
				if g.time>=_radio_at:
					_contact=marked_unit.position
					_radio_at=g.time+9.
				elif marked_unit.spotted>0.:_contact=marked_unit.last_seen
		elif score[0]>=4:
			_phase(2,"监听任务完成。返回任一己方站报到。")
	return phase==2 and post>=0

func _survey(dt:float,post:int)->bool:
	if phase==2:
		if kind=="inspect":return g.hero.alive and _base_range()<=40
		return post in SOUTH
	var site:=post
	if kind=="survey":
		if not g.hero.alive or absf(g.hero.speed)>SURVEY_SPEED:return false
		site=-1
		for i in NORTH:
			if g.hero.position.distance_squared_to(locations[i])<=SURVEY_RADIUS*SURVEY_RADIUS:site=i
		if site<0:return false
	elif post not in SOUTH:return false
	if visited[site]:return false
	_inspection[site]+=dt
	if _inspection[site]+TIME_EPSILON<5.:return false
	_inspection[site]=5.
	visited[site]=true
	if phase==0:
		var other:=site^1
		if kind=="inspect":_counterattack(other,[other^2],2,60.)
		_phase(1,LETTERS[site]+" 已登记。下一站 "+LETTERS[other]+"。")
	else:_phase(2,"带回两份报告。返回南部基地。" if kind=="inspect" else "测绘完成。到己方南站交卷。")
	return false

func _connected()->bool:
	if kind=="link":return _secure(branch) and _secure(north_site)
	return (_secure(0) or _secure(1)) and (_secure(2) or _secure(3))

func _network(dt:float,post:int)->bool:
	var count:=_held()
	if kind=="pair":_best_held=maxi(_best_held,count)
	if phase==0:
		if post not in SOUTH:return false
		branch=post
		if kind=="link":north_site=branch^2
		_phase(1,"南站已接通。推进至 "+(LETTERS[north_site] if kind=="link" else "C 或 D")+"。")
		return false
	if phase==1:
		if post not in NORTH or kind=="link" and post!=north_site:return false
		north_site=post
		_phase(2,"北站接通。注意南端防御。")
		if kind=="link":_counterattack(branch,[north_site^1],3,58.)
	if not _connected():
		if duty>0.:_unbroken=false
		return false
	if kind=="power":
		_best_held=maxi(_best_held,count)
		if duty<60. and duty+count*dt>=60.:
			_counterattack(branch,[north_site^1],3,50.)
			g.message("供电过半。敌车正在接近南站。",4.)
		duty+=count*dt
		return duty+TIME_EPSILON>=120.
	duty+=dt
	return duty+TIME_EPSILON>=(30. if kind=="link" else 15.)

func _rally(dt:float,post:int)->bool:
	if phase<2:
		if post not in (SOUTH if phase==0 else NORTH):return false
		if occupied[post]<2:
			if g.time>=_next_threat:
				_wingman(post,32.)
				_next_threat=g.time+12.
			return false
		if phase==0:
			branch=post
			_phase(1,"南站会合。带一辆友车夺下 C 或 D。")
			_wingman(_recommended(NORTH),75.)
		else:
			north_site=post
			_rally_score=score[0]
			_phase(2,"守住桥头 20 秒，击毁至少一辆敌车。")
			_next_threat=0.
	else:
		if g.time>=_next_threat:
			_counterattack(north_site,[north_site^1],3,36.)
			_next_threat=g.time+20.
		if post==north_site:duty+=dt
		return post==north_site and duty+TIME_EPSILON>=20. and score[0]>_rally_score
	return false

func _objective(dt:float)->bool:
	var post:=_post()
	match kind:
		"anchor","station","lamps","ferry":return _defense(dt,post)
		"parcel","beacon":return _transport(dt,post)
		"pair","link","power":return _network(dt,post)
		"inspect","survey":return _survey(dt,post)
		"balance":return _hunt(post)
		"escort":return _escort(post)
		"aid":return _aid(dt,post)
		"rescue":return _rescue(post)
		"rally":return _rally(dt,post)
	return false

func _challenge()->bool:
	match kind:
		"anchor","aid","ferry":return min_integrity>=60.
		"parcel","survey":return deaths==0
		"pair":return _best_held>=3
		"escort":return _escort_safe
		"balance":return _personal_kill
		"inspect":return g.time<=240.
		"link":return _unbroken
		"lamps":return _held()>=3
		"station":return g.kills>=5
		"power":return _best_held>=4
		"beacon":return g.time<=300.
		"rescue":return _detour
		"rally":return g.kills>=3
	return false

func update(dt):
	if g.mode!="play":return
	super.update(dt)
	if g.mode=="play" and _objective(dt):
		_won=true
		medal_earned=_challenge()
		g.finish_battle(true,mission.title+"   /   任务完成")

# The suggested destination can be a branch, a return to base or an
# intermittent contact. It is separate from the selected platoon marker.
func objective_sites()->Array:
	if defending:return [defend_site]
	match kind:
		"anchor":return SOUTH if phase==0 else [north_site]
		"parcel":return SOUTH if phase==0 else [1-branch] if phase==1 else NORTH
		"beacon":return SOUTH if phase==0 else NORTH if phase==1 else [1-branch]
		"station":return [1]
		"rescue":return [1] if phase==0 else [] if _detour else [0]
		"inspect":
			if phase==2:return []
			return SOUTH if phase==0 else [1 if visited[0] else 0]
		"survey":
			if phase==2:return SOUTH
			return NORTH if phase==0 else [3 if visited[2] else 2]
		"escort":return [0 if phase==0 else 2]
		"balance":
			if phase==0:return SOUTH
			if phase==1:return NORTH if _knocked_out else []
			return ALL
		"pair","power","link":
			if phase==0:return SOUTH
			if phase==1:return [north_site] if kind=="link" else NORTH
			if kind=="link":
				if not _secure(branch):return [branch]
				if not _secure(north_site):return [north_site]
				return [branch,north_site]
			if not (_secure(0) or _secure(1)):return SOUTH
			if not (_secure(2) or _secure(3)):return NORTH
			return ALL
		"lamps":
			if phase==0:
				if visited[0]:return [1]
				if visited[1]:return [0]
				return SOUTH
			return NORTH
		"rally":return SOUTH if phase==0 else NORTH if phase==1 else [north_site]
		"aid":
			if phase==0:return SOUTH if _aid_site<0 else [_aid_site]
			return [1-branch if carrying else branch]
		"ferry":return SOUTH if phase==0 else [] if phase==4 else [1-branch]
	return []

func _recommended(options:Array)->int:
	if options.is_empty():return -1
	if options.size()==1:return options[0]
	var pick:=-1
	var best:=INF
	for i in options:
		var gap:float=g.hero.position.distance_to(locations[i])
		# Suggest the closest secure drop-off, but allow either branch.
		if gap>RADIUS and not _secure(i) and (phase==2 or kind=="balance"):gap+=260.
		if gap<best:
			best=gap
			pick=i
	return pick

func _at_home_stage()->bool:
	return kind=="inspect" and phase==2 or kind=="rescue" and phase==1 or kind=="ferry" and phase==4

func objective_pos()->Vector3:
	if _at_home_stage():return _home
	if kind=="balance" and phase==1 and marked_unit:return _contact
	var i:=_recommended(objective_sites())
	return locations[i] if i>=0 else g.hero.position

func objective_tag()->String:
	if _at_home_stage():return "撤离   南部基地"
	if kind=="balance" and phase==1 and not _knocked_out:
		return "指挥车 %d   电台定位"%marked_unit.code if marked_unit else "等待电台定位"
	var i:=_recommended(objective_sites())
	if i<0:return "任务目标"
	if kind=="escort" and marked_unit:return "%s   护送 %d"%[LETTERS[i],marked_unit.code]
	return LETTERS[i]+"  "+NAMES[i]

func stage_text()->String:
	return "阶段 %d / %d"%[phase+1,PHASES[kind]]

func mission_line()->String:
	if _won:return "各阶段任务已完成"
	if defending:
		var status:="守"
		if not _secure(defend_site):status="夺回"
		elif _inside()!=defend_site:status="回防"
		elif wave_left<=TIME_EPSILON:status="清场"
		return "%s %s  第%d/%d波  %ds  击毁%d/%d"%[status,LETTERS[defend_site],wave,wave_count,ceili(wave_left-TIME_EPSILON),defense_kills,required_kills]
	var elapsed:=floori(duty+TIME_EPSILON)
	match kind:
		"anchor":return "在 A 或 B 架设电话线" if phase==0 else "亲自拿下 "+LETTERS[north_site]+" 站"
		"station":return "在 B 南水塔建立防线"
		"ferry":return "前往 A 或 B 建立第一防区" if phase==0 else "返回基地接应渡船" if phase==4 else "换防 "+LETTERS[1-branch]+" 站"
		"parcel":return "在 A 或 B 领取邮袋" if phase==0 else "前往 "+LETTERS[1-branch]+" 转交邮袋" if phase==1 else "把译文送到 C 或 D"
		"beacon":
			if phase==0:return "在 A 或 B 装载信号弹"
			if phase==1:return "在 C 或 D 发射   %d / 8 s"%elapsed
			return "向 "+LETTERS[1-branch]+" 突围"
		"balance":
			if phase==0:return "在 A 或 B 建立监听站"
			if phase==2:return "返回任一己方据点报到"
			return ("指挥车已毁" if _knocked_out else "追击指挥车")+"   全队击毁 %d / 4"%score[0]
		"escort":return "在 A 与联络车会合" if phase==0 else "护送联络车一同进入 C"
		"inspect","survey":
			if phase==2:return "返回南部基地交报告" if kind=="inspect" else "到己方 A 或 B 交卷"
			var start:=0 if kind=="inspect" else 2
			return ("巡查" if start==0 else "测绘")+"   %s %d/5 s    %s %d/5 s"%[LETTERS[start],floori(_inspection[start]+TIME_EPSILON),LETTERS[start+1],floori(_inspection[start+1]+TIME_EPSILON)]
		"link","pair","power":
			if phase==0:return "先拿下 A 或 B 南站"
			if phase==1:return "接通北站 "+(LETTERS[north_site] if kind=="link" else "C 或 D")
			var prefix:="断线  " if not _connected() else ""
			if kind=="power":return prefix+"供电  %d/120   +%d/s"%[elapsed,_held() if _connected() else 0]
			return prefix+("守住 %s%s   %d/30 s"%[LETTERS[branch],LETTERS[north_site],elapsed] if kind=="link" else "南北联防  %d/15 s"%elapsed)
		"lamps":return "亲自接通 A、B   %d / 2"%visited.count(true) if phase==0 else "在 C 或 D 点亮前哨"
		"aid":
			if phase==2 and not carrying:return "到 "+LETTERS[branch]+" 站重新装车"
			if phase==2:return "把物资送到 "+LETTERS[1-branch]+" 站"
			return "留在交接区   %d s"%ceili(support_eta) if _aid_site>=0 else "在己方 A 或 B 按 6 接应"
		"rescue":return "返回南部基地   %d m"%_base_range() if carrying else "在己方 B 接人"
		"rally":
			if phase<2:return "在 A 或 B 与友车会合" if phase==0 else "与友车一同拿下 C 或 D"
			return "守 %s   %d/20 s   击毁 %d/1"%[LETTERS[north_site],mini(20,elapsed),score[0]-_rally_score]
	return mission.goal

func hint_line()->String:
	if defending:
		if not owned[defend_site]:return "夺回守点，防线耗尽前仍能挽回。"
		if not _secure(defend_site):return "清除圈内敌车，阻止防线受损。"
		if _inside()!=defend_site:return "本车返回防区，继续累计驻守时间。"
		if pressure>0:return "击退百米内交火的敌车，解除压制。"
		if wave_left<=TIME_EPSILON:return "清场并补足全队击毁数。"
		return "多守一站可在换波时修复防线。"
	match kind:
		"anchor":
			if phase==0:return "A 到 C 多急弯，初次可走 B 到 D。"
			return "沿西路掩护队友穿过树篱缺口。" if branch==0 else "从磨坊北上，注意牧场侧翼。"
		"parcel":return "运输途中阵亡，需重新领取邮袋。"
		"pair":return "南北各稳控至少一站，累计十五秒。"
		"escort":return "联络车被毁，替补车会从基地出发。" if _escort_safe else "回到 A 接上替补车。" if phase==0 else "保护联络车，清除 C 站守军。"
		"balance":return "电台每九秒更新一次指挥车位置。" if phase<2 else "稳控一处据点并驾车入圈。"
		"inspect":return "在己方站内停留，注意第二站的截击。"
		"link":return "留车守住南端，断线后可重新接通。"
		"lamps":return "南站任选顺序，再到北站建立防线。"
		"station":return "派车控制 A，换波时可抢修防线。"
		"power":return "稳控南北至少各一站，每站每秒供一格。"
		"survey":return "距站 80 米内减速至 10 公里每小时。" if phase<2 else "南站失守时先夺回一处据点。"
		"beacon":return "在同一北站发射，阵亡后重新装载。" if phase<2 else "信号已发出，返回另一处南站。"
		"aid":return "交接需守圈十二秒，遇袭后重新呼叫。" if phase==0 else "保持物资完好，到另一处南站卸车。"
		"rescue":return "途经 A 可整修一次，换车需重新接人。"
		"rally":return "按 3 让车队推进，两车一起进圈。"
		"ferry":return "两处防区各自计时，守完后撤回基地。"
	return mission.goal

func challenge_line()->String:
	var label:String=mission.challenge
	if _won:return label
	match kind:
		"anchor","ferry","aid":return label+"   最低 %d%%"%floori(min_integrity)
		"pair","power":return label+"   最多 %d 站"%_best_held
		"station","rally":return label+"   当前 %d 辆"%g.kills
		"inspect","beacon":return label+"   用时 %d 秒"%floori(g.time)
		"lamps":return label+"   当前 %d 站"%_held()
		"parcel","survey","link","escort":return label+("   保持中" if _challenge() else "   已中断")
		"balance":
			if not _knocked_out:return label
		"rescue":
			if not _detour:return label
	return label+("   已满足" if _challenge() else "   已中断")
