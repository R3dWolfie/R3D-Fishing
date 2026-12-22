extends RefCounted
## Sparks in play, with the prompts on screen: tools/shots.sh /folder sparks_kiln,sparks_hand,...
## sparks_kiln      a kiln running on sparks, and its grid
## sparks_hand      the same kiln with nothing to give it sparks
## sparks_jar       a jar: how full, the grid, what it feeds
## sparks_cable     hanging a cable: bubbles on the ends, the cable following the aim
## sparks_hung      the spark that runs along a cable just hung
## sparks_window    the kiln's window
## sparks_dusk      the workshop at dusk, lamps and station bulbs lit
## sparks_bulbs     the kiln and saw bench wearing their bulbs

const DECK := Vector3(7.5, 1.3, -49.5)


static func take(bot: Bot, only: PackedStringArray) -> void:
	var world := bot.world
	var b := world.base
	Net.play_solo()
	bot.open_test_ideas()
	world.lurker._calm = 99999.0
	Save.tools = ["rod", "axe", "pick", "hammer", "can"]
	Save.pack = {"plank": 40, "copper": 30, "rope": 10, "glass": 10, "copper_ore": 12, "wood": 20}
	for x in range(1, 5):
		for z in range(-18, -14):
			b._add(b._next_id, "floor", Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}, false)
	var copper := _recipe("kiln", "copper")
	var kiln := _stand(b, "kiln", Vector3(6.0, 1.3, -51.0), 0.0, {"queue": [copper, copper, copper], "left": 7.0})
	_stand(b, "sawbench", Vector3(10.0, 1.3, -51.2), 0.0, {"queue": [_recipe("sawbench", "plank"), _recipe("sawbench", "plank")], "left": 3.0})
	var jar := _stand(b, "spark_jar", Vector3(3.6, 1.3, -48.6), 0.0, {"sparks": 128.0})
	var crank := _stand(b, "hand_crank", Vector3(3.8, 1.3, -51.4), 0.0)
	_stand(b, "petal_lamp", Vector3(8.6, 1.3, -48.2), 0.0)
	_stand(b, "printer", Vector3(11.6, 1.3, -47.4), -PI / 2, {"queue": [_recipe("printer", "vase")], "left": 9.0})
	var post := _stand(b, "wire_post", Vector3(8.2, 1.3, -47.0), 0.0)
	world.clock.set_process(false)
	Settings.put("tips", false)
	await bot.wait(1.5)

	await _look(bot, only, "sparks_kiln", Vector3(6.6, 1.3, -48.3), Vector3(6.0, 2.0, -51.0), 0.3)
	await _look(bot, only, "sparks_bulbs", Vector3(8.4, 1.3, -48.0), Vector3(8.2, 1.4, -51.3), 0.3)
	await _look(bot, only, "sparks_jar", Vector3(5.6, 1.3, -47.2), b.pieces[jar].pos + Vector3.UP * 0.7, 0.3)
	if "sparks_window" in only:
		await _look(bot, only, "", Vector3(6.6, 1.3, -48.3), Vector3(6.0, 2.0, -51.0), 0.3)
		bot.main.hud.panels.open("station", kiln)
		await bot.wait(0.5)
		await bot.call("snap", "sparks_window")
		bot.main.hud.panels.close()
	if "sparks_cable" in only:
		Clock.now = Clock.DAY * 0.36
		bot.me().hold("hammer")
		bot.me().hands.builder.choose("power_cable")
		bot.me().set_physics_process(true)
		bot.me().teleport(Vector3(1.9, 1.3, -50.0))
		bot.me().hands.builder._wire_from = jar
		bot.face(b.pieces[post].pos + Vector3.UP * 1.9)
		await bot.wait(0.7)
		await bot.call("snap", "sparks_cable")
		bot.face(Vector3(9.5, 2.6, -45.0))
		await bot.wait(0.5)
		await bot.call("snap", "sparks_cable_free")
		bot.face(b.pieces[post].pos + Vector3.UP * 1.9)
		await bot.wait(0.3)
		b.power.connect_ends(jar, post)
		await bot.wait(0.32)
		await bot.call("snap", "sparks_hung")
		bot.me().hands.builder.choose("")
		bot.me().hold("rod")
	if "sparks_dusk" in only:
		await _look(bot, only, "sparks_dusk", Vector3(13.6, 1.3, -44.6), Vector3(6.5, 1.6, -50.6), Clock.NIGHT_AT - 0.015, 1.2)
	# Nothing gives the kiln sparks now.
	for id: int in [jar, crank]:
		b._remove(id)
	b.power.invalidate()
	await bot.wait(1.5)
	await _look(bot, only, "sparks_hand", Vector3(6.6, 1.3, -48.3), Vector3(6.0, 2.0, -51.0), 0.3)


static func _look(bot: Bot, only: PackedStringArray, title: String, from: Vector3, to: Vector3, time: float, settle := 0.7) -> void:
	if title and title not in only:
		return
	Clock.now = Clock.DAY * time
	bot.me().hold("rod")
	bot.me().set_physics_process(true)
	bot.me().teleport(from)
	bot.me().velocity = Vector3.ZERO
	bot.face(to)
	await bot.wait(settle)
	if title:
		await bot.call("snap", title)


static func _stand(b: Base, kind: String, at: Vector3, yaw: float, data := {}) -> int:
	var why := b.why_not(kind, Vector3i.ZERO, 0, at, yaw)
	if why:
		print("sparks: %s at %v: %s" % [kind, at, why])
	var id: int = b._next_id
	b._add(id, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	return id


static func _recipe(at: String, gives: String) -> String:
	for r: Dictionary in Items.RECIPES:
		if r.at == at and r.gives == gives:
			return StationJobs.id_of(r)
	return ""
