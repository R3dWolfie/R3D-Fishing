class_name Clothes
## How everything in Wardrobe.CLOTHES looks. Cloth lies on the Figure underneath, so it
## fits slim and round people alike. Arms, legs and the head have kits of their own.

const WHITE := Color("f8f4ec")
const GOLD := Color("f2c14e")
const DARK := Color("2b2230")
const LEATHER := Color("8a5f3f")


static func put_on(wear: Dictionary, look: Dictionary, fig: Figure, kits: Dictionary) -> void:
	for slot: String in ["bottom", "feet", "top", "hands", "neck", "back", "face", "hat"]:
		if not wear.has(slot):
			continue
		var named: String = wear[slot][0]
		var id: String = Wardrobe.CLOTHES.get(named, {}).get("cut", IsleClothes.CUTS.get(named, FindLooks.CUTS.get(named, named)))
		var c := Wardrobe.color(wear[slot][1])
		var marks := CritterLife.marks(kits)
		match slot:
			"top":
				if id == "overalls" and look.animal == "human":
					_wrap(kits.torso, fig, 0.35, 0.64, 0.013, func(_i: int, _j: int) -> Color: return WHITE)
					_sleeves(kits, fig, 0.45, 0.012, WHITE)
				_top(kits, fig, id, c)
			"bottom": _bottom(kits, fig, id, c, wear.has("top") and wear.top[0] != "short_sweater")
			"feet": _feet([kits.leg0, kits.leg1], id, c)
			"hands": _hands([kits.arm0, kits.arm1], fig, id, c)
			"neck": _neck(kits.torso, fig, id, c)
			"back": _back(kits.back, fig, id, c, 0.09 if wear.get("bottom", [""])[0] in ["pleated_skirt", "plaid_skirt", "long_skirt", "tutu"] else 0.0)
			"face": _glasses(kits.face, fig, look, id, c)
			"hat": _hat(kits.face, fig, look, id, c)
		IsleClothes.trim(named, c, fig, kits)
		FindLooks.trim(named, fig, kits)
		NeighbourPeople.trim(named, c, fig, kits)
		BeeWear.trim(named, c, fig, kits, look)
		CoupleLooks.trim(named, c, fig, kits)
		LegendLooks.trim(named, c, fig, kits)
		CritterLife.let_hang(slot, id, kits, marks)
	kits.skirt.hang(0, CritterLife.Hangs.SKIRT)


## Cloth around the body between two heights, `out` away from it, wider below with `flare`.
static func _wrap(k: Soft, fig: Figure, from: float, to: float, out: float, paint: Callable, flare := 0.0, steps := 7, inside := true) -> void:
	var rows: Array = []
	for i in steps + 1:
		var t := float(i) / steps
		var row: Array[Vector3] = []
		for j in 22:
			row.append(fig.body_at(TAU * (j + 0.5) / 22.0, lerpf(from, to, t), out + flare * pow(1.0 - t, 1.4), 0.31))
		rows.append(row)
	k.sheet(rows, paint, Figure.MIDDLE, true, inside)


static func _hem(k: Soft, fig: Figure, y: float, out: float, thick: float, c: Color) -> void:
	k.ring(Vector3(0, y, 0), fig.girth(maxf(y, 0.31)) + Vector2.ONE * out, thick, c)


## Down both arms, `far` 1 is the wrist.
static func _sleeves(kits: Dictionary, fig: Figure, far: float, fat: float, c: Color, cuff := Color(0, 0, 0, 0), bands := Color(0, 0, 0, 0)) -> void:
	for i in 2:
		var k: Soft = kits["arm%d" % i]
		var end := fig.hands[i] * far
		k.ball(Vector3.ZERO, Vector3.ONE * (0.09 + fat), c, Basis.IDENTITY, 7)
		var steps := 4 if bands.a > 0.0 else 1
		for j in steps:
			k.limb(end * (float(j) / steps), end * (float(j + 1) / steps), 0.09 + fat, 0.088 + fat * 1.2, bands if bands.a > 0.0 and j % 2 else c, false)
		if cuff.a > 0.0:
			k.limb(end - end.normalized() * 0.035, end + end.normalized() * 0.012, 0.094 + fat * 1.2, 0.094 + fat * 1.2, cuff, false)


static func _button(k: Soft, fig: Figure, a: float, y: float, out: float, c: Color, size := 0.016) -> void:
	k.ball(fig.body_at(a, y, out, 0.31), Vector3(size, size, size * 0.7), c, Basis.IDENTITY, 5)


static func _patch(k: Soft, fig: Figure, at: Vector2, size: Vector2, out: float, c: Color, shape := Soft.OVAL, turn := 0.0) -> void:
	k.stamp(func(a: float, y: float) -> Vector3: return fig.body_at(a, y, out, 0.31) if y < Figure.MIDDLE.y else fig.on_body(a, y, out, true), at, size, c, Figure.MIDDLE, shape, turn)


# ------------------------------------------------------------------ tops

static func _top(kits: Dictionary, fig: Figure, id: String, c: Color) -> void:
	var k: Soft = kits.torso
	var dark := c.darkened(0.16)
	var plain := func(_i: int, _j: int) -> Color: return c
	match id:
		"tshirt":
			_wrap(k, fig, 0.24, 0.64, 0.022, plain)
			_hem(k, fig, 0.24, 0.022, 0.012, dark)
			_sleeves(kits, fig, 0.5, 0.014, c, dark)
		"striped_shirt":
			_wrap(k, fig, 0.24, 0.64, 0.022, func(i: int, _j: int) -> Color: return WHITE if i % 2 else c, 0.0, 9)
			_sleeves(kits, fig, 0.9, 0.012, c, Color(0, 0, 0, 0), WHITE)
		"flannel":
			var line := c.darkened(0.35)
			_wrap(k, fig, 0.21, 0.64, 0.026, func(i: int, j: int) -> Color:
				if j in [0, 21]:
					return c.lightened(0.14)
				return line if i % 3 == 0 and j % 4 == 0 else (dark if i % 3 == 0 or j % 4 == 0 else c), 0.012, 10)
			_sleeves(kits, fig, 0.92, 0.016, c, dark, dark)
			for i in 4:
				_button(k, fig, 0.0, 0.27 + i * 0.08, 0.034, WHITE)
			for s: float in [-1.0, 1.0]:
				k.drop(fig.body_at(0.5 * s, 0.6, 0.03), fig.body_at(0.16 * s, 0.53, 0.035), 0.05, 0.02, c.lightened(0.08))
		"hoodie", "big_hoodie":
			var big := id == "big_hoodie"
			var low := 0.15 if big else 0.24
			var out := 0.048 if big else 0.03
			_wrap(k, fig, low, 0.64, out, plain, 0.03 if big else 0.0)
			_hem(k, fig, low + 0.005, out + (0.03 if big else 0.0), 0.022, dark)
			_sleeves(kits, fig, 1.12 if big else 0.95, 0.036 if big else 0.02, c, dark)
			# The hood lies on the shoulders.
			for i in 9:
				var a := PI - 1.7 + i * 0.425
				k.ball(fig.body_at(a, 0.6 - 0.02 * absf(i - 4) / 4.0, 0.02), Vector3(0.085, 0.062, 0.08), c.darkened(0.05), Basis.IDENTITY, 6)
			_patch(k, fig, Vector2(0, 0.29 if big else 0.31), Vector2(0.52, 0.07), out + (0.018 if big else 0.008), dark)
			for s: float in [-1.0, 1.0]:
				k.limb(fig.body_at(0.2 * s, 0.57, out), fig.body_at(0.24 * s, 0.45, out + 0.008), 0.009, 0.009, WHITE, true, 6)
				k.ball(fig.body_at(0.24 * s, 0.44, out + 0.008), Vector3.ONE * 0.015, WHITE, Basis.IDENTITY, 5)
			if big:
				_patch(k, fig, Vector2(0.45, 0.46), Vector2(0.11, 0.032), out + 0.008, WHITE, Soft.HEART)
		"short_sweater":
			_wrap(k, fig, 0.385, 0.64, 0.03, func(_i: int, j: int) -> Color: return c if j % 2 else c.darkened(0.06), 0.008, 5)
			_hem(k, fig, 0.39, 0.032, 0.022, dark)
			_sleeves(kits, fig, 1.02, 0.028, c, dark)
			k.ring(Vector3(0, 0.615, 0), fig.girth(0.615) + Vector2.ONE * 0.015, 0.035, dark)
		"sailor_top":
			_wrap(k, fig, 0.26, 0.64, 0.022, func(i: int, _j: int) -> Color: return c if i == 0 else WHITE, 0.01, 9)
			_sleeves(kits, fig, 0.55, 0.02, WHITE, c)
			# The collar: two points in front, a square behind.
			for s: float in [-1.0, 1.0]:
				k.sheet([[fig.body_at(1.3 * s, 0.625, 0.02), fig.body_at(0.5 * s, 0.625, 0.03)], [fig.body_at(1.25 * s, 0.54, 0.034), fig.body_at(0.28 * s, 0.53, 0.036)], [fig.body_at(0.5 * s, 0.48, 0.034), fig.body_at(0.02 * s, 0.45, 0.034)]],
					func(_i: int, _j: int) -> Color: return c, Figure.MIDDLE, false, true)
			var flap: Array = []
			for i in 4:
				var row: Array[Vector3] = []
				for j in 7:
					row.append(fig.body_at(PI + (j - 3) * 0.33, 0.63 - i * 0.065, 0.034))
				flap.append(row)
			k.sheet(flap, func(i: int, _j: int) -> Color: return WHITE if i == 5 else c, Figure.MIDDLE, false, true)
			k.bow(fig.body_at(0, 0.45, 0.05), 0.085, Color("e2604f") if c.r < 0.6 else Color("3a5f8f"))
		"raincoat":
			_wrap(k, fig, 0.15, 0.64, 0.036, plain, 0.05, 8)
			_hem(k, fig, 0.15, 0.082, 0.012, dark)
			_sleeves(kits, fig, 0.95, 0.026, c, dark)
			for i in 3:
				_button(k, fig, 0.0, 0.28 + i * 0.1, 0.05, WHITE, 0.022)
			for i in 7:
				k.ball(fig.body_at(PI - 1.5 + i * 0.5, 0.6, 0.02), Vector3(0.085, 0.062, 0.08), dark, Basis.IDENTITY, 6)
		"overalls":
			_seat(k, fig, c, 0.026, 0.4)
			_patch(k, fig, Vector2(0, 0.46), Vector2(0.62, 0.11), 0.026, c)
			_patch(k, fig, Vector2(0, 0.45), Vector2(0.3, 0.05), 0.033, dark)
			for s: float in [-1.0, 1.0]:
				var strap: Array = []
				for i in 9:
					strap.append(fig.body_at(lerpf(0.4, PI - 0.35, i / 8.0) * s, 0.52 + 0.12 * sin(PI * i / 8.0), 0.02))
				k.chain(strap, [0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024], func(_i: int) -> Color: return c)
				_button(k, fig, 0.4 * s, 0.52, 0.045, GOLD, 0.02)
			for leg: String in ["leg0", "leg1"]:
				kits[leg].limb(Vector3(0, 0.03, 0), Vector3(0, -0.12, 0), 0.128, 0.126, c, false)
				kits[leg].limb(Vector3(0, -0.125, 0), Vector3(0, -0.095, 0), 0.134, 0.134, c.lightened(0.25), false)
		"cafe_apron":
			_wrap(k, fig, 0.26, 0.64, 0.022, plain)
			_sleeves(kits, fig, 0.42, 0.034, c, WHITE)
			_seat(k, fig, dark, 0.012, 0.34)
			_flared(kits.skirt, fig, 0.15, 0.1, func(_i: int, _j: int) -> Color: return c, 0.0, 24, 4)
			var front: Array = []
			for i in 5:
				var row: Array[Vector3] = []
				for j in 9:
					var t := i / 4.0
					row.append(fig.body_at((j - 4) * 0.2, lerpf(0.37, 0.165 - 0.012 * cos(j * PI), t), 0.034 + 0.1 * pow(t, 0.8), 0.31))
				front.append(row)
			kits.skirt.sheet(front, func(_i: int, _j: int) -> Color: return WHITE, Figure.MIDDLE, false, true)
			_patch(k, fig, Vector2(0, 0.47), Vector2(0.52, 0.11), 0.03, WHITE)
			for s: float in [-1.0, 1.0]:
				for i in 3:
					k.ball(fig.body_at((0.62 + 0.28 * i) * s, 0.53 + 0.03 * i, 0.03), Vector3(0.045, 0.035, 0.035), WHITE.darkened(0.03 * i), Basis.IDENTITY, 5)
			k.bow(fig.body_at(PI, 0.37, 0.05), 0.15, WHITE, Basis(Vector3.UP, PI))
		"fish_sweater":
			_wrap(k, fig, 0.23, 0.64, 0.03, func(i: int, j: int) -> Color: return c.lightened(0.3) if i in [1, 7] and j % 2 else c, 0.006, 9)
			_hem(k, fig, 0.235, 0.034, 0.02, c.lightened(0.25))
			_sleeves(kits, fig, 0.98, 0.026, c, c.lightened(0.25))
			k.ring(Vector3(0, 0.615, 0), fig.girth(0.615) + Vector2.ONE * 0.015, 0.032, c.lightened(0.25))
			_patch(k, fig, Vector2(-0.06, 0.4), Vector2(0.36, 0.058), 0.04, WHITE)
			_patch(k, fig, Vector2(0.4, 0.4), Vector2(0.14, 0.05), 0.04, WHITE, Soft.HEART, -PI / 2)
			_button(k, fig, -0.26, 0.412, 0.044, DARK, 0.012)
		"suit":
			_wrap(k, fig, 0.21, 0.64, 0.028, plain, 0.006)
			_sleeves(kits, fig, 0.92, 0.018, c, WHITE)
			_patch(k, fig, Vector2(0, 0.55), Vector2(0.3, 0.1), 0.034, WHITE, Soft.HEART, 0.0)
			for s: float in [-1.0, 1.0]:
				k.drop(fig.body_at(0.5 * s, 0.6, 0.035), fig.body_at(0.04 * s, 0.39, 0.036), 0.06, 0.02, c.lightened(0.12))
			k.drop(fig.body_at(0, 0.42, 0.042), fig.body_at(0, 0.6, 0.04), 0.034, 0.016, Color("c9485b") if c.r < 0.5 else DARK)
			for i in 2:
				_button(k, fig, 0.0, 0.27 + i * 0.07, 0.036, GOLD)


# ------------------------------------------------------------------ bottoms

## The part of trousers around the body, up to `high`.
static func _seat(k: Soft, fig: Figure, c: Color, out: float, high := 0.34) -> void:
	var rows: Array = []
	for i in 9:
		var row: Array[Vector3] = []
		for j in 20:
			var y := lerpf(0.1151, high, i / 8.0)
			row.append(Vector3(0, 0.105, 0) if i == 0 else fig.body_at(TAU * j / 20.0, y, out))
		rows.append(row)
	k.sheet(rows, func(_i: int, _j: int) -> Color: return c, Figure.MIDDLE, true, false)


static func _shorts(kits: Dictionary, fig: Figure, c: Color, long: float, fat := 0.0) -> void:
	_seat(kits.torso, fig, c, 0.014 + fat)
	for leg: String in ["leg0", "leg1"]:
		kits[leg].limb(Vector3(0, 0.03, 0), Vector3(0, -long, 0), 0.124 + fat, 0.128 + fat, c, false)
		kits[leg].limb(Vector3(0, -long - 0.004, 0), Vector3(0, -long + 0.018, 0), 0.13 + fat, 0.13 + fat, c.darkened(0.12), false)


static func _flared(k: Soft, fig: Figure, low: float, flare: float, paint: Callable, pleat := 0.0, sides := 32, steps := 5) -> void:
	var rows: Array = []
	for i in steps + 1:
		var t := float(i) / steps
		var row: Array[Vector3] = []
		for j in sides:
			row.append(fig.body_at(TAU * j / sides, lerpf(0.37, low, t), 0.024 + flare * pow(t, 0.75) + (pleat * t if j % 2 else -pleat * t), 0.31))
		rows.append(row)
	k.sheet(rows, paint, Figure.MIDDLE, true, true, pleat > 0.0)


static func _bottom(kits: Dictionary, fig: Figure, id: String, c: Color, under_a_top: bool) -> void:
	var k: Soft = kits.torso
	var dark := c.darkened(0.2)
	var waist := func(color: Color) -> void: _hem(k, fig, 0.37, 0.018, 0.018, color)
	match id:
		"shorts": _shorts(kits, fig, c, 0.05)
		"swim_trunks":
			_shorts(kits, fig, c, 0.06, 0.004)
			for s: float in [-1.0, 1.0]:
				k.chain([fig.body_at(PI / 2 * s, 0.34, 0.018), fig.body_at(PI / 2 * s, 0.26, 0.02), fig.body_at(PI / 2 * s, 0.19, 0.02)], [0.018, 0.018, 0.018], func(_i: int) -> Color: return WHITE)
				if not under_a_top:
					k.limb(fig.body_at(0, 0.33, 0.022), fig.body_at(0.12 * s, 0.28, 0.024), 0.008, 0.007, WHITE, true, 6)
		"jeans":
			_shorts(kits, fig, c, 0.11)
			for leg: String in ["leg0", "leg1"]:
				kits[leg].limb(Vector3(0, -0.118, 0), Vector3(0, -0.085, 0), 0.136, 0.134, c.lightened(0.26), false)
			if not under_a_top:
				_hem(k, fig, 0.335, 0.016, 0.018, LEATHER)
				k.ball(fig.body_at(0, 0.335, 0.032), Vector3(0.03, 0.026, 0.014), GOLD, Basis.IDENTITY, 5)
		"cargo_pants":
			_shorts(kits, fig, c, 0.115, 0.012)
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				kits["leg%d" % i].ball(Vector3(0.132 * s, -0.04, 0), Vector3(0.028, 0.045, 0.055), dark, Basis.IDENTITY, 6)
			if not under_a_top:
				_hem(k, fig, 0.335, 0.026, 0.016, dark)
		"pleated_skirt":
			_shorts(kits, fig, dark, 0.02)
			_flared(kits.skirt, fig, 0.165, 0.12, func(i: int, j: int) -> Color: return WHITE if i == 4 else (c if j % 2 else c.darkened(0.1)), 0.014, 36, 6)
			waist.call(dark)
		"plaid_skirt":
			_shorts(kits, fig, dark, 0.02)
			_flared(kits.skirt, fig, 0.16, 0.115, func(i: int, j: int) -> Color:
				var across := i in [1, 4]
				var down := j % 6 in [0, 1]
				return GOLD.lerp(c, 0.35) if across and down else (c.darkened(0.35) if across or down else c), 0.011, 36, 6)
			waist.call(c.darkened(0.35))
		"long_skirt":
			_shorts(kits, fig, dark, 0.02)
			_flared(kits.skirt, fig, 0.05, 0.14, func(i: int, _j: int) -> Color: return c.lightened(0.25) if i == 6 else c, 0.0, 26, 7)
			waist.call(dark)
		"tutu":
			_shorts(kits, fig, c, 0.02)
			for layer in 3:
				var rows: Array = []
				for i in 3:
					var row: Array[Vector3] = []
					for j in 36:
						var t := i / 2.0
						row.append(fig.body_at(TAU * (j + layer * 0.5) / 36.0, 0.36 - layer * 0.03 - t * (0.03 + 0.03 * layer) + (0.022 * t if j % 2 else -0.022 * t), 0.02 + t * (0.19 - 0.025 * layer), 0.31))
					rows.append(row)
				kits.skirt.sheet(rows, func(_i: int, j: int) -> Color: return c.lightened(0.34 - 0.11 * layer + 0.05 * (j % 2)), Vector3(0, -1, 0), true, true, true)
			waist.call(c.darkened(0.08))


# ------------------------------------------------------------------ feet and hands

static func _sock(leg: Soft, up: float, fat: float, stripes: Array, foot: Color) -> void:
	var n := stripes.size()
	for i in n:
		leg.limb(Vector3(0, lerpf(-0.17, up, float(i) / n), 0), Vector3(0, lerpf(-0.17, up, float(i + 1) / n) + 0.002, 0), 0.107 + fat, 0.109 + fat, stripes[i], false)
	leg.ball(Vector3(0, -0.168, -0.04), Vector3(0.119, 0.087, 0.152), foot)


static func _shoe(leg: Soft, c: Color, sole: Color, high: float) -> void:
	leg.ball(Vector3(0, -0.16, -0.045), Vector3(0.127, 0.09, 0.165), c)
	leg.ball(Vector3(0, -0.215, -0.047), Vector3(0.134, 0.034, 0.174), sole)
	if high > -0.14:
		leg.limb(Vector3(0, -0.16, 0), Vector3(0, high, 0), 0.118, 0.124, c, false)
		leg.ring(Vector3(0, high, 0), Vector2.ONE * 0.122, 0.018, c.lightened(0.2))


static func _feet(legs: Array, id: String, c: Color) -> void:
	var dark := c.darkened(0.18)
	var pale := c.get_luminance() > 0.7
	for leg: Soft in legs:
		match id:
			"sneakers":
				_shoe(leg, c, WHITE if not pale else Color("b7b3bd"), -0.2)
				leg.ball(Vector3(0, -0.175, -0.17), Vector3(0.085, 0.055, 0.05), WHITE.darkened(0.05), Basis.IDENTITY, 6)
				for i in 2:
					leg.limb(Vector3(-0.045, -0.085 - i * 0.022, -0.105 - i * 0.035), Vector3(0.045, -0.085 - i * 0.022, -0.105 - i * 0.035), 0.01, 0.01, WHITE if not pale else DARK, true, 6)
			"boots":
				_shoe(leg, c, DARK, -0.04)
				for i in 2:
					leg.limb(Vector3(-0.035, -0.07 - i * 0.034, -0.12 - i * 0.015), Vector3(0.035, -0.07 - i * 0.034, -0.12 - i * 0.015), 0.009, 0.009, GOLD, true, 6)
			"rain_boots":
				_shoe(leg, c, dark, -0.02)
				leg.ball(Vector3(0.05, -0.115, -0.155), Vector3(0.026, 0.016, 0.014), MeshKit.glow(Color.WHITE, 0.2), Basis.IDENTITY, 5)
			"slippers":
				leg.ball(Vector3(0, -0.165, -0.05), Vector3(0.135, 0.088, 0.172), c)
				for s: float in [-1.0, 1.0]:
					leg.drop(Vector3(0.045 * s, -0.1, -0.1), Vector3(0.075 * s, 0.025, -0.07), 0.032, 0.022, c.lightened(0.12), true)
					leg.ball(Vector3(0.045 * s, -0.135, -0.197), Vector3.ONE * 0.014, DARK, Basis.IDENTITY, 5)
				leg.ball(Vector3(0, -0.16, -0.22), Vector3(0.017, 0.012, 0.01), Color("ff9aa8"), Basis.IDENTITY, 5)
			"knee_socks": _sock(leg, -0.015, 0.006, [c, c, c, dark, c, dark], c)
			"long_socks":
				var other := WHITE if c.get_luminance() < 0.8 else Color("f4a6c0")
				_sock(leg, 0.045, 0.008, [c, other, c, other, c, other, c], c)
				leg.ring(Vector3(0, 0.03, 0), Vector2.ONE * 0.116, 0.014, dark)
			"leg_warmers":
				for i in 4:
					leg.ring(Vector3(0, -0.135 + i * 0.036, 0), Vector2.ONE * 0.117, 0.026, c if i % 2 else c.darkened(0.06))


static func _hands(arms: Array, fig: Figure, id: String, c: Color) -> void:
	var dark := c.darkened(0.16)
	for i in 2:
		var k: Soft = arms[i]
		var end := fig.hands[i]
		var along := end.normalized()
		var wrist := end - along * 0.045
		match id:
			"arm_warmers":
				var other := WHITE if c.get_luminance() < 0.8 else Color("f4a6c0")
				for j in 5:
					k.limb(end * (0.28 + 0.14 * j), end * (0.42 + 0.14 * j), 0.098, 0.097, other if j % 2 else c, false)
				k.limb(end * 0.94, end * 1.02, 0.102, 0.102, dark, false)
			"mittens":
				k.ball(end * 1.06, Vector3.ONE * 0.099, c)
				k.ball(end * 1.0 + Vector3(0.07 if i == 0 else -0.07, 0.03, -0.03), Vector3.ONE * 0.036, c, Basis.IDENTITY, 6)
				k.limb(wrist - along * 0.02, wrist + along * 0.02, 0.1, 0.1, WHITE, false)
			"paw_gloves":
				k.ball(end * 1.08, Vector3(0.125, 0.12, 0.125), c)
				var palm := Vector3(0, -0.4, -1).normalized()
				k.ball(end * 1.08 + palm * 0.105, Vector3(0.05, 0.042, 0.024), Color("ff9aa8"), Basis.IDENTITY, 6)
				for x: float in [-0.055, 0.0, 0.055]:
					k.ball(end * 1.08 + palm * 0.1 + Vector3(x, 0.07 - absf(x) * 0.5, 0.0), Vector3(0.019, 0.019, 0.015), Color("ff9aa8"), Basis.IDENTITY, 5)
			"wrist_bow":
				k.limb(wrist - along * 0.016, wrist + along * 0.016, 0.092, 0.092, c, false)
				k.bow(wrist + Vector3(0, 0.1, -0.01), 0.06, c, Basis(Vector3.RIGHT, -1.0))
			"work_gloves":
				k.ball(end * 1.06, Vector3.ONE * 0.097, c)
				k.limb(wrist - along * 0.05, wrist, 0.112, 0.1, LEATHER, false)
			"bracelets":
				for j in 3:
					k.limb(wrist - along * (0.005 + 0.03 * j), wrist - along * (0.027 + 0.03 * j), 0.092, 0.092, [c, Color("ffb3c8"), GOLD][j], false)


# ------------------------------------------------------------------ necks

static func _neck(k: Soft, fig: Figure, id: String, c: Color) -> void:
	var y := 0.6
	var r := fig.girth(y) + Vector2.ONE * 0.02
	var at := Vector3(0, y, 0)
	var dark := c.darkened(0.14)
	match id:
		"scarf":
			k.ring(at, r, 0.058, c)
			k.ring(at + Vector3(0, -0.045, -0.01), r + Vector2.ONE * 0.012, 0.048, dark)
			k.drop(fig.body_at(0.42, 0.36, 0.06), fig.body_at(0.34, 0.6, 0.05), 0.07, 0.035, c)
			for i in 3:
				k.limb(fig.body_at(0.28 + 0.13 * i, 0.375, 0.062), fig.body_at(0.28 + 0.13 * i, 0.325, 0.062), 0.016, 0.012, dark, true, 6)
		"bandana":
			k.ring(at, r, 0.03, c)
			_patch(k, fig, Vector2(0, 0.55), Vector2(0.62, 0.11), 0.04, c, Soft.HEART)
			for p: Array in [[-0.25, 0.56], [0.25, 0.56], [0.0, 0.5]]:
				_button(k, fig, p[0], p[1], 0.044, WHITE, 0.013)
			k.bow(fig.body_at(PI, y, 0.04), 0.07, dark, Basis(Vector3.UP, PI))
		"bow_tie":
			k.ring(at, r, 0.016, dark)
			for s: float in [-1.0, 1.0]:
				k.drop(fig.body_at(0, 0.575, 0.05) + Vector3(0.105 * s, 0, 0.005), fig.body_at(0, 0.575, 0.05), 0.056, 0.026, c)
			k.ball(fig.body_at(0, 0.575, 0.06), Vector3(0.022, 0.026, 0.018), dark, Basis.IDENTITY, 5)
		"bell_ribbon":
			k.ring(at, r, 0.028, c)
			k.ball(fig.body_at(0, 0.555, 0.055), Vector3.ONE * 0.044, GOLD)
			k.limb(fig.body_at(0, 0.545, 0.1) + Vector3(-0.022, 0, 0), fig.body_at(0, 0.545, 0.1) + Vector3(0.022, 0, 0), 0.006, 0.006, DARK, true, 5)
			k.bow(fig.body_at(PI, y, 0.04), 0.09, c, Basis(Vector3.UP, PI))
		"heart_choker":
			k.ring(at, r, 0.018, c)
			k.heart(fig.body_at(0, 0.56, 0.05), 0.04, Color("ff6f86") if c.r < 0.7 else DARK)
		"shell_necklace":
			for i in 18:
				var a := TAU * i / 18.0
				k.ball(fig.body_at(a, 0.59 - 0.035 * maxf(0.0, cos(a)), 0.035), Vector3.ONE * 0.02, c if i % 2 else WHITE, Basis.IDENTITY, 5)
			for i in 5:
				var a := -0.9 + i * 0.45
				var p := fig.body_at(0, 0.49, 0.045)
				k.drop(p, p + Vector3(sin(a), cos(a), 0) * 0.075, 0.018, 0.014, Color("ffc3cd") if i % 2 else WHITE, true)


# ------------------------------------------------------------------ backs

## `over`: how much further out a cape has to hang to fall over a skirt.
static func _back(k: Soft, fig: Figure, id: String, c: Color, over := 0.0) -> void:
	var dark := c.darkened(0.18)
	var behind := fig.body_at(PI, 0.42)
	match id:
		"backpack":
			k.ball(behind + Vector3(0, 0, 0.08), Vector3(0.19, 0.19, 0.13), c)
			k.ball(behind + Vector3(0, -0.07, 0.175), Vector3(0.12, 0.08, 0.055), dark)
			k.limb(behind + Vector3(-0.12, 0.17, 0.09), behind + Vector3(0.12, 0.17, 0.09), 0.055, 0.055, Color("8fb58a"))
			k.ball(behind + Vector3(0, -0.05, 0.23), Vector3.ONE * 0.02, GOLD, Basis.IDENTITY, 5)
			for s: float in [-1.0, 1.0]:
				var strap: Array = []
				var fat: Array = []
				for i in 13:
					var t := i / 12.0
					strap.append(fig.body_at((0.62 + 0.84 * (2.0 * t - 1.0) ** 2) * s, 0.6 - 0.27 * t, 0.032))       # round the front of the shoulder
					fat.append(0.024)
				k.chain(strap, fat, func(_i: int) -> Color: return dark)
		"cape":
			var rows: Array = []
			for i in 7:
				var t := i / 6.0
				var row: Array[Vector3] = []
				for j in 15:
					var a := PI + (j - 7) * (0.2 + 0.01 * t)
					row.append(fig.body_at(a, lerpf(0.61, 0.07, t), 0.045 + (0.13 + over) * t + 0.018 * t * cos(j * 1.8), 0.36))
				rows.append(row)
			k.sheet(rows, func(_i: int, _j: int) -> Color: return c, Figure.MIDDLE, false, true)
			k.ring(Vector3(0, 0.605, 0), fig.girth(0.605) + Vector2.ONE * 0.025, 0.03, dark)
			k.ball(fig.body_at(0, 0.59, 0.05), Vector3.ONE * 0.032, GOLD, Basis.IDENTITY, 6)
		"fish_bag":
			# A fish nearly as big as you, on a strap.
			var lean := Basis(Vector3.BACK, 0.45)
			var at := behind + Vector3(0, 0.02, 0.13)
			k.drop(at + lean * Vector3(0, 0.3, 0), at + lean * Vector3(0, -0.36, 0), 0.15, 0.12, c, true)
			k.drop(at + lean * Vector3(0, 0.27, 0.035), at + lean * Vector3(0, -0.2, 0.06), 0.1, 0.085, c.lightened(0.35), true)
			for s: float in [-1.0, 1.0]:
				k.drop(at + lean * Vector3(0, -0.3, 0), at + lean * Vector3(0.13 * s, -0.46, 0), 0.05, 0.02, dark, true)
				k.ball(at + lean * Vector3(0.09 * s, 0.17, 0.08), Vector3(0.034, 0.034, 0.02), WHITE, Basis.IDENTITY, 6)
				k.ball(at + lean * Vector3(0.094 * s, 0.17, 0.097), Vector3.ONE * 0.017, DARK, Basis.IDENTITY, 5)
			var strap: Array = []
			for i in 7:
				strap.append(fig.body_at(1.5 - i * 0.5, 0.58 - i * 0.05, 0.036))
			k.chain(strap, [0.02, 0.02, 0.02, 0.02, 0.02, 0.02, 0.02], func(_i: int) -> Color: return LEATHER)
		"leaf_wings", "moth_wings", "light_wings":
			for s: float in [-1.0, 1.0]:
				var up := fig.body_at(PI - 0.15 * s, 0.5, 0.01)
				var low := fig.body_at(PI - 0.15 * s, 0.4, 0.01)
				match id:
					"leaf_wings":
						_petal(k, up, up + Vector3(0.48 * s, 0.3, 0.16), 0.14, c, c.darkened(0.16), c.lightened(0.35))
						_petal(k, low, low + Vector3(0.36 * s, -0.22, 0.14), 0.11, c.darkened(0.05), c.darkened(0.2), c.lightened(0.3))
					"moth_wings":
						var brown := Color("8a5f3f")
						for w: Array in [[up, up + Vector3(0.48 * s, 0.26, 0.16), 0.2, 1.0], [low, low + Vector3(0.33 * s, -0.22, 0.13), 0.15, 0.75]]:
							_petal(k, w[0], w[1], w[2], c, brown, c.darkened(0.12))
							var spot: Vector3 = w[0].lerp(w[1], 0.6)
							for ring: Array in [[0.07, 0.012, brown], [0.048, 0.018, GOLD], [0.026, 0.023, DARK]]:
								k.ball(spot, Vector3(ring[0] * w[3], ring[0] * w[3], ring[1]), ring[2], Basis(Vector3.UP, -0.3 * s), 6)
					"light_wings":
						var main := MeshKit.glow(c.lightened(0.3), 0.5)
						var edge := MeshKit.glow(Color.WHITE, 0.8)
						_petal(k, up, up + Vector3(0.52 * s, 0.3, 0.17), 0.075, main, edge, edge)
						_petal(k, up.lerp(low, 0.5), up + Vector3(0.54 * s, 0.02, 0.18), 0.065, main, edge, edge)
						_petal(k, low, low + Vector3(0.38 * s, -0.17, 0.14), 0.055, main, edge, edge)


## A flat wing shaped like a petal, with an edge and a vein in other colours.
static func _petal(k: Soft, root: Vector3, tip: Vector3, wide: float, c: Color, edge: Color, vein: Color) -> void:
	var along := tip - root
	var side := along.cross(Vector3(0, 0, 1)).normalized()
	var rows: Array = []
	for i in 11:
		var t := i / 10.0
		var w := wide * sin(PI * pow(t, 1.2)) + 0.012 * (1.0 - t)
		var row: Array[Vector3] = []
		for x: float in [-1.0, -0.78, 0.0, 0.78, 1.0]:
			row.append(root + along * t + side * w * x + Vector3(0, 0, -0.03 * (1.0 - x * x) * sin(PI * t)))
		rows.append(row)
	k.sheet(rows, func(i: int, j: int) -> Color: return edge if j in [0, 3] or i == 9 else c, root - Vector3(0, 0, 1), false, true)
	k.limb(root, root + along * 0.85 + Vector3(0, 0, -0.01), 0.013, 0.005, vein, true, 6)


# ------------------------------------------------------------------ faces

static func _glasses(k: Soft, fig: Figure, look: Dictionary, id: String, c: Color) -> void:
	var wide := 0.5 if look.animal == "rhino" else 0.42
	var arms := func(color: Color) -> void:
		for s: float in [-1.0, 1.0]:
			# Along the side of the head to behind the ear, where the end dips into the fur.
			var line: Array = []
			var thick: Array = []
			for i in 9:
				var t := i / 8.0
				line.append(fig.head_at(lerpf(wide + 0.2, 2.02, t) * s, 0.13 * sin(minf(t, 0.78) * 2.0) - 0.34 * maxf(0.0, t - 0.78), lerpf(0.030, 0.013, minf(1.0, t * 3.0)) - 0.10 * maxf(0.0, t - 0.80)))
				thick.append(0.011)
			k.chain(line, thick, func(_i: int) -> Color: return color)
		k.chain([fig.head_at(-wide + 0.2, 0.0, 0.045), fig.head_at(0.0, 0.03, 0.05), fig.head_at(wide - 0.2, 0.0, 0.045)], [0.011, 0.011, 0.011], func(_i: int) -> Color: return color)
	for s: float in [-1.0, 1.0]:
		var t := fig.on_head(wide * s, -0.03, 0.03)
		match id:
			"round_glasses": k.arc(t, Vector2(0.092, 0.092), 0.0, TAU, 0.011, c, 16)
			"sunglasses":
				Critter._disc(k, t, 0, 0, 0.098, 0.075, 0.0, c, 0.02)
				Critter._disc(k, t, 0.035, 0.028, 0.024, 0.012, 0.018, MeshKit.glow(Color.WHITE, 0.3), 0.006, 0.4, 5)
			"heart_glasses":
				k.heart(t * Vector3(0, -0.005, 0.01), 0.096, c, t.basis)
				Critter._disc(k, t, 0.045, 0.045, 0.018, 0.012, 0.03, MeshKit.glow(Color.WHITE, 0.3), 0.006, 0.4, 5)
			"star_glasses": k.star(t * Vector3(0, 0, 0.012), 0.115, c, t.basis)
			"eye_patch":
				if s > 0.0:
					Critter._disc(k, t, 0, 0, 0.082, 0.09, -0.005, c, 0.024)
					for way: Array in [[wide, 0.0, 1.4, 0.35], [wide, 0.0, -0.9, 0.62]]:
						var line: Array = []
						var thick: Array = []
						for i in 7:
							line.append(fig.head_at(lerpf(way[0], way[2], i / 6.0), lerpf(way[1], way[3], i / 6.0), 0.012))
							thick.append(0.012)
						k.chain(line, thick, func(_i: int) -> Color: return c)
			"blush":
				var cheek := fig.on_head(0.66 * s, -0.31, 0.008)
				Critter._disc(k, cheek, 0, 0, 0.072, 0.045, 0.0, c, 0.008)
				for i in 3:
					k.limb(cheek * Vector3(0.028 * (i - 1) + 0.008, 0.016, -0.01), cheek * Vector3(0.028 * (i - 1) - 0.008, -0.016, -0.01), 0.006, 0.006, c.darkened(0.2), true, 5)
			"goggles":
				var up := fig.on_head(0.33 * s, 0.5, 0.02)
				Critter._disc(k, up, 0, 0, 0.1, 0.1, 0.0, LEATHER, 0.045)
				Critter._disc(k, up, 0, 0, 0.074, 0.074, 0.03, MeshKit.glow(c, 0.2), 0.022)
				Critter._disc(k, up, 0.025, 0.028, 0.018, 0.014, 0.05, MeshKit.glow(Color.WHITE, 0.4), 0.006, 0.3, 5)
			"monocle":
				if s > 0.0:
					k.arc(t, Vector2(0.088, 0.088), 0.0, TAU, 0.013, c, 16)
					for i in 6:
						k.ball(fig.head_at(wide + 0.22 + 0.05 * i, -0.2 - 0.1 * i, 0.03), Vector3.ONE * 0.01, c, Basis.IDENTITY, 5)
	if id in ["round_glasses", "sunglasses", "heart_glasses", "star_glasses"]:
		arms.call(c if id == "round_glasses" else c.darkened(0.18))
	elif id == "goggles":
		var strap: Array = []
		var thick: Array = []
		for i in 13:
			strap.append(fig.head_at(0.6 + (TAU - 1.2) * i / 12.0, 0.42, 0.014))
			thick.append(0.024)
		k.chain(strap, thick, func(_i: int) -> Color: return DARK)


# ------------------------------------------------------------------ hats

static func _hat(k: Soft, fig: Figure, look: Dictionary, id: String, c: Color) -> void:
	var dark := c.darkened(0.16)
	var hair := Critter.shape_of(look, "hair")
	# Hats sit on the hair, not in it.
	var puff := 0.1 if hair in ["wool", "curls"] else (0.052 if hair in ["bob", "long", "ponytail", "twin", "braid", "buns", "spiky", "fringe"] else 0.03)
	if puff == 0.052 and id not in ["flower_crown", "headphones", "big_bow", "crown", "party_hat"]:
		puff = 0.078
	var top := Vector3(0, 0.34 + fig.skull.y + puff, 0.01)
	var dome := func(low: float, color: Color, out := 0.0) -> void:
		Critter.cap(k, fig, func(_yaw: float) -> float: return low, puff + out, color, 7, 26, true)
	var band := func(pitch: float, thick: float, color: Color, out := 0.0) -> void:
		var p := fig.head_at(PI / 2, pitch, puff + out)
		var z := fig.head_at(PI, pitch, puff + out).z
		k.ring(Vector3(0, p.y, 0), Vector2(p.x, z), thick, color)
	var brim := func(pitch: float, wide: float, droop: float, color: Color, two := Color(0, 0, 0, 0)) -> void:
		var rows: Array = []
		for i in 4:
			var row: Array[Vector3] = []
			for j in 30:
				var a := TAU * j / 30.0
				var p := fig.head_at(a, pitch, puff)
				var t := i / 3.0
				row.append(p + Vector3(sin(a), 0, -cos(a)) * wide * t + Vector3(0, -droop * t * t + 0.006 * cos(a * 3.0) * t, 0))
			rows.append(row)
		k.sheet(rows, func(i: int, j: int) -> Color: return two if two.a > 0.0 and (i == 2 or j % 2) else color, Vector3(0, -2, 0), true, true)
	# Things that stand on top of the head.
	match id:
		"cap":
			dome.call(0.5, c)
			k.ball(top, Vector3(0.03, 0.02, 0.03), dark, Basis.IDENTITY, 5)
			var peak: Array = []
			for i in 4:
				var row: Array[Vector3] = []
				for j in 11:
					var yaw := (j - 5) * 0.16
					var p := fig.head_at(yaw, 0.48, puff)
					row.append(p + Vector3(sin(yaw) * 0.3, -0.02 * i, -0.2 * cos(yaw * 1.5)) * (i / 3.0))
				peak.append(row)
			k.sheet(peak, func(_i: int, _j: int) -> Color: return dark, Vector3(0, -2, 0), false, true)
			Critter._disc(k, fig.on_head(0, 0.78, puff), 0, 0, 0.075, 0.07, 0.0, WHITE, 0.01)
		"straw_hat":
			dome.call(0.72, c)
			brim.call(0.72, 0.25, 0.05, c, c.darkened(0.07))
			band.call(0.76, 0.028, Color("c9485b"))
		"beanie":
			dome.call(0.52, c)
			band.call(0.54, 0.045, dark)
			k.ball(top + Vector3(0, 0.045, 0), Vector3.ONE * 0.08, WHITE)
		"beret":
			k.ball(top + Vector3(0.05, -0.035, 0.0), Vector3(0.34, 0.095, 0.32), c, Basis(Vector3.BACK, -0.14), 9)
			k.limb(top + Vector3(0.06, 0.04, 0), top + Vector3(0.075, 0.1, 0), 0.016, 0.011, dark)
		"big_bow":
			k.bow(top + Vector3(0, 0.03, -0.04), 0.2, c, Basis(Vector3.RIGHT, 0.15))
		"flower_crown":
			for i in 12:
				var yaw := TAU * i / 12.0
				var t := fig.on_head(yaw, 0.66, puff)
				k.ball(t.origin, Vector3(0.06, 0.03, 0.03), Color("7cb461"), t.basis, 5)
				k.flower(t * Vector3(0, 0.012, -0.02), 0.062 if i % 2 else 0.05, [c, WHITE, c.lightened(0.3)][i % 3], GOLD, t.basis)
		"frog_hat":
			dome.call(0.44, c)
			band.call(0.45, 0.026, dark)
			for s: float in [-1.0, 1.0]:
				var eye := fig.head_at(0.45 * s, 0.98, puff + 0.04)
				k.ball(eye, Vector3.ONE * 0.085, c)
				k.ball(eye + Vector3(0, 0.005, -0.045), Vector3(0.055, 0.055, 0.045), WHITE)
				k.ball(eye + Vector3(0, 0.005, -0.083), Vector3(0.028, 0.034, 0.014), DARK, Basis.IDENTITY, 6)
				Critter._disc(k, fig.on_head(0.55 * s, 0.6, puff), 0, 0, 0.036, 0.022, 0.0, Color("ff9fae"), 0.008, 0.0, 5)
			var m := fig.on_head(0, 0.66, puff + 0.004)
			k.arc(m * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), Vector2(0.085, 0.036), PI * 1.05, PI * 1.95, 0.009, c.darkened(0.45))
		"headphones":
			var line: Array = []
			var thick: Array = []
			for i in 13:
				var a := -PI / 2 + PI * i / 12.0
				line.append(Figure.HEAD + Vector3(sin(a) * (fig.skull.x + puff + 0.05), cos(a) * (fig.skull.y + puff + 0.025), 0.02))
				thick.append(0.027)
			k.chain(line, thick, func(_i: int) -> Color: return dark)
			for s: float in [-1.0, 1.0]:
				var at := Vector3((fig.skull.x + puff + 0.045) * s, 0.33, 0.02)
				k.ball(at, Vector3(0.06, 0.12, 0.12), c)
				k.ball(at + Vector3(0.03 * s, 0, 0), Vector3(0.045, 0.07, 0.07), MeshKit.glow(c.lightened(0.5), 0.25))
		"bucket_hat":
			dome.call(0.52, c)
			brim.call(0.54, 0.12, 0.085, dark)
			band.call(0.6, 0.014, dark, 0.004)
			# A fly and a hook in the band.
			var t := fig.on_head(0.5, 0.6, puff + 0.03)
			k.ball(t.origin, Vector3(0.026, 0.018, 0.018), Color("e2604f"), Basis.IDENTITY, 5)
			for s: float in [-1.0, 1.0]:
				k.drop(t.origin, t * Vector3(0.03 * s, 0.065, -0.012), 0.015, 0.008, GOLD if s > 0.0 else Color("a9d8f5"), true)
		"party_hat":
			k.drop(top + Vector3(0, -0.09, -0.02), top + Vector3(0.03, 0.33, -0.01), 0.15, 0.15, c)
			for i in 8:
				var t := 0.28 + i * 0.075
				var a := i * 2.4
				var r := 0.15 * sin(PI * pow(t, 0.52)) + 0.004
				k.ball(top + Vector3(sin(a) * r + 0.03 * t, -0.09 + 0.42 * t, -0.02 - cos(a) * r), Vector3.ONE * 0.021, [WHITE, GOLD, Color("ffb3c8")][i % 3], Basis.IDENTITY, 5)
			k.ball(top + Vector3(0.03, 0.33, -0.01), Vector3.ONE * 0.052, WHITE, Basis.IDENTITY, 6)
		"witch_hat":
			brim.call(0.66, 0.26, 0.02, c)
			dome.call(0.64, c, 0.01)
			k.limb(top + Vector3(0, -0.06, 0), top + Vector3(0.0, 0.14, 0.02), 0.2, 0.12, c, false, 16)
			k.limb(top + Vector3(0, 0.14, 0.02), top + Vector3(0.05, 0.28, 0.05), 0.12, 0.065, c)
			k.drop(top + Vector3(0.045, 0.25, 0.05), top + Vector3(0.215, 0.305, 0.055), 0.06, 0.06, c)
			band.call(0.72, 0.03, Color("a77bd1"), 0.012)
			k.star(fig.on_head(0, 0.76, puff + 0.06).origin, 0.052, GOLD)
		"pirate_hat":
			dome.call(0.6, c)
			var rows: Array = []
			for i in 4:
				var row: Array[Vector3] = []
				for j in 13:
					var yaw := (j - 6) * 0.22
					var t := i / 3.0
					var p := fig.head_at(yaw, 0.56, puff + 0.012)
					row.append(p + Vector3(sin(yaw) * 0.1, (0.11 + 0.15 * cos(yaw * 1.15)), -0.05) * t)
				rows.append(row)
			k.sheet(rows, func(i: int, _j: int) -> Color: return GOLD if i == 2 else c, Figure.HEAD, false, true)
			var skull := fig.head_at(0, 0.56, puff) + Vector3(0, 0.12, -0.06)
			k.ball(skull, Vector3(0.056, 0.05, 0.022), WHITE, Basis.IDENTITY, 7)
			k.ball(skull + Vector3(0, -0.045, 0), Vector3(0.03, 0.022, 0.018), WHITE, Basis.IDENTITY, 5)
			for s: float in [-1.0, 1.0]:
				k.ball(skull + Vector3(0.022 * s, 0, -0.018), Vector3(0.014, 0.017, 0.01), DARK, Basis.IDENTITY, 5)
		"lantern_hat":
			dome.call(0.46, c)
			band.call(0.47, 0.028, dark)
			k.chain([top + Vector3(0, -0.02, -0.02), top + Vector3(0, 0.15, -0.06), top + Vector3(0, 0.22, -0.2), top + Vector3(0, 0.17, -0.33)], [0.026, 0.021, 0.018, 0.016], func(_i: int) -> Color: return dark)
			k.ball(top + Vector3(0, 0.1, -0.35), Vector3.ONE * 0.075, MeshKit.glow(Color("9dffd6"), 0.9))
		"diving_helmet":
			# Open in front, so the face is still there.
			var rows: Array = []
			for i in 9:
				var row: Array[Vector3] = []
				for j in 25:
					var yaw := lerpf(0.78, TAU - 0.78, j / 24.0)
					row.append(Figure.HEAD + (fig.head_at(yaw, lerpf(-0.75, 1.5, i / 8.0)) - Figure.HEAD) * Vector3(1.22, 1.2, 1.22))
				rows.append(row)
			k.sheet(rows, func(_i: int, _j: int) -> Color: return c, Figure.HEAD, false, true)
			var ring: Array = []
			var thick: Array = []
			for i in 21:
				var a := TAU * i / 20.0
				ring.append(Figure.HEAD + (fig.head_at(sin(a) * 0.8, cos(a) * 0.78 + 0.02) - Figure.HEAD) * 1.235)
				thick.append(0.034)
			k.chain(ring, thick, func(_i: int) -> Color: return GOLD)
			for i in 8:
				k.ball(ring[i * 20 / 8] * 1.0 + (ring[i * 20 / 8] - Figure.HEAD).normalized() * 0.03, Vector3.ONE * 0.02, dark, Basis.IDENTITY, 5)
			k.ring(Vector3(0, 0.02, 0), Vector2(0.4, 0.37), 0.05, GOLD)
			k.limb(Vector3(0, 0.76, 0.02), Vector3(0, 0.86, 0.03), 0.055, 0.055, GOLD)
		"manta_hood":
			dome.call(0.5, c)
			for s: float in [-1.0, 1.0]:
				k.drop(fig.head_at(0.9 * s, 0.75, puff - 0.06), fig.head_at(1.35 * s, 0.66, puff + 0.24), 0.15, 0.05, c, false, Vector3(0, 1, 0.2))
				k.drop(fig.head_at(0.2 * s, 0.62, puff - 0.01), fig.head_at(0.26 * s, 0.5, puff + 0.12), 0.035, 0.03, dark, true)
				k.ball(fig.head_at(0.5 * s, 0.7, puff + 0.005), Vector3.ONE * 0.03, WHITE, Basis.IDENTITY, 6)
				k.ball(fig.head_at(0.5 * s, 0.7, puff + 0.027), Vector3.ONE * 0.016, DARK, Basis.IDENTITY, 5)
				k.ball(fig.head_at(1.2 * s, 1.15, puff - 0.004), Vector3(0.05, 0.02, 0.07), WHITE, Basis.IDENTITY, 6)
			k.chain([fig.head_at(PI, 0.55, puff), fig.head_at(PI, 0.45, puff + 0.15), fig.head_at(PI, 0.3, puff + 0.32)], [0.035, 0.024, 0.012], func(_i: int) -> Color: return dark)
		"crown":
			var rows: Array = []
			for i in 3:
				var row: Array[Vector3] = []
				for j in 20:
					var a := TAU * j / 20.0
					row.append(top + Vector3(sin(a) * (0.18 + 0.02 * i), -0.07 + 0.085 * i + (0.075 if i == 2 and j % 4 == 0 else (-0.03 if i == 2 and j % 4 == 2 else 0.0)), -cos(a) * (0.18 + 0.02 * i)))
				rows.append(row)
			k.sheet(rows, func(_i: int, _j: int) -> Color: return c, top, true, true)
			k.ring(top + Vector3(0, -0.06, 0), Vector2(0.185, 0.185), 0.022, dark)
			for i in 5:
				var a := TAU * i / 5.0
				k.ball(top + Vector3(sin(a) * 0.222, 0.185, -cos(a) * 0.222), Vector3.ONE * 0.024, WHITE, Basis.IDENTITY, 5)
				k.ball(top + Vector3(sin(a) * 0.2, 0.01, -cos(a) * 0.2), Vector3(0.026, 0.03, 0.026), [Color("ff6f86"), Color("5fb8ef"), Color("7fd08a")][i % 3], Basis.IDENTITY, 6)
