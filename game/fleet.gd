extends RefCounted
# See 说明与史料.md. Additional free-play profiles use approximate game tuning.
const STUG=6
const MAUS=19
const MINI=20
const KV2=21
# Mesh families also select the corresponding hit volumes.
const STRAITS_FIRST=22
const FAMILIES=[12,4,5,8,1,5]
# Warships only enter the enlarged straits. Modern allies follow them.
const SEA=7
const LIGHT_SHIPS=[28,30]
const HEAVY_SHIPS=[29,31]
const MODERN=[32,33,34,35]
const ALLIANCES=[9,10]
const TOTAL=36
const SLEW={28:1.25,29:.86,30:1.22,31:.88}
const PAINTS=["阵营原色","松林绿","砂岩黄","冬季白","三色迷彩","海峡青斑","榕荫迷彩"]
const MAX_TEAM=12
const ARC=.28
const EAST=[4,5,STUG,3,2,KV2,MAUS]
const SIDES=["美国","德国","苏联","英国","日本","意大利","法国",
	"中国","中华民国",
	"乌欧联军","俄朝联军"]
const GROUPS=[[0,1,16],[2,3,6,17,MAUS],[4,5,15,KV2],[7,8,18],[9,12,MINI],[10,13],[11,14],
	[22,23,24],[25,26,27],
	[32,33],[34,35]]
const FIXED=[STUG,13,15]
const COST=[175,125,150,225,175,250,175,175,150,100,100,125,125,150,175,125,150,200,125,400,100,275,
	100,150,200,100,150,200,
	200,300,200,300,150,250,250,150]
const FUNDS=[600,900,1200]
const TIMES=[180,300,600,900,1200]
const SOUND=[0,1,2,3,4,5,6,0,1,2,2,4,2,6,0,6,1,3,1,5,4,5,
	2,4,5,1,1,3,
	1,3,1,5,4,3,5,2]
const NAME=["M4A3E2  Jumbo","M4A3(75)W  Sherman","Panzer IV  Ausf. H","Tiger I  虎式","T-34-85","IS-2  1944","三号突击炮  G 型",
	"Churchill VII  丘吉尔", "Cromwell IV  克伦威尔", "九七式中战车  Chi-Ha", "Carro Armato M13/40", "SOMUA S35  索玛", "一式中战车  Chi-He", "Semovente 75/18  突击炮", "Char B1 bis  重型坦克", "SU-76M  自行火炮", "M10  坦克歼击车", "Panther  黑豹", "Sherman III  谢尔曼","鼠式  Maus","九四式轻装甲车  豆坦","KV-2  重型坦克",
	"九七改  功臣号","T-34-85  中国涂装","59 式  中型坦克","M5A1  金门之熊","M24  霞飞","M48  巴顿",
	"55 甲型  高速炮艇","6604 型  猎潜舰","PGM  海防炮艇","PC 级  沱江舰",
	"T-64BV  乌克兰","豹 2A6  欧洲联队","T-90M  俄罗斯","暴风虎  朝鲜"]
const CODE=["M4A3E2","M4A3(75)W","Pz. IV H","Tiger I","T-34-85","IS-2","StuG III G",
	"Churchill VII", "Cromwell IV", "Chi-Ha", "M13/40", "S35", "Chi-He", "Semovente", "B1 bis", "SU-76M", "M10", "Panther", "Sherman III","鼠式","九四式","KV-2",
	"功臣号","T-34-85 中","59 式","M5A1","M24","M48",
	"55 甲艇","6604 舰","PGM 艇","沱江舰","T-64BV","豹 2A6","T-90M","暴风虎"]
const MASS=[38.1,31.6,25.0,57.0,32.0,46.0,23.9,
	40, 28, 15, 14, 19.5, 17, 14.4, 31.5, 11, 29.6, 45, 32,188,3.4,52,
	15.8,32.,36.,15.2,18.4,45.,
	80.,320.,95.,340.,42.4,62.,48.,44.]
# Authored speeds, HP, part pools and debuffs for game balance only.
const SPEED=[32,45,41,33,59,32,43,
	21,57,50,42,42,51,39,26,54,49,47,43,16,40,25,
	43,53,46,54,56,40,
	60,44,57,46,56,60,56,50]
const HP=[132,102,98,152,108,145,96,
	156,95,72,78,100,83,85,136,68,89,122,105,250,45,166,
	78,99,118,72,95,131,
	190,330,200,320,113,153,148,111]
# Hull / upper assembly / each independent track.
const PARTS=[
	[108,98,60],[86,81,55],[84,80,51],[114,106,65],[90,82,58],[110,102,63],[85,94,52],
	[116,100,70],[80,76,56],[67,61,43],[71,64,45],[83,81,54],[74,65,47],[76,84,47],
	[105,93,64],[64,63,44],[78,67,52],[99,96,61],[89,78,56],[155,146,85],[46,42,32],[121,108,67],
	[70,63,44],[86,80,55],[99,95,60],[64,58,42],[79,73,54],[105,96,64],
	[100,82,72],[156,124,104],[104,80,74],[152,128,102],
	[90,86,56],[106,104,64],[104,102,63],[92,86,57]]
# Extra reload time, lost traverse and mobility per grade, downtime in seconds.
const DAMAGE_RESPONSE=[
	[.13,.17,.20,6.8],[.14,.14,.16,5.0],[.17,.16,.18,5.4],[.12,.16,.22,7.4],
	[.18,.14,.13,4.8],[.21,.18,.19,7.0],[.14,.12,.19,5.3],[.13,.15,.17,7.6],
	[.15,.13,.12,4.4],[.19,.19,.14,3.9],[.16,.21,.17,4.3],[.20,.15,.16,5.5],
	[.17,.18,.13,4.1],[.16,.14,.18,4.6],[.18,.19,.21,6.7],[.19,.16,.12,3.8],
	[.15,.22,.14,4.5],[.14,.13,.20,6.3],[.13,.16,.15,5.2],[.16,.21,.24,8.8],[.12,.12,.10,2.7],[.22,.20,.20,7.5],
	[.18,.18,.15,4.1],[.16,.15,.15,5.1],[.16,.14,.18,6.2],[.17,.18,.13,3.8],[.14,.15,.13,4.5],[.14,.16,.20,6.6],
	[.15,.16,.15,5.4],[.17,.15,.16,7.4],[.15,.15,.16,5.4],[.16,.16,.16,7.2],
	[.16,.15,.15,4.8],[.14,.14,.18,6.2],[.17,.14,.16,6.0],[.18,.17,.16,5.2]]
const CREW=[5,5,5,5,5,4,4,
	5, 5, 4, 4, 3, 5, 3, 4, 4, 5, 5, 5,6,2,6,
	5,5,4,4,5,4,
	17,58,18,65,3,4,3,3]
# Authored balance ratings for play only.
const TURN=[.90,1.12,1.,.64,1.23,.76,1.11,
	0.76, 1.25, 1.17, 1.1, 1.0, 1.12, 0.98, 0.79, 1.14, 0.93, 0.87, 1.05,.51,1.52,.60,
	1.12,1.09,.99,1.28,1.25,.90,
	.66,.42,.64,.44,1.14,1.03,1.04,1.05]
const START=[.94,1.09,1.,.78,1.24,.86,1.07,
	0.85, 1.19, 1.0, 0.91, 0.98, 1.05, 0.89, 0.81, 0.97, 1.0, 0.95, 1.09,.62,1.29,.72,
	1.0,1.13,1.04,1.04,1.02,.97,
	1.42,1.72,1.40,1.76,1.16,1.38,1.18,1.02]
const CYCLE=[4.1,3.56,4.,5.55,3.48,6.64,4.62,
	4.25, 3.6, 3.2, 3.3, 3.91, 3.47, 4.24, 4.43, 3.84, 4.39, 4.56, 3.59,8.4,1.38,9.6,
	3.48,3.95,4.85,2.92,3.54,4.36,
	1.72,4.7,1.66,4.5,4.1,4.5,4.8,4.4]
const POWER=[1.12,1.03,.96,1.37,1.15,1.62,1.24,
	1.02, 0.96, 0.8, 0.85, 0.92, 0.96, 1.06, 1.05, 1.07, 1.23, 1.3, 1.02,1.85,.94,1.58,
	.86,1.04,1.31,.84,1.02,1.26,
	.90,1.38,.89,1.36,1.16,1.50,1.42,1.12]
const GUARD=[1.02,.78,.76,1.31,.84,1.17,.91,
	1.32, 0.76, 0.62, 0.67, 0.87, 0.76, 0.83, 1.18, 0.61, 0.7, 1.07, 0.79,1.54,.55,1.14,
	.67,.79,1.04,.63,.75,1.10,
	.60,.80,.61,.79,1.01,1.262,1.28,.945]
const BASE_DAMAGE=50.
const HIT=[1.02,.94,1.06,1.56,1.12,1.90,1.30,
	1.,.98,.68,.74,.86,.84,1.16,1.14,1.08,1.32,1.38,.96,2.3,.40,2.46,
	.76,1.04,1.40,.68,1.,1.30,
	.32,.94,.31,.92,1.06,1.40,1.42,1.10]
# Original game feel, independent of historical data.
const IMPULSE=[1.0,.92,.96,1.17,.89,1.30,1.11,
	1.07, 0.93, 0.75, 0.8, 0.85, 0.85, 1.02, 1.0, 1.0, 1.11, 1.12, 0.94,1.46,.56,1.42,
	.80,.96,1.15,.73,.88,1.09,
	.62,1.16,.62,1.14,1.08,1.24,1.22,1.10]
const SETTLE=[.29,.24,.26,.35,.22,.41,.31,
	0.31, 0.24, 0.2, 0.23, 0.24, 0.25, 0.29, 0.31, 0.26, 0.29, 0.32, 0.25,.49,.18,.48,
	.23,.26,.33,.19,.21,.30,
	.19,.34,.19,.33,.27,.31,.31,.29]
const NOTE=["耐久较高，转向较慢","机动灵活，装填较快","中型巡逻车，机动灵活","重型守备车，耐久高，转向慢","快速机动，转向灵活，耐久较低","冲击力强，耐久高，装填较慢","左右小幅摆动，停车后车体自动跟随",
	"重型步兵坦克，防护出色，行进缓慢", "巡洋坦克，转向灵活，起步迅速", "轻巧灵活，可编入较大车队", "中型坦克，装填较快，防护有限", "机动均衡，防护较好", "机动型中战车，战场编配为架空设定", "固定战斗室，停车自动跟随", "重型坦克，耐久高，采用简化操控", "固定战斗室，轻快灵活", "冲击力强，转动较慢，耐久偏低", "中型坦克，机动和防护较均衡", "英国编制，机动灵活，装填较快","德国原型车，参战为架空设定","日本轻装甲车，俗称豆坦","苏联重型坦克，高大方塔，装填较慢",
	"起步轻快，单发较强，持续射击稍慢","中型车，兼顾巡航速度与单发伤害","火力强，装填间隔较长，适合交替掩护","轻快灵活，连射快，正面防护薄弱","轻型车，转向快，适合抢点和绕行","正面防护较好，起步和转向偏慢",
	"双联速射炮，航速快，适合护航与截击","首尾主炮，耐久高，可呼叫火力覆盖岸滩","双联速射炮，转向灵活，适合掩护登陆","装甲巡逻舰，主炮威力强，火力支援范围广",
	"自动装填，机动灵活，适合前出占点","火力强，机动好，适合远距离对射","正面防护出色，适合正面突破","车价较低，数量占优，适合协同推进"]

static func summary(id:int)->String:
	if naval(id):return "%d 吨    /    %d km/h    /    舰员 %d 人"%[MASS[id],SPEED[id],CREW[id]]
	if id==STUG:return "StuG III Ausf. G    /    %d km/h    /    %d 人"%[SPEED[id],CREW[id]]
	return "%.1f 吨    /    %d km/h    /    %d 人"%[MASS[id],SPEED[id],CREW[id]]


# Reachability table in 25-point units. Randomly choose among the options
# still able to spend the highest attainable total after a reserved seat.
static func naval(id:int)->bool:
	return id>=28 and id<=31

# Rounds aboard for a driver, and salvos an escort fires before it resupplies.
static func rounds(id:int)->int:
	return (45 if id in HEAVY_SHIPS else 90) if naval(id) else 30

static func magazine(id:int)->int:
	return (18 if id in HEAVY_SHIPS else 36) if naval(id) else 12

static func ships(nation:int)->Array:
	return [28,29] if nation in [2,7,10] else [30,31]

# Ships join the available list on the straits only. Every nation without a
# squadron of its own there borrows the patrol craft of its nearest partner.
static func pool(nation:int,arena:int=-1)->Array:
	return GROUPS[nation]+ships(nation) if arena==SEA else GROUPS[nation]

static func roster(nation:int,budget:int,match_seed:int,first:int=-1,arena:int=-1)->Array[int]:
	var rng=RandomNumberGenerator.new()
	rng.seed=match_seed
	var options=pool(nation)
	var team:Array[int]=[]
	var left:int=FUNDS[budget]/25
	if first in pool(nation,arena):
		left-=int(COST[first]/25)
		team.append(first)
	if arena==SEA:
		# One squadron per side: a patrol boat, a cruiser, or both with a
		# large budget. The driver's own seat stays a tank unless chosen.
		if team.is_empty():
			team.append(options[rng.randi_range(0,options.size()-1)])
			left-=int(COST[team[0]]/25)
		var fleet:=ships(nation)
		var wanted:Array=[[fleet[0]],[fleet[rng.randi_range(0,1)]],fleet][budget].duplicate()
		if naval(team[0]):
			if team[0] in wanted:wanted.erase(team[0])
			elif budget<2:wanted.clear()
		for id in wanted:
			if left<int(COST[id]/25):continue
			team.append(id)
			left-=int(COST[id]/25)
	elif nation in ALLIANCES:
		# Both partners take the field in every mixed column.
		for id in options:
			if id in team or left<int(COST[id]/25):continue
			team.append(id)
			left-=int(COST[id]/25)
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
