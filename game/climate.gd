extends "res://valley.gd"
## The shareable world layout used by the terrain baker, navigation, tactical map
## and scene builder. Every road runs on this height field, including the beach.
const Layout=preload("res://climate_layout20.gd")
const DESERT=4
const COAST=5
const BOCAGE=6
const SITES=[
	[Vector2(-236,183),Vector2(212,236),Vector2(-290,-168),Vector2(223,-136)],
	[Vector2(-82,215),Vector2(241,148),Vector2(-197,-159),Vector2(134,-232)],
	[Vector2(-192,255),Vector2(253,171),Vector2(-230,-130),Vector2(182,-235)]
]
const PLACES=[
	["棕榈驿站","南水塔","石灰岩坡","铁路货场"],
	["椰林湾","山脚仓库","珊瑚滩","密林哨所"],
	["苹果园","老磨坊","石教堂","北牧场"]
]
const DIRS=["desert","pacific","bocage"]
var district:int
var hedges:Array[Rect2]=[]
var outcrops:Array[Rect2]=[]
func _init(id=4):
	district=id
	map_seed=[421024,440721,440706][id-4]
	base_dir="res://"+DIRS[id-4]+"/"
	var a=SITES[id-4][0]
	var b=SITES[id-4][1]
	var c=SITES[id-4][2]
	var d=SITES[id-4][3]
	var s=Vector2(0,510)
	var n=Vector2(0,-510)
	hubs=[a,b,c,d,s,n]
	if id==DESERT:
		roads=Layout.desert_roads(a,b,c,d,s,n)
	elif id==COAST:
		roads=[
			[Vector2(112,700),s,Vector2(16,396),Vector2(-15,296),a,Vector2(-74,94),Vector2(23,-18),Vector2(8,-95),Vector2(54,-180),d,Vector2(117,-347),n,Vector2(-40,-700)],
			[s,Vector2(151,374),Vector2(212,267),b,Vector2(285,-36),d],
			[a,Vector2(-127,77),Vector2(-176,-32),c,Vector2(-249,-293),Vector2(-157,-405),n],
			[a,Vector2(38,213),Vector2(134,136),b,Vector2(575,223)],
			[c,Vector2(-86,-117),Vector2(8,-95),Vector2(152,-72),Vector2(285,-36)],
			[Vector2(-249,-293),Vector2(-67,-266),d,Vector2(335,-246),Vector2(575,-367)],
			[Vector2(-176,-32),Vector2(-74,94),Vector2(134,136),Vector2(152,-72),d]]
	else:
		roads=Layout.bocage_roads(a,b,c,d,s,n)

# The same curve defines the water shader, beach sand, traversable limit and map.
func shore(z:float)->float:
	return clampf(z*.40-237.,-416.,-40.)+9.*sin(z*.018)+4.*cos(z*.046)

func rail_z(x:float)->float:
	return -86.+x*.102

func h(x:float,z:float)->float:
	var micro=.096*sin(z*.072+x*.039)+.118*cos(z*.041-x*.054)
	var rim=smoothstep(398.,715.,absf(x))+.85*smoothstep(540.,855.,absf(z))
	if district==DESERT:
		# A meandering wadi divides the market ridge from the limestone plateau.
		# Flatten the rail bed on both banks and ease its approach on the high side.
		var wind=x+z*.39
		var roll=1.78*sin(.022*wind)+.88*cos(z*.033-x*.025)+1.05*cos(z*.013+x*.02)
		var channel=x+112.+47.*sin((z+34.)*.011)
		var cut=6.25*(1.-smoothstep(14.,83.,absf(channel)))
		var shelf=11.4*smoothstep(216.,342.,-x+sin(.014*z)*32.)
		var ridge=6.8*(1.-smoothstep(30.,116.,absf(x-9.-z*.15)))*smoothstep(63.,246.,z)*(1.-smoothstep(306.,516.,z))
		var rise=27.+12.*sin(z*.013+x*.016)+6.*sin(x*.047+z*.028)
		var plain=roll+micro-cut+shelf+ridge
		var apron=smoothstep(6.,91.+2.75*shelf,absf(z-rail_z(x)))
		return lerpf(2.65+.4*sin(x*.008)+.014*micro,plain+rise*rim,apron)
	if district==COAST:
		var w=x-shore(z)
		var strand=clampf(.068*w,-4.,2.27)+micro*.36
		var run=smoothstep(29.,286.,w)
		var hill=8.9+3.6*sin(x*.018+z*.008)+2.47*cos(z*.026-x*.011)+micro
		var crest=12.4*exp(-pow((x-106.+z*.159)/96.,2.))*smoothstep(0.,198.,w)
		var peaks=54.+13.*sin(x*.032+z*.012)+17.*cos(z*.019-x*.022)
		return strand+run*(hill+crest+rim*peaks)
	# Sunken lanes, a hill around the windmill, and a low village between
	# the rolling western orchards and the higher eastern pastures.
	var flat=2.8*sin(.009*x+.012*z)+1.38*cos(.019*z)+1.4*sin(x*.022-z*.012)+micro
	var hill=11.2*(1.-smoothstep(34.,207.,Vector2(x-269.,z-146.).length()))
	var hollow=4.6*(1.-smoothstep(32.,158.,Vector2(x+34.,z-21.).length()))
	var manor=5.1*(1.-smoothstep(23.,117.,Vector2(x,z-394.).length()))
	var bank=smoothstep(3.9,14.8,lane_distance(x,z)) if _distances else 1.
	return flat+hill-hollow+manor+1.52*bank+rim*(22.+9.*cos(z*.018-x*.021))

# Shared art and compact spatial batches. Layout, visibility and collision
# belong only to the active field, including during deployment previews.
static var art:Dictionary={}
static var noise_tex:ImageTexture
var layers={}
var landmark_position:Vector3
const MEASURE={
	"gatehouse":Vector3(9.5,13.3,9.5),"freight":Vector3(18.4,5.7,9.9),"manor":Vector3(26.,11.3,12.),
	"watertower":Vector3(6.8,15.1,6.8),"mill":Vector3(8,13.8,8),
	"farm":Vector3(12,6,8),"barn":Vector3(14,6.2,9),"church":Vector3(10,9,18),
	"hut":Vector3(9,4.4,7),"depot":Vector3(14,5.7,9),"lookout":Vector3(5,1.4,5),
	"adobe":Vector3(10,4,8),"balcony":Vector3(12,7.5,9),"dome":Vector3(12,6,12),
	"hay":Vector3(3,1.8,2),"drums":Vector3(2,1,1.5),"crates":Vector3(2.5,1.8,2)
}
const RANGE={"grass":65.,"fern":95.,"dry":98.,"scrub":155.,"stone":130.,"rock":412.,
	"banana":204.,"drums":182.,"hay":208.,"crates":185.,"sleeper":145.,"hedge":343.,
	"coconut":378.,"jungle":333.,"date":383.,"apple":318.,"oak":367.,"wire":311.,
	"b_crater":230.,"b_trench":320.,"b_sandbags":260.,"b_hedgehog":300.,"b_teeth":420.,"b_rails":260.,"b_lamp":380.}

func setup():
	rng.seed=map_seed
	if district<=BOCAGE:_distances=load(base_dir+"lanes.res")
	if not noise_tex:
		var noise=FastNoiseLite.new()
		noise.seed=480914
		noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency=.038
		noise.fractal_octaves=5
		noise.fractal_gain=.57
		var image=noise.get_seamless_image(512,512,false,false,.23)
		image.generate_mipmaps()
		noise_tex=ImageTexture.create_from_image(image)
	grain=noise_tex
	lighting()
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.27
	sun.directional_shadow_blend_splits=false
	env.sky.sky_material.shader=preload("res://climate_sky.gdshader")
	dusk(false)
	terrain()
	add_child(weather)
	fences.set_process(false)
	add_child(fences)
	make_tracks()
	tracks.mesh.material.albedo_color=Color("#64462875" if district==DESERT else "#24170786")
	if art.is_empty():
		art=preload("res://climate_flora.gd").new().build(grain)
		art.merge(preload("res://climate_houses.gd").new().build(grain))
		for id in ["rail","sleeper","pole","wire","insulator"]:
			var shape=BoxMesh.new()
			var finish=StandardMaterial3D.new()
			finish.albedo_color=Color({"rail":"#714832","sleeper":"#564032","pole":"#654629","wire":"#211511","insulator":"#a7b799"}[id])
			finish.roughness=.44 if id=="rail" else .87
			shape.material=finish
			art[id]=shape
	if district in [DESERT,BOCAGE]:
		for kind in (["gatehouse","freight"] if district==DESERT else ["manor"]):
			if not art.has(kind):art[kind]=preload("res://climate_houses.gd").new().landmark(kind)
	architecture()
	if district==DESERT:_railroad()
	if district==BOCAGE:_banks()
	forest()
	scatter()
	if district==COAST:_thickets()
	_compile()

func _thickets():
	# Dense understory on the inland side, away from the junctions.
	# These are cosmetic instances, separate from collidable trees.
	for center in [Vector2(59,408),Vector2(99,271),Vector2(217,62),Vector2(92,6),
			Vector2(-65,-40),Vector2(-159,-226),Vector2(41,-319),Vector2(232,-220),
			Vector2(368,194),Vector2(301,383),Vector2(91,-452),Vector2(-119,-292)]:
		for k in 119:
			var q=center+Vector2(rng.randfn(0.,23.),rng.randfn(0.,27.))
			if _central(q,9.) or not _land(q,40.) or _near_lot(q) or not _lane_free(q,13.):continue
			if k%3==0:_plant("jungle",q,rng.randf_range(.55,1.35))
			_plant("banana" if k%2 else "fern",q+Vector2(2.,1.),rng.randf_range(1.06,1.76))
			_plant("fern",q-Vector2(2.,1.),rng.randf_range(.78,1.69))

func dusk(_on:bool):
	var i=district-4 if district<=BOCAGE else (1 if district==7 else 2)
	var ray:Vector3=[Vector3(-.68,.53,-.41),Vector3(-.71,.94,.42),Vector3(.78,.48,-.38)][i].normalized()
	sun.look_at(-ray,Vector3.UP)
	sun.light_color=Color(["#ffd59a","#fff1cb","#ffdeb0"][i])
	sun.light_energy=[2.85,2.65,2.86][i]
	env.background_energy_multiplier=[1.03,1.22,1.06][i]
	env.fog_density=[.00195,.00188,.00212][i]
	env.fog_light_color=Color(["#f3cc99","#afd7d9","#c0d2d1"][i])
	env.fog_sun_scatter=.17
	env.fog_light_energy=.99
	env.fog_sky_affect=.077
	env.ambient_light_color=Color(["#dfcebb","#aac8cd","#becbda"][i])
	env.ambient_light_energy=[.72,.86,.8][i]
	env.tonemap_exposure=[1.03,1.15,1.12][i]
	var mat=env.sky.sky_material
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("sun",ray)
	mat.set_shader_parameter("zenith",[Vector3(.065,.215,.387),Vector3(.019,.185,.373),Vector3(.046,.158,.328)][i])
	mat.set_shader_parameter("horizon",[Vector3(1.29,.91,.53),Vector3(.71,.928,.94),Vector3(.81,.897,.947)][i])
	mat.set_shader_parameter("cover",[.09,.68,.61][i])

func terrain():
	var land=load(base_dir+"terrain.scn").instantiate()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://climate_ground.gdshader")
	mat.set_shader_parameter("zone",district)
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("route",ImageTexture.create_from_image(_distances))
	mat.set_shader_parameter("route_size",Vector2(ROAD_SIZE)/ROAD_SCALE)
	for tile in land.get_children():tile.material_override=mat
	add_child(land)
	if district==COAST:
		var water=MeshInstance3D.new()
		water.mesh=PlaneMesh.new()
		water.mesh.size=Vector2(1740,3100)
		water.position=Vector3(-843,.09,0)
		var ocean=ShaderMaterial.new()
		ocean.shader=preload("res://surf.gdshader")
		ocean.set_shader_parameter("grain",grain)
		water.material_override=ocean
		water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)

func _add(kind:String,p:Vector3,rot:float,span:Vector3):
	var r:float=RANGE.get(kind,640.)
	var size=clampf(.58*r,85.,265.)
	var key=Vector2i(floori(p.x/size),floori(p.z/size))
	if not layers.has(kind):layers[kind]={}
	var batch:Dictionary=layers[kind]
	if not batch.has(key):batch[key]=[]
	batch[key].append(Transform3D(Basis(Vector3.UP,rot).scaled_local(span),p))

func _compile():
	for kind in layers:
		for data in layers[kind].values():
			var mm=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=art[kind]
			mm.instance_count=data.size()
			for i in data.size():mm.set_instance_transform(i,data[i])
			var group=MultiMeshInstance3D.new()
			group.multimesh=mm
			group.visibility_range_end=RANGE.get(kind,660.)
			group.visibility_range_end_margin=group.visibility_range_end*.065
			if kind.ends_with("_far") or kind in ["grass","dry","fern","wire","sleeper","stone"]:
				group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if kind in MEASURE:group.layers|=1<<19
			add_child(group)
	layers.clear()

func _land(q:Vector2,r:float)->bool:
	if district==COAST:return q.x>shore(q.y)+r
	if district==DESERT:return absf(q.y-rail_z(q.x))>r+2.
	return true

func _building(kind:String,q:Vector2,turn:int)->bool:
	var m:Vector3=MEASURE[kind]
	var spans=Vector2(m.x,m.z) if turn%2==0 else Vector2(m.z,m.x)
	if not _land(q,spans.length()*.5+3.) or not _reserve(q,spans,m.y):return false
	_add(kind,pos(q.x,q.y)-Vector3.UP*.07,turn*PI*.5,Vector3.ONE)
	if m.x>=5.:
		houses.append(Vector4(q.x,q.y,spans.x,spans.y))
		if kind=="church":block(q.x,q.y+5.*cos(turn*PI*.5),5.,5.,16.7)
		if kind=="manor":
			for side in [-1.,1.]:block(q.x+side*9.8,q.y+2.86,4.9,4.9,15.1)
	return true

func architecture():
	# The water tank and mill are the landmarks in the briefs for site B.
	if district!=COAST:
		var feature="watertower" if district==DESERT else "mill"
		for shift in [Vector2(46,-39),Vector2(-46,-42),Vector2(55,37),Vector2(-43,49)]:
			var where=hubs[1]+shift
			if _building(feature,where,0):
				landmark_position=pos(where.x,where.y)
				break
		Layout.settlements(self,district==DESERT)
		return
	# Keep the original Pacific settlements and random sequence unchanged.
	var kinds=["hut","depot","lookout","crates"]
	for j in 6:
		var q:Vector2=hubs[j]
		var placed=0
		var landmark=j in [3,4]
		var amount=6 if j<4 else 5
		if j==4:_building("hut",Vector2(45,469),0)
		for k in 42:
			var turn=(j+k)%4
			var spot=q+Vector2((int(k/4)%5-2)*18.,-48.-19.*(int(k/20))).rotated(-turn*PI*.5)
			var idx=2 if landmark and placed==0 else (1 if (k+j)%3==0 else 0)
			if _building(kinds[idx],spot,turn):placed+=1
			if placed>=amount:break
		for k in 19:
			var spot=q+Vector2.from_angle(k*2.4)*(36.+1.4*k)
			_building(kinds[3] if k%4 else "crates",spot,k%2)

func _railroad():
	# The road passes flush over the rails. Sleepers and ballast remain below the tracks.
	var tilt=-atan(.102)
	for i in range(-840,841):
		var x=i*.83
		_add("sleeper",pos(x,rail_z(x))+Vector3.UP*.027,tilt,Vector3(.21,.073,2.75))
	for i in range(-70,70):
		var x=10.*i
		for side in [-.76,.76]:
			_add("rail",pos(x,rail_z(x)+side)+Vector3.UP*.096,tilt,Vector3(10.09,.116,.082))
	for i in range(-14,15):
		var x=i*38.
		var p=pos(x,rail_z(x)-6.)
		_add("pole",p+Vector3.UP*3.1,0.,Vector3(.21,6.3,.21))
		_add("pole",p+Vector3.UP*5.83,tilt,Vector3(.167,.18,2.4))
		for side in [-1.,1.]:
			_add("insulator",p+Vector3(0,6.,side),0.,Vector3(.133,.21,.133))
			for j in 6:
				var t=(j+.5)/6.
				var along=x+38.*t
				var y=6.05-.75*sin(t*PI)
				_add("wire",pos(along,rail_z(along)-6.+side)+Vector3.UP*y,tilt,Vector3(6.42,.046,.046))

func _banks():
	# A low carriage court and staggered orchard walls break up the crop grid.
	# Keep the central approach to the manor and all gates open.
	for row in [[-16,415,1,5],[16,415,1,5],[-33,349,0,5],
			[-168,302,0,7],[-138,313,1,7],[-256,278,1,5],[-90,203,1,7],
			[-280,-201,0,6],[-266,-157,0,7],[-214,-202,1,6],
			[-314,108,0,10],[-314,123,1,8],[162,69,0,7],[203,81,1,6],
			[143,-260,0,8],[144,-309,1,6],[242,-132,1,9]]:
		_hedgerow(Vector2(row[0],row[1]),row[2],row[3])
	# Align long banks with the crop shader, leaving a broad patch of grazing
	# on the east ridge. The western side has frequent short field entrances.
	for side in 2:
		var step=Vector2.RIGHT if side==0 else Vector2.DOWN
		for i in range(-6 if side==0 else -3,7 if side==0 else 5):
			var origin=Vector2(-29.,96.*i-31.) if side==0 else Vector2(119.*i-29.,-31.)
			for k in range(-4 if side==0 else -6,5 if side==0 else 7):
				var first=origin+step*(k*(119 if side==0 else 96)+6.)
				var middle=first+step*(47. if side==0 else 36.)
				if absf(middle.x)<65. and absf(middle.y-390.)<71.:continue
				var pasture=middle.x>103. and middle.y<216.
				if rng.randf()<(.68 if pasture else (.18 if middle.x<0. else .35)):continue
				_hedgerow(first,side,17 if side==0 else 13,rng.randi_range(3,9) if rng.randf()<.39 else -4)

func _hedgerow(first:Vector2,side:int,count:int,gap:int=-4):
	var step=Vector2.RIGHT if side==0 else Vector2.DOWN
	var run=[]
	for j in count:
		var q=first+step*5.91*j
		var ok=absf(j-gap)>1 and absf(q.x)<477. and absf(q.y)<607. and not _central(q,5.) and not _near_lot(q) and _lane_free(q,11.6)
		if not ok or run.size()==6:
			_close_span(run,side)
			run=[]
		if ok:run.append(q)
	_close_span(run,side)

func _close_span(run:Array,side:int):
	if run.size()<2:return
	var center=(run[0]+run.back())*.5
	var size=Vector2(5.91*run.size(),1.69)
	if side==1:size=Vector2(size.y,size.x)
	var rect=Rect2(center-size*.5,size)
	hedges.append(rect)
	block(center.x,center.y,size.x,size.y,2.23)
	for q in run:
		_add("hedge",pos(q.x,q.y)-Vector3.UP*.07,side*PI*.5+rng.randf_range(-.029,.029),Vector3(1.09,rng.randf_range(.88,1.17),1.))
	if rng.randf()<.37:_plant("oak",run[0],rng.randf_range(.65,1.12))

func _plant(kind:String,q:Vector2,s:float):
	var p=Vector3(q.x,_forest_height(q.x,q.y)-.08*s,q.y)
	_add(kind,p,rng.randf()*TAU,Vector3.ONE*s)
	if kind in ["oak","apple","date","coconut","jungle"]:tree_points.append(q)

func _tree_at(q:Vector2,kind:String,s:float,clearance:float=12.):
	if _near_lot(q) or _central(q,3.) or not _lane_free(q,clearance) or not _land(q,5.):return
	_plant(kind,q,s)
	if s>1.12 and kind in ["oak","jungle","date"] and _anchors.size()<86 and rng.randf()<.28:
		for a in _anchors:
			if a.distance_squared_to(q)<16.*16.:return
		_anchors.append(q)
		block(q.x,q.y,.56,.56,5.2)

func forest():
	if district==DESERT:
		# Paired palms frame the market rather than obscuring its entrance.
		for side in [-1.,1.]:
			for z in [420,390,372]:
				_tree_at(Vector2(12.7*side,z),"date",rng.randf_range(.91,1.11),10.)
		# Connected limestone shelves, broken by the valley and the freight road.
		for row in [[-89,194,6.,4.2],[-88,207,5.4,3.2],[-103,112,5.1,3.8],
				[-88,116,4.6,2.8],[-191,9,6.,4.4],[-211,13,6.3,5.4],
				[-229,15,4.5,3.1],[-345,-49,7.,5.1],[-365,-57,5.8,4.1],
				[-337,221,5.,3.7],[-356,219,6.2,4.2],[75,202,4.6,3.6],
				[93,204,4.7,3.1],[152,-233,6.,4.7],[134,-241,5.,3.8]]:
			var q=Vector2(row[0],row[1])
			var scale1=Vector3(row[2],row[3],row[2])
			var size=Vector2(scale1.x*2.59,scale1.z*1.91)
			if _reserve(q,size,scale1.y*1.09):
				outcrops.append(Rect2(q-size*.5,size))
				_add("rock",pos(q.x,q.y)-Vector3.UP*.23,rng.randf_range(-.16,.16),scale1)
		for idx in [0,1,3,4,5]:
			for j in (24 if idx==0 else 13):
				var p=hubs[idx]+Vector2.from_angle(j*2.4)*rng.randf_range(37.,85.)
				_tree_at(p,"date",rng.randf_range(.64,1.39))
		for p in [Vector2(13,484),Vector2(16,477),Vector2(-25,462),Vector2(-22,453)]:
			_plant("date",p,rng.randf_range(.92,1.32))
		# Limestone rises above the sand in irregular rows along the western shelf.
		for center in [Vector2(-346,224),Vector2(-112,158),Vector2(103,199),Vector2(-349,-52),Vector2(247,-291),Vector2(79,404),Vector2(-198,12),Vector2(148,-249),Vector2(-127,-300)]:
			for j in 13:
				var p=center+Vector2(rng.randfn(0.,24.),rng.randfn(0.,13.))
				var s=rng.randf_range(.65,2.25)
				if not _land(p,6.) or not _reserve(p,Vector2(2.1,1.67)*s,.99*s,3.6):continue
				_plant("rock",p,s)
		return
	var isle=district==COAST
	for i in (3600 if isle else 2050):
		var q=Vector2(rng.randf_range(-750.,758.),rng.randf_range(-856.,876.))
		if absf(q.x)<483. and absf(q.y)<633.:continue
		if isle and q.x<shore(q.y)+31.:continue
		_plant("jungle_far" if isle else "oak_far",q,rng.randf_range(.83,1.65))
	if isle:
		for i in 218:
			var z=rng.randf_range(-636.,638.)
			var q=Vector2(shore(z)+rng.randf_range(13.,62.),z)
			_tree_at(q,"coconut",rng.randf_range(.7,1.46),8.)
		for k in 97:
			var c=Vector2(rng.randf_range(-302.,476.),rng.randf_range(-615.,615.))
			if c.x<shore(c.y)+58.:continue
			for i in 44:
				var q=c+Vector2(rng.randfn(0.,31.),rng.randfn(0.,36.))
				if q.x<shore(q.y)+47.:continue
				var species="jungle" if i%6 else "coconut"
				_tree_at(q,species,rng.randf_range(.54,1.36))
				_tree_at(q+Vector2(4.,-4.),"banana" if i%2 else "fern",rng.randf_range(.79,1.62),7.)
		for p in [Vector2(-15,482),Vector2(14,481),Vector2(22,459),Vector2(9,441),Vector2(-25,443)]:
			_plant("coconut",p,rng.randf_range(.8,1.27))
			_plant("fern",p+Vector2(1.,-.2),1.35)
	else:
		for q in [Vector2(-297,316),Vector2(-147,425),Vector2(-165,-65),Vector2(76,246),Vector2(-301,182),Vector2(272,367),Vector2(-151,295),Vector2(-147,-480)]:
			for i in 9:
				for j in 6:
					_tree_at(q+Vector2(i*9.,j*8.),"apple",rng.randf_range(.73,1.1))
		for i in 342:
			var p=Vector2(rng.randf_range(-478.,478.),rng.randf_range(-622.,622.))
			_tree_at(p,"oak",rng.randf_range(.63,1.18))
		for side in [-1.,1.]:
			for z in [480.,437.,415.]:
				var p=Vector2(side*16.,z)
				if p not in tree_points:_plant("oak",p,1.22)
	for lane in roads:
		for i in range(1,lane.size()):
			var a:Vector2=lane[i-1]
			var b:Vector2=lane[i]
			var off=(b-a).orthogonal().normalized()
			for j in int(a.distance_to(b)/(8.8 if isle else 28.)):
				var q=a.lerp(b,rng.randf())+off*(1. if j%2 else -1.)*rng.randf_range(11.8,24.)
				var specimen=("jungle" if j%3 else "coconut") if isle else ("oak" if j%3 else "apple")
				_tree_at(q,specimen,rng.randf_range(.61,1.21),9.5)

func _sprig(q:Vector2):
	if not _land(q,4.) or lane_distance(q.x,q.y)<4.7:return
	var k=rng.randf()
	var s=rng.randf_range(.49,1.25)
	var kind="grass"
	if district==DESERT:
		kind="scrub" if k<.12 else ("dry" if k<.7 else "rock")
		if kind=="rock":s*=.18
	elif district==COAST:
		kind="fern" if k<.48 else ("banana" if k<.545 else "grass")
		if kind=="banana" and (_central(q,4.) or lane_distance(q.x,q.y)<8.):kind="fern"
		if q.x<shore(q.y)+26.:kind="stone";s*=.22
	else:
		if k<.04:kind="stone";s*=.23
		elif k<.08:kind="dry"
	_plant(kind,q,s)

func scatter():
	for i in (4700 if district==DESERT else 8100):
		_sprig(Vector2(rng.randf_range(-486.,486.),rng.randf_range(-622.,622.)))
	for lane in roads:
		for i in range(1,lane.size()):
			var a:Vector2=lane[i-1]
			var b:Vector2=lane[i]
			var off=(b-a).orthogonal().normalized()
			for j in int(a.distance_to(b)*(.64 if district==DESERT else 1.23)):
				_sprig(a.lerp(b,rng.randf())+off*(1. if j%2 else -1.)*rng.randf_range(4.7,14.6))
