extends RefCounted

# One instance per unit. Life state and consumable timers are independent.
const CREW=["驾驶员","装填手","车长","炮手"]
const KITS=["医疗包","修理包","灭火器"]
const KEYS=["Z","X","G"]
const DELAY=[40.,45.,55.]
const EFFECT=["恢复全部乘员","修复部件及弹药架","扑灭油箱火情"]
var injured=0
var rack=false
var fire=0.
var fire_tick=0.
var arsonist=null
var credit=false
var timers=[0.,0.,0.]

func reset():
	injured=0
	rack=false
	extinguish()

func extinguish():
	fire=0.
	fire_tick=0.
	arsonist=null
	credit=false

func mask()->int:
	return injured | (16 if rack else 0)

func injured_at(index:int)->bool:
	return (injured & (1<<index))!=0

func needed(u,index:int)->bool:
	match index:
		0:return injured!=0
		1:return u.damage!="" or rack or u.danger_left>0.
		2:return fire>0.
	return false

func use(game,u,index:int)->bool:
	if not u.alive or index<0 or index>2 or timers[index]>0. or not needed(u,index):return false
	var old=u.cycle_scale()
	match index:
		0:injured=0
		1:
			u.wear=[0,0,0,0]
			rack=false
			if u.danger_left>0.:
				game.hot_units.erase(u)
				u.clear_alarm()
				if u==game.hero:game.alarms_saved+=1
		2:extinguish()
	timers[index]=DELAY[index]
	u.cooldown*=u.cycle_scale()/old
	if u==game.hero:
		if u.cooldown>0.:game.max_reload*=u.cycle_scale()/old
		if index==1:game.service=0.
	return true

# Effects are shuffled game events, independent of any real vehicle layout.
func afflict(game,u,source,credited:bool,event:int)->String:
	var old=u.cycle_scale()
	var tag=""
	if event<4:
		injured|=1<<event
		tag=CREW[event]+"受伤"
	elif event==4 and fire<=0.:
		fire=8.
		fire_tick=1.
		arsonist=source
		credit=credited
		tag="油箱起火"
	elif event==5:
		if rack:
			game.start_alarm(u,source,credited)
			tag="弹药架濒爆"
		else:
			rack=true
			tag="弹药架受损"
	u.cooldown*=u.cycle_scale()/old
	return tag

func advance(game,u,dt:float):
	for i in 3:timers[i]=maxf(0.,timers[i]-dt)
	if not u.alive or fire<=0.:return
	fire_tick-=minf(dt,fire)
	fire=maxf(0.,fire-dt)
	while fire_tick<.00001:
		fire_tick+=1.
		u.hp=maxf(0.,u.hp-maxf(1.,roundf(u.max_hp*.022)))
		u.blink=.3
		if u.hp<=0.:
			game.eliminate(u,arsonist,credit,false)
			return
	if (not u.enemy or u.revealed) and (u!=game.hero or not game.zoom) and fmod(fire,.19)<dt:
		game.fx.warning(u.position+Vector3.UP*1.95)
	if fire<=0.:extinguish()
