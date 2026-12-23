class_name OwnDishLooks
extends RefCounted
## How a dish of somebody's own looks. Where it was cooked gives its form: a plate from the pan,
## a deep bowl from the pot, a little tart from the oven, a shell on crushed ice. What's in it
## lies there cooked and cut, each thing still itself, so a glance says what it is.

const CREAM := Color("fff0d2")
const CRUST := Color("dba353")
const LEAF := Color("6f9557")

static var _mesh := {}


## The whole thing with its plate, for the paws, the pack and the pass.
static func mesh(key: String) -> ArrayMesh:
	return _made("dish:" + key, func(k: MeshKit) -> void:
		plate(k, key)
		serve(k, key))


## Only what gets eaten.
static func food(key: String) -> ArrayMesh:
	return _made("food:" + key, func(k: MeshKit) -> void: serve(k, key))


static func _made(name_: String, build: Callable) -> ArrayMesh:
	if not _mesh.has(name_):
		if _mesh.size() > 240:
			_mesh.erase(_mesh.keys()[0])
		var k := MeshKit.new()
		build.call(k)
		_mesh[name_] = k.commit()
	return _mesh[name_]


## The kitchen's plate, its rim in the two colours of what's in it.
static func plate(k: MeshKit, key: String) -> void:
	var ids := OwnDish.by_weight(OwnDish.needs(key))
	var soup := OwnDish.vessel(key) == "pot"
	DishLooks._plate(k, soup, rim(ids))
	if ids.size() > 1:
		var y := 0.157 if soup else 0.094
		for i in 10:
			var a := (i + 0.5) * TAU / 10.0
			k.blob(Vector3(cos(a) * 0.440, y + 0.004, sin(a) * 0.440), Vector3(0.017, 0.010, 0.017), Cookbook.food_color(ids[-1]).lerp(CREAM, 0.15), 3, 7)


static func rim(ids: Array) -> Color:
	if ids.is_empty():
		return DishLooks.RIM
	var c := Cookbook.food_color(ids[0])
	c.s = clampf(c.s, 0.28, 0.58)
	c.v = clampf(c.v, 0.62, 0.88)
	return c


static func serve(k: MeshKit, key: String) -> void:
	var needs := OwnDish.needs(key)
	if needs.is_empty():
		return
	match OwnDish.vessel(key):
		"pot": _bowl(k, needs)
		"oven": _tart(k, needs)
		"slab": _cold(k, needs)
		_: _pan(k, needs)


# ------------------------------------------------------------------ the four forms

const SAUCE := ["honey", "lemon", "kettle_mint", "sea_salt", "chocolate", "flour", "cocoa_beans"]
const BED := ["kale", "noodle_kelp", "pearl_barley", "sea_grapes"]


## What lies where: the bed under it, the pieces in the middle, what goes on last. When all
## there is would only be a sauce, the heaviest of them is the dish.
static func _sorted(needs: Array) -> Dictionary:
	var out := {"bed": [], "body": [], "last": []}
	for id: String in OwnDish.by_weight(needs):
		out["last" if id in SAUCE else ("bed" if id in BED else "body")].append(id)
	if out.body.is_empty() and not out.bed.is_empty():
		out.body.append(out.bed.pop_front())
	if out.body.is_empty():
		out.body.append(out.last.pop_front())
	return out


## Pieces of everything in the body, piled: the first kind in the middle, the others around it.
static func _heap(k: MeshKit, body: Array, needs: Array, at: Vector3, wide: float, way: String) -> void:
	var first: String = body[0]
	var more: int = needs.count(first) - 1
	var big := wide / 0.265
	if first == "crab" or first.begins_with("catch:"):
		# Somebody you know: one whole in the middle, and pieces of the same beside it.
		bit(k, first, at + Vector3(-0.015, 0.022, -0.045) * big, 1.42 * big, 0.12, way, 0)
		for i in 2 + mini(3, more * 2) + 2 * int(body.size() == 1):
			var a := PI * 0.5 + (i - 0.5) * 0.98 if i < 4 else -PI * 0.5
			bit(k, first, at + Vector3(cos(a) * 0.62, 0.02, sin(a) * 0.62) * wide + Vector3.UP * 0.012, 0.92 * big, a + 0.4, way, i + 1)
	else:
		var many := 3 + mini(2, more) + 2 * int(body.size() == 1)
		for i in many:
			var a := i * TAU / many + 0.5
			var r := wide * (0.34 if body.size() > 1 else (0.42 if many < 5 else 0.52))
			bit(k, first, at + Vector3(cos(a) * r, 0.022 + 0.006 * (i % 2), sin(a) * r), 1.36 * big, a, way, i + 1)
		if body.size() == 1:
			bit(k, first, at + Vector3(0, 0.080, 0), 1.25 * big, 2.1, way, 8)
	var ring := body.slice(1)
	if ring.is_empty():
		return
	var n := 5 if ring.size() == 1 else (6 if ring.size() == 2 else 9)
	for i in n:
		var a := (i + 0.5) * TAU / n + 0.25
		bit(k, ring[i % ring.size()], at + Vector3(cos(a), 0.0, sin(a)) * wide * 0.92 + Vector3.UP * 0.010, (0.86 if n < 9 else 0.74) * big, a + 1.1, way, i + 1)
	# One of the second kind sits on top, so the two belong together.
	if not first.begins_with("catch:") and first != "crab":
		bit(k, ring[0], at + Vector3(0.0, 0.082, 0.0) * big, 0.74 * big, 0.7, way, 11)


## A soup or a filling somebody would want to eat: warm and clear, never grey.
static func _tasty(ids: Array) -> Color:
	var sum := Color(0, 0, 0)
	var weight := 0.0
	for id: String in ids:
		var c := Cookbook.food_color(id)
		var cold := c.h > 0.45 and c.h < 0.93 and c.s > 0.12 and id != "glowcap"
		if cold or c.v < 0.5:
			c = Color("e9b866")               # mussels and blue fish give a golden broth
		var w := 0.6 + c.s
		sum += Color(c.r * w, c.g * w, c.b * w)
		weight += w
	var out := Color(sum.r / weight, sum.g / weight, sum.b / weight)
	if out.h > 0.125 and out.h < 0.47:
		# Lemon and leaves make gold, only leaves make green. Never a pond.
		var green := ids.all(func(id: String) -> bool: return id in ["pea", "kale", "kettle_mint", "sea_grapes", "sea_salt"])
		out.h = 0.27 if green else 0.115
	out.s = clampf(out.s * 1.15, 0.34, 0.66)
	out.v = clampf(out.v, 0.84, 0.96)
	return out


static func _pan(k: MeshKit, needs: Array) -> void:
	var it := _sorted(needs)
	var y := 0.066
	# What stayed in the pan: a warm, shiny smear.
	var glaze := _tasty(needs).lerp(Color("c98748"), 0.40)
	k.blob(Vector3(0.0, 0.050, 0.0), Vector3(0.372, 0.014, 0.355), glaze.lerp(CREAM, 0.30), 4, 24)
	k.blob(Vector3(0.012, 0.053, -0.008), Vector3(0.318, 0.015, 0.300), glaze.lerp(CREAM, 0.10), 4, 24)
	for id: String in it.bed:
		bed(k, id, Vector3(0, y, 0), 0.30)
		y += 0.018
	_heap(k, it.body, needs, Vector3(0, y, 0), 0.300, "pan")
	_finish(k, it.last, Vector3(0, y, 0), 0.325, 0.105)


static func _bowl(k: MeshKit, needs: Array) -> void:
	var it := _sorted(needs)
	var broth := _tasty(needs)
	k.blob(Vector3(0, 0.123, 0), Vector3(0.365, 0.038, 0.365), broth, 6, 26)
	# Lighter eddies where the spoon went.
	var swirl: Array[Vector3] = []
	for i in 22:
		var a := i * 0.36 + 0.6
		var r := 0.10 + i * 0.0105
		swirl.append(Vector3(cos(a) * r, 0.157 - 0.05 * r * r, sin(a) * r))
	Homely._path(k, swirl, 0.009, broth.lightened(0.20))
	var y := 0.140
	for id: String in it.bed:
		bed(k, id, Vector3(0, y + 0.006, 0), 0.23)
		y += 0.008
	_heap(k, it.body, needs, Vector3(0, y, 0), 0.272, "pot")
	_finish(k, it.last, Vector3(0, y, 0), 0.30, 0.085, true)


## A round little pie with a crimped edge, full to the brim.
static func _tart(k: MeshKit, needs: Array) -> void:
	var it := _sorted(needs)
	var at := Vector3(0, 0.052, 0)
	KitchenLooks.profile(k, at, [Vector2(0.001, 0.0), Vector2(0.23, 0.0), Vector2(0.300, 0.045), Vector2(0.332, 0.098), Vector2(0.308, 0.112), Vector2(0.276, 0.090)], CRUST, 1.0, 26)
	for i in 18:
		var a := i * TAU / 18.0
		k.blob(at + Vector3(cos(a) * 0.320, 0.104, sin(a) * 0.320), Vector3(0.042, 0.029, 0.042), CRUST.lightened(0.10 if i % 2 else 0.02), 5, 9)
	var filling := _tasty(needs).lerp(CREAM, 0.14)
	k.blob(at + Vector3(0, 0.088, 0), Vector3(0.290, 0.026, 0.290), filling, 5, 24)
	var y := at.y + 0.098
	for id: String in it.bed:
		bed(k, id, Vector3(0, y, 0), 0.20)
	_heap(k, it.body, needs, Vector3(0, y, 0), 0.222, "oven")
	_finish(k, it.last, Vector3(0, y, 0), 0.225, 0.080)


## Four of them on their tray, while they bake.
static func on_tray(k: MeshKit, key: String) -> void:
	for i in OwnDish.TARTS:
		TidyLooks.bake(k, food(key), Transform3D(Basis(Vector3.UP, i * 0.9).scaled(Vector3.ONE * 0.40), Vector3(-0.21 + 0.42 * (i % 2), 0.052, -0.15 + 0.3 * floorf(i / 2.0))))


## Half a big shell on crushed ice.
static func _cold(k: MeshKit, needs: Array) -> void:
	var it := _sorted(needs)
	for i in 24:
		var a := i * 2.399
		var r := 0.23 + 0.027 * sqrt(i)
		Homely._soft(k, Vector3(cos(a) * r, 0.070 + 0.012 * (i % 3), sin(a) * r), Vector3(0.080, 0.058, 0.072), 0.02, Color("d6f0f6").lightened(0.06 * (i % 3)), Basis(Vector3(0.4, 1, 0.1).normalized(), a))
	var shell := Color("f2a896").lerp(Cookbook.food_color(it.body[0]), 0.12)
	KitchenLooks.profile(k, Vector3(0, 0.062, 0), [Vector2(0.001, 0.0), Vector2(0.15, 0.004), Vector2(0.245, 0.044), Vector2(0.283, 0.080), Vector2(0.272, 0.088), Vector2(0.22, 0.056), Vector2(0.001, 0.034)], shell, 1.0, 28)
	for i in 14:
		var a := i * TAU / 14.0
		k.blob(Vector3(cos(a) * 0.274, 0.146, sin(a) * 0.274), Vector3(0.034, 0.018, 0.034), shell.lightened(0.16 if i % 2 else 0.04), 4, 8)
	k.blob(Vector3(0, 0.104, 0), Vector3(0.225, 0.024, 0.225), CREAM.lerp(Cookbook.food_color(it.body[0]), 0.12), 5, 22)
	var y := 0.120
	for id: String in it.bed:
		bed(k, id, Vector3(0, y, 0), 0.18)
		y += 0.012
	_heap(k, it.body, needs, Vector3(0, y, 0), 0.215, "slab")
	_finish(k, it.last, Vector3(0, y, 0), 0.225, 0.082)


# ------------------------------------------------------------------ under it and over it

static func bed(k: MeshKit, id: String, at: Vector3, r: float) -> void:
	match id:
		"kale":
			for i in 8:
				var a := i * TAU / 8.0
				_kale(k, at + Vector3(cos(a) * r * 0.84, 0.004, sin(a) * r * 0.84), 0.95, a)
		"noodle_kelp":
			_noodles(k, at + Vector3.UP * 0.012, r)
		"pearl_barley":
			for i in 44:
				var a := i * 2.399
				var out := r * 0.98 * sqrt((i + 0.5) / 44.0)
				k.blob(at + Vector3(cos(a) * out, 0.010 + 0.014 * (1.0 - out / r), sin(a) * out), Vector3(0.026, 0.017, 0.019), Color("fbe6de").lerp(Color("ffffff"), 0.3 * (i % 3)), 4, 7)
		"sea_grapes":
			for i in 7:
				var a := i * TAU / 7.0
				_grapes(k, at + Vector3(cos(a) * r * 0.86, 0.004, sin(a) * r * 0.86), 0.85, a)


## Sauce, slices, leaves and salt, in the order a cook would add them.
static func _finish(k: MeshKit, ids: Array, at: Vector3, r: float, high: float, soup := false) -> void:
	for id: String in ids:
		match id:
			"honey":
				_pool(k, at, r, Color("f0a828"), soup)
			"chocolate":
				_pool(k, at, r, Color("5d3524"), soup)
				for i in 5:
					var a := i * TAU / 5.0 + 0.9
					Homely._soft(k, at + Vector3(cos(a) * r * 1.0, 0.024, sin(a) * r * 1.0), Vector3(0.070, 0.026, 0.054), 0.008, Color("7a4a35").lightened(0.04 * (i % 2)), Basis(Vector3.UP, a * 1.7) * Basis(Vector3.RIGHT, 0.22))
			"lemon":
				for i in 3:
					var a := 0.55 + i * 0.42
					_slice(k, at + Vector3(cos(a) * r * 1.02, 0.026 + 0.012 * i, sin(a) * r * 1.02), 0.98, a, Color("f6d034"), Basis(Vector3(-sin(a), 0, cos(a)), 0.55))
			"kettle_mint":
				_mint(k, at + Vector3(-0.015, high + 0.012, 0.0), 1.0)
			"sea_salt":
				for i in 16:
					var a := i * 2.399
					var out := r * 0.92 * sqrt((i + 0.6) / 16.0)
					var lift := lerpf(high + 0.012, 0.022, clampf(out / r, 0.0, 1.0))
					Homely._soft(k, at + Vector3(cos(a) * out, lift, sin(a) * out), Vector3.ONE * (0.017 + 0.005 * (i % 3)), 0.004, Color("ffffff"), Basis(Vector3(0.6, 1, 0.3).normalized(), a))
			"cocoa_beans":
				for i in 6:
					var a := i * 2.399 + 0.4
					k.blob(at + Vector3(cos(a) * r * 0.55, high * 0.75, sin(a) * r * 0.55), Vector3(0.024, 0.014, 0.016), Color("7a4a33"), 5, 8)
			"flour":
				pass                    # that's the crust


## Something runny: a shining puddle under it all with drops around. On a soup it's a ribbon
## that goes round.
static func _pool(k: MeshKit, at: Vector3, r: float, col: Color, soup: bool) -> void:
	var shine := col.lightened(0.45)
	if soup:
		var ribbon: Array[Vector3] = []
		for i in 34:
			var a := i * 0.40 + 2.2
			var out := 0.05 + 0.0085 * i
			ribbon.append(at + Vector3(cos(a) * out, 0.022 - 0.10 * out * out, sin(a) * out))
		Homely._path(k, ribbon, 0.0125, col)
	else:
		k.blob(at - Vector3.UP * 0.006, Vector3(r * 0.86, 0.014, r * 0.80), col, 4, 24)
		for i in 7:
			var a := i * TAU / 7.0 + 0.2
			var out := r * (0.80 + 0.09 * sin(i * 2.6))
			k.blob(at + Vector3(cos(a) * out, -0.005, sin(a) * out), Vector3(0.056, 0.012, 0.050) * (1.0 + 0.2 * sin(i * 1.7)), col, 4, 12)
	for i in 4:
		var a := i * TAU / 4.0 + 0.75
		var p := at + Vector3(cos(a) * r * 1.10, 0.0 if not soup else -0.004, sin(a) * r * 1.10)
		var big := 0.028 - 0.004 * (i % 3)
		k.blob(p, Vector3(big, 0.011, big * 0.9), col, 5, 11)
		k.blob(p + Vector3(-0.007, 0.010, -0.006), Vector3(0.008, 0.003, 0.005), shine, 3, 6)


# ------------------------------------------------------------------ the things themselves

## One piece of something, cooked the way the dish is: about 0.2 across at size 1.
static func bit(k: MeshKit, id: String, at: Vector3, s: float, turn: float, way: String, n := 0) -> void:
	var b := Basis(Vector3.UP, turn)
	if id.begins_with("catch:"):
		_fish(k, id, at, s, b, way, n)
		return
	match id:
		"crab":
			_crab(k, at, s, b, n)
		"shrimp":
			var size := 1.05 * s
			DishLooks._prawn(k, at + Vector3.UP * 0.012 * s, Color("fb7f62"), turn, size)
			# A fan at the thin end and two feelers at the other.
			var end := turn + 5 * 0.47
			var tip := at + Vector3(cos(end), 0.44, sin(end)) * 0.061 * size
			for side: float in [-1.0, 1.0]:
				var out := end + 0.55 + side * 0.42
				_ball(k, tip + Vector3(cos(out), 0.05, sin(out)) * 0.032 * size, Vector3(0.026, 0.008, 0.014) * size, Color("e8573d"), Basis(Vector3.UP, -out), 5, 9)
				var nose := at + Vector3(cos(turn - 0.45), 0.5 + 0.3 * side, sin(turn - 0.45)) * 0.062 * size
				k.rod(at + Vector3(cos(turn - 0.2), 0.7, sin(turn - 0.2)) * 0.052 * size, nose + Vector3(0, 0.012, 0) * size, 0.0036 * size, 0.0022 * size, 5, Color("e8573d"))
		"mussel":
			_mussel(k, at, s, b)
		"roe":
			for i in 14:
				var a := i * 2.399
				var r := 0.0165 * sqrt(i) * s
				k.blob(at + Vector3(cos(a) * r, (0.036 - 0.002 * i) * s, sin(a) * r), Vector3.ONE * 0.0165 * s, MeshKit.glow(Color("ff7426").lightened(0.10 * (i % 3)), 0.12), 5, 8)
				k.blob(at + Vector3(cos(a) * r - 0.005 * s, (0.048 - 0.002 * i) * s, sin(a) * r - 0.005 * s), Vector3.ONE * 0.0048 * s, Color("fff1d8"), 3, 5)
		"egg":
			_egg(k, at, s, b, way)
		"pumpkin":
			_crescent(k, at, s, b, Color("f08a2c"), Color("ffbf6a"), 0.034)
		"potato":
			var skin := Color("dba34f") if way != "slab" else Color("f0dca4")
			Homely._soft(k, at + Vector3.UP * 0.030 * s, Vector3(0.150, 0.056, 0.062) * s, 0.022 * s, skin.lightened(0.06 * (n % 3)), b * Basis(Vector3.BACK, 0.10))
			k.blob(at + b * Vector3(0.0, 0.056, 0.0) * s, Vector3(0.058, 0.007, 0.020) * s, Color("fff0c0"), 4, 9)
		"tomato":
			k.blob(at + Vector3.UP * 0.026 * s, Vector3(0.066, 0.046, 0.066) * s, Color("e2452f"), 6, 13)
			k.blob(at + Vector3(0, 0.058, 0) * s, Vector3(0.050, 0.014, 0.050) * s, Color("f5795a"), 5, 13)
			for i in 5:
				var a := i * TAU / 5.0
				k.blob(at + Vector3(cos(a) * 0.027, 0.070, sin(a) * 0.027) * s, Vector3(0.012, 0.004, 0.008) * s, Color("ffdf9a"), 4, 6)
		"carrot":
			for i in 3:
				var p := at + b * Vector3(-0.052 + 0.050 * i, 0.016 + 0.014 * i, 0.012 * (i % 2)) * s
				var lean := b * Basis(Vector3.BACK, -0.30)
				k.rod(p - lean * Vector3(0, 0.012, 0) * s, p + lean * Vector3(0, 0.012, 0) * s, 0.044 * s, 0.043 * s, 12, Color("f2762e"))
				k.rod(p + lean * Vector3(0, 0.012, 0) * s, p + lean * Vector3(0, 0.0155, 0) * s, 0.024 * s, 0.022 * s, 10, Color("ffb066"))
		"pea":
			for i in 6:
				var a := i * 2.399
				k.blob(at + Vector3(cos(a), 0, sin(a)) * 0.026 * sqrt(i) * s + Vector3.UP * (0.026 + 0.008 * (i % 2)) * s, Vector3.ONE * 0.027 * s, Color("86b544").lightened(0.07 * (i % 3)), 5, 9)
		"glowcap", "velvet_cap":
			var cap := MeshKit.glow(Color("b48af0"), 0.35) if id == "glowcap" else Color("5e4376")
			var stem := Color("f2e4f4") if id == "glowcap" else Color("d9c3cf")
			var side := b * Vector3(0.0, 0.0, 1.0)
			k.rod(at + Vector3.UP * 0.018 * s - side * 0.030 * s, at + Vector3.UP * 0.030 * s + side * 0.030 * s, 0.022 * s, 0.025 * s, 9, stem)
			k.blob(at + Vector3.UP * 0.036 * s + side * 0.036 * s, Vector3(0.068, 0.046, 0.060) * s, cap, 6, 13)
			for i in 3:
				var a := i * 2.1 + turn
				k.blob(at + side * 0.036 * s + Vector3(cos(a) * 0.036, 0.072, sin(a) * 0.030) * s, Vector3(0.012, 0.006, 0.012) * s, stem, 3, 6)
		"pearl_barley":
			for i in 12:
				var a := i * 2.399
				k.blob(at + Vector3(cos(a), 0, sin(a)) * 0.021 * sqrt(i) * s + Vector3.UP * (0.034 - 0.002 * i) * s, Vector3(0.024, 0.016, 0.018) * s, Color("fbe6de").lightened(0.2 * (i % 3)), 4, 7)
		"noodle_kelp":
			_noodles(k, at + Vector3.UP * 0.012 * s, 0.092 * s)
		"kale":
			_kale(k, at, s, turn)
		"sea_grapes":
			_grapes(k, at, s, turn)
		"sweetcorn":
			_corn(k, at, s, b)
		"apple":
			_crescent(k, at, s, b, Color("d8402f"), Color("fff0cc"), 0.030)
		"cherry":
			for i in 2:
				var p := at + b * Vector3(-0.032 + 0.064 * i, 0.034, 0.012 * (1 - 2 * i)) * s
				k.blob(p, Vector3.ONE * 0.036 * s, Color("b01e38"), 7, 12)
				k.blob(p + Vector3(-0.012, 0.024, -0.008) * s, Vector3.ONE * 0.008 * s, Color("ffe3e3"), 4, 6)
				k.rod(p + Vector3.UP * 0.030 * s, at + Vector3(0, 0.110, 0) * s, 0.0045 * s, 0.004 * s, 5, Color("8a6a35"))
			k.blob(at + b * Vector3(0.022, 0.108, 0.0) * s, Vector3(0.026, 0.007, 0.014) * s, LEAF, 4, 8)
		"coconut":
			for i in 3:
				var arc: Array[Vector3] = []
				for j in 7:
					var a := -1.0 + j / 3.0
					arc.append(at + b * Vector3(sin(a) * 0.075, 0.018 + 0.016 * i + 0.008 * cos(a), -0.045 + 0.040 * i + (1.0 - cos(a)) * 0.05) * s)
				Homely._path(k, arc, 0.0155 * s, Color("fffaf0"))
				for j in arc.size():
					arc[j] += b * Vector3(0, -0.004, -0.013) * s
				Homely._path(k, arc, 0.0085 * s, Color("9a6a45"))
		"radish":
			for i in 2:
				_slice(k, at + b * Vector3(-0.030 + 0.056 * i, 0.016 + 0.016 * i, 0.014 * i) * s, 0.86 * s, turn, Color("e23f68"), b * Basis(Vector3.BACK, -0.32), Color("fff4f4"), false)
		"bobbin_nut":
			for i in 3:
				var a := i * TAU / 3.0 + turn
				var p := at + Vector3(cos(a) * 0.036, 0.024, sin(a) * 0.036) * s
				k.blob(p, Vector3(0.036, 0.026, 0.027) * s, Color("b57b42").lightened(0.06 * i), 6, 11)
				k.rod(p + Vector3(-0.026, 0.020, 0) * s, p + Vector3(0.026, 0.020, 0) * s, 0.0045 * s, 0.0045 * s, 5, Color("7d5130"))
		"chocolate":
			for i in 2:
				var p := at + b * Vector3(-0.028 + 0.052 * i, 0.018 + 0.018 * i, 0.010 * i) * s
				Homely._soft(k, p, Vector3(0.082, 0.032, 0.066) * s, 0.010 * s, Color("6b3f2c").lightened(0.05 * i), b * Basis(Vector3.UP, 0.4 * i))
				Homely._soft(k, p + Vector3.UP * 0.018 * s, Vector3(0.052, 0.010, 0.038) * s, 0.004 * s, Color("82503a"), b * Basis(Vector3.UP, 0.4 * i))
		"marshmallow":
			var top := Color("e8b777") if way in ["pan", "oven"] else Color("fffaf4")
			k.rod(at + Vector3.UP * 0.004 * s, at + Vector3.UP * 0.052 * s, 0.047 * s, 0.049 * s, 14, Color("fff8ef"))
			k.blob(at + Vector3.UP * 0.052 * s, Vector3(0.049, 0.016, 0.049) * s, top, 5, 14)
		"honey_biscuit":
			for i in 2:
				var p := at + b * Vector3(-0.022 + 0.046 * i, 0.012 + 0.020 * i, 0) * s
				var lean := b * Basis(Vector3.BACK, -0.24 * i)
				k.rod(p, p + lean * Vector3(0, 0.020, 0) * s, 0.055 * s, 0.052 * s, 14, Color("d79b4c").lightened(0.05 * i))
				for j in 4:
					var a := j * TAU / 4.0 + 0.4
					k.blob(p + lean * Vector3(cos(a) * 0.026, 0.021, sin(a) * 0.026) * s, Vector3(0.006, 0.003, 0.006) * s, Color("9c6530"), 3, 5)
		"lemon":
			_slice(k, at + Vector3.UP * 0.018 * s, 1.1 * s, turn, Color("f6d034"), b * Basis(Vector3.BACK, -0.16))
		"honey":
			k.blob(at + Vector3.UP * 0.014 * s, Vector3(0.075, 0.026, 0.066) * s, Color("eda32a"), 6, 13)
			k.blob(at + Vector3(-0.02, 0.034, -0.012) * s, Vector3(0.018, 0.006, 0.012) * s, Color("ffe29a"), 4, 7)
		"kettle_mint":
			_mint(k, at + Vector3.UP * 0.012 * s, s)
		"sea_salt":
			for i in 5:
				var a := i * 2.399 + turn
				Homely._soft(k, at + Vector3(cos(a), 0, sin(a)) * 0.022 * sqrt(i) * s + Vector3.UP * 0.018 * s, Vector3.ONE * (0.034 - 0.002 * i) * s, 0.008 * s, Color("fdfdfd"), Basis(Vector3(0.5, 1, 0.2).normalized(), a))
		"cocoa_beans":
			for i in 4:
				var a := i * 1.7 + turn
				k.blob(at + Vector3(cos(a) * 0.03, 0.018, sin(a) * 0.03) * s, Vector3(0.027, 0.016, 0.018) * s, Color("7a4a33"), 5, 8)
		"flour":
			k.blob(at + Vector3.UP * 0.022 * s, Vector3(0.058, 0.034, 0.052) * s, Color("f3dcae"), 6, 12)
			k.blob(at + Vector3.UP * 0.045 * s, Vector3(0.036, 0.014, 0.032) * s, Color("e2b46c"), 5, 11)
		_:
			_guest(k, id, at, s, b)


## Food from a mod: the thing itself, small.
static func _guest(k: MeshKit, id: String, at: Vector3, s: float, b: Basis) -> void:
	var from := Items.mesh_of(id)
	if from == null:
		return
	var box := from.get_aabb()
	var size := 0.15 * s / maxf(box.get_longest_axis_size(), 0.01)
	var turn := b.scaled(Vector3.ONE * size)
	TidyLooks.bake(k, from, Transform3D(turn, at - turn * Vector3(box.get_center().x, box.position.y, box.get_center().z)))


## The first one is a whole little fish on its side, so you see who it was. The others are
## thick slices of it: white inside, its own colours along the skin.
static func _fish(k: MeshKit, id: String, at: Vector3, s: float, b: Basis, way: String, n: int) -> void:
	var spec: Dictionary = FishDB.get_species(maxi(0, Cookbook.fish_index(id)))
	var back: Color = spec.top
	var belly: Color = spec.belly
	var fin: Color = spec.fin
	var fire := way in ["pan", "oven"]
	if n == 0:
		var mid := at + Vector3.UP * 0.030 * s
		var skin := back.lerp(Color("c98b4a"), 0.10 if fire else 0.0)
		_ball(k, mid, Vector3(0.128, 0.042, 0.066) * s, belly, b, 8, 18)
		_ball(k, mid + b * Vector3(0.004, 0.006, -0.018) * s, Vector3(0.122, 0.041, 0.052) * s, skin, b, 8, 18)
		_ball(k, mid + b * Vector3(-0.092, 0.004, 0.004) * s, Vector3(0.048, 0.039, 0.050) * s, skin.lightened(0.08), b, 7, 14)
		for side: float in [-1.0, 1.0]:
			_ball(k, mid + b * Vector3(0.146, 0.002, 0.030 * side) * s, Vector3(0.048, 0.013, 0.025) * s, fin, b * Basis(Vector3.UP, -0.55 * side), 6, 11)
		_ball(k, mid + b * Vector3(0.0, 0.004, -0.074) * s, Vector3(0.056, 0.012, 0.018) * s, fin, b, 5, 11)
		_ball(k, mid + b * Vector3(-0.022, 0.040, 0.016) * s, Vector3(0.028, 0.008, 0.016) * s, fin, b * Basis(Vector3.UP, 0.5), 5, 9)
		# Fast asleep: a closed eye and a small smile.
		var lash: Array[Vector3] = []
		for i in 5:
			var a := PI * i / 4.0
			lash.append(mid + b * Vector3(-0.098 + 0.013 * cos(a), 0.0405, 0.004 + 0.009 * sin(a)) * s)
		Homely._path(k, lash, 0.0034 * s, Color("3a2f3a"))
		if fire:
			for i in 3:
				var x := -0.034 + 0.046 * i
				_ball(k, mid + b * Vector3(x, 0.0405 - 0.006 * absf(i - 1.0), -0.012) * s, Vector3(0.0075, 0.006, 0.034) * s, Color("7a4a2c"), b * Basis(Vector3.UP, 0.42), 4, 8)
		return
	var flesh := belly.lerp(Color("fff3de"), 0.55) if not fire else belly.lerp(Color("f6d49a"), 0.55)
	Homely._soft(k, at + Vector3.UP * 0.026 * s, Vector3(0.112, 0.048, 0.078) * s, 0.020 * s, flesh, b)
	Homely._soft(k, at + b * Vector3(0, 0.026, -0.040) * s, Vector3(0.116, 0.052, 0.018) * s, 0.008 * s, back, b)
	for i in 3:
		_ball(k, at + b * Vector3(-0.032 + 0.032 * i, 0.050, 0.004) * s, Vector3(0.0065, 0.0042, 0.026) * s, Color("a5673a") if fire else flesh.darkened(0.10), b * Basis(Vector3.UP, 0.4), 4, 7)


## An egg shape turned any way.
static func _ball(k: MeshKit, at: Vector3, r: Vector3, col: Color, b: Basis, rings := 6, sides := 12) -> void:
	var rows: Array = []
	for i in rings + 1:
		var t := PI * i / rings
		var line: Array[Vector3] = []
		for j in sides:
			var a := TAU * (j + 0.5 * (i % 2)) / sides
			line.append(at + b * (Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a)) * r))
		rows.append(line)
	for i in rings:
		for j in sides:
			var n := (j + 1) % sides
			var low: Array[Vector3] = rows[i + 1]
			var top: Array[Vector3] = rows[i]
			if i % 2 == 0:
				k.tri_out(top[j], top[n], low[j], col, at)
				k.tri_out(top[n], low[j], low[n], col, at)
			else:
				k.tri_out(top[j], low[j], low[n], col, at)
				k.tri_out(top[j], top[n], low[n], col, at)


static func _crab(k: MeshKit, at: Vector3, s: float, b: Basis, n: int) -> void:
	var red := Color("e2664e")
	if n == 0:
		# The first one is a whole little crab with its claws up.
		var mid := at + Vector3.UP * 0.036 * s
		k.blob(mid, Vector3(0.080, 0.042, 0.062) * s, red, 7, 14, 0.0, null, CREAM)
		for side: float in [-1.0, 1.0]:
			k.blob(mid + b * Vector3(0.082 * side, 0.030, 0.044) * s, Vector3(0.032, 0.028, 0.026) * s, red.lightened(0.10), 6, 10)
			for z: float in [-0.010, 0.012]:
				k.blob(mid + b * Vector3(0.090 * side, 0.046, 0.070 + z) * s, Vector3(0.012, 0.014, 0.024) * s, red.lightened(0.16), 5, 8)
			k.rod(mid + b * Vector3(0.024 * side, 0.034, 0.034) * s, mid + b * Vector3(0.026 * side, 0.058, 0.042) * s, 0.006 * s, 0.006 * s, 6, red)
			k.blob(mid + b * Vector3(0.026 * side, 0.064, 0.044) * s, Vector3.ONE * 0.012 * s, Color("3a2f3a"), 5, 8)
			for i in 3:
				k.rod(mid + b * Vector3(0.060 * side, -0.008, -0.030 + 0.028 * i) * s, mid + b * Vector3(0.112 * side, -0.030, -0.036 + 0.036 * i) * s, 0.009 * s, 0.006 * s, 6, red.darkened(0.05))
		return
	# The others are claws.
	k.rod(at + b * Vector3(-0.076, 0.020, 0) * s, at + b * Vector3(-0.012, 0.026, 0) * s, 0.017 * s, 0.021 * s, 8, red)
	k.blob(at + b * Vector3(0.018, 0.030, 0) * s, Vector3(0.050, 0.030, 0.036) * s, red.lightened(0.05), 6, 12)
	for z: float in [-1.0, 1.0]:
		k.blob(at + b * Vector3(0.072, 0.030, 0.018 * z) * s, Vector3(0.036, 0.017, 0.013) * s, CREAM if z > 0.0 else red.lightened(0.14), 5, 9)


static func _mussel(k: MeshKit, at: Vector3, s: float, b: Basis) -> void:
	var dark := Color("4b4a80")
	_ball(k, at + Vector3.UP * 0.020 * s, Vector3(0.090, 0.026, 0.052) * s, dark, b, 6, 14)
	_ball(k, at + Vector3.UP * 0.031 * s, Vector3(0.076, 0.020, 0.040) * s, Color("e6dff2"), b, 6, 14)
	_ball(k, at + b * Vector3(0.006, 0.044, 0) * s, Vector3(0.050, 0.020, 0.027) * s, Color("f39a45"), b, 6, 12)
	# Its other half stands open behind it.
	var lid := b * Basis(Vector3.RIGHT, 0.62)
	var up := at + b * Vector3(0, 0.058, -0.062) * s
	_ball(k, up, Vector3(0.088, 0.050, 0.014) * s, dark.lightened(0.05), lid.rotated(b.x, -1.02), 6, 14)
	_ball(k, up + b * Vector3(0, 0.003, 0.0085) * s, Vector3(0.074, 0.040, 0.010) * s, Color("e6dff2"), lid.rotated(b.x, -1.02), 6, 14)


static func _egg(k: MeshKit, at: Vector3, s: float, b: Basis, way: String) -> void:
	if way == "pan":
		for i in 5:
			var a := i * TAU / 5.0
			k.blob(at + b * Vector3(cos(a) * 0.036, 0.012, sin(a) * 0.034) * s, Vector3(0.052, 0.013, 0.048) * s, Color("fffaf0"), 5, 12)
		k.blob(at + Vector3.UP * 0.027 * s, Vector3(0.036, 0.024, 0.036) * s, Color("ffb52e"), 6, 13)
		k.blob(at + Vector3(-0.010, 0.048, -0.008) * s, Vector3(0.010, 0.004, 0.007) * s, Color("fff0c4"), 4, 6)
		return
	# Boiled and halved, the yolk up.
	k.blob(at + Vector3.UP * 0.026 * s, Vector3(0.070, 0.038, 0.052) * s, Color("fffaf0"), 7, 14)
	k.blob(at + b * Vector3(0.008, 0.052, 0) * s, Vector3(0.033, 0.018, 0.031) * s, Color("ffb52e"), 6, 12)


static func _crescent(k: MeshKit, at: Vector3, s: float, b: Basis, skin: Color, flesh: Color, thick: float) -> void:
	for i in 9:
		var a := -1.15 + 2.3 * i / 8.0
		var r := (thick * (0.45 + 0.75 * cos(a))) * s
		var p := at + b * Vector3(sin(a) * 0.078, 0.028, (1.0 - cos(a)) * 0.085 - 0.020) * s
		k.blob(p, Vector3(r * 0.9, r * 0.92, r), flesh, 5, 9)
		k.blob(p + b * Vector3(sin(a) * 0.012, -0.004, -cos(a) * 0.012) * s, Vector3(r * 0.92, r * 0.86, r * 0.86), skin, 5, 9)


## A round slice with its rind: lemon, and radish without the wedges.
static func _slice(k: MeshKit, at: Vector3, s: float, turn: float, rind: Color, b: Basis, flesh := Color("fff6d6"), wedges := true) -> void:
	k.rod(at - b * Vector3(0, 0.007, 0) * s, at + b * Vector3(0, 0.007, 0) * s, 0.061 * s, 0.061 * s, 18, rind)
	k.rod(at + b * Vector3(0, 0.007, 0) * s, at + b * Vector3(0, 0.0102, 0) * s, 0.052 * s, 0.050 * s, 18, flesh)
	if wedges:
		for i in 6:
			var a := turn + i * TAU / 6.0
			k.blob(at + b * (Vector3(cos(a) * 0.028, 0.0115, sin(a) * 0.028) * s), Vector3(0.015, 0.0045, 0.015) * s, rind.lightened(0.18), 4, 7)


static func _corn(k: MeshKit, at: Vector3, s: float, b: Basis) -> void:
	# A thick slice off the cob, kernels all round.
	var axis := b * Vector3.RIGHT
	var mid := at + Vector3.UP * 0.044 * s
	k.rod(mid - axis * 0.030 * s, mid + axis * 0.030 * s, 0.030 * s, 0.030 * s, 12, Color("f7e8b6"))
	for ring in 3:
		for i in 10:
			var a := (i + 0.5 * (ring % 2)) * TAU / 10.0
			k.blob(mid + axis * (-0.021 + 0.021 * ring) * s + (Vector3.UP * sin(a) + axis.cross(Vector3.UP) * cos(a)) * 0.034 * s, Vector3.ONE * 0.0125 * s, Color("f6c22f").lightened(0.08 * ((i + ring) % 2)), 4, 7)


static func _kale(k: MeshKit, at: Vector3, s: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var green := Color("4f8f55")
	k.blob(at + Vector3.UP * 0.010 * s, Vector3(0.078, 0.014, 0.046) * s, green, 5, 11)
	for i in 7:
		var a := i * TAU / 7.0
		k.blob(at + b * Vector3(cos(a) * 0.070, 0.018 + 0.008 * (i % 2), sin(a) * 0.042) * s, Vector3(0.024, 0.017, 0.021) * s, green.lightened(0.10 + 0.08 * (i % 2)), 5, 8)
	k.rod(at + b * Vector3(-0.080, 0.016, 0) * s, at + b * Vector3(0.056, 0.026, 0) * s, 0.0072 * s, 0.004 * s, 6, Color("b9d59a"))


static func _grapes(k: MeshKit, at: Vector3, s: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	for i in 9:
		var x := -0.064 + 0.016 * i
		k.blob(at + b * Vector3(x, 0.020 + 0.010 * (i % 3), 0.020 * (1 if i % 2 else -1) * (1.0 - absf(i - 4.0) * 0.1)) * s, Vector3.ONE * (0.022 - 0.0012 * absf(i - 4.0)) * s, MeshKit.glow(Color("6fd0a4").lightened(0.10 * (i % 2)), 0.08), 5, 9)


static func _noodles(k: MeshKit, at: Vector3, r: float) -> void:
	for j in 5:
		var strand: Array[Vector3] = []
		for i in 17:
			var a := i * 0.42 + j * 1.35
			var out := r * (0.30 + 0.66 * absf(sin(i * 0.21 + j * 0.9)))
			strand.append(at + Vector3(cos(a) * out, 0.006 + 0.010 * absf(sin(a * 2.0 + j)) + 0.004 * j, sin(a) * out))
		Homely._path(k, strand, 0.0115 if r > 0.12 else 0.009, Color("dcae3c").lightened(0.07 * (j % 3)))


static func _mint(k: MeshKit, at: Vector3, s: float) -> void:
	for i in 5:
		var a := i * TAU / 5.0
		var tip := at + Vector3(cos(a) * 0.050, 0.008 + 0.006 * (i % 2), sin(a) * 0.050) * s
		k.blob(tip, Vector3(0.034, 0.009, 0.022) * s if absf(cos(a)) > 0.7 else Vector3(0.023, 0.009, 0.033) * s, Color("7cc48b").lightened(0.07 * (i % 2)), 5, 9)
	k.blob(at + Vector3.UP * 0.016 * s, Vector3(0.018, 0.018, 0.018) * s, Color("a6dba6"), 5, 8)
