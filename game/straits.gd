extends "res://climate.gd"
## Taipei, a fictional 180-degree balanced field, and the parts it shares with
## the surveyed maps. World X/Z and chart X/Y share metres.
const Builders=preload("res://straits_houses.gd")
const CITY_SITES=[Vector2(-192,204),Vector2(192,204),Vector2(-192,-204),Vector2(192,-204)]
const Flotilla=preload("res://flotilla.gd")
const Convoy=preload("res://convoy.gd")
const BASES=[Vector2(0,510),Vector2(0,-510)]
var city
var is_sea:bool
var site_names:Array
const SIGN_FONT=preload("res://fonts/FieldBold.res")

func _init(id:int=8):
	super(5)
	district=id
	is_sea=false
	map_seed=17520+id
	hubs=CITY_SITES+BASES
	roads=[]
	site_names=["艋舺街口","南门市场","大稻埕","北门广场"]
	for i in [0,1,-1,2,-2,3,-3,4,-4]:
		roads.append([Vector2(96*i,620),Vector2(96*i,-620)])
	for j in range(-5,6):
		roads.append([Vector2(-480,102*j),Vector2(480,102*j)])

func dusk(on:bool):
	super.dusk(on)
	if not is_sea:
		var ray:=Vector3(-.46,.92,.41).normalized()
		sun.look_at(-ray,Vector3.UP)
		env.sky.sky_material.set_shader_parameter("sun",ray)
		env.fog_density=.00185
		env.ambient_light_energy=.94
		env.ambient_light_color=Color("#c7d4dc")
		env.fog_light_color=Color("#b3c7ce")
		env.tonemap_exposure=1.13
	else:
		env.fog_density=.00112
		env.tonemap_exposure=1.07

func road(_z):
	return 0.

func lane_distance(x:float,z:float)->float:
	return minf(absf(wrapf(x,-48.,48.)),absf(wrapf(z,-51.,51.)))

# Metres to the waterline, positive on land. The surveyed coast overrides this.
func sand(_x:float,_z:float)->float:
	return 100.

func wet(x:float,z:float)->bool:
	return is_sea and sand(x,z)<1.

func h(_x:float,_z:float)->float:
	return 0.

func _surface(positions:PackedVector3Array,normals:PackedVector3Array,coords:PackedVector2Array,indices:PackedInt32Array)->ArrayMesh:
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=coords
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func terrain():
	var surface:=MeshInstance3D.new()
	surface.mesh=PlaneMesh.new()
	surface.mesh.size=Vector2(2700,3000)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://straits_ground.gdshader")
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("sea",false)
	surface.material_override=mat
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)

func architecture():
	Builders.new().install(art)
	_districts()

func _solid(key:String,q:Vector2,span:Vector2,top:float,turn:int=0,scale3:Vector3=Vector3.ONE):
	var size2:=span if turn%2==0 else Vector2(span.y,span.x)
	block(q.x,q.y,size2.x,size2.y,top)
	houses.append(Vector4(q.x,q.y,size2.x,size2.y))
	_clear_lot(Rect2(q-size2*.5,size2).grow(2.8))
	_add(key,pos(q.x,q.y)-Vector3.UP*.08,turn*PI*.5,scale3)

func _shop_sign(q:Vector2,turn:int,title:String):
	var label=Label3D.new()
	label.font=SIGN_FONT
	label.text=title
	label.font_size=66
	label.pixel_size=.011
	label.outline_size=6
	label.modulate=Color("#ffedb8")
	label.outline_modulate=Color("#40251e")
	label.position=Vector3(q.x,3.14,q.y)+Vector3(-2.5,0,15.5).rotated(Vector3.UP,turn*PI*.5)
	label.rotation.y=turn*PI*.5
	label.visibility_range_end=100.
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)

func _districts():
	city=preload("res://taipei.gd").new(self)
	var names=["永安茶行","華南書局","東門藥房","福記米店","新光布莊","金山麵館","春風旅社","老街百貨"]
	# Rotate the southern half about the centre. Identical sight breaks and
	# flank access in each direction, with staggered passages inside blocks.
	for x in range(-5,5):
		for z in range(6):
			var lot:=Vector2(96.*x+48.,102.*z+51.)
			var pattern:=posmod(x*11+z*7,7)
			for i in 4:
				var offset:=Vector2(-21 if i%2==0 else 21,-23 if i<2 else 23)
				var dimensions:=Vector2(30.,30.)
				# Full terraces cut some through alleys. Courtyards and staggered
				# T junctions let shorter side streets rejoin the broad avenues.
				if pattern==0 and i<2:
					if i==1:continue
					offset.x=0.
					dimensions.x=71.
				elif pattern==1 and i%2==1:
					if i==3:continue
					offset.y=0.
					dimensions.y=75.
				elif pattern==2 and i>=2:
					offset.x+=6.
					dimensions.x=21. if i==3 else 33.
				elif pattern==3 and i%2==0:
					offset.y-=6.
					dimensions.y=22. if i==0 else 34.
				elif pattern==4 and i==2:continue
				elif pattern==5 and i==1:
					offset.y+=8.
					dimensions.y=30.
				elif pattern==6 and i==3:
					offset.x-=9.
					dimensions.x=26.
				var q:=lot+offset
				if _central(q,maxf(dimensions.x,dimensions.y)*.5) or city.reserved(q,dimensions):continue
				var style:=posmod(x*3+z*2+i,5)
				var turn:=(2 if i<2 else 0) if (x+z)%2 else (3 if i%2==0 else 1)
				for s in [1.,-1.]:
					var face:int=turn if s>0 else (turn+2)%4
					var size2:=dimensions if face%2==0 else Vector2(dimensions.y,dimensions.x)
					var historic:bool=(q*s).x< -182. and (q*s).y< -105. and size2.x<=35.
					if historic:face=0 if i<2 else 2
					if historic:size2=dimensions
					_solid("facade" if historic else "row"+str(style),q*s,size2,12. if historic else 3.9+Builders.LEVELS[style]*3.05,face,Vector3(size2.x/30.,1.,size2.y/30.))
					if size2==Vector2(30,30) and i%2==0 and absf(q.x)<370. and z<5:
						city.shopfront(q*s,face,x+z*3+i,historic)
						if not historic:_shop_sign(q*s,face,names[posmod(x+3*z,8)])
	city.civic()
	for s in [1.,-1.]:
		for p in [Vector2(-192,51),Vector2(-288,255),Vector2(0,357),Vector2(288,459),Vector2(384,153),Vector2(-96,357)]:
			city.add_site(p*s,Vector2.RIGHT*s,p in [Vector2(-288,255),Vector2(384,153),Vector2(-96,357)])
		for p in [Vector2(48,0),Vector2(240,306),Vector2(-336,408),Vector2(-144,510),Vector2(336,102)]:
			city.add_site(p*s,Vector2.UP*s,p in [Vector2(48,0),Vector2(-336,408)])
		_solid("stalls",Vector2(219,228)*s,Vector2(12,5),3.,int(1-s))
		# The four court corners offer mutually visible cover and room to
		# turn a large hull. The actual capture marker stays on open asphalt.
		for origin in [Vector2(-192,204),Vector2(192,204)]:
			var gate:Vector2=origin+Vector2(-27,-25)
			_solid("row4",gate*s,Vector2(24,24),10.,int(1-s),Vector3(.8,1.,.8))
			_solid("stalls",(origin+Vector2(28,-21))*s,Vector2(18,6),3.,1,Vector3(1.5,1.,1.2))
			if origin.x>0.:_solid("stalls",(origin+Vector2(-26,22))*s,Vector2(12,5),3.)
			for dx in [-1.,1.]:
				for dz in [-1.,1.]:
					var tree_at:Vector2=(origin+Vector2(12.*dx,13.*dz))*s
					_plant("jungle",tree_at,.9)
					_add("sleeper",pos(tree_at.x,tree_at.y)+Vector3.UP*.23,0.,Vector3(3.8,.48,2.1))
					_plant("scrub",tree_at+Vector2(1.,0.),.94)
		# Apartments beyond the driving limit close the skyline.
		for j in range(-6,7):
			var rise:=rng.randf_range(1.1,2.65)
			_add("row1",Vector3(s*535,0,j*96.),PI*.5,Vector3(2.4,rise,2.5))
			_add("row2",Vector3(j*83.,0,s*686.),0.,Vector3(2.1,rise,2.5))
	# The landmark uses its own visibility range, since it lies beyond the grid.
	var tower:=MeshInstance3D.new()
	tower.mesh=art.spire
	tower.position=Vector3(550,0,-341)
	add_child(tower)

func forest():
	for x in range(-4,5):
		for z in range(-6,6):
			var q:=Vector2(x*96.+8.,z*102.+47.)
			if not _near_lot(q) and not _central(q,1.) and not city.reserved(q,Vector2.ONE):
				_plant("apple" if x%2 else "jungle",q,.83)
				_add("pole",pos(q.x,q.y+4.)+Vector3.UP*3.6,0.,Vector3(.17,7.2,.17))
				_add("wire",pos(q.x,q.y+4.)+Vector3(-.91,7.,0.),0.,Vector3(2.,.11,.11))

func scatter():
	pass
