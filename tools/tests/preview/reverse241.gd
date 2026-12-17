extends SceneTree
# Staged driving check. Use the public driver tick, record both paths in one view.
var g
var seats=[]
var paths=[PackedVector2Array(),PackedVector2Array()]
var start=[]
var t=0.
var folder=""
const RATE=30
const TINT=[Color("#88f6e3"),Color("#ffcc71")]
func _initialize():
	run.call_deferred()

func run():
	folder=OS.get_cmdline_user_args()[0]
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://qa241_picture.cfg"
	g.checkpoint_file="user://qa241_stage.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.detail=2
	g.apply_settings()
	g.hangar.enter("garage")
	g.hangar.filter_pick(2,0)
	g.hangar.name_field.text="试驾_01"
	g.hangar.act("solo")
	g.hide_ui=true
	g.blackout=0.
	g.focused=true
	g.radio_time=0.
	g.aim_camera(.06)
	seats=[g.hero,g.units[1]]
	for u in g.units:
		if not u in seats:
			u.model.visible=false
			u.position=g.field.pos(200.+u.code,300.)
	for i in 2:
		var u=seats[i]
		u.remote_driver=i==1
		u.configure(36)
		u.model.set_paint(2 if i else 1)
		u.restore_at(g.field.pos(-4.8 if i==0 else 4.8,509.),0.,g.field)
		start.append(u.position)
	g.camera.fov=39.
	var center=g.field.pos(0.,513.)
	g.camera.position=center+Vector3(0,36.7,6.4)
	g.camera.look_at(center)
	g.field.weather.position=center
	g.ui.draw.connect(legend)
	g.ui.queue_redraw()
	for i in 8:await RenderingServer.frame_post_draw
	for frame in 210:
		t=frame/float(RATE)
		for i in 2:
			var u=seats[i]
			var throttle=-1. if t>=.55 and t<5.14 else 0.
			var steer=(1. if i==0 else -1.) if t>=1.72 and t<4.18 else 0.
			u.tick(1./RATE,throttle,steer,t>=5.14,g)
			var pos=g.camera.unproject_position(u.position+Vector3.UP*.13)
			if paths[i].is_empty() or paths[i][-1].distance_to(pos)>3.:paths[i].append(pos)
		g.ui.queue_redraw()
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		var result=image.save_jpg(folder.path_join("frame_%04d.jpg"%frame),.96)
		if result!=OK:push_error("frame write failed")
		if frame%60==0:print("render ",frame)
	for i in 2:
		var delta=seats[i].position-start[i]
		print("Seat ",i," delta ",delta)
		if delta.x*(1. if i==1 else -1.)<=0. or delta.z<=0.:push_error("path")
	g.shutdown()

func legend():
	var u=g.ui
	var f=g.hangar.face_b
	var w=u.W
	var h=u.H
	u.panel(0,0,w,74,Color("#071217",.96))
	u.panel(0,h-93,w,93,Color("#071217",.96))
	u.text_at("白色走廊",34,47,26,u.PAPER,f)
	u.text_at("2.4.1    /    虎王",180,46,21,u.GOLD,f)
	u.text_at("倒车转向对照",w*.5,48,27,u.PAPER,f,1)
	u.text_at("俯视    ·    初始车头朝上",w-35,46,19,u.DULL,f,2)
	u.line(w*.5,76,w*.5,h-94,Color(u.DEEP,.21),1.)
	for i in 2:
		var x=w*(.25 if i==0 else .75)
		var y=h-46
		var accent=TINT[i]
		var p=paths[i]
		if p.size()>2:
			var end=p.size()-1
			while end>1 and p[end].distance_to(p[-1])<94.:end-=1
			if end>1:
				var path=p.slice(0,end+1)
				u.draw_polyline(path,Color(u.DEEP,.81),8.,true)
				u.draw_polyline(path,accent,3.6,true)
				u.draw_circle(path[0],7.,u.DEEP,true,-1.,true)
				u.draw_circle(path[0],4.,accent,true,-1.,true)
		for j in 2:
			var lit=(t>=.55 and t<5.14) if j==0 else (t>=1.72 and t<4.18)
			var bx=x-165+j*61
			u.panel(bx,y-24,50,48,accent if lit else Color("#293941"))
			u.text_at("S" if j==0 else ("A" if i==0 else "D"),bx+25,y+10,30,u.DEEP if lit else u.PAPER,u.mono,1)
		u.text_at("向左后退" if i==0 else "向右后退",x-28,y+9,23,accent,f)
		u.text_at("%.1f km/h"%absf(seats[i].speed*3.6),x+210,y+8,22,u.PAPER,u.mono,2)
	u.panel(0,h-4,w*(t/7.),4,u.GOLD)
