extends Bot
## Far out, before that night and after it: tools/test.sh outside [--coop]

const T := preload("res://src/great/great_times.gd")
const PORT := 24769

var role := ""
var out: GreatOutside


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	out = world.great.outside
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _alone()
	finish()


func _alone() -> void:
	Net.play_solo()
	await get_tree().process_frame
	_quiet()
	await _before()
	await _after()
	await _home_by_nose()
	await _presents()
	_houses()


func _quiet() -> void:
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["rain", 0.0]]:
		Net.set_rule(rule[0], rule[1])


## The next night on which it may happen, in the middle of it.
func _a_night(after: int) -> int:
	var day := after
	while not GreatOutside.a_night_for_it(day):
		day += 1
	Clock.now = Clock.DAY * (day - 1 + 0.86)          # days are counted from 1
	return day


func _out_at(spot: Vector2) -> void:
	me().teleport(Vector3(spot.x, 0.2, spot.y))
	await wait(0.4)


func _before() -> void:
	var calm := world.calm
	world.great.done = false
	var day := _a_night(6)
	await _out_at(Vector2(40, -120))
	out._think()
	check(not calm.there(), "close to home nothing happens")
	await _out_at(Vector2(180, -390))
	check(Vector2(me().global_position.x, me().global_position.z).length() > GreatOutside.OUT, "far out: %.0f m from home" % Vector2(me().global_position.x, me().global_position.z).length())
	Clock.now = Clock.DAY * (day - 1 + 0.35)
	out._think()
	check(not calm.there(), "nor by day")
	Clock.now = Clock.DAY * (day - 1 + 0.86)
	world.great.done = true
	out._think()
	check(not calm.there(), "nor once she's been here")
	world.great.done = false
	out._think()
	check(calm.there() and out.last_day == day, "by night, far out, the sea goes still")
	await wait(9.0)
	var spot := Vector2(me().global_position.x, me().global_position.z)
	check(CalmPatch.rough(spot.x, spot.y) < 0.05 and Great.flees(me().global_position) > 0.9 and Great.flees(Vector3.ZERO) == 0.0, "as glass round us, and the fish are gone, but not at home (%.2f, %.2f)" % [CalmPatch.rough(spot.x, spot.y), Great.flees(me().global_position)])
	var low: Vector4 = calm.now.low
	check(Vector2(low.x, low.y).distance_to(spot) > 20.0 and Vector2(low.x, low.y).distance_to(spot) < 45.0, "the dark place lies beside us, not under us (%.0f m)" % Vector2(low.x, low.y).distance_to(spot))
	check(main.hud._note_left <= 0.0 or not world.great._line.visible, "nobody says a word about it")
	check(await until(func() -> bool: return not calm.there(), 24.0), "and then the waves come back")
	await wait(0.5)
	check(Great.flees(me().global_position) == 0.0 and CalmPatch.rough(spot.x, spot.y) == 1.0, "and the fish")
	out._think()
	Clock.now += Clock.DAY
	out._think()
	check(not calm.there(), "not again the same night, nor the next")
	var nights := 0
	for d in 60:
		nights += int(GreatOutside.a_night_for_it(d))
	check(nights > 28 and nights < 52, "nor on every night one could wait for it (%d of 60)" % nights)
	var kept: Variant = JSON.parse_string(JSON.stringify(world.great.save_state()))
	out.last_day = -99
	world.great.load_state(kept)
	check(out.last_day == day, "the world remembers the day")
	world.great.load_state({"done": false})
	check(out.last_day == -99, "and an older world has none")
	# Slept away in the middle of it.
	out.still(me())
	await wait(3.0)
	world.great.shift(200.0)
	check(await until(func() -> bool: return not calm.there(), 9.0), "whoever sleeps it away wakes to waves")


## Puts us out there on a day on which she comes, late enough in it.
func _a_day(after: int) -> int:
	var day := after
	while not GreatOutside.a_day_for_it(day) or GreatOutside.comes_from(day) > 0.6:
		day += 1
	Clock.now = Clock.DAY * (day - 1 + 0.62)
	return day


func _bed_of(kind: int) -> GreatVisit:
	out._gone()
	out._comes.rpc([kind, me().id, 1.0, 1], Clock.now, -1.0)
	return out.visit


## On to that second of the visit. The clock and the boat go on by themselves.
func _to(t: float) -> void:
	out._began = Clock.now - t
	await wait(0.4)


func _after() -> void:
	var great := world.great
	great.done = true
	out.reset()
	await _out_at(Vector2(180, -390))
	var day := _a_day(20)
	out._look_left = 9999.0
	for i in 12:
		out._think(1.0)
	check(out.visit == null, "nobody is met the moment they come out here")
	for i in 4:
		out._think(1.0)
	check(out.visit != null and out.last_day == day and out.many == 1, "after a while she comes")
	check(out.visit.kind == GreatVisit.Kind.ALONG, "the first time right beside us")
	var began := Vector2(me().global_position.x, me().global_position.z)
	var least := 99.0
	var out_of_sea := 0.0
	var fast := 0.0
	var last := out.visit.head().origin
	var before_ := out.visit.t
	while out.visit != null and out.visit.t < 14.6:
		await get_tree().process_frame
		if out.visit == null:
			break
		var h := out.visit.head()
		if out.visit.t > before_ and before_ > 0.2:
			fast = maxf(fast, h.origin.distance_to(last) / (out.visit.t - before_))
		before_ = out.visit.t
		last = h.origin
		if h.origin.y > -20.0:
			least = minf(least, out.visit.gap(me().global_position))
		out_of_sea = maxf(out_of_sea, h.origin.y)
	var visit := out.visit
	if visit == null:
		check(false, "she stays for a while (%.1f s, now %.1f, began %.1f)" % [before_, Clock.now, out._began])
		return
	check(visit.t > 14.0 and visit.here(), "she comes up (%.1f m)" % out_of_sea)
	check(least > 1.0, "beside us and never over us (%.1f m)" % least)
	check(fast < 40.0, "without a jump (%.0f m a second at most)" % fast)
	check(began.distance_to(Vector2(me().global_position.x, me().global_position.z)) < 14.0, "and nobody is thrown about")
	await _to(26.0)
	var h := visit.head()
	for i in GreatBody.BONES - 1:
		if visit.bones[i].distance_to(visit.bones[i + 1]) < 1.0:
			print("odd bone ", i, " ", visit.bones[i])
	check(visit.gap(me().eye()) < GreatOutside.PAWS, "when we lie still she comes close enough for a paw (%.1f m)" % visit.gap(me().eye()))
	face(h * Vector3(12.0 * visit.turn, 6.0, -30.0))
	await wait(0.3)
	check(me().hands.prompt == "E  Pet", "E  Pet (%s)" % me().hands.prompt)
	var before := visit.purr
	out._pet.rpc_id(1)
	await wait(1.2)
	check(visit.petted.size() == 1 and visit.purr > before + 0.3, "and she purrs (%.2f, before %.2f)" % [visit.purr, before])
	# Alone in the world, and it's all there: nothing in this needs a second player.
	check(world.players.size() == 1, "all of it alone")
	me().teleport(Vector3(20, 0.2, -300))
	out._think(1.0)
	await wait(0.3)
	out._think(1.0)
	check(visit.ends <= visit.t + 0.5, "whoever goes home is left alone")
	await _to(visit.ends + 7.0)
	check(visit.head().origin.y < -20.0, "she goes under (%.0f m)" % visit.head().origin.y)
	await _to(visit.ends + GreatVisit.SINKS + 0.5)
	check(out.visit == null and Great.guest == null and not GreatSea.on, "and the sea is as before")
	await _out_at(Vector2(180, -390))
	for i in 20:
		out._think(1.0)
	check(out.visit == null, "once a day is enough")
	# Which days, and what comes when.
	var days := 0
	for d in 100:
		days += int(GreatOutside.a_day_for_it(d))
	check(days > 45 and days < 75, "not every day either (%d of 100)" % days)
	var kinds: Array = []
	var twice := false
	for i in 40:
		kinds.append(GreatOutside.kind_at(i))
		twice = twice or i > 0 and kinds[i] == kinds[i - 1]
	check(not twice, "never the same twice in a row")
	check(kinds[0] == GreatVisit.Kind.ALONG and [0, 1, 2, 3, 4].all(func(k: int) -> bool: return kinds.slice(0, 5).has(k) and kinds.slice(25, 30).has(k)), "and each kind once before one comes again")
	out.many = 2
	out.last_day = 33
	out.brought = 33
	var kept: Variant = JSON.parse_string(JSON.stringify(great.save_state()))
	Clock.now = Clock.DAY * 40.0
	out.reset()
	great.load_state(kept)
	check(out.last_day == 33 and out.many == 2 and out.brought == 33, "all of it is kept")
	for bad: Variant in [{"out": 5}, {"out": {"day": "x", "many": -4, "brought": NAN, "gifts": [1]}}, {"out": {"gifts": {"here": [1, 2, 3], "many": "a"}}}, {"out": {"gifts": {"here": [99, 0, 0, 0, 0, 1, 1]}}}, {"out": {"gifts": {"here": [1, INF, 0, 0, 0, 1, 1]}}}]:
		great.load_state(bad)
	check(out.many >= 0 and out.presents.here.is_empty(), "and nothing odd in a save breaks it")
	check(not GreatVisit.row_ok([9, 1, 1.0, 1]) and not GreatVisit.row_ok([0, 1, 0.5, 1]) and not GreatVisit.row_ok(null), "nor in what comes over the line")
	great.done = true
	# Every kind once from beginning to end, with a boat that goes its way.
	for kind: int in 5:
		var one := _bed_of(kind)
		one.ends = 24.0
		var at := Vector3(180, 0.2, -390)
		var close := 99.0
		var body := 99.0
		var t := 0.0
		var worst := 0.0
		while not one.over():
			t += 1.0 / 60.0
			at += (Vector3(3.0, 0, 1.4) * float(t < 15.0) + one.shove(at)) / 60.0
			one.go(t, at, 1.0 / 60.0)
			if one.head().origin.y > -20.0:
				close = minf(close, one.gap(at))
			# The rest of her goes by at a distance, too, folded mane and all.
			for i in range(3, GreatBody.BONES - 3):
				var p := one.bones[i]
				if p.y + one.thick[i] > -1.0:
					body = minf(body, Vector2(p.x - at.x, p.z - at.z).length() - sqrt(maxf(one.thick[i] * one.thick[i] - p.y * p.y, 0.0)))
			for i in GreatBody.BONES - 1:
				worst = maxf(worst, absf(one.bones[i].distance_to(one.bones[i + 1]) - GreatMotion.GAP) if i > 0 else 0.0)
		check(close > 0.5 and body > 1.0, "kind %d: nobody is swum over (her head %.1f m away, the rest %.1f)" % [kind, close, body])
		check(worst < 6.0, "and she stays as long as she is (%.1f m off at most)" % worst)
	out._gone()


func _home_by_nose() -> void:
	out.reset()
	world.great.done = true
	Clock.now = Clock.DAY * (60 + 0.4)
	await _out_at(Vector2(0, -SeaMap.EDGE - 1.0))
	out._look_left = 9999.0
	for i in 4:
		out._think(1.0)
	check(out.visit != null and out.visit.kind == GreatVisit.Kind.HOME, "whoever pushes against the edge is fetched")
	var from := Vector2(me().global_position.x, me().global_position.z).length()
	var least := 99.0
	var fast := 0.0
	while out.visit != null and out.visit.t < out.visit.ends:
		var was := me().global_position
		await get_tree().physics_frame
		fast = maxf(fast, me().global_position.distance_to(was) / get_physics_process_delta_time())
		if out.visit != null and out.visit.t > GreatVisit.BUMP:
			least = minf(least, out.visit.gap(me().global_position))
	var to := Vector2(me().global_position.x, me().global_position.z).length()
	check(from - to > 50.0, "and pushed home on the tip of her nose (%.0f m)" % (from - to))
	check(least > 0.3, "in front of it, not inside (%.1f m)" % least)
	check(fast < 22.0, "gently (%.0f m a second at most)" % fast)
	out._gone()


func _presents() -> void:
	var g := out.presents
	world.great.done = true
	out.reset()
	g._look_left = 9999.0
	me().teleport(Vector3(0, 6.0, 30))
	await wait(0.3)
	Clock.now = Clock.DAY * 80.05
	g._think()
	check(g.here.is_empty() and g.next_day == Clock.day() + 2, "not on the very next morning")
	Clock.now += Clock.DAY * 2.0
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -50))
	await wait(0.3)
	g._think()
	check(g.here.is_empty(), "nobody sees her bring it")
	me().teleport(Vector3(0, 6.0, 30))
	await wait(0.3)
	g._think()
	check(not g.here.is_empty() and g.here[0] == GreatPresents.Kind.SPRAT, "the first one is very small")
	check(g.wet() > 0.9, "and the planks are wet")
	Clock.now += Clock.DAY * 0.5
	check(g.wet() == 0.0, "until noon")
	Clock.now -= Clock.DAY * 0.5
	var fish := Save.bag.size()
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -57.0))
	await wait(0.4)
	face(GreatPresents._at(g.here) + Vector3.UP * 0.05)
	await wait(0.3)
	check(me().hands.prompt == "E  Take a very small fish", "E  Take a very small fish (%s)" % me().hands.prompt)
	g._take.rpc_id(1)
	await wait(0.3)
	check(g.here.is_empty() and Save.bag.size() == fish + 1, "it's ours")
	var next := g.next_day
	check(next >= Clock.day() + 2 and next <= Clock.day() + 4, "the next one takes some days")
	# Each of the others: there, taken, and put up at home.
	for kind: int in [GreatPresents.Kind.SHELL, GreatPresents.Kind.BOAT, GreatPresents.Kind.BUOY, GreatPresents.Kind.BONES]:
		var spot := g.place_for(kind)
		check(spot.is_finite(), "%s has a place" % GreatPresents.NAMES[kind])
		g.bring(kind, Vector3(spot.x, INF, spot.y), spot.z, Clock.day())
		await wait(0.2)
		var item: String = GreatPresents.ITEMS[kind]
		var had := Save.count(item)
		me().teleport(Vector3(spot.x, Scenery.DECK + 0.1, spot.y + 4.0))
		await wait(0.3)
		g._take.rpc_id(1)
		await wait(0.3)
		check(Save.count(item) == had + 1 and g.here.is_empty(), "taken: %s" % Items.name_of(item))
		check(Items.LIST[item].place == item and Pieces.LIST[item].cost == {item: 1}, "and it can be put up")
	# A fish as big as a house is cut up, and leaves its bones.
	var spot := g.place_for(GreatPresents.Kind.FISH)
	g.bring(GreatPresents.Kind.FISH, Vector3(spot.x, INF, spot.y), spot.z, Clock.day())
	me().teleport(Vector3(spot.x, 1.5, spot.y + 3.0))
	await wait(0.4)
	Save.bag.clear()
	for i in GreatPresents.PIECES:
		Clock.now += 1.0
		me().teleport(Vector3(spot.x, 1.5, spot.y + 3.0))
		await wait(0.12)
		g._take.rpc_id(1)
		await wait(0.12)
	check(Save.bag.size() == GreatPresents.PIECES, "%d pieces of the big fish" % Save.bag.size())
	check(not g.here.is_empty() and g.here[0] == GreatPresents.Kind.BONES, "and its bones are left")
	var kept: Variant = JSON.parse_string(JSON.stringify(g.save_state()))
	g.reset()
	g.load_state(kept)
	check(not g.here.is_empty() and g.here[0] == GreatPresents.Kind.BONES and g._node != null, "it still lies there after loading")
	g.reset()
	# The buoy she had on her nose is there the next morning.
	Clock.now = Clock.DAY * 90.05
	g.next_day = Clock.day() + 3
	g.many = 1
	out.brought = Clock.day() - 1
	me().teleport(Vector3(0, 6.0, 30))
	await wait(0.3)
	g._think()
	check(not g.here.is_empty() and g.here[0] == GreatPresents.Kind.BUOY and out.brought < 0, "what she had on her nose yesterday lies there today")
	g.reset()
	# On the pier there may be things of ours: hers go beside them.
	Net.set_rule("free_building", true)
	var first := g.place_for(GreatPresents.Kind.SHELL)
	me().teleport(Vector3(-0.8, Scenery.DECK + 0.1, first.y + 2.2))
	await wait(0.4)
	var no := world.base.build("stool", Vector3i.ZERO, 0, Vector3(first.x, Scenery.DECK, first.y), 0.0)
	await wait(0.4)
	var other := g.place_for(GreatPresents.Kind.SHELL)
	check(no.is_empty() and other.is_finite() and other != first, "never on something of ours (%s)" % no)
	# Put up: a seat in the shell, and a bell on the buoy.
	var base := world.base
	me().teleport(Vector3(-24, 1.5, 2))
	await wait(0.4)
	var y := world.terrain.height(-24, -2)
	Save.give({GreatThings.SHELL: 1})
	var why := base.build(GreatThings.SHELL, Vector3i.ZERO, 0, Vector3(-24, y, -1.6), 0.0)
	await wait(0.5)
	var shell: Base.Piece = null
	for p: Base.Piece in base.pieces.values():
		if p.kind == GreatThings.SHELL:
			shell = p
	check(why.is_empty() and shell != null and Save.count(GreatThings.SHELL) == 1, "the shell is put up (%s)" % why)
	if shell != null:
		me().sit(shell)
		await wait(0.3)
		check(me().sitting, "one can sit in it")
		me().stand_up()


## Things players have built along the way of that one night: the ride goes over them, and where she lies in the
## sea there's fog round them for as long.
func _houses() -> void:
	var plain := GreatMotion.made(T.Act.RIDE) as GreatFlight
	var high := plain.head_at(9.0).origin.y
	var list := PackedVector3Array()
	for f: float in [260.0, 420.0, 620.0]:
		list.append(Vector3(plain.on_way(f).x, plain.on_way(f).z, 19.0))
	for w: int in range(44, 68, 2):
		list.append(Vector3(GreatFlight.WAY[w].x + 12.0, GreatFlight.WAY[w].z, 19.0))
	var over := list.size()
	for at: Vector3 in [GreatLeap.OUT, GreatLeap.IN, Vector3(-32, 0, -121)]:
		list.append(Vector3(at.x, at.z, 14.0))
	check(GreatFog.roofs_ok(list) and not GreatFog.roofs_ok([1]) and not GreatFog.roofs_ok(PackedVector3Array([Vector3(NAN, 0, 5)])), "only places on the map count")
	GreatFog.use(list)
	var ride := GreatMotion.made(T.Act.RIDE) as GreatFlight
	check(ride != plain, "she thinks about her way anew")
	var acts := {T.Act.LEAP: GreatMotion.made(T.Act.LEAP), T.Act.FACE: GreatMotion.made(T.Act.FACE), T.Act.RIDE: ride}
	for act: int in acts:
		GreatFog.look_through(act, acts[act])
	var was := 0
	var through := 0
	var bare := ""
	for i in list.size():
		var r := list[i]
		for act: int in acts:
			var m: GreatMotion = acts[act]
			for n in range(0, m.frames, 15):
				if act == T.Act.RIDE and i < over and n < 58 * 30:
					was += int(GreatFog.touches(plain, n, Vector2(r.x, r.y), r.z, 0.0))
					through += int(GreatFog.touches(ride, n, Vector2(r.x, r.y), r.z, 0.0) and not _in_fog(act, m.begin + n / 30.0, r))
				if GreatFog.touches(m, n, Vector2(r.x, r.y), r.z, 0.0) and not _in_fog(act, m.begin + n / 30.0, r):
					bare = "act %d, %.1f s, %s" % [act, m.begin + n / 30.0, r]
	check(was > 20 and through == 0, "the ride goes over a house and not through it (%d times before, %d now)" % [was, through])
	check(bare.is_empty(), "and where it can't, there's fog (%s)" % bare)
	# One house on the way isn't to be felt more than the bends are.
	GreatFog.use(PackedVector3Array([Vector3(GreatFlight.WAY[52].x + 12.0, GreatFlight.WAY[52].z, 12.0)]))
	var usual := _jolt(plain)
	var jolt := _jolt(GreatMotion.made(T.Act.RIDE))
	check(jolt < usual * 1.35, "gently (%.0f m/s² at most, %.0f without)" % [jolt, usual])
	GreatFog.use(PackedVector3Array())
	var again := GreatMotion.made(T.Act.RIDE) as GreatFlight
	check(is_equal_approx(again.head_at(9.0).origin.y, high) and GreatFog.banks.is_empty(), "with nothing in the way it's the ride it always was")


func _jolt(m: GreatMotion) -> float:
	var most := 0.0
	for n in m.frames - 2:
		most = maxf(most, (m.heads[n + 2].origin - m.heads[n + 1].origin * 2.0 + m.heads[n].origin).length() * 900.0)
	return most


func _in_fog(act: int, t: float, r: Vector3) -> bool:
	for b: Array in GreatFog.banks:
		if b[0] == act and t > float(b[1]) - 0.6 and t < float(b[2]) + 0.6 and Vector2(b[3], b[4]).distance_to(Vector2(r.x, r.y)) < 24.0:
			return true
	return false


# ------------------------------------------------------------------ two of us

func _host() -> void:
	Net.play_solo()
	await wait(0.4)
	world.great.done = true
	world.save_world()
	Net.leave()
	await wait(0.4)
	Net.settings.port = coop_port(PORT)
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens")
	_quiet()
	world.lurker.set_physics_process(false)
	world.great.done = true
	out._look_left = 9999.0
	out.presents._look_left = 9999.0
	Clock.now = Clock.DAY * 30.6
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "guest is in")
	var guest: Player = world.players[world.players.keys().filter(func(id: int) -> bool: return id != 1)[0]]
	me().teleport(Vector3(190, 0.2, -388))
	check(await until(func() -> bool: return guest.global_position.distance_to(Vector3(180, 0, -390)) < 20.0, 20.0), "the guest is out there")
	await wait(0.5)
	out.come(guest, GreatVisit.Kind.ALONG)
	check(out.visit != null and out.visit.who == guest.id, "she comes to the guest")
	check(await until(func() -> bool: return out.visit != null and out.visit.petted.size() > 0, 60.0), "the guest pets her, and it shows here")
	check(await until(func() -> bool: return world.players.size() == 1, 40.0), "the guest goes")
	out._look_left = 0.0
	check(await until(func() -> bool: return out.visit == null or out.visit.ends < 60.0, 5.0), "and she doesn't wait for somebody who's gone")
	out._gone()
	out.presents.bring(GreatPresents.Kind.SHELL, Vector3(0.45, INF, -57.6), 0.25, Clock.day())
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "back again")
	check(await until(func() -> bool: return out.presents.here.is_empty(), 40.0), "the guest took the shell")
	await until(func() -> bool: return world.players.size() == 1, 40.0)


func _guest() -> void:
	Save.player_name = "Hazel"
	await wait(2.5)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 20.0), "guest is in")
	await wait(1.0)
	me().teleport(Vector3(180, 0.2, -390))
	check(await until(func() -> bool: return out.visit != null, 40.0), "she comes here too")
	check(await until(func() -> bool: return out.visit != null and out.visit.t > GreatVisit.UP + 2.0, 40.0), "and is up")
	var other: Player = world.players[1]
	check(out.visit.gap(me().global_position) > 0.5 and out.visit.gap(other.global_position) > 0.5, "beside us, and over nobody (%.1f and %.1f m)" % [out.visit.gap(me().global_position), out.visit.gap(other.global_position)])
	check(await until(func() -> bool: return out.visit != null and out.visit.gap(me().eye()) < GreatOutside.PAWS, 25.0), "close enough")
	out._pet.rpc_id(1)
	check(await until(func() -> bool: return out.visit != null and out.visit.petted.size() == 1, 4.0), "petted")
	await wait(1.5)
	Net.leave()
	await wait(1.0)
	check(out.visit == null and Great.guest == null and not GreatSea.on, "left: nothing stays")
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "back again")
	check(await until(func() -> bool: return Net.active and not out.presents.here.is_empty(), 25.0), "what lies on the pier is there for whoever comes later")
	# From the beach nobody takes it.
	me().teleport(Vector3(0, 8, 20))
	await wait(1.0)
	out.presents._take.rpc_id(1)
	await wait(0.8)
	check(not out.presents.here.is_empty() and Save.count(GreatThings.SHELL) == 0, "not from far away")
	me().teleport(Vector3(0.2, Scenery.DECK + 0.1, -54.6))
	await wait(1.0)
	out.presents._take.rpc_id(1)
	check(await until(func() -> bool: return Save.count(GreatThings.SHELL) == 1, 4.0) and out.presents.here.is_empty(), "taken")
	Net.leave()
	await wait(0.5)
