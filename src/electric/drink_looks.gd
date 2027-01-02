class_name DrinkLooks
extends RefCounted
## Cups, what's in them and the picture in the foam. And the coffee plant, from a sprout to red cherries.
## A cup stands on its saucer and is about 0.8 units across, so it goes among the plates.

const CUP := Color("fff3dc")
const BAND := Color("ee8f74")
const COFFEE := Color("4a2a1c")
const CREMA := Color("b9783f")
const FOAM := Color("fff6e6")
const CREMA_LINE := Color("e9c99b")
const MILKY := Color("c08a5a")
const LEAF := Color("3f7f4c")
const CHERRY := Color("cf2f38")

const INNER := 0.205               # of the mouth of the cup
const LOW := 0.080
const HIGH := 0.300
const LINE_Y := 0.040              # the picture lies this far over the coffee

static var _surface := {}


static func level(fill: float) -> float:
	return lerpf(LOW, HIGH - 0.022, clampf(fill, 0.0, 1.03))


static func radius(fill: float) -> float:
	return lerpf(0.135, INNER - 0.004, clampf(fill, 0.0, 1.0))


static func cup(k: MeshKit, at := Vector3.ZERO, size := 1.0, glass := false) -> void:
	var col := CUP if not glass else Color("cfe9ec")
	var scale_ := func(list: Array) -> Array: return list.map(func(v: Vector2) -> Vector2: return v * size)
	KitchenLooks.profile(k, at, scale_.call([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.27, 0.014), Vector2(0.345, 0.044), Vector2(0.350, 0.056), Vector2(0.335, 0.058), Vector2(0.25, 0.032), Vector2(0.0, 0.026)]), BAND if not glass else Color("8fc4b4"), 1.0, 30)
	KitchenLooks.profile(k, at, scale_.call([Vector2(0.10, 0.030), Vector2(0.125, 0.040), Vector2(0.165, 0.075), Vector2(0.205, 0.150), Vector2(0.226, 0.235), Vector2(0.232, 0.300), Vector2(0.222, 0.311), Vector2(0.207, 0.303),
		Vector2(0.202, 0.235), Vector2(0.178, 0.150), Vector2(0.138, 0.082), Vector2(0.0, 0.066)]), col, 1.0, 30)
	Homely._hoop(k, at + Vector3.UP * 0.190 * size, 0.2185 * size, 0.0065 * size, BAND if not glass else Color("8fc4b4"), Basis.IDENTITY, 30)
	Homely._hoop(k, at + Vector3(0.262, 0.185, 0.0) * size, 0.070 * size, 0.020 * size, col, Basis(Vector3.RIGHT, PI * 0.5), 18)


## What you see from above: coffee, a rim of crema, the foam and the picture. One flat round, so a
## line that crosses itself is the same colour twice.
static func top(kind: String, art: String, bare := false) -> ArrayMesh:
	var key := kind + art + ("bare" if bare else "")
	bare = bare or not art.is_empty()
	if not _surface.has(key):
		if _surface.size() > 120:
			_surface.erase(_surface.keys()[0])
		var k := MeshKit.new()
		var main: Color = {"coffee": COFFEE, "milk": MILKY, "iced": Color("6a3d25")}.get(kind, COFFEE)
		k.blob(Vector3.ZERO, Vector3(1.0, 0.030, 1.0), main, 4, 30)
		Homely._hoop(k, Vector3.UP * 0.004, 0.955, 0.040, CREMA if kind != "milk" else FOAM, Basis.IDENTITY, 30)
		if kind == "coffee" and not bare:
			for i in 7:
				var a := i * 2.4
				k.blob(Vector3(cos(a) * 0.18 * sqrt(i + 1.0), 0.026, sin(a) * 0.18 * sqrt(i + 1.0)), Vector3(0.060 + 0.015 * (i % 3), 0.010, 0.05), CREMA, 3, 8)
		if kind == "milk" and not bare:
			k.blob(Vector3.UP * 0.026, Vector3(0.60, 0.022, 0.60), FOAM, 4, 24)
		if kind == "iced":
			for i in 3:
				var a := i * 2.1 + 0.4
				Homely._soft(k, Vector3(cos(a) * 0.42, 0.10 + 0.05 * i, sin(a) * 0.42), Vector3(0.46, 0.40, 0.46), 0.09, Color("dff3f7").darkened(0.03 * i), Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.3))
		if not art.is_empty():
			draw(k, Drinks.points(art), FOAM if kind == "milk" else CREMA_LINE)
		_surface[key] = k.commit()
	return _surface[key]


## A soft line through the points, a bit fatter in the middle. The unit is the cup's own rim.
static func draw(k: MeshKit, points: PackedVector2Array, col: Color) -> void:
	var way := smooth(points)
	var n := way.size()
	var fat := func(i: int) -> float: return 0.070 + 0.045 * sin(PI * float(i) / maxi(1, n - 1))
	for i in n:
		var at := Vector3(way[i].x, LINE_Y, way[i].y)
		var r: float = fat.call(i)
		for j in 14:
			k.tri_out(at, at + Vector3(cos(TAU * j / 14.0), 0, sin(TAU * j / 14.0)) * r, at + Vector3(cos(TAU * (j + 1) / 14.0), 0, sin(TAU * (j + 1) / 14.0)) * r, col, at + Vector3.DOWN)
		if i + 1 < n:
			var to := Vector3(way[i + 1].x, LINE_Y, way[i + 1].y)
			var side := (to - at).cross(Vector3.UP).normalized()
			if at.distance_squared_to(to) > 0.0001:
				var next: float = fat.call(i + 1)
				k.quad_out(at - side * r, at + side * r, to + side * next, to - side * next, col, at + Vector3.DOWN)


static func smooth(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size() - 1:
		var a := points[maxi(0, i - 1)]
		var d := points[mini(points.size() - 1, i + 2)]
		var steps := clampi(ceili(points[i].distance_to(points[i + 1]) / 0.09), 1, 8)
		for j in steps:
			out.append(points[i].cubic_interpolate(points[i + 1], a, d, float(j) / steps))
	if not points.is_empty():
		out.append(points[-1])
	return out


static func _cup_mesh(kind: String) -> ArrayMesh:
	var glass := kind == "iced"
	return ElectricLooks._cached("cup%s" % glass, func(k: MeshKit) -> void: cup(k, Vector3.ZERO, 1.0, glass))


## As much of the picture as is drawn by now. Somebody on the staff draws it point by point.
static func shown(c: Dictionary) -> String:
	var art: String = c.get("art", "")
	var since := Clock.now - float(c.get("draw_at", -99.0))
	if art.is_empty() or since < 0.0 or since >= Barista.DRAWS:
		return art
	var n := int(art.length() / 2 * minf(1.0, since / (Barista.DRAWS * 0.85)))
	return art.left(2 * n) if n >= 2 else ""


## An empty one, with a ring of brown where the coffee was.
static func empty() -> ArrayMesh:
	return ElectricLooks._cached("cup_empty", func(k: MeshKit) -> void:
		cup(k)
		Homely._hoop(k, Vector3.UP * 0.225, 0.198, 0.006, COFFEE.lightened(0.12), Basis.IDENTITY, 24)
		k.blob(Vector3(0, 0.073, 0), Vector3(0.10, 0.006, 0.10), COFFEE, 4, 16))


## The cup under the machine: the same cup, with as much in it as ran in so far.
static func dress(root: Node3D, base: Base, c: Dictionary, fill: float) -> void:
	var kind: String = c.kind
	var art := shown(c)
	var state := "%s %s" % [kind, art]
	if root.get_meta("state", "") != state:
		root.set_meta("state", state)
		KitchenLooks._clear(root)
		var body := base._mesh(root, _cup_mesh(kind))
		body.scale = Vector3.ONE * ElectricLooks.CUP_SIZE
		var full := base._mesh(root, top(kind, art))
		full.name = "Full"
	var full: MeshInstance3D = root.get_node("Full")
	full.visible = fill > 0.02 or kind == "iced"
	var r := radius(fill) * ElectricLooks.CUP_SIZE
	full.scale = Vector3(r, r, r)
	full.position.y = level(fill) * ElectricLooks.CUP_SIZE + (0.0006 * sin(Clock.now * 9.0) if float(c.get("from", 0.0)) > 0.0 else 0.0)


## A cup as a thing: "cup:milk:" and its picture. Copied out of the two meshes into one.
static func mesh(dish: String) -> ArrayMesh:
	var kind := dish.get_slice(":", 1)
	var art := dish.get_slice(":", 2)
	if not Drinks.KINDS.has(kind):
		kind = "coffee"
	return ElectricLooks._cached(dish, func(k: MeshKit) -> void:
		cup(k, Vector3.ZERO, 1.0, kind == "iced")
		var from := top(kind, art).surface_get_arrays(0)
		var r := radius(1.0)
		for v: Vector3 in from[Mesh.ARRAY_VERTEX]:
			k.verts.append(v * r + Vector3.UP * level(0.97))
		k.norms.append_array(from[Mesh.ARRAY_NORMAL])
		k.cols.append_array(from[Mesh.ARRAY_COLOR]))


# ------------------------------------------------------------------ the plant

static func bean(k: MeshKit, at: Vector3, turn: float, r: float) -> void:
	var b := Basis(Vector3.UP, turn)
	k.blob(at, Vector3(r * 1.25, r * 0.72, r * 0.95), Color("7b4a2c"), 5, 9)
	k.rod(at + b * Vector3(-r * 0.85, r * 0.66, 0), at + b * Vector3(r * 0.85, r * 0.66, 0), r * 0.13, r * 0.13, 5, Color("3f2417"))


static func item(k: MeshKit, id: String) -> bool:
	if id != ElectricData.BEANS:
		return BarLooks.item(k, id)
	for i in 7:
		var a := i * TAU / 6.0
		var r := 0.25 if i < 6 else 0.0
		bean(k, Vector3(cos(a) * r, -0.22 if i < 6 else -0.03, sin(a) * r), a * 1.7 + 0.4, 0.155)
	k.blob(Vector3(0.20, 0.13, 0.12), Vector3.ONE * 0.115, CHERRY, 8, 14)
	k.blob(Vector3(0.02, 0.19, 0.17), Vector3.ONE * 0.105, CHERRY.lightened(0.08), 8, 14)
	SmoresLooks.leaf(k, Vector3(0.09, 0.27, 0.10), 2.5, 0.36, LEAF, 0.5)
	k.rod(Vector3(0.09, 0.27, 0.10), Vector3(0.19, 0.22, 0.12), 0.012, 0.012, 6, Color("7a8a4a"))
	return true


## Garden: `step` 0 to 4. A sprout with two round leaves, a small shrub, white flowers, green fruit,
## and red cherries close along the branches.
static func crop(k: MeshKit, id: String, step: int) -> bool:
	if id != ElectricData.CROP:
		return false
	var tall: float = [0.075, 0.20, 0.35, 0.44, 0.48][step]
	var bark := Color("8a6a4b")
	var lean := Vector3(0.014, 0, -0.008) * (step + 1)
	var crown := Vector3.UP * tall + lean
	if step == 0:
		k.rod(Vector3.ZERO, crown, 0.012, 0.009, 7, Color("8fb35c"))
		for i in 2:
			SmoresLooks.leaf(k, crown, i * PI + 0.4, 0.085, Color("7fb45c"), 0.42)
		return true
	k.rod(Vector3.ZERO, crown * 0.6, 0.013 + 0.005 * step, 0.010 + 0.003 * step, 8, bark)
	k.rod(crown * 0.6, crown, 0.010 + 0.003 * step, 0.007, 8, bark.lightened(0.08))
	# Branches in pairs, each pair across the last, leaves in twos along them.
	var pairs: int = [0, 1, 2, 3, 3][step]
	for i in pairs:
		var high: float = lerpf(0.34, 0.86, i / 2.0) if pairs > 1 else 0.55
		var from := crown * high
		var long: float = (0.17 - 0.030 * i) * [0.0, 0.62, 0.88, 1.0, 1.06][step]
		for s in 2:
			var a := i * PI * 0.5 + s * PI + 0.35
			var out := Vector3(cos(a), 0.30, sin(a))
			var tip := from + out * long
			k.rod(from, tip, 0.0085, 0.006, 6, bark.lightened(0.05))
			for j in 2:
				var foot := from.lerp(tip, 0.55 + 0.40 * j)
				for side: float in [-1.0, 1.0]:
					SmoresLooks.leaf(k, foot, a + side * (0.95 - 0.35 * j), 0.082 + 0.012 * step, LEAF.lightened(0.05 * ((i + j) % 3)), 0.16)
			SmoresLooks.leaf(k, tip, a, 0.080 + 0.010 * step, LEAF.lightened(0.12), 0.05)
			for j in 3:
				var way := 0.30 + 0.24 * j
				var spot := from.lerp(tip, way) + Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5)) * 0.016 * (1 if j % 2 else -1)
				match step:
					2:
						if j < 2:
							GardenLooks._bloom(k, spot + Vector3.UP * 0.028, 0.026, Color("fffaf0"), Color("f6dc8a"), 5)
					3:
						k.blob(spot + Vector3(0, -0.012, 0), Vector3(0.018, 0.020, 0.018), Color("9cbb55").lightened(0.06 * j), 5, 9)
					4:
						for q in 2:
							var p := spot + Vector3(0.017 * (q * 2 - 1), -0.014 - 0.007 * q, 0.012 * (q * 2 - 1))
							k.blob(p, Vector3(0.0235, 0.0255, 0.0235), CHERRY.lightened(0.07 * ((j + q) % 3)), 6, 10)
							k.blob(p + Vector3(-0.007, 0.014, 0.009), Vector3(0.006, 0.005, 0.006), Color("ffb3ac"), 3, 6)
	for i in 4:
		SmoresLooks.leaf(k, crown, i * PI * 0.5 + 0.2, 0.055 + 0.012 * step, Color("6fae58"), 0.75)
	return true
