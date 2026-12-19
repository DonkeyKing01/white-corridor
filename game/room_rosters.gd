extends RefCounted
## The host owns the budget and every seat. A slot is an index into a national
## roster, independent of the order in which the players joined the room.
const F=preload("res://fleet.gd")

const DRIVERS_PER_SIDE=4

static func captain(n,team:int):
	for p in n.players:
		if p.team==team and p.captain:return p
	return null

static func members(n,team:int)->Array:
	return n.players.filter(func(p):return p.team==team)

static func valid(n,nation:int,roster:Array)->bool:
	if nation<0 or nation>=F.EXTENDED_GROUPS.size() or n.budget<0 or n.budget>=F.FUNDS.size() or roster.is_empty() or roster.size()>F.MAX_TEAM:return false
	for id in roster:
		if typeof(id) not in [TYPE_INT,TYPE_FLOAT] or id!=int(id) or int(id) not in F.pool(nation,true):return false
	return F.spent(roster)<=F.FUNDS[n.budget]

static func cheapest(nation:int)->int:
	var options=F.pool(nation,true)
	var best=options[0]
	for id in options:
		if F.COST[id]<F.COST[best]:best=id
	return best

static func recruit(n,p,team:int,nation:int,lead:int,initial:Array=[])->bool:
	if team not in [0,1] or nation<0 or nation>=F.EXTENDED_GROUPS.size() or n.budget<0 or n.budget>=F.FUNDS.size():return false
	if members(n,team).size()>=DRIVERS_PER_SIDE:return false
	var c=captain(n,team)
	var team_roster:Array
	var seat:=0
	if not c:
		if lead not in F.pool(nation,true):lead=F.pool(nation,true)[0]
		team_roster=initial.duplicate() if valid(n,nation,initial) else F.roster(nation,n.budget,randi(),lead,true)
	else:
		nation=c.nation
		team_roster=c.roster
		var used=members(n,team).map(func(q):return q.slot)
		seat=-1
		for i in team_roster.size():
			if i not in used:
				seat=i
				break
		if seat<0:return false
	p.merge({"team":team,"captain":c==null,"nation":nation,"slot":seat,"roster":team_roster,"profile":team_roster[seat],"ready":p.id==1},true)
	return true

static func remove(n,p):
	n.players.erase(p)
	if not p.captain:return
	var others=members(n,p.team)
	if others.is_empty():return
	var next=others[0]
	next.captain=true
	next.slot=0
	next.profile=next.roster[0]
	next.ready=false

static func apply(n,p,nation:int,ids:Array,ready:bool)->String:
	if not p.captain or not valid(n,nation,ids):return "编队车型、数量或点数不符合要求"
	var group=members(n,p.team)
	if ids.size()<group.size():return "请为每位真人保留一个车位"
	var roster:Array[int]=[]
	for value in ids:roster.append(int(value))
	var changed=nation!=p.nation or roster!=p.roster
	if changed:
		var free=range(1,roster.size())
		for mate in group:
			var slot:=0
			if not mate.captain:
				slot=free[0]
				for j in free:
					if roster[j]==mate.profile:
						slot=j
						break
				free.erase(slot)
			mate.merge({"nation":nation,"slot":slot,"roster":roster,"profile":roster[slot],"ready":mate.id==1},true)
	p.ready=p.id==1 or (ready and not changed)
	return ""

static func pick(n,p,slot:int,ready:bool)->String:
	if p.captain or slot<=0 or slot>=p.roster.size():return "请选择队内空闲车位"
	for mate in members(n,p.team):
		if mate!=p and mate.slot==slot:return "这辆车已有车长"
	p.slot=slot
	p.profile=p.roster[slot]
	p.ready=ready
	return ""

static func balanced(n)->bool:
	for member in n.players:
		if member.team not in [0,1] or member.captain!=(member.slot==0):return false
	for team in 2:
		var c=captain(n,team)
		if not c or members(n,team).size()>DRIVERS_PER_SIDE or not valid(n,c.nation,c.roster):return false
		var taken:=[]
		for p in members(n,team):
			if not p.ready or not p.online or p.slot in taken or p.slot<0 or p.slot>=c.roster.size():return false
			if p.profile!=c.roster[p.slot] or p.nation!=c.nation:return false
			taken.append(p.slot)
	return true
