extends "res://atelier.gd"
## Three original, stylised minis. Coordinates are game-space art controls.
## Static meshes are cached by the existing atelier and animated by patina.
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const BLACK=Color(.075,.083,.081,.52)
const SOFT=Color(.168,.169,.159,.56)
const IRON=Color(.306,.291,.255,.20)
const SILVER=Color(.488,.461,.398,.23)
const LIP=Color(.397,.395,.357,.28)
const GLASS=Color(.083,.187,.207,.33)
const BAND=Color(.226,.201,.161,.45)
var model:int
var wheel_axis:Vector3
var hub:Vector3

func make(id:int)->Array:
	model=id
	return super.make(id)

func body_art(id):
	match id:
		36: king_body()
		29: jade_body()
		43: slate_body()

func crown(id):
	match id:
		36: king_upper()
		29: jade_upper()
		43: slate_upper()

# Each strip is a visible section through a wheel. The groove and the lip
# are separate faces, so the outer rim catches a thin highlight in motion.
func disk(path:Array,n=28):
	var last=Z
	for i in range(1,n+1):
		var phi=TAU*i/n
		var next=Z*cos(phi)+U*sin(phi)
		var a=hub+wheel_axis*path[0][0]+last*path[0][1]
		var b=hub+wheel_axis*path[0][0]+next*path[0][1]
		for j in range(1,path.size()):
			var ring=path[j]
			var c=hub+wheel_axis*ring[0]+next*ring[1]
			var d=hub+wheel_axis*ring[0]+last*ring[1]
			var normal=(last+next)*.5*(ring[0]-path[j-1][0])+wheel_axis*(path[j-1][1]-ring[1])
			face(a,b,c,d,normal,ring[2])
			a=d
			b=c
		last=next

func bolts(count,radius,dx,rad,thick,color,offset=0.):
	for i in count:
		var phase=TAU*(i+offset)/count
		var pt=hub+wheel_axis*dx+(U*sin(phase)+Z*cos(phase))*radius
		tube(pt,pt+wheel_axis*thick,rad,color,6 if rad<.03 else 9)

func driver(side,px,y,z,r,style):
	wheel_axis=side*X
	hub=Vector3(px*side,y,z)
	pivot=Vector2(y,z)
	motion=Vector2(r,0.)
	var center=hub+wheel_axis*.07
	match style:
		0: # Six recessed windows and an outer tooth band
			disk([[-.215,.014],[-.215,r*.88,BLACK],[.115,r*.88,IRON],[.128,r*.96,SILVER],[.164,r*.96,IRON],[.176,r*.87,LIP],[.164,r*.81,shade],[.13,r*.74,IRON],[.13,r*.42,paint],[.185,r*.36,light],[.21,r*.20,shade],[.21,.005,IRON]])
			bolts(8,r*.596,.13,r*.155,.006,BLACK)
			bolts(8,r*.319,.186,.021,.014,LIP,.5)
			for step in 18:
				var rot=Basis(X,TAU*step/18.)
				box(hub+wheel_axis*.13+rot.z*r*.966,Vector3(.072,.079,.067),IRON,rot)
		1: # Open spoke, no filled backing disc
			tube(hub-wheel_axis*.21,center,r*.79,BLACK,22)
			disk([[.044,r*.69],[.044,r*.96,shade],[.132,r,SOFT],[.16,r*.98,LIP],[.17,r*.81,paint],[.14,r*.76,shade],[.04,r*.72,IRON]])
			for step in 7:
				var rot=Basis(X,TAU*step/7.)
				box(center+wheel_axis*.042+rot.z*r*.46,Vector3(.075,.057,r*.73),shade,rot)
				box(center+wheel_axis*.083+rot.z*r*.48,Vector3(.02,.022,r*.65),light,rot)
			tube(center,center+wheel_axis*.125,r*.383,paint,18,r*.28)
			tube(center+wheel_axis*.125,center+wheel_axis*.14,r*.201,IRON,8)
	motion=Vector2.ZERO
	pivot=Vector2.ZERO

func road(side,px,z,r,offset=0.):
	var y=r+.113
	wheel_axis=side*X
	hub=Vector3(side*px,y,z)
	pivot=Vector2(y,z)
	motion=Vector2(r,0.)
	if model==36:
		# Interleaved shallow dishes, with a second shadow disc behind.
		var c=paint if offset>0 else shade
		disk([[-.092,.001],[-.092,r*.96,BLACK],[-.063,r,IRON],[.056,r,SOFT],[.077,r*.99,SILVER],[.094,r*.927,c],[.093,r*.882,light],[.078,r*.855,BAND],[.082,r*.81,shade],[.062,r*.75,c],[.047,r*.58,c],[.087,r*.46,c],[.080,r*.38,shade],[.097,r*.34,light],[.108,r*.29,c],[.148,r*.25,shade],[.157,r*.208,c],[.157,.006,c]])
		tube(hub-wheel_axis*(.305+offset),hub-wheel_axis*.091,r*.90,SOFT,24)
		bolts(12,r*.815,.083,.016,.013,IRON)
		bolts(8,r*.39,.095,.018,.015,LIP,.5)
		tube(hub+wheel_axis*.151,hub+wheel_axis*.167,.065,IRON,10,.054)
	elif model==29:
		# Dark tyre silhouette, broad stepped green rim and windowed centre.
		disk([[-.22,.002],[-.22,r*.95,BLACK],[-.193,r,SOFT],[.165,r,BLACK],[.193,r*.972,SOFT],[.2,r*.854,tire],[.194,r*.826,BLACK],[.216,r*.805,light],[.222,r*.75,paint],[.185,r*.697,shade],[.165,r*.38,paint],[.201,r*.334,light],[.21,r*.27,shade],[.245,r*.231,paint],[.248,.004,paint]],36)
		bolts(10,r*.543,.181,.049,.007,BLACK,.5)
		bolts(10,r*.659,.188,.014,.007,light)
		bolts(8,r*.30,.213,.016,.011,IRON)
		tube(hub+wheel_axis*.247,hub+wheel_axis*.268,.065,shade,12,.052)
		tube(hub+wheel_axis*.269,hub+wheel_axis*.275,.043,light,8)
	else:
		# Paired compact wheels. Their external rocker is static.
		disk([[-.18,.002],[-.18,r*.94,BLACK],[-.155,r,SOFT],[.122,r,BLACK],[.144,r*.969,SOFT],[.151,r*.8,tire],[.163,r*.765,light],[.156,r*.70,shade],[.148,r*.6,paint],[.125,r*.54,IRON],[.127,r*.34,shade],[.151,r*.26,paint],[.151,.003,paint]],20)
		bolts(6,r*.59,.145,.022,.008,BLACK)
		tube(hub+wheel_axis*.15,hub+wheel_axis*.21,r*.29,IRON,12,r*.252)
	motion=Vector2.ZERO
	pivot=Vector2.ZERO

# Retain an unbroken inner band. Resample the decorative shoe centres by
# arc length instead of piling up links around the corners.
func belt(side,x,width,front,rear,low,pitch,sag,drop):
	var path=PackedVector2Array()
	for j in 49:
		var f=j/48.
		path.append(Vector2(lerpf(front.x+front.z,rear.x+rear.z,f)-sag*sin(f*PI)-drop*absf(sin(f*PI*3.)),lerpf(front.y,rear.y,f)))
	for j in range(1,19):
		var a=2.46*j/18.
		path.append(Vector2(rear.x+rear.z*cos(a),rear.y+rear.z*sin(a)))
	path.append(Vector2(.086,low.y+.075))
	path.append(Vector2(.074,low.y))
	path.append(Vector2(.074,low.x))
	path.append(Vector2(.086,low.x-.075))
	for j in range(18,-1,-1):
		var a=2.46*j/18.
		path.append(Vector2(front.x+front.z*cos(a),front.y-front.z*sin(a)))
	var dist=[0.]
	for j in range(1,path.size()):
		dist.append(dist[-1]+path[j-1].distance_to(path[j]))
	var count=roundi(dist[-1]/pitch)
	var spacing=dist[-1]/count
	var pts=[]
	var k=1
	for i in count:
		var meter=i*spacing
		while k<dist.size()-1 and dist[k]<meter:k+=1
		pts.append(path[k-1].lerp(path[k],inverse_lerp(dist[k-1],dist[k],meter)))
	for i in count:
		var pt=pts[i]
		var d=pts[(i+1)%count]-pt
		var rot=Basis(X,-atan2(d.x,d.y))
		var p=Vector3(side*x,pt.x,pt.y)
		box(p+rot.z*d.length()*.5-rot.y*.022,Vector3(width*.92,.036,d.length()+.007),BLACK,rot)
		pivot=d
		motion=Vector2(1.,1./spacing)
		box(p,Vector3(width,.062,spacing*.92),IRON,rot)
		if model==36:
			for q in [-1.,1.]:
				box(p+rot.y*.042+X*width*.26*q,Vector3(width*.46,.044,spacing*.235),LIP,rot*Basis(U,q*.095))
			box(p+rot.y*.036,Vector3(width*.16,.03,spacing*.73),SOFT,rot)
		elif model==29:
			box(p+rot.y*.038,Vector3(width*.963,.029,spacing*.51),SOFT,rot)
			box(p+rot.y*.055,Vector3(width*.74,.026,spacing*.24),LIP,rot)
		else:
			box(p+rot.y*.038,Vector3(width*.88,.046,spacing*.24),LIP,rot)
		var cheek=p+side*X*(width*.5-.011)
		box(cheek,Vector3(.055,.082,spacing*.78),BAND,rot)
		tube(cheek+X*.028*side,cheek+X*.046*side,.023,SILVER,6)
		if model!=36:box(p-rot.y*.05,Vector3(.065,.095,.084),SOFT,rot)
		pivot=Vector2.ZERO
		motion=Vector2.ZERO

func handle(pt,span,rise,col=IRON,r=.016):
	for side in [-1,1]:
		var o=pt+span*.5*side
		tube(o,o+rise,r,col,6)
	tube(pt-span*.51+rise,pt+span*.51+rise,r,col,6)

func parcel(p,dim,col):
	box(p,dim,col)
	var q=p+U*dim.y*.5
	box(q,Vector3(dim.x+.023,.048,dim.z+.027),col.lightened(.108))
	for off in [-.33,.33]:
		box(q+Z*dim.z*off,Vector3(dim.x+.036,.058,.033),BAND)
	box(q-.052*U-X*(dim.x*.5+.018),Vector3(.022,.097,.07),IRON)

func grate(center,xlen,zlen,count):
	box(center,Vector3(xlen+.05,.032,zlen+.063),light)
	box(center+U*.017,Vector3(xlen,.037,zlen),BLACK)
	for k in count:
		var p=center+U*.044+Z*zlen*((k+.5)/count-.50)
		box(p,Vector3(xlen,.031,zlen/count*.48),shade,Basis(X,.34))
	for q in [-1,1]:
		box(center+U*.062+X*q*xlen*.33,Vector3(.017,.029,zlen+.02),IRON)

func vent(pt,r):
	tube(pt,pt+U*.039,r,shade,32)
	tube(pt+U*.04,pt+U*.058,r*.87,BLACK,32)
	for i in range(-5,6):
		var off=i*.148
		var half=r*sqrt(.785-off*off)
		box(pt+Z*off*r+U*.067,Vector3(2.*half,.022,.026),IRON)
	for j in [-1.,1.]:
		box(pt+U*.079+X*j*r*.385,Vector3(.025,.028,1.6*r),LIP)
	tube(pt+U*.06,pt+U*.094,r*.17,light,14)

func fixture(p,r,high=false):
	tube(p-.026*U,p+.044*U,r*1.055,shade,32)
	tube(p+.044*U,p+.078*U,r,paint,32,r*.94)
	var q=p+.078*U
	if high:
		tube(q,q+.16*U,r*.89,shade,24,r*.78)
		for j in 8:
			var rot=Basis(U,j*PI*.25)
			var at=q+rot.x*r*.825+U*.085
			box(at,Vector3(.081,.14,.164),paint,rot)
			box(at+rot.x*.043,Vector3(.016,.057,.124),GLASS,rot)
			box(at+.072*U,Vector3(.10,.022,.185),light,rot)
		q+=U*.169
	tube(q,q+U*.039,r*.85,light,32,r*.8)
	tube(q+U*.039,q+U*.058,r*.741,paint,32)
	handle(q+U*.058,X*.142,U*.052,IRON)
	box(q+Z*r*.83,Vector3(r*.83,.076,.086),shade)

func whip(p,lean_z):
	tube(p,p+U*.121,.061,shade,12,.04)
	tube(p+U*.112,p+U*.225,.031,IRON,9,.023)
	tube(p+U*.222,p+Vector3(.03,1.18,lean_z),.014,BLACK,7,.006)

func king_body():
	loft([[.285,1.09,2.73,.02,.08],[.86,1.124,3.445,-.022,.052],[1.23,1.14,3.19,.119,.048]],shade)
	loft([[.879,1.14,3.457,-.011,.047],[1.245,1.491,3.178,.166,.077],[h-.045,1.446,2.794,.433,.065],[h,1.422,2.753,.449,.064]],paint)
	# Angular shoulders, up-swept leading panels and a stepped skirt.
	for side in [-1,1]:
		var out=X*side
		belt(side,1.518,.742,Vector3(.786,-2.957,.427),Vector3(.718,2.941,.399),Vector2(-2.325,2.317),.177,.051,.011)
		for i in 9:
			var stagger=.152 if i%2 else -.052
			road(side,1.522+stagger,-2.236+.559*i,.482,stagger)
		driver(side,1.638,.786,-2.957,.392,0)
		driver(side,1.622,.718,2.941,.359,1)
		box(out*1.515+U*1.327,Vector3(.821,.053,6.176),shade)
		for i in 8:
			var at=out*1.723+U*1.371+Z*((i-3.5)*.765)
			box(at,Vector3(.43,.053,.759),paint)
			var cover=at+out*.21-U*.137
			var tall=.258 if i!=5 else .21
			box(cover,Vector3(.045,tall,.758),paint,Basis(Z,-side*.105))
			box(cover+U*.096+out*.018,Vector3(.031,.032,.736),light)
			for e in [-.282,.282]:
				var p=cover+Z*e+out*.023+U*.018
				tube(p,p+.018*out,.022,IRON,6)
		box(out*1.53+Vector3(0,1.227,-3.344),Vector3(.806,.072,.657),paint,Basis(X,-.428))
		for i in [-1,1]:
			box(out*(1.53+i*.37)+Vector3(0,1.27,-3.344),Vector3(.04,.048,.676),shade,Basis(X,-.428))
		box(out*1.53+Vector3(0,1.151,3.296),Vector3(.816,.052,.545),paint,Basis(X,.794))
		# Raised side fittings and a shallow hanging cable.
		var last=Vector3(side*1.51,1.73,-1.955)
		for i in range(1,21):
			var f=i/20.
			var q=Vector3(side*1.534,1.698-.195*sin(PI*f),lerpf(-1.955,2.644,f))
			tube(last,q,.027,IRON,7)
			tube(last+U*.067,q+U*.067,.019,BAND,6)
			if i%4==0:box(q+U*.035,Vector3(.123,.145,.076),shade)
			last=q
		fixture(out*.617+Vector3(0,h,-1.917),.245)
		box(out*.597+Vector3(0,h+.057,-2.183),Vector3(.231,.127,.104),shade)
		box(out*.597+Vector3(0,h+.072,-2.242),Vector3(.175,.047,.017),GLASS)
		for i in 2:vent(out*.826+Vector3(0,h+.012,1.99+.795*i),.372)
		grate(out*1.306+Vector3(0,h+.016,2.322),.16,1.335,14)
		var chimney=out*.642+Vector3(0,.773,3.277)
		box(chimney,Vector3(.474,.477,.202),shade)
		tube(chimney,chimney+U*.801+Z*.145,.092,BAND,14)
		tube(chimney+U*.777+Z*.145,chimney+U*.944+Z*.247,.109,IRON,14)
		tube(chimney+U*.943+Z*.247,chimney+U*.949+Z*.25,.081,BLACK,14)
		var tow=out*1.122+Vector3(0,.902,-3.432)
		box(tow,Vector3(.121,.236,.27),shade)
		loop_link(tow-Z*.169,.118)
		for j in 3:
			var q=out*(1.134+j*.058)+Vector3(0,1.052+j*.066,-3.237+j*.075)
			box(q,Vector3(.086,.083,.092),IRON)
	var norm=Vector3(0,.757,-.654)
	var slope=Basis(X,-.708)
	var tab=Vector3(.684,1.434,-2.858)
	tube(tab-norm*.072,tab+norm*.07,.186,shade,28,.168)
	tube(tab+norm*.065,tab+norm*.161,.154,paint,24,.098)
	tube(tab+norm*.16,tab+norm*.171,.064,BLACK,18)
	box(Vector3(0,1.805,-2.371),Vector3(2.717,.043,.04),shade,slope)
	box(Vector3(0,1.021,-3.32),Vector3(2.237,.059,.077),BAND,slope)
	var anchor=Vector3(0,1.689,-2.429)
	tube(anchor,anchor+U*.21,.048,shade)
	lamp(anchor+U*.218,.114)
	grate(Vector3(0,h+.021,2.542),.715,.775,9)
	for side in [-1,1]:handle(Vector3(side*.3,h+.021,2.002),Z*.203,U*.08)

func king_upper():
	tube(-U*.043,U*.114,1.147,shade,40)
	loft([[.052,1.157,1.424,.059,.272],[.168,1.296,1.608,.098,.293],[.937,1.094,1.492,.135,.268],[1.068,1.041,1.409,.212,.239],[1.119,1.008,1.356,.212,.223]],paint)
	loft([[1.113,1.012,1.364,.212,.226],[1.137,.984,1.339,.212,.228]],shade)
	loft([[1.134,.984,1.339,.212,.228],[1.149,.968,1.316,.21,.228]],paint)
	fixture(Vector3(-.543,1.145,.444),.357,true)
	fixture(Vector3(.456,1.146,-.105),.267)
	vent(Vector3(.05,1.146,.942),.216)
	whip(Vector3(.749,1.144,1.097),.28)
	for side in [-1,1]:
		var out=X*side
		var p=out*.643+Vector3(0,1.195,-.805)
		box(p,Vector3(.261,.153,.176),shade)
		box(p-Z*.091,Vector3(.208,.066,.027),GLASS)
		box(p+U*.087,Vector3(.27,.035,.216),light)
		handle(out*.832+Vector3(0,1.14,-.29),Z*.292,U*.091)
		var rot=Basis(Z,side*.253)
		for i in 5:
			var at=out*1.212+Vector3(0,.628,.215+.197*i)
			box(at,Vector3(.116,.567,.177),BAND,rot)
			for dz in [-.064,.064]:
				box(at+rot.x*side*.058+Z*dz,Vector3(.062,.611,.041),IRON,rot)
			for y in [-.195,0.,.195]:
				box(at+rot.x*side*.055+rot.y*y,Vector3(.074,.084,.141),SOFT,rot)
			for y in [-.104,.104]:
				box(at+rot.x*side*.077+rot.y*y,Vector3(.061,.068,.224),LIP,rot)
			box(at-rot.x*side*.033+rot.y*.317,Vector3(.189,.073,.051),shade,rot)
		for y in [.23,.761]:
			for j in 3:
				var a=out*(.609+j*.055)+Vector3(0,y,-1.511+(y-.168)*.184)
				tube(a+Z*.057,a-Z*.034,.023,IRON,6)
		tube(out*1.25+Vector3(0,.24,-.984),out*1.25+Vector3(0,.24,1.123),.015,shade,6)
	# Inset back plate with clamps, a rim and a lifting handle.
	box(Vector3(0,.557,1.681),Vector3(1.242,.825,.077),shade,Basis(X,-.101))
	box(Vector3(0,.551,1.726),Vector3(1.135,.725,.085),paint,Basis(X,-.101))
	handle(Vector3(-.32,.603,1.75),U*.249,Z*.09)
	for j in [-1,1]:box(Vector3(.504,.558+.215*j,1.764),Vector3(.361,.093,.084),IRON)

func jade_body():
	loft([[.309,1.026,2.364,.047,.133],[.712,1.174,2.975,.024,.075],[.788,1.172,3.003,.021,.069],[1.287,1.176,2.466,.416,.047],[h,1.145,2.369,.444,.041]],paint)
	for side in [-1,1]:
		var out=X*side
		belt(side,1.415,.596,Vector3(.74,-2.655,.386),Vector3(.748,2.655,.41),Vector2(-2.144,2.145),.145,.014,.008)
		for z in [-1.986,-.925,.055,1.018,1.978]:road(side,1.422,z,.464)
		driver(side,1.436,.74,-2.655,.342,1)
		driver(side,1.476,.748,2.655,.367,0)
		# Thin fenders terminating in bent aprons, no vertical skirt.
		box(out*1.437+U*1.205,Vector3(.613,.04,5.552),shade)
		for end in [-1,1]:
			var prev=out*1.437+Vector3(0,1.205,end*2.713)
			for i in range(1,8):
				var a=i*.196
				var to=out*1.437+Vector3(0,.781+.424*cos(a),end*(2.713+.453*sin(a)))
				var beam=Basis(X,end*(a-.098))
				box((prev+to)*.5,Vector3(.617,.037,prev.distance_to(to)+.012),paint,beam)
				box((prev+to)*.5+out*.298,Vector3(.025,.065,prev.distance_to(to)+.012),light,beam)
				prev=to
		for i in 4:
			var at=out*1.408+Vector3(0,1.335,-1.413+i*1.143)
			parcel(at,Vector3(.47,.213,1.042),shade if i%2 else paint)
			if side<0:
				for offset in [-.22,.22]:box(at+out*.245+Z*offset,Vector3(.026,.119,.056),IRON)
		for e in [-1.,1.]:
			var p=out*1.699+Vector3(0,1.245,e*2.318)
			tube(p,p-out*.466+U*.117,.023,light,7)
		var points=out*.924+Vector3(0,.783,-2.929)
		box(points,Vector3(.171,.124,.162),shade)
		loop_link(points-Z*.102,.094)
		var tank=out*.698+Vector3(0,1.142,2.995)
		tube(tank-X*.57,tank+X*.57,.261,shade,28)
		for e in [-1,1]:
			tube(tank+X*.477*e,tank+X*.513*e,.273,IRON,26)
			tube(tank+X*.566*e,tank+X*.583*e,.267,light,26)
			tube(tank+X*.578*e,tank+X*.585*e,.225,paint,26)
			box(tank+X*.419*e-U*.211-Z*.2,Vector3(.072,.09,.422),BAND)
		handle(tank+U*.118+Z*.225,X*.264,Z*.052)
		grate(out*.587+Vector3(0,h+.013,1.883),.917,.702,10)
		box(out*.577+Vector3(0,h+.02,1.143),Vector3(.936,.052,.516),shade)
		handle(out*.577+Vector3(0,h+.047,1.143),X*.245,U*.041)
	grate(Vector3(0,h+.012,2.549),1.849,.347,6)
	fixture(Vector3(-.748,h,-1.651),.259)
	for j in 2:
		var at=Vector3(-.907+j*.24,h+.041,-1.932)
		box(at,Vector3(.211,.097,.153),shade)
		box(at-Z*.081,Vector3(.168,.04,.029),GLASS)
	var base=Vector3(.742,1.266,-2.066)
	for i in [-1,1]:
		lamp(base+X*i*.121+U*.079,.09 if i<0 else .079)
		handle(base+X*i*.251-U*.058,Z*.22,U*.285,shade,.018)
	for z in [-.113,.105]:
		tube(base+Vector3(-.256,.227,z),base+Vector3(.256,.227,z),.019,shade,7)
	var tilt=Basis(X,-.493)
	for i in range(5):
		var at=Vector3((i-2)*.183,1.029,-2.553)
		box(at,Vector3(.172,.093,.438),BAND,tilt)
		for k in [-1,1]:box(at+tilt.y*.055+tilt.z*.134*k,Vector3(.169,.046,.066),IRON,tilt)
	for i in [-1,1]:
		var at=Vector3(.616*i,1.063,-2.546)
		box(at,Vector3(.38,.053,.059),shade,tilt)

func jade_upper():
	# Low asymmetric dome. Use many short, smoothly shaded rings, and
	# raised rim strips instead of a generic round cap.
	tube(-U*.035,U*.09,1.093,shade,40)
	loft([[.05,1.044,1.043,.0],[.113,1.199,1.213,.0],[.21,1.245,1.26,.022],[.32,1.212,1.23,.05],[.445,1.115,1.14,.079],[.55,.981,.999,.098],[.641,.829,.817,.127],[.705,.682,.669,.137],[.749,.542,.558,.14],[.773,.43,.392,.134]],paint,52)
	fixture(Vector3(-.404,.724,.185),.284,true)
	fixture(Vector3(.398,.721,.188),.273)
	whip(Vector3(.686,.565,.54),.204)
	var pt=Vector3(-.34,.659,-.547)
	box(pt,Vector3(.269,.142,.229),shade,Basis(X,-.224))
	box(pt+Vector3(0,.022,-.119),Vector3(.209,.069,.036),GLASS)
	var lt=Vector3(.649,.495,-.812)
	tube(lt+Z*.217,lt-Z*.11,.173,shade,24)
	tube(lt-Z*.11,lt-Z*.137,.151,IRON,24)
	tube(lt-Z*.138,lt-Z*.142,.133,GLASS,24)
	for i in [-1.,1.]:
		tube(lt+Vector3(.124*i,-.044,0),lt+Vector3(.116*i,-.174,.139),.024,IRON,7)
	# Bent grab rails follow the shoulder rather than floating beyond it.
	for side in [-1.,1.]:
		var out=X*side
		for span in [[-.785,-.204],[.243,.854]]:
			var last
			for j in range(7):
				var a=lerpf(span[0],span[1],j/6.)
				var dir=out*cos(a)+Z*sin(a)
				var p=dir*1.268+U*.38+Z*.059
				if j>0:tube(last,p,.019,light,8)
				if j in [0,6]:tube(p-dir*.173,p,.024,shade,8)
				last=p
		var roll=Vector3(side*.419,.338,1.19)
		var axis=(X-Z*side*.316).normalized()
		tube(roll-axis*.39,roll+axis*.39,.128,canvas,18)
		for k in [-1,1]:tube(roll+axis*k*.267,roll+axis*k*.303,.143,BAND,14)
		handle(out*.598+U*.584+Z*.568,Z*.174,U*.124,IRON)
	# Visible contour at the front.
	for i in range(7):
		var p=Vector3(0,.385,-1.061-.059*i)
		tube(p,p-.063*Z,.283-.017*i,shade if i%2 else paint,28,.274-.017*i)


func slate_body():
	loft([[.285,.952,2.626,.081,.081],[.727,1.049,3.127,.075,.062],[.918,1.122,2.884,.172,.09],[1.052,1.144,2.646,.214,.074]],shade)
	loft([[.995,1.435,2.805,.157,.089],[1.096,1.465,2.725,.201,.069],[h,1.398,2.703,.211,.072]],paint)
	for side in [-1,1]:
		var out=X*side
		belt(side,1.284,.459,Vector3(.658,-2.865,.322),Vector3(.626,2.978,.312),Vector2(-2.31,2.383),.135,.034,.022)
		driver(side,1.303,.658,-2.865,.29,0)
		driver(side,1.305,.626,2.978,.278,1)
		for i in 4:
			var z=-1.863+i*1.251
			var p=out*1.521+U*.487+Z*z
			for j in [-1,1]:
				var dz=j*.307
				road(side,1.282,z+dz,.272)
				var o=p+Z*dz-.102*U
				tube(o-.065*out,o+.011*out,.086,shade,14)
				tube(o+.011*out,o+.031*out,.05,IRON,8)
				box(p+Z*dz*.5-U*.023,Vector3(.071,.085,.36),shade,Basis(X,.478*j))
				box(p+out*.029+Z*dz*.5-U*.03,Vector3(.021,.032,.339),light,Basis(X,.478*j))
			tube(p-out*.384,p+out*.051,.115,shade,14)
			tube(p+out*.049,p+out*.077,.071,light,10)
			tube(p+out*.077,p+out*.092,.043,IRON,6)
			for j in 4:
				box(p+Vector3(-side*.044,.169+j*.031,0),Vector3(.143,.024,.769-j*.094),IRON if j%2 else shade)
			for j in [-1,1]:
				box(p+Vector3(-side*.051,.206,.199*j),Vector3(.161,.14,.046),SOFT)
		for i in 3:
			var z=-1.238+i*1.251
			hub=out*1.272+U*.777+Z*z
			wheel_axis=out
			pivot=Vector2(hub.y,z)
			motion=Vector2(.105,0.)
			tube(hub-out*.211,hub+out*.12,.105,BLACK,16)
			tube(hub+out*.12,hub+out*.14,.074,IRON,14)
			tube(hub+out*.14,hub+out*.15,.044,shade,12)
			pivot=Vector2.ZERO
			motion=Vector2.ZERO
		box(out*1.258+U*1.055,Vector3(.606,.055,5.969),paint)
		for e in [-1.,1.]:
			box(out*1.26+U*.96+Z*(.058+e*3.105),Vector3(.605,.055,.454),paint,Basis(X,e*.452))
		for j in 5:
			box(out*1.543+U*1.021+Z*(j*1.13-2.3),Vector3(.057,.154,.063),IRON)
		# Narrow boxes and stowed rails break up the low rear deck.
		for i in 2:
			parcel(out*1.169+Vector3(0,1.265,1.83+i*.732),Vector3(.451,.226,.686),shade)
		for y in [1.18,1.275]:
			tube(out*1.445+U*y-Z*1.128,out*1.445+U*y+Z*1.225,.033,BAND,9)
		for z in [-.91,.23,1.032]:
			box(out*1.445+U*1.215+Z*z,Vector3(.096,.193,.055),shade)
		handle(out*1.034+U*1.126-Z*2.38,X*.219,U*.104,IRON)
		handle(out*.835+U*.628+Z*3.143,X*.246,Z*.123)
		var p=out*.86+U*.659-Z*2.991
		box(p,Vector3(.142,.186,.167),shade)
		loop_link(p-Z*.094,.087)
		grate(out*.54+U*1.155-Z*1.301,.919,.542,8)
		grate(out*.469+U*1.156+Z*2.52,.695,.533,7)
		for i in 3:
			box(out*(.744+.088*i)+U*.784+Z*3.154,Vector3(.061,.41,.077),shade)
	# Uneven front deck with a single raised off-centre hatch.
	box(Vector3(-.574,1.233,-2.074),Vector3(.854,.184,.608),shade)
	box(Vector3(-.574,1.34,-2.074),Vector3(.77,.079,.552),paint)
	box(Vector3(-.574,1.251,-2.395),Vector3(.549,.065,.043),GLASS)
	box(Vector3(-.574,1.332,-2.415),Vector3(.653,.036,.193),light)
	handle(Vector3(-.574,1.378,-2.074),Z*.185,U*.059)
	grate(Vector3(.551,1.159,-2.099),.784,.543,7)
	lamp(Vector3(-1.231,1.262,-2.578),.098)
	for i in range(4):
		var z=-.381+i*.249
		box(Vector3(0,.734,3.219)+X*z,Vector3(.184,.239,.051),shade)
		box(Vector3(0,.728,3.253)+X*z,Vector3(.135,.161,.036),IRON)
	tube(Vector3(-.732,1.065,3.083),Vector3(.666,1.065,3.083),.13,BAND,20)
	for j in [-.437,.443]:tube(Vector3(j,1.065,3.083),Vector3(j+.056,1.065,3.083),.14,IRON,14)

# A folded, double-sided painted panel, with visibly separate edges.
func blade(a,b,c,d,normal):
	var n=normal.normalized()
	var thickness=n*.049
	var points=[a,b,c,d]
	face(a,b,c,d,n,paint)
	face(a-thickness,b-thickness,c-thickness,d-thickness,-n,shade)
	var mid=(a+b+c+d)*.25
	for k in 4:
		var p=points[k-1]
		var q=points[k]
		face(p,q,q-thickness,p-thickness,(p+q)*.5-mid,light if k==3 else IRON)

func slate_upper():
	tube(-U*.043,U*.073,1.071,shade,36)
	tube(U*.073,U*.112,1.184,IRON,36)
	tube(U*.112,U*.156,1.168,paint,36)
	box(Vector3(0,.185,.177),Vector3(1.449,.089,1.467),shade)
	for side in [-1.,1.]:
		var out=X*side
		var a=Vector3(side*.085,.183,-1.03)
		var b=Vector3(side*.731,.167,-.926)
		var c=Vector3(side*.779,1.213,-.789)
		var d=Vector3(side*.084,1.264,-.871)
		var e=Vector3(side*1.067,.187,-.473)
		var f=Vector3(side*1.228,1.072,-.292)
		var j=Vector3(side*.984,.206,.679)
		var k=Vector3(side*1.113,.922,.87)
		blade(a,b,c,d,-Z+.15*out)
		blade(b,e,f,c,.789*out-.615*Z)
		blade(e,j,k,f,out+.099*Z-.149*U)
		tube(d,c,.021,light,7)
		tube(c,f,.021,light,7)
		tube(f,k,.022,light,7)
		tube(b,c,.022,shade,7)
		tube(e,f,.023,shade,7)
		for v in [.14,.33,.52,.71,.90]:
			var p=e.lerp(f,v)+Z*.031
			tube(p-out*.021,p+out*.029,.026,LIP,7)
		for q in [.22,.76]:
			var p=j.lerp(k,q)
			box(p,Vector3(.073,.146,.079),shade)
			tube(p-out*.044,p+out*.047,.025,LIP,7)
		handle(f.lerp(k,.52)-U*.067,Z*.295,U*.166,shade,.019)
		# The open back is modelled from both sides.
		tube(Vector3(side*.675,.173,-.14),Vector3(side*.688,.624,-.473),.077,IRON)
		tube(Vector3(side*.614,.593,-.482),Vector3(side*.824,.593,-.482),.112,shade,14)
		tube(Vector3(side*.919,.174,.315),Vector3(side*1.053,.94,.675),.024,light,7)
	box(Vector3(0,.529,-.231),Vector3(.609,.486,1.368),IRON)
	box(Vector3(0,.781,-.254),Vector3(.529,.105,1.308),shade)
	for i in 6:
		box(Vector3(0,.849,-.751+i*.147),Vector3(.434,.042,.072),LIP)
	box(Vector3(0,.554,-1.02),Vector3(.456,.635,.149),shade,Basis(X,-.117))
	box(Vector3(0,1.047,-.879),Vector3(.216,.386,.102),paint,Basis(X,-.117))
	whip(Vector3(.952,.247,.553),.15)
	interior()

# Open interior, decorative only. The rear and overhead inspection views
# expose both sides of the ribs. All small objects share the upper mesh.
const HIDE=Color(.379,.225,.13,.68)
const STITCH=Color(.651,.492,.294,.68)
const WOOD=Color(.471,.343,.208,.68)
const CLOTH=Color(.383,.406,.265,.68)
const IVORY=Color(.8,.77,.61,.69)

func seat(side):
	var out=X*side
	var p=out*.528+U*.369+Z*.821
	var frame=Basis(U,-side*.113)
	for i in [-1,1]:
		var base=p+X*.158*i
		tube(base-U*.194-Z*.149,base-U*.025+Z*.136,.018,IRON,7)
		tube(base-U*.194+Z*.117,base-U*.025-Z*.136,.018,LIP,7)
		tube(base-U*.042+Z*.137,base+U*.304+Z*.185,.016,IRON,8)
		tube(base-U*.188+Z*.118,base-U*.188-Z*.149,.024,shade,8)
		tube(base+U*.275+Z*.13,base+U*.275+Z*.219,.026,IRON,8)
	box(p,Vector3(.441,.055,.361),shade,frame)
	box(p+U*.055,Vector3(.417,.075,.345),HIDE,frame)
	box(p+U*.089,Vector3(.376,.021,.306),HIDE.lightened(.055),frame)
	for j in [-1,1]:
		tube(p+X*j*.177+U*.097-Z*.126,p+X*j*.177+U*.097+Z*.124,.006,STITCH,6)
	var back=p+U*.265+Z*.159
	box(back,Vector3(.407,.18,.075),HIDE,Basis(X,.154))
	box(back+Z*.043,Vector3(.312,.112,.024),BAND,Basis(X,.154))
	for i in [-1,1]:
		box(back+Z*.048+X*.111*i,Vector3(.04,.14,.023),IRON)
		for j in [-1,1]:
			var bolt=back+Z*.055+X*.111*i+U*j*.039
			tube(bolt,bolt+.017*Z,.012,SILVER,6)

func trim_line(a,b,r=.017):
	tube(a,b,r,IRON,8)
	for j in 4:
		var p=a.lerp(b,(j+.5)*.25)
		tube(p-U*.024,p+U*.024,.022,LIP,7)

func interior():
	# Narrow wood and steel walkways over an inset floor.
	box(U*.224+Z*.559,Vector3(1.489,.054,.929),SOFT)
	for side in [-1.,1.]:
		var out=X*side
		for j in range(5):
			var p=out*(.387+.111*j)+U*.259+Z*.096
			box(p,Vector3(.099,.029,1.064),WOOD.darkened(.06*(j%3)))
			for z in [-.403,.377]:
				tube(p+Z*z+U*.012,p+Z*z+U*.017,.011,IRON,6)
		for q in [-.242,.448]:
			box(out*.639+U*.286+Z*q,Vector3(.587,.024,.035),IRON)
		seat(side)
		# Folded inner ribs, lap joints, contrasting fasteners.
		for t in [.045,.39,.725,.964]:
			var p=Vector3(side*lerpf(1.067,.984,t),.193,lerpf(-.473,.679,t))
			var q=Vector3(side*lerpf(1.228,1.113,t),lerpf(1.072,.922,t),lerpf(-.292,.87,t))
			p-=out*.069
			q-=out*.069
			tube(p,q,.035,shade,6)
			tube(p-out*.029,q-out*.029,.012,LIP,6)
			for j in [.241,.531,.854]:
				var a=p.lerp(q,j)
				tube(a,a-out*.048,.019,IRON,6)
				tube(a-out*.045,a-out*.053,.012,SILVER,6)
		for level in [.16,.52,.93]:
			var a=Vector3(side*.715,lerpf(.167,1.213,level),lerpf(-.926,-.789,level))
			var b=Vector3(side*lerpf(1.067,1.228,level),lerpf(.187,1.072,level),lerpf(-.473,-.292,level))
			a+=Z*.071-out*.054
			b+=Z*.042-out*.083
			trim_line(a,b)
			trim_line(a,Vector3(side*.156,a.y+.021,a.z-.108))
		var shelf=out*.82+U*.507+Z*.17
		box(shelf,Vector3(.324,.048,.781),shade)
		for z in [-.149,.487]:
			var p=out*.828+U*.499+Z*z
			tube(p-out*.157,p+out*.109-U*.199,.018,IRON,7)
		var case1=out*.826+U*.624+Z*.366
		parcel(case1,Vector3(.266,.193,.312),CLOTH)
		handle(case1+U*.114,Z*.131,U*.044,BAND,.012)
		# Rolled canvas and leather straps above the shelf.
		var roll=out*.958+U*.828+Z*.086
		tube(roll-Z*.271,roll+Z*.273,.094,WOOD if side<0 else CLOTH,18)
		tube(roll+Z*.272,roll+Z*.28,.081,BAND,14)
		tube(roll+Z*.28,roll+Z*.286,.06,CLOTH,14)
		for dz in [-.172,.172]:
			var a=roll+Z*dz
			tube(a-Z*.019,a+Z*.019,.101,BAND,16)
			box(a-out*.099,Vector3(.017,.046,.041),LIP)
			tube(a,a+out*.131,.024,shade,8)
		# A pipe handhold and two curved cable runs, local to the interior.
		var p=out*.684+U*.844-Z*.621
		handle(p,U*.241,Z*.097,light,.021)
		for j in [0.,.05]:
			var prev=p+U*j
			for k in range(1,12):
				var f=k/11.
				var end=Vector3(side*(.684+.184*f),.844-.241*f-.178*sin(f*PI)+j,-.621+.752*f)
				tube(prev,end,.012,BLACK,6)
				prev=end
	# Inset footwell with diamond tread and a narrow threshold.
	box(Vector3(0,.258,.824),Vector3(.558,.027,.622),IRON)
	for j in 6:
		for q in 5:
			var p=Vector3((q-2)*.097,.278,.598+j*.087)
			box(p,Vector3(.064,.012,.017),LIP,Basis(U,.57 if (j+q)%2 else -.57))
	handle(Vector3(0,.154,1.109),X*.488,-U*.079,IRON,.022)
	tube(Vector3(-.387,.222,1.034),Vector3(.387,.222,1.034),.035,LIP,10)
	# Panel seams and brass trim on the central decorative mass.
	box(Vector3(0,.555,.461),Vector3(.608,.493,.044),shade)
	box(Vector3(0,.559,.493),Vector3(.515,.398,.032),IRON)
	box(Vector3(0,.567,.521),Vector3(.451,.341,.029),SOFT)
	box(Vector3(0,.568,.538),Vector3(.397,.272,.025),BAND)
	for j in [-1,1]:
		for i in [-1,1]:
			var pt=Vector3(.232*i,.549+.165*j,.505)
			tube(pt,pt+Z*.024,.019,SILVER,6)
		box(Vector3(.279*j,.527,.491),Vector3(.061,.257,.06),LIP)
		for i in range(4):
			var at=Vector3(.232*j,.848,-.633+i*.287)
			tube(at,at+U*.028,.023,SILVER,6)
	handle(Vector3(0,.834,.223),X*.225,U*.087,IRON,.021)
	box(Vector3(0,.568,.562),Vector3(.226,.098,.023),BLACK)
	for j in 4:box(Vector3((j-1.5)*.041,.572,.576),Vector3(.018,.047,.006),IVORY)
	# Asymmetric stowage: folded map and two small rear-facing dials.
	var atlas=Vector3(-.811,.559,-.043)
	box(atlas,Vector3(.228,.04,.261),HIDE)
	box(atlas+U*.024,Vector3(.204,.009,.237),IVORY,Basis(U,.067))
	box(atlas+U*.031,Vector3(.019,.009,.222),BAND,Basis(U,.067))
	var panel=Vector3(.811,.657,-.058)
	box(panel,Vector3(.279,.231,.163),shade)
	box(panel+Z*.089,Vector3(.241,.184,.031),SOFT)
	for i in [-1,1]:
		var d=panel+Vector3(.056*i,.023,.098)
		tube(d,d+Z*.031,.051,LIP,18)
		tube(d+Z*.03,d+Z*.034,.041,IVORY,16)
		tube(d+Z*.034,d+Z*.037,.036,BLACK,16)
		tube(d+Z*.04,d+Vector3(.022*i,.015,.041),.004,STITCH,5)
		box(d+Vector3(0,-.081,.021),Vector3(.046,.028,.022),HIDE)
