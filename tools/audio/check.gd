extends SceneTree
## Run in the imported Godot project with --headless --script ../tools/audio/check.gd

func _initialize() -> void:
	call_deferred("_exercise")


func _exercise() -> void:
	var bank = load("res://audio_bank.gd").new()
	root.add_child(bank)
	bank.setup()
	bank.setup()
	assert(bank._samples.size() == bank.GAIN.size() + bank.LOOP_IDS.size())
	assert(bank._beds.size() == 6)
	assert(bank._voices.size() == 20)
	for p in bank._beds.values():
		assert(p.stream.loop_end > 6 * p.stream.mix_rate)
		assert(p.playing)
		p.seek(p.stream.get_length() - 0.025)
	for i in 120:
		bank.update(1.0/60.0, i / 120.0, i < 20, 1.0)
		if i < bank.GAIN.size():
			bank.play(bank.GAIN.keys()[i], -5, 1, (i % 9) * .25 - 1)
	await create_timer(0.5).timeout
	for p in bank._beds.values():
		assert(p.playing)
		assert(p.get_playback_position() < 2.0)
	var bus := AudioServer.get_bus_index(bank.MIX_BUS)
	var db := AudioServer.get_bus_peak_volume_left_db(bus, 0)
	print("Audio check passed. %d streams, 6 loop seams, %d cues. Mix bus dB " % [bank._samples.size(), bank.GAIN.size()], db)
	bank.queue_free()
	# The dummy backend releases playback handles after its next mix callback.
	await create_timer(0.16).timeout
	quit()
