extends RefCounted
# Convex visual proxies live in model space, independent of visible LOD.
# Each part has a separate transform. These are artistic gameplay volumes.
const Fleet=preload("res://fleet.gd")
const LABEL=["车体","炮塔","行走机构"]
const OUTCOME=["跳弹","未贯穿","部分贯穿","贯穿"]
# All profiles share this abstract game bonus, independently of mesh scale.
enum Face { FRONT, LEFT, RIGHT, REAR, FLAT }
const FACE_LABEL=["正面","左侧","右侧","背面","顶底面"]
const SHIELD=[1.38,1.,1.,.70,1.]
const LOSS=[.82,1.,1.,1.22,1.]
var body:Array[Plane]=[]
var top:Array[Plane]=[]
var tread:Array[Plane]=[]
var top_center:Vector3
var body_center:=Vector3(0,.985,0)
# Generated profiles describe the hull as several convex prisms:
# [planes, centre, region]. Every gun mount carries one more prism.
var volumes:=[]
var mount:Array[Plane]=[]
var mount_center:=Vector3.ZERO

static func _add(planes:Array[Plane],normal:Vector3,extent:float):
	planes.append(Plane(normal.normalized(),extent/normal.length()))

static func _shell(planes:Array[Plane],w:float,h:float,d:float,cut:float,bevel:float):
	planes.clear()
	_add(planes,Vector3.UP,h)
	_add(planes,Vector3.DOWN,h)
	for side in [-1.,1.]:
		_add(planes,Vector3(side,0,0),w)
		_add(planes,Vector3(0,0,side),d)
		_add(planes,Vector3(0,1,side),d+h-bevel)
		_add(planes,Vector3(side,1,0),w+h-bevel*.57)
		_add(planes,Vector3(0,-1,side),d+h-.16)
		for sign_z in [-1.,1.]:
			_add(planes,Vector3(side,0,sign_z),d+w-cut)

# Vertical walls around a convex outline (x, z), closed at two heights.
static func _prism(outline:Array,y0:float,y1:float)->Array:
	var planes:Array[Plane]=[]
	var center:=Vector2.ZERO
	for p:Vector2 in outline:center+=p
	center/=outline.size()
	var half:=(y1-y0)*.5
	_add(planes,Vector3.UP,half)
	_add(planes,Vector3.DOWN,half)
	for i in outline.size():
		var a:Vector2=outline[i]-center
		var b:Vector2=outline[(i+1)%outline.size()]-center
		var n:=(b-a).orthogonal().normalized()
		if n.dot(a)<0.:n=-n
		planes.append(Plane(Vector3(n.x,0,n.y),n.dot(a)))
	return [planes,Vector3(center.x,(y0+y1)*.5,center.y)]

static func _mirrored(half:Array)->Array:
	var all:=half.duplicate()
	for i in range(half.size()-1,-1,-1):
		if half[i].x>.001:all.append(Vector2(-half[i].x,half[i].y))
	return all

func _warship(id:int):
	var s:Dictionary=preload("res://armory.gd").layout(id)
	var L:float=s.length*.5
	var b:float=s.beam*.5
	var heavy:=id in Fleet.HEAVY_SHIPS
	var plan:=_mirrored([Vector2(0,-L),Vector2(b*.56,-L*.78),Vector2(b*.87,-L*.46),Vector2(b,-L*.12),Vector2(b,L*.36)])
	volumes.append(_prism(plan,-.9,lerpf(s.deck,s.bow,.42))+[0])
	# Engine rooms and rudders on either quarter count as the drive train.
	for side in [-1.,1.]:
		volumes.append(_prism([Vector2(0,L*.36),Vector2(side*b*.99,L*.36),Vector2(side*b*.86,L),Vector2(0,L)],-.9,s.deck)+[2])
	if heavy:
		volumes.append(_prism([Vector2(-2.1,-7.),Vector2(2.1,-7.),Vector2(2.1,7.9),Vector2(-2.1,7.9)],s.deck,s.deck+2.2)+[0])
		volumes.append(_prism([Vector2(-1.9,-7.),Vector2(1.9,-7.),Vector2(1.9,-2.4),Vector2(-1.9,-2.4)],s.deck+2.2,s.deck+5.6)+[0])
		var fz:float=s.funnel.z
		volumes.append(_prism([Vector2(-1.,fz-1.5),Vector2(1.,fz-1.5),Vector2(1.,fz+1.8),Vector2(-1.,fz+1.8)],s.deck+2.2,s.deck+4.6)+[0])
	else:
		volumes.append(_prism([Vector2(-1.4,-3.3),Vector2(1.4,-3.3),Vector2(1.4,4.8),Vector2(-1.4,4.8)],s.deck,s.deck+1.1)+[0])
		volumes.append(_prism([Vector2(-1.35,-3.3),Vector2(1.35,-3.3),Vector2(1.35,.6),Vector2(-1.35,.6)],s.deck+1.1,s.deck+2.7)+[0])
	var r:=1.2 if heavy else .95
	var house:=_prism([Vector2(-r,-r),Vector2(r,-r),Vector2(r,r*.7),Vector2(-r,r*.7)],0.,1.86 if heavy else 1.3)
	mount=house[0]
	mount_center=house[1]

func _modern(id:int):
	var s:Dictionary=preload("res://armory.gd").layout(id)
	var L:float=s.length
	var inner:float=s.track_x-s.track_w*.5
	var tub:Array[Plane]=[]
	var y0:=.42
	var half:float=(s.deck-y0)*.5
	_shell(tub,inner,half,L-.05,.12,.52 if id!=33 else .50)
	volumes.append([tub,Vector3(0,y0+half,0),0])
	var shelf:Array[Plane]=[]
	_shell(shelf,s.half,.16,L-.62,.30,.10)
	volumes.append([shelf,Vector3(0,s.deck-.16,.25),0])
	for side in [-1.,1.]:
		var belt:Array[Plane]=[]
		_shell(belt,(s.half-inner)*.5+.03,(s.deck-.34)*.5,L-.35,.10,.36)
		volumes.append([belt,Vector3(side*(inner+s.half)*.5,(s.deck-.34)*.5+.02,0),2])
	var plan:Array=_mirrored({32:[Vector2(0,-1.52),Vector2(.72,-1.38),Vector2(1.38,-.62),Vector2(1.42,.42),Vector2(.98,1.30),Vector2(0,1.62)],
		33:[Vector2(.50,-1.92),Vector2(1.52,-1.14),Vector2(1.56,.40),Vector2(1.44,1.96)],
		34:[Vector2(0,-1.62),Vector2(.66,-1.50),Vector2(1.42,-.64),Vector2(1.46,.60),Vector2(1.10,2.05)],
		35:[Vector2(0,-1.56),Vector2(.76,-1.34),Vector2(1.38,-.58),Vector2(1.46,.50),Vector2(.98,1.52)]}[id])
	var cap:=_prism(plan,0.,.78 if id==33 else .72)
	mount=cap[0]
	mount_center=cap[1]
	# Let plunging shots meet a sloped roof edge rather than a square box.
	for i in 6:
		var a:=TAU*i/6.
		_add(mount,Vector3(cos(a),1.35,sin(a)),2.02 if id==33 else 1.80)

func _cast_volumes(model,a:Vector3,b:Vector3):
	var hull:Transform3D=model.get_node("RunningGear").global_transform
	var inv:=hull.affine_inverse()
	var from:=inv*a
	var delta:=inv.basis*(b-a)
	var best=null
	var limit:=1.
	var region:=0
	for part in volumes:
		var hit=_sweep(part[0],from-part[1],delta,limit)
		if hit!=null and (best==null or hit[0]<limit):
			best=hit
			limit=hit[0]
			region=part[2]
	for tower in ([model.turret,model.aft] if model.naval else [model.turret]):
		var local:Transform3D=tower.global_transform.affine_inverse()
		var hit=_sweep(mount,local*a-mount_center,local.basis*(b-a),limit)
		if hit!=null and (best==null or hit[0]<limit):
			best=hit
			limit=hit[0]
			region=1
			inv=local
	if best==null:return null
	return [a.lerp(b,best[0]),(inv.basis.transposed()*best[1]).normalized(),region,surface_side(best[1],inv.basis*(b-a))]

func _init(id:int):
	if id>=Fleet.LIGHT_SHIPS[0]:
		if Fleet.naval(id):_warship(id)
		else:_modern(id)
		return
	if id>=Fleet.STRAITS_FIRST:id=Fleet.FAMILIES[id-Fleet.STRAITS_FIRST]
	_shell(tread,.268,.506,2.98,.15,.38)
	# The special silhouettes use independently scaled running gear and upper bodies.
	if id==Fleet.KV2:
		_shell(body,1.32,.66,2.88,.34,.37)
		top_center=Vector3(0,.84,.21)
		_shell(top,1.27,.84,1.45,.24,.12)
		return
	if id in [Fleet.MAUS,Fleet.MINI]:
		var big=id==Fleet.MAUS
		_shell(body,1.32,.66,2.88,.34,.33 if big else .40)
		top_center=Vector3(0,.67 if big else .313,.04)
		if big:_shell(top,1.64,.67,1.66,.36,.16)
		else:_shell(top,.585,.313,.61,.32,.09)
		return
	if id in Fleet.FIXED:
		body_center.y=.875
		top_center=Vector3(0,.38,-.06)
		_shell(body,1.32,.525,2.88,.34,.29)
		_shell(top,1.26,.38,1.49,.39,.16)
		return
	if id>=12:id=[9,6,7,6,1,3,1][id-12]
	if id>6:id-=1
	_shell(body,1.32,.66,2.88,.34,[.40,.40,.28,.19,.63,.54,.18,.23,.52,.24,.46][id])
	# Match the widths and rounded corners of the six original rendered meshes.
	top_center=Vector3(0,.45,[.06,.06,.15,.13,.22,.22,.19,.125,.12,.13,.092][id])
	_shell(top,[1.095,1.095,1.17,1.23,1.076,1.26,1.158,1.15,.915,.944,.977][id],.45,[1.29,1.29,1.21,1.19,1.24,1.24,1.23,1.19,1.102,1.091,1.126][id],[.54,.54,.40,.37,.60,.63,.40,.22,.44,.29,.55][id],.16)

# Clip both segment endpoints against each halfspace, returning the entry
# fraction and the actual face normal. A query can begin inside a volume.
static func _sweep(planes:Array[Plane],a:Vector3,v:Vector3,limit:float):
	var enter:=0.
	var leave:=limit
	var normal:=Vector3.ZERO
	for pl in planes:
		var from:=pl.distance_to(a)
		var rate:=pl.normal.dot(v)
		if absf(rate)<.0000001:
			if from>.000001:return null
			continue
		var t:float=-from/rate
		if rate<0.:
			if t>enter:
				enter=t
				normal=pl.normal
		else:leave=minf(leave,t)
		if enter>leave:return null
	if normal==Vector3.ZERO:normal=-v.normalized()
	return [enter,normal]

func cast(model,a:Vector3,b:Vector3):
	if not volumes.is_empty():return _cast_volumes(model,a,b)
	var hull:Transform3D=model.get_node("RunningGear").global_transform
	var inv:=hull.affine_inverse()
	var from:=inv*a
	var delta:=inv.basis*(b-a)
	var best=_sweep(body,from-body_center,delta,1.)
	var limit:float=best[0] if best!=null else 1.
	var region=0
	for side in [-1.,1.]:
		var edge=_sweep(tread,from-Vector3(side*1.316,.554,0),delta,limit)
		if edge!=null:
			best=edge
			limit=edge[0]
			region=2
	var tower:Transform3D=model.turret.global_transform
	var rot_inv:=tower.affine_inverse()
	var cap=_sweep(top,rot_inv*a-top_center,rot_inv.basis*(b-a),limit)
	if cap!=null:
		best=cap
		region=1
		inv=rot_inv
	if best==null:return null
	var normal:Vector3=(inv.basis.transposed()*best[1]).normalized()
	# Classify before applying the part's transform. A rotating turret has
	# its own front. A slope still belongs to the adjoining vertical side.
	var local_face:Vector3=best[1]
	var facing=surface_side(local_face,inv.basis*(b-a))
	return [a.lerp(b,best[0]),normal,region,facing]

static func surface_side(n:Vector3,step:Vector3)->int:
	var x=absf(n.x)
	var z=absf(n.z)
	if maxf(x,z)<.00001:return Face.FLAT
	# Diagonal chamfers split into two sectors. A perfect tie uses the end cap.
	var flank=absf(step.x)>absf(step.z)+maxf(absf(step.x),absf(step.z))*.00001 if is_equal_approx(x,z) else x>z
	if flank:return Face.LEFT if n.x<0. else Face.RIGHT
	return Face.FRONT if n.z<0. else Face.REAR


# Dimensionless game ratings. No historical ammunition or protection tables.
static func grade(face:Vector3,motion:Vector3,region:int,travel:float,attack:float,guard:float,facing:int=Face.FLAT):
	var contact=clampf(-motion.normalized().dot(face),0.,1.)
	# Deterministic grazing band. The same local surface, profiles and
	# encounter always give the same feedback, independent of team or mode.
	var defense=guard*SHIELD[facing]
	var graze=lerpf(.25,.38,smoothstep(.55,1.65,defense/attack))
	if contact<graze:return 0
	var weight=lerpf(.45,1.,smoothstep(.20,.9,contact))
	var range_band=lerpf(1.,.84,smoothstep(60.,370.,travel))
	var rating=attack*weight*range_band/defense*[1.,.96,.88][region]
	if rating<.49:return 1
	if rating<.88:return 2
	return 3
