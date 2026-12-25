extends Bot
## Behind the rock gate, after that night: tools/test.sh nest [--coop]

const PORT := 24773

var role := ""
var den: GreatHome


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	den = world.great.den
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _alone()
	finish()


func _quiet() -> void:
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["rain", 0.0]]:
		Net.set_rule(rule[0], rule[1])


func _spot(x: float, z: float, up := 0.1) -> Vector3:
	return den.nest.global_transform * Vector3(x, den.nest.sand(x, z).x + up, z)


func _lane(z: float, x := 0.0) -> Vector2:
	var p := GreatNest.place() * Vector3(x, 0, z)
	return Vector2(p.x, p.z)


func _alone() -> void:
	Net.play_solo()
	await get_tree().process_frame
	_quiet()
	await _shut_before()
	await _the_way()
	await _ground()
	await _things()
	await _her()
	await _three()
	await _far_out()
	await _asleep()
	await _kept()
	await _no_screen()


func _shut_before() -> void:
	world.great.done = false
	await wait(0.2)
	check(not GreatNest.open and den.nest == null, "before that night there's nothing behind the gate")
	var out := _lane(GreatNest.FROM_GATE)
	check(SeaMap.hold(out).length() < SeaMap.EDGE + 0.01 and not SeaMap.inside(out), "and nobody gets as far as the gate")
	check(is_equal_approx(SeaMap.hold(Vector2(900, 0)).x, SeaMap.EDGE) and SeaMap.hold(Vector2(3, -8)) == Vector2(3, -8), "the edge is where it always was")
	me().teleport(Vector3(out.x, 0.2, out.y))
	await wait(1.5)
	check(Vector2(me().global_position.x, me().global_position.z).length() < out.length() - 2.0, "the current brings everybody back")


func _open() -> void:
	world.great.done = true
	check(await until(func() -> bool: return GreatNest.open and den.nest != null and den.nest.ready_, 60.0), "after it the way is open")
	den._look_left = 9999.0


func _the_way() -> void:
	me().teleport(Vector3(0, 8, 20))
	await _open()
	var free := true
	for z in range(int(GreatNest.WIDE) - 40, 640, 6):
		free = free and SeaMap.inside(_lane(z)) and SeaMap.inside(_lane(z, 15.0), 0.8) and SeaMap.inside(_lane(z, -15.0), 0.8)
	check(free, "one can go all the way from the map through the gate into the hall")
	var tight := SeaMap.hold(_lane(GreatNest.ISLE, 60.0))
	check(tight != _lane(GreatNest.ISLE, 60.0) and tight.distance_to(_lane(GreatNest.ISLE)) < 26.0, "but not through the rock beside it")
	check(not SeaMap.inside(Vector2(-900, -200)) and not SeaMap.inside(Vector2(0, 800)), "nor anywhere else out there")
	# Somebody who sails along the edge past the gate is never thrown from one side to the other.
	var steps := 0.0
	var from := Vector2(SeaGate.AT.x, SeaGate.AT.z).angle() - 0.5
	var last := SeaMap.hold(Vector2.from_angle(from) * (SeaMap.EDGE + 1.0))
	for i in 1000:
		var held := SeaMap.hold(Vector2.from_angle(from + i * 0.001) * (SeaMap.EDGE + 1.0))
		steps = maxf(steps, held.distance_to(last))
		last = held
	check(steps < 2.0, "past the gate there's no leap (%.1f m)" % steps)
	var p := _lane(100.0)
	check(is_equal_approx(Ocean.height(p.x, p.y), GreatNest.LEVEL), "in there the water lies still")
	check(Shipyard._in_map(Vector3(p.x, 0.4, p.y)), "and boats may be there")
	check(GreatNest.in_hall(Vector3(p.x, 2, p.y)) and not GreatNest.in_hall(Vector3(0, 2, 0)), "deep in there one doesn't hear the rain")
	check(world.sheltered(Vector3(p.x, -8, p.y)) and world.wind_sheltered(Vector3(p.x, 2, p.y)) and not world.weather.exposed(Vector3(p.x, 2, p.y)), "nothing hunts in there, and there's no wind and no rain")
	check(world.cover_at(Vector3(p.x, -8, p.y)) > 0.9 and world.cover_at(Vector3(p.x, 3, p.y)) < 0.1 and world.cover_at(Vector3(0, -8, -70)) < 0.1, "the water is dark under the rock, and only there")
	# A boat goes in by itself, straight ahead.
	var at := _lane(GreatNest.FROM_GATE + 140.0)
	var ship := world.shipyard._new_ship(90, Vector3(at.x, 0.2, at.y), 0.0, Ship.ACORN)
	ship.berth = Ship.Berth.FREE
	var way := (_lane(0.0) - _lane(100.0)).normalized()
	await wait(0.3)
	var t := 0.0
	while t < 75.0 and GreatNest.within(ship.global_position.x, ship.global_position.z) < 1.0:
		ship.motion = Vector3(way.x, 0, way.y) * 11.0
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	check(GreatNest.within(ship.global_position.x, ship.global_position.z) >= 1.0, "a boat sails in (%.0f s, %.0f m from the middle)" % [t, Vector2(ship.global_position.x, ship.global_position.z).distance_to(_lane(0.0))])
	world.shipyard.ships.erase(90)
	ship.queue_free()


func _ground() -> void:
	var slow := 0.0
	for spot: Vector2 in [Vector2(10, 40), Vector2(-20, 30), Vector2(60, 5), Vector2(30, 48)]:
		me().teleport(_spot(spot.x, spot.y, 1.2))
		await wait(1.0)
		slow = maxf(slow, absf(me().global_position.y - _spot(spot.x, spot.y, 0.0).y))
	check(me().is_on_floor() and slow < 0.7, "one stands on the sand (%.2f m off)" % slow)
	# Up on the ledge, and on the way there.
	var worst := 0.0
	for a: float in [0.24, 0.35, 0.46, 0.58, 0.68]:
		var l := GreatNest.ledge(a)
		me().teleport(den.nest.global_transform * (l + Vector3.UP * 1.5))
		await wait(1.1)
		worst = maxf(worst, absf(me().global_position.y - l.y))
	check(me().is_on_floor() and worst < 1.4, "and on the way up along the wall (%.2f m off)" % worst)
	check(me().global_position.y > 28.0, "from up there one looks down on all of it (%.0f m)" % me().global_position.y)
	# Walked, not only stood on.
	var from := den.nest.global_transform * (GreatNest.ledge(0.27) + Vector3.UP * 0.6)
	me().teleport(from)
	await wait(0.4)
	var high := me().global_position.y
	for i in 40:
		var a := 0.27 + 0.005 * (i + 2)
		var to := den.nest.global_transform * GreatNest.ledge(a)
		var flat := (to - me().global_position) * Vector3(1, 0, 1)
		me().yaw = atan2(-flat.x, -flat.z)
		Input.action_press("forward") if InputMap.has_action("forward") else null
		me().velocity = flat.normalized() * 4.2
		me().move_and_slide()
		await wait(0.1)
	Input.action_release("forward") if InputMap.has_action("forward") else null
	check(me().global_position.y > high + 1.5, "it can be walked (from %.1f to %.1f m)" % [high, me().global_position.y])


func _things() -> void:
	me().teleport(_spot(0.0, 47.0))
	await wait(0.5)
	var list := den.places()
	check(list.size() == 15, "nine lost things, five pearls and a scale (%d)" % list.size())
	check(GreatHoard.ALL[0] == "shoe" and list.shoe.x < list.umbrellas.x and list.umbrellas.x < list.boots.x, "all in one row, the small shoe first")
	me().teleport(Vector3(0, 8, 20))
	await wait(0.4)
	den._take.rpc_id(1, "shoe")
	await wait(0.3)
	check(den.gone.is_empty(), "nobody takes anything from far away")
	me().teleport(_spot(list.shoe.x, list.shoe.z + 1.4))
	await wait(0.6)
	face(_spot(list.shoe.x, list.shoe.z, 0.1))
	await wait(0.4)
	check(me().hands.prompt == "E  Take one small shoe", "E  Take one small shoe (%s)" % me().hands.prompt)
	for key: String in GreatHoard.ALL:
		var had := Save.count(GreatHome.item_of(key))
		me().teleport(_spot(list[key].x, list[key].z + 2.4, 0.4))
		await wait(0.35)
		den._take.rpc_id(1, key)
		await wait(0.25)
		check(Save.count(GreatHome.item_of(key)) == had + 1 and den.gone.has(key) and Items.LIST.has(GreatHome.item_of(key)) and Pieces.LIST.has(GreatHome.item_of(key)), "ours: %s" % Items.name_of(GreatHome.item_of(key)))
		den._take.rpc_id(1, key)
		await wait(0.1)
	check(Save.count(GreatHome.item_of("tub")) == 1, "each only once in a world")
	me().teleport(_spot(GreatHome.PEARLS[4].x, GreatHome.PEARLS[4].z + 1.2))
	await wait(0.4)
	den._take.rpc_id(1, "pearl4")
	await wait(0.3)
	check(Save.count(GreatThings.PEARL) == 1 and not den.places().has("pearl4") and den.places().has("pearl0"), "a pearl")
	Clock.now += Clock.DAY * GreatHome.PEARL_DAYS
	check(den.places().has("pearl4"), "some days later there's another")
	me().teleport(_spot(GreatHome.SCALE.x, GreatHome.SCALE.z + 1.4))
	await wait(0.4)
	den._take.rpc_id(1, "scale")
	await wait(0.3)
	check(Save.count(GreatThings.SCALE) == 1 and not den.places().has("scale"), "a scale she has lost")
	# At home they stand.
	Net.set_rule("free_building", false)
	me().teleport(Vector3(-24, 1.5, 2))
	await wait(0.5)
	var x := -30.0
	for kind: String in ["lost_tub", "lost_piano", GreatThings.SCALE, GreatThings.PEARL]:
		var at := Vector3(x, world.terrain.height(x, 3.0), 3.0)
		me().teleport(at + Vector3(0, 0.6, 3.4))
		await wait(0.35)
		var why := world.base.build(kind, Vector3i.ZERO, 0, at, 0.0)
		await wait(0.4)
		check(why.is_empty() and world.base.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == kind) and Save.count(kind) == 0, "put up at home: %s (%s)" % [Pieces.LIST[kind].name, why])
		x += 4.0


func _her() -> void:
	den.she = true
	await wait(0.2)
	var b := GreatNest.beside(40.0, 19.0)
	me().teleport(_spot(b.x, b.y, 0.6))
	await wait(0.8)
	var in_ := GreatNest.beside(40.0, 0.0)
	var least := 9.0
	for i in 45:
		var to := (_spot(in_.x, in_.y) - me().global_position) * Vector3(1, 0, 1)
		me().velocity = to.normalized() * 4.0 + Vector3.DOWN * 2.0
		me().move_and_slide()
		await get_tree().physics_frame
		least = minf(least, den.gap(me().eye()))
	check(me().global_position.distance_to(_spot(in_.x, in_.y)) > 9.0, "one can lean on her and doesn't walk into her (%.1f m from the middle of her head)" % me().global_position.distance_to(_spot(in_.x, in_.y)))
	check(den.gap(me().eye()) < 2.6, "close enough for a paw (%.1f m)" % den.gap(me().eye()))
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 0.4)
	var c := den.nest.head_at(Clock.now)
	face(c * Vector3(0, -4, (c.affine_inverse() * me().eye()).z))
	await wait(0.4)
	check(me().hands.prompt == "E  Pet", "E  Pet (%s)" % me().hands.prompt.c_escape())
	den._pet.rpc_id(1)
	await wait(3.4)
	check(not den.nest.opens.is_empty() and den.nest.opens.keys()[0] == 2, "one eye opens")
	await wait(8.4)
	check(den.nest.opens.is_empty(), "and falls shut again")


func _three() -> void:
	var little := world.little
	for i in 3:
		var one := LittleOne.new(little, i, LittleOne.fresh(8))
		one.record.days = 35
		one.resize()
		one.at = Vector3(20, 0, -50)
		little.ones.append(one)
	await get_tree().process_frame
	for one in little.ones:
		one.at = Vector3(20, 0, -50)
	var why := "%s in there, rides %s, doing %s" % [den.anybody_in(), little.ones.map(func(o: LittleOne) -> bool: return little.rides[o.n].occupied()), little.ones.map(func(o: LittleOne) -> int: return o.doing)]
	check(den._asleep_here(), "the three sleep beside her when nobody's by their raft (%s)" % why)
	me().teleport(Vector3(12, 8, -40))
	await get_tree().process_frame
	check(not den._asleep_here(), "and are at home when somebody is")
	little.ones.clear()
	var b := GreatNest.beside(40.0, 19.0)
	me().teleport(_spot(b.x, b.y, 0.6))
	await wait(0.5)
	b = GreatNest.beside(40.0, 0.0)
	for i in 45:
		var to := (_spot(b.x, b.y) - me().global_position) * Vector3(1, 0, 1)
		me().velocity = to.normalized() * 4.0 + Vector3.DOWN * 2.0
		me().move_and_slide()
		await get_tree().physics_frame
	var c := den.nest.head_at(Clock.now)
	face(c * Vector3(0, -4, (c.affine_inverse() * me().eye()).z))


## Some evenings one hears something far out. After that night one can see what it was.
func _far_out() -> void:
	den.leap()
	var far: GreatFar = den.get_node_or_null("Far")
	check(far != null, "something leaps far out")
	den.leap()
	check(den.find_children("Far*", "", false, false).size() == 1, "only once at a time")
	check(await until(func() -> bool: return far.big.ready_to_show(), 30.0), "")
	far.set_process(false)
	var high := -99.0
	var near_ := 9999.0
	for i in 60:
		far.show_state(GreatFar.begins() - 1.0 + i * 0.45)
		for k in range(2, GreatBody.BONES, 6):
			var p := Vector3(far._at[k].x, far._at[k].y, far._at[k].z)
			high = maxf(high, p.y)
			if p.y > 0.0:
				near_ = minf(near_, Vector2(p.x, p.z).length())
	check(high > 70.0 and high < 160.0 and near_ > SeaMap.EDGE + 60.0, "high over the sea (%.0f m), and nowhere near anybody (%.0f m from home)" % [high, near_])
	far.t = GreatFar.FALLS + 60.0
	far.set_process(true)
	await wait(0.4)
	check(den.get_node_or_null("Far") == null, "and gone again")


func _asleep() -> void:
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 0.80)
	await wait(0.4)
	check(me().hands.prompt.begins_with("E  Sleep here"), "by night one can sleep there (%s)" % me().hands.prompt.c_escape())
	var day := Clock.day()
	var where := me().global_position
	me().asleep = true
	me().bed_id = GreatHome.BED
	den._nap.rpc_id(1, true)
	check(await until(func() -> bool: return Clock.day() == day + 1 and not me().asleep, 12.0), "until the morning")
	check(me().global_position.distance_to(where) < 2.5, "and wakes up beside her")
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 0.80)
	me().asleep = true
	me().bed_id = GreatHome.BED
	world.base.sleepers[1] = GreatHome.BED
	me().hands.get_up()
	await wait(0.3)
	check(not me().asleep and world.base.sleepers.is_empty(), "or gets up again")


func _kept() -> void:
	# She comes and goes only while nobody's there.
	var day := Clock.day()
	while GreatHome.in_today(day) == den.she:
		day += 1
	Clock.now = Clock.DAY * (day - 0.7)
	var was := den.she
	den._think()
	check(den.she == was, "while somebody's there nothing changes")
	me().teleport(Vector3(0, 8, 20))
	await wait(0.3)
	den._think()
	await wait(0.2)
	check(den.she != was and den.nest.home == den.she, "on some days she's out (%s)" % den.she)
	var away := 0
	for d in 200:
		away += int(not GreatHome.in_today(d))
	check(away > 30 and away < 72, "about one in four (%d of 200)" % away)
	den.she = false
	den.nest.set_home(false)
	me().teleport(_spot(GreatNest.beside(20.0, 0.0).x, GreatNest.beside(20.0, 0.0).y, 1.0))
	await wait(0.8)
	check(me().is_on_floor() and den.nest.sand(GreatNest.beside(20.0, 0.0).x, GreatNest.beside(20.0, 0.0).y).x < 2.2, "then one can stand in the hollow she left")
	var kept: Variant = JSON.parse_string(JSON.stringify(world.great.save_state()))
	den.reset()
	check(den.places().size() == 15 and den.nest == null, "")
	world.great.load_state(kept)
	check(den.gone.size() == 9 and den.scale_day > 0, "what's taken stays taken after loading")
	for bad: Variant in [{"done": true}, {"done": true, "nest": 4}, {"done": true, "nest": {"gone": ["x", 5, "tub"], "pearls": "a", "scale": NAN}}, {"done": true, "nest": {"pearls": [1.5, INF, null]}}]:
		world.great.load_state(bad)
	check(den.gone.is_empty() and den.pearls.size() == 5, "and an older or an odd save does no harm")
	check(await until(func() -> bool: return den.nest != null and den.nest.ready_, 60.0), "it's there again")
	await _boat_stays()
	Net.leave()
	await wait(0.5)
	check(not GreatNest.open and den.nest == null, "left: nothing stays")


## A boat that somebody leaves in there is still there the next time.
func _boat_stays() -> void:
	var p := _lane(120.0)
	var ship := world.shipyard._new_ship(77, Vector3(p.x, 0.45, p.y), 0.3, Ship.ACORN)
	ship.berth = Ship.Berth.FREE
	world.shipyard.ships[77] = ship
	den.gone = {"tub": true}
	await wait(0.6)
	var was := ship.global_position
	world.save_world()
	Net.leave()
	await wait(0.5)
	check(not GreatNest.open, "")
	Net.play_solo()
	check(await until(func() -> bool: return GreatNest.open and den.nest != null and den.nest.ready_, 60.0), "loaded again, and the way is still open")
	await wait(1.0)
	var again: Ship = world.shipyard.ships.get(77)
	check(again != null and Vector2(again.global_position.x, again.global_position.z).distance_to(Vector2(was.x, was.z)) < 6.0, "the boat lies where it was left (%s)" % ("gone" if again == null else "%.1f m off" % again.global_position.distance_to(was)))
	check(den.gone.has("tub") and den.gone.size() == 1, "and what was taken home stays taken")
	world.shipyard.ships.erase(77)
	if again != null:
		again.queue_free()
	den.gone = {}
	world.save_world()


func _no_screen() -> void:
	Net.play_solo()
	await get_tree().process_frame
	_quiet()
	Net.dedicated = true
	world.great.done = true
	check(await until(func() -> bool: return den.nest != null and den.nest.ready_, 60.0), "a server without a screen has it, too")
	await wait(0.4)
	check(den.nest.big == null and den.nest.get_node("Rock").get_child_count() >= 4 and den._things.size() == 15, "solid, and nothing to look at")
	Net.dedicated = false
	Net.leave()
	await wait(0.3)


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
	await _open()
	den.she = true
	den.gone = {"door": true}
	den._tell()                       # the guest may be in already
	Clock.now = Clock.DAY * 30.5
	check(await until(func() -> bool: return world.players.size() == 2, 60.0), "guest is in")
	me().teleport(_spot(6.0, 47.0))
	check(await until(func() -> bool: return den.gone.has("shoe"), 60.0), "the guest takes the shoe, and it's gone here too")
	check(await until(func() -> bool: return not den.opened.is_empty(), 40.0), "the guest pets her")
	Clock.now = Clock.DAY * 30.8
	var day := Clock.day()
	var b := GreatNest.beside(44.0, GreatNest.skin(-12.0, -44.0) + 1.2)
	me().teleport(_spot(b.x, b.y, 0.4))
	check(await until(func() -> bool: return world.base.sleepers.size() == 1, 30.0), "the guest lies down against her")
	await wait(0.5)
	check(Clock.day() == day, "it stays night as long as one is still up")
	me().asleep = true
	me().bed_id = GreatHome.BED
	den._nap.rpc_id(1, true)
	check(await until(func() -> bool: return Clock.day() == day + 1, 10.0), "both asleep, and it's morning")
	await until(func() -> bool: return world.players.size() == 1, 40.0)


func _guest() -> void:
	Save.player_name = "Hazel"
	await wait(2.5)
	check(await until(func() -> bool: return Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", 5.0), "guest connects")
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 60.0), "guest is in")
	check(await until(func() -> bool: return GreatNest.open and den.nest != null and den.nest.ready_, 60.0), "the way is open here, too")
	check(await until(func() -> bool: return den.gone.has("door"), 5.0), "and what's been taken is gone")
	var list := den.places()
	den._take.rpc_id(1, "tub")
	await wait(0.5)
	check(Save.count("lost_tub") == 0, "nothing from far away")
	me().teleport(_spot(list.shoe.x, list.shoe.z + 1.4, 0.3))
	await wait(1.2)
	check(me().global_position.distance_to(_spot(list.shoe.x, list.shoe.z)) < 3.0, "the host lets us be there")
	den._take.rpc_id(1, "shoe")
	check(await until(func() -> bool: return Save.count("lost_shoe") == 1, 5.0), "taken")
	var b := GreatNest.beside(40.0, GreatNest.skin(-12.0, -40.0) + 1.0)
	me().teleport(_spot(b.x, b.y, 0.4))
	await wait(1.2)
	den._pet.rpc_id(1)
	check(await until(func() -> bool: return not den.opened.is_empty(), 5.0), "one eye opens here, too")
	check(await until(func() -> bool: return Clock.is_night(), 20.0), "")
	await wait(0.6)
	me().asleep = true
	me().bed_id = GreatHome.BED
	den._nap.rpc_id(1, true)
	var day := Clock.day()
	check(await until(func() -> bool: return Clock.day() == day + 1 and not me().asleep, 30.0), "asleep till the morning")
	Net.leave()
	await wait(0.6)
	check(not GreatNest.open and den.nest == null, "left: nothing stays")
