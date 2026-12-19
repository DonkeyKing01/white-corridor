extends "res://battle.gd"
const PAINTS=["原厂旧化","松林绿","砂岩黄","冬季白","三色迷彩"]
var cleared={}
var medals={}
var archive_side=0
var archive_page=0
var classic_map=0
var free_setup={}
var lineup=preload("res://lineup.gd").new()
var insertion=preload("res://insertion.gd").new()
var switcher=preload("res://switch_tank.gd").new()
var tour_side=2
var tour_pick=-1
var tour_paint=0
var menu_time=0.
const HUD=preload("res://instruments.gd")
var hangar=preload("res://hangar.gd").new()
var friends_ui=preload("res://friends_ui.gd").new()
var settings_file="user://field.cfg"
var ui
var grade=ShaderMaterial.new()
var cursor=0
var parent_page="menu"
var parent_cursor=0
var title_time=0.
var ended=0.
var sensitivity=1.
var volume=70
var crew_volume=80
var crew_captions=true
var detail=1
# Preserve the original indices in existing profiles.
const FRAME_LIMITS=[60,90,120,30,45]
const STABLE_LIMITS=[30,45,60]
var stable_video:=OS.get_cmdline_user_args().has("--stable-video")
var video_section: String="stable_video" if stable_video else "video"
var fps_options: Array=STABLE_LIMITS if stable_video else FRAME_LIMITS
var fps_index=2
var focused=true
func frame_pacing():
	if checking:return
	var cap=30
	if mode=="play":cap=fps_options[fps_index]
	elif not stable_video and mode in ["menu","deploy","chapter","lineup","garage"]:cap=60
	if not focused:cap=20
	if Engine.max_fps!=cap:Engine.max_fps=cap
var blackout=1.
var firing=false
var pressed_for=0.
var hide_ui=false
var hint=0.
var locked=false
var loaded=false
var music=true
var best=0.
var recent=0.
var frames=0
var camera_dist=9.35
var initial_clock=0.
var entering=false
var quiet=0.
var checking=OS.get_cmdline_user_args().has("--verify-assets")
var mission=0
const MISSIONS=["山谷会战","白色走廊","黄昏守备","维斯瓦河畔"]
var checkpoint={}
var checkpoint_file="user://checkpoint_11.cfg"

var frame_watch

func _exit_tree():
	net.close()
	if frame_watch:frame_watch.finish()

func _ready():
	net.setup(self)
	initial_clock=Time.get_ticks_msec()
	get_tree().auto_accept_quit=false
	Engine.max_fps=30 if stable_video else 120
	DisplayServer.window_set_min_size(Vector2i(960,540))
	build_world()
	if stable_video:get_viewport().size_changed.connect(_render_scale)
	var layer=CanvasLayer.new()
	add_child(layer)
	var tint=ColorRect.new()
	layer.add_child(tint)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	grade.shader=preload("res://grade.gdshader")
	tint.material=grade
	ui=HUD.new()
	ui.game=self
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not checking:
		load_settings()
		load_checkpoint()
	elif stable_video:
		detail=0
		fps_index=1
		apply_settings()
	open_menu()
	loaded=true
	print("White Corridor | world ready in ",Time.get_ticks_msec()-initial_clock," ms | ",field.tree_points.size()," trees near road | ",field.houses.size()," buildings")

	if checking:verify_assets.call_deferred()
	elif OS.has_feature("template") and DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-frame-log"):
		frame_watch=preload("res://frame_watch.gd").new()
		var renderer=RenderingServer.get_current_rendering_method()+" / "+RenderingServer.get_video_adapter_name()
		if not frame_watch.begin("user://",renderer):frame_watch=null

func verify_assets():
	set_process_input(false)
	hard=false
	for id in [0,2,1,3,3,3]:
		await get_tree().process_frame
		if id==3 and east:eastern_choice=3 if eastern_choice==4 else FleetData.STUG
		mission=id
		east=id==3
		large=id in [0,3]
		defense=id==2
		prepare(false)
		mode="play"
		aim_camera(.13)
		blackout=0.
		if large:
			print("Platoon | ",units.size()," vehicles | ",hero.Fleet.NAME[hero.profile])
			ops.issue(3)
		if east:
			fire_player()
			hero.wear=[1,2,2,1]
			start_alarm(hero,units[4],false)
			fx.cookoff(hero.position+hero.forward()*32.+Vector3.UP*1.6)
			sound.cookoff(32.,0.)
			var center=hero.position+hero.forward()*19.
			var mark=field.pos(center.x,center.z)
			flight.marks.stamp(mark,Vector3.UP,"dirt",field)
			fx.scenery(mark,Vector3.UP,Vector3.DOWN,"dirt")
			sound.scenery("dirt",19.,.24)
			if german():
				feedback_mode=2
				change_zoom(1)
			else:feedback_mode=1
			print("Presentation | sounds ",sound._samples.size()," | status ",hero.wear," | ",fired," shot")
		for j in 24:await get_tree().process_frame
		print("Scene loaded | ",MISSIONS[id]," | units ",units.size()," | houses ",field.houses.size())
		open_menu()
	for index in MAPS.size():
		skirmish=true
		campaign=index in [4,5,6]
		own_side=[3,1,3,6,3,4,0][index]
		enemy_side=[4,2,1,5,5,0,1][index]
		free_profile=[8,6,7,14,18,9,1][index]
		arena=index
		chapter=0
		paint=index%4+1
		rival_paint=4-index%4
		east=arena==1
		mission=3 if east else 0
		large=true
		prepare(false)
		mode="play"
		aim_camera(.1)
		blackout=0.
		fire_player()
		for j in 25:await get_tree().process_frame
		print("Arena loaded | ",MAPS[index]," | units ",units.size()," | hero ",hero.profile," | campaign ",campaign)
		open_menu()
	for i in FleetData.NAME.size():
		hero.configure(i)
		hero.model.set_paint(i%5)
		await get_tree().process_frame
	print("Verified profiles ",FleetData.NAME.size())
	shutdown()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_IN:focused=true
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:focused=false
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and loaded and mode=="play" and not checking:pause_game()
	if what==NOTIFICATION_WM_CLOSE_REQUEST and loaded:shutdown()

func shutdown():
	if not loaded:return
	loaded=false
	net.close()
	if frame_watch:frame_watch.finish()
	save_settings()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	for p in sound.get_children():
		if p is AudioStreamPlayer:p.stop()
	sound.queue_free()
	# Release shared resources while the graphics device is still available.
	# Godot may finalize dynamically loaded scripts after the rendering server.
	Unit.contact_cache.clear()
	preload("res://atelier.gd").cache.clear()
	preload("res://effects.gd")._grain=null
	preload("res://collapse.gd").shard=null
	preload("res://ground_marks.gd")._art.clear()
	preload("res://village.gd").masonry=null
	preload("res://climate.gd").art.clear()
	preload("res://climate.gd").noise_tex=null
	preload("res://climate_houses.gd")._library.clear()
	# The mixer drains in wall time. A slow frame or a fast fixed-step replay
	# may exhaust a simulation timer before the driver releases its voices.
	var finish=Time.get_ticks_msec()+240
	while Time.get_ticks_msec()<finish:
		await get_tree().process_frame
	get_tree().quit()

func load_settings():
	var config=ConfigFile.new()
	if stable_video:
		detail=0
		fps_index=1
	elif RenderingServer.get_video_adapter_type()==RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		detail=0
		fps_index=0
	var source=settings_file
	if source=="user://field.cfg" and not FileAccess.file_exists(source) and OS.get_user_data_dir().get_file()=="WhiteCorridor44_Preview":
		var parent=OS.get_user_data_dir().get_base_dir()
		source=parent.path_join("WhiteCorridor44_Beta/field.cfg")
		if not FileAccess.file_exists(source):source=parent.path_join("WhiteCorridor44/field.cfg")
	if config.load(source)==OK:
		sensitivity=clampf(config.get_value("controls","mouse",1.),.4,2.)
		volume=clampi(config.get_value("audio","master",70),0,100)
		crew_volume=clampi(config.get_value("audio","crew",80),0,100)
		crew_captions=bool(config.get_value("audio","captions",true))
		detail=clampi(config.get_value(video_section,"quality",detail),0,2)
		motion_intensity=clampf(config.get_value("video","motion",1.),0.,1.)
		fps_index=clampi(config.get_value(video_section,"fps_index",fps_index),0,fps_options.size()-1)
		tracer_mode=clampi(config.get_value("video","tracer_mode",0),0,2)
		feedback_mode=clampi(config.get_value("play","hit_feedback",0),0,2)
		hard=config.get_value("play","veteran",false)
		chosen=clampi(config.get_value("play","profile",0),0,1)
		eastern_choice=int(config.get_value("play","eastern_profile",4))
		if eastern_choice not in FleetData.EAST:eastern_choice=4
		var saved=config.get_value("play","chapters",{})
		if saved is Dictionary:cleared=saved
		var awards=config.get_value("play","medals",{})
		if awards is Dictionary:medals=awards
		tour_side=clampi(config.get_value("play","tour_side",2),0,6)
		var plan=config.get_value("play","free_setup",{})
		if plan is Dictionary:free_setup=plan
		records=config.get_value("play","records",{})
		if config.get_value(video_section,"fullscreen",false):DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	apply_settings()

func save_settings():
	if checking:return
	var previous=frame_watch.mark("settings") if frame_watch else ""
	_write_settings()
	if frame_watch:frame_watch.mark(previous)

func _write_settings():
	var c=ConfigFile.new()
	# Keep the other renderer's settings and any unknown keys through a save.
	if FileAccess.file_exists(settings_file) and c.load(settings_file)!=OK:
		push_warning("Settings could not be read, original file retained.")
		return
	c.set_value("controls","mouse",sensitivity)
	c.set_value("audio","master",volume)
	c.set_value("audio","crew",crew_volume)
	c.set_value("audio","captions",crew_captions)
	c.set_value(video_section,"quality",detail)
	c.set_value("video","motion",motion_intensity)
	c.set_value(video_section,"fps_index",fps_index)
	c.set_value("video","tracer_mode",tracer_mode)
	c.set_value("play","hit_feedback",feedback_mode)
	c.set_value(video_section,"fullscreen",fullscreen())
	c.set_value("play","veteran",hard)
	c.set_value("play","profile",chosen)
	c.set_value("play","eastern_profile",eastern_choice)
	c.set_value("play","records",records)
	c.set_value("play","chapters",cleared)
	c.set_value("play","medals",medals)
	c.set_value("play","tour_side",tour_side)
	c.set_value("play","free_setup",free_setup)
	c.save(settings_file)

func fullscreen():
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

var _shadow_size=2048

func apply_settings():
	sound.crew.configure(crew_volume,crew_captions)
	# Keep the original atlas on standard and high settings. Re-allocate only
	# when crossing the ECO/low boundary, never on camera or map changes.
	var size=1024 if stable_video and detail==0 else 2048
	if size!=_shadow_size and DisplayServer.get_name()!="headless":
		RenderingServer.directional_shadow_atlas_set_size(size,true)
		_shadow_size=size
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.0001,volume*.01)))
	field.env.ssao_enabled=detail>0 and RenderingServer.get_current_rendering_method()=="forward_plus"
	field.env.glow_enabled=detail>0
	field.sun.directional_shadow_max_distance=[60.,143.,206.][detail]
	# Preserve contact-hardening shadows on Fine. Standard keeps the
	# same atlas resolution and range at a fixed filtering cost.
	field.sun.light_angular_distance=.68 if detail==2 else 0.
	if detail==0:
		field.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	else:
		field.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if valley_loaded else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_render_scale()
	get_viewport().msaa_3d=Viewport.MSAA_4X if detail==2 and not stable_video else Viewport.MSAA_DISABLED
	field.weather.visible=detail>0

# Limit 3D fill cost on high DPI screens. The UI remains at window resolution.
func _render_scale():
	var viewport=get_viewport()
	var scale_3d:float=[.74,1.,1.][detail]
	if stable_video:
		var size:Vector2i=viewport.size
		var budget:float=[540.,648.,810.][detail]
		scale_3d=clampf(minf(budget/maxi(1,size.y),budget*16./9./maxi(1,size.x)),.25,1.)
	viewport.scaling_3d_scale=scale_3d

func prepare(title=false):
	var previous=frame_watch.mark("prepare") if frame_watch else ""
	super.prepare(title)
	if frame_watch:frame_watch.mark(previous)

func path(a,b):
	if not frame_watch:return super.path(a,b)
	var previous=frame_watch.mark("path")
	var route=super.path(a,b)
	frame_watch.mark(previous)
	return route

func field_changed():
	apply_settings()
	if ui:ui.rebuild_map()

func open_menu():
	hangar.test_drive=false
	if net.state!="idle":net.close()
	var from_campaign=campaign or mode=="chapter"
	if skirmish:mission=classic_map
	skirmish=false
	campaign=false
	friendly_fire=false
	manual_enabled=false
	manual_unlimited=false
	east=mission==3
	large=false
	defense=false
	mode="menu"
	parent_page="menu"
	parent_cursor=0
	preview_enemy=false
	show_map=false
	hide_ui=false
	firing=false
	trigger_held=false
	pressed_for=0.
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	zoom=0
	title_time=0.
	prepare(true)
	cursor=1 if from_campaign else 0
	title_camera()
	blackout=.88
	shake=0.
	flash=0.
	under_fire=0.

func completed(side:int)->int:
	return clampi(int(cleared.get(str(side),0)),0,Chapters.count(side))

func has_medal(side:int,index:int)->bool:
	return medals.get("%d/%d"%[side,index],false)==true

func medal_count()->int:
	var count=0
	for side in FleetData.SIDES.size():
		for index in Chapters.count(side):
			if has_medal(side,index):count+=1
	return count

func campaign_progress()->int:
	var done=0
	for side in FleetData.SIDES.size():done+=completed(side)
	return done

func briefing():
	return Chapters.get_mission(own_side,chapter)

func remember_team():
	free_setup={"own":own_side,"enemy":enemy_side,"profile":free_profile,"map":arena,
		"paint":paint,"rival_paint":rival_paint,"budget":budget,"seconds":time_limit,
		"friendly":friendly_fire,"points":points_mode,"manual":manual_enabled,"unlimited":manual_unlimited,
		"home":manual_own.duplicate(),"away":manual_enemy.duplicate()}

# 2.0 allowed Maus and Type 94 in every army. Keep the valid seats in order.
func migrate_team(team:Array[int],side:int):
	var available=FleetData.pool(side,true)
	for index in range(team.size()-1,-1,-1):
		if team[index] not in available:team.remove_at(index)
	if team.is_empty():team.append(available[0])

func deployment(story:bool,keep=false):
	hangar.test_drive=false
	if skirmish:open_menu()
	if story:
		friendly_fire=false
		manual_enabled=false
		manual_unlimited=false
	else:
		friendly_fire=free_setup.get("friendly",false)==true
		points_mode=free_setup.get("points",true)!=false
		manual_enabled=free_setup.get("manual",false)==true
		manual_unlimited=free_setup.get("unlimited",false)==true
		manual_own.assign(free_setup.get("home",[]))
		manual_enemy.assign(free_setup.get("away",[]))
	classic_map=mission
	mode="chapter" if story else "deploy"
	cursor=0
	if not keep:
		if story:
			own_side=tour_side
			chapter=mini(completed(own_side),Chapters.count(own_side)-1)
			free_profile=tour_pick
			paint=tour_paint
		else:
			own_side=clampi(free_setup.get("own",2),0,FleetData.EXTENDED_SIDES.size()-1)
			enemy_side=clampi(free_setup.get("enemy",1),0,FleetData.EXTENDED_SIDES.size()-1)
			arena=clampi(free_setup.get("map",0),0,MAPS.size()-1)
			budget=clampi(free_setup.get("budget",1),0,2)
			time_limit=free_setup.get("seconds",300)
			if time_limit not in FleetData.TIMES:time_limit=300
			paint=clampi(free_setup.get("paint",0),0,4)
			rival_paint=clampi(free_setup.get("rival_paint",0),0,4)
			free_profile=free_setup.get("profile",-1)
			roster_seed=randi()
	if not story and manual_enabled and free_setup.has("fun"):
		migrate_team(manual_own,own_side)
		migrate_team(manual_enemy,enemy_side)
	refresh_team()

func refresh_team():
	if mode=="chapter":
		var op=briefing()
		enemy_side=op.enemy
		budget=op.budget
		arena=op.arena
		time_limit=op.seconds
		rival_paint=0
		roster_seed=194400+10*own_side+chapter
		tour_side=own_side
		tour_paint=paint
	elif own_side==enemy_side:enemy_side=(own_side+1)%FleetData.EXTENDED_SIDES.size()
	if manual_enabled:
		manual_enabled=legal_team(manual_own,own_side) and legal_team(manual_enemy,enemy_side)
		if manual_enabled:free_profile=manual_own[0]
	if free_profile not in FleetData.pool(own_side,mode!="chapter"):free_profile=-1
	if mode=="chapter":tour_pick=free_profile
	else:remember_team()
	draft()
	if not valley_loaded or arena_loaded!=arena or east_loaded!=(arena==1):
		prepare(true)
	var opposing=mode=="deploy" and cursor in [3,6]
	hero.configure(roster_enemy[0] if opposing else roster_own[0])
	hero.model.set_paint(rival_paint if opposing else paint)
	hero.model.turret.rotation.y=0. if hero.fixed else -.27
	preview_enemy=opposing
	title_camera()

var preview_enemy=false

func adjust_team(item:String,step:int):
	match item:
		"部署出发":
			if mode=="chapter" and chapter>completed(own_side):
				cursor=2
				return
			campaign=mode=="chapter"
			skirmish=true
			east=arena==1
			mission=3 if east else 0
			large=true
			defense=false
			save_settings()
			start_deployment()
			return
		"战区":arena=posmod(arena+step,MAPS.size())
		"我方阵营","参战阵营":
			manual_enabled=false
			var count=FleetData.SIDES.size() if mode=="chapter" else FleetData.EXTENDED_SIDES.size()
			own_side=posmod(own_side+step,count)
			if mode=="chapter":chapter=mini(completed(own_side),Chapters.count(own_side)-1)
			free_profile=-1
		"对手阵营":
			manual_enabled=false
			enemy_side=posmod(enemy_side+step,FleetData.EXTENDED_SIDES.size())
			if enemy_side==own_side:enemy_side=posmod(enemy_side+step,FleetData.EXTENDED_SIDES.size())
		"行动章节":chapter=posmod(chapter+step,Chapters.count(own_side))
		"手动编队":
			lineup.open(self)
			return
		"友军伤害":friendly_fire=not friendly_fire
		"胜负规则":points_mode=not points_mode
		"我的座车":
			if manual_enabled:
				var types=[]
				for id in manual_own:
					if id not in types:types.append(id)
				var pick=types[posmod(types.find(manual_own[0])+step,types.size())]
				manual_own.sort()
				manual_own.erase(pick)
				manual_own.push_front(pick)
				refresh_team()
				return
			var ids=[-1]+FleetData.pool(own_side,mode!="chapter")
			free_profile=ids[posmod(ids.find(free_profile)+step,ids.size())]
		"我方涂装":paint=posmod(paint+step,PAINTS.size())
		"对手涂装":rival_paint=posmod(rival_paint+step,PAINTS.size())
		"双方预算":
			if manual_enabled:
				lineup.open(self)
				cursor=0
				return
			budget=posmod(budget+step,3)
		"对战时长":time_limit=FleetData.TIMES[posmod(FleetData.TIMES.find(time_limit)+step,FleetData.TIMES.size())]
		"重新抽签":
			manual_enabled=false
			manual_unlimited=false
			roster_seed=randi()
		"作战难度":hard=not hard
		"返回标题":
			save_settings()
			open_menu()
			return
	refresh_team()

# Frame the hull, turret and barrel separately. Projecting a single world
# bounding box would include empty space above the engine deck and muzzle.
func _roster_camera(phase:float):
	var window:Vector2=ui.size
	var slot:Rect2=ui.preview_slot(mode=="chapter")
	var focal:=maxf(window.y*1.5,window.x*.84)
	var yaw:=atan((slot.get_center().x-window.x*.5)/focal)+.055+.06*phase
	var pitch:=-.075+.012*sin(title_time*.17)
	frame_vehicle(slot,Basis.from_euler(Vector3(pitch,yaw,0.)))

# The garage uses the same perspective fit for long guns and tall turrets.
func frame_vehicle(slot:Rect2,axes:Basis,scale_factor:float=0.):
	var window:Vector2=ui.size
	var box:=slot.grow_individual(-34.,-22.,-34.,-22.)
	if not box.has_area():return
	var focal:=maxf(window.y*1.5,window.x*.84)
	var half:=window*.5
	var lo:=Vector2(box.position.x-half.x,half.y-box.end.y)/focal
	var hi:=Vector2(box.end.x-half.x,half.y-box.position.y)/focal
	var center:=(lo+hi)*.5
	var view:=Transform3D(axes,hero.position).affine_inverse()
	var lower:=Vector2.INF
	var upper:=-Vector2.INF
	# Perspective bounds for camera depth d: lo <= (p.xy - eye) / (d - p.z) <= hi.
	# Each extreme occurs at a corner. Only 24 points are needed per menu frame.
	for part:MeshInstance3D in hero.model._parts:
		var bounds:=part.get_aabb()
		var local_view:=view*part.global_transform
		for i in 8:
			var p:=local_view*bounds.get_endpoint(i)
			var xy:=Vector2(p.x,p.y)
			lower=lower.min(xy+lo*p.z)
			upper=upper.max(xy+hi*p.z)
	var depth:=(upper-lower)/(hi-lo)
	# Start every profile at the same scale. Back up only for oversize parts.
	var distance:=maxf(maxf(depth.x,depth.y),focal/minf(92.,slot.size.y*.20))
	if scale_factor>0.:distance=maxf(depth.x,depth.y)*scale_factor
	var eye:=(upper+lower)*.5-center*distance
	camera.fov=rad_to_deg(2.*atan(half.y/focal))
	camera.transform=Transform3D(axes,hero.position+axes*Vector3(eye.x,eye.y,distance))

func title_camera():
	var q=hero.position
	var phase=sin(title_time*.122)
	if mode in ["deploy","chapter","friends"]:
		_roster_camera(phase)
	else:
		var framing=hero.framing*(1.14 if hero.profile in [FleetData.MAUS,FleetData.KV2] else 1.)
		camera.position=q+Vector3(phase*.75,2.18+.14*sin(title_time*.17),9.55-.38*phase)*framing
		camera.fov=42.
		camera.look_at(q+Vector3(-2.64,1.50,0)*framing)
	field.weather.position=camera.position+Vector3(0,4,-6)

func start_deployment():
	if not skirmish or campaign:
		begin()
		return
	# Assemble the teams once. Picking a point must not reroll or advance them.
	prepare(false)
	mode="insertion"
	ended=0.
	cursor=0
	firing=false
	pressed_for=0.
	hide_ui=false
	fx.process_mode=Node.PROCESS_MODE_DISABLED
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	insertion.open(self)
	aim_camera(.45)
	ui.queue_redraw()

func _back_to_team():
	hangar.test_drive=false
	# Keep the current roster seed and field when revisiting this page.
	mode="deploy"
	mission=classic_map
	skirmish=false
	large=false
	cursor=0
	prepare(true)
	refresh_team()
	title_camera()
	ui.queue_redraw()

func begin():
	prepare(false)
	_enter_play()

func _enter_play():
	fx.process_mode=Node.PROCESS_MODE_INHERIT
	ended=0.
	firing=false
	pressed_for=0.
	hide_ui=false
	quiet=.34
	mode="play"
	cursor=0
	aim_camera(.45)
	blackout=.86
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func load_checkpoint():
	var c=ConfigFile.new()
	if c.load(checkpoint_file)==OK and c.has_section_key("game","state"):
		var data=c.get_value("game","state",{})
		if data is Dictionary and data.get("version",0)==1 and data.get("stage",0) in [1,2] and data.get("vehicles",[]).size()==6:
			checkpoint=data

func write_checkpoint():
	var c=ConfigFile.new()
	c.set_value("game","state",checkpoint)
	var previous=frame_watch.mark("checkpoint") if frame_watch else ""
	c.save(checkpoint_file)
	if frame_watch:frame_watch.mark(previous)

func can_resume():
	return not hard and not checkpoint.is_empty() and not large and not defense and (mode!="menu" or mission==1)

func reached_checkpoint():
	if hard or mode!="play":return
	checkpoint={"version":1,"profile":hero.profile,"stage":stage,"time":time,"round_kind":round_kind,"ammo":ammo,"smoke":smoke_charges,"repairs":supply,
		"fired":fired,"hits":hits,"tally":hit_tally.duplicate(),"kills":kills,"vehicles":[]}
	for u in units:
		var status={"wear":u.wear.duplicate(),"part_hp":u.part_hp.duplicate(),"max_hp":u.max_hp,
			"cooldown":u.cooldown,"max_reload":max_reload,"trauma":u.trauma,"handled":u.danger_handled,
			"timer":u.danger_left,"from":units.find(u.danger_source),"credit":u.danger_player,
			"auto":u.auto_save,"suppress":u.suppress}
		checkpoint.vehicles.append([u.position,u.yaw,u.hp,u.damage,u.model.turret.rotation.y,status])
	checkpoint["part_tally"]=part_tally.duplicate()
	checkpoint["faces"]=face_tally.duplicate()
	checkpoint["face_full"]=face_full.duplicate()
	checkpoint["saved"]=alarms_saved
	checkpoint["bursts"]=bursts
	checkpoint["seed"]=run_seed
	checkpoint["structures"]=field.structures.snapshot()
	write_checkpoint()
	event("进度已保存    /    "+ORDER[stage],1,3.)

func restore_checkpoint():
	if not can_resume():return
	chosen=clampi(checkpoint.get("profile",0),0,1)
	begin()
	var data=checkpoint
	field.structures.restore(self,data.get("structures",[]))
	stage=data.stage
	time=data.time
	ammo=data.ammo
	round_kind=RoundKind.HE if data.get("round_kind",0)==RoundKind.HE else RoundKind.AP
	supply=data.repairs
	smoke_charges=data.smoke
	hits=data.hits
	hit_tally=data.get("tally",[0,0,0,0]).duplicate()
	fired=data.fired
	kills=data.kills
	part_tally=data.get("part_tally",[0,0,0,0]).duplicate()
	face_tally=data.get("faces",[0,0,0,0,0]).duplicate()
	face_full=data.get("face_full",[0,0,0,0,0]).duplicate()
	alarms_saved=data.get("saved",0)
	bursts=data.get("bursts",0)
	run_seed=data.get("seed",run_seed)
	for i in units.size():
		var u=units[i]
		var state=data.vehicles[i]
		u.position=state[0]
		u.last_print=u.position
		u.yaw=state[1]
		# Checkpoints through 1.9.1 used a shared 100 point pool.
		var saved_max=float(state[5].get("max_hp",100.)) if state.size()>=6 else 100.
		u.hp=clampf(state[2]/maxf(saved_max,1.),0.,1.)*u.max_hp
		u.damage=state[3]
		if state.size()>=6:
			var status=state[5]
			if status.has("part_hp"):
				u.load_parts(status.part_hp) # Legacy recovery timers no longer apply.
				u.cooldown=status.cooldown
				if u==hero:max_reload=status.max_reload
			else:u.wear=status.wear.duplicate()
			u.trauma=status.trauma
			u.danger_handled=status.handled
			if u.hp>0 and status.timer>0.:
				u.danger_left=status.timer
				u.danger_source=units[status["from"]] if status["from"]>=0 else null
				u.danger_player=status.credit
				u.auto_save=status.auto
				u.suppress=status.suppress
				hot_units.append(u)
		u.model.turret.rotation.y=state[4]
		u.ground(field,.01,true)
		if u.hp<=0:
			u.die()
			wreck_obstacle(u)
			fx.fire(u.position+Vector3.UP*1.54,1.,true)
	aim_yaw=hero.yaw
	aim_camera(.14)
	zone_range=distance_to_order()
	message(INTEL[stage],6.)

func finish_battle(win,reason):
	super.finish_battle(win,reason)
	if win and campaign:
		cleared[str(own_side)]=maxi(completed(own_side),chapter+1)
		if ops.medal_earned:medals["%d/%d"%[own_side,chapter]]=true
		save_settings()
	if win and not skirmish:
		if not hard and can_resume():
			checkpoint.clear()
			write_checkpoint()
		var key=("south_" if german() else "east_" if east else ("valley_" if large else ("dusk_" if defense else "")))+("veteran" if hard else "regular")
		records[key]=minf(time,records.get(key,99999.))
		save_settings()
	cursor=0
	firing=false
	ended=0.

func pause_game():
	free_look(false)
	pressed_for=0.
	mode="pause"
	cursor=0
	show_map=false
	hide_ui=false
	firing=false
	trigger_held=false
	if net.state!="battle":fx.process_mode=Node.PROCESS_MODE_DISABLED
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func resume():
	quiet=.22
	mode="play"
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if hero.alive else Input.MOUSE_MODE_VISIBLE
	fx.process_mode=Node.PROCESS_MODE_INHERIT
	fx.set_process(true)

func choices():
	if net.state=="battle" and mode=="pause":return ["继续行动","离开房间"]
	if hangar.test_drive:
		if mode=="pause":return ["继续行动","重新部署","操作手册","设置","返回车库"]
		if mode in ["win","loss","draw"]:return ["再次部署","返回标题","返回车库"]
	if net.state=="result" and mode in ["win","loss","draw"]:return ["返回好友联机","返回标题","调整编队"]
	match mode:
		"menu":return ["自由作战","战役模式","操作手册","战地档案","设置","退出"]
		"deploy":return ["部署出发","战区","我方阵营","对手阵营","我的座车","我方涂装","对手涂装","双方预算","手动编队","对战时长","作战难度","友军伤害","胜负规则","重新抽签","返回标题"]
		"friends":return friends_ui.choices(self)
		"insertion":return ["确认出发","返回编队"]
		"lineup":return lineup.actions
		"chapter":return ["部署出发","参战阵营","行动章节","我的座车","我方涂装","作战难度","返回标题"]
		"pause":return ["继续行动","重新部署","操作手册","设置","返回标题"]
		"settings":return ["主音量","鼠标灵敏度","画面质量","全屏显示","镜头震动","命中提示","曳光效果","帧率上限","乘员语音","语音字幕","返回"]
		"history":return FleetData.EXTENDED_SIDES+["上一页","下一页","返回"]
		"guide":return ["返回"]
		"loss","win","draw":
			if skirmish:
				var next=campaign and mode=="win" and chapter+1<Chapters.count(own_side)
				return ["下一章" if next else "再次部署","返回标题","选择章节" if campaign else "调整编队"]
			return ["再次部署","返回标题"]
	return []

func choose(idx,direction=1):
	var ops=choices()
	if idx<0 or idx>=ops.size():return
	if mode in ["loss","win","draw"] and (ended<.65 or net.awaiting_result()):return
	var item=ops[idx]
	menu_time=0.
	sound.play("click")
	if mode=="friends":
		friends_ui.act(self,idx,direction)
		return
	if mode=="insertion":
		if net.state=="deploying":
			if idx==1:net._fail("已退出部署")
			else:net.confirm_start()
			return
		if idx==1:_back_to_team()
		elif insertion.commit(self):_enter_play()
		return
	if mode=="lineup":
		lineup.act(self,idx,direction)
		return
	if mode in ["deploy","chapter"]:
		adjust_team(item,direction)
		return
	if mode=="history" and item!="返回":
		if idx<FleetData.EXTENDED_SIDES.size():
			archive_side=idx
			archive_page=0
		else:
			archive_page=posmod(archive_page+(-1 if item=="上一页" else 1),ceili(FleetData.pool(archive_side,true).size()/6.))
		cursor=idx
		return
	if net.state=="result" and item=="调整编队":
		deployment(false)
		return
	match item:
		"返回车库":
			open_menu()
			hangar.enter(self)
		"离开房间","返回好友联机":
			deployment(false)
			friends_ui.open(self)
		"战役模式","自由作战":deployment(item=="战役模式")
		"调整编队","选择章节":deployment(campaign,true)
		"下一章":
			chapter+=1
			deployment(true,true)
		"重新部署","再次部署":start_deployment()
		"继续行动":resume()
		"操作手册","战地档案","设置":
			parent_page=mode
			parent_cursor=idx
			mode={"操作手册":"guide","战地档案":"history","设置":"settings"}[item]
			if mode=="history":
				archive_side=tour_side
				archive_page=0
			cursor=archive_side if mode=="history" else 0
		"退出":shutdown()
		"返回标题":open_menu()
		"返回":
			var changed_settings=mode=="settings"
			mode=parent_page
			cursor=parent_cursor
			if changed_settings:save_settings()
		"画面质量":
			detail=posmod(detail+direction,3)
			apply_settings()
		"乘员语音":
			crew_volume=posmod(crew_volume+10*direction,110)
			sound.crew.configure(crew_volume,crew_captions)
		"语音字幕":
			crew_captions=not crew_captions
			sound.crew.configure(crew_volume,crew_captions)
		"主音量":
			volume=posmod(volume+10*direction,110)
			apply_settings()
		"鼠标灵敏度":
			sensitivity=.4+posmod(roundi(sensitivity*10.)-4+2*direction,18)*.1
		"全屏显示":toggle_display()
		"帧率上限":fps_index=posmod(fps_index+direction,fps_options.size())
		"曳光效果":
			tracer_mode=posmod(tracer_mode+direction,3)
			flight.set_tracer_mode(tracer_mode)
		"命中提示":feedback_mode=posmod(feedback_mode+direction,3)
		"镜头震动":motion_intensity=posmod(roundi(motion_intensity*2.)+direction,3)*.5

func toggle_display():
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen() else DisplayServer.WINDOW_MODE_FULLSCREEN)
	save_settings()

func _navigate(step:int):
	if mode=="history":
		archive_side=posmod(archive_side+step,FleetData.EXTENDED_SIDES.size())
		archive_page=0
		cursor=archive_side
	else:
		cursor=posmod(cursor+step,choices().size())
	menu_time=0.

func _input(e):
	if not loaded:return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F11:
		toggle_display()
		return
	if mode=="garage":
		hangar.handle(e)
		return
	if mode in ["menu","deploy"]:
		var garage_key=e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_G
		var garage_hit=e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and ui.garage_button.has_point(e.position)
		if garage_key or garage_hit:
			sound.play("click")
			hangar.enter(self)
			return
	if mode=="friends":
		friends_ui.handle(self,e)
		return
	if mode=="deploy":
		var shortcut=e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_L
		var hit=e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and ui.friends_button.has_point(e.position)
		if shortcut or hit:
			friends_ui.open(self)
			return
	if mode=="insertion":
		insertion.handle(self,e)
		return
	if mode=="play" and skirmish and not campaign and switcher.handle(self,e):return
	if e is InputEventKey and e.pressed and not e.echo:
		if mode=="play":
			if not hero.alive and e.keycode!=KEY_ESCAPE:
				if skirmish and e.keycode>=KEY_0 and e.keycode<=KEY_5:ops.choose_spawn(e.keycode-KEY_0)
				return
			match e.keycode:
				KEY_ESCAPE:pause_game()
				KEY_E:switch_round()
				KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8:
					if large and ops:ops.issue(e.keycode-KEY_0)
				KEY_Q:
					if not show_map:smoke()
				KEY_V,KEY_SHIFT:
					if not show_map:change_zoom(0 if zoom>0 else 1)
				KEY_H:hide_ui=not hide_ui
				KEY_F1:
					if net.state=="battle":return
					pause_game()
					parent_page="pause"
					parent_cursor=0
					mode="guide"
				KEY_C:
					aim_yaw=hero.yaw
					aim_el=-.043 if zoom==0 else -.008
				KEY_R:
					if hero.danger_left>0.:event("长按 F 处置险情",2)
					elif can_abandon():event("无抢修包   /   等待补给或长按 X 3 秒弃车")
					elif supply<=0:event("抢修物资已耗尽")
					elif hero.hp>=hero.max_hp and hero.damage=="":event("车体完好")
					elif absf(hero.speed)>=.36 or absf(hero.turn)>=.05:event("停车后长按 R 抢修")
		else:
			var n=choices().size()
			if n==0:return
			match e.keycode:
				KEY_F1:
					if mode=="guide":choose(n-1)
					elif mode in ["menu","pause"]:
						var origin=cursor
						choose(choices().find("操作手册"))
						parent_cursor=origin
				KEY_PAGEUP,KEY_PAGEDOWN:
					if mode=="history":choose(FleetData.EXTENDED_SIDES.size()+int(e.keycode==KEY_PAGEDOWN))
				KEY_UP,KEY_W:_navigate(-1)
				KEY_DOWN,KEY_S:_navigate(1)
				KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:choose(cursor)
				KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
					var step=1 if e.keycode in [KEY_RIGHT,KEY_D] else -1
					if mode in ["menu","history"]:_navigate(step)
					elif mode=="lineup":lineup.horizontal(self,step)
					elif mode in ["deploy","chapter"] and cursor>0 and cursor<n-1:choose(cursor,step)
					elif mode=="settings" and cursor<n-1:choose(cursor,step)
				KEY_ESCAPE:
					if mode=="menu":cursor=0 if cursor==n-1 else n-1
					elif mode=="pause":resume()
					elif mode in ["history","guide","settings","deploy","chapter","lineup"]:choose(n-1)
					elif mode in ["win","loss","draw"] and not net.awaiting_result():open_menu()
	if e is InputEventMouseMotion:
		if mode=="play":
			if not hero.alive or show_map or quiet>0:return
			var ratio=.0023*sensitivity*[1.,.315,.137][zoom]
			aim_yaw=wrapf(aim_yaw-e.screen_relative.x*ratio,-PI,PI)
			aim_el=clampf(aim_el-e.screen_relative.y*ratio,-.48,.42)
		else:
			var idx=ui.hover(e.position)
			if idx>=0 and idx<choices().size():cursor=idx
	if e is InputEventMouseButton:
		if mode=="play":
			if not hero.alive:
				if skirmish and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
					ops.choose_spawn(ops.spawn_at(e.position))
				return
			if show_map and large and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
				ui.map_click(e.position,e.button_index==MOUSE_BUTTON_RIGHT)
				return
			if e.button_index==MOUSE_BUTTON_MIDDLE:
				free_look(e.pressed and not show_map)
			if e.button_index==MOUSE_BUTTON_LEFT:
				firing=e.pressed and not show_map and not scanning
				if firing and quiet<=0.:
					trigger_held=false
					pressed_for=.14
			if e.pressed and not show_map:
				match e.button_index:
					MOUSE_BUTTON_RIGHT:change_zoom(1 if zoom==0 else 0)
					MOUSE_BUTTON_WHEEL_UP:change_zoom(mini(2,zoom+1))
					MOUSE_BUTTON_WHEEL_DOWN:change_zoom(maxi(0,zoom-1))
		elif e.pressed:
			if mode in ["menu","history"] and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				_navigate(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
				return
			var idx=ui.hover(e.position)
			if idx<0 or idx>=choices().size():return
			cursor=idx
			if mode=="lineup" and idx==0 and e.button_index==MOUSE_BUTTON_LEFT:
				choose(idx,-1 if e.position.x<ui.rects[0].get_center().x else 1)
			elif e.button_index==MOUSE_BUTTON_LEFT:
				choose(idx,-1 if mode in ["settings","deploy","chapter"] and ui.on_minus(e.position) else 1)
			elif (mode=="settings" or (mode in ["chapter","deploy"] and idx>0)) and idx<choices().size()-1 and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				choose(idx,1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)

func _process(dt):
	if not loaded:return
	if frame_watch:frame_watch.enter()
	net.poll()
	if hangar.active:hangar.update()
	abandon_held=mode=="play" and can_abandon() and Input.is_key_pressed(KEY_X)
	if not abandon_held and hero:hero.abandoning=0.
	frame_pacing()
	dt=minf(dt,.0667)
	frames+=1
	blackout=move_toward(blackout,0.,dt*1.92)
	shake=move_toward(shake,0.,dt*3.17)
	flash=move_toward(flash,0.,dt*2.43)
	quiet=move_toward(quiet,0.,dt)
	if net.state=="battle" and time<=0.:quiet=maxf(quiet,.12)
	var danger=0.
	var menu=mode in ["menu","deploy","chapter","lineup","friends"] or (mode in ["settings","guide","history"] and parent_page=="menu")
	if menu:
		if mode=="deploy" and preview_enemy!=(cursor in [3,6]):refresh_team()
		title_time+=dt
		title_camera()
		if fmod(title_time,.36)<dt:
			fx.puff(hero.to_global(Vector3(.74,1.21,3.)),true)
	elif mode=="pause" and net.state=="battle":
		mode="play"
		net.advance(dt,0.,0.,true,false,false,false)
		if mode=="play":
			mode="pause"
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif mode=="play":
		var was_map=show_map
		show_map=hero.alive and (Input.is_key_pressed(KEY_TAB) or Input.is_key_pressed(KEY_M))
		if show_map:
			abandon_held=false
			hero.abandoning=0.
		if was_map!=show_map and large:
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if show_map else Input.MOUSE_MODE_CAPTURED
			quiet=.13
			firing=false
			pressed_for=0.
			free_look(false)
		fx.set_process(not show_map or hard or not hero.alive or net.state=="battle")
		var gas=float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))
		var steer=float(Input.is_key_pressed(KEY_A))-float(Input.is_key_pressed(KEY_D))
		var brake=Input.is_key_pressed(KEY_SPACE)
		if not show_map or hard or not hero.alive or net.state=="battle":
			var before=fired
			var driving=hero.alive
			if net.state=="battle":net.advance(dt,gas,steer,brake,(firing or pressed_for>0.) and not show_map and quiet<=0,Input.is_key_pressed(KEY_R),Input.is_key_pressed(KEY_F))
			else:simulation(dt,gas,steer,brake,(firing or pressed_for>0.) and not show_map and quiet<=0,Input.is_key_pressed(KEY_R),Input.is_key_pressed(KEY_F))
			if skirmish and mode=="play" and driving!=hero.alive:
				Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if hero.alive else Input.MOUSE_MODE_VISIBLE
				show_map=false
				hide_ui=false
				firing=false
				pressed_for=0.
				quiet=.3
			pressed_for=0. if fired>before else move_toward(pressed_for,0.,dt)
		else:
			firing=false
			pressed_for=0.
		for u in units:
			if u.enemy and u.alive and u.active and u.watching:danger=maxf(danger,1.-u.distance/230.)
	elif mode in ["loss","win","draw"]:
		ended+=dt
		advance_feedback(dt)
		var ang=aim_yaw+ended*.05
		camera.position=hero.position+Vector3.UP*5.2+Vector3.BACK.rotated(Vector3.UP,ang)*10.5
		camera.look_at(hero.position+Vector3.UP*1.8+Vector3.LEFT.rotated(Vector3.UP,ang)*2.1)
		camera.fov=48.
	var speed=(absf(hero.speed)+absf(hero.turn)*4.)/hero.max_speed if mode=="play" else 0.
	sound.crew.monitor(self,dt)
	sound.update(dt,speed,menu or mode=="garage",danger)
	grade.set_shader_parameter("blackout",blackout)
	grade.set_shader_parameter("damage",minf(1.,under_fire*.64)+(.23 if hero.hp<hero.max_hp*.35 else 0.))
	grade.set_shader_parameter("flash",flash*(.38+.62*motion_intensity))
	grade.set_shader_parameter("edge",.47 if menu else .26)
	grade.set_shader_parameter("pressure",flight.pressure*motion_intensity)
	grade.set_shader_parameter("pulse_side",flight.side_pulse*motion_intensity)
	# Keep the static pages cheap even on high-refresh displays.
	if mode=="play" or (mode in ["win","loss","draw"] and ended<1.0) or cursor!=last_cursor or mode!=last_page or menu_time<=0.:
		ui.queue_redraw()
		menu_time=.1
		last_cursor=cursor
		last_page=mode
	else:menu_time-=dt
	if frame_watch:frame_watch.leave(self)

var last_cursor=-1
var last_page=""
