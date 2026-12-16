extends RefCounted
## Routes authored for these two fictional landscapes. The terrain baker,
## tactical map, collision clearances and traffic all use the same polylines.
## Lane zero must descend monotonically in Z for Valley.road(z).

static func desert_roads(a:Vector2,b:Vector2,c:Vector2,d:Vector2,s:Vector2,n:Vector2)->Array:
	var gate=Vector2(0,463)
	var market=Vector2(0,336)
	var ford=Vector2(-138,127)
	var spur=Vector2(107,61)
	var yard=Vector2(75,-78)
	var wells=Vector2(-29,-239)
	var notch=Vector2(-291,6)
	return [
		[Vector2(16,700),s,gate,market,Vector2(-39,275),Vector2(-37,209),
			Vector2(24,125),spur,Vector2(107,-24),yard,Vector2(-5,-169),wells,
			Vector2(-77,-349),Vector2(-47,-445),n,Vector2(28,-700)],
		# Climb to the western plateau by the palm stop, or follow the dry river.
		[gate,Vector2(-98,386),Vector2(-198,325),Vector2(-236,258),a,
			Vector2(-305,106),notch,Vector2(-269,-78),c,Vector2(-251,-281),
			Vector2(-172,-401),n],
		[Vector2(-575,60),Vector2(-399,135),a,ford,Vector2(-37,209),b],
		[market,Vector2(-102,274),Vector2(-107,216),ford,Vector2(-159,78),
			Vector2(-133,2),Vector2(-101,-47),Vector2(-61,-115),wells],
		[notch,Vector2(-159,78),Vector2(24,125)],
		[Vector2(-399,135),Vector2(-439,17),Vector2(-412,-106),c],
		# The east has a long, open palm road and a separate desert bypass.
		[gate,Vector2(121,367),b,Vector2(255,121),Vector2(241,8),d,
			Vector2(191,-242),Vector2(101,-395),n],
		[market,Vector2(92,277),b,Vector2(361,241),Vector2(575,282)],
		[Vector2(361,241),Vector2(419,135),Vector2(415,-68),Vector2(365,-184),d],
		[spur,Vector2(241,8),Vector2(415,-68)],
		# Freight road on the north side of the railway.
		[Vector2(-575,-261),c,Vector2(-181,-180),Vector2(-5,-169),d],
		[yard,Vector2(164,-114),d],
		[Vector2(-251,-281),Vector2(-180,-302),wells,Vector2(64,-286),Vector2(191,-242)]]

static func bocage_roads(a:Vector2,b:Vector2,c:Vector2,d:Vector2,s:Vector2,n:Vector2)->Array:
	var drive=Vector2(0,460)
	var orchard=Vector2(-57,393)
	var stables=Vector2(62,385)
	var pond=Vector2(12,319)
	var green=Vector2(20,68)
	var bend=Vector2(-52,-34)
	var crossroad=Vector2(84,-164)
	var common=Vector2(35,-355)
	return [
		[Vector2(-75,700),s,drive,Vector2(-45,435),orchard,Vector2(-48,351),
			pond,Vector2(41,282),Vector2(39,209),Vector2(15,173),green,
			Vector2(-47,18),bend,Vector2(-21,-108),crossroad,
			Vector2(99,-270),common,Vector2(13,-436),n,Vector2(93,-700)],
		# A lopsided carriage loop encloses the manor and farm court.
		[drive,Vector2(46,443),stables,Vector2(54,343),pond],
		[orchard,Vector2(-151,385),Vector2(-195,340),a,Vector2(-154,190),
			Vector2(-158,93),Vector2(-226,74),Vector2(-291,11),Vector2(-267,-69),
			c,Vector2(-158,-176),Vector2(-125,-292),Vector2(-59,-405),n],
		[stables,Vector2(169,365),Vector2(225,330),Vector2(267,282),b],
		# Crooked, sunken shortcuts through the orchard, hamlet and hollow.
		[Vector2(-575,226),Vector2(-336,252),a,Vector2(-99,247),Vector2(15,173),
			Vector2(114,173),Vector2(165,139),b,Vector2(575,217)],
		[Vector2(-336,252),Vector2(-396,111),Vector2(-363,-21),Vector2(-291,11)],
		[Vector2(-158,93),green,Vector2(114,38),Vector2(165,139)],
		[Vector2(-226,74),Vector2(-161,-9),bend,Vector2(56,-50),
			Vector2(114,38),Vector2(229,12),b],
		# A church square, ridge lane and broad northern common.
		[Vector2(-575,-164),Vector2(-336,-137),c,Vector2(-139,-119),Vector2(-21,-108)],
		[Vector2(-336,-137),Vector2(-345,-269),Vector2(-261,-358),
			Vector2(-125,-292),Vector2(99,-270),d],
		[b,Vector2(345,55),Vector2(363,-91),Vector2(301,-204),d,
			Vector2(139,-353),Vector2(86,-421),n],
		[Vector2(229,12),Vector2(194,-81),d],
		[Vector2(56,-50),crossroad,d],
		[Vector2(301,-204),Vector2(575,-265)],
		[common,Vector2(139,-353)]]

# Hand-placed town blocks, separate from the clearings around control points.
# Rows store a building type followed by (east, south, quarter turns) triples.
const MARKET=[
	["gatehouse", -20,403,0, 20,403,0, -1,-425,2],
	["dome", -43,366,0, -184,185,0],
	["balcony", -20,383,1, 20,366,3, -61,367,0, -188,234,3, -295,186,1,
		163,273,1, 249,261,3, 52,128,0, -24,-418,3, -91,-244,1],
	["adobe", 20,383,3, -20,360,1, 37,365,2, -43,387,1, -72,345,2,
		-210,141,0, -197,140,0, -284,198,1, -186,217,3, -211,242,2, -293,147,0,
		-330,-218,1, -339,-203,1, -312,-223,0, -252,-204,0,
		166,213,1, 148,205,1, 246,279,3, 263,269,3, 278,264,2,
		59,158,3, 46,140,3, -71,-211,2, -88,-228,1,
		-23,-399,3, -16,-440,0, 19,-421,1, 46,-548,2, 62,-548,2],
	["freight", 145,-51,2, 169,-48,2, 269,-78,0, 291,-76,0, 313,-74,0, 312,-117,1],
	["adobe", 282,-118,0, 266,-118,0, 161,-164,0, 143,-166,0]]

const FARMS=[
	["manor", 0,392,0],
	["church", -231,-181,0],
	# Estate and old cider press. The two entrances stay offset.
	["barn", -29,408,1, 28,369,3, 10,363,0, -101,354,2, -128,439,1],
	["farm", 29,412,3, -21,364,0, -120,355,2, -142,422,0],
	# Apple terraces, mill farm, northern pasture.
	["barn", -251,210,0, -210,209,3, -135,283,3, 208,218,1, 286,218,2,
		123,-217,1, 227,-286,3, 243,-266,2, 275,347,3],
	["farm", -232,209,0, -114,294,2, -247,293,2, -244,313,1, 210,235,2,
		303,217,2, 187,127,1, 129,-235,1, 153,-189,2, 226,-265,2, 279,366,3],
	# Stepped church square and a double row along the sunken high street.
	["farm", -251,-180,0, -267,-180,0, -235,-204,1, -307,-177,1,
		-184,-81,2, -167,-81,2, -120,-150,1, -101,-150,0, -89,-6,1,
		-73,-4,1, -73,15,1, -31,-7,3, -17,-20,3, -89,15,0, -2,136,1,
		37,132,3, 38,112,3, -14,212,2, 29,-453,3, 57,-478,0],
	["barn", -286,-181,0, -186,-63,1, -95,-173,0, -20,-59,3, -98,40,1,
		-18,128,1, 67,103,3, 59,216,3, 41,-439,3, -55,-459,3, -48,-553,1]]

static func settlements(field,desert:bool):
	for row in (MARKET if desert else FARMS):
		for i in range(1,row.size(),3):
			field._building(row[0],Vector2(row[i],row[i+1]),row[i+2])
	# Dress courtyards and loading yards in small groups. All props go through
	# the same road and spawn clearance checks as permanent buildings.
	for i in field.houses.size():
		var house:Vector4=field.houses[i]
		var dir=1 if i%3 else -1
		var corner=Vector2(house.x+(house.z*.5+3.6)*dir,house.y-house.w*.32)
		var prop="crates" if i%3==0 else ("drums" if desert else "hay")
		field._building(prop,corner,i%2)
		if i%4==0:field._building(prop,corner+Vector2(0.,4.9),i%2)
