extends "res://climate_houses.gd"
## Modular tiled houses and street arcades. All transforms use +Z as the shop front.
const SHOPS=[0xad3428,0x167c76,0xbd6622,0x364e68,0x914334]
const TILES=[0xceb998,0xb5b7a3,0xc59977,0x9db7ad,0xc2b191]
const LEVELS=[3,5,4,7,2]
var variant:int

func install(models:Dictionary):
	if models.has("quay"):return
	var mat=models.farm.surface_get_material(0)
	for key in ["quay","beacon","shrine","spire","stalls","pier","float","spikes","buoy"]:
		if key=="buoy":
			for tone in ["red","green"]:
				variant=0 if tone=="red" else 1
				models["buoy_"+tone]=_mesh("buoy",mat)
			continue
		models[key]=_mesh(key,mat)
	for i in LEVELS.size():
		variant=i
		models["row"+str(i)]=_mesh("arcade",mat)

func _quay():
	_box(0,1.43,0,13.,5.1,8.,0xca9a75,STONE)
	_gable(13.,8.,3.98,5.65,0xb86744,PLASTER,0x984127,TILE,.65)
	for s in SIGNS:
		_front(4.,0. if s>0 else PI)
		for x in [-4.5,-2.5,2.5,4.5]:
			_panel(x,1.95,.04,1.3,1.82,0x283f38,GLASS)
			_box(x,1.94,.1,.089,1.91,.16,0x8d4830,WOOD)
			_box(x,1.,.11,1.57,.17,.21,0xd5bd9b,STONE)
		_door(0,1.44,2.1,2.88,0x802c20,0x684433)
		_box(0,3.15,.33,3.8,.22,1.,0x624d44,TILE)
	_frame=Transform3D.IDENTITY
	# Raised red ridge and paired swallow tails.
	for s in SIGNS:
		_box(s*6.78,6.03,0,2.06,.24,.28,0x9e3725,TILE,Basis(BACK,s*.45))
		_box(s*7.59,6.64,0,.28,1.18,.28,0xb65435,TILE,Basis(BACK,-s*.6))
	_box(0,5.89,0,12.4,.27,.31,0xc8633f,TILE)

# A plank pier on timber piles, with mooring posts, crates and a derrick.
func _pier():
	_box(0,1.1,0,6.8,.28,46.,0x8d7a5f,WOOD)
	for j in 24:_box(0,1.27,-22.4+j*1.95,6.9,.07,1.7,0xa08c6c if j%3 else 0x8a7658,WOOD)
	for s in SIGNS:
		_box(s*3.3,1.42,0,.24,.22,46.,0x5f4f3c,WOOD)
		for j in 9:
			_frustum(s*3.1,-22.+j*5.5,-5.,1.2,.24,.21,0x55483a,WOOD,8)
			_frustum(s*3.05,-22.+j*5.5,1.3,1.95,.19,.23,SLATE,METAL,8)
		_box(s*1.9,1.8,14.*s,1.5,1.,1.7,0x7c6a48,WOOD)
	_box(2.,3.6,0,.3,4.8,.3,0x8f7a35,METAL)
	_box(4.1,5.9,0,4.6,.22,.22,0x8f7a35,METAL)
	_box(6.2,4.9,0,.07,2.,.07,DARK,METAL)

# Steel rails set in concrete, slanted at the sea.
func _spikes():
	_box(0,.1,0,9.4,.5,1.5,0x8f8b7d,STONE)
	for i in 6:
		_box(-4.+i*1.6,.95,.55,.17,2.1,.2,0x6f4630,METAL,Basis(RIGHT,.72))

func _float():
	_frustum(0,0,-.2,.42,.55,.4,0xc55a26,METAL,8)
	_box(0,-.02,0,8.,.07,.07,DARK,METAL)

func _buoy():
	var tone:=0xb5301f if variant==0 else 0x1f7a4c
	_frustum(0,0,-.5,.75,1.05,1.05,tone,METAL,12)
	_frustum(0,0,.75,3.1,.62,.24,tone,METAL,6)
	_box(0,3.05,0,.8,.08,.8,DARK,METAL)
	_frustum(0,0,3.1,3.75,.2,.2,0xf6dd8a,GLASS,8)
	_frustum(0,0,3.8,4.5,.4,.05,tone,METAL,6)

func _beacon():
	_frustum(0,0,-1.,1.,4.8,4.4,SLATE,STONE,16)
	for i in 4:
		_frustum(0,0,1.+i*4.,5.+i*4.,3.61-i*.42,3.19-i*.42,0xe6e0ca if i%2==0 else 0xb23526,PLASTER,16)
	_frustum(0,0,17.,17.52,3.14,3.14,DARK,METAL,16)
	_frustum(0,0,17.52,20.14,1.78,1.78,0xf9da85,GLASS)
	for j in 12:
		var v:=Vector2.from_angle(TAU*j/12.)
		_box(v.x*1.78,18.8,v.y*1.78,.14,2.7,.14,DARK,METAL)
		_box(v.x*3.,18.,v.y*3.,.095,1.14,.095,SLATE,METAL)
	_frustum(0,0,18.56,18.65,3.1,3.1,IRON,METAL,16,false)
	_frustum(0,0,20.14,21.7,2.42,.22,0xa23324,METAL,16)
	_frustum(0,0,21.7,24.,.1,.05,IRON,METAL,6)

func _shrine():
	_box(0,.27,0,18.,.72,12.,0x928571,STONE)
	_box(0,2.4,0,13.9,4.25,7.8,0x8c3527)
	for s in SIGNS:
		for x in [-7.,-4.5,-2.,2.,4.5,7.]:
			_frustum(x,5.*s,.44,5.2,.31,.31,0xad2b1f,WOOD,8)
			_frustum(x,5.*s,.4,1.,.46,.46,0x8a8172,STONE,8)
			_box(x,4.5,s*5.05,1.08,.39,.89,0xcf912d,WOOD)
		_box(0,3.,s*3.97,4.,3.9,.19,0x3d2822,WOOD)
		_box(0,4.98,s*5.1,16.8,.53,.64,0x217366,WOOD)
	for j in 2:
		var y=5.17+j*2.35
		var w=17.-j*4.
		_gable(w,11.-j*4.,y,y+2.8,0x994432,PLASTER,0xbd5624,TILE,.72)
		for s in SIGNS:
			_box(s*w*.5,y+3.2,0,2.5,.3,.43,0xe59136,TILE,Basis(BACK,s*.46))
	_box(0,6.72,0,12.,2.,6.,0x963026)

func _spire():
	# A stepped jade skyline landmark outside the arena.
	_box(0,23,0,31,46,31,0x385855,GLASS)
	for i in 8:
		var y=46.+i*16.
		_box(0,y+8.,0,23.,16.,23.,0x447774,GLASS)
		for j in 4:
			var w=23.4+.96*j
			_box(0,y+2.+j*4.,0,w,3.88,w,0x467974,GLASS)
			_box(0,y+4.+j*4.,0,w+.45,.6,w+.45,0x688783,METAL)
		_box(0,y+.3,0,25.6,1.,25.6,0x324d45,METAL)
	_box(0,180.,0,13.,14.,13.,0x416c66,GLASS)
	_box(0,191.,0,6.,8.,6.,0x77938d,METAL)
	_frustum(0,0,194.,218.,1.2,.32,SLATE,METAL,8)

func _stalls():
	for j in 3:
		var x:float=(j-1)*4.
		_box(x,.71,0,3.9,1.42,4.6,0x867359,WOOD)
		for s in SIGNS:
			_box(x+1.79*s,1.96,0,.13,2.3,.13,IRON,METAL)
		for i in 8:
			_box(x-1.75+i*.5,3.,0,.51,.24,5.,SHOPS[j] if i%2 else LIME,REED)
		_box(x,1.72,0,3.56,.68,3.6,0x594432,WOOD)

func _arcade():
	var levels:int=LEVELS[variant]
	var height:float=3.9+levels*3.05
	var hue:int=TILES[variant]
	_box(0,1.79,-.63,30.,4.12,28.74,0x716d5b,STONE)
	_box(0,(height+3.84)*.5,0,30.,height-3.84,30.,hue)
	for face in 4:
		_sides(30.,30.,face)
		var accent:int=SHOPS[(variant+face)%5]
		for i in levels:
			var y:float=5.3+i*3.05
			_panel(0,y,.02,28.68,1.96,0x314648 if (face+i)%3 else 0x4b5853,GLASS)
			for x in range(-14,15,2):
				_panel(x,y,.054,.18 if x%4 else .46,2.,hue,METAL)
			_box(0,y-1.17,.26,30.1,.32,.72,hue,STONE)
			if face%2==0 and i%2==0:
				for x in [-10,0,10]:
					_box(x,y-.83,.73,6.9,.67,.26,0x877965,METAL)
					_box(x+3.11,y-.58,.28,1.13,.86,.61,0xc9c2af,METAL)
		if face==0:
			for j in 6:
				var x:float=j*5.-12.5
				_panel(x,1.49,-1.24,4.68,2.97,0x314339 if j%3 else 0x55595b,METAL)
				_box(x,3.21,-.46,4.94,1.02,1.69,SHOPS[(j+variant)%5],METAL)
				_box(x,2.63,.03,4.9,.17,1.14,0xe3ca86,METAL)
				if (j+variant)%3!=0:
					for strip in 10:
						var tint=SHOPS[(j+variant)%5] if strip%2 else 0xf2e8c9
						_box(x-2.2+strip*.49,2.74,.68,.5,.09,1.12,tint,PLASTER,Basis(RIGHT,.29))
						_box(x-2.2+strip*.49,2.47,1.2,.5,.23,.09,tint)
				for side in SIGNS:
					_panel(x+1.23*side,1.55,-1.2,.1,2.86,0xb6ad96)
				for dx in [-2.32,2.32]:
					_box(x+dx,1.48,-.03,.35,3.,.38,0xbba481,STONE)
		else:
			_panel(0,1.74,.03,29.,2.65,0x555247,STONE)
			for x in range(-12,13,4):_panel(x,1.8,.07,2.96,1.62,0x343d3a,METAL)
		_box(0,3.87,.17,30.5,.38,.75,0xb9b39e)
		_box(0,height,.15,30.28,.78,.63,0xb9b29c,STONE)
		if face<2:
			_box(-12.,6.19,.93,.91,4.7,1.46,accent,METAL)
			_box(-12.,6.19,1.69,.94,4.34,.06,accent)
			for j in 4:
				_box(-12.,4.67+j,.97,.46,.56,.79,0xf0d9ac,METAL)
	_frame=Transform3D.IDENTITY
	_box(-6.,height+1.29,3.,9.,2.7,6.,hue,STONE)
	for x in [5.8,8.6]:
		_frustum(x,5.,height,height+2.6,1.19,1.19,0x969997,METAL,10)
		_frustum(x,5.,height+2.6,height+3.,1.27,.31,0xc0bdb4,METAL,10)
