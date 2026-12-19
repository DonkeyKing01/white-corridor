extends RefCounted
# The intercom only reads the local seat and confirmed game events.
# No gameplay RNG, timers or network commands are driven by audio.
const LINES=preload("res://crew_lines.gd").LINES
const F=preload("res://fleet.gd")
const BEDS=["diesel","servo","grind","flame"]
const FOLEY=["start","shift","lock","breech","stop","snap","impact","jam","extinguish","alarm","ap","he"]
const TRACKS=["left","right"]
var bank
var radio:AudioStreamPlayer
var bed={}
var sounds={}
var voices={}
var fx=[]
var level={}
var fx_index=0
var seat=null
var previous={}
var pending=[]
var until={}
var flip={}
var clock=0.
var collision_until=-1.
var current=""
var priority=0
var remaining=0.
var caption=""
var role=""
var caption_time=0.
var talk_mix=0.
var speech_volume=80
var subtitles=true
var rev=0.
var gear=0
var shift_cd=0.
var turret_load=0.
var stop_delay=0.
var last_mode=""
var motion=0
var pivot_time=0.
var cruise=0.
var has_reloaded=false
var motor_pitch=1.
var frozen=false
signal spoken(id:String)

func setup(mixer):
	bank=mixer
	radio=bank._new_voice()
	for id in LINES:
		voices[id]=load("res://audio/crew/"+id+".wav")
	for id in BEDS+FOLEY:
		sounds[id]=load("res://audio/machine/"+id+".wav")
		if id in BEDS:
			bank._loop(sounds[id])
			var p=bank._new_voice()
			p.stream=sounds[id]
			p.volume_db=-80.
			bed[id]=p
			level[id]=0.
	for i in 6:fx.append(bank._new_voice())
	configure(speech_volume,subtitles)

func mix(id:String,amp:float,pitch:float,dt:float):
	var p=bed[id]
	var rate=15. if amp>level[id] else 9.
	var v=lerpf(level[id],amp,1.-exp(-dt*rate))
	level[id]=v
	if v<.0003:
		if p.playing:p.stop()
		return
	p.volume_db=linear_to_db(v)
	p.pitch_scale=clampf(pitch,.44,2.1)
	if not p.playing:p.play()

func cue(id:String,db:float,pitch=1.,side=0.):
	if not sounds.has(id):return
	var p=fx[fx_index]
	fx_index=(fx_index+1)%fx.size()
	p.stop()
	p.stream=sounds[id]
	p.volume_db=db
	p.pitch_scale=clampf(pitch,.49,1.8)
	p.bus=bank._pans[roundi(clampf(side,-1.,1.)*bank.PAN_STEPS)+bank.PAN_STEPS]
	p.play()

func configure(v:int,show:bool):
	speech_volume=clampi(v,0,100)
	subtitles=show
	if radio:
		radio.volume_db=-3.6+linear_to_db(maxf(.0001,speech_volume*.01))
		if speech_volume==0:
			radio.stop()
			if not subtitles:
				pending.clear()
				current=""
				priority=0
				remaining=0.
				caption=""
				caption_time=0.

func reset():
	seat=null
	previous.clear()
	pending.clear()
	until.clear()
	clock=0.
	collision_until=-1.
	last_mode=""
	current=""
	caption=""
	caption_time=0.
	remaining=0.
	priority=0
	talk_mix=0.
	frozen=false
	motor_pitch=1.
	if radio:
		radio.stop()
		radio.stream_paused=false
	for p in fx:p.stop()
	for id in bed:
		bed[id].stop()
		level[id]=0.
	rev=0.
	gear=0
	motion=0
	pivot_time=0.
	cruise=0.
	turret_load=0.
	shift_cd=0.
	stop_delay=0.
	has_reloaded=false

func purge(group:String):
	for i in range(pending.size()-1,-1,-1):
		if pending[i].group==group:pending.remove_at(i)

func retire(ids:Array):
	# Repairs supersede warnings, including a warning already being spoken.
	if current in ids:
		radio.stop()
		current=""
		priority=0
		caption=""
		caption_time=0.
		remaining=0.

func say(id:String,rank:int,quiet:float=2.,life:float=2.,delay:float=0.,group:String=""):
	if not voices.has(id) or (speech_volume==0 and not subtitles):return
	if clock<until.get(id,0.):return
	var lane=group if group!="" else id
	for item in pending:
		if item.group==lane and item.rank>rank and item.ends>clock:return
	purge(lane)
	pending.append({"id":id,"group":lane,"rank":rank,"ends":clock+life,"when":clock+delay,"quiet":quiet})
	if pending.size()>7:
		var low=0
		for i in pending.size():
			if pending[i].rank<pending[low].rank:low=i
		pending.remove_at(low)

func _talk(dt:float):
	remaining=maxf(0.,remaining-dt)
	caption_time=maxf(0.,caption_time-dt)
	if caption_time==0.:caption=""
	if remaining==0.:
		current=""
		priority=0
	var best=-1
	for i in range(pending.size()-1,-1,-1):
		var m=pending[i]
		if m.ends<=clock:
			pending.remove_at(i)
			if best>i:best-=1
			continue
		if m.when>clock:continue
		if best<0 or m.rank>=pending[best].rank:best=i
	if best>=0:
		var m=pending[best]
		var urgent=(m.rank>=8 and m.rank>priority and (priority<8 or m.rank>=10)) or (m.group=="shot" and priority<=3)
		if remaining<=0. or urgent:
			pending.remove_at(best)
			until[m.id]=clock+m.quiet
			var id=m.id
			if voices.has(id+"_b"):
				flip[id]=not flip.get(id,false)
				if not flip[id]:id+="_b"
			radio.stop()
			radio.stream=voices[id]
			priority=m.rank
			current=id
			role=LINES[id][0]
			caption=LINES[id][1]
			remaining=radio.stream.get_length()+.13
			caption_time=maxf(1.18,remaining+.23)
			if speech_volume>0:radio.play()
			spoken.emit(id)
	var active=1. if remaining>.07 and speech_volume>0 else 0.
	talk_mix=lerpf(talk_mix,active,1.-exp(-dt*(26. if active>0. else 5.)))

func shot(id:int,kind:int):
	var tone=clampf(pow(40./F.MASS[id],.14),.79,1.19)
	cue("he" if kind==1 else "ap",-5.3,tone)
	purge("round")
	retire(["loaded","loaded_b","select_ap","select_he","select_heat"])
	purge("driver")
	purge("ready")
	purge("result")
	say("hefire" if kind==1 else "fire",5,.75,1.18,.17,"shot")

func confirmation(outcome:int,down:bool):
	if down:
		say("kill",7,1.,2.9,.10,"result")
	else:
		say(["bounce","blocked","penetrated","penetrated"][clampi(outcome,0,3)],6,.65,2.5,.18,"result")

func collision(callout:String):
	collision_until=clock+.7
	purge("driver")
	say(callout,6,2.7,1.95,.12,"hit")

func structure(broken:bool):
	say("collapse" if broken else "masonry",5,3.,2.9,.19,"result")

func explosion(count:int):
	say("blast" if count>0 else "miss",5,1.,2.7,.21,"result")

func struck(outcome:int,side:float):
	if outcome>=2:cue("impact",-7.,motor_pitch,side*.61)
	else:say("deflect",4,4.,1.8,.17,"hit")

func _joint(u)->float:
	return u.model.gun.rotation.y if u.fixed else u.model.turret.rotation.y

func _contact(g)->bool:
	for u in g.units:
		if u.enemy and u.alive and u.spotted>0.:return true
	return false

func snapshot(g,u,visible:bool):
	# Keep the same snapshot allocation across frames. This is audio state,
	# not part of a checkpoint or network packet.
	previous.profile=u.profile
	previous.hp=u.hp
	if not previous.has("wear"):previous.wear=u.wear.duplicate()
	else:
		for i in 4:previous.wear[i]=u.wear[i]
	previous.cool=u.cooldown
	previous.danger=u.danger_left>0.
	previous.contact=visible
	previous.angle=_joint(u)
	previous.speed=u.speed
	previous.ammo=g.ammo
	previous.kills=g.kills
	previous.alive=u.alive

func _damage(u):
	var specific=false
	if u.danger_left>0. and not previous.danger:
		cue("alarm",-10.,1.14)
		purge("rack")
		say("alarm",11,1.,3.,0.,"rack")
		specific=true
	elif previous.danger and u.danger_left<=0.:
		cue("extinguish",-10.)
		purge("rack")
		retire(["alarm"])
		say("safe",8,2.,2.6)
	for i in 4:
		if u.wear[i]<=previous.wear[i]:continue
		specific=true
		var broken=u.wear[i]==3
		if i>=2:
			if broken:cue("snap",-5.,motor_pitch,-.84 if i==2 else .84)
			else:cue("lock",-12.,.76,-.7 if i==2 else .7)
			say(TRACKS[i-2] if broken else "track",9 if broken else 6,3.,3.1,.03,"tracks")
		elif i==1:
			cue("jam",-8.,motor_pitch)
			say("fixed" if u.fixed else ("stuck" if broken else "turret"),8 if broken else 6,4.,3.,.04,"gun")
		else:
			cue("jam",-10.,.82)
			say("jam" if broken else "loader",8 if broken else 6,4.,3.,.06,"loader")
	if u.hp<previous.hp:
		if previous.hp>u.max_hp*.25 and u.hp<=u.max_hp*.25:say("critical",7,9.,2.5,.14,"hit")
		elif not specific and clock>collision_until:say("damage",5,3.8,1.8,.21,"hit")
	if u.damage=="" and previous.wear.max()>0:
		for lane in ["tracks","loader","gun"]:purge(lane)
		retire(["left","right","track","jam","loader","fixed","stuck","turret"])
		cue("lock",-10.)
		say("repair",7,2.,4.)
	elif u.grip_scale()>0. and (previous.wear[2]==3 or previous.wear[3]==3):
		purge("tracks")
		retire(["left","right"])
		say("mobile",6,3.,2.3)

func _motion(u,dt:float):
	var speed=absf(u.speed)
	var drive=clampf(speed/maxf(.1,u.max_speed if u.speed>=0. else minf(5.3,u.max_speed*.75)),0.,1.)
	var turn=clampf(absf(u.turn)/maxf(.01,F.TURN[u.profile]*.82),0.,1.)
	var velocity=clampf((speed-absf(previous.speed))/maxf(dt,.001),-8.,6.)
	var want=1 if u.speed>.42 else (-1 if u.speed<-.42 else 0)
	if want!=0:
		if want!=motion:
			motion=want
			cruise=0.
			shift_cd=.47
			cue("shift",-10.,motor_pitch)
			say("go" if motion==1 else "reverse",3,5.5,1.7,.02,"driver")
		cruise+=dt
		pivot_time=0.
	elif speed<.11:
		if motion!=0:
			if cruise>.7:cue("stop",-11.,motor_pitch)
			if cruise>1.2 and u.grip_scale()>0.:
				say("brake" if velocity< -2.9 else "halt",2,10.,1.25,0.,"driver")
			motion=0
			cruise=0.
		if turn>.28:
			pivot_time+=dt
			if pivot_time>=.36 and pivot_time-dt<.36:
				say("pivot_l" if u.turn>0. else "pivot_r",2,12.,1.08,0.,"driver")
		else:pivot_time=0.
	shift_cd=maxf(0.,shift_cd-dt)
	var slots=4 if u.speed>=0. else 2
	var next=clampi(int(drive*slots),0,slots-1)
	if (next>gear and drive*slots>gear+1.04) or (next<gear and drive*slots<gear-.12):
		if speed>1. and shift_cd<=0. and next>gear:
			cue("shift",-13.,motor_pitch)
			shift_cd=.59
		gear=next
	if speed<.1:gear=0
	var load=clampf(velocity/maxf(.1,2.6*u.response),0.,1.)
	var local_rpm=clampf(drive*slots-gear,0.,1.)
	var desired=clampf(.29*drive+.38*local_rpm+.31*load+.35*turn,0.,1.)
	rev=lerpf(rev,desired,1.-exp(-dt*(7.2 if desired>rev else 4.)))
	var angle_speed=absf(angle_difference(previous.angle,_joint(u)))/maxf(dt,.001)
	var motor=clampf(angle_speed/maxf(.001,deg_to_rad(41.)*F.TURN[u.profile]),0.,1.)
	turret_load=lerpf(turret_load,motor,1.-exp(-dt*15.))
	if turret_load>.42:stop_delay=.21
	if stop_delay>0.:
		stop_delay-=dt
		if stop_delay<=0. and motor<.06 and u.wear[1]<3:cue("lock",-18.,motor_pitch)
	var duck=(1.-.54*talk_mix)*(1.-.6*bank._duck)
	var rough=1.+.08*(u.wear[2]+u.wear[3])
	mix("diesel",duck*(.114+rev*.205),motor_pitch*(.80+.79*rev),dt)
	mix("grind",duck*rough*clampf(.15*sqrt(drive)+.22*turn,0.,.27),.64+drive*.71+turn*.21,dt)
	mix("servo",duck*.135*sqrt(turret_load),motor_pitch*(.70+.62*turret_load),dt)
	mix("flame",duck*(.25 if u.danger_left>0. else 0.),1.,dt)

func _armament(g,u):
	if u.cooldown>1.1:has_reloaded=true
	if has_reloaded and u.cooldown<=1.1 and u.cooldown>0. and u.wear[0]<3:
		if g.net.state=="battle" and not g.net.hosting:bank.reload_stage(u.profile)
		has_reloaded=false
	if u.cooldown<=0. and previous.cool>0. and g.ammo>0 and u.wear[0]<3:
		cue("breech",-11.,motor_pitch)
		say("loaded",4,1.4,1.7,.18,"ready")
	if g.ammo==0 and previous.ammo>0:say("empty",7,8.,3.,.72,"ready")
	if g.kills>previous.kills:say("kill",7,1.,2.9,.12,"result")

func _fade(dt):
	for id in BEDS:mix(id,0.,bed[id].pitch_scale,dt)

func monitor(g,dt:float):
	# Private matches continue while the client reads the map or pause UI.
	var linked=g.net.state=="battle"
	var paused=not linked and (g.mode=="pause" or (g.mode in ["settings","guide"] and g.parent_page=="pause") or (g.mode=="play" and g.show_map and not g.hard and g.hero.alive))
	if paused!=frozen:
		frozen=paused
		radio.stream_paused=paused
	if paused:
		_fade(dt)
		return
	clock+=dt
	if g.mode!="play" and not (linked and g.mode=="pause"):
		if g.mode in ["win","draw","loss"]:
			if last_mode!=g.mode:
				pending.clear()
				say(g.mode,9,1.,2.7,.28)
			_fade(dt)
			_talk(dt)
		elif seat!=null or not current.is_empty() or not pending.is_empty():reset()
		last_mode=g.mode
		return
	var u=g.hero
	var contact=_contact(g)
	if not is_instance_valid(seat) or u!=seat or previous.is_empty() or previous.profile!=u.profile or (u.alive and not previous.alive):
		var first=not is_instance_valid(seat)
		reset()
		seat=u
		motor_pitch=clampf(pow(38./F.MASS[u.profile],.159),.76,1.26)
		cue("start",-10.,motor_pitch)
		snapshot(g,u,contact)
		say("ready" if first else "return",2,2.,1.7,.66,"driver")
	last_mode=g.mode
	if not u.alive:
		if previous.alive:
			pending.clear()
			say("lost",12,1.,2.)
			previous.alive=false
		_fade(dt)
	else:
		_motion(u,dt)
		_damage(u)
		_armament(g,u)
		if contact and not previous.contact:say("spot",4,11.,1.8,.09,"sight")
		snapshot(g,u,contact)
	_talk(dt)
