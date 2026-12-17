extends RefCounted
# See 说明与史料.md. Additional free-play profiles use approximate game tuning.
const STUG=6
const MAUS=19
const MINI=20
const KV2=21
const MAX_TEAM=12
const ARC=.28
const EAST=[4,5,STUG,3,2,KV2,MAUS]
const SIDES=["美国","德国","苏联","英国","日本","意大利","法国"]
const GROUPS=[[0,1,16],[2,3,6,17,MAUS],[4,5,15,KV2],[7,8,18],[9,12,MINI],[10,13],[11,14]]
const FIXED=[STUG,13,15]
const COST=[175,125,150,225,175,250,175,175,150,100,100,125,125,150,175,125,150,200,125,400,100,275]
const FUNDS=[600,900,1200]
const TIMES=[180,300,600,900,1200]
const SOUND=[0,1,2,3,4,5,6,0,1,2,2,4,2,6,0,6,1,3,1,5,4,5]
const NAME=["M4A3E2  Jumbo","M4A3(75)W  Sherman","Panzer IV  Ausf. H","Tiger I  虎式","T-34-85","IS-2  1944","三号突击炮  G 型",
	"Churchill VII  丘吉尔", "Cromwell IV  克伦威尔", "九七式中战车  Chi-Ha", "Carro Armato M13/40", "SOMUA S35  索玛", "一式中战车  Chi-He", "Semovente 75/18  突击炮", "Char B1 bis  重型坦克", "SU-76M  自行火炮", "M10  坦克歼击车", "Panther  黑豹", "Sherman III  谢尔曼","鼠式  Maus","九四式轻装甲车  豆坦","KV-2  重型坦克"]
const CODE=["M4A3E2","M4A3(75)W","Pz. IV H","Tiger I","T-34-85","IS-2","StuG III G",
	"Churchill VII", "Cromwell IV", "Chi-Ha", "M13/40", "S35", "Chi-He", "Semovente", "B1 bis", "SU-76M", "M10", "Panther", "Sherman III","鼠式","九四式","KV-2"]
const MASS=[38.1,31.6,25.0,57.0,32.0,46.0,23.9,
	40, 28, 15, 14, 19.5, 17, 14.4, 31.5, 11, 29.6, 45, 32,188,3.4,52]
# Authored speeds, HP, part pools and debuffs for game balance only.
const SPEED=[32,45,41,33,59,32,43,
	21,57,50,42,42,51,39,26,54,49,47,43,16,40,25]
const HP=[132,102,98,152,108,145,96,
	156,95,72,78,100,83,85,136,68,89,122,105,250,45,166]
# Hull / upper assembly / each independent track.
const PARTS=[
	[108,98,60],[86,81,55],[84,80,51],[114,106,65],[90,82,58],[110,102,63],[85,94,52],
	[116,100,70],[80,76,56],[67,61,43],[71,64,45],[83,81,54],[74,65,47],[76,84,47],
	[105,93,64],[64,63,44],[78,67,52],[99,96,61],[89,78,56],[155,146,85],[46,42,32],[121,108,67]]
# Extra reload time, lost traverse and mobility per grade, downtime in seconds.
const DAMAGE_RESPONSE=[
	[.13,.17,.20,6.8],[.14,.14,.16,5.0],[.17,.16,.18,5.4],[.12,.16,.22,7.4],
	[.18,.14,.13,4.8],[.21,.18,.19,7.0],[.14,.12,.19,5.3],[.13,.15,.17,7.6],
	[.15,.13,.12,4.4],[.19,.19,.14,3.9],[.16,.21,.17,4.3],[.20,.15,.16,5.5],
	[.17,.18,.13,4.1],[.16,.14,.18,4.6],[.18,.19,.21,6.7],[.19,.16,.12,3.8],
	[.15,.22,.14,4.5],[.14,.13,.20,6.3],[.13,.16,.15,5.2],[.16,.21,.24,8.8],[.12,.12,.10,2.7],[.22,.20,.20,7.5]]
const CREW=[5,5,5,5,5,4,4,
	5, 5, 4, 4, 3, 5, 3, 4, 4, 5, 5, 5,6,2,6]
# Authored balance ratings for play only.
const TURN=[.90,1.12,1.,.64,1.23,.76,1.11,
	0.76, 1.25, 1.17, 1.1, 1.0, 1.12, 0.98, 0.79, 1.14, 0.93, 0.87, 1.05,.51,1.52,.60]
const START=[.94,1.09,1.,.78,1.24,.86,1.07,
	0.85, 1.19, 1.0, 0.91, 0.98, 1.05, 0.89, 0.81, 0.97, 1.0, 0.95, 1.09,.62,1.29,.72]
const CYCLE=[4.1,3.56,4.,5.55,3.48,6.64,4.62,
	4.25, 3.6, 3.2, 3.3, 3.91, 3.47, 4.24, 4.43, 3.84, 4.39, 4.56, 3.59,8.4,1.38,9.6]
const POWER=[1.12,1.03,.96,1.37,1.15,1.62,1.24,
	1.02, 0.96, 0.8, 0.85, 0.92, 0.96, 1.06, 1.05, 1.07, 1.23, 1.3, 1.02,1.85,.94,1.58]
const GUARD=[1.02,.78,.76,1.31,.84,1.17,.91,
	1.32, 0.76, 0.62, 0.67, 0.87, 0.76, 0.83, 1.18, 0.61, 0.7, 1.07, 0.79,1.54,.55,1.14]
const BASE_DAMAGE=50.
const HIT=[1.02,.94,1.06,1.56,1.12,1.90,1.30,
	1.,.98,.68,.74,.86,.84,1.16,1.14,1.08,1.32,1.38,.96,2.3,.40,2.46]
# Original game feel, independent of historical data.
const IMPULSE=[1.0,.92,.96,1.17,.89,1.30,1.11,
	1.07, 0.93, 0.75, 0.8, 0.85, 0.85, 1.02, 1.0, 1.0, 1.11, 1.12, 0.94,1.46,.56,1.42]
const SETTLE=[.29,.24,.26,.35,.22,.41,.31,
	0.31, 0.24, 0.2, 0.23, 0.24, 0.25, 0.29, 0.31, 0.26, 0.29, 0.32, 0.25,.49,.18,.48]
const NOTE=["耐久较高，转向较慢","机动灵活，装填较快","中型巡逻车，机动灵活","重型守备车，耐久高，转向慢","快速机动，转向灵活，耐久较低","冲击力强，耐久高，装填较慢","左右小幅摆动，停车后车体自动跟随",
	"重型步兵坦克，防护出色，行进缓慢", "巡洋坦克，转向灵活，起步迅速", "轻巧灵活，可编入较大车队", "中型坦克，装填较快，防护有限", "机动均衡，防护较好", "机动型中战车，战场编配为架空设定", "固定战斗室，停车自动跟随", "重型坦克，耐久高，采用简化操控", "固定战斗室，轻快灵活", "冲击力强，转动较慢，耐久偏低", "中型坦克，机动和防护较均衡", "英国编制，机动灵活，装填较快","德国原型车，参战为架空设定","日本轻装甲车，俗称豆坦","苏联重型坦克，高大方塔，装填较慢"]

static func summary(id:int)->String:
	if id==STUG:return "StuG III Ausf. G    /    %d km/h    /    %d 人"%[SPEED[id],CREW[id]]
	return "%.1f 吨    /    %d km/h    /    %d 人"%[MASS[id],SPEED[id],CREW[id]]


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
