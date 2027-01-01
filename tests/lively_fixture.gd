extends "res://tests/neighbour_fixture.gd"
## A room with a ring of rails in the middle, the kitchen behind it, and everything from src/lively.

const Y := 1.3


func rail(kind: String, tile: Vector3, yaw := 0.0, data := {}) -> int:
	return prop(kind, RailTrack.pos_for(kind, tile, yaw), yaw, data)


## A ring of `wide` by `deep` tiles, its first corner at `from`. The station is in the row at the back.
func ring(from: Vector3, wide: int, deep: int) -> int:
	var station := 0
	for x in wide:
		for z in deep:
			var at := from + Vector3(x, 0, z) * 1.5
			var left := x == 0
			var right := x == wide - 1
			var back := z == 0
			var front := z == deep - 1
			if (left or right) and (back or front):
				rail(LivelyData.CORNER, at, (PI * 0.5 if back else PI) if left else (0.0 if back else -PI * 0.5))
			elif back and station == 0:
				station = rail(LivelyData.STATION, at)
			elif back or front:
				rail(LivelyData.RAIL, at)
			elif left or right:
				rail(LivelyData.RAIL, at, PI * 0.5)
	return station


## `with` says which of the new things stand in it.
func lively(with := LivelyData.MACHINES, helpers := true) -> Dictionary:
	var out := {}
	for x in range(1, 6):
		for z in range(-17, -11):
			put("floor", Vector3i(x, 0, z))
			if z <= -13:
				put("roof", Vector3i(x, 1, z), 0, Vector3.ZERO, 0.0, {"color": 1})
			if z == -17:
				put("wall", Vector3i(x, 0, z), 3)
			if x == 5 and z <= -13:
				put("window", Vector3i(x, 0, z), 0)
			if x == 1 and z <= -13:
				put("wall", Vector3i(x, 0, z), 2)
			if z == -13:
				put("door" if x == 3 else "round_window", Vector3i(x, 0, z), 1)
	out.sign = prop("cafe_sign", Vector3(5.6, Y, -36.4), 0.0)
	out.board = prop("cafe_board", Vector3(10.6, Y, -36.6), 0.0)
	out.stove = prop("stove", Vector3(3.6, Y, -51.45), 0.0)
	out.counter = prop("kitchen", Vector3(6.35, Y, -51.75), 0.0)
	out.chopping = prop("chopping_board", Vector3(6.90, Y + 0.93, -51.54), 0.0)
	out.pass_ = prop("cafe_pass", Vector3(6.6, Y, -48.3), PI, {})
	if LivelyData.FRIDGE in with:
		out.fridge = prop("big_fridge", Vector3(9.2, Y, -51.8), 0.0, {"items": {}})
	else:
		out.icebox = prop("cafe_icebox", Vector3(9.2, Y, -51.8), 0.0, {"items": {}})
	if LivelyData.STATION in with:
		out.train = ring(Vector3(6, Y, -45), 4, 3)
		for x: float in [7.1, 8.9]:
			prop("stool", Vector3(x, Y, -40.95))
		prop("stool", Vector3(11.55, Y, -43.5))
		prop("stool", Vector3(4.95, Y, -43.5))
		prop("stool", Vector3(9.5, Y, -46.05))
		prop("cafe_lantern", Vector3(8.0, Y, -43.4), 0.4)
	else:
		# The same number of seats at tables.
		for x: float in [6.4, 9.4]:
			prop("table", Vector3(x, Y, -43.3))
			prop("stool", Vector3(x - 0.45, Y, -42.32))
			prop("stool", Vector3(x + 0.45, Y, -44.30))
		prop("table", Vector3(12.0, Y, -45.8))
		prop("stool", Vector3(12.0, Y, -44.8))
	out.round = prop("dinner_table", Vector3(14.1, Y, -40.7))
	for i in 4:
		var a := i * PI / 2.0
		prop("chair", Vector3(14.1 + sin(a) * 1.38, Y, -40.7 + cos(a) * 1.38), a)
	out.far = prop("table", Vector3(14.6, Y, -46.8), PI / 2)
	prop("bench", Vector3(15.75, Y, -46.8), PI / 2)
	prop("chair", Vector3(13.42, Y, -46.8), -PI / 2)
	if LivelyData.WASHER in with:
		out.washer = prop("dishwasher", Vector3(10.8, Y, -51.85), 0.0)
	if LivelyData.POPCORN in with:
		out.popcorn = prop("popcorn_cart", Vector3(3.2, Y, -39.6), PI * 0.5)
	if LivelyData.JUKEBOX in with:
		out.jukebox = prop("jukebox", Vector3(2.05, Y, -43.4), PI * 0.5)
	if LivelyData.NEON in with:
		out.neon = prop("neon_sign", Vector3(1.83, Y, -46.6), PI * 0.5)
		if with.size() > 3:
			out.neon2 = prop("neon_sign", Vector3(13.6, Y, -36.0), 0.0)
			prop("shell_lamp", Vector3(10.2, Y, -38.7), 0.0)      # hands the sparks on to the sign outside
	out.jar = prop("granny_jar", Vector3(12.3, Y, -49.0), 0.0, {"sparks": 3000.0})
	prop("lamp", Vector3(12.2, Y, -39.6), 0.0, {"on": true})
	prop("wall_lantern", Vector3(4.95, Y, -52.2), 0.0, {"on": true})
	if helpers:
		out.homes = [room(Vector3i(-2, 0, -14), 0), room(Vector3i(-2, 0, -17), 0)]
	return out
