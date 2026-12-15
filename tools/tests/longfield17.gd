extends SceneTree
## Headless stress test for the three field layouts, independent of combat.
## --headless --path game --script ../tools/tests/longfield17.gd

const LAYOUTS := ["field", "valley", "eastern"]
const SAMPLE_COUNT := 104000

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for layout in LAYOUTS:
		var field = load("res://%s.gd" % layout).new()
		root.add_child(field)
		field.setup()
		var bounds: AABB = field.tracks.custom_aabb
		var size: Vector2 = field.EXTENT if layout == "field" else field.LIMITS
		var count := get_node_count()
		var limit: int = field.TRACK_CAPACITY
		assert(limit == 2600 and field.tracks.instance_count == limit)
		assert(field.tracks.visible_instance_count == 0)
		var route := PackedVector3Array()
		for i in 1024:
			var x := size.x * sin(TAU*i/1024.)
			var z := size.y * cos(3.*TAU*i/1024.)
			route.append(field.pos(x,z))
			assert(bounds.has_point(route[i]))
		for x in [-size.x, size.x]:
			for z in [-size.y, size.y]:
				assert(bounds.has_point(field.pos(x,z)))
		for i in range(limit >> 1):
			field.stamp(route[i%1024], Basis.IDENTITY)
			assert(field.tracks.visible_instance_count == 2*(i+1))
		assert(field.printed == 0)
		var before := int(Performance.get_monitor(Performance.MEMORY_STATIC))
		for i in SAMPLE_COUNT:
			field.stamp(route[i%1024], Basis.IDENTITY)
			if i%1000 == 0:
				assert(field.tracks.visible_instance_count == limit)
				assert(field.printed == 2*(i+1)%limit)
		var delta := int(Performance.get_monitor(Performance.MEMORY_STATIC)) - before
		assert(field.printed == 0 and field.tracks.instance_count == limit)
		var fence = field.fences
		for cycle in 2:
			for timber in fence._timbers:
				field.crush(timber.a)
				assert(fence._chips.size() <= fence.MAX_CHIPS)
			assert(fence._used <= fence._beams.instance_count)
			for _j in 120:
				fence._process(1./60.)
			assert(fence._flying.is_empty() and fence._chips.is_empty())
			assert(not fence.is_processing())
			field.restore_fences()
			assert(fence._used == fence._timbers.size())
		assert(get_node_count() == count)
		# Same two properties reset by battle.prepare().
		field.printed = 0
		field.tracks.visible_instance_count = 0
		field.stamp(route[0], Basis.IDENTITY)
		assert(field.printed == 2 and field.tracks.visible_instance_count == 2)
		print(layout, " | ", SAMPLE_COUNT, " samples after capacity | memory delta ", delta,
				" bytes | ", count, " nodes stable | ", fence._timbers.size(), " fence pieces reset")
		field.free()
		await process_frame
	print("Long field checks passed")
	quit()
