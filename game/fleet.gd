extends RefCounted
# See 说明与史料.md. Additional free-play profiles use approximate game tuning.
const Catalog=preload("res://catalog.gd")
const GUEST=Catalog.BASE
const STUG=6
const MAUS=19
const MINI=20
const KV2=21
const MAX_TEAM=12
const ARC=.28
const EAST=[4,5,STUG,3,2,KV2,MAUS]
const SIDES=["美国","德国","苏联","英国","日本","意大利","法国"]
const GROUPS=[[0,1,16],[2,3,6,17,MAUS],[4,5,15,KV2],[7,8,18],[9,12,MINI],[10,13],[11,14]]
# The first seven sides keep their campaign order and vehicle IDs.
# The additional profiles are hypothetical matchups, with separate tuning
# for this game's 50-point damage scale. Catalog rows are reference data.
const EXTENDED_SIDES=[SIDES[0],SIDES[1],SIDES[2],SIDES[3],SIDES[4],SIDES[5],SIDES[6],"中国","瑞典"]
const EXTENDED_GROUPS=[
	[0,1,16,23,31,38,46,51,56],
	[2,3,6,17,MAUS,24,30,35,36,41,42,43,44,47,50,52],
	[4,5,15,KV2,25,26,32,37,40,45,55],
	[7,8,18,28,33,39,54],
	[9,12,MINI,34],
	[10,13],
	[11,14,53],
	[22,27,29,48],
	[49]]
const FIXED=[STUG,13,15,44,46,47,48,49,50,51,52,54,55,56]
const COST=[175,125,150,225,175,250,175,175,150,100,100,125,125,150,175,125,150,200,125,400,100,275,
	150,175,200,175,225,175,200,
	250,250,275,250,250,225,200,
	300,275,225,325,350,375,400,
	225,150,250,325,325,250,300,
	175,225,225,200,225,200,175]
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
	Catalog.ROWS[7].name,Catalog.ROWS[8].name,Catalog.ROWS[9].name,Catalog.ROWS[10].name,Catalog.ROWS[11].name,Catalog.ROWS[12].name,"Panther  黑豹 · 扩展",
	"Tiger II  虎王",Catalog.ROWS[15].name,Catalog.ROWS[16].name,Catalog.ROWS[17].name,Catalog.ROWS[18].name,Catalog.ROWS[19].name,"Maus  鼠式 · 扩展",
	Catalog.ROWS[21].name,Catalog.ROWS[22].name,Catalog.ROWS[23].name,Catalog.ROWS[24].name,"Jagdtiger  猎虎",Catalog.ROWS[26].name,Catalog.ROWS[27].name,
	Catalog.ROWS[28].name,Catalog.ROWS[29].name,Catalog.ROWS[30].name,Catalog.ROWS[31].name,Catalog.ROWS[32].name,Catalog.ROWS[33].name,Catalog.ROWS[34].name]
const CODE=["M4A3E2","M4A3(75)W","Pz. IV H","Tiger I","T-34-85","IS-2","StuG III G",
	"Churchill VII", "Cromwell IV", "Chi-Ha", "M13/40", "S35", "Chi-He", "Semovente", "B1 bis", "SU-76M", "M10", "Panther", "Sherman III","鼠式","九四式","KV-2",
	Catalog.ROWS[0].short,Catalog.ROWS[1].short,Catalog.ROWS[2].short,Catalog.ROWS[3].short,Catalog.ROWS[4].short,Catalog.ROWS[5].short,Catalog.ROWS[6].short,
	Catalog.ROWS[7].short,Catalog.ROWS[8].short,Catalog.ROWS[9].short,Catalog.ROWS[10].short,Catalog.ROWS[11].short,Catalog.ROWS[12].short,"Panther · 扩展",
	Catalog.ROWS[14].short,Catalog.ROWS[15].short,Catalog.ROWS[16].short,Catalog.ROWS[17].short,Catalog.ROWS[18].short,Catalog.ROWS[19].short,"Maus · 扩展",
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
	60,65,70,70,75,68,68,
	60,70,48,56,50,45,55,
	38,45,35,34,53,30,20,
	35,65,65,20,38,50,50,
	46,56,45,56,40,35,39]
const HP=[132,102,98,152,108,145,96,
	156,95,72,78,100,83,85,136,68,89,122,105,250,45,166,
	81,88,96,86,101,91,83,
	122,112,141,124,132,110,119,
	178,154,146,185,192,219,244,
	84,71,88,178,171,104,116,
	72,80,88,71,85,86,70]
# Hull / upper assembly / each independent track.
const PARTS=[
	[108,98,60],[86,81,55],[84,80,51],[114,106,65],[90,82,58],[110,102,63],[85,94,52],
	[116,100,70],[80,76,56],[67,61,43],[71,64,45],[83,81,54],[74,65,47],[76,84,47],
	[105,93,64],[64,63,44],[78,67,52],[99,96,61],[89,78,56],[155,146,85],[46,42,32],[121,108,67],
	[73,68,47],[76,71,48],[81,76,50],[76,70,49],[85,78,52],[79,73,49],[74,72,48],
	[97,90,57],[90,86,54],[108,98,61],[98,89,57],[103,94,59],[89,84,53],[95,85,56],
	[128,116,69],[115,106,64],[110,100,62],[132,119,70],[136,123,72],[150,138,77],[163,147,82],
	[74,78,48],[68,63,45],[77,78,48],[129,120,69],[125,115,68],[88,83,53],[94,88,55],
	[69,70,45],[72,77,47],[77,81,49],[67,70,45],[76,78,48],[76,79,49],[67,69,45]]
# Extra reload time, lost traverse and mobility per grade. A failed part stays disabled until repaired.
const DAMAGE_RESPONSE=[
	[.13,.17,.20],[.14,.14,.16],[.17,.16,.18],[.12,.16,.22],
	[.18,.14,.13],[.21,.18,.19],[.14,.12,.19],[.13,.15,.17],
	[.15,.13,.12],[.19,.19,.14],[.16,.21,.17],[.20,.15,.16],
	[.17,.18,.13],[.16,.14,.18],[.18,.19,.21],[.19,.16,.12],
	[.15,.22,.14],[.14,.13,.20],[.13,.16,.15],[.16,.21,.24],[.12,.12,.10],[.22,.20,.20],
	[0.14,0.14,0.14],[0.13,0.14,0.14],[0.14,0.15,0.14],[0.13,0.15,0.15],[0.14,0.15,0.16],[0.14,0.15,0.14],[0.16,0.15,0.14],
	[0.16,0.15,0.17],[0.15,0.15,0.16],[0.15,0.15,0.19],[0.14,0.15,0.18],[0.15,0.16,0.18],[0.14,0.15,0.15],[0.13,0.16,0.17],
	[0.16,0.17,0.21],[0.17,0.17,0.2],[0.16,0.18,0.19],[0.16,0.18,0.21],[0.17,0.17,0.21],[0.18,0.19,0.22],[0.17,0.19,0.22],
	[0.18,0.16,0.13],[0.13,0.15,0.14],[0.16,0.16,0.14],[0.18,0.19,0.22],[0.17,0.18,0.21],[0.15,0.16,0.18],[0.15,0.16,0.18],
	[0.17,0.17,0.14],[0.2,0.18,0.13],[0.2,0.19,0.14],[0.18,0.17,0.13],[0.19,0.19,0.15],[0.2,0.19,0.15],[0.17,0.18,0.14]]
const CREW=[5,5,5,5,5,4,4,
	5, 5, 4, 4, 3, 5, 3, 4, 4, 5, 5, 5,6,2,6,
	4,4,4,3,3,4,2,
	4,4,4,4,4,4,5,
	5,4,6,4,5,6,6,
	4,4,4,4,6,4,3,
	5,6,6,4,5,6,6]
# Authored balance ratings for play only.
const TURN=[.90,1.12,1.,.64,1.23,.76,1.11,
	0.76, 1.25, 1.17, 1.1, 1.0, 1.12, 0.98, 0.79, 1.14, 0.93, 0.87, 1.05,.51,1.52,.60,
	1.38,1.42,1.25,1.23,1.37,1.19,1.27,
	1.13,1.11,1.04,1.15,0.85,1.13,0.88,
	0.69,0.74,0.63,0.66,0.68,0.52,0.48,
	0.94,1.07,0.86,0.52,0.62,0.91,0.96,
	0.69,0.62,0.48,0.68,0.57,0.51,0.64]
const START=[.94,1.09,1.,.78,1.24,.86,1.07,
	0.85, 1.19, 1.0, 0.91, 0.98, 1.05, 0.89, 0.81, 0.97, 1.0, 0.95, 1.09,.62,1.29,.72,
	1.14,1.12,1.21,1.18,1.12,1.14,1.06,
	1.08,1.18,1.06,1.09,1.03,1.03,1.01,
	0.79,0.91,0.85,0.82,0.91,0.71,0.64,
	0.99,1.18,1.07,0.72,0.84,1.1,1.05,
	0.91,0.94,0.85,0.99,0.81,0.79,0.89]
const CYCLE=[4.1,3.56,4.,5.55,3.48,6.64,4.62,
	4.25, 3.6, 3.2, 3.3, 3.91, 3.47, 4.24, 4.43, 3.84, 4.39, 4.56, 3.59,8.4,1.38,9.6,
	3.34,2.65,3.57,3.03,3.51,3.62,5.63,
	5.56,4.97,4.76,3.98,5.41,4.34,2.95,
	6.15,6.72,5.96,5.94,6.95,8.65,7.65,
	8.49,2.31,6.63,8.8,6.91,5.01,4.59,
	7.07,10.5,10.82,7.86,9.73,10.05,7.3]
const POWER=[1.12,1.03,.96,1.37,1.15,1.62,1.24,
	1.02, 0.96, 0.8, 0.85, 0.92, 0.96, 1.06, 1.05, 1.07, 1.23, 1.3, 1.02,1.85,.94,1.58,
	1.02,1.16,1.27,1.05,1.32,1.12,1.4,
	1.46,1.59,1.55,1.38,1.51,1.5,1.22,
	1.56,1.56,1.38,1.68,1.67,1.75,1.79,
	1.56,1.02,1.65,1.81,1.82,1.53,1.86,
	1.31,1.72,1.69,1.61,1.68,1.48,1.29]
const GUARD=[1.02,.78,.76,1.31,.84,1.17,.91,
	1.32, 0.76, 0.62, 0.67, 0.87, 0.76, 0.83, 1.18, 0.61, 0.7, 1.07, 0.79,1.54,.55,1.14,
	0.65,0.62,0.64,0.79,0.88,0.72,0.65,
	1.05,0.86,1.24,1.14,1.15,0.83,1.04,
	1.42,1.29,1.23,1.4,1.45,1.5,1.53,
	0.59,0.69,0.63,1.58,1.48,1.08,1.07,
	0.69,0.61,0.65,0.57,0.76,0.78,0.67]
const BASE_DAMAGE=50.
const HIT=[1.02,.94,1.06,1.56,1.12,1.90,1.30,
	1.,.98,.68,.74,.86,.84,1.16,1.14,1.08,1.32,1.38,.96,2.3,.40,2.46,
	0.86,0.74,1.02,0.82,1.08,0.98,1.4,
	1.56,1.5,1.46,1.24,1.48,1.34,0.88,
	1.7,1.86,1.5,1.74,1.94,2.4,2.1,
	2.36,0.72,2.0,2.42,2.08,1.62,1.64,
	1.8,2.5,2.58,1.98,2.32,2.38,1.86]
# Original game feel, independent of historical data.
const IMPULSE=[1.0,.92,.96,1.17,.89,1.30,1.11,
	1.07, 0.93, 0.75, 0.8, 0.85, 0.85, 1.02, 1.0, 1.0, 1.11, 1.12, 0.94,1.46,.56,1.42,
	0.8,0.74,0.87,0.78,0.9,0.85,1.04,
	1.11,1.08,1.07,0.97,1.08,1.01,0.81,
	1.17,1.25,1.08,1.19,1.28,1.49,1.35,
	1.47,0.73,1.31,1.5,1.35,1.14,1.15,
	1.22,1.53,1.57,1.3,1.45,1.48,1.25]
const SETTLE=[.29,.24,.26,.35,.22,.41,.31,
	0.31, 0.24, 0.2, 0.23, 0.24, 0.25, 0.29, 0.31, 0.26, 0.29, 0.32, 0.25,.49,.18,.48,
	0.25,0.23,0.27,0.24,0.28,0.27,0.33,
	0.35,0.34,0.34,0.31,0.34,0.32,0.25,
	0.38,0.4,0.34,0.38,0.41,0.48,0.43,
	0.47,0.23,0.42,0.48,0.43,0.36,0.37,
	0.39,0.49,0.51,0.42,0.47,0.48,0.4]
const NOTE=["耐久较高，转向较慢","机动灵活，装填较快","中型巡逻车，机动灵活","重型守备车，耐久高，转向慢","快速机动，转向灵活，耐久较低","冲击力强，耐久高，装填较慢","左右小幅摆动，停车后车体自动跟随",
	"重型步兵坦克，防护出色，行进缓慢", "巡洋坦克，转向灵活，起步迅速", "轻巧灵活，可编入较大车队", "中型坦克，装填较快，防护有限", "机动均衡，防护较好", "机动型中战车，战场编配为架空设定", "固定战斗室，停车自动跟随", "重型坦克，耐久高，采用简化操控", "固定战斗室，轻快灵活", "冲击力强，转动较慢，耐久偏低", "中型坦克，机动和防护较均衡", "英国编制，机动灵活，装填较快","德国原型车，参战为架空设定","日本轻装甲车，俗称豆坦","苏联重型坦克，高大方塔，装填较慢",
	"轻坦，机动灵活，适合侧击","轻坦，射速高，须避开对射","轻坦，高速转场，车体防护弱","轻坦，低矮车身，适合突击","轻坦，极速高，适合迂回抢点","轻坦，兼顾机动与火力","轻坦，单发强，装填较慢",
	"中坦，机动突击，重炮装填慢","中坦，适合高速转场和远射","中坦，正面防护强，火力均衡","中坦，均衡的机动和防护","中坦，适合守住长射界","中坦，穿透力高，需留意车体","扩展黑豹，快射配置",
	"重坦，正面防护强，侧翼需掩护","重坦，低车身，单发威力大","重坦，适合依托掩体推进","重坦，耐久高，持续火力强","重坦，高速突击，装填慢","重坦，近距离压制，转向慢","扩展鼠式，持续火力配置",
	"歼击车，旋转炮塔，防护薄弱","歼击车，车身低，装填快","歼击车，旋转炮塔，机动伏击","歼击车，重甲推进，需掩护侧翼","歼击车，正面重甲，炮力强","歼击车，低矮车身，适合伏击","歼击车，车体低矮，穿透力强",
	"自行火炮，直射支援，避免近战","自行火炮，直射重炮，装填慢","自行火炮，直射威力高，转向慢","自行火炮，旋转炮塔，直射支援","自行火炮，直射支援，装填慢","自行火炮，直射重炮，行动慢","自行火炮，直射支援，防护较弱"]

# Preview ammunition shares the existing 50-point balance scale. For expansion
# profiles we compress the reference penetration ratio to match POWER/GUARD,
# and preserve each gun's HE/AP damage ratio.
static func round_power(id:int,kind:int)->float:
	if kind==0:return POWER[id]
	var ratio=.56 if id==KV2 else .46
	if id>=GUEST:
		var card=Catalog.ROWS[id-GUEST]
		ratio=clampf(sqrt(float(card.he[0])/card.ap[0]),.40,.80)
	return POWER[id]*ratio

static func round_damage(id:int,kind:int)->float:
	var base=BASE_DAMAGE*HIT[id]
	if kind==0:return base
	if id<GUEST:return base*(1.48 if id==KV2 else 1.30)
	var card=Catalog.ROWS[id-GUEST]
	return base*float(card.he[1])/card.ap[1]

static func summary(id:int)->String:
	if id==STUG:return "StuG III Ausf. G    /    %d km/h    /    %d 人"%[SPEED[id],CREW[id]]
	return "%.1f 吨    /    %d km/h    /    %d 人"%[MASS[id],SPEED[id],CREW[id]]


# Reachability table in 25-point units. Randomly choose among the options
# still able to spend the highest attainable total after a reserved seat.
static func pool(nation:int,expanded:bool=false)->Array:
	return EXTENDED_GROUPS[nation] if expanded else GROUPS[nation]

static func roster(nation:int,budget:int,match_seed:int,first:int=-1,expanded:bool=false)->Array[int]:
	var rng=RandomNumberGenerator.new()
	rng.seed=match_seed
	var options=pool(nation,expanded)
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
