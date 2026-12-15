extends SceneTree
const F=preload("res://fleet.gd")
func _initialize():
	var samples=0
	for i in 7:
		var seen={}
		for b in 3:
			for n in 300:
				var ids=F.roster(i,b,n)
				for id in ids:seen[id]=true
				assert(F.spent(ids)<=F.FUNDS[b] and F.FUNDS[b]-F.spent(ids)<100)
				assert(ids.size()>=2 and ids.size()<=12)
				assert(ids==F.roster(i,b,n))
				for first in F.GROUPS[i]:
					var special=F.roster(i,b,n,first)
					assert(special.front()==first and F.spent(special)<=F.FUNDS[b])
					assert(special.all(func(id):return id in F.GROUPS[i]))
					samples+=1
		print("Pool ",F.SIDES[i]," ",seen.keys())
		assert(seen.size()==F.GROUPS[i].size())
	print("PASS all 19 models reachable, 6300 random, ",samples," reserved")
	quit()
