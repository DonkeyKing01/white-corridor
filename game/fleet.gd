extends RefCounted
# See 说明与史料.md. Additional free-play profiles use approximate game tuning.
const Catalog=preload("res://catalog.gd")
const GUEST=Catalog.BASE
# Legacy missions and compact maps have their own arcade tuning. The
# extra garage roster uses individual client "View range" fields.
const LEGACY_SCOUT=[211,224,219,232,228,212,204,198,244,206,190,193,216,181,195,203,231,380,227,400,207,185]
static func scout_radius(id:int)->float:
	return float(Catalog.get_row(id).scout if id>=GUEST else LEGACY_SCOUT[id])

const STEER_IDLE=.82
const STUG=6
const MAUS=19
const MINI=20
const KV2=21
const MAX_TEAM=12
const ARC=.28
const EAST=[4,5,STUG,3,2,KV2,MAUS]
const SIDES=["美国","德国","苏联","英国","日本","意大利","法国"]
const GROUPS=[[0,1,16],[2,3,6,17,MAUS],[4,5,15,KV2],[7,8,18],[9,12,MINI],[10,13],[11,14]]
const FIXED=[STUG,13,15,44,46,47,48,49,50,51,52,54,55,56]
const COST=[175,125,150,225,175,250,175,175,150,100,100,125,125,150,175,125,150,200,125,400,100,275,
	125,125,125,125,125,125,125,
	175,175,175,175,175,175,175,
	250,250,250,250,250,250,250,
	200,200,200,200,200,200,200,
	225,225,225,225,225,225,225]
const FUNDS=[600,900,1200]
const TIMES=[180,300,600,900,1200]
const SOUND=[0,1,2,3,4,5,6,0,1,2,2,4,2,6,0,6,1,3,1,5,4,5,
	1,1,1,1,1,1,1,
	2,2,2,2,2,2,2,
	5,5,5,5,5,5,5,
	6,6,6,6,6,6,6,
	5,5,5,5,5,5,5]
const NAME=["M4A3E2  Jumbo","M4A3(75)W  Sherman","Panzer IV  Ausf. H","Tiger I  虎式","T-34-85","IS-2  1944","三号突击炮  G 型",
	"Churchill VII  丘吉尔", "Cromwell IV  克伦威尔", "九七式中战车  Chi-Ha", "Carro Armato M13/40", "SOMUA S35  索玛", "一式中战车  Chi-He", "Semovente 75/18  突击炮", "Char B1 bis  重型坦克", "SU-76M  自行火炮", "M10  坦克歼击车", "Panther  黑豹", "Sherman III  谢尔曼","鼠式  Maus","九四式轻装甲车  豆坦","KV-2  重型坦克",
	Catalog.ROWS[0].name,Catalog.ROWS[1].name,Catalog.ROWS[2].name,Catalog.ROWS[3].name,Catalog.ROWS[4].name,Catalog.ROWS[5].name,Catalog.ROWS[6].name,
	Catalog.ROWS[7].name,Catalog.ROWS[8].name,Catalog.ROWS[9].name,Catalog.ROWS[10].name,Catalog.ROWS[11].name,Catalog.ROWS[12].name,Catalog.ROWS[13].name,
	Catalog.ROWS[14].name,Catalog.ROWS[15].name,Catalog.ROWS[16].name,Catalog.ROWS[17].name,Catalog.ROWS[18].name,Catalog.ROWS[19].name,Catalog.ROWS[20].name,
	Catalog.ROWS[21].name,Catalog.ROWS[22].name,Catalog.ROWS[23].name,Catalog.ROWS[24].name,Catalog.ROWS[25].name,Catalog.ROWS[26].name,Catalog.ROWS[27].name,
	Catalog.ROWS[28].name,Catalog.ROWS[29].name,Catalog.ROWS[30].name,Catalog.ROWS[31].name,Catalog.ROWS[32].name,Catalog.ROWS[33].name,Catalog.ROWS[34].name]
const CODE=["M4A3E2","M4A3(75)W","Pz. IV H","Tiger I","T-34-85","IS-2","StuG III G",
	"Churchill VII", "Cromwell IV", "Chi-Ha", "M13/40", "S35", "Chi-He", "Semovente", "B1 bis", "SU-76M", "M10", "Panther", "Sherman III","鼠式","九四式","KV-2",
	Catalog.ROWS[0].short,Catalog.ROWS[1].short,Catalog.ROWS[2].short,Catalog.ROWS[3].short,Catalog.ROWS[4].short,Catalog.ROWS[5].short,Catalog.ROWS[6].short,
	Catalog.ROWS[7].short,Catalog.ROWS[8].short,Catalog.ROWS[9].short,Catalog.ROWS[10].short,Catalog.ROWS[11].short,Catalog.ROWS[12].short,Catalog.ROWS[13].short,
	Catalog.ROWS[14].short,Catalog.ROWS[15].short,Catalog.ROWS[16].short,Catalog.ROWS[17].short,Catalog.ROWS[18].short,Catalog.ROWS[19].short,Catalog.ROWS[20].short,
	Catalog.ROWS[21].short,Catalog.ROWS[22].short,Catalog.ROWS[23].short,Catalog.ROWS[24].short,Catalog.ROWS[25].short,Catalog.ROWS[26].short,Catalog.ROWS[27].short,
	Catalog.ROWS[28].short,Catalog.ROWS[29].short,Catalog.ROWS[30].short,Catalog.ROWS[31].short,Catalog.ROWS[32].short,Catalog.ROWS[33].short,Catalog.ROWS[34].short]
const MASS=[38.1,31.6,25.0,57.0,32.0,46.0,23.9,
	40, 28, 15, 14, 19.5, 17, 14.4, 31.5, 11, 29.6, 45, 32,188,3.4,52,
	Catalog.ROWS[0].mass,Catalog.ROWS[1].mass,Catalog.ROWS[2].mass,Catalog.ROWS[3].mass,Catalog.ROWS[4].mass,Catalog.ROWS[5].mass,Catalog.ROWS[6].mass,
	Catalog.ROWS[7].mass,Catalog.ROWS[8].mass,Catalog.ROWS[9].mass,Catalog.ROWS[10].mass,Catalog.ROWS[11].mass,Catalog.ROWS[12].mass,Catalog.ROWS[13].mass,
	Catalog.ROWS[14].mass,Catalog.ROWS[15].mass,Catalog.ROWS[16].mass,Catalog.ROWS[17].mass,Catalog.ROWS[18].mass,Catalog.ROWS[19].mass,Catalog.ROWS[20].mass,
	Catalog.ROWS[21].mass,Catalog.ROWS[22].mass,Catalog.ROWS[23].mass,Catalog.ROWS[24].mass,Catalog.ROWS[25].mass,Catalog.ROWS[26].mass,Catalog.ROWS[27].mass,
	Catalog.ROWS[28].mass,Catalog.ROWS[29].mass,Catalog.ROWS[30].mass,Catalog.ROWS[31].mass,Catalog.ROWS[32].mass,Catalog.ROWS[33].mass,Catalog.ROWS[34].mass]
# Authored speeds, HP, part pools and debuffs for game balance only.
const SPEED=[32,45,41,33,59,32,43,
	21,57,50,42,42,51,39,26,54,49,47,43,16,40,25,
	Catalog.ROWS[0].speed,Catalog.ROWS[1].speed,Catalog.ROWS[2].speed,Catalog.ROWS[3].speed,Catalog.ROWS[4].speed,Catalog.ROWS[5].speed,Catalog.ROWS[6].speed,
	Catalog.ROWS[7].speed,Catalog.ROWS[8].speed,Catalog.ROWS[9].speed,Catalog.ROWS[10].speed,Catalog.ROWS[11].speed,Catalog.ROWS[12].speed,Catalog.ROWS[13].speed,
	Catalog.ROWS[14].speed,Catalog.ROWS[15].speed,Catalog.ROWS[16].speed,Catalog.ROWS[17].speed,Catalog.ROWS[18].speed,Catalog.ROWS[19].speed,Catalog.ROWS[20].speed,
	Catalog.ROWS[21].speed,Catalog.ROWS[22].speed,Catalog.ROWS[23].speed,Catalog.ROWS[24].speed,Catalog.ROWS[25].speed,Catalog.ROWS[26].speed,Catalog.ROWS[27].speed,
	Catalog.ROWS[28].speed,Catalog.ROWS[29].speed,Catalog.ROWS[30].speed,Catalog.ROWS[31].speed,Catalog.ROWS[32].speed,Catalog.ROWS[33].speed,Catalog.ROWS[34].speed]
const HP=[132,102,98,152,108,145,96,
	156,95,72,78,100,83,85,136,68,89,122,105,250,45,166,
	Catalog.ROWS[0].hp,Catalog.ROWS[1].hp,Catalog.ROWS[2].hp,Catalog.ROWS[3].hp,Catalog.ROWS[4].hp,Catalog.ROWS[5].hp,Catalog.ROWS[6].hp,
	Catalog.ROWS[7].hp,Catalog.ROWS[8].hp,Catalog.ROWS[9].hp,Catalog.ROWS[10].hp,Catalog.ROWS[11].hp,Catalog.ROWS[12].hp,Catalog.ROWS[13].hp,
	Catalog.ROWS[14].hp,Catalog.ROWS[15].hp,Catalog.ROWS[16].hp,Catalog.ROWS[17].hp,Catalog.ROWS[18].hp,Catalog.ROWS[19].hp,Catalog.ROWS[20].hp,
	Catalog.ROWS[21].hp,Catalog.ROWS[22].hp,Catalog.ROWS[23].hp,Catalog.ROWS[24].hp,Catalog.ROWS[25].hp,Catalog.ROWS[26].hp,Catalog.ROWS[27].hp,
	Catalog.ROWS[28].hp,Catalog.ROWS[29].hp,Catalog.ROWS[30].hp,Catalog.ROWS[31].hp,Catalog.ROWS[32].hp,Catalog.ROWS[33].hp,Catalog.ROWS[34].hp]
# Hull / upper assembly / each independent track.
const PARTS=[
	[108,98,60],[86,81,55],[84,80,51],[114,106,65],[90,82,58],[110,102,63],[85,94,52],
	[116,100,70],[80,76,56],[67,61,43],[71,64,45],[83,81,54],[74,65,47],[76,84,47],
	[105,93,64],[64,63,44],[78,67,52],[99,96,61],[89,78,56],[155,146,85],[46,42,32],[121,108,67],
	[66,58,45],[66,58,45],[66,58,45],[66,58,45],[66,58,45],[66,58,45],[66,58,45],
	[91,82,57],[91,82,57],[91,82,57],[91,82,57],[91,82,57],[91,82,57],[91,82,57],
	[125,114,73],[125,114,73],[125,114,73],[125,114,73],[125,114,73],[125,114,73],[125,114,73],
	[81,89,56],[81,89,56],[81,89,56],[81,89,56],[81,89,56],[81,89,56],[81,89,56],
	[78,83,50],[78,83,50],[78,83,50],[78,83,50],[78,83,50],[78,83,50],[78,83,50]]
# Extra reload time, lost traverse and mobility per grade, downtime in seconds.
const DAMAGE_RESPONSE=[
	[.13,.17,.20,6.8],[.14,.14,.16,5.0],[.17,.16,.18,5.4],[.12,.16,.22,7.4],
	[.18,.14,.13,4.8],[.21,.18,.19,7.0],[.14,.12,.19,5.3],[.13,.15,.17,7.6],
	[.15,.13,.12,4.4],[.19,.19,.14,3.9],[.16,.21,.17,4.3],[.20,.15,.16,5.5],
	[.17,.18,.13,4.1],[.16,.14,.18,4.6],[.18,.19,.21,6.7],[.19,.16,.12,3.8],
	[.15,.22,.14,4.5],[.14,.13,.20,6.3],[.13,.16,.15,5.2],[.16,.21,.24,8.8],[.12,.12,.10,2.7],[.22,.20,.20,7.5],
	[0.15,0.17,0.12,3.8],[0.15,0.17,0.12,3.8],[0.15,0.17,0.12,3.8],[0.15,0.17,0.12,3.8],[0.15,0.17,0.12,3.8],[0.15,0.17,0.12,3.8],[0.15,0.17,0.12,3.8],
	[0.16,0.16,0.15,5.1],[0.16,0.16,0.15,5.1],[0.16,0.16,0.15,5.1],[0.16,0.16,0.15,5.1],[0.16,0.16,0.15,5.1],[0.16,0.16,0.15,5.1],[0.16,0.16,0.15,5.1],
	[0.21,0.19,0.21,7.5],[0.21,0.19,0.21,7.5],[0.21,0.19,0.21,7.5],[0.21,0.19,0.21,7.5],[0.21,0.19,0.21,7.5],[0.21,0.19,0.21,7.5],[0.21,0.19,0.21,7.5],
	[0.15,0.12,0.17,5.5],[0.15,0.12,0.17,5.5],[0.15,0.12,0.17,5.5],[0.15,0.12,0.17,5.5],[0.15,0.12,0.17,5.5],[0.15,0.12,0.17,5.5],[0.15,0.12,0.17,5.5],
	[0.2,0.2,0.17,5.8],[0.2,0.2,0.17,5.8],[0.2,0.2,0.17,5.8],[0.2,0.2,0.17,5.8],[0.2,0.2,0.17,5.8],[0.2,0.2,0.17,5.8],[0.2,0.2,0.17,5.8]]
const CREW=[5,5,5,5,5,4,4,
	5, 5, 4, 4, 3, 5, 3, 4, 4, 5, 5, 5,6,2,6,
	3,3,3,3,3,3,3,
	4,4,4,4,4,4,4,
	5,5,5,5,5,5,5,
	4,4,4,4,4,4,4,
	4,4,4,4,4,4,4]
# Authored balance ratings for play only.
const TURN=[.90,1.12,1.,.64,1.23,.76,1.11,
	0.76, 1.25, 1.17, 1.1, 1.0, 1.12, 0.98, 0.79, 1.14, 0.93, 0.87, 1.05,.51,1.52,.60,
	1.509497,1.4873611,1.0433663,1.0655022,1.1987432,0.9988817,0.9988817,
	1.2208791,1.1099868,1.2208791,1.2432278,0.7104767,1.2208791,0.7992331,
	0.7104767,0.7992331,0.554887,0.5772357,0.6215075,0.4884793,0.3328896,
	0.9988817,0.9767458,0.7992331,0.5327511,0.6659921,0.9324741,0.7768844,
	0.5772357,0.5327511,0.3552384,0.5327511,0.4884793,0.3995101,0.4439947]
const START=[.94,1.09,1.,.78,1.24,.86,1.07,
	0.85, 1.19, 1.0, 0.91, 0.98, 1.05, 0.89, 0.81, 0.97, 1.0, 0.95, 1.09,.62,1.29,.72,
	1.0,1.0,1.0,1.0,1.0,1.0,1.0,
	1.0,1.0,1.0,1.0,1.0,1.0,1.0,
	1.0,1.0,1.0,1.0,1.0,1.0,1.0,
	1.0,1.0,1.0,1.0,1.0,1.0,1.0,
	1.0,1.0,1.0,1.0,1.0,1.0,1.0]
const CYCLE=[4.1,3.56,4.,5.55,3.48,6.64,4.62,
	4.25, 3.6, 3.2, 3.3, 3.91, 3.47, 4.24, 4.43, 3.84, 4.39, 4.56, 3.59,8.4,1.38,9.6,
	Catalog.ROWS[0].cycle,Catalog.ROWS[1].cycle,Catalog.ROWS[2].cycle,Catalog.ROWS[3].cycle,Catalog.ROWS[4].cycle,Catalog.ROWS[5].cycle,Catalog.ROWS[6].cycle,
	Catalog.ROWS[7].cycle,Catalog.ROWS[8].cycle,Catalog.ROWS[9].cycle,Catalog.ROWS[10].cycle,Catalog.ROWS[11].cycle,Catalog.ROWS[12].cycle,Catalog.ROWS[13].cycle,
	Catalog.ROWS[14].cycle,Catalog.ROWS[15].cycle,Catalog.ROWS[16].cycle,Catalog.ROWS[17].cycle,Catalog.ROWS[18].cycle,Catalog.ROWS[19].cycle,Catalog.ROWS[20].cycle,
	Catalog.ROWS[21].cycle,Catalog.ROWS[22].cycle,Catalog.ROWS[23].cycle,Catalog.ROWS[24].cycle,Catalog.ROWS[25].cycle,Catalog.ROWS[26].cycle,Catalog.ROWS[27].cycle,
	Catalog.ROWS[28].cycle,Catalog.ROWS[29].cycle,Catalog.ROWS[30].cycle,Catalog.ROWS[31].cycle,Catalog.ROWS[32].cycle,Catalog.ROWS[33].cycle,Catalog.ROWS[34].cycle]
const POWER=[1.12,1.03,.96,1.37,1.15,1.62,1.24,
	1.02, 0.96, 0.8, 0.85, 0.92, 0.96, 1.06, 1.05, 1.07, 1.23, 1.3, 1.02,1.85,.94,1.58,
	0.96,0.96,0.96,0.96,0.96,0.96,0.96,
	1.17,1.17,1.17,1.17,1.17,1.17,1.17,
	1.26,1.26,1.26,1.26,1.26,1.26,1.26,
	1.28,1.28,1.28,1.28,1.28,1.28,1.28,
	1.08,1.08,1.08,1.08,1.08,1.08,1.08]
const GUARD=[1.02,.78,.76,1.31,.84,1.17,.91,
	1.32, 0.76, 0.62, 0.67, 0.87, 0.76, 0.83, 1.18, 0.61, 0.7, 1.07, 0.79,1.54,.55,1.14,
	0.7286,0.7143,0.6762,0.9071,0.9548,0.7762,0.8,
	1.0857,0.8595,1.1524,1.1333,1.0357,0.8476,0.9667,
	1.3119,1.169,1.0952,1.2452,1.5024,1.55,1.55,
	0.6405,0.8119,0.6524,1.55,1.5262,1.1333,0.7881,
	0.7881,0.6714,0.6976,0.6548,0.9143,0.9786,0.7619]
const BASE_DAMAGE=50.
const HIT=[1.02,.94,1.06,1.56,1.12,1.90,1.30,
	1.,.98,.68,.74,.86,.84,1.16,1.14,1.08,1.32,1.38,.96,2.3,.40,2.46,
	4.0,3.0,5.6,3.6,6.0,5.6,7.8,
	8.8,8.4,7.8,6.4,7.8,7.2,2.7,
	7.2,7.8,6.4,8.0,9.8,15.0,9.8,
	15.0,2.7,10.4,15.0,11.2,8.8,7.8,
	12.0,17.0,18.0,13.6,17.0,18.0,12.0]
# Original game feel, independent of historical data.
const IMPULSE=[1.0,.92,.96,1.17,.89,1.30,1.11,
	1.07, 0.93, 0.75, 0.8, 0.85, 0.85, 1.02, 1.0, 1.0, 1.11, 1.12, 0.94,1.46,.56,1.42,
	0.76,0.76,0.76,0.76,0.76,0.76,0.76,
	1.08,1.08,1.08,1.08,1.08,1.08,1.08,
	1.26,1.26,1.26,1.26,1.26,1.26,1.26,
	1.18,1.18,1.18,1.18,1.18,1.18,1.18,
	1.24,1.24,1.24,1.24,1.24,1.24,1.24]
const SETTLE=[.29,.24,.26,.35,.22,.41,.31,
	0.31, 0.24, 0.2, 0.23, 0.24, 0.25, 0.29, 0.31, 0.26, 0.29, 0.32, 0.25,.49,.18,.48,
	0.19,0.19,0.19,0.19,0.19,0.19,0.19,
	0.29,0.29,0.29,0.29,0.29,0.29,0.29,
	0.44,0.44,0.44,0.44,0.44,0.44,0.44,
	0.32,0.32,0.32,0.32,0.32,0.32,0.32,
	0.46,0.46,0.46,0.46,0.46,0.46,0.46]
const NOTE=["耐久较高，转向较慢","机动灵活，装填较快","中型巡逻车，机动灵活","重型守备车，耐久高，转向慢","快速机动，转向灵活，耐久较低","冲击力强，耐久高，装填较慢","左右小幅摆动，停车后车体自动跟随",
	"重型步兵坦克，防护出色，行进缓慢", "巡洋坦克，转向灵活，起步迅速", "轻巧灵活，可编入较大车队", "中型坦克，装填较快，防护有限", "机动均衡，防护较好", "机动型中战车，战场编配为架空设定", "固定战斗室，停车自动跟随", "重型坦克，耐久高，采用简化操控", "固定战斗室，轻快灵活", "冲击力强，转动较慢，耐久偏低", "中型坦克，机动和防护较均衡", "英国编制，机动灵活，装填较快","德国原型车，参战为架空设定","日本轻装甲车，俗称豆坦","苏联重型坦克，高大方塔，装填较慢",
	"中系   /   轻坦   VII","美系   /   轻坦   VIII","德系   /   轻坦   IX","苏系   /   轻坦   VIII","苏系   /   轻坦   X","中系   /   轻坦   VIII","英系   /   轻坦   X",
	"中系   /   中坦   IX","德系   /   中坦   X","美系   /   中坦   X","苏系   /   中坦   IX","英系   /   中坦   IX","日系   /   中坦   IX","德系   /   中坦   VII",
	"德系   /   重坦   VIII","苏系   /   重坦   VIII","美系   /   重坦   VII","英系   /   重坦   X","苏系   /   重坦   X","德系   /   重坦   X","德系   /   重坦   X",
	"德系   /   歼击车   VIII","德系   /   歼击车   VII","苏系   /   歼击车   VIII","美系   /   歼击车   IX","德系   /   歼击车   IX","中系   /   歼击车   VIII","瑞典系   /   歼击车   X",
	"德系   /   火炮   VII","美系   /   火炮   IX","德系   /   火炮   IX","法系   /   火炮   IX","英系   /   火炮   IX","苏系   /   火炮   IX","美系   /   火炮   VII"]

# Older chapters keep the original game's small HP scale and balance.
# These local presets are not part of the sourced PC gallery.
static func sheet(id:int)->Dictionary:
	if id>=GUEST:return Catalog.get_row(id)
	var role_bonus=1.1 if id in [0,3,5,7,14,19,21] else (.82 if id in [9,10,12,15,20] else 1.)
	var guard=GUARD[id]*role_bonus*clampf(.90+.09*HIT[id],.92,1.12)
	var armor=[roundi(112*guard),roundi(78*guard),roundi(54*guard)]
	var top=[roundi(127*guard),roundi(86*guard),roundi(59*guard)]
	if id in FIXED:top=[roundi(117*guard),roundi(72*guard),roundi(47*guard)]
	var stock=roundi(BASE_DAMAGE*HIT[id])
	return {"estimated":true,"scout":LEGACY_SCOUT[id],"armor":armor,"tower":top,
		"aim":snappedf(1.1+SETTLE[id]*3.,.01),"spread":snappedf(.22+SETTLE[id]*.44,.001),
		"ap":[roundi(115*POWER[id]),stock],"he":[roundi(55*POWER[id]),roundi(stock*1.35)],"standard":"AP"}

# The catalogue remains a record of the source configuration. A single set
# of gameplay numbers drives the garage readout, AI, host and remote seats.
# Order follows Catalog.LABELS (light, medium, heavy, destroyer, artillery).
const LEGACY_ROLE=[1,1,1,2,1,2,3,2,1,1,1,1,1,3,2,3,3,1,1,2,0,2]
const DRIVE=[
	{"pace":1.06,"reverse":27.,"yaw":1.12,"moving":.72,"response":1.12},
	{"pace":1.00,"reverse":20.,"yaw":1.00,"moving":.60,"response":1.00},
	{"pace":.92,"reverse":13.,"yaw":.86,"moving":.47,"response":.90},
	{"pace":.96,"reverse":17.,"yaw":.94,"moving":.53,"response":.97},
	{"pace":.82,"reverse":10.,"yaw":.79,"moving":.41,"response":.83},
]

# Handling parameters use total game mass. They are not measurements of a turret.
# Fixed superstructures still traverse only within ARC.
static func traverse_rate(tonnes:float,role:int,fixed:bool)->float:
	var class_factor=[1.08,1.,.90,.74,.61][role]
	var rate=38.*pow(36./maxf(tonnes,1.),.51)*class_factor
	return snappedf(clampf(rate*(.74 if fixed else 1.),8.5,64.),.01)

static func drive_config(id:int)->Dictionary:
	var role=Catalog.get_row(id).role if id>=GUEST else LEGACY_ROLE[id]
	var tuning=DRIVE[role]
	var top=snappedf(SPEED[id]*tuning.pace,.1)
	var base_yaw=Catalog.get_row(id).turn if id>=GUEST else rad_to_deg(TURN[id]*STEER_IDLE)
	return {"top":top,"back":snappedf(minf(top*.43,tuning.reverse),.1),
		"yaw":snappedf(base_yaw*tuning.yaw,.01),"moving":tuning.moving,
		"response":engine_response(id)*tuning.response,
		"accel":snappedf(clampf(2.62*pow(engine_response(id),.74)*tuning.response,1.,5.5),.01),
		"ramp":clampf(.14+MASS[id]*.003,.16,.58),
		"braking":clampf(6.6*pow(40./MASS[id],.20),4.35,8.6),
		"slew":traverse_rate(MASS[id],role,id in FIXED),
		"spinup":clampf(.115+MASS[id]*.0022,.13,.52)}

static func engine_response(id:int)->float:
	if id<GUEST:return sqrt(31.6/MASS[id])*START[id]
	var row=Catalog.get_row(id)
	return clampf(row.engine/row.mass/16.0,.46,2.2)

static func summary(id:int)->String:
	if id==STUG:return "StuG III Ausf. G    /    %.1f km/h    /    %d 人"%[drive_config(id).top,CREW[id]]
	return "%.1f 吨    /    %.1f km/h    /    %d 人"%[MASS[id],drive_config(id).top,CREW[id]]


# Reachability table in 25-point units. Randomly choose among the options
# still able to spend the highest attainable total after a reserved seat.
static func pool(nation:int)->Array:
	return GROUPS[nation]

static func roster(nation:int,budget:int,match_seed:int,first:int=-1)->Array[int]:
	var rng=RandomNumberGenerator.new()
	rng.seed=match_seed
	var options=pool(nation)
	var team:Array[int]=[]
	var left:int=FUNDS[budget]/25
	if first in options:
		left-=int(COST[first]/25)
		team.append(first)
	var feasible=[[]]
	for amount in range(1,left+1):
		var picks=[]
		for id in options:
			var rest=amount-int(COST[id]/25)
			if rest==0 or (rest>0 and not feasible[rest].is_empty()):picks.append(id)
		feasible.append(picks)
	while left>0 and feasible[left].is_empty():left-=1
	while left>0:
		var choices=feasible[left]
		var id=choices[rng.randi_range(0,choices.size()-1)]
		team.append(id)
		left-=int(COST[id]/25)
	return team

static func spent(team:Array)->int:
	var total=0
	for id in team:total+=COST[id]
	return total
