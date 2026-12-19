extends Node3D
const Chapters=preload("res://chapters.gd")
const FleetData=preload("res://fleet.gd")
const Contact=preload("res://contact.gd")
var net=preload("res://friends.gd").new()
var campaign=false
var chapter=0
var skirmish=false
var own_side=2
var enemy_side=1
var budget=1
var roster_seed=1945
var free_profile=-1
var friendly_fire=false
var points_mode=true
var manual_enabled=false
var manual_unlimited=false
var manual_own:Array[int]=[]
var manual_enemy:Array[int]=[]
var paint=0
var rival_paint=0
var time_limit=300
var arena=0
var arena_loaded=0
var roster_own:Array[int]=[]
var roster_enemy:Array[int]=[]
const MAPS=["山谷会战","维斯瓦河畔","暮色林场","双岭隘口","北非 · 沙海驿站","太平洋 · 椰林湾","诺曼底 · 树篱乡"]
const LANDSCAPE=["雪谷与锯木场","冰河与铁路","林场与山路","山脊与隘口","沙石坡与铁路驿站","珊瑚海滩与热带密林","苹果园与树篱小径"]
const THEATERS=["阿登山地","维斯瓦河","暮色林场","双岭隘口","埃及西部沙漠","关岛西海岸","法国西北部"]
func legal_team(team:Array,nation:int)->bool:
	if team.is_empty() or team.size()>FleetData.MAX_TEAM:return false
	var pool=FleetData.pool(nation,true)
	for id in team:
		if id not in pool:return false
	return manual_unlimited or FleetData.spent(team)<=FleetData.FUNDS[budget]

func draft():
	if net.state=="loading":
		net.draft()
		return
	var custom=not campaign and mode!="chapter"
	if custom and manual_enabled and legal_team(manual_own,own_side) and legal_team(manual_enemy,enemy_side):
		roster_own.assign(manual_own)
		roster_enemy.assign(manual_enemy)
		return
	roster_own=FleetData.roster(own_side,budget,roster_seed,free_profile,custom)
	roster_enemy=FleetData.roster(enemy_side,budget,roster_seed^0x6dbcd72a,-1,custom)
	if custom:return
	var op=Chapters.get_mission(own_side,chapter)
	if free_profile<0 and Chapters.STARTERS.has(op.kind):
		roster_own.assign(Chapters.STARTERS[op.kind])
	if enemy_side==op.enemy and Chapters.OPPOSITION.has(op.kind):
		roster_enemy.assign(Chapters.OPPOSITION[op.kind])

var chosen=0
var east=false
var east_loaded=false
var eastern_choice=4
var hit_tally=[0,0,0,0]
var report={}
var report_timer=0.
var seen_vehicle=null
var part_tally=[0,0,0,0]
var face_tally=[0,0,0,0,0]
var face_full=[0,0,0,0,0]
var bursts=0
var alarms_saved=0
var secondaries=[]
var hot_units=[]
var motion_intensity=1.
var kick_timer=2.
var kick_size=0.
var kick_side=0.
var hit_sway=0.
var hit_timer=2.
const ZONE_NAMES=["车体","炮塔","左履带","右履带"]
func zone_label(zone:int,facing:int,profile:int=-1)->String:
	var side=Contact.FACE_LABEL[facing]
	if zone>=2 and facing in [Contact.Face.LEFT,Contact.Face.RIGHT]:side="外侧"
	return ("战斗室" if zone==1 and profile in FleetData.FIXED else ZONE_NAMES[zone])+side

func impairment(u,zone):
	if u.wear[zone]==3:
		return ["装填失效","瞄准失效","左履带失效","右履带失效"][zone]+"  /  需抢修"
	if zone==0:return "装填时间 +%d%%"%roundi((u.cycle_scale()-1.)*100.)
	if zone==1:return ("摆动速度 −%d%%" if u.fixed else "炮塔转速 −%d%%")%roundi((1.-u.slew_scale())*100.)
	var pull="左偏" if u.wear[2]>u.wear[3] else ("右偏" if u.wear[3]>u.wear[2] else "双侧受损")
	return pull+"   /   车速上限 −%d%%"%roundi((1.-u.grip_scale())*100.)

func reset_view_effects():
	kick_timer=2.
	hit_timer=2.
	shake=0.
	flash=0.
	under_fire=0.


func german():
	return not skirmish and east and eastern_choice in FleetData.pool(1)

func selected_profile():
	if skirmish and not roster_own.is_empty():return roster_own[0]
	return eastern_choice if east else chosen

# Game-space simulation. All distances, timings and damage values are authored for play.
const Unit=preload("res://unit.gd")
const Field=preload("res://field.gd")
const ORDER=["农场岔路","阿瑟努瓦","北侧林口"]
const INTEL=["沿路向北，拿下农场岔路。","穿过村口，在钟楼旁的十字路口集结。","接应北侧林口的友军，守住通道。"]
const RADII=[21.,20.,26.]
var field=Field.new()
var hero
var units=[]
var fx
var camera=Camera3D.new()
var sound=preload("res://audio_bank.gd").new()
var grid=AStarGrid2D.new()
var missiles=[]
var flight
var tracer_mode=0
var feedback_mode=0
var trigger_held=false

func detail_reports():
	return feedback_mode==1 or (feedback_mode==0 and not hard)

var clouds=[]
var time=0.
var hard=false
var stage=0
var hold=0.
var reinforced=false
var hits=0
var kills=0
var fired=0
var max_reload=4.2
var ammo=26
enum RoundKind { AP, HE }
var round_kind:int=RoundKind.AP
var smoke_charges=3
var smoke_cd=0.
var supply=2
var service=0.
const ABANDON_SECONDS=3.
var abandon_held:=false
var abandon_time:float:
	get:return hero.abandoning if hero else 0.
	set(value):
		if hero:hero.abandoning=value
var under_fire=0.
var hit_dir=0.
var shake=0.
var flash=0.
var zoom=0
var aim_yaw=0.
var aim_el=-.048
var aim_range=0.
var actual_hit=Vector3.ZERO
var reticle=Vector3.ZERO
var radio=""
var radio_time=0.
var impact_fraction=-2.
var feedback=""
var feedback_time=0.
var severity=0
var hostile_count=0
var zone_range=0.
var notice_cd=0.
var target_in_view=false
var mode="menu"
var records={}
var defeated_by=""
var run_seed=0
var show_map=false
var defense=false
var large=false
var valley_loaded=false
var ops
var priority_target
var limits=Field.EXTENT
var nearby={}
# One float per cell (at most 518 KiB), invalidated only on terrain changes.
var nav_heights:=PackedFloat32Array()
var _nav_width:=0
var _nav_origin:=0
# Static boxes share a coarse 3D bound in each populated sector.
var sector_bounds:Array[AABB]=[]
var sector_blocks:Array=[]
var wave=0
var intermission=0.
var outside=0.
var lost_contact=0.
const ATTACKS=[
	[[-3.,-140.],[6.,-168.]],
	[[92.,-40.],[-89.,-54.]],
	[[4.,51.],[91.,-40.],[-4.,-169.]],
	[[-92.,-54.],[98.,-40.],[-6.,-169.]]
]
const CALLS=["北面林道发现两辆敌车。守住教堂路口！","东西两侧出现车队，保持联络。","南侧公路和东北方向均有动静。","最后一波，村口三面都有敌车！"]
var wreck_cells=[]
var _nav_pockets:Dictionary[Vector2i,bool]={}
const NAV_SIDES=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const POCKET_LIMIT=32
var no_contact=0.
var scanning=false
var saved_view=Vector2.ZERO
var held_aim=Vector3.ZERO

func free_look(on):
	if on==scanning:return
	if on:
		if zoom>0:change_zoom(0)
		saved_view=Vector2(aim_yaw,aim_el)
		held_aim=reticle
	else:
		aim_yaw=saved_view.x
		aim_el=saved_view.y
	scanning=on

func build_world():
	add_child(field)
	field.setup()
	add_child(camera)
	camera.near=.071
	camera.far=900.
	camera.current=true
	add_child(sound)
	sound.setup()
	index_world()

func index_world():
	grid=AStarGrid2D.new()
	grid.region=Rect2i(-160,-206,321,413) if valley_loaded else Rect2i(-47,-63,95,127)
	limits=Vector2(480,620) if valley_loaded else Field.EXTENT
	nearby.clear()
	_nav_width=grid.region.size.x
	_nav_origin=-grid.region.position.x-grid.region.position.y*_nav_width
	nav_heights.resize(_nav_width*grid.region.size.y)
	nav_heights.fill(NAN)
	wreck_cells.clear()
	_nav_pockets.clear()
	grid.cell_size=Vector2(3.,3.)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	if arena_loaded==5:
		for z in range(grid.region.position.y,grid.region.end.y):
			var edge=ceili((field.shore(z*3.)+6.)/3.)
			grid.fill_solid_region(Rect2i(grid.region.position.x,z,edge-grid.region.position.x,1),true)
	sector_bounds.clear()
	sector_blocks.clear()
	var groups={}
	for b in field.blocks:
		var center=b.get_center()
		var key2=Vector2i(floori(center.x/144.),floori(center.z/144.))
		if not groups.has(key2):
			groups[key2]=sector_bounds.size()
			sector_bounds.append(b)
			sector_blocks.append([])
		var index:int=groups[key2]
		sector_bounds[index]=sector_bounds[index].merge(b)
		sector_blocks[index].append(b)
		var rect=Rect2(b.position.x,b.position.z,b.size.x,b.size.z).grow(2.36)
		var reach=rect.grow(11.)
		for i in range(floori(reach.position.x/18.),floori(reach.end.x/18.)+1):
			for j in range(floori(reach.position.y/18.),floori(reach.end.y/18.)+1):
				var key=Vector2i(i,j)
				if not nearby.has(key):nearby[key]=[]
				nearby[key].append(b)
		for x in range(floori(rect.position.x/3.),ceili(rect.end.x/3.)+1):
			for z in range(floori(rect.position.y/3.),ceili(rect.end.y/3.)+1):
				if grid.is_in_bounds(x,z) and rect.has_point(Vector2(x,z)*3.):grid.set_point_solid(Vector2i(x,z))

func select_field(big,preview=-1):
	var which=preview if preview>=0 else (arena if skirmish and big else 0)
	sound.set_climate(which)
	if big==valley_loaded and east_loaded==east and arena_loaded==which:return
	arena_loaded=which
	field.free()
	valley_loaded=big
	east_loaded=east
	if which>=4:field=load("res://climate.gd").new(which)
	elif which>=2:field=load("res://frontier.gd").new(which)
	else:field=load("res://eastern.gd" if east else "res://valley.gd").new() if big else Field.new()
	add_child(field)
	field.setup()
	index_world()
	field_changed()

func field_changed():pass

func nearby_blocks(p):
	return nearby.get(Vector2i(floori(p.x/18.),floori(p.z/18.)),[])

func open_cell(p,allow_pocket:=false):
	if arena_loaded==5:p.x=maxf(p.x,field.shore(clampf(p.z,-614.,614.))+10.)
	var cell=Vector2i(roundi(p.x/3.),roundi(p.z/3.)).clamp(grid.region.position+Vector2i.ONE,grid.region.end-Vector2i(2,2))
	if not grid.is_point_solid(cell) and (allow_pocket or not _nav_pockets.has(cell)):return cell
	for i in range(1,7):
		for j in range(-i,i+1):
			for k in range(-i,i+1):
				if absi(j)<i and absi(k)<i:continue
				var q=cell+Vector2i(j,k)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q) and (allow_pocket or not _nav_pockets.has(q)):return q
	return cell

func clear_footprint(boxes):
	var cells={}
	for box in boxes:
		for group in sector_blocks:
			if group.has(box):
				group.erase(box)
				break
		var rect=Rect2(box.position.x,box.position.z,box.size.x,box.size.z).grow(2.36)
		var extent=rect.grow(11.)
		for x in range(floori(extent.position.x/18.),floori(extent.end.x/18.)+1):
			for z in range(floori(extent.position.y/18.),floori(extent.end.y/18.)+1):
				var key=Vector2i(x,z)
				if nearby.has(key):nearby[key].erase(box)
		for x in range(floori(rect.position.x/3.),ceili(rect.end.x/3.)+1):
			for z in range(floori(rect.position.y/3.),ceili(rect.end.y/3.)+1):
				if grid.is_in_bounds(x,z) and rect.has_point(Vector2(x,z)*3.):cells[Vector2i(x,z)]=true
	for cell in cells:
		var point=Vector3(cell.x*3.,0.,cell.y*3.)
		if cell in wreck_cells or (arena_loaded==5 and point.x<field.shore(point.z)+6.):continue
		var solid=false
		for b in nearby_blocks(point):
			if Rect2(b.position.x,b.position.z,b.size.x,b.size.z).grow(2.36).has_point(Vector2(point.x,point.z)):
				solid=true
				break
		grid.set_point_solid(cell,solid)
	_nav_pockets.clear()
	if not wreck_cells.is_empty():_find_nav_pockets(0)
	for unit in units:
		if not unit.alive:continue
		unit.next_move=minf(unit.next_move,.36)


func path(a,b):
	var result=PackedVector3Array()
	# Keep units already inside a pocket on their own side of the obstacle.
	var start:Vector2i=open_cell(a,true)
	var inside:=_nav_pockets.has(start)
	var goal:Vector2i=open_cell(b,inside)
	if grid.is_point_solid(goal) or (not inside and _nav_pockets.has(goal)):return result
	var points=grid.get_point_path(start,goal,true)
	result.resize(points.size())
	for i in points.size():
		var p:Vector2=points[i]
		# Grid spacing is exactly 3. The Y value of each vertex is static,
		# including when the cell is temporarily blocked by a wreck.
		var slot:=_nav_origin+roundi(p.x/3.)+roundi(p.y/3.)*_nav_width
		var y:=nav_heights[slot]
		if is_nan(y):
			y=field.h(p.x,p.y)
			nav_heights[slot]=y
		result[i]=Vector3(p.x,y,p.y)
	return result

func spawn(p,yaw,foe,id,group,special=-1):
	var u=Unit.new()
	add_child(u)
	u.profile=2 if foe else (selected_profile() if id==32 else (2 if german() else (4 if east else 1)))
	if special>=0:u.profile=special
	u.symmetric=skirmish
	u.make(p,yaw,foe,id,group)
	if arena_loaded>=4:u.model.set_climate(arena_loaded)
	if skirmish:u.model.set_paint(rival_paint if foe else paint)
	u.ground(field,.01,true)
	units.append(u)
	return u

# The static maps have one walkable component. A wreck can seal a small
# pocket next to any newly blocked tile. Check just those neighbors once,
# so a path to that pocket doesn't scan the entire grid on every retry.
# Diagonal movement requires both adjacent cardinal cells to be clear.
func _find_nav_pockets(first:int):
	var checked:Dictionary[Vector2i,bool]={}
	for i in range(first,wreck_cells.size()):
		for side in NAV_SIDES:
			var root:Vector2i=wreck_cells[i]+side
			if checked.has(root) or not grid.is_in_boundsv(root) or grid.is_point_solid(root):continue
			var cells:Array[Vector2i]=[root]
			var seen:Dictionary[Vector2i,bool]={root:true}
			var head:=0
			while head<cells.size() and cells.size()<=POCKET_LIMIT:
				var cell:=cells[head]
				head+=1
				for delta in NAV_SIDES:
					var next:Vector2i=cell+delta
					if seen.has(next) or not grid.is_in_boundsv(next) or grid.is_point_solid(next):continue
					seen[next]=true
					cells.append(next)
			checked.merge(seen)
			if head==cells.size():_nav_pockets.merge(seen)

func wreck_obstacle(u):
	var first:=wreck_cells.size()
	var center=Vector2i(roundi(u.position.x/3.),roundi(u.position.z/3.))
	for dx in range(-2,3):
		for dz in range(-2,3):
			var k=center+Vector2i(dx,dz)
			if not grid.is_in_boundsv(k) or grid.is_point_solid(k):continue
			var p=Vector3(k.x*3.,u.position.y,k.y*3.)
			var closest=Geometry3D.get_closest_point_to_segment(p,u.position-u.forward()*1.4,u.position+u.forward()*1.4)
			if p.distance_squared_to(closest)<10.24:
				grid.set_point_solid(k)
				wreck_cells.append(k)
	if wreck_cells.size()>first:_find_nav_pockets(first)
	for other in units:
		if other.enemy and other.alive:other.next_move=0.

func redeploy(u,p:Vector3,heading:float):
	u.restore_at(p,heading,field)
	if u==hero:
		reset_view_effects()
		zoom=0
		scanning=false
		aim_yaw=heading
		aim_el=-.045
		service=0.
		under_fire=0.
		ammo=30
		supply=2
		smoke_cd=0.
		smoke_charges=3
		trigger_held=false
		max_reload=FleetData.CYCLE[u.profile]
		if "firing" in self:
			set("firing",false)
			set("pressed_for",0.)
			set("quiet",.3)
		aim_camera(.12)

func prepare(title=false):
	round_kind=RoundKind.AP
	if skirmish:draft()
	reset_view_effects()
	sound.clear_pending()
	hot_units.clear()
	secondaries.clear()
	var preview=title and mode in ["chapter","deploy"]
	if preview:east=arena==1
	select_field(preview or east or (large and not title),arena if preview else -1)
	field.structures.reset(self)
	impact_fraction=-2.
	seen_vehicle=null
	report={}
	report_timer=0.
	ops=null
	priority_target=null
	for cell in wreck_cells:grid.set_point_solid(cell,false)
	wreck_cells.clear()
	_nav_pockets.clear()
	no_contact=0.
	field.restore_fences()
	for u in units:u.queue_free()
	units.clear()
	missiles.clear()
	trigger_held=false
	if flight:flight.queue_free()
	flight=load("res://flight.gd").new()
	add_child(flight)
	flight.set_tracer_mode(tracer_mode)
	clouds.clear()
	if fx:fx.queue_free()
	fx=load("res://effects.gd").new()
	add_child(fx)
	for p in field.ashes:fx.fire(p,1.38)
	field.printed=0
	field.tracks.visible_instance_count=0
	field.dusk(defense and not title)
	var start=field.pos(field.road(163.),163.)
	if defense and not title:start=field.pos(1.,-45.)
	if large and not title:start=field.pos(-78.,-524.) if german() else field.pos(0.,510.)
	if title and east:start=field.pos(38.,15.)
	elif preview:start=field.pos(0.,510.)
	hero=spawn(start,2.41 if title else (PI if german() else .024),false,32,-1)
	hero.model.turret.rotation.y=-.27 if title and not hero.fixed else 0.
	if title:
		if not east and not preview:fx.fire(field.pos(14.,97.),1.12)
		return
	run_seed=randi()
	apply_resets()
	if large:
		ops=load("res://campaign.gd" if campaign else ("res://skirmish.gd" if skirmish else "res://operation.gd")).new()
		ops.setup(self)
		return
	if defense:
		stage=1
		wave=0
		intermission=0.
		outside=0.
		lost_contact=0.
		ammo=20 if hard else 26
		zone_range=distance_to_order()
		send_wave()
		return
	var count=0
	for row in [[-6,66,0],[17,40,0],[4,-20,1],[-34,-48,1],[-5,-131,2]]:
		var p=field.pos(row[0],row[1]+randf_range(-3.,3.))
		spawn(p,PI+randf_range(-.36,.36),true,41+count,row[2])
		count+=1
	if hard:spawn(field.pos(48.,-46.),PI/2.,true,53,1)
	message("前导车 32，沿公路北上。先控制农场岔路。",6.)

func apply_resets():
	time=0.
	stage=0
	hold=0.
	reinforced=false
	hits=0
	hit_tally=[0,0,0,0]
	part_tally=[0,0,0,0]
	face_tally=[0,0,0,0,0]
	face_full=[0,0,0,0,0]
	bursts=0
	alarms_saved=0
	max_reload=FleetData.CYCLE[hero.profile]
	kills=0
	fired=0
	ammo=20 if hard else 26
	smoke_charges=2 if hard else 3
	smoke_cd=0.
	supply=2
	service=0.
	shake=0.
	flash=0.
	under_fire=0.
	aim_yaw=PI if german() else 0.
	aim_el=-.043
	zoom=0
	feedback_time=0.
	notice_cd=0.
	zone_range=distance_to_order()
	hostile_count=2
	defeated_by=""
	show_map=false
	scanning=false

func distance_to_order():
	var d=hero.position-Field.DEST[stage]
	return Vector2(d.x,d.z).length()

func message(line,duration=4.8):
	radio=line
	radio_time=duration
	sound.play("radio",-4)

func impact_message(line,level=1,fraction=-1.):
	event(line,level,1.95)
	impact_fraction=fraction

func event(line,level=0,duration=1.8):
	impact_fraction=-2.
	feedback=line
	feedback_time=duration
	severity=level

func block_contact(a:Vector3,b:Vector3,first_only=false,with_box=false):
	var wall=null
	var closest=null
	var rect=AABB(a,Vector3.ZERO).expand(b).grow(.001)
	for i in sector_bounds.size():
		if not rect.intersects(sector_bounds[i]):continue
		if sector_bounds[i].intersects_segment(a,b)==null:continue
		for box1:AABB in sector_blocks[i]:
			var contact=box1.intersects_segment(a,b)
			if contact==null:continue
			if first_only:return contact
			closest=contact
			if with_box:wall=box1
			b=contact
	return [closest,wall] if with_box and closest!=null else closest

func clear_view(a,b,src,target):
	return _line_clear(a,b,src,target)

func _line_clear(a:Vector3,b:Vector3,src,target)->bool:
	for c in clouds:
		if Geometry3D.get_closest_point_to_segment(c.pos,a,b).distance_to(c.pos)<6.8:return false
	if block_contact(a,b,true)!=null:return false
	var count=ceili(a.distance_to(b)/3.)
	for i in range(1,count):
		var point=a.lerp(b,float(i)/count)
		if field.h(point.x,point.z)>point.y:return false
	var bounds=AABB(a,Vector3.ZERO).expand(b).grow(6.4)
	for u in units:
		if u!=src and u!=target and bounds.has_point(u.position) and u.intersect(a,b)!=null:return false
	return true

const BUMP_STATIONS=[1.,0.,-1.]
const BUMP_ENDS=[1.,-1.]

func try_move(u:Unit,p:Vector3)->Vector3:
	p.x=clampf(p.x,-limits.x,limits.x)
	p.z=clampf(p.z,-limits.y,limits.y)
	var dir:Vector3=u.forward()
	var radius:float=1.53*u.hull_width
	var reach:float=1.42*u.hull_length
	# The last hit can remove several wall sections during this sweep.
	var boxes=nearby_blocks(p)
	if absf(u.speed)>3. and not boxes.is_empty():boxes=boxes.duplicate()
	for box1:AABB in boxes:
		if absf(p.x-box1.position.x)>box1.size.x+reach+radius+.32 or absf(p.z-box1.position.z)>box1.size.z+reach+radius+.32:continue
		var x:=box1.position.x
		var z:=box1.position.z
		for s:float in BUMP_STATIONS:
			var q:=p+dir*s*reach
			var off:=Vector3(q.x-clampf(q.x,x,x+box1.size.x),0,q.z-clampf(q.z,z,z+box1.size.z))
			if off.length_squared()<radius*radius:
				var n:=off.normalized()
				if n==Vector3.ZERO:n=-dir*signf(u.speed)
				if field.structures.hull_vs_wall(self,u,box1,q-off,n):break
				p+=n*(radius-off.length())
				if not u.alive:return u.position
	if not u.alive:return u.position
	# Keep ordered corrections, but compute each pair's axes and gap once.
	var front:Vector3=dir*(1.26*u.hull_length)
	for v:Unit in units:
		if v==u:continue
		var center:=v.position
		if p.distance_squared_to(center)>72.:continue
		var back:Vector3=v.forward()*(1.26*v.hull_length)
		var gap:float=(3.17 if v.alive else 2.85)*.5*(u.hull_width+v.hull_width)
		for a:float in BUMP_ENDS:
			var offset:=front*a
			for b:float in BUMP_ENDS:
				var d:=p+offset-center-back*b
				d.y=0.
				var distance:=d.length()
				if distance<gap:
					var n:=d.normalized()
					if n==Vector3.ZERO:n=(p-center).normalized()
					var point:=p+offset-d*.5+Vector3.UP
					if v.alive:field.structures.ram(self,u,v,n,point)
					if not u.alive:return u.position
					p+=n*(gap-distance)
	if arena_loaded==5:p.x=maxf(p.x,field.shore(p.z)+5.2)
	return p

# Segment sweep against the terrain and animated vehicles, independent of frame rate.
func trace(a:Vector3,b:Vector3,source,check_ground=true):
	var end=b
	var target=null
	var surface_hit=null
	var contact=block_contact(a,b,false,true)
	var wall=null
	var terrain=false
	if contact!=null:
		end=contact[0]
		wall=contact[1]
	var bounds=AABB(a,Vector3.ZERO).expand(end).grow(6.4)
	for u in units:
		if u==source or not bounds.has_point(u.position):continue
		var q=u.surface(a,end)
		if q!=null:
			surface_hit=q
			end=q[0]
			target=u
	if check_ground:
		var steps=ceili(a.distance_to(end)/2.1)
		for i in range(1,steps+1):
			var p=a.lerp(end,float(i)/steps)
			if p.y<field.h(p.x,p.z):
				var t=a.lerp(end,float(i-1)/steps)
				for k in 5:
					var mid=(t+p)*.5
					if mid.y<field.h(mid.x,mid.z):p=mid
					else:t=mid
				end=p
				target=null
				wall=null
				terrain=true
				break
	return [end,target,surface_hit if target!=null else null,wall if target==null else null,terrain]

func view_dir():
	return Basis(Vector3.UP,aim_yaw)*Basis(Vector3.RIGHT,aim_el)*Vector3.FORWARD

func is_centered(p,tolerance):
	return view_dir().angle_to(p+Vector3.UP*1.5-camera.position)<tolerance

func change_zoom(level):
	if level==zoom or scanning or not hero.alive:return
	var aim=reticle
	zoom=clampi(level,0,2)
	var vec=aim-camera_origin()
	aim_yaw=atan2(-vec.x,-vec.z)
	aim_el=clampf(atan2(vec.y,Vector2(vec.x,vec.z).length()),-.42,.38)
	hero.model.visible=zoom==0
	sound.play("click",-6,.83)

func camera_origin():
	var p=hero.position
	if zoom>0:return p+Vector3.UP*(2.02 if hero.fixed else 2.46*hero.framing)+Vector3.FORWARD.rotated(Vector3.UP,aim_yaw)*.56
	var pivot=p+Vector3.UP*2.6*hero.framing
	var height=2.09*hero.framing-clampf((aim_el+.04)*6.,-2.4,2.43)
	var desired=pivot+Vector3.BACK.rotated(Vector3.UP,aim_yaw)*9.25*hero.framing+Vector3.UP*height
	for box1 in nearby_blocks(p):
		var h=box1.grow(.36).intersects_segment(pivot,desired)
		if h!=null:desired=h.lerp(pivot,.08)
	desired.y=maxf(field.h(desired.x,desired.z)+.82,desired.y)
	return desired

func aim_camera(dt):
	var start=camera_origin()
	var dir=view_dir()
	var pair=trace(start,start+dir*415.,hero)
	reticle=pair[0]
	target_in_view=pair[1]!=null and pair[1].alive
	seen_vehicle=pair[1] if target_in_view else null
	aim_range=reticle.distance_to(hero.model.gun.global_position)
	hero.aim(held_aim if scanning else reticle,dt)
	var shot_p=hero.model.gun.global_position
	var shot_dir=-hero.model.gun.global_basis.z
	actual_hit=shot_p+shot_dir*maxf(3.,shot_p.distance_to(reticle))
	# Camera impulses decay in time. Camera motion never changes the command vector.
	var k=kick_timer/FleetData.SETTLE[hero.profile]
	var recoil=kick_size*(1.-exp(-k*27.))*exp(-k*2.78)
	var punch=recoil*cos(k*3.6)
	var incoming=hit_sway*exp(-hit_timer*6.)*sin(hit_timer*27.)
	var jitter=shake*(.005 if zoom==0 else .0018)
	var sway=sin(time*6.)*absf(hero.speed)*.00024
	var strength=motion_intensity*[1.,.48,.23][zoom]
	var pitch=punch*.033+sin(time*69.)*jitter+incoming*.008
	var yaw=punch*kick_side*.009+sin(time*91.+.73)*jitter
	var bank=incoming*.021+kick_side*recoil*.007+flight.side_pulse*.009
	camera.position=start-dir*recoil*strength*(.26 if zoom==0 else .03)
	camera.rotation=Vector3(aim_el+sway+pitch*strength,aim_yaw+yaw*strength,sway*.71+bank*strength)
	camera.fov=[57.,18.,8.5][zoom]+recoil*strength*1.48
	field.weather.position=camera.position+dir*5.+Vector3.UP*3.6

func pan(p):
	return (p-camera.position).normalized().dot(camera.global_basis.x)

# The selector controls the next shot. Neither the shared stock nor the
# progress of a reload changes when the player changes their selection.
func select_round(kind:int):
	if kind not in [RoundKind.AP,RoundKind.HE] or kind==round_kind:return
	if not hero.alive or show_map:return
	round_kind=kind
	var he=kind==RoundKind.HE
	sound.crew.purge("round")
	sound.crew.retire(["select_ap","select_he"])
	sound.crew.say("select_he" if he else "select_ap",4,.85,1.5,.07,"round")
	event("HE 高爆弹   /   范围伤害" if he else "AP 穿甲弹   /   单体穿透",1,1.25)
	sound.play("click")

func switch_round():
	select_round(RoundKind.AP if round_kind==RoundKind.HE else RoundKind.HE)

# Make the decision at the point of firing, without changing the AI's
# existing aiming error, reload interval or ammunition accounting.
func ai_round(u,target)->int:
	var grouped=false
	for other in units:
		if not other.alive or other==target:continue
		if target.position.distance_squared_to(other.position)>36.:continue
		if other.enemy==u.enemy:
			if friendly_fire and other!=u:return RoundKind.AP
		else:grouped=true
	var id=u.profile
	var facing=target.forward().dot((u.position-target.position).normalized())
	var shield=FleetData.GUARD[target.profile]*(1.38 if facing>.71 else (.70 if facing<-.71 else 1.))
	if FleetData.round_power(id,RoundKind.HE)>=shield:return RoundKind.HE
	if target.hp<=FleetData.round_damage(id,RoundKind.HE)*.21:return RoundKind.HE
	if grouped and (id==FleetData.KV2 or (id>=FleetData.GUEST and FleetData.Catalog.ROWS[id-FleetData.GUEST].role==4)):return RoundKind.HE
	# Against a heavily armored face, fire a follow-up blast after trying AP.
	if u.attack_count%2==1 and FleetData.POWER[id]<shield*.54:return RoundKind.HE
	return RoundKind.AP

func shoot(u,dir,kind:int=RoundKind.AP):
	if u==hero:kind=round_kind
	var p=u.model.muzzle.global_position
	var start=u.model.gun.global_position
	var node=flight.take(kind)
	var velocity=236. if u==hero or u.remote_control else 179.
	if not skirmish and u.ally:velocity=236.
	if net.hosting and net.state=="battle":
		var room=net.match_room
		room.emit(["fired",u.code,room._vec(p),room._vec(dir),velocity,kind])
	flight.pose_tracer(node,p,Vector3.ZERO)
	# A crew may change tanks while this round is still in flight.
	missiles.append({"kind":kind,"node":node,"last":start,"origin":start,"vel":dir*velocity,"age":0.,"owner":u,"profile":u.profile,"credited":u==hero,"passed":false})
	fx.cannon(p,dir,FleetData.IMPULSE[u.profile])
	u.kick()
	sound.cannon(u.profile,u.position.distance_to(hero.position),pan(p),u==hero,kind)
	if u!=hero:
		if u.distance<40.:shake=maxf(shake,.56)
	else:
		ammo-=1
		fired+=1
		flight.pressure=maxf(flight.pressure,.51*FleetData.IMPULSE[u.profile])
		flight.remaining=0.
		flight.click_pulse=0.
		report_timer=0.
		kick_size=FleetData.IMPULSE[u.profile]
		kick_side=sin(fired*2.399+u.profile)
		kick_timer=0.
		shake=.76*kick_size
		flash=.19*kick_size
		max_reload=FleetData.CYCLE[hero.profile]*(1.06 if hard else 1.)*hero.cycle_scale()
		hero.cooldown=max_reload

func fire_player():
	if not hero.alive or hero.outside_arc:return
	if hero.wear[0]==3 or hero.cooldown>0. or service>0. or hero.suppress>0.:return
	if ammo<=0:
		event("弹药耗尽",2)
		return
	var dir=-hero.model.gun.global_basis.z
	var dispersion=hero.aim_spread()
	dir=(dir+Vector3(randfn(0,dispersion),randfn(0,dispersion),randfn(0,dispersion))).normalized()
	shoot(hero,dir)

func process_shells(dt):
	if missiles.is_empty():return
	var kept=0
	for b in missiles:
		var p=b.node.position
		b.age+=dt
		var end=p+b.vel*dt+Vector3.DOWN*1.6*dt*dt
		b.vel.y-=3.2*dt
		var pair=trace(b.last,end,b.owner)
		var at=pair[0]
		if pair[1]!=hero:flight.passage(self,b,at)
		if pair[1]!=null or pair[3]!=null or pair[4]:
			if b.get("kind",RoundKind.AP)==RoundKind.HE:
				burst_round(b,at,pair[1],pair[2],pair)
			elif pair[1]!=null and pair[1].alive:
				if net.state!="battle" or net.hosting:impact(pair[1],b.owner,at,pair[2],b.vel,b.origin.distance_to(at),b.credited,b.get("profile",-1))
			elif pair[3]!=null and field.structures.by_box.has(pair[3]):
				field.structures.shell(self,b,pair)
			else:
				flight.scenery(self,b,pair)
			flight.store_tracer(b.node)
		elif b.age>2.32:
			if b.credited:flight.note("air",-1.)
			flight.store_tracer(b.node)
		else:
			flight.pose_tracer(b.node,end,end-p)
			b.last=end
			missiles[kept]=b
			kept+=1
	missiles.resize(kept)

# Resolve the blast from the approach side of the impact. Terrain, intact
# cover and wrecks stop fragments. Smoke obscures sight but does not stop HE.
func blast_origin(p:Vector3,vel:Vector3)->Vector3:
	var start=p-vel.normalized()*.12
	start.y=maxf(start.y,field.h(start.x,start.z)+.10)
	return start

func blast_clear(a:Vector3,b:Vector3)->bool:
	if block_contact(a,b,true)!=null:return false
	var steps=ceili(a.distance_to(b)/.7)
	for i in range(1,steps):
		var point=a.lerp(b,float(i)/steps)
		if field.h(point.x,point.z)>point.y:return false
	for wreck in units:
		if not wreck.alive and wreck.intersect(a,b)!=null:return false
	return true

# Only the authority resolves damage. Preserve the firing vehicle's profile,
# even if its crew changed tanks while the round was in flight.
func burst_round(b,at:Vector3,primary,surface_hit=null,pair=null):
	if net.state=="battle" and not net.hosting:return
	var source=b.owner
	var profile=b.get("profile",source.profile)
	var origin=blast_origin(at,b.vel)
	var travel=b.origin.distance_to(at)
	var power=FleetData.round_power(profile,RoundKind.HE)
	var damage=FleetData.round_damage(profile,RoundKind.HE)
	var record={}
	var affected={}
	var destroyed=[]
	var count=0
	var total=0
	var own_loss=0
	var best=-1.
	for u in units:
		if not u.alive or u==source:continue
		var friendly=u.enemy==source.enemy
		if friendly and not (skirmish and not campaign and friendly_fire):continue
		var direct=u==primary and surface_hit!=null
		var center=u.position+Vector3.UP
		var distance=at.distance_to(center)
		if not direct and (distance>=6. or not blast_clear(origin,center)):continue
		var local=u.to_local(at)
		var face=Contact.surface_side(local,-local)
		var region=2
		var full=false
		if direct:
			region=surface_hit[2]
			face=surface_hit[3] if surface_hit.size()>3 else Contact.Face.FLAT
			full=Contact.grade(surface_hit[1],b.vel,region,travel,power,FleetData.GUARD[u.profile],face)==3
		var zone=3 if region==2 and local.x>0. else region
		var factor=(1. if full else .32) if direct else .22*(1.-smoothstep(1.,6.,distance))
		var loss=minf(u.hp,roundf(damage*factor*Contact.LOSS[face]/FleetData.GUARD[u.profile]**.66))
		if loss<=0.:continue
		u.hp=maxf(0.,u.hp-loss)
		u.blink=.36
		u.active=true
		u.stagger=maxf(u.stagger,.54)
		u.trauma+=1
		var grade=3 if full else 2
		if direct:u.model.mark_contact(at,surface_hit[1],region,grade)
		u.bump(b.vel if direct else center-at,grade)
		var part_loss=46. if direct else 19.*(1.-smoothstep(1.,6.,distance))
		damage_part(u,zone,maxf(1.,roundf(part_loss)),source)
		if u==hero:
			under_fire=2.3
			service=0.
		affected[u.code]=ceili(loss)
		if u.hp<=0.:destroyed.append(u)
		if friendly:
			own_loss+=ceili(loss)
			continue
		count+=1
		total+=ceili(loss)
		if u.enemy:
			u.spotted=4.
			u.last_seen=u.position
		# One shot produces a single hit record. Prefer the direct strike,
		# otherwise report the enemy most affected by fragments.
		if direct or loss>best:
			best=INF if direct else loss
			record={"id":u.code,"grade":grade,"part":region,"zone":zone,"type":u.profile,
				"facing":face,"loss":ceili(loss),"distance":roundi(travel),"down":u.hp<=0.,
				"effect":"击毁" if u.hp<=0. else impairment(u,zone),"he":true,"direct":direct}
	if own_loss:record["friendly_loss"]=own_loss
	if count>0 and b.credited:
		hits+=1
		hit_tally[record.grade]+=1
		part_tally[record.zone]+=1
		face_tally[record.facing]+=1
		if record.grade==3:face_full[record.facing]+=1
	var building=field.structures.shell(self,b,pair) if pair!=null else false
	for u in destroyed:eliminate(u,source,b.credited and u.enemy!=source.enemy,false)
	burst_presentation(at,source,count,total,affected.get(hero.code,0),building,record)
	if net.hosting and net.state=="battle":
		net.match_room.burst_fx(source,at,count,total,affected,building,record)

func damage_part(u,zone,loss,source=null):
	var functional=zone>=2 and u.wear[zone]!=3
	var previous=u.cycle_scale()
	u.part_hit(zone,loss)
	if functional and u.wear[zone]==3 and source and u.enemy!=source.enemy:u.disabler=source
	if u.cooldown<=0.:return
	if u.remote_control:net.match_room.remotes[u].reload_time*=u.cycle_scale()/previous
	if u==hero:max_reload*=u.cycle_scale()/previous

func burst_presentation(at:Vector3,source,count,total,received=0,building=false,record={}):
	fx.blast(at,"hit")
	sound.spatial("boom",at.distance_to(hero.position),pan(at))
	if source==hero:
		var friendly=int(record.get("friendly_loss",0))
		if building and count==0 and friendly==0:return
		if count>0 and record.has("grade"):
			report=record
			report_timer=2.9
			flight.grade_timer=.32
		sound.crew.explosion(count)
		if friendly>0:event("高爆弹   /   误伤友军 −%d HP"%friendly,2,2.8)
		elif detail_reports():event("高爆弹   /   命中 %d 辆   −%d HP"%[count,total] if count else "高爆弹   /   未命中",1 if count else 0,1.85)
	elif received>0:
		var motion=hero.position-at
		shake=maxf(shake,.87)
		flash=.13
		hit_timer=0.
		hit_dir=atan2(motion.x,motion.z)
		sound.contact(2,0.,pan(at),true)
		event(("友军误伤" if source.enemy==hero.enemy else "高爆弹")+"   /   −%d HP"%received,2)

# A seeded, location-independent drama event. It has no internal ammunition map.
# Keep the roll independent of graphics quality, the audio mix and camera FPS.
func risk_roll(u):
	var rng=RandomNumberGenerator.new()
	rng.seed=run_seed+u.code*563+u.trauma*947
	return rng.randf()

func start_alarm(u,source,credited):
	u.danger_left=Unit.WINDOW
	u.danger_source=source
	u.danger_player=credited
	u.danger_handled=true
	u.auto_save=(u.code+run_seed+u.trauma)%5<3
	u.suppress=0.
	hot_units.append(u)
	if u==hero:
		sound.play("radio",1.,1.19)
		service=0.

func advance_alarms(dt,held):
	if hot_units.is_empty():return
	for u in hot_units.duplicate():
		if not u.alive:
			hot_units.erase(u)
			continue
		var respond=held if u==hero else u.auto_save and u.danger_left<=3.1
		if u.remote_control:respond=net.match_room._held(net.match_room.remotes[u],8)
		u.suppress=u.suppress+minf(dt,u.danger_left) if respond else 0.
		u.danger_left=maxf(0.,u.danger_left-dt)
		if u.suppress+.00001>=Unit.RESPONSE:
			hot_units.erase(u)
			u.clear_alarm()
			if u.remote_control:net.match_room.remotes[u].saved+=1
			if u==hero:
				alarms_saved+=1
				sound.play("click",.2,1.21)
				event("险情解除",1,2.)
			elif report.get("id",-1)==u.code and u.enemy:
				report.effect="险情解除"
			continue
		if u.danger_left<=0.:
			eliminate(u,u.danger_source,u.danger_player,true)
			if mode!="play":return
		elif fmod(u.danger_left,.14)<dt and u.position.distance_squared_to(hero.position)<25000.:
			if u!=hero or zoom==0:fx.warning(u.position+Vector3.UP*2.25)

func advance_feedback(dt):
	field.structures.advance(self,dt)
	sound.advance(dt)
	flight.advance(dt)
	for i in range(secondaries.size()-1,-1,-1):
		var fx_event=secondaries[i]
		fx_event.left-=dt
		if fx_event.left>0.:continue
		secondaries.remove_at(i)
		var pos=fx_event.at
		var d=pos.distance_to(camera.position)
		fx.cookoff(pos)
		sound.cookoff(d,pan(pos))
		var weight=1.-smoothstep(2.,70.,d)
		shake=maxf(shake,1.02*weight)
		flash=maxf(flash,.16*weight)

func impact(victim,source,p,surface_hit,motion,travel,credited=null,shot_profile:int=-1):
	if not victim.alive:return
	if shot_profile<0:shot_profile=source.profile
	var friendly=large and victim.enemy==source.enemy
	if friendly and not (skirmish and not campaign and friendly_fire):
		if is_same(source,hero):event("友军遮挡",2)
		fx.contact(p,surface_hit[1],motion,1)
		sound.contact(1,p.distance_to(hero.position),pan(p),false)
		return
	var region:int=surface_hit[2]
	var zone:int=region
	if region==2 and victim.to_local(p).x>0.:zone=3
	var facing:int=surface_hit[3] if surface_hit.size()>3 else Contact.Face.FLAT
	var result=Contact.grade(surface_hit[1],motion,region,travel,FleetData.POWER[shot_profile],FleetData.GUARD[victim.profile],facing)
	victim.hit_pause=2.3
	var deflected=result<2
	var dmg=0.
	var special=false
	var effect=""
	if credited==null:credited=source==hero
	if friendly:credited=false
	victim.bump(motion,result)
	victim.model.mark_contact(p,surface_hit[1],region,result)
	fx.contact(p,surface_hit[1],motion,result)
	sound.contact(result,p.distance_to(hero.position),pan(p),victim==hero)
	if not deflected:
		# Combat outcomes use the same profile data in all modes and roles.
		dmg=FleetData.BASE_DAMAGE*FleetData.HIT[shot_profile]/FleetData.GUARD[victim.profile]**.66
		dmg*=Contact.LOSS[facing]
		dmg*=.61 if result==2 else 1.
		if region==2:dmg*=.81
		dmg=minf(dmg,victim.hp)
		victim.hp=maxf(0.,victim.hp-dmg)
		victim.stagger=1.35 if result==3 else .63
		victim.blink=.36
		victim.trauma+=1
		var loss=(36.+19.*FleetData.HIT[shot_profile])*(.68 if result==2 else 1.)
		damage_part(victim,zone,roundf(loss*sqrt(Contact.LOSS[facing])),source)
		effect=impairment(victim,zone)
		if victim.hp<=0.:
			special=victim.danger_left>0. or risk_roll(victim)<.37
			effect="弹药殉爆" if special else "击毁"
		elif victim.hp<=victim.max_hp*.36 and not victim.danger_handled and risk_roll(victim)<.42:
			start_alarm(victim,source,credited)
		if victim.hp>0. and victim.danger_left>0.:effect="起火  /  殉爆危险"
	victim.active=true
	if victim==hero:
		shake=1.35 if not deflected else .7
		flash=.16 if not deflected else .09
		under_fire=2.3
		hit_sway=clampf(motion.normalized().dot(camera.basis.x),-1.,1.)*shake
		hit_timer=0.
		flight.pressure=maxf(flight.pressure,.58 if deflected else 1.)
		flight.side_pulse=hit_sway
		service=0.
		hit_dir=atan2(motion.x,motion.z)
		event(("友军误伤   /   " if friendly else "")+Contact.OUTCOME[result]+"   /   "+zone_label(zone,facing,victim.profile)+("   −%d"%roundi(dmg) if dmg>0. else ""),1 if deflected else 2)
	else:
		if friendly and source==hero:
			event("误中友军  ·  "+FleetData.CODE[victim.profile]+"   /   "+Contact.OUTCOME[result]+("  −%d"%roundi(dmg) if dmg>0. else ""),2,2.8)
		if credited:
			sound.crew.confirmation(result,victim.hp<=0.)
			hits+=1
			hit_tally[result]+=1
			part_tally[zone]+=1
			face_tally[facing]+=1
			if result==3:face_full[facing]+=1
			report={"id":victim.code,"grade":result,"part":region,"zone":zone,"type":victim.profile,"facing":facing,"loss":roundi(dmg),
				"distance":roundi(travel),"down":victim.hp<=0.,"effect":effect}
			report_timer=2.9
			flight.grade_timer=.32
		victim.spotted=4.
		victim.last_seen=victim.position
	if net.hosting and net.state=="battle":
		net.match_room.contact(victim,source,p,surface_hit[1],motion,result,region,zone,facing,dmg,travel,effect)
	if victim.hp<=0.:eliminate(victim,source,credited,special)

func eliminate(victim,source,credited,special):
	if not victim.alive:return
	var abandoned=victim.abandoning+.00001>=ABANDON_SECONDS
	victim.abandoning=0.
	hot_units.erase(victim)
	victim.clear_alarm()
	victim.die()
	if not skirmish:wreck_obstacle(victim)
	var p=victim.position+Vector3.UP*1.6
	if special:
		fx.blast(p,"hit")
		secondaries.append({"at":p,"left":.38})
	else:
		fx.blast(p,"kill")
		sound.spatial("boom",p.distance_to(hero.position),pan(p))
	fx.fire(p,1.15 if special else .86,true)
	if skirmish:
		if victim==hero:
			hero.model.visible=true
			zoom=0
			scanning=false
			service=0.
		if credited and victim.enemy:
			if special:bursts+=1
			if report.get("id",-1)==victim.code:
				report.down=true
				report.effect="弹药殉爆" if special else "击毁"
				report_timer=2.9
		ops.defeated(victim,source,credited,abandoned)
		if net.hosting and net.state=="battle":net.match_room.down(victim,source,special)
		return
	if victim==hero:
		if not large or not ops.takeover():
			finish_battle(false,"车组弃车" if abandoned else "弹药殉爆，座车被毁" if special else "座车被毁")
		elif special:event("原座车发生殉爆",2,2.7)
	elif victim.ally:
		message("%d 号车失去联络。"%victim.code)
	elif credited:
		kills+=1
		if special:bursts+=1
		if report.get("id",-1)==victim.code:
			report.down=true
			report.effect="弹药殉爆" if special else "击毁"
			report_timer=2.9
		if detail_reports():event(FleetData.CODE[victim.profile]+("   /   弹药殉爆" if special else "   /   击毁"),1,2.45)
	elif source!=null and source.ally and ops!=null:
		ops.friendly_kills+=1
		if radio_time<1.:message("%d 号车报告，已清除一辆敌车。"%source.code,3.)

func smoke():
	if net.state=="battle" and not net.hosting:
		net.send(1,["action","smoke",aim_yaw])
		return
	if not hero.alive:return
	if smoke_charges<=0 or smoke_cd>0:
		event("烟幕已用尽" if smoke_charges<=0 else "烟幕准备中")
		return
	var p=hero.position+Vector3.FORWARD.rotated(Vector3.UP,aim_yaw)*6.5
	p.y=field.h(p.x,p.z)
	fx.smoke(p)
	if net.hosting and net.state=="battle":net.match_room.emit(["smoke",hero.code,net.match_room._vec(p)])
	clouds.append({"pos":p+Vector3.UP*2.,"t":12.})
	smoke_charges-=1
	smoke_cd=16.
	sound.play("far",-5.,.73)
	event("烟幕展开   /   12 s")

func can_abandon()->bool:
	return hero!=null and hero.can_abandon(supply)

func abandon_step(u,kits:int,held:bool,dt:float)->bool:
	# The host checks the authoritative inventory and the track pools for
	# the entire hold. Releasing X, a resupply or an alarm cancels it.
	if not held or not u.can_abandon(kits):
		u.abandoning=0.
		return false
	u.abandoning+=dt
	if u.abandoning+.00001<ABANDON_SECONDS:return false
	var source=u.disabler if is_instance_valid(u.disabler) else null
	eliminate(u,source,source==hero,false)
	return true

func maintain(dt,held):
	if not held or not hero.can_repair(supply,under_fire):
		service=0.
		return
	service+=dt
	if service+.00001<hero.repair_seconds(supply):return
	service=0.
	var before=hero.cycle_scale()
	hero.repair_gear(supply)
	max_reload*=hero.cycle_scale()/before
	supply-=1
	hero.heal(.43)
	event("抢修完成",1)
	sound.play("load",1.,.73)

func send_wave():
	wave+=1
	intermission=0.
	lost_contact=0.
	var pattern=ATTACKS[wave-1].duplicate()
	if hard and wave==4:pattern.append([3.,53.])
	var id=wave*10
	for site in pattern:
		var p=field.pos(site[0],site[1])
		var to_center=Field.DEST[1]-p
		var enemy=spawn(p,atan2(-to_center.x,-to_center.z),true,id+1,1)
		enemy.active=true
		id+=1
	hostile_count=pattern.size()
	message(CALLS[wave-1],5.)

func guard(dt):
	zone_range=distance_to_order()
	if zone_range>36.:
		outside+=dt
		if outside>=12.:finish_battle(false,"路口失守")
	else:outside=0.
	var nearest=null
	hostile_count=0
	for u in units:
		if u.enemy and u.alive:
			hostile_count+=1
			if not nearest or u.distance<nearest.distance:nearest=u
	if hostile_count>0:
		if ammo<=0 and missiles.is_empty():finish_battle(false,"弹药耗尽")
		lost_contact+=dt
		if nearest.spotted>0:lost_contact=0.
		if lost_contact>12.:
			var dir=nearest.position-hero.position
			var sector=posmod(roundi(atan2(dir.x,-dir.z)*4./PI),8)
			message("哨兵听见%s侧有动静。"%["北","东北","东","东南","南","西南","西","西北"][sector])
			lost_contact=0.
		return
	if wave>=4:
		finish_battle(true,"补给车队通过了路口")
		return
	if intermission<=0.:
		intermission=11.
		ammo+=6
		smoke_charges+=1
		supply=mini(2,supply+1)
		if not hard:hero.heal(.20)
		message("本轮结束。已送达弹药和烟幕，抓紧时间抢修。",5.)
	intermission-=dt
	if intermission<=0.:send_wave()

func reached_checkpoint():pass

func objectives(dt):
	if large:
		ops.update(dt)
		return
	if defense:
		guard(dt)
		return
	zone_range=distance_to_order()
	hostile_count=0
	for u in units:
		if u.enemy and u.alive and u.squad<=stage:hostile_count+=1
	var inside=zone_range<RADII[stage]
	if inside and hostile_count>0:
		var nearest=null
		for foe in units:
			if foe.enemy and foe.squad<=stage and foe.alive:
				if nearest==null or foe.distance<nearest.distance:nearest=foe
		no_contact+=dt
		if nearest and nearest.spotted>0:no_contact=0.
		if no_contact>11. and nearest:
			var dir=nearest.position-hero.position
			var sector=posmod(roundi(atan2(dir.x,-dir.z)*4./PI),8)
			message("前哨报告，%s侧有引擎声。"%["北","东北","东","东南","南","西南","西","西北"][sector])
			no_contact=0.
	else:no_contact=0.
	if stage<2:
		if hostile_count==0 and inside:
			hold+=dt
			if hold>=2.5:
				hold=0.
				stage+=1
				message("岔路已控制。向教堂推进，敌车在街口活动。" if stage==1 else "村庄已肃清。北边林口有友军等候接应。",6.)
				if not hard:
					ammo+=6
					hero.heal(.13)
					reached_checkpoint()
				zone_range=distance_to_order()
				sound.play("load",1.,1.3)
		else:hold=0.
	elif inside and not reinforced:
		reinforced=true
		message("已与友军会合！两翼发现敌车，守住林口 25 秒。",7.)
		spawn(field.pos(-65.,-183.),-PI*.61,true,62,2)
		spawn(field.pos(66.,-180.),PI*.54,true,63,2)
		ammo+=5
	elif reinforced:
		if inside:hold+=dt
		if hold>=25. and inside and hostile_count==0:finish_battle(true,"走廊已打通")
	if ammo<=0 and missiles.is_empty() and hostile_count>0:finish_battle(false,"弹药耗尽")
	if absf(hero.position.x)>137. or absf(hero.position.z)>185.:
		if notice_cd<=0.:
			message("已经到达作战区域边缘，返回公路。",3.)
			notice_cd=5.

func finish_battle(win,reason):
	if mode!="play":return
	defeated_by=reason
	mode="draw" if skirmish and ops.draw else ("win" if win else "loss")
	zoom=0
	hero.model.visible=true
	show_map=false
	sound.play("radio" if mode=="draw" else mode)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func simulation(dt,gas,steer,brake,trigger,repair,emergency=false):
	# Resolve the final shell and control interval at the match deadline.
	if skirmish and ops.points_mode:
		var left:float=float(time_limit)-time
		if dt+ops.TIME_EPSILON>=left:dt=maxf(0.,left)
	time+=dt
	kick_timer+=dt
	hit_timer+=dt
	advance_feedback(dt)
	advance_alarms(dt,emergency)
	if mode!="play":return
	report_timer=maxf(0.,report_timer-dt)
	under_fire=move_toward(under_fire,0.,dt)
	smoke_cd=move_toward(smoke_cd,0.,dt)
	notice_cd=move_toward(notice_cd,0.,dt)
	radio_time=move_toward(radio_time,0.,dt)
	feedback_time=move_toward(feedback_time,0.,dt)
	for c in clouds.duplicate():
		c.t-=dt
		if c.t<0:clouds.erase(c)
	if hero.alive:
		hero.hit_pause=maxf(0.,hero.hit_pause-dt)
		var driver=hero
		hero.tick(dt,gas,steer,brake,self)
		if mode!="play":return
		if hero!=driver:trigger=false
	if hero.alive:
		maintain(dt,repair)
		if abandon_step(hero,supply,abandon_held,dt):
			trigger=false
			if mode!="play":return
		if hero.alive:aim_camera(dt)
	else:
		camera.position=hero.position+Vector3.UP*7.+Vector3.BACK.rotated(Vector3.UP,aim_yaw)*12.
		camera.look_at(hero.position+Vector3.UP*1.2)
		camera.fov=51.
	if hero.alive and trigger and not scanning:
		if not trigger_held and (hero.wear[0]==3 or hero.cooldown>.15 or service>0. or hero.suppress>0. or ammo<=0 or hero.outside_arc):
			flight.click_pulse=.27
			sound.dry_click()
		fire_player()
	trigger_held=trigger
	for u in units:
		if not u.alive or u==hero:continue
		u.hit_pause=maxf(0.,u.hit_pause-dt)
		if u.remote_control:net.match_room.drive(u,dt)
		elif large:ops.ai.step(self,u,dt)
		elif u.enemy and not preload("res://platoon_ai.gd").repair_step(self,u,dt):u.think(self,dt)
		if mode!="play":return
	process_shells(dt)
	if mode=="play":objectives(dt)
