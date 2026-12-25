extends "res://tests/base.gd"
## The six places on the sea floor that wake at night: tools/test.sh nights [--solo]

const PORT := 24741
const ROOM := Vector3i(7, 0, -14)           # a room on legs beside the pier, for walls and a table

var role := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	b = world.base
	if role == "host":
		await _host()
		finish()
		return
	if role == "guest":
		await _guest()
		finish()
		return
	Net.play_solo()
	open_test_ideas()
	await wait(0.3)
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	Net.set_rule("rain", 0.0)
	Net.set_rule("hunger", 0.0)
	_clock()
	_spots()
	await _parking()
	_free_sand()
	await _shapes()
	await _words()
	await _far_away()
	await _card_once()
	await _from_inside()
	await _lamp()
	await _school()
	await _from_the_pier()
	_facing_the_sky()
	await _sit()
	await _hang()
	await _globe()
	_saves()
	_old_world()
	_steps()
	finish()


func _spot(i: int) -> Vector3:
	return world.nights.spot(i)


func _by(i: int, off := Vector3(3, 2, 0)) -> void:
	me().teleport(_spot(i) + off)
	me().oxygen = Save.tank_seconds()


func _day() -> void:
	Clock.now = Clock.DAY * (float(Clock.day()) - 1.0 + 0.3)


## Runs the clock by hand through part of a round, breathing on the way.
func _play(day: int, which: int, from: float, to: float) -> void:
	Clock.now = NightPlaces.high_at(day, which, from)
	await wait(0.6)
	while Clock.now < NightPlaces.high_at(day, which, to):
		Clock.now += 0.5
		me().oxygen = Save.tank_seconds()
		await wait(0.1)


func _forget() -> void:
	Save.nights = Nights.tidy(null)
	Save.pack.clear()
	world.nights._seen.clear()
	world.nights._told.clear()


# ------------------------------------------------------------------ when and where

func _clock() -> void:
	var night := Clock.DAY * (1.0 - Clock.NIGHT_AT)
	check(NightPlaces.rounds() == 4 and NightPlaces.round_long() > 60.0 and NightPlaces.round_long() < 90.0, "a night has %d rounds of %.0f s" % [NightPlaces.rounds(), NightPlaces.round_long()])
	check(NightPlaces.phase(Clock.DAY * 2.3) < 0.0 and NightPlaces.phase(Clock.DAY * 2.67) < 0.0, "by day they sleep")
	check(NightPlaces.phase(Clock.DAY * 2.6805) >= 0.0 and NightPlaces.phase(Clock.DAY * 2.6805) < 0.05, "and they start with the night")
	var last := NightPlaces.phase(Clock.DAY * 3.0 - 0.05)
	check(last > 0.98, "the last round ends as the sun comes up (%.3f)" % last)
	var half := Clock.DAY * (2.0 + Clock.NIGHT_AT) + night * 0.5
	var next := NightPlaces.high_at(3, NightPlaces.number(half + 1.0) + (1 if NightPlaces.phase(half + 1.0) > 0.02 else 0), 0.0)
	check(next + NightPlaces.round_long() <= Clock.DAY * 3.0 + 0.1, "whoever comes half way through the night still sees a whole one")
	var kept := Clock.DAY
	var fine := true
	for minutes: float in [1.0, 5.0, 14.0, 40.0, 240.0]:
		Clock.DAY = minutes * 60.0
		fine = fine and NightPlaces.rounds() >= 1 and absf(NightPlaces.rounds() * NightPlaces.round_long() - NightPlaces.night_long()) < 0.01
		if minutes >= 5.0:
			fine = fine and NightPlaces.round_long() > 48.0 and NightPlaces.round_long() < 100.0
	Clock.DAY = kept
	check(fine, "days of any length have whole rounds in their night")
	var pictures := {}
	for which in 4:
		pictures[NightScene.picture_now(NightPlaces.high_at(5, which))] = true
	check(pictures.size() == 4 and NightScene.picture_now(NightPlaces.high_at(5, 0)) != NightScene.picture_now(NightPlaces.high_at(6, 0)), "the low sky draws another picture each round, and starts each night with another one")


func _spots() -> void:
	var deep := [[5.0, 14.0], [13.0, 19.0], [25.0, 31.0], [42.0, 48.0], [78.0, 90.0], [165.0, 192.0]]
	var bad := PackedStringArray()
	var arches: Array = world.reef.arches
	for i in NightPlaces.size():
		var place: Dictionary = NightPlaces.LIST[i]
		for at: Vector2 in [place.spot, place.spare]:
			var y := world.terrain.height(at.x, at.y)
			var who := "%s at %s, %.1f m" % [place.id, at, -y]
			if -y < deep[i][0] or -y > deep[i][1]:
				bad.append("%s: wrong depth" % who)
			var low := INF
			var high := -INF
			for a in 16:
				for r: float in [0.4, 1.0]:
					var p := at + Vector2.from_angle(TAU * a / 16.0) * float(place.ring) * r
					low = minf(low, world.terrain.height(p.x, p.y))
					high = maxf(high, world.terrain.height(p.x, p.y))
					if world.terrain.is_cut(p.x, p.y):
						bad.append("%s: a cave" % who)
			if high - low > (3.9 if i == 0 else 2.6):
				bad.append("%s: too steep, %.1f" % [who, high - low])
			var room: float = place.ring
			for n in world.harvest.spots.size():
				var s := world.harvest.spots[n]
				if Vector2(s.x, s.z).distance_to(at) < room + 0.6 and absf(s.y - y) < 6.0:
					bad.append("%s: %s in it" % [who, world.harvest.kinds[n]])
			for s: Vector3 in world.springs.spots:
				if Vector2(s.x, s.z).distance_to(at) < room + 8.0:
					bad.append("%s: a warm spring" % who)
			for lens: Dictionary in SeaMap.LENS:
				if lens.at.distance_to(at) < room + 8.0:
					bad.append("%s: a lens piece" % who)
			for arch: Reef.Arch in arches:
				if Vector2(arch.at.origin.x, arch.at.origin.z).distance_to(at) < arch.radius + room:
					bad.append("%s: an arch" % who)
			for s: Vector3 in world.beds.spots:
				if Vector2(s.x, s.z).distance_to(at) < room + 1.0:
					bad.append("%s: glow bait" % who)
			var isles: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/isles.json"))
			for isle: Dictionary in isles:
				for s: Array in isle.sites:
					if Vector2(s[0], s[1]).distance_to(at) < float(isle.radius) + room:
						bad.append("%s: under an island" % who)
			for s: Variant in FindSites.SURFACE:
				if s.distance_to(at) < room:
					bad.append("%s: a buried chest" % who)
	check(bad.is_empty(), "all six and their spares lie on free sand at the right depth %s" % [bad])
	check(world.terrain.height(NightPlaces.LIST[0].spot.x, NightPlaces.LIST[0].spot.y) > -9.0 and Reef.pier_distance(NightPlaces.LIST[0].spot) < 50.0, "the first is close to the pier, where a new diver passes")


## A big round submarine, 6 m in radius and 7 m high, can hang still 15 to 25 m away and see it.
func _parking() -> void:
	var ball := SphereShape3D.new()
	ball.radius = 3.5
	var wide := CylinderShape3D.new()
	wide.radius = 6.0
	wide.height = 5.0
	await get_tree().physics_frame
	var space := world.get_world_3d().direct_space_state
	for i in NightPlaces.size():
		var spot := _spot(i)
		var free := 0
		for far: float in [17.0, 20.0, 23.0]:
			for a in 16:
				var p := spot + Vector3(cos(TAU * a / 16.0), 0, sin(TAU * a / 16.0)) * far
				var top := -INF
				for q in 12:
					top = maxf(top, world.terrain.height(p.x + cos(TAU * q / 12.0) * 6.0, p.z + sin(TAU * q / 12.0) * 6.0))
				p.y = maxf(maxf(top, world.terrain.height(p.x, p.z)) + 4.2, spot.y + 1.0)
				if p.y + 3.5 > -0.5:
					p.y = -4.2
					if top > -7.9:
						continue
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = wide
				query.transform = Transform3D(Basis.IDENTITY, p)
				query.collision_mask = World.SOLID
				if not space.intersect_shape(query, 1).is_empty():
					continue
				var ray := PhysicsRayQueryParameters3D.create(p, spot + Vector3.UP * 3.0, World.ROCK)
				var hit := space.intersect_ray(ray)
				if hit.is_empty() or hit.collider.get_parent() == world.nights.bodies:
					free += 1
		check(free >= 2, "a big submarine finds %d places to hang still by %s" % [free, NightPlaces.LIST[i].name])


func _free_sand() -> void:
	var spot := _spot(1)
	var pod := Pieces.cell_of(spot + Vector3(0, 0.8, 0))
	check(b.why_not("pod", pod, 0).contains("sleeps here"), "no room on top of the singers: %s" % b.why_not("pod", pod, 0))
	check(b.why_not("jelly_lamp", Vector3i.ZERO, 0, spot + Vector3(2, 0, 1), 0.0).contains("sleeps here"), "and no lamp among them")
	var beside := false
	for x in range(-5, 6):
		for y in range(-1, 3):
			var c := pod + Vector3i(x, y, 0)
			if absi(x) >= 3 and b.why_not("pod", c, 0).is_empty() and Pieces.center(c).distance_to(spot) < 14.0:
				beside = true
	check(beside, "a glass room fits right beside the pebbles")
	check(world.base.reef != null and NightPlaces.close(spot, 0.5) and not NightPlaces.close(spot + Vector3(30, 0, 0), 0.5), "no reef plants grow in the pebbles")


## Everything that's drawn, without a screen: shapes that aren't empty or huge.
func _shapes() -> void:
	var all := {"coral": NightLooks.coral(0), "eel": NightLooks.eel(), "tree": NightLooks.tree(), "snail": NightLooks.snail(0), "feather star": NightLooks.feather(), "flower": NightLooks.flower(0), "squid": NightLooks.squid(), "stone": NightLooks.seat(), "globe": Pieces.sample(NightGlobe.KIND)}
	for place: Dictionary in NightPlaces.LIST:
		all[place.id + " card"] = Pieces.sample(NightCards.KIND + place.id)
	var heavy := PackedStringArray()
	for what: String in all:
		var n: int = all[what].surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3
		print("NIGHTS %s: %d triangles" % [what, n])
		if n < 60 or n > {"tree": 26000, "coral": 10000, "eel": 2200, "snail": 3000, "squid": 3000, "flower": 1700, "stone": 3000}.get(what, 11000):
			heavy.append("%s %d" % [what, n])
	check(heavy.is_empty(), "no shape is empty or too heavy %s" % [heavy])
	var slowest := 0.0
	for i in NightPlaces.size():
		NightLooks._meshes.clear()
		var parts := PackedStringArray()
		for make: Callable in NightScene.shapes(i):
			var from := Time.get_ticks_usec()
			make.call()
			var ms := (Time.get_ticks_usec() - from) / 1000.0
			slowest = maxf(slowest, ms)
			parts.append("%.0f" % ms)
		print("NIGHTS %s: its shapes take %s ms the first time" % [NightPlaces.LIST[i].id, ", ".join(parts)])
	check(slowest < 90.0, "no shape holds up the game for long when it's first made (%.0f ms)" % slowest)
	for i in NightPlaces.size():
		var start_us := Time.get_ticks_usec()
		var scene := NightScene.make(world, i, _spot(i))
		world.add_child(scene)
		var took := (Time.get_ticks_usec() - start_us) / 1000.0
		start_us = Time.get_ticks_usec()
		for n in 50:
			scene.show_at(0.5 + n * 0.005, 0.1, 0.0, 0.0)
		var each := (Time.get_ticks_usec() - start_us) / 50.0
		var nodes := scene.find_children("*", "", true, false).size()
		var copies := 0
		for node: Node in scene.get_children():
			if node is MultiMeshInstance3D:
				copies += node.multimesh.instance_count
		print("NIGHTS %s: %d things in %d nodes, built in %.1f ms, %.0f us a frame" % [NightPlaces.LIST[i].id, copies, nodes, took, each])
		check(nodes <= 24 and each < 400.0, "%s is a handful of nodes and hardly any script" % NightPlaces.LIST[i].name)
		scene.free()
	await get_tree().process_frame


# ------------------------------------------------------------------ what a player sees

func _words() -> void:
	_forget()
	Clock.now = Clock.DAY * 3.3
	me().hold("rod")
	_by(0, Vector3(4.6, 1.2, 1.0))
	await wait(0.4)
	face(_spot(0) + Vector3.UP * 0.5)
	await wait(0.2)
	check(me().hands.prompt == "Something wakes here at night", "by day it says: %s" % me().hands.prompt)
	check(world.air.has("night0") and world.air.stream_at(world.nights.spot(0) + world.nights.seat(0) * Vector3(0, 1.0, 0)) != null, "the bubbles by the stone are air for whoever sits there")
	Save.nights.seen["snow"] = {"day": 1, "with": false}
	await wait(0.2)
	check(me().hands.prompt.begins_with("Rising Snow"), "once you've seen it, it has a name: %s" % me().hands.prompt.replace("\n", " / "))
	var font := UiKit.FONT
	var long_ := PackedStringArray()
	for place: Dictionary in NightPlaces.LIST:
		if font.get_string_size(place.line, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x * 0.00098 > 0.50:
			long_.append(place.line)
		for words: String in [place.line, place.back, place.name]:
			if words.contains("!") or words.contains("—"):
				long_.append(words)
		# Two lines at most over the hotbar, on a 900 px window.
		if font.get_string_size(place.back, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x > 1400.0:
			long_.append(place.back)
	check(long_.is_empty(), "what's written on the cards fits on them %s" % [long_])


func _far_away() -> void:
	_forget()
	me().teleport(Scenery.SPAWN)
	Clock.now = NightPlaces.high_at(4, 1, 0.3)
	await wait(0.6)
	check(world.nights._close.is_empty() or world.nights._close.size() == 1 and world.nights._close[0] == 0, "from the pier only the first one is awake for us %s" % [world.nights._close])
	me().teleport(Vector3(-60, 6, 120))
	await wait(0.6)
	check(world.nights._close.is_empty() and world.nights._scenes.is_empty() and not world.nights.sings(), "far away nothing runs, nothing is there and nothing plays")
	var us := Time.get_ticks_usec()
	for n in 200:
		world.nights._process(0.016)
	print("NIGHTS far away: %.1f us a frame" % ((Time.get_ticks_usec() - us) / 200.0))


func _card_once() -> void:
	_forget()
	var card := NightCards.KIND + "snow"
	_by(0)
	await _play(4, 1, 0.70, 0.84)
	check(Save.count(card) == 0 and not Save.nights.seen.has("snow"), "whoever comes for the last bit gets no card yet")
	_by(0)
	await _play(4, 2, 0.50, 0.84)
	check(Save.count(card) == 1 and Save.nights.seen.has("snow"), "whoever stays through the high point has a card in the pack")
	await _play(4, 3, 0.50, 0.84)
	check(Save.count(card) == 1, "the next round that night brings no second one")
	await _play(5, 0, 0.50, 0.84)
	check(Save.count(card) == 1, "nor does another night while you still have it")
	Save.take({card: 1})
	await _play(5, 1, 0.50, 0.84)
	check(Save.count(card) == 0, "given away: not again the same night")
	await _play(6, 0, 0.50, 0.84)
	check(Save.count(card) == 1, "but on another night you get another")
	# From 40 m away it doesn't count.
	_forget()
	_by(0, Vector3(-10, 1, -40))
	await _play(7, 0, 0.50, 0.84)
	check(Save.count(card) == 0 and not Save.nights.seen.has("snow"), "from 40 m off it doesn't count")
	# A full pack loses nothing.
	_forget()
	for n in Save.slots() + 2:
		Save.pack[Items.LIST.keys()[n]] = Items.STACK
	_by(0)
	await _play(8, 0, 0.50, 0.84)
	check(Save.count(card) == 0 and Save.nights.owed == [card], "with a full pack the card waits")
	Save.pack.clear()
	await wait(0.6)
	check(Save.count(card) == 1 and Save.nights.owed.is_empty(), "until there's room")


## In a room of glass and in a ship you watch just as well.
func _from_inside() -> void:
	_forget()
	var spot := _spot(1)
	var pod := Vector3i.ZERO
	var best := INF
	for x in range(-6, 7):
		for z in range(-6, 7):
			for y in range(-1, 3):
				var c := Pieces.cell_of(spot + Vector3(0, 0.8, 0)) + Vector3i(x, y, z)
				var far := Pieces.center(c).distance_to(spot)
				if far < best and b.why_not("pod", c, 0).is_empty():
					best = far
					pod = c
	check(best < 13.0, "a pod stands %.1f m from the middle" % best)
	stock({"copper": 20, "glass": 30, "scrap": 10})
	me().teleport(Pieces.center(pod) + Vector3(0, 1.5, 4.0))
	await wait(0.2)
	check((await put("pod", pod)).is_empty(), "built beside the singers")
	await wait(0.4)
	stock({})
	me().teleport(Pieces.center(pod) + Vector3(0, 0.1, 0))
	await wait(0.5)
	check(not me().under and world.nights.spot(1) == spot, "dry inside, and the choir stays where it was")
	await _play(9, 0, 0.50, 0.84)
	check(Save.count(NightCards.KIND + "choir") == 1, "watched from a glass room, and the card is there")
	b._remove(b.piece_in(Base.key(pod, 1)).id)
	for p: Base.Piece in b.pieces.values():
		b._remove(p.id)


func _lamp() -> void:
	_forget()
	Clock.now = NightPlaces.high_at(10, 0, 0.60)
	_by(0, Vector3(5, 2, 5))
	await wait(0.3)
	face(_spot(0) + Vector3.UP * 2.0)
	me().lamp = true
	await wait(0.6)
	check(world.nights.shy[0] < 0.1, "a short blink scares nobody")
	await wait(2.4)
	check(world.nights.shy[0] > 0.6 and world.nights.words_for(0).contains("shy"), "a lamp that stays on makes them shy (%.2f)" % world.nights.shy[0])
	check(world.nights.words_for(0).contains("F  Turn yours off"), "and it says how to turn ours off: %s" % world.nights.words_for(0).replace("\n", " / "))
	me().yaw += PI
	await wait(1.0)
	me().lamp = false
	await wait(7.5)
	check(world.nights.shy[0] < 0.1, "and once it's dark again they come back (%.2f)" % world.nights.shy[0])
	face(_spot(0) + Vector3.UP * 2.0)
	me().lamp = true
	await wait(1.6)
	await _play(10, 1, 0.52, 0.84)
	check(Save.count(NightCards.KIND + "snow") == 0, "with the lamp on them there's nothing to see, and no card")
	me().lamp = false
	check(Nights._lights_up(Vector3(0, 0, 20), Vector3.FORWARD, Vector3.ZERO) and not Nights._lights_up(Vector3(0, 0, 20), Vector3.BACK, Vector3.ZERO) and not Nights._lights_up(Vector3(0, 0, 60), Vector3.FORWARD, Vector3.ZERO), "only a lamp that points their way and is close enough counts")


func _school() -> void:
	_forget()
	var i := NightPlaces.SCHOOL
	Clock.now = NightPlaces.high_at(11, 0, 0.25)
	_by(i, Vector3(5, 2.5, 5))
	await wait(0.5)
	face(_spot(i) + Vector3.UP * 2.4)
	# Long, short, short.
	for on: float in [0.7, 0.3, 0.3]:
		me().lamp = true
		for n in int(on / 0.05):
			Clock.now += 0.05
			await wait(0.05)
		me().lamp = false
		for n in 6:
			Clock.now += 0.05
			await wait(0.05)
	check(world.nights._blinks.size() == 3 and world.nights._listens() > 0.5 and world.nights.shy[i] < 0.2, "the squid watch three blinks (%d)" % world.nights._blinks.size())
	var said := []
	var was := false
	var since := 0.0
	for n in 130:
		Clock.now += 0.05
		me().oxygen = Save.tank_seconds()
		await wait(0.05)
		var lit := world.nights._reply() > 0.5
		if lit and not was:
			since = Clock.now
		elif was and not lit:
			said.append(Clock.now - since)
		was = lit
	check(said.size() == 3 and said[0] > said[1] + 0.15, "and say the same back: one long and two short %s" % [said])


## On the pier in the evening, somebody who has seen none of them hears what glows out there, once.
func _from_the_pier() -> void:
	_forget()
	Save.nights.seen.clear()
	Settings.now.tips = true
	Clock.now = NightPlaces.high_at(11, 0, 0.5)
	me().teleport(Vector3(-1.0, Scenery.DECK + 0.1, -46.0))
	await wait(0.3)
	face(_spot(0) + Vector3.UP * 2.0)
	var heard: Array[String] = []
	var listen := func(words: String) -> void: heard.append(words)
	me().angler.message.connect(listen)
	await wait(1.2)
	me().angler.message.disconnect(listen)
	check(heard.count("Something glows on the sea floor over there") == 1, "from the pier a word about the glow, once: %s" % [heard])


## From the stone of the Low Sky you look at the sky, at its first spot and at its spare one.
func _facing_the_sky() -> void:
	var place: Dictionary = NightPlaces.LIST[NightPlaces.SKY]
	for at: Vector2 in [place.spot, place.spare]:
		var middle := Vector3(at.x, world.terrain.height(at.x, at.y), at.y)
		var turn := NightScene.seat_turn(world, middle, place)
		var sky := (DeepSea.WELL - at).limit_length(9.0)
		var to := Vector3(sky.x, 12.6, sky.y) - turn.origin - Vector3.UP * 1.1
		var look := (-turn.basis.z).rotated(turn.basis.x.normalized(), Nights.LOOK_UP[NightPlaces.SKY])
		check(look.angle_to(to) < 0.25, "the stone at %v looks at the sky (%.2f)" % [at, look.angle_to(to)])


func _sit() -> void:
	_forget()
	Clock.now = NightPlaces.high_at(12, 0, 0.2)
	var turn := world.nights.seat(1)
	var stone := _spot(1) + turn.origin
	me().teleport(stone + turn.basis.z * 1.6 + Vector3.UP * 0.4)
	me().lamp = true
	await wait(0.4)
	face(stone + Vector3.UP * 0.4)
	await wait(0.2)
	check(me().hands.prompt == "E  Sit down", "the stone asks: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	check(me().sitting and not me().lamp and not me().swimming, "sitting on it, lamp off")
	var ahead := Basis(Vector3.UP, me().yaw) * Vector3.FORWARD
	check(ahead.dot((_spot(1) - stone).normalized()) > 0.9, "looking at the middle")
	check(Nights.LOOK_UP.size() == NightPlaces.size() and Nights.LOOK_UP[NightPlaces.SKY] > 0.6 and is_equal_approx(me().pitch, Nights.LOOK_UP[1]), "and as high as it happens (%.2f)" % me().pitch)
	check(world.together.snug.edges.has(me().id), "and a friend can sit down beside us and lean")
	me().oxygen = 12.0
	await wait(2.5)
	check(me().oxygen > 14.0, "there's air on the stone (%.0f s)" % me().oxygen)
	await tap("lamp")
	check(me().lamp, "the lamp key works from the stone")
	await tap("lamp")
	# Sitting still, no words stand in front of it.
	Clock.now = NightPlaces.high_at(12, 0, 0.55)
	await wait(1.0)
	check(not world.nights.quiet(), "for a moment the words are there")
	await wait(4.5)
	check(world.nights.quiet(), "then it's only the sight")
	me().yaw += 0.1
	await wait(0.1)
	check(not world.nights.quiet(), "until we move the mouse")
	await tap("interact")
	await wait(0.4)
	check(not me().sitting and me().global_position.y > world.terrain.height(me().global_position.x, me().global_position.z) - 0.3, "and up again")


# ------------------------------------------------------------------ the cards at home

func _hang() -> void:
	_forget()
	_day()
	var list: Array = []
	var id := b._next_id
	for x in 2:
		list.append([id, "floor", ROOM + Vector3i(x, 0, 0), 0, Vector3.ZERO, 0.0, {}])
		list.append([id + 1, "wall", ROOM + Vector3i(x, 0, 0), 3, Vector3.ZERO, 0.0, {}])
		id += 2
	list.append([id, "table", Vector3i.ZERO, 0, Pieces.center(ROOM + Vector3i(1, 0, 0)) + Vector3(0.4, 0, 0.3), 0.0, {}])
	b.load_state(list)
	await wait(0.3)
	var card := NightCards.KIND + "choir"
	stock({card: 1})
	Save.nights.seen["choir"] = {"day": 3, "with": false}
	me().teleport(Pieces.center(ROOM) + Vector3(0, 0.1, 0.6))
	await wait(0.3)
	me().hold_item(card)
	face(Pieces.center(ROOM) + Vector3(0.1, 1.5, -1.45))
	await wait(0.4)
	check(me().hands.prompt.contains("one song") and me().hands.builder.why.is_empty(), "a card in the paw says its line, and the wall has room: %s" % me().hands.builder.why)
	await tap("flip")
	await wait(0.2)
	check(me().hands.prompt.contains("south west"), "G shows the back: %s" % me().hands.prompt)
	await tap("flip")
	await wait(0.2)
	await tap("reel")
	await wait(0.3)
	var hung: Base.Piece = null
	for p: Base.Piece in b.pieces.values():
		if p.kind == card:
			hung = p
	check(hung != null and Save.count(card) == 0 and hung.pos.y > Pieces.center(ROOM).y + 0.9, "it hangs on the wall and has left the pack")
	if hung == null:
		return
	check(b.why_not(card, Vector3i.ZERO, 0, hung.pos + Vector3(0.2, 0, 0), hung.yaw).contains("in the way"), "no second one over it")
	check("walls" in Cosy.given(card, {}) and "keepsake" in Cosy.given(NightGlobe.KIND, {}), "a card makes a room cosy, and so does the globe")
	await wait(0.2)
	me().hold("rod")
	face(hung.pos + Vector3.UP * 0.25)
	await wait(0.2)
	check(me().hands.prompt.begins_with("E  See the back"), "looking at it: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.1)
	check(me().hands.prompt.contains("south west"), "E reads the back")
	var why := b.take_down(hung.id)
	await wait(0.3)
	check(why.is_empty() and Save.count(card) == 1 and not b.pieces.has(hung.id), "taken down, it's back in the pack, once")
	# On a table it stands. On the floor it has no business.
	var table := Pieces.center(ROOM + Vector3i(1, 0, 0)) + Vector3(0.4, 0.8 * 0.97, 0.3)
	check(b.why_not(card, Vector3i.ZERO, 0, table, 0.3).is_empty(), "it stands on a table: %s" % b.why_not(card, Vector3i.ZERO, 0, table, 0.3))
	check(b.why_not(card, Vector3i.ZERO, 0, Pieces.center(ROOM) + Vector3(0.4, 0, 0.4), 0.0).contains("wall"), "but not on the floor")
	check(HandOver.givable(card) and not HandOver.givable(NightGlobe.KIND), "a card can be given to somebody. The globe is yours")
	# With somebody you belong with, and who watched too, their name is on it.
	var pairs := world.together.pairs
	var token := Pets.owner_token(1)
	var row := {"id": "a".repeat(24), "a": token, "b": "b".repeat(64), "an": "Hazel", "bn": "Moss", "ga": Pairs.KEEPSAKES[0], "gb": Pairs.KEEPSAKES[0], "word": 0, "since": Pairs.now(), "ok": true}
	pairs.book[row.id] = row
	check(NightCards.fresh(world, 1, card, 1) == {"with": "Moss"} and NightCards.fresh(world, 1, card, 0).is_empty(), "the host writes With Moss on it, only when it was so")
	Save.nights.seen["choir"]["with"] = true
	check(NightCards.with_code(card) == 1 and NightCards.with_code(NightGlobe.KIND) == 0, "and the player's own book says when")
	pairs.book.clear()
	check(NightCards.fresh(world, 1, card, 1).is_empty(), "without a pair there's no name to write")
	# In a room of glass it hangs on two cords.
	var pod := Vector3i(8, -2, -17)
	b._add(b._next_id, "pod", pod, 0, Vector3.ZERO, 0.0, {}, false)
	await wait(0.2)
	var site := NightCards.wall_site(b, Pieces.center(pod) + Vector3(0.2, 1.3, -1.35), Pieces.center(pod) + Vector3(0, 1.3, 0))
	check(not site.is_empty() and b.why_not(card, Vector3i.ZERO, 0, site[0], site[1]).is_empty(), "in a glass room it hangs from the rail: %s" % (b.why_not(card, Vector3i.ZERO, 0, site[0], site[1]) if not site.is_empty() else "no spot"))


func _globe() -> void:
	_forget()
	stock({})
	for n in 5:
		Save.nights.seen[NightPlaces.LIST[n].id] = {"day": 1, "with": false}
	world.nights.saw(4, me())
	await wait(0.4)
	check(Save.count(NightGlobe.KIND) == 0 and Save.count(NightCards.KIND + "school") == 1, "five of six: a card and no globe yet")
	world.nights.saw(5, me())
	await wait(0.8)
	check(Save.count(NightGlobe.KIND) == 1 and Save.nights.globe, "with the sixth comes the globe")
	Clock.now += Clock.DAY
	world.nights.saw(5, me())
	world.nights.saw(0, me())
	await wait(0.8)
	check(Save.count(NightGlobe.KIND) == 1, "only ever one")
	var table := Pieces.center(ROOM + Vector3i(1, 0, 0)) + Vector3(0.4, 0.8 * 0.97, 0.3)
	me().teleport(Pieces.center(ROOM) + Vector3(0.6, 0.1, 0.9))
	await wait(0.2)
	Net.set_rule("free_building", true)
	check(b.build(NightGlobe.KIND, Vector3i.ZERO, 0, table, 0.0).is_empty(), "it stands on a table")
	await wait(0.3)
	check(Save.count(NightGlobe.KIND) == 0 and b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == NightGlobe.KIND), "and isn't in the pack too, not even with free building")
	Net.set_rule("free_building", false)


func _saves() -> void:
	Save.nights = {"seen": {"snow": {"day": 7, "with": true}, "nowhere": {"day": 1}, "sky": "x"}, "owed": ["night_card_tree", "copper", "night_card_tree"], "globe": true}
	var clean := Nights.tidy(Save.nights)
	check(clean.seen.size() == 1 and clean.seen.snow == {"day": 7, "with": true} and clean.owed == ["night_card_tree"] and clean.globe, "only real places and cards are read back %s" % [clean])
	Save.nights = clean
	var text := JSON.stringify(Save.profile())
	var back: Dictionary = JSON.parse_string(text)
	check(Nights.tidy(back.nights) == clean, "what you've seen travels with your pack to a server and back")
	var had := b.pieces.size()
	world.save_world()
	b.reset()
	world.load_world()
	check(b.pieces.size() == had and b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == NightGlobe.KIND), "the globe and the room come back with the world")
	Save.store()
	Save.nights = Nights.tidy(null)
	Save.load_file()
	check(Save.nights.seen.has("snow") and Save.nights.globe, "and the seen places with the save")
	check(Nights.tidy(null) == {"seen": {}, "owed": [], "globe": false} and Nights.tidy({"seen": 5, "owed": {}}).seen.is_empty(), "a save from before this starts empty")


## Somebody built there before the places were found: it wakes at its second spot.
func _old_world() -> void:
	var spot := _spot(2)
	b.load_state([[1, "pod", Pieces.cell_of(spot + Vector3.UP * 0.6), 0, Vector3.ZERO, 0.0, {}]])
	var moved := world.nights.spot(2)
	check(moved != spot and Vector2(moved.x, moved.z) == NightPlaces.LIST[2].spare and b.pieces.size() == 1, "an old home on it stays, and it wakes at its spare spot")
	b.load_state([])
	check(world.nights.spot(2) == spot, "with the home gone it's back")


func _steps() -> void:
	Save.nights = Nights.tidy(null)
	check(not DeedList.done(world, "night"), "a night under the sea is in the little tree")
	Save.nights.seen["snow"] = {"day": 1, "with": false}
	check(DeedList.done(world, "night"), "and one night does it")


# ------------------------------------------------------------------ two players

const SEEN := "nights_seen"


func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "rules": {"free_ideas": true, "rain": 0.0, "hunger": 0.0, "thirst": 0.0}}).is_empty(), "opened a world for two")
	world.lurker.set_physics_process(false)
	Clock.now = NightPlaces.high_at(3, 1, 0.22)
	var list: Array = []
	for x in 2:
		list.append([10 + x * 2, "floor", ROOM + Vector3i(x, 0, 0), 0, Vector3.ZERO, 0.0, {}])
		list.append([11 + x * 2, "wall", ROOM + Vector3i(x, 0, 0), 3, Vector3.ZERO, 0.0, {}])
	b.load_state(list)
	show_home()
	_by(0, Vector3(3.0, 2.0, 1.0))
	check(await until(func() -> bool: return world.players.size() == 2, 30.0), "the guest comes")
	var card := NightCards.KIND + "snow"
	# Both stay for the high point. The clock runs by itself, as it does for players.
	check(await until(func() -> bool:
		me().oxygen = Save.tank_seconds()
		return Save.count(card) == 1, 60.0), "a card for the host")
	var friend: Player = world.players.values().filter(func(p: Player) -> bool: return p != me())[0]
	# Side by side on the stone.
	world.nights.sit(me(), 0)
	check(await until(func() -> bool:
		me().oxygen = Save.tank_seconds()
		return friend.sitting, 12.0), "the guest sits down too")
	await wait(0.6)
	check(world.together.snug.beside(me().id, friend.id) and not friend.swimming and friend.global_position.distance_to(me().global_position) < 1.5, "side by side, so they can lean and share a blanket (%.2f m)" % friend.global_position.distance_to(me().global_position))
	await wait(1.0)
	me().stand_up()
	# The lamp of one is a lamp for both.
	check(await until(func() -> bool:
		me().oxygen = Save.tank_seconds()
		return friend.lamp, 15.0), "the guest's lamp goes on")
	check(await until(func() -> bool: return world.nights.shy[0] > 0.5, 6.0), "and they're shy on the host's screen too")
	# At home: hand the card over, and get it back in no way at all.
	me().teleport(Pieces.center(ROOM) + Vector3(-0.4, 0.1, 0.5))
	check(await until(func() -> bool: return friend.global_position.distance_to(me().global_position) < 3.0, 15.0), "both in the room")
	await wait(0.4)
	me().hold_item(card)
	await wait(0.3)
	world.together.hand_over.offer(me(), card, 1)
	check(await until(func() -> bool: return Save.count(card) == 0, 10.0), "the host's card is in the guest's paws")
	await wait(1.0)
	check(Save.count(card) == 0 and world.together.hand_over.offers.is_empty(), "and nowhere else")
	check(await until(func() -> bool: return b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == card), 12.0), "the guest hangs one on the wall")
	await wait(0.8)
	check(b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == card).size() == 1, "one, though it was asked for twice")
	check(await until(func() -> bool: return world.players.size() == 1, 25.0), "the guest leaves")


func _guest() -> void:
	Save.player_name = "Moss"
	await wait(3.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)).is_empty(), "joined")
	check(await until(func() -> bool: return b.pieces.size() == 4 and Clock.is_night(), 20.0), "it's night there")
	_by(0, Vector3(-2.0, 2.0, 2.5))
	await wait(1.0)
	var card := NightCards.KIND + "snow"
	check(absf(NightPlaces.phase() - NightPlaces.phase(Clock.now)) < 0.001 and NightPlaces.number() == 1, "the same round on both screens")
	check(await until(func() -> bool:
		me().oxygen = Save.tank_seconds()
		return Save.count(card) == 1, 60.0), "a card for the guest too, from the same moment")
	check(NightPlaces.phase() > 0.70 and NightPlaces.phase() < 0.90, "right after the high point (%.2f)" % NightPlaces.phase())
	await wait(1.0)
	world.nights.sit(me(), 0)
	await wait(3.0)
	me().stand_up()
	await wait(0.5)
	_by(0, Vector3(-2.0, 2.0, 2.5))
	face(_spot(0) + Vector3.UP * 2.0)
	me().lamp = true
	await wait(4.0)
	me().lamp = false
	me().teleport(Pieces.center(ROOM) + Vector3(0.8, 0.1, 0.5))
	var hand := world.together.hand_over
	check(await until(func() -> bool: return hand.offers.has(1), 20.0), "Hazel holds out a card: %s" % [hand.offers])
	await wait(0.3)
	hand.take(1)
	hand._ask_take.rpc_id(1, 1, 5)                        # and once more, as if the first had got lost
	hand._ask_take.rpc_id(1, 1, 5)
	check(await until(func() -> bool: return Save.count(card) == 2, 10.0), "two in the pack now")
	await wait(1.2)
	check(Save.count(card) == 2, "asking three times brought one")
	# Hanging it: twice in a row at the same spot. One is refused and comes back.
	var site := NightCards.wall_site(b, Pieces.center(ROOM) + Vector3(0.5, 1.4, -1.40), me().eye())
	check(not site.is_empty(), "the wall has a spot")
	var one := {card: 1}
	Save.take(one)
	b._request_build.rpc_id(1, card, Vector3i.ZERO, 1, site[0], site[1], one, {})
	Save.take(one)
	b._request_build.rpc_id(1, card, Vector3i.ZERO, 1, site[0], site[1], one, {})
	check(await until(func() -> bool: return Save.count(card) == 1, 8.0), "the second one is refused and comes back to the pack")
	await wait(0.6)
	var hung: Array = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == card)
	check(hung.size() == 1 and not hung[0].data.has("with"), "one hangs there, with nobody's name on it: we belong with nobody")
	# From across the map nobody hangs anything.
	b._request_build.rpc_id(1, card, Vector3i.ZERO, 0, site[0] + Vector3(30, 0, 0), site[1], one, {})
	await wait(1.0)
	check(b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == card).size() == 1, "and not from far away")
	Net.leave()
	await wait(0.4)
