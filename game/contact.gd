extends RefCounted
# Convex visual proxies live in model space, independent of visible LOD.
# Each part has a separate transform. These are artistic gameplay volumes.
const Fleet=preload("res://fleet.gd")
const LABEL=["车体","炮塔","行走机构"]
const OUTCOME=["跳弹","未贯穿","部分贯穿","贯穿"]
# Faces are local to the contact node, not the camera or chassis.
enum Face { FRONT, LEFT, RIGHT, REAR, FLAT }
const FACE_LABEL=["正面","左侧","右侧","背面","顶底面"]
const SECTOR=[0,1,1,2,1]
var body:Array[Plane]=[]
var top:Array[Plane]=[]
var tread:Array[Plane]=[]
var fine=[]
var width_scale=1.
var top_center:Vector3
var body_center:=Vector3(0,.985,0)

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

func _init(id:int):
	if id>=Fleet.GUEST:
		var art=preload("res://atelier.gd")
		var pieces=art.build(id)
		width_scale=art.SHAPES[id-Fleet.GUEST][2]
		for i in 2:
			var tree=TriangleMesh.new()
			tree.create_from_faces(pieces[i].get_faces())
			fine.append(tree)
		return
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

# Use the very same authored hull and upper geometry as the garage, with
# one cached triangle index per model part. The local axes turn with the turret.
# The separate animated barrel is decorative, not an extra armour pool.
func _mesh_cast(model,a:Vector3,b:Vector3):
	var end=b
	var hit=null
	for i in 2:
		var node=model._parts[i]
		var inv:Transform3D=node.global_transform.affine_inverse()
		var q=fine[i].intersect_segment(inv*a,inv*end)
		if q.is_empty():continue
		var n:Vector3=q.normal
		var step=inv.basis*(b-a)
		if n.dot(step)>0.:n=-n
		var region=i
		if i==0 and absf(q.position.x)>width_scale*1.08 and q.position.y<1.07:
			region=2
		end=node.global_transform*q.position
		var normal=(inv.basis.transposed()*n).normalized()
		hit=[end,normal,region,surface_side(n,step)]
	return hit

func cast(model,a:Vector3,b:Vector3):
	if not fine.is_empty():return _mesh_cast(model,a,b)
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


# Gameplay-only contest. The client previews the odds, only the host rolls.
# The stage proxies return the local sector and the world contact normal.
const TILT=.83

static func base_score(power:int,armor:int)->float:
	return 50.+48.*tanh(.01*(power-armor))

static func score_table(power:int,armor:Array)->Vector4:
	# Three precomputed directions and one shared angle weight for the material.
	return Vector4(base_score(power,armor[0]),base_score(power,armor[1]),base_score(power,armor[2]),TILT)

static func contest(attacker,defender,hit:Array,motion:Vector3,kind:int)->Dictionary:
	var region:int=hit[2]
	var face:int=hit[3] if hit.size()>3 else Face.FLAT
	var turret:bool=region==1
	var card=defender.sheet.tower if turret else defender.sheet.armor
	var armor:int=card[SECTOR[face]]
	var shell=attacker.sheet.ap if kind==0 else attacker.sheet.he
	var angle=rad_to_deg(motion.normalized().angle_to(-hit[1]))
	angle=clampf(angle,0.,90.)
	# Nonphysical score with a game-defined angle penalty and a small upset chance.
	var points=base_score(shell[0],armor)*(1.-TILT*pow(angle/90.,2.))
	var odds=clampi(roundi(points),2,98)
	var section=("战斗室" if defender.fixed else "炮塔") if turret else ("履带" if region==2 else "车体")
	return {"chance":odds,"angle":angle,"armor":armor,"region":region,"facing":face,
		"zone":section+FACE_LABEL[face],"estimated":defender.profile<Fleet.GUEST or (turret and defender.sheet.estimated)}

static func roll(card:Dictionary)->bool:
	return randi_range(1,100)<=card.chance
