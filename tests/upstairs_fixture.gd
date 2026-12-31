extends "res://tests/cafe_fixture.gd"
## Restaurants with a balcony: in a big dome, in a tall house by the pier, on a deck in the open, and
## a house with an ordinary second floor.

const L := -3
const DOME := Vector3i(7, L, -20)


const UP := [["balcony_table", -1.75, -0.45], ["stool", -1.75, 0.43], ["stool", -2.5, -1.0], ["stool", -0.87, -0.45],
	["balcony_table", -0.35, -1.95], ["stool", -1.2, -2.05], ["stool", 0.5, -1.85], ["stool", -0.35, -2.79],
	["balcony_table", 1.95, -1.1], ["stool", 2.72, -0.65], ["stool", 1.12, -0.75]]


## Three little tables with eight stools on a balcony. `turn` like its yaw.
func up(middle: Vector3, turn := 0.0) -> Array:
	var out := []
	for row: Array in UP:
		out.append(prop(row[0], middle + Vector3(row[1], 2.5, row[2]).rotated(Vector3.UP, turn)))
	return out


## A dome with the kitchen under the balcony, and two pods with a pool to come up through.
func dome(loft := true) -> Dictionary:
	var out := {}
	put("big_dome", DOME)
	put("pod", DOME + Vector3i(-2, 0, 0))
	put("pod", DOME + Vector3i(-3, 0, 0))
	put("hatch", DOME + Vector3i(-3, 0, 0))
	put("sea_door", DOME + Vector3i(0, 0, 1), 1)
	var m := Pieces.center(DOME)
	out.middle = m
	if loft:
		out.loft = prop("cafe_loft", m)
		out.tables = up(m)
	out.sign = prop("cafe_sign", m + Vector3(-3.55, 0, -1.2), 1.2)
	out.pass_ = prop("cafe_pass", m + Vector3(-0.2, 0, -0.85), PI, {})
	out.stove = prop("stove", m + Vector3(-0.2, 0, -3.35), 0.0)
	out.icebox = prop("cafe_icebox", m + Vector3(1.75, 0, -3.3), 0.0, {"items": {}})
	out.low = prop("balcony_table", m + Vector3(-2.2, 0, 2.1))
	for i in 2:
		var a := 1.2 + PI * i
		prop("stool", m + Vector3(-2.2, 0, 2.1) + Vector3(sin(a), 0, cos(a)) * 0.88)
	return out


## Five by five squares, two storeys high, right of the pier.
func tall(loft := true, homes := 3) -> Dictionary:
	var out := {}
	for x in range(1, 6):
		for z in range(-17, -12):
			put("floor", Vector3i(x, 0, z))
			put("roof", Vector3i(x, 2, z), 0, Vector3.ZERO, 0.0, {"color": 1})
			for y in 2:
				if z == -17:
					put("wall" if y == 0 else "window", Vector3i(x, y, z), 3)
				if z == -13:
					put("door" if x == 2 and y == 0 else "window", Vector3i(x, y, z), 1)
				if x == 5:
					put("window", Vector3i(x, y, z), 0)
				if x == 1:
					put("door" if z == -14 and y == 0 else "wall", Vector3i(x, y, z), 2)
	var m := Vector3(9.5, Y, -44.6)
	out.middle = m
	if loft:
		out.loft = prop("cafe_loft", m)
		out.tables = up(m)
	else:                                     # seats enough for the seven that come without one
		prop("table", Vector3(9.4, Y, -41.6))
		prop("stool", Vector3(8.95, Y, -40.6))
		prop("stool", Vector3(9.85, Y, -42.6))
	out.sign = prop("cafe_sign", Vector3(3.4, Y, -39.2), 0.0)
	out.board = prop("cafe_board", Vector3(8.2, Y, -38.6), PI, {})
	out.pass_ = prop("cafe_pass", Vector3(8.6, Y, -45.9), PI, {})
	out.stove = prop("long_stove", Vector3(8.8, Y, -50.9), 0.0)
	out.icebox = prop("cafe_icebox", Vector3(4.2, Y, -51.6), 0.0, {"items": {}})
	prop("kitchen", Vector3(12.2, Y, -51.75), 0.0)
	prop("chopping_board", Vector3(12.75, Y + 0.93, -51.54), 0.0)
	out.table = prop("table", Vector3(3.4, Y, -45.4))
	prop("stool", Vector3(2.95, Y, -44.4))
	prop("stool", Vector3(3.85, Y, -46.4))
	out.round = prop("dinner_table", Vector3(14.0, Y, -48.9))
	for i in 4:
		var a := i * PI / 2.0
		prop("chair", Vector3(14.0 + sin(a) * 1.38, Y, -48.9 + cos(a) * 1.38), a)
	for x in range(1, 6):
		put("floor", Vector3i(x, 0, -12))
	out.homes = []
	for row: Array in [[-2, -14, 0], [-2, -17, 0], [-2, -11, 0], [-2, -20, 0], [-2, -8, 0], [2, -20, 2], [2, -10, 2], [2, -8, 2]].slice(0, homes):
		out.homes.append(room(Vector3i(row[0], 0, row[1]), row[2]))
	return out


## Nothing but planks by the water.
func terrace() -> Dictionary:
	var out := {}
	for x in range(1, 6):
		for z in range(-17, -12):
			put("floor", Vector3i(x, 0, z))
	var m := Vector3(9.0, Y, -45.0)
	out.middle = m
	out.loft = prop("cafe_loft", m, PI / 2)
	out.tables = up(m, PI / 2)
	out.sign = prop("cafe_sign", Vector3(4.4, Y, -39.4), 0.0)
	out.pass_ = prop("cafe_pass", Vector3(8.4, Y, -45.0), PI, {})
	out.stove = prop("stove", Vector3(9.0, Y, -50.6), 0.0)
	return out


## A house with stairs of planks and a floor over half of it.
func storeys() -> Dictionary:
	var out := {}
	for x in range(1, 5):
		for z in range(-16, -12):
			put("floor", Vector3i(x, 0, z))
			put("roof", Vector3i(x, 2, z))
			if z < -14:
				put("floor", Vector3i(x, 1, z))
	put("stairs", Vector3i(2, 0, -14), 3)
	out.sign = prop("cafe_sign", Vector3(10.6, Y, -38.4), 0.0)
	out.pass_ = prop("cafe_pass", Vector3(9.2, Y, -42.4), PI, {})
	out.up = prop("table", Vector3(10.0, Y + 2.5, -46.2))
	prop("stool", Vector3(9.55, Y + 2.5, -45.2))
	prop("stool", Vector3(10.45, Y + 2.5, -47.2))
	return out
