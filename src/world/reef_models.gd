class_name ReefModels
extends RefCounted
## Shared silhouettes for the reef. Instance colour changes their palette.

enum Kind { BOULDER, BRAIN, TABLE, BRANCH, FAN, SPONGE, ANEMONE, CLAM, URCHIN,
	GRASS, CARPET, PENDANT, STALKS, BUBBLES, VENT, ARCH, KELP }

const CREAM := Color("fff1d5")
const BASE := Color("b99588")
const TIP := Color("fff9ed")


## For gardens a stone's throw away and for slow computers: the same shapes with fewer sides.
static var _lean := false


static func make(kind: Kind, rng: RandomNumberGenerator, lean := false) -> ArrayMesh:
	_lean = lean
	var kit := FishKit.new()          # for its smooth sheets; the rest is plain
	kit.rough = lean
	match kind:
		Kind.BOULDER: _boulder(kit, rng)
		Kind.BRAIN: _brain(kit, rng)
		Kind.TABLE: _table(kit, rng)
		Kind.BRANCH: _branch(kit)
		Kind.FAN: _fan(kit)
		Kind.SPONGE: _sponge(kit)
		Kind.ANEMONE: _anemone(kit)
		Kind.CLAM: _clam(kit)
		Kind.URCHIN: _urchin(kit)
		Kind.GRASS: _grass(kit, rng)
		Kind.CARPET: _carpet(kit, rng)
		Kind.PENDANT: _pendant(kit)
		Kind.STALKS: _stalks(kit)
		Kind.BUBBLES: _bubbles(kit)
		Kind.VENT: _vent(kit, rng)
		Kind.KELP:
			return KelpLooks.tall(lean)
	if kind == Kind.GRASS:
		# Blades catch the light from above, whichever way they stand.
		for i in kit.norms.size():
			kit.norms[i] = kit.norms[i].lerp(Vector3.UP, 0.72).normalized()
	elif kind != Kind.FAN and kind != Kind.URCHIN:
		kit.soften(1.15)
	return kit.commit()


static func _n(sides: int, few: int) -> int:
	return few if _lean else sides


## The same rock without its edges: every triangle becomes four, and the new corners move out
## to where a round surface would be. It stays close to the solid one.
static func rounded(from: MeshKit) -> MeshKit:
	var soft := MeshKit.new()
	soft.verts = from.verts.duplicate()
	soft.norms = from.norms.duplicate()
	soft.soften(3.1)               # all of them: a corner that moved two ways would leave a crack
	var out := MeshKit.new()
	var mid := func(p: Vector3, q: Vector3, n: Vector3, m: Vector3) -> Vector3:
		var at := (p + q) * 0.5
		var on_p := at - n * (at - p).dot(n)
		var on_q := at - m * (at - q).dot(m)
		# Not far, or your eyes would be inside it when you swim up close.
		return at + (((on_p + on_q) * 0.5 - at) * 0.85).limit_length(0.24)
	for i in range(0, soft.verts.size(), 3):
		var p := [soft.verts[i], soft.verts[i + 1], soft.verts[i + 2]]
		var n := [soft.norms[i], soft.norms[i + 1], soft.norms[i + 2]]
		var h: Array[Vector3] = []
		var hn: Array[Vector3] = []
		for j in 3:
			h.append(mid.call(p[j], p[(j + 1) % 3], n[j], n[(j + 1) % 3]))
			hn.append(((n[j] as Vector3) + n[(j + 1) % 3]).normalized())
		for t: Array in [[p[0], h[0], h[2], n[0], hn[0], hn[2]], [h[0], p[1], h[1], hn[0], n[1], hn[1]], [h[2], h[1], p[2], hn[2], hn[1], n[2]], [h[0], h[1], h[2], hn[0], hn[1], hn[2]]]:
			for j in 3:
				out.verts.append(t[j])
				out.norms.append(t[3 + j])
				out.cols.append(Color.WHITE)          # stone, for its shader
	return out


## A stone for the sea floor, round from years of sand. Three kinds, 1.2 wide.
static func stone(kind: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7100 + kind
	var tall := 0.72 + kind * 0.30
	kit.blob(Vector3.ZERO, Vector3(1.18, tall, 0.98), Color.WHITE, 7, 11, 0.07, rng)
	# Smaller ones it has been lying against.
	for i in 2 + kind % 2:
		var a := kind * 1.3 + i * 2.6
		var r := 0.52 - i * 0.12
		kit.blob(Vector3(cos(a) * 0.92, -0.12 - 0.08 * i, sin(a) * 0.80), Vector3(r, r * 0.8, r * 0.9), Color.WHITE, 5, 8, 0.07, rng)
	kit.soften(1.2)
	return FishKit.shared(kit.commit())


## White is stone for its shader, only the starfish is painted.
static func _boulder(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.blob(Vector3(0, 0.12, 0), Vector3(1.22, 0.84, 0.98), Color.WHITE, _n(8, 5), _n(13, 7), 0.05, rng)
	for i in 3:
		var a := 0.5 + i * 2.3
		var r := 0.56 - i * 0.12
		kit.blob(Vector3(cos(a) * 0.92, 0.02 - 0.05 * i, sin(a) * 0.78), Vector3(r, r * 0.8, r * 0.9), Color.WHITE, _n(5, 3), _n(9, 6), 0.05, rng)
	var origin := Vector3(0.39, 0.65, 0.66)
	var tilt := Basis(Vector3.RIGHT, 0.85)
	for i in 5:
		# A starfish with fat arms.
		var a := i * TAU / 5.0
		var way := tilt * Vector3(cos(a), 0, sin(a))
		kit.rod(origin, origin + way * 0.17, 0.088, 0.066, _n(7, 3), Color("ff8f6b"), false)
		kit.rod(origin + way * 0.17, origin + way * 0.31, 0.066, 0.026, _n(7, 3), Color("ffa983"), not _lean)


static func _brain(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.blob(Vector3(0, 0.19, 0), Vector3(0.79, 0.6, 0.68), Color("a17770"), _n(7, 5), _n(12, 8), 0.03, rng)
	for i in _n(8, 6):
		var a := i * TAU / _n(8, 6)
		var last := Vector3.ZERO
		for j in 11:
			var t := PI * (0.10 + j * 0.060)
			var bend := a + sin(j * 1.9 + i) * 0.20
			var at := Vector3(cos(bend) * sin(t) * 0.81, 0.2 + cos(t) * 0.61, sin(bend) * sin(t) * 0.7)
			if j > 0:
				kit.rod(last, at, 0.062, 0.060, _n(5, 3), CREAM, false)
			last = at


static func _table(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	for i in 3:
		var a := i * 2.4
		var s := 1.0 - i * 0.22
		var at := Vector3(cos(a) * (0.36 + i * 0.07), 0.68 + i * 0.39, sin(a) * (0.36 + i * 0.07))
		kit.rod(Vector3(0, 0.08, 0), at, 0.19, 0.15 * s, _n(7, 4), BASE, false)
		kit.blob(at, Vector3(0.9 * s, 0.13, 0.71 * s), CREAM, _n(5, 4), _n(13, 8), 0.07, rng, Color("a3958c"))
		for j in _n(11, 5):
			# Little fingers all over the plate, tallest round its edge.
			var t := j * 2.4
			var r := sqrt((j + 0.6) / _n(11, 5))
			var edge := at + Vector3(0.76 * cos(t) * s * r, 0.09 - 0.06 * r, 0.60 * sin(t) * s * r)
			kit.rod(edge, edge + Vector3(0.04 * cos(t), 0.10 + 0.06 * r, 0.04 * sin(t)) * s, 0.062, 0.040, _n(5, 3), TIP)


static func _branch(kit: MeshKit) -> void:
	for i in 6:
		var a := i * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		var joint := out * (0.24 + 0.13 * (i % 3)) + Vector3.UP * (0.6 + 0.21 * (i % 3))
		var knee := out * 0.20 + Vector3.UP * joint.y * 0.45
		kit.rod(out * 0.06, knee, 0.17, 0.13, _n(7, 4), BASE, false)
		kit.rod(knee, joint, 0.13, 0.098, _n(7, 4), BASE.lerp(CREAM, 0.5), false)
		kit.blob(joint, Vector3.ONE * 0.100, CREAM, _n(4, 2), _n(7, 4))             # knuckles, or the arms look sawn off
		for j in 3:
			var side := out.rotated(Vector3.UP, (j - 1) * 1.15)
			var fork := joint + side * (0.25 + 0.1 * j) + Vector3.UP * (0.19 + 0.13 * (j % 2))
			var tip := fork + side * 0.07 + Vector3.UP * (0.25 + 0.07 * (i % 2))
			kit.rod(joint, fork, 0.090, 0.066, _n(7, 4), CREAM, false)
			kit.rod(fork, tip, 0.066, 0.050, _n(7, 4), TIP, false)
			kit.blob(tip, Vector3(0.050, 0.062, 0.050), TIP, _n(3, 2), _n(7, 4))


## A sheet of lace that stands across the current: the shader cuts the holes.
static func _fan(kit: FishKit) -> void:
	var hub := Vector3(0, 0.16, 0)
	kit.rod(Vector3(0, -0.1, 0), hub + Vector3(0, 0.12, 0), 0.13, 0.075, 7, BASE)
	kit.fan(hub, Vector3.UP, Vector3.RIGHT, 1.62, 1.12, BASE.lightened(0.1), TIP, 0.0, 9.0, 0.10, 0.16)
	kit.fan(hub + Vector3(0.1, 0.02, 0.06), Vector3(0.35, 1.0, 0.15), Vector3(0.75, -0.26, 0.62), 0.98, 0.95, BASE.lightened(0.1), CREAM, 0.0, 9.0, 0.06, -0.14)


static func _sponge(kit: MeshKit) -> void:
	for i in 5:
		var a := i * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		var bottom := out * 0.12
		var top := out * (0.26 + 0.13 * (i % 3)) + Vector3.UP * (0.58 + 0.24 * (i % 4))
		var r := 0.16 + 0.045 * (i % 3)
		var turn := Basis(Quaternion(Vector3.UP, (top - bottom).normalized()))
		var paint := CREAM.darkened(0.06 * (i % 3))
		var mid := bottom.lerp(top, 0.55) + out * 0.03
		kit.rod(bottom, mid, r * 0.62, r * 1.02, _n(11, 6), paint.lerp(BASE, 0.4), false)
		kit.rod(mid, top, r * 1.02, r * 0.88, _n(11, 6), paint, false)
		# A fat round lip, and dark inside.
		kit.hoop(top, r * 0.84, r * 0.17, TIP, turn, _n(11, 6), _n(6, 3))
		var round_ := _n(11, 6)
		for j in round_:
			var p := turn * Vector3(cos(j * TAU / round_), 0, sin(j * TAU / round_))
			var q := turn * Vector3(cos((j + 1) * TAU / round_), 0, sin((j + 1) * TAU / round_))
			kit.tri_out(top + p * r * 0.74, top + q * r * 0.74, top - turn.y * 0.20, Color("4a2f42"), bottom)


static func _anemone(kit: MeshKit) -> void:
	kit.blob(Vector3(0, 0.12, 0), Vector3(0.42, 0.25, 0.41), BASE, _n(5, 4), _n(9, 6))
	for i in _n(20, 14):
		var a := i * 2.4
		var ring := sqrt((i + 1.0) / _n(20, 14))
		var out := Vector3(cos(a), 0, sin(a))
		var knee := out * (0.12 + 0.34 * ring) + Vector3.UP * (0.50 - 0.14 * ring)
		var tip := knee + out * 0.15 * ring + Vector3.UP * (0.24 - 0.10 * ring)
		kit.rod(out * 0.24 * ring + Vector3.UP * 0.18, knee, 0.062, 0.050, _n(5, 3), CREAM, false)
		kit.rod(knee, tip, 0.050, 0.042, _n(5, 3), TIP, false)
		kit.blob(tip, Vector3.ONE * 0.064, MeshKit.glow(TIP, 0.4), _n(3, 2), _n(6, 4))


static func _clam(kit: MeshKit) -> void:
	const HINGE := Vector3(0, 0.4, -0.57)
	for lid: bool in [false, true]:
		var center := Vector3(0, 0.4, 0.09)
		var shell := center + Vector3.UP * (0.025 if lid else -0.29)
		for i in 16:
			var points := PackedVector3Array()
			for j in 2:
				var a := (i + j) * TAU / 16.0
				var r := 1.0 if (i + j) % 2 == 0 else 0.86
				var p := center + Vector3(cos(a) * 0.91 * r, 0, sin(a) * 0.66 * r)
				p.y += (0.09 + 0.035 * r) if lid else -0.025
				points.append(p)
			var color := Color("eac6a0").darkened(0.19 * (i % 2))
			kit.tri_out(shell, points[0], points[1], color, shell + Vector3.UP * (-1.0 if lid else 1.0))
			kit.tri_out(HINGE + Vector3.UP * (0.005 if lid else -0.045), points[1], points[0],
				Color("e2a4bc"), shell + Vector3.UP * (1.0 if lid else -1.0))
	kit.blob(Vector3(0, 0.22, 0.17), Vector3(0.65, 0.12, 0.43), MeshKit.glow(Color("ef9abb"), 0.26), 3, 8)


static func _urchin(kit: MeshKit) -> void:
	var at := Vector3.UP * 0.29
	kit.blob(at, Vector3(0.27, 0.24, 0.27), Color("534765"), 4, 6)
	for i in 22:
		var a := i * 2.4
		var y := (i % 5) * 0.19 - 0.09
		var ray := Vector3(cos(a), y, sin(a)).normalized()
		kit.rod(at + ray * 0.2, at + ray * (0.38 + 0.12 * (i % 3)), 0.033, 0.007, 3,
			Color("9a789d").lightened(0.1 * (i % 3)), false)


static func _grass(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	for i in _n(9, 7):
		var a := i * 2.4
		var axis := Vector3(cos(a), 0, sin(a))
		var w := axis.cross(Vector3.UP).rotated(Vector3.UP, 0.5) * rng.randf_range(0.045, 0.075)
		var root := axis * rng.randf_range(0.06, 0.40)
		var h := rng.randf_range(0.55, 1.45)
		var c := Color("6fa262").lightened(0.05 * (i % 4))
		var low := root
		var wide := 0.6
		for j in (2 if _lean else 3):
			# Long soft ribbons that hang over at the end.
			var t := (j + 1) / (2.0 if _lean else 3.0)
			var next := root + axis * (0.10 * t + 0.30 * t * t * t) + Vector3.UP * h * (t - 0.16 * t * t * t)
			var then: float = [1.0, 0.85, 0.0][j + int(_lean)]
			var paint := c.darkened(0.26 - 0.20 * j) if then > 0.0 else c.lightened(0.18)
			if then > 0.0:
				kit.fin(low - w * wide, low + w * wide, next + w * then, paint)
				kit.fin(low - w * wide, next + w * then, next - w * then, paint)
			else:
				kit.fin(low - w * wide, low + w * wide, next, paint)
			low = next
			wide = then


static func _carpet(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	for i in 8:
		var a := i * 2.4
		var r := sqrt(i / 8.0)
		var at := Vector3(cos(a) * r, 0.02, sin(a) * r)
		kit.blob(at, Vector3(0.48, rng.randf_range(0.10, 0.21), 0.42),
			Color("86ae5e").lightened(0.055 * (i % 4)), _n(4, 3), _n(8, 6), 0.08, rng, Color("53784f"))


static func _pendant(kit: MeshKit) -> void:
	for i in 6:
		var p := Vector3((i - 2.5) * 0.21, 0.08, sin(i * 2.4) * 0.15)
		var len := 0.57 + (i * 3 % 7) * 0.18
		for j in 4:
			var q := p + Vector3(sin(i + j) * 0.078, -len * 0.25, cos(i + j) * 0.083)
			kit.rod(p, q, 0.043 - j * 0.006, 0.037 - j * 0.006, 4, Color("8cab63"), false)
			var w := Vector3(0.15 - j * 0.025, 0.03, 0.055).rotated(Vector3.UP, i + j)
			kit.fin(p, p.lerp(q, 0.6) + w, q, Color("a6ba79"))
			if (i + j) % 2 == 0:
				kit.blob(q, Vector3.ONE * 0.065, MeshKit.glow(Color("bbfbea"), 0.78), 2, 5)
			p = q


static func _stalks(kit: MeshKit) -> void:
	for i in 7:
		var a := i * 2.4
		var r := Vector3(cos(a), 0, sin(a))
		var knee := r * 0.36 + Vector3.UP * (0.44 + 0.22 * (i % 3))
		var neck := r * 0.59 + Vector3.UP * (0.99 + 0.43 * (i % 4))
		var tip := neck + r * 0.13 - Vector3.UP * 0.13
		kit.rod(r * 0.13, knee, 0.08, 0.062, 4, Color("665e88"), false)
		kit.rod(knee, neck, 0.063, 0.045, 4, Color("9085b3"), false)
		kit.rod(neck, tip, 0.047, 0.03, 4, Color("b6a5d3"), false)
		kit.blob(tip, Vector3(0.12, 0.2, 0.12), MeshKit.glow(CREAM, 0.93), 4, 5)
		kit.blob(knee, Vector3.ONE * 0.067, MeshKit.glow(TIP, 0.6), 2, 5)


static func _bubbles(kit: MeshKit) -> void:
	for i in 6:
		var at := Vector3(cos(i * 2.4) * 0.19, i, sin(i * 2.4) * 0.19)
		kit.blob(at, Vector3.ONE * (0.05 + i % 3 * 0.027),
			MeshKit.glow(Color("a6d9e0"), 0.23), 3, 5, 0.0, null, Color("4e8291"))


static func _vent(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.blob(Vector3(0, 0.18, 0), Vector3(0.7, 0.4, 0.62), Color("6a636c"),
		4, 7, 0.25, rng, Color("403f54"))
	kit.rod(Vector3(0, 0.28, 0), Vector3(0, 0.58, 0), 0.28, 0.23, 6, Color("827689"), false)
	kit.rod(Vector3(0, 0.55, 0), Vector3(0, 0.56, 0), 0.19, 0.18, 6,
		MeshKit.glow(Color("e6a180"), 0.75))
