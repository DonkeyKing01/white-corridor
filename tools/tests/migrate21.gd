extends SceneTree
## Exercise the real settings reader and deployment on a private 2.0 profile.
const F=preload("res://fleet.gd")
const Book=preload("res://chapters.gd")
class Fixture extends "res://main.gd":
	func _init():
		settings_file="user://test-v21-%s-%s.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	func load_checkpoint():pass
	func write_checkpoint():pass

var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,why:String):
	if ok:return
	errors+=1
	push_error(why)

func run():
	var game=Fixture.new()
	var old=ConfigFile.new()
	old.set_value("play","free_setup",{"own":1,"enemy":2,"manual":true,"friendly":true,"home":[20,19,3,20,2],"away":[19,20],"profile":20,"fun":true,"budget":2})
	old.set_value("play","chapters",{"2":2})
	old.set_value("play","eastern_profile",6)
	check(old.save(game.settings_file)==OK,"private settings write")
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	for i in 4:await process_frame
	check(game.eastern_choice==6 and game.completed(2)==2,"original chapter or eastern seat changed")
	game.deployment(false)
	check(game.manual_enabled and game.friendly_fire and game.free_profile==19,"legacy toggles/driver")
	check(game.roster_own==[19,3,2] and game.roster_enemy==[4],"legacy order and empty team fallback")
	check(not game.free_setup.has("fun"),"obsolete key")
	game.save_settings()
	game.free_setup.clear()
	game.load_settings()
	game.deployment(false)
	check(game.roster_own==[19,3,2] and game.roster_enemy==[4],"new settings persistence")
	game.open_menu()
	game.east=true
	for id in F.EAST:
		game.eastern_choice=id
		game.save_settings()
		game.eastern_choice=-1
		game.load_settings()
		check(game.eastern_choice==id and game.german()==(id in F.pool(1)),"classic side "+str(id))
	game.eastern_choice=20
	game.save_settings()
	game.load_settings()
	check(game.eastern_choice==4,"classic unsupported vehicle")
	game.east=false
	game.campaign=true
	game.manual_unlimited=false
	var cases=0
	for side in F.GROUPS.size():
		for ch in Book.count(side):
			var m=Book.get_mission(side,ch)
			game.own_side=side
			game.chapter=ch
			game.enemy_side=m.enemy
			game.budget=m.budget
			game.roster_seed=194400+side*10+ch
			for seat in [-1]+F.pool(side):
				game.free_profile=seat
				game.draft()
				check(game.legal_team(game.roster_own,side) and game.legal_team(game.roster_enemy,m.enemy),m.kind+" invalid mission formation")
				check(seat<0 or game.roster_own[0]==seat,m.kind+" lost driver")
				cases+=1
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(game.settings_file))==OK,"private profile cleanup")
	game.checking=true
	game.loaded=false
	for player in game.sound.get_children():
		if player is AudioStreamPlayer:player.stop()
	game.Unit.contact_cache.clear()
	game.queue_free()
	await create_timer(.28).timeout
	print("MIGRATE21 | old mixed team, reload, 7 eastern seats, ",cases," mission rosters | errors=",errors)
	quit(int(errors>0))
