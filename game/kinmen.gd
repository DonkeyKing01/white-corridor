extends "res://straits.gd"
## Kinmen and the mainland shore at 1:20, baked from the OpenStreetMap coastline
## and SRTM elevation by tools/kinmen/bake.py. Islands keep their real outline,
## position and distance. Kinmen lies south, Xiang'an and Dadeng lie north.
const Chart=preload("res://kinmen_layout.gd")
# The line between both garrisons, west to east.
const MEDIAN=[Vector2(-840,420),Vector2(-560,170),Vector2(-400,-20),Vector2(0,-100),Vector2(230,-120),Vector2(370,-235),Vector2(520,-300),Vector2(840,-330)]
const MARGIN:=34.
# Preset deployments: the forward tank point, then three ship positions.
const FORWARD=[Vector2(15,75),Vector2(190,-262)]
const STATIONS=[[Vector2(-330,110),Vector2(275,55),Vector2(-190,40)],[Vector2(-415,-150),Vector2(180,-175),Vector2(-130,-190)]]
# Stretches of water that warships can hold.
const LANES=[Vector2(-285,-35),Vector2(205,-50),Vector2(600,-305)]
const LANE_NAMES=["厦金水道","金北水道","围头湾"]
const PLACES_ON_CHART=[["大金门",Vector2(150,335)],["大担",Vector2(-690,585)],["厦门",Vector2(-745,60)],["翔安",Vector2(-300,-640)],["小嶝",Vector2(345,-440)],["古宁头",Vector2(-15,130)],["马山",Vector2(560,-95)],["料罗湾",Vector2(330,470)]]
const GRIDS=["shore","height","route","far_shore","far_height"]
const UNITS=[64.,256.,64.,16.,128.]
var ports:Array
var _nx:int
var _nz:int
var _cell:float
var _gx:float
var _gz:float
var _fx:int
var _fz:int
var _far:float
var _shore:PackedFloat32Array
var _hgt:PackedFloat32Array
var _route:PackedFloat32Array
# Parsed ground, finished meshes and the paper chart survive a map change.
static var ground:Dictionary={}
static var zones:Dictionary={}

# The first team holds Kinmen unless it is given the mainland.
func _init(id:int=7,mainland:=false):
	super(8)
	district=id
	is_sea=true
	inverted=mainland
	map_seed=19581
	extent=Vector2(820,640)
	hubs=[]
	site_names=[]
	var names=["烈屿","太武山","澳头","大嶝岛"]
	for i in 4:
		var k:=i^2 if mainland else i
		hubs.append(Chart.SITES[k])
		site_names.append(names[k])
	home=Chart.BASES[int(mainland)]
	rival=Chart.BASES[int(not mainland)]
	hubs+=[home,rival]
	ports=[Chart.PORTS[int(mainland)],Chart.PORTS[int(not mainland)]]
	roads=Chart.ROADS
	_load_ground()

func _load_ground():
	if ground.is_empty():
		var f:=FileAccess.open("res://kinmen/ground.bin",FileAccess.READ)
		var head:=[]
		for i in 10:head.append(f.get_32())
		for i in head[6]:
			var size:=f.get_32()
			var part:=f.get_buffer(f.get_32()).decompress(size,FileAccess.COMPRESSION_DEFLATE)
			if i==5:
				var img:=Image.create_from_data(head[7],head[8],false,Image.FORMAT_RGB8,part)
				ground.chart=ImageTexture.create_from_image(img)
				continue
			var grid:=PackedFloat32Array()
			grid.resize(size/2)
			for k in grid.size():grid[k]=part.decode_s16(k*2)/UNITS[i]
			ground[GRIDS[i]]=grid
		ground.head=head
	_nx=ground.head[0]
	_nz=ground.head[1]
	_cell=ground.head[2]
	_gx=(_nx-1)*_cell*.5
	_gz=(_nz-1)*_cell*.5
	_fx=ground.head[3]
	_fz=ground.head[4]
	_far=ground.head[5]
	_shore=ground.shore
	_hgt=ground.height
	_route=ground.route

# Interpolate on the two triangles of the mesh cell, exactly as drawn.
static func _tri(field:PackedFloat32Array,nx:int,nz:int,cell:float,x:float,z:float)->float:
	var u:=clampf(x/cell+(nx-1)*.5,0.,nx-1.001)
	var v:=clampf(z/cell+(nz-1)*.5,0.,nz-1.001)
	var i:=int(u)
	var j:=int(v)
	u-=i
	v-=j
	var k:=j*nx+i
	if u+v<=1.:return field[k]*(1.-u-v)+field[k+1]*u+field[k+nx]*v
	return field[k+nx+1]*(u+v-1.)+field[k+nx]*(1.-u)+field[k+1]*(1.-v)

# Metres to the waterline, positive on land.
func sand(x:float,z:float)->float:
	if absf(x)<=_gx and absf(z)<=_gz:return _tri(_shore,_nx,_nz,_cell,x,z)
	return _tri(ground.far_shore,_fx,_fz,_far,x,z)

func h(x:float,z:float)->float:
	if absf(x)<=_gx and absf(z)<=_gz:return _tri(_hgt,_nx,_nz,_cell,x,z)
	return _tri(ground.far_height,_fx,_fz,_far,x,z)

func _forest_height(x:float,z:float)->float:
	return h(x,z)

func lane_distance(x:float,z:float)->float:
	if absf(x)>_gx or absf(z)>_gz:return 40.
	return _tri(_route,_nx,_nz,_cell,x,z)

func median(x:float)->float:
	for i in range(1,MEDIAN.size()):
		if x<=MEDIAN[i].x:return lerpf(MEDIAN[i-1].y,MEDIAN[i].y,clampf((x-MEDIAN[i-1].x)/(MEDIAN[i].x-MEDIAN[i-1].x),0.,1.))
	return MEDIAN[-1].y

# Metres behind the front line, for either team.
func depth(q:Vector2,foe:bool)->float:
	return (q.y-median(q.x))*(1. if foe==inverted else -1.)

func territory(q:Vector2,foe:bool)->bool:
	return depth(q,foe)>=MARGIN

func ashore(q:Vector2,site:Vector2)->Vector2:
	for i in 80:
		if sand(q.x,q.y)>=14.:return q
		q=q.move_toward(site,8.)
	return q

func forward(foe:bool)->Vector2:return FORWARD[int(foe!=inverted)]
func station(foe:bool,i:int)->Vector2:return STATIONS[int(foe!=inverted)][i]

# Swimming is slow, so the route finder prefers a bridgehead that is closer by.
func route_cost(grid:AStarGrid2D):
	for x in range(grid.region.position.x,grid.region.end.x):
		for z in range(grid.region.position.y,grid.region.end.y):
			if sand(x*3.,z*3.)<-1.:grid.set_point_weight_scale(Vector2i(x,z),1.45)

# ------------------------------------------------------------- paper chart
func draw_islands(brush,center:Vector2,scale1:float):
	var size1:Vector2=Vector2(ground.head[7],ground.head[8])*ground.head[9]*scale1
	# The chart is slightly taller than the paper. Show the matching part only.
	var paper:=Rect2(center-Vector2(287,375),Vector2(574,750))
	var part:=Rect2(((paper.position-center)/size1+Vector2.ONE*.5)*Vector2(ground.head[7],ground.head[8]),paper.size/size1*Vector2(ground.head[7],ground.head[8]))
	brush.draw_texture_rect_region(ground.chart,paper,part)
	for row in PLACES_ON_CHART:
		var at:Vector2=center+(row[1] as Vector2)*scale1
		brush.draw_string_outline(SIGN_FONT,at-Vector2(60,-5),row[0],HORIZONTAL_ALIGNMENT_CENTER,120,14,5,Color(.90,.93,.84,.80))
		brush.draw_string(SIGN_FONT,at-Vector2(60,-5),row[0],HORIZONTAL_ALIGNMENT_CENTER,120,14,Color(.09,.19,.20,.95))

# Deployable ground or water of one side, tinted, with a crisp rim.
func draw_zone(ui,center:Vector2,scale1:float,foe:bool,naval:bool,zone:Color):
	var key:=int(foe!=inverted)*2+int(naval)
	if not zones.has(key):
		var img:=Image.create(_nx,_nz,false,Image.FORMAT_LA8)
		for j in _nz:
			for i in _nx:
				var q:=Vector2(i*_cell-_gx,j*_cell-_gz)
				if absf(q.x)>extent.x-30. or absf(q.y)>extent.y-50.:continue
				var d:float=_shore[j*_nx+i]
				var gap:=minf(depth(q,foe)-MARGIN,-d-15. if naval else d-10.)
				if gap<-2.:continue
				var rim:=1.-clampf(absf(gap-3.)/5.,0.,1.)
				img.set_pixel(i,j,Color(1,1,1,clampf(gap/4.+.5,0.,1.)*lerpf(.5,1.,rim)))
		zones[key]=ImageTexture.create_from_image(img)
	var span:=Vector2(_nx,_nz)*_cell*scale1
	ui.draw_texture_rect(zones[key],Rect2(center-span*.5,span),false,Color(zone,.92))

func lanes()->Array:
	if _clipped.is_empty():
		var box:=PackedVector2Array([-extent,Vector2(extent.x,-extent.y),extent,Vector2(-extent.x,extent.y)])
		for r in Chart.ROADS:
			for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array(r),box):_clipped.append(part)
	return _clipped
var _clipped:=[]

# ------------------------------------------------------------- ground
func terrain():
	if not ground.has("land"):_bake()
	for i in 4:
		var surface:=MeshInstance3D.new()
		surface.mesh=ground[["land","sea","far_land","far_sea"][i]]
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://straits_sea.gdshader") if i%2==1 else preload("res://straits_ground.gdshader")
		mat.set_shader_parameter("grain",grain)
		if i%2==0:mat.set_shader_parameter("sea",true)
		surface.material_override=mat
		surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(surface)

func _bake():
	var up:=PackedVector3Array()
	var land:=PackedVector3Array()
	var water:=PackedVector3Array()
	var coords:=PackedVector2Array()
	var index:=PackedInt32Array()
	var normals:=PackedVector3Array()
	for v in [land,water,up,normals]:v.resize(_nx*_nz)
	coords.resize(_nx*_nz)
	for j in _nz:
		for i in _nx:
			var k:=j*_nx+i
			var x:=i*_cell-_gx
			var z:=j*_cell-_gz
			land[k]=Vector3(x,_hgt[k],z)
			water[k]=Vector3(x,0.,z)
			coords[k]=Vector2(_shore[k],_route[k])
			up[k]=Vector3.UP
			normals[k]=Vector3.UP
			if i>0 and j>0 and i<_nx-1 and j<_nz-1:normals[k]=Vector3(_hgt[k-1]-_hgt[k+1],2.*_cell,_hgt[k-_nx]-_hgt[k+_nx]).normalized()
	for j in _nz-1:
		for i in _nx-1:
			var k:=j*_nx+i
			index.append_array(PackedInt32Array([k,k+1,k+_nx,k+1,k+_nx+1,k+_nx]))
	ground.land=_surface(land,normals,coords,index)
	ground.sea=_surface(water,up,coords,index)
	# Surroundings in 16 m cells, then six rings that carry on to the horizon.
	const RIM=6
	var row:=_fx+2*RIM
	var rows:=_fz+2*RIM
	var far:=PackedVector3Array()
	var flat:=PackedVector3Array()
	coords.clear()
	index.clear()
	for j in range(-RIM,_fz+RIM):
		for i in range(-RIM,_fx+RIM):
			var x:=_edge(i,_fx)
			var z:=_edge(j,_fz)
			var k:=clampi(j,0,_fz-1)*_fx+clampi(i,0,_fx-1)
			far.append(Vector3(x,ground.far_height[k]-.25,z))
			flat.append(Vector3(x,-.05,z))
			coords.append(Vector2(ground.far_shore[k],40.))
	normals.resize(far.size())
	normals.fill(Vector3.UP)
	for j in range(1,rows-1):
		for i in range(1,row-1):
			var k:=j*row+i
			normals[k]=(far[k+row]-far[k-row]).cross(far[k+1]-far[k-1]).normalized()
	for j in rows-1:
		for i in row-1:
			var k:=j*row+i
			# Leave out what the fine mesh covers, less one cell of overlap.
			var a:=far[k]
			var b:=far[k+row+1]
			if a.x>-_gx+20. and b.x<_gx-20. and a.z>-_gz+20. and b.z<_gz-20.:continue
			index.append_array(PackedInt32Array([k,k+1,k+row,k+1,k+row+1,k+row]))
	up.resize(far.size())
	up.fill(Vector3.UP)
	ground.far_land=_surface(far,normals,coords,index)
	ground.far_sea=_surface(flat,up,coords,index)

func _edge(i:int,n:int)->float:
	var x:=(i-(n-1)*.5)*_far
	if i<0:return x-pow(-i,2)*40.
	if i>=n:return x+pow(i-n+1,2)*40.
	return x

# ------------------------------------------------------------- buildings
func architecture():
	Builders.new().install(art)
	for i in 6:_strongpoint(hubs[i],i)
	var n:=0
	for q:Vector2 in Chart.TOWNS:
		_village(q,n)
		n+=1
	_obstacles()
	for i in 2:_harbour(ports[i],i==1)
	# A marked line of buoys shows each stretch of open water.
	for lane in LANES:
		for k in 8:_buoy(lane+Vector2.from_angle(k*TAU/8.)*Convoy.REACH,k%2==0)

func _fits(q:Vector2,span:Vector2,lane:=5.)->bool:
	var r:=span.length()*.5
	if absf(q.x)>extent.x-6. or absf(q.y)>extent.y-6. or lane_distance(q.x,q.y)<r+lane or _near_lot(q):return false
	for c in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		if sand(q.x+c.x*span.x*.5,q.y+c.y*span.y*.5)<7. or _near_lot(q+c*span*.5):return false
	return absf(h(q.x+span.x*.5,q.y)-h(q.x-span.x*.5,q.y))<1.6 and absf(h(q.x,q.y+span.y*.5)-h(q.x,q.y-span.y*.5))<1.6

func _try(key:String,q:Vector2,span:Vector2,top:float,turn:int,scale3:=Vector3.ONE,lane:=5.)->bool:
	var size2:=span if turn%2==0 else Vector2(span.y,span.x)
	if not _fits(q,size2,lane):return false
	_solid(key,q,span,top,turn,scale3)
	return true

# Cover around a relay or base. The circle itself stays open for tanks.
func _strongpoint(q:Vector2,i:int):
	var s:=1. if q.y>0. else -1.
	for v in [Vector2(-54,-31),Vector2(-33,-53),Vector2(74,26),Vector2(-56,39),Vector2(31,57),Vector2(58,-48)]:
		_try("quay",q+v*s,Vector2(13,8),5.1,int(absf(v.x)>55.))
	for v in [Vector2(-36,14),Vector2(18,-44),Vector2(26,34),Vector2(-32,-20)]:
		_try("crates",q+v*s,Vector2(3.75,2.25),2.4,0,Vector3.ONE*1.5,2.)
	for v in [Vector2(-76,8),Vector2(66,-20),Vector2(-14,74),Vector2(14,-76)]:
		_try("lookout",q+v*s,Vector2(5,5),1.4,0,Vector3.ONE,2.)
	if i in [0,3]:_try("beacon",q+Vector2(44,-12)*s,Vector2(6.8,6.8),21.,0)
	elif i<4:_try("shrine",q+Vector2(43,-22)*s,Vector2(17,11),9.7,0)

# Red-tiled villages stand where the real ones do. The Xiamen shore and the
# larger mainland towns get taller terraces.
func _village(q:Vector2,n:int):
	if _central(q,34.):return
	var urban:=q.x<-600. or q.y<-430.
	var turn:=n%2
	var built:=0
	for i in 12:
		var v:=Vector2((i%4-1.5)*21.,(i/4-1)*18.5)+Vector2(rng.randf_range(-3.,3.),rng.randf_range(-2.5,2.5))
		if turn:v=Vector2(v.y,v.x)
		if rng.randf()<.22:continue
		if urban and i%3!=1:
			var style:=(n+i)%5
			if _try("row"+str(style),q+v*1.25,Vector2(18,18),3.9+Builders.LEVELS[style]*3.05,(turn+i)%4,Vector3(.6,1.,.6)):built+=1
		elif _try("quay",q+v,Vector2(13,8),5.1,turn+2*(i%2)):built+=1
		if built>=(6 if urban else 5):break
	if n%6==2:_try("shrine",q+Vector2(40,-4),Vector2(17,11),9.7,turn)

# Anti-landing rails on the beaches that face the other shore. The gaps let a
# column through.
func _obstacles():
	var placed:=PackedVector2Array()
	for i in 5000:
		if placed.size()>=44:break
		var q:=Vector2(rng.randf_range(-600.,760.),rng.randf_range(-330.,330.))
		var d:=sand(q.x,q.y)
		if d<1. or d>4.5 or absf((q.y-median(q.x)))>260. or _near_lot(q):continue
		var near:=false
		for a in placed:
			if a.distance_squared_to(q)<34.*34.:near=true
		if near:continue
		placed.append(q)
		var across:=absf(sand(q.x+3.,q.y)-sand(q.x-3.,q.y))>absf(sand(q.x,q.y+3.)-sand(q.x,q.y-3.))
		_solid("spikes",q,Vector2(9.,2.4),1.5,int(across))

func _harbour(q:Vector2,_foe:bool):
	# Two piers on the closest shore, clear of the berths.
	var ashore:=[]
	for k in 48:
		var ray:=Vector2.from_angle(k*TAU/48.)
		for r in range(20,190,4):
			var p:=q+ray*r
			if sand(p.x,p.y)>-20.:
				ashore.append([r,p])
				break
	ashore.sort_custom(func(a,b):return a[0]<b[0])
	var kept:=[]
	for row in ashore:
		var p:Vector2=row[1]
		if kept.size()>=2 or kept.any(func(a):return a.distance_to(p)<62.):continue
		kept.append(p)
		var turn:=int(absf(sand(p.x+4.,p.y)-sand(p.x-4.,p.y))>absf(sand(p.x,p.y+4.)-sand(p.x,p.y-4.)))
		var size2:=Vector2(7,46) if turn==0 else Vector2(46,7)
		block(p.x,p.y,size2.x,size2.y,1.5)
		houses.append(Vector4(p.x,p.y,size2.x,size2.y))
		_add("pier",Vector3(p.x,0.,p.y),turn*PI*.5,Vector3.ONE)
	# Floats on a cable mark the net around the anchorage.
	var links:=roundi(TAU*Flotilla.GUARD/8.)
	for k in links:
		var angle:=k*TAU/links
		var p:=q+Vector2.from_angle(angle)*Flotilla.GUARD
		if sand(p.x,p.y)>-9.:continue
		_add("float",Vector3(p.x,.02,p.y),PI*.5-angle,Vector3.ONE)
		if k%12==0:_buoy(p,true)

func _buoy(q:Vector2,red:bool):
	if sand(q.x,q.y)>-6.:return
	_add("buoy_red" if red else "buoy_green",Vector3(q.x,-.1,q.y),rng.randf()*TAU,Vector3.ONE)

# ------------------------------------------------------------- vegetation
func forest():
	# Granite breaks through on Taiwu Shan and the lesser hills.
	for i in 900:
		var q:=Vector2(rng.randf_range(-800,800),rng.randf_range(-620,620))
		if h(q.x,q.y)<9. or lane_distance(q.x,q.y)<9. or _near_lot(q) or _central(q,12.):continue
		var s:=rng.randf_range(.8,3.1)
		var span:=Vector2(2.1,1.67)*s
		if s>1.7:
			block(q.x,q.y,span.x,span.y,.99*s)
			_clear_lot(Rect2(q-span*.5,span).grow(2.))
		_plant("rock",q,s)
	for i in 7800:
		var q:=Vector2(rng.randf_range(-_gx,_gx),rng.randf_range(-_gz,_gz))
		if sand(q.x,q.y)<14. or _near_lot(q) or _central(q,6.) or lane_distance(q.x,q.y)<9.:continue
		# Woods stand in clumps with open fields between them.
		if sin(q.x*.021+1.7*sin(q.y*.013))+cos(q.y*.024-q.x*.006)<-.35:continue
		_plant(["jungle","coconut","apple","scrub"][i%4],q,rng.randf_range(.52,1.14))

func scatter():
	for i in 14000:
		var q:=Vector2(rng.randf_range(-825,825),rng.randf_range(-645,645))
		var d:=sand(q.x,q.y)
		if d<2. or _near_lot(q) or lane_distance(q.x,q.y)<5.:continue
		_plant("stone" if d<11. else ("fern" if i%5==0 else "grass"),q,rng.randf_range(.41,1.29))
