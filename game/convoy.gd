extends RefCounted
## Sea control and ship-to-tank support on the straits.
## Warships hold a lane once they are alone in it. Its owner's tanks cross under
## escort, its batteries reload sooner and its ships serve a wider beach.
## Any friendly ship can patch and rearm a halted tank near the shore. A ship
## carries a few loads and restocks at its anchorage, and it never repairs as
## well as a relay does, so relays keep their value.
const Fleet=preload("res://fleet.gd")
const REACH:=165.      # radius of a lane
const TAKE:=11.        # seconds for one ship to take a neutral lane
const TENDER:=90.
const TENDER_WIDE:=140.
const STORES:=3
const SERVE:=6.5       # seconds per load
const PATCH:=.13
const CAP:=.70         # a ship cannot repair beyond this share of the hull
const RESTOCK:=7.
const BATTERY:=.12     # reload saved per lane held
const LANE:=4          # jobs 4 to 6 of a warship are lanes
const SHIP:=5          # dock code of a ship alongside
var g
var lanes:Array
var names:Array
var hold:Array[float]=[0.,0.,0.]
var owner:Array[int]=[0,0,0]
var held:Array[bool]=[false,false,false]   # both sides present
var active:=false
var stores:={}
# Ships that a damaged crew is heading for, and until when they should wait.
var expected:={}
# Loads handed over by either side, for the battle statistics.
var served:=[0,0]
var _restock:={}
var _sent:=""
var _brief_at:=0.

func _init(game):
	g=game
	lanes=g.field.LANES
	names=g.field.LANE_NAMES

func side_of(u)->int:return -1 if u.enemy else 1

func lane_at(p:Vector3)->int:
	for i in lanes.size():
		if Vector2(p.x,p.z).distance_squared_to(lanes[i])<REACH*REACH:return i
	return -1

func controls(u)->bool:
	var i:=lane_at(u.position)
	return i>=0 and owner[i]==side_of(u)

func count(side:int)->int:return owner.count(side)

func battery(foe:bool)->float:return 1.-BATTERY*count(-1 if foe else 1)

func load_of(ship)->int:return stores.get(ship,STORES)

func relaunch(ship):
	stores.erase(ship)
	_restock.erase(ship)

func range_of(ship)->float:return TENDER_WIDE if controls(ship) else TENDER

# The closest friendly ship that can serve this tank now, or null.
func tender(u):
	var best=null
	var closest:=INF
	for v in g.units:
		if not v.naval or not v.alive or v.enemy!=u.enemy or load_of(v)<=0:continue
		if absf(v.speed)>5. or v.stagger>0.:continue
		var gap:float=v.position.distance_to(u.position)
		if gap<=range_of(v) and gap<closest:
			closest=gap
			best=v
	return best

func ready(u)->bool:
	return not u.naval and u.alive and u.stagger<=0. and u.danger_left<=0. and absf(u.speed)<1.5 and tender(u)!=null

func patch(u)->float:return clampf(CAP-u.hp/u.max_hp,0.,PATCH)

func spend(u):
	var ship=tender(u)
	if ship==null:return
	stores[ship]=load_of(ship)-1
	served[int(u.enemy)]+=1

# A damaged tank under orders of its own heads for a ship within this distance.
func refuge(u,limit:float):
	if u.hp>=u.max_hp*(CAP-.05):return null
	var best=null
	for v in g.units:
		if not v.naval or not v.alive or v.enemy!=u.enemy or load_of(v)<=0 or v.hp<v.max_hp*.3:continue
		var gap:float=v.position.distance_to(u.position)
		if gap<limit:
			limit=gap
			best=v
	return best

func advance(dt:float):
	if g.net.state=="battle" and not g.net.hosting:return
	var weight:=[[0,0,0],[0,0,0]]
	active=false
	for u in g.units:
		if not u.naval:continue
		active=true
		if not u.alive:continue
		var i:=lane_at(u.position)
		if i>=0:weight[int(u.enemy)][i]+=2 if u.profile in Fleet.HEAVY_SHIPS else 1
		if load_of(u)<STORES and g.sea.dock(u)==4:
			_restock[u]=_restock.get(u,0.)+dt
			if _restock[u]>=RESTOCK:
				_restock[u]=0.
				stores[u]=load_of(u)+1
				if u==g.hero:g.event("补给物资  %d / %d"%[stores[u],STORES],1)
	for i in lanes.size():
		var us:int=weight[0][i]
		var foes:int=weight[1][i]
		held[i]=us>0 and foes>0
		if held[i] or us+foes==0:continue
		var lead:=signi(us-foes)
		hold[i]=move_toward(hold[i],lead,dt*(1.+.3*(us+foes-1))/TAKE)
		var before:int=owner[i]
		if hold[i]*before<=0.:owner[i]=0
		if absf(hold[i])>=1.:owner[i]=lead
		if owner[i]!=before:_announce(i,before)

func _announce(i:int,before:int):
	if owner[i]==1:g.event(names[i]+"   已取得制海权",1)
	elif before==1:g.event(names[i]+"   失去制海权",2)
	elif owner[i]==-1:g.event(names[i]+"   敌方取得制海权",2)

# ------------------------------------------------------------------ rooms
func brief():
	if g.time<_brief_at:return
	_brief_at=g.time+.5
	var cargo:=[]
	for u in g.units:
		if u.naval:cargo.append([u.code,load_of(u)])
	var data:=["sea",hold.map(func(v):return snappedf(v,.02)),owner.duplicate(),held.map(func(v):return int(v)),cargo]
	var text:=JSON.stringify(data)
	if text==_sent and fmod(g.time,3.)>.5:return
	_sent=text
	for p in g.net.players:
		if p.id!=1 and p.online and g.net._loaded.has(p.id):g.net.send(p.id,data)

func receive(d:Array):
	if d.size()!=5:return
	for i in [1,2,3]:
		if not d[i] is Array or d[i].size()!=3 or not d[i].all(func(v):return v is float):return
	if not d[4] is Array:return
	active=not d[4].is_empty()
	var s:=-1 if g.net.match_room.red else 1
	for i in 3:
		var before:int=owner[i]
		hold[i]=clampf(d[1][i],-1.,1.)*s
		owner[i]=clampi(int(d[2][i]),-1,1)*s
		held[i]=d[3][i]>0.
		if owner[i]!=before:_announce(i,before)
	for row in d[4]:
		if not row is Array or row.size()!=2:continue
		for u in g.units:
			if u.code==int(row[0]):stores[u]=clampi(int(row[1]),0,STORES)
