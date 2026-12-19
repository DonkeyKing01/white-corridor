extends RefCounted
# Traversable screens. All peers rebuild the same layout from the map index.
const RADIUS=5.15
const HOLD_SECONDS=10.
var patches=PackedVector3Array()
var buckets={}
var cover
var timer=0.

func key(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/16.),floori(p.z/16.))

func covered(p:Vector3)->bool:
	for index in buckets.get(key(p),[]):
		var at=patches[index]
		if Vector2(at.x-p.x,at.z-p.z).length_squared()<=RADIUS*RADIUS:return true
	return false

func put(g,x,z):
	var cell=Vector2i(roundi(x/3.),roundi(z/3.))
	if not g.grid.is_in_boundsv(cell) or g.grid.is_point_solid(cell):return
	if g.arena_loaded==5 and x<g.field.shore(z)+10.:return
	var p=g.field.pos(x,z)
	if covered(p):return
	var i=patches.size()
	patches.append(p)
	var home=key(p)
	for dx in [-1,0,1]:
		for dz in [-1,0,1]:
			var k=home+Vector2i(dx,dz)
			if not buckets.has(k):buckets[k]=[]
			buckets[k].append(i)

func populate(g,title:bool):
	if is_instance_valid(cover):cover.queue_free()
	buckets.clear()
	patches.clear()
	timer=0.
	if title:return
	var rng=RandomNumberGenerator.new()
	rng.seed=109347+g.arena_loaded*1717+int(g.valley_loaded)
	if g.valley_loaded:
		for v in [[-11,487],[15,467],[-91,-497],[-62,-475],[9,505],[-17,523]]:
			put(g,v[0],v[1])
	else:
		for v in [[-11,142],[17,117],[7,-62],[-14,-34]]:
			put(g,v[0],v[1])
	for x in range(-int(g.limits.x)+20,int(g.limits.x)-12,50):
		for z in range(-int(g.limits.y)+20,int(g.limits.y)-12,48):
			var px=x+rng.randf_range(-13.,13.)
			var pz=z+rng.randf_range(-13.,13.)
			put(g,px,pz)
			if rng.randf()<.32:put(g,px+8.,pz+3.)
	if patches.is_empty() or DisplayServer.get_name()=="headless":return
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=shrub(rng,g.arena_loaded)
	mm.instance_count=patches.size()*10
	for i in patches.size():
		var p=patches[i]
		for j in 10:
			var delta=Vector3.FORWARD.rotated(Vector3.UP,j*2.4)*(sqrt(float(j)) * 1.37)
			var s=rng.randf_range(.85,1.15)
			var root=g.field.pos(p.x+delta.x,p.z+delta.z)-Vector3.UP*.09
			mm.set_instance_transform(i*10+j,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(s,rng.randf_range(.8,1.16),s)),root))
	cover=MultiMeshInstance3D.new()
	cover.multimesh=mm
	cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(cover)

var brush=preload("res://climate_flora.gd").new()

func shrub(rng,theme):
	# Reuse the original artist's generated leaf mask. Emit individual sprays
	# and woody stems, with a separate simpler mesh for distant clumps.
	var mat=ShaderMaterial.new()
	var shader=Shader.new()
	shader.code="""shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : repeat_disable,filter_linear_mipmap;
uniform float frost;
varying float dist;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	dist=distance(CAMERA_POSITION_WORLD,world);
	VERTEX.x+=sin(TIME*1.43+world.z*.92+world.x)*.021*VERTEX.y*UV2.y;
	if (distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz)>465.) VERTEX=vec3(0.);
}
void fragment(){
	float near_limit=PROJECTION_MATRIX[1][1]>4.0 ? 15.0 : 4.8;
	if (dist<near_limit) discard;
	vec3 tint=COLOR.rgb;
	if (UV2.x>0.5){
		vec3 mask=texture(leaves,UV,-.35).rgb;
		if(mask.r<.34) discard;
		tint*=.40+mask.g*1.02;
		tint=mix(tint,vec3(.055,.036,.014),mask.b);
		float bright=smoothstep(.59,.82,mask.g+.12*sin(world.y*4.+world.x*2.));
		tint=mix(tint,vec3(.37,.41,.42),frost*bright);
		NORMAL=normalize(NORMAL*.37+(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	}
	ALBEDO=tint;
	ROUGHNESS=.96;
	SPECULAR=.13;
}"""
	mat.shader=shader
	brush.rng.seed=312476
	if brush.sprays==null:brush._spray()
	mat.set_shader_parameter("leaves",brush.sprays)
	mat.set_shader_parameter("frost",.79 if theme<4 else 0.)
	brush.mat=mat
	var shade=Color(.054,.088,.028)
	if theme<4:shade=Color(.057,.075,.041)
	elif theme==4:shade=Color(.098,.079,.023)
	for far in [true,false]:
		brush.rng.seed=5297
		for i in (3 if far else 8):
			var dir=Vector3.FORWARD.rotated(Vector3.UP,i*2.4)
			var p=dir*rng.randf_range(.19,1.23)+Vector3.UP*rng.randf_range(.68,1.73)
			if not far:brush._stem(dir*.35,p,.04,.014,Color(.055,.036,.019),3)
			brush._tuft(p,1.19 if far else .94,shade*rng.randf_range(.77,1.26),4,1.17)
		if far:brush._finish("far")
		else:brush._finish("near","far",.034)
	return brush.library.near

func in_range(viewer,target)->bool:
	var reach=viewer.effective_scout()*(.42 if target.concealed else 1.)
	return viewer.position.distance_squared_to(target.position)<=reach*reach

func sees(g,viewer,target)->bool:
	return viewer.alive and target.alive and in_range(viewer,target) and g.clear_view(viewer.position+Vector3.UP*2.,target.position+Vector3.UP*1.5,viewer,target)

# spot_left is always relative to the opposing team, regardless of whose
# machine draws the map. Both maps, the sight and the 3D model share it.
func apply(g,u,pos:Vector3):
	u.revealed=u.alive and u.spot_left>0.
	u.spotted=u.spot_left if u.enemy and u.revealed else 0.
	if u.spotted>0.:u.last_seen=pos
	if u!=g.hero:u.model.visible=not u.alive or not u.enemy or u.revealed

func refresh(g,dt:float,force=false):
	timer-=dt
	var scan=force or timer<=0.
	if scan:
		timer=.14
		for u in g.units:
			u.concealed=u.alive and covered(u.position)
	for u in g.units:
		if not u.alive:
			u.observed=false
			u.spot_left=0.
		else:
			if scan:
				u.observed=false
				for v in g.units:
					if v.enemy!=u.enemy and sees(g,v,u):
						u.observed=true
						break
			# Use simulation time. Refreshes without line of sight never
			# lengthen the hold, even when a team has several observers.
			u.spot_left=HOLD_SECONDS if u.observed else maxf(0.,u.spot_left-dt)
		apply(g,u,u.position)
