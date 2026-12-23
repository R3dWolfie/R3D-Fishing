extends "res://tests/neighbour_fixture.gd"
## A seafood place in a hut beside the pier: kitchen along the north wall, the pass in the
## middle, three tables to the south, and the sign and the board on a porch.

const Y := 1.3


func hut(with_help := true) -> Dictionary:
	var out := {}
	for x in range(1, 5):
		for z in range(-16, -12):
			put("floor", Vector3i(x, 0, z))
			put("roof", Vector3i(x, 1, z), 0, Vector3.ZERO, 0.0, {"color": 1})
			if z == -16:
				put("wall", Vector3i(x, 0, z), 3)
			if z == -13:
				put("round_window" if x != 2 else "door", Vector3i(x, 0, z), 1)
			if x == 4:
				put("window", Vector3i(x, 0, z), 0)
			if x == 1:
				put("door" if z == -14 else "wall", Vector3i(x, 0, z), 2)
	for x in range(1, 5):
		put("floor", Vector3i(x, 0, -12))
		put("rail", Vector3i(x, 0, -12), 1)
	out.sign = prop("cafe_sign", Vector3(2.55, Y, -36.75), 0.0)
	out.board = prop("cafe_board", Vector3(4.5, Y, -37.0), 0.0)
	out.stove = prop("stove", Vector3(3.6, Y, -48.45), 0.0)
	out.counter = prop("kitchen", Vector3(6.35, Y, -48.75), 0.0)
	out.chopping = prop("chopping_board", Vector3(6.90, Y + 0.93, -48.54), 0.0)
	out.icebox = prop("cafe_icebox", Vector3(8.6, Y, -48.8), 0.0, {"items": {}})
	out.pass_ = prop("cafe_pass", Vector3(5.2, Y, -45.15), PI, {})
	out.round = prop("dinner_table", Vector3(10.2, Y, -40.6))
	for i in 4:
		var a := i * PI / 2.0
		prop("chair", Vector3(10.2 + sin(a) * 1.38, Y, -40.6 + cos(a) * 1.38), a)
	out.table = prop("table", Vector3(5.6, Y, -40.4))
	prop("stool", Vector3(5.15, Y, -39.42))
	prop("stool", Vector3(6.05, Y, -41.40))
	out.far = prop("table", Vector3(11.6, Y, -45.3), PI / 2)
	prop("bench", Vector3(12.75, Y, -45.3), PI / 2)
	prop("chair", Vector3(10.42, Y, -45.3), -PI / 2)
	out.fire = prop("fireplace", Vector3(12.0, Y, -48.7), 0.0, {"on": true})
	out.lamp = prop("lamp", Vector3(2.15, Y, -40.6), 0.0, {"on": true})
	prop("rug", Vector3(8.0, Y, -43.6), PI / 2, {"color": 2})
	prop("wall_lantern", Vector3(9.95, Y, -49.2), 0.0, {"on": true})
	if with_help:
		# Two rooms across the pier for people who work here.
		out.homes = [room(Vector3i(-2, 0, -14), 0), room(Vector3i(-2, 0, -17), 0)]
	return out


## The same under the sea: twelve pods on the slope off the pier, with a pool to come up through.
func reef() -> Dictionary:
	var out := {}
	var y := Pieces.level_y(-3)
	for x in range(5, 9):
		for z in range(-21, -18):
			put("pod", Vector3i(x, -3, z))
	put("hatch", Vector3i(5, -3, -21))
	out.sign = prop("cafe_sign", Vector3(16.6, y, -57.2), 0.0)
	out.board = prop("cafe_board", Vector3(14.2, y, -58.9), PI / 2)
	out.stove = prop("stove", Vector3(20.6, y, -63.6), 0.0)
	out.icebox = prop("cafe_icebox", Vector3(23.2, y, -63.9), 0.0, {"items": {}})
	out.pass_ = prop("cafe_pass", Vector3(20.5, y, -60.9), PI, {})
	out.round = prop("dinner_table", Vector3(23.4, y, -57.7))
	for i in 4:
		var a := i * PI / 2.0
		prop("chair", Vector3(23.4 + sin(a) * 1.34, y, -57.7 + cos(a) * 1.34), a)
	out.table = prop("table", Vector3(18.6, y, -57.6))
	prop("stool", Vector3(19.0, y, -58.6))
	prop("stool", Vector3(18.2, y, -56.6))
	prop("lamp", Vector3(14.2, y, -56.2), 0.0, {"on": true})
	prop("cafe_lantern", Vector3(21.4, y, -56.1), 0.6)
	prop("cafe_lantern", Vector3(24.9, y, -61.0), PI)
	prop("rug", Vector3(17.0, y, -60.4), PI / 2, {"color": 14})
	return out
