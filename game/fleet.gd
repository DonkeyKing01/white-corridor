extends RefCounted
# See 说明与史料.md. Additional free-play profiles use approximate game tuning.
const STUG=6
const ARC=.28
const EAST=[4,5,STUG,3,2]
const SIDES=["美国","德国","苏联","英国","日本","意大利","法国"]
const GROUPS=[[0,1,16],[2,3,6,17],[4,5,15],[7,8,18],[9,12],[10,13],[11,14]]
const FIXED=[STUG,13,15]
const COST=[175,125,150,225,175,250,175,175,150,100,100,125,125,150,175,125,150,200,125]
const FUNDS=[600,900,1200]
const TIMES=[180,300,600,900,1200]
const SOUND=[0,1,2,3,4,5,6,0,1,2,2,4,2,6,0,6,1,3,1]
const NAME=["M4A3E2  Jumbo","M4A3(75)W  Sherman","Panzer IV  Ausf. H","Tiger I  虎式","T-34-85","IS-2  1944","三号突击炮  G 型",
	"Churchill VII  丘吉尔", "Cromwell IV  克伦威尔", "九七式中战车  Chi-Ha", "Carro Armato M13/40", "SOMUA S35  索玛", "一式中战车  Chi-He", "Semovente 75/18  突击炮", "Char B1 bis  重型坦克", "SU-76M  自行火炮", "M10  坦克歼击车", "Panther  黑豹", "Sherman III  谢尔曼"]
const CODE=["M4A3E2","M4A3(75)W","Pz. IV H","Tiger I","T-34-85","IS-2","StuG III G",
	"Churchill VII", "Cromwell IV", "Chi-Ha", "M13/40", "S35", "Chi-He", "Semovente", "B1 bis", "SU-76M", "M10", "Panther", "Sherman III"]
const MASS=[38.1,31.6,25.0,57.0,32.0,46.0,23.9,
	40, 28, 15, 14, 19.5, 17, 14.4, 31.5, 11, 29.6, 45, 32]
const SPEED=[35,42,38,38,55,37,40,
	24, 51, 38, 32, 40, 44, 32, 28, 44, 42, 46, 40]
const CREW=[5,5,5,5,5,4,4,
	5, 5, 4, 4, 3, 5, 3, 4, 4, 5, 5, 5]
# Authored balance ratings for play only.
const TURN=[.90,1.12,1.,.64,1.23,.76,1.11,
	0.76, 1.25, 1.17, 1.1, 1.0, 1.12, 0.98, 0.79, 1.14, 0.93, 0.87, 1.05]
const START=[.94,1.09,1.,.78,1.24,.86,1.07,
	0.85, 1.19, 1.0, 0.91, 0.98, 1.05, 0.89, 0.81, 0.97, 1.0, 0.95, 1.09]
const CYCLE=[4.1,3.56,4.,5.55,3.48,6.64,4.62,
	4.25, 3.6, 3.2, 3.3, 3.91, 3.47, 4.24, 4.43, 3.84, 4.39, 4.56, 3.59]
const POWER=[1.12,1.03,.96,1.37,1.15,1.62,1.24,
	1.02, 0.96, 0.8, 0.85, 0.92, 0.96, 1.06, 1.05, 1.07, 1.23, 1.3, 1.02]
const GUARD=[1.02,.78,.76,1.31,.84,1.17,.91,
	1.32, 0.76, 0.62, 0.67, 0.87, 0.76, 0.83, 1.18, 0.61, 0.7, 1.07, 0.79]
const HIT=[1.04,.96,1.,1.46,1.01,1.76,1.28,
	1.03, 0.95, 0.81, 0.84, 0.91, 0.91, 1.15, 1.11, 1.13, 1.27, 1.28, 0.96]
# Original game feel, independent of historical data.
const IMPULSE=[1.0,.92,.96,1.17,.89,1.30,1.11,
	1.07, 0.93, 0.75, 0.8, 0.85, 0.85, 1.02, 1.0, 1.0, 1.11, 1.12, 0.94]
const SETTLE=[.29,.24,.26,.35,.22,.41,.31,
	0.31, 0.24, 0.2, 0.23, 0.24, 0.25, 0.29, 0.31, 0.26, 0.29, 0.32, 0.25]
const NOTE=["耐久较高，转向较慢","机动灵活，装填较快","中型巡逻车，机动灵活","重型守备车，耐久高，转向慢","快速机动，转向灵活，耐久较低","冲击力强，耐久高，装填较慢","左右小幅摆动，停车后车体自动跟随",
	"重型步兵坦克，防护出色，行进缓慢", "巡洋坦克，转向灵活，起步迅速", "轻巧灵活，可编入较大车队", "中型坦克，装填较快，防护有限", "机动均衡，防护较好", "机动型中战车，战场编配为架空设定", "固定战斗室，停车自动跟随", "重型坦克，耐久高，采用简化操控", "固定战斗室，轻快灵活", "冲击力强，转动较慢，耐久偏低", "中型坦克，机动和防护较均衡", "英国编制，机动灵活，装填较快"]

static func summary(id:int)->String:
	if id==STUG:return "StuG III Ausf. G    /    %d km/h    /    %d 人"%[SPEED[id],CREW[id]]
	return "%.1f 吨    /    %d km/h    /    %d 人"%[MASS[id],SPEED[id],CREW[id]]


# Reachability table in 25-point units. Randomly choose among the options
# still able to spend the highest attainable total after a reserved seat.
static func roster(nation:int,budget:int,match_seed:int,first:int=-1)->Array[int]:
	var rng=RandomNumberGenerator.new()
	rng.seed=match_seed
	var pool=GROUPS[nation]
	var team:Array[int]=[]
	var left:int=FUNDS[budget]/25
	if first in pool:
		left-=int(COST[first]/25)
		team.append(first)
	var feasible=[[]]
	for amount in range(1,left+1):
		var picks=[]
		for id in pool:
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
