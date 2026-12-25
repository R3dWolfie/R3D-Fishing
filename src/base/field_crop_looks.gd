class_name FieldCropLooks
## Sweetcorn, radishes and kale in the bed, and in the hand.

const STALK := Color("86ad4f")
const CORN_LEAF := Color("6fa650")
const HUSK := Color("a8c86a")
const KERNEL := Color("f6cf4f")
const SILK := Color("e2b25e")
const RADISH := Color("e5506b")
const RADISH_TIP := Color("fbeef0")
const RADISH_LEAF := Color("75b052")
const KALE := Color("3f8a62")
const KALE_VEIN := Color("8f6aa0")


## Garden: the plant at `step` 0 to 4. False for crops that aren't ours.
static func crop(k: MeshKit, id: String, step: int) -> bool:
	match id:
		"sweetcorn":
			_corn(k, step)
		"radish":
			_radish(k, step)
		"kale":
			_kale(k, step)
		"melon":
			_melon(k, step)
		_:
			return false
	return true


## A tall stalk with long arching leaves. The tassel and silky cobs come in late summer.
static func _corn(k: MeshKit, step: int) -> void:
	var s: float = [0.22, 0.45, 0.74, 0.93, 1.0][step]
	var ripe := step == 4
	var tall := 0.98 * s
	var top := Vector3(0.02, tall, -0.01)
	k.rod(Vector3.ZERO, top * 0.5, 0.032 * s + 0.006, 0.026 * s + 0.005, 7, STALK.darkened(0.06))
	k.rod(top * 0.5, top, 0.026 * s + 0.005, 0.012, 7, STALK)
	k.blob(Vector3(0, 0.01, 0), Vector3(0.05, 0.022, 0.05) * (s + 0.3), STALK.darkened(0.18), 4, 8)
	var leaves := 3 + step * 2
	for i in leaves:
		var a := i * 2.6
		var high := 0.12 + 0.72 * float(i) / leaves
		_strap(k, top * high, a, (0.34 - 0.12 * high) * s + 0.06, 0.042 * s + 0.01, CORN_LEAF.lightened(0.05 * (i % 3)))
	if step >= 3:
		for i in 5:
			var a := i * TAU / 5.0
			var tip := top + Vector3(cos(a) * 0.07, 0.11 + 0.02 * (i % 2), sin(a) * 0.07)
			k.rod(top, tip, 0.008, 0.004, 4, SILK.lightened(0.15) if ripe else HUSK)
	if step >= 2:
		var cobs := 1 if step == 2 else 2
		for i in cobs:
			var side := -1.0 if i == 0 else 1.0
			var foot := top * (0.42 + 0.14 * i)
			var out := Vector3(side * 0.07, 0.17, 0.05 * side) * (0.6 if step == 2 else 1.0)
			_cob(k, foot, foot + out, step, side)


static func _cob(k: MeshKit, foot: Vector3, tip: Vector3, step: int, side: float) -> void:
	var middle := foot.lerp(tip, 0.5)
	var long := tip - foot
	var fat := 0.034 if step == 2 else 0.048
	var shell := Soft.new()
	var turn := Basis(Vector3.BACK, -side * 0.42)
	shell.ball(middle, Vector3(fat, long.length() * 0.56, fat), HUSK if step < 4 else HUSK.lightened(0.1), turn, 6)
	if step == 4:
		# The husk opens a little and the golden kernels peek out.
		shell.ball(middle + Vector3(side * 0.012, 0.01, 0.018), Vector3(fat * 0.86, long.length() * 0.48, fat * 0.86), KERNEL, turn, 6)
		for j in 3:
			var a := side * 0.9 + j * 0.7
			shell.drop(foot + long * 0.15, middle + Vector3(cos(a) * 0.05, -0.02, sin(a) * 0.05), 0.03, 0.012, HUSK.darkened(0.04), true)
	GardenLooks._merge(k, shell)
	for j in 4:
		var a := j * 1.6
		k.rod(tip, tip + Vector3(cos(a) * 0.03, 0.035, sin(a) * 0.03), 0.006, 0.003, 4, SILK if step >= 3 else HUSK.lightened(0.12))


## A long leaf that arches up and then droops at the tip.
static func _strap(k: MeshKit, foot: Vector3, angle: float, length_: float, width: float, color: Color) -> void:
	var out := Vector3(cos(angle), 0, sin(angle))
	var across := out.cross(Vector3.UP) * width
	var bend := foot + out * length_ * 0.45 + Vector3.UP * length_ * 0.32
	var droop := foot + out * length_ * 0.8 + Vector3.UP * length_ * 0.2
	var tip := foot + out * length_ + Vector3.UP * length_ * 0.02
	k.fin(foot - across * 0.5, bend - across, bend + across, color)
	k.fin(foot - across * 0.5, bend + across, foot + across * 0.5, color.darkened(0.04))
	k.fin(bend - across, droop - across * 0.7, droop + across * 0.7, color.lightened(0.04))
	k.fin(bend - across, droop + across * 0.7, bend + across, color.lightened(0.04))
	k.fin(droop - across * 0.7, tip, droop + across * 0.7, color.lightened(0.08))


## A low rosette of round leaves, with fat pink roots showing at the shoulders.
static func _radish(k: MeshKit, step: int) -> void:
	var s: float = [0.3, 0.55, 0.8, 0.95, 1.0][step]
	var ripe := step == 4
	var leaves := 3 + step
	for i in leaves:
		var a := i * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		var stem_top := out * 0.07 * s + Vector3.UP * (0.12 + 0.03 * (i % 2)) * s
		GardenLooks._stem(k, Vector3.UP * 0.01, stem_top, 0.009, RADISH.lerp(RADISH_LEAF, 0.55))
		var shell := Soft.new()
		shell.ball(stem_top + out * 0.05 * s + Vector3.UP * 0.01, Vector3(0.055, 0.018, 0.075) * (s + 0.15), RADISH_LEAF.lightened(0.05 * (i % 3)), Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.3), 5)
		GardenLooks._merge(k, shell)
	if step >= 2:
		var roots := 1 if step == 2 else 2
		for i in roots:
			var at := Vector3(0.035 * (i * 2 - 1), 0.015, 0.02 * i) if roots > 1 else Vector3(0, 0.01, 0)
			var r := (0.032 if step == 2 else (0.05 if not ripe else 0.06))
			var shell := Soft.new()
			shell.ball(at + Vector3.UP * r * 0.35, Vector3(r, r * 0.9, r), RADISH, Basis.IDENTITY, 7)
			shell.ball(at + Vector3.UP * (r * 0.82), Vector3(r * 0.55, r * 0.2, r * 0.55), RADISH.lightened(0.18), Basis.IDENTITY, 5)
			GardenLooks._merge(k, shell)


## Frilly blue-green leaves round a short fat stem, a little purple in the veins.
static func _kale(k: MeshKit, step: int) -> void:
	var s: float = [0.28, 0.5, 0.76, 0.93, 1.0][step]
	var ripe := step == 4
	var stem := Vector3(0, 0.12 * s, 0)
	k.rod(Vector3.ZERO, stem, 0.03 * s + 0.008, 0.024 * s + 0.006, 7, KALE.lightened(0.25))
	var leaves := 4 + step * 2
	for i in leaves:
		var a := i * 2.4
		var high := float(i) / leaves
		var out := Vector3(cos(a), 0, sin(a))
		var foot := stem * (0.4 + 0.6 * high)
		var reach := (0.16 - 0.06 * high) * s + 0.03
		var tip := foot + out * reach + Vector3.UP * (0.1 + 0.12 * high) * s
		var tint := KALE.lightened(0.05 * (i % 3)).lerp(KALE_VEIN, 0.25 if ripe and i % 3 == 0 else 0.0)
		var shell := Soft.new()
		shell.ball(foot.lerp(tip, 0.55), Vector3(0.06, 0.018, reach * 0.62) * (0.8 + 0.2 * s), tint, Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, -0.75 - 0.4 * high), 5)
		# A curled, ruffled tip makes it kale rather than lettuce.
		shell.ball(tip + Vector3.UP * 0.01, Vector3(0.05, 0.03, 0.04) * (0.7 + 0.3 * s), tint.lightened(0.1), Basis(Vector3.UP, -a), 5)
		GardenLooks._merge(k, shell)
		k.rod(foot, tip, 0.006, 0.003, 4, KALE_VEIN.lightened(0.2))


## Broad leaves on a creeping stalk, and one big striped melon among them.
static func _melon(k: MeshKit, step: int) -> void:
	var s: float = [0.24, 0.5, 0.78, 0.94, 1.0][step]
	OwnPlantLooks._leaves(k, "melon", s, 0.0 if step < 3 else 0.14)
	if step == 2:
		GardenLooks._bloom(k, Vector3(0.05, 0.11, 0.05), 0.05, Color("f6d35e"), Color("e0a23c"), 5)
	elif step >= 3:
		var r := 0.105 if step == 3 else 0.18
		var heap := OwnPlantLooks.Heap.new()
		var g := {"base": "melon", "shape": 0, "color": 0, "color2": 0, "pattern": 0, "quirk": 0}
		var at := Vector3(0.02, r * 0.86, 0.02)
		var ends := OwnPlantLooks._body(heap, g, at, r, Basis(Vector3.BACK, -0.12), 0.45 if step == 3 else 1.0)
		var soft := Soft.new()
		OwnPlantLooks._crown(k, soft, g, ends[0], r, ends[1])
		GardenLooks._merge(k, soft)
		k.verts.append_array(heap.verts)
		k.norms.append_array(heap.norms)
		k.cols.append_array(heap.cols)


## Pack and hand: false for items that aren't ours.
static func item(k: MeshKit, id: String) -> bool:
	match id:
		"sweetcorn":
			for i in 2:
				var foot := Vector3(-0.12 + 0.24 * i, -0.36, 0.04 * i)
				var tip := foot + Vector3(0.05 - 0.1 * i, 0.72, 0)
				var shell := Soft.new()
				var middle := foot.lerp(tip, 0.5)
				var lean := Basis(Vector3.BACK, -0.07 + 0.14 * i)
				shell.ball(middle, Vector3(0.13, 0.36, 0.13), KERNEL, lean, 8)
				for j in 4:
					var a := j * TAU / 4.0 + i
					shell.drop(foot, middle + Vector3(cos(a) * 0.12, -0.05, sin(a) * 0.12), 0.1, 0.03, HUSK.lightened(0.04 * j), true)
				GardenLooks._merge(k, shell)
				for j in 4:
					k.rod(tip, tip + Vector3(cos(j * 1.6) * 0.07, 0.08, sin(j * 1.6) * 0.07), 0.012, 0.006, 4, SILK)
		"radish":
			for i in 3:
				var at := Vector3(-0.22 + 0.22 * i, -0.18 + 0.06 * (i % 2), 0.08 * (i % 2))
				var shell := Soft.new()
				shell.ball(at, Vector3(0.17, 0.16, 0.17), RADISH.lightened(0.04 * i), Basis.IDENTITY, 8)
				shell.drop(at - Vector3.UP * 0.12, at - Vector3(0, 0.28, 0), 0.04, 0.04, RADISH_TIP)
				for j in 3:
					var a := j * 2.1 + i
					shell.ball(at + Vector3(cos(a) * 0.08, 0.3, sin(a) * 0.08), Vector3(0.07, 0.11, 0.025), RADISH_LEAF, Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.4), 5)
				GardenLooks._merge(k, shell)
				k.rod(at + Vector3.UP * 0.12, at + Vector3.UP * 0.24, 0.02, 0.012, 5, RADISH_LEAF.darkened(0.1))
		"kale":
			var shell := Soft.new()
			for i in 5:
				var a := i * TAU / 5.0
				var out := Vector3(cos(a), 0, sin(a))
				shell.ball(out * 0.14 + Vector3.UP * 0.08, Vector3(0.14, 0.05, 0.26), KALE.lightened(0.06 * (i % 2)), Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, -0.8), 6)
				for j in 3:
					shell.ball(out * (0.12 + j * 0.09) + Vector3.UP * (0.13 + j * 0.06), Vector3.ONE * 0.06, KALE.lightened(0.12), Basis.IDENTITY, 4)
			shell.ball(Vector3(0, -0.12, 0), Vector3(0.07, 0.2, 0.07), KALE.lightened(0.3), Basis.IDENTITY, 6)
			GardenLooks._merge(k, shell)
		"melon":
			# One whole, and a slice of the inside in front of it.
			var heap := OwnPlantLooks.Heap.new()
			var g := {"base": "melon", "shape": 0, "color": 0, "color2": 0, "pattern": 0, "quirk": 0}
			var ends := OwnPlantLooks._body(heap, g, Vector3(-0.06, 0.02, -0.08), 0.40)
			var shell := Soft.new()
			OwnPlantLooks._crown(k, shell, g, ends[0], 0.34, ends[1])
			GardenLooks._merge(k, shell)
			k.verts.append_array(heap.verts)
			k.norms.append_array(heap.norms)
			k.cols.append_array(heap.cols)
			_slice(k, Vector3(0.17, -0.20, 0.30), 0.25)
		"seed_sweetcorn", "seed_radish", "seed_kale", "seed_melon":
			var c: Color = {"seed_sweetcorn": KERNEL, "seed_radish": RADISH, "seed_kale": KALE, "seed_melon": Color("e8586a")}[id]
			k.blob(Vector3(0, -0.05, 0), Vector3(0.29, 0.38, 0.125), Color("e1c79e"), 7, 10)
			k.rod(Vector3(0, 0.22, 0), Vector3(0, 0.27, 0), 0.20, 0.182, 9, Color("ba935f"))
			GardenLooks._bloom(k, Vector3(0, 0, 0.13), 0.12, c, c.darkened(0.2), 5)
		_:
			return false
	return true


## A slice standing on its rind: green, a pale line, red with a few dark seeds.
static func _slice(k: MeshKit, at: Vector3, r: float) -> void:
	var turn := Basis(Vector3.UP, 0.35)
	for layer: Array in [[1.0, 0.060, Color("4f9a45")], [0.93, 0.0625, Color("e9f3c8")], [0.86, 0.065, Color("ee5a68")]]:
		for i in 12:
			var a := PI + PI * i / 12.0
			var b := PI + PI * (i + 1) / 12.0
			var p := Vector3(cos(a), sin(a), 0) * r * float(layer[0])
			var q := Vector3(cos(b), sin(b), 0) * r * float(layer[0])
			var deep := Vector3(0, 0, r * float(layer[1]) * 4.0)
			var inside := at + turn * Vector3(0, -r * 0.3, 0)
			k.tri_out(at + turn * deep, at + turn * (p + deep), at + turn * (q + deep), layer[2], inside)
			k.tri_out(at - turn * deep, at + turn * (p - deep), at + turn * (q - deep), layer[2], inside)
			k.quad_out(at + turn * (p + deep), at + turn * (q + deep), at + turn * (q - deep), at + turn * (p - deep), layer[2], inside)
		var end := r * float(layer[0])
		var deep := Vector3(0, r * (1.0 - float(layer[0])) * 0.03, r * float(layer[1]) * 4.0)
		var back := Vector3(0, deep.y * 2.0, 0) - deep
		k.quad_out(at + turn * (Vector3(-end, 0, 0) + deep), at + turn * (Vector3(end, 0, 0) + deep), at + turn * (Vector3(end, 0, 0) + back), at + turn * (Vector3(-end, 0, 0) + back), layer[2], at + turn * Vector3(0, -r * 0.3, 0))
	for i in 5:
		var a := PI * (1.16 + 0.17 * i)
		for side: float in [-1.0, 1.0]:
			k.blob(at + turn * Vector3(cos(a) * r * 0.58, sin(a) * r * 0.58, side * r * 0.275), Vector3(0.10, 0.14, 0.04) * r * 0.55, Color("3a2430"), 4, 7)
