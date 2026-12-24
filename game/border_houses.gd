extends "res://climate_houses.gd"
## Buildings and field works of the Sudzha map. +Z faces the street and every
## foundation reaches three metres down, so houses sit on sloping ground.
const BRICK=0x9a5a41
const SILICATE=0xc9c2b1
const WHITEWASH=0xdcd6c6
const RUST=0x6e412a
const SOOT=0x2a2724
const CONCRETE=0x9c988d
const EARTH=0x6b5238
# walls, wall material, roof, window trim
const HOMES=[
	[BRICK,STONE,0x51614f,0xe4e0d2],[WHITEWASH,PLASTER,0x7a3b2e,0x3f6f9b],
	[0xc8a35f,PLASTER,0x5a5f63,0xe9e3cf],[0x6f8a73,WOOD,0x8a4a35,0xece7d8]
]
var variant:int

func install(models:Dictionary):
	if models.has("izba0"):return
	var mat=models.farm.surface_get_material(0)
	for i in HOMES.size():
		variant=i
		models["izba%d"%i]=_mesh("izba",mat)
	for i in 2:
		variant=i
		for key in ["manor","flat","hall","ruin"]:models["b_%s%d"%[key,i]]=_mesh("b_"+key,mat)
	for key in ["shed","church","elevator","garage","bridge","pontoon","teeth","hedgehog","sandbags","apc","truck","crater","trench","obelisk","lamp","rails","stele"]:
		models["b_"+key]=_mesh("b_"+key,mat)

func _base(w:float,d:float,tone:int=SLATE,lift:=.45):
	_box(0,lift-1.7,0,w+.24,3.4,d+.24,tone,STONE)

func _window(x:float,y:float,w:float,h:float,trim:int,broken:=false):
	_panel(x,y,.04,w,h,SOOT if broken else 0x2c3f4a,PLASTER if broken else GLASS)
	if broken:
		_panel(x+.1,y+h*.62,.05,w*1.15,h*.5,0x4a423b)
		return
	for s in SIGNS:_box(x+s*(w*.5+.05),y,.07,.13,h+.2,.12,trim,WOOD)
	_box(x,y+h*.5+.07,.08,w+.36,.16,.16,trim,WOOD)
	_box(x,y-h*.5-.06,.1,w+.3,.11,.22,trim,WOOD)
	_box(x,y,.06,.07,h,.07,trim,WOOD)

func _izba():
	var look:Array=HOMES[variant]
	_base(10,8)
	_box(0,1.75,0,10.,3.1,8.,look[0],look[1])
	_gable(10.,8.,3.25,5.75,look[0],look[1],look[2],METAL,.5)
	for side in 4:
		_sides(10.,8.,side)
		for x in ([-3.2,0.,3.2] if side==0 else ([-2.,2.] if side%2 else [-2.6,2.6])):
			if side==0 and x==3.2:
				_panel(x,1.45,.05,1.1,2.3,0x55382a,WOOD)
				_box(x,2.74,.7,1.9,.12,1.6,look[2],METAL)
				_box(x,.16,.7,1.7,.4,1.5,CONCRETE,STONE)
				for s in SIGNS:_box(x+s*.8,1.5,1.35,.1,2.4,.1,look[3],WOOD)
			else:_window(x,1.95,1.1,1.35,look[3])
		if side==1:_panel(0,4.2,.05,.9,.8,0x2c3f4a,GLASS)
	_frame=Transform3D.IDENTITY
	_box(-2.2,5.6,1.1,.75,2.1,.75,BRICK,STONE)
	_box(-2.2,6.7,1.1,.95,.16,.95,SLATE,STONE)
	# Garden fence flush with the wall line and a lean-to at the back.
	_box(2.2,1.2,-4.6,4.4,2.4,1.5,0x7d6b52,WOOD)
	_box(2.2,2.5,-4.7,4.8,.12,1.9,0x6f6f6a,METAL,Basis(RIGHT,-.16))

func _b_manor():
	var tone:=BRICK if variant==0 else SILICATE
	var skin:=STONE if variant==0 else PLASTER
	_base(14,9)
	_box(0,1.95,0,14.,3.5,9.,tone,skin)
	_gable(14.,9.,3.65,6.7,tone,skin,0x4b5a63 if variant==0 else 0x74402f,METAL,.55)
	for side in 4:
		_sides(14.,9.,side)
		for x in ([-5.2,-2.6,2.6,5.2] if side%2==0 else [-2.4,2.4]):_window(x,2.1,1.25,1.5,0xe6e1d2)
		if side==0:
			_panel(0,1.6,.05,1.3,2.5,0x4a3227,WOOD)
			_box(0,.2,1.1,3.4,.45,2.2,CONCRETE,STONE)
			_box(0,3.3,1.1,3.8,.16,2.5,0x4b5a63,METAL)
			for s in SIGNS:_box(s*1.6,1.7,2.1,.17,3.,.17,0xe6e1d2,WOOD)
	_frame=Transform3D.IDENTITY
	for x in [-3.6,3.8]:_box(x,6.4,-.9,.85,2.,.85,BRICK,STONE)

# A four-storey silicate brick block. Variant 1 has taken shell hits.
func _b_flat():
	var hit:=variant==1
	_base(25,11,0x77736a)
	_box(0,6.6,0,25.,12.6,11.,SILICATE if not hit else 0xb0a896,PLASTER)
	for s in SIGNS:
		_front(5.5,0. if s>0 else PI)
		for j in 4:
			var y:=2.05+j*3.05
			_box(0,y+1.52,.02,25.05,.17,.12,0xa39a86,PLASTER)
			for i in 9:
				var x:float=(i-4)*2.72
				var gone:bool=hit and (absf(x-5.5*s)<3.5 and j>0 or (i*7+j*5)%4==0)
				if s>0 and i in [1,4,7]:
					if j==0:
						_panel(x,1.35,.06,1.3,2.3,0x4a5a52,METAL)
						_box(x,2.75,.75,2.2,.16,1.6,CONCRETE,STONE)
					else:_window(x,y-.8,1.,1.1,0xd9d4c6,gone)
				else:
					_window(x,y,1.45,1.5,0xe4e0d4,gone)
					if j>0 and i in [0,2,3,5,6,8] and s>0 and not gone:
						_box(x,y-1.05,.55,2.3,.13,1.1,CONCRETE,STONE)
						_box(x,y-.55,1.08,2.3,1.,.07,[0x7f8f92,0xa58f6a,0x6d8a74][(i+j)%3],METAL)
		if hit:
			for k in 3:
				_panel(5.5*s-1.4+k*1.5,8.2+k*.9,.09,2.6-k*.4,3.4-k*.5,SOOT)
				_panel(5.5*s-1.+k,11.6,.08,1.6,2.2,0x4b433b)
	for side in [1,3]:
		_sides(25.,11.,side)
		_panel(0,6.9,.04,1.1,10.6,0xb7ae9a,PLASTER)
	_frame=Transform3D.IDENTITY
	_box(0,13.05,0,25.5,.4,11.5,0x68645b,PLASTER)
	for x in [-8.,0.,8.]:_box(x,13.8,0,1.3,1.5,1.,BRICK,STONE)
	_box(3.4,13.7,2.6,2.6,1.2,2.2,0x8d8779,STONE)
	for x in [-10.,-4.,5.,10.5]:_box(x,14.3,-2.2,.06,2.4,.06,DARK,METAL)

func _b_hall():
	var tone:=0xd8bd7c if variant==0 else 0xbfc6bd
	_base(20,11)
	_box(0,3.8,0,20.,7.2,11.,tone,PLASTER)
	_gable(20.,11.,7.4,10.1,tone,PLASTER,0x4d5f57 if variant==0 else 0x6b6d6e,METAL,.5)
	for s in SIGNS:
		_front(5.5,0. if s>0 else PI)
		_box(0,4.05,.03,20.1,.28,.14,WHITEWASH,PLASTER)
		_box(0,7.2,.05,20.3,.4,.3,WHITEWASH,PLASTER)
		for i in 7:
			var x:float=(i-3)*2.75
			for y in [2.2,5.7]:
				if i==3 and y<3. and s>0:continue
				_window(x,y,1.25,1.8,WHITEWASH,variant==1 and (i*3+int(y))%4==0)
			if i<6:_box(x+1.37,3.8,.05,.34,6.9,.16,WHITEWASH,PLASTER)
		if s>0:
			_panel(0,1.7,.05,1.9,2.8,0x4b3022,WOOD)
			_box(0,.2,1.5,5.4,.5,3.,CONCRETE,STONE)
			for x in [-2.2,-.8,.8,2.2]:_frustum(x,2.5,.4,4.2,.25,.21,WHITEWASH,PLASTER,10)
			_box(0,4.4,1.5,5.6,.5,3.1,WHITEWASH,PLASTER)
	for side in [1,3]:
		_sides(20.,11.,side)
		for x in [-2.7,2.7]:
			for y in [2.2,5.7]:_window(x,y,1.2,1.7,WHITEWASH)
	_frame=Transform3D.IDENTITY

func _b_shed():
	_base(25,13,0x77736a)
	_box(0,2.8,0,25.,5.4,13.,0xa8a392,PLASTER)
	_gable(25.,13.,5.5,7.6,0xa8a392,PLASTER,0x66686a,METAL,.35)
	for s in SIGNS:
		_front(6.5,0. if s>0 else PI)
		for i in 5:
			var x:float=(i-2)*4.9
			_box(x+2.45,2.8,.06,.4,5.4,.24,0x8f8a7c,STONE)
			if i%2==0:
				_panel(x,2.2,.06,3.7,4.,0x57696b,METAL)
				_box(x,2.2,.1,.1,4.,.08,DARK,METAL)
				_box(x,4.35,.12,4.,.22,.2,RUST,METAL)
			else:
				for k in 3:_panel(x-1.3+k*1.3,3.9,.06,1.1,1.4,0x3a4a4e,GLASS)
	for side in [1,3]:
		_sides(25.,13.,side)
		_panel(0,2.4,.06,4.4,4.4,0x6e3d29,METAL)
		_box(0,4.75,.14,4.8,.24,.24,DARK,METAL)
	_frame=Transform3D.IDENTITY
	for x in [-8.,0.,8.]:_frustum(x,0,7.4,8.8,.5,.44,0x8a8d8a,METAL,10)

# Five-domed parish church with a bell tower above the west door.
func _onion(x:float,z:float,y:float,r:float,tone:int):
	_frustum(x,z,y,y+r*1.9,r*.72,r*.72,WHITEWASH,PLASTER,12)
	var ring:=[.74,1.02,1.10,.98,.66,.34,.13]
	var up:=[1.9,2.15,2.55,3.,3.45,3.85,4.35]
	for k in ring.size()-1:_frustum(x,z,y+r*up[k],y+r*up[k+1],r*ring[k],r*ring[k+1],tone,METAL,14,false)
	_box(x,y+r*4.35+.55,z,.09,1.5,.09,0xd8b04c,METAL)
	_box(x,y+r*4.35+.8,z,.62,.09,.09,0xd8b04c,METAL)
	_box(x,y+r*4.35+.42,z,.4,.08,.08,0xd8b04c,METAL,Basis(BACK,.42))

func _b_church():
	var gold:=0xc99a35
	var blue:=0x2f5f88
	_base(11,18)
	_box(0,3.5,-2.,10.6,6.6,13.4,WHITEWASH,PLASTER)
	_box(0,2.7,6.6,6.2,5.,4.6,WHITEWASH,PLASTER)
	for side in 4:
		_front(6.7 if side%2==0 else 5.3,side*PI*.5)
		_frame.origin+=Vector3(0,0,-2.)
		for x in ([-3.4,0.,3.4] if side%2==0 else [-4.4,-1.5,1.5,4.4]):
			if side==0 and x==0.:continue
			_panel(x,3.9,.05,.95,2.7,0x273641,GLASS)
			_box(x,5.42,.09,1.5,.24,.2,0xd7bd78,PLASTER)
			_box(x,2.46,.09,1.4,.16,.2,0xd7bd78,PLASTER)
			_box(x+(1.7 if side%2==0 else 1.45),3.5,.08,.28,6.5,.18,0xeae5d6,PLASTER)
		_box(0,6.85,.12,11. if side%2==0 else 13.6,.36,.4,0xd7bd78,PLASTER)
	_frame=Transform3D.IDENTITY
	_frustum(0,-2.,6.8,8.9,7.1,3.,0x4c6b5c,METAL,4)
	_frustum(0,-2.,8.6,11.,2.35,2.35,WHITEWASH,PLASTER,16)
	for k in 8:
		var v:=Vector2.from_angle(TAU*k/8.)
		_box(v.x*2.32,9.8,-2.+v.y*2.32,.5,1.6,.5,0x273641,GLASS)
	_onion(0,-2.,10.6,2.15,blue)
	for sx in SIGNS:
		for sz in SIGNS:_onion(sx*3.7,-2.+sz*4.9,7.,.86,blue)
	_box(0,8.1,6.6,4.6,6.2,4.4,WHITEWASH,PLASTER)
	for side in 4:
		_front(2.26,side*PI*.5)
		_frame.origin+=Vector3(0,0,6.6)
		_panel(0,9.1,.05,1.5,2.5,0x2b2a28)
		_box(0,10.5,.1,2.1,.24,.22,0xd7bd78,PLASTER)
	_frame=Transform3D.IDENTITY
	_box(0,11.4,6.6,5.1,.36,4.9,0xd7bd78,PLASTER)
	_frustum(0,6.6,11.5,13.6,3.1,.95,0x4c6b5c,METAL,8)
	_onion(0,6.6,13.2,1.05,gold)
	_front(8.92,0.)
	_panel(0,1.75,.05,1.9,3.2,0x55331f,WOOD)
	_box(0,3.5,.3,2.8,.24,.9,0x4c6b5c,METAL)
	_box(0,.1,.7,4.,.5,1.6,CONCRETE,STONE)
	_frame=Transform3D.IDENTITY

func _b_elevator():
	_base(22,11,0x77736a)
	for i in 4:
		for s in SIGNS:
			var x:float=(i-1.5)*5.3-.4
			_frustum(x,s*2.7,0.,15.6,2.66,2.66,0xb8b2a2,PLASTER,14)
			_frustum(x,s*2.7,15.6,16.6,2.7,.7,0x8e8c84,METAL,14)
	_box(9.4,10.,0,4.4,20.,8.4,0xaaa493,PLASTER)
	_box(9.4,20.4,0,4.9,.5,8.9,0x74726a,METAL)
	_box(-1.4,17.7,0,19.,2.2,2.6,0x8f9694,METAL)
	_front(4.22,0.)
	for j in 6:
		for x in [8.4,10.4]:_panel(x,3.5+j*2.8,.05,.9,1.3,0x33434b,GLASS)
	_frame=Transform3D.IDENTITY
	_box(9.4,2.4,5.2,3.8,.2,2.4,RUST,METAL)

func _b_garage():
	_base(13,6)
	_box(0,1.6,0,13.,2.8,6.,SILICATE,PLASTER)
	_box(0,3.1,0,13.4,.22,6.5,0x5d5a55,METAL,Basis(RIGHT,.04))
	_front(3.,0.)
	for i in 3:
		_panel((i-1)*4.1,1.4,.05,2.9,2.4,[0x4f6a59,0x6e4630,0x55656e][i],METAL)
		_box((i-1)*4.1,1.4,.08,.08,2.4,.06,DARK,METAL)
	_frame=Transform3D.IDENTITY

# Burnt-out house: broken wall lines, charred rafters and the standing stove.
func _b_ruin():
	_base(11,9,0x6d675e,.25)
	var tone:=BRICK if variant==0 else 0xc3bba9
	var heights:=[3.2,2.3,1.2,2.7,.8,1.9,3.,1.5,2.4,.7,1.7,2.9]
	for i in 6:
		for s in SIGNS:
			var h:float=heights[(i+(5 if s>0 else 0)+variant*3)%12]
			_box((i-2.5)*1.83,h*.5,s*4.35,1.84,h+.3,.36,tone,STONE)
			if h>2.2:_panel((i-2.5)*1.83,1.7,s*4.35+.19*s,.8,1.1,SOOT)
	for i in 4:
		for s in SIGNS:
			var h:float=heights[(i*2+(3 if s>0 else 1)+variant*5)%12]
			_box(s*5.32,h*.5,(i-1.5)*2.18,.36,h+.3,2.19,tone,STONE)
	_box(-1.4,2.3,-.6,1.2,4.8,1.2,BRICK,STONE)
	_box(-1.4,4.8,-.6,1.4,.2,1.4,SOOT,STONE)
	for i in 5:
		var a:=Basis(BACK,.5+.17*i)*Basis(RIGHT,.32*(i-2))
		_box(-3.+i*1.6,1.1+.16*(i%3),(i%3-1)*1.9,.2,4.6,.2,SOOT,WOOD,a)
	for i in 9:
		_box(-4.+i,.28+.1*(i%3),1.8-(i*5%7)*.7,1.3,.55,1.1,tone if i%2 else 0x57504a,STONE,Basis(UP,i*.8)*Basis(BACK,.2*(i%3-1)))

# Ten metres of deck along Z with its top at the origin.
func _b_bridge():
	_box(0,-.36,0,11.6,.66,10.,CONCRETE,STONE)
	_box(0,-.02,0,8.4,.07,10.,0x47484a,STONE)
	for s in SIGNS:
		_box(s*5.1,.1,0,1.4,.24,10.,0xaaa598,STONE)
		_box(s*4.2,-.95,0,.7,1.,10.,0x858075,STONE)
		for y in [.55,1.]:_box(s*5.6,y,0,.08,.1,10.,0xc7cbc4,METAL)
		for k in 5:_box(s*5.6,.55,-4.+k*2.,.13,1.,.13,0xc7cbc4,METAL)
	_box(0,-2.4,0,9.6,3.4,1.2,0x857f73,STONE)

# One eight-metre bay of a ribbon bridge.
func _b_pontoon():
	for s in SIGNS:
		_box(s*3.9,-.55,0,2.6,1.05,7.7,0x4d5a41,METAL)
		_box(s*5.5,-.35,0,.9,.6,7.2,0x434f39,METAL,Basis(BACK,s*.5))
		_box(s*5.2,.12,0,.12,.28,7.8,0x3b4533,METAL)
	_box(0,-.45,0,5.4,.86,7.8,0x56634a,METAL)
	for s in SIGNS:
		_box(s*2.3,.0,0,2.4,.09,7.9,0x6a6d62,METAL)
		for k in 8:_box(s*2.3,.05,-3.5+k,2.4,.05,.12,0x3e443a,METAL)

func _b_teeth():
	for j in 2:
		for i in 5:
			var x:float=(i-2)*2.1+j*1.05-.5
			_box(x,.02,j*2.2-1.1,1.5,.4,1.5,0x8b877c,STONE)
			_face(Vector3(x-.6,.2,j*2.2-.5),Vector3(x+.6,.2,j*2.2-.5),Vector3(x+.16,1.45,j*2.2-.94),Vector3(x-.16,1.45,j*2.2-.94),0xaaa69a,STONE)
			_face(Vector3(x+.6,.2,j*2.2-1.7),Vector3(x-.6,.2,j*2.2-1.7),Vector3(x-.16,1.45,j*2.2-1.26),Vector3(x+.16,1.45,j*2.2-1.26),0xaaa69a,STONE)
			for s in SIGNS:
				var a:=Vector3(x+.6*s,.2,j*2.2-1.1+.6*s)
				var b:=Vector3(x+.6*s,.2,j*2.2-1.1-.6*s)
				_face(a,b,Vector3(x+.16*s,1.45,j*2.2-1.1-.16*s),Vector3(x+.16*s,1.45,j*2.2-1.1+.16*s),0x9c988c,STONE)
			_box(x,1.46,j*2.2-1.1,.33,.03,.33,0xaaa69a,STONE)

func _b_hedgehog():
	for i in 3:
		var x:float=(i-1)*2.3
		for a in [Basis(BACK,.8),Basis(BACK,-.8)*Basis(UP,PI*.5),Basis(RIGHT,.85)*Basis(UP,.7)]:
			_box(x,.72,(i%2)*.7-.3,.2,2.2,.2,RUST,METAL,a)

func _b_sandbags():
	for j in 4:
		for i in 9-j%2:
			var t:float=(i-4.+.5*(j%2))*.24
			_box(sin(t)*3.7,.16+j*.29,3.7-cos(t)*3.7-.7,.86,.31,.5,[0x9b8a63,0x8d7d59,0xa49570][(i+j)%3],REED,Basis(UP,-t))
	_box(0,.4,.9,1.5,.8,.9,0x59613f,WOOD)
	_box(-1.9,.22,1.2,.9,.45,.5,0x59613f,WOOD)

func _b_apc():
	# Burnt carrier on its rims.
	_box(0,1.05,0,2.7,.95,6.3,RUST,METAL)
	_box(0,1.72,.5,2.2,.55,4.6,0x573523,METAL)
	_face(Vector3(-1.35,.7,-3.15),Vector3(-1.1,1.95,-1.9),Vector3(1.1,1.95,-1.9),Vector3(1.35,.7,-3.15),SOOT,METAL)
	_frustum(0,-.2,1.95,2.5,.85,.6,0x3b2a20,METAL,10)
	_box(.1,2.25,-1.6,.1,.1,2.2,SOOT,METAL)
	for s in SIGNS:
		for k in 4:
			_box(s*1.45,.42,-2.3+k*1.45,.36,.8,.8,SOOT,METAL,Basis(RIGHT,.4*k))
		_box(s*.7,2.05,1.7,.8,.06,.9,SOOT,METAL,Basis(BACK,s*.7))

func _b_truck():
	_box(0,.85,0,.9,.25,6.6,SOOT,METAL)
	_box(0,1.6,-2.2,2.2,1.3,1.7,RUST,METAL)
	_box(0,2.3,-1.9,2.,.12,1.2,SOOT,METAL)
	for s in SIGNS:
		_box(s*.92,2.,-2.6,.09,.7,.09,SOOT,METAL)
		_box(s*1.15,1.45,1.3,.08,.75,3.8,0x5d3a28,METAL)
		for z in [-2.4,1.,2.3]:_box(s*1.05,.45,z,.34,.86,.86,SOOT,METAL)
	_box(0,1.1,1.3,2.3,.1,3.9,0x44332a,METAL)
	for k in 3:_box(0,2.1,.0+k*1.3,2.3,.07,.07,SOOT,METAL,Basis(BACK,.08*k))

func _b_crater():
	for k in 14:
		var u:=Vector2.from_angle(TAU*k/14.)
		var v:=Vector2.from_angle(TAU*(k+1)/14.)
		var r:=3.1+.35*sin(k*2.3)
		var s:=3.1+.35*sin((k+1)*2.3)
		var top:=.30+.10*sin(k*1.7)
		var next:=.30+.10*sin((k+1)*1.7) if k<13 else .30
		if k==0:top=.30
		_face(Vector3(v.x*s*1.5,-.12,v.y*s*1.5),Vector3(u.x*r*1.5,-.12,u.y*r*1.5),Vector3(u.x*r*.86,top,u.y*r*.86),Vector3(v.x*s*.86,next,v.y*s*.86),0x7a6144,REED)
		_face(Vector3(v.x*s*.86,next,v.y*s*.86),Vector3(u.x*r*.86,top,u.y*r*.86),Vector3(0,.05,0),Vector3(0,.05,0),0x5a4530,REED)

# Zigzag parapets with a boarded floor. Tracks cross it, wheels would not.
func _b_trench():
	var last:=Vector2(-13.,1.4)
	for i in range(1,9):
		var next:=Vector2(-13.+i*3.25,1.4 if i%2==0 else -1.4)
		var mid:=(last+next)*.5
		var turn:=Basis(UP,-(next-last).angle())
		var length:=(next-last).length()+.5
		var off:=(next-last).orthogonal().normalized()
		_box(mid.x,.03,mid.y,length,.08,1.1,0x2f261c,WOOD,turn)
		last=next
	# Spoil heaps follow the zigzag as one continuous low bank on either side.
	for s in SIGNS:
		for i in 8:
			var rows:=[]
			for k in [i,i+1]:
				var z:float=1.4 if k%2==0 else -1.4
				var x:float=-13.+k*3.25
				var crest:float=.50+.07*sin(k*2.1+s)
				if k==0 or k==8:crest=.10
				rows.append([Vector3(x,-.05,z+s*.72),Vector3(x,crest,z+s*1.25),Vector3(x,crest*.8,z+s*1.95),Vector3(x,-.25,z+s*3.3)])
			for j in 3:
				var tone:int=[0x4a3a29,0x67513a,0x75624a][j]
				if s<0:_face(rows[0][j],rows[1][j],rows[1][j+1],rows[0][j+1],tone,PLASTER)
				else:_face(rows[1][j],rows[0][j],rows[0][j+1],rows[1][j+1],tone,PLASTER)

func _b_obelisk():
	_box(0,-.8,0,7.,2.2,7.,0x8d8a82,STONE)
	_box(0,.7,0,3.4,1.,3.4,0x6d6a66,STONE)
	_frustum(0,0,1.2,9.5,1.25,.62,0xa8a49a,STONE,4)
	_frustum(0,0,9.5,10.6,.62,.0,0xa8a49a,STONE,4,false)
	_front(.9,0.)
	_panel(0,2.6,.12,.9,1.,0x7d2f24,METAL)
	_frame=Transform3D.IDENTITY

func _b_lamp():
	_frustum(0,0,-.8,7.6,.17,.1,0x9b978c,STONE,6)
	_box(0,7.1,0,1.9,.13,.13,0x9b978c,STONE)
	for x in [-.8,0.,.8]:_frustum(x,0,7.15,7.45,.07,.07,0xcfd8cf,GLASS,6)

# Six metres of track, laid along X.
func _b_rails():
	for i in 9:_box(-2.7+i*.67,.05,0,.25,.16,2.7,0x5b4f43,WOOD)
	_box(0,-.1,0,6.2,.24,3.6,0x746e64,REED)
	for s in SIGNS:_box(0,.2,s*.76,6.1,.15,.09,0x7c6a5b,METAL)

func _b_stele():
	_box(0,-.5,0,7.4,2.,1.4,CONCRETE,STONE)
	_box(0,2.,0,7.,2.4,.35,WHITEWASH,PLASTER)
	_box(0,3.35,0,7.4,.3,.5,0x2f5f88,METAL)
	_box(-3.9,2.8,0,.7,6.6,.7,0xb9b4a6,STONE)
