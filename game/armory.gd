extends RefCounted
## Procedural warships and modern tanks in the vertex format of patina.gdshader.
## COLOR.rgb is a mid-grey enamel or a fixed pigment, alpha is the material tag.
## UV / UV2 drive wheels, track links and stencilled numbers on the GPU.
const Fleet=preload("res://fleet.gd")
const ENAMEL:=1.
const NEUTRAL:=.5
const METAL:=.2
const LETTER:=.7
const TONE:=.4
const RUBBER:=Color(.105,.103,.098)
const STEEL:=Color(.27,.265,.25)
const GLASS:=Color(.055,.085,.10)
const CANVAS:=Color(.40,.36,.26)
const WHITE:=Color(.86,.86,.82)
const UP:=Vector3.UP
# 7-segment stencils: top, upper left, upper right, middle, lower left, lower right, bottom.
const SEGMENTS:=[0b1110111,0b0010010,0b1011101,0b1011011,0b0111010,0b1101011,0b1101111,0b1010010,0b1111111,0b1111011]
static var cache:={}
var verts:=PackedVector3Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var uv:=PackedVector2Array()
var uv2:=PackedVector2Array()
var frame:=Transform3D.IDENTITY

func _tri(a:Vector3,b:Vector3,c:Vector3,out:Vector3,paint:Color,tag:float,drive:=Vector2.ZERO,mode:=Vector2.ZERO):
	var n:=(c-a).cross(b-a)
	if n.length_squared()<.0000000001:return
	if n.dot(out)<0.:
		var swap:=b
		b=c
		c=swap
		n=-n
	n=(frame.basis*n).normalized()
	var tint:=Color(paint.r,paint.g,paint.b,tag)
	for p in [a,b,c]:
		verts.append(frame*p)
		normals.append(n)
		colors.append(tint)
		uv.append(drive)
		uv2.append(mode)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,out:Vector3,paint:Color,tag:float=ENAMEL,drive:=Vector2.ZERO,mode:=Vector2.ZERO):
	_tri(a,b,c,out,paint,tag,drive,mode)
	_tri(a,c,d,out,paint,tag,drive,mode)

func _fan(points:PackedVector3Array,out:Vector3,paint:Color,tag:float=ENAMEL):
	for i in range(1,points.size()-1):_tri(points[0],points[i],points[i+1],out,paint,tag)

static func grey(shade:float=1.)->Color:
	return Color(TONE*shade,TONE*shade,TONE*shade)

func _box(at:Vector3,size:Vector3,paint:Color=Color(TONE,TONE,TONE),tag:float=ENAMEL,turn:=Basis.IDENTITY,drive:=Vector2.ZERO,mode:=Vector2.ZERO):
	var h:=size*.5
	for axis in 3:
		for side in [-1.,1.]:
			var n:=Vector3.ZERO
			n[axis]=side
			var u:=Vector3.ZERO
			var v:=Vector3.ZERO
			u[(axis+1)%3]=1.
			v[(axis+2)%3]=1.
			var c:=turn*(n*h)+at
			var du:=turn*(u*h)
			var dv:=turn*(v*h)
			_quad(c-du-dv,c+du-dv,c+du+dv,c-du+dv,turn*n,paint*(1. if n.y>=0. else .72),tag,drive,mode)

# A box whose lid is inset and optionally shifted. Useful for armour wedges.
func _taper(at:Vector3,bottom:Vector2,top:Vector2,height:float,shift:=Vector2.ZERO,paint:Color=Color(TONE,TONE,TONE),tag:float=ENAMEL):
	var low:=PackedVector3Array()
	var high:=PackedVector3Array()
	for c in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		low.append(at+Vector3(c.x*bottom.x*.5,0.,c.y*bottom.y*.5))
		high.append(at+Vector3(c.x*top.x*.5+shift.x,height,c.y*top.y*.5+shift.y))
	_stack([low,high],at+Vector3(shift.x*.5,height*.5,shift.y*.5),paint,tag)

# Closed prism through rings with the same number of points.
func _stack(rings:Array,center:Vector3,paint:Color,tag:float=ENAMEL,lid:=true,shades:=PackedFloat32Array()):
	for r in rings.size()-1:
		var a:PackedVector3Array=rings[r]
		var b:PackedVector3Array=rings[r+1]
		var tint:=paint*(shades[r] if r<shades.size() else 1.)
		for i in a.size():
			var j:=(i+1)%a.size()
			var mid:=(a[i]+a[j]+b[i]+b[j])*.25
			var out:=mid-center
			_tri(a[i],a[j],b[j],out,tint,tag)
			_tri(a[i],b[j],b[i],out,tint,tag)
	if lid:
		_fan(rings.back(),UP,paint*1.04,tag)
		_fan(rings[0],-UP,paint*.6,tag)

func _tube(a:Vector3,b:Vector3,r0:float,r1:float,sides:int=8,paint:Color=Color(TONE,TONE,TONE),tag:float=ENAMEL,caps:=true,drive:=Vector2.ZERO,mode:=Vector2.ZERO):
	var axis:=(b-a).normalized()
	var u:=axis.cross(Vector3.RIGHT if absf(axis.x)<.9 else UP).normalized()
	var v:=axis.cross(u)
	for i in sides:
		var p:=u*cos(TAU*i/sides)+v*sin(TAU*i/sides)
		var q:=u*cos(TAU*(i+1)/sides)+v*sin(TAU*(i+1)/sides)
		_quad(a+p*r0,a+q*r0,b+q*r1,b+p*r1,p+q,paint,tag,drive,mode)
		if caps:
			_tri(a,a+p*r0,a+q*r0,-axis,paint*.86,tag,drive,mode)
			_tri(b,b+p*r1,b+q*r1,axis,paint*.94,tag,drive,mode)

func _commit()->ArrayMesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_TEX_UV2]=uv2
	var tool:=SurfaceTool.new()
	tool.create_from_arrays(data)
	tool.index()
	var mesh:=tool.commit()
	verts=PackedVector3Array()
	normals=PackedVector3Array()
	colors=PackedColorArray()
	uv=PackedVector2Array()
	uv2=PackedVector2Array()
	frame=Transform3D.IDENTITY
	return mesh

# Two digits on a flat plate. `right` runs along the text, `out` faces the reader.
func _number(at:Vector3,right:Vector3,out:Vector3,height:float,paint:Color=WHITE):
	var w:=height*.52
	var t:=height*.135
	var up:=out.cross(right).normalized()
	if up.y<0.:up=-up
	for place in 2:
		var o:=at+right*((float(place)-.5)*w*1.42)
		for digit in 10:
			var bits:int=SEGMENTS[digit]
			var mode:=Vector2(-2. if place==0 else -1.,digit)
			for s in 7:
				if not bits&(1<<(6-s)):continue
				var c:Vector2=[Vector2(0,.5),Vector2(-.5,.25),Vector2(.5,.25),Vector2(0,0),Vector2(-.5,-.25),Vector2(.5,-.25),Vector2(0,-.5)][s]
				var flat:bool=s in [0,3,6]
				var half:=Vector2(w*.5+t*.5,t*.5) if flat else Vector2(t*.5,height*.25+t*.2)
				var m:=o+right*(c.x*w)+up*(c.y*height)
				_quad(m-right*half.x-up*half.y,m+right*half.x-up*half.y,m+right*half.x+up*half.y,m-right*half.x+up*half.y,out,paint,LETTER,Vector2.ZERO,mode)

# ---------------------------------------------------------------- insignia
func _flag(at:Vector3,right:Vector3,out:Vector3,size:Vector2,kind:String):
	var up:=UP
	var bands:Array=[]
	match kind:
		"ukraine":bands=[Color(.95,.80,.10),Color(.08,.35,.72)]
		"russia":bands=[Color(.72,.10,.10),Color(.09,.20,.55),Color(.90,.90,.88)]
		"europe":bands=[Color(.06,.16,.50)]
		"dprk":bands=[Color(.08,.18,.52),Color(.74,.09,.12),Color(.74,.09,.12),Color(.74,.09,.12),Color(.08,.18,.52)]
		"pla":bands=[Color(.80,.09,.07)]
		"roc":bands=[Color(.76,.10,.10)]
	var h:=size.y/bands.size()
	for i in bands.size():
		var lo:=at+up*(-size.y*.5+h*i)
		_quad(lo-right*size.x*.5,lo+right*size.x*.5,lo+right*size.x*.5+up*h,lo-right*size.x*.5+up*h,out,bands[i],NEUTRAL)
	var o:=at+out*.012
	match kind:
		"europe":
			for i in 12:
				var a:=TAU*i/12.
				_star(o+(right*cos(a)+up*sin(a))*size.y*.33,right,out,size.y*.068,Color(.95,.80,.12))
		"dprk":
			_disc(o-right*size.x*.16,right,out,size.y*.21,Color(.90,.90,.88))
			_star(o-right*size.x*.16+out*.008,right,out,size.y*.19,Color(.74,.09,.12))
		"pla":
			_star(o-right*size.x*.27+up*size.y*.18,right,out,size.y*.22,Color(.95,.80,.16))
		"roc":
			var corner:=o-right*size.x*.25+up*size.y*.25
			_quad(corner-right*size.x*.25-up*size.y*.25,corner+right*size.x*.25-up*size.y*.25,corner+right*size.x*.25+up*size.y*.25,corner-right*size.x*.25+up*size.y*.25,out,Color(.08,.17,.50),NEUTRAL)
			_star(corner+out*.008,right,out,size.y*.18,Color(.92,.92,.90),12,.55)

func _disc(o:Vector3,right:Vector3,out:Vector3,r:float,paint:Color):
	for i in 16:
		var a:=TAU*i/16.
		var b:=TAU*(i+1)/16.
		_tri(o,o+(right*cos(a)+UP*sin(a))*r,o+(right*cos(b)+UP*sin(b))*r,out,paint,NEUTRAL)

func _star(o:Vector3,right:Vector3,out:Vector3,r:float,paint:Color,rays:int=5,inner:float=.42):
	var prev:=o+UP*r
	for i in range(1,rays*2+1):
		var a:=PI*i/rays
		var p:=o+(right*sin(a)+UP*cos(a))*r*(inner if i%2 else 1.)
		_tri(o,prev,p,out,paint,NEUTRAL)
		prev=p

# ------------------------------------------------------------ running gear
func _wheel(x:float,y:float,z:float,r:float,w:float,spokes:int):
	var hub:=Vector2(y,z)
	var mode:=Vector2(r,0.)
	var a:=Vector3(x-w*.5,y,z)
	var b:=Vector3(x+w*.5,y,z)
	_tube(a,b,r,r,18,RUBBER,NEUTRAL,true,hub,mode)
	for side in [-1.,1.]:
		var o:=Vector3(x+side*(w*.5+.012),y,z)
		_tube(o-Vector3(side*.03,0,0),o,r*.74,r*.70,14,grey(.92),ENAMEL,true,hub,mode)
		_tube(o,o+Vector3(side*.045,0,0),r*.24,r*.20,10,grey(.78),ENAMEL,true,hub,mode)
		for k in spokes:
			var t:=TAU*k/spokes
			var dir:=Vector3(0,cos(t),sin(t))
			_box(o+dir*r*.46+Vector3(side*.014,0,0),Vector3(.03,r*.40,r*.13),grey(1.08),ENAMEL,Basis(Vector3.RIGHT,t),hub,mode)

# The belt is sampled at a constant pitch, so every link slides onto the next.
func _track(x:float,width:float,loop:PackedVector2Array):
	var curve:=Curve2D.new()
	for p in loop:curve.add_point(p)
	curve.add_point(loop[0])
	var length:=curve.get_baked_length()
	var count:=roundi(length/.168)
	var pitch:=length/count
	var points:=PackedVector2Array()
	for i in count+1:points.append(curve.sample_baked(minf(i*pitch,length-.0001)))
	for i in count:
		var p:=points[i]
		var q:=points[(i+1)%count]
		var step:=q-p
		var ang:=atan2(step.x,step.y)
		var turn:=Basis(Vector3.RIGHT,-ang)
		var drive:=step
		var mode:=Vector2(1.,1./pitch)
		var o:=Vector3(x,p.x,p.y)
		_box(o,Vector3(width,.052,pitch*.80),Color(.155,.148,.138),METAL,turn,drive,mode)
		_box(o+turn*Vector3(0,-.036,0),Vector3(width*.86,.038,pitch*.30),RUBBER,NEUTRAL,turn,drive,mode)

func _gear(spec:Dictionary):
	var x:float=spec.track_x
	var w:float=spec.track_w
	var r:float=spec.wheel_r
	var wheels:Array=spec.wheels
	var front:float=spec.front
	var rear:float=spec.rear
	var axle:=r+.088
	var ends:=.70
	for side in [-1.,1.]:
		for z in wheels:_wheel(side*x,axle,z,r,w*.62,spec.spokes)
		_wheel(side*x,ends,front,.285,w*.52,spec.spokes)
		_wheel(side*x,ends,rear,.315,w*.52,8)
		for z in spec.rollers:_wheel(side*x,.98,z,.115,w*.40,3)
		# y / z points, bottom run first, aft, then forward over the rollers.
		var loop:=PackedVector2Array()
		loop.append(Vector2(.050,wheels[0]))
		loop.append(Vector2(.050,wheels.back()))
		for k in 7:
			var a:=lerpf(-.38*PI,.5*PI,k/6.)
			loop.append(Vector2(ends+sin(a)*.355,rear+cos(a)*.355))
		var top:=1.105
		for k in range(1,5):loop.append(Vector2(top-.012-.020*sin(PI*k/5.*3.),lerpf(rear,front,k/5.)))
		for k in 7:
			var a:=lerpf(.5*PI,1.38*PI,k/6.)
			loop.append(Vector2(ends+sin(a)*.33,front+cos(a)*.33))
		_track(side*x,w,loop)

# Slanted plates between two profile polygons, used for the hull tub.
func _prism(profile:PackedVector2Array,half_low:float,half_high:float,y0:float,y1:float,paint:Color):
	var count:=profile.size()
	var c:=Vector3.ZERO
	for p in profile:c+=Vector3(0,p.y,p.x)
	c/=count
	var width:=func(y:float)->float:return lerpf(half_low,half_high,clampf((y-y0)/(y1-y0),0.,1.))
	for i in count:
		var p:=profile[i]
		var q:=profile[(i+1)%count]
		var wp:float=width.call(p.y)
		var wq:float=width.call(q.y)
		var mid:=Vector3(0,(p.y+q.y)*.5,(p.x+q.x)*.5)
		var shade:=1.05 if mid.y>1.1 else .84
		_quad(Vector3(-wp,p.y,p.x),Vector3(wp,p.y,p.x),Vector3(wq,q.y,q.x),Vector3(-wq,q.y,q.x),mid-c,paint*shade)
	for side in [-1.,1.]:
		var ring:=PackedVector3Array()
		for p in profile:ring.append(Vector3(side*width.call(p.y),p.y,p.x))
		_fan(ring,Vector3(side,0,0),paint*.76)

# ----------------------------------------------------------- modern tanks
const TANKS={
	32:{"track_x":1.40,"track_w":.54,"wheel_r":.285,"wheels":[-2.35,-1.42,-.50,.42,1.34,2.26],"rollers":[-1.7,-.4,.9,2.1],
		"front":-3.02,"rear":3.02,"spokes":8,"half":1.68,"length":3.30,"deck":1.22,
		"turret_at":Vector3(0,1.30,-.06),"gun_home":Vector3(0,.42,-1.22),"muzzle":4.55},
	33:{"track_x":1.47,"track_w":.60,"wheel_r":.335,"wheels":[-2.62,-1.78,-.94,-.10,.74,1.58,2.42],"rollers":[-2.0,-.8,.4,1.6],
		"front":-3.30,"rear":3.28,"spokes":5,"half":1.80,"length":3.72,"deck":1.40,
		"turret_at":Vector3(0,1.46,-.16),"gun_home":Vector3(0,.42,-1.36),"muzzle":5.06},
	34:{"track_x":1.42,"track_w":.56,"wheel_r":.355,"wheels":[-2.42,-1.46,-.50,.46,1.42,2.38],"rollers":[-1.6,0.,1.6],
		"front":-3.12,"rear":3.14,"spokes":6,"half":1.74,"length":3.44,"deck":1.24,
		"turret_at":Vector3(0,1.32,-.10),"gun_home":Vector3(0,.43,-1.34),"muzzle":4.66},
	35:{"track_x":1.38,"track_w":.54,"wheel_r":.345,"wheels":[-2.36,-1.42,-.48,.46,1.40,2.34],"rollers":[-1.6,0.,1.6],
		"front":-3.04,"rear":3.06,"spokes":5,"half":1.68,"length":3.32,"deck":1.22,
		"turret_at":Vector3(0,1.30,-.10),"gun_home":Vector3(0,.41,-1.24),"muzzle":4.42}}

func _hull(id:int)->ArrayMesh:
	var s:Dictionary=TANKS[id]
	var L:float=s.length
	var deck:float=s.deck
	var half:float=s.half
	_gear(s)
	var inner:float=s.track_x-s.track_w*.5-.03
	# Tub, glacis and engine deck. Profile is z / y.
	var nose:=.80
	var tub:=PackedVector2Array([
		Vector2(-L+.42,.42),Vector2(-L,nose),Vector2(-L+(1.75 if id==33 else 1.42),deck),
		Vector2(L-.12,deck),Vector2(L,deck-.10),Vector2(L-.06,.62),Vector2(L-.44,.40)])
	_prism(tub,inner,inner,0.,deck,grey(.94))
	# Sponsons over the tracks, leaving the slope of the glacis visible.
	for side in [-1.,1.]:
		var mid:float=side*(inner+half)*.5
		var width:float=half-inner
		_box(Vector3(mid,deck-.055,.55),Vector3(width,.11,2.*L-2.15),grey(1.02))
		_taper(Vector3(mid,deck-.25,-L+.86),Vector2(width,1.05),Vector2(width,.55),.20,Vector2(0,.24),grey(.98))
		# Skirts: rubberised lower edge, plates split into panels.
		var plates:=6 if id==33 else 5
		var span:=(2.*L-1.05)/plates
		for k in plates:
			var z:=-L+.62+span*(k+.5)
			var thick:float=.13 if (id==33 and k<2) or (id==34 and k<4) else .05
			_box(Vector3(side*(half+thick*.4),deck-.30,z),Vector3(thick,.48,span-.03),grey(.99 if k%2 else 1.04))
			_box(Vector3(side*(half+.012),deck-.60,z),Vector3(.026,.20,span-.05),RUBBER*1.15,NEUTRAL)
			if id==34 and k<4 or id==32 and k<4 or id==35 and k<2:
				for j in 3:
					var e:=span/3.
					_box(Vector3(side*(half+.10),deck-.28,z-span*.5+e*(j+.5)),Vector3(.10,.36,e-.05),grey(1.08))
		if id==34:
			# Slat screens guard the engine bay.
			for j in 6:
				_box(Vector3(side*(half+.17),deck-.50+.105*j,L-1.02),Vector3(.022,.026,1.35),STEEL,METAL)
			for j in 4:_box(Vector3(side*(half+.17),deck-.24,L-1.62+.40*j),Vector3(.03,.60,.026),STEEL,METAL)
		# Stowage bins and fuel cells on the shelf.
		if id==33:
			for k in 3:_box(Vector3(side*(half-.24),deck+.10,.55+k*1.02),Vector3(.40,.20,.94),grey(.95))
		else:
			for k in 4:_box(Vector3(side*(half-.23),deck+.09,-.65+k*.92),Vector3(.38,.18,.84),grey(.93+.05*(k%2)))
			var drum:=Vector3(side*.62,deck-.02,L+.22)
			_tube(drum-Vector3(.56,0,0),drum+Vector3(.56,0,0),.265,.265,14,grey(1.02))
			for j in [-.36,.0,.36]:_tube(drum+Vector3(j-.02,0,0),drum+Vector3(j+.02,0,0),.275,.275,14,STEEL,METAL,false)
	# Reactive armour bricks across the upper glacis.
	var slope:=Vector3(0,deck-nose,1.75 if id==33 else 1.42).normalized()
	var normal:=Vector3(0,slope.z,-slope.y)
	var plate:=Basis(Vector3.RIGHT,normal,-slope)
	if id!=33:
		var rows:=4 if id==32 else 3
		var cols:=8 if id==32 else 5
		for r in rows:
			for c in cols:
				var gap:float=2.*inner*.94/cols
				var t:=(r+.62)/(rows+.35)
				var o:=Vector3((c-(cols-1)*.5)*gap,nose,-L).lerp(Vector3((c-(cols-1)*.5)*gap,deck,-L+1.42),t)
				_box(o+normal*.07,Vector3(gap-.045,.13,1.42/(rows+.8)),grey(1.02+.07*((r+c)%2)),ENAMEL,plate)
	else:
		_box(Vector3(0,nose+.24,-L+.72)+normal*.02,Vector3(2.*inner*.96,.05,1.25),grey(1.05),ENAMEL,plate)
	# Splash board, driver hatch, vision blocks, lamps, hooks and tow cables.
	_box(Vector3(0,deck+.05,-L+1.72),Vector3(2.*inner*.9,.12,.05),grey(.88))
	var hatch:=Vector3(.48 if id==33 else 0.,deck+.03,-L+2.02)
	_tube(hatch,hatch+UP*.05,.30,.27,14,grey(.95))
	for j in [-1,0,1]:_box(hatch+Vector3(j*.17,.055,-.27),Vector3(.12,.07,.06),GLASS,NEUTRAL,Basis(UP,-j*.4))
	for side in [-1.,1.]:
		var lamp:=Vector3(side*(inner-.14),nose+.16,-L+.34)
		_tube(lamp,lamp+Vector3(0,0,-.11),.085,.095,10,STEEL,METAL)
		_tube(lamp+Vector3(0,0,-.112),lamp+Vector3(0,0,-.118),.075,.075,10,Color(.70,.68,.55),NEUTRAL)
		_box(Vector3(side*inner*.74,nose-.18,-L+.03),Vector3(.09,.18,.16),STEEL,METAL)
		_box(Vector3(side*inner*.74,.76,L+.03),Vector3(.09,.18,.16),STEEL,METAL)
		_box(Vector3(side*(inner+.18),deck-.20,L-.02),Vector3(.13,.07,.04),Color(.45,.05,.03),.15)
		var cable:=PackedVector3Array()
		for k in 9:cable.append(Vector3(side*(inner-.10-.05*sin(k*1.3)),deck+.05,-.2+k*.34))
		for k in 8:_tube(cable[k],cable[k+1],.022,.022,5,STEEL*.8,METAL,false)
	# Engine louvres and exhaust.
	for j in 9:_box(Vector3(0,deck+.018,L-1.78+j*.155),Vector3(2.*inner*.72,.036,.07),grey(.74))
	for j in 2:
		var fan:=Vector3((j-.5)*1.15,deck+.05,L-.46)
		if id==33:
			_tube(fan,fan+UP*.05,.42,.40,18,grey(.80))
			for k in 6:
				var a:=TAU*k/6.
				_box(fan+UP*.056,Vector3(.70,.012,.03),grey(.60),ENAMEL,Basis(UP,a))
	if id!=33:_box(Vector3(-half-.02,deck-.18,1.35),Vector3(.10,.20,.52),Color(.20,.13,.09),METAL)
	else:for j in 2:_box(Vector3((j-.5)*1.7,deck-.36,L+.02),Vector3(.56,.32,.06),grey(.55))
	# Spare track links, unditching beam, stern plate and jerry cans.
	if id==32 or id==35:
		_tube(Vector3(-1.25,.98,L+.12),Vector3(1.25,.98,L+.12),.105,.105,9,Color(.33,.24,.15),NEUTRAL)
	for j in 5:_box(Vector3((j-2)*.27,.80,-L-.02),Vector3(.23,.17,.07),Color(.17,.16,.15),METAL)
	return _commit()

func _ring_poly(points:Array,y:float,scale:=Vector2.ONE,shift:=0.)->PackedVector3Array:
	var ring:=PackedVector3Array()
	for p in points:ring.append(Vector3(p[0]*scale.x,y,p[1]*scale.y+shift))
	return ring

func _mirror(points:Array)->Array:
	# Half outline from the front centre along +X to the rear centre.
	var all:=points.duplicate()
	for i in range(points.size()-1,-1,-1):
		if absf(points[i][0])>.0001:all.append([-points[i][0],points[i][1]])
	return all

func _grenades(at:Vector3,side:float,count:int,tilt:float=.5):
	for j in count:
		var dir:=Vector3(side*(.42+.10*j),.42,-.85).normalized()
		var p:=at+Vector3(side*.02*j,.10*(j%2),.13*j)
		_tube(p,p+dir*.23,.047,.047,7,grey(.70))

func _cupola(at:Vector3,r:float,h:float):
	_tube(at,at+UP*h,r*1.06,r,16,grey(.97))
	_tube(at+UP*h,at+UP*(h+.045),r*.84,r*.78,16,grey(1.05))
	for j in 7:
		var a:=PI*(j-3)/5.
		var v:=Vector3(sin(a),0,-cos(a))
		_box(at+v*r*1.02+UP*h*.62,Vector3(.13,.075,.055),GLASS,NEUTRAL,Basis(UP,-a))

func _machine_gun(at:Vector3,heavy:float,yaw:float=0.):
	var turn:=Basis(UP,yaw)
	_tube(at-UP*.17,at,.035,.03,6,STEEL,METAL)
	_box(at+turn*Vector3(0,.05,.06),Vector3(.09,.12,.44)*heavy,STEEL*.8,METAL,turn)
	_tube(at+turn*Vector3(0,.07,-.16),at+turn*Vector3(0,.07,-.95*heavy),.021*heavy,.017*heavy,7,STEEL*.75,METAL)
	_box(at+turn*Vector3(.13,.03,.05),Vector3(.13,.17,.24),grey(.8),ENAMEL,turn)

func _whip(at:Vector3,h:float):
	_tube(at,at+UP*.16,.035,.028,6,STEEL,METAL)
	_tube(at+UP*.16,at+UP*h,.011,.006,4,RUBBER,NEUTRAL)

func _turret(id:int)->ArrayMesh:
	var wide:=1.
	match id:
		32:
			# Low cast body wrapped in Kontakt bricks.
			var o:=_mirror([[0.,-1.36],[.62,-1.30],[1.14,-.86],[1.36,-.20],[1.28,.52],[.92,1.06],[0.,1.24]])
			_stack([_ring_poly(o,0.,Vector2(.94,.94)),_ring_poly(o,.24),_ring_poly(o,.50,Vector2(.90,.90)),_ring_poly(o,.70,Vector2(.60,.62),.05)],Vector3(0,.3,0),grey(),ENAMEL,true,PackedFloat32Array([.84,1.,1.08]))
			for side in [-1.,1.]:
				for k in 5:
					var a:=.30+.36*k
					var v:=Vector3(side*sin(a),0,-cos(a))
					for r in 2:
						_box(Vector3(v.x*(1.40-.10*r),.21+.23*r,v.z*(1.36-.10*r)),Vector3(.40,.20,.13),grey(1.03+.06*((k+r)%2)),ENAMEL,Basis(UP,-side*a)*Basis(Vector3.RIGHT,.28))
				_grenades(Vector3(side*1.02,.42,-.62),side,4)
				_box(Vector3(side*1.10,.30,1.00),Vector3(.62,.36,.44),grey(.92),ENAMEL,Basis(UP,-side*.55))
				_flag(Vector3(side*1.62,.33,.36),Vector3(0,0,side*-1.),Vector3(side,0,0),Vector2(.62,.42),"ukraine")
				_box(Vector3(side*1.50,.33,.36),Vector3(.22,.44,.66),grey(.90))
				_number(Vector3(side*1.16,.31,1.29),Vector3(0,0,-side),Vector3(side,0,0),.30)
			_box(Vector3(0,.30,1.42),Vector3(1.5,.32,.38),grey(.90))
			_cupola(Vector3(-.50,.62,.12),.33,.17)
			_cupola(Vector3(.50,.62,.10),.29,.09)
			_machine_gun(Vector3(-.50,.95,-.18),1.15)
			_box(Vector3(.52,.80,-.46),Vector3(.30,.26,.34),grey(.88))
			_box(Vector3(.52,.80,-.635),Vector3(.20,.15,.02),GLASS,NEUTRAL)
			_whip(Vector3(.86,.48,.92),1.9)
			_tube(Vector3(-1.05,.52,1.55),Vector3(1.05,.52,1.55),.085,.085,8,CANVAS,NEUTRAL)
		33:
			# Arrowhead armour, vertical flanks and a deep bustle.
			wide=1.46
			var body:=[[-1.42,-.94],[1.42,-.94],[1.48,.30],[1.40,1.95],[-1.40,1.95],[-1.48,.30]]
			_stack([_ring_poly(body,.02,Vector2(.97,.98)),_ring_poly(body,.36),_ring_poly(body,.78,Vector2(.96,.98))],Vector3(0,.4,.5),grey(),ENAMEL,true,PackedFloat32Array([.86,1.]))
			for side in [-1.,1.]:
				# Two wedges meet in a vertical knife edge beside the mantlet.
				var a:=Vector3(side*.40,.10,-1.02)
				var b:=Vector3(side*1.46,.10,-.86)
				var c:=Vector3(side*.40,.74,-1.02)
				var d:=Vector3(side*1.44,.74,-.86)
				var e0:=Vector3(side*.46,.40,-1.98)
				var e1:=Vector3(side*1.54,.40,-1.24)
				_quad(a,b,e1,e0,Vector3(0,-1,-.6),grey(.78))
				_quad(c,d,e1,e0,Vector3(0,1,-.6),grey(1.08))
				_tri(a,c,e0,Vector3(-side,0,-.2),grey(.82),ENAMEL)
				_tri(b,d,e1,Vector3(side,0,-.2),grey(.95),ENAMEL)
				_box(Vector3(side*1.53,.44,.02),Vector3(.12,.58,1.70),grey(1.03),ENAMEL,Basis(UP,side*.02))
				_grenades(Vector3(side*1.52,.38,1.02),side,4)
				_box(Vector3(side*1.52,.42,1.62),Vector3(.18,.52,.62),grey(.94))
				_flag(Vector3(side*1.606,.45,-.06),Vector3(0,0,-side),Vector3(side,0,0),Vector2(.66,.44),"europe")
				_number(Vector3(side*1.625,.42,1.62),Vector3(0,0,-side),Vector3(side,0,0),.34)
				for j in 5:_box(Vector3(side*.72,.40+.09*(j%3),2.06),Vector3(.05,.05,.14),STEEL,METAL)
			# Basket, sights, hatches.
			_box(Vector3(0,.32,2.18),Vector3(2.5,.05,.46),STEEL,METAL)
			for j in 9:_box(Vector3(-1.2+.3*j,.50,2.40),Vector3(.028,.38,.028),STEEL,METAL)
			_box(Vector3(0,.68,2.40),Vector3(2.46,.03,.03),STEEL,METAL)
			_box(Vector3(-.45,.46,2.16),Vector3(1.2,.24,.34),CANVAS,NEUTRAL)
			_cupola(Vector3(.58,.76,.12),.36,.13)
			_cupola(Vector3(-.60,.76,.22),.33,.08)
			_machine_gun(Vector3(-.60,1.05,-.04),1.)
			_tube(Vector3(.62,.76,-.56),Vector3(.62,1.12,-.56),.15,.15,12,grey(.92))
			_box(Vector3(.62,1.20,-.56),Vector3(.28,.22,.26),grey(.9))
			_box(Vector3(.62,1.20,-.694),Vector3(.18,.13,.02),GLASS,NEUTRAL)
			_box(Vector3(.70,.84,-1.02),Vector3(.44,.20,.46),grey(.95))
			_box(Vector3(.70,.85,-1.255),Vector3(.28,.12,.02),GLASS,NEUTRAL)
			_whip(Vector3(-1.10,.76,1.72),2.1)
			_whip(Vector3(1.10,.76,1.72),1.9)
		34:
			# Welded body with Relikt wedges, rear bin and an overhead screen.
			var o:=_mirror([[0.,-1.26],[.56,-1.26],[1.20,-.62],[1.34,.20],[1.10,1.00],[0.,1.10]])
			_stack([_ring_poly(o,0.,Vector2(.96,.96)),_ring_poly(o,.34),_ring_poly(o,.62,Vector2(.88,.90)),_ring_poly(o,.74,Vector2(.66,.68),.04)],Vector3(0,.35,0),grey(),ENAMEL,true,PackedFloat32Array([.84,1.,1.06]))
			for side in [-1.,1.]:
				for k in 3:
					var a:=.28+.47*k
					var v:=Vector3(side*sin(a),0,-cos(a))
					var q:=Vector3(v.x*(1.50-.05*k),.0,v.z*1.50)
					frame=Transform3D(Basis(UP,-side*a),q)
					var p0:=Vector3(-.36,.06,.06)
					var p1:=Vector3(.36,.06,.06)
					var tip0:=Vector3(-.33,.33,-.34)
					var tip1:=Vector3(.33,.33,-.34)
					var h0:=Vector3(-.33,.66,.22)
					var h1:=Vector3(.33,.66,.22)
					_quad(p0,p1,tip1,tip0,Vector3(0,-1,-.6),grey(.78))
					_quad(tip0,tip1,h1,h0,Vector3(0,1,-.6),grey(1.08))
					_quad(p0,tip0,h0,Vector3(-.33,.3,.30),Vector3(-1,0,0),grey(.86))
					_quad(p1,tip1,h1,Vector3(.33,.3,.30),Vector3(1,0,0),grey(.86))
					frame=Transform3D.IDENTITY
				_grenades(Vector3(side*1.30,.40,-.10),side,5)
				_box(Vector3(side*1.24,.33,.92),Vector3(.44,.50,.72),grey(1.02))
				_flag(Vector3(side*1.472,.35,.92),Vector3(0,0,-side),Vector3(side,0,0),Vector2(.60,.42),"russia")
			_box(Vector3(0,.33,1.62),Vector3(2.1,.52,.92),grey(.97))
			_number(Vector3(0,.33,2.092),Vector3.RIGHT,Vector3.BACK,.34)
			for side in [-1.,1.]:_number(Vector3(side*1.062,.33,1.62),Vector3(0,0,-side),Vector3(side,0,0),.30)
			_cupola(Vector3(-.46,.70,.10),.34,.14)
			_cupola(Vector3(.48,.70,.14),.30,.08)
			_tube(Vector3(-.46,.86,-.36),Vector3(-.46,1.06,-.36),.13,.13,10,grey(.9))
			_box(Vector3(-.46,1.12,-.36),Vector3(.26,.20,.26),grey(.9))
			_box(Vector3(-.46,1.12,-.495),Vector3(.17,.12,.02),GLASS,NEUTRAL)
			_box(Vector3(.55,.82,-.58),Vector3(.38,.26,.40),grey(.93))
			_box(Vector3(.55,.82,-.785),Vector3(.25,.15,.02),GLASS,NEUTRAL)
			_machine_gun(Vector3(.12,1.02,.24),1.1)
			_whip(Vector3(-.86,.62,1.24),2.0)
			# Anti-drone frame.
			for x in [-1.16,1.16]:
				for z in [-.86,1.46]:_tube(Vector3(x*.86,.56,z*.92),Vector3(x,1.60,z),.024,.024,5,STEEL,METAL)
			for j in 11:
				_box(Vector3(-1.2+.24*j,1.61,.30),Vector3(.016,.016,2.42),STEEL,METAL)
				_box(Vector3(0,1.62,-.90+.24*j),Vector3(2.42,.016,.016),STEEL,METAL)
		35:
			# Rounded casting under a bolted wedge, with missiles on the roof.
			var o:=_mirror([[0.,-1.30],[.70,-1.18],[1.22,-.66],[1.32,.08],[1.10,.82],[.56,1.22],[0.,1.30]])
			_stack([_ring_poly(o,0.,Vector2(.95,.95)),_ring_poly(o,.26),_ring_poly(o,.52,Vector2(.90,.91)),_ring_poly(o,.70,Vector2(.62,.66),.06),_ring_poly(o,.76,Vector2(.34,.38),.08)],Vector3(0,.3,0),grey(),ENAMEL,true,PackedFloat32Array([.84,1.,1.06,1.1]))
			for side in [-1.,1.]:
				for k in 2:
					var a:=.36+.56*k
					var v:=Vector3(side*sin(a),0,-cos(a))
					_box(Vector3(v.x*1.42,.34,v.z*1.42),Vector3(.74,.50,.20),grey(1.05),ENAMEL,Basis(UP,-side*a)*Basis(Vector3.RIGHT,.34))
				_grenades(Vector3(side*1.24,.36,-.18),side,4)
				_box(Vector3(side*1.32,.28,.62),Vector3(.30,.38,.80),grey(.96))
				_flag(Vector3(side*1.482,.30,.62),Vector3(0,0,-side),Vector3(side,0,0),Vector2(.62,.38),"dprk")
				_number(Vector3(side*.99,.32,1.30),Vector3(0,0,-side),Vector3(side,0,0),.28)
				_box(Vector3(side*.82,.32,1.30),Vector3(.32,.36,.50),grey(.92))
			_box(Vector3(0,.42,1.40),Vector3(1.4,.30,.34),grey(.9))
			_cupola(Vector3(-.46,.68,.16),.34,.15)
			_cupola(Vector3(.46,.68,.18),.30,.08)
			_machine_gun(Vector3(.46,1.06,-.08),1.4)
			# Twin light missile tubes and searchlight.
			for j in 2:_tube(Vector3(-.92-.16*j,.92,.62),Vector3(-.92-.16*j,1.02,-.66),.062,.062,8,grey(.86))
			_box(Vector3(-1.0,.80,.12),Vector3(.14,.22,.22),STEEL,METAL)
			_tube(Vector3(.62,.60,-1.02),Vector3(.62,.62,-1.26),.17,.19,14,grey(.9))
			_tube(Vector3(.62,.62,-1.262),Vector3(.62,.62,-1.27),.16,.16,14,Color(.30,.30,.28),NEUTRAL)
			_whip(Vector3(.70,.62,.96),1.8)
	return _commit()

func _gun(id:int)->ArrayMesh:
	var reach:float=TANKS[id].muzzle
	var r:=.088 if id==33 else .082
	_box(Vector3(0,.0,-.02),Vector3(.84 if id==33 else .66,.50 if id==33 else .42,.52),grey(.96))
	_tube(Vector3(0,0,-.28),Vector3(0,0,-.66),.21,.15,14,grey(.92))
	var tip:=-reach
	_tube(Vector3(0,0,-.60),Vector3(0,0,tip),r*1.24,r,14,grey(.98))
	# Thermal sleeve segments and fume extractor.
	for j in 5:
		var z:=-.95-(reach-1.35)*j/5.
		_tube(Vector3(0,0,z),Vector3(0,0,z-.05),r*1.42,r*1.42,14,grey(.80))
	var mid:=-(reach*.56)
	_tube(Vector3(0,0,mid+.32),Vector3(0,0,mid+.22),r*1.2,r*1.72,14,grey(1.04))
	_tube(Vector3(0,0,mid+.22),Vector3(0,0,mid-.30),r*1.72,r*1.72,14,grey(1.04))
	_tube(Vector3(0,0,mid-.30),Vector3(0,0,mid-.40),r*1.72,r*1.2,14,grey(1.04))
	_tube(Vector3(0,0,tip+.10),Vector3(0,0,tip),r*1.22,r*1.22,14,grey(.72))
	_tube(Vector3(0,0,tip-.001),Vector3(0,0,tip-.004),r*.72,r*.72,12,Color(.02,.02,.02),NEUTRAL)
	_tube(Vector3(.24,.02,-.26),Vector3(.24,.02,-.62),.028,.022,7,STEEL*.7,METAL)
	return _commit()

# --------------------------------------------------------------- warships
# Stations run from the stem to the transom: z, deck half beam, waterline half
# beam, deck height. All ships float with y = 0 on the surface.
const SHIPS={
	28:{"length":22.,"beam":4.7,"deck":1.45,"bow":2.35,"fore":Vector3(0,1.62,-5.5),"aft":Vector3(0,1.55,5.9),
		"gun_home":Vector3(0,.62,-.30),"muzzle":2.55,"flag":"pla","mast":8.1,"funnel":Vector3(0,1.9,9.6),"eye":4.7,"core":1.5},
	29:{"length":37.,"beam":6.4,"deck":2.25,"bow":3.85,"fore":Vector3(0,2.92,-10.6),"aft":Vector3(0,2.42,9.2),
		"gun_home":Vector3(0,.88,-.52),"muzzle":4.10,"flag":"pla","mast":12.6,"funnel":Vector3(0,6.6,3.2),"eye":7.2,"core":2.2},
	30:{"length":23.,"beam":4.9,"deck":1.55,"bow":2.45,"fore":Vector3(0,1.78,-5.9),"aft":Vector3(0,1.62,6.3),
		"gun_home":Vector3(0,.64,-.28),"muzzle":2.60,"flag":"roc","mast":8.6,"funnel":Vector3(0,4.1,2.6),"eye":4.8,"core":1.5},
	31:{"length":38.,"beam":6.5,"deck":2.20,"bow":3.95,"fore":Vector3(0,2.96,-11.2),"aft":Vector3(0,2.38,9.7),
		"gun_home":Vector3(0,.88,-.50),"muzzle":4.00,"flag":"roc","mast":12.9,"funnel":Vector3(0,6.9,2.1),"eye":7.2,"core":2.2}}
const HULL_RED:=Color(.30,.095,.065)
const DECK:=Color(.30,.315,.30)

func _beam_at(t:float)->float:
	# t = 0 at the stem, 1 at the stern.
	return pow(clampf(t/.42,0.,1.),.62)*(1.-.16*smoothstep(.62,1.,t))

func _deck_at(s:Dictionary,z:float)->float:
	var t:float=z/s.length+.5
	return lerpf(s.deck,s.bow,pow(clampf(1.-t/.46,0.,1.),1.55))

func _edge(s:Dictionary,z:float)->float:
	return s.beam*.5*_beam_at(z/s.length+.5)

func _ship_hull(id:int)->ArrayMesh:
	var s:Dictionary=SHIPS[id]
	var L:float=s.length
	var heavy:=id in Fleet.HEAVY_SHIPS
	var stations:=26
	var prev:=[]
	for i in stations+1:
		var t:=float(i)/stations
		var z:float=(t-.5)*L
		var b:float=s.beam*.5*_beam_at(t)
		var flare:float=lerpf(.52,.93,clampf(t/.40,0.,1.))
		var rake:float=1.5*pow(1.-clampf(t/.16,0.,1.),2.)*(1.4 if heavy else 1.)
		var y:=_deck_at(s,z)
		var row:=[Vector3(0,-1.15,z+rake*1.5),Vector3(b*flare*.82,-.72,z+rake*1.1),Vector3(b*flare,.0,z+rake*.72),
			Vector3(b*lerpf(flare,1.,.22),.24,z+rake*.58),Vector3(b*lerpf(flare,1.,.62),lerpf(.24,y,.55),z+rake*.28),Vector3(b,y,z),Vector3(b,y+(.42 if t<.30 else .10),z)]
		if i>0:
			for side in [-1.,1.]:
				var m:=Vector3(side,1.,1.)
				for k in 6:
					var paint:=grey(1.) if k>=3 else (Color(.05,.05,.05) if k==2 else HULL_RED)
					var tag:=ENAMEL if k>=3 else NEUTRAL
					_quad(prev[k]*m,row[k]*m,row[k+1]*m,prev[k+1]*m,Vector3(side,.05,-.35 if t<.4 else 0.),paint*(.92 if k==3 else 1.),tag)
				# Inner face of the bulwark.
				_quad(prev[5]*m*Vector3(.96,1,1),row[5]*m*Vector3(.96,1,1),row[6]*m*Vector3(.985,1,1),prev[6]*m*Vector3(.985,1,1),Vector3(-side,0,0),grey(.82))
			_quad(prev[5]*Vector3(-1,1,1),row[5]*Vector3(-1,1,1),row[5],prev[5],UP,DECK,NEUTRAL)
			if i==stations:
				var stern:=PackedVector3Array()
				for k in 7:stern.append(row[k])
				for k in range(6,-1,-1):stern.append(row[k]*Vector3(-1,1,1))
				_fan(stern,Vector3.BACK,grey(.9))
		prev=row
	_rails(s)
	if heavy:_superstructure(id,s)
	else:_wheelhouse(id,s)
	_deck_gear(id,s)
	# Large pennant numbers under the bow.
	for side in [-1.,1.]:
		var z:float=-L*.5+L*(.24 if heavy else .27)
		var b:=_edge(s,z)
		var ahead:=_edge(s,z-.8)
		var along:=Vector3(side*(ahead-b),0,-.8).normalized()
		var h:=1.20 if heavy else .78
		var y:=_deck_at(s,z)*.62
		var right:Vector3=along*side
		var out:Vector3=(right.cross(UP)+Vector3.DOWN*.16).normalized()
		_number(Vector3(side*(b*(.985 if heavy else .97)+.075),y,z),right,out,h)
	return _commit()

func _rails(s:Dictionary):
	var L:float=s.length
	var z:=-L*.18
	var last:=[]
	while z<=L*.48:
		var b:=_edge(s,z)-.10
		var y:=_deck_at(s,z)
		for side in [-1.,1.]:
			_box(Vector3(side*b,y+.46,z),Vector3(.045,.92,.045),grey(.9))
			if not last.is_empty():
				for h in [.48,.90]:
					_tube(Vector3(side*last[0],last[1]+h,last[2]),Vector3(side*b,y+h,z),.018,.018,4,grey(.86),ENAMEL,false)
		last=[b,y,z]
		z+=1.45

func _windows(at:Vector3,right:Vector3,out:Vector3,count:int,gap:float,size:Vector2):
	for j in count:
		var o:=at+right*((j-(count-1)*.5)*gap)+out*.02
		_quad(o-right*size.x*.5-UP*size.y*.5,o+right*size.x*.5-UP*size.y*.5,o+right*size.x*.5+UP*size.y*.5,o-right*size.x*.5+UP*size.y*.5,out,GLASS,NEUTRAL)

func _portholes(at:Vector3,right:Vector3,out:Vector3,count:int,gap:float):
	for j in count:
		var o:=at+right*((j-(count-1)*.5)*gap)
		_tube(o,o+out*.03,.17,.16,10,grey(.7))
		_tube(o+out*.031,o+out*.036,.125,.125,10,GLASS,NEUTRAL)

func _mast(base:Vector3,top:float,flag:String,big:bool):
	var spread:=.62 if big else .34
	var peak:=Vector3(base.x,top,base.z+.35)
	for v in [Vector3(0,0,-1.),Vector3(.87,0,.6),Vector3(-.87,0,.6)]:
		_tube(base+v*spread,peak+v*.05,.075 if big else .05,.035,6,grey(.95))
	for k in range(1,5):
		var y:=lerpf(base.y,top,k/5.)
		var r:=lerpf(spread,.05,k/5.)
		_box(Vector3(base.x,y,base.z+.35*k/5.),Vector3(r*2.1,.045,r*1.9),grey(.85))
	# Yard, halyards, lamps and a surface search radar.
	var yard:=lerpf(base.y,top,.72)
	var span:=2.5 if big else 1.5
	_tube(Vector3(-span,yard,base.z+.25),Vector3(span,yard,base.z+.25),.035,.035,5,grey(.9))
	for side in [-1.,1.]:_tube(Vector3(side*span*.92,yard,base.z+.25),Vector3(side*span*.40,base.y+.3,base.z+.7),.010,.010,3,RUBBER,NEUTRAL,false)
	var dish:=lerpf(base.y,top,.86)
	_tube(Vector3(0,dish,base.z+.05),Vector3(0,dish+.24,base.z+.05),.07,.07,8,grey(.8))
	_box(Vector3(0,dish+.34,base.z+.05),Vector3(1.55 if big else .95,.24,.14),grey(.95),ENAMEL,Basis(UP,.5))
	_flag(Vector3(.0,yard-.72 if big else yard-.52,base.z+1.05 if big else base.z+.85),Vector3(0,0,-1),Vector3(1,0,0),Vector2(1.50,1.0) if big else Vector2(1.05,.70),flag)
	_flag(Vector3(-.01,yard-.72 if big else yard-.52,base.z+1.05 if big else base.z+.85),Vector3(0,0,1),Vector3(-1,0,0),Vector2(1.50,1.0) if big else Vector2(1.05,.70),flag)
	_tube(Vector3(0,top,base.z+.35),Vector3(0,top+1.3,base.z+.35),.015,.008,4,RUBBER,NEUTRAL)

func _wheelhouse(id:int,s:Dictionary):
	var y:float=s.deck
	var roc:=id==30
	var z:=-1.1 if roc else -.5
	# Engine casing, wheelhouse, open bridge with a screen.
	_taper(Vector3(0,y,z+2.1),Vector2(2.9,7.4),Vector2(2.6,7.0),1.05,Vector2.ZERO,grey(.98))
	_taper(Vector3(0,y,z-.7),Vector2(2.9,3.3),Vector2(2.6,2.7),2.35,Vector2(0,.15),grey(1.02))
	_windows(Vector3(0,y+1.72,z-2.16),Vector3.RIGHT,Vector3(0,.12,-1),5,.46,Vector2(.34,.42))
	for side in [-1.,1.]:
		_windows(Vector3(side*1.36,y+1.72,z-.75),Vector3(0,0,1),Vector3(side,.06,0),4,.56,Vector2(.40,.40))
		_portholes(Vector3(side*1.40,y+.60,z+3.0),Vector3(0,0,1),Vector3(side,0,0),5,1.1)
		_box(Vector3(side*1.26,y+2.62,z-.55),Vector3(.06,.62,2.5),grey(1.))
		_box(Vector3(side*1.5,y+1.25,z+4.7),Vector3(.44,.44,1.05),Color(.60,.20,.07),NEUTRAL)
		var ring:=Vector3(side*1.47,y+.92,z+.9)
		_tube(ring,ring+Vector3(side*.08,0,0),.32,.32,14,Color(.72,.22,.07),NEUTRAL)
		_tube(ring,ring+Vector3(side*.085,0,0),.18,.18,12,grey(.9))
	_box(Vector3(0,y+2.62,z-1.82),Vector3(2.52,.62,.06),grey(1.))
	_box(Vector3(0,y+2.62,z-.10),Vector3(.9,.5,.5),grey(.86))
	_tube(Vector3(.75,y+2.35,z+.2),Vector3(.75,y+3.05,z+.2),.16,.20,10,grey(.9))
	_tube(Vector3(.75,y+3.05,z+.2),Vector3(.75,y+3.05,z-.06),.20,.20,12,grey(.8))
	_mast(Vector3(0,y+(2.35 if roc else 1.05),z+(1.0 if roc else 1.35)),s.mast,s.flag,false)
	if roc:
		_tube(Vector3(0,y+1.0,2.6),Vector3(0,y+2.55,2.75),.46,.40,14,grey(.96))
		_tube(Vector3(0,y+2.32,2.73),Vector3(0,y+2.56,2.75),.43,.41,14,Color(.06,.06,.06),NEUTRAL)
	else:
		# Two torpedo-boat style exhausts on the quarters.
		for side in [-1.,1.]:_tube(Vector3(side*1.75,y-.25,8.2),Vector3(side*1.9,y-.35,9.5),.16,.16,9,Color(.12,.09,.07),METAL)

func _superstructure(id:int,s:Dictionary):
	var y:float=s.deck
	var roc:=id==31
	var z:=-5.4 if roc else -4.9
	# Deckhouse, two bridge tiers and wings.
	_taper(Vector3(0,y,z+5.4),Vector2(4.3,14.8),Vector2(4.1,14.4),2.15,Vector2.ZERO,grey(.97))
	_taper(Vector3(0,y+2.15,z+.2),Vector2(4.2,5.2),Vector2(3.9,4.5),2.10,Vector2(0,.25),grey(1.02))
	_taper(Vector3(0,y+4.25,z+.5),Vector2(3.4,3.2),Vector2(3.1,2.8),1.45 if roc else 1.15,Vector2(0,.15),grey(1.04))
	_windows(Vector3(0,y+3.60,z-2.13),Vector3.RIGHT,Vector3(0,.10,-1),7,.50,Vector2(.38,.50))
	for side in [-1.,1.]:
		_windows(Vector3(side*2.0,y+3.60,z-.1),Vector3(0,0,1),Vector3(side,.06,0),4,.72,Vector2(.52,.48))
		_portholes(Vector3(side*2.10,y+1.25,z+4.2),Vector3(0,0,1),Vector3(side,0,0),8,1.45)
		_portholes(Vector3(side*2.05,y+2.6,z+.3),Vector3(0,0,1),Vector3(side,0,0),2,1.5)
		# Bridge wing with a machine gun, boats and rafts.
		_box(Vector3(side*2.45,y+4.18,z-.2),Vector3(1.3,.10,1.8),grey(.9))
		_box(Vector3(side*3.06,y+4.62,z-.2),Vector3(.06,.85,1.8),grey(1.))
		_box(Vector3(side*2.45,y+4.62,z-1.08),Vector3(1.28,.85,.06),grey(1.))
		_machine_gun(Vector3(side*2.6,y+5.05,z-.4),1.5)
		_boat(Vector3(side*2.45,y+2.75,z+6.6))
		for k in 3:_box(Vector3(side*2.22,y+1.0,z+9.3+k*1.15),Vector3(.22,1.0,.85),Color(.56,.19,.07) if k==1 else grey(.8),NEUTRAL if k==1 else ENAMEL)
		var ring:=Vector3(side*2.13,y+1.0,z+1.1)
		_tube(ring,ring+Vector3(side*.10,0,0),.40,.40,16,Color(.74,.23,.07),NEUTRAL)
		_tube(ring,ring+Vector3(side*.105,0,0),.24,.24,14,grey(.9))
		# Signal lamps.
		_tube(Vector3(side*1.35,y+5.5,z-.7),Vector3(side*1.35,y+6.1,z-.7),.07,.07,7,grey(.8))
		_tube(Vector3(side*1.35,y+6.25,z-.55),Vector3(side*1.35,y+6.25,z-.95),.24,.26,14,grey(.86))
	# Rangefinder over the bridge.
	var top:=y+(5.7 if roc else 5.4)
	_tube(Vector3(0,top,z+.2),Vector3(0,top+.5,z+.2),.42,.36,14,grey(.94))
	_tube(Vector3(-1.25,top+.66,z+.2),Vector3(1.25,top+.66,z+.2),.15,.15,10,grey(.9))
	_mast(Vector3(0,y+4.25,z+2.7),s.mast,s.flag,true)
	# Funnel with a dark cap and a national band.
	var fz:float=s.funnel.z
	var width:=1.05 if roc else .92
	for pair in [[y+2.1,y+4.2,1.,.96],[y+4.2,y+4.62,1.0,1.0]]:
		var rings:=[]
		for k in 2:
			var ring:=PackedVector3Array()
			for j in 18:
				var a:=TAU*j/18.
				ring.append(Vector3(cos(a)*width*pair[2+k],pair[k],fz+sin(a)*width*1.55*pair[2+k]+(pair[k]-y)*.10))
			rings.append(ring)
		var cap:bool=pair[0]>y+3.
		_stack(rings,Vector3(0,(pair[0]+pair[1])*.5,fz+.3),Color(.06,.06,.06) if cap else grey(.99),NEUTRAL if cap else ENAMEL)
	for side in [-1.,1.]:
		_star(Vector3(side*(width+.04),y+3.25,fz+.32),Vector3(0,0,-side),Vector3(side,0,0),.52,Color(.80,.09,.07) if not roc else WHITE,5 if not roc else 12,.42 if not roc else .56)
	# Ventilators.
	for k in 4:
		var v:=Vector3((-1. if k%2 else 1.)*1.35,y+2.15,fz+2.2+k*.9)
		_tube(v,v+UP*.75,.16,.16,8,grey(.95))
		_tube(v+UP*.75,v+Vector3(0,.95,-.22),.18,.27,10,grey(.95))

func _boat(o:Vector3):
	var rows:=[]
	for i in 7:
		var t:=i/6.
		var w:float=.52*sin(PI*clampf(.12+.80*t,0.,1.))
		var z:=(t-.5)*3.4
		rows.append([Vector3(0,-.30,z),Vector3(w*.8,-.12,z),Vector3(w,.34,z)])
	for i in 6:
		for side in [-1.,1.]:
			var m:=Vector3(side,1,1)
			for k in 2:_quad(o+rows[i][k]*m,o+rows[i+1][k]*m,o+rows[i+1][k+1]*m,o+rows[i][k+1]*m,Vector3(side,-.3,0),WHITE*.80,NEUTRAL)
		_quad(o+rows[i][2]*Vector3(-1,1,1),o+rows[i+1][2]*Vector3(-1,1,1),o+rows[i+1][2],o+rows[i][2],UP,CANVAS,NEUTRAL)
	for z in [-1.15,1.15]:
		var foot:=o+Vector3(-signf(o.x)*.45,-.55,z)
		_tube(foot,o+Vector3(-signf(o.x)*.30,.95,z),.05,.05,6,grey(.9))
		_tube(o+Vector3(-signf(o.x)*.30,.95,z),o+Vector3(signf(o.x)*.20,1.12,z),.045,.04,6,grey(.9))

func _deck_gear(id:int,s:Dictionary):
	var L:float=s.length
	var heavy:=id in Fleet.HEAVY_SHIPS
	var k:=1.5 if heavy else 1.
	# Anchor windlass, bollards, hatches, jack staff and ensign.
	var bz:=-L*.5+L*.12
	var by:=_deck_at(s,bz)
	_tube(Vector3(-.42*k,by+.22*k,bz),Vector3(.42*k,by+.22*k,bz),.15*k,.15*k,10,STEEL,METAL)
	_box(Vector3(0,by+.10*k,bz),Vector3(.7*k,.20*k,.36*k),grey(.8))
	for side in [-1.,1.]:
		for z in [-L*.31,-L*.05,L*.28,L*.42]:
			var b:=_edge(s,z)-.34*k
			for d in [-.14,.14]:_tube(Vector3(side*b,_deck_at(s,z),z+d*k),Vector3(side*b,_deck_at(s,z)+.24*k,z+d*k),.055*k,.065*k,7,STEEL,METAL)
	for z in [-L*.24,L*.16,L*.33]:
		if heavy and z>-1. and z<8.:continue
		_box(Vector3(.0,_deck_at(s,z)+.07*k,z),Vector3(.75*k,.14*k,.75*k),grey(.9))
	# Gun platforms.
	for mount in [s.fore,s.aft]:
		var base:=_deck_at(s,mount.z)
		_tube(Vector3(0,base-.05,mount.z),Vector3(0,mount.y,mount.z),(1.55 if heavy else .92),(1.55 if heavy else .92),20,grey(.92))
		for j in 5:
			var a:=TAU*j/5.+.4
			var o:=Vector3(cos(a)*(2.0 if heavy else 1.35),base+.16*k,mount.z+sin(a)*(2.0 if heavy else 1.35))
			if absf(o.x)<_edge(s,o.z)-.3:_box(o,Vector3(.42,.32,.30)*k,Color(.24,.26,.18),NEUTRAL,Basis(UP,a))
	# Depth charge racks, smoke pots.
	var stern:=L*.5-1.0*k
	var sy:=_deck_at(s,stern)
	for side in [-1.,1.]:
		var x:float=side*s.beam*.24
		for h in [.12,.62]:_box(Vector3(x-.30*k,sy+h*k,stern-.6*k),Vector3(.05,.05,2.2*k),STEEL,METAL)
		for h in [.12,.62]:_box(Vector3(x+.30*k,sy+h*k,stern-.6*k),Vector3(.05,.05,2.2*k),STEEL,METAL)
		for j in (5 if heavy else 3):
			var o:=Vector3(x,sy+.32*k,stern-1.4*k+j*.52*k)
			_tube(o-Vector3(.26*k,0,0),o+Vector3(.26*k,0,0),.21*k,.21*k,11,Color(.20,.215,.20),NEUTRAL)
	var pole:=Vector3(0,_deck_at(s,L*.49),L*.49)
	_tube(pole,pole+Vector3(0,2.4*k,.5*k),.03*k,.02*k,5,grey(.9))
	var flag:=pole+Vector3(0,1.95*k,1.1*k)
	_flag(flag,Vector3(0,0,-1),Vector3(1,0,0),Vector2(1.35,.9)*k,s.flag)
	_flag(flag-Vector3(.015,0,0),Vector3(0,0,1),Vector3(-1,0,0),Vector2(1.35,.9)*k,s.flag)

func _mount(id:int)->ArrayMesh:
	if id in Fleet.LIGHT_SHIPS:
		_tube(Vector3(0,-.06,0),Vector3(0,.34,0),.52,.38,14,grey(.94))
		_box(Vector3(0,.44,.18),Vector3(.86,.16,.92),grey(.9))
		for side in [-1.,1.]:
			_box(Vector3(side*.44,.62,-.06),Vector3(.09,.46,.62),grey(.98))
			_box(Vector3(side*.62,.36,.44),Vector3(.32,.08,.34),STEEL,METAL)
			_box(Vector3(side*.62,.62,.62),Vector3(.32,.42,.07),CANVAS,NEUTRAL)
			# Two-panel shield leaves a slot for the barrels.
			var a:=Vector3(side*.24,.22,-.56)
			var b:=Vector3(side*1.02,.22,-.30)
			_quad(a,b,b+Vector3(0,1.0,.16),a+Vector3(0,1.12,.12),Vector3(side*.3,.1,-1),grey(1.05))
			_quad(a+Vector3(0,0,.05),b+Vector3(0,0,.05),b+Vector3(0,1.0,.21),a+Vector3(0,1.12,.17),Vector3(-side*.3,-.1,1),grey(.78))
	else:
		# Curved gun house, open at the back.
		_tube(Vector3(0,-.10,0),Vector3(0,.30,0),1.32,1.22,20,grey(.90))
		var o:=[[-1.12,-.92],[-.72,-1.22],[.72,-1.22],[1.12,-.92],[1.22,.62],[-1.22,.62]]
		var low:=_ring_poly(o,.28)
		var mid:=_ring_poly(o,1.20,Vector2(.98,.98))
		var high:=_ring_poly(o,1.86,Vector2(.78,.74),-.05)
		_stack([low,mid,high],Vector3(0,1.,-.2),grey(1.02),ENAMEL,true,PackedFloat32Array([.97,1.06]))
		_box(Vector3(0,.98,.70),Vector3(1.9,1.25,.18),grey(.55))
		for side in [-1.,1.]:
			_box(Vector3(side*1.18,.96,-.30),Vector3(.06,.34,.40),grey(.84))
			_box(Vector3(side*.62,1.42,-1.10),Vector3(.22,.16,.08),GLASS,NEUTRAL)
			_box(Vector3(side*.72,.55,1.05),Vector3(.44,.50,.34),grey(.9))
	return _commit()

func _naval_gun(id:int)->ArrayMesh:
	var tip:float=SHIPS[id].muzzle
	if id in Fleet.LIGHT_SHIPS:
		_box(Vector3(0,0,.18),Vector3(.56,.26,.82),STEEL,METAL)
		for side in [-1.,1.]:
			var x:float=side*.15
			_tube(Vector3(x,0,-.20),Vector3(x,0,-tip*.52),.068,.052,9,grey(.75))
			_tube(Vector3(x,0,-tip*.52),Vector3(x,0,-tip+.20),.040,.036,8,STEEL*.8,METAL)
			_tube(Vector3(x,0,-tip+.22),Vector3(x,0,-tip),.040,.072,9,STEEL*.7,METAL)
			_box(Vector3(x,.25,.12),Vector3(.09,.32,.24),Color(.42,.35,.14),METAL)
	else:
		_box(Vector3(0,0,-.10),Vector3(.62,.52,.90),grey(.86))
		_tube(Vector3(0,0,-.50),Vector3(0,0,-1.05),.22,.17,14,grey(.92))
		_tube(Vector3(0,0,-1.0),Vector3(0,0,-tip),.130,.092,14,grey(.98))
		_tube(Vector3(0,.20,-.3),Vector3(0,.20,-1.35),.075,.075,9,STEEL,METAL)
		_tube(Vector3(0,0,-tip+.22),Vector3(0,0,-tip),.115,.125,12,grey(.78))
		_tube(Vector3(0,0,-tip-.001),Vector3(0,0,-tip-.004),.066,.066,10,Color(.02,.02,.02),NEUTRAL)
	return _commit()

# ---------------------------------------------------------------- access
static func parts(id:int)->Array:
	if cache.has(id):return cache[id]
	var kit=load("res://armory.gd").new()
	if Fleet.naval(id):cache[id]=[kit._ship_hull(id),kit._mount(id),kit._naval_gun(id)]
	else:cache[id]=[kit._hull(id),kit._turret(id),kit._gun(id)]
	return cache[id]

static func layout(id:int)->Dictionary:
	return SHIPS[id] if Fleet.naval(id) else TANKS[id]

# A small quadcopter carrying a charge, one draw.
static func drone()->ArrayMesh:
	if cache.has("drone"):return cache.drone
	var kit=load("res://armory.gd").new()
	kit._box(Vector3.ZERO,Vector3(.22,.10,.34),Color(.10,.10,.10),NEUTRAL)
	kit._tube(Vector3(0,-.12,.12),Vector3(0,-.12,-.30),.06,.035,9,Color(.26,.25,.17),NEUTRAL)
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var p:=Vector3(x*.30,.05,z*.30)
			kit._tube(Vector3.ZERO,p,.018,.018,5,Color(.09,.09,.09),NEUTRAL,false)
			kit._tube(p,p+UP*.05,.03,.03,7,STEEL,METAL)
			kit._tube(p+UP*.055,p+UP*.060,.17,.17,14,Color(.20,.20,.20),NEUTRAL)
	cache.drone=kit._commit()
	return cache.drone
