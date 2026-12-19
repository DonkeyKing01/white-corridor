extends "res://field.gd"

# A fictional winter valley. All map, ground and AI road data originate here.
const LIMITS = Vector2(480,620)
const ROAD_SIZE = Vector2i(2304,2816)
const ROAD_SCALE = 2.
const WINTER_DISTRICTS=preload("res://winter_layout20.gd")
const CENTRES = [
	Vector2(0,510),Vector2(-250,210),Vector2(245,135),Vector2(0,-100),Vector2(0,-465)
]
const NETWORK = [
	[Vector2(-25,700),Vector2(0,569),Vector2(0,510),Vector2(2,444),
	Vector2(19,385),Vector2(18,353),Vector2(18,265),Vector2(-13,210),Vector2(-12,170),
	Vector2(4,62),Vector2(0,-53),Vector2(0,-100),Vector2(-8,-197),
	Vector2(8,-276),Vector2(12,-347),Vector2(0,-426),Vector2(0,-465),
	Vector2(0,-518),Vector2(-16,-588),Vector2(-19,-700)],
	[Vector2(0,510),Vector2(-61,454),Vector2(-109,382),Vector2(-204,296),
	Vector2(-250,210),Vector2(-230,155),Vector2(-140,34),Vector2(-83,-11),
	Vector2(-32,-80),Vector2(0,-100)],
	[Vector2(0,510),Vector2(58,428),Vector2(162,331),Vector2(207,267),
	Vector2(245,135),Vector2(210,70),Vector2(119,-1),Vector2(72,-64),Vector2(0,-100)],
	[Vector2(-575,257),Vector2(-385,232),Vector2(-250,210),
	Vector2(-132,177),Vector2(-12,170),Vector2(138,135),Vector2(245,135),Vector2(360,99),Vector2(575,94)],
	[Vector2(-250,210),Vector2(-307,97),Vector2(-322,-14),Vector2(-300,-129),
	Vector2(-280,-238),Vector2(-213,-329),Vector2(-141,-367),Vector2(-77,-436),Vector2(0,-465)],
	[Vector2(245,135),Vector2(304,33),Vector2(307,-115),Vector2(258,-235),
	Vector2(190,-308),Vector2(161,-378),Vector2(0,-465)],
	[Vector2(-300,-129),Vector2(-168,-107),Vector2(-74,-111),Vector2(0,-100),
	Vector2(80,-102),Vector2(178,-122),Vector2(307,-115)],
	[Vector2(-213,-329),Vector2(-104,-307),Vector2(8,-276),
	Vector2(91,-279),Vector2(190,-308)],
	# Twin streets around the market, with a western exit to the lumber yard.
	[Vector2(-109,382),Vector2(-54,353),Vector2(18,353),Vector2(92,353),Vector2(162,331)],
	[Vector2(-54,353),Vector2(-54,265),Vector2(-132,177)],
	[Vector2(-204,296),Vector2(-134,265),Vector2(-54,265),Vector2(18,265),Vector2(112,265),Vector2(207,267)],
	[Vector2(-230,155),Vector2(-197,58),Vector2(-208,-21),Vector2(-168,-107),Vector2(-104,-307)]
]
var roads=NETWORK
var hubs=CENTRES
var base_dir="res://valley/"
var map_seed=440126
var _distances:Image
var _lots:Array[Rect2]=[]
var _anchors:Array[Vector2]=[]

var _map_lanes:Array=[]

func lanes() -> Array:
	if _map_lanes.is_empty():
		# Outside the playable rectangle, roads continue into the hills.
		# Clip their end segments for the tactical map.
		_map_lanes=roads.duplicate(true)
		for line in _map_lanes:
			for end in [0,line.size()-1]:
				var a:Vector2=line[end]
				var b:Vector2=line[1 if end==0 else line.size()-2]
				if absf(a.x)>LIMITS.x:
					line[end]=a.lerp(b,(signf(a.x)*LIMITS.x-a.x)/(b.x-a.x))
				elif absf(a.y)>LIMITS.y:
					line[end]=a.lerp(b,(signf(a.y)*LIMITS.y-a.y)/(b.y-a.y))
	return _map_lanes

func road(z):
	var lane=roads[0]
	for i in range(1,lane.size()):
		if z>=lane[i].y:
			return lerpf(lane[i-1].x,lane[i].x,(z-lane[i-1].y)/(lane[i].y-lane[i-1].y))
	return lane.back().x

func lane_distance(x:float,z:float)->float:
	var i=floori(x*ROAD_SCALE+ROAD_SIZE.x*.5)
	var j=floori(z*ROAD_SCALE+ROAD_SIZE.y*.5)
	if i<0 or j<0 or i>=ROAD_SIZE.x or j>=ROAD_SIZE.y:return 20.
	return 20.*_distances.get_pixel(i,j).r

func h(x:float,z:float)->float:
	var ridge=smoothstep(326.,556.,absf(x))+.83*smoothstep(529.,766.,absf(z))
	var edge=smoothstep(499.,856.,absf(x))+smoothstep(645.,936.,absf(z))
	var floor_y=1.54*sin(x*.017+z*.009)+1.77*cos(z*.016)+.71*sin(x*.034-z*.021)
	var roll=2.5*sin(x*.0095+z*.004)*cos(z*.014)-1.91*sin(z*.0078-x*.017)
	var drift=.108*sin(x*.084)*cos(z*.063)+.205*sin(z*.051+x*.046)
	if z>183. and z<430. and absf(x)<178.:
		# The village sits on a low shelf between the winding farm roads.
		var shelf=(1.-smoothstep(71.,178.,absf(x)))*(1.-smoothstep(46.,121.,absf(z-308.)))
		roll=lerpf(roll,2.3-floor_y,shelf)
	var rise=0.
	if ridge>0.:
		rise=ridge*(16.+5.6*sin(x*.023-z*.014)+4.8*cos(x*.037+z*.029))
	if edge>0.:
		rise+=minf(1.24,edge)*(67.+19.*sin(x*.007+z*.009)+10.*cos(x*.013-z*.014)+2.6*sin(x*.031+z*.023))
	return floor_y+roll+drift+rise

func setup():
	rng.seed=map_seed
	_distances=load(base_dir+"lanes.res")
	var snow_noise=FastNoiseLite.new()
	snow_noise.seed=104
	snow_noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	snow_noise.frequency=.038
	snow_noise.fractal_octaves=5
	snow_noise.fractal_gain=.57
	var img=snow_noise.get_seamless_image(512,512,false,false,.23)
	img.generate_mipmaps()
	grain=ImageTexture.create_from_image(img)
	lighting()
	env.fog_density=.00225
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.27
	sun.directional_shadow_blend_splits=false
	terrain()
	biome.make(self,grain)
	architecture()
	forest()
	add_child(fences)
	scatter()
	fences.compile(grain)
	biome.compile()
	for node in get_children():
		if node is MultiMeshInstance3D:
			if node.multimesh.mesh==biome.meshes[2]:
				node.visibility_range_end=626.
				node.visibility_range_end_margin=26.
			elif node.multimesh.mesh in [biome.meshes[0],biome.meshes[1],biome.meshes[3],biome.meshes[4]]:
				node.visibility_range_end=408.
				node.visibility_range_end_margin=23.
			elif node.multimesh.mesh in [biome.meshes[11],biome.meshes[12],biome.meshes[13],biome.meshes[14],biome.meshes[17]]:
				node.visibility_range_end=202.
				node.visibility_range_end_margin=18.
	make_tracks()
	add_child(weather)
	snow()

func dusk(on:bool):
	super.dusk(on)
	env.fog_density=.00335 if on else .00225

func terrain():
	var landscape=load(base_dir+"terrain.scn").instantiate()
	var surface=ShaderMaterial.new()
	surface.shader=preload("res://valley/roads.gdshader")
	surface.set_shader_parameter("grain",grain)
	surface.set_shader_parameter("route",ImageTexture.create_from_image(_distances))
	surface.set_shader_parameter("route_size",Vector2(ROAD_SIZE)/ROAD_SCALE)
	for tile in landscape.get_children():
		tile.material_override=surface
	add_child(landscape)

# A central clearing is guaranteed for every objective. The same mask protects
# a generous navigable corridor on both sides of every district road.
var _spaces={}
func _central(p:Vector2,r:float)->bool:
	for a in hubs:
		if p.distance_squared_to(a)<(31.+r)*(31.+r):return true
	return false

func _lane_free(p:Vector2,r:float)->bool:
	if r<19.4:return lane_distance(p.x,p.y)>r+.46
	for way in roads:
		for i in range(1,way.size()):
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,way[i-1],way[i]))<r*r:return false
	return true

func _lotkey(p:Vector2)->Vector2i:
	return Vector2i(floori(p.x/32.),floori(p.y/32.))

func _near_lot(p:Vector2)->bool:
	for lot in _spaces.get(_lotkey(p),[]):
		if lot.has_point(p):return true
	return false

func _reserve(p:Vector2,size:Vector2,top:float,padding=1.35)->bool:
	var r=size.length()*.5
	if _central(p,r) or not _lane_free(p,r+9.5):return false
	var q=Rect2(p-size*.5,size)
	for item in _lots:
		if q.grow(padding).intersects(item):return false
	_lots.append(q)
	_clear_lot(q.grow(3.5))
	if top>0.:block(p.x,p.y,size.x,size.y,top)
	return true

# Key open ground as well as buildings into the vegetation lookup. This does
# not add a collision rectangle or change any of the navigation data.
func _clear_lot(margins:Rect2):
	var a=_lotkey(margins.position)
	var b=_lotkey(margins.end)
	for j in range(a.y,b.y+1):
		for i in range(a.x,b.x+1):
			var k=Vector2i(i,j)
			if not _spaces.has(k):_spaces[k]=[]
			_spaces[k].append(margins)

func _place_house(x:float,z:float,kind:int,turn:int)->bool:
	var p=Vector2(x,z)
	var size=[Vector2(10,8),Vector2(14,9),Vector2(12,20),Vector2(10,8)][kind]
	if turn%2==1:size=Vector2(size.y,size.x)
	if not _reserve(p,size,[6.6,6.5,11.2,2.6][kind]):return false
	houses.append(Vector4(x,z,size.x,size.y))
	var obj=village.house(kind,houses.size())
	obj.position=pos(x,z)-Vector3.UP*.12
	obj.rotation.y=-turn*PI*.5+rng.randf_range(-.032,.032)
	if kind!=2:obj.visibility_range_end=503.
	add_child(obj)
	structures.register(blocks.back(),["house","barn","church","ruin"][kind],obj)
	biome.place(15,obj.position,0.,Vector3(size.x*.99,1.,size.y*.99))
	if kind==3 and ashes.size()<7:ashes.append(pos(x,z)+Vector3.UP*1.51)
	return true

func _beam(o:Vector3,size:Vector3,tone:Color):
	var x=Vector3.RIGHT*size.x*.5
	var y=Vector3.UP*size.y*.5
	var z=Vector3.BACK*size.z*.5
	biome.quad(o-x+y-z,o+x+y-z,o+x+y+z,o-x+y+z,tone)
	for s in [-1.,1.]:
		var a=o+x*s
		biome.quad(a-y-z,a+y-z,a+y+z,a-y+z,tone)
		a=o+z*s
		biome.quad(a-x-y,a-x+y,a+x+y,a+x-y,tone)

func _prefabs():
	var timber=Color(.139,.083,.044)
	var cut=Color(.43,.276,.14)
	var white=Color(.61,.71,.78)
	var dark=Color(.029,.031,.025)
	var olive=Color(.113,.135,.074)
	var up=Vector3.UP
	# Timber stacks, with pale end grain and raised snow on each log.
	for j in 4:
		for i in 6-j:
			var p=Vector3((i-(5.-j)*.5)*.48,.17+j*.42,0)
			var length=2.88+rng.randf_range(-.27,.27)
			var dir=Vector3.BACK*length
			biome.limb(p-dir,p+dir,.236,.242,timber*rng.randf_range(.72,1.38),8)
			if j==3 or i==0 or i==5-j:
				biome.limb(p-dir+up*.18,p+dir+up*.18,.134,.128,white,6)
			for s in [-1.,1.]:
				var a=p+dir*s
				for k in 8:
					var f=up.rotated(Vector3.BACK,k*TAU/8.)*.235
					var g=up.rotated(Vector3.BACK,(k+1)*TAU/8.)*.235
					biome.tri(a,a+f,a+g,cut)
				biome.limb(a,a+Vector3.BACK*s*.018,.096,.095,timber,6)
	biome.finish(11)
	# Ridge tent with canvas sides, tied flaps and a snowy roof.
	for s in [-1.,1.]:
		var side=Vector3.RIGHT*s*2.67
		var run=Vector3.BACK*3.8
		biome.quad(side-run-up*.31,side+run-up*.31,side+run+up*1.38,side-run+up*1.38,olive)
		biome.quad(side-run+up*1.38,side+run+up*1.38,run+up*3.09,-run+up*3.09,white*.77)
		var a=run*s
		biome.tri(a+side+up*1.38,a-side+up*1.38,a+up*3.09,olive)
		biome.quad(a-side-up*.28,a+side-up*.28,a+side+up*1.38,a-side+up*1.38,olive)
		_beam(a*1.003+up*.775,Vector3(1.47,1.96,.049),dark)
		for j in [-1.,0.,1.]:
			biome.limb(side+run*j+up*1.38,side*1.413+run*j-up*.115,.022,.024,timber,4)
	biome.finish(12)
	# Storage pallets and snow-topped drums.
	for i in 4:
		for j in 2:
			var a=Vector3(i*.74-1.11,-.19,j*.78-.39)
			biome.limb(a,a+up*1.16,.33,.33,olive,12)
			for k in [.46,.974]:
				biome.limb(a+up*k,a+up*(k+.057),.348,.348,dark,12)
			for k in 12:
				var start=a+up*1.162
				biome.tri(start,start+Vector3.RIGHT.rotated(up,k*TAU/12.)*.332,start+Vector3.RIGHT.rotated(up,(k+1)*TAU/12.)*.332,white)
	biome.finish(13)
	for i in 3:
		for j in 2-i%2:
			var a=Vector3((i-1)*1.369,.358+j*.919,0)
			_beam(a,Vector3(1.32,.892,1.02),timber)
			for s in [-1.,1.]:
				_beam(a+Vector3.RIGHT*s*.476,Vector3(.072,.945,1.05),cut*.67)
			_beam(a+up*.465,Vector3(1.29,.043,1.055),white*.86)
	biome.finish(14)
	_beam(Vector3.DOWN*.736,Vector3(1.,1.43,1.),Color(.126,.125,.112))
	biome.finish(15)
	# Timber lookout with open gallery and a squared hipped roof.
	for i in 4:
		var a=Vector3(1.55,0,1.55).rotated(up,i*PI*.5)
		var b=a.rotated(up,PI*.5)
		biome.limb(a-up*.74,a+up*7.4,.163,.126,timber,6)
		biome.limb(a+up*.3,b+up*4.9,.085,.085,timber,5)
		biome.limb(b+up*.3,a+up*4.9,.085,.085,timber,5)
		for k in [5.2,5.62,6.04]:
			biome.limb(a+up*k,b+up*k,.233,.239,timber,5)
		biome.tri(a*1.34+up*7.38,b*1.34+up*7.38,up*8.68,white)
		biome.limb(a*1.34+up*7.33,b*1.34+up*7.33,.113,.113,timber,5)
	_beam(up*4.88,Vector3(3.81,.327,3.81),timber)
	for i in 15:
		_beam(Vector3(0,i*.326,1.9),Vector3(1.034,.088,.111),cut)
	for s in [-1.,1.]:
		_beam(Vector3(s*.521,2.31,1.9),Vector3(.084,5.455,.12),timber)
	biome.finish(16)
	# Low dry-stone walls.
	for j in 3:
		for i in 4:
			var a=Vector3((i-1.5)*1.52+(j%2)*.17,.01+j*.392,0.)
			_beam(a,Vector3(1.49,.386,.725),Color(.116,.12,.127)*rng.randf_range(.83,1.35))
			if j==2:_beam(a+up*.23,Vector3(1.507,.103,.776),white)
	biome.finish(17)

func _prop(id:int,x:float,z:float,angle:int=0)->bool:
	var size=[Vector2(3.1,6.15),Vector2(6.6,7.6),Vector2(3.,1.5),Vector2(4.2,1.13),Vector2.ONE,Vector2(3.7,3.7),Vector2(6.2,.79)][id-11]
	if angle%2==1:size=Vector2(size.y,size.x)
	var top=[1.74,2.65,1.06,1.55,0.,5.96,1.08][id-11]
	if not _reserve(Vector2(x,z),size,top,.32):return false
	if top>0.:structures.register(blocks.back(),["shed","shed","crates","crates","","lookout","timber"][id-11])
	biome.place(id,pos(x,z),angle*PI*.5)
	return true

func architecture():
	_prefabs()
	village=preload("res://village.gd").new()
	add_child(village)
	WINTER_DISTRICTS.new().build(self,0)
	for row in [
		# Rear camp
		[-46,522,1,1],[-63,538,0,1],[53,528,1,3],[53,546,0,3],
		[-89,477,0,1],[22,412,0,2],[33,414,0,2],
		# Sawmill
		[-294,183,1,0],[-313,182,1,0],[-266,259,0,3],[-248,261,0,3],
		[-205,231,1,1],[-205,247,0,1],[-322,242,0,1],
		# Stores
		[302,148,1,1],[302,168,1,1],[337,143,0,1],[201,110,1,3],[222,92,0,1],[284,84,0,1],
		# Church square
		[-47,-147,2,0],[-73,-142,0,2],[-87,-144,0,2],[-104,-143,1,2],
		[-41,-169,0,1],[-42,-185,0,1],[-24,-156,0,1],[23,-166,0,3],
		[20,-149,3,3],[38,-145,0,1],[58,-141,0,0],[76,-144,0,0],[91,-144,0,0],
		[106,-80,0,2],[123,-79,1,2],[41,-50,0,3],[22,-47,0,3],[20,-29,0,3],
		[-95,-84,0,2],[-113,-82,0,2],[-130,-81,3,2],[-158,-133,1,0],
		# Northern pass
		[-49,-493,0,2],[-67,-495,1,2],[42,-490,3,0],[57,-506,0,0],
		[-54,-404,3,1],[77,-399,0,1],[-14,-563,1,1],
		# Outlying farms
		[-357,72,0,2],[-370,72,1,2],[278,305,0,1],[292,301,0,2],
		[-158,348,0,3],[-172,345,0,3],[159,166,3,0],[182,169,0,2],
		[-130,144,0,3],[-131,127,1,3],[153,-158,0,3],[171,-158,1,2],
		[-178,-274,1,1],[-198,-278,0,2],[178,-268,0,1],[160,-264,1,2],
		[58,-259,0,2],[-84,-342,1,0],[238,-399,0,1],[-190,-431,0,3],
		[42,260,0,0],[61,260,1,2],[-38,46,3,2],[29,18,0,1],[41,19,0,1]
	]:
		_place_house(row[0],row[1],row[2],row[3])
	for s in [-1,1]:
		for k in 4:_prop(12,s*(36+k*9),495,0)
		_prop(16,s*19,470)
		_prop(14,s*32,529)
		_prop(13,s*38,536,1)
		_prop(16,s*19,-516)
		_prop(14,s*20,-503)
		_prop(14,s*22,-400,1)
	for k in 6:
		_prop(11,-304.+k*5.,199.,0)
		_prop(11,-305.+k*5.,209.,0)
		_prop(11,-198.,166.+k*5.,1)
		_prop(13,290.,143.+k*5.,0)
		_prop(14,278.+k*5.,179.,1)
		_prop(17,-76.+k*6.67,-127.)
	for k in 3:
		_prop(12,273.+k*10.,99.)
		_prop(14,205.,154.+k*4.)
		_prop(17,56.+k*6.8,-122.)
	for p in [Vector2(-291,247),Vector2(-271,138),Vector2(311,93),Vector2(210,175),Vector2(-166,-302),Vector2(151,-318)]:
		_prop(16,p.x,p.y)
	for row in [[-15,410,"SCIERIE"],[33,376,"DEPOT"],[20,281,"VILLAGE"],[-20,102,"BASTOGNE"],[-28,-204,"COL NORD"],[40,-355,"BASTOGNE"]]:
		var p=Vector2(row[0],row[1])
		if _reserve(p,Vector2(3.4,.4),0.):signpost(p.x,p.y,row[2])

# Beyond the valley the baked ground samples spread apart quadratically.
# Place the distant forests on the exact two triangles of each grid cell.
func _terrain_pair(value:float,bound:float)->Vector2:
	if absf(value)<bound:
		return Vector2(floorf(value/3.)*3.,floorf(value/3.)*3.+3.)
	var i=floorf((sqrt(9.+4.96*(absf(value)-bound))-3.)/2.48)
	var a=bound+i*3.+i*i*1.24
	var b=a+3.+(2.*i+1.)*1.24
	return Vector2(a,b) if value>0 else Vector2(-b,-a)

func _forest_height(x:float,z:float)->float:
	if absf(x)<504. and absf(z)<648.:return h(x,z)
	var xs=_terrain_pair(x,504.)
	var zs=_terrain_pair(z,648.)
	var u=(x-xs.x)/(xs.y-xs.x)
	var v=(z-zs.x)/(zs.y-zs.x)
	if u+v<=1.:
		return h(xs.x,zs.x)*(1.-u-v)+h(xs.y,zs.x)*u+h(xs.x,zs.y)*v
	return h(xs.y,zs.y)*(u+v-1.)+h(xs.y,zs.x)*(1.-v)+h(xs.x,zs.y)*(1.-u)

# The tactical map omits smaller trees. Keep their X/Z coordinates for
# the one-time opening camera clearance check on winter maps.
var small_trees:=PackedVector2Array()

func tree(x,z,faraway=false,forced=-1):
	var q=Vector2(x,z)
	if not faraway:
		if _central(q,5.5) or _near_lot(q) or not _lane_free(q,13.5):return
	var n=rng.randf_range(.65,1.42)
	var id=2
	if not faraway:
		var chance=rng.randf()
		id=0 if chance<.39 else (1 if chance<.66 else (3 if chance<.83 else 4))
		if forced>=0:id=forced
		if n>1.04:tree_points.append(q)
		else:small_trees.append(q)
		if n>1.357 and _anchors.size()<64:
			var open=true
			for a in _anchors:
				if a.distance_squared_to(q)<19.*19.:open=false;break
			if open:
				block(x,z,.48,.48,5.4)
				_anchors.append(q)
	biome.place(id,Vector3(x,_forest_height(x,z)-.103,z),rng.randf()*TAU,Vector3.ONE*n)

func forest():
	# High woods close the skyline. Individual foreground trees remain
	# grounded on the same analytical height field as the vehicles.
	for i in 5300:
		var x=rng.randf_range(-842.,842.)
		var z=rng.randf_range(-946.,946.)
		if absf(x)>505. or absf(z)>645.:tree(x,z,true)
	for stand in [
		[-408,490,95,85],[-324,384,88,61],[-210,506,66,93],[201,503,82,89],[354,423,79,121],
		[441,248,59,105],[-434,167,59,84],[-410,-80,86,169],[425,-120,91,134],
		[-414,-359,93,128],[414,-366,90,163],[-320,-524,129,124],[303,-524,132,97],
		[-144,-576,84,69],[155,-554,76,91],[-54,595,38,51],[81,582,57,63],
		[-156,235,49,51],[92,292,60,74],[-89,77,46,45],[140,53,67,37],
		[-204,-23,52,58],[222,-53,44,54],[-114,-216,53,49],[112,-206,44,61],
		[-191,-419,43,46],[127,-381,49,37],[-66,308,33,45]
	]:
		var count=101 if absf(stand[0])>280 else 57
		for j in count:
			var x=stand[0]+rng.randfn(0.,stand[2]*.62)
			var z=stand[1]+rng.randfn(0.,stand[3]*.62)
			tree(x,z,absf(x)>491. or absf(z)>631.)
	for i in 260:
		tree(rng.randf_range(-475.,475.),rng.randf_range(-625.,625.))
	for lane in roads:
		for i in range(1,lane.size()):
			var a:Vector2=lane[i-1]
			var b:Vector2=lane[i]
			var off=(b-a).orthogonal().normalized()
			for j in int(a.distance_to(b)/27.):
				var spot=a.lerp(b,rng.randf())+off*(1 if j%2==0 else -1)*rng.randf_range(15.,26.)
				tree(spot.x,spot.y,false,3 if j%2 else 0)

	var old=rng.state
	for i in 4600:
		var x=rng.randf_range(-809.,809.)
		var z=rng.randf_range(-887.,887.)
		if (absf(x)>505. or absf(z)>645.) and lane_distance(x,z)>6.:tree(x,z,true)
	for p in [Vector2(-95,444),Vector2(112,411),Vector2(-306,165),Vector2(324,172),
			Vector2(156,63),Vector2(-75,-177),Vector2(68,-178),Vector2(-92,-496),Vector2(92,-535)]:
		for i in 16:
			tree(p.x+rng.randfn(0.,14.),p.y+rng.randfn(0.,11.),false,0 if i%2==0 else 3)
	rng.state=old

func _grass(q:Vector2):
	if lane_distance(q.x,q.y)<4.6:return
	var kind=5 if rng.randf()<.9 else 8
	var scale1=rng.randf_range(.29,1.21)
	if kind==8:scale1*=.62
	biome.place(kind,pos(q.x,q.y),rng.randf()*TAU,Vector3.ONE*scale1)

func scatter():
	for j in 6900:_grass(Vector2(rng.randf_range(-492.,492.),rng.randf_range(-638.,638.)))
	for lane in roads:
		for i in range(1,lane.size()):
			var a:Vector2=lane[i-1]
			var b:Vector2=lane[i]
			var side=(b-a).orthogonal().normalized()
			for j in int(a.distance_to(b)*.87):
				_grass(a.lerp(b,rng.randf())+side*rng.randf_range(4.9,11.9)*(1 if j%2 else -1))
	for row in [[-72,524,15],[66,479,15],[39,386,17],[-28,328,13],[-41,185,18],[63,238,16],
		[-122,109,21],[189,166,16],[-228,241,12],[-269,139,12],[317,143,14],[214,191,14],
		[-14,-65,13],[-68,-194,15],[54,-201,16],[36,-82,14],[-31,-276,19],[52,-394,12],
		[-110,-124,9],[-110,-73,13],[160,-230,19],[-228,-251,11],[36,-521,13],[-37,-571,13]]:
		for i in row[2]:
			if rng.randf()<.145:continue
			var p=Vector2(row[0],row[1]+i*3.)
			if _near_lot(p) or _central(p,4.) or not _lane_free(p,12.8):continue
			fences.add_span(pos(p.x,p.y),pos(p.x,p.y+3.))
	var last
	for i in 40:
		var z=617.-i*31.5
		var q=Vector2(road(z)+14.,z)
		if _near_lot(q) or _central(q,4.) or not _lane_free(q,11.):
			last=null
			continue
		var p=pos(q.x,q.y)
		biome.place(7,p)
		if last!=null:biome.cable(last,p)
		last=p
