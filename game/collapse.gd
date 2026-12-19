extends RefCounted
## One local batch for the whole debris field. Its final pose is reproducible
## after a checkpoint load. No dynamic physics bodies are sent over the network.
static var shard:Mesh
var node
var batch
var slot=-1
var original:Transform3D
var ruins:MultiMeshInstance3D
var parts=[]
var axis:Vector3
var depth:float
var fall:float
var elapsed=0.
var hidden=false

static func stone()->Mesh:
	if shard:return shard
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var ring=[Vector2(-.43,-.5),Vector2(.3,-.46),Vector2(.5,-.21),Vector2(.47,.48),Vector2(-.26,.5),Vector2(-.5,.31)]
	var vertices=[]
	for k in 2:
		for q in ring:
			var scale1=1. if k==0 else .81
			vertices.append(Vector3(q.x*scale1,k-.5+q.x*q.y*.45,q.y*scale1))
	for i in 6:
		var j=(i+1)%6
		for index in [i,i+6,j,j,i+6,j+6]:st.add_vertex(vertices[index])
		if i in [0,5]:continue
		for index in [0,j,i,6,i+6,j+6]:st.add_vertex(vertices[index])
	st.generate_normals()
	shard=st.commit()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.94
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	shard.surface_set_material(0,mat)
	return shard

func pose(t):
	if node:node.transform=t
	elif batch:batch.set_instance_transform(slot,t)

func hide():
	if hidden:return
	hidden=true
	if node:node.visible=false
	else:pose(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.001),original.origin-Vector3.UP*7.))

func restore():
	pose(original)
	if node:node.visible=true
	ruins.visible=false
	ruins.queue_free()

func start(g,s,hit,animate):
	node=s.node
	batch=s.batch
	slot=s.slot
	original=s.pose
	var box:AABB=s.box
	var center=box.get_center()
	center.y=box.position.y+2.
	var rng=RandomNumberGenerator.new()
	rng.seed=787937+int(s.id)*79
	var away=center-hit
	away.y=0.
	axis=Vector3.UP.cross(away.normalized())
	if axis.length_squared()<.1:axis=Vector3.RIGHT
	depth=box.size.y+maxf(box.size.x,box.size.z)*.41+3.
	fall=clampf(.38+depth*.017,.47,1.06)
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=stone()
	mm.instance_count=clampi(roundi(box.size.x*box.size.z*1.8),32,420)
	ruins=MultiMeshInstance3D.new()
	ruins.multimesh=mm
	ruins.position=center
	ruins.visibility_range_end=285.
	ruins.visibility_range_end_margin=28.
	g.field.add_child(ruins)
	var timber=s.kind in ["hay","crates","barn","timber","shed","hut","lookout"]
	var palette=[Color("736657"),Color("9b937f"),Color("4b4944"),Color("baaa91"),Color("875643"),Color("65443b")]
	if timber:palette=[Color("694c33"),Color("876344"),Color("3b332b"),Color("997754"),Color("55412e"),Color("7c573c")]
	var scale1=clampf(minf(box.size.x,box.size.z)*.19,.51,1.)
	for i in mm.instance_count:
		var edge=Vector3(rng.randf_range(-1.,1.),0.,rng.randf_range(-1.,1.))
		if i%3!=0:edge[i%2*2]=rng.randf_range(.64,1.)*signf(edge[i%2*2])
		var origin=edge*box.size*.48
		origin.y=rng.randf_range(.22,.88)*(box.size.y-2.)
		var dr=Vector3(rng.randf_range(-1.,1.),0.,rng.randf_range(-1.,1.))
		var end=(edge+dr*.29)*box.size*.54
		var size1=Vector3(rng.randf_range(.25,1.18),rng.randf_range(.09,.43),rng.randf_range(.19,.85))
		if i%10==0:size1=Vector3(rng.randf_range(1.25,3.2),.19,.24)
		elif i%4==0:size1*=Vector3(1.6,.56,1.7)
		size1*=scale1
		end.y=g.field.h(center.x+end.x,center.z+end.z)-center.y+size1.y*rng.randf_range(.05,.59)
		var rest=Basis.from_euler(Vector3(rng.randf_range(-.28,.28),rng.randf_range(0.,TAU),rng.randf_range(-.23,.23))).scaled_local(size1)
		var tint=Color("59412e") if i%10==0 else palette[rng.randi_range(0,palette.size()-1)]
		mm.set_instance_color(i,tint.darkened(rng.randf_range(.0,.28)))
		var delay=rng.randf_range(.01,.24)
		var lifetime=clampf(sqrt(maxf(.1,origin.y-end.y)*.133)+rng.randf_range(.08,.28),.28,1.62)
		var spin=rng.randf_range(-7.,7.)
		if animate:
			parts.append([origin,end,rest,delay,lifetime,spin])
			mm.set_instance_transform(i,Transform3D(rest,origin))
		else:mm.set_instance_transform(i,Transform3D(rest,end))
	if animate:
		g.fx.collapse(center,box.size)
	else:hide()

func advance(dt)->bool:
	elapsed+=dt
	if elapsed>=fall:hide()
	elif not hidden:
		var t=elapsed/fall
		pose(Transform3D(Basis(axis,.37*t*t)*original.basis,original.origin-Vector3.UP*depth*t*t))
	var done=true
	for i in parts.size():
		var a=parts[i]
		if a==null:continue
		var t=clampf((elapsed-a[3])/a[4],0.,1.)
		var p=a[0].lerp(a[1],t)
		p.y+=7.5*a[4]*a[4]*t*(1.-t)
		var rot=a[2].rotated(Vector3.RIGHT if i%2 else Vector3.FORWARD,a[5]*(1.-t))
		ruins.multimesh.set_instance_transform(i,Transform3D(rot,p))
		if t>=1.:parts[i]=null
		else:done=false
	if done and hidden:
		parts.clear()
		return true
	return false
