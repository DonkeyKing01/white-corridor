extends SceneTree
const F=preload("res://fleet.gd")
const EXPECTED=[[0,1,16],[2,3,6,17,19],[4,5,15,21],[7,8,18],[9,12,20],[10,13],[11,14],[22,23,24],[25,26,27],[32,33],[34,35]]
var errors:=0
func check(ok:bool,detail:String):
	if ok:return
	errors+=1
	if errors<10:push_error(detail)

func _initialize():
	var samples:=0
	var draws:=0
	var all_seen={}
	check(F.NAME.size()==F.TOTAL and F.SIDES.size()==EXPECTED.size(),"Fleet or nation count")
	for i in EXPECTED.size():
		var pool=F.pool(i)
		var expected=EXPECTED[i]
		check(pool==F.GROUPS[i] and pool.size()==expected.size(),"Pool size "+F.SIDES[i])
		for model in expected:check(pool.count(model)==1,"%s missing or duplicate model %d"%[F.SIDES[i],model])
		var seen={}
		for b in F.FUNDS.size():
			for n in 300:
				var ids=F.roster(i,b,n)
				for id in ids:
					seen[id]=true
					all_seen[id]=true
					check(id in expected,"Foreign vehicle from draft")
				var unused=F.FUNDS[b]-F.spent(ids)
				check(unused>=0 and unused<100,"Unexpected budget remainder")
				check(ids.size()>=2 and ids.size()<=12,"Invalid team size")
				check(ids==F.roster(i,b,n),"Same seed produced different roster")
				draws+=1
				for first in expected:
					var special=F.roster(i,b,n,first)
					check(not special.is_empty() and special.front()==first and F.spent(special)<=F.FUNDS[b],"Reservation or budget")
					check(special.size()<=F.MAX_TEAM and special.all(func(id):return id in expected),"Reserved team crossed nation")
					samples+=1
		print("Pool ",F.SIDES[i]," ",seen.keys())
		check(seen.size()==expected.size(),"Unreachable profiles in "+F.SIDES[i])
	# Warships join their nations on the straits map only.
	for side in [7,8]:
		for n in 300:
			for id in F.roster(side,2,n,-1,F.SEA):all_seen[id]=true
	check(all_seen.size()==F.TOTAL,"Unreachable models")
	print("ROSTER21 reachable=",all_seen.size()," random=",draws," reserved=",samples," errors=",errors)
	quit(1 if errors else 0)
