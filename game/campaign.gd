extends "res://skirmish.gd"
## Chapter objectives share the free battle's roster, clocks and field services.
const Book=preload("res://chapters.gd")
var mission:Dictionary
var kind:String
var carrying:=false
var visited:=[false,false,false,false]
var duty:=0.
var _inspection:=[0.,0.]
var _aid_site:=-1
var _pressure_at:=0.


func setup(game):
	super.setup(game)
	mission=Book.get_mission(g.own_side,g.chapter)
	kind=mission.kind
	if kind in ["station","rescue"]:_point_to(1)
	if kind in ["escort","station"]:
		# One car heads for the rendezvous from the start, still controllable.
		for u in _crews:
			if u.ally:
				_dispatch(u,selected,false)
				break
	g.radio=mission.title+"   /   "+mission.goal
	g.radio_time=8.


func _point_to(i:int):
	selected=i
	goal=locations[i]
	g.zone_range=g.hero.position.distance_to(goal)


func _timeout():
	g.finish_battle(false,"时间到   /   "+mission.title)


func _inside() -> int:
	if g.hero.alive:
		for i in 4:
			if g.hero.position.distance_squared_to(locations[i])<=RADIUS*RADIUS:return i
	return -1


func _post() -> int:
	var i:=_inside()
	return i if _secure(i) else -1


func _secure(i:int) -> bool:
	return i>=0 and owned[i] and not contested[i]


func _held() -> int:
	var n:=0
	for i in 4:
		if _secure(i):n+=1
	return n


func _base_range() -> int:
	return roundi(Vector2(g.hero.position.x,g.hero.position.z).distance_to(BASE))


func defeated(victim,source,credited):
	super.defeated(victim,source,credited)
	if victim!=g.hero:return
	_aid_site=-1
	if carrying:
		carrying=false
		duty=0.
		_point_to(1 if kind=="rescue" else 0)
		g.message("运送中断。重新部署后返回接应点。",4.)


func support():
	if kind!="aid":
		super.support()
		return
	if _aid_site>=0:return
	_aid_site=_post()
	if _aid_site<0:
		g.event("请先进入己方据点")
		return
	reinforcements-=1
	support_eta=12.
	g.message(LETTERS[_aid_site]+" 收到接应请求。留在圈内等待交接。",4.)


func _pressure(site:int):
	if site<0 or g.time<_pressure_at:return
	_pressure_at=g.time+32.
	var nearest=null
	var dist:=INF
	for u in _crews:
		if not u.alive or not u.enemy or u.engaged or _crews[u].returning:continue
		var d:float=u.position.distance_squared_to(locations[site])
		if d<dist:
			dist=d
			nearest=u
	if nearest:_dispatch(nearest,site,false)


func _carry(target:int,line:String):
	carrying=true
	if target>=0:_point_to(target)
	g.message(line,4.)


func _objective(dt:float) -> bool:
	var site:=_inside()
	var post:=site if _secure(site) else -1
	match kind:
		"anchor":
			if post in [0,1]:duty+=dt
			return duty>=14.
		"parcel":
			if not carrying and post==0:_carry(1,"信件已装车。请送达 B。")
			return carrying and site==1
		"pair":
			if post>=0 and _held()>=2:duty+=dt
			return duty>=12.
		"escort":
			if post==0 and occupied[0]>=2:duty+=dt
			return duty>=8.
		"balance":
			return score[0]>=4 and post>=0
		"inspect":
			if post in [0,1] and not visited[post]:
				_inspection[post]+=dt
				if _inspection[post]>=5.:
					visited[post]=true
					_point_to(1-post)
					g.event(LETTERS[post]+"   已登记",1)
			return visited[0] and visited[1]
		"link":
			if post>=0 and _secure(post ^ 2):duty+=dt
			return duty>=18.
		"lamps":
			for i in 4:
				if _secure(i):visited[i]=true
			if post>=0:duty+=dt
			return visited.count(true)>=3 and duty>=8.
		"station":
			if post==1:
				duty+=dt
				_pressure(1)
			return duty>=28.
		"power":
			if post>=0:duty+=dt*_held()
			return duty>=60.
		"survey":
			if site>=0 and not visited[site]:
				visited[site]=true
				g.event(LETTERS[site]+"   地标已登记",1)
				for offset in range(1,4):
					var next:=(site+offset)%4
					if not visited[next]:
						_point_to(next)
						break
			return visited.count(true)>=3
		"beacon":
			if not carrying and post in [0,1]:
				_carry(post+2,"接到信号。抵达 C 或 D 驻留 5 秒，按 3 让友车同行。")
			if carrying and site in [2,3]:duty+=dt
			return duty>=5.
		"aid":
			if _aid_site<0:return false
			if post!=_aid_site:
				support_eta=0.
				_aid_site=-1
				reinforcements+=1
				g.event("交接中断   /   重新按 6 呼叫",2)
				return false
			return support_eta<=0.
		"rescue":
			if not carrying and post==1:
				_carry(-1,"车组已上车。返回南侧出发地。")
			return carrying and g.hero.alive and _base_range()<=40
		"rally":
			return post>=0 and occupied[post]>=2 and _held()>=2
		"ferry":
			if post in [0,1]:
				duty+=dt
				_pressure(post)
			return duty>=36. and score[0]>=2
	return false


func update(dt):
	super.update(dt)
	if g.mode=="play" and _objective(dt):
		g.finish_battle(true,mission.title+"   /   任务完成")


func mission_line() -> String:
	match kind:
		"anchor":return "驻留 A 或 B    %d / 14 s"%int(duty)
		"parcel":return "送达 B" if carrying else "在己方 A 取件"
		"pair":return "控制 %d / 2 点   驻留 %d / 12 s"%[mini(2,_held()),int(duty)]
		"escort":return "与友车同守 A    %d / 8 s"%int(duty)
		"balance":return "回己方据点报到" if score[0]>=4 else "全队击毁    %d / 4"%score[0]
		"inspect":return "巡访 A   %d / 5 s     B   %d / 5 s"%[int(_inspection[0]),int(_inspection[1])]
		"link":return "驻守 AC 或 BD    %d / 18 s"%int(duty)
		"lamps":return "亮灯 %d / 3   驻守 %d / 8 s"%[mini(3,visited.count(true)),mini(8,int(duty))]
		"station":return "本车守 B    %d / 28 s"%int(duty)
		"power":return "驻点供电    %d / 60    +%d/s"%[int(duty),_held() if _post()>=0 else 0]
		"survey":return "到访不同据点    %d / 3"%visited.count(true)
		"beacon":return "送至 C 或 D    %d / 5 s"%int(duty) if carrying else "在己方 A 或 B 取信号"
		"aid":return "接应中   %d s"%ceili(support_eta) if _aid_site>=0 else "在己方据点按 6 呼叫"
		"rescue":return "返回南部出发地    %d m"%_base_range() if carrying else "在己方 B 接人"
		"rally":return "同驻一处   控制 %d / 2 点"%mini(2,_held())
		"ferry":return "守 A 或 B %d / 36 s   击毁 %d / 2"%[mini(36,int(duty)),mini(2,score[0])]
	return mission.goal
