extends RefCounted
## Opening plan for three squads: a task, a stance and an ordered list of relays
## for each. Relays are stored as the deploying side sees them (0 and 1 near,
## 2 and 3 far), so one plan carries over to every map and to either side.
const FOLLOW:=1
const GUARD:=2
const PUSH:=3
const FREE:=7
const CUSTOM:=5
const TASKS=[FREE,PUSH,GUARD,FOLLOW]
const NAMES=["临机应变","两翼齐进","重锤突破","稳守反击","随队护卫","自定方案"]
var preset:=0
# The near relay that the chosen starting point suggests.
var focus:=0
var rows:=[]
# Vehicle rank in the roster -> squad, for vehicles moved by hand.
var moves:={}
var _roster:=[]

func _init():
	use(0)

static func seen(site:int,team:int)->int:
	return site^2 if team==1 else site

func use(index:int):
	preset=index
	var far:=focus^2
	match index:
		0:rows=[[FREE,1,[]],[FREE,1,[]],[FREE,1,[]]]
		1:rows=[[PUSH,1,[0,2]],[PUSH,1,[1,3]],[FOLLOW,1,[]]]
		2:rows=[[PUSH,2,[focus,far]],[PUSH,2,[focus,far]],[GUARD,1,[focus]]]
		3:rows=[[GUARD,0,[0]],[GUARD,0,[1]],[FOLLOW,1,[]]]
		4:rows=[[FOLLOW,1,[]],[FOLLOW,1,[]],[FOLLOW,1,[]]]

# Only the concentrated attack depends on where the player starts.
func aim(site:int):
	focus=site
	if preset==2:use(2)

func note(team:int)->String:
	var l:=[]
	for i in 4:l.append("ABCD"[seen(i,team)])
	match preset:
		0:return "各车自行选点，随战况转移。出发后仍可随时下令。"
		1:return "甲队取 %s 再攻 %s，乙队取 %s 再攻 %s，丙队随你机动。"%[l[0],l[2],l[1],l[3]]
		2:return "甲乙两队合力先取 %s 再攻 %s，丙队守住 %s。"%[l[focus],l[focus^2],l[focus]]
		3:return "甲队守 %s，乙队守 %s，受损提前后撤。丙队随你反击。"%[l[0],l[1]]
		4:return "三队都跟随座车，由你带队推进。"
	return "已按你的改动执行。出发后仍可随时改令。"

func cycle_task(k:int,step:=1):
	var key:int=TASKS[posmod(TASKS.find(rows[k][0])+step,TASKS.size())]
	rows[k][0]=key
	if key in [PUSH,GUARD]:
		if rows[k][2].is_empty():rows[k][2]=[focus]
		elif key==GUARD:rows[k][2]=rows[k][2].slice(0,1)
	else:rows[k][2]=[]
	preset=CUSTOM

func cycle_stance(k:int,step:=1):
	rows[k][1]=posmod(rows[k][1]+step,3)
	preset=CUSTOM

# The order of the clicks is the order of the attack.
func toggle_site(k:int,site:int):
	var row:Array=rows[k]
	if row[0] not in [PUSH,GUARD]:
		row[0]=PUSH
		row[2]=[]
	if site in row[2]:
		row[2].erase(site)
		if row[2].is_empty():row[0]=FREE
	elif row[0]==GUARD:row[2]=[site]
	else:row[2].append(site)
	preset=CUSTOM

# Vehicles moved by hand belong to one lineup only.
func fit(roster:Array):
	if _roster==roster:return
	_roster=roster.duplicate()
	moves.clear()

func encode(with_moves:=true)->Array:
	var m:=[]
	if with_moves:
		for rank in moves:m.append([rank,moves[rank]])
	return [preset,rows.duplicate(true),m]

static func _whole(v,low:int,high:int)->bool:
	return (v is int or v is float) and v==floorf(v) and v>=low and v<=high

# Plans arrive from a settings file or from another computer.
func decode(data)->bool:
	if not data is Array or data.size()!=3 or not _whole(data[0],0,CUSTOM):return false
	if not data[1] is Array or data[1].size()!=3 or not data[2] is Array or data[2].size()>24:return false
	var next:=[]
	for row in data[1]:
		if not row is Array or row.size()!=3 or not row[2] is Array or row[2].size()>4:return false
		if not _whole(row[0],0,9) or int(row[0]) not in TASKS or not _whole(row[1],0,2):return false
		var sites:=[]
		for s in row[2]:
			if not _whole(s,0,3) or int(s) in sites:return false
			sites.append(int(s))
		if (int(row[0]) in [PUSH,GUARD])==sites.is_empty():return false
		next.append([int(row[0]),int(row[1]),sites])
	var shifted:={}
	for m in data[2]:
		if not m is Array or m.size()!=2 or not _whole(m[0],0,23) or not _whole(m[1],0,2):return false
		shifted[int(m[0])]=int(m[1])
	preset=int(data[0])
	rows=next
	moves=shifted
	return true
