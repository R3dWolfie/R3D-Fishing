extends RefCounted

var rows: Array = []
var next := 1
var edges: Dictionary = {}


func put(kind: String, cell: Vector3i, dir := 0, at := Vector3.ZERO, yaw := 0.0, data := {}) -> int:
	if Pieces.LIST[kind].slot == "edge":
		var key := Base.edge_key(cell, dir)
		if edges.has(key):
			return edges[key]
		edges[key] = next
	rows.append([next, kind, cell, dir, at, yaw, data])
	next += 1
	return next - 1


func prop(kind: String, at: Vector3, yaw := 0.0, data := {}) -> int:
	return put(kind, Vector3i.ZERO, 0, at, yaw, data)


func room(cell: Vector3i, door: int, roof := true, span := 1, gap := -1) -> Dictionary:
	var out := {}
	for n in span:
		var c := cell + Vector3i(0, 0, n)
		put("floor", c)
		for d in 4:
			if (d == 1 and n < span - 1) or (d == 3 and n > 0) or (d == gap and n == 0):
				continue
			var kind := "door" if d == door and n == 0 else ("round_window" if d == 0 else "wall")
			var id := put(kind, c, d)
			if kind == "door":
				out.door = id
		if roof:
			put("roof", c + Vector3i.UP)
	var at := Pieces.center(cell)
	var enter := Vector3(Pieces.DIRS[door])
	put("floor", cell + Pieces.DIRS[door])
	out.mat = prop("welcome_mat", at + enter * 2.18, PI / 2 if enter.x else 0.0)
	var x := -0.77 if door == 0 else 0.77
	out.bed = prop("bed", at + Vector3(x, 0, 0), 0.0, {"color": 0})
	out.seat = prop("stool", at + Vector3(-x, 0, -1.04))
	out.light = prop("lamp", at + Vector3(-x, 0, 1.10), 0.0, {"on": true})
	return out


func pod(c: Vector3i) -> Dictionary:
	put("pod", c)
	put("hatch", c + Vector3i.UP)
	var at := Pieces.center(c)
	var mat := prop("welcome_mat", at + Vector3(0.99, 2.5, 0))
	var bed := prop("bed", at + Vector3(0.77, 0, 0))
	var seat := prop("stool", at + Vector3(-0.77, 0, -1.04))
	var light := prop("lamp", at + Vector3(-0.77, 0, 1.10))
	return {"mat": mat, "bed": bed, "seat": seat, "light": light}
