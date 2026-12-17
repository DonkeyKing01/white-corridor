extends "res://valley.gd"

# A fictional Polish hamlet on a frozen backwater of the Vistula, January 1945.
const SITES_XZ=[
	Vector2(0,510),Vector2(-190,255),Vector2(215,180),Vector2(38,-95),Vector2(-78,-445)
]
const ROUTES=[
	[Vector2(85,700),Vector2(27,585),Vector2(0,510),Vector2(-21,420),
	Vector2(-16,336),Vector2(12,228),Vector2(65,141),Vector2(38,58),
	Vector2(38,-95),Vector2(22,-175),Vector2(-47,-271),Vector2(-72,-361),
	Vector2(-78,-445),Vector2(-79,-557),Vector2(-41,-700)],
	[Vector2(0,510),Vector2(-84,464),Vector2(-122,380),Vector2(-190,302),
	Vector2(-190,255),Vector2(-167,160),Vector2(-107,111),Vector2(12,58),Vector2(38,58)],
	[Vector2(0,510),Vector2(82,421),Vector2(184,365),Vector2(216,288),
	Vector2(215,180),Vector2(179,127),Vector2(110,110),Vector2(38,58)],
	[Vector2(-575,186),Vector2(-362,231),Vector2(-190,255),Vector2(-88,259),
	Vector2(12,228),Vector2(125,219),Vector2(215,180),Vector2(326,152),Vector2(575,183)],
	[Vector2(-190,255),Vector2(-288,170),Vector2(-319,79),Vector2(-301,-73),
	Vector2(-249,-204),Vector2(-229,-277),Vector2(-149,-373),Vector2(-78,-445)],
	[Vector2(326,152),Vector2(354,35),Vector2(289,-132),
	Vector2(214,-219),Vector2(129,-348),Vector2(14,-387),Vector2(-78,-445)],
	[Vector2(-301,-73),Vector2(-184,-111),Vector2(-60,-100),Vector2(38,-95),
	Vector2(141,-113),Vector2(289,-132)],
	[Vector2(-229,-277),Vector2(-157,-293),Vector2(-47,-271),Vector2(63,-243),Vector2(214,-219)],
	[Vector2(-107,111),Vector2(-121,35),Vector2(-136,-21),Vector2(-184,-111)],
	[Vector2(38,-95),Vector2(84,-162),Vector2(63,-243),Vector2(14,-387)],
	# A grain road across the fields and a second marked ice crossing east
	# of the main bridge. The original bridge and western ford stay open.
	[Vector2(-122,380),Vector2(-16,336),Vector2(84,336),Vector2(184,365)],
	[Vector2(84,336),Vector2(125,219),Vector2(110,110)],
	[Vector2(179,127),Vector2(141,64),Vector2(141,-65),Vector2(141,-113)],
	[Vector2(-157,-293),Vector2(-186,-214),Vector2(-184,-111)]
]

func river_z(x:float)->float:
	return -27.+15.*sin((x-38.)*.013)+4.*sin((x-38.)*.035)

func _rail_x(z:float)->float:
	return -138.+410.*smoothstep(-421.,137.,z)

# The mesh and all ground queries use the same mathematical surface. The
# crossing rises gradually to its timber deck. Ice on either side is traversable.
func h(x:float,z:float)->float:
	var farfield=smoothstep(410.,752.,absf(x))+.78*smoothstep(562.,941.,absf(z))
	var skyline=farfield*(38.+10.*sin(x*.013+z*.009)+8.*cos(x*.019-z*.014))
	var lowland=1.7*sin(z*.016-x*.01)+1.25*cos(z*.026+x*.013)+.4*sin(z*.042-x*.04)
	var plateau=6.5*(1.-smoothstep(18.,151.,Vector2(x+228.,z-230.).length()))
	var ridge=3.75*sin(z*.009+x*.007)*cos(x*.017-z*.012)
	if z>204. and z<490. and absf(x)<192.:
		# A shallow harvest basin. Keep the rail grade, ice and bridge intact.
		var basin=(1.-smoothstep(62.,192.,absf(x)))*(1.-smoothstep(63.,142.,absf(z-347.)))
		ridge=lerpf(ridge,-1.7-lowland*.85,basin)
	var rail_distance=absf(x-_rail_x(z))
	var grade=1.-smoothstep(6.,46.,rail_distance)
	var rolling=lerpf(lowland+ridge+plateau,1.+.46*sin(z*.009),grade)
	var bank=absf(z-river_z(x))
	var deck=1.-smoothstep(10.,21.,absf(x-38.))
	var rail_dyke=1.-smoothstep(4.,18.,rail_distance)
	var marsh=lerpf(-2.48,-.32,maxf(deck,rail_dyke))
	return skyline+lerpf(marsh,rolling,smoothstep(19.,76.,bank))

func dusk(on:bool):
	super.dusk(on)
	var morning=Vector3(.69,.128 if on else .295,-.75).normalized()
	sun.look_at(-morning,Vector3.UP)
	sun.light_color=Color("#a4c6fc" if on else "#ffd5a5")
	sun.light_energy=.85 if on else 2.06
	env.sky.sky_material.set_shader_parameter("sun",morning)
	env.ambient_light_color=Color("#7199c9" if on else "#a0b8d6")
	env.ambient_light_energy=.69 if on else .84
	env.background_energy_multiplier=.34 if on else .89
	env.fog_light_color=Color("#7395ba" if on else "#b0bfda")
	env.fog_density=.00275 if on else .00204
	env.fog_light_energy=.56 if on else .83
	env.fog_sun_scatter=.056 if on else .19
	env.glow_intensity=.33

func _central(p:Vector2,r:float)->bool:
	for a in SITES_XZ:
		if p.distance_squared_to(a)<(31.+r)*(31.+r):return true
	return false

func _lane_free(p:Vector2,r:float)->bool:
	if r<19.4:return lane_distance(p.x,p.y)>r+.46
	for way in ROUTES:
		for i in range(1,way.size()):
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,way[i-1],way[i]))<r*r:return false
	return true


func lanes() -> Array:
	if _map_lanes.is_empty():
		# Outside the playable rectangle, roads continue into the hills.
		# Clip their end segments for the tactical map.
		_map_lanes=ROUTES.duplicate(true)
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
	var lane=ROUTES[0]
	for i in range(1,lane.size()):
		if z>=lane[i].y:
			return lerpf(lane[i-1].x,lane[i].x,(z-lane[i-1].y)/(lane[i].y-lane[i-1].y))
	return lane.back().x

func setup():
	rng.seed=450114
	_distances=load("res://eastern/lanes.res")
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
	dusk(false)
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
			if node.multimesh.mesh==biome.meshes[26]:
				node.visibility_range_end=268.
				node.visibility_range_end_margin=22.
				node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif node.multimesh.mesh==biome.meshes[2]:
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

func terrain():
	var landscape=load("res://eastern/terrain.scn").instantiate()
	var surface=ShaderMaterial.new()
	surface.shader=preload("res://eastern/roads.gdshader")
	surface.set_shader_parameter("grain",grain)
	surface.set_shader_parameter("route",ImageTexture.create_from_image(_distances))
	surface.set_shader_parameter("route_size",Vector2(ROAD_SIZE)/ROAD_SCALE)
	for tile in landscape.get_children():
		tile.material_override=surface
	add_child(landscape)


const SNOW=Color(.64,.731,.79)
const TIMBER=Color(.109,.062,.036)
const OAK=Color(.264,.151,.069)
const IRON=Color(.052,.060,.058)
const RUST=Color(.18,.068,.038)
const WALL=Color(.395,.302,.189)
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK

# Compile each landmark into a single opaque mesh. Decorative extras and the
# collision footprints are placed together so all navigation queries agree.
func _mesh(id:int):
	biome.finish(id)
	var surface=biome.opaque
	if id in [21,22,24,25,27,28]:
		surface=ShaderMaterial.new()
		surface.shader=preload("res://eastern/masonry.gdshader")
		surface.set_shader_parameter("grain",grain)
	biome.meshes[id].surface_set_material(0,surface)

func _drum(o:Vector3,f:float,g:float,base:float,top:float,tone:Color,sides:=16):
	biome.limb(o+UP*base,o+UP*top,f,g,tone,sides)
	for k in sides:
		var a=X.rotated(UP,k*TAU/sides)*g
		var b=X.rotated(UP,(k+1)*TAU/sides)*g
		biome.tri(o+a+UP*top,o+b+UP*top,o+UP*top,SNOW)

func _mill():
	var o=Vector3.ZERO
	_drum(o,5.1,4.76,-1.1,2.,RUST)
	_drum(o,4.8,2.66,1.99,14.5,WALL)
	_drum(o,3.16,3.16,14.46,15.5,TIMBER)
	_drum(o,3.56,.29,15.49,18.75,SNOW)
	for k in 16:
		var side=X.rotated(UP,k*TAU/16.)
		var next=X.rotated(UP,(k+1)*TAU/16.)
		biome.limb(side*4.85+UP*2.,side*2.7+UP*14.5,.074,.048,TIMBER,4)
		biome.limb(side*3.58+UP*15.5,side*.28+UP*18.75,.078,.058,IRON,4)
		for y in [5.3,6.4]:
			biome.limb(side*5.34+UP*y,next*5.34+UP*y,.093,.093,TIMBER,4)
		biome.limb(side*5.34+UP*5.3,side*5.34+UP*6.4,.07,.07,TIMBER,4)
		biome.limb(side*4.61+UP*3.,side*5.34+UP*5.3,.12,.12,TIMBER,4)
	_beam(Vector3(0,1.4,4.92),Vector3(1.86,3.,.36),TIMBER)
	for s in [-1.,1.]:
		_beam(Vector3(3.66*s,9.,0),Vector3(.28,1.66,.92),IRON)
		_beam(Vector3(0,9.,3.66*s),Vector3(.92,1.66,.28),IRON)
	var hub=Vector3(0.,14.62,6.04)
	biome.limb(hub-6.*Z,hub+Z*.61,.46,.46,IRON,10)
	var blades=biome.verts.size()
	for k in 4:
		var d=UP.rotated(Z,.61+k*PI*.5)
		var side=d.rotated(Z,PI*.5)
		biome.limb(hub,hub+d*12.6,.24,.149,TIMBER,6)
		for offset in [.69,1.54,2.39]:
			var root=hub+side*offset
			biome.limb(root+d*3.3,root+d*12.6,.061,.046,TIMBER,4)
		for j in 19:
			var a=hub+d*(3.34+j*.514)
			biome.limb(a-side*.36,a+side*2.54,.063,.06,OAK,4)
		var corner=hub-Z*.07+d*3.35
		biome.quad(corner,corner+d*9.19,corner+d*9.19+side*1.5,corner+side*1.5,Color(.49,.385,.238))
	_mesh(21)
	biome.meshes[21].surface_get_material(0).set_shader_parameter("sails_from",blades)
	biome.meshes[21].custom_aabb=AABB(Vector3(-13.,-1.2,-5.6),Vector3(26.,29.3,12.5))
	var q=Vector2(-227,196)
	if not _reserve(q,Vector2(10,10),16.):return
	structures.register(blocks.back(),"mill")
	biome.place(21,pos(q.x,q.y),.64)

func _tower():
	var o=Vector3.ZERO
	_drum(o,4.5,4.4,-.88,1.3,IRON)
	_drum(o,3.61,2.99,1.29,17.9,RUST)
	for k in 8:
		var side=X.rotated(UP,k*TAU/8.)
		biome.limb(side*3.72,side*3.13+UP*17.9,.31,.23,Color(.24,.115,.063),6)
		for y in [5.,11.]:
			var off=side.rotated(UP,PI*.125)*(3.61-y*.032)
			var u=off.normalized().rotated(UP,PI*.5)*.57
			var a=off+UP*y
			biome.quad(a-u,a+u,a+u+UP*2.57,a-u+UP*2.57,IRON)
	_drum(o,3.32,6.1,17.88,20.4,IRON)
	_drum(o,6.11,6.11,20.36,26.15,Color(.133,.154,.144))
	for y in [20.54,22.41,24.31,26.04]:
		_drum(o,6.29,6.29,y,y+.14,IRON)
	for j in 32:
		var dir=X.rotated(UP,j*TAU/32.)
		biome.limb(dir*6.08+UP*20.39,dir*6.08+UP*26.2,.092,.092,IRON,4)
	_drum(o,6.54,.61,26.24,29.65,SNOW)
	_drum(o,.68,.64,29.62,30.85,IRON)
	_drum(o,1.01,.04,30.84,31.57,SNOW)
	_beam(Vector3(0,1.8,3.45),Vector3(2.14,3.79,.38),TIMBER)
	_mesh(22)
	var q=Vector2(-161,-463)
	if not _reserve(q,Vector2(8,8),28.):return
	structures.register(blocks.back(),"watertower")
	biome.place(22,pos(q.x,q.y))

func _bridge():
	# The side trusses are solid. The road and the frozen backwater use the
	# continuous terrain mesh, including at the two ends of the decking.
	for s in [-1.,1.]:
		var edge=X*s*9.86
		_beam(edge,Vector3(.67,.77,48.8),IRON)
		_beam(edge+UP*.41,Vector3(.68,.083,48.9),SNOW)
		for k in 9:
			var a=edge+Z*(k*6.-24.)
			var height=1.2+6.98*sin(k*PI/8.)
			var b=a+UP*height
			biome.limb(a,b,.24,.24,IRON,4)
			if k==0 or k==8:
				_beam(a+UP*.32,Vector3(1.04,2.56,1.04),Color(.24,.229,.211))
				_beam(a+UP*1.68,Vector3(1.13,.19,1.13),SNOW)
			if k==8:continue
			var c=a+Z*6.
			var d=c+UP*(1.2+6.98*sin((k+1)*PI/8.))
			biome.limb(b,d,.377,.377,IRON,4)
			biome.limb(b+UP*.3,d+UP*.3,.127,.127,SNOW,4)
			biome.limb(b,c,.117,.117,IRON,4)
			biome.limb(a,d,.117,.117,IRON,4)
			biome.limb(a+UP*1.32,c+UP*1.32,.081,.081,IRON,5)
		block(38.+s*9.86,-27.,.94,48.8,6.5)
	for k in range(-2,3):
		var a=Z*k*6.+UP*(1.2+6.98*cos(k*PI/8.))
		biome.limb(a-X*10.,a+X*10.,.235,.235,IRON,4)
		if k<2:
			var b=Z*(k+1)*6.+UP*(1.2+6.98*cos((k+1)*PI/8.))
			biome.limb(a-X*9.8,b+X*9.8,.096,.096,IRON,4)
			biome.limb(a+X*9.8,b-X*9.8,.096,.096,IRON,4)
	_mesh(23)
	biome.place(23,pos(38.,-27.))


func _rolling_stock():
	# Two colourways of the same wooden freight van share one mesh per colour.
	for id in [24,25]:
		var paint=RUST if id==24 else Color(.086,.121,.103)
		_beam(UP*1.02,Vector3(2.83,.29,10.76),IRON)
		_beam(UP*2.49,Vector3(2.72,2.692,10.19),paint)
		for s in [-1.,1.]:
			for k in 9:
				var p=X*1.378*s+Z*(k-4)*1.246
				_beam(p+UP*2.49,Vector3(.124,2.72,.098),IRON)
			for k in 12:
				_beam(Vector3(1.371*s,1.29+k*.218,0),Vector3(.047,.025,10.18),paint*.61)
			_beam(Vector3(1.442*s,2.46,0),Vector3(.109,2.576,2.73),paint*.69)
			_beam(Vector3(1.38*s,3.85,0),Vector3(.13,.115,10.45),IRON)
			for end in [-1.,1.]:
				var lower=Vector3(1.44*s,1.17,4.99*end)
				biome.limb(lower,lower+UP*2.63-Z*end*2.51,.066,.066,IRON,4)
				_beam(X*1.522*s+Z*end*1.33+UP*2.48,Vector3(.076,2.645,.084),IRON)
				var hub=Vector3(.72*s,.566,3.31*end)
				biome.limb(hub-X*.11,hub+X*.11,.445,.445,IRON,12)
				for i in 6:
					var arm=Z.rotated(X,i*PI/6.)*.419
					biome.limb(hub-arm,hub+arm,.038,.038,IRON,4)
				_beam(hub+X*s*.34+UP*.109,Vector3(.53,.359,.488),IRON)
				_beam(Vector3(s*1.,.98,end*5.43),Vector3(.37,.32,.259),IRON)
			biome.quad(Z*5.32+X*s*1.51+UP*3.91,-Z*5.32+X*s*1.51+UP*3.91,-Z*5.32+UP*4.24,Z*5.32+UP*4.24,SNOW)
			biome.tri(Z*s*5.11+UP*4.23,Z*s*5.11-X*1.48+UP*3.81,Z*s*5.11+X*1.48+UP*3.81,paint)
		_mesh(id)
	for row in [[272,186,24],[272,197,24],[272,208,25],[272,219,24],[272,136,25],
			[-138,-444,24],[-138,-455,25],[-138,-466,24],[-138,-477,24]]:
		var q=Vector2(row[0],row[1])
		if _reserve(q,Vector2(2.9,10.68),4.,.16):
			structures.register(blocks.back(),"freight")
			biome.place(row[2],pos(q.x,q.y))

func _railway():
	_beam(Vector3.ZERO,Vector3(2.67,.123,.239),TIMBER)
	for s in [-1.,1.]:
		_beam(X*.725*s+UP*.082,Vector3(.099,.102,.871),IRON)
	_mesh(26)
	var z=-668.
	while z<668.:
		var x=_rail_x(z)
		var slope=_rail_x(z+.5)-_rail_x(z-.5)
		biome.place(26,pos(x,z),atan(slope))
		z+=.855/sqrt(1.+slope*slope)
	_rolling_stock()

func _station():
	# Brick loading hall with a raised gable, multi-pane windows, platform,
	# snow guards, masonry piers and a pair of industrial chimney stacks.
	_beam(UP*3.61,Vector3(14.2,9.28,32.),Color(.218,.084,.049))
	_beam(UP*.41,Vector3(14.45,1.83,32.4),Color(.196,.171,.139))
	for side in [-1.,1.]:
		var edge=X*side*7.24
		for k in 7:
			_beam(edge+UP*3.77+Z*(k-3)*5.23,Vector3(.54,9.46,.51),Color(.296,.14,.077))
		for k in 6:
			var centre=edge+Z*(k-2.5)*5.23
			var door=k==2 or k==3
			_beam(centre+UP*4.06,Vector3(.271,6.45 if door else 3.81,3.61),IRON)
			_beam(centre+UP*7.36,Vector3(.79,.264,4.11),WALL)
			if door:
				for s in [-1.,1.]:
					var bar=centre+X*.294*side+Z*s*1.77
					biome.limb(bar+UP,bar+UP*6.12-Z*s*3.54,.124,.124,TIMBER,4)
			else:
				for j in 3:
					_beam(centre+UP*4.08+Z*(j-1)*.91,Vector3(.34,3.88,.077),WALL)
					_beam(centre+UP*(3.17+j*.93),Vector3(.34,.079,3.69),WALL)
				_beam(centre+UP*2.11,Vector3(.76,.209,3.84),SNOW)
		var e=Z*16.54
		biome.quad(edge*1.08+e+UP*8.3,edge*1.08-e+UP*8.3,-e+UP*11.74,e+UP*11.74,SNOW)
		var end=Z*side*16.
		biome.tri(end+X*7.18+UP*8.2,end-X*7.18+UP*8.2,end+UP*11.73,RUST)
		biome.limb(end+UP*11.74,end+UP*8.24+edge*1.08,.182,.182,TIMBER,4)
		biome.limb(end+UP*11.74,end+UP*8.24-edge*1.08,.182,.182,TIMBER,4)
		_beam(end+UP*3.39,Vector3(4.83,6.73,.28),TIMBER)
		for k in 5:
			_beam(end+UP*3.39+X*(k-2)*1.17,Vector3(.133,6.81,.383),IRON)
		_beam(end+UP*6.88,Vector3(5.26,.19,1.49),SNOW)
	_mesh(27)
	for q in [Vector2(293,201),Vector2(293,110),Vector2(-164,-508)]:
		if _reserve(q,Vector2(14.7,32.4),10.):
			structures.register(blocks.back(),"factory")
			biome.place(27,pos(q.x,q.y))
			houses.append(Vector4(q.x,q.y,14.7,32.4))
	for k in 2:
		var o=X*k*8.
		var top=38.-k*6.3
		_drum(o,2.37,1.18,-2.,top,RUST)
		for j in 7:
			var y=top*(j+1)*.125
			var r=2.5-1.18*y/top
			_drum(o,r,r,y,y+.24,IRON)
		_drum(o,1.53,1.51,top-1.25,top+.13,IRON)
	_mesh(28)
	if _reserve(Vector2(317,213),Vector2(13,5),34.):
		structures.register(blocks.back(),"stack",null,[],Vector2(313,213))
		biome.place(28,pos(313,213))


func architecture():
	_prefabs()
	village=preload("res://village.gd").new()
	add_child(village)
	_mill()
	_tower()
	_bridge()
	_railway()
	_station()
	WINTER_DISTRICTS.new().build(self,1)
	for row in [
		# Birch farm and the assembly area.
		[-55,513,0,0],[-74,517,1,0],[68,498,0,3],[73,514,1,3],
		[-42,423,0,1],[-59,422,1,1],[28,390,3,2],[57,392,0,2],
		# An open courtyard around the mill.
		[-273,213,0,2],[-256,203,1,2],[-254,285,0,0],[-220,292,1,2],
		[-158,290,0,0],[-137,296,0,0],[-147,216,1,1],[-133,220,0,1],[-131,205,0,1],
		[-312,226,0,1],[-323,204,1,0],[-270,95,1,2],[-250,92,0,2],
		# South freight depot.
		[224,110,1,2],[244,110,0,2],[248,93,0,2],[255,215,0,1],
		[251,243,1,1],[252,261,0,1],[321,231,1,0],[317,191,3,2],[334,190,0,2],
		[171,239,1,1],[172,255,0,1],[191,283,0,1],[170,320,0,2],
		# Hamlet on the north bank.
		[-62,-132,1,2],[-44,-133,0,2],[-29,-133,0,2],[-14,-133,3,2],
		[1,-139,0,1],[-77,-73,1,0],[-58,-73,3,0],[-37,-72,0,0],
		[-17,-73,0,0],[-4,-73,0,0],[80,-73,0,2],[98,-73,1,2],
		[128,-83,0,2],[120,-132,1,3],[98,-145,0,3],[4,-169,0,1],
		[35,-199,1,3],[18,-219,0,1],[-42,-170,1,0],[-73,-207,0,1],
		# Northern station.
		[-190,-510,0,3],[-191,-528,1,3],[-151,-539,0,2],[-104,-515,1,1],
		[-102,-538,0,1],[-51,-505,0,1],[-51,-522,1,1],[-24,-505,0,3],
		[-27,-452,0,0],[-10,-449,1,0],[-45,-385,3,1],[-49,-369,0,1],
		# Outlying farms.
		[-232,-240,1,1],[-211,-238,0,1],[107,-286,0,1],[94,-272,1,1],
		[176,-283,1,2],[197,-286,0,2],[-365,84,0,1],[-367,67,1,1],
		[379,-130,1,1],[373,-150,0,1],[-89,169,0,2],[-73,168,1,2],
		[83,277,1,2],[101,277,0,2],[-199,372,1,1],[-195,391,0,1]
	]:
		if absf(row[0]-_rail_x(row[1]))>14.:_place_house(row[0],row[1],row[2],row[3])
	for k in 5:
		_prop(11,-273.+k*5.,281.)
		_prop(14,280.,187.+k*4.,0)
		_prop(14,265.,186.+k*5.,1)
		_prop(13,254.+k*5.,126.)
		_prop(17,-61.+k*6.65,-122.)
		_prop(14,-148.,-489.-k*4.,1)
		_prop(13,-124.,-503.-k*4.)
	for s in [-1.,1.]:
		for k in 4:_prop(12,s*(36+k*10),542.)
		_prop(14,s*39,519)
		_prop(16,s*29,415)
	for row in [[20,460,"MOST"],[-132,312,"MLYN"],[235,284,"STACJA"],[53,19,"MOST"],[-52,-332,"STACJA"]]:
		var q=Vector2(row[0],row[1])
		if _reserve(q,Vector2(3.4,.4),0.):signpost(q.x,q.y,row[2])

func _marsh(q:Vector2)->bool:
	return absf(q.y-river_z(q.x))<23. or absf(q.x-_rail_x(q.y))<4.6

func tree(x,z,faraway=false,forced=-1):
	if _marsh(Vector2(x,z)):return
	if x>-230. and x< -195. and z>221. and z<279.:return
	if x>233. and x<279. and z>105. and z<231.:return
	if x> -172. and x< -97. and z< -406. and z> -516.:return
	super.tree(x,z,faraway,forced)

func _grass(q:Vector2):
	if not _marsh(q):super._grass(q)

func forest():
	for j in 7700:
		var x=rng.randf_range(-850.,850.)
		var z=rng.randf_range(-925.,925.)
		if absf(x)>491. or absf(z)>631.:tree(x,z,true)
	for grove in [
		[-403,490,88,92],[-250,522,85,75],[179,543,81,70],[418,377,67,100],
		[-441,206,77,114],[-417,-180,85,116],[-390,-439,125,98],[422,-162,77,90],
		[322,-387,121,123],[431,142,65,83],[176,-544,128,59],[-193,-587,122,59],
		[-77,356,33,43],[-335,342,77,75],[99,378,44,35],[85,169,31,42],[-229,92,51,34],
		[-269,-143,34,58],[186,-166,31,44],[-82,-217,59,29],[37,-328,37,55],
		[80,-470,61,77],[-239,-375,56,57],[-363,21,45,75],[-4,591,88,34]
	]:
		for j in (107 if absf(grove[0])>285 else 59):
			var x=grove[0]+rng.randfn(0.,grove[2]*.62)
			var z=grove[1]+rng.randfn(0.,grove[3]*.62)
			tree(x,z,absf(x)>491. or absf(z)>631.)
	for k in 295:tree(rng.randf_range(-485.,485.),rng.randf_range(-620.,620.))
	# Riparian tree lines and long breakwinds mark the limits of the open fields.
	for side in [-1.,1.]:
		for k in 90:
			var x=-501.+k*11.23
			if rng.randf()<.36:continue
			tree(x,river_z(x)+side*rng.randf_range(24.,38.),false,3 if k%2 else 4)
	for lane in ROUTES:
		for i in range(1,lane.size()):
			var a:Vector2=lane[i-1]
			var b:Vector2=lane[i]
			var offset=(b-a).orthogonal().normalized()
			for j in int(a.distance_to(b)/23.):
				var q=a.lerp(b,rng.randf())+offset*rng.randf_range(15.,24.)*(1 if j%2 else -1)
				tree(q.x,q.y,false,3 if j%2 else 4)

func scatter():
	for k in 6000:_grass(Vector2(rng.randf_range(-490.,490.),rng.randf_range(-635.,635.)))
	for lane in ROUTES:
		for i in range(1,lane.size()):
			var a:Vector2=lane[i-1]
			var b:Vector2=lane[i]
			var side=(b-a).orthogonal().normalized()
			for j in int(a.distance_to(b)*.76):
				_grass(a.lerp(b,rng.randf())+side*rng.randf_range(4.9,11.4)*(1 if j%2 else -1))
	for row in [[-78,495],[86,467],[-147,305],[-243,249],[-281,198],[-127,178],
			[185,224],[243,272],[327,84],[-88,-136],[79,-134],[1,-181],
			[-109,-539],[-26,-512],[-188,-477],[-72,355],[130,254]]:
		for i in 15:
			var q=Vector2(row[0],row[1]+i*3.)
			if _near_lot(q) or _central(q,4.) or not _lane_free(q,12.8):continue
			fences.add_span(pos(q.x,q.y),pos(q.x,q.y+3.))
	var prev
	for j in 45:
		var z=614.-j*28.
		var q=Vector2(_rail_x(z)+6.,z)
		if _near_lot(q) or _central(q,4.) or not _lane_free(q,11.) or absf(river_z(q.x)-z)<21.:
			prev=null
			continue
		var p=pos(q.x,q.y)
		biome.place(7,p)
		if prev!=null:biome.cable(prev,p)
		prev=p

