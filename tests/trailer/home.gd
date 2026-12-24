extends RefCounted
## The home the four of them build beside the pier, piece by piece in the order somebody would.
## Shot 05 watches it grow, the last one sees it at night with every lamp on.

const Y := 1.3


## [kind, cell, side, place, turn, data]
static func pieces() -> Array:
	var all: Array = []
	var put := func(kind: String, c: Vector3i, dir := 0, data := {}) -> void: all.append([kind, c, dir, Vector3.ZERO, 0.0, data])
	var stand := func(kind: String, at: Vector3, yaw := 0.0, data := {}) -> void: all.append([kind, Vector3i.ZERO, 0, at, yaw, data])
	# The floor, out from the pier.
	for x in range(1, 6):
		for z in range(-14, -18, -1):
			put.call("floor", Vector3i(x, 0, z))
	# The house, two storeys.
	for up in 2:
		for x in [3, 4]:
			put.call("window" if x == 3 else "wall", Vector3i(x, up, -15), 3)
			put.call("wall" if x == 3 else "window", Vector3i(x, up, -14), 1)
		for z in [-15, -14]:
			put.call(("door" if up == 0 else "round_window") if z == -15 else "window", Vector3i(3, up, z), 2)
			put.call("round_window" if z == -15 else "wall", Vector3i(4, up, z), 0)
		if up == 0:
			for x in [3, 4]:
				for z in [-15, -14]:
					put.call("floor", Vector3i(x, 1, z))
	for x in [3, 4]:
		for z in [-15, -14]:
			put.call("roof", Vector3i(x, 2, z), 0, {"color": 1})
	# Rails with flowers, then everything that makes it a place to sit.
	for x in range(1, 6):
		put.call("flower_rail" if x % 2 == 1 else "rope_rail", Vector3i(x, 0, -17), 3)
	for z in range(-17, -13):
		put.call("rail", Vector3i(5, 0, z), 0)
	stand.call("deck_rug", Vector3(6.2, Y, -48.4), 0.0, {"w": 4.0, "d": 3.0, "look": 0})
	stand.call("umbrella_shell", Vector3(5.0, Y, -48.9))
	stand.call("cove_chair", Vector3(6.6, Y, -49.2), PI + 0.4)
	stand.call("cove_chair", Vector3(7.7, Y, -48.0), PI * 0.5 + 0.3)
	stand.call("cove_table", Vector3(6.4, Y, -47.9))
	stand.call("pot_group", Vector3(8.5, Y, -45.9), 0.3, {"look": 0})
	stand.call("cove_picnic", Vector3(12.6, Y, -48.3), 0.1)
	stand.call("deck_lanterns", Vector3(3.6, Y, -50.3), 0.3)
	stand.call("deck_lanterns", Vector3(10.0, Y, -50.2), 0.8)
	stand.call("crate_stack", Vector3(15.6, Y, -44.0), -PI / 2, {"look": 0})
	stand.call("pot_group", Vector3(15.4, Y, -47.2), 0.0, {"look": 1})
	stand.call("barrel", Vector3(2.4, Y, -41.6), 0.0, {"water": 9})
	for x: float in [2.4, 7.0, 11.6, 16.2]:
		stand.call("flag_post", Vector3(x, Y, -51.9))
	for lantern: Vector3 in [Vector3(4.4, Y, -44.6), Vector3(14.6, Y, -50.2), Vector3(16.0, Y, -42.4)]:
		stand.call("deck_lanterns", lantern, 0.9)
	for lamp: Vector3 in [Vector3(8.2, Y, -41.3), Vector3(12.8, Y, -45.8), Vector3(8.2, Y + 2.5, -45.7), Vector3(12.8, Y + 2.5, -41.3)]:
		stand.call("lamp", lamp, 0.0, {"on": true})
	return all


## Puts the first `n` of them there; the ones that are there already stay.
static func grow(base: Base, n: int, loud := false) -> void:
	var all := pieces()
	for i in mini(n, all.size()):
		var id := 1 + i
		if not base.pieces.has(id):
			var p: Array = all[i]
			base._add(id, p[0], p[1], p[2], p[3], p[4], (p[5] as Dictionary).duplicate(true), loud)


static func count() -> int:
	return pieces().size()


static func middle(i: int) -> Vector3:
	var p: Array = pieces()[clampi(i, 0, count() - 1)]
	return p[3] if p[3] != Vector3.ZERO else Pieces.center(p[1]) + Vector3(Pieces.DIRS[p[2]]) * (1.5 if Pieces.LIST[p[0]].slot == "edge" else 0.0)
