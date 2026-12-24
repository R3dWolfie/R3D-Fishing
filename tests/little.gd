extends Bot
## tools/test.sh little: the three odd orange fish. So far only how they're built.


func _ready() -> void:
	await start()
	_shapes()
	await _bodies()
	finish()


func _shapes() -> void:
	var metres := [0.5, 2.5, 6.0, 12.0, 18.0]
	var eyes := [2, 2, 4, 10, 10]
	for i in 5:
		var shape := LittleShape.new(i)
		var skin := LittleModel.skin(shape)
		var fins := LittleModel.fins(shape, LittleModel.COATS.bold)
		var nose := skin.get_aabb().position.z
		var tail := 0.0
		var sound := true
		for mesh: ArrayMesh in [skin, fins, LittleModel.eyes(shape), LittleModel.side_fin(shape, 1.0)]:
			var parts := mesh.surface_get_arrays(0)
			for n: Vector3 in parts[Mesh.ARRAY_NORMAL]:
				sound = sound and n.is_finite() and absf(n.length() - 1.0) < 0.01
			for v: Vector3 in parts[Mesh.ARRAY_VERTEX]:
				sound = sound and v.is_finite()
				tail = maxf(tail, v.z)
		check(sound, "size %d has no holes in its sums" % i)
		check(absf(tail - nose - metres[i]) < metres[i] * 0.12, "and is about %.1f m long (%.2f)" % [metres[i], tail - nose])
		check(shape.eyes().size() * 2 == eyes[i], "with %d eyes" % eyes[i])
	var last := 0.0
	var steady := true
	for i in 41:
		var long := LittleShape.new(i * 0.1).long
		steady = steady and long > last
		last = long
	check(steady, "it gets a little longer every step of the way")


func _bodies() -> void:
	for who: String in LittleModel.WHO:
		var one := LittleBody.new()
		world.add_child(one)
		one.setup(who, 0.0)
		one.global_position = Vector3(0, 40, 0)
		one.straighten()
		for i in 60:
			one.global_position += Vector3(0.02, 0, 0)
			one.follow(0.016)
		check(one.spot(1.0).distance_to(one.spot(0.0)) < one.shape.long and one.spot(1.0).is_finite(), who + ": the tail comes along")
		one.rest(2.7, 0.0, 1.0)
		var low := INF
		for i in 9:
			var t := i / 8.0
			low = minf(low, one.spot(t).y - one.global_position.y + one.height())
		check(low > -0.02, who + ": lies on what it lies on, not in it (%.3f)" % low)
		await get_tree().process_frame
		one.queue_free()
	check(world.lurker._body.shape.long == 18.0, "the big one is the length it always was")
