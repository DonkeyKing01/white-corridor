extends RefCounted
## Water navigation, anchorages, escort cover and ship handling for the straits.
## Ships share the match clock and roster with tanks but use their own grid.
const CELL:=8.
const SHOAL:=15.
# Radius of the net around either anchorage. Hostile ships stay outside.
const GUARD:=140.
const ESCORT:=92.
const SHORE_DOCK:=250.
var g
var field
# One grid per side, since each is shut out of the other's anchorage.
var grids:Array[AStarGrid2D]=[]
var ports:Array
var berths:=[[],[]]
var posts:=[]
static var shoals:PackedByteArray=[]

func _init(game):
	g=game
	field=g.field
	ports=field.ports
	var span:=Vector2i(g.limits/CELL)
	var region:=Rect2i(-span,span*2+Vector2i.ONE)
	var fresh:=shoals.size()!=region.size.x*region.size.y
	if fresh:shoals.resize(region.size.x*region.size.y)
	for side in 2:
		var grid:=AStarGrid2D.new()
		grid.region=region
		grid.cell_size=Vector2(CELL,CELL)
		grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		var k:=0
		for z in range(region.position.y,region.end.y):
			for x in range(region.position.x,region.end.x):
				var q:=Vector2(x,z)*CELL
				if fresh and side==0:
					var edge:bool=absf(q.x)>g.limits.x-16. or absf(q.y)>g.limits.y-16.
					shoals[k]=1 if edge or field.sand(q.x,q.y)>-SHOAL else 0
				if shoals[k] or q.distance_squared_to(ports[1-side])<(GUARD+14.)*(GUARD+14.):grid.set_point_solid(Vector2i(x,z))
				k+=1
		grids.append(grid)
		_moorings(side)
	for i in 4:posts.append(_ring(field.hubs[i],60.,300.,28))
	for lane:Vector2 in field.LANES:
		var spots:=[]
		for r in [0.,55.,95.]:
			for i in (1 if r==0. else 8):
				var q:Vector2=lane+Vector2.from_angle(TAU*i/8.)*r
				if field.sand(q.x,q.y)<-27.:spots.append(q)
		posts.append(spots)

# Deep berths, closest to the middle of the anchorage first.
func _moorings(side:int):
	var port:Vector2=ports[side]
	for x in range(-3,4):
		for y in range(-3,4):
			var q:Vector2=port+Vector2(x*40.+(20. if y%2 else 0.),y*38.)
			if q.distance_to(port)<GUARD-22. and field.sand(q.x,q.y)<-26.:berths[side].append(q)
	berths[side].sort_custom(func(a,b):return a.distance_squared_to(port)<b.distance_squared_to(port))

# Firing positions just off a beach, in water that is open to both sides.
func _ring(site:Vector2,near:float,far:float,rays:int)->Array:
	var out:=[]
	for i in rays:
		var ray:=Vector2.from_angle(TAU*i/rays)
		for r in range(int(near),int(far),6):
			var q:=site+ray*r
			if absf(q.x)>g.limits.x-40. or absf(q.y)>g.limits.y-40.:break
			if field.sand(q.x,q.y)>-27.:continue
			if not solid(q):out.append(q)
			break
	return out

func cell(q:Vector2)->Vector2i:
	var region:=grids[0].region
	return Vector2i((q/CELL).round()).clamp(region.position,region.end-Vector2i.ONE)

func solid(q:Vector2,foe:=false)->bool:
	return grids[int(foe)].is_point_solid(cell(q))

func near_water(q:Vector2,foe:=false)->Vector2:
	var grid:=grids[int(foe)]
	var origin:=cell(q)
	if not grid.is_point_solid(origin):return q
	for ring in range(1,34):
		var best:=Vector2.INF
		var closest:=INF
		for x in range(-ring,ring+1):
			for y in range(-ring,ring+1):
				if absi(x)!=ring and absi(y)!=ring:continue
				var c:=origin+Vector2i(x,y)
				if not grid.is_in_boundsv(c) or grid.is_point_solid(c):continue
				var p:=Vector2(c)*CELL
				if p.distance_squared_to(q)<closest:
					closest=p.distance_squared_to(q)
					best=p
		if best.is_finite():return best
	return ports[int(foe)]

func path(a:Vector3,b:Vector3,foe:=false)->PackedVector3Array:
	var start:=cell(near_water(Vector2(a.x,a.z),foe))
	var goal:=cell(near_water(Vector2(b.x,b.z),foe))
	var out:=PackedVector3Array()
	for p in grids[int(foe)].get_point_path(start,goal,true):out.append(Vector3(p.x,0.,p.y))
	return out

func _taken(q:Vector2,ship,room:float)->bool:
	for v in g.units:
		if v==ship or not v.naval or not v.alive:continue
		if Vector2(v.position.x,v.position.z).distance_squared_to(q)<room*room:return true
	return false

func berth(ship,foe:bool)->Vector3:
	for q:Vector2 in berths[int(foe)]:
		if not _taken(q,ship,34.):return Vector3(q.x,0.,q.y)
	return Vector3.INF

func home(foe:bool)->Vector2:
	return ports[int(foe)]

# Prefer the near side of an island and leave room for another ship.
func post(ship,site:int,shuffle:float=0.)->Vector3:
	var best:=INF
	var picked:=near_water(field.hubs[site] if site<4 else field.LANES[site-4],ship.enemy)
	var from:=Vector2(ship.position.x,ship.position.z)
	for q:Vector2 in posts[site]:
		if solid(q,ship.enemy):continue
		var cost:=from.distance_to(q)+randf()*shuffle
		if _taken(q,ship,70.):cost+=260.
		if from.distance_squared_to(q)<900.:cost+=shuffle
		if cost<best:
			best=cost
			picked=q
	return Vector3(picked.x,0.,picked.y)

func escorted(u)->bool:
	if g.ops and g.ops.get("convoy") and g.ops.convoy.controls(u):return true
	for v in g.units:
		if v.naval and v.alive and v.enemy==u.enemy and v.position.distance_squared_to(u.position)<ESCORT*ESCORT:return true
	return false

# 4 is the anchorage. 0 to 3 are friendly harbours within signalling range.
func dock(ship)->int:
	if ship.stagger>0. or ship.danger_left>0. or absf(ship.speed)>4.6:return -1
	var q:=Vector2(ship.position.x,ship.position.z)
	if q.distance_squared_to(home(ship.enemy))<(GUARD+20.)*(GUARD+20.):return 4
	var side:=-1 if ship.enemy else 1
	var best:=-1
	var closest:=SHORE_DOCK*SHORE_DOCK
	for i in 4:
		if g.ops.owner[i]!=side or g.ops.contested[i]:continue
		var d:float=q.distance_squared_to(field.hubs[i])
		if d<closest:
			closest=d
			best=i
	return best

func _slope(x:float,z:float)->Vector2:
	var v:=Vector2(field.sand(x+3.,z)-field.sand(x-3.,z),field.sand(x,z+3.)-field.sand(x,z-3.))
	return v.normalized() if v.length_squared()>.0001 else Vector2(-x,-z).normalized()*-1.

func sail(ship,p:Vector3,dt:float)->Vector3:
	p.x=clampf(p.x,-g.limits.x+12.,g.limits.x-12.)
	p.z=clampf(p.z,-g.limits.y+14.,g.limits.y-14.)
	var net:Vector2=ports[0 if ship.enemy else 1]
	var clear:=Vector2(p.x,p.z)-net
	if clear.length_squared()<GUARD*GUARD:
		clear=clear.normalized()*GUARD if clear.length_squared()>1. else Vector2.RIGHT*GUARD
		p.x=net.x+clear.x
		p.z=net.y+clear.y
	var f:Vector3=ship.forward()
	for s in [1.,-1.,0.]:
		var q:Vector3=p+f*(ship.span*s)
		var need:float=ship.beam+(3.5 if s!=0. else 5.)
		var depth:float=-field.sand(q.x,q.z)
		if depth>=need:continue
		var inland:=_slope(q.x,q.z)
		p-=Vector3(inland.x,0.,inland.y)*minf(need-depth,3.)
		# The bow or stern swings off the shoal instead of digging in.
		if s!=0.:
			var cross:=f.x*inland.y-f.z*inland.x
			ship.yaw=wrapf(ship.yaw+s*(1. if cross>0. else -1.)*dt*.24,-PI,PI)
		ship.speed*=exp(-dt*.55)
	var a:Vector3=p-f*ship.span
	var b:Vector3=p+f*ship.span
	for v in g.units:
		if v==ship:continue
		var d2:float=p.distance_squared_to(v.position)
		if v.naval:
			if not v.alive and v.sink_age>2.5 or d2>pow(ship.span+v.span+12.,2.):continue
			var vf:Vector3=v.forward()*v.span
			var pair:=Geometry3D.get_closest_points_between_segments(a,b,v.position-vf,v.position+vf)
			var off:Vector3=pair[0]-pair[1]
			off.y=0.
			var gap:float=ship.beam+v.beam+1.
			var d:=off.length()
			if d>=gap:continue
			var push:=off/d if d>.05 else f.cross(Vector3.UP)
			p+=push*(gap-d)
			a+=push*(gap-d)
			b+=push*(gap-d)
		elif v.alive and v.afloat and d2<pow(ship.span+6.,2.):
			# The bow wave shoulders a wading tank aside without damage.
			v.position=fend(v,v.position,ship,p)
	return p

# Clear a vehicle's position of a warship's side.
func fend(tank,p:Vector3,ship,at:Vector3)->Vector3:
	if not ship.alive and ship.sink_age>2.5:return p
	var f:Vector3=ship.forward()*ship.span
	var close:=Geometry3D.get_closest_point_to_segment(p,at-f,at+f)
	var off:=p-close
	off.y=0.
	var gap:float=ship.beam+1.75*tank.hull_width
	var d:=off.length()
	if d>=gap:return p
	return p+(off/d if d>.05 else ship.forward().cross(Vector3.UP))*(gap-d)

# ------------------------------------------------------------- AI helm
func helm(ship,dt:float):
	var gas:=0.
	var turn:=0.
	var brake:=false
	if ship.stuck>1.3 and ship.back_out<=0.:
		ship.back_out=2.8
		ship.stuck=0.
		ship.compass=1. if randf()>.5 else -1.
		ship.route.clear()
		ship.next_move=0.
	if ship.next_move<=0. and ship.back_out<=0.:
		ship.route=path(ship.position,ship.destination,ship.enemy)
		ship.waypoint=0
		ship.goal=ship.destination
		ship.next_move=randf_range(5.,8.)
	var gap:float=Vector2(ship.position.x-ship.destination.x,ship.position.z-ship.destination.z).length()
	if ship.back_out>0.:
		ship.back_out-=dt
		gas=-1.
		turn=ship.compass
	elif gap>26. and not ship.route.is_empty():
		var reach:float=ship.span+13.
		while ship.waypoint<ship.route.size()-1 and ship.position.distance_squared_to(ship.route[ship.waypoint])<reach*reach:ship.waypoint+=1
		var ahead:Vector3=ship.route[mini(ship.waypoint+1,ship.route.size()-1)]
		var v:Vector3=ahead-ship.position
		var ang:=angle_difference(ship.yaw,atan2(-v.x,-v.z))
		turn=clampf(ang*1.7-ship.turn*.9,-1.,1.)
		gas=clampf(1.12-absf(ang)*.62,.20,1.)*clampf(gap/70.,.36,1.)
		# Hold a steady firing speed once the guns bear.
		if ship.line and gap<170.:gas=minf(gas,.52)
	else:
		# On station: open the broadside and keep a little way on.
		if ship.line and ship.target:
			var v:Vector3=ship.target.position-ship.position
			var bearing:=atan2(-v.x,-v.z)
			var left:=angle_difference(ship.yaw,bearing+PI*.5)
			var right:=angle_difference(ship.yaw,bearing-PI*.5)
			var ang:=left if absf(left)<absf(right) else right
			turn=clampf(ang*1.2-ship.turn*.8,-1.,1.)
			gas=.16 if absf(ang)>.4 else 0.
		else:gas=0.
	var f:Vector3=ship.forward()
	var starboard:=f.cross(Vector3.UP)
	for v in g.units:
		if v==ship or not v.naval or not v.alive:continue
		var off:Vector3=v.position-ship.position
		var front:=off.dot(f)
		var side:=off.dot(starboard)
		if front<=0. or front>ship.span+v.span+34. or absf(side)>ship.beam+v.span*.55+8.:continue
		turn=clampf(turn*.3+(1. if side>=0. else -1.)*.9,-1.,1.)
		gas=minf(gas,.42)
	ship.tick(dt,gas,turn,brake,g)

func draw_chart(brush,center:Vector2,scale1:float,color:Color):
	for port:Vector2 in ports:
		var at:=center+port*scale1
		for i in 40:
			var a:=TAU*i/40.
			var q:=port+Vector2.from_angle(a)*GUARD
			if field.sand(q.x,q.y)<-9.:brush.draw_arc(at,GUARD*scale1,a-.05,a+.05,4,Color(color,.75),1.4,true)
		brush.draw_arc(at,9.,0.,TAU,28,Color(color,.8),1.3,true)
		brush.draw_line(at-Vector2(0,7),at+Vector2(0,7),color,1.6,true)
		brush.draw_line(at-Vector2(4,4),at+Vector2(4,-4),color,1.6,true)
		brush.draw_arc(at+Vector2(0,1),6.,.25,PI-.25,12,color,1.6,true)
