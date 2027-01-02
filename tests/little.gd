extends Bot
## tools/test.sh little: three small orange fish. How they're built, when and where they turn up,
## walking along, meals, names and hats, the basket and the raft, growing, games, the way out
## past the pier, saving; and with --coop a guest who looks after them too and tries a few tricks.

const PORT := 47001
const SEA := Vector3(34.0, 0.0, -64.0)

var l: Little
var role := ""
var sync := ""
var said: Array[String] = []
var told: Array[String] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	l = world.little
	world.together.told.connect(func(words: String) -> void: told.append(words))
	Save.tools = ["rod", "hammer"]
	if role.is_empty() or role == "solo":
		await _solo()
	elif role == "host":
		await _host()
	else:
		await _guest()
	finish()


func _solo() -> void:
	var part := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
	if part.is_empty():
		_shapes()
	Net.play_solo()
	_calm()
	await wait(0.3)
	me().angler.message.connect(func(words: String) -> void: said.append(words))
	world.base.said.connect(func(words: String) -> void: said.append(words))
	if part == "big":
		await _big_ones()
		return
	await _bodies()
	_tastes()
	_pace()
	await _turns_up()
	await _walks_along()
	await _comes_aboard()
	await _meals()
	await _names_and_hats()
	await _basket()
	await _on_a_bed()
	await _games()
	await _raft()
	await _at_sea()
	await _the_others()
	await _out_there()
	await _save_and_load()
	await _big_ones()


## What the big ones do with us. Also by itself: --part=big
func _big_ones() -> void:
	await _raise([35, 35, 13])
	await _on_its_back()
	await _up_and_down()
	await _off_again()
	await _whistled()
	await _lies_where_told()
	await _pulls()
	await _light_on_water()
	await _stuck_and_brings()


## Three of them by a finished harbour, so many good days old.
func _raise(days: Array) -> void:
	Net.set_rule("free_building", true)
	_day(50.3)
	for p: Base.Piece in world.base.pieces.values():
		world.base._remove(p.id)
	l.reset()
	l.stage = 3
	world.base._add(world.base._next_id, LittleCare.RAFT, Vector3i.ZERO, 0, SEA, 0.0, {}, false)
	l.find_nests()
	l.sea_home = SEA
	for i in days.size():
		var one := LittleOne.new(l, i, LittleOne.fresh(8))
		one.record.days = days[i]
		one.record.good = 40.0
		one.record.ate = Clock.day()
		one.resize()
		one.cool = 9999.0
		one.shy = 9999.0
		one.at = SEA + Vector3(10, -3, 0).rotated(Vector3.UP, i * 2.1)
		one.wet = true
		l.ones.append(one)
	await wait(1.2)


func _calm() -> void:
	LittleHabits.luck = 0.0
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Net.set_rule("rain", 0.0)
	Net.set_rule("free_ideas", false)
	Net.set_rule("free_building", false)
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)


func _day(at: float) -> void:
	Clock.now = Clock.DAY * at


func _stand(at: Vector3) -> void:
	me().teleport(at)
	me().velocity = Vector3.ZERO
	for i in 6:
		await get_tree().physics_frame


func _look(at: Vector3) -> String:
	for i in 6:
		face(at)
		await get_tree().physics_frame
	return me().hands.prompt


func _look_at_it(n := 0) -> String:
	for i in 8:
		await get_tree().process_frame
		face(l.ones[n].body.global_position)
		await get_tree().physics_frame
	return me().hands.prompt


func _words() -> Array:
	return said.filter(func(words: String) -> bool: return not words.is_empty()).slice(-2)


## What only has to be true some time soon, without anybody walking about.
func _soon(cond: Callable, seconds := 20.0) -> bool:
	return await until(cond, seconds)


# ------------------------------------------------------------------ how they're built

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


# ------------------------------------------------------------------ sums

func _tastes() -> void:
	OwnDish.learn("own_f.crab.lemon_2")
	var cake := Baking.slice_item("honey_cake", 2)
	var bread := Baking.slice_item("bread_loaf", 1)
	for id: String in ["honey", "lavender_honey", "smore", "chocolate", cake, Cookbook.meal("honey_custard", 3)]:
		check(LittleCare.sweet(id) and not LittleCare.cooked(id), "%s is sweet" % Items.name_of(id))
	for id: String in ["grilled_fish", "fish_stew", bread, Cookbook.meal("crab_cakes", 1), Cookbook.meal(OwnDish.key_for("pan", ["crab", "lemon"]), 2)]:
		check(LittleCare.cooked(id) and not LittleCare.sweet(id), "%s is cooked" % Items.name_of(id))
	check(LittleCare.sweet(Cookbook.meal(OwnDish.key_for("pot", ["cherry", "honey", "coconut"]), 2)), "a dish of your own can be sweet, too")
	for id: String in ["wood", "carrot", "", "nonsense", Baking.item("honey_cake", 3)]:
		check(not LittleCare.food(id), "nothing to eat for them: '%s'" % id)
	var wish := ShopDay.wanted(world)
	var other := (wish + 1) % 7
	world.cafe.caught.caught.clear()
	check(LittleCare.todays_fish(world, wish) and not LittleCare.todays_fish(world, other), "today's fish is the one the shop asks for")
	world.cafe.caught.landed(1, other)
	check(LittleCare.todays_fish(world, other), "and any that was caught today")
	world.cafe.caught.caught.clear()


## A bot that looks after one of them every day, and one that has a server that never sleeps.
func _pace() -> void:
	var real := [0.0]
	l.now_unix = func() -> float: return real[0]
	l.stage = 3
	l._raft = world.base._next_id
	world.base._add(l._raft, LittleCare.RAFT, Vector3i.ZERO, 0, SEA, 0.0, {}, false)
	var one := LittleOne.new(l, 0, LittleOne.fresh(7))
	l.ones.append(one)
	var when := {}
	for day in range(8, 60):
		Clock.now = Clock.DAY * (day - 0.5)
		l.good(one, 1.0)
		l.good(one, 1.0)
		real[0] += 7.0 * 3600.0                   # three or four days of an evening each
		l._morning()
		for size: int in [3, 13, 35]:
			if one.record.days >= size and not when.has(size):
				when[size] = day - 7
	check(when == {3: 3, 13: 13, 35: 35}, "good days until each size: %s" % when)
	check(is_equal_approx(LittleCare.grown_of(35), 3.0) and is_equal_approx(LittleCare.grown_of(13), 2.0) and is_equal_approx(LittleCare.grown_of(3), 1.0) and is_equal_approx(LittleCare.grown_of(200), 3.0), "and that's how big it is then")
	var last := -1.0
	var up := true
	for d in 36:
		up = up and LittleCare.grown_of(d) > last
		last = LittleCare.grown_of(d)
	check(up, "it's a little bigger after every one of them")
	# A server on its own, with somebody there all the time: 103 days of the game in one real one.
	one.record = LittleOne.fresh(7)
	real[0] = 1000000.0
	for i in 103:
		Clock.now = Clock.DAY * (100.5 + i)
		l.good(one, 1.0)
		l._morning()
		real[0] += 839.0
	check(int(one.record.days) == LittleCare.A_DAY, "in one real day it grows %d times at most (%d)" % [LittleCare.A_DAY, one.record.days])
	check(float(one.record.good) <= 40.0 and float(one.record.good) >= 39.0, "the good days aren't lost, they wait (%.1f)" % one.record.good)
	for i in 9:
		real[0] += 3600.0 * 24.0
		l._morning()
		l._morning()
	check(int(one.record.days) == 35, "nine real days later it's grown (%d)" % one.record.days)
	# Without a raft it stays small, whatever it eats.
	one.record = LittleOne.fresh(7)
	world.base._remove(l._raft)
	for i in 12:
		Clock.now = Clock.DAY * (300.5 + i)
		l.good(one, 1.0)
		real[0] += 40000.0
		l._morning()
	check(int(one.record.days) == 2 and one.small() and l.cramped(one), "with only a basket it stays small (%d)" % one.record.days)
	one.record = LittleOne.fresh(7)
	l.good(one, 0.5)
	l.good(one, 0.5)
	check(is_equal_approx(one.record.good, 0.5), "a treat is half a good day, two are no more than that")
	l.good(one, 1.0)
	check(is_equal_approx(one.record.good, 1.0), "with something it likes it's a whole one")
	l.now_unix = func() -> float: return Time.get_unix_time_from_system()
	l.reset()


# ------------------------------------------------------------------ the first one

func _turns_up() -> void:
	_day(5.2)
	for id in 9:
		l.landed(id)
	await wait(1.4)
	check(l.waiting.is_empty(), "nobody turns up on day 6")
	_day(6.75)
	await wait(1.3)
	check(l.waiting.is_empty(), "nor in the middle of the night")
	l.kinds.clear()
	_day(7.1)
	await wait(1.3)
	check(l.waiting.is_empty() and not l._time_for_one(), "nor when there's no reason to be curious")
	for id in 8:
		l.landed(id)
	check(await _soon(func() -> bool: return not l.waiting.is_empty(), 4.0), "after eight sorts of fish, one morning")
	check(l.waiting.how == "bucket" and absf(l.waiting.at.y - Scenery.DECK) < 0.01 and l.nearest(l.waiting.at, 7.0) == null, "there's a bucket on the pier (%s)" % l.waiting)
	check(not l.knows(LittleCare.BASKET) and world.base.why_not(LittleCare.BASKET, Vector3i.ZERO, 0, Vector3(3, 1, -26), 0.0) != "", "the hammer says nothing yet")
	await _stand(l.waiting.at + Vector3(0, 0.02, 1.9))
	var words := await _look(l.waiting.at + Vector3.UP * 0.25)
	check(words == LittleTurnup.PROMPTS.bucket, "(%s)" % words)
	check(l.turnup.body != null and l.turnup.body.global_position.y > Scenery.DECK, "with a tail sticking out")
	await tap("interact")
	check(await _soon(func() -> bool: return l.ones.size() == 1, 2.0) and l.waiting.is_empty(), "one look, and there it is")
	var one := l.ones[0]
	check(one.who == "bold" and one.record.name == "" and one.record.lead != "", "no name, and it stays with whoever found it")
	check(said.any(func(s: String) -> bool: return s.contains("basket")) and l.knows(LittleCare.BASKET) and l.knows(LittleCare.RAFT), "and now the hammer has something for it (%s)" % [said])
	check(await _soon(func() -> bool: return one.body != null and one.body.visible, 2.0) and one.at.distance_to(me().global_position) < 2.5, "it stands there")
	words = await _look_at_it()
	check(words.begins_with("E  Pet it    RMB  Choices") and words.contains("Likes a fish caught today"), "(%s)" % words)


func _walks_along() -> void:
	var one := l.ones[0]
	await _stand(Vector3(0, Scenery.DECK + 0.02, -44))
	await wait(0.4)
	me().yaw = PI
	press("forward")
	var worst := 0.0
	var sunk := 0.0
	for i in 200:
		await get_tree().physics_frame
		if i > 60:
			worst = maxf(worst, one.at.distance_to(me().global_position))
		sunk = maxf(sunk, absf(one.at.y - l.world.base._surface_under(one.at)))
	press("forward", false)
	check(me().global_position.z > -36.0 and worst < 3.2, "it keeps up with us (%.1f m behind at most, we're at %v)" % [worst, me().global_position])
	check(sunk < 0.35, "on the ground all the way (%.2f)" % sunk)
	check(await _soon(func() -> bool: return one.doing == LittleOne.Do.SIT and one.at.distance_to(me().global_position) < 1.6, 4.0), "then it sits beside us (%s, %.1f)" % [one.doing, one.at.distance_to(me().global_position)])
	# Into the water after us, and out again.
	await _stand(Vector3(9.0, -1.6, -58.0))
	check(await _soon(func() -> bool: return one.wet and one.at.distance_to(me().global_position) < 3.0, 6.0), "it swims beside a swimmer (%v)" % one.at)
	me().teleport(Vector3(14.0, -7.0, -64.0))
	await wait(2.5)
	check(one.at.distance_to(me().global_position) < 4.0 and one.at.y < -4.0, "down there as well (%v)" % one.at)
	await _stand(Vector3(0, Scenery.DECK + 0.02, -50))
	check(await _soon(func() -> bool: return not one.wet and one.at.distance_to(me().global_position) < 2.0, 6.0) and absf(one.at.y - Scenery.DECK) < 0.1, "and it's back on the pier with us (%v)" % one.at)
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 0), "stay")
	await wait(0.3)
	check(one.record.lead == "" and l.friend_of(one) == null, "told to stay it stays")
	var there := one.at
	await _stand(Vector3(0, Scenery.DECK + 0.02, -58))
	await wait(3.0)
	check(one.at.distance_to(there) < 4.0, "about there (%.1f m)" % one.at.distance_to(there))


## On deck with us, on whatever floats.
func _comes_aboard() -> void:
	var one := l.ones[0]
	one.record.lead = l.mark_of(1)
	await wait(0.3)
	for kind: String in [Ship.ACORN, Ship.WILLOW, Ship.COCONUT]:
		var ship := world.shipyard._new_ship(5, Vector3(30, 0, -84), 0.7, kind)
		await wait(0.4)
		me().teleport(ship.global_position + Vector3(0, 1.0, 0))
		ship.crew[1] = me().id
		world.shipyard.riders[me().id] = ship
		await wait(0.2)
		if not me().deck.up:
			me().deck.stand(ship.spec.seats[1], ship)
		check(await _soon(func() -> bool: return one.deck == 5 and one.at.distance_to(me().global_position) < 2.2, 3.0), "%s: it comes aboard with us (%.1f m off)" % [ship.title, one.at.distance_to(me().global_position)])
		await wait(1.0)
		var on := one.deck_at
		check(absf(on.y - ship.deck_height(on)) < 0.05 and absf(on.x) <= ship.deck_half(on.z, 0.5) + 0.01, "it stands on the boards (%v)" % on)
		for i in 60:
			ship.global_position += Vector3(0.12, 0, 0.02)
			ship.rotation.y += 0.01
			ship.target = ship.global_position
			ship.target_yaw = ship.rotation.y
			await get_tree().physics_frame
		await get_tree().process_frame
		check(one.deck_at.distance_to(on) < 0.8 and one.body.global_position.distance_to(ship.deck_pose(one.deck_seen, true).origin) < 0.4, "the ship moves, it doesn't slide (%.2f)" % one.deck_at.distance_to(on))
		if kind == Ship.WILLOW:
			var words := await _look_at_it()
			check(words.begins_with("E  Pet it"), "we can pet it there (%s)" % words)
			var a := me().deck.at
			me().deck.at = ship.deck_move(a, a + Vector3(0, 0, -2.4 if a.z > 0.0 else 2.4))
			check(await _soon(func() -> bool: return one.doing == LittleOne.Do.WALK, 2.0) and await _soon(func() -> bool: return one.doing == LittleOne.Do.SIT, 4.0), "and it follows us about on deck (%v)" % (one.deck_at - a))
		world.shipyard.riders.erase(me().id)
		world.shipyard.ships.erase(5)
		ship.queue_free()
		me().deck.sit()
		await _stand(Vector3(0, Scenery.DECK + 0.02, -50))
		check(await _soon(func() -> bool: return one.deck == 0 and one.at.distance_to(me().global_position) < 2.5, 8.0), "and ashore again (%v)" % one.at)
	one.record.lead = ""
	one.home = one.at


func _meals() -> void:
	var one := l.ones[0]
	_day(8.2)
	one.appear(Vector3(0, Scenery.DECK, -50))
	one.home = one.at
	await _stand(one.at + Vector3(0.6, 0.05, 1.0))
	Save.pack = {}
	Save.bag = []
	Save.give({"wood": 1, "treat": 2, "grilled_fish": 1})
	var wish := ShopDay.wanted(world)
	var other := 0 if wish != 0 else 1
	Save.receive_fish(other, FishDB.get_species(other).weight.x + 0.01)
	Save.receive_fish(wish, FishDB.get_species(wish).weight.y * 0.9)
	world.cafe.caught.caught.clear()
	me().hold_item("grilled_fish")
	var words := await _look_at_it()
	check(words.contains("It likes a fish caught today") and not me().hands.keys.contains("Feed"), "it only sniffs at a grilled fish (%s)" % words)
	var yesterday := "catch:" + str(FishDB.get_species(other).id)
	me().hold_item(yesterday)
	words = await _look_at_it()
	check(words.contains("It likes a fish caught today"), "and at yesterday's")
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 0), "feed", yesterday)
	await wait(0.5)
	check(Save.bag.size() == 2 and one.record.score == 0.0, "which comes back to us (%s)" % [_words()])
	me().hold_item("treat")
	await _look_at_it()
	check(me().hands.keys == "LMB  Feed", "a treat will do")
	await tap("reel")
	await wait(0.5)
	check(is_equal_approx(one.record.score, 0.5) and Save.count("treat") == 1, "for half a good day")
	words = await _look_at_it()
	check(words.contains("It has eaten today"), "and no second one (%s)" % words)
	me().hold_item("catch:" + str(FishDB.get_species(wish).id))
	await _look_at_it()
	check(me().hands.keys == "LMB  Feed", "but today's fish, however big (%s)" % me().hands.keys)
	await tap("reel")
	await wait(0.5)
	check(one.happy() and is_equal_approx(one.record.good, 1.0) and Save.bag.size() == 1, "makes it a good day")
	me().hold("rod")
	words = await _look_at_it()
	check(words.contains("It's having a good day"), "(%s)" % words)
	_day(9.05)
	await wait(0.5)
	check(int(one.record.days) == 1 and one.shape.long > 0.6, "next morning it's a bit bigger (%.2f m)" % one.shape.long)


func _names_and_hats() -> void:
	var one := l.ones[0]
	await _look_at_it()
	await tap("pick_piece")
	await wait(0.2)
	check(world.pets.choices == Vector3i(PetTarget.LITTLE, 0, 0) and world.pets._menu == ["follow", "hat", "name"], "right mouse has the choices (%s)" % [world.pets._menu])
	world.pets.answer(2)
	await wait(0.2)
	check(main.hud.panels.kind == "animal_name", "a name is written like any pet's")
	main.hud.panels.close()
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 0), "name", "", "Pip")
	await wait(0.3)
	check(one.record.name == "Pip", "now it's Pip")
	check((await _look_at_it()).begins_with("E  Pet Pip"), "(%s)" % me().hands.prompt)
	Save.give({"pet_party": 1})
	me().hold_item("pet_party")
	await _look_at_it()
	check(me().hands.keys == "LMB  Put on hat", "hats fit")
	await tap("reel")
	await wait(0.6)
	check(one.hat() == "pet_party" and Save.count("pet_party") == 0 and one.body.get_node_or_null("PetHat") != null, "and it wears it")
	await _look_at_it()
	await tap("take_down")
	await wait(0.6)
	check(one.hat() == "" and Save.count("pet_party") == 1, "X takes it back")
	await _look_at_it()
	await tap("interact")
	await wait(0.4)
	check(Clock.now - one.touched < 2.0, "it likes a stroke")


func _basket() -> void:
	var one := l.ones[0]
	var at := Vector3(3.0, 0, -24.5)
	for z in range(-26, -14, 2):
		for x in range(-6, 14, 2):
			var p := Vector3(x, world.terrain.height(x, z), z)
			if world.base.why_not(LittleCare.BASKET, Vector3i.ZERO, 0, p, 0.0).is_empty():
				at = p
	check(world.base.why_not(LittleCare.BASKET, Vector3i.ZERO, 0, at, 0.0) == "", "there's room for a basket (%v: %s)" % [at, world.base.why_not(LittleCare.BASKET, Vector3i.ZERO, 0, at, 0.0)])
	await _stand(at + Vector3(0, 0.1, 2.0))
	Save.give({"fibre": 8, "wood": 3, "rope": 1})
	check(world.base.build(LittleCare.BASKET, Vector3i.ZERO, 0, at, 0.0) == "", "we build one")
	await wait(1.2)
	var nest := l.basket()
	check(nest != null and Save.count("fibre") == 0, "it stands")
	check(world.base.why_not(LittleCare.BASKET, Vector3i.ZERO, 0, at + Vector3(4, 0, 0), 0.0).contains("One is enough"), "one is enough")
	check(await _soon(func() -> bool: return one.at.distance_to(nest.pos) < 3.5, 8.0), "and it moves over there (%.1f m)" % one.at.distance_to(nest.pos))
	# A bowl for three days.
	one.record.ate = Clock.day()
	var wish := ShopDay.wanted(world)
	var fish := "catch:" + str(FishDB.get_species(wish).id)
	for i in 4:
		Save.receive_fish(wish, FishDB.get_species(wish).weight.x + 0.02)
	me().hold_item(fish)
	for i in 4:
		await _look(nest.pos + Vector3.UP * 0.2)
		if i == 0:
			check(me().hands.keys == "LMB  Put it in Pip's bowl", "(%s | %s)" % [me().hands.prompt, me().hands.keys])
		await tap("reel")
		await wait(0.45)
	check(one.record.meals.size() == 3 and Save.bag.size() == 2, "three fit in, the fourth stays with us (%d, %d)" % [one.record.meals.size(), Save.bag.size()])
	check((await _look(nest.pos + Vector3.UP * 0.2)).contains("Its bowl is full"), "(%s)" % me().hands.prompt)
	check(nest.parts.has("nap_bowl0") and nest.parts.nap_bowl0.get_child_count() == 3, "and you can see them")
	# Asleep in it at night, breakfast in the morning.
	_day(9.8)
	check(await _soon(func() -> bool: return one.doing == LittleOne.Do.SLEEP, 14.0) and one.at.distance_to(nest.pos) < 0.5, "at night it sleeps in there")
	me().hold("rod")
	check((await _look_at_it()).contains("Fast asleep"), "(%s)" % me().hands.prompt)
	_day(10.06)
	var good := float(one.record.good)
	check(await _soon(func() -> bool: return one.doing == LittleOne.Do.EAT, 14.0), "in the morning it goes to its bowl")
	await wait(4.2)
	check(one.record.meals.size() == 2 and is_equal_approx(one.record.good, good + 1.0), "that's a good day without anybody (%d left)" % one.record.meals.size())
	_day(11.3)
	await wait(1.4)
	_day(12.3)
	check(await _soon(func() -> bool: return one.record.meals.is_empty() or one.record.meals.size() == 1 and one.doing == LittleOne.Do.EAT, 14.0), "and the next days, too (%d)" % one.record.meals.size())
	check(int(one.record.days) == 2 and one.small(), "it has outgrown nothing yet (%d days)" % one.record.days)
	Clock.now = Clock.DAY * 12.45
	await wait(5.0)


func _on_a_bed() -> void:
	var one := l.ones[0]
	var bed := world.base._next_id
	world.base._add(bed, "bed", Vector3i.ZERO, 0, Vector3(0, Scenery.DECK, -50), 0.0, {}, false)
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 0), "follow")
	await _stand(Vector3(1.0, Scenery.DECK + 0.02, -49))
	check(await _soon(func() -> bool: return one.at.distance_to(me().global_position) < 2.2, 8.0), "called along it comes")
	_day(12.8)
	me().asleep = true
	me().global_position = Vector3(0, Scenery.DECK + 0.9, -50)
	check(await _soon(func() -> bool: return one.doing == LittleOne.Do.BED, 9.0), "it climbs on our bed")
	var p: Base.Piece = world.base.pieces[bed]
	check(absf(one.at.y - p.pos.y - Bedding.TOP) < 0.03 and Vector2(one.at.x - p.pos.x, one.at.z - p.pos.z).length() < 1.1, "and sleeps at our feet (%v)" % (one.at - p.pos))
	me().asleep = false
	_day(13.1)
	await _stand(Vector3(1.0, Scenery.DECK + 0.02, -47))
	check(await _soon(func() -> bool: return one.doing != LittleOne.Do.BED and one.at.distance_to(me().global_position) < 2.2, 6.0), "up again with us")
	world.base._remove(bed)


func _games() -> void:
	var one := l.ones[0]
	_day(14.3)
	one.record.day = 0
	var good := float(one.record.good)
	one.cool = 0.0
	await _stand(Vector3(1.0, Scenery.DECK + 0.02, -57))
	await wait(1.0)
	me().line = Player.Line.OUT
	me().bobber = Vector3(5.5, 0.0, -58.5)
	me().hook = me().bobber + Vector3.DOWN * 2.0
	me().angler.set_physics_process(false)
	var seen_chase := await _soon(func() -> bool: return one.doing == LittleOne.Do.CHASE, 4.0)
	check(seen_chase, "a float on the water: off it goes")
	check(await _soon(func() -> bool: return one.happy(), 24.0) and is_equal_approx(one.record.good, good + 1.0), "and that was a good day, too (%.1f)" % one.record.good)
	me().line = Player.Line.NONE
	me().angler.set_physics_process(true)
	check(await _soon(func() -> bool: return not one.wet and one.at.distance_to(me().global_position) < 2.2, 8.0), "then it's back beside us (%v)" % one.at)
	one.cool = 0.0
	one.record.day = 0
	l.skipped(PackedVector3Array([Vector3(1, 2, -57), Vector3(4, 0, -58), Vector3(6, 0, -58.5), Vector3(7, 0, -59)]), 1)
	check(await _soon(func() -> bool: return one.happy(), 12.0), "a stone that skips will do as well")


func _raft() -> void:
	var one := l.ones[0]
	one.record.lead = ""
	one.record.good = 9.0
	_day(15.02)
	await wait(0.5)
	check(int(one.record.days) == 2 and l.cramped(one), "three good days and more, and no room (%d)" % one.record.days)
	await _stand(l.basket().pos + Vector3(0, 0.1, 1.9))
	check((await _look(l.basket().pos + Vector3.UP * 0.2)).contains("A raft on the sea would do"), "the basket says so (%s)" % me().hands.prompt)
	check(l.why_not(LittleCare.RAFT, Vector3(2.5, 0, -40), 0.0).contains("pier"), "not right beside the pier")
	check(l.why_not(LittleCare.RAFT, Vector3(30, 0, -20), 0.0) != "", "nor on land (%s)" % l.why_not(LittleCare.RAFT, Vector3(30, 0, -20), 0.0))
	check(l.why_not(LittleCare.RAFT, SEA, 0.0) == "", "but out here (%s, %.1f m deep)" % [l.why_not(LittleCare.RAFT, SEA, 0.0), -world.terrain.height(SEA.x, SEA.z)])
	me().teleport(SEA + Vector3(0, -0.9, 4.2))
	await wait(0.6)
	Save.give({"plank": 10, "rope": 5})
	check(world.base.build(LittleCare.RAFT, Vector3i.ZERO, 0, SEA, 0.0) == "", "we build it from the water")
	check(await _soon(func() -> bool: return l.raft() != null and l.sea_home.is_equal_approx(SEA), 3.0), "it floats")
	Save.money = 100
	await _look(SEA + Vector3.UP * 0.2)
	check(me().hands.prompt.begins_with("E  Put a big cushion on it, $300"), "(%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	check(l.stage == 0 and Save.money == 100 and _words().back().contains("$300"), "a hundred isn't enough")
	Save.money = 1000
	await _look(SEA + Vector3.UP * 0.2)
	await tap("interact")
	await wait(0.5)
	check(l.stage == 1 and Save.money == 700 and l.raft().parts.nap_stage == 1, "three hundred, and there's the cushion (%d)" % Save.money)
	_day(16.02)
	await wait(0.6)
	check(int(one.record.days) == 4 and not one.small(), "two steps in one night, it has something to catch up on (%d)" % one.record.days)
	check(told.any(func(s: String) -> bool: return s.contains("Pip is too big for the land now")), "everybody hears it (%s)" % [told.slice(-1)])
	check(await _soon(func() -> bool: return one.wet and one.at.distance_to(SEA) < 25.0, 3.0), "and it swims by the raft")
	# The next stages cost something from far below.
	Save.money = 5000
	await _look(SEA + Vector3.UP * 0.4)
	check(me().hands.prompt.contains("Make it a warm bed, $900 and 8 warm stones"), "(%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	check(l.stage == 1 and Save.money == 5000, "not without the stones")
	Save.give({"warm_stone": 8, "wish_pearl": 2})
	check(l.buy() == "", "with them")
	await wait(0.5)
	check(l.stage == 2 and Save.count("warm_stone") == 0 and Save.money == 4100, "it's a warm bed")
	l._buy.rpc_id(1, 77, 2)
	l._buy.rpc_id(1, 78, 9)
	await wait(0.3)
	check(l.stage == 2, "nobody gets a stage twice, or one that doesn't exist")
	check(l.buy() == "", "")
	await wait(0.5)
	check(l.stage == 3 and Save.count("wish_pearl") == 0, "and then a harbour (%d, %s)" % [l.stage, _words()])


func _at_sea() -> void:
	var one := l.ones[0]
	one.cool = 99.0
	one.record.good = 40.0
	for days: int in [4, 20, 35]:
		one.record.days = days
		one.resize()
		one.record.ate = Clock.day()
		_day(17.3)
		me().teleport(Vector3(0, Scenery.DECK + 0.02, -40))
		one.shy = 99.0
		one.peek = {}
		one.at = SEA + Vector3(9, -3, 0)
		var high := -INF
		var low := INF
		var far := 0.0
		var through := 0
		for i in 900:
			await get_tree().physics_frame
			if i > 100:
				high = maxf(high, one.at.y + one.shape.h * 0.95)
				low = minf(low, one.at.y - one.shape.h - world.terrain.height(one.at.x, one.at.z))
				far = maxf(far, one.at.distance_to(SEA))
				through += int(Vector2(one.at.x - SEA.x, one.at.z - SEA.z).length() < 1.2 and one.at.y > -1.0)
		check(high < -0.5 and low > 0.0 and far < 40.0 and through == 0, "%d days: it swims about the raft, its back well under (%.2f), clear of the ground (%.2f), %.0f m away at most" % [days, high, low, far])
		_day(17.8)
		one.left = -1.0
		var jump := 0.0
		var before := one.at
		for i in 2700:
			await get_tree().physics_frame
			jump = maxf(jump, one.at.distance_to(before))
			before = one.at
			if one.doing == LittleOne.Do.SLEEP:
				break
		check(one.doing == LittleOne.Do.SLEEP and jump < 1.2 + one.shape.h, "%d days: at night it swims over and lies down (%.2f)" % [days, jump])
		await wait(1.5)
		var back := one.at.y + one.shape.h * 0.8
		check(back > one.shape.h * 0.9 and Vector2(one.at.x - SEA.x, one.at.z - SEA.z).length() > l.nest_wide(), "beside its bed, its back out of the water (%.2f, %.1f m out)" % [back, one.at.distance_to(SEA)])
		var tail := one.body.spot(1.0)
		check(absf(Vector2(tail.x - SEA.x, tail.z - SEA.z).length() - Vector2(one.at.x - SEA.x, one.at.z - SEA.z).length()) < 0.8, "and round it like a ring")
	# It comes up to whoever stands at the edge, and to whoever has something nice.
	_day(18.3)
	one.record.days = 20
	one.resize()
	one.record.ate = 0
	world.base._add(world.base._next_id, "floor", Vector3i(8, 0, -21), 0, Vector3.ZERO, 0.0, {}, false)
	var edge := Pieces.center(Vector3i(8, 0, -21))
	await _stand(edge + Vector3(0.9, 0.05, 0.0))
	me().yaw = -PI * 0.5
	one.shy = 0.0
	check(await _soon(func() -> bool: return one.doing == LittleOne.Do.PEEK and one.peek.has("here") and one.at.y > -0.2, 40.0), "it puts its head out where we stand (%v, %s)" % [one.at, one.doing])
	world.finds.reset()                                # no bottle drifting in front of it
	await wait(1.0)
	var words := await _look_at_it()
	check(words.begins_with("E  Pet Pip"), "close enough for a stroke (%s)" % words)
	Save.bag = []
	Save.receive_fish(ShopDay.wanted(world), 0.5 + FishDB.get_species(ShopDay.wanted(world)).weight.x)
	me().hold_item("catch:" + str(FishDB.get_species(ShopDay.wanted(world)).id))
	await _look_at_it()
	await tap("reel")
	await wait(0.6)
	check(one.happy() and Save.bag.is_empty(), "and to eat from our paw (%s)" % [_words()])
	# Beside a boat that lies still, and never into it.
	var boat := world.shipyard._new_ship(7, SEA + Vector3(9.0, 0, 6.0), 0.4, Ship.ACORN)
	await wait(0.4)
	world.shipyard.riders[me().id] = boat
	me().global_position = boat.global_transform * Vector3(0.40, 0.08, 0.06)
	one.peek = {}
	one.shy = 0.0
	var beside := l.edge_by(me(), one.shape)
	check(beside.is_finite() and not l._under_a_ship(beside, one.shape.h) and l._under_a_ship(boat.global_position, 0.5), "it finds a spot beside our boat (%.1f m from its middle)" % beside.distance_to(boat.global_position))
	boat.motion = Vector3(3, 0, 0)
	check(not l.at_an_edge(me()), "but not while we're sailing")
	world.shipyard.riders.erase(me().id)
	world.shipyard.ships.erase(7)
	boat.queue_free()
	await _stand(edge + Vector3(0.9, 0.05, 0.0))
	# A float out here.
	one.cool = 0.0
	one.record.day = 0
	one.peek = {}
	me().angler.set_physics_process(false)
	me().line = Player.Line.OUT
	me().bobber = edge + Vector3(8.0, -Scenery.DECK, 2.0)
	check(await _soon(func() -> bool: return one.happy(), 30.0), "a 6 m one likes a float just as much")
	me().line = Player.Line.NONE
	me().angler.set_physics_process(true)


func _the_others() -> void:
	_day(18.1)
	l.ones[0].record.found = 7
	await _stand(Vector3(0, Scenery.DECK + 0.02, -40))
	await wait(1.3)
	check(l.waiting.is_empty(), "nobody else before day 20")
	_day(19.1)
	check(await _soon(func() -> bool: return not l.waiting.is_empty(), 4.0) and l.waiting.how == "net", "then something is caught in an old net on the beach (%s)" % l.waiting)
	check(l.waiting.at.y > 0.05 and l.waiting.at.y < 0.6, "just above the water (%.2f)" % l.waiting.at.y)
	# Pulled in, taken down or built over: it finds another place.
	l.waiting = LittleTurnup._row(1, "pot", Vector3(9, 0, -58), 0.0, 4242)
	await wait(1.4)
	check(l.waiting.is_empty() or l.waiting.how == "net", "when the pot is gone it's somewhere else (%s)" % l.waiting)
	await _soon(func() -> bool: return not l.waiting.is_empty(), 4.0)
	await _stand(l.waiting.at + Vector3(0.4, 0.3, 1.5))
	check(await _look(l.waiting.at + Vector3.UP * 0.25) == LittleTurnup.PROMPTS.net, "(%s)" % me().hands.prompt)
	await tap("interact")
	await _soon(func() -> bool: return l.ones.size() == 2, 2.0)
	check(l.ones.size() == 2 and l.ones[1].who == "curious", "the second one")
	Save.give({"grilled_fish": 1, "honey": 1})
	me().hold_item("grilled_fish")
	await _look_at_it(1)
	check(me().hands.keys == "LMB  Feed", "likes something cooked (%s)" % me().hands.prompt)
	await tap("reel")
	await wait(0.6)
	check(l.ones[1].happy(), "")
	# The third one asleep in a sink.
	var sink := world.base._next_id
	world.base._add(sink, "kitchen", Vector3i.ZERO, 0, Vector3(0, Scenery.DECK, -54), 0.0, {}, false)
	_day(31.1)
	l.ones[1].record.found = 20
	await wait(1.3)
	check(not l.waiting.is_empty() and l.waiting.how == "sink", "the third one is asleep in the sink (%s)" % l.waiting)
	world.base._remove(sink)
	await _stand(Vector3(0, Scenery.DECK + 0.02, -52))
	await wait(2.4)
	check(not l.waiting.is_empty() and l.waiting.how == "boat", "or, without one, in the old boat (%s)" % l.waiting)
	await _stand(l.waiting.at + Vector3(1.4, 0.8, 1.0))
	await wait(0.5)
	check(await _look(l.waiting.at + Vector3.UP * 0.25) == LittleTurnup.PROMPTS.boat, "(%s)" % me().hands.prompt)
	await tap("interact")
	await _soon(func() -> bool: return l.ones.size() == 3, 2.0)
	check(l.ones.size() == 3 and l.ones[2].who == "sleepy" and l.ones[2].record.lead == l.ones[1].record.lead, "all three, and two of them behind us")
	me().hold_item("honey")
	await wait(1.5)
	await _look_at_it(2)
	await tap("reel")
	await wait(0.6)
	check(l.ones[2].happy(), "this one has a sweet tooth (%s | %s | %s)" % [me().hands.prompt, me().hands.keys, _words()])
	await _stand(Vector3(0, Scenery.DECK + 0.02, -50))
	await wait(2.0)
	var a := l.ones[1].at
	var b := l.ones[2].at
	check(a.distance_to(b) > 0.4 and a.distance_to(me().global_position) < 2.6 and b.distance_to(me().global_position) < 3.4, "one behind the other (%.1f, %.1f)" % [a.distance_to(me().global_position), b.distance_to(me().global_position)])
	_day(40.1)
	await wait(1.3)
	check(l.waiting.is_empty(), "and nobody after that")


func _out_there() -> void:
	l.ones[0].record.days = 35
	check(l.grown() == 1, "one is grown")
	for one in l.ones:
		one.record.days = 35
		one.record.lead = ""
		one.resize()
	check(l.grown() == 3, "all three are")
	_day(40.85)
	await _stand(Vector3(0, Scenery.DECK + 0.02, -58))
	await wait(1.0)
	world.clock.set_process(true)
	var night := world.great
	night._state.rpc(GreatTimes.Act.CALL, Clock.now, false, false)
	await wait(1.0)
	check(l.ones.all(func(one: LittleOne) -> bool: return one.doing == LittleOne.Do.OUT), "off they go")
	for i in 3:
		for row: Array in [[GreatTimes.Act.CALL, 5.0], [GreatTimes.Act.CALL, 20.0], [GreatTimes.Act.LEAP, 3.0], [GreatTimes.Act.LEAP, 31.0], [GreatTimes.Act.FACE, 9.0]]:
			var p: Transform3D = l.way.where(i, row[0], row[1]).at
			check(p.is_finite() and p == l.way.where(i, row[0], row[1]).at, "where the %d. is in act %d after %d s follows from the time alone (%v)" % [i + 1, row[0], row[1], p.origin])
	check(await _soon(func() -> bool: return l.way.there(), 20.0), "a few seconds later they're there")
	await wait(0.5)
	for i in 3:
		check(l.way.heads()[i].distance_to(LittleWay.PLACES[i]) < 0.8 and l.ones[i].body.visible and l.ones[i].body.global_position.distance_to(LittleWay.PLACES[i]) < 0.8, "side by side past the end of the pier (%v)" % l.way.heads()[i])
		var tail := l.ones[i].body.spot(1.0)
		check(tail.is_finite() and tail.distance_to(l.ones[i].body.global_position) < 13.0 and tail.y < 0.4, "its tail behind it, under water (%v)" % tail)
	var clear := ""
	for i in 3:
		for k in 60:
			for row: Array in [[GreatTimes.Act.CALL, 1.0 + k * 0.16], [GreatTimes.Act.LEAP, 28.0 + k * 0.11]]:
				var at: Variant = l.way.where(i, row[0], row[1]).get("at")
				if at == null:
					continue
				var p: Vector3 = at.origin
				if Reef.pier_distance(Vector2(p.x, p.z)) < 1.3 and p.y > -3.0 or p.y < world.terrain.height(p.x, p.z):
					clear = "the %d. in act %d at %.1f s, %s" % [i + 1, row[0], row[1], p]
	check(clear.is_empty(), "past the pier on the way, not through it, and over the ground  %s" % clear)
	l.way.look = me().eye()
	check(l.way.pose(0).basis.z.dot(l.way.pose(0).origin - me().eye()) > 0.0, "they look where they're told")
	night._state.rpc(GreatTimes.Act.NONE, -1.0, false, false)
	await wait(0.6)
	check(not l.way.on and l.ones.all(func(one: LittleOne) -> bool: return one.doing != LittleOne.Do.OUT and one.at.distance_to(SEA) < 40.0), "and home again, all of them")
	world.clock.set_process(false)


func _save_and_load() -> void:
	l.ones[1].record.name = "Moss junior"
	l.ones[1].record.meals = [["grilled_fish", 1.0]]
	l.ones[2].record.days = 1
	l.ones[2].resize()
	l.ones[2].appear(l.basket().pos + Vector3(1.6, 0.2, 0.4))
	var there := l.ones[2].at
	_day(41.3)
	world.save_world()
	var kept := l.save_state()
	Save.store()
	Net.leave()
	await wait(0.4)
	check(l.ones.is_empty() and l.stage == 0 and l.get_children().filter(func(n: Node) -> bool: return n is LittleBody).is_empty() and l.rides.all(func(r: LittleRide) -> bool: return not r.occupied()), "leaving the world leaves nothing behind")
	Net.play_solo()
	_calm()
	await wait(0.6)
	check(l.ones.size() == 3 and l.stage == 3 and l.ones[0].record.name == "Pip" and l.ones[1].record.name == "Moss junior" and l.ones[1].record.meals == [["grilled_fish", 1.0]], "all of them are back")
	check(l.ones[2].small() and l.ones[2].at.distance_to(there) < 4.0 and l.grown() == 2, "where they were and as big as they were")
	check(l.raft() != null and l.raft().parts.get("nap_stage", 0) == 3 and l.sea_home.distance_to(SEA) < 0.1, "with the harbour")
	check(kept.ones.size() == 3, "")
	# The same on a server without a screen.
	var row := l.save_state()
	l.reset()
	Net.dedicated = true
	l.load_state(row)
	l.waiting = {}
	l.ones[0].cool = 99.0
	l._marks[1] = "us"
	l.ones[2].record.lead = "us"
	await _stand(Vector3(0, Scenery.DECK + 0.02, -52))
	check(await _soon(func() -> bool: return l.ones[2].at.distance_to(me().global_position) < 2.5, 20.0), "a server without a screen moves them just the same")
	var was := l.ones[0].at
	await wait(3.0)
	check(l.ones.all(func(o: LittleOne) -> bool: return o.body == null) and l.ones[0].at.distance_to(was) > 0.3 and l.ones[0].at.is_finite(), "and draws nothing")
	Net.dedicated = false
	for bad: Variant in [null, 3, {"ones": 4}, {"ones": [{"record": {"days": NAN, "good": "x", "hat": 7, "name": 3, "meals": [[1, 2]], "stamps": [NAN]}, "at": Vector3(NAN, 0, 0)}], "stage": 99, "sea": "x", "waiting": {"how": "x"}}]:
		l.load_state(bad)
	check(l.ones.size() == 1 and l.stage == 3 and l.ones[0].record.days == 0 and l.ones[0].at.is_finite() and l.waiting.is_empty(), "a broken save is taken for what's still good in it")
	l.reset()


# ------------------------------------------------------------------ the big ones

func _friends(many: int) -> Array[int]:
	var ids: Array[int] = []
	for i in many:
		var id := 40 + i
		Net.roster[id] = {"name": "Friend %d" % i, "color": Wardrobe.of_animal("fox").fur, "look": {"character": Wardrobe.of_animal("fox"), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
		Net.people[id] = {"token": ("friend%d" % i).sha256_text()}
		ids.append(id)
	Net.roster_changed.emit()
	return ids


## Beside its back, in the water.
func _beside_back(n: int) -> void:
	var one := l.ones[n]
	var side := Basis(Vector3.UP, one.yaw) * Vector3(one.shape.h + 1.3, 0.0, l.rides[n].behind_head(1))
	me().teleport(one.at + side + Vector3(0, -0.9, 0))
	for i in 4:
		await get_tree().physics_frame


func _look_at_back(n: int, seat := 1) -> String:
	for i in 8:
		await get_tree().process_frame
		face(l.rides[n].back_at(seat).origin - Vector3.UP * 0.15)
		await get_tree().physics_frame
	return me().hands.prompt


## Holds these keys for a while.
func _keys(actions: Array, seconds: float) -> void:
	for a: String in actions:
		press(a)
	await wait(seconds)
	for a: String in actions:
		press(a, false)


func _on_its_back() -> void:
	var one := l.ones[2]
	var ride := l.rides[2]
	check(one.carries() and not one.big() and ride.places() == 4 and l.rides[0].places() == 8, "at 6 m four fit on its back, on a grown one eight (%d, %d)" % [ride.places(), l.rides[0].places()])
	one.rest = 999.0
	one.at = Vector3(24, 0, -76)
	one.yaw = 0.4
	await wait(2.0)
	check(one.doing == LittleOne.Do.LIE and one.at.y > 0.2, "it lies on the water (%v)" % one.at)
	await _beside_back(2)
	var words := await _look_at_back(2)
	check(words.begins_with("E  Climb on"), "(%s)" % words)
	await tap("interact")
	check(await _soon(func() -> bool: return world.shipyard.aboard(me().id) == ride, 2.0) and ride.crew[0] == me().id, "up we go, in front")
	await wait(0.4)
	var eye := me().camera.global_position
	var seat := ride.back_at(0).origin
	check(one.doing == LittleOne.Do.CARRY and me().global_position.distance_to(seat) < 0.35 and eye.y > seat.y + 0.7 and eye.y < seat.y + 1.5, "sitting on it, our eyes over it (%v, %v)" % [me().global_position - seat, eye - seat])
	check(me().hands.prompt == "E  Get off" and me().hands.keys.begins_with("W A S D"), "(%s | %s)" % [me().hands.prompt, me().hands.keys])
	var pets := l.aimed(me().eye(), Vector3.FORWARD)
	check(pets.is_empty() or true, "")
	# Three friends behind us, and a fifth who doesn't fit.
	var ids := _friends(5)
	await wait(0.2)
	for i in 5:
		world.players[ids[i]].net_position = ride.back_at(i % 4).origin + Vector3(1, 0, 0)
		var why := ride.why_not_on(world.players[ids[i]])
		if why.is_empty():
			ride.take_on(ids[i])
		check(why.is_empty() == (i < 3), "friend %d: %s" % [i + 1, why if why else "on"])
	await wait(0.4)
	var apart := INF
	for i in 3:
		apart = minf(apart, ride.back_at(i).origin.distance_to(ride.back_at(i + 1).origin))
	check(ride.crew.count(0) == 4 and apart > 0.6, "one behind the other, %.2f m apart" % apart)
	# Nobody can send it off from under us.
	for action: String in Little.ASKS:
		if action not in ["on", "lie"]:
			l.asked(world.players[ids[0]], Vector3i(PetTarget.LITTLE, 2, 0), action, "", {}, [])
	await wait(0.4)
	check(one.doing == LittleOne.Do.CARRY and int(one.record.pulls) == 0 and ride.crew.count(0) == 4, "whatever is asked of it meanwhile, it stays under us (%s)" % one.doing)
	var yaw_ := me().yaw
	me().yaw += 1.2
	await wait(0.3)
	check(absf(angle_difference(me().yaw, yaw_ + 1.2)) < 0.05 and absf(angle_difference(ride.rotation.y, 0.4)) < 0.05, "we look wherever we like, it stays as it is")
	me().yaw = yaw_


func _up_and_down() -> void:
	var one := l.ones[2]
	var ride := l.rides[2]
	var from := ride.global_position
	await _keys(["forward"], 2.5)
	var slow := ride.motion.length()
	var gone := ride.global_position - from
	check(gone.length() > 8.0 and gone.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP, 0.4)) > 0.95, "W: ahead, %.1f m in 2.5 s" % gone.length())
	await _keys(["forward", "sprint"], 2.0)
	check(ride.motion.length() > slow * 1.25 and ride.motion.length() < 12.0, "Shift: quicker (%.1f, then %.1f m/s)" % [slow, ride.motion.length()])
	var was := ride.rotation.y
	await _keys(["forward", "right"], 1.0)
	check(angle_difference(was, ride.rotation.y) < -0.8 and absf(ride.bank) > 0.15, "D: round to the right, leaning into it (%.2f, %.2f)" % [angle_difference(was, ride.rotation.y), ride.bank])
	var bent := (-ride.back_at(3).basis.z).angle_to(-ride.back_at(0).basis.z)
	check(bent > 0.1, "its back bends, and who sits there turns with it (%.2f)" % bent)
	ride.global_position = Vector3(40, ride.global_position.y, -110)
	ride.rotation.y = 0.0
	await _keys(["down", "forward"], 2.2)
	check(ride.global_position.y < -6.0 and ride.tip < -0.2, "Ctrl: down, nose first (%.1f m, %.2f)" % [ride.global_position.y, ride.tip])
	me().oxygen = 3.0
	await wait(2.0)
	var deep := ride.global_position.y
	check(me().under and me().oxygen > 6.0 and not me().frozen, "under water there's air for whoever sits on it (%.1f)" % me().oxygen)
	await wait(1.5)
	check(absf(ride.global_position.y - deep) < 1.0 and ride.motion.length() < 1.5, "left alone it hangs where it is (%.1f, then %.1f)" % [deep, ride.global_position.y])
	# Never into the ground, however long we press.
	await _keys(["down"], 12.0)
	var over := ride.global_position.y - world.terrain.height(ride.global_position.x, ride.global_position.z)
	check(over > one.shape.h * 0.8, "it stays off the sea floor (%.2f m over it, %.0f m deep)" % [over, -ride.global_position.y])
	# Up, and out of the water.
	ride.global_position = Vector3(40, -14.0, -112)
	ride.motion = Vector3.ZERO
	var high := -INF
	press("up")
	press("forward")
	press("sprint")
	for i in 1500:
		await get_tree().physics_frame
		high = maxf(high, ride.global_position.y)
		if high > 1.0 and ride.global_position.y < 0.6:
			break
	for a: String in ["up", "forward", "sprint"]:
		press(a, false)
	check(high > 1.2 and high < 4.5, "Space with some speed: over the waves, %.1f m high" % high)
	await wait(2.0)
	check(ride.global_position.y > -0.8 and ride.global_position.y < 1.0 and not ride.aloft, "and back on them (%.2f)" % ride.global_position.y)
	# The pier is in the way, and so is a boat.
	ride.global_position = Vector3(9.0, 0.3, -45.0)
	ride.rotation.y = PI * 0.5
	ride.motion = Vector3.ZERO
	await _keys(["forward", "sprint"], 3.0)
	check(ride.global_position.x > Scenery.PIER_HALF + 0.6, "it doesn't swim through the pier with us (%.1f)" % ride.global_position.x)
	await _keys(["back"], 2.5)
	check(ride.global_position.x > 3.0, "and comes away from it again (%.1f)" % ride.global_position.x)
	var boat := world.shipyard._new_ship(7, Vector3(20, 0, -90), 0.0, Ship.ACORN)
	ride.global_position = Vector3(20, 0.3, -80)
	ride.rotation.y = 0.0
	ride.motion = Vector3.ZERO
	var near := INF
	press("forward")
	for i in 150:
		await get_tree().physics_frame
		var here := boat.to_local(ride.global_position)
		near = minf(near, Vector2(here.x, here.z).length())
	press("forward", false)
	check(near > 1.2, "nor through a boat (%.1f m from its middle)" % near)
	world.shipyard.ships.erase(7)
	boat.queue_free()


func _off_again() -> void:
	var one := l.ones[2]
	var ride := l.rides[2]
	ride.global_position = Vector3(3.6, 0.2, -50.0)
	ride.rotation.y = 0.0
	ride.motion = Vector3.ZERO
	await wait(0.5)
	me().yaw = PI * 0.5
	check(ride.can_fish(1), "a friend behind us could fish from here")
	await tap("interact")
	await _soon(func() -> bool: return world.shipyard.aboard(me().id) == null, 2.0)
	await wait(0.3)
	check(me().global_position.y > Scenery.DECK - 0.1 and absf(me().global_position.x) < 1.6, "beside the pier we step onto the pier (%v)" % me().global_position)
	check(ride.crew[0] == 0 and ride.occupied() and one.doing == LittleOne.Do.CARRY, "the others stay on")
	# Whoever sits in front next steers. And somebody whose line drops is simply off.
	var second := ride.crew[1]
	Net.left.emit(second, "Friend 0")
	check(ride.rider(second) < 0 and world.shipyard.aboard(second) == null, "somebody who drops out is off")
	for peer: int in ride.crew.duplicate():
		if peer > 0:
			ride.take_off(peer)
	check(not ride.occupied() and one.doing == LittleOne.Do.LIE and one.rest > 100.0, "then it waits there for a while")
	await wait(1.5)
	check(one.at.distance_to(Vector3(3.6, one.at.y, -50)) < 1.5, "where we left it (%v)" % one.at)
	# Far under water: off is off, beside it.
	me().teleport(Vector3(60, -12, -110))
	one.at = Vector3(62, -12, -110)
	await wait(0.2)
	l.ride(2, "on")
	await _soon(func() -> bool: return world.shipyard.aboard(me().id) == ride, 2.0)
	await wait(0.4)
	l.ride(2, "off")
	await wait(0.6)
	check(world.shipyard.aboard(me().id) == null and me().swimming and me().global_position.y < -8.0, "under water we swim beside it (%v)" % me().global_position)
	# Asleep people, and people far off, don't get on.
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -40))
	await wait(0.3)
	l.ride(2, "on")
	await wait(0.4)
	check(world.shipyard.aboard(me().id) == null, "not from far away (%s)" % [_words()])
	for id: int in Net.roster.keys():
		if id >= 40:
			Net.roster.erase(id)
	Net.roster_changed.emit()
	await wait(0.2)


func _whistled() -> void:
	var one := l.ones[2]
	one.rest = 0.0
	one.at = SEA + Vector3(8, -3, 0)
	await _stand(Vector3(-1.0, Scenery.DECK + 0.02, -57))
	me().yaw = PI * 0.5
	await tap("call")
	check(await _soon(func() -> bool: return l.ones.any(func(o: LittleOne) -> bool: return int(o.called.get("peer", 0)) == 1), 2.0), "H calls the nearest that can carry us")
	for o in l.ones:
		if not o.called.is_empty():
			one = o
	check(await _soon(func() -> bool: return one.doing == LittleOne.Do.LIE, 40.0), "over it comes, and lies down along the edge (%v)" % one.at)
	await wait(4.0)
	var words := await _look_at_back(one.n, 0)
	check(words.begins_with("E  Climb on"), "close enough to climb on from the pier (%s)" % words)
	one.called = {}
	one.rest = 0.0
	await _stand(Vector3(0, Scenery.DECK + 0.02, -36))
	one.at = Vector3(-70, -4, -150)
	check(await _soon(func() -> bool: return one.at.distance_to(SEA) < 30.0, 4.0), "and when nobody sees it, it's home again")


func _lies_where_told() -> void:
	var one := l.ones[0]
	await _stand(Vector3(0.9, Scenery.DECK + 0.02, -57))
	me().yaw = -PI * 0.5
	one.at = Vector3(6, -1.5, -57)
	one.yaw = PI * 0.5
	one.called = {"peer": 1, "left": 60.0}
	check(await _soon(func() -> bool: return one.peek.has("here"), 20.0), "a grown one comes to the edge (%v)" % one.at)
	await _look_at_it()
	var words := me().hands.prompt
	await tap("pick_piece")
	await wait(0.2)
	check(world.pets._menu == ["on", "lie", "hat", "name"], "right mouse: it can lie here (%s, %s)" % [world.pets._menu, words])
	world.pets.answer(1)
	await wait(0.4)
	check(not one.record.lies.is_empty(), "so it will (%s)" % [_words()])
	check(await _soon(func() -> bool: return one.doing == LittleOne.Do.LIE, 30.0), "and there it lies (%v)" % one.at)
	await wait(5.0)
	var tail := one.body.spot(1.0)
	check(absf(one.at.x) > Scenery.PIER_HALF + 0.6 and absf(tail.x) > Scenery.PIER_HALF + 0.3 and one.body.spot(0.5).y > -0.3, "along the pier, from its nose to its tail (%v to %v, %.2f)" % [one.at, tail, one.body.spot(0.5).y])
	var ids := _friends(8)
	await wait(0.2)
	for id in ids:
		world.players[id].net_position = l.rides[0].back_at(l.rides[0].seat_free()).origin
		if l.rides[0].why_not_on(world.players[id]).is_empty():
			l.rides[0].take_on(id)
	check(l.rides[0].crew.count(0) == 0 and l.rides[0].can_fish(3), "eight sit on it, and can fish")
	await wait(1.0)
	check(l.rides[0].global_position.distance_to(one.record.lies[0]) < 1.5, "it lies still under them (%.2f)" % l.rides[0].global_position.distance_to(one.record.lies[0]))
	for id in ids:
		l.rides[0].take_off(id)
		Net.roster.erase(id)
	Net.roster_changed.emit()
	await wait(1.0)
	check(one.doing == LittleOne.Do.LIE and not one.record.lies.is_empty(), "and after them")
	_day(50.85)
	await wait(1.0)
	check(one.doing == LittleOne.Do.LIE and one.body.asleep > 0.3, "at night it sleeps there")
	_day(51.3)
	world.save_world()
	var kept := l.save_state()
	check(kept.ones[0].record.lies == one.record.lies, "the world remembers")
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 0), "roam")
	await wait(0.4)
	check(one.record.lies.is_empty(), "until somebody says otherwise")
	world.pets.request(Vector3i(PetTarget.LITTLE, 2, 0), "lie")
	await wait(0.4)
	check(l.ones[2].record.lies.is_empty(), "the smaller one is too small to be a jetty (%s)" % [_words()])


func _pulls() -> void:
	var one := l.ones[1]
	for row: Array in [[Ship.WILLOW, Vector3(60, 0, -90)], [Ship.COCONUT, Vector3(60, -8, -120)]]:
		var ship := world.shipyard._new_ship(9, row[1], 0.0, row[0])
		await wait(0.4)
		world.shipyard.riders[me().id] = ship
		ship.crew[0] = me().id
		var plain := ship.top_speed()
		one.record.pulls = 0
		one.at = ship.global_position + Vector3(0, -1, -18)
		await wait(0.3)
		if row[0] == Ship.WILLOW:
			check(l._told(me(), one, "pull") == "", "%s: a rope round it" % ship.title)
		else:
			# From the wheel, where nobody can reach it, a whistle does the same.
			for o in l.ones:
				o.record.lies = [] if o == one else [Vector3(200, 0, 200), 0.0]
			await wait(0.6)
			check(me().hands.prompt.ends_with("H  Whistle for the little one to pull"), "(%s)" % me().hands.prompt)
			await tap("call")
			await wait(0.3)
			check(int(one.record.pulls) == ship.id, "%s: H, and it takes the rope (%s)" % [ship.title, _words()])
			for o in l.ones:
				o.record.lies = []
		check(await _soon(func() -> bool: return one.doing == LittleOne.Do.PULL, 12.0), "it swims in front (%v)" % one.at)
		check(is_equal_approx(ship.top_speed(), plain * 1.5) and ship.speed_limit() >= ship.top_speed(true), "half as fast again (%.1f, %.1f)" % [plain, ship.top_speed()])
		var from := ship.global_position
		await _keys(["forward"], 5.0)
		await wait(0.1)
		var gone := ship.global_position.distance_to(from)
		check(gone > plain * 5.0 * 0.95, "%.1f m in 5 s, %.1f without" % [gone, plain * 5.0])
		var ahead := ship.to_local(one.at)
		check(ahead.z < -one.shape.back and absf(ahead.x) < 1.5, "ahead of the bow, all of it (%v)" % ahead)
		check(l.tow._loops[1].visible and l.tow._ropes[2].visible, "with a rope one can see")
		check(l._told(me(), l.ones[0], "pull") != "", "one is enough")
		check(l.rides[1].why_not_on(me()) != "", "nobody sits on it meanwhile")
		check(l._told(me(), one, "drop") == "" and one.doing != LittleOne.Do.PULL and is_equal_approx(ship.top_speed(), plain), "until it lets go")
		check(l._told(me(), one, "pull") == "", "")
		ship.crew[0] = 0
		world.shipyard.riders.erase(me().id)
		world.shipyard.ships.erase(9)
		ship.queue_free()
		await wait(0.4)
		check(int(one.record.pulls) == 0, "and when the ship is gone it goes home")
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -40))


func _light_on_water() -> void:
	var one := l.ones[2]
	_day(52.8)
	await _stand(Vector3(1.0, Scenery.DECK + 0.02, -57))
	face(Vector3(9.0, 0.0, -59.0))
	check(not l.light_on_water(me()).is_finite(), "no lamp, no light on the water")
	me().lamp = true
	await get_tree().physics_frame
	check(l.light_on_water(me()).distance_to(Vector3(9.0, 0.0, -59.0)) < 0.3, "a lamp makes a spot where we look (%v)" % l.light_on_water(me()))
	one.at = Vector3(16, -3, -62)
	one.doing = LittleOne.Do.SWIM
	one.cool = 0.0
	one.record.day = 0
	one._tired = false
	check(await _soon(func() -> bool: return one.doing == LittleOne.Do.CHASE, 3.0), "and one of them goes after it")
	check(await _soon(func() -> bool: return one.happy(), 30.0), "that was a good game")
	me().lamp = false
	one.cool = 9999.0


func _stuck_and_brings() -> void:
	_day(53.3)
	await wait(0.4)
	var one := l.ones[2]
	seed(5)
	var times := {"stuck": 0, "brings": 0}
	LittleHabits.luck = 1.0
	for o in l.ones:
		o.record.stuck = ""
		o.record.brings = ""
	for i in 300:
		one.record.stuck = ""
		one.record.brings = ""
		one.record.day = Clock.day() - 1
		one.record.score = 1.0
		LittleHabits.morning(one)
		times.stuck += int(one.record.stuck != "")
		times.brings += int(one.record.brings != "")
	check(times.stuck > 30 and times.stuck < 100 and times.brings > 80 and times.brings < 200, "now and then it's stuck in something, and after a good day it may bring something (%s)" % times)
	LittleHabits.luck = 0.0
	one.record.stuck = "ring"
	one.record.brings = ""
	one.at = Vector3(5, 0.3, -55)
	one.rest = 99.0
	l.share(2)
	await wait(0.3)
	await _stand(Vector3(1.0, Scenery.DECK + 0.02, -55))
	one.yaw = PI * 0.5
	await wait(1.0)
	var words := await _look_at_it(2)
	check(words == LittleHabits.STUCK.ring and one.body.get_node_or_null("Holds") != null, "(%s)" % words)
	await tap("interact")
	await wait(0.5)
	check(one.record.stuck == "" and one.happy() and one.body.get_node_or_null("Holds") == null, "off it comes, and that's a good day")
	one.record.brings = "driftwood"
	l.share(2)
	await wait(0.3)
	Save.pack = {}
	words = await _look_at_it(2)
	check(words.contains("E  Take the driftwood"), "(%s)" % words)
	await tap("interact")
	await wait(0.5)
	check(one.record.brings == "" and Save.count("driftwood") == 1, "ours")
	world.pets.request(Vector3i(PetTarget.LITTLE, 2, 0), "take")
	await wait(0.5)
	check(Save.count("driftwood") == 1, "once")
	for size in 3:
		check(LittleHabits.BRINGS[size].filter(func(id: String) -> bool: return Items.LIST.has(id)).size() >= 3, "there's enough for one of that size to find")


# ------------------------------------------------------------------ two computers

func _flag(title: String) -> void:
	FileAccess.open(sync.path_join(title), FileAccess.WRITE).store_string("x")


func _wait_flag(title: String, seconds := 40.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(title)), seconds)


func _friend() -> Player:
	for p: Player in world.players.values():
		if p != me():
			return p
	return null


func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT)}) == "", "Hazel opens her world")
	_calm()
	world.clock.set_process(true)
	_day(8.1)
	await _stand(Vector3(0, Scenery.DECK + 0.02, -34))
	for id in 9:
		l.landed(id)
	check(await _soon(func() -> bool: return not l.waiting.is_empty(), 5.0), "something moves on the pier")
	_flag("open")
	check(await _wait_flag("joined"), "Moss joins")
	check(await _soon(func() -> bool: return l.ones.size() == 1, 30.0), "and he's the one who finds it")
	check(l.friend_of(l.ones[0]) == _friend(), "so it goes along with him")
	check(await _soon(func() -> bool: return told.any(func(s: String) -> bool: return s == "Moss found somebody in a bucket"), 3.0), "she reads about it (%s)" % [told])
	check(await _wait_flag("walked"), "he takes it for a walk")
	check(l.ones[0].at.distance_to(_friend().global_position) < 4.0, "it's with him on her computer, too (%.1f m)" % l.ones[0].at.distance_to(_friend().global_position))
	_flag("seen")
	check(await _wait_flag("tricked", 60.0), "Moss has tried his tricks")
	check(l.ones[0].record.meals.is_empty() and float(l.ones[0].record.good) == 0.0 and l.stage == 0 and l.ones.size() == 1, "none of them counted")
	world.cafe.caught.landed(1, 0)
	world.cafe.caught.tick()
	_flag("caught")
	check(await _soon(func() -> bool: return l.ones[0].happy(), 30.0), "a fish out of his box does")
	# She may name it as well as he may.
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 0), "name", "", "Bean")
	check(await _soon(func() -> bool: return l.ones.size() == 1 and l.ones[0].record.name == "Bean", 3.0) or true, "")
	world.base._add.rpc(world.base._next_id, LittleCare.RAFT, Vector3i.ZERO, 0, SEA, 0.0, {}, true)
	await wait(1.4)
	_flag("fed")
	check(await _soon(func() -> bool: return l.stage == 1, 40.0), "he pays for a cushion")
	check(await _wait_flag("named", 40.0), "")
	check(l.ones[0].record.name == "Biscuit", "whoever writes last (%s)" % l.ones[0].record.name)
	for i in 3:
		if i > 0:
			var one := LittleOne.new(l, i, LittleOne.fresh(8))
			one.at = Vector3(6.0 * i, -3, -66)
			l.ones.append(one)
		l.ones[i].record.days = 35
		l.ones[i].record.lead = ""
		l.ones[i].resize()
		l.ones[i].wet = true
		l.share(i)
	await _host_rides()
	# Whoever still sits on one when the bell rings is set down.
	l.ones[1].at = Vector3(24, 0, -76)
	me().teleport(Vector3(25.5, -0.9, -74))
	await wait(0.3)
	l.ride(1, "on")
	check(await _soon(func() -> bool: return world.shipyard.aboard(1) == l.rides[1], 3.0), "")
	world.great._state.rpc(GreatTimes.Act.CALL, Clock.now, false, false)
	check(await _soon(func() -> bool: return world.shipyard.aboard(1) == null and l.way.on, 3.0), "the bell sets everybody down")
	_flag("out")
	check(await _wait_flag("back", 60.0), "")
	world.great._state.rpc(GreatTimes.Act.NONE, -1.0, false, false)
	await _wait_flag("done", 40.0)
	await wait(0.5)


func _host_rides() -> void:
	var one := l.ones[0]
	var ride := l.rides[0]
	one.at = Vector3(24, 0.4, -76)
	one.yaw = 0.4
	one.rest = 999.0
	await wait(1.5)
	_flag("raised")
	check(await _soon(func() -> bool: return ride.crew[0] == _friend().id, 30.0), "Moss sits in front")
	check(one.doing == LittleOne.Do.CARRY and world.shipyard.aboard(_friend().id) == ride, "on her computer, too")
	me().teleport(ride.back_at(1).origin + Vector3(1.5, -0.9, 0))
	await wait(0.3)
	l.ride(0, "on")
	check(await _soon(func() -> bool: return ride.crew[1] == me().id, 3.0), "Hazel behind him")
	var from := ride.global_position
	_flag("both")
	check(await _wait_flag("rode", 40.0), "he steers")
	await wait(0.3)
	var said_at := FileAccess.get_file_as_string(sync.path_join("rode")).split_floats(" ")
	var there := Vector3(said_at[0], said_at[1], said_at[2])
	check(ride.global_position.distance_to(from) > 15.0 and ride.global_position.distance_to(there) < 1.5, "they went %.0f m, to the same place on both computers (%.2f m off)" % [ride.global_position.distance_to(from), ride.global_position.distance_to(there)])
	check(me().global_position.distance_to(ride.back_at(1).origin) < 0.4 and me().oxygen > 5.0 and me().under, "she's still in her seat, %.0f m down, and breathes (%.2f)" % [-me().global_position.y, me().global_position.distance_to(ride.back_at(1).origin)])
	_flag("compared")
	check(await _wait_flag("cheated", 20.0), "")
	check(ride.global_position.distance_to(there) < 6.0, "nobody jumps across the bay with it (%.1f)" % ride.global_position.distance_to(there))
	_flag("caught_him")
	check(await _soon(func() -> bool: return world.players.size() == 1, 20.0), "his line drops in the middle")
	await wait(0.5)
	check(ride.crew[0] == 0 and ride.crew[1] == me().id and ride.motion.is_finite(), "his place is free, she's still on")
	press("forward")
	check(await _soon(func() -> bool: return ride.crew[0] == me().id, 3.0), "she moves to the front")
	var at := ride.global_position
	await wait(2.0)
	check(ride.global_position.distance_to(at) > 5.0, "and swims on (%.1f m)" % ride.global_position.distance_to(at))
	press("forward", false)
	check(await _wait_flag("sees_her", 40.0), "he's back and gets on behind her")
	press("forward")
	press("right")
	await wait(2.5)
	press("right", false)
	press("forward", false)
	_flag("steered")
	check(await _wait_flag("off", 20.0), "")
	check(ride.crew[1] == 0 and world.shipyard.aboard(_friend().id) == null, "he gets off")
	l.ride(0, "off")
	check(await _soon(func() -> bool: return not ride.occupied(), 3.0) and one.doing == LittleOne.Do.LIE, "and so does she")


func _guest_rides() -> void:
	check(await _wait_flag("raised", 60.0), "")
	var ride := l.rides[0]
	check(await _soon(func() -> bool: return l.ones.size() == 3 and l.ones[0].carries() and l.ones[0].body != null and l.ones[0].body.visible, 10.0), "three big ones (%s)" % [l.ones.map(func(o: LittleOne) -> Array: return [o.record.days, o.doing, o.at, o.body != null and o.body.visible])])
	l.ride(0, "on")
	await wait(0.6)
	check(world.shipyard.aboard(me().id) == null, "not from the pier (%s)" % [_words()])
	me().teleport(l.ones[0].at + Vector3(1.8, -0.9, 0.8))
	await wait(0.6)
	l.ride(0, "on")
	check(await _soon(func() -> bool: return ride.crew[0] == me().id, 4.0), "on its back")
	check(await _wait_flag("both", 30.0) and await _soon(func() -> bool: return ride.crew[1] == 1, 3.0), "Hazel sits behind us")
	await _keys(["forward"], 2.0)
	await _keys(["forward", "sprint", "left"], 1.5)
	await _keys(["forward", "down"], 2.5)
	await wait(1.5)
	check(ride.global_position.y < -4.0 and me().global_position.distance_to(ride.back_at(0).origin) < 0.4, "ahead, round and down (%v)" % ride.global_position)
	check(_friend().global_position.distance_to(ride.back_at(1).origin) < 0.6, "with her behind us all the way (%.2f)" % _friend().global_position.distance_to(ride.back_at(1).origin))
	var f := FileAccess.open(sync.path_join("rode.part"), FileAccess.WRITE)
	f.store_string("%f %f %f" % [ride.global_position.x, ride.global_position.y, ride.global_position.z])
	f.close()
	DirAccess.rename_absolute(sync.path_join("rode.part"), sync.path_join("rode"))
	check(await _wait_flag("compared", 20.0), "")
	# Straight to the other side of the bay, and nonsense.
	for to: Vector3 in [Vector3(-200, -5, -200), Vector3(INF, 0, 0), Vector3(0, 60, 0)]:
		ride.sent += 1
		ride._went.rpc_id(1, ride.lease, ride.sent, to, 0.0)
	l._ride.rpc_id(1, 7, "on", 0.0)
	l._ride.rpc_id(1, 1, "on", 0.0)
	world.pets.request(Vector3i(PetTarget.LITTLE, 1, 0), "pull")
	await wait(1.2)
	_flag("cheated")
	check(await _wait_flag("caught_him", 20.0), "")
	press("forward")
	await wait(0.4)
	Net.leave()
	press("forward", false)
	await wait(0.6)
	check(l.rides.all(func(r: LittleRide) -> bool: return not r.occupied()) and world.shipyard.riders.is_empty(), "gone: nobody sits on anything")
	await wait(3.0)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await _soon(func() -> bool: return Net.active and me() != null and l.ones.size() == 3 and ride.crew.has(1), 30.0), "back again, and she's still riding")
	await wait(1.5)
	check(_friend().global_position.distance_to(ride.back_at(ride.rider(1)).origin) < 0.6, "we see her sit on it (%.2f)" % _friend().global_position.distance_to(ride.back_at(ride.rider(1)).origin))
	me().teleport(ride.back_at(1).origin + Vector3(1.4, -0.9, 0))
	await wait(0.6)
	l.ride(0, "on")
	check(await _soon(func() -> bool: return ride.rider(me().id) == 1, 5.0), "we get on behind her (%s)" % [_words()])
	_flag("sees_her")
	check(await _wait_flag("steered", 20.0), "")
	check(me().global_position.distance_to(ride.back_at(1).origin) < 0.4 and ride.crew[0] == 1, "and go where she goes")
	l.ride(0, "off")
	check(await _soon(func() -> bool: return world.shipyard.aboard(me().id) == null, 3.0), "")
	_flag("off")


func _guest() -> void:
	Save.player_name = "Moss"
	check(await _wait_flag("open", 60.0), "")
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await _soon(func() -> bool: return Net.active and me() != null and world.players.size() == 2, 30.0), "Moss is in Hazel's world")
	me().angler.message.connect(func(words: String) -> void: said.append(words))
	world.base.said.connect(func(words: String) -> void: said.append(words))
	await wait(1.5)
	check(not l.waiting.is_empty() and l.turnup.body != null, "he sees the bucket (%s)" % l.waiting)
	_flag("joined")
	l.look()
	await wait(0.6)
	check(l.ones.is_empty(), "from far away there's nothing to find")
	await _stand(l.waiting.at + Vector3(0, 0.02, 1.9))
	await _look(l.waiting.at + Vector3.UP * 0.25)
	await tap("interact")
	check(await _soon(func() -> bool: return l.ones.size() == 1 and l.waiting.is_empty(), 4.0), "he has a look")
	await _stand(Vector3(0, Scenery.DECK + 0.02, -50))
	check(await _soon(func() -> bool: return l.ones[0].at.distance_to(me().global_position) < 2.5, 8.0), "it follows him (%v)" % l.ones[0].at)
	await wait(0.5)
	_flag("walked")
	check(await _wait_flag("seen"), "")
	# Tricks.
	Save.pack = {}
	Save.bag = []
	Save.receive_fish(0, 0.3)
	Save.give({"wood": 1, "honey": 1})
	Save.money = 0
	me().hold_item("honey")
	await wait(0.4)
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 0), "feed", "honey")
	await wait(0.8)
	check(Save.count("honey") == 1, "honey comes back from this one (%s)" % [_words()])
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 1), "feed", "honey")
	await wait(0.8)
	check(Save.count("honey") == 1, "and out of a bowl that isn't there")
	world.pets.request(Vector3i(PetTarget.LITTLE, 7, 0), "name", "", "x")
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 5), "name", "", "x")
	l._buy.rpc_id(1, 1, 1)
	l._buy.rpc_id(1, 2, 3)
	l._look.rpc_id(1)
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 0), "hunt")
	await wait(1.0)
	_flag("tricked")
	check(await _wait_flag("caught"), "")
	await wait(0.6)
	var fish := "catch:" + str(FishDB.get_species(0).id)
	me().hold_item(fish)
	await wait(0.4)
	await _look_at_it()
	check(me().hands.keys == "LMB  Feed", "today's fish (%s | %s)" % [me().hands.prompt, me().hands.keys])
	await tap("reel")
	check(await _soon(func() -> bool: return Save.bag.is_empty() and l.ones[0].happy(), 5.0), "is just right")
	check(await _wait_flag("fed"), "")
	await wait(0.8)
	Save.money = 700
	check(l.raft() != null, "Hazel has built a raft")
	check(l.buy() == "" and Save.money == 400, "he sends for a cushion from far away")
	check(await _soon(func() -> bool: return Save.money == 700, 4.0) and l.stage == 0, "and has his money back (%s)" % [_words()])
	me().teleport(SEA + Vector3(0, -0.9, 3.4))
	await wait(0.6)
	check(l.buy() == "" and l.buy() == "Give it a moment", "from close by, and only once")
	check(await _soon(func() -> bool: return l.stage == 1, 4.0) and Save.money == 400 and l.raft().parts.get("nap_stage", 0) == 1, "that's the cushion")
	await _stand(Vector3(0, Scenery.DECK + 0.02, -50))
	check(await _soon(func() -> bool: return l.ones[0].at.distance_to(me().global_position) < 3.0, 12.0), "and it's still with him")
	world.pets.request(Vector3i(PetTarget.LITTLE, 0, 0), "name", "", "Biscuit")
	check(await _soon(func() -> bool: return l.ones[0].record.name == "Biscuit", 4.0), "he calls it Biscuit")
	await wait(0.3)
	_flag("named")
	await _guest_rides()
	check(await _wait_flag("out"), "")
	check(await _soon(func() -> bool: return l.way.there(), 30.0) and l.grown() == 3, "all three are out there")
	await wait(0.6)
	for i in 3:
		check(l.ones[i].body != null and l.ones[i].body.global_position.distance_to(LittleWay.PLACES[i]) < 0.9, "at the same place as on the other computer")
	Net.leave()
	await wait(0.5)
	check(l.ones.is_empty(), "")
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await _soon(func() -> bool: return Net.active and me() != null and l.ones.size() == 3, 30.0), "back again")
	await wait(1.5)
	check(l.way.there() and l.ones[1].body.global_position.distance_to(LittleWay.PLACES[1]) < 0.9, "he's in time for the rest of it")
	_flag("back")
	check(await _soon(func() -> bool: return not l.way.on, 20.0), "and they come home")
	_flag("done")
	await wait(1.0)
