extends Bot
## The big things for the home: the aquarium tunnel, grand furniture, a lighthouse.
## Alone, then a host and a guest: tools/test.sh grand [--solo|--coop]

const SHELF := Vector3i(2, -4, 30)
const DECK := Vector3i(14, 0, -15)
const HILL := Vector3(-20, 0, -4)

var _role := "solo"
var _sync := ""
var b: Base
var _refused: Array[String] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	Engine.max_fps = 0 if _role == "solo" else 90
	await start()
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	b = world.base
	b.said.connect(func(words: String) -> void: _refused.append(words))
	match _role:
		"solo": await _solo()
		"host": await _host()
		"guest": await _guest()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _write(what: String, words := "x") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	return FileAccess.get_file_as_string(_sync.path_join(what))


func walk_to(to: Vector3, seconds := 5.0, close := 0.35) -> bool:
	var there := false
	press("forward")
	var left := seconds
	while left > 0.0 and not there:
		face(Vector3(to.x, me().eye().y, to.z))
		me().pitch = 0.0
		await get_tree().physics_frame
		left -= 1.0 / 60.0
		there = Vector2(to.x - me().global_position.x, to.z - me().global_position.z).length() < close
	press("forward", false)
	return there


func _last(kind: String) -> Base.Piece:
	var best: Base.Piece
	for p: Base.Piece in b.pieces.values():
		if p.kind == kind and (best == null or p.id > best.id):
			best = p
	return best


func _put(kind: String, c: Vector3i, dir := 0) -> String:
	var why := b.build(kind, c, dir, Vector3.ZERO, 0.0)
	await wait(0.1)
	return why


func _stand(kind: String, at: Vector3, yaw := 0.0) -> String:
	var why := b.build(kind, Vector3i.ZERO, 0, at, yaw)
	await wait(0.1)
	return why


func _solo() -> void:
	Save.world_rules[0] = {"rain": 0, "free_building": true, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Clock.now = Clock.DAY * 3.3
	await wait(0.3)
	await _money()
	await _tunnel()
	await _furniture()
	await _lighthouse()
	await _saved()


func _money() -> void:
	for id: String in GrandData.IDEAS:
		var idea: Dictionary = Ideas.LIST[id]
		check(idea.branch == "Big plans" and idea.price >= 2000 and idea.pieces.all(func(k: String) -> bool: return Ideas.for_piece(k) == id), "%s is a big plan for $%d" % [idea.name, idea.price])
	for kind: String in GrandData.PIECES:
		check(Pieces.sample(kind) != null and Pieces.sample(kind).get_surface_count() > 0 and Topics.IDEAS.has(Ideas.for_piece(kind)), "%s has a picture, and shows up some day" % Pieces.LIST[kind].name)


func _tunnel() -> void:
	var c := SHELF
	me().teleport(Pieces.center(c) + Vector3(0, 1, 6))
	check((await _put("big_dome", c)).is_empty(), "a dome to start from")
	var line := [Vector3i(2, 0, 0), Vector3i(3, 0, 0), Vector3i(4, 0, 0), Vector3i(4, 0, 1), Vector3i(4, 0, 2)]
	var whys: Array = []
	for at: Vector3i in line:
		whys.append(await _put(ReefHome.TUNNEL, c + at))
	whys.append(await _put("pod", c + Vector3i(4, 0, 3)))
	check(whys.all(func(w: String) -> bool: return w.is_empty()), "five bits of tunnel round a bend, and a pod at the end %s" % [whys])
	check(ReefRooms.join(b, c + Vector3i(2, 0, 0), 2) == ReefRooms.Join.PORT and ReefRooms.join(b, c + Vector3i(3, 0, 0), 0) == ReefRooms.Join.WIDE and ReefRooms.join(b, c + Vector3i(4, 0, 2), 1) == ReefRooms.Join.PORT, "it opens to dome, pod and more of itself")
	check(b.reef.can_get_in(c + Vector3i(4, 0, 1)) and b.in_air(c + Vector3i(3, 0, 0), Pieces.center(c + Vector3i(3, 0, 0)) + Vector3.UP), "dry inside, and the way in counts for all of it")
	check((await _put("pod", c + Vector3i(3, 1, 0))).contains("round on top"), "nothing stands on it")
	check((await _put("hatch", c + Vector3i(3, 0, 0))).contains("own floor"), "and its floor stays")
	check((await _put(ReefHome.DOOR, c + Vector3i(3, 0, 0), 1)).is_empty(), "a sea door fits in its side")
	check((await _stand("stool", Pieces.center(c + Vector3i(3, 0, 0)) + Vector3(0, 0, -0.9))).is_empty(), "furniture stands in it")
	check(_tunnel_at(c + Vector3i(3, 0, 0)).parts.bare and not _tunnel_at(c + Vector3i(4, 0, 1)).parts.bare, "the shells make room for it")
	# On foot from the dome to the pod, and somebody who lives here finds the way as well.
	me().teleport(Pieces.center(c) + Vector3(0, 0.1, 0))
	await wait(0.3)
	var ok := await walk_to(Pieces.center(c + Vector3i(4, 0, 0)) + Vector3(0, 0, 0.1), 9.0)
	ok = ok and await walk_to(Pieces.center(c + Vector3i(4, 0, 3)), 6.0)
	check(ok and not me().swimming and absf(me().global_position.y - Pieces.level_y(c.y)) < 0.3, "walked through it into the pod (%v)" % me().global_position)
	world.neighbours.rooms.dirty = true
	world.neighbours.rooms.index()
	var way := world.neighbours.walk.route(Pieces.center(c) + Vector3(1, 0, 1), Pieces.center(c + Vector3i(4, 0, 3)))
	check(not way.is_empty() and way.points.size() > 2, "a neighbour finds the way through it")
	var tail := _tunnel_at(c + Vector3i(4, 0, 2))
	check(b._refund_cost(tail).is_empty() or b._refund_cost(tail).get("glass", 0) == 5, "what it cost comes back")
	check(ReefHome.extra(ReefHome.TUNNEL, -8).get("scrap", 0) > 0, "deeper down it needs plates like a pod")
	b.take_down(tail.id)
	await wait(0.2)
	check(not b.is_room(tail.cell) and _tunnel_at(c + Vector3i(4, 0, 1)).parts.open == 8, "one bit taken down, and the one before it closes")


func _tunnel_at(c: Vector3i) -> Base.Piece:
	return b.piece_in(Base.key(c, 1))


func _room() -> void:
	for x in 4:
		for z in 4:
			await _put("floor", DECK + Vector3i(x, 0, z))
	for x in 2:
		for z in 2:
			for d in ([2] if x == 0 else []) + ([3] if z == 0 else []):
				await _put("wall", DECK + Vector3i(x, 0, z), d)
	for x in 2:
		for z in 2:
			await _put("floor", DECK + Vector3i(x, 1, z))


func _furniture() -> void:
	me().teleport(Pieces.center(DECK) + Vector3(0, 1, 0))
	await _room()
	var o := Pieces.center(DECK)
	me().teleport(o + Vector3(3, 0.1, 3))
	check((await _stand(GrandData.SOFA, o + Vector3(0.5, 0, 0.5))).is_empty(), "the corner sofa fits in a corner")
	var sofa := _last(GrandData.SOFA)
	check((await _stand("table", o + Vector3(1.3, 0, 1.3))).is_empty(), "a table stands in the L")
	check(not (await _stand("table", o + Vector3(1.6, 0, -0.6))).is_empty(), "but not on the seats")
	b.take_down(_last("table").id)
	# All four places, one after the other: each looks out into the room.
	var snug := world.together.snug
	for side in 4:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, GrandLooks.SEATS[GrandData.SOFA][side][1])
		me().teleport(GrandLooks.seat(sofa, side) * Vector3(1, 0, 1) + Vector3.UP * (o.y + 0.05) + out * 1.0)
		await wait(0.15)
		me().sit(sofa)
		await wait(0.3)
		var look := Vector3.FORWARD.rotated(Vector3.UP, me().yaw)
		check(me().sitting and snug.rows[sofa.id][side] == 1 and me().global_position.distance_to(GrandLooks.seat(sofa, side)) < 0.05 and look.dot(out) > 0.99, "place %d of the sofa" % (side + 1))
		me().stand_up()
		await wait(0.2)
		check(not me().sitting and not snug.rows.has(sofa.id) and me().is_on_floor(), "and up again")
	# The chandelier.
	me().teleport(o + Vector3(3, 0.1, 3))
	check(b.why_not(GrandData.CHANDELIER, Vector3i.ZERO, 0, o + Vector3(8.0, 1.5, 8.0), 0.0).contains("Hang it"), "a chandelier wants a ceiling")
	check((await _stand(GrandData.CHANDELIER, o + Vector3(2.5, 2.36 - 0.78, 2.5))).is_empty(), "and hangs from this one")
	var lamp := _last(GrandData.CHANDELIER)
	check(lamp.data.get("on", false) and lamp.parts.light.visible, "it's lit")
	b.ask(lamp.id, "toggle")
	await wait(0.2)
	check(not b.pieces[lamp.id].data.on and not b.pieces[lamp.id].parts.light.visible, "and can be put out")
	check(b.why_keep(b.piece_in(Base.key(DECK + Vector3i(1, 1, 1), 0)).id).contains("chandelier"), "the ceiling stays while it hangs there: %s" % b.why_keep(b.piece_in(Base.key(DECK + Vector3i(1, 1, 1), 0)).id))
	var dome := Pieces.center(SHELF)
	me().teleport(dome + Vector3(0, 0.1, 1))
	check((await _stand(GrandData.CHANDELIER, dome + Vector3(0, 2.55, 0))).is_empty(), "one in the dome, on a chain")
	check((await _stand(GrandData.CHANDELIER, Pieces.center(SHELF + Vector3i(4, 0, 0)) + Vector3(0, TunnelLooks.TALL - 0.05 - 0.78, 0))).is_empty(), "and one in the tunnel")
	# The piano.
	me().teleport(o + Vector3(6, 0.1, 5))
	await wait(0.2)
	check((await _stand(GrandData.PIANO, o + Vector3(6.5, 0, 7.0), 0.0)).is_empty(), "the piano stands")
	var piano := _last(GrandData.PIANO)
	for song: Dictionary in Tunes.SONGS:
		var part := Tunes.part(Tunes.SONGS.find(song), "piano")
		check(part != null and absf(part.get_length() - Tunes.length(Tunes.SONGS.find(song))) < 0.05, "“%s” has a part for it, as long as the song" % song.name)
	me().teleport(piano.pos + Vector3(0, 0.05, -1.8))
	await wait(0.2)
	me().hold("rod")
	me().sit(piano)
	await wait(0.4)
	check(me().sitting and Band.at_piano(me()) and not me().can_fish_in_water(), "sat down at the keys, and the rod stays quiet")
	press("reel")
	await wait(0.5)
	check(world.play.band.on.has(1) and world.play.band.on[1].item == GrandData.PIANO and me().angler.state == Angler.State.IDLE, "holding the button plays")
	press("reel", false)
	await wait(0.4)
	check(not world.play.band.on.has(1), "and letting go stops")
	me().stand_up()
	await wait(0.2)
	check(not me().sitting and me().global_position.z < piano.pos.z - 1.4, "up from the bench, behind it")
	check((await _stand(GrandData.CLOCK, o + Vector3(9.0, 0, 0.0))).is_empty() and (await _stand(GrandData.RUG, o + Vector3(6.0, 0, 2.5))).is_empty(), "a clock and a rug")
	check((await _stand("table", o + Vector3(6.0, 0, 2.5))).is_empty(), "things stand on the rug")


func _lighthouse() -> void:
	var at := HILL
	at.y = world.terrain.height(at.x, at.z)
	me().teleport(at + Vector3(0, 0.5, 5))
	await wait(0.2)
	check(Tower.pull(b, at) == 1.0, "no light yet")
	check((await _stand(GrandData.TOWER, at, 0.0)).is_empty(), "the lighthouse stands on the island")
	var tower := Tower.of(b)
	check(tower != null, "and is known")
	check(b.why_not(GrandData.TOWER, Vector3i.ZERO, 0, at + Vector3(0, 0, 12), 0.0).contains("One"), "one is enough")
	check(b.why_not("floor", Pieces.cell_of(at + Vector3.UP * 2.0), 0, Vector3.ZERO, 0.0) == "The lighthouse stands here", "nothing is built through it")
	check(Gauges.marks(world, me()).any(func(m: Array) -> bool: return m[2] == "Your light"), "it's on the compass and the map")
	Clock.now = Clock.DAY * 3.3
	check(Tower.pull(b, at + Vector3(30, 0, 30)) == 1.0, "guests come as always before noon")
	Clock.now = Clock.DAY * 3.5
	check(Tower.pull(b, at + Vector3(30, 0, 30)) < 0.9 and Tower.pull(b, at + Vector3(200, 0, 0)) == 1.0, "and sooner in the evening, near it")
	# In at the door, all the way up, out on the balcony, once round, and down again.
	me().teleport(at + Vector3(0, 0.4, 4.6))
	await wait(0.4)
	var ok := await walk_to(at + Vector3(0, 0, 1.1), 6.0)
	check(ok and Tower.inside(b, me().global_position + Vector3.UP), "in through the door (%v)" % (me().global_position - at))
	check(not world.weather.exposed(me().eye()), "no rain in here")
	ok = await _climb(at, TowerLooks.FROM - 15.0, TowerLooks.TO + 30.0)
	check(ok and absf(me().global_position.y - at.y - TowerLooks.TOP) < 0.15, "up the stairs (%v)" % (me().global_position - at))
	ok = await walk_to(at + TowerLooks.at(0.0, 1.3, 0), 4.0)
	ok = ok and await walk_to(at + TowerLooks.at(0.0, 2.3, 0), 4.0)
	check(ok, "out of the door at the top")
	for i in range(1, 13):
		ok = ok and await walk_to(at + TowerLooks.at(i * 30.0, 2.46, 0), 3.0)
	check(ok and absf(me().global_position.y - at.y - TowerLooks.TOP) < 0.15, "once round the balcony")
	for i in 8:                                    # and against the rail from every side
		face(at + TowerLooks.at(i * 45.0, 9.0, TowerLooks.TOP))
		press("forward")
		press("up")
		await wait(0.5)
		press("up", false)
		press("forward", false)
	await wait(0.6)
	check(me().global_position.y > at.y + TowerLooks.TOP - 0.2, "nobody falls over the rail (%v)" % (me().global_position - at))
	ok = true
	var from := rad_to_deg(atan2(me().global_position.x - at.x, me().global_position.z - at.z))
	for i in range(1, 9):
		ok = ok and await walk_to(at + TowerLooks.at(lerpf(from, 0.0, i / 8.0), 2.46, 0), 3.0)
	ok = ok and await walk_to(at + TowerLooks.at(0.0, 1.2, 0), 4.0)
	ok = ok and await _climb(at, TowerLooks.TO + 40.0, TowerLooks.FROM - 20.0)
	check(ok and me().global_position.y < at.y + 1.0, "and all the way down (%v)" % (me().global_position - at))
	check(await walk_to(at + Vector3(0, 0, 5.0), 6.0), "out of the house")


## Round and round between two angles of the stairs.
func _climb(at: Vector3, from: float, to: float) -> bool:
	var n := ceili(absf(to - from) / 20.0)
	for i in n + 1:
		var spot := at + TowerLooks.at(lerpf(from, to, float(i) / n), 1.18, 0)
		if not await walk_to(spot, 3.0, 0.3):
			print("NOTE stuck at %.0f, %v" % [lerpf(from, to, float(i) / n), me().global_position - at])
			return false
	return true


func _saved() -> void:
	var rows := b.save_state()
	var had := b.pieces.size()
	b.load_state(rows)
	await wait(0.3)
	check(b.pieces.size() == had and Tower.of(b) != null and _last(GrandData.PIANO) != null, "all of it is there after loading")
	var tower := Tower.of(b)
	b.take_down(tower.id)
	await wait(0.2)
	check(Tower.of(b) == null, "the lighthouse comes down again")


# ------------------------------------------------------------------ two of us

func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "free_building": true, "free_ideas": true, "hunger": 0.0, "thirst": 0.0}
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(18998)
	check(Net.host({"port": port, "keep_packs": "server"}).is_empty(), "host opened")
	Clock.now = Clock.DAY * 3.3
	await wait(0.3)
	var o := Pieces.center(DECK)
	me().teleport(o + Vector3(0, 1, 0))
	for x in 4:
		for z in 4:
			await _put("floor", DECK + Vector3i(x, 0, z))
	await _stand(GrandData.SOFA, o + Vector3(0.5, 0, 0.5))
	await _stand(GrandData.PIANO, o + Vector3(6.5, 0, 6.0))
	me().teleport(Pieces.center(SHELF) + Vector3(0, 1, 6))
	await _put("pod", SHELF)
	await _put(ReefHome.TUNNEL, SHELF + Vector3i(1, 0, 0))
	me().teleport(o + Vector3(3, 0.1, 3))
	_write("port", str(port))
	check(await until(func() -> bool: return world.players.size() > 1, 60.0), "a guest came by")
	var guest: int = world.players.keys().filter(func(id: int) -> bool: return id != 1)[0]
	var sofa := _last(GrandData.SOFA)
	await _read("sits")
	var row: Array = world.together.snug.rows.get(sofa.id, [])
	check(row.size() == 4 and guest in row, "they sit on the sofa: %s" % [row])
	var side := row.find(guest)
	me().teleport(sofa.pos + Vector3(0.6, 0.1, 0.6))
	await wait(0.3)
	me().sit(sofa)
	await wait(0.5)
	row = world.together.snug.rows[sofa.id]
	check(row.find(1) >= 0 and row.find(1) != side, "and there's a place for me: %s" % [row])
	_write("both", str(row.find(1)))
	await _read("plays")
	check(await until(func() -> bool: return world.play.band.on.has(guest) and world.play.band.on[guest].item == GrandData.PIANO, 5.0), "the piano is heard here too")
	_write("heard")
	await _read("tower")
	check(await until(func() -> bool: return Tower.of(b) != null, 10.0), "the guest built the lighthouse")
	check(await until(func() -> bool: return b.is_room(SHELF + Vector3i(2, 0, 0)), 10.0), "and one more bit of tunnel")
	_write("done")
	await _read("bye")


func _guest() -> void:
	var port := (await _read("port")).to_int()
	Net.join("127.0.0.1:%d" % port)
	check(await until(func() -> bool: return Net.active and world.me != null and _last(GrandData.PIANO) != null, 40.0), "the guest is in, and sees the piano")
	await wait(1.0)
	check(ReefRooms.join(b, SHELF, 0) == ReefRooms.Join.PORT, "the tunnel joins the pod here as well")
	var sofa := _last(GrandData.SOFA)
	me().teleport(sofa.pos + Vector3(-0.1, 0.1, 1.2))
	await wait(0.8)
	me().sit(sofa)
	await wait(0.6)
	check(me().sitting, "sits on the sofa")
	_write("sits")
	await _read("both")
	await wait(0.4)
	var row: Array = world.together.snug.rows.get(sofa.id, [])
	check(row.count(0) == 2, "two of four places taken: %s" % [row])
	var host: Player = world.players[1]
	check(host.sitting and host.global_position.distance_to(GrandLooks.seat(sofa, row.find(1))) < 0.4, "and the host is drawn on theirs")
	me().stand_up()
	await wait(0.4)
	var piano := _last(GrandData.PIANO)
	me().teleport(piano.pos + Vector3(0, 0.1, -1.8))
	await wait(0.8)
	me().sit(piano)
	await wait(0.6)
	press("reel")
	await wait(0.8)
	_write("plays")
	await _read("heard")
	press("reel", false)
	me().stand_up()
	await wait(0.3)
	var at := HILL
	at.y = world.terrain.height(at.x, at.z)
	me().teleport(at + Vector3(0, 0.5, 5))
	await wait(1.0)
	check((await _stand(GrandData.TOWER, at)).is_empty(), "asked for a lighthouse")
	me().teleport(Pieces.center(SHELF + Vector3i(2, 0, 0)) + Vector3(0, 1, 4))
	await wait(1.0)
	check((await _put(ReefHome.TUNNEL, SHELF + Vector3i(2, 0, 0))).is_empty(), "and for a bit of tunnel")
	check(await until(func() -> bool: return Tower.of(b) != null and b.is_room(SHELF + Vector3i(2, 0, 0)), 10.0), "both stand")
	_write("tower")
	await _read("done")
	_write("bye")
