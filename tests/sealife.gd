extends "res://tests/base.gd"
## Manta rays and company: they keep off the ground, look the same to everyone, and
## carry you. Run with: tools/test.sh sealife


func _ready() -> void:
	await start()
	b = world.base
	Net.play_solo()
	await wait(0.4)
	var life := world.sealife
	var low := INF
	var worst := ""
	var above := 0
	var fastest := 0.0
	var same := true
	for beast in life.beasts:
		for i in 400:
			var t := i * 7.3
			var at := life.pose(beast, t).origin
			var gap := at.y - world.terrain.height(at.x, at.z)
			if gap < low:
				low = gap
				worst = "%s at %v" % [beast.kind, at]
			above += int(at.y > -0.8)
			var d := at.distance_to(life.pose(beast, t + 0.1).origin) / 0.1
			fastest = maxf(fastest, d)
			same = same and at.is_equal_approx(life.pose(beast, t).origin)
	check(life.beasts.size() == 16 and low > 1.0 and above == 0, "%d of them never touch the ground (closest %.1f m, %s) or leave the water" % [life.beasts.size(), low, worst])
	check(fastest < 9.0 and same, "they don't jump (fastest %.1f m a second)" % fastest)
	var manta := life.beasts[0]
	Save.food = 100.0
	me().oxygen = Save.tank_seconds()
	me().teleport(life.seat(manta) + Vector3(0, 1.4, 0))
	await wait(0.2)
	check(life.near(me().eye()) != null and me().hands.prompt == "E  Hold on to the manta ray", "close enough to hold on: %s" % me().hands.prompt)
	await tap("interact")
	var from := me().global_position
	var best := 0.0
	for i in 8:
		await wait(0.5)
		best = maxf(best, me().global_position.distance_to(life.seat(manta)))
	check(me().riding == manta and best < 1.6 and from.distance_to(me().global_position) > 8.0, "carried %.0f m in four seconds, never more than %.1f m off" % [from.distance_to(me().global_position), best])
	var air := me().oxygen
	await wait(1.0)
	check(me().oxygen < air, "air still counts")
	await tap("interact")
	await wait(0.6)
	check(me().riding == null and me().swimming and not world.is_rock(me().global_position), "and let go")
	me().hold_on(manta)
	me().black_out("test")
	await wait(0.3)
	check(me().riding == null, "passing out lets go too")
	await wait(3.0)
	check(not me().frozen, "and you wake up")
	await _companion()
	Net.leave()
	await wait(0.2)
	finish()



func _companion() -> void:
	world.lurker._calm = 999.0
	Save.food = 100.0
	Save.tank_level = 2
	me().oxygen = Save.tank_seconds()
	Save.bag = [{"species": 0, "weight": 0.9, "value": 1}, {"species": 1, "weight": 0.2, "value": 30},
		{"species": 0, "weight": 0.5, "value": 4}, {"species": 0, "weight": 3.0, "value": 5}]
	for i in 3:
		var beast := world.sealife.beasts[i]
		me().teleport(beast.node.global_position - Vector3.UP * 0.8)
		await wait(0.12)
		if i == 0:
			check(me().hands.prompt == "E  Hold on    B  Give it a fish", "gifting shares the wild ride prompt")
		await tap("bait")
		if i == 0:
			check(Save.bag.size() == 3 and Save.bag[1].weight == 0.5, "the lightest fish was picked")
			Save.store()
			Save.fish_gifts = 0
			Save.load_file()
			check(Save.fish_gifts == 1, "gifts are saved before adoption")
	var friend := me().companion
	check(friend != null and Save.bag.size() == 1 and world.sealife.gone.keys() == [2], "three gifts to different mantas tame the last one")
	if friend == null:
		return
	check(not world.sealife.beasts[2].node.visible and Save.companion.kind == "manta", "the wild manta leaves its route")
	var other := world.sealife.beasts[0]
	me().teleport(other.node.global_position - Vector3.UP * 0.8)
	await wait(0.15)
	await tap("bait")
	check(Save.bag.size() == 1 and world.sealife.gone.size() == 1, "a second friend would be jealous")
	var water := Vector3(39, -8, -88)
	me().teleport(water)
	friend.global_position = water + Vector3(7, -1, 4)
	var from := friend.global_position
	check(await until(func() -> bool: return friend.global_position.distance_to(from) > 2.0 and friend.global_position.distance_to(me().global_position) < 7.0, 6.0), "companion glides after its owner")
	friend.global_position = water + Vector3(94, 0, 0)
	await tap("call")
	check(await until(func() -> bool: return friend.global_position.distance_to(me().global_position) < Companion.REACH, 5.0), "call brings it from over 60 m away")

	me().teleport(water)
	friend.global_position = water - Vector3.UP * Companion.DROP
	friend.heading = Vector3.FORWARD
	me().yaw = 0.0
	me().pitch = 0.0
	await tap("interact")
	check(friend.mounted, "E mounts your companion")
	if not friend.mounted:
		return
	me().oxygen = 100.0
	await wait(1.0)
	var ridden_air := 100.0 - me().oxygen
	await tap("interact")
	me().oxygen = 100.0
	await wait(1.0)
	var usual_air := 100.0 - me().oxygen
	check(not friend.mounted and absf(ridden_air / usual_air - 0.6) < 0.04, "riding uses %.0f percent of normal air" % (100.0 * ridden_air / usual_air))
	await _mount_at(water, Vector3.FORWARD)
	press("forward")
	await wait(0.3)
	var start_speed := me().velocity.length()
	await wait(1.8)
	var normal := me().velocity.length()
	press("sprint")
	await wait(1.4)
	var fast := me().velocity.length()
	var was := friend.heading
	press("right")
	await wait(0.5)
	var angle := rad_to_deg(was.angle_to(friend.heading))
	check(start_speed < 3.0 and absf(normal - 7.0) < 0.2 and absf(fast - 12.0) < 0.2, "glider builds speed, %.1f m/s normal and %.1f m/s fast" % [normal, fast])
	check(angle > 12.0 and angle < 43.0 and absf(friend.bank) > 0.1, "steers in a banked %.0f degree arc" % angle)
	let_go()
	press("back")
	await wait(1.6)
	check(me().velocity.length() < 0.15, "back brakes to a stop")
	let_go()
	await tap("up")
	check(not friend.mounted, "a jump tap gets off")

	var floor_y := world.terrain.height(water.x, water.z)
	await _mount_at(Vector3(water.x, floor_y + 6.0, water.z), Vector3.FORWARD)
	press("down")
	await wait(2.0)
	let_go()
	var gap := friend.global_position.y - world.terrain.height(friend.global_position.x, friend.global_position.z)
	check(friend.mounted and gap > 1.43 and not world.is_rock(me().global_position), "keeps %.2f m clear of the sea floor" % gap)

	var rock := StaticBody3D.new()
	rock.collision_layer = World.ROCK
	rock.position = water + Vector3.FORWARD * 13.0
	var solid := CollisionShape3D.new()
	var wall := BoxShape3D.new()
	wall.size = Vector3(16, 8, 2)
	solid.shape = wall
	rock.add_child(solid)
	world.add_child(rock)
	await _mount_at(water, Vector3.FORWARD)
	press("forward")
	await wait(3.5)
	let_go()
	check(friend.mounted and me().global_position.z > rock.position.z + 1.0, "a solid rock wall stops the ride")
	rock.queue_free()

	await _mount_at(Vector3(45, -5.8, -101), Vector3.FORWARD)
	press("forward")
	press("sprint")
	await wait(1.6)
	press("up")
	var leapt := await until(func() -> bool: return friend.airborne, 3.0)
	press("up", false)
	let_go()
	var peak := 0.0
	if leapt:
		while friend.airborne:
			peak = maxf(peak, friend.global_position.y - Ocean.height(friend.global_position.x, friend.global_position.z))
			await get_tree().physics_frame
	check(leapt and peak > 2.0 and peak < 3.5 and friend.mounted, "leaps %.1f m and lands still mounted" % peak)

	var mouth: PackedVector3Array = world.caves.runs[9]
	var enter := (mouth[-2] - mouth[-1]).normalized()
	var outside := mouth[-1] - enter * 5.0
	var warnings: Array[String] = []
	me().angler.message.connect(func(line: String) -> void: warnings.append(line))
	await _mount_at(outside, enter)
	press("forward")
	await wait(4.0)
	let_go()
	check(friend.mounted and not world.caves.is_inside(friend.global_position) and warnings.has("Too tight in here for it"), "stops outside the real cave mouth (%v, speed %.1f, mounted %s)" % [friend.global_position, me().velocity.length(), friend.mounted])
	Save.companion.name = "Kite"
	Save.companion.body = 3
	Save.companion.lights = 1
	world.share_companion()
	Save.store()
	Net.leave()
	await wait(0.1)
	Save.companion = {}
	Save.load_file()
	check(Save.companion.get("name") == "Kite" and Save.companion.get("body") == 3 and Save.profile().companion.lights == 1, "name and colours survive save and load")
	var kept := Save.profile()
	Save.lend({})
	var separate := Save.companion.is_empty()
	Save.come_home()
	Save.lend(kept)
	check(separate and Save.companion.get("name") == "Kite", "server packs keep their own companion")
	Save.come_home()
	Save.world_slot = 2
	Net.play_solo()
	await wait(0.4)
	check(me().companion != null and me().companion.data.name == "Kite" and world.sealife.gone.is_empty(), "companion comes to another world and wild routes reset there")
	if me().companion != null:
		check(await until(func() -> bool:
			var c := me().companion
			return c.open_water(c.global_position) and c._shore.is_finite() and c.global_position.distance_to(c._shore) < 9.0, 5.0), "waits in water while its owner stands on the pier")
		await _turtle(water)
		await _companion_panel()


func _mount_at(at: Vector3, heading: Vector3) -> void:
	me().teleport(at)
	var friend := me().companion
	friend.global_position = at - Vector3.UP * Companion.DROP
	friend.heading = heading
	face(me().eye() + heading)
	await tap("interact")


func _turtle(water: Vector3) -> void:
	Save.companion = Companion.tidy({"kind": "turtle"})
	world.share_companion()
	await _mount_at(water, Vector3.FORWARD)
	press("forward")
	await wait(1.4)
	var normal := me().velocity.length()
	press("sprint")
	await wait(0.9)
	var fast := me().velocity.length()
	press("up")
	var leapt := await until(func() -> bool: return me().companion.airborne, 4.0)
	check(me().companion.mounted and absf(normal - 4.0) < 0.2 and absf(fast - 7.0) < 0.2 and not leapt, "turtle swims at %.1f and %.1f m/s and never leaps" % [normal, fast])
	let_go()



func _companion_panel() -> void:
	me().teleport(Scenery.SPAWN)
	var panels: Panels = main.hud.panels
	panels.open("pack")
	await wait(0.12)
	var open_friend := _button(panels, "Your turtle")
	check(open_friend != null, "the pack opens the companion window")
	if open_friend == null:
		return
	open_friend.pressed.emit()
	await wait(0.12)
	var card := panels.get_child(0).get_child(0) as Control
	var fits := card.size == Vector2(900, 600)
	for c: Control in card.find_children("*", "Control", true, false):
		fits = fits and card.get_global_rect().grow(1.0).encloses(c.get_global_rect())
	check(fits, "companion controls fit inside a 900 by 600 window")
	var field: LineEdit = panels.find_children("*", "LineEdit", true, false)[0]
	field.text = "Pebble"
	_button(panels, "Save name").pressed.emit()
	_button(panels, "Mint").pressed.emit()
	check(me().companion.data.name == "Pebble" and me().companion.data.lights == 4, "name and colour reach the animal from the window")
	var release := _button(panels, "Let it go free")
	release.pressed.emit()
	check(release.text == "Really?" and me().companion != null, "letting it go asks first")
	release.pressed.emit()
	check(Save.companion.is_empty() and me().companion == null and _button(panels, "Your turtle") == null, "the second click lets it go and clears the pack button")
	panels.close()


func _button(panel: Control, title: String) -> Button:
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.text == title:
			return button
	return null
