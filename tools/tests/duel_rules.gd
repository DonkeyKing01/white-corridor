extends SceneTree
## Host roster rules with in-memory seats. No ENet peer, world or save data.
## godot --headless --path game --script "$PWD/tools/tests/duel_rules.gd"
const Draft=preload("res://room_rosters.gd")
const Fleet=preload("res://fleet.gd")
const GERMANY=1
const JAPAN=4
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error("DUEL_RULES "+label)

func join(n,id:int,team:int,nation:int,roster:Array)->Dictionary:
	var p={"id":id,"online":true}
	check(Draft.recruit(n,p,team,nation,roster[0],roster),"join %d"%id)
	n.players.append(p)
	return p

func reject_edit(n,p,nation:int,roster:Array,label:String):
	var before=n.players.duplicate(true)
	check(not Draft.apply(n,p,nation,roster,true).is_empty(),label)
	check(n.players==before,label+" changed the room")

func reject_seat(n,p,slot:int,label:String):
	var before=n.players.duplicate(true)
	check(not Draft.pick(n,p,slot,true).is_empty(),label)
	check(n.players==before,label+" changed the room")

func budgets():
	for level in 3:
		var n={"budget":level,"players":[]}
		var limit=[600,900,1200][level]
		var captain=join(n,1,0,JAPAN,[9])
		var full=[]
		full.resize(int(limit/100))
		full.fill(9) # 100 points each, up to 12 vehicles.
		check(Fleet.spent(full)==limit and Draft.valid(n,JAPAN,full),"exact cap %d"%limit)
		check(Draft.apply(n,captain,JAPAN,full,false)=="" and captain.ready,"host edit %d"%limit)
		full[0]=12 # Same count, 25 points over budget.
		check(Fleet.spent(full)==limit+25 and captain.roster[0]==9,"roster isolation")
		reject_edit(n,captain,JAPAN,full,"over cap %d"%limit)
		for nation in Fleet.EXTENDED_GROUPS.size():
			for lead in Fleet.pool(nation,true):
				var roster=Fleet.roster(nation,level,42,lead,true)
				check(roster[0]==lead and Draft.valid(n,nation,roster),"autofill %d/%d"%[lead,limit])
				check(Fleet.spent(roster)<=limit,"cost %d/%d"%[lead,limit])

func invalid_picks():
	var n={"budget":2,"players":[]}
	var host=join(n,1,0,GERMANY,[2,3,19])
	for team in [-1,2]:
		check(not Draft.recruit(n,{"id":2},team,GERMANY,2),"team outside blue/red")
	for budget in [-1,3]:
		n.budget=budget
		reject_edit(n,host,GERMANY,[2],"invalid budget")
		check(not Draft.recruit(n,{"id":2},1,GERMANY,2),"recruit with invalid budget")
	n.budget=2
	for nation in [-1,Fleet.EXTENDED_GROUPS.size()]:
		reject_edit(n,host,nation,[2],"invalid nation %d"%nation)
		var newcomer={"id":2,"online":true}
		check(not Draft.recruit(n,newcomer,1,nation,2),"invalid nation on empty side")
		check(not newcomer.has("team") and n.players.size()==1,"invalid recruit changed seats")
	for roster in [[],[2,9],[2,-1],[Fleet.COST.size()],[2.5],["2"],[true],[null],[{}]]:
		reject_edit(n,host,GERMANY,roster,"invalid lineup "+str(roster))
	var too_many=[]
	too_many.resize(Fleet.MAX_TEAM+1)
	too_many.fill(9)
	reject_edit(n,host,JAPAN,too_many,"team size limit")
	var from_wire=JSON.parse_string("[19,2,2]")
	check(Draft.apply(n,host,GERMANY,from_wire,false)=="" and typeof(host.profile)==TYPE_INT,"integral JSON ids")

func seat_race():
	var n={"budget":0,"players":[]}
	var host=join(n,1,0,GERMANY,[19,17])
	check(not Draft.balanced(n),"cannot start alone")
	var captain=join(n,2,1,JAPAN,[9,12,20,12])
	var a=join(n,3,1,GERMANY,[2])
	var b=join(n,4,1,JAPAN,[9])
	check(host.captain and captain.captain and not a.captain and not b.captain,"captains")
	check(a.slot==1 and a.profile==12 and b.slot==2 and b.profile==20,"initial seats")
	reject_edit(n,b,JAPAN,[9,9,9],"member edited roster")
	reject_edit(n,captain,JAPAN,[9,9],"too few seats for humans")
	reject_seat(n,captain,3,"captain left lead seat")
	for slot in [-1,0,2,4]:reject_seat(n,a,slot,"reserved or invalid slot %d"%slot)
	check(Draft.pick(n,a,3,true)=="" and a.slot==3 and a.profile==12,"claim duplicate model by slot")
	reject_seat(n,b,3,"second claimant took occupied seat")
	check(Draft.pick(n,b,1,true)=="" and b.profile==12,"other copy is free")
	check(not Draft.balanced(n),"unready guest captain")
	check(Draft.apply(n,captain,JAPAN,captain.roster,true)=="" and Draft.balanced(n),"all ready")
	check(Draft.apply(n,captain,JAPAN,[9,12,12],true)=="","red captain reduces roster")
	check(host.ready and not captain.ready and not a.ready and not b.ready,"reset edited team only")
	check(a.slot!=b.slot and a.profile==12 and b.profile==12,"reserve both copies")
	check(Draft.pick(n,a,a.slot,true)=="" and Draft.pick(n,b,b.slot,true)=="","members ready again")
	check(Draft.apply(n,captain,JAPAN,captain.roster,true)=="" and Draft.balanced(n),"captain locks unchanged roster")
	check(Draft.apply(n,captain,GERMANY,[2,3,2],false)=="","same nation opponents allowed")
	check(a.nation==GERMANY and b.nation==GERMANY and not a.ready and not b.ready,"nation change")
	# Switch sides and try to move back after the captain removes the vacant vehicle.
	check(Draft.recruit(n,a,0,a.nation,a.profile) and a.slot==1 and a.profile==17,"move to blue")
	check(Draft.apply(n,captain,GERMANY,[2,3],false)=="","remove vacant vehicle")
	var before=n.players.duplicate(true)
	check(not Draft.recruit(n,a,1,a.nation,a.profile) and before==n.players,"full side preserves prior seat")
	check(Draft.pick(n,a,1,true)=="" and Draft.pick(n,b,1,true)=="","same slot on opposite sides")
	check(Draft.apply(n,host,GERMANY,[3,2],false)=="" and host.ready and not a.ready and b.ready,"host edit")

func succession():
	var n={"budget":1,"players":[]}
	var host=join(n,1,0,JAPAN,[9])
	var chief=join(n,2,1,GERMANY,[19,2,3])
	var first=join(n,3,1,GERMANY,[2])
	var last=join(n,4,1,GERMANY,[3])
	for p in [chief,first,last]:p.ready=true
	check(Draft.balanced(n),"valid asymmetric 1v3")
	last.online=false
	check(not Draft.balanced(n),"offline member")
	last.online=true
	last.team=2
	check(not Draft.balanced(n),"member outside both teams")
	last.team=1
	last.profile=2
	check(not Draft.balanced(n),"vehicle outside allocated slot")
	last.slot=1
	check(not Draft.balanced(n),"duplicate seat at launch")
	last.slot=2
	last.profile=3
	last.captain=true
	check(not Draft.balanced(n),"two captains on one side")
	last.captain=false
	chief.slot=1
	chief.profile=2
	first.slot=0
	first.profile=19
	check(not Draft.balanced(n),"captain must occupy slot zero")
	chief.slot=0
	chief.profile=19
	first.slot=1
	first.profile=2
	check(Draft.balanced(n),"restored captains")
	Draft.remove(n,chief)
	check(Draft.captain(n,1)==first and first.slot==0 and first.profile==19,"promotion to lead vehicle")
	check(host.ready and not first.ready and not Draft.balanced(n),"successor must confirm")
	check(Draft.pick(n,last,1,true)=="" and last.profile==2,"successor vacated old seat")
	check(Draft.apply(n,first,GERMANY,first.roster,true)=="" and Draft.balanced(n),"successor can ready")
	Draft.remove(n,last)
	check(Draft.captain(n,1)==first and Draft.balanced(n),"member leaving keeps captain")
	Draft.remove(n,first)
	check(Draft.captain(n,1)==null and not Draft.balanced(n),"empty team blocks launch")

func lobby_lock():
	var n=preload("res://friends.gd").new()
	n.state="lobby"
	n.budget=2
	n.hosting=true
	var host=join(n,1,0,GERMANY,[19,2])
	var enemy=join(n,2,1,JAPAN,[9,20])
	enemy.revision=0
	n._broadcast_room()
	var last=n._formation_id
	n._host_packet(2,["squad",4.,[9.,20.],true,float(last),1.])
	check(n.can_start(),"ready with current lineup")
	Draft.apply(n,host,GERMANY,[19,3],false)
	n._broadcast_room()
	check(not n.can_start() and not enemy.ready,"opposing captain can review changes")
	n._host_packet(2,["squad",4.,[9.,20.],true,float(last),2.])
	check(not n.can_start(),"ignore old ready packet")
	n._host_packet(2,["squad",4.,[9.,20.],true,float(n._formation_id),3.])
	check(n.can_start(),"ready after review")

func _initialize():
	lobby_lock()
	budgets()
	invalid_picks()
	seat_race()
	succession()
	print("DUEL_RULES caps=600/900/1200 nations=9 checks=",checks," failures=",failures)
	quit(1 if failures else 0)
