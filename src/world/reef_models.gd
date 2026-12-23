class_name ReefModels
extends RefCounted
## Shared silhouettes for the reef. Instance colour changes their palette.

enum Kind { BOULDER, BRAIN, TABLE, BRANCH, FAN, SPONGE, ANEMONE, CLAM, URCHIN,
	GRASS, CARPET, PENDANT, STALKS, BUBBLES, VENT, ARCH }

const CREAM := Color("fff1d5")
const BASE := Color("b99588")
const TIP := Color("fff9ed")


static func make(kind: Kind, rng: RandomNumberGenerator) -> ArrayMesh:
	var kit := MeshKit.new()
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
	return kit.commit()


static func _boulder(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.blob(Vector3(0, 0.15, 0), Vector3(1.22, 0.9, 0.96), Color("87a257"),
		5, 7, 0.18, rng, Color("77717c"))
	for i in 3:
		var at := Vector3(-0.57 + i * 0.51, 0.74 - 0.2 * (i % 2), 0.15 - i * 0.12)
		kit.blob(at, Vector3(0.39, 0.23, 0.35), Color("99af62"), 3, 6, 0.14, rng, Color("5d864d"))
	var origin := Vector3(0.39, 0.65, 0.62)
	var tilt := Basis(Vector3.RIGHT, 0.85)
	for i in 10:
		var a := i * TAU / 10.0
		var b := (i + 1) * TAU / 10.0
		var p := Vector3(cos(a), 0, sin(a)) * (0.29 if i % 2 == 0 else 0.105)
		var q := Vector3(cos(b), 0, sin(b)) * (0.29 if i % 2 == 1 else 0.105)
		kit.tri_out(origin + tilt * p, origin + tilt * q, origin + tilt * Vector3(0, 0.1, 0),
			Color("ff9571").darkened(0.14 * (i % 2)), origin - tilt.y)


static func _brain(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.blob(Vector3(0, 0.19, 0), Vector3(0.79, 0.6, 0.68), Color("a17770"), 5, 9, 0.04, rng)
	for i in 7:
		var a := i * TAU / 7.0
		var last := Vector3.ZERO
		for j in 9:
			var t := PI * (0.12 + j * 0.073)
			var bend := a + sin(j * 1.9 + i) * 0.16
			var at := Vector3(cos(bend) * sin(t) * 0.81, 0.2 + cos(t) * 0.6, sin(bend) * sin(t) * 0.7)
			if j > 0:
				kit.rod(last, at, 0.067, 0.065, 4, CREAM, false)
			last = at


static func _table(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	for i in 3:
		var a := i * 2.4
		var s := 1.0 - i * 0.22
		var at := Vector3(cos(a) * (0.36 + i * 0.07), 0.68 + i * 0.39, sin(a) * (0.36 + i * 0.07))
		kit.rod(Vector3(0, 0.08, 0), at, 0.19, 0.13 * s, 5, BASE)
		kit.blob(at, Vector3(0.9 * s, 0.14, 0.71 * s), CREAM, 4, 8, 0.18, rng, Color("bbb0a4"))
		for j in 6:
			var t := j * TAU / 6.0
			var edge := at + Vector3(0.74 * cos(t) * s, 0.065, 0.57 * sin(t) * s)
			kit.rod(edge, edge + Vector3(0, 0.13 * s, 0), 0.06, 0.035, 4, TIP)


static func _branch(kit: MeshKit) -> void:
	for i in 6:
		var a := i * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		var joint := out * (0.24 + 0.13 * (i % 3)) + Vector3.UP * (0.6 + 0.21 * (i % 3))
		kit.rod(out * 0.08, joint, 0.15, 0.09, 6, BASE, false)
		kit.blob(joint, Vector3.ONE * 0.105, CREAM, 4, 6)             # knuckles, or the arms look sawn off
		for j in 3:
			var side := out.rotated(Vector3.UP, (j - 1) * 1.15)
			var fork := joint + side * (0.25 + 0.1 * j) + Vector3.UP * (0.19 + 0.13 * (j % 2))
			var tip := fork + side * 0.07 + Vector3.UP * (0.25 + 0.07 * (i % 2))
			kit.rod(joint, fork, 0.08, 0.054, 5, CREAM, false)
			kit.rod(fork, tip, 0.056, 0.042, 5, TIP, false)
			kit.blob(tip, Vector3(0.047, 0.055, 0.047), TIP, 3, 5)


static func _fan(kit: MeshKit) -> void:
	var hub := Vector3(0, 0.33, 0)
	kit.rod(Vector3.ZERO, hub, 0.16, 0.09, 5, BASE)
	var last := PackedVector3Array()
	for i in 11:
		var a := lerpf(-1.4, 1.4, i / 10.0)
		var ray := Vector3(sin(a), cos(a), 0.19 * cos(a * 2.0))
		var points := PackedVector3Array([hub])
		for j in range(1, 5):
			var at := hub + ray * j * (0.35 + 0.025 * sin(i * 2.9))
			at.z += 0.055 * sin(i * 2.1 + j)
			kit.rod(points[-1], at, 0.053 - j * 0.007, 0.047 - j * 0.007, 4, TIP, false)
			points.append(at)
			if i > 0:
				kit.rod(last[j], at, 0.025, 0.022, 4, CREAM, false)
				if j > 1 and (i + j) % 3 != 0:
					kit.fin(last[j - 1], at, points[j - 1], BASE)
					kit.fin(last[j - 1], last[j], at, CREAM.darkened(0.14))
		last = points


static func _sponge(kit: MeshKit) -> void:
	for i in 5:
		var a := i * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		var bottom := out * 0.12
		var top := out * (0.26 + 0.13 * (i % 3)) + Vector3.UP * (0.58 + 0.24 * (i % 4))
		var r := 0.16 + 0.045 * (i % 3)
		var turn := Basis(Quaternion(Vector3.UP, (top - bottom).normalized()))
		kit.rod(bottom, top, r * 0.62, r, 7, CREAM.darkened(0.06 * (i % 3)), false)
		for j in 7:
			var p := turn * Vector3(cos(j * TAU / 7), 0, sin(j * TAU / 7))
			var q := turn * Vector3(cos((j + 1) * TAU / 7), 0, sin((j + 1) * TAU / 7))
			kit.quad_out(top + p * r, top + q * r, top + q * r * 0.64, top + p * r * 0.64, TIP, bottom)
			var pit := top - turn.y * 0.24
			kit.tri_out(top + p * r * 0.64, top + q * r * 0.64, pit, Color("423041"), bottom)


static func _anemone(kit: MeshKit) -> void:
	kit.blob(Vector3(0, 0.13, 0), Vector3(0.45, 0.27, 0.44), BASE, 4, 7)
	for i in 14:
		var a := i * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		var knee := out * (0.35 + 0.09 * (i % 3)) + Vector3.UP * (0.4 + 0.07 * (i % 4))
		var tip := knee + out * 0.16 + Vector3.UP * 0.18
		kit.rod(out * 0.18 + Vector3.UP * 0.18, knee, 0.07, 0.048, 4, CREAM, false)
		kit.rod(knee, tip, 0.049, 0.033, 4, TIP, false)
		kit.blob(tip, Vector3.ONE * 0.066, MeshKit.glow(TIP, 0.5), 2, 5)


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
	for i in 8:
		var a := i * 2.4
		var axis := Vector3(cos(a), 0, sin(a))
		var w := axis.cross(Vector3.UP) * rng.randf_range(0.05, 0.105)
		var root := axis * rng.randf_range(0.08, 0.45)
		var h := rng.randf_range(0.44, 1.28)
		var knee := root + axis * 0.19 + Vector3.UP * h * 0.54
		var tip := knee + axis * 0.28 + Vector3.UP * h * 0.46
		var c := Color("77aa68").lightened(0.055 * (i % 4))
		kit.fin(root - w * 0.58, root + w * 0.58, knee + w, c.darkened(0.16))
		kit.fin(root - w * 0.58, knee + w, knee - w, c)
		kit.fin(knee - w, knee + w, tip, c.lightened(0.15))


static func _carpet(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	for i in 8:
		var a := i * 2.4
		var r := sqrt(i / 8.0)
		var at := Vector3(cos(a) * r, 0.035, sin(a) * r)
		kit.blob(at, Vector3(0.52, rng.randf_range(0.08, 0.19), 0.44),
			Color("81aa5a").lightened(0.055 * (i % 4)), 3, 6, 0.19, rng, Color("53784f"))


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
