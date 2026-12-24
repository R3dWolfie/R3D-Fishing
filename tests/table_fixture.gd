extends "res://tests/cafe_fixture.gd"
## The seafood place with a nutshell belt instead of its round table, above and under the sea.


func _without(near: Vector3, reach: float) -> void:
	rows = rows.filter(func(row: Array) -> bool: return not row[1] in ["dinner_table", "chair", "table", "bench", "stool", "rug", "bookshelf", "cafe_lantern"] or (row[4] as Vector3).distance_to(near) > reach)


## Stools all round, facing it.
func _stools(mid: Vector3, half: float, n: int, skip: Array = []) -> void:
	var h: float = CafeBeltLooks.STRAIGHT[CafeBelt.LONG] if half > 0.0 else 0.0
	for i in n:
		if i in skip:
			continue
		var kind := CafeBelt.LONG if h > 0.0 else CafeBelt.KIND
		var place := CafeBelt.place_at(kind, (i + 0.5) / n, 0.0)
		prop("stool", mid + place.origin * Vector3(1, 0, 1) + place.basis.z * (CafeBeltLooks.OUT + 0.36 - CafeBeltLooks.REACH), 0.0)


func belt_hut(help := true) -> Dictionary:
	var out := hut(help)
	var mid := Vector3(10.0, Y, -41.0)
	_without(mid, 3.0)
	out.erase("round")
	out.belt = prop(CafeBelt.KIND, mid, 0.0, {})
	_stools(mid, 0.0, 6)
	return out


## A long one down the middle of the room, and no other table.
func long_hut(help := true) -> Dictionary:
	var out := hut(help)
	var mid := Vector3(9.3, Y, -41.6)
	_without(mid, 9.0)
	out.erase("round")
	out.erase("table")
	out.belt = prop(CafeBelt.LONG, mid, 0.0, {})
	_stools(mid, 1.0, 12)
	return out


## Three tables in a row for eight people, and nothing else in the room's middle.
func feast_hut(help := true) -> Dictionary:
	var out := hut(help)
	var mid := Vector3(9.0, Y, -41.6)
	_without(mid, 9.0)
	out.erase("table")
	var wide: float = Pieces.LIST.table.size.x
	for i in 3:
		var one := prop("table", mid + Vector3((i - 1) * wide, 0, 0))
		if i == 1:
			out.round = one
	for i in 4:
		for side: float in [-1.0, 1.0]:
			prop("chair", mid + Vector3((i - 1.5) * 1.02, 0, side * (Pieces.LIST.table.size.z * 0.5 + 0.42)), 0.0 if side > 0.0 else PI)
	return out


func belt_reef() -> Dictionary:
	var out := reef()
	var y := Pieces.level_y(-3)
	var mid := Vector3(22.6, y, -58.0)
	_without(mid, 3.1)
	out.erase("round")
	out.belt = prop(CafeBelt.KIND, mid, 0.0, {})
	_stools(mid, 0.0, 6)
	return out
