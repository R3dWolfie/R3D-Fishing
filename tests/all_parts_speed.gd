extends "res://tests/all_parts_pair.gd"
## A world with all of it: a restaurant with eight guests, four players' worth of crabs and lines,
## a home of 90 rooms under water with its lamps, leaves, farm and snails, decks. How long the
## scripts take in a frame, on a host and on a guest, and which ones.

const Fixture := preload("res://tests/cafe_fixture.gd")
const SPEED_PORT := 24661


## Notes the time before everybody else's turn in a frame, and after.
class Tick extends Node:
	var bench: Node
	var last := false

	func _process(_d: float) -> void:
		if last:
			bench.spent.append(Time.get_ticks_usec() - bench.t0)
		else:
			bench.t0 = Time.get_ticks_usec()

	func _physics_process(_d: float) -> void:
		if last:
			bench.ticks.append(Time.get_ticks_usec() - bench.t1)
		else:
			bench.t1 = Time.get_ticks_usec()


var t0 := 0
var t1 := 0
var spent := PackedInt32Array()
var ticks := PackedInt32Array()


func _ready() -> void:
	quiet = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	for last in [false, true]:
		var tick := Tick.new()
		tick.bench = self
		tick.last = last
		tick.process_priority = 100000 if last else -100000
		tick.process_physics_priority = 100000 if last else -100000
		get_tree().root.add_child.call_deferred(tick)
	await start()
	b = world.base
	if role == "guest":
		Save.player_name = "Moss"
		await seen_mark("world", 90.0)
		if await _join(""):
			me().teleport(Vector3(6.0, 1.4, -43.0))
			await wait(8.0)
			await _measure_all("guest")
			mark("measured")
	else:
		Save.player_name = "Hazel"
		Net.host({"port": coop_port(SPEED_PORT), "max_players": 4, "rules": {"free_building": true, "scary": false, "hunger": 0.0, "thirst": 0.0, "rain": 0}})
		await wait(0.5)
		calm()
		Clock.now = Clock.DAY * 4.3
		me().teleport(Vector3(6.0, 1.4, -43.0))
		await _alone()
		_build_all()
		await wait(1.0)
		await _fill_cafe()
		mark("world", {})
		await _measure_all("host")
		if "--coop" in OS.get_cmdline_user_args() or not sync.is_empty():
			await seen_mark("measured", 150.0)
	Net.leave()
	await get_tree().process_frame
	finish()


func coop_port(_p: int) -> int:
	return super(SPEED_PORT)


func _alone() -> void:
	await wait(2.0)
	await _frames("an empty world")


func _build_all() -> void:
	var f: Object = Fixture.new()
	var at: Dictionary = f.hut(true)
	# Four players' worth of crabs on the beach, each with a line to one of eight chests.
	var rocks: Array[Vector3] = []
	for i in world.harvest.kinds.size():
		if world.harvest.kinds[i] in ["boulder", "pebble", "tuft", "palm"] and world.harvest.spots[i].y > 0.4:
			rocks.append(world.harvest.spots[i])
	rocks.sort_custom(func(a: Vector3, c: Vector3) -> bool: return a.length_squared() < c.length_squared())
	for i in 24:
		var spot := rocks[i] + Vector3(1.6, 0, 0.4)
		spot.y = world.terrain.height(spot.x, spot.z)
		var crab: int = f.prop("windup_crab", spot, 0.0, {"wound": 400.0, "out": {"stone": 3}, "line_links": PackedInt32Array([int(f.next) + 1])})
		var beside := spot + Vector3(2.4, 0, 1.0)
		beside.y = world.terrain.height(beside.x, beside.z)
		f.prop("chest", beside, 0.0, {"items": {"stone": 8, "wood": 5}, "line_links": PackedInt32Array([crab])})
	# The home: 9 by 10 pods on the shelf, some with things in them, two domes.
	for x in 9:
		for z in 9:
			var c := C + Vector3i(x - 4, 0, z + 4)
			f.put("pod", c)
			var mid := Pieces.center(c)
			match (x * 9 + z) % 9:
				0: f.prop("jelly_lamp", mid)
				1: f.prop("big_bed", mid)
				2: f.prop("grow_shelf", mid, 0.0, {})
				3: f.prop("sofa", mid)
				4: f.prop("snail_house", mid + Vector3(0.8, 0, 0.8))
				5: f.prop("home_dial" if false else "warm_basket", mid)
				6: f.prop("table", mid)
				7: f.prop("granny_jar", mid, 0.0, {"sparks": 1500.0})
	f.put("big_dome", C)
	f.put("big_dome", C + Vector3i(0, 0, -6))
	f.put("sea_door", C + Vector3i(-1, 0, 0), 2)
	for i in 6:
		f.prop("sun_leaf", sand(-16.0 - (i % 2) * 3.0, i * 4.0))
		f.prop("mussel_rope", sand(17.0 + (i % 2) * 3.0, i * 4.0), 0.0, {"out": {"mussel": 3}})
		f.prop("reef_planter", sand(-22.0, i * 3.0))
		f.prop("home_lantern", sand(-26.0 + i * 3.0, -8.0))
		f.prop("bubble_fish", sand(-26.0 + i * 3.0, -12.0))
	for i in 2:
		f.prop("fish_pen", sand(24.0, i * 6.0), 0.0, {"fish": [{"id": 1, "species": 0, "weight": 0.3}, {"id": 2, "species": 1, "weight": 0.9}, {"id": 3, "species": 1, "weight": 1.2}], "next": 4})
		f.prop("fish_feeder", sand(26.0, 12.0 + i * 4.0), 0.0, {"food": 1.5})
	b.load_state(f.rows)
	ids.sign = at.sign
	b.tidy.fresh()
	print("NOTE  %d pieces, %d lines, %d crabs" % [b.pieces.size(), b.tidy.lines.size(), b.tidy.gatherers.size()])


func _fill_cafe() -> void:
	var rec := Cafe.fresh()
	rec.open = true
	rec.hearts = 400.0
	rec.menu = [{"dish": "grilled_fish", "price": 1, "name": "", "today": false}]
	world.cafe.places[ids.sign] = rec
	world.cafe.tell(ids.sign)
	for i in 120:
		rec.wait = 0.0
		await wait(0.25)
		if world.cafe.visits.size() >= 7:
			break
	print("NOTE  %d guests, %s" % [world.cafe.visits.size(), world.cafe.visits.values().map(func(v: Dictionary) -> String: return v.phase)])


static func middle(list: PackedInt32Array) -> float:
	var s := list.duplicate()
	s.sort()
	return s[s.size() / 2] * 0.001 if s.size() else 0.0


static func mean(list: PackedInt32Array) -> float:
	var n := 0
	for v in list:
		n += v
	return n * 0.001 / maxi(1, list.size())


static func worst(list: PackedInt32Array) -> float:
	var s := list.duplicate()
	s.sort()
	return s[int(s.size() * 0.99)] * 0.001 if s.size() else 0.0


func _frames(what: String, seconds := 4.0) -> Array:
	spent.clear()
	ticks.clear()
	await wait(seconds)
	print("NOTE  %s: a frame %.2f ms (mean %.2f, worst in a hundred %.2f), a physics tick %.2f ms (mean %.2f, worst %.2f)" % [what, middle(spent), mean(spent), worst(spent), middle(ticks), mean(ticks), worst(ticks)])
	return [mean(spent), mean(ticks)]


## Everybody with a _process or _physics_process, held still in turn: what's saved is what they cost.
func _measure_all(who: String) -> void:
	await _frames(who + ", by the restaurant", 6.0)
	me().teleport(Pieces.center(C + Vector3i(0, 0, 6)) + Vector3(0, 0.2, 0))
	await wait(3.0)
	await _frames(who + ", in the home", 6.0)
	var groups := {}
	for n: Node in main.find_children("*", "", true, false) + get_tree().root.get_children():
		var script: Script = n.get_script()
		if script == null or n == self or n is Tick or not (n.is_processing() or n.is_physics_processing()):
			continue
		groups.get_or_add(script.resource_path.get_file(), []).append(n)
	for spot: Array in [["restaurant", Vector3(6.0, 1.4, -43.0)], ["home", Pieces.center(C + Vector3i(0, 0, 6)) + Vector3(0, 0.2, 0)]]:
		me().teleport(spot[1])
		await wait(2.0)
		var rows: Array = []
		for file: String in groups:
			var list: Array = groups[file].filter(func(n: Variant) -> bool: return is_instance_valid(n))
			if file in ["player.gd", "world.gd", "clock.gd", "net.gd"]:
				continue
			# Their own work, timed by calling them once more.
			var f := 0
			var p := 0
			var most := 0
			for again in 20:
				var from := f + p
				for n: Node in list:
					if not is_instance_valid(n):
						continue
					if n.is_processing() and n.has_method("_process"):
						var t := Time.get_ticks_usec()
						n._process(0.1)
						f += Time.get_ticks_usec() - t
					if n.is_physics_processing() and n.has_method("_physics_process"):
						var t := Time.get_ticks_usec()
						n._physics_process(0.1)
						p += Time.get_ticks_usec() - t
				most = maxi(most, f + p - from)
				await get_tree().process_frame
			rows.append([(f + p) / 20000.0, file, list.size(), f / 20000.0, p / 20000.0, most * 0.001])
		rows.sort_custom(func(a: Array, c: Array) -> bool: return a[0] > c[0])
		print("NOTE  %s, %s, what costs most:" % [who, spot[0]])
		for r: Array in rows.slice(0, 12):
			print("NOTE    %-26s x%-3d frame %.3f ms, tick %.3f ms, most at once %.2f ms" % [r[1], r[2], r[3], r[4], r[5]])
		rows.sort_custom(func(a: Array, c: Array) -> bool: return a[5] > c[5])
		print("NOTE    all together %.2f ms" % rows.reduce(func(sum: float, r: Array) -> float: return sum + r[0], 0.0))
		print("NOTE    at once: %s" % ", ".join(PackedStringArray(rows.slice(0, 10).map(func(r: Array) -> String: return "%s %.1f ms" % [r[1], r[5]]))))
