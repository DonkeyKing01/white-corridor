extends "res://valley.gd"
# Independent roads, height fields and town lots. Share the terrain renderer and
# baked village assets. The minimap, bot traction and roads use this same data.
const WOOD=[Vector2(-286,80),Vector2(12,248),Vector2(2,-245),Vector2(295,-64)]
const RIDGE=[Vector2(-108,219),Vector2(306,115),Vector2(-304,-122),Vector2(116,-230)]
var district:int
func _init(id=2):
	district=id
	base_dir="res://timber/" if id==2 else "res://pass/"
	map_seed=512457 if id==2 else 190287
	var q=WOOD if id==2 else RIDGE
	var a=q[0]
	var b=q[1]
	var c=q[2]
	var d=q[3]
	var south=Vector2(0,510)
	var north=Vector2(0,-510)
	hubs=q+[south,north]
	if id==2:
		roads=[
			[Vector2(-68,700),south,Vector2(-32,430),Vector2(-32,330),b,Vector2(87,92),Vector2(54,15),Vector2(-25,-120),c,Vector2(-12,-353),north,Vector2(46,-700)],
			[south,Vector2(-202,327),a,Vector2(-233,-135),Vector2(-141,-296),north],
			[Vector2(-32,430),Vector2(83,430),Vector2(191,287),d,Vector2(225,-267),north],
			[Vector2(-575,62),a,Vector2(-156,49),Vector2(54,15),d,Vector2(575,-118)],
			[a,Vector2(-136,206),b,Vector2(191,287)],
			[Vector2(-233,-135),c,Vector2(225,-267)],
			[Vector2(-156,49),Vector2(-25,-120),d],
			[Vector2(-202,327),Vector2(-32,330),Vector2(83,330),Vector2(191,287)],
			[Vector2(83,430),Vector2(83,330),b],
			[Vector2(-136,206),Vector2(-81,116),Vector2(-156,49)],
			[Vector2(-81,116),Vector2(87,92)],
			[Vector2(-233,-135),Vector2(-292,-247),Vector2(-208,-368),Vector2(-12,-353)]]
	else:
		roads=[
			[Vector2(-37,700),south,Vector2(-24,415),Vector2(-24,304),a,Vector2(-105,124),Vector2(16,5),Vector2(111,-95),d,Vector2(25,-393),north,Vector2(20,-700)],
			[Vector2(-575,246),a,Vector2(94,208),b,Vector2(575,173)],
			[Vector2(-575,-175),c,Vector2(-74,-213),d,Vector2(575,-254)],
			[south,Vector2(116,436),Vector2(160,338),b,Vector2(271,-54),d],
			[north,Vector2(-195,-317),c,Vector2(-243,59),a],
			[c,Vector2(-105,124),Vector2(94,208)],
			[b,Vector2(111,-95),Vector2(-74,-213)],
			[Vector2(-243,59),Vector2(16,5),Vector2(271,-54)],
			[south,Vector2(-147,402),Vector2(-201,306),a],
			[Vector2(-24,304),Vector2(62,286),Vector2(94,208),Vector2(108,85),Vector2(16,5)],
			[Vector2(-105,124),Vector2(-76,-43),Vector2(-74,-213)],
			[Vector2(271,-54),Vector2(286,-219),Vector2(193,-348),Vector2(25,-393)]]

func h(x:float,z:float)->float:
	var rim=smoothstep(340.,685.,absf(x))+.83*smoothstep(535.,805.,absf(z))
	var sky=rim*(42.+10.*sin(x*.017-z*.009)+6.*cos(z*.025+x*.006))
	var snow=.13*cos(.056*x+.041*z)+.26*sin(z*.04-x*.031)
	if district==2:
		var woodland=2.95*sin(x*.012-z*.011)+1.6*cos(z*.019+x*.015)+.61*cos(x*.036)
		if z>234. and z<526. and absf(x)<172.:
			var yard=(1.-smoothstep(72.,172.,absf(x)))*(1.-smoothstep(52.,146.,absf(z-380.)))
			woodland=lerpf(woodland,1.8,yard)
		elif absf(z)<225.:
			# A broad hollow cutting diagonally between the stands of spruce.
			woodland-=5.6*(1.-smoothstep(13.,99.,absf(x-z*.55)))*(1.-smoothstep(90.,225.,absf(z)))
		return sky+snow+woodland
	var hills=9.6*exp(-pow((x-222.+z*.28)/108.,2.))+9.1*exp(-pow((x+214.+z*.33)/110.,2.))
	var saddle=hills*(1.+.57*(1.-smoothstep(84.,319.,absf(z))))+2.1*cos(z*.016)+1.35*sin(x*.024-z*.011)
	if absf(z-356.)<130. and absf(x+24.)<221.:
		var bank=smoothstep(27.,132.,absf(x+24.))
		var bed=(1.-smoothstep(135.,221.,absf(x+24.)))*(1.-smoothstep(17.,130.,absf(z-356.)))
		saddle=lerpf(saddle,-2.+17.*bank,bed)
	return sky+snow+saddle

func dusk(on:bool):
	super.dusk(district==2)
	var ray=Vector3(-.8,.13,.43).normalized() if district==2 else Vector3(.42,.53,-.82).normalized()
	sun.look_at(-ray,Vector3.UP)
	env.sky.sky_material.set_shader_parameter("sun",ray)
	sun.light_color=Color("#ffb071" if district==2 else "#fff1d4")
	sun.light_energy=1.58 if district==2 else 2.1
	env.fog_density=.00285 if district==2 else .00186
	env.fog_light_color=Color("#89899d" if district==2 else "#bbcdd9")
	env.ambient_light_energy=.74 if district==2 else .84
	env.background_energy_multiplier=.54 if district==2 else 1.

func architecture():
	_prefabs()
	village=preload("res://village.gd").new()
	add_child(village)
	WINTER_DISTRICTS.new().build(self,district)

func forest():
	super.forest()
	for center in ([Vector2(-151,-97),Vector2(192,61),Vector2(-229,277),Vector2(95,-350)] if district==2 else [Vector2(227,7),Vector2(-219,-25)]):
		for i in 128:
			var p=center+Vector2(rng.randfn(0.,38.),rng.randfn(0.,47.))
			tree(p.x,p.y,false,1)
