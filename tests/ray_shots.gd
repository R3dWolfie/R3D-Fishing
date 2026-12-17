extends RefCounted
## Ray pictures use the real paths, with the clock held while the camera settles.

static func take(bot: Bot, only: PackedStringArray) -> void:
	var world := bot.world
	var life := world.sealife
	Net.play_solo()
	world.lurker._calm = 99999.0
	world.clock.set_process(false)
	life.set_physics_process(false)
	world.shoal.set_physics_process(false)
	bot.me().set_physics_process(false)
	bot.me().swimming = true
	Controls.clean = true
	bot.main.hud.hide()
	bot.me()._shadow.hide()
	Settings.put("pixels", 420 if Array(only).any(func(title: String) -> bool: return title.begins_with("ray_sting") or title.ends_with("_ride")) else 600)
	Settings.put("fov", 72.0)
	Settings.put("shadows", 1)
	for plan: Array in [
			["ray_manta_1", 0, 0, Vector2(146.8, -12.1), Vector3(-0.25, 0.36, -0.90)],
			["ray_manta_2", 1, 1, Vector2(-89, 97), Vector3(0.47, 0.55, -0.72)],
			["ray_manta_3", 2, 2, Vector2(124, 170), Vector3(-0.47, 0.58, -0.70)],
			["ray_manta_4", 4, 3, Vector2(236, 55), Vector3(0.70, 0.40, -0.57)],
			["ray_manta_5", 7, 2, Vector2(-350, -54), Vector3(-0.38, 0.49, -0.78)]]:
		if plan[0] not in only:
			continue
		var b := life.beasts[int(plan[1])]
		var chosen := 1
		while RayLook.wild(b.id, chosen, false).pattern != int(plan[2]):
			chosen += 1
		var now := _passing(life, b, plan[3], chosen, -12.3 if b.id == 0 else -6.0)
		_stage(life, now)
		var at := life.pose(b, now)
		var aim := at.origin + at.basis.z * (b.span() * 0.12)
		var camera := at * (Vector3(plan[4]) * b.span())
		camera.y = minf(-0.58, camera.y)
		await _photo(bot, plan[0], camera, aim)

	var giant := life.beasts[9]
	var day := 1
	while not RayLook.wild(giant.id, day, false).giant:
		day += 1
	var now := _passing(life, giant, Vector2(124, -75), day)
	_stage(life, now)
	var at := life.pose(giant, now)
	if "ray_giant" in only:
		var swimmer := Critter.new()
		swimmer.look = Wardrobe.of_animal("otter")
		swimmer.swimming = true
		swimmer.position = at * Vector3(-giant.span() * 0.42, 0.55, -giant.span() * 0.17)
		swimmer.look.wear["top"] = ["tshirt", 9]
		world.add_child(swimmer)
		var camera := at * (Vector3(-0.29, 0.39, -0.64) * giant.span())
		camera.y = minf(-0.8, camera.y)
		swimmer.look_at(camera, Vector3.UP)
		await _photo(bot, "ray_giant", camera, at.origin + at.basis.z * giant.span() * 0.12)
		swimmer.queue_free()
	if "ray_giant_ride" in only:
		now = _ride_time(life, giant)
		_stage(life, now)
		at = life.pose(giant, now)
		bot.me().teleport(life.seat(giant))
		bot.me().hold_on(giant)
		bot.me().set_physics_process(true)
		Settings.put("fov", 92.0)
		bot.face(at * Vector3(-giant.span() * 0.26, -0.03, -giant.span() * 0.32))
		await _settle(bot)
		bot.check(bot.me().riding == giant, "giant picture uses the real riding seat")
		await bot.call("snap", "ray_giant_ride")
		Settings.put("fov", 72.0)
		bot.me().let_go()
		bot.me().set_physics_process(false)

	for plan: Array in [
			["ray_sting_buried", 0, 45.0, false, Vector3(-0.14, 0.80, -0.57)],
			["ray_sting_gliding", 1, 21.0, false, Vector3(0.62, 0.69, -0.61)],
			["ray_sting_big", 7, 20.0, true, Vector3(-0.37, 0.65, -0.66)]]:
		if plan[0] not in only:
			continue
		var b := life.beasts[Sealife.STING_START + int(plan[1])]
		day = 1
		while not _sting_picture_card(RayLook.wild(b.id, day, true), bool(plan[3]), plan[0]):
			day += 1
		now = (float(day) - 0.68) * Clock.DAY
		now += fposmod(float(plan[2]) - b.sting.progress(now), StingRay.CYCLE)
		_stage(life, now)
		at = life.pose(b, now)
		var camera := at * (Vector3(plan[4]) * maxf(1.0, b.span()))
		camera.y = minf(-0.5, camera.y)
		await _photo(bot, plan[0], camera, at.origin + at.basis.z * b.span() * 0.15)


static func _sting_picture_card(card: RayLook, large: bool, title: String) -> bool:
	if large:
		return card.span > 2.8 and card.pattern == 1
	if title == "ray_sting_gliding":
		return card.span < 1.8 and card.span > 1.10 and card.pattern == 0
	return card.span < 1.7 and card.span > 1.0


static func _ride_time(life: Sealife, giant: Sealife.Beast) -> float:
	var best := INF
	var picked := Clock.now
	for day in range(1, 73):
		if not RayLook.wild(giant.id, day, false).giant:
			continue
		for i in 105:
			var now := (day - 0.82) * Clock.DAY + i * Clock.DAY * 0.0035
			var at := life.pose(giant, now)
			var distance := RayRoutes.flat(at.origin).distance_to(Vector2(124, -77))
			var score := absf(at.origin.y + 5.2) * 16.0 + distance * 0.25 + absf(Clock.sun(now) - 0.98) * 20.0
			if score < best:
				picked = now
				best = score
	return picked


static func _passing(life: Sealife, b: Sealife.Beast, target: Vector2, day: int, depth := -6.0) -> float:
	var best := INF
	var picked := (float(day) - 0.7) * Clock.DAY
	for i in 143:
		var now := (float(day) - 0.82) * Clock.DAY + i * Clock.DAY * 0.00245
		var pose := life.pose(b, now)
		var ground := life.world.terrain.height(pose.origin.x, pose.origin.z)
		var score := RayRoutes.flat(pose.origin).distance_to(target) + absf(pose.origin.y - depth) * 5.0
		score += maxf(0.0, 1.0 - pose.basis.y.y) * 45.0 + maxf(0.0, ground - pose.origin.y + 2.0) * 17.0
		if score < best:
			picked = now
			best = score
	return picked


static func _stage(life: Sealife, now: float) -> void:
	Clock.now = now
	life._day_look(Clock.day())
	life._sample(now)


static func _photo(bot: Bot, title: String, camera: Vector3, subject: Vector3) -> void:
	bot.me().teleport(camera - Vector3.UP * Player.EYE)
	bot.me().swimming = true
	bot.me().velocity = Vector3.ZERO
	bot.face(subject)
	await _settle(bot)
	await bot.call("snap", title)


static func _settle(bot: Bot) -> void:
	for i in 2:
		await bot.get_tree().process_frame
