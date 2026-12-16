extends SceneTree
# Regression for the game-space facing labels, gameplay scores and hit counters.
# This fixture uses the simulation directly. There are no menu or disk hooks.
const Battle=preload("res://battle.gd")
const AXES=[Vector3.FORWARD,Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.UP]
var errors=0
var probes=0
var samples=0
var shifted=0
var changed_hp=0
var totals=[0,0,0,0,0]
var full=[0,0,0,0,0]

func _initialize():
	run.call_deferred()

func check(ok:bool,context:String):
	if not ok:
		errors+=1
		if errors<=5:push_error(context)

func probe(v,part:int,face:int,belt:int=0):
	var ref=v.model.turret if part==1 else v.model.get_node("RunningGear")
	# Place the segment endpoint inside the requested convex proxy. The fixture
	# intentionally avoids overlapping volumes and the beveled edge boundaries.
	var center=Vector3(0.,1.20 if face in [1,2] else .99,2.04 if face==4 else 0.)
	if part==1:center=Vector3(0.,.45,.13)
	elif part==2:center=Vector3(1.347*belt,.554,2.08 if face==4 else 0.)
	var b:Vector3=ref.to_global(center)
	var a:Vector3=ref.to_global(center+AXES[face]*9.)
	var hit=v.surface(a,b)
	var label="profile=%d part=%d face=%d belt=%d local rotation=%s"%[v.profile,part,face,belt,v.model.turret.rotation]
	if hit==null or hit.size()<4:
		check(false,"Missing surface label "+label)
		return null
	check(hit[2]==part and hit[3]==face,"Wrong label "+label+" got "+str(hit))
	check(hit[1].dot((a-b).normalized())>.999,"Bad transformed normal "+label)
	probes+=1
	return hit

func geometry(v):
	v.position=Vector3(-11.42,8.37,21.63)
	for profile in 6:
		v.configure(profile)
		for step in 8:
			v.rotation=Vector3(.17 if step%2 else -.22,step*PI*.25,.15 if step%3 else -.11)
			for swivel in [0.,PI*.5,-PI*.78,PI]:
				v.model.turret.rotation.y=swivel
				for face in 5:
					probe(v,0,face)
					probe(v,1,face)
				for belt in [-1,1]:
					for face in [0,1 if belt<0 else 2,3,4]:
						probe(v,2,face,belt)
				if errors>0:return
	check(probes==3456,"Incomplete local coverage")
	print("Facing geometry: ",probes," probes, 6 body scales, 8 tilted poses, 4 turret rotations")

func chamfers(v):
	# The four diagonal cuts have two valid neighbouring labels. Probe both
	# branches in local space, then exercise the exact tie rule independently.
	var count=0
	var body=v.model.get_node("RunningGear")
	v.rotation=Vector3(.09,1.21,-.13)
	for profile in 6:
		v.configure(profile)
		for x in [-1.,1.]:
			for z in [-1.,1.]:
				var corner=Vector3(1.15*x,1.12,2.71*z)
				var side=1 if x<0. else 2
				var cap=0 if z<0. else 3
				for flank in [true,false]:
					var ray=Vector3(x,0.,z)*Vector3(1. if flank else .4,0.,.4 if flank else 1.)
					var a=body.to_global(corner+ray*3.)
					var b=body.to_global(corner-ray*.35)
					var hit=v.surface(a,b)
					check(hit!=null and hit[2]==0 and hit[3]==(side if flank else cap),"Chamfer branch mismatch")
					count+=1
				var diag=Vector3(x,0.,z).normalized()
				check(v.Contact.surface_side(diag,-diag)==cap,"Chamfer tie mismatch")
	print("Facing chamfers: ",count," segment checks + 24 ties")

func compare(g,v,part:int,dot_value:float):
	var hp=[]
	var grades=[]
	var wear=[]
	for face in 4:
		var q=probe(v,part,face,-1 if face==1 else 1)
		if q==null:return
		var normal:Vector3=q[1]
		var tangent=normal.cross(Vector3.UP).normalized()
		var motion=-normal*dot_value+tangent*sqrt(1.-dot_value*dot_value)
		# A large synthetic health pool avoids death caps and random alarm events.
		v.hp=500.
		v.ready_gear()
		v.trauma=0
		g.impact(v,g.hero,q[0],q,motion,128.)
		totals[face]+=1
		if g.report.grade==3:full[face]+=1
		check(g.report.facing==face and g.report.part==part,"UI report mismatch")
		check(g.face_tally==totals and g.hits==samples*4+face+1,"Counter mismatch")
		check(g.face_full==full and g.report.loss==roundi(500.-v.hp),"Grade / loss mismatch")
		grades.append(g.report.grade)
		hp.append(500.-v.hp)
		var zone=3 if part==2 and face!=1 else part
		check(g.report.zone==zone,"Left/right wear channel mismatch")
		wear.append(v.wear[zone])
	var detail="profiles %d/%d part %d scores %s losses %s"%[g.hero.profile,v.profile,part,grades,hp]
	check(grades[1]==grades[2] and is_equal_approx(hp[1],hp[2]) and wear[1]==wear[2],"Mirror mismatch "+detail)
	check(grades[0]<=grades[1] and grades[1]<=grades[3],"Grade ordering "+detail)
	check(hp[0]<=hp[1] and hp[1]<=hp[3],"Health ordering "+detail)
	if grades[0]!=grades[3]:shifted+=1
	if hp[0]<hp[1] and hp[1]<hp[3]:changed_hp+=1
	samples+=1

func integration(g,v):
	v.rotation=Vector3(.06,.42,-.12)
	v.model.turret.rotation.y=PI*.5
	for source in 6:
		g.hero.configure(source)
		for target in 6:
			v.configure(target)
			var before=changed_hp
			for part in 3:
				for cosine in [1.,.76,.52,.34,.10]:
					compare(g,v,part,cosine)
					if errors>0:return
			check(changed_hp>before,"No distinct HP results for profile pair %d/%d"%[source,target])
	check(samples==540 and shifted>0,"Incomplete grade variation")
	print("Facing gameplay: ",samples," four-way comparisons across 36 profile pairs, grade changed in ",shifted,", three distinct losses in ",changed_hp)
	var roof=probe(v,1,4)
	g.impact(v,g.hero,roof[0],roof,-roof[1],128.)
	totals[4]+=1
	if g.report.grade==3:full[4]+=1
	check(g.report.facing==4 and g.face_tally==totals and g.face_full==full,"Vertical report/counters")
	# Incoming events belong in the player's status message only.
	g.hero.model.turret.rotation.y=-PI*.5
	for part in [0,1]:
		for face in 5:
			g.hero.hp=g.hero.max_hp
			g.hero.ready_gear()
			var q=probe(g.hero,part,face)
			g.impact(g.hero,v,q[0],q,-q[1],128.)
			check(g.feedback.contains(g.zone_label(part,face)),"Incoming label mismatch")
			check(g.face_tally==totals and g.face_full==full,"Incoming event changed player counters")
	g.prepare()
	check(g.face_tally==[0,0,0,0,0] and g.face_full==g.face_tally and g.report.is_empty(),"New battle reset")

func run():
	seed(16161215)
	var g=Battle.new()
	root.add_child(g)
	g.build_world()
	g.prepare()
	g.mode="play"
	g.camera.position=Vector3(0,0,-500)
	var victim=g.units[1]
	geometry(victim)
	if errors==0:chamfers(victim)
	if errors==0:integration(g,victim)
	await create_timer(.10).timeout
	for sound in g.sound.get_children():
		if sound is AudioStreamPlayer:sound.stop()
	await create_timer(.10).timeout
	g.queue_free()
	await create_timer(.28).timeout
	print("PASS facing16" if errors==0 else "FAIL facing16, %d errors"%errors)
	quit(0 if errors==0 else 1)
