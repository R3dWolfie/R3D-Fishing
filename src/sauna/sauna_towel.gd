class_name SaunaTowel
## A towel folded twice and laid on somebody's head, between their ears.

const COLOURS := [Color("f7f0e2"), Color("f3a9a0"), Color("8fc8d8"), Color("f4d27a"), Color("b9dcae")]

static var _kept := {}


static func on_head(c: Critter) -> ArrayMesh:
	var hair := Critter.shape_of(c.look, "hair")
	var puff := 0.105 if hair in ["wool", "curls", "spiky"] else (0.055 if hair not in ["none", "tuft"] else 0.012)
	var tint := posmod(hash([c.look.animal, c.look.fur]), COLOURS.size())
	var key := "%s %.3f %d %s" % [c.fig.skull, puff, tint, Critter.shape_of(c.look, "ears")]
	if not _kept.has(key):
		var s := Soft.new()
		var narrow := 0.125 if Critter.shape_of(c.look, "ears") in ["rabbit", "half", "lop"] else 0.20
		var col: Color = COLOURS[tint]
		var top := func(x: float, z: float, out: float) -> Vector3:
			var at := Vector3(x, 0, z + 0.01)
			var inside := 1.0 - (x / c.fig.skull.x) ** 2 - (z / c.fig.skull.z) ** 2
			return Vector3(at.x, Figure.HEAD.y + c.fig.skull.y * sqrt(maxf(0.0, inside)) + puff + out, at.z)
		# Two layers, the upper one a little shorter, both lying on the round of the head.
		for layer in 2:
			var wide := narrow * (1.0 - 0.10 * layer)
			var deep := 0.215 - 0.030 * layer
			var middle := 0.018 + 0.036 * layer
			var rows: Array = []
			for i in 9:
				var tilt := PI * i / 8.0
				var row: Array[Vector3] = []
				for j in 24:
					var a := TAU * j / 24.0
					var p := Vector3(sin(tilt) * cos(a), cos(tilt), sin(tilt) * sin(a))
					var x := signf(p.x) * pow(absf(p.x), 0.42) * wide
					var z := signf(p.z) * pow(absf(p.z), 0.42) * deep
					row.append(top.call(x, z, middle + signf(p.y) * pow(absf(p.y), 0.7) * 0.021))
				rows.append(row)
			var mid: Vector3 = top.call(0.0, 0.0, middle)
			var stripe := func(_i: int, j: int) -> Color: return col.darkened(0.06 * layer)
			s.sheet(rows, stripe, mid, true, false)
		# A pale stripe near each end.
		for side: float in [-1.0, 1.0]:
			var line: Array = []
			for i in 7:
				line.append(top.call(lerpf(-narrow, narrow, i / 6.0) * 0.86, 0.125 * side, 0.070))
			s.chain(line, [0.010, 0.012, 0.012, 0.012, 0.012, 0.012, 0.010], func(_i: int) -> Color: return Color("fffaf0"))
		_kept[key] = s.commit()
	return _kept[key]
