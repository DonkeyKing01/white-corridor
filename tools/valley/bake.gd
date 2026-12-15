extends SceneTree

const VALLEY=preload("res://valley.gd")
const NX=384
const NZ=480
const TILE=48

func _initialize():
	var options=OS.get_cmdline_user_args()
	var district=int(options[0]) if options.size()>0 else 0
	var field
	if district>=4:field=load("res://climate.gd").new(district)
	elif district>=2:field=load("res://frontier.gd").new(district)
	else:field=VALLEY.new()
	var t=Time.get_ticks_msec()
	var image=Image.create(VALLEY.ROAD_SIZE.x,VALLEY.ROAD_SIZE.y,false,Image.FORMAT_RGBA8)
	image.fill(Color(1,.5,.5,0.))
	var off=Vector2(VALLEY.ROAD_SIZE)*.5-Vector2.ONE*.5
	for lane in field.roads:
		for i in range(1,lane.size()):
			var a=lane[i-1]*VALLEY.ROAD_SCALE+off
			var b=lane[i]*VALLEY.ROAD_SCALE+off
			var direction=(b-a).normalized()
			var rect=Rect2(a,Vector2.ZERO).expand(b).grow(41)
			for y in range(maxi(0,floori(rect.position.y)),mini(image.get_height(),ceili(rect.end.y))):
				for x in range(maxi(0,floori(rect.position.x)),mini(image.get_width(),ceili(rect.end.x))):
					var p=Vector2(x,y)
					var q=Geometry2D.get_closest_point_to_segment(p,a,b)
					var d=p.distance_to(q)/(20.*VALLEY.ROAD_SCALE)
					if d<1. and d<image.get_pixel(x,y).r:
						var junction=1.-smoothstep(4.,31.,minf(q.distance_to(a),q.distance_to(b)))
						image.set_pixel(x,y,Color(d,.5+.5*direction.x,.5+.5*direction.y,junction))
	var err=ResourceSaver.save(image,field.base_dir+"lanes.res",ResourceSaver.FLAG_COMPRESS)
	print("Roads ",Time.get_ticks_msec()-t," ms, save ",err)
	field._distances=image
	var land=Node3D.new()
	land.name="Valley"
	var pts=PackedVector3Array()
	for j in range(-NZ/2,NZ/2+1):
		for i in range(-NX/2,NX/2+1):
			var x=i*3.+signi(i)*pow(maxi(0,absi(i)-168),2.)*1.24
			var z=j*3.+signi(j)*pow(maxi(0,absi(j)-216),2.)*1.24
			pts.push_back(field.pos(x,z))
	for j in range(0,NZ,TILE):
		for i in range(0,NX,TILE):
			var data=[]
			data.resize(Mesh.ARRAY_MAX)
			var vertices=PackedVector3Array()
			var normals=PackedVector3Array()
			var indices=PackedInt32Array()
			for y in range(j,j+TILE+1):
				for x in range(i,i+TILE+1):
					var k=y*(NX+1)+x
					var left=pts[k-1] if x>0 else pts[k]
					var right=pts[k+1] if x<NX else pts[k]
					var up=pts[k-(NX+1)] if y>0 else pts[k]
					var down=pts[k+(NX+1)] if y<NZ else pts[k]
					vertices.push_back(pts[k])
					normals.push_back((down-up).cross(right-left).normalized())
					if y<j+TILE and x<i+TILE:
						var p=vertices.size()-1
						var q=p+TILE+1
						indices.append_array(PackedInt32Array([p,p+1,q,p+1,q+1,q]))
			data[Mesh.ARRAY_VERTEX]=vertices
			data[Mesh.ARRAY_NORMAL]=normals
			data[Mesh.ARRAY_INDEX]=indices
			var terrain=MeshInstance3D.new()
			terrain.name="Field_%d_%d"%[j,i]
			terrain.mesh=ArrayMesh.new()
			terrain.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			terrain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			land.add_child(terrain)
			terrain.owner=land
	var packed=PackedScene.new()
	packed.pack(land)
	err=ResourceSaver.save(packed,field.base_dir+"terrain.scn",ResourceSaver.FLAG_COMPRESS)
	print("Terrain ",Time.get_ticks_msec()-t," ms, save ",err)
	land.free()
	field.weather.free()
	field.fences.free()
	field.sun.free()
	field.free()
	quit()
