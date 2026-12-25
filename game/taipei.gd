extends RefCounted
## Shared model for the rendered blocks, chart, collision boxes and AI.
const FONT=preload("res://fonts/FieldBold.res")
const PLAZA=Vector2(134,130)
const OFFICE=Vector2(-96,102)
const DIAGONAL=Vector2(96,-102)
const RADIUS=18.
enum {INTACT, RUIN, CLOSED}
var f
var zones:Array[AABB]=[]
var sites:Array[Dictionary]=[]
var pending:Array[int]=[]
var lookup:Dictionary={}

func _init(field):
	f=field
	preload("res://taipei_houses.gd").new().install(f.art)
	for s in [-1.,1.]:
		var c:=Vector2(288*s,0)
		f.roads.append([c-DIAGONAL,c+DIAGONAL])

func protected(q:Vector2)->bool:
	for s in [-1.,1.]:
		if Rect2(OFFICE*s-PLAZA*.5,PLAZA).has_point(q):return true
	return false

func reserved(q:Vector2,size:Vector2)->bool:
	var lot:=Rect2(q-size*.5,size)
	for s in [-1.,1.]:
		if Rect2(OFFICE*s-PLAZA*.5,PLAZA).grow(5.).intersects(lot):return true
		if Rect2(Vector2(-240,51)*s-Vector2(20,20),Vector2(40,40)).intersects(lot):return true
		var c:=Vector2(288*s,0.)
		var r:=lot.grow(6.)
		var prism:=AABB(Vector3(r.position.x,-1.,r.position.y),Vector3(r.size.x,2.,r.size.y))
		if prism.intersects_segment(Vector3(c.x-96.,0,102.),Vector3(c.x+96.,0,-102.))!=null:return true
	return false

func _label(text:String,at:Vector3,turn:float,size:float,reach:float=124.,tint:Color=Color("#fff6de"))->Label3D:
	var tag=Label3D.new()
	tag.font=FONT
	tag.text=text
	tag.font_size=72
	tag.pixel_size=size/72.
	tag.modulate=tint
	tag.outline_size=5
	tag.outline_modulate=Color("#182524")
	tag.position=at
	tag.rotation.y=turn
	tag.visibility_range_end=reach
	tag.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(tag)
	return tag

func civic():
	# Equal footprints on opposing sides, different streets and silhouettes.
	for s in [1.,-1.]:
		var c:Vector2=OFFICE*s
		var office:bool=s>0.
		var rot:float=s*PI*.5
		f.block(c.x,c.y,PLAZA.x,PLAZA.y,300.)
		zones.append(f.blocks.back())
		f._clear_lot(Rect2(c-PLAZA*.5,PLAZA).grow(3.))
		var landmark:=Vector3(c.x-18.*s,0,c.y)
		f._add("office" if office else "station",landmark,rot,Vector3.ONE)
		var title:="總 統 府" if office else "臺 北 車 站"
		_label(title,landmark+Vector3((18.59 if office else 20.4)*s,12. if office else 16.97,0.),rot,1.45 if office else 2.44,260.,Color("#ffe1a0"))
		for j in range(-5,6):
			for edge in [-1.,1.]:
				var x:float=c.x+edge*66.6
				var z:float=c.y+edge*64.6
				f._add("railings",Vector3(x,0.,c.y+j*11.8),PI*.5,Vector3.ONE)
				f._add("railings",Vector3(c.x+j*12.1,0.,z),0.,Vector3(1.04,1.,1.))
				if j%3==0:
					f._add("notice",Vector3(x,0.,c.y+j*11.8),PI*.5*edge,Vector3.ONE)
					f._add("notice",Vector3(c.x+j*12.1,0.,z),0.,Vector3.ONE)
					_label("非交戰區",Vector3(x+edge*.27,1.58,c.y+j*11.8),PI*.5*edge,.76,115.,Color("#7dffed"))
					_label("非交戰區",Vector3(c.x+j*12.1,1.58,z+edge*.27),0. if edge>0 else PI,.76,115.,Color("#7dffed"))
		for side in [-1.,1.]:
			for n in range(-2,3):
				var edge:Vector2=Vector2(c.x+side*64.,c.y+n*24.)
				if n!=0:f._add("lamps",Vector3(edge.x,0,edge.y),0.,Vector3.ONE)
				f._plant("jungle",edge+Vector2(-side*3.,7.),.87)
			for j in range(-3,4):
				var edge:Vector2=Vector2(c.x+j*16.5,c.y+side*59.)
				f._plant("apple",edge,.95)
		for j in range(-4,5):
			if j==0:continue
			for dx in [19.,52.]:
				f._plant("date" if office else "apple",c+Vector2(s*dx,j*13.),.74)
				f._plant("scrub",c+Vector2(s*dx,j*13.+2.),1.25)
		for j in range(-5,6):
			for dz in [-1.,1.]:
				f._plant("scrub",c+Vector2(35.+j*4.,dz*10.)*s,1.11)
		var q:Vector2=Vector2(-240,51)*s
		for d in [-1.,1.]:
			for j in range(-2,3):
				var corner:Vector2=q+Vector2(d*30.,j*15.)
				f._add("planter",Vector3(corner.x,0,corner.y),PI*.5,Vector3.ONE)
				if j%2==0:
					f._plant("apple",corner,.81)
					f._add("lamps",Vector3(corner.x,0.,corner.y+3.),0.,Vector3.ONE)
				else:f._add("scooters",Vector3(corner.x,0.,corner.y+5.),PI*.5,Vector3.ONE)
		if office:
			f._solid("red_house",q,Vector2(26,26),14.)
			_label("西門紅樓",Vector3(q.x,5.48,q.y)+Vector3(0,0,13.56).rotated(Vector3.UP,PI*.125),PI*.125,.9)
		else:f._solid("shrine",q,Vector2(26,26),14.,2,Vector3(1.52,1.46,2.22))
	# A closed historic gate, offset from the capture marker.
	f._solid("beimen",Vector2(219,-228),Vector2(17,11),10.)
	_label("承 恩 門",Vector3(219,5.49,-222.27),0.,.51,112.,Color("#332520"))
	f._solid("shrine",Vector2(-219,228),Vector2(17,11),10.)
	for x in range(-3,4):
		for z in range(-4,5):
			if (x+z)%2:continue
			var cross:=Vector2(96.*x,102.*z)
			if protected(cross) or f._central(cross,2.):continue
			var title:String=["漢口街","武昌街","忠孝西路","開封街","衡陽路","凱達格蘭大道","愛國西路","廣州街","和平西路"][z+4]
			for s in [-1.,1.]:
				var pos:=Vector3(cross.x-9.2*s,0.,cross.y-9.25*s)
				if f._near_lot(Vector2(pos.x,pos.z)):continue
				var turn:=0. if s>0. else PI
				f._add("crosswalk",pos,turn,Vector3.ONE)
				_label(title,pos+Vector3(0.,4.36,.24*s),turn,.64,87.)

func shopfront(q:Vector2,face:int,index:int,historic:bool):
	var at:=Vector3(q.x,0.,q.y)
	var angle:=face*PI*.5
	var r:=Basis(Vector3.UP,angle)
	f._add("scooters",at+r*Vector3(6.,0.,16.41),angle,Vector3.ONE)
	f._add("planter",at+r*Vector3(-7.,0.,16.36),angle,Vector3.ONE)
	f._add("lamps",at+r*Vector3(12.,0.,16.28),angle+PI*.5,Vector3.ONE)
	if historic:return
	var brand:String=["理髮","旅社","冰果室","藥局","牛肉麵","鐘錶","茶莊","眼鏡"][posmod(index,8)]
	_label("\n".join(brand.split("")),at+r*Vector3(-11.99,6.13,16.9),angle,.65,72.)

func add_site(road:Vector2,across:Vector2,fuel:bool):
	var q:=road+across*4.
	var turn:=0. if across.x==0. else PI*.5
	var span:=Vector2(12,5) if across.x==0. else Vector2(5,12)
	var footprint:=Rect2(q-span*.5,span)
	var fall:=Rect2(road-Vector2.ONE*10.,Vector2(20,20))
	if across.x==0.:
		fall.position.x+=4.
		fall.size.x=12.
	else:
		fall.position.y+=4.
		fall.size.y=12.
	var mesh=MeshInstance3D.new()
	mesh.rotation.y=turn
	mesh.visibility_range_end=430.
	f.add_child(mesh)
	var labels=[]
	for face in 4:
		var angle:=turn+PI*.5*face
		labels.append(_label("易燃" if fuel else "危樓",Vector3(q.x,4.54,q.y)+Vector3(0,0,6.14 if face%2 else 2.62).rotated(Vector3.UP,angle),angle,.89))
	var id:=sites.size()
	sites.append({"block":f.blocks.size(),"mesh":mesh,"fuel":fuel,"home":footprint,"fall":fall,
		"state":INTACT,"labels":labels,"road":road,"turn":turn})
	f.blocks.append(AABB())
	f._clear_lot(fall.grow(1.))
	_set(id,INTACT)
	lookup[f.blocks.back()]=id

func _set(id:int,state:int):
	var site:=sites[id]
	site.state=state
	var rect:Rect2=site.fall if state==CLOSED else site.home
	var p:=rect.get_center()
	var y:=5.82 if state==INTACT else (2.24 if state==CLOSED else .91)
	f.blocks[site.block]=AABB(Vector3(rect.position.x,-2.,rect.position.y),Vector3(rect.size.x,y+2.,rect.size.y))
	for tag in site.labels:tag.visible=state==INTACT
	var obj:MeshInstance3D=site.mesh
	obj.position=Vector3(p.x,-.035,p.y)
	obj.mesh=f.art[("store" if site.fuel else "workshop") if state==INTACT else ("rockfall" if state==CLOSED else "debris")]
	obj.scale=Vector3(1.,.41 if state==RUIN else 1.,1.)

func reset()->bool:
	pending.clear()
	var changed:=false
	for i in sites.size():
		if sites[i].state==INTACT:continue
		_set(i,INTACT)
		changed=true
	return changed

func _occupied(g,rect:Rect2)->bool:
	for u in g.units:
		if not u.alive:continue
		var pad:float=1.53*u.hull_width+1.42*u.hull_length+.2
		if rect.grow(pad).has_point(Vector2(u.position.x,u.position.z)):return true
	return false

func _sync(g,id:int,state:int):
	_set(id,state)
	if g.net.hosting and g.net.state=="battle":
		g.net.city_update([id,state])

func settle(g):
	if pending.is_empty():return
	var changed:=false
	for id in pending.duplicate():
		if _occupied(g,sites[id].fall):continue
		_sync(g,id,CLOSED)
		pending.erase(id)
		changed=true
	if changed:g.street_changed()

func _effect(g,site:Dictionary):
	var p:Vector2=site.home.get_center()
	var at:=Vector3(p.x,1.88,p.y)
	g.fx.blast(at,"kill" if site.fuel else "snow")
	g.sound.spatial("boom" if site.fuel else "debris",at.distance_to(g.hero.position),g.pan(at))
	if at.distance_squared_to(g.hero.position)<95.*95.:
		g.event("易燃仓库爆炸" if site.fuel else "危楼倒塌，请绕行",2)

func hit(g,wall:AABB,b):
	var id:int=lookup.get(wall,-1)
	if id<0 or sites[id].state!=INTACT:return
	var site:=sites[id]
	if site.fuel or _occupied(g,site.fall):
		_sync(g,id,RUIN)
		if not site.fuel:pending.append(id)
	else:_sync(g,id,CLOSED)
	g.street_changed()
	_effect(g,site)
	if not site.fuel:return
	var q:Vector2=site.home.get_center()
	var origin:=Vector3(q.x,2.,q.y)
	for u in g.units:
		if not u.alive:continue
		var target:Vector3=u.position+Vector3.UP*1.6
		var distance:=origin.distance_to(target)
		if distance>=RADIUS:continue
		if u!=b.owner and u.enemy==b.owner.enemy and (not g.friendly_fire or g.campaign):continue
		if g.block_contact(origin,target,true)!=null:continue
		var damage:=roundi(34.*(1.-distance/RADIUS))
		u.hp=maxf(0.,u.hp-damage)
		if u==g.hero:
			g.shake=1.
			g.under_fire=1.
		if u.hp<=0.:g.eliminate(u,b.owner,b.credited and u.enemy!=b.owner.enemy,false)

func snapshot()->Array:
	var data:=[]
	for i in sites.size():
		if sites[i].state!=INTACT:data.append_array([i,sites[i].state])
	return data

func apply(g,data:Array,live:bool):
	if data.size()%2 or data.size()>2*sites.size():return
	var changed:=false
	for i in range(0,data.size(),2):
		var id:=int(data[i])
		var state:=int(data[i+1])
		if id<0 or id>=sites.size() or state not in [RUIN,CLOSED]:continue
		var site:=sites[id]
		if site.state>=state or (site.fuel and state==CLOSED):continue
		if live and site.state==INTACT:_effect(g,site)
		_set(id,state)
		changed=true
	if changed:g.street_changed()

func chart(brush,center:Vector2,scale1:float):
	for s in [1.,-1.]:
		var c:Vector2=center+OFFICE*s*scale1
		var r:=Rect2(c-PLAZA*.5*scale1,PLAZA*scale1)
		brush.draw_rect(r,Color("#31746d"))
		brush.draw_rect(r.grow(-2.),Color("#b9ead6"),false,1.6)
		var label:="总统府" if s>0 else "台北车站"
		brush.draw_string(FONT,c+Vector2(-35,5),label,HORIZONTAL_ALIGNMENT_CENTER,70,15,Color.WHITE)
	for site in sites:
		var p:Vector2=center+site.road*scale1
		if site.state==CLOSED:
			var a:=Vector2(6.,6.)
			var b:=Vector2(6.,-6.)
			for v in [a,b]:
				brush.draw_line(p-v,p+v,Color("#f9e4b7"),5.,true)
				brush.draw_line(p-v,p+v,Color("#a01f17"),3.,true)
		elif site.state==INTACT:
			var diamond:=PackedVector2Array([p+Vector2.UP*6.,p+Vector2.RIGHT*6.,p+Vector2.DOWN*6.,p+Vector2.LEFT*6.])
			brush.draw_colored_polygon(diamond,Color("#ffb629") if site.fuel else Color("#c46a28"))
			diamond.append(diamond[0])
			brush.draw_polyline(diamond,Color("#412f20"),1.5,true)
			if site.fuel:brush.draw_circle(p,1.8,Color("#502b12"))
		else:brush.draw_circle(p,3.,Color("#645445"))
