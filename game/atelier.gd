extends RefCounted
## Original stylized game miniatures. All values below are visual proportions
## in scene units, with a common playable footprint. No imported third-party mesh.
const BASE=22
# silhouette, visible hubs, width, length, deck, roof, horizontal scale,
# upper offset, silhouette reach, palette, skirt, upper aspect.
const SHAPES=[
	["cast",5,.88,.88,1.32,.68,.92,-.22,3.04,0,0,.96],
	["dog",5,.92,.90,1.48,.81,.96,-.27,3.2,1,0,1.15],
	["cast",7,.94,.94,1.28,.68,1.0,-.16,3.56,2,0,1.14],
	["low",6,.96,.94,1.19,.56,1.11,-.20,3.22,3,1,1.08],
	["low",6,.95,.97,1.14,.50,1.09,-.31,3.05,3,0,1.02],
	["cast",5,.90,.92,1.39,.71,1.02,-.25,3.40,0,1,1.02],
	["dog",5,.83,.86,1.24,.72,.88,.55,3.85,4,0,1.07],
	["cast",5,1.03,.995,1.355,.77,1.243,-.47,3.57,0,0,1.24],
	["dog",7,1.02,1.04,1.52,.79,1.11,-.17,3.98,2,1,1.28],
	["cast",6,1.04,1.02,1.62,1.02,1.18,-.19,3.1,1,0,1.24],
	["cast",5,1.0,.99,1.49,.74,1.16,-.29,3.34,3,0,1.18],
	["box",6,1.03,1.09,1.61,.99,1.16,-.1,3.86,4,2,1.35],
	["dog",6,.98,.98,1.52,.9,1.08,-.09,3.24,5,0,1.25],
	["angle",8,1.06,1.09,1.73,.99,1.08,-.29,3.96,6,1,1.17],
	["king",9,1.14,1.17,1.83,1.12,1.285,-.04,4.26,6,1,1.62],
	["pike",6,1.09,1.04,1.42,.82,1.28,-.28,3.77,3,1,1.31],
	["long",8,1.08,1.18,1.68,1.08,1.16,-.1,4.0,1,0,1.82],
	["long",8,1.12,1.15,1.69,1.0,1.3,-.21,4.3,4,2,1.6],
	["pike",7,1.16,1.14,1.59,.96,1.37,-.33,4.28,3,1,1.51],
	["box",8,1.23,1.21,1.88,1.27,1.48,.15,3.79,2,3,1.68],
	["maus",12,1.28,1.32,2.03,1.32,1.56,1.05,3.97,2,3,1.68],
	["screen",4,.95,1.085,1.14,1.075,1.23,.43,3.42,2,0,1.04],
	["wedge",5,1.0,.87,1.12,.65,1.17,-.61,3.3,2,0,1.4],
	["screen",7,1.0,1.08,1.25,1.01,1.29,.63,4.51,3,0,1.32],
	["twin",8,1.29,1.07,1.25,.87,1.41,-.22,3.57,1,3,1.71],
	["brick",9,1.14,1.23,1.63,1.12,1.36,-.08,4.33,6,1,1.65],
	["wedge",5,1.04,1.03,1.32,.81,1.28,-.32,3.94,0,0,1.57],
	["flat",4,1.05,1.11,1.11,.42,1.21,-.60,3.20,7,1,1.58],
	["open",8,1.1,1.18,1.56,1.18,1.32,.39,4.02,6,0,1.60],
	["box",7,1.12,1.18,1.58,1.37,1.42,.87,3.67,1,0,1.73],
	["open",9,1.16,1.25,1.68,1.31,1.42,1.21,4.53,2,1,1.80],
	["drum",6,.99,1.04,1.33,1.21,1.22,.65,3.95,8,0,1.32],
	["brick",6,1.13,1.16,1.55,1.25,1.43,.72,3.64,4,2,1.79],
	["brick",7,1.11,1.19,1.61,1.35,1.40,.9,3.70,3,0,1.76],
	["open",6,1.,1.06,1.40,1.03,1.20,.47,3.92,1,0,1.58]
]
const COLORS=["6b7654","737050","626a6c","606b46","656952","776c52","95815e","616d59","636f75"]
static var cache={}
static func size_for(id:int)->Vector3:
	var s=SHAPES[id-BASE]
	return Vector3(s[2],s[3],maxf(.91,(s[2]+s[3])*.50))
static func layout(id:int)->Array:
	var v=SHAPES[id-BASE]
	return [Vector3(0,v[4],v[7]),Vector3(0,v[5]*.52,-v[11]*.79),v[8]]
static func build(id:int)->Array:
	if not cache.has(id):
		var artist=load("res://bespoke.gd" if id in [29,36,43] else "res://atelier.gd").new()
		cache[id]=artist.make(id)
	return cache[id]

var verts=PackedVector3Array()
var normals=PackedVector3Array()
var tints=PackedColorArray()
var uv=PackedVector2Array()
var uv2=PackedVector2Array()
var indices=PackedInt32Array()
var pivot=Vector2.ZERO
var motion=Vector2.ZERO
var metal=Color(.245,.236,.217,.22)
var tire=Color(.118,.129,.125,.5)
var edge=Color(.46,.462,.427,.23)
var ink=Color(.055,.065,.064,.52)
var canvas=Color(.51,.42,.29,.55)
var paint
var shade
var light
var s
var kind
var dw
var length
var h
var top
var w
var depth

func mesh():
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=tints
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=uv2
	arrays[Mesh.ARRAY_INDEX]=indices
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	verts=PackedVector3Array()
	normals=PackedVector3Array()
	tints=PackedColorArray()
	uv=PackedVector2Array()
	uv2=PackedVector2Array()
	indices=PackedInt32Array()
	return m

func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,out:Vector3,color:Color):
	var norm=(b-a).cross(c-a).normalized()
	if norm.length_squared()<.5:return
	var reverse=norm.dot(out)>0.
	if not reverse:norm=-norm
	var i=verts.size()
	color=color.darkened(.13*maxf(0.,-norm.y))
	for v in [a,b,c,d]:
		verts.append(v)
		normals.append(norm)
		tints.append(color)
		uv.append(pivot)
		uv2.append(motion)
	if reverse:indices.append_array(PackedInt32Array([i,i+2,i+1,i,i+3,i+2]))
	else:indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))

func box(p:Vector3,dim:Vector3,col:Color,basis=Basis.IDENTITY):
	for axis in 3:
		var a=basis[(axis+1)%3]*dim[(axis+1)%3]*.5
		var b=basis[(axis+2)%3]*dim[(axis+2)%3]*.5
		for sign1 in [-1,1]:
			var v=basis[axis]*sign1
			var q=p+v*dim[axis]*.5
			face(q-a-b,q+a-b,q+a+b,q-a+b,v,col)

func tube(a:Vector3,b:Vector3,r:float,col:Color,n=12,r2=-1.,caps=true):
	if r2<0:r2=r
	var dir=(b-a).normalized()
	var u=dir.cross(Vector3.UP if absf(dir.y)<.98 else Vector3.RIGHT).normalized()
	var v=dir.cross(u)
	var last=u
	for j in range(1,n+1):
		var theta=TAU*j/n
		var next=u*cos(theta)+v*sin(theta)
		face(a+last*r,a+next*r,b+next*r2,b+last*r2,last+next,col)
		if caps:
			face(a,a+last*r,a+next*r,a,-dir,col)
			face(b,b+last*r2,b+next*r2,b,dir,col)
		last=next

func layer(row,roundness):
	var ring=[]
	var y=row[0]
	var x=row[1]
	var z=row[2]
	var dz=row[3]
	var cut=row[4] if row.size()>4 else .19
	if roundness==0:
		for q in [[-1+cut,-1],[1-cut,-1],[1,-1+cut],[1,1-cut],[1-cut,1],[-1+cut,1],[-1,1-cut],[-1,-1+cut]]:
			ring.append(Vector3(x*q[0],y,z*q[1]+dz))
	else:
		for i in roundness:
			ring.append(Vector3(x*cos(TAU*i/roundness),y,dz+z*sin(TAU*i/roundness)))
	return ring

func loft(rows,col,roundness=0):
	var prev
	for k in rows.size():
		var row=rows[k]
		var center=Vector3(0,row[0],row[3])
		var rim=layer(row,roundness)
		for j in rim.size():
			var a=rim[j-1]
			var b=rim[j]
			if k>0:
				var index=verts.size()
				face(prev[j-1],prev[j],b,a,(a+b)*.5-center,col)
				if roundness>20 and verts.size()==index+4:
					for v in 4:
						var q=verts[index+v]
						var radial=Vector3(q.x/(w*w),maxf(0.,q.y/top-.20)*1.45,(q.z-.06)/(depth*depth))
						normals[index+v]=normals[index+v].lerp(radial.normalized(),.78).normalized()
			if k==0 or k==rows.size()-1:
				face(center,a,b,center,Vector3.DOWN if k==0 else Vector3.UP,col)
		prev=rim

func wheel(side,x,y,z,r,index):
	var axis=Vector3.RIGHT*side
	var p=Vector3(side*x,y,z)
	pivot=Vector2(y,z)
	motion=Vector2(r,0.)
	tube(p-axis*.165,p+axis*.16,r,tire,22)
	tube(p+axis*.152,p+axis*.18,r*.87,shade,20,r*.82)
	tube(p+axis*.18,p+axis*.20,r*.69,paint,20,r*.74)
	tube(p+axis*.202,p+axis*.245,r*.29,shade,12,r*.25)
	tube(p+axis*.246,p+axis*.257,r*.19,light,10)
	for j in 8:
		var o=Vector3(0,sin(TAU*j/8),cos(TAU*j/8))
		var pt=p+axis*.201+o*r*.49
		tube(pt,pt+axis*.01,r*.092,ink if index%2 else metal,6)
		if index<0:box(p+o*r,Vector3(.27,.079,.083),metal)
		elif r>.29:
			tube(p+axis*.202+o*r*.327,p+axis*.22+o*r*.327,.017,edge,6)
	tube(p+axis*.168,p+axis*.182,r*.828,light,22,r*.819,false)
	motion=Vector2.ZERO
	pivot=Vector2.ZERO

func running(side):
	var n=s[1]
	var x=dw*1.35
	var half=2.19*length
	var step=2.*half/n
	var spread=kind in ["king","angle"] or s[9]==6
	var radius=minf(.476,step*(.84 if spread else .49))
	for i in n:
		var z=-half+step*(i+.5)
		wheel(side,x+(.064 if i%2==0 else -.062) if spread else x,radius+.105,z,radius,i)
	for end in [-1,1]:wheel(side,x,.66,2.52*length*end,.33,-1)
	box(Vector3(side*x,.93,0),Vector3(.455,.135,5.16*length),tire)
	box(Vector3(side*x,.1,0),Vector3(.44,.09,4.71*length),ink)
	var path=[]
	for j in 34:path.append(Vector2(1.052-.025*sin(PI*j/34),lerpf(-2.52,2.52,j/34.)*length))
	for j in 7:path.append(Vector2(.657+.395*cos(2.22*j/7.),2.52*length+.395*sin(2.22*j/7.)))
	for j in 4:path.append(Vector2(lerpf(.421,.064,j*.25),lerpf(2.52*length+.315,2.27*length,j*.25)))
	for j in 32:path.append(Vector2(.064,lerpf(2.27,-2.27,j/32.)*length))
	for j in 4:path.append(Vector2(lerpf(.064,.421,j*.25),lerpf(-2.27*length,-2.52*length-.315,j*.25)))
	for j in 7:path.append(Vector2(.657+.395*cos(2.22*(1.-j/7.)),-2.52*length-.395*sin(2.22*(1.-j/7.))))
	for i in path.size():
		var at=path[i]
		var next=path[(i+1)%path.size()]
		var d=next-at
		var rot=Basis(Vector3.RIGHT,-atan2(d.x,d.y))
		var p=Vector3(side*x,at.x,at.y)
		pivot=d
		motion=Vector2(1.,6.5/length)
		box(p,Vector3(.535,.069,d.length()*1.01),metal,rot)
		box(p+rot.y*.042,Vector3(.555,.042,.046),edge.darkened(.33),rot)
	pivot=Vector2.ZERO
	motion=Vector2.ZERO
	var guard=s[10]
	box(Vector3(side*x,1.16,0),Vector3(.69,.055,5.8*length),shade)
	for j in 8:
		var z=(j-3.5)*.715*length
		box(Vector3(side*x,1.203,z),Vector3(.66,.046,.70*length),paint)
		if guard:
			var tall=[0,.28,.54,.79][guard]
			box(Vector3(side*(x+.325),1.245-tall*.5,z),Vector3(.059,tall,.702*length),paint if j%3 else shade)
			for e in [-1,1]:box(Vector3(side*(x+.36),1.192,z+.25*e),Vector3(.028,.035,.039),edge)


func loop_link(origin,r):
	var last=origin+Vector3(r,0,0)
	for j in range(1,15):
		var a=TAU*j/14.
		var to=origin+Vector3(r*cos(a),r*sin(a)*.92,0)
		tube(last,to,.025,metal,6)
		last=to

func lamp(p,r):
	tube(p+Vector3.BACK*.17,p,r*1.15,shade,16)
	tube(p,p+Vector3.FORWARD*.013,r,edge,16)
	tube(p+Vector3.FORWARD*.014,p+Vector3.FORWARD*.027,r*.78,Color(.86,.81,.61,.69),14)
	box(p+Vector3(0,-.116,.084),Vector3(.123,.131,.072),metal)
	box(p+Vector3(0,.069,-.033),Vector3(r*1.66,.026,.078),shade)

func body_art(id):
	var l=length*2.95
	var nose=.57 if kind=="pike" else .12
	var taper=.57 if kind in ["cast","low","wedge","king"] else .38
	if kind in ["pike","flat"]:taper=.71
	if kind in ["box","maus","brick"]:taper=.23
	var waist=.825
	var aft=l*(.92 if kind=="pike" else .96)
	var fore=l-((h-waist)*taper*1.6+.16)
	var z0=(aft-fore)*.5
	var l0=(aft+fore)*.5
	var deck=1.30*dw
	loft([[.305,1.01*dw,l*.756,.07,.14],[.75,1.16*dw,l-.056,0,nose],[waist,1.22*dw,l,0,nose],[h-.067,deck,l0+.044,z0,.075],[h,deck-.049,l0,z0,.075]],paint)
	# The visible front and shoulder seams follow the body outline.
	var tilt=atan2(h-waist,l-fore)
	var slope=Basis(Vector3.RIGHT,-tilt)
	var normal=Vector3(0,cos(tilt),-sin(tilt))
	var across=Vector3(0,sin(tilt),cos(tilt))
	var mid=Vector3(0,(h+waist)*.5,-(fore+l)*.5)
	if kind!="pike":
		tube(Vector3(-.95*dw,h-.008,-fore-.014),Vector3(.95*dw,h-.008,-fore-.014),.018,light,8)
		box(mid-across*(Vector2(h-waist,l-fore).length()*.435),Vector3(dw*1.97,.038,.05),shade,slope)
		var hatch=mid+normal*.035+Vector3(-.44*dw,0,0)+across*.136
		box(hatch,Vector3(.485,.068,.328),shade,slope)
		box(hatch+normal*.04,Vector3(.424,.049,.272),light,slope)
		box(hatch+normal*.071,Vector3(.264,.043,.069),tire,slope)
		for z in [-1,1]:
			for x in [-1,1]:
				var bolt=hatch+Vector3.RIGHT*.172*x+across*.099*z
				tube(bolt+normal*.061,bolt+normal*.081,.019,metal,6)
		if kind in ["king","dog","angle","brick","cast"]:
			var tab=mid+Vector3(.48*dw,0,0)+across*.065
			tube(tab,tab+normal*.075,.185,shade,24,.155)
			tube(tab+normal*.07,tab+normal*.135,.121,paint,16,.076)
			tube(tab+normal*.134,tab+normal*.144,.049,tire)
	if kind=="king":
		var lt=mid+across*.39
		tube(lt,lt+Vector3.UP*.175,.038,metal)
		lamp(lt+Vector3.UP*.206,.104)
	for side in [-1,1]:
		var corner=Vector3(side*.89*dw,.795,-l+.02)
		box(corner,Vector3(.102,.193,.198),shade)
		loop_link(corner+Vector3(0,0,-.128),.116)
		tube(Vector3(side*1.025*dw,1.24,-1.62*length),Vector3(side*1.03*dw,1.27,1.7*length),.031,metal)
		var dome=Vector3(side*.61,h+.02,-fore+.315)
		tube(dome,dome+Vector3.UP*.033,.275,shade,20)
		tube(dome+Vector3.UP*.03,dome+Vector3.UP*.073,.243,paint,20)
		box(dome+Vector3.UP*.086,Vector3(.238,.065,.134),shade)
		box(dome+Vector3.UP*.117,Vector3(.195,.024,.086),ink)
		for k in 5:
			var z=lerpf(-1.50,1.52,k*.25)*length
			var px=dw*1.49*side
			box(Vector3(px,1.274,z),Vector3(.106,.12,.073),shade)
			tube(Vector3(px,1.303,z-.032),Vector3(px,1.303,z+.032),.028,edge,8)
		tube(Vector3(dw*1.49*side,1.286,-1.87*length),Vector3(dw*1.49*side,1.286,1.8*length),.033,metal,10)
		var aft1=Vector3(side*.88,h*.63,aft+.069)
		for q in [-1,1]:
			box(aft1+Vector3(q*.082,0,0),Vector3(.069,.18,.24),shade)
		loop_link(aft1+Vector3(0,0,.15),.123)

	for side in [-1,1]:
		running(side)
		# Side boxes, tool rolls, headlights and hand rails.
		var x=side*(dw*1.28)
		for j in 3:
			var z=length*(1.12+.59*j)
			box(Vector3(x,1.36,z),Vector3(.43,.232,.56),shade)
			box(Vector3(x,1.484,z),Vector3(.462,.036,.57),light)
			box(Vector3(x+side*.22,1.40,z),Vector3(.031,.11,.06),metal)
		var f=Vector3(side*dw*1.37,1.33,-2.39*length)
		if kind not in ["king","maus","wedge","twin"]:lamp(f,.104)
		var brim=Vector3(side*dw*1.35,1.19,-2.875*length)
		box(brim+Vector3(0,-.094,-.135),Vector3(.67,.046,.383),paint,Basis(Vector3.RIGHT,-.60))
		for q in [-1,1]:
			tube(brim+Vector3(.21*q-.064,0,0),brim+Vector3(.21*q+.064,0,0),.028,metal,8)
		for i in 3:
			box(Vector3(side*dw*1.12,h*.72+.12,-l*.92+i*.13),Vector3(.10,.082,.09),metal)
		var zdeck=1.89*length if s[7]<.48 else -1.66*length
		var q=Vector3(side*.55,h+.018,zdeck)
		box(q,Vector3(.89,.054,.98),shade)
		for j in 12:box(q+Vector3(0,.035,-.43+j*.078),Vector3(.76,.035,.029),tire)
		if s[9] in [0,3] and kind!="screen":
			var b=Vector3(side*.72,h-.12,l*.935)
			tube(b-Vector3.RIGHT*.5,b+Vector3.RIGHT*.5,.236,shade,16)
			for t in [-1,1]:
				tube(b+Vector3.RIGHT*(.31*t),b+Vector3.RIGHT*(.31*t+.05),.248,metal,16)
		else:
			var b=Vector3(side*.87,.89,l*.94)
			tube(b,b+Vector3.UP*.65,.116,metal)
			tube(b+Vector3.UP*.65,b+Vector3.UP*.68,.127,tire)
		for j in 4:
			box(Vector3(side*dw*1.58,1.21,(-2.5+j*.23)*length),Vector3(.072,.045,.062),metal)
	if id%3==0:
		box(Vector3(0,h+.035,-1.77*length),Vector3(.85,.12,.30),shade)
		for j in 7:box(Vector3((j-3)*.11,h+.105,-1.77*length),Vector3(.092,.045,.28),metal)
	if kind=="twin":
		for side in [-1,1]:
			for j in 8:wheel(side,1.13,.399,-2.19+j*.626,.294,j)
	if kind=="flat":
		loft([[.69,1.50,3.,0,.14],[1.37,1.32,1.36,.63,.05]],paint)
	for j in 5:
		box(Vector3((j-2)*.16,.98,l*.99),Vector3(.12,.21,.052),shade)

func crown(id):
	var r=w
	var d=depth
	var a=top
	tube(Vector3.DOWN*.05,Vector3.UP*.085,r*.91,metal,26)
	if kind in ["cast","pike","low"]:
		var crown_rings=[]
		for k in 11:
			var phi=lerpf(-.26,1.22,float(k)/10.)
			var waist=.908+.092*cos(phi)
			var zshift=.066 if kind=="cast" else .11
			crown_rings.append([a*(sin(phi)+.258)/1.198,r*waist*cos(phi),d*cos(phi),zshift*sin(phi)])
		loft(crown_rings,paint,40)
		for side in [-1,1]:
			for j in 3:
				var p=Vector3(side*r*.934,a*.45,(j-1)*.42)
				tube(p-Vector3.BACK*.155,p+Vector3.BACK*.155,.023,metal,6)
				for t in [-.16,.16]:
					tube(p+Vector3.BACK*t,p+Vector3.BACK*t-Vector3.RIGHT*.16*side,.021,light,6)
	elif kind in ["open","screen"]:
		var short=kind=="screen"
		loft([[0,r*.88,d*.90,0],[.14,r,d,0]],shade)
		box(Vector3(0,.15,0),Vector3(r*1.71,.052,d*1.72),metal)
		for side in [-1,1]:
			box(Vector3(side*r*.94,a*.55,-.22*d),Vector3(.09,a*.92,d*(.81 if short else 1.43)),paint,Basis(Vector3.BACK,side*.13))
			box(Vector3(side*r*.52,a*.55,-.824*d),Vector3(r*1.05,a,.114),paint,Basis(Vector3.RIGHT,-.18)*Basis(Vector3.UP,-side*.22))
			var base=Vector3(side*r*.946,a*.972,-d*.21)
			for k in range(4):
				var z=d*(k-2)*.235
				var pt=base+Vector3(side*.027,-a*.18,z)
				tube(pt,pt+Vector3(side*.055,0,0),.024,metal,8)
			tube(base+Vector3(0,0,-.45*d),base+Vector3(0,0,.39*d),.027,light,8)
			box(Vector3(side*r*.64,.34,d*.48),Vector3(.37,.35,d*.61),shade)
			for j in 3:
				var at=Vector3(.85*side,.35,.24+j*.20)
				tube(at,at+Vector3.UP*.32,.082,metal,8)
			if not short:
				box(Vector3(side*r*.97,a*.35,d*.73),Vector3(.086,a*.55,d*.53),shade)
				box(Vector3(side*r*.68,a*.38,d*.94),Vector3(r*.62,a*.6,.09),paint)
		box(Vector3(0,.21,.17),Vector3(.65,.26,1.01),tire)
	elif kind=="king":
		loft([[0,r*.89,d*.91,.025,.31],[a*.122,r,d,.07,.36],[a*.74,r*.837,d*.949,.118,.33],[a*.96,r*.765,d*.831,.263,.24],[a,r*.729,d*.806,.267,.21]],paint)
		for j in range(6):
			var q=Vector3(-.56+j*.219,a*.869,-.705*d)
			tube(q,q+Vector3(0,.013,-.033),.027,metal,6)
		box(Vector3(0,a*.46,d+.018),Vector3(1.01,.65,.104),shade)
		box(Vector3(0,a*.46,d+.076),Vector3(.95,.61,.064),paint)
		for side in [-1,1]:
			for j in 6:
				var at=Vector3(side*r*.931,a*.56,(j-2)*.18+.51)
				box(at,Vector3(.12,.49,.151),metal,Basis(Vector3.BACK,side*.253))
				for notch in [-.18,0.,.18]:
					box(at+Vector3(side*(.074-notch*.26),notch,0),Vector3(.036,.083,.125),tire,Basis(Vector3.BACK,side*.253))
				for k in [-1,1]:
					box(at+Vector3(side*.067,k*.13,0),Vector3(.07,.063,.142),edge.darkened(.15))
	elif kind=="drum":
		loft([[0,r*.88,d*.88,0],[a*.1,r,d,0],[a*.93,r,d,0],[a,r*.89,d*.88,0]],paint,20)
	else:
		var rise=.69 if kind=="wedge" else (.92 if kind in ["maus","box","brick"] else .77)
		var cut=.11 if kind in ["brick","box","wedge"] else .32
		loft([[0,r*.91,d*.95,0,cut],[a*.24,r,d,.04,cut],[a*.91,r*rise,d*rise,.14,cut],[a,r*rise*.93,d*rise*.95,.16,cut]],paint)
		if kind in ["dog","angle","long"]:
			box(Vector3(0,a*.55,d*.86),Vector3(r*1.46,a*.60,.62),shade)
			for j in 5:
				box(Vector3((j-2)*r*.29,a*.59,d*.86+.33),Vector3(.032,.58,.046),metal)
			if kind=="long":
				for side in [-1,1]:
					tube(Vector3(side*r*.84,a*.6,0),Vector3(side*r*1.16,a*.6,0),.19,shade)
	if kind not in ["open","screen","flat"]:
		var p=Vector3(-r*.36,a+.018,d*.2)
		var loft_h=.216 if kind in ["king","angle","dog","box"] else .116
		tube(p,p+Vector3.UP*loft_h,.285,shade,18)
		for k in 8:
			var phi=TAU*k/8.
			var at=p+Vector3(cos(phi)*.28,loft_h*.53,sin(phi)*.28)
			box(at,Vector3(.049,.072,.131),ink,Basis(Vector3.UP,-phi))
		tube(p+Vector3.UP*loft_h,p+Vector3.UP*(loft_h+.062),.303,light,18)
		var e=Vector3(.35,a-.023,.14)
		tube(e,e+Vector3.UP*.074,.241,shade,16)
		box(e+Vector3.UP*.097,Vector3(.16,.05,.037),metal)
		for j in 2:box(Vector3(.21+j*.19,a+.052,-.303),Vector3(.133,.101,.115),shade)
		for side in [-1,1]:
			var b=Vector3(side*r*.87,a*.47,-d*.33)
			if not kind in ["king","brick","maus"]:
				tube(b-Vector3.BACK*.4,b+Vector3.BACK*.4,.042,shade,6)
			if id%3==1:
				var q=Vector3(side*r*.56,a*.61,d*.86)
				tube(q-Vector3.RIGHT*.29,q+Vector3.RIGHT*.29,.145,canvas)
				for j in [-1,1]:tube(q+Vector3.RIGHT*.18*j,q+Vector3.RIGHT*(.18*j+.033),.155,metal)
	if kind not in ["open","screen"]:
		for side in [-1,1]:
			var foot=Vector3(.61*side,a*.90,.23)
			for z in [-.115,.115]:
				tube(foot+Vector3(0,-.123,z),foot+Vector3(0,.16,z),.018,shade,7)
			tube(foot+Vector3(0,.16,-.13),foot+Vector3(0,.16,.13),.019,light,7)
		for k in range(8):
			var at=Vector3((k-3.5)*.104,a*.95,.61*d)
			box(at,Vector3(.067,.087,.174),metal)
		var b=Vector3(.31,a*.94,-.33*d)
		box(b,Vector3(.348,.141,.182),shade)
		box(b+Vector3(0,.026,-.091),Vector3(.281,.063,.014),ink)
		for i in [-1,1]:
			box(b+Vector3(i*.161,.062,0),Vector3(.026,.076,.239),light)
	var root=Vector3(-r*.63,a*.76,d*.5)
	if kind in ["open","screen"]:root=Vector3(-r*.94,a*.81,.02)
	tube(root,root+Vector3.UP*.21,.046,metal,7)
	tube(root+Vector3.UP*.21,root+Vector3(-.063,1.28+(id%4)*.22,.181),.014,ink,5,.005)

func accent(id):
	var l=s[8]
	var r=[.064,.082,.106,.094,.135][int((id-BASE)/7)]
	var wide=kind in ["king","maus","box","long"]
	if wide:
		box(Vector3(0,0,-.01),Vector3(.913,.568,.419),shade)
		for side in [-1,1]:
			for u in [-1,1]:
				tube(Vector3(side*.35,u*.203,-.182),Vector3(side*.35,u*.203,-.253),.04,light,6)
	if kind not in ["screen","open"]:
		tube(Vector3.BACK*.31,Vector3.FORWARD*.32,r*3.55,paint,16,r*2.6)
	tube(Vector3.BACK*.25,Vector3.FORWARD*.66,r*2.17,shade,16,r*1.55)
	tube(Vector3.FORWARD*.46,Vector3.FORWARD*l,r*1.37,paint,24,r*.94,false)
	for j in [.66,.76,1.04]:
		tube(Vector3.FORWARD*j,Vector3.FORWARD*(j+.057),r*1.56,light,12)
	if kind in ["king","angle","long","screen"] or id in [30,34,39,41,44]:
		tube(Vector3.FORWARD*(l-.32),Vector3.FORWARD*l,r*1.75,shade,14)
		for side in [-1,1]:
			for j in [.10,.235]:
				box(Vector3(side*r*1.66,0,-l+j),Vector3(.028,r*1.5,.07),ink)
	tube(Vector3.FORWARD*l,Vector3.FORWARD*(l+.017),r*1.07,edge,14)
	tube(Vector3.FORWARD*(l+.017),Vector3.FORWARD*(l+.022),r*.82,ink,14)

func make(id:int)->Array:
	s=SHAPES[id-BASE]
	kind=s[0]
	dw=s[2]
	length=s[3]
	h=s[4]
	top=s[5]
	w=s[6]
	depth=s[11]
	paint=Color(COLORS[s[9]])
	shade=paint.darkened(.24)
	light=paint.lightened(.09)
	body_art(id)
	var base_mesh=mesh()
	crown(id)
	var upper=mesh()
	accent(id)
	return [base_mesh,upper,mesh()]
