extends "res://straits.gd"
## Sudzha, Kursk region, baked from OpenStreetMap ways and SRTM elevation at
## 1:3.2 by tools/border/bake.py. Streets, rivers, bridges, woods, churches and
## the railway keep their surveyed positions; houses are a sample at full size.
const Plan=preload("res://border_layout.gd")
const Homes=preload("res://border_houses.gd")
const DECK=5.8
enum {HIGHWAY,STREET,LANE,TRACK}
var _nx:int
var _nz:int
var _cell:float
var _gx:float
var _gz:float
var _w:int
var _hgt:PackedFloat32Array
var _deep:PackedFloat32Array
var _ford:PackedFloat32Array
var _route:PackedByteArray
var _decks:Array=[]
var _deck_at:Dictionary[Vector2i,Array]={}
# Parsed ground, both textures and the finished mesh survive a map change.
static var ground:Dictionary={}

func _init(id:int=9):
	super(8)
	district=id
	is_sea=false
	map_seed=240806
	extent=Vector2(680,840)
	home=Plan.BASES[0]
	rival=Plan.BASES[1]
	hubs=Plan.SITES+Plan.BASES
	site_names=["老城广场","扎莫斯季耶","扎奥列申卡","火车站"]
	roads=[]
	for r in Plan.ROADS:roads.append(r[1])
	_load_ground()
	for b in Plan.BRIDGES:
		var centre:=Vector2(b[0],b[1])
		var along:=Vector2(b[2],b[3])
		var half:float=b[4]
		var a:=centre-along*half
		var c:=centre+along*half
		var deck:=[centre,along,half,maxf(.95,_ground(a.x,a.y))+.05,maxf(.95,_ground(c.x,c.y))+.05,int(b[5])]
		_decks.append(deck)
		var span:=Rect2(a,Vector2.ZERO).expand(c).grow(DECK)
		for i in range(floori(span.position.x/16.),floori(span.end.x/16.)+1):
			for j in range(floori(span.position.y/16.),floori(span.end.y/16.)+1):
				var key:=Vector2i(i,j)
				if not _deck_at.has(key):_deck_at[key]=[]
				_deck_at[key].append(deck)

func _load_ground():
	if ground.is_empty():
		var f:=FileAccess.open("res://border/ground.bin",FileAccess.READ)
		# Release builds drop assert(), so read the signature outside it.
		var magic:=f.get_buffer(4).get_string_from_ascii()
		if magic!="WCBF":push_error("Unexpected ground data")
		var head:=[]
		for i in 9:head.append(f.get_32())
		var parts:Array[PackedByteArray]=[]
		for i in head[7]:
			var size:=f.get_32()
			parts.append(f.get_buffer(f.get_32()).decompress(size,FileAccess.COMPRESSION_DEFLATE))
		for i in 3:
			var grid:=PackedFloat32Array()
			grid.resize(parts[i].size()/2)
			for k in grid.size():grid[k]=parts[i].decode_s16(k*2)/256.
			ground[["height","deep","ford"][i]]=grid
		ground.head=head
		ground.route=parts[3]
		var img:=Image.create_from_data(head[3],head[4],false,Image.FORMAT_RGBA8,parts[3])
		img.generate_mipmaps()
		ground.route_map=ImageTexture.create_from_image(img)
		ground.cover_map=ImageTexture.create_from_image(Image.create_from_data(head[5],head[6],false,Image.FORMAT_RGBA8,parts[4]))
	_nx=ground.head[0]
	_nz=ground.head[1]
	_cell=ground.head[2]
	_w=ground.head[3]
	_gx=(_nx-1)*_cell*.5
	_gz=(_nz-1)*_cell*.5
	_hgt=ground.height
	_deep=ground.deep
	_ford=ground.ford
	_route=ground.route

# Interpolate on the two triangles of the mesh cell, exactly as drawn.
func _sample(field:PackedFloat32Array,x:float,z:float)->float:
	var u:=clampf((x+_gx)/_cell,0.,_nx-1.001)
	var v:=clampf((z+_gz)/_cell,0.,_nz-1.001)
	var i:=int(u)
	var j:=int(v)
	u-=i
	v-=j
	var k:=j*_nx+i
	if u+v<=1.:return field[k]*(1.-u-v)+field[k+1]*u+field[k+_nx]*v
	return field[k+_nx+1]*(u+v-1.)+field[k+_nx]*(1.-u)+field[k+1]*(1.-v)

func _ground(x:float,z:float)->float:
	var y:=_sample(_hgt,x,z)
	var out:=maxf(absf(x)-_gx+24.,absf(z)-_gz+24.)
	if out<=0.:return y
	return lerpf(y,5.+2.4*sin(x*.011+z*.007),smoothstep(0.,60.,out))+smoothstep(0.,520.,out)*(17.+7.*sin(x*.009-z*.012))

# The deck under a point, or null. Lateral distance stays inside the railings.
func _deck(x:float,z:float,margin:float=DECK)->Variant:
	for d in _deck_at.get(Vector2i(floori(x/16.),floori(z/16.)),[]):
		var q:=Vector2(x,z)-(d[0] as Vector2)
		if absf(q.dot(d[1]))<=d[2] and absf(q.cross(d[1]))<=margin:return d
	return null

func h(x:float,z:float)->float:
	var y:=_ground(x,z)
	if y<2.6 and _deck_at.has(Vector2i(floori(x/16.),floori(z/16.))):
		var d=_deck(x,z)
		if d!=null:return maxf(y,lerpf(d[3],d[4],(Vector2(x,z)-(d[0] as Vector2)).dot(d[1])/(2.*d[2])+.5))
	return y

func lane_distance(x:float,z:float)->float:
	var i:=int(x+_gx)
	var j:=int(z+_gz)
	if i<0 or j<0 or i>=_w or j>=_route.size()/(4*_w):return 20.
	return 20./255.*_route[(j*_w+i)*4]

# Metres to the nearest deep water, negative inside a river or lake.
func bank(x:float,z:float)->float:
	return _sample(_deep,x,z)

func wet(x:float,z:float)->bool:
	return minf(_sample(_deep,x,z),_sample(_ford,x,z))<0. and _deck(x,z)==null

func shallow(x:float,z:float)->bool:
	return _sample(_ford,x,z)<0. and _deck(x,z)==null

func sand(_x:float,_z:float)->float:
	return 100.

# Rivers are too deep to wade. Slide a hull along the bank, or keep it
# between the railings while it is over the water.
func hold(p:Vector3,radius:float)->Vector3:
	var gap:=_sample(_deep,p.x,p.z)
	if gap>=radius:return p
	var d=_deck(p.x,p.z,DECK+1.6)
	if d!=null:
		var q:=Vector2(p.x,p.z)-(d[0] as Vector2)
		var side:Vector2=(d[1] as Vector2).orthogonal()
		var over:=q.dot(side)
		var limit:=DECK-1.7
		if absf(over)>limit:
			q-=side*(over-signf(over)*limit)
			p.x=d[0].x+q.x
			p.z=d[0].y+q.y
		return p
	for i in 3:
		var away:=Vector2(_sample(_deep,p.x+2.,p.z)-_sample(_deep,p.x-2.,p.z),_sample(_deep,p.x,p.z+2.)-_sample(_deep,p.x,p.z-2.))
		if away.length_squared()<.0001:break
		away=away.normalized()*(radius-gap)
		p.x+=away.x
		p.z+=away.y
		gap=_sample(_deep,p.x,p.z)
		if gap>=radius:break
	return p

# Deep cells are closed to the route finder and shallow streams cost more.
func route_cost(grid:AStarGrid2D):
	for x in range(grid.region.position.x,grid.region.end.x):
		for z in range(grid.region.position.y,grid.region.end.y):
			var px:=x*3.
			var pz:=z*3.
			var gap:=_sample(_deep,px,pz)
			if gap<4.2:
				var d=_deck(px,pz,DECK-1.9)
				if d==null and (gap<2.6 or _deck(px,pz,DECK+3.)!=null):grid.set_point_solid(Vector2i(x,z))
			if _sample(_ford,px,pz)<0. and _deck(px,pz)==null:grid.set_point_weight_scale(Vector2i(x,z),2.6)

func dusk(on:bool):
	super.dusk(on)
	# A hazy August afternoon.
	var ray:=Vector3(-.62,.60,.50).normalized()
	sun.look_at(-ray,Vector3.UP)
	sun.light_color=Color("#ffe3b4")
	sun.light_energy=2.55
	env.sky.sky_material.set_shader_parameter("sun",ray)
	env.sky.sky_material.set_shader_parameter("cover",.52)
	env.sky.sky_material.set_shader_parameter("zenith",Vector3(.052,.168,.330))
	env.sky.sky_material.set_shader_parameter("horizon",Vector3(.96,.93,.80))
	env.background_energy_multiplier=.95
	env.fog_density=.00092
	env.fog_light_color=Color("#c3c4b4")
	env.ambient_light_color=Color("#c3cbd0")
	env.ambient_light_energy=.82
	env.tonemap_exposure=.90

func terrain():
	if not ground.has("mesh"):_bake_ground()
	var surface:=MeshInstance3D.new()
	surface.mesh=ground.mesh
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://border_ground.gdshader")
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("route",ground.route_map)
	mat.set_shader_parameter("cover",ground.cover_map)
	mat.set_shader_parameter("size",Vector2(_w,ground.head[4]))
	surface.material_override=mat
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	var water:=MeshInstance3D.new()
	water.mesh=PlaneMesh.new()
	water.mesh.size=Vector2(_gx+80.,_gz+80.)*2.
	var flow:=ShaderMaterial.new()
	flow.shader=preload("res://border_water.gdshader")
	flow.set_shader_parameter("grain",grain)
	flow.set_shader_parameter("route",ground.route_map)
	flow.set_shader_parameter("size",Vector2(_w,ground.head[4]))
	water.material_override=flow
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

func _bake_ground():
	# The grid itself, then twelve widening rings to the horizon.
	const RIM=12
	var row:=_nx+2*RIM
	var points:=PackedVector3Array()
	var index:=PackedInt32Array()
	points.resize(row*(_nz+2*RIM))
	var k:=0
	for j in range(-RIM,_nz+RIM):
		var z:=_edge(j,_nz,_gz)
		for i in range(-RIM,_nx+RIM):
			var x:=_edge(i,_nx,_gx)
			var inner:=i>=8 and j>=8 and i<_nx-8 and j<_nz-8
			points[k]=Vector3(x,_hgt[j*_nx+i] if inner else _ground(x,z),z)
			k+=1
	var rows:=_nz+2*RIM
	for j in rows-1:
		for i in row-1:
			k=j*row+i
			index.append_array(PackedInt32Array([k,k+1,k+row,k+1,k+row+1,k+row]))
	var normals:=PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	for j in range(1,rows-1):
		for i in range(1,row-1):
			k=j*row+i
			var a:=points[k+1]-points[k-1]
			var b:=points[k+row]-points[k-row]
			normals[k]=b.cross(a).normalized()
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=index
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	ground.mesh=mesh

func _edge(i:int,n:int,half:float)->float:
	var x:=i*_cell-half
	if i<0:return x-pow(-i,2)*5.
	if i>=n:return x+pow(i-n+1,2)*5.
	return x

func architecture():
	Homes.new().install(art)
	for row in Plan.HOUSES:
		var kind:String=Plan.KINDS[row[0]]
		var span:Vector3=Plan.SPEC[row[0]]
		var q:=Vector2(row[1],row[2])
		var pick:=absi(int(q.x*7.+q.y*3.))
		var key:String
		match kind:
			"cottage":key="izba%d"%(pick%4)
			"manor","hall","flat","ruin":key="b_%s%d"%[kind,pick%2]
			_:key="b_"+kind
		_solid(key,q,Vector2(span.x,span.z),span.y,row[3])
		if kind=="church":
			var tower:=q+Vector2(0,6.6).rotated(-row[3]*PI*.5)
			block(tower.x,tower.y,4.8,4.8,15.)
			if landmark_position==Vector3.ZERO:landmark_position=pos(q.x,q.y)
	_crossings()
	_defences()
	_railway()

func _crossings():
	for d in _decks:
		var float_bridge:bool=d[5]==TRACK
		var bay:=8. if float_bridge else 10.
		var count:=maxi(1,roundi(2.*d[2]/bay))
		var stretch:float=2.*d[2]/(count*bay)
		var a:=Vector3(d[0].x-d[1].x*d[2],d[3],d[0].y-d[1].y*d[2])
		var b:=Vector3(d[0].x+d[1].x*d[2],d[4],d[0].y+d[1].y*d[2])
		var axis:=(b-a).normalized()
		var side:=Vector3.UP.cross(axis).normalized()
		var basis:=Basis(side,axis.cross(side),axis*stretch)
		var kind:="b_pontoon" if float_bridge else "b_bridge"
		if not layers.has(kind):layers[kind]={}
		var key:=Vector2i(floori(d[0].x/265.),floori(d[0].y/265.))
		if not layers[kind].has(key):layers[kind][key]=[]
		for i in count:
			layers[kind][key].append(Transform3D(basis,a.lerp(b,(i+.5)/count)-Vector3.UP*.02))

# Place an obstacle only where it leaves streets, banks and objectives open.
func _work(key:String,q:Vector2,span:Vector2,top:float,turn:int=0,gap:float=7.4)->bool:
	var r:=span.length()*.5
	if absf(q.x)>extent.x-8. or absf(q.y)>extent.y-8. or lane_distance(q.x,q.y)<gap or bank(q.x,q.y)<r+5. or _sample(_ford,q.x,q.y)<r+2. or _near_lot(q):return false
	for i in 4:
		if q.distance_to(hubs[i])<15.+r:return false
	for d in _decks:
		if q.distance_to(d[0])<d[2]+14.:return false
	_solid(key,q,span,top,turn)
	return true

func _defences():
	for i in 6:
		var q:Vector2=hubs[i]
		for k in 9:
			var off:=Vector2.from_angle(k*TAU/9.+i*.7)*(27.+5.*(k%3))
			var turn:=0 if absf(off.y)>absf(off.x) else 1
			_work(["b_sandbags","b_hedgehog","crates","b_sandbags","drums"][k%5],q+off,[Vector2(6.,2.6),Vector2(6.6,2.),Vector2(2.5,2.),Vector2(6.,2.6),Vector2(2.,1.5)][k%5],[1.25,1.5,1.8,1.25,1.][k%5],turn+(2 if off.y<0. or off.x<0. else 0))
	_work("b_obelisk",hubs[0]+Vector2(-20,-22),Vector2(3.6,3.6),10.)
	# Belts of dragon's teeth in the open fields, broken for every road, with
	# dug-in positions behind them.
	for belt in [
		[Vector2(-640,452),Vector2(-520,486),Vector2(-392,392),Vector2(-300,430),Vector2(-206,470)],
		[Vector2(-610,-392),Vector2(-452,-404),Vector2(-296,-388),Vector2(-190,-344)],
		[Vector2(262,-300),Vector2(330,-344),Vector2(420,-300),Vector2(436,-214)],
		[Vector2(268,470),Vector2(372,462),Vector2(452,420)]]:
		for i in range(1,belt.size()):
			var a:Vector2=belt[i-1]
			var b:Vector2=belt[i]
			var turn:=0 if absf(b.x-a.x)>=absf(b.y-a.y) else 1
			var n:=int(a.distance_to(b)/12.)
			for j in n:
				if j%6==5:continue
				_work("b_teeth",a.lerp(b,(j+.5)/n),Vector2(10.6,3.8),1.4,turn,11.)
			for j in range(0,n,4):
				var q:=a.lerp(b,(j+.5)/n)+(b-a).orthogonal().normalized()*20.
				if lane_distance(q.x,q.y)>9. and not _near_lot(q) and bank(q.x,q.y)>18. and _sample(_ford,q.x,q.y)>18.:
					_add("b_trench",pos(q.x,q.y),-(b-a).angle(),Vector3.ONE)
					_clear_lot(Rect2(q-Vector2(12,12),Vector2(24,24)))
	# Wrecks beside the main roads, and craters around everything fought over.
	var count:=0
	for r in Plan.ROADS:
		if r[0]>STREET:continue
		var way:Array=r[1]
		for i in range(1,way.size()):
			if rng.randf()<.62:continue
			var a:Vector2=way[i-1]
			var b:Vector2=way[i]
			var q:=a.lerp(b,rng.randf())+(b-a).orthogonal().normalized()*(8.6 if rng.randf()<.5 else -8.6)
			if count<34 and _work("b_apc" if count%2 else "b_truck",q,Vector2(3.,6.6),2.2,0 if absf(b.y-a.y)>absf(b.x-a.x) else 1,7.2):count+=1
	for i in 210:
		var focus:Vector2=hubs[i%4] if i%3 else Vector2(rng.randf_range(-600,600),rng.randf_range(-760,760))
		var q:=focus+Vector2(rng.randfn(0.,95.),rng.randfn(0.,95.))
		if lane_distance(q.x,q.y)<6. or _near_lot(q) or bank(q.x,q.y)<9. or _sample(_ford,q.x,q.y)<8.:continue
		_add("b_crater",pos(q.x,q.y),rng.randf()*TAU,Vector3.ONE*rng.randf_range(.40,.95))
	# The town name on both approaches of the Sumy to Kursk road.
	for sign_at in [[Vector2(-512,176),2.52],[Vector2(-566,-560),-.80]]:
		var q:Vector2=sign_at[0]
		for shift in [Vector2.ZERO,Vector2(12,8),Vector2(-12,8),Vector2(14,-14),Vector2(-16,-14)]:
			if _work("b_stele",q+shift,Vector2(8.6,1.6),3.6,0,7.):
				for side in [0.,PI]:
					var label:=Label3D.new()
					label.font=SIGN_FONT
					label.text="СУДЖА"
					label.font_size=96
					label.pixel_size=.0165
					label.outline_size=0
					label.modulate=Color("#1d2c3a")
					label.position=pos(q.x+shift.x,q.y+shift.y)+Vector3(0,2.,0)+Vector3(0,0,.2).rotated(Vector3.UP,side)
					label.rotation.y=side
					label.visibility_range_end=190.
					label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(label)
				break

func _railway():
	for line in Plan.RAILS:
		for i in range(1,line.size()):
			var a:Vector2=line[i-1]
			var b:Vector2=line[i]
			var n:=maxi(1,roundi(a.distance_to(b)/6.))
			for j in n:
				var q:=a.lerp(b,(j+.5)/n)
				if absf(q.x)>extent.x+40. or absf(q.y)>extent.y+40. or _near_lot(q) or lane_distance(q.x,q.y)<2.4:continue
				_add("b_rails",pos(q.x,q.y)+Vector3.UP*.02,-(b-a).angle(),Vector3(a.distance_to(b)/n/6.,1.,1.))
	# Concrete poles carry the lines along both main streets.
	for r in Plan.ROADS:
		if r[0]>STREET:continue
		var last
		var travel:=0.
		for i in range(1,r[1].size()):
			var a:Vector2=r[1][i-1]
			var b:Vector2=r[1][i]
			var length:=a.distance_to(b)
			while travel<length:
				var v:=(b-a)/length
				var q:=a+v*travel+v.orthogonal()*6.4
				travel+=34.
				if _near_lot(q) or bank(q.x,q.y)<2. or lane_distance(q.x,q.y)<5.2:
					last=null
					continue
				var p:Vector3=pos(q.x,q.y)
				_add("b_lamp",p,-v.angle()+PI*.5,Vector3.ONE)
				if last!=null and p.distance_to(last)<48.:_wires(last,p)
				last=p
			travel-=length

func _wires(a:Vector3,b:Vector3):
	var flat:=Vector2(b.x-a.x,b.z-a.z)
	var off:=Vector3(-flat.y,0,flat.x).normalized()*.8
	for s in [-1.,0.,1.]:
		for j in 4:
			var t:=(j+.5)/4.
			var p:Vector3=a.lerp(b,t)+off*s+Vector3.UP*(7.4-.7*sin(t*PI))
			_add("wire",p,-flat.angle(),Vector3(flat.length()/4.+.05,.035,.035))

func _scattered(list:Array,kinds:Array,low:float,high:float,clear:float=4.5):
	for i in range(0,list.size(),2):
		var q:=Vector2(list[i],list[i+1])
		if _near_lot(q) or _central(q,-4.) or lane_distance(q.x,q.y)<clear:continue
		var kind:String=kinds[posmod(i/2*7+int(q.x),kinds.size())]
		var s:=rng.randf_range(low,high)
		if kind=="poplar":
			_add("oak",Vector3(q.x,h(q.x,q.y)-.1,q.y),rng.randf()*TAU,Vector3(.52,1.45,.52)*s)
			tree_points.append(q)
		else:_plant(kind,q,s)

func _forest_height(x:float,z:float)->float:
	return h(x,z)

func forest():
	_scattered(Plan.TREES,["oak","apple","oak","poplar","scrub"],.78,1.32)
	_scattered(Plan.BELT,["poplar","poplar","oak"],.8,1.2,7.)
	_scattered(Plan.WILLOW,["apple","scrub","oak","scrub"],.7,1.2)
	_scattered(Plan.GARDEN,["apple","scrub","apple","poplar"],.55,.95,6.)
	# Distant woods close the skyline beyond the driving limits.
	for i in 2600:
		var q:=Vector2(rng.randf_range(-1080,1080),rng.randf_range(-1240,1240))
		if absf(q.x)<_gx-20. and absf(q.y)<_gz-20.:continue
		if sin(q.x*.013+q.y*.006)+cos(q.y*.011-q.x*.004)<-.1:continue
		_plant("oak_far",q,rng.randf_range(.85,1.6))

func scatter():
	for i in range(0,Plan.REEDS.size(),2):
		var q:=Vector2(Plan.REEDS[i],Plan.REEDS[i+1])
		if lane_distance(q.x,q.y)>5. and not _near_lot(q):_add("dry",pos(q.x,q.y),rng.randf()*TAU,Vector3(1.,rng.randf_range(1.2,2.1),1.))
	for i in 15000:
		var q:=Vector2(rng.randf_range(-670,670),rng.randf_range(-830,830))
		if lane_distance(q.x,q.y)<5. or _near_lot(q) or bank(q.x,q.y)<1. or _sample(_ford,q.x,q.y)<1.:continue
		_add("dry" if i%3==0 else "grass",pos(q.x,q.y),rng.randf()*TAU,Vector3.ONE*rng.randf_range(.5,1.25))

func _district_ways()->Array:
	return Plan.ROADS

var _clipped:Array=[]
func lanes()->Array:
	if _clipped.is_empty():
		var box:=PackedVector2Array([-extent,Vector2(extent.x,-extent.y),extent,Vector2(-extent.x,extent.y)])
		for r in Plan.ROADS:
			for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array(r[1]),box):_clipped.append(part)
	return _clipped

# Relief, woods, rivers, lakes and the railway under the road layer.
func chart(brush,center:Vector2,scale1:float):
	var tr:=Transform2D(0.,Vector2.ONE*scale1,0.,center)
	var box:=PackedVector2Array([-extent,Vector2(extent.x,-extent.y),extent,Vector2(-extent.x,extent.y)])
	for z in range(-int(extent.y),int(extent.y),20):
		for x in range(-int(extent.x),int(extent.x),20):
			var y:=_ground(x+10.,z+10.)
			if y>4.5:brush.draw_rect(Rect2(tr*Vector2(x,z),Vector2(20.4,20.4)*scale1),Color("#b99b62",clampf((floorf(y/3.)*3.-3.)*.032,0.,.36)))
	for w in Plan.WOODS:
		for part in Geometry2D.intersect_polygons(PackedVector2Array(w),box):
			if part.size()>2 and not Geometry2D.triangulate_polygon(part).is_empty():brush.draw_colored_polygon(tr*part,Color("#8fae78"))
	for set1 in [[Plan.STREAMS,"#8dbbc4"],[Plan.RIVERS,"#5b93ad"]]:
		for r in set1[0]:
			for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array(r[1]),box):
				brush.draw_polyline(tr*part,Color(set1[1]),maxf(2.2,r[0]*scale1),true)
	for w in Plan.PONDS:
		for part in Geometry2D.intersect_polygons(PackedVector2Array(w),box):
			if part.size()>2 and not Geometry2D.triangulate_polygon(part).is_empty():brush.draw_colored_polygon(tr*part,Color("#5b93ad"))
	for line in Plan.RAILS:
		for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array(line),box):
			brush.draw_polyline(tr*part,Color("#5d5348"),1.4,true)
