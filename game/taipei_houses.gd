extends "res://climate_houses.gd"
## Street elevations in local metres. Front is +Z, rotations are applied by the field.
const BRICK=0xb9442d
const PALE=0xffefcf
const JADE=0x377670
const GLASS_BLUE=0x254048
const JADE_TILE=0x37655f
const YELLOW=0xffb323
const COAL=0x262621

func install(models:Dictionary):
	if models.has("office"):return
	var mat=models.farm.surface_get_material(0)
	for key in ["office","station","beimen","red_house","facade","crosswalk","railings","workshop","store","debris","rockfall","scooters","planter","lamps","notice"]:
		models[key]=_mesh(key,mat)

func _office():
	# Long brick wings with pale stone bands, arcaded portico and lantern tower.
	_box(0,9,0,107,18,24,BRICK)
	_box(0,1,0,108,2,25,0xc8b69e,STONE)
	_gable(107,24,18.4,21,BRICK,PLASTER,JADE_TILE,TILE,.4)
	for j in [0,2]:
		_sides(107.,24.,j)
		for y in [2.,5.7,9.6,13.7,17.7,18.42]:
			_box(0,y,.14,107.6,.51,.84,PALE)
		for i in range(-14,15):
			if absi(i)<3:continue
			var x:=3.48*i
			_box(x+1.74,9.8,.16,.34,15.65,.46,PALE)
			for level in 4:
				var y:=3.86+3.96*level
				if level==3:_arch(x,y-1.32,.09,1.83,1.82,GLASS_BLUE,PALE,GLASS)
				else:_panel(x,y,.08,1.86,2.51,GLASS_BLUE,GLASS)
				_panel(x,y,.16,.135,2.55,PALE)
				_panel(x,y+.53,.16,1.86,.14,PALE)
				_box(x,y-1.25,.22,2.2,.18,.44,PALE)
		for s in SIGNS:
			_box(35*s,10,1,10.4,20,2.4,BRICK)
			for floor_id in 4:
				for x in [-3.,0.,3.]:
					_panel(35*s+x,3.7+floor_id*4.,2.23,1.9,2.75,GLASS_BLUE,GLASS)
				_box(35*s,5.6+floor_id*4.,2.34,10.7,.56,.68,PALE)
			_box(35*s,20,1.3,11.2,.83,3.,PALE)
	_frame=Transform3D.IDENTITY
	for s in SIGNS:
		_box(49*s,10,0,10,20,28,BRICK)
		for k in 4:_box(49*s,1.9+k*4.1,0,10.2,.42,28.2,PALE)
		_box(49*s,19.56,0,10.65,.74,28.8,PALE)
		_box(49*s,20.58,0,9.3,1.4,26.,JADE_TILE,TILE)
		for face in [0,2]:
			for i in 4:
				for dx in [-2.7,0.,2.7]:
					_box(49*s+dx,4+i*4,(14.08 if face==0 else -14.08),1.42,2.7,.2,GLASS_BLUE,GLASS)
	_box(0,17.65,5,14,35.3,21,BRICK)
	_box(0,20.5,5,15,1,22,PALE)
	_box(0,34.9,5,15.4,1.1,22.4,PALE)
	for j in 4:
		_sides(14,21,j)
		_frame.origin.z+=5
		for x in [-5.9,-3.,0.,3.,5.9]:
			_box(x,26.85,.22,.48,13.25,.52,PALE)
		for x in [-4.5,-1.5,1.5,4.5]:
			for i in 3:_panel(x,23.+4.05*i,.112,1.36,2.43,GLASS_BLUE,GLASS)
	_frame=Transform3D.IDENTITY
	_box(0,37.6,5,12.7,4.9,17.5,PALE)
	for j in 4:
		_sides(12.7,17.5,j)
		_frame.origin.z+=5.
		for x in [-4.2,-2.1,0.,2.1,4.2]:
			_arch(x,35.98,.12,1.17,2.49,GLASS_BLUE,BRICK,GLASS,.25)
			_panel(x,37.21,.17,.1,2.45,PALE)
	_frame=Transform3D.IDENTITY
	_box(0,40.4,5,14,.95,19,JADE_TILE,TILE)
	_box(0,42.1,5,10.9,2.66,15,JADE_TILE,TILE)
	_box(0,44,5,7.8,1.25,11.2,JADE_TILE,TILE)
	_frustum(0,5,44.4,50,.14,.085,IRON,METAL,8)
	_front(15.5,0.)
	_box(0,6.42,1.,20,12.84,2.4,PALE)
	for x in [-6.,-3.,0.,3.,6.]:
		_arch(x,1.,2.27,2.36,4.42,0x3a2822,0xd1bfa1,STONE,.27)
		_arch(x,7.33,2.27,1.82,2.83,GLASS_BLUE,BRICK,GLASS)
		_frustum(x+1.5,2.72,.92,6.65,.32,.27,PALE,STONE,10)
	for x in [-4.8,-2.4,0.,2.4,4.8]:
		_arch(x,13.9,.11,1.44,3.2,GLASS_BLUE,PALE,GLASS)
	_box(0,6.75,1.72,20.8,.79,3.87,PALE)
	_box(0,12.83,1.72,21.2,.68,3.87,PALE)
	_box(0,11.91,2.49,8.92,1.89,.72,0x4d3225)
	for i in 6:_box(0,.08+i*.156,4.5-i*.45,20,.17,4.2,0xd1c7b4,STONE)

func _station():
	_box(0,9.,0,107,18,38,0xd7c5ac,STONE)
	for j in 4:
		_sides(107,38,j)
		var w=36 if j%2 else 106
		for y in [3.,9.,14.]:
			_panel(0,y,.03,w,3.81,GLASS_BLUE,GLASS)
			_box(0,y+2.2,.51,w+.4,.53,1.16,0xe3d5b8,STONE)
		for i in range(-w/2,w/2+1,5):
			_box(i,8.4,.4,.68,16.8,.94,0xe0cfaf,STONE)
		_box(0,5.83,1.1,w+1.,.5,3.3,0xaea284,METAL)
	_frame=Transform3D.IDENTITY
	for j in 8:
		_box(0,18.32+j*.68,0,115.-j*2.1,.74,46.-j*2.,0xb34a29,TILE)
	_box(0,23.7,0,92,1.,24,0x793629,TILE)
	_box(0,16.84,19.72,31.,3.86,1.12,0x963321)

func _beimen():
	_box(0,3,0,17,6,11,0x857663,STONE)
	_box(0,6.13,0,17.6,.62,11.6,0xe1c5a8,STONE)
	_box(0,8.48,0,14.7,4.35,9.36,0xb34328)
	_gable(15.3,10.,10.72,13.25,BRICK,PLASTER,0x464442,TILE,.76)
	for s in SIGNS:
		_front(5.5,0 if s==1 else PI)
		_arch(0,0,.05,4.36,2.83,0x513729,0xc5b597,WOOD,.42)
		_panel(0,2.03,.11,.16,3.8,0x201f19)
		_panel(0,5.47,.07,2.69,.67,PALE)
		for x in [-4.9,0.,4.9]:_arch(x,7.18,-.75,1.13,1.11,0x211917,0xc27455)
		_frame=Transform3D.IDENTITY
		_box(s*7.25,13.49,0,3.01,.54,.45,0x564839,TILE,Basis(BACK,.28*s))

func _red_house():
	_frustum(0,0,0,11.8,14.1,14.1,BRICK,PLASTER,8)
	_frustum(0,0,11.75,16,15.13,7.2,0x565350,TILE,8)
	_frustum(0,0,15.91,17.19,5.24,5.24,BRICK,PLASTER,8)
	_frustum(0,0,17.16,18.43,5.9,2.09,0x565350,TILE,8)
	for j in 8:
		_front(13.04,(j+.5)*PI*.25)
		for x in [-3.28,0.,3.28]:
			_arch(x,.4,.04,2.4,2.81,0x553528,0xd8b083,WOOD)
			_arch(x,6.56,.04,2.04,2.31,GLASS_BLUE,0xeed4b4,GLASS)
			_panel(x,7.84,.16,.13,2.55,0xe1c6a2)
		for y in [5.35,10.6,11.36]:_box(0,y,.13,10.9,.28,.5,0xe6bd90)
		_box(-5.23,5.78,.12,.64,11.91,.59,0xbb5139)

func _facade():
	# Narrow gabled wholesale shops along the old trading street.
	_box(0,5.,0,30.,10.,30.,0x9e5a42)
	_front(15.,0.)
	for j in 3:
		var x:float=(j-1)*10.
		var brick:int=[0xa14c32,0xe9d1ad,0xab583d][j]
		_box(x,5.54,.14,9.92,11.08,.48,brick)
		_box(x,11.3,.17,7.21,1.32,.62,brick)
		_box(x,12.2,.17,4.,.8,.53,brick)
		_arch(x,.08,.41,7.09,1.92,0x432922,PALE,WOOD,.33)
		for dx in [-3.,0.,3.]:
			_arch(x+dx,6.6,.41,1.61,2.,GLASS_BLUE,LIME,GLASS)
			_panel(x+dx,7.69,.53,.13,2.3,PALE)
		for dx in [-4.59,4.59]:
			_box(x+dx,5.5,.51,.57,11.43,.69,LIME)
			_frustum(x+dx,.94,3.16,4.48,.47,.35,0xd62f1b,REED,10)
		_box(x,5.98,.46,10.,.41,1.,PALE)
		_box(x,10.65,.35,10.,.4,.88,LIME)

func _crosswalk():
	_frustum(0,0,0,5.81,.131,.09,0x696d66,METAL,8)
	_box(2.,5.73,0,4.06,.14,.17,0x787776,METAL)
	_box(3.12,5.27,0,2.2,.83,.56,0x161c1d,METAL)
	for j in 3:
		_box(2.46+j*.66,5.28,.31,.45,.45,.093,[0xd93c22,0x775c30,0x2c5d48][j],GLASS)
	_box(0,4.38,.09,4.7,1.04,.21,0x166450)
	_box(0,4.91,.14,4.77,.081,.2,0xf0ecd9)

func _railings():
	for j in range(-5,6):
		_box(j*1.1,.56,0,.24,1.22,.28,JADE,METAL)
		_box(j*1.1,1.,0,.25,.16,.29,PALE)
	for y in [.31,.89]:
		_box(0,y,0,11.64,.13,.16,JADE,METAL)

func _workshop():
	_shed(false)

func _store():
	_shed(true)

func _shed(fuel:bool):
	var accent=0xdf3920 if fuel else 0xe48017
	_box(0,2.6,0,11.72,5.23,4.7,0x82694f,STONE)
	_gable(11.84,4.76,5.19,6.19,0x9d784d,PLASTER,0x434941,TILE,.26)
	for face in 4:
		_sides(11.72,4.7,face)
		var length=4.74 if face%2 else 11.8
		_box(0,4.57,.09,length,1.18,.22,accent)
		_box(0,3.83,.09,length,.22,.24,PALE)
		if face%2==0:
			for x in [-3.77,0.,3.77]:
				_panel(x,1.8,.04,3.36,3.62,0x4a504c,METAL)
				for i in 6:_panel(x,.48+i*.51,.083,3.32,.089,0x73766b)
		if fuel:
			_box(0,2.09,.18,2.16,2.16,.13,COAL,PLASTER,Basis(BACK,PI/4))
			_box(0,2.09,.28,1.87,1.87,.1,YELLOW,PLASTER,Basis(BACK,PI/4))
			_box(0,2.36,.37,.28,1.12,.1,COAL)
			_box(0,1.46,.37,.28,.27,.1,COAL)
		else:
			for j in [-1.,0.,1.]:
				for s in SIGNS:_box(j*1.3+s*.25,2.1,.21,.34,.96,.19,YELLOW,PLASTER,Basis(BACK,-s*.67))

func _debris():
	_rubble(5.)

func _rockfall():
	_rubble(20.)

func _rubble(depth:float):
	var dice=RandomNumberGenerator.new()
	dice.seed=2860
	var rows:=int(depth/2.)
	for j in rows:
		var pos_z:float=(j+.5)*depth/rows-depth*.5
		_box(dice.randf_range(-.41,.41),.27,pos_z,10.5,.71,depth/rows+.23,0x4b4038,STONE)
	for i in (48 if depth<=5. else 164):
		var x:=dice.randf_range(-5.36,5.36)
		var z:=dice.randf_range(-depth*.46,depth*.46)
		var y:=1.39-.095*absf(x)+dice.randf_range(-.39,.48)
		var axes:=Basis(UP,dice.randf_range(-1.,1.))*Basis(BACK,dice.randf_range(-.58,.58))
		_box(x,y,z,1.56,1.09,1.41,[0x8e5f47,0x66554a,0x95846c,0x544942][i%4],STONE,axes)
	for j in [-1.,1.]:
		_box(2.13*j,1.58,.23*depth*j,6.43,.23,.48,0x393730,METAL,Basis(UP,j*.65)*Basis(BACK,j*.22))
		_box(-3.45*j,1.33,-.34*depth*j,2.94,1.53,.22,0xa35227,PLASTER,Basis(UP,j*.54)*Basis(BACK,j*.48))
		_box(-4.65*j,.3,.21*depth*j,3.1,.3,2.12,0x464741,TILE,Basis(UP,j*.61)*Basis(BACK,-j*.35))

func _scooters():
	# Parked mopeds recessed along the shop edge.
	for i in 4:
		var hue=[0xd4cdc1,0x30525c,0x99332c,0x323938][i]
		_frame=Transform3D(Basis(UP,.42+(.22 if i==2 else 0.)),Vector3(i*1.2-1.8,0.,0.))
		for s in SIGNS:
			for j in 6:
				_box(0,.27,.62*s,.15,.49,.21,0x171817,PLASTER,Basis(RIGHT,j*PI/6.))
			_box(0,.27,.62*s,.19,.22,.24,0x969691,METAL)
			_box(.26*s,1.17,.59,.036,.3,.032,IRON,METAL,Basis(BACK,-s*.33))
			_box(.32*s,1.34,.59,.13,.11,.045,COAL)
		_box(0,.55,-.31,.52,.47,.99,hue,METAL)
		_box(0,.37,.21,.49,.12,.84,0x252726)
		_box(0,.81,-.32,.49,.17,.94,COAL)
		_box(0,.7,.51,.53,.61,.21,hue,PLASTER,Basis(RIGHT,-.32))
		_box(0,.49,.71,.31,.104,.39,hue,METAL)
		_box(0,1.04,.51,.79,.06,.07,COAL)
		_box(0,1.06,.54,.39,.23,.24,hue)
		_box(0,1.07,.68,.29,.15,.1,0xf6eac5,GLASS)
		_box(0,.59,-.83,.33,.11,.07,0xd6241e)
		_box(0,.46,-.83,.19,.11,.05,PALE)

func _planter():
	_box(0,.26,0,4.1,.55,1.65,0x9b7565,STONE)
	_box(0,.53,0,4.28,.15,1.83,0xe5d6b4,STONE)
	_box(0,.59,0,3.96,.1,1.54,0x403325)
	for i in 9:
		_frustum(-1.7+.42*i,.26 if i%2 else -.22,.6,1.+(i%3)*.14,.53,.34,[0x50622b,0x345339,0x6e8737][i%3],PLASTER,6)

func _lamps():
	_frustum(0,0,0,7.5,.14,.091,0x424d48,METAL,8)
	_frustum(0,0,0,1.13,.22,.15,0x38423c,METAL,8)
	for s in SIGNS:
		_box(s*.69,7.66,0,1.62,.095,.115,0x424d48,METAL,Basis(BACK,.31*s))
		_box(s*1.76,7.89,0,.94,.16,.46,0x464c44,METAL)
		_box(s*1.76,7.76,0,.84,.14,.4,0xffedc0,GLASS)

func _notice():
	_box(0,1.62,0,4.91,1.28,.17,0x12635f)
	_box(0,2.29,0,4.99,.094,.21,0xd0e4d1)
	_box(0,.96,0,4.99,.094,.21,0xd0e4d1)
	for s in SIGNS:_box(1.93*s,.67,0,.11,1.33,.13,IRON,METAL)
