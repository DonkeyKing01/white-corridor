extends SceneTree
## Run with --headless --path game --script ../tools/tests/audio15.gd

func _initialize() -> void:
	call_deferred("_exercise")


func _exercise() -> void:
	var bank = preload("res://audio_bank.gd").new()
	root.add_child(bank)
	bank.setup()
	assert(bank._samples.size() == bank.GAIN.size() + bank.LOOP_IDS.size() + bank.VICTORY.size())
	assert(bank._voices.size() == 20)
	var seen := {}
	for profile in 6:
		var local = bank._voices[bank._local_cursor]
		bank.cannon(profile, 5., -.7, true)
		assert(local.playing and local.bus == bank.MIX_BUS)
		assert(local.stream == bank._samples["close_%d" % profile])
		assert(local.stream.stereo)
		seen[local.stream] = true
		var slide = bank._voices[bank._local_cursor]
		bank.reload_stage(profile)
		assert(slide.stream == bank._samples.slide)
		bank.cannon(profile, 140., -1., false)
		bank.cannon(profile, 10., 1., false)
		assert(bank._pending.size() == 2)
		var near = bank._voices[bank._cursor]
		bank.advance(.05)
		assert(bank._pending.size() == 1)
		var away = bank._voices[bank._cursor]
		bank.advance(.4)
		assert(bank._pending.is_empty())
		var tone := "deep" if profile in [3, 5] else "mid"
		assert(near.stream == bank._samples["near_" + tone])
		assert(away.stream == bank._samples["away_" + tone])
		assert(near.bus == bank._pans.back() and away.bus == bank._pans.front())
		assert(near.volume_db > away.volume_db)
	assert(seen.size() == 6)
	for grade in 4:
		var local = bank._voices[bank._local_cursor]
		bank.contact(grade, 0., -.6, true)
		assert(local.stream == bank._samples["inside_%d" % grade])
		var remote = bank._voices[bank._cursor]
		bank.contact(grade, 180., .7, false)
		bank.advance(.25)
		assert(bank._pending.size() == 1)
		bank.advance(.26)
		assert(remote.stream == bank._samples["strike_%d" % grade])
	bank.clear_pending()
	bank.contact(3, 102., .55, false)
	bank.spatial("boom", 102., .55)
	bank.spatial("debris", 330., .22)
	bank.advance(.26)
	assert(bank._pending.size() == 3)
	bank.advance(.04)
	assert(bank._pending.size() == 1 and bank._pending.front().id == "debris")
	bank.advance(.8)
	assert(bank._pending.is_empty())
	var own = bank._voices[bank._local_cursor]
	bank.cannon(5, 0., 0., true)
	bank.play("win")
	for i in 150:
		bank.cannon(i%6, 432. - i*1.2, -.25, false)
	assert(bank._pending.size() == bank.QUEUE_LIMIT)
	bank.cookoff(70., .3)
	assert(bank._pending.size() == bank.QUEUE_LIMIT)
	var boom = bank._voices[bank._cursor]
	bank.advance(.22)
	assert(boom.stream == bank._samples.cookoff)
	bank.advance(.97)
	assert(bank._pending.is_empty())
	assert(own.stream == bank._samples.close_5_b)
	assert(bank._ending.stream == bank._samples.win)
	assert(bank._voices.size() == 20)
	bank.cookoff(130., .6)
	assert(bank._pending.size() == 1)
	bank.clear_pending()
	assert(bank._pending.is_empty())
	bank.play("loss")
	await create_timer(.5).timeout
	assert(bank._ending.playing and bank._ending.stream == bank._samples.loss)
	print("Audio 1.5 passed | 6 profiles | 4 interior + exterior cues | spatial delay | 150-event queue | round reset")
	# Let the audio mixer consume queued starts before releasing the voices.
	await create_timer(.2).timeout
	bank.queue_free()
	await create_timer(.2).timeout
	quit()
