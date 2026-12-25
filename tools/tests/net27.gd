extends SceneTree
## Two instances over loopback: warships, fire support and the Sudzha field.
## Arguments after --: role (0 host, 1 guest), arena (7 or 9).
class Fixture extends "res://main.gd":
	func _init():
		var prefix="user://qa-joint-%d-"%OS.get_process_id()
		settings_file=prefix+"field.cfg"
		checkpoint_file=prefix+"checkpoint.cfg"
		net.prefs=prefix+"room.cfg"
	func _notification(_what):pass
const LENGTH=16.
var g
var role:=0
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,what:String):
	if ok:return
	errors+=1
	push_error("NET27 role=%d %s"%[role,what])

func run():
	var args:=OS.get_cmdline_user_args()
	role=int(args[0])
	var arena:=int(args[1])
	var sea:=arena==7
	var nation:int=([7,8] if sea else [9,10])[role]
	var roster:Array=([[29,23,24,22,28],[31,26,27,25,30]] if sea else [[33,32,32,33],[34,35,35,34]])[role]
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	Engine.max_fps=60
	g.deployment(false)
	g.hard=false
	g.arena=arena
	g.time_limit=180
	g.points_mode=true
	g.friendly_fire=false
	g.budget=2
	g.own_side=nation
	g.mode="friends"
	var n=g.net
	if role==0:
		g.enemy_side=8 if sea else 10
		n.host("127.0.0.1","QA_0")
		n.choose_team(nation,roster,true)
	else:n.join_room("127.0.0.1","QA_1")
	var deadline:=Time.get_ticks_msec()+48000
	var last:=Time.get_ticks_msec()
	var choose_at:=0
	var begun:=false
	var called:=false
	var saw_own:=false
	var saw_foe:=false
	var struck:=false
	var stage:=0
	var wait:=0.
	var travelled:=0.
	var before:=Vector3.ZERO
	var done:=false
	var finish:=0
	while Time.get_ticks_msec()<deadline:
		await process_frame
		var now:=Time.get_ticks_msec()
		var dt:=minf(.0667,(now-last)/1000.)
		last=now
		n.poll()
		if n.state=="idle":
			check(false,"lost room "+n.status)
			break
		if n.state=="lobby":
			if role==0:
				if n.players.size()==2 and n.can_start():n.launch()
			else:
				var me=n.player(n.my_id)
				if not me or now<choose_at or me.ready:continue
				choose_at=now+350
				n.choose_team(nation,roster,me.nation==nation and me.roster==roster)
		elif n.state=="deploying":
			if not n.spawn_locked:
				check(g.insertion.position.is_finite(),"spawn picker")
				check(g.insertion.leads,"captain plans")
				g.insertion.use_plan(g,1+role*2)
				n.confirm_start()
		elif n.state=="battle":
			var m=n.match_room
			if not begun:
				begun=true
				g.time_limit=LENGTH
				before=g.hero.position
				check(g.arena_loaded==arena and (g.sea!=null)==sea,"wrong field")
				check(g.units.size()==roster.size()*2,"roster %d"%g.units.size())
				check(g.hero.profile==roster[0] and g.hero.naval==sea,"vehicle %d"%g.hero.profile)
				for u in g.units:check(u.naval==g.field.wet(u.position.x,u.position.z),"start surface %d"%u.profile)
				if role==0:g.ops.fires.ready.clear()
			travelled+=g.hero.position.distance_to(before) if g.hero.position.distance_to(before)<20. else 0.
			before=g.hero.position
			# The guest is on the far side and calls a mission by message.
			if not called and g.time>2.:
				called=true
				var ahead:float=-1. if role==0 else 1.
				var at:Vector3=g.hero.position+Vector3(0,0,ahead*(90. if sea else 60.))
				g.strike(at)
			for x in g.ops.fires.missions:
				if x.enemy:saw_foe=true
				else:saw_own=true
			n.advance(dt,.7 if g.time>1. and g.time<12. else 0.,.12,false,false,false,false)
			if g.under_fire>0.:struck=true
			# The opening plan runs on the host. Then either captain redirects one
			# squad, and the guest sees the result of its own request.
			var staff=g.ops.staff
			if stage==0 and g.time>1.5:
				stage=1
				check(staff.status(0).text==["推进 A → C","驻守 C"][role],"opening plan "+staff.status(0).text)
				check(staff.members(0)[0].stance==(1 if role==0 else 0) or role==1,"opening stance")
			elif stage==1 and g.time>3. and g.hero.alive:
				stage=2
				wait=g.time+2.5
				staff.select(staff.members(1))
				staff.scope=1
				g.ops.select_site(3)
				check(staff.issue(3),"squad order")
				staff.key(KEY_Z)
			elif stage==2 and g.time>wait:
				stage=3
				check(staff.status(1).text=="推进 D","squad order arrived "+staff.status(1).text)
				check(staff.status(1).stance!=(1 if role==0 else 0),"squad stance arrived %d"%staff.status(1).stance)
				if sea:check(g.ops.convoy.active and g.ops.convoy.stores.size()>=(0 if role==0 else 2),"sea control shared")
		if n.state=="result":
			if not done:
				done=true
				finish=now+900
				check(stage==3,"command stage %d"%stage)
				check(saw_own and saw_foe,"missions seen own=%s foe=%s"%[saw_own,saw_foe])
				check(travelled>6.,"vehicle did not move %.1f"%travelled)
				check(n.match_room.max_packet<1100,"packet %d"%n.match_room.max_packet)
				var where:={}
				for u in g.units:where[u.code]=[u.profile,roundi(u.position.x),roundi(u.position.z),u.alive]
				print("RESULT ",JSON.stringify({"role":role,"arena":arena,"score":g.ops.score,"packet":n.match_room.max_packet,"travel":roundi(travelled),"errors":errors,"units":where}))
			elif now>finish:break
	check(done,"timeout in "+n.state+" "+n.status)
	n.close()
	for name in [g.settings_file,g.checkpoint_file,n.prefs]:
		if FileAccess.file_exists(name):DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	for sound in g.sound.get_children():
		if sound is AudioStreamPlayer:sound.stop()
	g.queue_free()
	await create_timer(.4).timeout
	print("NET27 role=",role," arena=",arena," failures=",errors)
	quit(1 if errors else 0)
