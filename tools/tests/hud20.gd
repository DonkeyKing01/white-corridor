extends SceneTree
# Headless: --headless --path game --log-file "$PWD/checks/v24/hud/smoke.log" --script "$PWD/tools/tests/hud20.gd" --quit-after 420
# With an explicitly selected display adapter, keep the script and set --log-file
# "$PWD/checks/v24/hud/render.log" --windowed --resolution 1280x720 -- --stable-video.
# The graphical run also saves review frames without touching the player's profile.
var output="res://../checks/v24/hud"
const Fleet=preload("res://fleet.gd")

class Fixture extends "res://main.gd":
	func load_settings():pass
	func save_settings():pass
	func load_checkpoint():pass
	func write_checkpoint():pass
	func begin():
		prepare()
		aim_camera(.2)
		mode="play"
		cursor=0

class Probe extends "res://instruments.gd":
	var captions=[]
	var bars=[]
	var frame=0
	var progress=[]
	func _draw():
		frame+=1
		captions.clear()
		bars.clear()
		progress.clear()
		super._draw()
	func text_at(s,x,y,fs=20,color=PAPER,font=REG,align=0,outline=0):
		var span=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		var start=x-align*.5*span
		captions.append([s,start,y,start+span])
		super.text_at(s,x,y,fs,color,font,align,outline)
	func panel(x,y,w,h,col):
		if h==7:bars.append([x,y,w,col])
		if h==4 and y==H-181 and x==C.x-239:progress.append(w)
		super.panel(x,y,w,h,col)
	func shown(s):
		return captions.any(func(a):return a[0]==s)

var g
var ui
var failed=false
var headless=DisplayServer.get_name()=="headless"
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):output=arg.trim_prefix("--frames=")
	run.call_deferred()

func check(condition,msg):
	if condition:return
	failed=true
	push_error("HUD24: "+str(msg))

func snap(label=""):
	var before=ui.frame
	if g.mode=="play" and g.hero.alive:g.aim_camera(.2)
	elif g.mode in ["menu","deploy","chapter","lineup"]:g.title_camera()
	ui.queue_redraw()
	for j in 3:await process_frame
	check(ui.frame>before,"redraw "+label)
	if g.mode!="play":check(ui.rects.size()==g.choices().size(),"menu controls "+label)
	if label=="":return
	print("HUD24 ",label," ",ui.size," ",ui.captions.size()," labels")
	if not headless:
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output.path_join(label+".png"))==OK,label)

func check_preview(id):
	check(ui.shown(Fleet.NAME[id]),"profile name "+Fleet.CODE[id])
	check(ui.captions.any(func(a):return a[0].contains(Fleet.NOTE[id])),"profile note "+Fleet.CODE[id])
	check(g.mode in ["deploy","chapter"],"preview outside a deployment page")
	var nation=g.enemy_side if g.preview_enemy else g.own_side
	check(id in Fleet.pool(nation,g.mode=="deploy") and ui.captions.any(func(a):return a[0].begins_with(Fleet.EXTENDED_SIDES[nation]+"  ·  ") and a[2]==73),"national preview "+Fleet.CODE[id])
	check(ui.shown("%d HP"%Fleet.HP[id]) and ui.shown("%d km/h"%Fleet.SPEED[id]),"preview HP and speed")
	check(ui.shown("单发参考") and ui.shown(str(roundi(Fleet.BASE_DAMAGE*Fleet.HIT[id]))),"reference points")
	check(ui.shown("游戏防护分") and ui.shown("侧面"),"profile guard labels")
	for face in [0,1,3]:
		check(ui.shown(str(roundi(100.*Fleet.GUARD[id]*g.Contact.SHIELD[face]))),"guard "+str(face))
	for a in ui.captions:
		if a[0].contains(Fleet.NOTE[id]):
			check(a[1]>=ui.W-ui.left-764 and a[3]<=ui.W-ui.left,"profile text bounds "+str(a))

func check_archive(side):
	check(g.mode=="history" and g.archive_side==side,"archive page "+str(side))
	var ids=Fleet.pool(side,true).slice(6*g.archive_page,6*g.archive_page+6)
	for id in Fleet.NAME.size():
		check(ui.shown(Fleet.NAME[id])==(id in ids),"archive roster "+Fleet.CODE[id])
	var last_y=0.
	for id in ids:
		var names=ui.captions.filter(func(a):return a[0]==Fleet.NAME[id])
		check(names.size()==1,"archive name "+Fleet.CODE[id])
		if names.size()!=1:continue
		var y=names[0][2]
		check(y>=last_y+21. and y<ui.H,"archive row height "+str(y))
		last_y=y
		var row=ui.captions.filter(func(a):return absf(a[2]-y)<=2.)
		var expected=[Fleet.NAME[id],"%.1f 吨"%Fleet.MASS[id],"%d 人"%Fleet.CREW[id],"%d km/h"%Fleet.SPEED[id],
			str(Fleet.HP[id]),str(Fleet.COST[id]),Fleet.NOTE[id]]
		check(row.map(func(a):return a[0])==expected,"archive stats "+Fleet.CODE[id])
		var edge=ui.left
		for a in row:
			check(a[1]>=edge and a[3]<=ui.W-ui.left+1.,"archive overlap or clipping "+str(a))
			edge=a[3]
	if side==1:
		check(ui.captions.any(func(a):return a[0].contains("试验") and a[0].contains("设想")),"prototype disclaimer")

func check_report():
	var row=ui.captions.filter(func(a):return a[2]==ui.C.y+109 and a[1]>ui.C.x+400.)
	check(row.size()==2 and row[0][3]+8.<row[1][1],"longest name and 3 digit damage "+str(row))

func check_campaign_report():
	var mission=g.briefing()
	for label in [mission.title,mission.goal,mission.route,g.ops.mission_line(),g.ops.stage_text(),g.ops.hint_line(),g.ops.challenge_line()]:
		check(not label.is_empty() and ui.shown(label),"campaign report "+label)
	check(ui.shown("当前行动" if g.mode=="pause" else "完成进度"),"campaign status")
	for a in ui.captions:
		if a[0] not in [mission.route,g.ops.mission_line(),g.ops.hint_line(),g.ops.challenge_line()]:continue
		check(a[3]<=ui.W-ui.left+1.,"campaign text bounds "+str(a))
		for b in ui.captions:
			if b[2]==a[2] and b[1]>a[1]:check(a[3]<b[1],"campaign overlap "+str(a))

func check_table():
	var u=g.hero
	check(ui.shown("HP %d/%d"%[ceili(u.hp),u.max_hp]),"whole vehicle points")
	check(ui.shown("战斗室" if u.fixed else "炮塔"),"assembly")
	var edge=341. if g.zoom else 460.
	if g.zoom:check(edge<ui.C.x-ui.optic_radius()-8.,"scope clearance")
	var previous={}
	for a in ui.captions:
		if a[2]<ui.H-258 or a[1]>edge:continue
		check(a[1]>=36 and a[3]<=edge and a[2]<ui.H,"table bounds "+str(a))
		if previous.has(a[2]):check(a[1]>previous[a[2]],"column overlap "+str(a))
		previous[a[2]]=a[3]
	for i in 4:
		var cap=u.part_cap(i)
		var points=u.part_hp[i]
		var stage=u.wear[i]
		var row=ui.bars.filter(func(b):return is_equal_approx(b[1],ui.H-171+i*27))
		check(ui.shown(ui.PART_STATE[stage]),"missing part stage "+str(stage))
		check(row.size()==(1 if points==0. else 2),"bar count "+str(row))
		if points>0. and row.size()==2:
			check(is_equal_approx(row[1][2],maxf(1.,70.*points/cap)),"bar fraction "+str(row))
			check(row[1][3]==ui.PART_TINT[stage],"stage color")
			check(ui.shown("%d/%d"%[ceili(points),cap]),"part points "+str(i))
		if stage==3:check(points==0. and ui.shown("0/%d"%cap),"failed part stays at zero "+str(i))
	check(not (u.wear[0]==3 and ui.shown("就绪")),"premature ready")
	if u.wear[0]==3:check(ui.shown("装填失效"),"failed loader")
	if (g.service>0. or g.abandon_time>0.) and u.danger_left<=0.:
		var seconds=g.ABANDON_SECONDS if g.abandon_time>0. else u.KIT_SECONDS
		var elapsed=maxf(g.service,g.abandon_time)
		check(ui.shown("%.1f s"%(seconds-elapsed)),"work seconds")
		check(ui.progress.size()==2 and is_equal_approx(ui.progress[1],478.*elapsed/seconds),"work bar length ")
	else:check(ui.progress.is_empty(),"no passive recovery")


func run():
	if not headless:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		DisplayServer.window_set_position(Vector2i(30000,30000))
	g=Fixture.new()
	root.add_child(g)
	g.checking=true
	g.set_process(false)
	g.set_process_input(false)
	g.grade.set_shader_parameter("blackout",0.)
	var canvas=g.ui.get_parent()
	g.ui.queue_free()
	ui=Probe.new()
	ui.game=g
	g.ui=ui
	canvas.add_child(ui)
	if headless:ui.size=Vector2(1600,900)
	else:ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await snap("home")
	check(g.choices()==["自由作战","战役模式","操作手册","战地档案","设置","退出"],"home options")
	for label in g.choices():check(ui.shown(label),"home label "+label)
	check(not ui.shown("经典行动") and not ui.shown("从检查点继续"),"legacy menu shortcut")
	for i in ui.rects.size():
		var box:Rect2=ui.rects[i]
		check(ui.hover(box.get_center())==i and box.has_area() and Rect2(Vector2.ZERO,ui.size).encloses(box),"home hit area "+str(i))
		for j in i:check(not box.intersects(ui.rects[j]),"overlap on home screen")
	g.choose(g.choices().find("操作手册"))
	await snap("manual")
	for s in ui.PART_STATE:check(ui.shown(s),s)
	for phrase in ["停车抢修 6 秒 / 弃车 3 秒","松键、移动或中弹","长按 X 3 秒弃车","仍需手动修理"]:
		check(ui.captions.any(func(a):return a[0].contains(phrase) and a[3]<ui.left+1072),"repair manual "+phrase)
	for page in ["自由作战","战役模式"]:
		check(ui.captions.any(func(a):return a[0].contains(page) and a[3]<=ui.W-ui.left+1.),"manual "+page)
	g.choose(g.choices().find("返回"))
	g.choose(g.choices().find("战地档案"))
	check(g.choices()==Fleet.EXTENDED_SIDES+["上一页","下一页","返回"],"national archives")
	for side in Fleet.EXTENDED_SIDES.size():
		g.choose(side)
		for page in ceili(Fleet.pool(side,true).size()/6.):
			if page>0:g.choose(g.choices().find("下一页"))
			await snap("archive-%d-%d"%[side,page])
			check_archive(side)
	g.choose(g.choices().find("返回"))
	for id in [Fleet.MAUS,Fleet.KV2]:
		g.tour_side=1 if id==Fleet.MAUS else 2
		g.tour_pick=id
		g.choose(g.choices().find("战役模式"))
		g.cursor=g.choices().find("我的座车")
		await snap("chapter-"+Fleet.CODE[id])
		check_preview(id)
		g.choose(g.choices().find("返回标题"))
	g.choose(g.choices().find("自由作战"))
	g.roster_seed=31288
	g.own_side=1
	g.enemy_side=4
	g.free_profile=Fleet.STUG
	g.cursor=4
	g.refresh_team()
	await snap("deploy")
	check_preview(Fleet.STUG)
	check(not g.friendly_fire and g.points_mode and ui.rects.size()==15 and g.choices()[11]=="友军伤害" and g.choices()[12]=="胜负规则","deployment defaults")
	for nation in Fleet.SIDES.size():
		var pool=Fleet.pool(nation)
		check(pool.has(Fleet.MAUS)==(nation==1) and pool.has(Fleet.MINI)==(nation==4) and pool.has(Fleet.KV2)==(nation==2),"national roster "+Fleet.SIDES[nation])
	check(ui.shown("失效需抢修包    /    停车长按 R 6 秒"),"repair hints")
	for i in ui.rects.size():
		var row=ui.rects[i]
		check(ui.hover(row.get_center())==i and row.end.y<ui.H,"deployment choice "+str(i))
		if i>0:check(not row.intersects(ui.rects[i-1]),"overlapping choices "+str(i))
	g.cursor=3
	g.refresh_team()
	await snap("opponent")
	check_preview(g.roster_enemy[0])
	check(ui.captions.any(func(a):return a[0].contains("扩展车库含战后") and a[3]<=ui.rects[3].end.x),"deployment hint width")
	g.cursor=11
	g.choose(11)
	check(g.friendly_fire,"friendly fire toggle")
	g.cursor=8
	g.choose(8)
	check(g.mode=="lineup","open manual lineup")
	g.lineup.teams[0].assign([Fleet.MAUS,2,3,6,17])
	g.lineup.teams[1].resize(Fleet.MAX_TEAM)
	g.lineup.teams[1].fill(Fleet.MINI)
	var apply=g.choices().find(["apply"])
	g.choose(apply)
	await snap("lineup-limit")
	check(g.mode=="lineup" and ui.shown(g.lineup.problem()),"editor budget")
	for i in 3-g.lineup.limit:g.choose(0)
	await snap("lineup")
	g.choose(apply)
	await snap("manual-team")
	check_preview(Fleet.MAUS)
	check(ui.shown("<   手动 / 不限   >") and ui.shown("<   鼠式   >"),"manual budget and seat")
	check(ui.shown("× 12") and ui.shown("九四式"),"full roster")
	check(ui.on_minus(Vector2(ui.rects[4].end.x-82,ui.rects[4].get_center().y)),"left selector")
	g.cursor=3
	g.refresh_team()
	await snap("type94")
	check_preview(Fleet.MINI)
	g.manual_unlimited=false
	await snap()
	check(ui.shown("编队超预算"),"overspend")
	g.choose(g.choices().find("重新抽签"))
	g.own_side=2
	g.free_profile=Fleet.KV2
	g.cursor=4
	g.refresh_team()
	await snap("kv2")
	check_preview(Fleet.KV2)
	g.own_side=1
	g.enemy_side=3
	g.roster_seed=31288
	g.free_profile=Fleet.STUG
	g.cursor=4
	g.refresh_team()
	g.choose(0)
	check(g.mode=="insertion","missing starting position selection")
	g.insertion.pick(g,3)
	g.choose(0)
	check(g.mode=="play","starting position confirmation")
	g.radio_time=0.
	g.aim_camera(.2)
	var u=g.hero
	await snap("ready")
	check_table()
	check(ui.shown("友军伤害开启"),"friendly fire banner")
	u.wear=[1,2,3,0]
	u.hp=u.max_hp*.59
	g.report={"grade":2,"zone":1,"type":7,"facing":4,"loss":147,"distance":415,"down":false,"effect":"炮塔转速 −30%"}
	g.report_timer=2.
	g.under_fire=2.
	g.event("部分贯穿   /   车体正面   −36",2)
	await snap("damage")
	check_table()
	check_report()
	g.hard=true
	g.feedback_mode=0
	g.change_zoom(1)
	await snap("veteran")
	check_table()
	check(ui.shown("友军伤害开启"),"veteran friendly fire banner")
	check(not ui.shown(g.report.effect),"veteran default")
	g.feedback_mode=1
	u.wear=[3,3,1,2]
	await snap("optic")
	check_table()
	check_report()
	check(ui.shown(g.report.effect),"detailed override")
	g.feedback_mode=0
	g.under_fire=0.
	g.supply=0
	g.feedback_time=0.
	g.report_timer=0.
	u.speed=0.
	u.turn=0.
	var original_hp=u.hp
	g.maintain(15.,true)
	await snap("failed-optic")
	check_table()
	check(g.service==0. and u.wear==[3,3,1,2] and ui.shown("抢修包用尽   6 补给"),"no kit, no recovery")
	check(not ui.captions.any(func(a):return a[0].contains("弃车")),"abandon requires a failed track")
	g.supply=1
	g.maintain(2.25,true)
	await snap("repair-optic")
	check_table()
	check(ui.shown("按住 R   抢修中"),"in scope repair")
	g.maintain(.02,false)
	g.change_zoom(0)
	await snap("failed")
	check_table()
	check(g.service==0. and u.wear==[3,3,1,2] and ui.shown("停车长按 R   抢修 6 s"),"release cancels repair")
	g.supply=0
	u.wear=[1,2,3,0]
	g.ops.supply_site=0
	g.ops.supply_time=2.
	await snap("supply")
	check(ui.captions.any(func(a):return a[0].contains("失效部件需长按 R 修理")),"failed part requires manual repair at depot")
	g.ops.supply_time=0.
	g.ops.supply_site=-1
	await snap("immobile")
	check_table()
	check(ui.captions.any(func(a):return a[0].contains("长按 X 3 秒弃车")),"abandon hint")
	g.abandon_step(u,0,true,1.8)
	await snap("abandon")
	check_table()
	check(ui.captions.any(func(a):return a[0].contains("松开 X 取消")),"abandon prompt")
	g.abandon_step(u,0,false,.01)
	check(g.abandon_time==0. and u.alive,"X release")
	g.abandon_step(u,0,true,.5)
	u.danger_left=2.
	await snap()
	check_table()
	check(ui.shown("殉爆警报") and not ui.captions.any(func(a):return a[0].contains("弃车")),"alarm takes priority")
	g.abandon_step(u,0,true,.1)
	check(g.abandon_time==0. and u.alive,"alarm interrupts X")
	u.danger_left=0.
	u.wear=[1,3,3,0]
	g.feedback_time=0.
	g.supply=1
	g.maintain(2.,true)
	g.under_fire=1.
	g.maintain(.01,true)
	await snap()
	check_table()
	check(g.service==0. and ui.shown("受击后等待   1.0 s"),"hit interrupts")
	g.under_fire=0.
	g.maintain(4.2,true)
	await snap("repair")
	check_table()
	check(ui.shown("按住 R   抢修中") and ui.shown("修理中"),"field kit in progress")
	g.maintain(1.8,true)
	check(u.wear==[0,0,0,0] and u.hp>original_hp and g.supply==0,"field kit completion")
	g.feedback_time=0.
	g.supply=1

	g.hide_ui=true
	await snap()
	check(ui.captions.is_empty() and ui.bars.is_empty(),"clean capture")
	g.hide_ui=false
	var original=u.profile
	for id in Fleet.NAME.size():
		u.configure(id)
		u.wear=[id%4,(id+1)%4,(id+2)%4,(id+3)%4]
		g.change_zoom(id%3)
		await snap("heavy" if id==7 else "")
		check_table()
	if headless:
		ui.set_anchors_preset(Control.PRESET_TOP_LEFT)
		g.change_zoom(2)
		for canvas_size in [Vector2(1600,1200),Vector2(1600,1000),Vector2(2100,900)]:
			ui.size=canvas_size
			await snap(str(canvas_size))
			check_table()
		ui.size=Vector2(1600,900)
	u.configure(original)
	g.change_zoom(0)
	g.eliminate(u,g.units.back(),false,false)
	g.hide_ui=true
	g.show_map=true
	await snap("respawn")
	check(ui.bars.is_empty() and ui.shown("选择复活点"),"respawn")
	g.hide_ui=false
	g.show_map=false
	g.finish_battle(false,"行动结束")
	await snap("result")
	check(ui.shown("0/%d HP"%u.max_hp),"debrief")
	g.tour_side=3
	g.tour_pick=7
	g.deployment(true)
	await snap("chapter")
	check_preview(7)
	check(ui.rects.size()==7 and not ui.shown("友军伤害"),"campaign isolation")
	var mission=g.briefing()
	for detail in [mission.route,mission.challenge]:
		check(ui.captions.any(func(a):return a[0].contains(detail) and a[3]<=ui.W-ui.left+1.),"chapter row "+detail)
	g.choose(0)
	g.show_map=true
	await snap("desert-map")
	check(g.arena_loaded==4 and not g.field.outcrops.is_empty(),"desert rock overlay")
	g.pause_game()
	await snap("campaign-pause")
	check_campaign_report()
	g.resume()
	g.finish_battle(false,"QA")
	g.ended=1.
	await snap("campaign-result")
	check_campaign_report()
	if failed:
		quit(1)
		return
	print("PASS HUD24 ",Fleet.NAME.size()," profiles, archives, field repair, abandonment, optical modes, respawn and debrief")
	g.shutdown()
