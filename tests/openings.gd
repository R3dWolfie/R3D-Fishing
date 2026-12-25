extends Bot
## tools/test.sh openings: lids, drawers and the poles of basket lines. Do they open in time, shut
## again, stay out of each other's way, and do lines from before still hang?

const SPOT := Vector3(-18.0, 0, 8.0)


func _ready() -> void:
	await start()
	Net.play_solo()
	Net.set_rule("free_building", true)
	for rule: String in ["hunger", "thirst"]:
		Net.set_rule(rule, 0.0)
	await wait(0.2)
	world.lurker.set_physics_process(false)
	me().teleport(_at(0.6, 4.0))
	await _lids()
	await _stays_open()
	await _stays_shut()
	await _put_away()
	_clear_of_poles()
	await _finds_room()
	_old_lines()
	_every_kind()
	Net.leave()
	await get_tree().process_frame
	finish()


func _tidy() -> Tidy:
	return world.base.tidy


func _at(x: float, z: float) -> Vector3:
	return Vector3(SPOT.x + x, world.terrain.height(SPOT.x + x, SPOT.z + z), SPOT.z + z)


func _load(rows: Array) -> void:
	world.base.load_state(rows)
	_tidy().greet(1)
	_tidy().fresh()


func _row(id: int, kind: String, at: Vector3, data := {}, yaw := 0.0) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


func _piece(id: int) -> Base.Piece:
	return world.base.pieces.get(id)


## What a shell brings, as if it got there now. The things themselves aren't in this.
func _lands(from: int, to: int, items := {"tomato": 4}) -> void:
	var shell := Tidy.Shell.new()
	shell.path = PackedInt32Array([from, to])
	shell.brought = items
	shell.born = Clock.now - 1.0
	shell.ends = Clock.now
	_tidy().shells[9000] = shell
	_tidy().view.landed(9000)
	_tidy().shells.erase(9000)


func _whole(id: int) -> bool:
	return _piece(id).node.get_children().any(func(n: Node) -> bool: return n is MeshInstance3D and n.mesh == Pieces.plain(_piece(id).kind))


func _turn(id: int) -> float:
	return _tidy().view.openings.lids[id].turn if _tidy().view.openings.lids.has(id) else 0.0


func _lids() -> void:
	for kind: String in ["chest", "cafe_icebox", "parts_shelf"]:
		_load([_row(1, TidyData.POST, _at(-3, 0), {"line_links": PackedInt32Array([2])}), _row(2, kind, _at(0, 0), {"items": {}, "wants": "tomato"})])
		await wait(0.3)
		var sign: Transform3D = _piece(2).parts.sign.transform
		check(_whole(2) and _tidy().view.openings.lids.is_empty(), "%s is shut" % kind)
		_lands(1, 2)
		var full: float = Openings.DRAWER.out if kind == "parts_shelf" else Openings.UP
		await wait(0.16 + TidyView.FALLS - 0.02)           # the moment before the first thing goes in
		check(_turn(2) > full * 0.85, "%s is open before anything falls in (%.2f of %.2f)" % [kind, _turn(2), full])
		check(_whole(2) == (kind == "parts_shelf"), "and there's room in it")
		await wait(1.6)
		check(_whole(2) and _tidy().view.openings.lids.is_empty() and _tidy().view._flying == 0, "%s is shut again and nothing hangs in the air" % kind)
		check(_piece(2).parts.sign.transform.is_equal_approx(sign), "its sign is where it was")


func _stays_open() -> void:
	_load([_row(1, TidyData.POST, _at(-3, 0), {"line_links": PackedInt32Array([2])}), _row(2, "chest", _at(0, 0), {"items": {}})])
	await wait(0.3)
	_lands(1, 2)
	var shell := Tidy.Shell.new()
	shell.path = PackedInt32Array([1, 2])
	shell.items = {"tomato": 4}
	shell.born = Clock.now
	shell.ends = Clock.now + 3.0
	_tidy().view.openings.expect(_piece(2), 0.3, 0.4)
	var least := INF
	_tidy().shells[9001] = shell
	await wait(0.6)
	for i in 14:
		await wait(0.1)
		shell.ends = Clock.now + 2.0                 # it's still on its way
		least = minf(least, _turn(2))
	check(least > Openings.UP * 0.8, "with another basket on its way it stays open (%.2f at least)" % least)
	_tidy().shells.erase(9001)
	await wait(1.2)
	check(_whole(2) and _tidy().view.openings.lids.is_empty(), "and shuts when nothing more comes")
	# Taken down while it's open.
	_lands(1, 2)
	await wait(0.5)
	world.base._remove(2)
	await wait(0.3)
	check(_tidy().view.openings.lids.is_empty(), "a chest taken down while it's open leaves nothing behind")
	await wait(1.0)
	check(_tidy().view._flying == 0, "not even a tomato")


func _stays_shut() -> void:
	_load([_row(1, TidyData.POST, _at(-3, 0), {"line_links": PackedInt32Array([2])}), _row(2, "chest", _at(0, 0), {"items": {}})])
	await wait(0.3)
	me().teleport(_at(0, 0) + Vector3.UP * 0.85)
	await wait(0.3)
	_lands(1, 2)
	await wait(0.6)
	check(_whole(2), "with somebody standing on it the lid stays shut")
	await wait(1.0)
	me().teleport(_at(0.6, 4.0))
	await wait(0.2)


## Things that fly to a chest by themselves go in through the same lid.
func _put_away() -> void:
	_load([_row(2, "chest", _at(0, 0), {"items": {}})])
	await wait(0.2)
	_tidy().view.fly(_at(0.6, 4.0) + Vector3.UP * 1.4, [[2, "tomato", 12]])
	var most := 0.0
	var last := false
	for i in 40:
		await wait(0.05)
		most = maxf(most, _turn(2))
	last = _whole(2)
	check(most > Openings.UP * 0.8 and last, "what's put away by paw goes in through the lid too (%.2f)" % most)


## At every angle, for every place a pole may stand in.
func _clear_of_poles() -> void:
	for kind: String in Openings.LIDS:
		_load([_row(2, kind, _at(0, 0), {"items": {}})])
		var openings := _tidy().view.openings
		var lid := openings._take_off(_piece(2))
		var verts: PackedVector3Array = lid.leaf.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var close := INF
		for step in 30:
			lid.turn = Openings.UP * 1.12 * step / 29.0
			openings._pose(lid)
			var turned := lid.leaf.transform
			for i in range(0, verts.size(), 3):
				var v: Vector3 = turned * verts[i]
				for spot: Vector3 in TidyData.POLES[kind]:
					close = minf(close, Vector2(v.x - spot.x, v.z - spot.z).length())
		check(close > 0.05, "the lid of the %s passes every pole, %.2f m at the closest" % [kind, close])


func _finds_room() -> void:
	var line := {"line_links": PackedInt32Array([1])}
	for row: Array in [[[], 0, "alone it stands at the right"], [[1.1], 1, "with a neighbour there, at the left"], [[1.1, -1.1], 2, "between two, behind"]]:
		var rows := [_row(1, TidyData.POST, _at(0, -5), {"line_links": PackedInt32Array([2])}), _row(2, "chest", _at(0, 0), {"items": {}}.merged(line))]
		for x: float in row[0]:
			var at := _at(x, 0)
			at.y = _at(0, 0).y
			rows.append(_row(rows.size() + 1, "chest", at, {"items": {}}))
		_load(rows)
		await wait(0.5)
		check(int(_tidy().view._stands.get(2, 0)) == row[1], "%s (%d)" % [row[2], int(_tidy().view._stands.get(2, 0))])
	# Three in a row at a wall.
	var cell := Pieces.cell_of(_at(0, 0) + Vector3.UP * 1.6)
	var mid := Pieces.center(cell)
	var rows: Array = [[1, "floor", cell, 0, Vector3.ZERO, 0.0, {}], [2, "wall", cell, 1, Vector3.ZERO, 0.0, {}]]
	for i in 3:
		rows.append([3 + i, "chest", Vector3i.ZERO, 0, Vector3(mid.x - 1.1 + 1.1 * i, Pieces.level_y(cell.y), mid.z + 1.03), PI, {"items": {}, "line_links": PackedInt32Array([9])}])
	rows.append([9, TidyData.POST, Vector3i.ZERO, 0, Vector3(mid.x, Pieces.level_y(cell.y), mid.z - 1.2), 0.0, {"line_links": PackedInt32Array([3, 4, 5])}])
	_load(rows)
	await wait(0.5)
	check(_tidy().lines.size() == 3 and int(_tidy().view._stands.get(4, 0)) == 3, "between two at a wall it stands in front, not behind the wall (%d)" % int(_tidy().view._stands.get(4, 0)))


## Where hooks were before poles had arms, in 0.15.0.
static func _old_hook(kind: String) -> Vector3:
	match kind:
		"chest":
			return Vector3(0, 1.80, -0.24)
		TidyData.BARREL:
			return Vector3(0, 2.0, 0)
		TidyData.CRAB:
			return Vector3(0, 1.42, -0.55)
	if TidyData.PORTS.has(kind) and not kind in ["cafe_icebox", "campfire"]:
		return TidyData.PORTS[kind]
	var size: Vector3 = Pieces.LIST[kind].get("size", Vector3.ONE)
	return Vector3(size.x * 0.42, size.y + 0.64, -size.z * 0.5 - 0.02)


## Hooks moved a little: a line that hung before still hangs, as long as could be or as short, and
## whichever way things stand. A new one can't be longer than before.
func _old_lines() -> void:
	var lost: Array[String] = []
	var most := 0.0
	var least := INF
	var tried := 0
	var kinds: Array = Pieces.LIST.keys().filter(func(kind: String) -> bool: return TidyData.has_end(kind))
	for kind: String in kinds:
		for other: String in ["chest", "cafe_icebox", "sunfurnace"]:
			for turn in 8:
				for far: float in [15.99, 0.46]:
					var yaw := TAU * turn / 8.0
					var here := Vector3(-60, 30, 0)
					var pin := here + _old_hook(kind).rotated(Vector3.UP, yaw)
					var to := pin + Vector3(far, 0, 0).rotated(Vector3.UP, turn * 1.9)
					var there := to - _old_hook(other).rotated(Vector3.UP, -yaw)
					_load([_row(1, kind, here, {"line_links": PackedInt32Array([2])}, yaw), _row(2, other, there, {"items": {}, "line_links": PackedInt32Array([1])}, -yaw)])
					tried += 1
					if _tidy().lines.size() != 1:
						lost.append("%s to %s, %.2f m" % [kind, other, far])
						continue
					var now := TidyData.pin(_piece(1)).distance_to(TidyData.pin(_piece(2)))
					most = maxf(most, now)
					least = minf(least, now)
	check(lost.is_empty(), "%d old lines as long and as short as could be hang on, now %.2f to %.2f m (%s)" % [tried, least, most, lost.slice(0, 6)])
	_load([_row(1, TidyData.POST, Vector3(-60, 30, 0)), _row(2, "chest", Vector3(-60 + TidyData.SPAN + 0.3, 30.17, 0), {"items": {}})])
	check(not Tidy.span_ok(_piece(1), _piece(2)), "a new one can't be longer than %d m" % TidyData.SPAN)


## Everything goes in where it's open, not through a side, and every hook has a pole that reaches it.
func _every_kind() -> void:
	for kind: String in Pieces.LIST:
		if not TidyData.has_end(kind):
			continue
		var size: Vector3 = Pieces.LIST[kind].get("size", Vector3.ONE)
		var places := TidyData.poles(kind)
		var hook := TidyData.hook(kind)
		var good := true
		for spot: Vector3 in places:
			var arm := Vector2(hook.x - spot.x, hook.z - spot.z).length()
			good = good and arm > 0.05 and arm < size.x + 0.6
			good = good and (absf(spot.x) > size.x * 0.5 or absf(spot.z) > size.z * 0.5)
		if not good:
			check(false, "the pole of the %s stands clear of it and reaches the hook" % kind)
		if Base.is_store(kind) or Base.is_machine(kind):
			var into: Vector3 = Openings.LIDS[kind].mouth if Openings.LIDS.has(kind) else Openings.MOUTHS.get(kind, Vector3.INF)
			if not into.is_finite():
				check(false, "%s has a place where things go in" % kind)
			elif absf(into.x) > size.x * 0.5 or absf(into.z) > size.z * 0.5 + 0.12 or into.y > hook.y - 0.3:
				check(false, "things go into the %s and not beside it (%s)" % [kind, into])
	check(true, "every kind has a pole that stands clear and a place where things go in")
