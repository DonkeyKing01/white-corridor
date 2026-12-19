extends SceneTree
## Exercise the intercom in a real, local game process. Use isolated preferences.
class Fixture extends "res://main.gd":
	func _init():
		settings_file="user://qa-crew-%d.cfg"%OS.get_process_id()
	func load_checkpoint():pass
	func write_checkpoint():pass
	func _notification(_what):pass

var checks=0
var failed=0
var g
var c
var heard=[]

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failed+=1
		push_error("Crew "+label)

func tick(seconds:float):
	while seconds>0.:
		var dt=minf(.04,seconds)
		c.monitor(g,dt)
		seconds-=dt

func _initialize():run.call_deferred()

func run():
	g=Fixture.new()
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	c=g.sound.crew
	c.spoken.connect(func(id):heard.append(id))
	for line in c.voices:
		check(c.voices[line] and c.voices[line].get_length()>0.,line)
	for id in c.sounds:
		check(c.sounds[id] and c.sounds[id].get_length()>0.,id)
	g.mode="settings"
	check(g.choices().slice(8)==["乘员语音","语音字幕","返回"],"settings order")
	g.choose(8,-1)
	g.choose(9,1)
	check(c.speech_volume==70 and not c.subtitles,"settings edit")
	g.save_settings()
	g.crew_volume=20
	g.crew_captions=true
	g.load_settings()
	check(c.speech_volume==70 and not c.subtitles,"settings persist")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.settings_file))
	g.mode="play"
	c.configure(0,true)
	var h=g.hero
	for profile in g.FleetData.MASS.size():
		h.configure(profile)
		h.speed=2.
		c.reset()
		tick(.10)
		check(c.seat==h and c.previous.profile==profile and c.rev>0.,"drive %d"%profile)
		g.sound.cannon(profile,0.,0.,true)
		tick(.25)
		check(c.current in ["fire","fire_b"] and c.caption!="" and not c.radio.playing,"silent captions %d"%profile)
		g.sound.clear_pending()
		check(c.pending.is_empty() and c.caption=="" and c.seat==null,"reset %d"%profile)
	h.speed=0.
	h.configure(0)
	c.configure(80,true)
	tick(.8)
	check(c.current in ["ready","ready_b"] and c.radio.playing,"ready")
	h.danger_left=3.
	tick(.1)
	check(c.current=="alarm","alarm priority")
	h.danger_left=0.
	tick(.2)
	check(c.current=="safe","all clear")
	var old=c.clock
	g.mode="pause"
	tick(.2)
	check(c.frozen and c.clock==old and c.radio.stream_paused,"solo pause")
	g.net.state="battle"
	tick(.1)
	check(not c.frozen and c.clock>old,"multiplayer pause")
	g.mode="play"
	h.configure(3)
	tick(.1)
	check(c.previous.profile==3 and c.pending.size()<=1 and c.current=="","swap clears stale voice")
	h.wear=[0,0,3,0]
	tick(.25)
	check(c.current=="left","broken track")
	h.wear=[0,0,0,0]
	tick(.2)
	check(c.current=="repair","repaired")
	h.alive=false
	tick(.1)
	check(c.current=="lost" and c.pending.is_empty(),"destroyed")
	h.alive=true
	tick(.8)
	check(c.current=="return","respawn")
	c.configure(0,false)
	c.confirmation(3,true)
	tick(.5)
	check(c.current=="" and c.pending.is_empty() and not c.radio.playing,"disabled")
	g.net.state="idle"
	for player in g.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	g.queue_free()
	var drain=Time.get_ticks_msec()+520
	while Time.get_ticks_msec()<drain:await process_frame
	print("CREW3 checks=",checks," failed=",failed," messages=",heard.size())
	quit(1 if failed else 0)
