extends SceneTree
## Compare two projects by running this same script with --headless --fixed-fps 60.
## Time CanvasItem command preparation inside _draw. No display or GPU measurements.
class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _input(_e):pass
	func _process(_dt):pass

class Probe extends "res://instruments.gd":
	var sample=""
	var times=PackedInt64Array()
	var frames=0
	var audit=false
	var labels=[]
	var boxes=[]
	var site_labels=[]
	var site_boxes=[]
	var site_draws=0
	var scope_draws=0
	func site_underlay():
		return "map_face" in self and get("target_canvas")==get("map_face")
	func text_at(s,x,y,fs=20,color=PAPER,font=REG,align=0,outline=0):
		if audit:
			var log=site_labels if site_underlay() else labels
			log.append([s,x,y,fs,color,align,outline])
		super.text_at(s,x,y,fs,color,font,align,outline)
	func panel(x,y,w,h,col):
		if audit:
			var log=site_boxes if site_underlay() else boxes
			log.append([x,y,w,h,col])
		super.panel(x,y,w,h,col)
	func _draw():
		var started=Time.get_ticks_usec()
		super._draw()
		if sample!="":times.append(Time.get_ticks_usec()-started)
		frames+=1

var g
var ui
var failures=0
const WARM=35
const COUNT=420

func _initialize():
	if DisplayServer.get_name()!="headless":
		push_error("CPU microbenchmark requires --headless")
		quit(1)
		return
	run.call_deferred()

func check(predicate,what):
	if predicate:return
	push_error(what)
	failures+=1

func bench(label):
	var frame=ui.frames
	var scopes=ui.scope_draws
	var sites=ui.site_draws
	ui.times.clear()
	for j in WARM+COUNT:
		if j==WARM:ui.sample=label
		if g.hard or not g.show_map:
			g.time=j*.016
			g.ops.remaining=300.-g.time
			g.aim_yaw=j*.006
			g.aim_range=50.+j%240
		ui.queue_redraw()
		await process_frame
	ui.sample=""
	check(ui.frames==frame+WARM+COUNT and ui.times.size()==COUNT,"draw count "+label)
	var t=ui.times
	t.sort()
	var total=0
	for v in t:total+=v
	print("HUD22 ",label," n=",t.size()," median_us=",t[COUNT/2]," p95_us=",t[floori(COUNT*.95)]," avg_us=",snappedf(float(total)/COUNT,.1))
	print("RETAIN22 ",label," scope=",ui.scope_draws-scopes," sites=",ui.site_draws-sites)
	check(ui.scope_draws-scopes<=1 and ui.site_draws-sites<=1,"redrawing static layers "+label)
	if "scope_face" in ui:
		check(ui.scope_face.visible==(label in ["scope","veteran"]),"scope visibility "+label)
	if "map_face" in ui:
		check(ui.map_face.visible==g.show_map,"map visibility "+label)
		if g.show_map:ui.map_face.queue_redraw()
	ui.labels.clear()
	ui.boxes.clear()
	ui.site_labels.clear()
	ui.site_boxes.clear()
	ui.audit=true
	ui.queue_redraw()
	await process_frame
	var labels=ui.site_labels+ui.labels
	var boxes=ui.site_boxes+ui.boxes
	print("CHECK22 ",label," labels=",labels.size()," boxes=",boxes.size()," hash=",hash([labels,boxes]))
	ui.audit=false

func transitions():
	var start=ui.site_draws
	for i in 12:
		g.ops.selected=(g.ops.selected+1)%4
		ui.queue_redraw()
		await process_frame
	if "map_face" in ui:check(ui.site_draws==start+12,"map selection redraw in same frame")
	start=ui.site_draws
	g.ops.owner[0]=1
	g.ops.owned[0]=true
	ui.queue_redraw()
	await process_frame
	if "map_face" in ui:check(ui.site_draws==start+1,"ownership invalidation")
	start=ui.site_draws
	for i in 12:
		g.ops.score[1]=i
		g.ops.control[0]=i*.5
		ui.queue_redraw()
		await process_frame
	check(ui.site_draws==start,"live score invalidated terrain")
	ui.size=Vector2(1792,900)
	ui.queue_redraw()
	await process_frame
	if "map_face" in ui:check(ui.site_draws==start+1 and ui.origin==Vector2(668,450),"map resized")
	g.show_map=false
	ui.queue_redraw()
	await process_frame
	start=ui.scope_draws
	ui.size=Vector2(1600,900)
	ui.queue_redraw()
	await process_frame
	if "scope_face" in ui:check(ui.scope_draws==start+1,"scope resized")
	for i in 100:
		g.hide_ui=(i%4==1)
		g.show_map=(i%4==2)
		g.zoom=0 if i%4==3 else 1
		ui.queue_redraw()
		await process_frame
		if "scope_face" in ui:check(ui.scope_face.visible==(i%4==0),"toggle scope")
		if "map_face" in ui:check(ui.map_face.visible==g.show_map,"toggle map")
	g.zoom=1
	g.hero.alive=false
	ui.queue_redraw()
	await process_frame
	if "scope_face" in ui:check(not ui.scope_face.visible,"scope hidden on death")
	g.hero.alive=true
	print("CHECK22 transitions complete")

func run():
	seed(220506)
	g=Fixture.new()
	root.add_child(g)
	g.checking=true
	g.set_process(false)
	g.set_process_input(false)
	Engine.max_fps=0
	var layer=g.ui.get_parent()
	g.ui.queue_free()
	ui=Probe.new()
	ui.game=g
	g.ui=ui
	layer.add_child(ui)
	if "map_face" in ui:ui.map_face.draw.connect(func():ui.site_draws+=1)
	if "scope_face" in ui:ui.scope_face.draw.connect(func():ui.scope_draws+=1)
	ui.size=Vector2(1600,900)
	g.skirmish=true
	g.large=true
	g.own_side=1
	g.enemy_side=2
	g.manual_enabled=true
	g.manual_unlimited=true
	g.manual_own.resize(12)
	g.manual_enemy.resize(12)
	g.manual_own.fill(2)
	g.manual_enemy.fill(4)
	g.mission=0
	g.arena=0
	g.mode="play"
	g.prepare()
	g.radio_time=0.
	g.hero.wear=[1,2,3,0]
	g.aim_camera(.1)
	for u in g.units:
		if u.enemy:
			u.spotted=1.
			u.last_seen=u.position
	check(g.units.size()==24,"24 vehicles")
	for j in 5:await process_frame
	var nodes=get_node_count()
	await bench("driver")
	g.zoom=1
	await bench("scope")
	g.zoom=2
	g.hard=true
	await bench("veteran")
	g.show_map=true
	await bench("map_live")
	g.hard=false
	await bench("map_paused")
	await transitions()
	check(get_node_count()==nodes,"unbounded HUD nodes")
	print("CHECK22 nodes_start=",nodes," end=",get_node_count()," errors=",failures)
	if failures>0:quit(1)
	else:g.shutdown()
