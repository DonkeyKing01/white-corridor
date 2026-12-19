extends RefCounted
## Bespoke winter districts. This builder is temporary. Each type of landmark
## uses one opaque surface shared across every instance in a district.
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const SNOW=Color(.655,.737,.811)
const OAK=Color(.237,.129,.067)
const TIMBER=Color(.097,.051,.029)
const IRON=Color(.041,.048,.051)
const GLASS=Color(.067,.098,.128)
const BRICK=Color(.213,.077,.043)
const STONE=Color(.273,.263,.245)
const CREAM=Color(.52,.411,.273)
const COPPER=Color(.062,.139,.126)
var field
var mesh
var surface:ShaderMaterial

func build(world,district:int):
	field=world
	mesh=field.biome
	surface=ShaderMaterial.new()
	surface.shader=preload("res://eastern/masonry.gdshader")
	surface.set_shader_parameter("grain",world.grain)
	match district:
		0:_market()
		1:_harvest()
		2:_sawmill()
		3:_quarry()

func _box(at:Vector3,size:Vector3,tone:Color):
	field._beam(at,size,tone)

func _finish(id:int):
	mesh.finish(id)
	mesh.meshes[id].surface_set_material(0,surface)

func _place(id:int,x:float,z:float,w:float,d:float,top:float,turn:int=0):
	var p=Vector2(x,z)
	var footprint=Vector2(d,w) if turn%2 else Vector2(w,d)
	if not field._reserve(p,footprint,top):return
	field.structures.register(field.blocks.back(),{30:"mill",32:"watertower",33:"depot",35:"factory",36:"stack",39:"shed",40:"shed",42:"lookout"}.get(id,"house"))
	mesh.place(id,field.pos(x,z),turn*PI*.5)
	field.houses.append(Vector4(x,z,footprint.x,footprint.y))

func _houses(rows:Array):
	for h in rows:field._place_house(h[0],h[1],h[2],h[3])

func _gable(eave:float,peak:float,width:float,depth:float,cladding:Color):
	for s in [-1.,1.]:
		var edge=Z*s*(depth+.39)+U*eave
		var run=X*(width+.42)
		mesh.quad(edge-run,edge+run,U*peak+run,U*peak-run,SNOW)
		_box(edge-U*.104,Vector3(width*2.+.91,.24,.23),TIMBER)
		var end=X*s*width
		mesh.tri(end-edge+U*(eave*2.),end+edge,end+U*peak,cladding)
		for t in [-1.,1.]:
			mesh.limb(end+X*s*.32+U*peak,end+X*s*.32+Z*t*(depth+.39)+U*eave,.121,.13,TIMBER,4)

func _cap(origin:Vector3,width:float,height:float,tone:Color):
	for i in 4:
		var a=Vector3(width,0,width).rotated(U,i*PI*.5)
		var b=a.rotated(U,PI*.5)
		mesh.tri(origin+a,origin+b,origin+U*height,tone)
		mesh.limb(origin+a,origin+U*height,.104,.066,SNOW,4)

func _clock_tower():
	_box(U*6.,Vector3(9.,17.,9.),BRICK)
	_box(U*.4,Vector3(9.4,3.7,9.4),STONE)
	for y in [2.2,7.81,14.47]:
		_box(U*y,Vector3(9.72,.39,9.72),CREAM)
		_box(U*(y+.24),Vector3(9.78,.11,9.78),SNOW)
	for k in 4:
		var normal=Z.rotated(U,k*PI*.5)
		var right=normal.cross(U)
		var wall=normal*4.56
		var center=wall+U*11.22
		_box(wall+right*4.26+U*6.8,Vector3(.77,15.2,.77),STONE)
		_box(wall+U*2.36,Vector3(2.36,4.85,2.36),TIMBER)
		for t in [-1.,1.]:
			_box(wall+right*t*1.39+U*2.42,Vector3(.41,4.97,.41),STONE)
			_box(wall+right*t*2.76+U*5.21,Vector3(.85,2.34,.85),GLASS)
			mesh.limb(wall+right*t*1.73+U*5.,wall+U*6.31,.19,.19,CREAM,4)
			mesh.limb(wall+right*t*1.73+U*5.21,wall+U*6.5,.13,.13,SNOW,4)
		_box(wall+U*5.07,Vector3(3.37,.24,3.37),OAK)
		_box(wall+U*5.25,Vector3(3.48,.14,3.48),SNOW)
		for i in 24:
			var a=U.rotated(normal,i*TAU/24.)
			var b=U.rotated(normal,(i+1)*TAU/24.)
			mesh.tri(center,center+a*2.35,center+b*2.35,CREAM)
			mesh.limb(center+a*2.36,center+b*2.36,.111,.111,COPPER,4)
			if i%2==0:
				mesh.limb(center+a*1.87+normal*.06,center+a*2.18+normal*.06,.071,.071,IRON,4)
		for a in [U.rotated(normal,.93)*1.41,U.rotated(normal,-1.34)*1.94]:
			mesh.limb(center+normal*.14,center+normal*.14+a,.129,.081,IRON,4)
		_box(normal*2.67+right*2.67+U*16.67,Vector3(.66,4.57,.66),TIMBER)
	_box(U*18.96,Vector3(7.1,.47,7.1),COPPER)
	mesh.limb(U*15.52,U*18.64,1.52,.51,OAK,12)
	_cap(U*19.19,3.9,7.7,COPPER)
	mesh.limb(U*26.57,U*29.18,.124,.069,IRON)
	mesh.limb(U*28.43-X*.99,U*28.43+X*.99,.098,.098,OAK)
	_finish(30)

func _shop(id:int,tone:Color,trim:Color):
	_box(U*2.99,Vector3(14.,9.,9.),tone)
	_box(U*.13,Vector3(14.24,2.64,9.28),BRICK)
	_gable(7.5,10.6,7.,4.5,BRICK)
	_box(Vector3(-4.3,9.,1.2),Vector3(.98,4.81,.94),BRICK)
	_box(Vector3(-4.3,11.43,1.2),Vector3(1.21,.23,1.21),SNOW)
	for s in [-1.,1.]:
		var edge=Z*4.52*s
		for i in 5:
			var base=edge+X*(i-2)*2.73
			var door=i==2
			_box(base+U*(1.39 if door else 1.96),Vector3(1.91,3.39 if door else 2.21,.15),TIMBER if door else GLASS)
			_box(base+U*5.52,Vector3(1.3,2.14,.123),GLASS)
			_box(base+U*5.52,Vector3(.084,2.25,.23),TIMBER)
			_box(base+U*5.52,Vector3(1.44,.103,.23),TIMBER)
			_box(base+U*4.38,Vector3(1.55,.11,.51),SNOW)
			for j in [-1.,1.]:
				_box(base+X*j*.89+U*5.52,Vector3(.417,2.15,.19),trim)
		_box(edge+U*3.54,Vector3(14.23,.52,.46),trim)
		_box(edge+U*3.88,Vector3(14.43,.17,.88),SNOW)
	_finish(id)

func _booth():
	for side in [-1.,1.]:
		for end in [-1.,1.]:
			_box(Vector3(side*3.05,1.25,end*1.51),Vector3(.23,3.37,.23),TIMBER)
		_box(Vector3(0,.48,side*1.3),Vector3(6.03,1.46,.39),OAK)
		_box(Vector3(0,1.24,side*1.3),Vector3(6.29,.13,.73),SNOW)
		_box(Vector3(side*3.04,.39,0),Vector3(.24,1.52,2.64),TIMBER)
		mesh.tri(Vector3(side*3.05,2.79,-1.67),Vector3(side*3.05,2.79,1.67),Vector3(side*3.05,3.85,0),TIMBER)
		var eave=Vector3(0,2.81,side*1.84)
		var edge=X*3.45
		mesh.quad(eave-edge,eave+edge,U*3.85+edge,U*3.85-edge,SNOW)
		for k in 13:
			_box(eave+X*(k-6)*.53-U*.18,Vector3(.53,.42,.14),BRICK if k%2 else CREAM)
	for i in 4:
		_box(Vector3((i-1.5)*1.42,.51,0),Vector3(1.28,1.63,1.76),TIMBER)
	_finish(40)

func _market():
	_clock_tower()
	_shop(31,CREAM,COPPER)
	_shop(41,Color(.284,.174,.11),TIMBER)
	_booth()
	field._clear_lot(Rect2(-53,266,70,86))
	field._clear_lot(Rect2(27,276,68,68))
	_place(30,-17,322,9.6,9.6,14.6)
	for lot in [[-31,286,0,31],[-6,286,0,41],[42,323,1,31],[42,297,1,41],
			[68,288,0,31],[-78,296,3,31],[-78,321,3,41]]:
		_place(lot[3],lot[0],lot[1],14.3,9.4,8.1,lot[2])
	for q in [Vector2(-38,333),Vector2(-28,333),Vector2(-4,335),Vector2(63,335),Vector2(73,335)]:
		_place(40,q.x,q.y,6.3,3.25,2.9)
	_houses([
		[-80,381,1,2],[-61,381,0,2],[-43,377,0,2],[-28,377,1,2],[-19,391,0,1],
		[61,384,0,3],[74,399,0,0],[92,402,1,0],[91,288,3,2],[107,291,0,1],
		[132,289,0,1],[-99,316,1,0],[-116,314,0,0],[-129,316,0,0],[-99,296,0,1],
		[-163,53,0,1],[-162,25,1,1],[-185,-47,3,0],[-203,-62,0,2],
		[232,-153,1,0],[249,-150,0,0],[253,-84,0,0],[236,-86,1,0],
		[-278,-177,1,0],[-263,-177,0,0],[-245,-177,3,0]
	])
	for k in 3:
		field._prop(14,-36,314+k*4)
		field._prop(13,65+k*6,319)
		field._prop(17,-105+k*6.7,337)
		field._prop(17,111+k*6.7,310)

# Grain stores at both ends of the valley give the reverse-start scenario
# its own skyline. Steel rings, red timber cladding and a capped lift house.
func _silo():
	mesh.limb(-U*1.6,U*1.8,4.73,4.72,STONE,20)
	mesh.limb(U*1.8,U*16.6,4.31,4.31,BRICK,20)
	for i in 20:
		var v=X.rotated(U,TAU*i/20.)
		mesh.limb(v*4.31+U*1.75,v*4.31+U*16.63,.082,.082,OAK,4)
	for k in 9:
		var y=1.85+k*1.8
		mesh.limb(U*y,U*(y+.135),4.4,4.4,IRON,20)
	mesh.limb(U*16.58,U*20.,4.59,.49,SNOW,20)
	_box(U*19.98,Vector3(1.84,2.28,1.84),COPPER)
	_cap(U*21.12,1.1,.63,SNOW)
	_box(Vector3(0,2.2,4.32),Vector3(1.83,4.67,.47),TIMBER)
	for side in [-1.,1.]:
		var p=Vector3(side*.47,0,-4.51)
		mesh.limb(p,p+U*17.75,.075,.075,IRON,4)
		for k in 5:
			var post=Vector3(.47*side,3.21+k*3.29,-4.51)
			mesh.limb(post,post+Z*.44,.096,.096,IRON)
	for k in 41:_box(Vector3(0,.34+k*.41,-4.5),Vector3(.98,.061,.073),IRON)
	for k in 3:
		var p=Vector3(0,6.04+k*3.7,4.32)
		_box(p,Vector3(.89,1.36,.19),GLASS)
		_box(p-U*.68,Vector3(1.13,.15,.45),SNOW)
	_box(Vector3(0,4.72,4.33),Vector3(2.29,.23,1.08),SNOW)
	_finish(32)

func _haystack():
	mesh.limb(-U*.57,U*1.97,2.23,2.61,OAK,14)
	mesh.limb(U*1.97,U*4.89,2.61,.27,CREAM,14)
	mesh.limb(U*2.67,U*4.94,2.14,.29,SNOW,14)
	mesh.limb(U*4.91,U*5.47,.119,.106,TIMBER,6)
	for k in 14:
		var v=X.rotated(U,k*TAU/14.)
		mesh.limb(v*2.64+U*1.97,v*.31+U*4.9,.047,.03,TIMBER,4)
		mesh.limb(v*2.65+U*1.97,v*2.22-U*.57,.044,.039,TIMBER,4)
	_finish(42)

func _granary():
	_box(U*2.74,Vector3(18.,8.17,12.),BRICK)
	_box(U*.35,Vector3(18.31,3.11,12.38),STONE)
	_gable(6.82,11.89,9.,6.,BRICK)
	for side in [-1.,1.]:
		for i in range(-8,9):
			_box(Vector3(i*1.08,4.32,side*6.),Vector3(.096,4.83,.16),OAK)
		for i in [-1.,1.]:
			var p=Vector3(i*5.33,3.7,side*6.14)
			_box(p,Vector3(3.18,3.64,.22),TIMBER)
			mesh.limb(p+Vector3(-1.59,-1.82,side*.13),p+Vector3(1.59,1.82,side*.13),.154,.154,OAK,4)
			_box(p+U*1.92,Vector3(3.64,.146,.64),SNOW)
		var door=X*side*9.1+U*2.77
		_box(door,Vector3(.27,5.8,6.02),TIMBER)
		for t in [-1.,1.]:
			var bar=door+X*side*.168
			mesh.limb(bar-Z*2.87+U*2.83*t,bar+Z*2.87-U*2.83*t,.157,.157,OAK,4)
		_box(door+U*3.14,Vector3(1.13,.212,6.74),SNOW)
		_box(door+U*5.61,Vector3(.21,1.79,1.62),IRON)
	_finish(33)

func _harvest():
	_silo()
	_granary()
	_haystack()
	field._clear_lot(Rect2(-100,274,210,153))
	field._clear_lot(Rect2(-237,-345,125,107))
	field._clear_lot(Rect2(109,-64,65,113))
	for q in [Vector2(21,381),Vector2(35,381),Vector2(-41,-341),Vector2(-26,-341),Vector2(-174,404)]:
		_place(32,q.x,q.y,9.3,9.3,17.)
	for q in [[51,362,0],[-64,311,2],[-206,402,1],[-34,-370,2],[192,-71,1],[317,0,0]]:
		_place(33,q[0],q[1],18.3,12.4,8.4,q[2])
	for q in [Vector2(-48,398),Vector2(-63,397),Vector2(-84,392),Vector2(-39,386),
			Vector2(-77,340),Vector2(-65,340),Vector2(62,303),Vector2(67,290),
			Vector2(-115,131),Vector2(-98,133),Vector2(-85,135),Vector2(-39,-263),
			Vector2(-141,-314),Vector2(-133,-325),Vector2(-110,-336)]:
		_place(42,q.x,q.y,4.94,4.94,3.54)
	for k in 7:
		field._prop(14,21+k*5,361,1)
		field._prop(11,-90.+k*5.,298.)
		field._prop(17,-55.+k*6.8,-317.)
	# Paired striped stakes mark a lane on the ice, with room to cross
	# outside the markers. Their footprints also reach the navigation grid.
	_box(U*1.22,Vector3(.42,3.84,.42),TIMBER)
	for k in 3:_box(U*(1.51+.63*k),Vector3(.45,.32,.45),CREAM)
	_box(U*3.17,Vector3(.57,.153,.57),SNOW)
	_box(U*2.5,Vector3(1.43,.42,.48),BRICK)
	_finish(34)
	for x in [128,154]:
		for z in [-54,-20,17,45]:
			if field._reserve(Vector2(x,z),Vector2(.54,.54),3.1):
				mesh.place(34,field.pos(x,z))
	_houses([
		[122,61,3,2],[92,52,1,2],[114,27,0,0],[161,28,0,0],
		[-220,-191,1,0],[-208,-172,0,1],[-218,-165,3,1],[-211,-329,0,1],
		[101,-109,1,2],[172,-42,0,1],[171,-59,3,1],[353,-37,0,0]
	])
# A long shed with north-facing roof lights. The roof teeth, factory doors
# and window bars are all part of a single mesh.
func _workshop():
	_box(U*2.4,Vector3(18.,9.4,29.),TIMBER)
	_box(-U*.2,Vector3(18.41,4.07,29.36),BRICK)
	for k in 4:
		var a=Z*(k*7.25-14.5)
		var b=a+Z*7.25
		var e=X*9.54
		mesh.quad(a-e+U*11.,a+e+U*11.,b+e+U*7.07,b-e+U*7.07,SNOW)
		_box(a+U*9.05,Vector3(18.,3.91,.27),GLASS)
		for i in range(-4,5):
			_box(a+U*9.03+X*i*2.23,Vector3(.17,4.09,.42),IRON)
		_box(a+U*11.,Vector3(19.03,.22,.59),SNOW)
		for s in [-1.,1.]:
			var end=X*s*9.
			mesh.tri(end+a+U*7.06,end+a+U*11.,end+b+U*7.06,OAK)
			mesh.limb(end+a+U*11.,end+b+U*7.06,.23,.22,TIMBER,4)
			var center=end+(a+b)*.5+U*4.07
			_box(center,Vector3(.25,3.42,5.35),GLASS)
			_box(center,Vector3(.33,.167,5.61),OAK)
			_box(center-U*1.75,Vector3(.74,.135,5.63),SNOW)
			for i in range(-2,3):
				_box(center+Z*i*1.26,Vector3(.33,3.58,.15),OAK)
	for s in [-1.,1.]:
		var end=Z*s*14.56+U*2.43
		_box(end,Vector3(8.82,5.45,.25),OAK)
		for i in range(-4,5):_box(end+X*1.09*i,Vector3(.115,5.47,.31),TIMBER)
		for t in [-1.,1.]:
			mesh.limb(end+Z*.18*s-U*2.57,end+Z*.18*s+X*t*4.39+U*2.67,.179,.179,TIMBER,4)
		_box(end+U*3.14,Vector3(10.05,.24,1.55),SNOW)
	_finish(35)

func _chimney():
	_box(U*.97,Vector3(5.9,5.49,5.9),BRICK)
	mesh.limb(U*3.69,U*34.2,2.28,1.33,BRICK,16)
	for i in 8:
		var y=4.+4.24*i
		var r=2.39-.133*i
		mesh.limb(U*y,U*(y+.24),r,r,IRON,16)
	mesh.limb(U*33.4,U*34.51,1.56,1.61,TIMBER,16)
	mesh.limb(U*34.51,U*34.68,1.61,1.42,SNOW,16)
	_finish(36)

func _hoist():
	# A loading gantry spanning the yard road. Reserve each foot separately
	# so the AI can drive through the full width between the supports.
	var origin:Vector3=field.pos(-32,390)
	for sign_x in [-1.,1.]:
		var end=X*sign_x*16.
		var x=origin.x+end.x
		field._reserve(Vector2(x,origin.z),Vector2(2.,6.7),11.)
		field.houses.append(Vector4(x,origin.z,2.,6.7))
		_box(end,Vector3(2.,2.08,6.7),STONE)
		for sign_z in [-1.,1.]:
			var base=end+Z*sign_z*2.62
			var tip=end-Z*sign_z*1.84+U*10.36
			mesh.limb(base,tip,.171,.155,IRON,4)
			mesh.limb(base,tip+Z*sign_z*3.68,.417,.31,OAK,6)
	for s in [-1.,1.]:
		var line=Z*s*1.89
		_box(line+U*9.51,Vector3(36.,.39,.48),TIMBER)
		_box(line+U*12.36,Vector3(36.,.37,.46),TIMBER)
		for i in 12:
			var p=line+X*(i*3.-18.)+U*9.6
			if i%2==0:p+=U*2.72
			mesh.limb(p,p+X*3.+U*(2.72 if i%2 else -2.72),.153,.141,OAK,4)
	_box(U*12.71,Vector3(36.4,.37,4.6),SNOW)
	_box(Vector3(7.,9.2,0),Vector3(3.6,.87,3.93),IRON)
	for s in [-1.,1.]:
		mesh.limb(Vector3(7.+s*.8,9.2,0),Vector3(7.,7.26,0),.05,.05,IRON)
	mesh.limb(Vector3(7.,7.28,0),Vector3(7.,6.84,0),.32,.16,OAK,8)
	_finish(37)
	mesh.place(37,origin)

func _sawmill():
	_workshop()
	_chimney()
	_hoist()
	field._clear_lot(Rect2(-87,329,189,96))
	field._clear_lot(Rect2(-55,26,104,79))
	field._clear_lot(Rect2(-352,16,105,148))
	for p in [[8,386,0],[-319,125,0],[27,62,1],[65,-210,1],[-48,-299,1]]:
		_place(35,p[0],p[1],18.4,29.4,8.7,p[2])
	for p in [Vector2(29,389),Vector2(-298,128),Vector2(47,-288)]:
		_place(36,p.x,p.y,5.9,5.9,33.8)
	# Parallel log decks flank the crane, leaving cross aisles to the next
	# loading shed. The western yard, north freight area and east hamlet
	# each use a different mix of buildings.
	for q in [Vector2(29,361),Vector2(30,408),Vector2(-86,354),Vector2(-346,102),
			Vector2(-248,120),Vector2(-37,49),Vector2(-37,62),Vector2(-62,-277),Vector2(45,-194)]:
		for i in 6:field._prop(11,q.x+i*5.,q.y)
	for i in 6:
		field._prop(11,-66,374+i*6,1)
		field._prop(14,-242,90+i*5,1)
		field._prop(14,55,252+i*5,0)
		field._prop(13,-53,-225+i*6,0)
	_houses([
		[-73,491,0,0],[-59,489,0,2],[50,472,1,0],[70,472,0,0],
		[-89,399,1,1],[-84,380,0,1],[60,392,1,1],[99,390,0,1],[98,408,0,3],
		[-125,300,3,0],[-142,298,0,0],[-153,283,1,1],[164,266,1,0],[147,266,0,0],
		[-363,48,0,2],[-342,48,1,2],[-317,46,0,2],[-302,28,1,1],
		[-244,34,0,2],[-229,32,0,2],[-214,31,1,2],[-348,142,1,1],
		[-216,164,3,2],[-233,170,1,2],[-315,-37,0,2],[-334,-41,0,2],
		[-41,284,0,3],[-41,264,1,3],[-39,242,0,3],[-37,220,3,3],
		[29,192,1,2],[10,192,0,2],[-9,191,0,2],[109,184,1,0],[128,186,0,0],
		[109,34,1,3],[120,42,0,3],[-31,82,0,2],[-14,82,1,2],
		[-61,-163,1,1],[-82,-166,0,0],[54,-164,0,1],[57,-144,1,1],
		[231,-103,2,1],[254,-106,0,0],[270,-105,0,0],[286,-103,1,0],
		[340,-122,1,1],[342,-101,0,1],[353,-26,0,0],[334,-26,0,0],
		[320,-26,3,0],[299,-12,1,0],[280,-15,0,0],[254,5,0,1],[237,6,1,1],
		[-67,-208,1,1],[-72,-187,0,1],[74,-286,1,0],[91,-286,0,0],
		[-46,-320,0,2],[-66,-322,0,2],[-87,-323,1,2],[-117,-317,0,1],
		[-216,-301,3,0],[-201,-303,1,0],[-105,-424,0,3],[-123,-423,0,3],
		[40,-475,1,0],[59,-476,0,0],[71,-521,1,1],[-66,-529,0,1],[-79,-525,1,1]
	])
	for p in [Vector2(-53,420),Vector2(46,304),Vector2(-262,133),Vector2(325,-14),
			Vector2(-282,-222),Vector2(152,19),Vector2(-96,24),Vector2(30,-280)]:
		field._prop(16,p.x,p.y)

# Five dressed-stone arches over the saddle. At the two shoulders the rising
# roadbed meets solid abutments. Only the piers and abutments touch the ground.
func _arch(center:float,rise:float):
	var run=Z*4.
	var top=U*16.92
	var prev=Vector3(center-13.,15.42-rise,0)
	for i in 18:
		var angle=PI*(i+1)/18.
		var next=Vector3(center-13.*cos(angle),15.42-rise+rise*sin(angle),0)
		mesh.quad(prev-run,next-run,next+run,prev+run,STONE*.72)
		for side in [-1.,1.]:
			var edge=run*side
			var a=prev+edge
			var b=next+edge
			mesh.quad(a,b,b.project(X)+top+edge,a.project(X)+top+edge,STONE)
			var inset=Vector3(0,.73,.18*side)
			var border=Z*.14*side
			var tint=Color(.38,.342,.287)*(.88+.065*(i%4))
			mesh.quad(a+border,b+border,b+inset,a+inset,tint)
		prev=next

func _viaduct():
	var origin:Vector3=field.pos(-24,356)
	for i in range(-2,3):_arch(i*32.,8.35 if abs(i)<2 else 3.41)
	for s in [-1.,1.]:
		for dx in [16.,48.,80.]:
			var axis=X*dx*s
			var x=origin.x+axis.x
			var grade=field.h(x,origin.z)-origin.y
			var size=Vector2(6.8,9.1)
			field._reserve(Vector2(x,origin.z),size,18.31-grade)
			field.houses.append(Vector4(x,origin.z,size.x,size.y))
			_box(axis+U*7.42,Vector3(6.,19.,8.),STONE)
			_box(axis+U*grade,Vector3(6.8,4.24,9.1),STONE*.74)
			_box(axis+U*(grade+2.2),Vector3(6.86,.18,9.17),SNOW)
			for side in [-1.,1.]:
				var pilaster=axis+Z*side*4.
				_box(pilaster+U*7.41,Vector3(2.4,19.,.62),STONE*.82)
				_box(pilaster+U*17.6,Vector3(2.85,1.5,.94),STONE)
				_box(pilaster+U*18.43,Vector3(2.93,.17,1.04),SNOW)
		# Separate step heights keep collision bases below the slope.
		for dx in [92.75,111.5]:
			var axis=X*dx*s
			var x=origin.x+axis.x
			var grade=field.h(x,origin.z)-origin.y
			var width=18.5 if dx<100. else 19.
			field._reserve(Vector2(x,origin.z),Vector2(width,8.4),18.-grade,0.)
			field.houses.append(Vector4(x,origin.z,width,8.4))
			_box(axis+U*7.41,Vector3(19.,19.,8.4),STONE*.89)
		var edge=Z*s*4.03
		_box(edge+U*17.52,Vector3(242.,1.35,.51),STONE*.73)
		_box(edge+U*18.25,Vector3(242.,.17,.69),SNOW)
		_box(edge+U*16.89,Vector3(242.,.4,1.),STONE*1.22)
	_box(U*16.94,Vector3(242.,.32,8.87),SNOW)
	_finish(38)
	mesh.place(38,origin)

func _stone_pile():
	for level in 3:
		for i in range(3-level):
			var p=Vector3((i-1.+level*.5)*3.39,level*1.47+.34,0)
			var height=3.76 if level==0 else 1.43
			if level==0:p.y-=1.16
			var tint=STONE*(.84+.12*((i+level)%3))
			_box(p,Vector3(3.35,height,5.71-level*.3),tint)
			_box(p+U*(height*.5+.07),Vector3(3.41,.143,5.78-level*.3),SNOW)
			for s in [-1.,1.]:
				for j in range(-1,2):
					_box(p+U*(height*.5-.21)+Z*(2.86-level*.15)*s+X*j*.81,Vector3(.101,.436,.075),IRON)
	_finish(39)

func _quarry():
	_viaduct()
	_stone_pile()
	field._clear_lot(Rect2(-151,325,254,84))
	field._clear_lot(Rect2(-72,-12,178,166))
	field._clear_lot(Rect2(246,41,139,133))
	for p in [[-108,394,0],[-91,394,0],[46,315,1],[63,315,1],[-133,144,1],[-141,161,1],
			[10,83,0],[29,83,0],[48,83,0],[62,116,1],[62,137,1],[-23,123,0],[-43,129,0],
			[-45,78,1],[130,155,0],[145,155,0],[160,155,0],[269,77,1],[252,79,1],
			[261,142,0],[276,142,0],[333,72,1],[335,55,1],[322,-182,1],[304,-187,1],
			[-126,-67,0],[-138,-85,0],[-120,-85,0],[68,-271,0],[54,-271,0]]:
		_place(39,p[0],p[1],10.15,5.72,3.75,p[2])
	_houses([
		[-106,419,0,0],[-90,419,3,0],[44,404,1,2],[61,403,0,2],[31,388,0,1],
		[-188,437,0,1],[-205,433,1,1],[-227,323,3,3],[-234,303,0,3],
		[-187,243,1,0],[-163,237,0,0],[-136,260,0,2],[-120,263,3,2],[-77,270,0,3],
		[-57,251,0,0],[-38,251,0,0],[-20,251,1,0],[18,242,0,1],[20,258,1,1],
		[-219,110,1,1],[-219,89,0,1],[-197,91,3,1],[10,129,3,1],[14,147,1,1],
		[157,237,1,1],[180,227,0,1],[184,248,0,1],[251,52,3,1],[237,52,0,1],
		[324,161,0,0],[354,166,1,0],[361,70,0,1],[356,52,3,1],[345,29,0,0],
		[-347,-180,2,1],[-367,-158,0,1],[-365,-140,0,1],[-368,-119,1,1],
		[-342,-78,0,0],[-324,-79,1,0],[-306,-80,0,0],[-264,-169,3,2],
		[-240,-166,1,2],[-211,-171,0,2],[-220,-63,0,2],[-203,-59,1,2],
		[-304,-263,0,0],[-282,-262,1,0],[-261,-257,0,0],[-231,-340,0,2],
		[-139,-183,1,1],[-114,-173,0,1],[-107,-188,0,1],[-95,-306,1,2],[-75,-307,0,2],
		[141,-163,1,0],[159,-161,0,0],[178,-157,0,0],[222,-192,3,1],
		[179,-291,1,2],[160,-293,0,2],[142,-294,0,2],[62,-314,3,3],
		[82,-424,0,2],[98,-424,1,2],[-51,-446,1,3],[-52,-427,0,3],
		[-71,-508,1,0],[-51,-508,0,0],[53,-539,0,0],[74,-536,1,0]
	])
	for p in [Vector2(-23,267),Vector2(45,94),Vector2(-137,-103),Vector2(-342,-60),
			Vector2(176,-199),Vector2(323,54),Vector2(-265,291),Vector2(17,-427)]:
		field._prop(16,p.x,p.y)
	for i in 6:
		field._prop(17,-40+i*6.6,187)
		field._prop(17,-352+i*6.6,-96)
		field._prop(17,320+i*6.6,43)
		field._prop(17,-101,-145+i*6.6,1)
		field._prop(11,155+i*5.,-275)
		field._prop(14,300+i*5.,153,1)
