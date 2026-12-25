extends SceneTree
## Run with --headless --path game --script ../tools/tests/audio17.gd

func _initialize() -> void:
	call_deferred("_exercise")


func _exercise() -> void:
	var bank = preload("res://audio_bank.gd").new()
	root.add_child(bank)
	bank.setup()
	assert(bank._samples.size() == bank.GAIN.size() + bank.LOOP_IDS.size() + bank.VICTORY.size())
	var takes := {}
	for j in 3:
		for i in 7:
			var local = bank._voices[bank._local_cursor]
			bank.cannon(i, 0., 0., true)
			var key := "close_%d" % i + ("_b" if j == 1 else "")
			assert(local.stream == bank._samples[key] and local.stream.stereo)
			assert(local.playing and local.bus == bank.MIX_BUS)
			assert(local.volume_db > -5.0 and local.volume_db < -2.9)
			takes[local.stream] = true
	assert(takes.size() == 14)
	var slide = bank._voices[bank._local_cursor]
	bank.reload_stage(6)
	assert(slide.stream == bank._samples.slide and slide.playing)
	bank.cannon(6, 24., -.9, false)
	bank.cannon(6, 174., .9, false)
	var near = bank._voices[bank._cursor]
	bank.advance(.1)
	assert(near.stream == bank._samples.near_deep and near.bus == bank._pans.front())
	var far = bank._voices[bank._cursor]
	bank.advance(.4)
	assert(far.stream == bank._samples.away_deep and far.bus == bank._pans.back())
	assert(far.volume_db < near.volume_db and bank._pending.is_empty())
	assert(bank._voices.size() == 20)
	print("Audio 1.7 passed | 7 profiles | 14 stereo takes | StuG III G reload + near/far | 20 voices")
	# Let the audio mixer consume queued starts before releasing the voices.
	await create_timer(.2).timeout
	bank.queue_free()
	await create_timer(.2).timeout
	quit()
