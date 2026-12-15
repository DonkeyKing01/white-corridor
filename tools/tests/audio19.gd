extends SceneTree
## Run with --headless --path game --script ../tools/tests/audio19.gd

func _initialize() -> void:
	call_deferred("_exercise")


func _exercise() -> void:
	var bank = preload("res://audio_bank.gd").new()
	root.add_child(bank)
	bank.setup()
	var bed: AudioStreamPlayer = bank._beds.wind
	var title = bank._beds.theme.stream
	var slots = bank.get_child_count()
	for arena in [4, 5, 6, 0, 1, 2, 3]:
		bank.set_climate(arena)
		assert(bed == bank._beds.wind and bed.playing)
		assert(title == bank._beds.theme.stream and slots == bank.get_child_count())
		assert(bed.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
		assert(bed.stream.stereo)
		if arena >= 4:
			assert(bed.stream.get_length() > 30. and bed.stream.mix_rate == 16000)
			assert(bed.stream.resource_path == "res://audio/%s.wav" % bank.CLIMATE_BEDS[arena])
		else:
			assert(bed.stream == bank._samples.wind)
		bank.update(1., 0., false, 0.)
		var mixed = bed.volume_db
		assert(mixed > -24. and mixed < -22.)
		bank.set_climate(arena)
		assert(mixed == bed.volume_db)
		bed.seek(bed.stream.get_length() - .045)
		await create_timer(.23).timeout
		assert(bed.playing and bed.get_playback_position() < 1.)
		print("Audio 1.9 ", arena, " | ", bed.stream.resource_path, " | seam passed")
	bank.queue_free()
	await create_timer(.22).timeout
	quit()
