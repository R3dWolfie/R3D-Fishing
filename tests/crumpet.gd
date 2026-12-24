extends Bot
## Crumpet: its whole way round against land, islands, the pier and houses, climbing on, walking,
## fishing, the puddle, apples, vegetables, steering, the small turtles, sleeping, saving, and a
## guest on a second computer who lives there too and tries a few tricks.

const PORT := 20013

var c: Crumpet
var role := ""
var sync := ""
var said: Array[String] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	c = world.crumpet
	Save.tools = ["rod", "hammer"]
	if role.is_empty() or role == "solo":
		await _solo()
	elif role == "host":
		await _host()
	else:
		await _guest()
	finish()


func _solo() -> void:
	Net.play_solo()
	_calm()
	await wait(0.25)
	me().angler.message.connect(func(words: String) -> void: said.append(words))
	_sums()
	_round_trip()
	await _sunset()
	await _climb()
	await _on_the_way()
	await _off_and_on()
	await _fish()
	await _puddle()
	await _apples()
	await _vegetables()
	await _head()
	await _back_on_its_round()
	await _houses()
	await _ships()
	await _small_ones()
	await _night()
	await _save_and_load()


func _calm() -> void:
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("free_ideas", true)
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)


# ------------------------------------------------------------------ helpers

func _day(at: float) -> void:
	Clock.now = Clock.DAY * at
	await wait(0.15)


func _feet(x: float, z: float) -> void:
	me().deck.at = Vector3(x, CrumpetWalk.height(x, z), z)
	me().deck.landed = true
	me().deck.pace = Vector2.ZERO
	await wait(0.1)


func _look(local: Vector3) -> String:
	face(c.drawn() * local)
	await wait(0.12)
	return me().hands.prompt


func _aboard() -> bool:
	return world.shipyard.aboard(me().id) == c


## Straight onto its back, for the parts that aren't about climbing.
func _hop_on(x := 0.0, z := 3.0) -> void:
	if not _aboard():
		me().teleport(c.global_transform * Vector3(0, -0.6, 10.5))
		await wait(0.3)
		c.climb_on(me())
		await until(_aboard, 2.0)
		await wait(0.15)
	await _feet(x, z)


func _on_ground(who: Player) -> float:
	return absf(who.deck.at.y - CrumpetWalk.height(who.deck.at.x, who.deck.at.z))


# ------------------------------------------------------------------ what follows from the sums

func _sums() -> void:
	check(world.shipyard.ships.is_empty() and c.kind == "crumpet", "one Crumpet in the world, and it's in no list of ships")
	var top := 0.0
	var steep := 0.0
	var wet := 0
	for x in range(-24, 25):
		for z in range(-32, 33):
			var p := Vector2(x, z) * 0.25
			if CrumpetHull.out(p.x, p.y) > 0.985:
				continue
			var y := CrumpetHull.height(p.x, p.y)
			top = maxf(top, y)
			steep = maxf(steep, absf(CrumpetHull.height(p.x + 0.1, p.y) - y) / 0.1)
			if y < 0.2:
				wet += 1
	check(top > 2.6 and top < 3.3, "its shell stands %.2f m out of the water" % top)
	check(steep < 2.4 and wet == 0, "nowhere a cliff (%.1f up per metre at most), and no meadow under the waves" % steep)
	check(CrumpetHull.height(0, 7.7) < 0.45, "the edge at the back is low (%.2f m)" % CrumpetHull.height(0, 7.7))
	var flat := 0.0
	for i in 12:
		var p := CrumpetHull.CAMP + Vector2.from_angle(TAU * i / 12.0) * 1.5
		flat = maxf(flat, absf(CrumpetHull.height(p.x, p.y) - CrumpetHull.CAMP_Y))
	check(flat < 0.06, "the sunny place is flat (within %.0f cm)" % (flat * 100.0))
	# Seen from far away all of it is drawn but the grass, so that has to be cheap.
	var triangles := 0
	var draws := 0
	var far := 0
	for node: Node in c._body.find_children("*", "GeometryInstance3D", true, false):
		var many := node as MultiMeshInstance3D
		var mesh: Mesh = many.multimesh.mesh if many != null else (node as MeshInstance3D).mesh if node is MeshInstance3D else null
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var n := (mesh as ArrayMesh).surface_get_array_len(0) / 3 * (many.multimesh.instance_count if many != null else 1)
		triangles += n
		draws += 1
		if (node as GeometryInstance3D).visibility_range_end <= 0.0 or (node as GeometryInstance3D).visibility_range_end > 220.0:
			far += n
	check(triangles < 160000 and far < 90000 and draws < 60, "all of it takes %d triangles in %d pieces, %d of them from far away" % [triangles, draws, far])
	# Heads and hats under the tree, and the twigs that hang lowest.
	var least := INF
	for part: Array in CrumpetModel.CROWN.slice(0, 6):
		var at: Vector3 = CrumpetModel.tree_at() + part[0]
		var size: Vector3 = part[1]
		for i in 9:
			var p := Vector2(at.x, at.z) + Vector2.from_angle(TAU * i / 8.0) * (0.0 if i == 8 else 0.55) * Vector2(size.x, size.z)
			least = minf(least, at.y - size.y * (1.0 if i == 8 else 0.83) - 0.30 - CrumpetWalk.height(p.x, p.y))
	check(least > 2.25, "%.2f m of room under the crown, for the tallest hat" % least)
	# Others see where we stand as exactly as they need to.
	var off := 0.0
	var high := 0.0
	var d := DeckWalk.new()
	for at: Vector2 in [Vector2(0, 0), Vector2(4.6, 2.2), Vector2(-3.1, -4.4), Vector2(0.4, 7.4), Vector2(0.3, -12.4), Vector2(-0.5, -8.9), CrumpetHull.PUDDLE]:
		for over: float in [0.0, -CrumpetWalk.SIT]:
			d.stand(Vector3(at.x, 0, at.y), c)
			d.at.y += over
			var other := DeckWalk.new()
			other.read(d.pack())
			other.fit(c)
			off = maxf(off, Vector2(other.at.x - d.at.x, other.at.z - d.at.z).length())
			high = maxf(high, absf(other.at.y - CrumpetWalk.height(other.at.x, other.at.z) - over))
	check(off < 0.10 and high < 0.01, "others see us within %.0f cm, on the ground (%.1f cm)" % [off * 100.0, high * 100.0])
	var liar := DeckWalk.new()
	liar.read(1 << 44 | 127 << 45 | 255 << 52 | 1 << 60)
	liar.fit(c)
	check(CrumpetWalk.inside(Vector2(liar.at.x, liar.at.z), -0.05), "a place far off it is taken as one on it (%v)" % liar.at)


## Two whole rounds in fast time.
func _round_trip() -> void:
	var stay := PackedFloat32Array()
	var at_rest := 0.0
	var worst_step := 0.0
	var worst_turn := 0.0
	var shallow := -INF
	var close := INF
	var hits := 0
	var by_night := 0
	var before := CrumpetWay.pose(0.0)
	var rest_from := 0.0
	var step := 0.004
	var spots := {}
	var day := 0.0
	while day < CrumpetWay.STAY * CrumpetWay.PLACES.size() + 1.0:
		day += step
		var p := CrumpetWay.pose(day)
		worst_step = maxf(worst_step, Vector2(p.x - before.x, p.z - before.z).length())
		worst_turn = maxf(worst_turn, absf(angle_difference(before.y, p.y)))
		before = p
		var moves := CrumpetWay.moving(day)
		if moves:
			if rest_from >= 0.0:
				stay.append(day - rest_from)
				rest_from = -1.0
			if fposmod(day, 1.0) > Clock.NIGHT_AT or fposmod(day, 1.0) < 0.05:
				by_night += 1
		elif rest_from < 0.0:
			rest_from = day
			spots[Vector2i(roundi(p.x), roundi(p.z))] = true
		for i in 10:
			var a := TAU * i / 10.0
			shallow = maxf(shallow, world.terrain.height(p.x + sin(a) * 11.0, p.z + cos(a) * 11.0))
		for isle in world.isles.land.plans.size():
			for site in world.isles.land.plans[isle].sites.size():
				close = minf(close, world.isles.land.center(isle, site).distance_to(Vector2(p.x, p.z)) - float(world.isles.land.plans[isle].radius))
		if not c.fits(Vector3(p.x, 0, p.z), p.y):
			hits += 1
	check(spots.size() == 8, "it rests at eight places (%d)" % spots.size())
	check(worst_step < 3.0 and worst_turn < 0.35, "never a jump on the way (%.2f m, %.2f round in 3.4 s)" % [worst_step, worst_turn])
	check(by_night == 0, "and it only swims by day")
	check(shallow < -4.0, "always %.1f m of water round it" % -shallow)
	check(close > 12.0, "the islands' land, also where it could be in other worlds, is %.0f m off" % close)
	check(hits == 0, "it never touches the pier, a rock or the land (%d)" % hits)
	var least := INF
	for s in stay.slice(1):
		least = minf(least, s)
	check(least > 1.4 and least < 2.0, "it stays %.1f days at a place at least" % least)
	var home := CrumpetWay.place(0)
	check(home.distance_to(Vector2(0, Scenery.PIER_END)) < 80.0, "the first one is in sight of the pier (%.0f m)" % home.distance_to(Vector2(0, Scenery.PIER_END)))
	check(Vector2(c.global_position.x, c.global_position.z).distance_to(home) < 1.0, "and a new world starts with it there")


## The first evening of a new player, on the pier.
func _sunset() -> void:
	me().teleport(Vector3(0, 1.5, -58))
	Clock.now = Clock.DAY * (CrumpetFace.HUM_AT[0] - 0.0006)
	await wait(1.2)
	var hums := get_tree().current_scene.find_children("*", "AudioStreamPlayer3D", true, false).filter(func(p: AudioStreamPlayer3D) -> bool: return p.stream == Sfx._streams["crumpet_hum1"])
	check(hums.size() == 1 and hums[0].max_distance > 300.0, "it hums while the sun goes down, and you hear it on the pier (%d)" % hums.size())
	check(c.face._humming() > 0.0, "with its mouth a little open")
	var words := {}
	for n: Label in main.find_children("*", "Label", true, false):
		if n.is_visible_in_tree() and n.text.contains("Crumpet"):
			words[n.text] = true
	check(words.is_empty(), "and nothing on the screen says so (%s)" % [words.keys()])


# ------------------------------------------------------------------ on it

func _climb() -> void:
	await _day(1.3)
	check(not Save.crumpet.met, "nobody has told us about it yet")
	me().teleport(c.global_transform * Vector3(1.0, -0.9, 10.6))
	await wait(0.4)
	check((await _look(Vector3(0.3, 0.5, 7.4))) == "E  Climb onto the old turtle", "from the water E climbs on (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(_aboard, 2.0) and me().deck.up, "and we're up")
	await wait(0.3)
	check(Save.crumpet.met and said.any(func(s: String) -> bool: return s.begins_with("This is Crumpet")), "somebody tells us its name once")
	check(_on_ground(me()) < 0.05 and me().deck.at.z > 6.0 and not me().swimming, "at the low edge, on our feet (%v)" % me().deck.at)
	# All over it with every key. The ground holds, and so does the edge.
	var worst := 0.0
	var inside := true
	var drawn := 0.0
	me().yaw = c.rotation.y
	for way: String in ["forward", "left", "back", "right", "forward", "right", "back", "left"]:
		press(way)
		press("sprint", way in ["left", "right"])
		for i in 70:
			await get_tree().physics_frame
			worst = maxf(worst, _on_ground(me()))
			inside = inside and CrumpetWalk.inside(Vector2(me().deck.at.x, me().deck.at.z), 0.15)
			drawn = maxf(drawn, me().global_position.distance_to(c.deck_pose(me().deck.at).origin))
		press(way, false)
	press("sprint", false)
	check(worst < 0.30, "up and down over the plates our feet stay on them (%.0f cm at most)" % (worst * 100.0))
	check(inside and _aboard() and me().deck.up, "and the edge stops us everywhere (%v)" % me().deck.at)
	check(drawn < 0.05, "we are where we stand")
	# Over the neck onto its head.
	await _feet(0.0, -6.4)
	me().yaw = c.rotation.y
	press("forward")
	var there := await until(func() -> bool: return me().deck.at.z < -10.6, 6.0)
	press("forward", false)
	check(there and me().deck.at.y > 2.6, "over the neck onto its head (%v)" % me().deck.at)
	check(me().hands.prompt == "After 8 vegetables it lets you steer. 0 so far", "which says what it would like (%s)" % me().hands.prompt)


## While it swims and turns, in sight of nothing but water.
func _on_the_way() -> void:
	await _hop_on(1.0, 2.6)
	await _day(2.30)
	var from := c.global_position
	var at := me().deck.at
	var off := 0.0
	for i in 600:
		await get_tree().physics_frame
		off = maxf(off, me().global_position.distance_to(c.deck_pose(me().deck.at).origin))
	var went := Vector2(c.global_position.x - from.x, c.global_position.z - from.z).length()
	check(went > 5.0 and went < 14.0, "it swims along slowly, %.1f m in ten seconds" % went)
	check(me().deck.at.distance_to(at) < 0.01 and off < 0.05, "and we stand where we stood")
	check(not me().swimming and not me().under and me().oxygen >= Save.tank_seconds() - 0.1, "dry and with air")
	# The night goes by while we stand there, and then half a year.
	for jump: float in [3.04, 4.5, 40.3, 2.0]:
		await _day(jump)
		check(_aboard() and me().deck.at.distance_to(at) < 0.01 and me().global_position.distance_to(c.deck_pose(at).origin) < 0.05, "a jump of the clock to day %.1f leaves us standing" % jump)
	await _day(2.2)


func _off_and_on() -> void:
	await _hop_on(5.2, 1.0)
	me().yaw = c.rotation.y - PI / 2
	press("forward")
	await wait(0.25)
	await tap("up")
	var off := await until(func() -> bool: return not _aboard() and me().boat() == null, 3.0)
	press("forward", false)
	await wait(1.2)
	var q := c.global_transform.affine_inverse() * me().global_position
	check(off and me().swimming and absf(q.x) > 6.0, "over the side with a hop, and into the sea (%v)" % q)
	# Swimming straight at it, we slide off and never get in.
	var inside := 0.0
	face(c.global_transform * Vector3(0, -0.4, 0))
	press("forward")
	for i in 240:
		await get_tree().physics_frame
		q = c.global_transform.affine_inverse() * (me().global_position + Vector3.UP * 0.8)
		inside = minf(inside, CrumpetHull.gap(q))
	press("forward", false)
	check(inside > -0.45, "swimming against it we slide along (%.2f m in)" % -inside)
	# Down from above, like off a pier or a roof.
	me().teleport(c.global_transform * Vector3(-0.6, 6.0, 1.2))
	me().swimming = false
	check(await until(func() -> bool: return _aboard() and me().deck.up, 4.0), "falling onto it we stand on it")
	await wait(0.3)
	check(_on_ground(me()) < 0.05 and Vector2(me().deck.at.x + 0.6, me().deck.at.z - 1.2).length() < 0.9, "right where we came down (%v)" % me().deck.at)
	check(me().hands.keys.contains("Space  Hop"), "Space hops, as on a boat (%s)" % me().hands.keys)
	Save.crumpet.met = true


func _fish() -> void:
	await _hop_on(4.9, -0.6)
	await _day(1.3)
	me().yaw = c.rotation.y - PI / 2
	me().pitch = -0.05
	Save.gear["line"] = 2
	me().hold("rod")
	await wait(0.2)
	check(await cast_to(0.20, 5.0), "the line goes out from its back (%s)" % [said.slice(-1)])
	var q := c.global_transform.affine_inverse() * me().bobber
	check(CrumpetHull.gap(q) > 0.2, "and the float lies beside it (%v)" % q)
	check(c.in_shade(me().hook) and c.bite_rate(me().hook) > 1.4 and c.bite_rate(me().hook + Vector3(60, 0, 0)) == 1.0, "in its shade they bite faster")
	await wait(1.6)
	var ids := FishDB.ids()
	var live := {"dozeling": 0, "parasole": 0}
	var near := true
	for f: Shoal.Fish in world.shoal.fish.values():
		var id: String = ids[f.species]
		if live.has(id):
			live[id] += 1
			near = near and f.pos.distance_to(c.global_position) < 60.0
	check(live.dozeling == 5 and live.parasole == 4 and near, "two kinds live under it (%s)" % [live])
	check(FishNotes.where(world, ids.find("dozeling")) == "3 to 10 m, only in Crumpet's shade", "and the log says where (%s)" % FishNotes.where(world, ids.find("dozeling")))
	var got := await fish_once(90.0)
	check(got == "caught", "caught one from its back (%s)" % got)
	# A short throw rolls off it.
	await _feet(0.0, 0.0)
	me().yaw = c.rotation.y - PI / 2
	await cast_to(0.12, 3.0)
	q = c.global_transform.affine_inverse() * me().bobber
	check(CrumpetHull.gap(q) > 0.1, "a short throw rolls off into the water (%v)" % q)
	me().angler.cancel()
	await wait(0.2)


func _puddle() -> void:
	await _hop_on(-0.8, -2.4)
	Save.buffs.clear()
	me().hold_item("")
	var words := await _look(Vector3(CrumpetHull.PUDDLE.x, CrumpetHull.PUDDLE_TOP, CrumpetHull.PUDDLE.y))
	check(words == "E  Sit in the warm puddle", "the puddle says what it's for (%s)" % words)
	await tap("interact")
	await wait(0.3)
	check(me().sitting and me().deck.resting and CrumpetHull.wet(me().deck.at), "and we sit in it")
	check(not Save.buffs.has("warm"), "it takes a little")
	await wait(CrumpetHands.SOAK + 0.5)
	check(Save.buffs.has("warm") and float(Save.buffs.get("rested", 0.0)) > Clock.DAY * 0.5, "then we're warm and well rested (%s)" % [Save.buffs])
	await tap("interact")
	await wait(0.2)
	check(not me().sitting and _on_ground(me()) < 0.06 and me().hands.prompt != "E  Stand up", "E stands up again")
	await _feet(1.6, 3.3)
	words = await _look(Vector3(1.4, CrumpetHull.CAMP_Y, 4.2))
	check(words == "E  Sit in the grass", "anywhere else there's grass to sit in (%s)" % words)
	await tap("interact")
	await wait(0.2)
	check(me().sitting and me().hands.prompt == "E  Stand up", "")
	press("forward")
	await wait(0.2)
	press("forward", false)
	check(not me().sitting and _aboard(), "and walking off gets us up")


func _apples() -> void:
	await _day(4.4)
	await _hop_on(0.6, -0.5)
	Save.pack = {}
	var got := 0
	for i in CrumpetModel.APPLES:
		var words := await _look(CrumpetModel.tree_at() + CrumpetModel.HANGS[i])
		if words != "E  Pick a honey apple":
			check(false, "apple %d can be picked (%s)" % [i, words])
			continue
		await tap("interact")
		await wait(0.5)
		got += 1
	check(got == 4 and Save.count(CrumpetData.APPLE) == 4, "four honey apples (%d)" % Save.count(CrumpetData.APPLE))
	check(c.ripe() == 0, "and that's all for today")
	var no := await _look(CrumpetModel.tree_at() + Vector3(-1.2, 2.6, 0))
	check(no == "No ripe apples left. More tomorrow", "which the tree says (%s)" % no)
	c.ask("apple", {"n": 0})
	await wait(0.3)
	check(Save.count(CrumpetData.APPLE) == 4, "asking again gives nothing")
	await _day(5.3)
	check(c.ripe() == 15, "the next day they're back")
	check(Items.LIST.has(CrumpetData.APPLE) and Items.mesh_of(CrumpetData.APPLE).get_surface_count() > 0 and Items.name_of(CrumpetData.APPLE) == "Honey apple", "it's food with a picture of its own")


func _vegetables() -> void:
	await _hop_on(0.0, -12.3)
	c.fed = 0
	Save.pack = {}
	Save.give({"carrot": 9, "wood": 2, "stone": 1})
	me().hold_item("stone")
	check(not (await _look(CrumpetHull.MOUTH)).contains("Give"), "it isn't offered a stone")
	me().hold_item("carrot")
	var words := await _look(CrumpetHull.MOUTH)
	check(words == "E  Give Crumpet the carrot", "with a carrot in our paw (%s)" % words)
	for i in 8:
		await until(func() -> bool: return not c.face.busy(), 8.0)
		await _look(CrumpetHull.MOUTH)
		await tap("interact")
		await wait(0.3)
		if i == 0:
			check(c.face.busy() and me().hands.prompt == "Crumpet is chewing", "it chews, slowly (%s)" % me().hands.prompt)
			var before := Save.count("carrot")
			c.offer("feed", "carrot")
			await wait(0.4)
			check(Save.count("carrot") == before and c.fed == 1, "a second one while it chews comes back to us")
	check(c.fed == 8 and Save.count("carrot") == 1 and Save.crumpet.fed == 8, "eight carrots later it's ours for life (%d, %d left)" % [c.fed, Save.count("carrot")])
	check(said.any(func(s: String) -> bool: return s.contains("The map shows where it goes")) and said.any(func(s: String) -> bool: return s.contains("Climb on and steer")), "it said so after three and after eight")
	# Tricks: not a vegetable, too far off.
	c.offer("feed", "wood")
	await wait(0.4)
	check(Save.count("wood") == 2 and c.fed == 8, "wood comes back")
	await until(func() -> bool: return not c.face.busy(), 8.0)
	await _feet(2.9, -6.6)
	check(not (await _look(CrumpetHull.HEAD)).contains("Give"), "nobody feeds the back of its head (%s)" % me().hands.prompt)
	await _feet(0, 6.5)
	c.offer("feed", "carrot")
	await wait(0.4)
	check(Save.count("carrot") == 1 and c.fed == 8, "and so does a carrot from too far away")
	# The usual way: swimming in front of it.
	c.ask("detach")
	await wait(0.3)
	me().teleport(c.global_transform * Vector3(0.6, -0.9, -16.0))
	await wait(0.8)
	words = await _look(CrumpetHull.MOUTH)
	check(words == "E  Give Crumpet the carrot" and me().swimming, "a swimmer holds it up to its mouth (%s)" % words)
	await tap("interact")
	await wait(0.4)
	check(c.fed == 9 and Save.count("carrot") == 0, "and it takes it")


func _head() -> void:
	await _day(1.25)
	await _hop_on(0.2, -11.2)
	me().hold("rod")
	await wait(0.2)
	check(me().hands.prompt == "E  Sit down and steer", "now its head has a place for us (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return c.crew[0] == me().id and not me().deck.up, 2.0), "and we sit on it")
	await wait(0.3)
	var eye := c.global_transform.affine_inverse() * me().camera.global_position
	check(eye.y > 3.4 and eye.z < -9.0, "high up, with the sea before us (%v)" % eye)
	var from := c.global_position
	var heading := c.rotation.y
	press("forward")
	await wait(3.0)
	var pace := c.motion.length()
	press("sprint")
	await wait(3.0)
	check(pace > 1.2 and pace < 1.9 and c.motion.length() > pace + 0.3 and c.motion.length() < 2.6, "it goes where we steer, slowly (%.1f and %.1f m/s)" % [pace, c.motion.length()])
	press("left")
	await wait(3.0)
	press("left", false)
	check(angle_difference(heading, c.rotation.y) > 0.4, "and turns (%.2f)" % angle_difference(heading, c.rotation.y))
	press("sprint", false)
	press("forward", false)
	check(c.global_position.distance_to(from) > 10.0, "")
	# Full speed at the pier.
	c._stand_at(Vector3(-26.0, 0, -50.0), -PI / 2)
	await wait(0.2)
	press("forward")
	press("sprint")
	await wait(9.0)
	press("forward", false)
	press("sprint", false)
	check(c.global_position.x < -13.5 and c.global_position.x > -17.5 and c.fits(c.global_position), "it stops softly at the pier (%.1f)" % c.global_position.x)
	await wait(1.0)
	var left_at := c.global_position
	await tap("up")
	check(await until(func() -> bool: return c.crew[0] == 0 and me().deck.up, 2.0), "Space gets us up")
	await wait(0.3)
	check(CrumpetWalk.on_head(me().deck.at) and _on_ground(me()) < 0.05, "standing on its head (%v)" % me().deck.at)
	check(not c.plan.is_empty() and c.plan.legs.size() > 0, "it has a plan of its own")
	# Over to the pier with dry feet, and back on.
	await _feet(0.0, -13.1)
	face(Vector3(c.global_position.x + 15.4, Scenery.DECK, c.global_position.z))
	await wait(0.15)
	check(me().hands.prompt == "E  Step over", "from its nose it's a step to the pier (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.8)
	check(not _aboard() and not me().swimming and me().is_on_floor() and absf(me().global_position.x) < 1.6, "and we stand on the planks (%v)" % me().global_position)
	face(c.global_transform * Vector3(0, 1.9, -12.6))
	await wait(0.15)
	check(me().hands.prompt == "E  Climb onto Crumpet", "from there E climbs back on (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(_aboard, 2.0), "")
	await wait(0.2)
	await _day(1.70)
	await _day(2.02)
	check(c.global_position.distance_to(left_at) < 1.5, "it stays through the night (%.1f m)" % c.global_position.distance_to(left_at))


## A day later it's on its way again, clear of everything, and back on its round in time.
func _back_on_its_round() -> void:
	var day := 1.3
	var before := c.pose_at(day)
	var jump := 0.0
	var hits := 0
	var land := -INF
	var night := 0
	var from := Vector2(before.x, before.z)
	while day < float(c.plan.until) + 1.0:
		day += 0.004
		var p := c.pose_at(day)
		jump = maxf(jump, Vector2(p.x - before.x, p.z - before.z).length())
		before = p
		if Vector2(p.x, p.z).distance_to(from) > 9.0:
			land = maxf(land, world.terrain.height(p.x, p.z))
			if not c.fits(Vector3(p.x, 0, p.z), p.y):
				hits += 1
		if c.swimming_at(day) and fposmod(day, 1.0) > 0.66:
			night += 1
	check(c.pose_at(2.0).is_equal_approx(c.pose_at(1.4)) and c.pose_at(float(c.plan.until) - 0.02).distance_to(c.pose_at(1.4)) > 20.0, "after a day it sets off")
	check(jump < 3.2 and hits == 0 and land < -3.0 and night == 0, "back to its round, by day, without a jump or a bump (%.1f m, %d, %.1f, %d)" % [jump, hits, land, night])
	var far := c.pose_at(float(c.plan.until) + 0.3).distance_to(CrumpetWay.pose(float(c.plan.until) + 0.3))
	check(far < 0.01, "and then it follows the clock again")


# ------------------------------------------------------------------ others in its way

## Somebody lives where it wants to rest, and on its way there.
func _houses() -> void:
	await _day(2.02)
	c._set_plan({})
	c._stand_at(Vector3(CrumpetWay.place(0).x, 0, CrumpetWay.place(0).y), CrumpetWay.look(0))
	var here := Pieces.cell_of(c.global_position)
	check(world.base.why_not("floor", Vector3i(here.x, 0, here.z), 0) == "Crumpet is lying here", "nobody builds on it (%s)" % world.base.why_not("floor", Vector3i(here.x, 0, here.z), 0))
	var goal := CrumpetWay.place(1)
	var middle := CrumpetWay.leg(1).at(CrumpetWay.leg(1).long * 0.5)
	for at: Vector2 in [goal, middle]:
		for x in range(-1, 2):
			for z in range(-1, 2):
				var cell := Pieces.cell_of(Vector3(at.x, 0.2, at.y)) + Vector3i(x, 0, z)
				world.base._add.rpc(world.base._next_id, "pod", Vector3i(cell.x, 0, cell.z), 0, Vector3.ZERO, 0.0, {}, false)
	await wait(0.4)
	check(world.base.pieces.size() == 18, "two houses on the sea (%d)" % world.base.pieces.size())
	await until(func() -> bool: return not c.plan.is_empty(), 5.0)
	check(not c.plan.is_empty(), "it sees them before it sets off")
	var close := INF
	var jump := 0.0
	var day := 2.02
	var before := c.pose_at(day)
	while day < 6.0:
		day += 0.004
		var p := c.pose_at(day)
		jump = maxf(jump, Vector2(p.x - before.x, p.z - before.z).length())
		before = p
		for piece: Base.Piece in world.base.pieces.values():
			close = minf(close, Vector2(piece.at().x - p.x, piece.at().z - p.z).length())
	var rests := c.pose_at(3.5)
	var beside := Vector2(rests.x, rests.z).distance_to(goal)
	check(beside > 10.0 and beside < 55.0, "it rests beside the house (%.0f m off)" % beside)
	check(close > 9.0 and jump < 3.2, "and swims round them, %.0f m off at least (%.1f)" % [close, jump])
	check(c.pose_at(5.0).distance_to(CrumpetWay.pose(5.0)) < 0.01, "two days later it's back on its round")
	# Somebody builds right in front of it while it swims.
	await _day(4.0)
	c._set_plan({})
	await _day(4.2)
	var ahead := CrumpetWay.leg(2).at(CrumpetWay.leg(2).metres(4.2) + 45.0)
	var cell := Pieces.cell_of(Vector3(ahead.x, 0.2, ahead.y))
	world.base._add.rpc(world.base._next_id, "pod", Vector3i(cell.x, 0, cell.z), 0, Vector3.ZERO, 0.0, {}, false)
	await until(func() -> bool: return not c.plan.is_empty(), 5.0)
	close = INF
	day = c.today
	while day < 4.9:
		var p := c.pose_at(day)
		close = minf(close, Vector2(ahead.x - p.x, ahead.y - p.z).length())
		day += 0.004
	check(not c.plan.is_empty() and close > 9.0, "also when it was built just now (%.0f m)" % close)
	# An old world, with a house right where the clock has it lying.
	await _day(9.5)
	c._set_plan({})
	await wait(0.2)
	var lies := CrumpetWay.pose(9.5)
	cell = Pieces.cell_of(Vector3(lies.x, 0.2, lies.z))
	world.base._add.rpc(world.base._next_id, "pod", Vector3i(cell.x, 0, cell.z), 0, Vector3.ZERO, 0.0, {}, false)
	await until(func() -> bool: return c.fits(c.global_position), 6.0)
	await wait(0.3)
	var off := Vector2(c.global_position.x - lies.x, c.global_position.z - lies.z).length()
	check(c.fits(c.global_position) and off > 9.0 and off < 50.0, "with a house right where it would lie it lies beside it (%.0f m)" % off)
	check(c.pose_at(10.05).distance_to(c.pose_at(9.6)) < 0.5 and c.pose_at(13.0).distance_to(CrumpetWay.pose(13.0)) < 0.01, "and goes on with its round in time")
	for id: int in world.base.pieces.keys():
		world.base._remove.rpc(id)
	await wait(0.3)
	c._set_plan({})


func _ships() -> void:
	await _day(3.0)
	c._set_plan({})
	await _day(3.4)
	var boat := world.shipyard._new_ship(7, c.global_transform * Vector3(4.5, 0, 1.0), 0.4, Ship.ACORN)
	boat.look_finished()
	await wait(4.0)
	var q := c.global_transform.affine_inverse() * boat.global_position
	check(CrumpetHull.push(q, 0.9, true).length() < 0.35, "a boat against it slides off (%v)" % q)
	# From the boat onto its back.
	me().teleport(boat.global_position + Vector3(0, 0.3, 0) + c.global_basis.x * 2.2)
	await wait(0.3)
	world.shipyard.order(7, "board")
	await until(func() -> bool: return world.shipyard.aboard(me().id) == boat, 2.0)
	await wait(0.4)
	check(world.shipyard.aboard(me().id) == boat, "we're in the boat")
	world.shipyard._snap(boat, c.global_transform * Vector3(15.0, 0, 0.5), c.rotation.y + PI / 2)
	await wait(0.2)
	press("forward")
	await wait(6.0)
	press("forward", false)
	q = c.global_transform.affine_inverse() * boat.global_position
	check(CrumpetHull.push(q, 1.35, true).length() < 0.8 and absf(q.x) < 14.0, "steering it at Crumpet we come alongside and no further (%v)" % q)
	world.shipyard._snap(boat, c.global_transform * Vector3(7.4, 0, 1.0), boat.rotation.y)
	await wait(0.3)
	var words := await _look(Vector3(5.0, 0.7, 1.0))
	check(words == "E  Climb onto Crumpet", "from a boat E climbs over too (%s)" % words)
	await tap("interact")
	check(await until(_aboard, 2.0) and not boat.crew.has(me().id), "and the seat in the boat is free")
	await wait(0.3)
	check(me().deck.up and _on_ground(me()) < 0.05, "")
	world.shipyard.ships.erase(7)
	boat.queue_free()


func _small_ones() -> void:
	await _hop_on(0.6, 3.2)
	await _day(3.4)
	Save.give({"carrot": 3})
	me().hold("rod")
	for i in 3:
		var k := c.kids.all[i]
		k.at = Vector2(-2.6 + i * 1.6, 5.0)
		k.state = CrumpetKids.SIT
		k.left = 30.0
	await wait(0.3)
	me().hold_item("carrot")
	var came := await until(func() -> bool: return c.kids.all.all(func(k: CrumpetKids.Kid) -> bool: return k.at.distance_to(Vector2(0.6, 3.2)) < 1.7), 14.0)
	check(came, "all three come toddling after a carrot")
	var k := c.kids.all[1]
	var words := await _look(Vector3(k.seen.x, CrumpetHull.height(k.seen.x, k.seen.y) + 0.12, k.seen.y))
	check(words.begins_with("E  Pet "), "and like to be petted (%s)" % words)
	await tap("interact")
	await wait(0.2)
	check(c.kids.all.any(func(kid: CrumpetKids.Kid) -> bool: return kid.glad > 0.0), "which makes it hop")
	me().hold("rod")
	k.state = CrumpetKids.WALK
	k.at = Vector2(0.4, 7.4)
	k.goal = Vector2(0.4, 30.0)
	k.left = 20.0
	check(await until(func() -> bool: return k.state == CrumpetKids.SEA, 25.0), "one plops into the sea")
	k.left = 1.0
	var wet := true
	for i in 300:
		await get_tree().physics_frame
		wet = wet and (k.state != CrumpetKids.SEA or CrumpetHull.gap(Vector3(k.at.x, 0, k.at.y)) > -0.7)
	check(wet, "and swims round the shell, not through it")
	check(await until(func() -> bool: return k.state != CrumpetKids.SEA and k.at.y < 7.0, 80.0), "until it climbs up at the back")
	# Its nose tickles.
	await _hop_on(0.0, -10.8)
	me().yaw = c.rotation.y
	press("forward")
	press("sprint")
	check(await until(func() -> bool: return c.face.since_sneeze() < 1.0, 4.0), "running over its nose makes it sneeze")
	press("forward", false)
	press("sprint", false)


func _night() -> void:
	await _day(3.85)
	await wait(0.5)
	check(c.face.asleep(), "at night it sleeps")
	await _hop_on(0.0, -12.3)
	Save.give({"carrot": 2})
	me().hold_item("carrot")
	var before := Save.count("carrot")
	check((await _look(CrumpetHull.MOUTH)) == "Crumpet is asleep", "and says so")
	c.offer("feed", "carrot")
	await wait(0.4)
	check(Save.count("carrot") == before, "it isn't fed in its sleep")
	check(await until(func() -> bool: return c.kids.all.all(func(k: CrumpetKids.Kid) -> bool: return k.state == CrumpetKids.SLEEP), 110.0), "the small ones lie in a heap by the tree (%s)" % [c.kids.all.map(func(k: CrumpetKids.Kid) -> Array: return [k.state, k.at, k.left])])


func _save_and_load() -> void:
	await _day(3.4)
	await _hop_on(-1.2, 4.6)
	c.fed = 5
	c.apples_day = 3
	c.apples_gone = 5
	Clock.now = Clock.DAY * 3.4
	await wait(0.3)
	world.save_world()
	Save.store()
	Net.leave()
	await wait(0.4)
	check(world.shipyard.riders.is_empty() and c.fed == 0, "leaving the world leaves nothing behind")
	Net.play_solo()
	_calm()
	await wait(0.6)
	check(_aboard() and me().deck.up and Vector2(me().deck.at.x + 1.2, me().deck.at.z - 4.6).length() < 0.05 and _on_ground(me()) < 0.05, "back in the world we stand where we stood (%v)" % me().deck.at)
	check(c.fed == 5 and c.ripe() == 10, "it still knows us, and which apples are gone (%d, %d)" % [c.fed, c.ripe()])
	check(Vector2(c.global_position.x, c.global_position.z).distance_to(Vector2(CrumpetWay.pose(c.today).x, CrumpetWay.pose(c.today).z)) < 1.0, "and it's where the clock says")
	c.face.chew("pea")
	c.face.sneeze()
	c._coming_at = 5000.0
	world.shipyard._time = 5000.0
	c.reset()
	world.shipyard._time = 0.0
	check(not c.face.busy() and c.face.since_sneeze() > 50.0 and c._coming_at < 0.0, "nothing of the last world is left in its head")
	check(CrumpetData.tidy({"met": 3, "fed": NAN}) == CrumpetData.fresh() and Crumpet.tidy_plan({"at": Vector2(NAN, 0)}).is_empty() and Crumpet.tidy_plan({"at": Vector2.ZERO, "yaw": 0.0, "until": 2.0, "legs": [[1.0, "x"]]}).is_empty(), "a broken save is taken as an empty one")


# ------------------------------------------------------------------ two computers

func _flag(title: String) -> void:
	FileAccess.open("%s/%s" % [sync, title], FileAccess.WRITE).store_string("1")


func _wait_flag(title: String, seconds := 40.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists("%s/%s" % [sync, title]), seconds)


func _friend() -> Player:
	for p: Player in world.players.values():
		if not p.local:
			return p
	return null


func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT)}) == "", "Hazel opens her world")
	_calm()
	await _day(2.20)
	await _hop_on(1.2, 3.4)
	c.fed = 7
	_flag("open")
	check(await _wait_flag("joined"), "Moss joins while she stands on it")
	await until(func() -> bool: return _friend() != null and world.shipyard.aboard(_friend().id) == c, 20.0)
	var moss := _friend()
	check(moss != null and world.shipyard.aboard(moss.id) == c, "and climbs on")
	await wait(1.0)
	check(moss.global_position.distance_to(c.deck_pose(moss.deck._seen).origin) < 0.4 and _on_ground(moss) < 0.05, "she sees him on the ground there (%v)" % moss.deck.at)
	_flag("seen")
	check(await _wait_flag("tricked", 60.0), "Moss has tried his tricks")
	check(c.fed == 7, "none of them counted (%d)" % c.fed)
	check(world.shipyard.aboard(moss.id) == c and CrumpetWalk.inside(Vector2(moss.deck.at.x, moss.deck.at.z), -0.05), "and he's still on it, wherever he says he is")
	check(await until(func() -> bool: return c.fed == 8, 30.0), "his carrot does")
	check(await until(func() -> bool: return c.crew[0] == moss.id, 30.0), "now he sits on its head")
	var from := c.global_position
	var mine := me().deck.at
	check(await _wait_flag("steered", 40.0), "")
	check(c.global_position.distance_to(from) > 6.0 and me().deck.at.distance_to(mine) < 0.01 and me().global_position.distance_to(c.deck_pose(mine).origin) < 0.1, "she rides along, standing where she stood (%.1f m)" % c.global_position.distance_to(from))
	_flag("ridden")
	check(await until(func() -> bool: return _friend() == null, 30.0), "he's gone, with the steering in his paws")
	await wait(0.6)
	check(c.crew[0] == 0 and not c.plan.is_empty() and c.kept.has("Moss"), "it stays where it is and has a plan (%s)" % [c.kept])
	_flag("alone")
	check(await until(func() -> bool: return _friend() != null and world.shipyard.aboard(_friend().id) == c, 40.0), "and when he comes back he stands on it again")
	await _wait_flag("done", 40.0)
	await wait(0.5)


func _guest() -> void:
	Save.player_name = "Moss"
	check(await _wait_flag("open", 60.0), "")
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and me() != null and world.players.size() == 2, 30.0), "Moss is in Hazel's world")
	me().angler.message.connect(func(words: String) -> void: said.append(words))
	await wait(1.5)
	var hazel := _friend()
	check(world.shipyard.aboard(hazel.id) == c and hazel.deck.up, "he sees Hazel on its back")
	check(_on_ground(hazel) < 0.06 and Vector2(hazel.deck.at.x - 1.2, hazel.deck.at.z - 3.4).length() < 0.12, "right where she stands (%v)" % hazel.deck.at)
	var p := CrumpetWay.pose(Clock.now / Clock.DAY)
	check(Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() < 1.5 and c.fed == 7, "it's where the clock says, and the count is hers (%d)" % c.fed)
	_flag("joined")
	await _hop_on(-0.5, 4.4)
	check(_aboard() and me().deck.up, "he climbs on")
	await wait(0.6)
	var off := 0.0
	for i in 120:
		await get_tree().physics_frame
		off = maxf(off, me().global_position.distance_to(c.deck_pose(me().deck.at).origin))
	check(off < 0.1 and _on_ground(me()) < 0.05, "and stands still while it swims (%.2f m)" % off)
	check(await _wait_flag("seen"), "")
	await _feet(1.2, 4.6)
	face(hazel.global_position + Vector3.UP * 1.2)
	await wait(0.4)
	check(me().hands.prompt.begins_with("E  "), "they can touch paws up there (%s)" % me().hands.prompt)
	# Tricks.
	Save.pack = {}
	Save.give({"carrot": 3, "wood": 1, "pea": 1})
	me().hold_item("carrot")
	await wait(0.4)
	c.offer("feed", "carrot")
	await wait(0.6)
	check(Save.count("carrot") == 3, "a carrot from the other end comes back (%d)" % Save.count("carrot"))
	await _feet(0.0, -12.3)
	await wait(0.4)
	c.offer("feed", "pea")
	await wait(0.6)
	check(Save.count("pea") == 1, "peas he doesn't hold come back")
	c.offer("feed", "wood")
	await wait(0.6)
	check(Save.count("wood") == 1, "so does wood")
	c._ask.rpc_id(1, "feed", {"item": "carrot"}, 0)
	c._ask.rpc_id(1, "feed", {"item": 7}, 5)
	c._ask.rpc_id(1, "board", {"at": Vector3(NAN, 0, 0)}, 0)
	c._ask.rpc_id(1, "head", {}, 0)
	c._ask.rpc_id(1, "apple", {"n": 99}, 0)
	c._swim.rpc_id(1, c.lease, 1, Vector3(400, 0, 400))
	await wait(0.8)
	check(c.crew[0] == 0 and Save.count(CrumpetData.APPLE) == 0, "nothing for nothing")
	me().deck.at = Vector3(300, 0, 300)
	await get_tree().physics_frame
	await wait(0.3)
	await _feet(0.0, -12.3)
	await wait(0.3)
	_flag("tricked")
	# And the honest way.
	await _look(CrumpetHull.MOUTH)
	check(me().hands.prompt == "E  Give Crumpet the carrot", "(%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return c.fed == 8, 4.0) and Save.count("carrot") == 2, "held out at its mouth it's taken")
	await _feet(0.2, -11.3)
	me().hold("rod")
	await wait(0.5)
	check(me().hands.prompt == "E  Sit down and steer", "(%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return c.crew[0] == me().id and not me().deck.up, 4.0), "he sits on its head")
	await wait(0.4)
	var from := c.global_position
	var back := 0.0
	press("forward")
	press("left")
	for i in 420:
		var was := c.global_position
		await get_tree().physics_frame
		back = maxf(back, was.distance_to(c.global_position))
	press("left", false)
	press("forward", false)
	check(c.global_position.distance_to(from) > 6.0 and back < 0.3, "and steers without being pulled back (%.1f m, %.2f)" % [c.global_position.distance_to(from), back])
	await wait(0.6)
	_flag("steered")
	await _wait_flag("ridden")
	Net.leave()
	check(await _wait_flag("alone", 40.0), "")
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and me() != null and _aboard(), 30.0), "back again he's on it")
	await wait(1.0)
	check(me().deck.up and _on_ground(me()) < 0.06 and not me().swimming, "on his feet (%v)" % me().deck.at)
	check(c.crew[0] == 0 and not c.plan.is_empty() and Vector2(c.global_position.x - c.plan.at.x, c.global_position.z - c.plan.at.y).length() < 1.5, "and it lies where he left it")
	_flag("done")
	await wait(1.0)
