class_name JukeboxLooks
extends RefCounted
## A chubby jukebox: round shoulders, a window with a record, light that bubbles up both sides.

const DISC := Vector3(0, 1.145, 0.313)
const LEAN := 1.50
const SLOT := Vector3(0.24, 0.80, 0.37)
const SHELL := Color("c9695a")
const PALE := Color("ffe9c6")


static func build(k: MeshKit) -> void:
	body(k)
	tubes(k)
	var part := MeshKit.new()
	disc(part)
	var turn := Basis(Vector3.RIGHT, LEAN)
	for i in part.verts.size():
		k.verts.append(turn * part.verts[i] + DISC)
		k.norms.append(turn * part.norms[i])
	k.cols.append_array(part.cols)


## The outline seen from the front: straight sides and a round top. `r` is half its width.
static func _arch(r: float, foot: float, shoulder: float, steps := 18) -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(r, foot), Vector2(r, lerpf(foot, shoulder, 0.5)), Vector2(r, shoulder)]
	for i in range(1, steps):
		var a := PI * i / steps
		out.append(Vector2(cos(a) * r, shoulder + sin(a) * r))
	out.append_array([Vector2(-r, shoulder), Vector2(-r, lerpf(foot, shoulder, 0.5)), Vector2(-r, foot)])
	return out


## A thick slab in that outline with soft edges, from `back` to `front`.
static func _slab(k: MeshKit, r: float, foot: float, shoulder: float, back: float, front: float, bevel: float, col: Color) -> void:
	var rows := [[r - bevel, back], [r, back + bevel], [r, front - bevel], [r - bevel * 0.3, front - bevel * 0.3], [r - bevel, front]]
	var heart := Vector3(0, (foot + shoulder) * 0.5 + r * 0.3, (back + front) * 0.5)
	var rings: Array = rows.map(func(row: Array) -> Array: return _arch(row[0], foot, shoulder).map(func(v: Vector2) -> Vector3: return Vector3(v.x, v.y, row[1])))
	for j in rings.size() - 1:
		for i in rings[j].size():
			var n: int = (i + 1) % rings[j].size()
			k.quad_out(rings[j][i], rings[j][n], rings[j + 1][n], rings[j + 1][i], col, heart)
	for end: int in [0, rings.size() - 1]:
		var mid := Vector3(0, (foot + shoulder) * 0.5, rows[end][1])
		for i in rings[end].size():
			k.tri_out(mid, rings[end][i], rings[end][(i + 1) % rings[end].size()], col, heart)


static func body(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.20, 0.20]:
			k.blob(Vector3(s * 0.34, 0.055, z), Vector3(0.095, 0.065, 0.095), LivelyLooks.BARK, 6, 12)
	Homely._soft(k, Vector3(0, 0.150, 0), Vector3(0.98, 0.150, 0.66), 0.062, LivelyLooks.WOOD)
	_slab(k, 0.470, 0.17, 1.10, -0.300, 0.245, 0.055, SHELL)
	# A cream face in front of it, a brass seam, a window for the record.
	_slab(k, 0.305, 0.24, 1.10, 0.200, 0.285, 0.030, PALE)
	var seam: Array[Vector3] = []
	for v: Vector2 in _arch(0.318, 0.26, 1.10):
		seam.append(Vector3(v.x, v.y, 0.262))
	Homely._path(k, seam, 0.013, LivelyLooks.BRASS)
	var glass_: Array[Vector3] = []
	for v: Vector2 in _arch(0.232, 0.985, 1.10):
		glass_.append(Vector3(v.x, v.y, 0.300))
	glass_.append(glass_[0])
	Homely._path(k, glass_, 0.017, LivelyLooks.BRASS)
	_slab(k, 0.226, 0.985, 1.10, 0.262, 0.2905, 0.006, Color("9fd0c6"))
	# Keys in two rows, like small sweets, and a slot for the coin.
	Homely._soft(k, Vector3(0, 0.845, 0.305), Vector3(0.52, 0.170, 0.075), 0.030, LivelyLooks.HONEY, Basis(Vector3.RIGHT, -0.25))
	for i in 10:
		var at := Vector3(-0.195 + 0.075 * (i % 5), 0.875 - 0.060 * (i / 5), 0.350 + 0.015 * (i / 5))
		k.blob(at, Vector3(0.026, 0.018, 0.013), [PALE, LivelyLooks.MINT, LivelyLooks.CORAL][(i + i / 5) % 3], 5, 11)
	k.blob(SLOT + Vector3(-0.015, 0.045, -0.022), Vector3(0.030, 0.040, 0.012), LivelyLooks.BRASS, 6, 13)
	k.box(SLOT + Vector3(-0.015, 0.045, -0.010), Vector3(0.007, 0.036, 0.006), LivelyLooks.INK)
	# A grille with a shell on it, where the sound comes out.
	Homely._soft(k, Vector3(0, 0.500, 0.282), Vector3(0.46, 0.40, 0.034), 0.016, LivelyLooks.TEAL)
	for i in 6:
		var x := -0.175 + i * 0.070
		k.rod(Vector3(x, 0.345, 0.303), Vector3(x, 0.655, 0.303), 0.0085, 0.0085, 7, LivelyLooks.BRASS)
	CafeLooks.scallop(k, Vector3(0, 0.425, 0.318), 0.155, 0.016, Color("ffd9c4"))


## The two tubes, up the sides and over the shoulder till they nearly meet.
static func up_the_tube(side: float, t: float) -> Vector3:
	var straight := 0.80
	var bend := PI * 0.5 * 0.392 * 0.88
	var s := t * (straight + bend)
	if s < straight:
		return Vector3(side * 0.392, 0.30 + s, 0.268)
	var a := (s - straight) / 0.392
	return Vector3(side * cos(a) * 0.392, 1.10 + sin(a) * 0.392, 0.268)


## A spot on the glass of a tube. Rings share their corners, so it has no seams round the bend.
static func _skin(side: float, t: float, j: int) -> Vector3:
	var at := up_the_tube(side, t)
	var way := (up_the_tube(side, minf(1.0, t + 0.01)) - up_the_tube(side, maxf(0.0, t - 0.01))).normalized()
	var a := TAU * j / 14.0
	return at + (way.cross(Vector3.BACK) * cos(a) + Vector3.BACK * sin(a)) * 0.041


static func tubes(k: MeshKit) -> void:
	var cols := [Color("ff9a5c"), Color("ffc65a"), Color("ff7fa8"), Color("b98bff")]
	for side: float in [-1.0, 1.0]:
		for i in 30:
			var share := i / 30.0 * 3.0
			var col: Color = (cols[int(share)] as Color).lerp(cols[mini(int(share) + 1, 3)], share - int(share))
			for j in 14:
				k.quad_out(_skin(side, i / 30.0, j), _skin(side, (i + 1) / 30.0, j), _skin(side, (i + 1) / 30.0, j + 1), _skin(side, i / 30.0, j + 1), MeshKit.glow(col, 0.88), up_the_tube(side, (i + 0.5) / 30.0))
		for t: float in [0.0, 1.0]:
			k.blob(up_the_tube(side, t), Vector3.ONE * 0.050, LivelyLooks.BRASS, 6, 13)
	# A small lamp in the crown, and light behind the grille.
	k.blob(Vector3(0, 1.502, 0.268), Vector3(0.036, 0.036, 0.024), MeshKit.glow(Color("fff0bd"), 0.90), 6, 13)


## A record, flat on XZ. It's turned towards us in the window.
static func disc(k: MeshKit) -> void:
	KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.0, -0.005), Vector2(0.136, -0.005), Vector2(0.141, 0.0), Vector2(0.136, 0.005), Vector2(0.060, 0.006)], Color("3b3546"), 1.0, 30)
	KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.060, 0.0075), Vector2(0.0, 0.0085)], LivelyLooks.HONEY, 1.0, 20)
	for i in 3:
		var a := TAU * i / 3.0
		k.blob(Vector3(cos(a) * 0.035, 0.009, sin(a) * 0.035), Vector3(0.012, 0.004, 0.012), LivelyLooks.CORAL, 4, 8)
	k.blob(Vector3(0, 0.010, 0), Vector3(0.011, 0.012, 0.011), LivelyLooks.BRASS, 5, 8)


static func glass(k: MeshKit) -> void:
	var line := _arch(0.226, 0.985, 1.10)
	for i in line.size():
		var a: Vector2 = line[i]
		var b: Vector2 = line[(i + 1) % line.size()]
		k.tri_out(Vector3(0, 1.07, 0.345), Vector3(a.x, a.y, 0.305), Vector3(b.x, b.y, 0.305), Color.WHITE, Vector3(0, 1.07, 0))
