extends Bot
## The one thing each kind of fish does on the line, the six old ones, and several paws on one rod.
## --part=measure prints how long every kind fights, in all three settings, with a good and a
## clumsy player. tools/test.sh tricks runs every part, with --coop a host and a guest.

const KINDS := ["sprat", "butterbelly", "grumpfish", "noodle_eel", "lantern_gob", "moonjaw", "blind_loach", "twain", "nightbloom", "prismit", "beadle", "lampion", "echo"]
const SETTINGS := ["Relaxed", "Normal", "Tricky"]
## Where their hook usually hangs, no deeper than a middling line.
const DEEP := {"sprat": 4.5, "butterbelly": 8.0, "grumpfish": 17.0, "noodle_eel": 27.0, "lantern_gob": 40.0, "moonjaw": 48.0, "blind_loach": 12.0, "twain": 11.0, "nightbloom": 16.0, "prismit": 33.0, "beadle": 22.0, "lampion": 7.0, "echo": 48.0}
const FIGHTS := 12

const PIER := Vector3(0, Scenery.DECK + 0.1, -59)
## Something each of them weighs, how deep the hook hangs, and how hard to cast.
const PLANS := {"sprat": [0.4, 5.0, 0.72], "butterbelly": [1.7, 5.0, 0.62], "grumpfish": [5.4, 8.0, 0.62], "noodle_eel": [7.5, 7.0, 0.66], "lantern_gob": [12.0, 14.0, 0.8], "moonjaw": [40.0, 9.0, 0.9],
	"blind_loach": [3.5, 6.0, 0.6], "twain": [1.8, 5.0, 0.66], "nightbloom": [2.2, 5.0, 0.62], "prismit": [9.0, 7.0, 0.7], "beadle": [3.0, 8.0, 0.62], "lampion": [0.6, 4.0, 0.72], "echo": [38.0, 14.0, 0.8]}
const BAIT := {"mother": "bread_bead", "thief": "", "sunday": "marshmallow", "mayor": "slice_honey_cake_2", "nobody": "moon_moth", "kettle": "kettle_mint"}
const HOURS := {"mother": 0.10, "thief": 0.42, "sunday": 0.30, "mayor": 0.34, "nobody": 0.05, "kettle": 0.52}

var part := ""
var role := ""
var only: PackedStringArray = []   # --kinds=sprat,echo, to look at a few
var _sync := ""
var _caught: Array = []          # [species, weight]
var _saw: Array = []             # stages of the fish on our line, in order
var _said: Array = []            # lines in the middle of the screen
var _nearest := INF              # the eye of the hook glass to the skin of the fish
var _eye := Vector3.INF
var _aside := 0.0                # how far the rod went out of the way


func _ready() -> void:
	seed(77)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
		elif arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--kinds="):
			only = arg.trim_prefix("--kinds=").split(",")
		elif arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	if part == "tune":
		_tune()
		finish()
		return
	if part == "measure":
		_measure()
		finish()
		return
	await start()
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _alone()
	finish()


func _alone() -> void:
	Net.play_solo()
	await wait(0.25)
	_quiet()
	for each: String in ["kinds", "friends", "hints", "wrong", "clock", "old", "hat", "kept", "said", "asks", "post", "edge", "row", "slide", "boat"]:
		if part.is_empty() or part == each:
			print("NOTE  part " + each)
			await call("_p_" + each)


## Nothing in the bay but us and what we put there.
func _quiet() -> void:
	world.lurker.mode = Lurker.Mode.LEAVE
	world.lurker._timer = 9999.0
	world.neighbours.process_mode = Node.PROCESS_MODE_DISABLED
	world.bay.set_physics_process(false)
	for rule: Array in [["hunger", 0.0], ["thirst", 0.0], ["scary", false]]:
		Net.set_rule(rule[0], rule[1])
	Save.line_level = 4
	Save.gear.box = 3
	Settings.now.fishing = 1
	Settings.now.tips = true
	_fine_day(0.30)
	world.shoal.caught.connect(func(kind: int, kilos: float) -> void: _caught.append([kind, kilos]))
	world.together.noted.connect(func(line: String) -> void: _said.append(line))


func _fine_day(at: float) -> void:
	for day in range(int(Seasons.LENGTH), 900):
		var now := Clock.DAY * (day + at)
		if Weather.intensity(now) <= 0.0 and Weather.intensity(now + 300.0) <= 0.0:
			Clock.now = now
			return


## A bite of this kind on a hook we cast ourselves.
func _on_the_line(kind: String, weight := 0.0) -> Shoal.Fish:
	var plan: Array = PLANS[kind]
	world.shoal.clear()
	world.shoal.landings.clear()
	me().angler.cancel()
	me().angler.drag = FishFight.START_DRAG
	me().teleport(PIER)
	me().hold("rod")
	me().yaw = 0.55
	me().pitch = -0.1
	await wait(0.3)
	if not await cast_to(plan[2], plan[1]):
		return null
	await until(func() -> bool: return -me().hook.y > minf(plan[1] - 0.3, me().bobber.y - world.ground_at(me().bobber) - 0.8), 12.0)
	var h := world.shoal
	var f := Shoal.Fish.new()
	f.id = h._next_id + 11
	h._next_id += 12
	f.species = FishDB.ids().find(kind)
	f.weight = weight if weight > 0.0 else plan[0]
	f.pos = me().hook
	f.mode = Shoal.Mode.BITE
	f.timer = Shoal.BITE_GRACE
	f.peer = me().id
	h.fish[f.id] = f
	h._spawn.rpc(f.id, f.species, f.weight, f.pos)
	h._bite.rpc_id(me().id, f.id, f.species, f.weight)
	await wait(0.3)
	await tap("reel")
	_saw.clear()
	return f


func _watch() -> void:
	var a := me().angler
	var t := a.fight.trick if a.fight != null else null
	if t != null and (_saw.is_empty() or _saw[-1] != t.stage):
		_saw.append(t.stage)
	_aside = maxf(_aside, me()._rod_aside)
	var glass: HookView = main.hud.hook_glass.view
	var v: FishView = world.shoal.views.get(a.fish)
	# Only when it has just moved: it's a picture every few frames, and nobody sees what's in between.
	if a.fight != null and a.fight.elapsed > 1.0 and glass != null and v != null and is_instance_valid(v) and glass.cam.global_position != _eye:
		var eye := glass.cam.global_position
		_eye = eye
		if v.trick != null and v.trick._full > 0.4:
			_nearest = minf(_nearest, eye.distance_to(v.position) - v.trick.glass_round() + 0.45)
		else:
			var box := v.mesh.get_aabb()
			var to := v.global_transform
			var off := eye.distance_to(to * (to.affine_inverse() * eye).clamp(box.position, box.end))
			if off < 0.15:
				print("NOTE  near, %.1f s, %.2f m, eye %v in it, level %.2f, trick %s, fish %v" % [a.fight.elapsed, off, to.affine_inverse() * eye, eye.y, t.stage, v.position])
			_nearest = minf(_nearest, off)


## Fights it the way a person would who has read the line of help.
func _fight_it(most := 150.0) -> bool:
	var before := _caught.size()
	get_tree().physics_frame.connect(_watch)
	await play_fish(func() -> bool: return _caught.size() == before, true, most)
	get_tree().physics_frame.disconnect(_watch)
	await until(func() -> bool: return _caught.size() > before, 0.6)
	return _caught.size() > before


# ------------------------------------------------------------------ the thirteen

func _p_kinds() -> void:
	for kind in KINDS:
		if not only.is_empty() and kind not in only:
			continue
		Save.bag.clear()
		var f := await _on_the_line(kind)
		if f == null or me().angler.fight == null:
			check(false, "%s gets on the line" % kind)
			continue
		var landed := await _fight_it()
		# The sprats just stay on, they have no moment when it is over.
		var all: bool = _saw.has(FishTrick.Stage.TELL) and _saw.has(FishTrick.Stage.ON) and (_saw.has(FishTrick.Stage.GOOD) or kind == "sprat")
		check(landed and all and not _saw.has(FishTrick.Stage.BAD), "%s: seen coming, does its trick, is answered and landed %s" % [kind, _saw])
		check(world.shoal.tricks.get_children().all(func(n: Node) -> bool: return n is not TrickView or n.stage == 0 or n.is_queued_for_deletion()), "%s leaves nothing of its trick behind" % kind)
	Settings.now.fishing = 0
	for kind: String in ["butterbelly", "twain", "echo"] if only.is_empty() else []:
		Save.bag.clear()
		var f := await _on_the_line(kind)
		var before := _caught.size()
		press("reel")
		await until(func() -> bool: return me().angler.state != Angler.State.FIGHT, 150.0)
		press("reel", false)
		check(f != null and _caught.size() == before + 1, "Relaxed: %s comes in with nothing but the reel" % kind)
	Settings.now.fishing = 1


## The sprat's friends come along, as many as there's room for.
func _p_friends() -> void:
	for room: int in [9, 2]:
		Save.bag.clear()
		await _on_the_line("sprat")
		while Save.fish_room() > room:
			Save.add_fish(1, 1.5)
		var had := Save.bag.size()
		world.cafe.caught.caught.clear()
		var most := [0]
		var count := func() -> void:
			for f: Shoal.Fish in world.shoal.fish.values():
				most[0] = maxi(most[0], f.friends.size())
		get_tree().physics_frame.connect(count)
		var landed := await _fight_it()
		get_tree().physics_frame.disconnect(count)
		await wait(0.2)
		var came := Save.bag.size() - had
		check(landed and most[0] > 0 and came == mini(1 + most[0], room), "%d sprats hung on, room for %d, %d in the box" % [most[0], room, came])
		if came < room:
			check(world.cafe.caught.caught.get("sprat", []).size() == came, "and the kitchen counts every one as fresh")
		check(not world.shoal.fish.values().any(func(f: Shoal.Fish) -> bool: return f.mode == Shoal.Mode.ALONG), "none of them is left hanging in the water")
	Save.bag.clear()


## One short line, in the first three fights with each kind.
func _p_hints() -> void:
	Save.tally.erase("trick_lampion")
	var told := []
	for n in 4:
		await _on_the_line("lampion")
		var words := [""]
		var listen := func() -> void:
			var now := me().angler.trick_words()
			if now:
				words[0] = now
		get_tree().physics_frame.connect(listen)
		await _fight_it()
		get_tree().physics_frame.disconnect(listen)
		told.append(words[0] != "")
	check(told == [true, true, true, false], "a kind's line of help comes three times and never again")
	Settings.now.tips = false
	Save.tally.erase("trick_lampion")
	await _on_the_line("lampion")
	await until(func() -> bool: return me().angler.fight == null or me().angler.fight.trick.stage == FishTrick.Stage.ON, 9.0)
	check(me().angler.trick_words() == "", "and not at all with the tips switched off")
	Settings.now.tips = true
	me().angler.cancel()


## Done wrong it goes wrong, and the fish is still on the line afterwards.
func _p_wrong() -> void:
	for kind: String in ["butterbelly", "twain", "echo"]:
		await _on_the_line(kind)
		if kind != "echo":
			me().angler.fight._energy *= 4.0      # or it tires before it has been wrong
		_saw.clear()
		get_tree().physics_frame.connect(_watch)
		var t := 0.0
		while me().angler.fight != null and not _saw.has(FishTrick.Stage.BAD) and t < 40.0:
			t += get_physics_process_delta_time()
			var on: bool = me().angler.fight.trick.stage != FishTrick.Stage.OFF
			# Everything the line of help says not to do.
			if kind == "butterbelly":
				press("reel", not on or fposmod(t, 3.0) < 2.7)
			elif kind == "twain":
				press("reel", not on)
				if on:
					me().yaw += 0.05
			else:
				press("reel", fposmod(t, 1.0) < 0.5)
			if not on:
				face(me().hook)
			await get_tree().physics_frame
		press("reel", false)
		get_tree().physics_frame.disconnect(_watch)
		var still := me().angler.state == Angler.State.FIGHT
		await wait(1.6)
		check(_saw.has(FishTrick.Stage.BAD) and still, "%s: answered wrong it goes wrong, and it's still on the line %s" % [kind, _saw])
		me().angler.cancel()


# ------------------------------------------------------------------ the six old ones

func _old_day(id: String) -> void:
	for day in range(int(Seasons.LENGTH), 2000):
		var now: float = Clock.DAY * (day + float(HOURS[id]))
		if Legends.hour(id, now) and Weather.intensity(now) <= 0.0 and Weather.intensity(now + 90.0) <= 0.0:
			Clock.now = now
			return


## Each comes back again and again, and each is somewhere a line can reach.
func _p_clock() -> void:
	var saved := Clock.now
	for id: String in Legends.ORDER:
		var days := 0
		var last := 0
		var longest := 0
		for day in range(1, 113):
			var out := false
			for step in 48:
				out = out or Legends.hour(id, Clock.DAY * (day + step / 48.0))
			if out:
				days += 1
				longest = maxi(longest, day - last)
				last = day
		check(days >= 6 and longest <= 40, "%s is out on %d of 112 days, never more than %d days apart" % [id, days, longest])
		var at := world.shoal.legends.home(id)
		var deep := -world.terrain.height(at.x, at.z)
		check(deep > 2.0 and Vector2(at.x, at.z).length() < SeaMap.EDGE, "%s swims in %.1f m of water at %v" % [id, deep, at.snappedf(0.1)])
	Net.set_rule("rain", 0.0)
	check(Legends.hour("nobody", Clock.DAY * 9.05), "without any weather Nobody comes out early instead")
	Net.set_rule("rain", 1.0)
	Clock.now = saved


func _get_ready(id: String) -> void:
	var old := world.shoal.legends
	me().angler.cancel()
	world.shoal.clear()
	_old_day(id)
	old._told.clear()            # another one's hook may have told us already today
	old._spots[id] = Vector3(-4.6, -1.8 if id != "sunday" else -0.9, -72.0) if id != "mayor" else Vector3(3.4, -1.9, -60.5)
	Save.tools.append_array(["moon_moth", "bread_bead"])
	Save.owned.append("straw_hat")
	Save.give({"marshmallow": 1, "kettle_mint": 1, "slice_honey_cake_2": 1})
	me().teleport(PIER + (Vector3(1.1, 0, 0) if id == "mayor" else Vector3.ZERO))
	me().hold("rod")
	me().yaw = 0.42 if id != "mayor" else -0.9
	me().pitch = -0.12
	await wait(0.8)


func _cast_for(id: String) -> bool:
	await cast_to(0.45 if id != "mayor" else 0.16, 3.0)
	return me().line == Player.Line.OUT


func _p_old() -> void:
	var old := world.shoal.legends
	old.reset()
	for id: String in Legends.ORDER:
		await _get_ready(id)
		Save.bag.clear()
		_said.clear()
		var key := str(Legends.species(id))
		Save.log_book.erase(key)
		check(old.fish_of(id) != null, "%s is there at its hour" % id)
		if id == "thief":
			Save.look_of_me.wear.erase("hat")
			Net.show_look()
		else:
			Save.pick_bait("moon_moth" if id != "nobody" else "")
		for n in 4:
			# Somebody else from the bay may want it first.
			await _cast_for(id)
			await until(func() -> bool: return _said.has(Legends.LIST[id].turned) or me().line != Player.Line.OUT, 16.0)
			if _said.has(Legends.LIST[id].turned):
				break
			me().angler.cancel()
			await wait(0.3)
		check(_said.has(Legends.LIST[id].turned) and me().line == Player.Line.OUT, "%s turns away from the wrong thing and says what it wants" % id)
		me().angler.cancel()
		if id == "thief":
			Save.look_of_me.wear["hat"] = ["straw_hat", 10]
			Net.show_look()
		Save.pick_bait(BAIT[id])
		await wait(0.3)
		await _cast_for(id)
		var food: String = BAIT[id]
		var had := Save.count(food) if Legends.edible().has(food) else 0
		var bit := await until(func() -> bool: return me().line == Player.Line.BITE, 45.0)
		await wait(0.4)
		await tap("reel")
		_saw.clear()
		_nearest = INF
		_aside = 0.0
		get_tree().physics_frame.connect(_watch)
		await play_fish(func() -> bool: return true, true, 150.0)
		get_tree().physics_frame.disconnect(_watch)
		check(_nearest > 0.05, "the glass stays outside of %s, %.2f m at its closest" % [id, _nearest])
		if id in ["mayor", "kettle", "thief"]:
			check(_aside > 0.5, "the rod makes room for %s, %.2f" % [id, _aside])
		await wait(0.5)
		var row: Dictionary = Save.log_book.get(key, {})
		check(bit and int(row.get("count", 0)) == 1, "%s takes %s and is landed %s" % [id, food if food else "a hat", _saw])
		if had > 0:
			check(Save.count(food) == had - 1, "%s has eaten the bait" % id)
		check(Save.bag.is_empty() and old.fish_of(id) == null and not old.about(id), "%s isn't in the box, it has gone home" % id)
		var thing: String = Legends.CLOTHES.keys().filter(func(c: String) -> bool: return Legends.CLOTHES[c].trophy == "old_" + id)[0]
		check(Save.can_wear(thing), "%s leaves %s behind" % [id, Legends.CLOTHES[thing].name])
		await wait(Legends.SNAP + 1.0)
		check(PictureBox.unpack(Save.pictures[0] if not Save.pictures.is_empty() else "").get("old", 0) == Legends.index(id) + 1, "%s is in a picture" % id)
		# Three days later, and it knows who it was.
		var day := Clock.day()
		Clock.now += Clock.DAY * (Legends.AWAY - 1)
		check(not old.about(id), "%s stays away the first days" % id)
		_said.clear()
		await _again(id, day)
		check(await until(func() -> bool: return _said.has(Legends.LIST[id].back), 6.0), "%s comes back and knows us" % id)
		me().angler.cancel()
	Save.pick_bait("")


func _again(id: String, since: int) -> void:
	for day in range(since + Legends.AWAY, since + 400):
		var now: float = Clock.DAY * (day + float(HOURS[id]))
		if Legends.hour(id, now):
			Clock.now = now
			break
	await wait(1.2)


## The hat: taken, not wearable meanwhile, and back the next morning if we don't get it.
func _p_hat() -> void:
	var old := world.shoal.legends
	old.reset()
	await _get_ready("thief")
	Save.legends.hat = []
	Save.owned.append("straw_hat")
	Save.look_of_me.wear["hat"] = ["straw_hat", 10]
	Net.show_look()
	_said.clear()
	await _cast_for("thief")
	var gone := await until(func() -> bool: return not Save.look_of_me.wear.has("hat"), 14.0)
	check(gone and not Save.can_wear("straw_hat") and _said.any(func(s: String) -> bool: return s.begins_with("It took your straw hat")), "the thief takes the hat we wear, and it can't be put on meanwhile")
	var kept := old.save_state()
	old.load_state(JSON.parse_string(JSON.stringify(kept)))
	check(old._hats.size() == 1 or old._hats.is_empty() and kept.hats.size() == 1, "the world remembers whose hat it has")
	me().angler.cancel()
	Clock.now += Clock.DAY
	check(await until(func() -> bool: return Save.look_of_me.wear.get("hat", []) == ["straw_hat", 10], 3.0) and Save.legends.hat.is_empty(), "the next morning it's on our head again")


## In and out of a save, and nonsense in one does no harm.
func _p_kept() -> void:
	var old := world.shoal.legends
	old.reset()
	old._of("mayor").who["me"] = 2
	old._of("mayor").back = Clock.day() + 2
	old._of("mayor").times = 2
	var data: Dictionary = bytes_to_var(var_to_bytes(old.save_state()))
	old.reset()
	old.load_state(data)
	check(old._of("mayor").who.get("me", 0) == 2 and not old.about("mayor"), "the world keeps who has met whom")
	for junk: Variant in [null, 4, [], {"old": 3, "hats": 1}, {"old": {"mayor": 7, "nobody": {"who": {3: 4}, "times": 1}}, "hats": {"a": ["no_hat", 1, 2], "b": [1]}}]:
		old.load_state(junk)
	check(old._hats.is_empty() and old._of("mayor").times == 0, "and doesn't mind rubbish")
	check(Legends.tidy({"hat": ["straw_hat", 3.0, 4.0]}) == {"hat": ["straw_hat", 3, 4]} and Legends.tidy("x") == {"hat": []} and Legends.tidy({"hat": [1, 2]}) == {"hat": []}, "nor does a player's own save")


## An islander brings it up once a day, until we've had that fish.
func _p_said() -> void:
	var old := world.shoal.legends
	old.reset()
	var seen := {}
	var first := old.rumour(1, 4, seen)
	var again := old.rumour(1, 4, seen)
	Clock.now += Clock.DAY
	var next := old.rumour(1, 4, seen)
	check(first == Legends.SAID[4][0][1] and again == "" and next == Legends.SAID[4][1][1], "Tuck mentions the sprat once a day, a new line each time")
	old._of("mother").who[Legends._token(1)] = 1
	Clock.now += Clock.DAY
	check(old.rumour(1, 4, seen) == "", "and has nothing to add once we've met her")
	old.reset()
	var ok := true
	for isle: int in Legends.SAID:
		for row: Array in Legends.SAID[isle]:
			ok = ok and row[0] in Legends.ORDER and row[1].length() < 130 and not row[1].contains("!") and not row[1].contains("\u2014")
	check(ok and Legends.ORDER.all(func(id: String) -> bool: return Legends.SAID.values().any(func(rows: Array) -> bool: return rows.any(func(row: Array) -> bool: return row[0] == id))), "somebody has something to say about each of the six")


## What the host is asked for and doesn't do.
func _p_asks() -> void:
	var post := world.shoal.tricks
	var f := await _on_the_line("butterbelly")
	var was: Array = f.trick.duplicate()
	post._request(f.id, 99, 0.0, Vector3.ZERO)
	post._request(f.id, 2, INF, Vector3.ZERO)
	post._request(f.id, 2, 0.5, Vector3(900, 0, 0))
	post._request(f.id + 5000, 2, 0.5, Vector3.ZERO)
	check(f.trick == was, "a stage, a number or a place that can't be is not passed on")
	me().angler.cancel()
	await wait(0.3)
	post._request(f.id, 2, 0.5, Vector3.ZERO)
	check(f.trick[0] == 0, "nor is anything about a fish that isn't on our line")
	var heavy := world.together.heavy
	heavy._tie(0, me().global_position, 1.0, 0)
	check(heavy.tied.is_empty(), "no post without a fish on the line")


# ------------------------------------------------------------------ several paws, and a post

## With our own feet: forward held down, looking along the circle.
func _round_the_post() -> bool:
	var post := Vector3(Scenery.PIER_HALF - 0.1, 0, -59.5)
	var heavy := world.together.heavy
	me().teleport(Vector3(1.15, PIER.y, -60.6))
	await wait(0.2)
	press("forward")
	await until(func() -> bool:
		var off := me().global_position - post
		off.y = 0
		var along := off.normalized().cross(Vector3.UP) * -1.0
		var way := (along + off.normalized() * (0.95 - off.length()) * 2.0).normalized()
		me().yaw = atan2(-way.x, -way.z)
		return heavy.tied.has(me().id) or me().global_position.x > 1.35 and me().global_position.z > -59.0, 6.0)
	press("forward", false)
	if not heavy.tied.has(me().id):
		print("NOTE  fight %s, at %v, been round %s, wait %.1f, kilos %.1f" % [me().angler.fight != null, me().global_position, heavy._swept, heavy._wait, me().angler.weight])
	return heavy.tied.has(me().id)


func _p_post() -> void:
	Save.tally.erase("trick_post")
	var f := await _on_the_line("moonjaw", 40.0)
	var a := me().angler
	a.fight.trick.turns = 0            # one thing at a time
	a.fight._energy *= 3.0
	var heavy := world.together.heavy
	me().teleport(Vector3(1.15, PIER.y, -60.6))
	await wait(0.3)
	var said := a.trick_words()
	var round_ := await _round_the_post()
	check(round_ and heavy.tied.has(1) and a.fight != null and a.fight.post.is_finite(), "walking round a post of the pier puts the line round it")
	check(said == "Walk round the post, line and all", "and a line of help says how")
	if a.fight == null or not heavy.tied.has(1):
		a.cancel()
		return
	var at := heavy.post_of(1)
	await wait(0.4)
	var far := Vector2(f.pos.x - at.x, f.pos.z - at.z).length()
	var out := Vector2(me().hook.x - at.x, me().hook.z - at.z).length()
	var breath := a.fight.stamina
	await wait(3.0)
	var now := Vector2(me().hook.x - at.x, me().hook.z - at.z).length()
	check(absf(now - out) < 0.6 and a.fight.tension < 0.45 and a.fight.stamina < breath and far > 0.0, "the post holds it at %.1f m while we breathe, bar at %.2f" % [now, a.fight.tension])
	check(world.together.heavy.way(me(), me().rod_tip(), me().hook).size() > 20, "the line is drawn round it")
	check(await until(func() -> bool: return not heavy.tied.has(1), 9.0) and a.state == Angler.State.FIGHT, "after a while it slips off, and the fish is still on")
	a.cancel()
	await _on_the_line("sprat")
	me().teleport(Vector3(1.0, PIER.y, -59.4))
	await wait(0.4)
	check(a.trick_words() != "Walk round the post, line and all" and heavy._swept.is_empty(), "nobody needs a post for a sprat")
	a.cancel()


## The line goes over the edge of the planks, not through them.
func _p_edge() -> void:
	var tip := Vector3(0.6, 3.0, -58.0)
	var top := Scenery.DECK + 0.02
	check(not Player.pier_edge(tip, Vector3(9.0, -1.0, -58.0)).is_finite() and not Player.pier_edge(tip, Vector3(0.6, -1.0, -75.0)).is_finite(), "a fish further off has a straight line")
	var side := Player.pier_edge(tip, Vector3(2.2, -2.0, -57.0))
	var below := Player.pier_edge(tip, Vector3(-0.4, -2.0, -57.0))
	var end := Player.pier_edge(Vector3(0.2, 3.0, -61.0), Vector3(0.3, -4.0, -62.2))
	check(is_equal_approx(side.x, Scenery.PIER_HALF + 0.09) and is_equal_approx(side.y, top), "beside the pier it bends over the side")
	check(is_equal_approx(below.x, -Scenery.PIER_HALF - 0.09), "below the pier it comes out on that side")
	check(is_equal_approx(end.z, Scenery.PIER_END - 0.1), "and at the end over the end")
	# No jump when the fish swims from the one into the other.
	var most := 0.0
	var was := Vector3.INF
	for i in 400:
		var fish := Vector3(9.0 - i * 0.02, -2.0, -57.0)
		var at := Player.pier_edge(tip, fish)
		if at.is_finite() and not was.is_finite():
			most = maxf(most, Geometry3D.get_closest_point_to_segment(at, tip, fish).distance_to(at))
		was = at
	check(most < 0.05, "and it bends little by little, %.3f m" % most)


## Two friends hold on. Nobody plays them, so they stand where their own computers would put them.
func _p_row() -> void:
	for id: int in [2, 3]:
		var look := Wardrobe.of_animal(["fox", "rabbit"][id - 2])
		Net.roster[id] = {"name": ["Hazel", "Moss"][id - 2], "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
		Net.people[id] = {"token": str(id).sha256_text()}
	Net.roster_changed.emit()
	await _on_the_line("moonjaw", 50.0)
	me().teleport(PIER + Vector3(0, 0, 2.2))
	var a := me().angler
	var heavy := world.together.heavy
	var land := world.together.landing
	var friends: Array[Player] = [world.players[2], world.players[3]]
	for p in friends:
		p.held = "rod"
		p.global_position = me().global_position + Vector3(0, 0, 1.0 + 0.9 * friends.find(p))
		p.net_position = p.global_position
	await wait(0.6)
	# A rod nobody fishes with stands beside its owner, not in front of a face.
	var clear := INF
	for p in friends:
		var foot := p._rod.global_position
		var tip := p.rod_tip()
		var face_ := p.global_position + Vector3.UP * 0.95 + Basis(Vector3.UP, p.yaw) * Vector3.FORWARD * 0.35
		clear = minf(clear, Geometry3D.get_closest_point_to_segment(face_, foot, tip).distance_to(face_))
	check(clear > 0.22, "a rod that isn't fishing stays %.2f m off the face behind it" % clear)
	a.fight.trick.turns = 0
	a.fight._energy *= 9.0
	var least := INF
	var most := 0.0
	var paws := 0.0
	var off := 0
	var fast := 0.0
	var t := 0.0
	while t < 12.0 and a.fight != null:
		var dt := get_physics_process_delta_time()
		t += dt
		a.fight._hurt = 0.0
		face(me().hook)
		press("reel", me().tension < 0.80)
		for p in friends:
			land._held[p.id] = [1, land._clock + 0.5]
			var at := heavy._place(p, me())
			if at.is_finite():
				var was := p.global_position
				p.global_position = p.global_position.move_toward(at, 3.2 * dt)
				p.net_position = p.global_position
				fast = maxf(fast, was.distance_to(at) if t > 3.0 else 0.0)
			elif t > 1.0:
				off += 1
		await get_tree().process_frame
		if t > 3.0 and heavy.row_of(3) == 1:
			for i in 2:
				var front: Player = me() if i == 0 else friends[0]
				var apart := Vector2(friends[i].global_position.x - front.global_position.x, friends[i].global_position.z - front.global_position.z).length()
				least = minf(least, apart)
				most = maxf(most, apart)
				var c := HeavyPull._body_of(friends[i])
				for side in 2:
					paws = maxf(paws, (c._body.global_transform * (c._arms[side].transform * (c.fig.hands[side] * 1.06))).distance_to(HeavyPull.waist(front, side, c)))
		await get_tree().physics_frame
	press("reel", false)
	check(least > 0.98 and most < 1.75, "they stand a body apart, %.2f to %.2f m" % [least, most])
	check(paws < 0.30, "with their paws on the waist in front, %.2f m off at most" % paws)
	check(off == 0 and fast < 1.2, "there's always a place for them on the planks, and it never jumps, %.2f m" % fast)
	heavy.over(1, [2, 3])
	await wait(0.6)
	check([1, 2, 3].all(func(id: int) -> bool: return heavy._sat(id) > 0.5), "at the end all three sit down")
	await wait(2.2)
	check([1, 2, 3].all(func(id: int) -> bool: return heavy._sat(id) == 0.0), "and get up again")
	a.cancel()
	for id: int in [2, 3]:
		Net.roster.erase(id)
		Net.people.erase(id)
	Net.roster_changed.emit()
	await wait(0.3)


## Pulled along the planks, and never off them.
func _p_slide() -> void:
	await _on_the_line("moonjaw", 58.0)
	var a := me().angler
	a.fight.trick.turns = 0
	a.fight._energy *= 9.0
	a.fight.help = 2
	var from := me().global_position
	var t := 0.0
	var most := 0.0
	while t < 16.0 and a.fight != null:
		t += get_physics_process_delta_time()
		face(me().hook)
		press("reel", me().tension < 0.86)
		most = maxf(most, me().global_position.distance_to(from))
		a.fight._hurt = 0.0
		await get_tree().physics_frame
	press("reel", false)
	check(most > 0.4, "a heavy one pulls us %.1f m along the planks" % most)
	check(a.state == Angler.State.FIGHT and me().is_on_floor() and me().global_position.y > Scenery.DECK - 0.1, "and never off them")
	var z := me().global_position
	a.fight.heave(2)
	world.together.heavy.heaved()
	await wait(0.3)
	var back := me().global_position - z
	check(back.dot(world.together.heavy._backwards(me())) > 0.1, "a heave takes a step back")
	a.cancel()


## The same from a boat: they come beside it, over it and round it, and the Acorn has a post of its own.
func _p_boat() -> void:
	var yard := world.shipyard
	var at := Vector3(16, 0, -84)
	var boat := yard._new_ship(771, Vector3(at.x, Ocean.height(at.x, at.z), at.z), 0.0, Ship.ACORN)
	boat.look_finished()
	yard._publish(boat)
	me().teleport(boat.global_position + Vector3(-1.6, -0.4, 0.2))
	await wait(0.4)
	yard.order(boat.id, "board")
	check(await until(func() -> bool: return me().boat() == boat, 4.0), "we sit in an Acorn out at sea")
	await wait(0.5)
	for kind: String in ["butterbelly", "moonjaw", "lampion", "grumpfish"]:
		Save.bag.clear()
		var plan: Array = PLANS[kind]
		me().angler.cancel()
		me().hold("rod")
		me().yaw = 0.9
		me().pitch = -0.1
		await wait(0.3)
		await cast_to(plan[2], plan[1])
		await until(func() -> bool: return -me().hook.y > plan[1] - 0.4, 10.0)
		_bite_on(me(), kind, plan[0])
		await wait(0.3)
		await tap("reel")
		_saw.clear()
		var landed := await _fight_it(120.0)
		check(landed and _saw.has(FishTrick.Stage.GOOD) and me().boat() == boat, "%s does its trick round the boat and is landed %s" % [kind, _saw])
	# On our feet, past the twig that holds the sail.
	me().angler.cancel()
	await tap("up")
	await wait(0.4)
	check(me().deck.up, "and stand up in it")
	me().hold("rod")
	me().yaw = 0.9
	await wait(0.3)
	await cast_to(0.9, 9.0)
	_bite_on(me(), "moonjaw", 40.0)
	await wait(0.3)
	await tap("reel")
	if me().angler.fight != null:
		me().angler.fight.trick.turns = 0
		me().angler.fight._energy *= 4.0
	var heavy := world.together.heavy
	var foot := AcornModel._inside(-0.80 / AcornModel.LONG, 0.48, 1.0).x
	for i in 90:
		me().deck.at = Vector3(foot - 0.28, me().deck.at.y, lerpf(-1.75, 0.35, i / 89.0))
		await get_tree().physics_frame
		if heavy.tied.has(1):
			break
	check(heavy.tied.has(1) and heavy.tied[1][0] == boat.id, "past the twig of the sail and the line is round it")
	if heavy.tied.has(1):
		var was := heavy.post_of(1)
		boat.global_position += Vector3(2, 0, 0)
		check(heavy.post_of(1).distance_to(was) > 1.0, "and it moves with the boat")
	me().angler.cancel()


# ------------------------------------------------------------------ two players

## Both run on this machine, so they wait for each other with empty files.
func _done_with(what: String) -> void:
	FileAccess.open(_sync.path_join(what), FileAccess.WRITE).close()


func _heard(what: String, seconds := 60.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)


func _host() -> void:
	check(Net.host({"port": coop_port(24790)}) == "", "host started")
	_quiet()
	Save.player_name = "Hazel"
	me().teleport(PIER)
	if not await until(func() -> bool: return world.players.size() == 2, 30.0):
		check(false, "the guest joins")
		return
	var guest: int = world.players.keys().filter(func(id: int) -> bool: return id != 1)[0]
	var g: Player = world.players[guest]
	if part != "late":
		await _host_first(g)
	await _host_late(g)


func _host_first(g: Player) -> void:
	var guest := g.id
	# The guest has a Butterbelly on, and we stand beside.
	await _heard("cast")
	_bite_on(g, "butterbelly", 1.7)
	var seen := await _watch_other(g)
	check(seen[0].has(FishTrick.Stage.ON) and seen[0].has(FishTrick.Stage.GOOD), "the host sees a guest's fish do its trick %s" % [seen[0]])
	check(seen[1] > 0.5, "up in the air, %.1f m over the water" % seen[1])
	await _heard("landed")
	# Now the other way round, with five of them on the line.
	world.shoal.clear()
	await _on_the_line("sprat")
	_done_with("sprat")
	var friends := [0]
	var count := func() -> void:
		for f: Shoal.Fish in world.shoal.fish.values():
			friends[0] = maxi(friends[0], f.friends.size())
	get_tree().physics_frame.connect(count)
	check(await _fight_it(60.0), "the host lands its sprats")
	get_tree().physics_frame.disconnect(count)
	_done_with("sprats %d" % friends[0])
	await _heard("saw sprats")
	# A heavy one, and somebody to hold on.
	await _on_the_line("moonjaw", 40.0)
	me().angler.fight.trick.turns = 0
	me().angler.fight._energy *= 0.6
	_done_with("heavy")
	var landing := world.together.landing
	var before := _caught.size()
	var held := [false, 0.0, false]
	var look := func() -> void:
		if landing.helpers.get(1, []) == [guest]:
			held[0] = true
			var behind := world.together.heavy._backwards(me())
			var off := g.global_position - me().global_position
			held[1] = maxf(held[1], off.dot(behind))
			held[2] = held[2] or landing.tug(guest) > 0.2
	get_tree().physics_frame.connect(look)
	await play_fish(func() -> bool: return _caught.size() == before, true, 100.0)
	get_tree().physics_frame.disconnect(look)
	check(held[0] and held[1] > 0.5, "the guest holds on and stands %.1f m behind us" % held[1])
	check(held[2], "and heaves")
	check(_caught.size() > before and await until(func() -> bool: return world.together.heavy._fell.has(guest), 2.0), "when it's landed they fall over")
	_done_with("heavy over")


func _host_late(g: Player) -> void:
	var guest := g.id
	# The guest's line round a post.
	await _heard("post cast")
	_bite_on(g, "moonjaw", 40.0)
	check(await until(func() -> bool: return world.together.heavy.tied.has(guest), 40.0), "the host sees the guest's line go round the post")
	check(world.together.heavy.way(g, g.rod_tip(), g.hook).size() > 20, "and draws it that way")
	check(await until(func() -> bool: return not world.together.heavy.tied.has(guest), 20.0), "until it slips off")
	await _heard("post over")
	# An old one, on the guest's cake.
	var old := world.shoal.legends
	world.shoal.clear()
	old.reset()
	_old_day("mayor")
	old._spots["mayor"] = Vector3(3.4, -1.9, -60.5)
	me().teleport(PIER + Vector3(-0.8, 0, 1.2))
	world.together.told.connect(func(line: String) -> void: _said.append(line))
	_done_with("mayor")
	await until(func() -> bool: return g.line != Player.Line.FIGHT, 10.0)      # the last one may still be on its way out
	var seen := await _watch_other(g, 100.0)
	check(seen[0].has(FishTrick.Stage.GOOD) and await _heard("mayor landed"), "the host sees the Mayor on the guest's line %s" % [seen[0]])
	await wait(Legends.SNAP + 1.2)
	check(PictureBox.unpack(Save.pictures[0] if not Save.pictures.is_empty() else "").get("who", []).size() == 2, "both of us are in the picture")
	check(_said.any(func(line: String) -> bool: return line.contains("landed the Mayor")), "and everybody hears who it was")
	check(int(old._of("mayor").who.get(Legends._token(guest), 0)) == 1 and not Save.log_book.has(str(Legends.species("mayor"))), "it knows the guest now, not us")
	_done_with("end")
	await wait(1.0)


func _bite_on(p: Player, kind: String, weight: float) -> void:
	var h := world.shoal
	var f := Shoal.Fish.new()
	f.id = h._next_id + 11
	h._next_id += 12
	f.species = FishDB.ids().find(kind)
	f.weight = weight
	f.pos = p.hook
	f.mode = Shoal.Mode.BITE
	f.timer = Shoal.BITE_GRACE
	f.peer = p.id
	h.fish[f.id] = f
	h._spawn.rpc(f.id, f.species, weight, f.pos)
	h._bite.rpc_id(p.id, f.id, f.species, weight)


## What somebody else's fish does while they fight it: its stages, and how high it was drawn.
func _watch_other(p: Player, most := 60.0) -> Array:
	var stages: Array = []
	var high := -9.0
	if not await until(func() -> bool: return p.line == Player.Line.FIGHT, most):
		return [stages, high]
	var left := most
	while p.line == Player.Line.FIGHT and left > 0.0:
		left -= get_physics_process_delta_time()
		for n: Node in world.shoal.tricks.get_children():
			if n is TrickView and n.angler == p and is_instance_valid(n.v):
				if stages.is_empty() or stages[-1] != n.stage:
					stages.append(n.stage)
				high = maxf(high, n.v.position.y)
		await get_tree().physics_frame
	return [stages, high]


func _guest() -> void:
	await wait(1.0)
	Save.player_name = "Moss"
	Net.ended.connect(func(why: String) -> void: print("NOTE  the guest is out: ", why))
	check(Net.join("127.0.0.1:%d" % coop_port(24790)) == "", "the guest connects")
	if not await until(func() -> bool: return Net.active and world.players.size() == 2, 20.0):
		check(false, "the guest enters the bay")
		return
	_quiet()
	if part != "late":
		await _guest_first()
	await _guest_late()


func _guest_first() -> void:
	var host: Player = world.players[1]
	await _hook_out("cast", 5.0, 0.62)
	check(await _bitten() and await _fight_it(60.0), "the guest lands a Butterbelly the host put on")
	_done_with("landed")
	await _heard("sprat")
	var seen := [0, 0]
	var count := func() -> void:
		for n: Node in world.shoal.tricks.get_children():
			if n is TrickView and n.kind == "sprat" and is_instance_valid(n.v):
				seen[0] = maxi(seen[0], n._friends.size())
			if n is TrickLooks.Row:
				seen[1] = 1
	get_tree().physics_frame.connect(count)
	await until(func() -> bool: return host.line == Player.Line.FIGHT, 10.0)
	await until(func() -> bool: return host.line != Player.Line.FIGHT, 60.0)
	await wait(0.6)
	get_tree().physics_frame.disconnect(count)
	check(seen[0] > 0 and FileAccess.file_exists(_sync.path_join("sprats %d" % seen[0])), "the guest sees all %d friends on the host's line" % seen[0])
	_done_with("saw sprats")
	await _heard("heavy")
	me().teleport(PIER + Vector3(0.9, 0, 0.9))
	await wait(0.2)
	face(host.eye())
	press("interact")
	var on := await until(func() -> bool:
		if world.together.landing.mine == 0:
			face(host.eye())
		return world.together.landing.mine == 1, 6.0)
	check(on, "E holds on to the host")
	var beat := 0.0
	while host.line == Player.Line.FIGHT and beat < 100.0:
		beat += get_physics_process_delta_time()
		press("reel", fposmod(beat, 1.2) < 0.15)
		await get_tree().physics_frame
	press("reel", false)
	press("interact", false)
	check(await until(func() -> bool: return world.together.heavy._fell.has(me().id), 2.0), "and we fall over when it's done")
	await _heard("heavy over")


func _guest_late() -> void:
	Save.tally.erase("trick_post")
	await _hook_out("post cast", 9.0, 0.9)
	check(await _bitten(), "a heavy one for the guest")
	if me().angler.fight != null:
		me().angler.fight.trick.turns = 0
		me().angler.fight._energy *= 4.0
	check(await _round_the_post(), "the guest walks round the post")
	await until(func() -> bool: return not world.together.heavy.tied.has(me().id), 15.0)
	await wait(0.4)
	me().angler.cancel()
	_done_with("post over")
	await _heard("mayor")
	Save.give({"slice_honey_cake_2": 1})
	Save.pick_bait("slice_honey_cake_2")
	me().teleport(PIER + Vector3(1.1, 0, 0))
	me().hold("rod")
	me().yaw = -0.9
	me().pitch = -0.12
	await wait(1.0)
	await cast_to(0.16, 3.0)
	var bit := await _bitten(45.0)
	await play_fish(func() -> bool: return true, true, 110.0)
	await wait(0.5)
	check(bit and int(Save.log_book.get(str(Legends.species("mayor")), {}).get("count", 0)) == 1 and Save.count("slice_honey_cake_2") == 0, "the guest lands the Mayor on a slice of cake")
	check(Save.can_wear("mayor_chain") and Save.bag.all(func(row: Dictionary) -> bool: return int(row.species) != Legends.species("mayor")), "and has a chain from him, not a fish in the box")
	_done_with("mayor landed")
	await _heard("end", 20.0)


## A cast of our own, and word to the host that the hook is in the water.
func _hook_out(tell: String, deep: float, hard: float) -> void:
	me().angler.cancel()
	me().angler.drag = FishFight.START_DRAG
	me().teleport(PIER + Vector3(0.4, 0, 0))
	me().hold("rod")
	me().yaw = 0.55
	me().pitch = -0.1
	await wait(0.4)
	await cast_to(hard, deep)
	await wait(1.0)
	_done_with(tell)


func _bitten(most := 20.0) -> bool:
	var bit := await until(func() -> bool: return me().line == Player.Line.BITE, most)
	await wait(0.35)
	await tap("reel")
	_saw.clear()
	return bit and await until(func() -> bool: return me().angler.state == Angler.State.FIGHT, 1.0)


# ------------------------------------------------------------------ how long they fight

## One fight through the real simulation, without a world round it. Returns [landed, seconds, trick answered].
func _trial(kind: String, weight: float, id: int, how: int, good: bool) -> Array:
	var depth: float = DEEP.get(kind, 9.0)
	var fight := FishFight.new()
	fight.begin(_number(kind), weight, id, Rods.LIST[Rods.FIRST], how)
	var caved := kind == "blind_loach"
	var at := Vector3(2.0, -depth, -20.0)
	var goal := Vector3(0, -0.28, 0)
	var dt := 1.0 / 20.0
	var saved := Clock.now
	var hands := TrickPlayer.new()
	hands.good = good
	hands.luck = id
	var answered := 0
	var was := 0
	var aim := Vector3.FORWARD
	var still := aim
	var lifted := false
	while fight.elapsed < 165.0 and not fight.snapped:
		Clock.now += dt
		var jump := fight.move == FishFight.Move.JUMP and at.y > -1.2
		var lift := good and (fight.move == FishFight.Move.SULK or fight.move == FishFight.Move.DIVE and fposmod(fight.elapsed, 2.1) < 0.99)
		if how != 0:
			fight.drag = (1 if jump or fight.tension > 0.76 else (3 if fight.power > 1.5 else 4)) if good else (6 if id % 6 == 2 else (5 if id % 4 == 0 else 3))
		aim = fight.direction if not good else (fight.direction * Vector3(-1, 0, -1)).normalized()
		var bottom := -depth - 4.0
		var rock := 1.0 - smoothstep(0.6, 4.4, at.y - bottom)
		var reel := not good or not (jump or lift)
		var does := hands.answer(fight, dt)
		if not does.is_empty():
			reel = does.get("reel", reel) if how != 0 else true
			lift = does.get("lift", lift)
			if does.has("drag") and how != 0:
				fight.drag = does.drag
			if does.has("look"):
				aim = Vector3(at.x - goal.x, 0, at.z - goal.z).normalized().rotated(Vector3.UP, -float(does.look))
			elif does.has("still"):
				aim = still
		still = aim
		at = fight.step(dt, at, goal, aim, bottom, -0.25, rock, reel, lift, lift and not lifted, false, 91.0, not caved)
		lifted = lift
		var flying := fight.trick != null and fight.trick.flies()
		if not flying:
			at.y = clampf(at.y, bottom, 2.2 if fight.move == FishFight.Move.JUMP else -0.25)
		if fight.trick != null and fight.trick.stage != was:
			was = fight.trick.stage
			if was == FishTrick.Stage.GOOD:
				answered += 1
		if fight.move == FishFight.Move.NET or fight.leaves:
			break
	Clock.now = saved
	return [fight.move == FishFight.Move.NET, fight.elapsed, answered]


## How long each fights with this much of its usual breath, to choose BayTricks.BREATH by.
func _tune() -> void:
	for kind: String in KINDS:
		var range_: Vector2 = FishDB.get_species(FishDB.ids().find(kind)).weight
		for much: float in [1.6, 1.3, 1.0, 0.8, 0.6, 0.4]:
			BayTricks.BREATH[kind] = much
			var line := "TUNE  %s %.2f" % [kind, much]
			for how in 3:
				for good: bool in [true, false]:
					var sum := 0.0
					var landed := 0
					for n in FIGHTS:
						var got := _trial(kind, lerpf(range_.x, range_.y, (n * 17 % 31) / 30.0), 91 + n, how, good)
						landed += int(got[0])
						sum += got[1] if got[0] else 0.0
					line += " %.1f/%d" % [sum / maxf(1.0, landed), landed]
			print(line)


## Its number, for a fish of the bay or one of the old ones.
func _number(kind: String) -> int:
	return Legends.species(kind) if kind in Legends.ORDER else FishDB.ids().find(kind)


func _measure() -> void:
	print("NOTE  seconds until it can be scooped, landed of %d, tricks answered  (good player / clumsy player)" % FIGHTS)
	for kind: String in KINDS + Legends.ORDER:
		var line := "NOTE  %-12s" % kind
		for how in 3:
			for good: bool in [true, false]:
				var sum := 0.0
				var landed := 0
				var tricks := 0
				var range_: Vector2 = FishDB.get_species(_number(kind)).weight
				for n in FIGHTS:
					var got := _trial(kind, lerpf(range_.x, range_.y, (n * 17 % 31) / 30.0), 91 + n, how, good)
					tricks += got[2]
					if got[0]:
						landed += 1
						sum += got[1]
				line += "%s%5.1f s %2d (%2d)" % ["  |  " if good else "  / ", sum / maxf(1.0, landed), landed, tricks]
		print(line)
