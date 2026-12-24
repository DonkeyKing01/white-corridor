extends "res://climate.gd"
## Fictional, 180-degree balanced fields. World X/Z and chart X/Y share metres.
const Builders=preload("res://straits_houses.gd")
const SEA_SITES=[Vector2(-300,270),Vector2(300,270),Vector2(-300,-270),Vector2(300,-270)]
const CITY_SITES=[Vector2(-192,204),Vector2(192,204),Vector2(-192,-204),Vector2(192,-204)]
# Each Vector4 stores centre X/Z then radii. Adjacent shores never touch.
const ISLANDS=[
	Vector4(0,690,400,132),Vector4(0,-690,400,132),
	Vector4(-300,270,172,132),Vector4(300,270,172,132),
	Vector4(-300,-270,172,132),Vector4(300,-270,172,132),
	Vector4(0,0,128,150),Vector4(-560,0,66,84),Vector4(560,0,66,84)
]
const SEA_BASES=[Vector2(0,690),Vector2(0,-690)]
const Flotilla=preload("res://flotilla.gd")
const BASES=[Vector2(0,510),Vector2(0,-510)]
var city
var is_sea:bool
var site_names:Array
static var terrain_cache:Array=[]
const SIGN_FONT=preload("res://fonts/FieldBold.res")

func _init(id:int=7):
	super(5)
	district=id
	is_sea=id==7
	map_seed=17520+id
	hubs=SEA_SITES+SEA_BASES if is_sea else CITY_SITES+BASES
	if is_sea:
		extent=Vector2(660,840)
		home=SEA_BASES[0]
		rival=SEA_BASES[1]
	roads=[]
	if is_sea:
		site_names=["南渔村","东灯塔","北灯塔","石厝港"]
		roads.append([Vector2(0,126),Vector2(0,-126)])
		for i in 6:
			var q:Vector2=hubs[i]
			var dx:=Vector2(320 if i>=4 else 135,0)
			roads.append([q-dx,q+dx])
			roads.append([q+Vector2(0,104),q-Vector2(0,104)])
	else:
		site_names=["艋舺街口","南门市场","大稻埕","北门广场"]
		for i in [0,1,-1,2,-2,3,-3,4,-4]:
			roads.append([Vector2(96*i,620),Vector2(96*i,-620)])
		for j in range(-5,6):
			roads.append([Vector2(-480,102*j),Vector2(480,102*j)])

func dusk(on:bool):
	super.dusk(on)
	if not is_sea:
		var ray:=Vector3(-.46,.92,.41).normalized()
		sun.look_at(-ray,Vector3.UP)
		env.sky.sky_material.set_shader_parameter("sun",ray)
		env.fog_density=.00185
		env.ambient_light_energy=.94
		env.ambient_light_color=Color("#c7d4dc")
		env.fog_light_color=Color("#b3c7ce")
		env.tonemap_exposure=1.13
	else:
		env.fog_density=.00112
		env.tonemap_exposure=1.07

func road(_z):
	return 0.

func lane_distance(x:float,z:float)->float:
	if not is_sea:
		return minf(absf(wrapf(x,-48.,48.)),absf(wrapf(z,-51.,51.)))
	var ax:=absf(x)
	var az:=absf(z)
	if az>460.:return minf(ax,absf(az-690.))
	if ax<115. and az<165.:return ax
	return minf(absf(ax-300.),absf(az-270.))

# Signed beach distance in the normalised ellipse. Both tactical map outlines
# and legal insertion areas sample the same radial function as the mesh.
static func _radius(theta:float)->float:
	return 1.+.065*cos(6.*theta)+.041*sin(4.*theta)+.028*sin(10.*theta)

func sand(x:float,z:float)->float:
	var value:=-400.
	for island:Vector4 in ISLANDS:
		if absf(x-island.x)>island.z+115. or absf(z-island.y)>island.w+115.:continue
		var v:=Vector2((x-island.x)/island.z,(z-island.y)/island.w)
		value=maxf(value,(_radius(v.angle())-v.length())*minf(island.z,island.w))
	return maxf(-100.,value)

func _beach_height(x:float,z:float,d:float)->float:
	# The waterline supports a floating hull even where the sea is deep.
	if d<=-4.:return -.36
	var dune:=smoothstep(9.,46.,d)
	var hill:=1.82+1.20*cos(x*.043)*cos(z*.034)+.9*cos(x*.029-z*.061)
	if absf(z)<146.:hill+=3.86*exp(-absf(x-29.*sin(z*.04))*.04)
	return -.36+.52*smoothstep(-4.,4.,d)+dune*hill+.83*smoothstep(2.,22.,d)

func wet(x:float,z:float)->bool:
	return is_sea and sand(x,z)<1.

func h(x:float,z:float)->float:
	return _beach_height(x,z,sand(x,z)) if is_sea else 0.

func _contour(island:Vector4,margin:float)->PackedVector2Array:
	var shape:=PackedVector2Array()
	var size2:=Vector2(island.z,island.w)
	for i in 120:
		var theta:=i*TAU/120.
		var radius:=_radius(theta)-margin/minf(island.z,island.w)
		shape.append(Vector2(island.x,island.y)+Vector2.from_angle(theta)*size2*radius)
	return shape

func draw_islands(brush,center:Vector2,scale1:float):
	var tr:=Transform2D(0.,Vector2.ONE*scale1,0.,center)
	for island in ISLANDS:
		brush.draw_colored_polygon(tr*_contour(island,-9.),Color("#78b8b4"))
		brush.draw_colored_polygon(tr*_contour(island,0.),Color("#f3d699"))
		brush.draw_colored_polygon(tr*_contour(island,13.),Color("#b3bf89"))

func draw_beaches(ui,center:Vector2,scale1:float,state,zone:Color):
	var tr:=Transform2D(0.,Vector2.ONE*scale1,0.,center)
	var limit:=Rect2(-state.SIDE,-state.REAR if state.north else state.FRONT,2.*state.SIDE,state.REAR-state.FRONT)
	var box:=PackedVector2Array([limit.position,Vector2(limit.end.x,limit.position.y),limit.end,Vector2(limit.position.x,limit.end.y)])
	for island in ISLANDS:
		for shape in Geometry2D.intersect_polygons(box,_contour(island,state.WATER_MARGIN)):
			var rim:PackedVector2Array=tr*shape
			ui.draw_colored_polygon(rim,Color(zone,.42))
			rim.append(rim[0])
			ui.draw_polyline(rim,zone,2.2,true)

func _surface(positions:PackedVector3Array,normals:PackedVector3Array,coords:PackedVector2Array,indices:PackedInt32Array)->ArrayMesh:
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=coords
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _bake_islands():
	const X=175
	const Z=221
	const ROW=2*X+1
	const STEP=4.
	var points:=PackedVector3Array()
	var sea:=PackedVector3Array()
	var up:=PackedVector3Array()
	var coords:=PackedVector2Array()
	var index:=PackedInt32Array()
	for j in range(-Z,Z+1):
		for i in range(-X,X+1):
			# Extend the ocean beyond the playable boundary to the horizon.
			var x:=i*STEP+signi(i)*pow(maxi(0,absi(i)-168),2)*28.
			var z:=j*STEP+signi(j)*pow(maxi(0,absi(j)-214),2)*30.
			var dist:=sand(x,z)
			var k:=points.size()
			points.append(Vector3(x,_beach_height(x,z,dist),z))
			sea.append(Vector3(x,0.,z))
			coords.append(Vector2(dist,lane_distance(x,z)))
			up.append(Vector3.UP)
			if i<X and j<Z:index.append_array(PackedInt32Array([k,k+1,k+ROW,k+1,k+ROW+1,k+ROW]))
	var normals:=up.duplicate()
	for k in range(ROW+1,points.size()-ROW-1):
		normals[k]=Vector3(points[k-1].y-points[k+1].y,2.*STEP,points[k-ROW].y-points[k+ROW].y).normalized()
	terrain_cache=[_surface(points,normals,coords,index),_surface(sea,up,coords,index)]

func terrain():
	if is_sea and terrain_cache.is_empty():_bake_islands()
	for i in (2 if is_sea else 1):
		var surface=MeshInstance3D.new()
		var mat=ShaderMaterial.new()
		if is_sea:surface.mesh=terrain_cache[i]
		else:
			surface.mesh=PlaneMesh.new()
			surface.mesh.size=Vector2(2700,3000)
		mat.shader=preload("res://straits_sea.gdshader") if i==1 else preload("res://straits_ground.gdshader")
		mat.set_shader_parameter("grain",grain)
		if i==0:mat.set_shader_parameter("sea",is_sea)
		surface.material_override=mat
		surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(surface)

func architecture():
	Builders.new().install(art)
	if is_sea:_fishing_ports()
	else:_districts()

func _solid(key:String,q:Vector2,span:Vector2,top:float,turn:int=0,scale3:Vector3=Vector3.ONE):
	var size2:=span if turn%2==0 else Vector2(span.y,span.x)
	block(q.x,q.y,size2.x,size2.y,top)
	houses.append(Vector4(q.x,q.y,size2.x,size2.y))
	_clear_lot(Rect2(q-size2*.5,size2).grow(2.8))
	_add(key,pos(q.x,q.y)-Vector3.UP*.08,turn*PI*.5,scale3)

func _fishing_ports():
	for i in 6:
		var q:Vector2=hubs[i]
		var s:=1. if q.y>0. else -1.
		var turn:=0 if s>0 else 2
		var lamp:=i in [1,2]
		var feature:=q+Vector2(41,-35)*s
		if lamp:_solid("beacon",feature,Vector2(6.8,6.8),21.,turn)
		else:_solid("shrine",feature,Vector2(17,11),9.7,turn)
		for v in [Vector2(-54,-31),Vector2(-33,-53),Vector2(74,26),Vector2(-56,39),Vector2(31,57),Vector2(52,57)]:
			_solid("quay",q+v*s,Vector2(13,8),5.1,turn+int(absf(v.x)>55.))
		for v in [Vector2(-36,14),Vector2(18,-44),Vector2(26,34),Vector2(-32,-20)]:
			_solid("crates",q+v*s,Vector2(3.75,2.25),2.4,turn,Vector3.ONE*1.5)
		# Different low points of cover along the beaches leave multiple approaches.
		for v in [Vector2(-88,20),Vector2(66,-46),Vector2(-20,80),Vector2(36,-74)]:
			_solid("lookout",q+v*s,Vector2(5,5),1.4,turn)
	for s in [-1.,1.]:
		_solid("quay",Vector2(32,76)*s,Vector2(13,8),5.,int(s+1.))
		_solid("shrine",Vector2(31,-26)*s,Vector2(17,11),9.7)
		_solid("lookout",Vector2(560,0)*s,Vector2(5,5),1.4)
		_solid("depot",Vector2(41,35)*s,Vector2(14,10),5.7,1)
		# Naval piers flank the anchorage. Tanks pass on either side.
		for x in [-1.,1.]:_pier(Vector2(x*64.*s,552.*s))
		# Lateral marks lead from the anchorage to both outer channels.
		for j in 6:
			for x in [-1.,1.]:
				_buoy(Vector2(x*(118.+72.*j),s*(446.-4.*j)),j%2==0)
		for j in 5:
			for x in [-1.,1.]:_buoy(Vector2(x*(104.+4.*j),s*(172.+48.*j)),x>0.)
		# The net barrier: floats on a cable, with a warning mark every 80 m.
		for j in range(-79,80):
			var x:=j*8.
			var z:float=s*Flotilla.BOOM
			if sand(x,z)>-9.:continue
			_add("float",Vector3(x,.02,z),0.,Vector3.ONE)
			if j%10==0:_buoy(Vector2(x,z),true)

func _buoy(q:Vector2,red:bool):
	if sand(q.x,q.y)>-6.:return
	_add("buoy_red" if red else "buoy_green",Vector3(q.x,-.1,q.y),rng.randf()*TAU,Vector3.ONE)

func _pier(q:Vector2):
	block(q.x,q.y,7.,46.,1.5)
	houses.append(Vector4(q.x,q.y,7.,46.))
	_add("pier",Vector3(q.x,0.,q.y),0.,Vector3.ONE)

func _shop_sign(q:Vector2,turn:int,title:String):
	var label=Label3D.new()
	label.font=SIGN_FONT
	label.text=title
	label.font_size=66
	label.pixel_size=.011
	label.outline_size=6
	label.modulate=Color("#ffedb8")
	label.outline_modulate=Color("#40251e")
	label.position=Vector3(q.x,3.14,q.y)+Vector3(-2.5,0,15.5).rotated(Vector3.UP,turn*PI*.5)
	label.rotation.y=turn*PI*.5
	label.visibility_range_end=100.
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)

func _districts():
	city=preload("res://taipei.gd").new(self)
	var names=["永安茶行","華南書局","東門藥房","福記米店","新光布莊","金山麵館","春風旅社","老街百貨"]
	# Rotate the southern half about the centre. Identical sight breaks and
	# flank access in each direction, with staggered passages inside blocks.
	for x in range(-5,5):
		for z in range(6):
			var lot:=Vector2(96.*x+48.,102.*z+51.)
			var pattern:=posmod(x*11+z*7,7)
			for i in 4:
				var offset:=Vector2(-21 if i%2==0 else 21,-23 if i<2 else 23)
				var dimensions:=Vector2(30.,30.)
				# Full terraces cut some through alleys. Courtyards and staggered
				# T junctions let shorter side streets rejoin the broad avenues.
				if pattern==0 and i<2:
					if i==1:continue
					offset.x=0.
					dimensions.x=71.
				elif pattern==1 and i%2==1:
					if i==3:continue
					offset.y=0.
					dimensions.y=75.
				elif pattern==2 and i>=2:
					offset.x+=6.
					dimensions.x=21. if i==3 else 33.
				elif pattern==3 and i%2==0:
					offset.y-=6.
					dimensions.y=22. if i==0 else 34.
				elif pattern==4 and i==2:continue
				elif pattern==5 and i==1:
					offset.y+=8.
					dimensions.y=30.
				elif pattern==6 and i==3:
					offset.x-=9.
					dimensions.x=26.
				var q:=lot+offset
				if _central(q,maxf(dimensions.x,dimensions.y)*.5) or city.reserved(q,dimensions):continue
				var style:=posmod(x*3+z*2+i,5)
				var turn:=(2 if i<2 else 0) if (x+z)%2 else (3 if i%2==0 else 1)
				for s in [1.,-1.]:
					var face:int=turn if s>0 else (turn+2)%4
					var size2:=dimensions if face%2==0 else Vector2(dimensions.y,dimensions.x)
					var historic:bool=(q*s).x< -182. and (q*s).y< -105. and size2.x<=35.
					if historic:face=0 if i<2 else 2
					if historic:size2=dimensions
					_solid("facade" if historic else "row"+str(style),q*s,size2,12. if historic else 3.9+Builders.LEVELS[style]*3.05,face,Vector3(size2.x/30.,1.,size2.y/30.))
					if size2==Vector2(30,30) and i%2==0 and absf(q.x)<370. and z<5:
						city.shopfront(q*s,face,x+z*3+i,historic)
						if not historic:_shop_sign(q*s,face,names[posmod(x+3*z,8)])
	city.civic()
	for s in [1.,-1.]:
		for p in [Vector2(-192,51),Vector2(-288,255),Vector2(0,357),Vector2(288,459),Vector2(384,153),Vector2(-96,357)]:
			city.add_site(p*s,Vector2.RIGHT*s,p in [Vector2(-288,255),Vector2(384,153),Vector2(-96,357)])
		for p in [Vector2(48,0),Vector2(240,306),Vector2(-336,408),Vector2(-144,510),Vector2(336,102)]:
			city.add_site(p*s,Vector2.UP*s,p in [Vector2(48,0),Vector2(-336,408)])
		_solid("stalls",Vector2(219,228)*s,Vector2(12,5),3.,int(1-s))
		# The four court corners offer mutually visible cover and room to
		# turn a large hull. The actual capture marker stays on open asphalt.
		for origin in [Vector2(-192,204),Vector2(192,204)]:
			var gate:Vector2=origin+Vector2(-27,-25)
			_solid("row4",gate*s,Vector2(24,24),10.,int(1-s),Vector3(.8,1.,.8))
			_solid("stalls",(origin+Vector2(28,-21))*s,Vector2(18,6),3.,1,Vector3(1.5,1.,1.2))
			if origin.x>0.:_solid("stalls",(origin+Vector2(-26,22))*s,Vector2(12,5),3.)
			for dx in [-1.,1.]:
				for dz in [-1.,1.]:
					var tree_at:Vector2=(origin+Vector2(12.*dx,13.*dz))*s
					_plant("jungle",tree_at,.9)
					_add("sleeper",pos(tree_at.x,tree_at.y)+Vector3.UP*.23,0.,Vector3(3.8,.48,2.1))
					_plant("scrub",tree_at+Vector2(1.,0.),.94)
		# Apartments beyond the driving limit close the skyline.
		for j in range(-6,7):
			var rise:=rng.randf_range(1.1,2.65)
			_add("row1",Vector3(s*535,0,j*96.),PI*.5,Vector3(2.4,rise,2.5))
			_add("row2",Vector3(j*83.,0,s*686.),0.,Vector3(2.1,rise,2.5))
	# The landmark uses its own visibility range, since it lies beyond the grid.
	var tower:=MeshInstance3D.new()
	tower.mesh=art.spire
	tower.position=Vector3(550,0,-341)
	add_child(tower)

func forest():
	if is_sea:
		for i in 5400:
			var q:=Vector2(rng.randf_range(-640,640),rng.randf_range(-820,820))
			if sand(q.x,q.y)<14. or _near_lot(q) or _central(q,6.) or lane_distance(q.x,q.y)<9.:continue
			_plant(["jungle","coconut","apple","scrub"][i%4],q,rng.randf_range(.52,1.14))
	else:
		for x in range(-4,5):
			for z in range(-6,6):
				var q:=Vector2(x*96.+8.,z*102.+47.)
				if not _near_lot(q) and not _central(q,1.) and not city.reserved(q,Vector2.ONE):
					_plant("apple" if x%2 else "jungle",q,.83)
					_add("pole",pos(q.x,q.y+4.)+Vector3.UP*3.6,0.,Vector3(.17,7.2,.17))
					_add("wire",pos(q.x,q.y+4.)+Vector3(-.91,7.,0.),0.,Vector3(2.,.11,.11))

func scatter():
	if not is_sea:return
	for i in 11000:
		var q:=Vector2(rng.randf_range(-645,645),rng.randf_range(-825,825))
		var d:=sand(q.x,q.y)
		if d<2. or _near_lot(q) or lane_distance(q.x,q.y)<5.:continue
		_plant("stone" if d<11. else ("fern" if i%5==0 else "grass"),q,rng.randf_range(.41,1.29))
