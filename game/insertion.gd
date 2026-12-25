extends RefCounted
## Opening deployment only. The match is already assembled but has no ticks yet.
## All coordinates are on the actual navigation grid. Picking a location never
## advances the match RNG or changes a relay's ownership.
const FRONT=65.
const REAR_MARGIN=50.
const SIDE_MARGIN=30.
var REAR:=570.
var SIDE:=450.
const WATER_MARGIN=10.
const CUSTOM=4
const CONFIRM=5
const BACK=6
const PIN_RADIUS=19.
var points:Array[Vector3]=[]
var choice:=-1
var position:=Vector3.INF
var target:=0
var note:=""
var paper:=Rect2()
var boxes:Array[Rect2]=[]
var pins:Array[Vector2]=[]
var confirm:=Rect2()
var back:=Rect2()
var hot:=-1
var north:=false
# The opening plan. Only a captain edits it. Teammates see the captain's copy.
const Plan=preload("res://plan.gd")
var plan:=Plan.new()
var shown=null
var leads:=true
var active:=0
var chips:Array[Rect2]=[]
var cards:Array[Rect2]=[]
var task_boxes:Array[Rect2]=[]
var stance_boxes:Array[Rect2]=[]
var site_boxes:Array=[]
var seats:Array=[]
var hot_order:=[]

func _measure(game):
	REAR=game.limits.y-REAR_MARGIN
	SIDE=game.limits.x-SIDE_MARGIN

# The host also validates its guests, so test the vehicle that will deploy.
func _inside(game,q:Vector2,from_north:bool,tank=null)->bool:
	_measure(game)
	var depth:float=-q.y if from_north else q.y
	if not q.is_finite() or absf(q.x)>SIDE:return false
	if game.arena==7:
		if absf(q.y)>REAR or not game.field.territory(q,from_north):return false
	elif depth<FRONT or depth>REAR:return false
	if tank==null:tank=game.hero
	if tank.naval and game.sea:return not game.sea.solid(q,from_north)
	if game.arena==9 and game.field.wet(q.x,q.y):return false
	if game.arena==8:return not game.field.city.protected(q)
	if game.arena==7:return game.field.sand(q.x,q.y)>=WATER_MARGIN
	return game.arena!=5 or q.x>=game.field.shore(q.y)+WATER_MARGIN

func _clear(game,tank,q:Vector2,from_north:bool)->bool:
	if not _inside(game,q,from_north,tank):return false
	if tank.naval and game.sea:
		for u in game.units:
			if u==tank or not u.naval:continue
			var room:float=220. if u.enemy!=tank.enemy else 30.
			if q.distance_squared_to(Vector2(u.position.x,u.position.z))<room*room:return false
		return true
	var cell:=Vector2i((q/3.).round())
	# Reserve room for the hull, including the Maus, at every heading.
	for x in range(cell.x-1,cell.x+2):
		for z in range(cell.y-1,cell.y+2):
			if game.grid.is_point_solid(Vector2i(x,z)):return false
	for u in game.units:
		if u==tank:continue
		var limit:float=game.ops.SAFE_RADIUS if u.enemy!=tank.enemy else 10.
		if q.distance_squared_to(Vector2(u.position.x,u.position.z))<limit*limit:return false
	return true

func _find(game,tank,wanted:Vector2,radius:int,from_north:bool)->Vector3:
	var origin:=(wanted/3.).round()*3.
	var best:=Vector2.INF
	var closest:=float(radius*radius)+.01
	# Visit concentric squares and stop once the next ring cannot be closer.
	for ring in range(ceili(radius/3.)+1):
		if ring>0 and ring*3.-1.5>sqrt(closest):break
		for x in range(-ring,ring+1):
			for y in range(-ring,ring+1):
				if absi(x)!=ring and absi(y)!=ring:continue
				var q:=origin+Vector2(x,y)*3.
				var d:=wanted.distance_squared_to(q)
				if d>=closest or not _clear(game,tank,q,from_north):continue
				closest=d
				best=q
	if not best.is_finite():return Vector3.INF
	return game.field.pos(best.x,best.y)

# A preset may move a few metres to keep trees out of the initial
# chase camera. A manually placed pin always honours the nearest safe cell.
func _approach(game,tank,index:int,from_north:bool)->Vector3:
	var site:Vector2=game.ops.SITES[index]
	var wanted:=site.move_toward(game.ops._north if from_north else game.ops.BASE,54.)
	var first:=_find(game,tank,wanted,42,from_north)
	if not first.is_finite():return first
	var trees:=PackedVector2Array()
	var origin:=Vector2(first.x,first.z)
	for group in [game.field.tree_points,game.field.small_trees]:
		for tree:Vector2 in group:
			if origin.distance_squared_to(tree)<36.*36.:trees.append(tree)
	var reach:float=9.25*tank.framing
	for offset in [Vector2.ZERO,Vector2(3,0),Vector2(-3,0),Vector2(0,3),Vector2(0,-3),
			Vector2(6,0),Vector2(-6,0),Vector2(0,6),Vector2(0,-6),Vector2(6,6),
			Vector2(-6,6),Vector2(6,-6),Vector2(-6,-6),Vector2(9,0),Vector2(-9,0)]:
		var point:Vector2=origin+offset
		if point.distance_to(site)<game.ops.RADIUS+2. or not _clear(game,tank,point,from_north):continue
		var eye:=point+(point-site).normalized()*reach
		var clear:=true
		for tree in trees:
			if eye.distance_squared_to(tree)<6.*6. or point.distance_squared_to(tree)<4.*4.:
				clear=false
				break
		if clear:return game.field.pos(point.x,point.y)
	return first

func _preset(game,tank,index:int,from_north:bool)->Vector3:
	if tank.naval and game.sea:
		var wanted:Vector2=game.sea.home(from_north) if index==3 else game.field.station(from_north,index)
		wanted=game.sea.near_water(wanted,from_north)
		return _find(game,tank,wanted,96,from_north)
	if index==2 and game.arena==7:return _find(game,tank,game.field.forward(from_north),60,from_north)
	if index==2 and game.arena==9:return _find(game,tank,game.ops._north.lerp(Vector2.ZERO,.42) if from_north else game.ops.BASE.lerp(Vector2.ZERO,.42),60,from_north)
	if index<2:return _approach(game,tank,index+(2 if from_north else 0),from_north)
	if index==2:return _find(game,tank,Vector2(0,-105 if from_north else 105),48,from_north)
	return _find(game,tank,game.ops._north if from_north else game.ops.BASE,36,from_north)

# Both peers can derive the exact same heading from the selected grid point.
# Never accept a client-supplied team, heading, objective, height or snap radius.
func _objective(game,q:Vector2,from_north:bool)->int:
	var nearest:=2 if from_north else 0
	var best:=INF
	for i in 4:
		var site:Vector2=game.ops.SITES[i]
		var distance:=site.distance_squared_to(q)
		# Kinmen is fought from east to west as well, so allow some depth.
		var behind:=(site.y-q.y)*(-1. if from_north!=game.field.inverted else 1.)>(45. if game.arena==7 else 0.)
		if behind and distance>game.ops.RADIUS*game.ops.RADIUS:continue
		if distance<best:
			nearest=i
			best=distance
	return nearest

func validate_start(game,tank,q:Vector2,from_north:bool)->Dictionary:
	if not tank or tank not in game.units or (tank.code>=61)!=from_north:return {}
	if not _inside(game,q,from_north) or q!=(q/3.).round()*3.:return {}
	if not _clear(game,tank,q,from_north):return {}
	var p:Vector3=game.field.pos(q.x,q.y)
	var site:=_objective(game,q,from_north)
	var delta:Vector3=game.ops.locations[site]-p
	var heading:float=atan2(-delta.x,-delta.z) if delta.length_squared()>100. else game.field.facing(from_north)
	return {"position":p,"heading":heading,"target":site}

func default_start(game,tank,from_north:bool,wanted:=Vector2.INF)->Dictionary:
	if not tank or tank not in game.units or (tank.code>=61)!=from_north:return {}
	if _inside(game,wanted,from_north):
		var nearby:=_find(game,tank,wanted,48,from_north)
		if nearby.is_finite():return validate_start(game,tank,Vector2(nearby.x,nearby.z),from_north)
	for i in 4:
		var p:=_preset(game,tank,i,from_north)
		if p.is_finite():return validate_start(game,tank,Vector2(p.x,p.z),from_north)
	return {}

func open(game):
	_measure(game)
	shown=null
	leads=true
	active=0
	hot_order=[]
	for list in [chips,cards,task_boxes,stance_boxes,site_boxes,seats]:list.clear()
	north=game.net.state=="deploying" and game.net.match_room.red
	choice=-1
	position=Vector3.INF
	note=""
	hot=-1
	paper=Rect2()
	confirm=Rect2()
	back=Rect2()
	boxes.clear()
	pins.clear()
	points.clear()
	for i in 4:
		points.append(_preset(game,game.hero,i,north))
	if game.ops.staff:
		plan.fit(game.roster_enemy if north else game.roster_own)
		game.ops.staff.enroll(plan,int(north))
	for i in points.size():
		if points[i].is_finite():
			_select_point(game,points[i],i)
			return
	note="附近没有安全位置，请在己方部署区重新选点"

func _select_point(game,p:Vector3,index:int):
	choice=index
	position=p
	note=""
	var q:=Vector2(p.x,p.z)
	target=index if index in [0,1] and game.net.state!="deploying" else _objective(game,q,north)
	plan.aim(plan.seen(target,int(north))&1)

# The plan on screen: this player's own, or the one the captain is preparing.
func orders():
	return plan if leads or shown==null else shown

func _changed(game):
	game.ops.staff.enroll(plan,int(north))
	game.sound.play("click")
	if game.net.state=="deploying":game.net.share_plan()

func use_plan(game,index:int)->bool:
	if locked(game) or not leads:return false
	plan.use(posmod(index,5))
	_changed(game)
	return true

func adopt(game,data):
	var next=Plan.new()
	if not next.decode(data):return
	shown=next
	game.ops.staff.enroll(next,int(north))
	game.ui.queue_redraw()

# What lies under the pointer: [kind, squad or preset, relay or vehicle].
func hit_order(p:Vector2)->Array:
	for i in chips.size():
		if chips[i].has_point(p):return ["plan",i,0]
	for k in cards.size():
		if not cards[k].has_point(p):continue
		if task_boxes[k].has_point(p):return ["task",k,0]
		if stance_boxes[k].has_point(p):return ["stance",k,0]
		for i in 4:
			if site_boxes[k][i].has_point(p):return ["site",k,i]
		for seat in seats:
			if seat[0].has_point(p):return ["seat",k,seat[1]]
		return ["squad",k,0]
	return []

func change(game,what:Array,step:=1)->bool:
	if what.is_empty() or locked(game):return false
	if not leads:
		note="作战方案由队长制定"
		return false
	note=""
	match what[0]:
		"plan":return use_plan(game,what[1])
		"task":plan.cycle_task(what[1],step)
		"stance":plan.cycle_stance(what[1],step)
		"site":plan.toggle_site(what[1],plan.seen(what[2],int(north)))
		"seat":
			var u=what[2]
			var staff=game.ops.staff
			plan.moves[staff.rank(u)]=posmod(staff.squads[u]+step,3)
		"squad":pass
	active=what[1]
	_changed(game)
	return true

func locked(game)->bool:
	return game.net.state=="deploying" and game.net.spawn_locked

# The host may resolve a collision with a teammate who confirmed first.
func apply_start(game,p:Vector3,site:int):
	if not p.is_finite() or not _inside(game,Vector2(p.x,p.z),north) or site<0 or site>=4:return
	var preset:=points.find(p)
	_select_point(game,p,preset if preset>=0 else CUSTOM)
	target=site
	game.ops.select_site(site)

func pick(game,index:int)->bool:
	if locked(game):return false
	if index<0 or index>=points.size() or not points[index].is_finite():
		note="位置受阻，请选择其他出发点"
		return false
	_select_point(game,points[index],index)
	return true

func custom(game,q:Vector2)->bool:
	if locked(game):return false
	if game.arena==8 and game.field.city.protected(q):
		note="非交战区不可部署"
		return false
	if not _inside(game,q,north):
		note="请选择红色部署区内的陆地" if north else "请选择蓝色部署区内的陆地"
		if game.hero.naval:note="请选择有色海域，避开岛屿与浅滩"
		return false
	var p:=_find(game,game.hero,q,15,north)
	if not p.is_finite():
		note="附近有障碍或敌车，请换一个位置"
		return false
	_select_point(game,p,CUSTOM)
	if q.distance_to(Vector2(p.x,p.z))>2.2:note="已移至附近可通行的位置"
	return true

func commit(game)->bool:
	if game.net.state=="deploying":return false
	if not position.is_finite() or not _clear(game,game.hero,Vector2(position.x,position.z),false):
		note="位置受阻，请重新选点"
		return false
	var delta:Vector3=game.ops.locations[target]-position
	var heading:float=atan2(-delta.x,-delta.z) if delta.length_squared()>100. else game.field.facing(false)
	game.redeploy(game.hero,position,heading)
	game.ops.select_site(target)
	game.remember_plan()
	game.ops.staff.launch(plan,0,position)
	if plan.preset!=0 and not game.ops.staff.squads.is_empty():
		game.message("方案  "+plan.NAMES[plan.preset]+"。按 X 选分队，T 选单车，再按 1–7 下令。",7.)
	return true

func hit(p:Vector2)->int:
	if confirm.has_point(p):return CONFIRM
	if back.has_point(p):return BACK
	for i in boxes.size():
		if boxes[i].has_point(p):return i
	for i in pins.size():
		if p.distance_squared_to(pins[i])<=PIN_RADIUS*PIN_RADIUS:return i
	return CUSTOM if paper.has_point(p) else -1

func _site_at(game,p:Vector2)->int:
	var q:Vector2=(p-paper.get_center())/(game.ui.map_scale*paper.size.y/game.ui.cartography.size.y)
	var best:=0
	for i in 4:
		if q.distance_squared_to(game.ops.SITES[i])<q.distance_squared_to(game.ops.SITES[best]):best=i
	return best

func _cycle(game,step:int):
	var start:=choice if choice in [0,1,2,3] else (-1 if step==1 else 0)
	for i in range(1,5):
		var index:=posmod(start+step*i,4)
		if points[index].is_finite():
			pick(game,index)
			return

func handle(game,e):
	if locked(game):
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
			game.choose(1)
		elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and back.has_point(e.position):
			game.choose(1)
		elif e is InputEventMouseMotion:
			hot=BACK if back.has_point(e.position) else -1
			game.ui.queue_redraw()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:game.choose(0)
			KEY_ESCAPE:game.choose(1)
			KEY_UP,KEY_LEFT,KEY_W,KEY_A:_cycle(game,-1)
			KEY_DOWN,KEY_RIGHT,KEY_S,KEY_D:_cycle(game,1)
			KEY_1,KEY_2,KEY_3,KEY_4:pick(game,e.keycode-KEY_1)
			KEY_KP_1,KEY_KP_2,KEY_KP_3,KEY_KP_4:pick(game,e.keycode-KEY_KP_1)
			KEY_Q,KEY_E:
				var step:=1 if e.keycode==KEY_E else -1
				change(game,["plan",posmod(plan.preset+step,5) if plan.preset<5 else 0,0])
			_:return
	elif e is InputEventMouseMotion:
		var index:=hit(e.position)
		var order:=hit_order(e.position)
		if hot==index and hot_order==order:return
		hot=index
		hot_order=order
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:_cycle(game,1)
		elif e.button_index==MOUSE_BUTTON_WHEEL_UP:_cycle(game,-1)
		elif e.button_index==MOUSE_BUTTON_RIGHT:
			var what:=hit_order(e.position)
			if not what.is_empty():change(game,what,-1)
			elif paper.has_point(e.position):change(game,["site",active,_site_at(game,e.position)])
		elif e.button_index==MOUSE_BUTTON_LEFT:
			var what:=hit_order(e.position)
			if not what.is_empty():
				change(game,what)
				game.ui.queue_redraw()
				return
			var index:=hit(e.position)
			match index:
				CONFIRM:game.choose(0)
				BACK:game.choose(1)
				CUSTOM:
					var scale:float=game.ui.map_scale*paper.size.y/game.ui.cartography.size.y
					custom(game,(e.position-paper.get_center())/scale)
				0,1,2,3:pick(game,index)
				_:return
		else:return
	else:return
	game.ui.queue_redraw()
