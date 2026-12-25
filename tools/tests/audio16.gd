extends SceneTree
## Run with --headless --path game --script ../tools/tests/audio16.gd

func _initialize() -> void:
	call_deferred("_exercise")


func _exercise() -> void:
	var bank = preload("res://audio_bank.gd").new()
	root.add_child(bank)
	bank.setup()
	assert(bank._samples.size() == bank.GAIN.size() + bank.LOOP_IDS.size() + bank.VICTORY.size())
	var textures := {}
	for material in ["snow", "dirt", "wall", "ice", "wreck"]:
		var near = bank._voices[bank._cursor]
		bank.scenery(material, 1., -1.)
		assert(near.stream == bank._samples[material] and near.bus == bank._pans.front())
		textures[near.stream] = true
		var far = bank._voices[bank._cursor]
		bank.scenery(material, 240., 1.)
		bank.advance(.63)
		assert(bank._pending.size() == 1)
		bank.advance(.05)
		assert(bank._pending.is_empty() and far.stream == near.stream)
		assert(far.volume_db < near.volume_db and far.bus == bank._pans.back())
		assert(far.pitch_scale < near.pitch_scale)
	assert(textures.size() == 5)
	var airy = bank._voices[bank._local_cursor]
	bank.pass_by(-1., 0.)
	var snap = bank._voices[bank._local_cursor]
	bank.pass_by(1., 1.)
	assert(airy.stream == bank._samples.pass_far and snap.stream == bank._samples.pass_near)
	assert(airy.bus == bank._pans[1] and snap.bus == bank._pans.back())
	assert(snap.volume_db > airy.volume_db and snap.pitch_scale > airy.pitch_scale)
	assert(bank._duck > 0. and bank._duck < .7)
	bank.clear_pending()
	var click = bank._voices[bank._local_cursor]
	bank.dry_click()
	assert(click.stream == bank._samples.dry_click and bank._duck == 0.)
	var after = bank._local_cursor
	for i in 30:
		bank.advance(.01)
		bank.dry_click()
	assert(after == bank._local_cursor)
	bank.advance(.06)
	bank.dry_click()
	assert(after != bank._local_cursor)
	var takes := {}
	for i in 6:
		for j in 3:
			var local = bank._voices[bank._local_cursor]
			bank.cannon(i, 0., 0., true)
			var key := "close_%d" % i + ("_b" if j == 1 else "")
			assert(local.stream == bank._samples[key] and local.stream.stereo)
			takes[local.stream] = true
	assert(takes.size() == 12 and bank._voices.size() == 20)
	print("Audio 1.6 passed | 5 materials | directional flybys | dry click throttle | 12 alternating voices")
	# Let the audio mixer consume queued starts before releasing the voices.
	await create_timer(.2).timeout
	bank.queue_free()
	await create_timer(.2).timeout
	quit()
