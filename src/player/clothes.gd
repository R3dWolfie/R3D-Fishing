class_name Clothes
## How everything in Wardrobe.CLOTHES looks. Measured around Critter's body: the belly is
## widest at 0.62, the neck is at 0.95, heads are in head space and legs in leg space.

const WHITE := Color("f8f4ec")
const GOLD := Color("f2c14e")
const DARK := Color("2a2233")


static func put_on(wear: Dictionary, animal: String, body: MeshKit, head: MeshKit, legs: Array[MeshKit], skirt: MeshKit) -> void:
	for slot: String in ["bottom", "feet", "top", "neck", "back", "face", "hat"]:
		if not wear.has(slot):
			continue
		var c := Wardrobe.color(wear[slot][1])
		match slot:
			"top": _top(body, legs, skirt, wear[slot][0], c)
			"bottom": _bottom(body, legs, skirt, wear[slot][0], c, wear.has("top") and wear.top[0] != "short_sweater")
			"feet": _feet(legs, wear[slot][0], c)
			"neck": _neck(body, wear[slot][0], c)
			"back": _back(body, wear[slot][0], c)
			"face": _glasses(head, wear[slot][0], c, animal)
			"hat": _hat(head, wear[slot][0], c, animal)


## Cloth around the body from one height to another, `out` away from it. `flare` widens
## the lower end.
static func _wrap(k: MeshKit, from: float, to: float, out: float, paint: Callable, flare := 0.0, steps := 6) -> void:
	var rings := []
	for i in steps + 1:
		var t := float(i) / steps
		var y := lerpf(from, to, t)
		# Below the belly cloth hangs straight down, it doesn't tuck back in.
		var g := Critter.girth(maxf(y, 0.5))
		rings.append([Vector3(0, y, 0), g.x + out + flare * (1.0 - t), g.y + out + flare * (1.0 - t)])
	Critter.tube(k, rings, 14, paint, true)


## Both sleeves, down to `far` along the arm (1 is the hand).
static func _sleeves(k: MeshKit, far: float, fat: float, c: Color, cuff := Color(0, 0, 0, 0), bands := Color(0, 0, 0, 0)) -> void:
	for arm: Array in [[Vector3(-0.255, 0.845, 0), Vector3(-0.44, 0.51, -0.07)], [Vector3(0.255, 0.845, 0), Vector3(0.38, 0.63, -0.3)]]:
		var end: Vector3 = arm[0].lerp(arm[1], far)
		var steps := 5 if bands.a > 0.0 else 2
		for i in steps:
			k.rod(arm[0].lerp(end, float(i) / steps), arm[0].lerp(end, float(i + 1) / steps), 0.088 + fat, 0.084 + fat * 1.15, 8, bands if bands.a > 0.0 and i % 2 else c)
		if cuff.a > 0.0:
			k.rod(arm[0].lerp(end, 0.86), end + (end - arm[0]).normalized() * 0.012, 0.092 + fat, 0.094 + fat, 8, cuff)


static func _ring(k: MeshKit, y: float, r: Vector2, thick: float, c: Color, sides := 14) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		k.rod(Vector3(sin(a) * r.x, y, cos(a) * r.y), Vector3(sin(b) * r.x, y, cos(b) * r.y), thick, thick, 5, c, false)


static func _bow(k: MeshKit, at: Vector3, size: float, c: Color, turn := Basis.IDENTITY) -> void:
	for s: float in [-1.0, 1.0]:
		k.rod(at, at + turn * Vector3(size * s, size * 0.12, 0), size * 0.16, size * 0.46, 6, c)
		k.rod(at, at + turn * Vector3(size * 0.45 * s, -size * 0.95, 0), size * 0.1, size * 0.2, 4, c.darkened(0.12))
	k.blob(at + turn * Vector3(0, 0, -size * 0.1), Vector3.ONE * size * 0.24, c.darkened(0.15), 4, 6)


static func _heart(k: MeshKit, at: Vector3, size: float, c: Color) -> void:
	for s: float in [-1.0, 1.0]:
		k.blob(at + Vector3(size * 0.34 * s, size * 0.2, 0), Vector3(size * 0.42, size * 0.42, size * 0.24), c, 4, 7)
	k.rod(at + Vector3(0, size * 0.12, 0), at + Vector3(0, -size * 0.72, 0), size * 0.58, 0.0, 7, c)


# ------------------------------------------------------------------ tops

static func _top(k: MeshKit, legs: Array[MeshKit], skirt: MeshKit, id: String, c: Color) -> void:
	var plain := func(i: int, s: int) -> Color: return c.darkened(0.035 * ((i + s) % 2))
	var dark := c.darkened(0.22)
	match id:
		"tshirt":
			_wrap(k, 0.4, 0.95, 0.022, plain)
			_sleeves(k, 0.42, 0.016, c, dark)
			_ring(k, 0.945, Vector2(0.2, 0.175), 0.02, dark)
		"striped_shirt":
			_wrap(k, 0.4, 0.95, 0.022, func(i: int, _s: int) -> Color: return WHITE if i % 2 else c, 0.0, 9)
			_sleeves(k, 0.92, 0.014, c, Color(0, 0, 0, 0), WHITE)
			_ring(k, 0.945, Vector2(0.2, 0.175), 0.02, dark)
		"flannel":
			var line := c.darkened(0.42)
			_wrap(k, 0.36, 0.95, 0.026, func(i: int, s: int) -> Color:
				if s in [0, 13]:
					return c.lightened(0.16)
				return line if i % 3 == 0 and s % 3 == 0 else (dark if i % 3 == 0 or s % 3 == 0 else c), 0.0, 9)
			_sleeves(k, 0.9, 0.018, c, dark, dark)
			for i in 4:
				k.blob(Vector3(0, 0.46 + i * 0.12, -Critter.girth(0.46 + i * 0.12).y - 0.032), Vector3.ONE * 0.014, WHITE, 3, 5)
			for s: float in [-1.0, 1.0]:
				k.fin(Vector3(0.02 * s, 0.93, -0.2), Vector3(0.17 * s, 0.97, -0.14), Vector3(0.13 * s, 0.85, -0.24), c.lightened(0.1))
		"hoodie", "big_hoodie":
			var big := id == "big_hoodie"
			var low := 0.25 if big else 0.4
			_wrap(k, low, 0.95, 0.055 if big else 0.034, plain, 0.05 if big else 0.0)
			_ring(k, low + 0.01, Critter.girth(0.5) + Vector2.ONE * (0.09 if big else 0.02), 0.026, dark)
			_sleeves(k, 1.1 if big else 0.95, 0.044 if big else 0.024, c, dark)
			# The hood lies on the shoulders.
			for i in 7:
				var a := -1.5 + i * 0.5
				k.blob(Vector3(sin(a) * 0.2, 0.95 - cos(a) * 0.015, cos(a) * 0.185 + 0.03), Vector3(0.095, 0.07, 0.085) * (1.15 if big else 1.0), c.darkened(0.06 * (i % 2)), 4, 6)
			Critter.patch(k, 0.5 if big else 0.53, 0.085, 0.62, 0.082 if big else 0.05, dark)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.06 * s, 0.92, -0.24), Vector3(0.07 * s, 0.76, -0.315), 0.011, 0.011, 4, WHITE)
				k.blob(Vector3(0.07 * s, 0.75, -0.32), Vector3.ONE * 0.018, WHITE, 3, 5)
			if big:
				_heart(k, Vector3(0.13, 0.73, -0.3), 0.045, WHITE)
		"short_sweater":
			_wrap(k, 0.6, 0.95, 0.036, func(i: int, s: int) -> Color: return c if s % 2 else c.darkened(0.08 + 0.01 * i), 0.012, 5)
			_ring(k, 0.605, Critter.girth(0.6) + Vector2.ONE * 0.04, 0.028, dark)
			_sleeves(k, 1.02, 0.034, c, dark)
			_ring(k, 0.95, Vector2(0.19, 0.165), 0.04, dark)
		"sailor_top":
			_wrap(k, 0.44, 0.95, 0.024, func(i: int, s: int) -> Color: return WHITE.darkened(0.035 * ((i + s) % 2)))
			_sleeves(k, 0.5, 0.024, WHITE, c)
			_ring(k, 0.45, Critter.girth(0.5) + Vector2.ONE * 0.022, 0.018, c)
			for s: float in [-1.0, 1.0]:
				# The collar: a V in front, a square behind.
				k.fin(Vector3(0.18 * s, 0.965, -0.06), Vector3(0.29 * s, 0.86, -0.12), Vector3(0.0, 0.72, -0.315), c)
				k.fin(Vector3(0.18 * s, 0.965, -0.06), Vector3(0.0, 0.72, -0.315), Vector3(0.05 * s, 0.93, -0.22), c)
				k.fin(Vector3(0.19 * s, 0.96, 0.05), Vector3(0.25 * s, 0.7, 0.29), Vector3(0, 0.7, 0.315), c)
				k.fin(Vector3(0.19 * s, 0.96, 0.05), Vector3(0, 0.7, 0.315), Vector3(0, 0.955, 0.2), c)
				k.rod(Vector3(0.235 * s, 0.725, 0.3), Vector3(0, 0.725, 0.325), 0.008, 0.008, 4, WHITE)
			_bow(k, Vector3(0, 0.72, -0.335), 0.11, Color("e2604f") if c.r < 0.6 else Color("3a5f8f"))
		"raincoat":
			_wrap(k, 0.24, 0.95, 0.042, func(i: int, s: int) -> Color: return c.darkened(0.16) if s in [0, 13] else c.lightened(0.04 * ((i + s) % 2)), 0.08, 7)
			_sleeves(k, 0.95, 0.03, c, dark)
			for i in 4:
				k.blob(Vector3(0.0, 0.36 + i * 0.145, -Critter.girth(maxf(0.36 + i * 0.145, 0.5)).y - 0.07), Vector3.ONE * 0.02, WHITE, 3, 6)
			for i in 6:
				var a := -1.4 + i * 0.56
				k.blob(Vector3(sin(a) * 0.21, 0.96, cos(a) * 0.19 + 0.03), Vector3(0.1, 0.075, 0.09), c.darkened(0.05 * (i % 2)), 4, 6)
		"overalls":
			_wrap(k, 0.3, 0.68, 0.03, plain, 0.0, 5)
			k.blob(Vector3(0, 0.36, 0), Vector3(0.335, 0.17, 0.295), c, 5, 10)
			Critter.patch(k, 0.75, 0.1, 0.62, 0.03, c, true)
			Critter.patch(k, 0.75, 0.05, 0.3, 0.045, dark, true)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.12 * s, 0.82, -0.245), Vector3(0.17 * s, 0.955, -0.05), 0.028, 0.028, 5, c)
				k.rod(Vector3(0.17 * s, 0.955, -0.05), Vector3(0.1 * s, 0.7, 0.29), 0.028, 0.028, 5, c)
				k.blob(Vector3(0.12 * s, 0.82, -0.27), Vector3.ONE * 0.024, GOLD, 3, 6)
			for leg in legs:
				leg.rod(Vector3(0, 0.07, 0), Vector3(0, -0.19, 0), 0.142, 0.13, 8, c)
				leg.rod(Vector3(0, -0.2, 0), Vector3(0, -0.15, 0), 0.142, 0.142, 8, c.lightened(0.2))
		"cafe_apron":
			_wrap(k, 0.4, 0.95, 0.022, func(i: int, s: int) -> Color: return c.darkened(0.035 * ((i + s) % 2)))
			_sleeves(k, 0.4, 0.04, c, WHITE)
			_shorts(k, legs, dark, 0.03)
			_wrap(skirt, 0.3, 0.52, 0.045, plain, 0.12, 3)
			# The white part in front, with a frill around it.
			for i in 5:
				var a0 := -0.75 + i * 0.3
				var a1 := a0 + 0.3
				var low := 0.335 - 0.03 * cos(a0 + 0.15)
				var p := Vector3(sin(a0) * 0.36, 0.53, -cos(a0) * 0.325)
				var q := Vector3(sin(a1) * 0.36, 0.53, -cos(a1) * 0.325)
				var r := Vector3(sin(a1) * 0.47, low, -cos(a1) * 0.435)
				var w := Vector3(sin(a0) * 0.47, low, -cos(a0) * 0.435)
				skirt.fin(p, q, r, WHITE)
				skirt.fin(p, r, w, WHITE)
				skirt.blob((r + w) * 0.5, Vector3(0.075, 0.035, 0.03), WHITE.darkened(0.05), 3, 6)
			Critter.patch(k, 0.69, 0.155, 0.6, 0.04, WHITE, true)
			for s: float in [-1.0, 1.0]:
				for i in 3:
					k.blob(Vector3((0.17 + 0.02 * i) * s, 0.83 + 0.055 * i, -0.2 + 0.085 * i), Vector3(0.05, 0.045, 0.045), WHITE.darkened(0.04 * i), 3, 6)
			_bow(k, Vector3(0, 0.56, 0.345), 0.2, WHITE)
		"fish_sweater":
			_wrap(k, 0.38, 0.95, 0.034, func(i: int, s: int) -> Color: return c.lightened(0.3) if i in [1, 6] and s % 2 else c.darkened(0.06 * (s % 2)), 0.01, 8)
			_sleeves(k, 0.98, 0.03, c, c.lightened(0.25))
			_ring(k, 0.95, Vector2(0.19, 0.165), 0.036, c.lightened(0.25))
			k.blob(Vector3(-0.02, 0.66, -0.31), Vector3(0.115, 0.07, 0.03), WHITE, 4, 9)
			k.fin(Vector3(0.07, 0.66, -0.325), Vector3(0.165, 0.73, -0.3), Vector3(0.165, 0.59, -0.3), WHITE)
			k.blob(Vector3(-0.085, 0.675, -0.335), Vector3.ONE * 0.013, DARK, 3, 5)
		"suit":
			_wrap(k, 0.36, 0.95, 0.028, func(i: int, s: int) -> Color: return c.darkened(0.04 * ((i + s) % 2)))
			_sleeves(k, 0.94, 0.02, c, WHITE)
			k.fin(Vector3(-0.1, 0.945, -0.21), Vector3(0.1, 0.945, -0.21), Vector3(0, 0.62, -0.318), WHITE)
			for s: float in [-1.0, 1.0]:
				k.fin(Vector3(0.1 * s, 0.95, -0.2), Vector3(0.19 * s, 0.82, -0.25), Vector3(0, 0.6, -0.33), c.lightened(0.14))
			k.rod(Vector3(0, 0.9, -0.255), Vector3(0, 0.66, -0.33), 0.018, 0.036, 5, Color("8f2f45") if c.r < 0.5 else DARK)
			for i in 2:
				k.blob(Vector3(0, 0.46 + i * 0.09, -0.305), Vector3.ONE * 0.016, GOLD, 3, 6)


# ------------------------------------------------------------------ bottoms

static func _shorts(k: MeshKit, legs: Array[MeshKit], c: Color, length: float, fat := 0.0) -> void:
	_wrap(k, 0.28, 0.5, 0.016 + fat, func(i: int, s: int) -> Color: return c.darkened(0.035 * ((i + s) % 2)), 0.0, 3)
	k.blob(Vector3(0, 0.4, 0), Vector3(0.318 + fat, 0.2, 0.28 + fat), c.darkened(0.04), 5, 10)
	for leg in legs:
		leg.rod(Vector3(0, 0.06, 0), Vector3(0, -length, 0), 0.135 + fat, 0.128 + fat, 8, c)


static func _skirt(k: MeshKit, low: float, flare: float, sides: int, paint: Callable, pleat := 0.0, steps := 4) -> void:
	var rings := []
	for i in steps + 1:
		var t := float(i) / steps
		rings.append([lerpf(0.52, low, t), Critter.girth(0.5) + Vector2.ONE * (0.028 + flare * pow(t, 0.8)), pleat * t])
	for i in steps:
		for s in sides:
			var point := func(ring: Array, n: int) -> Vector3:
				var a := TAU * n / sides
				var out: float = ring[2] if n % 2 else -ring[2]
				return Vector3(sin(a) * (ring[1].x + out), ring[0], -cos(a) * (ring[1].y + out))
			var c: Color = paint.call(i, s)
			k.fin(point.call(rings[i], s), point.call(rings[i], s + 1), point.call(rings[i + 1], s + 1), c)
			k.fin(point.call(rings[i], s), point.call(rings[i + 1], s + 1), point.call(rings[i + 1], s), c)


static func _bottom(k: MeshKit, legs: Array[MeshKit], skirt: MeshKit, id: String, c: Color, under_a_top: bool) -> void:
	var dark := c.darkened(0.25)
	match id:
		"shorts":
			_shorts(k, legs, c, 0.09)
		"swim_trunks":
			_shorts(k, legs, c, 0.1, 0.008)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.335 * s, 0.5, 0), Vector3(0.335 * s, 0.29, 0), 0.024, 0.024, 4, WHITE)
				k.rod(Vector3(0.0, 0.48, -0.3), Vector3(0.04 * s, 0.4, -0.315), 0.01, 0.008, 4, WHITE)
		"jeans":
			_shorts(k, legs, c, 0.2)
			for leg in legs:
				leg.rod(Vector3(0, -0.225, 0), Vector3(0, -0.165, 0), 0.142, 0.138, 8, c.lightened(0.28))
			if not under_a_top:
				_ring(k, 0.495, Critter.girth(0.5) + Vector2.ONE * 0.02, 0.022, Color("7a5638"))
				k.box(Vector3(0, 0.495, -0.305), Vector3(0.05, 0.05, 0.02), GOLD)
		"cargo_pants":
			_shorts(k, legs, c, 0.21, 0.014)
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				legs[i].box(Vector3(0.14 * s, -0.06, 0), Vector3(0.05, 0.1, 0.13), dark)
				legs[i].box(Vector3(0.15 * s, -0.025, 0), Vector3(0.05, 0.03, 0.14), c.lightened(0.1))
			if not under_a_top:
				_ring(k, 0.495, Critter.girth(0.5) + Vector2.ONE * 0.034, 0.02, dark)
		"pleated_skirt":
			_shorts(k, legs, dark, 0.03)
			_skirt(skirt, 0.265, 0.15, 28, func(i: int, s: int) -> Color: return WHITE if i == 2 else (c if s % 2 else c.darkened(0.13)), 0.018, 5)
			_ring(k, 0.52, Critter.girth(0.52) + Vector2.ONE * 0.02, 0.02, dark)
		"plaid_skirt":
			_shorts(k, legs, dark, 0.03)
			_skirt(skirt, 0.255, 0.14, 28, func(i: int, s: int) -> Color:
				var across := i in [1, 4]
				var down := s % 4 == 0
				return GOLD.lerp(c, 0.35) if across and down else (c.darkened(0.4) if across or down else c.darkened(0.05 * (s % 2))), 0.012, 6)
			_ring(k, 0.52, Critter.girth(0.52) + Vector2.ONE * 0.02, 0.02, c.darkened(0.4))
		"long_skirt":
			_shorts(k, legs, dark, 0.03)
			_skirt(skirt, 0.09, 0.15, 20, func(i: int, s: int) -> Color: return c.lightened(0.2) if i == 5 else c.darkened(0.07 * (s % 2) + 0.02 * i), 0.01, 7)
			_ring(k, 0.52, Critter.girth(0.52) + Vector2.ONE * 0.02, 0.022, dark)
		"tutu":
			_shorts(k, legs, c, 0.03)
			for layer in 4:
				var y := 0.5 - layer * 0.035
				var n := 22
				for s in n:
					var a := TAU * s / n + layer * 0.1
					var b := TAU * (s + 1) / n + layer * 0.1
					var g := Critter.girth(0.5)
					var r := 0.23 - 0.02 * layer
					var tone := c.lightened(0.28 - 0.07 * layer)
					var p := Vector3(sin(a) * g.x, y, cos(a) * g.y)
					var q := Vector3(sin(b) * g.x, y, cos(b) * g.y)
					var u := Vector3(sin(a) * (g.x + r), y + (0.03 if s % 2 else -0.035) - 0.02 * layer, cos(a) * (g.y + r))
					var v := Vector3(sin(b) * (g.x + r), y + (-0.035 if s % 2 else 0.03) - 0.02 * layer, cos(b) * (g.y + r))
					skirt.fin(p, q, v, tone)
					skirt.fin(p, v, u, tone.darkened(0.05))
			_ring(k, 0.51, Critter.girth(0.51) + Vector2.ONE * 0.02, 0.026, c.darkened(0.12))


# ------------------------------------------------------------------ feet

static func _sock(leg: MeshKit, up: float, fat: float, stripes: Array, foot: Color) -> void:
	var n := stripes.size()
	for i in n:
		var y0 := lerpf(-0.25, up, float(i) / n)
		var y1 := lerpf(-0.25, up, float(i + 1) / n)
		leg.rod(Vector3(0, y0, 0), Vector3(0, y1 + 0.002, 0), 0.106 + fat, 0.11 + fat, 9, stripes[i])
	leg.blob(Vector3(0, -0.282, -0.055), Vector3(0.118, 0.067, 0.165), foot, 4, 9)


static func _shoe(leg: MeshKit, c: Color, sole: Color, high: float) -> void:
	leg.blob(Vector3(0, -0.262, -0.055), Vector3(0.125, 0.085, 0.172), c, 5, 9)
	leg.blob(Vector3(0, -0.31, -0.058), Vector3(0.132, 0.032, 0.183), sole, 4, 10)
	if high > -0.2:
		leg.rod(Vector3(0, -0.27, 0), Vector3(0, high, 0), 0.118, 0.128, 9, c)


static func _feet(legs: Array[MeshKit], id: String, c: Color) -> void:
	var dark := c.darkened(0.25)
	for leg in legs:
		match id:
			"sneakers":
				_shoe(leg, c, WHITE if c.get_luminance() < 0.75 else Color("8d8a94"), -0.2)
				leg.blob(Vector3(0, -0.262, -0.2), Vector3(0.085, 0.05, 0.045), WHITE.darkened(0.06), 4, 8)
				for i in 3:
					leg.box(Vector3(0, -0.188 - i * 0.016, -0.1 - i * 0.03), Vector3(0.1, 0.014, 0.02), WHITE if c.get_luminance() < 0.75 else DARK)
			"boots":
				_shoe(leg, c, DARK, -0.1)
				leg.rod(Vector3(0, -0.125, 0), Vector3(0, -0.085, 0), 0.138, 0.14, 9, c.lightened(0.25))
				for i in 3:
					leg.box(Vector3(0, -0.15 - i * 0.035, -0.125 - i * 0.012), Vector3(0.075, 0.012, 0.02), GOLD)
			"rain_boots":
				_shoe(leg, c, dark, -0.06)
				leg.rod(Vector3(0, -0.08, 0), Vector3(0, -0.045, 0), 0.137, 0.141, 9, WHITE)
				leg.blob(Vector3(-0.05, -0.23, -0.185), Vector3(0.03, 0.02, 0.02), MeshKit.glow(Color.WHITE, 0.3), 3, 5)
			"slippers":
				leg.blob(Vector3(0, -0.265, -0.07), Vector3(0.135, 0.085, 0.185), c, 5, 9)
				for s: float in [-1.0, 1.0]:
					leg.rod(Vector3(0.045 * s, -0.2, -0.13), Vector3(0.075 * s, -0.08, -0.1), 0.028, 0.022, 5, c.lightened(0.15))
					leg.blob(Vector3(0.05 * s, -0.235, -0.225), Vector3.ONE * 0.015, DARK, 3, 5)
				leg.blob(Vector3(0, -0.262, -0.252), Vector3(0.02, 0.015, 0.012), Color("f2a3ad"), 3, 5)
			"knee_socks":
				_sock(leg, -0.06, 0.006, [c, c, c, c, dark, c, dark], c)
			"long_socks":
				var other := WHITE if c.get_luminance() < 0.8 else Color("f4a6c0")
				_sock(leg, 0.06, 0.008, [c, other, c, other, c, other, c, other, c], c)
				leg.rod(Vector3(0, 0.045, 0), Vector3(0, 0.07, 0), 0.128, 0.128, 9, c.darkened(0.12))
			"leg_warmers":
				for i in 6:
					var y := -0.235 + i * 0.034
					leg.rod(Vector3(0, y, 0), Vector3(0, y + 0.034, 0), 0.136 if i % 2 else 0.146, 0.146 if i % 2 else 0.136, 10, c if i % 2 else c.darkened(0.08))


# ------------------------------------------------------------------ necks

static func _neck(k: MeshKit, id: String, c: Color) -> void:
	var r := Vector2(0.235, 0.21)
	var dark := c.darkened(0.2)
	match id:
		"scarf":
			_ring(k, 0.955, r, 0.062, c, 11)
			_ring(k, 0.985, r * 0.96, 0.045, c.darkened(0.08), 11)
			k.rod(Vector3(0.11, 0.93, -0.22), Vector3(0.15, 0.66, -0.33), 0.055, 0.07, 5, c)
			for i in 3:
				k.rod(Vector3(0.11 + i * 0.035, 0.67, -0.33), Vector3(0.105 + i * 0.045, 0.6, -0.335), 0.014, 0.01, 4, dark)
		"bandana":
			_ring(k, 0.95, r, 0.034, c)
			for s: float in [-1.0, 1.0]:
				k.fin(Vector3(0.22 * s, 0.955, -0.12), Vector3(0, 0.95, -0.25), Vector3(0, 0.71, -0.325), c if s > 0.0 else dark)
				k.rod(Vector3(0, 0.95, 0.22), Vector3(0.1 * s, 0.87, 0.31), 0.02, 0.035, 4, dark)
			for p: Array in [[-0.06, 0.88], [0.06, 0.88], [0.0, 0.8]]:
				k.blob(Vector3(p[0], p[1], -0.285 + (p[1] - 0.8) * -0.35 + 0.02), Vector3(0.015, 0.015, 0.012), WHITE, 3, 5)
		"bow_tie":
			_ring(k, 0.95, r * 0.95, 0.02, dark)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0, 0.93, -0.24), Vector3(0.12 * s, 0.93, -0.235), 0.02, 0.062, 5, c)
			k.blob(Vector3(0, 0.93, -0.255), Vector3.ONE * 0.03, dark, 4, 6)
		"bell_ribbon":
			_ring(k, 0.95, r, 0.032, c)
			k.blob(Vector3(0, 0.895, -0.255), Vector3.ONE * 0.05, GOLD, 5, 8)
			k.box(Vector3(0, 0.878, -0.3), Vector3(0.06, 0.01, 0.02), DARK)
			_bow(k, Vector3(0, 0.95, 0.23), 0.11, c)
		"heart_choker":
			_ring(k, 0.95, r * 0.97, 0.022, c)
			_heart(k, Vector3(0, 0.9, -0.25), 0.05, Color("e2604f") if c.r < 0.7 else DARK)
		"shell_necklace":
			for i in 14:
				var a := TAU * i / 14.0
				k.blob(Vector3(sin(a) * 0.25, 0.94 - 0.045 * maxf(0.0, cos(a)), -cos(a) * 0.235), Vector3.ONE * 0.026, c if i % 2 else WHITE, 3, 6)
			for i in 5:
				var a := -1.0 + i * 0.4
				k.fin(Vector3(0, 0.845, -0.285), Vector3(sin(a) * 0.065, 0.845 + cos(a) * 0.085, -0.29), Vector3(sin(a + 0.4) * 0.065, 0.845 + cos(a + 0.4) * 0.085, -0.29), Color("f9c0c8") if i % 2 else WHITE)


# ------------------------------------------------------------------ backs

static func _back(k: MeshKit, id: String, c: Color) -> void:
	var dark := c.darkened(0.22)
	match id:
		"backpack":
			k.blob(Vector3(0, 0.67, 0.35), Vector3(0.22, 0.25, 0.14), c, 6, 9)
			k.blob(Vector3(0, 0.57, 0.46), Vector3(0.15, 0.11, 0.07), dark, 4, 8)
			k.rod(Vector3(-0.14, 0.89, 0.36), Vector3(0.14, 0.89, 0.36), 0.065, 0.065, 7, Color("8fb58a"))
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.16 * s, 0.94, 0.12), Vector3(0.2 * s, 0.84, -0.22), 0.028, 0.028, 5, dark)
				k.rod(Vector3(0.2 * s, 0.84, -0.22), Vector3(0.27 * s, 0.56, -0.16), 0.028, 0.028, 5, dark)
			k.blob(Vector3(0, 0.575, 0.53), Vector3.ONE * 0.022, GOLD, 3, 6)
		"cape":
			for i in 7:
				var x0 := -0.5 + i / 7.0
				var x1 := x0 + 1.0 / 7.0
				for j in 4:
					var point := func(x: float, t: float) -> Vector3:
						return Vector3(x * (0.42 + 0.42 * t), 0.95 - 0.82 * t, 0.215 + 0.17 * sin(t * 1.9) + 0.05 * cos(x * 12.0) * t - absf(x) * 0.14 * (1.0 - t))
					var tone := c if i % 2 else c.darkened(0.09)
					var t0 := j / 4.0
					var t1 := (j + 1) / 4.0
					k.fin(point.call(x0, t0), point.call(x1, t0), point.call(x1, t1), tone)
					k.fin(point.call(x0, t0), point.call(x1, t1), point.call(x0, t1), tone)
			_ring(k, 0.95, Vector2(0.23, 0.205), 0.034, dark)
			k.blob(Vector3(0, 0.94, -0.22), Vector3.ONE * 0.036, GOLD, 4, 7)
		"fish_bag":
			# A fish nearly as big as you, on a strap.
			var rings := [[-0.42, 0.04], [-0.3, 0.14], [-0.05, 0.19], [0.2, 0.12], [0.36, 0.04]]
			var lean := Basis(Vector3.BACK, 0.5)
			for i in 4:
				k.rod(Vector3(0, 0.68, 0.38) + lean * Vector3(0, -rings[i][0], 0), Vector3(0, 0.68, 0.38) + lean * Vector3(0, -rings[i + 1][0], 0), rings[i][1], rings[i + 1][1], 9, c.darkened(0.05 * (i % 2)))
			for s: float in [-1.0, 1.0]:
				k.fin(Vector3(0, 0.68, 0.38) + lean * Vector3(0, -0.34, 0), Vector3(0, 0.68, 0.38) + lean * Vector3(0.15 * s, -0.56, 0), Vector3(0, 0.68, 0.38) + lean * Vector3(0, -0.45, 0), dark)
				k.blob(Vector3(0, 0.68, 0.38) + lean * Vector3(0.1 * s, 0.31, 0.045), Vector3(0.04, 0.04, 0.03), WHITE, 4, 7)
				k.blob(Vector3(0, 0.68, 0.38) + lean * Vector3(0.11 * s, 0.31, 0.07), Vector3.ONE * 0.02, DARK, 3, 6)
			k.rod(Vector3(0.2, 0.93, 0.1), Vector3(0.05, 0.72, -0.315), 0.026, 0.026, 5, Color("7a5638"))
			k.rod(Vector3(0.05, 0.72, -0.315), Vector3(-0.28, 0.48, -0.12), 0.026, 0.026, 5, Color("7a5638"))
		"leaf_wings", "moth_wings", "light_wings":
			for s: float in [-1.0, 1.0]:
				var up := Vector3(0.05 * s, 0.8, 0.27)
				var low := Vector3(0.05 * s, 0.68, 0.28)
				match id:
					"leaf_wings":
						_petal(k, up, Vector3(0.62 * s, 1.14, 0.46), 0.17, c, c.darkened(0.22), c.lightened(0.35))
						_petal(k, low, Vector3(0.46 * s, 0.36, 0.44), 0.13, c.darkened(0.08), c.darkened(0.28), c.lightened(0.3))
					"moth_wings":
						var brown := Color("6b4630")
						_petal(k, up, Vector3(0.64 * s, 1.08, 0.46), 0.25, c, brown, c.darkened(0.12))
						_petal(k, low, Vector3(0.44 * s, 0.32, 0.44), 0.19, c.darkened(0.06), brown, c.darkened(0.16))
						for spot: Array in [[up.lerp(Vector3(0.64 * s, 1.08, 0.46), 0.6), 1.0], [low.lerp(Vector3(0.44 * s, 0.32, 0.44), 0.6), 0.75]]:
							for ring: Array in [[0.085, 0.012, brown], [0.06, 0.016, GOLD], [0.032, 0.02, DARK]]:
								var n := Vector3(-0.3 * s, 0, 1).normalized()
								k.rod(spot[0] - n * ring[1], spot[0] + n * ring[1], ring[0] * spot[1], ring[0] * spot[1], 9, ring[2])
					"light_wings":
						var main := MeshKit.glow(c.lightened(0.25), 0.55)
						var edge := MeshKit.glow(Color.WHITE, 0.9)
						_petal(k, up, Vector3(0.7 * s, 1.12, 0.48), 0.085, main, edge, edge)
						_petal(k, up.lerp(low, 0.5), Vector3(0.7 * s, 0.8, 0.5), 0.075, main, edge, edge)
						_petal(k, low, Vector3(0.5 * s, 0.46, 0.46), 0.06, main, edge, edge)


## A flat wing shaped like a petal, with an edge and a vein in other colours.
static func _petal(k: MeshKit, root: Vector3, tip: Vector3, wide: float, c: Color, edge: Color, vein: Color) -> void:
	var along := tip - root
	var side := along.cross(Vector3(0, 0, 1)).normalized()
	var n := 8
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var w0 := wide * sin(PI * pow(t0, 1.25)) + 0.015 * (1.0 - t0)
		var w1 := wide * sin(PI * pow(t1, 1.25)) + 0.015 * (1.0 - t1)
		var p := root + along * t0
		var q := root + along * t1
		for s: float in [-1.0, 1.0]:
			for band: Array in [[0.0, 0.74, c.darkened(0.05 * (i % 2))], [0.74, 1.0, edge]]:
				var a: Vector3 = p + side * s * w0 * band[0]
				var b: Vector3 = q + side * s * w1 * band[0]
				var d: Vector3 = q + side * s * w1 * band[1]
				var e: Vector3 = p + side * s * w0 * band[1]
				k.fin(a, b, d, band[2])
				k.fin(a, d, e, band[2])
	k.rod(root, root + along * 0.86, 0.012, 0.004, 4, vein)


# ------------------------------------------------------------------ faces

static func _glasses(k: MeshKit, id: String, c: Color, animal: String) -> void:
	var at := Vector3(0.15, 0.275, -0.335)
	match animal:
		"rhino": at = Vector3(0.2, 0.3, -0.3)
		"sheep": at = Vector3(0.13, 0.25, -0.34)
		"human": at = Vector3(0.125, 0.255, -0.31)
	var frame := func(r: float) -> void:
		for s: float in [-1.0, 1.0]:
			for i in 10:
				var a := TAU * i / 10.0
				var b := TAU * (i + 1) / 10.0
				var p := Vector3(at.x * s, at.y, at.z)
				k.rod(p + Vector3(cos(a) * r, sin(a) * r, 0), p + Vector3(cos(b) * r, sin(b) * r, 0), 0.012, 0.012, 4, c, false)
			k.rod(Vector3((at.x + r) * s, at.y + 0.01, at.z), Vector3(0.335 * s, at.y + 0.04, 0.02), 0.011, 0.011, 4, c)
		k.rod(Vector3(-at.x + r, at.y + 0.01, at.z), Vector3(at.x - r, at.y + 0.01, at.z), 0.011, 0.011, 4, c)
	match id:
		"round_glasses":
			frame.call(0.098)
		"sunglasses", "heart_glasses", "star_glasses":
			for s: float in [-1.0, 1.0]:
				var p := Vector3(at.x * s, at.y, at.z)
				if id == "sunglasses":
					k.blob(p, Vector3(0.11, 0.08, 0.022), c, 4, 8)
					k.blob(p + Vector3(-0.035, 0.028, -0.02), Vector3(0.025, 0.014, 0.008), MeshKit.glow(Color.WHITE, 0.4), 3, 5)
				elif id == "heart_glasses":
					_heart(k, p + Vector3(0, 0.02, 0), 0.13, c)
					k.blob(p + Vector3(-0.04, 0.055, -0.035), Vector3(0.02, 0.014, 0.008), MeshKit.glow(Color.WHITE, 0.4), 3, 5)
				else:
					for i in 5:
						var a := TAU * i / 5.0 + PI / 2
						for z: float in [-0.018, 0.018]:
							for turn: float in [0.63, -0.63]:
								k.fin(p + Vector3(cos(a), sin(a), 0) * 0.125, p + Vector3(cos(a + turn) * 0.058, sin(a + turn) * 0.058, 0), p + Vector3(0, 0, z), c.lightened(0.08 if turn > 0.0 else 0.0))
				k.rod(Vector3((at.x + 0.08) * s, at.y + 0.02, at.z), Vector3(0.335 * s, at.y + 0.04, 0.02), 0.011, 0.011, 4, c.darkened(0.2))
			k.rod(Vector3(-at.x + 0.08, at.y + 0.015, at.z), Vector3(at.x - 0.08, at.y + 0.015, at.z), 0.012, 0.012, 4, c.darkened(0.2))
		"eye_patch":
			k.blob(Vector3(at.x, at.y, at.z + 0.01), Vector3(0.085, 0.095, 0.03), c, 4, 8)
			k.rod(Vector3(at.x + 0.06, at.y + 0.05, at.z + 0.02), Vector3(0.33, 0.38, 0.05), 0.014, 0.014, 4, c)
			k.rod(Vector3(at.x - 0.05, at.y + 0.06, at.z + 0.01), Vector3(-0.16, 0.47, -0.2), 0.014, 0.014, 4, c)
			k.rod(Vector3(-0.16, 0.47, -0.2), Vector3(-0.32, 0.42, 0.05), 0.014, 0.014, 4, c)
		"blush":
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3((at.x + 0.075) * s, at.y - 0.115, at.z + 0.085), Vector3(0.062, 0.034, 0.045), c, 4, 8)
				for i in 2:
					k.box(Vector3((at.x + 0.06 + i * 0.032) * s, at.y - 0.112, at.z + 0.035 + 0.012 * i), Vector3(0.011, 0.035, 0.012), c.darkened(0.18), Basis(Vector3.BACK, -0.3))
		"goggles":
			for s: float in [-1.0, 1.0]:
				var p := Vector3(0.125 * s, 0.43, -0.265)
				k.rod(p + Vector3(0, -0.01, 0.03), p + Vector3(0, 0.03, -0.045), 0.105, 0.095, 10, Color("7a5638"))
				k.rod(p + Vector3(0, 0.028, -0.04), p + Vector3(0, 0.034, -0.052), 0.074, 0.07, 10, MeshKit.glow(c, 0.25))
				k.rod(Vector3(0.21 * s, 0.44, -0.22), Vector3(0.34 * s, 0.38, 0.06), 0.028, 0.028, 4, DARK)
		"monocle":
			for i in 12:
				var a := TAU * i / 12.0
				var b := TAU * (i + 1) / 12.0
				var p := Vector3(at.x, at.y, at.z)
				k.rod(p + Vector3(cos(a), sin(a), 0) * 0.1, p + Vector3(cos(b), sin(b), 0) * 0.1, 0.013, 0.013, 4, c, false)
			for i in 5:
				k.blob(Vector3(at.x + 0.1 + 0.012 * i, at.y - 0.08 - 0.045 * i, at.z + 0.02 + 0.02 * i), Vector3.ONE * 0.011, c, 3, 5)


# ------------------------------------------------------------------ hats

static func _hat(k: MeshKit, id: String, c: Color, animal: String) -> void:
	var dark := c.darkened(0.22)
	# Wool and manes are higher than bare heads.
	var up := 0.05 if animal == "sheep" else (0.02 if animal == "human" else 0.0)
	var top := Vector3(0, 0.47 + up, 0)
	var dome := func(r: float, high: float, at: Vector3, paint: Callable) -> void:
		var rings := []
		for i in 5:
			var t := i / 4.0
			rings.append([at + Vector3(0, high * sin(t * PI / 2), 0), r * cos(t * PI / 2) + 0.004, r * cos(t * PI / 2) + 0.004])
		Critter.tube(k, rings, 12, paint)
	var brim := func(at: Vector3, r0: float, r1: float, droop: float, paint: Callable) -> void:
		Critter.tube(k, [[at, r0, r0], [at + Vector3(0, -droop, 0), r1, r1]], 14, paint, true)
	var plain := func(i: int, s: int) -> Color: return c.darkened(0.04 * ((i + s) % 2))
	match id:
		"cap":
			dome.call(0.265, 0.2, top - Vector3(0, 0.03, 0), func(_i: int, s: int) -> Color: return WHITE if s in [0, 11] else plain.call(0, s))
			k.blob(top + Vector3(0, -0.015, -0.3), Vector3(0.18, 0.022, 0.15), dark, 4, 10)
			k.blob(top + Vector3(0, 0.175, 0), Vector3.ONE * 0.025, dark, 3, 6)
		"straw_hat":
			dome.call(0.23, 0.2, top, func(i: int, s: int) -> Color: return Color("8f2f45") if i == 0 else c.darkened(0.06 * ((i + s) % 2)))
			brim.call(top + Vector3(0, 0.005, 0), 0.22, 0.46, 0.045, func(_i: int, s: int) -> Color: return c.darkened(0.08 * (s % 2)))
		"beanie":
			dome.call(0.285, 0.24, top - Vector3(0, 0.03, 0), func(_i: int, s: int) -> Color: return c if s % 2 else c.darkened(0.1))
			for i in 12:
				var a := TAU * i / 12.0
				var b := TAU * (i + 1) / 12.0
				k.rod(top + Vector3(sin(a) * 0.285, -0.02, cos(a) * 0.285), top + Vector3(sin(b) * 0.285, -0.02, cos(b) * 0.285), 0.045, 0.045, 5, dark, false)
			k.blob(top + Vector3(0, 0.25, 0), Vector3.ONE * 0.075, WHITE, 4, 7)
		"beret":
			k.blob(top + Vector3(0.04, 0.06, 0.02), Vector3(0.31, 0.085, 0.29), c, 5, 11)
			k.rod(top + Vector3(0.05, 0.13, 0.02), top + Vector3(0.07, 0.19, 0.02), 0.014, 0.008, 4, dark)
		"big_bow":
			_bow(k, top + Vector3(0.0, 0.1, 0.02), 0.2, c)
		"flower_crown":
			for i in 11:
				var a := TAU * i / 11.0
				var p := top + Vector3(sin(a) * 0.275, 0.005 + 0.015 * (i % 2), cos(a) * 0.26)
				k.rod(p, top + Vector3(sin(a + 0.57) * 0.275, 0.0, cos(a + 0.57) * 0.26), 0.018, 0.018, 4, Color("5f9c48"), false)
				var petal: Color = [c, WHITE, c.lightened(0.25)][i % 3]
				for j in 5:
					var b := TAU * j / 5.0
					k.blob(p + Vector3(cos(b) * 0.034, 0.03 + sin(b) * 0.034, 0).rotated(Vector3.UP, a + PI), Vector3(0.026, 0.026, 0.018), petal, 3, 5)
				k.blob(p + Vector3(sin(a) * 0.014, 0.03, cos(a) * 0.014), Vector3.ONE * 0.02, GOLD, 3, 5)
		"frog_hat":
			dome.call(0.29, 0.2, top - Vector3(0, 0.03, 0), plain)
			_ring_at(k, top - Vector3(0, 0.03, 0), 0.285, 0.026, dark)
			for s: float in [-1.0, 1.0]:
				k.blob(top + Vector3(0.12 * s, 0.17, -0.13), Vector3.ONE * 0.075, c, 5, 8)
				k.blob(top + Vector3(0.125 * s, 0.18, -0.175), Vector3(0.05, 0.05, 0.035), WHITE, 4, 7)
				k.blob(top + Vector3(0.125 * s, 0.18, -0.205), Vector3(0.024, 0.03, 0.016), DARK, 3, 6)
				k.blob(top + Vector3(0.17 * s, 0.055, -0.225), Vector3(0.035, 0.02, 0.02), Color("f2a3ad"), 3, 6)
			k.box(top + Vector3(0, 0.07, -0.262), Vector3(0.13, 0.014, 0.02), dark)
		"headphones":
			var w := 0.12 if animal == "sheep" else (0.05 if animal == "lion" else 0.0)
			for i in 9:
				var a := -1.45 + i * 0.3222
				var b := a + 0.3222
				k.rod(Vector3(sin(a) * (0.375 + w), 0.24 + cos(a) * (0.34 + w), 0.02), Vector3(sin(b) * (0.375 + w), 0.24 + cos(b) * (0.34 + w), 0.02), 0.026, 0.026, 5, dark, false)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.34 * s, 0.26, 0.02), Vector3((0.43 + w) * s, 0.26, 0.02), 0.1, 0.085, 9, c)
				k.rod(Vector3((0.43 + w) * s, 0.26, 0.02), Vector3((0.44 + w) * s, 0.26, 0.02), 0.05, 0.045, 8, MeshKit.glow(WHITE, 0.4))
		"bucket_hat":
			Critter.tube(k, [[top - Vector3(0, 0.02, 0), 0.29, 0.28], [top + Vector3(0, 0.15, 0), 0.23, 0.22], [top + Vector3(0, 0.16, 0), 0.0, 0.0]], 12, plain)
			brim.call(top - Vector3(0, 0.015, 0), 0.28, 0.4, 0.085, func(_i: int, s: int) -> Color: return dark if s % 2 else c.darkened(0.14))
			# A fly and a hook in the band.
			k.rod(top + Vector3(0.14, 0.05, -0.255), top + Vector3(0.21, 0.08, -0.225), 0.012, 0.004, 4, Color("c8ccd4"))
			k.blob(top + Vector3(0.13, 0.05, -0.265), Vector3(0.03, 0.018, 0.018), Color("e2604f"), 3, 6)
			k.fin(top + Vector3(0.13, 0.05, -0.27), top + Vector3(0.1, 0.12, -0.28), top + Vector3(0.16, 0.12, -0.27), GOLD)
		"party_hat":
			k.rod(top + Vector3(0, 0.0, 0), top + Vector3(0.03, 0.42, 0.02), 0.17, 0.01, 10, c)
			for i in 9:
				var t := 0.08 + i * 0.09
				var a := i * 2.4
				var r := 0.17 * (1.0 - t) + 0.012
				k.blob(top + Vector3(sin(a) * r + 0.03 * t, 0.42 * t, cos(a) * r), Vector3.ONE * 0.024, [WHITE, GOLD, Color("f4a6c0")][i % 3], 3, 5)
			k.blob(top + Vector3(0.03, 0.44, 0.02), Vector3.ONE * 0.055, WHITE, 4, 7)
		"witch_hat":
			brim.call(top + Vector3(0, 0.0, 0), 0.2, 0.47, 0.03, func(_i: int, s: int) -> Color: return c.darkened(0.06 * (s % 2)))
			k.rod(top - Vector3(0, 0.01, 0), top + Vector3(0.0, 0.22, 0.03), 0.245, 0.15, 10, c)
			k.rod(top + Vector3(0, 0.22, 0.03), top + Vector3(0.05, 0.41, 0.09), 0.15, 0.07, 9, c.darkened(0.04))
			k.rod(top + Vector3(0.05, 0.41, 0.09), top + Vector3(0.19, 0.49, 0.15), 0.07, 0.005, 7, c.darkened(0.08))
			k.rod(top + Vector3(0, 0.005, 0), top + Vector3(0, 0.06, 0.008), 0.253, 0.235, 10, Color("a77bd1"))
			k.box(top + Vector3(0, 0.035, -0.245), Vector3(0.075, 0.065, 0.03), GOLD)
		"pirate_hat":
			dome.call(0.25, 0.16, top - Vector3(0, 0.01, 0), plain)
			for s: float in [-1.0, 1.0]:
				k.fin(top + Vector3(0.36 * s, 0.03, -0.16), top + Vector3(0, -0.02, -0.29), top + Vector3(0, 0.3, -0.24), c)
				k.fin(top + Vector3(0.36 * s, 0.03, -0.16), top + Vector3(0, 0.3, -0.24), top + Vector3(0.22 * s, 0.22, -0.2), c.darkened(0.06))
				k.fin(top + Vector3(0.36 * s, 0.03, -0.16), top + Vector3(0, -0.01, 0.29), top + Vector3(0.12 * s, 0.18, 0.24), dark)
				k.rod(top + Vector3(0.36 * s, 0.035, -0.165), top + Vector3(0.22 * s, 0.225, -0.205), 0.014, 0.014, 4, GOLD)
				k.rod(top + Vector3(0.22 * s, 0.225, -0.205), top + Vector3(0, 0.305, -0.245), 0.014, 0.014, 4, GOLD)
				k.blob(top + Vector3(0.028 * s, 0.135, -0.285), Vector3(0.018, 0.02, 0.012), DARK, 3, 5)
				k.rod(top + Vector3(-0.08 * s, 0.03, -0.29), top + Vector3(0.08 * s, 0.085, -0.28), 0.014, 0.014, 4, WHITE)
			k.blob(top + Vector3(0, 0.125, -0.265), Vector3(0.058, 0.055, 0.025), WHITE, 4, 8)
		"lantern_hat":
			dome.call(0.28, 0.2, top - Vector3(0, 0.03, 0), plain)
			_ring_at(k, top - Vector3(0, 0.03, 0), 0.28, 0.026, dark)
			var arm := [top + Vector3(0, 0.16, -0.06), top + Vector3(0, 0.32, -0.12), top + Vector3(0, 0.38, -0.28), top + Vector3(0, 0.31, -0.4)]
			for i in 3:
				k.rod(arm[i], arm[i + 1], 0.02, 0.016, 5, dark)
			k.blob(top + Vector3(0, 0.24, -0.41), Vector3.ONE * 0.07, MeshKit.glow(Color("7dffcf"), 1.0), 5, 8)
		"diving_helmet":
			# Open in front, so the face is still there.
			for i in 11:
				var a := 0.62 + i * (TAU - 1.24) / 11.0
				var b := a + (TAU - 1.24) / 11.0
				for j in 5:
					var t0 := -0.18 + j * 0.2
					var t1 := t0 + 0.2
					var point := func(u: float, t: float) -> Vector3:
						var r := 0.44 * cos(clampf(t - 0.2, 0.0, 1.0) * PI / 2)
						return Vector3(sin(u) * r, 0.16 + 0.48 * sin(t * PI / 2 * 0.98) + up, -cos(u) * r)
					var tone := c.darkened(0.07 * ((i + j) % 2))
					k.fin(point.call(a, t0), point.call(b, t0), point.call(b, t1), tone)
					k.fin(point.call(a, t0), point.call(b, t1), point.call(a, t1), tone)
			for i in 14:
				var a := TAU * i / 14.0
				var b := TAU * (i + 1) / 14.0
				k.rod(Vector3(sin(a) * 0.27, 0.27 + cos(a) * 0.25, -0.37), Vector3(sin(b) * 0.27, 0.27 + cos(b) * 0.25, -0.37), 0.03, 0.03, 5, GOLD, false)
				if i % 2 == 0:
					k.blob(Vector3(sin(a) * 0.27, 0.27 + cos(a) * 0.25, -0.4), Vector3.ONE * 0.022, dark, 3, 5)
			_ring_at(k, Vector3(0, 0.0, 0), 0.36, 0.045, GOLD)
			k.rod(Vector3(0, 0.62 + up, 0.06), Vector3(0, 0.72 + up, 0.08), 0.05, 0.05, 7, GOLD)
		"manta_hood":
			dome.call(0.3, 0.2, top - Vector3(0, 0.03, 0), plain)
			for s: float in [-1.0, 1.0]:
				FishMesh.blade(k, top + Vector3(0.2 * s, 0.08, -0.14), top + Vector3(0.2 * s, 0.04, 0.16), top + Vector3(0.58 * s, -0.1, 0.06), Vector3(0.05 * s, 0.11, 0), c, WHITE, 5)
				k.rod(top + Vector3(0.1 * s, 0.06, -0.27), top + Vector3(0.13 * s, 0.08, -0.38), 0.035, 0.008, 5, dark)
				k.blob(top + Vector3(0.17 * s, 0.075, -0.225), Vector3.ONE * 0.028, WHITE, 4, 6)
				k.blob(top + Vector3(0.175 * s, 0.075, -0.25), Vector3.ONE * 0.015, DARK, 3, 5)
				k.blob(top + Vector3(0.1 * s, 0.15, 0.02), Vector3(0.06, 0.035, 0.1), WHITE, 4, 7)
			k.rod(top + Vector3(0, 0.03, 0.27), top + Vector3(0, -0.06, 0.62), 0.03, 0.006, 5, dark)
		"crown":
			for i in 10:
				var a := TAU * i / 10.0
				var b := TAU * (i + 1) / 10.0
				var m := (a + b) * 0.5
				var p := top + Vector3(sin(a) * 0.2, 0.0, cos(a) * 0.2)
				var q := top + Vector3(sin(b) * 0.2, 0.0, cos(b) * 0.2)
				var lift := Vector3(0, 0.085, 0)
				k.fin(p, q, q + lift, c)
				k.fin(p, q + lift, p + lift, c)
				k.fin(p + lift, q + lift, top + Vector3(sin(m) * 0.215, 0.2, cos(m) * 0.215), c.lightened(0.12))
				k.blob(top + Vector3(sin(m) * 0.215, 0.205, cos(m) * 0.215), Vector3.ONE * 0.02, WHITE, 3, 5)
				k.blob(top + Vector3(sin(m) * 0.205, 0.045, cos(m) * 0.205), Vector3.ONE * 0.024, [Color("e2604f"), Color("5a9bd4"), Color("7fb34f")][i % 3], 3, 6)


static func _ring_at(k: MeshKit, at: Vector3, r: float, thick: float, c: Color) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		k.rod(at + Vector3(sin(a) * r, 0, cos(a) * r), at + Vector3(sin(b) * r, 0, cos(b) * r), thick, thick, 5, c, false)
