extends SceneTree
var g
var h
var n
var directory=""
var errors=0
func _initialize():
	run.call_deferred()
func check(ok,label):
	if not ok:
		printerr("FAIL ",label)
		errors+=1
func snap(key):
	g.ui.queue_redraw()
	if directory=="":return
	for i in range(4):await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	check(img.save_webp(directory.path_join(key+".webp"),true,.95)==OK,key)
func press(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	g._input(e)
	e.pressed=false
	g._input(e)
func run():
	var args=OS.get_cmdline_user_args()
	if args.size()>=2:directory=args[0]
	g=load("res://main.tscn").instantiate()
	g.settings_file="user://test_details.cfg"
	g.checkpoint_file="user://test_details_checkpoint.cfg"
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.detail=2
	g.apply_settings()
	h=g.hangar
	n=g.net
	h.enter("garage")
	h.filter_pick(2,0)
	h.update(.01)
	h.name_field.text="松林_07"
	await snap("card")
	check(not h.expanded,"garage defaults closed")
	if directory!="":
		click(h.hot["specs"].get_center())
		await snap("specs")
		check(h.expanded,"details via click")
		click(h.hot["close_specs"].get_center())
		check(not h.expanded,"closing details")
		h.filter_pick(3,0)
		h.update(.01)
		h.act("specs")
		await snap("estimated")
		press(KEY_ESCAPE)
		check(not h.expanded and g.mode=="garage","escape folds details")
		h.filter_pick(2,0)
		h.update(.01)
	h.act("solo")
	g.blackout=0.
	g.focused=true
	g.radio_time=0.
	g.motion_intensity=0.
	g.aim_camera(.05)
	check(g.scouting.patches.size()>120,"bush generation")
	print("Bushes ",g.scouting.patches.size())
	var u=g.hero
	var v=g.units[4]
	var c=u.condition
	for j in g.FleetData.NAME.size():
		var d=g.FleetData.sheet(j)
		check(d.aim>0. and d.spread>0. and d.scout>0 and d.ap.min()>0 and d.he.min()>0,"sheet "+str(j))
		check(d.armor.min()>0. and d.tower.min()>0.,"six "+str(j))
		for region in 2:
			for face in [0,1,2,3]:
				var hit=[u.position,Vector3.BACK,region,face]
				var fake={"profile":j,"sheet":d,"fixed":j in g.FleetData.FIXED}
				var a=g.Contact.contest(u,fake,hit,Vector3.FORWARD,0)
				var b=g.Contact.contest(u,fake,hit,Vector3.RIGHT,0)
				var ref=d.tower if region==1 else d.armor
				check(a.armor==ref[[0,1,1,2][face]] and b.chance<=a.chance and abs(b.angle-90.)<.01,"sector")
	var seats=[Vector2.ZERO,Vector2(-147,433),Vector2(105,378),Vector2(196,269),Vector2.ZERO,Vector2(111,272),Vector2(-190,294),Vector2(215,179)]
	for k in range(1,8):
		g.units[k].position=g.field.pos(seats[k].x,seats[k].y)
		g.units[k].ground(g.field,.05,true)
	u.position=g.field.pos(0.,510.)
	u.yaw=0.
	u.ground(g.field,.05,true)
	v.configure(36)
	v.hp=v.max_hp-387.
	v.position=g.field.pos(0.,461.)
	v.yaw=PI-.32
	v.ground(g.field,.05,true)
	v.model.turret.rotation.y=.19
	g.aim_yaw=0.
	g.aim_el=-.07
	g.scouting.refresh(g,0.,true)
	g.aim_camera(.1)
	await snap("field")
	check(v.observed and v.spot_left==10. and g.ui.mini_contact(v),"initial light")
	press(KEY_EQUAL)
	check(g.ui.mini_zoom==2,"local zoom")
	await snap("local")
	# Simulate a break in team vision using the same blocking volume as smoke.
	g.clouds.append({"pos":v.position+Vector3.UP*1.5,"t":20.})
	g.scouting.refresh(g,0.,true)
	check(not v.observed and v.revealed,"lost direct vision")
	g.scouting.refresh(g,6.,true)
	g.aim_camera(.016)
	check(v.spotted==4. and v.model.visible and g.ui.mini_contact(v),"marker during hold")
	await snap("held")
	g.scouting.refresh(g,3.95,true)
	check(v.revealed and v.spotted>0.,"still lit before timeout")
	g.scouting.refresh(g,.06,true)
	g.aim_camera(.016)
	check(v.spotted==0. and not v.revealed and not v.model.visible and not g.ui.mini_contact(v),"marker expired")
	await snap("gone")
	g.clouds.clear()
	g.scouting.refresh(g,0.,true)
	check(v.observed and v.spot_left==10.,"reacquired")
	g.clouds.append({"pos":v.position+Vector3.UP*1.5,"t":20.})
	g.scouting.refresh(g,8.,true)
	g.clouds.clear()
	g.scouting.refresh(g,.05,true)
	check(v.observed and v.spot_left==10.,"reacquire before expiry")
	g.aim_camera(.1)
	press(KEY_MINUS)
	check(g.ui.mini_zoom==1,"whole level")
	right()
	check(g.zoom==1,"zoom 3")
	look(v,2.38)
	await snap("optic3")
	check(not g.prediction.is_empty() and g.prediction.region==1 and g.prediction.armor==245,"turret front")
	right()
	check(g.zoom==2,"zoom 7")
	look(v,2.38)
	await snap("small")
	check(v.model.scope_strength==u.sheet.ap[0] and g.units[1].model.scope_strength<0,"paint limited to opponents")
	v.revealed=false
	g.shade_contacts()
	check(v.model.scope_strength<0,"no unspotted paint")
	v.revealed=true
	g.shade_contacts()
	check(not g.sight_info,"sight starts folded")
	var initial_ammo=g.ammo
	var alt=InputEventKey.new()
	alt.keycode=KEY_ALT
	alt.pressed=true
	g._input(alt)
	click(g.ui.sight_rectangle().get_center())
	alt.pressed=false
	g._input(alt)
	check(not g.sight_cursor and g.sight_info and not g.firing and g.ammo==initial_ammo,"click for details")
	await snap("optic7")
	var q=g.prediction
	v.yaw=PI-.88
	v.ground(g.field,.05,true)
	v.model.turret.rotation.y=.66
	v.position.z=448.
	v.ground(g.field,.05,true)
	look(v,1.38)
	await snap("armor")
	press(KEY_B)
	g.feedback_time=0.
	look(v,1.38)
	await snap("armorHE")
	press(KEY_B)
	g.feedback_time=0.
	v.configure(29)
	v.model.turret.rotation.y=.43
	look(v,1.81)
	await snap("armorWZ")
	v.configure(43)
	v.model.turret.rotation.y=.38
	look(v,1.88)
	await snap("armorRhm")
	v.configure(36)
	v.hp=v.max_hp-387.
	v.position=g.field.pos(0.,461.)
	v.yaw=PI-.32
	v.ground(g.field,.05,true)
	v.model.turret.rotation.y=PI*.5+.32
	look(v,2.38)
	check(not g.prediction.is_empty() and g.prediction.region==1 and g.prediction.armor==120,"turret side")
	await snap("turn")
	v.model.turret.rotation.y=PI+.32
	look(v,2.38)
	check(not g.prediction.is_empty() and g.prediction.region==1 and g.prediction.armor==80,"turret rear")
	v.model.turret.rotation.y=.19
	look(v,1.29)
	check(not g.prediction.is_empty() and g.prediction.region==0 and g.prediction.armor==160,"hull front")
	await snap("chassis")
	press(KEY_I)
	check(not g.sight_info,"fold sight")
	press(KEY_B)
	look(v,1.29)
	check(g.round_kind==1 and not g.prediction.is_empty() and g.prediction.chance<q.chance,"HE has separate odds")
	check(v.model.scope_strength==u.sheet.he[0],"repaint HE")
	g.feedback_time=0.
	await snap("shellHE")
	press(KEY_B)
	g.feedback_time=0.
	right()
	check(g.zoom==0 and v.model.scope_strength<0,"zoom back")
	g.aim_el=-.094
	g.aim_camera(.15)
	press(KEY_E)
	check(g.tray,"inventory")
	await snap("kit")
	click(g.ui.slot_rect(1).get_center())
	check(g.round_kind==1 and not g.tray and not g.firing and g.pressed_for<=0.,"click HE")
	press(KEY_B)
	check(g.round_kind==0,"hotkey")
	g.feedback_time=0.
	u.focus=0.
	u.speed=0.
	u.turn=0.
	u.bloom=0.
	var prior=u.aim_spread()
	for i in 160:u.aim(u.model.gun.global_position-u.model.gun.global_basis.z*60.,.025)
	check(u.focus>.999 and u.aim_spread()<prior and absf(u.aim_spread()*100.-u.sheet.spread)<.0001,"aim")
	u.kick()
	check(u.focus==0.,"focus reset")
	var bush=g.scouting.patches[0]
	u.position=bush
	u.ground(g.field,.1,true)
	g.aim_yaw=0.
	g.aim_el=-.097
	g.scouting.refresh(g,0.,true)
	check(u.concealed,"inside shrub")
	g.aim_camera(.15)
	await snap("grass")
	v.position=u.position+Vector3.RIGHT*(u.scout_range*.74)
	v.concealed=false
	check(g.scouting.in_range(u,v),"sight")
	v.concealed=true
	check(not g.scouting.in_range(u,v),"concealment")
	v.concealed=false
	var old=u.hp
	u.part_hit(2,15.)
	check(u.wear[2]>0 and u.grip_scale()>0. and u.grip_scale()<1.,"pending track")
	u.part_hit(2,150.)
	u.part_hit(1,50.)
	check(u.grip_scale()==0. and u.slew_scale()<1.,"immobile")
	for i in 6:c.afflict(g,u,v,false,i)
	check(c.mask()==31 and u.cycle_scale()>1. and u.aim_seconds()>u.sheet.aim and u.effective_scout()<u.sheet.scout,"crew")
	check(not g.scouting.in_range(u,v),"commander")
	c.advance(g,u,2.02)
	check(u.hp<old and c.fire>0.,"fire")
	c.afflict(g,u,v,false,5)
	check(g.hot_units.has(u) and u.danger_left>0.,"rack warning")
	g.scouting.refresh(g,0.,true)
	g.aim_camera(.05)
	if directory!="":
		for j in 12:
			g.fx.warning(u.position+Vector3.UP*1.76+Vector3.BACK*1.42)
			await RenderingServer.frame_post_draw
	await snap("damage")
	press(KEY_E)
	await snap("kitsNeeded")
	click(g.ui.slot_rect(4).get_center())
	press(KEY_X)
	press(KEY_Z)
	check(c.mask()==0 and c.fire<=0. and u.wear.max()==0 and u.danger_left==0. and not g.hot_units.has(u),"three tools")
	check(c.timers==[40.,45.,55.],"independent")
	c.afflict(g,u,v,false,2)
	press(KEY_Z)
	check(c.injured_at(2) and c.timers[0]==40.,"reuse denied")
	c.advance(g,u,4.2)
	g.feedback_time=0.
	await snap("cooldown")
	press(KEY_E)
	await snap("kitDelay")
	press(KEY_ESCAPE)
	c.advance(g,u,36.)
	press(KEY_Z)
	check(c.injured==0 and c.timers[1]>0 and c.timers[2]>0,"available again")
	c.advance(g,u,60.)
	press(KEY_X)
	check(c.timers[1]==0.,"no empty use")
	v.condition.afflict(g,v,u,true,5)
	v.condition.afflict(g,v,u,true,5)
	v.auto_save=false
	g.advance_alarms(5.6,false)
	check(not v.alive,"detonation")
	print("SYSTEMS failures=",errors)
	g.shutdown()

func click(p):
	var e=InputEventMouseButton.new()
	e.pressed=true
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=p
	g._input(e)
	e.pressed=false
	g._input(e)

func right():
	var e=InputEventMouseButton.new()
	e.pressed=true
	e.button_index=MOUSE_BUTTON_RIGHT
	g._input(e)

func look(v,h1):
	var dest=v.position+Vector3.UP*h1
	for i in 3:
		var dir=(dest-g.camera_origin()).normalized()
		g.aim_yaw=atan2(-dir.x,-dir.z)
		g.aim_el=asin(dir.y)
	g.scouting.refresh(g,0.,true)
	for step in 50:g.aim_camera(.07)
	print("zoom ",g.zoom," ",g.prediction," at ",g.reticle)
