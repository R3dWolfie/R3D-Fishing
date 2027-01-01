class_name PrintLooks
extends RefCounted
## What printed things look like, and what the game knows about them. Every model is made of round parts that are
## cut into layers all the way across, so each one wears the fine rings a printer leaves.
##
## A part is painted with one of: MAIN the first colour, TRIM the second (or a paler one of the first),
## DARK for eyes, and GLOW, the first colour with a light in it.

const KIND := "printed_thing"
const PIECES := {KIND: {"name": "Printed thing", "slot": "free", "cost": {}, "size": Vector3(0.36, 0.42, 0.36), "small": true}}
enum { MAIN, TRIM, DARK, GLOW }

static var held := ""                # the one in the paw, for the picture of where it'll stand
static var _met := {}
static var _shapes := {}             # model -> [corners, normals, paint and shade per corner]
static var _meshes := {}
const MET_MOST := 400


# ------------------------------------------------------------------ what the game knows

## The game's list of things learns about a print or a noodle blob the first time it's seen.
static func learn(item: Variant) -> bool:
	if item is not String or not (item.begins_with(PrintData.MARK) or item.begins_with(PrintWork.NOODLE) or item.begins_with(BrassData.MARK)):
		return false
	if _met.has(item) and Items.LIST.has(item):
		return true
	var info := {}
	var it := PrintData.read(item)
	if not it.is_empty():
		info = {"name": title(it.model, it.colors), "place": KIND, "worth": PrintData.price(it.model, it.stars, it.colors), "stars": it.stars,
			"about": "%s  %s. Put it down where you like, or sell it" % ["★".repeat(it.stars), "Printed at home" if PrintData.MODELS.has(it.model) else "Made by hand"]}
	else:
		var n := PrintWork.read_noodles(item)
		if n.is_empty():
			return false
		info = {"name": "Noodle blob", "place": KIND, "worth": PrintWork.NOODLE_WORTH[n[0]] - 1,
			"about": "A print that came loose. Somebody buys it as art, or the printer melts it"}
	if _met.size() > MET_MOST:
		_forget_some()
	_met[item] = true
	Items.LIST[item] = info
	return true


static func _forget_some() -> void:
	for old: String in _met.keys().slice(0, 150):
		if not Save.pack.has(old) and not old in Save.hotbar:
			_met.erase(old)
			_meshes.erase(old)
			Items.LIST.erase(old)
			Items._icons.erase(old)


static func is_one(item: Variant) -> bool:
	return PrintData.is_one(item) or not PrintWork.read_noodles(item).is_empty()


## "Red tugboat"
static func title(model: String, colors: Array) -> String:
	var said := PrintData.words(model, colors)
	said = said.substr(said.find(" ") + 1)
	return said.left(1).to_upper() + said.substr(1)


# ------------------------------------------------------------------ meshes

## The model, centred on its foot, as big as it is. Its front looks along +Z.
static func mesh(item: String) -> ArrayMesh:
	if not _meshes.has(item):
		var it := PrintData.read(item)
		var n := PrintWork.read_noodles(item)
		if BrassData.THINGS.has(it.get("model", "")):
			_meshes[item] = BrassLooks.mesh(it.model, it.colors[0])
		elif not it.is_empty():
			_meshes[item] = painted(it.model, it.colors)
		elif not n.is_empty():
			_meshes[item] = noodles(n[0], PrintData.color(n[1]))
		else:
			return null
	return _meshes[item]


## The second colour, or what stands in for it when there's only one.
static func trim(colors: Array) -> Color:
	var c := PrintData.color(colors[0])
	if colors.size() > 1 and colors[1] != colors[0]:
		return PrintData.color(colors[1])
	return c.darkened(0.17) if c.get_luminance() > 0.72 else c.lerp(Color("fff4de"), 0.42)


static func painted(model: String, colors: Array) -> ArrayMesh:
	var s := shape(model)
	var c := PrintData.color(colors[0])
	var paints := [c, trim(colors), Color("38292f"), c]
	var how: PackedVector2Array = s[2]
	var cols := PackedColorArray()
	cols.resize(how.size())
	for i in how.size():
		var one: Color = paints[int(how[i].x)]
		var k := how[i].y
		cols[i] = Color(one.r * k, one.g * k, one.b * k, 0.42 if how[i].x == GLOW else 1.0)
	return _commit(s[0], s[1], cols)


static func _commit(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func shape(model: String) -> Array:
	if not _shapes.has(model):
		var s := Slices.new()
		s.high = [0.0, 0.0115, 0.0145, 0.018][int(PrintData.MODELS[model].big)]
		match model:
			"tugboat": _tugboat(s)
			"duck": _duck(s)
			"star": _star(s)
			"cup": _cup(s)
			"octopus": _octopus(s)
			"mushroom": _mushroom(s)
			"snail": _snail(s)
			"whale": _whale(s)
			"castle": _castle(s)
			"dragon": _dragon(s)
		_shapes[model] = [s.verts, s.norms, s.how]
	return _shapes[model]


static func tall(model: String) -> float:
	var top := 0.0
	for v: Vector3 in shape(model)[0]:
		top = maxf(top, v.y)
	return top


## Round parts, cut into layers.
class Slices:
	var high := 0.012               # one layer
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var how := PackedVector2Array()       # [paint, shade]
	var _parts := 0

	## `cut` gives the slice at a height: [middle x, middle z, half along, half across, turned by]. `outline` (optional)
	## gives how far out the rim is at an angle, 1 for an ellipse.
	func part(low: float, top: float, cut: Callable, paint: int, sides := 16, outline := Callable(), inside := false) -> void:
		_parts += 1
		low += 0.0006 * (_parts % 9)         # two feet of different colours never lie in one plane
		var ys: Array[float] = [low]
		var seams: Array[bool] = [false]
		# Something tiny is finer than a layer, or an eye would be a diamond.
		var fine := top - low < high * 4.0 or paint == DARK
		var each := (top - low) / 9.0 if fine else high * 0.5
		var i := floori(low / each) + 1
		while i * each < top - each * 0.24:
			if i * each > low + each * 0.24:
				ys.append(i * each)
				seams.append(i % 2 == 0 and not fine)
			i += 1
		ys.append(top)
		seams.append(false)
		var rings: Array[PackedVector3Array] = []
		var mids: Array[Vector3] = []
		for n in ys.size():
			var c: Array = cut.call(clampf(ys[n], low + 0.0004, top - 0.0004))
			var mid := Vector3(c[0], ys[n], c[1])
			var along := Vector2.from_angle(c[4])
			var ring := PackedVector3Array()
			for s in sides:
				var a := TAU * s / sides
				var k: float = outline.call(a) if outline.is_valid() else 1.0
				var u: float = cos(a) * float(c[2]) * k
				var w: float = sin(a) * float(c[3]) * k
				ring.append(mid + Vector3(along.x * u - along.y * w, 0, along.y * u + along.x * w))
			rings.append(ring)
			mids.append(mid)
		# Which way each corner looks, from its neighbours and before the grooves are pressed in.
		var looks: Array[PackedVector3Array] = []
		for n in rings.size():
			var row := PackedVector3Array()
			var over := rings[mini(n + 1, rings.size() - 1)]
			var under := rings[maxi(n - 1, 0)]
			for s in sides:
				var up := over[s] - under[s]
				var round_ := rings[n][(s + 1) % sides] - rings[n][(s + sides - 1) % sides]
				if round_.length_squared() < 1e-9:
					round_ = Vector3(-sin(TAU * s / sides), 0, cos(TAU * s / sides))
				var out := up.cross(round_).normalized()
				if out.dot(rings[n][s] - mids[n]) < 0.0 and rings[n][s].distance_squared_to(mids[n]) > 1e-8:
					out = -out
				if out == Vector3.ZERO:
					out = Vector3.UP if n > 0 else Vector3.DOWN
				row.append(-out if inside else out)
			looks.append(row)
		var groove := high * 0.13
		for n in rings.size():
			if seams[n]:
				for s in sides:
					rings[n][s] -= (rings[n][s] - mids[n]).limit_length(groove) * (-1.0 if inside else 1.0)
		for n in rings.size() - 1:
			var ka := 0.80 if seams[n] else 1.0
			var kb := 0.80 if seams[n + 1] else 1.0
			for s in sides:
				var t := (s + 1) % sides
				var face := (looks[n][s] + looks[n][t] + looks[n + 1][s] + looks[n + 1][t])
				_tri(rings[n][s], rings[n][t], rings[n + 1][t], looks[n][s], looks[n][t], looks[n + 1][t], paint, ka, ka, kb, face)
				_tri(rings[n][s], rings[n + 1][t], rings[n + 1][s], looks[n][s], looks[n + 1][t], looks[n + 1][s], paint, ka, kb, kb, face)
		for end: int in [0, rings.size() - 1]:
			if inside and end > 0:
				continue
			var way := Vector3.DOWN if (end == 0) != inside else Vector3.UP
			for s in sides:
				_tri(mids[end], rings[end][s], rings[end][(s + 1) % sides], way, way, way, paint, 1.0, 1.0, 1.0, way)

	func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, paint: int, ka: float, kb: float, kc: float, face: Vector3) -> void:
		var n := (c - a).cross(b - a)
		if n.length_squared() < 1e-14:
			return
		if n.dot(face) < 0.0:
			verts.append_array([a, c, b])
			norms.append_array([na, nc, nb])
			how.append_array([Vector2(paint, ka), Vector2(paint, kc), Vector2(paint, kb)])
		else:
			verts.append_array([a, b, c])
			norms.append_array([na, nb, nc])
			how.append_array([Vector2(paint, ka), Vector2(paint, kb), Vector2(paint, kc)])

	func ball(at: Vector3, r: Vector3, paint: int, sides := 16) -> void:
		var low := maxf(at.y - r.y, 0.0)
		part(low, at.y + r.y, func(y: float) -> Array:
			var k := sqrt(maxf(0.0, 1.0 - pow((y - at.y) / r.y, 2.0)))
			return [at.x, at.z, r.x * k, r.z * k, 0.0], paint, sides)

	## From one ball to another, whichever way it leans. `flat` makes it thinner from front to back.
	func limb(a: Vector3, ra: float, b: Vector3, rb: float, paint: int, sides := 12, flat := 1.0) -> void:
		var low := maxf(minf(a.y - ra, b.y - rb), 0.0)
		var top := maxf(a.y + ra, b.y + rb)
		var over := Vector2(b.x - a.x, b.z - a.z)
		var u := over.normalized() if over.length() > 0.0001 else Vector2.RIGHT
		part(low, top, func(y: float) -> Array:
			var from := INF
			var to := -INF
			var wide := 0.0
			for i in 25:
				var t := i / 24.0
				var r := lerpf(ra, rb, t)
				var d := y - lerpf(a.y, b.y, t)
				if absf(d) < r:
					var half := sqrt(r * r - d * d)
					from = minf(from, over.length() * t - half)
					to = maxf(to, over.length() * t + half)
					wide = maxf(wide, half)
			if from > to:
				return [a.x, a.z, 0.0, 0.0, 0.0]
			var mid := Vector2(a.x, a.z) + u * (from + to) * 0.5
			return [mid.x, mid.y * flat, (to - from) * 0.5 * (1.0 if absf(u.x) > 0.7 else flat), wide * (flat if absf(u.x) > 0.7 else 1.0), u.angle()], paint, sides)

	## Turned on a wheel: `profile` has [height, radius] from the foot up.
	func turned(at: Vector3, profile: Array, paint: int, sides := 20, deep := 1.0, outline := Callable(), inside := false) -> void:
		part(at.y + float(profile[0][0]), at.y + float(profile[-1][0]), func(y: float) -> Array:
			var r := 0.0
			for i in profile.size() - 1:
				var lo := at.y + float(profile[i][0])
				var hi := at.y + float(profile[i + 1][0])
				if y >= lo and y <= hi:
					r = lerpf(profile[i][1], profile[i + 1][1], (y - lo) / maxf(hi - lo, 0.0001))
			return [at.x, at.z, r, r * deep, 0.0], paint, sides, outline, inside)

	## Two dark eyes.
	func eyes(at: Vector3, apart: float, r: float) -> void:
		for s: float in [-1.0, 1.0]:
			ball(Vector3(at.x + s * apart, at.y, at.z), Vector3(r * 0.85, r * 1.15, r * 0.6), DARK, 10)


static func _squarish(a: float) -> float:
	return 1.0 / pow(pow(absf(cos(a)), 5.0) + pow(absf(sin(a)), 5.0), 0.2)


# ------------------------------------------------------------------ small ones

static func _tugboat(s: Slices) -> void:
	var bow := func(a: float) -> float: return 1.0 + 0.20 * pow(maxf(0.0, sin(a)), 6.0)
	s.turned(Vector3.ZERO, [[0.0, 0.052], [0.02, 0.068], [0.06, 0.082], [0.088, 0.086]], MAIN, 32, 1.42, bow)
	s.turned(Vector3.ZERO, [[0.084, 0.086], [0.092, 0.094], [0.108, 0.094], [0.116, 0.084]], TRIM, 32, 1.42, bow)
	s.turned(Vector3(0, 0, -0.018), [[0.108, 0.054], [0.182, 0.050]], MAIN, 24, 1.05, _squarish)
	s.turned(Vector3(0, 0, -0.018), [[0.180, 0.060], [0.190, 0.066], [0.200, 0.058], [0.208, 0.034]], TRIM, 24, 1.05, _squarish)
	s.turned(Vector3(0, 0, -0.030), [[0.200, 0.024], [0.246, 0.026]], MAIN, 14)
	s.turned(Vector3(0, 0, -0.030), [[0.242, 0.029], [0.250, 0.032], [0.262, 0.032], [0.268, 0.022]], TRIM, 14)
	s.eyes(Vector3(0, 0.150, 0.036), 0.022, 0.0125)
	s.ball(Vector3(0, 0.086, 0.146), Vector3(0.026, 0.022, 0.018), TRIM, 12)
	for x: float in [-1.0, 1.0]:                      # a round bumper on each side
		s.ball(Vector3(x * 0.088, 0.066, 0.01), Vector3(0.015, 0.022, 0.024), DARK, 10)


static func _duck(s: Slices) -> void:
	s.ball(Vector3(0, 0.074, -0.012), Vector3(0.092, 0.084, 0.116), MAIN, 20)
	s.limb(Vector3(0, 0.095, -0.090), 0.040, Vector3(0, 0.150, -0.138), 0.014, MAIN, 12)
	s.ball(Vector3(0, 0.196, 0.048), Vector3(0.070, 0.066, 0.066), MAIN, 18)
	s.limb(Vector3(0, 0.255, 0.040), 0.013, Vector3(0, 0.276, 0.014), 0.007, MAIN, 8)
	s.ball(Vector3(0, 0.178, 0.118), Vector3(0.037, 0.0135, 0.036), TRIM, 14)
	s.ball(Vector3(0, 0.190, 0.108), Vector3(0.026, 0.0125, 0.028), TRIM, 12)
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(x * 0.084, 0.094, -0.022), Vector3(0.022, 0.040, 0.062), TRIM, 14)
	s.eyes(Vector3(0, 0.212, 0.103), 0.034, 0.0125)


static func _star(s: Slices) -> void:
	var mid := Vector3(0, 0.142, 0)
	for i in 5:
		var a := PI * 0.5 + TAU * i / 5.0
		s.limb(mid + Vector3(cos(a), sin(a), 0) * 0.026, 0.054, mid + Vector3(cos(a), sin(a), 0) * 0.126, 0.020, MAIN, 16, 0.86)
	s.ball(mid, Vector3(0.076, 0.074, 0.060), MAIN, 18)
	s.eyes(mid + Vector3(0, 0.014, 0.053), 0.026, 0.013)
	for x: float in [-1.0, 1.0]:
		s.ball(mid + Vector3(x * 0.048, -0.012, 0.042), Vector3(0.014, 0.010, 0.012), TRIM, 10)
	_smile(s, mid + Vector3(0, -0.006, 0.058), 0.016, 0.0045)
	s.turned(Vector3.ZERO, [[0.0, 0.092], [0.010, 0.098], [0.018, 0.090]], TRIM, 24, 0.60)


## A few dark beads in a bow.
static func _smile(s: Slices, at: Vector3, wide: float, r: float) -> void:
	for i in 9:
		var x := (i - 4) * 0.25
		s.ball(at + Vector3(x * wide, -wide * 0.42 * (1.0 - x * x), -absf(x) * wide * 0.12), Vector3.ONE * r * 0.9, DARK, 6)


static func _cup(s: Slices) -> void:
	var wave := func(a: float) -> float: return 1.0 + 0.045 * cos(a * 9.0)
	s.turned(Vector3.ZERO, [[0.0, 0.060], [0.012, 0.070], [0.090, 0.076], [0.140, 0.078]], MAIN, 36, 1.0, wave)
	# The rim, and the hollow in it.
	s.turned(Vector3.ZERO, [[0.134, 0.080], [0.142, 0.086], [0.156, 0.086], [0.162, 0.080]], TRIM, 26)
	s.turned(Vector3(0, 0.1626, 0), [[0.0, 0.064], [0.0006, 0.063]], DARK, 20)
	for one: Array in [[Vector3(-0.026, 0.12, 0.012), Vector3(-0.062, 0.262, 0.004), TRIM], [Vector3(0.026, 0.12, -0.014), Vector3(0.050, 0.290, -0.030), MAIN], [Vector3(0.006, 0.12, 0.022), Vector3(0.012, 0.236, 0.040), TRIM]]:
		var way: Vector3 = (one[1] - one[0]).normalized()
		s.limb(one[0], 0.0155, one[1], 0.0155, one[2], 10)
		s.limb(one[1] + way * 0.008, 0.013, one[1] + way * 0.030, 0.005, DARK, 8)
	s.eyes(Vector3(0, 0.086, 0.077), 0.024, 0.0125)
	_smile(s, Vector3(0, 0.066, 0.079), 0.015, 0.0045)


# ------------------------------------------------------------------ bigger ones

static func _octopus(s: Slices) -> void:
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var out := Vector3(sin(a), 0, cos(a))
		var side := Vector3(out.z, 0, -out.x) * (1.0 if i % 2 else -1.0)
		s.limb(out * 0.060 + Vector3.UP * 0.105, 0.046, out * 0.130 + Vector3.UP * 0.034, 0.034, MAIN, 12)
		s.limb(out * 0.130 + Vector3.UP * 0.034, 0.034, out * 0.172 + side * 0.022 + Vector3.UP * 0.036, 0.026, MAIN, 12)
		s.limb(out * 0.172 + side * 0.022 + Vector3.UP * 0.036, 0.026, out * 0.182 + side * 0.050 + Vector3.UP * 0.066, 0.016, TRIM, 10)
	s.ball(Vector3(0, 0.205, -0.006), Vector3(0.126, 0.128, 0.118), MAIN, 24)
	s.eyes(Vector3(0, 0.190, 0.108), 0.050, 0.021)
	_smile(s, Vector3(0, 0.164, 0.110), 0.020, 0.006)
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(x * 0.084, 0.162, 0.082), Vector3(0.018, 0.012, 0.014), TRIM, 10)
	# A knitted cap, a little to one side.
	s.turned(Vector3(0.020, 0.290, -0.010), [[0.0, 0.086], [0.016, 0.092], [0.030, 0.084]], TRIM, 20)
	s.turned(Vector3(0.022, 0.314, -0.010), [[0.0, 0.074], [0.026, 0.060], [0.044, 0.034], [0.050, 0.014]], TRIM, 18)
	s.ball(Vector3(0.024, 0.374, -0.010), Vector3.ONE * 0.020, MAIN, 12)


static func _mushroom(s: Slices) -> void:
	s.turned(Vector3.ZERO, [[0.0, 0.086], [0.016, 0.094], [0.050, 0.080], [0.130, 0.062], [0.200, 0.064]], TRIM, 22)
	s.turned(Vector3.ZERO, [[0.172, 0.128], [0.182, 0.162], [0.204, 0.176], [0.236, 0.170], [0.276, 0.146], [0.310, 0.110], [0.334, 0.066], [0.344, 0.026]], GLOW, 26)
	for one: Array in [[0.35, 0.236, 0.030], [1.75, 0.262, 0.026], [2.9, 0.230, 0.028], [4.2, 0.258, 0.030], [5.4, 0.226, 0.024], [0.95, 0.312, 0.022], [3.6, 0.316, 0.024], [5.3, 0.304, 0.018]]:
		var y: float = one[1]
		var r := lerpf(0.170, 0.146, (y - 0.236) / 0.04) if y < 0.276 else lerpf(0.146, 0.106, (y - 0.276) / 0.036)
		r -= 0.010
		s.ball(Vector3(sin(one[0]) * r, y - 0.004, cos(one[0]) * r), Vector3.ONE * float(one[2]), TRIM, 14)
	s.eyes(Vector3(0, 0.108, 0.064), 0.026, 0.0145)
	_smile(s, Vector3(0, 0.088, 0.069), 0.016, 0.005)
	for x: float in [-1.0, 1.0]:                      # a small one on either side
		var at := Vector3(x * 0.100, 0, 0.056 + 0.022 * x)
		s.turned(at, [[0.0, 0.026], [0.050, 0.019]], TRIM, 12)
		s.turned(at, [[0.040, 0.030], [0.050, 0.044], [0.068, 0.038], [0.086, 0.014]], GLOW, 14)


static func _snail(s: Slices) -> void:
	s.limb(Vector3(0, 0.042, 0.105), 0.050, Vector3(0, 0.026, -0.165), 0.020, MAIN, 16)
	s.limb(Vector3(0, 0.050, 0.095), 0.050, Vector3(0, 0.150, 0.142), 0.046, MAIN, 16)
	s.ball(Vector3(0, 0.166, 0.146), Vector3(0.054, 0.050, 0.052), MAIN, 16)
	for x: float in [-1.0, 1.0]:
		s.limb(Vector3(x * 0.024, 0.200, 0.146), 0.013, Vector3(x * 0.044, 0.254, 0.156), 0.011, MAIN, 10)
		s.ball(Vector3(x * 0.045, 0.268, 0.158), Vector3.ONE * 0.022, MAIN, 12)
		s.ball(Vector3(x * 0.046, 0.270, 0.176), Vector3(0.0105, 0.0135, 0.008), DARK, 8)
		s.ball(Vector3(x * 0.040, 0.156, 0.186), Vector3(0.011, 0.008, 0.009), TRIM, 8)
	_smile(s, Vector3(0, 0.166, 0.197), 0.014, 0.0045)
	# The shell, with a coil on both sides.
	var mid := Vector3(0, 0.166, -0.036)
	s.ball(mid, Vector3(0.094, 0.124, 0.122), TRIM, 24)
	for x: float in [-1.0, 1.0]:
		var was := Vector3.INF
		for i in 17:
			var t := i / 16.0
			var a := -0.6 + t * TAU * 1.75
			var r := lerpf(0.086, 0.012, pow(t, 0.8))
			var k := r / 0.122
			var at := mid + Vector3(x * (0.094 * sqrt(1.0 - k * k) - 0.004), sin(a) * r, cos(a) * r)
			if was.is_finite():
				s.limb(was, 0.0105, at, 0.0105, MAIN, 8)
			was = at


# ------------------------------------------------------------------ the biggest

static func _whale(s: Slices) -> void:
	s.ball(Vector3(0, 0.176, 0.050), Vector3(0.166, 0.162, 0.206), MAIN, 28)
	s.ball(Vector3(0, 0.122, 0.062), Vector3(0.163, 0.124, 0.200), TRIM, 28)
	s.limb(Vector3(0, 0.170, -0.070), 0.122, Vector3(0, 0.236, -0.226), 0.042, MAIN, 20)
	s.limb(Vector3(0, 0.236, -0.226), 0.042, Vector3(0, 0.318, -0.262), 0.028, MAIN, 14)
	for x: float in [-1.0, 1.0]:
		s.limb(Vector3(x * 0.014, 0.322, -0.262), 0.032, Vector3(x * 0.100, 0.366, -0.268), 0.026, MAIN, 14)
		s.limb(Vector3(x * 0.100, 0.366, -0.268), 0.026, Vector3(x * 0.146, 0.360, -0.274), 0.012, MAIN, 12)
		s.limb(Vector3(x * 0.140, 0.120, 0.070), 0.040, Vector3(x * 0.236, 0.056, 0.030), 0.020, MAIN, 14)
		s.ball(Vector3(x * 0.138, 0.196, 0.160), Vector3(0.017, 0.024, 0.017), DARK, 12)
		s.ball(Vector3(x * 0.142, 0.154, 0.150), Vector3(0.017, 0.012, 0.020), MAIN, 10)
		# Water out of the top, in two soft curls.
		s.limb(Vector3(0, 0.330, 0.050), 0.018, Vector3(x * 0.026, 0.392, 0.050), 0.020, TRIM, 12)
		s.limb(Vector3(x * 0.026, 0.392, 0.050), 0.020, Vector3(x * 0.064, 0.420, 0.050), 0.021, TRIM, 12)
		s.limb(Vector3(x * 0.064, 0.420, 0.050), 0.021, Vector3(x * 0.090, 0.392, 0.050), 0.018, TRIM, 12)


static func _castle(s: Slices) -> void:
	s.turned(Vector3.ZERO, [[0.0, 0.196], [0.020, 0.200], [0.150, 0.186]], MAIN, 32, 0.86, _squarish)
	for i in 5:                                        # round teeth along the front and back of the wall
		for z: float in [-1.0, 1.0]:
			s.ball(Vector3((i - 2) * 0.062, 0.156, z * 0.150), Vector3(0.022, 0.026, 0.020), MAIN, 10)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var at := Vector3(x * 0.176, 0, z * 0.148)
			var up := 0.03 if x * z > 0.0 else 0.0
			s.turned(at, [[0.0, 0.066], [0.030, 0.062], [0.200 + up, 0.056], [0.226 + up, 0.070], [0.250 + up, 0.070]], MAIN, 18)
			s.turned(at, [[0.244 + up, 0.074], [0.256 + up, 0.080], [0.300 + up, 0.050], [0.350 + up, 0.014], [0.360 + up, 0.004]], TRIM, 18)
	s.turned(Vector3(0, 0, -0.02), [[0.140, 0.104], [0.330, 0.092], [0.354, 0.112], [0.384, 0.112]], MAIN, 24)
	s.turned(Vector3(0, 0, -0.02), [[0.378, 0.118], [0.392, 0.126], [0.450, 0.078], [0.510, 0.024], [0.522, 0.008]], TRIM, 24)
	s.limb(Vector3(0, 0.516, -0.02), 0.007, Vector3(0, 0.582, -0.02), 0.007, MAIN, 8)
	s.limb(Vector3(0.010, 0.566, -0.02), 0.017, Vector3(0.052, 0.560, -0.02), 0.008, TRIM, 10, 0.6)
	# The gate, and round windows.
	s.part(0.0, 0.112, func(y: float) -> Array: return [0.0, 0.156, 0.046 * (1.0 if y < 0.066 else sqrt(maxf(0.0, 1.0 - pow((y - 0.066) / 0.046, 2.0)))), 0.026, 0.0], TRIM, 24, _squarish)
	s.part(0.0, 0.098, func(y: float) -> Array: return [0.0, 0.168, 0.034 * (1.0 if y < 0.064 else sqrt(maxf(0.0, 1.0 - pow((y - 0.064) / 0.034, 2.0)))), 0.020, 0.0], DARK, 24, _squarish)
	s.eyes(Vector3(0, 0.262, 0.072), 0.036, 0.020)
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(x * 0.176, 0.150, 0.203), Vector3(0.014, 0.020, 0.010), DARK, 10)


static func _dragon(s: Slices) -> void:
	s.ball(Vector3(0, 0.150, -0.010), Vector3(0.128, 0.156, 0.122), MAIN, 26)
	s.ball(Vector3(0, 0.140, 0.032), Vector3(0.094, 0.126, 0.096), TRIM, 22)
	s.limb(Vector3(0, 0.250, -0.006), 0.084, Vector3(0, 0.350, 0.030), 0.076, MAIN, 20)
	s.ball(Vector3(0, 0.396, 0.040), Vector3(0.112, 0.094, 0.100), MAIN, 24)
	s.ball(Vector3(0, 0.368, 0.114), Vector3(0.066, 0.048, 0.056), TRIM, 20)
	s.eyes(Vector3(0, 0.420, 0.126), 0.050, 0.020)
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(x * 0.022, 0.388, 0.162), Vector3(0.008, 0.007, 0.006), DARK, 8)
		s.limb(Vector3(x * 0.056, 0.468, 0.014), 0.024, Vector3(x * 0.082, 0.544, -0.020), 0.009, TRIM, 12)
		s.limb(Vector3(x * 0.096, 0.420, 0.020), 0.026, Vector3(x * 0.160, 0.452, -0.004), 0.010, MAIN, 12, 0.8)
		s.limb(Vector3(x * 0.088, 0.036, 0.040), 0.046, Vector3(x * 0.104, 0.030, 0.118), 0.036, MAIN, 14)
		s.limb(Vector3(x * 0.104, 0.214, 0.050), 0.034, Vector3(x * 0.076, 0.176, 0.118), 0.024, MAIN, 12)
		# A small wing: three soft fingers.
		var root := Vector3(x * 0.080, 0.230, -0.100)
		s.limb(root, 0.036, Vector3(x * 0.216, 0.356, -0.150), 0.024, TRIM, 14)
		s.limb(root, 0.036, Vector3(x * 0.240, 0.290, -0.156), 0.026, TRIM, 14)
		s.limb(root, 0.036, Vector3(x * 0.214, 0.224, -0.150), 0.024, TRIM, 14)
	for i in 5:                                        # and a row of round spikes down the back
		var at: Vector3 = [Vector3(0, 0.482, -0.018), Vector3(0, 0.424, -0.066), Vector3(0, 0.332, -0.066), Vector3(0, 0.246, -0.112), Vector3(0, 0.160, -0.136)][i]
		s.ball(at, Vector3(0.013, 0.026, 0.026) * (1.0 - 0.05 * i), TRIM, 10)
	var tail := [Vector3(0, 0.060, -0.090), Vector3(0.070, 0.044, -0.176), Vector3(0.166, 0.036, -0.172), Vector3(0.226, 0.044, -0.096), Vector3(0.236, 0.092, -0.030)]
	for i in 4:
		s.limb(tail[i], 0.060 - i * 0.012, tail[i + 1], 0.048 - i * 0.012, MAIN, 14)
	s.limb(Vector3(0.236, 0.108, -0.026), 0.030, Vector3(0.236, 0.158, -0.014), 0.008, TRIM, 12)


# ------------------------------------------------------------------ noodles

## A round thread along these points, softly shaded.
static func thread(k: MeshKit, points: Array, r: float, col: Color, sides := 6) -> void:
	var last := Vector3.ZERO
	var rings: Array = []
	for i in points.size():
		var way: Vector3 = ((points[mini(i + 1, points.size() - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		if last != Vector3.ZERO:
			side = (last - way * last.dot(way)).normalized()
		last = side
		var up := way.cross(side)
		var ring: Array = []
		for s in sides:
			var a := TAU * s / sides
			ring.append(side * cos(a) + up * sin(a))
		rings.append(ring)
	for i in points.size() - 1:
		for s in sides:
			var t := (s + 1) % sides
			var a: Vector3 = points[i]
			var b: Vector3 = points[i + 1]
			for tri: Array in [[a, rings[i][s], b, rings[i + 1][t], a, rings[i][t]], [a, rings[i][s], b, rings[i + 1][s], b, rings[i + 1][t]]]:
				var x: Vector3 = tri[0] + tri[1] * r
				var y: Vector3 = tri[2] + tri[3] * r
				var z: Vector3 = tri[4] + tri[5] * r
				var flip: bool = (z - x).cross(y - x).dot(tri[1] + tri[3] + tri[5]) < 0.0
				k.verts.append_array([x, z, y] if flip else [x, y, z])
				k.norms.append_array([tri[1], tri[5], tri[3]] if flip else [tri[1], tri[3], tri[5]])
				k.cols.append_array([col, col, col])


## A heap of it. `far` is how much has come out so far.
static func noodles(filament: int, c: Color, far := 1.0) -> ArrayMesh:
	var key := "noodles %d %s %d" % [filament, c.to_html(false), roundi(far * 12.0)]
	if _meshes.has(key):
		return _meshes[key]
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + filament
	var wide := 0.066 + 0.017 * filament
	var strands := 11 + filament * 2
	for n in ceili(strands * maxf(far, 0.05)):
		var part := n / float(strands)               # the first ones lie at the bottom, the last ones on top
		var points: Array = []
		var a := rng.randf() * TAU
		var lean := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.15, 0.95))
		var mid := Vector3(rng.randf_range(-0.55, 0.55), 0, rng.randf_range(-0.55, 0.55)) * wide * (1.0 - part * 0.8)
		mid.y = wide * (0.12 + 0.95 * part)
		var r := wide * rng.randf_range(0.40, 0.62)
		var spin := rng.randf_range(0.24, 0.40) * (1.0 if n % 2 else -1.0)
		var runs := rng.randf_range(0.15, 0.5)
		for i in 30:
			var t := i / 29.0
			var at := mid + lean * Vector3(cos(a) * r, 0.010 * sin(a * 2.3), sin(a) * r * 0.8) + Vector3(cos(n * 2.4), 0, sin(n * 2.4)) * wide * runs * (t - 0.5)
			at.y = maxf(at.y - wide * 0.5 * maxf(0.0, Vector2(at.x, at.z).length() / wide - 0.7), 0.009 + 0.0016 * (n % 4))
			points.append(at)
			a += spin * (0.75 + 0.5 * sin(t * 11.0 + n))
		thread(k, points, 0.0072 + 0.0006 * filament, c.lightened(0.10) if n % 3 == 0 else (c.darkened(0.12) if n % 3 == 1 else c), 7)
	_meshes[key] = k.commit()
	return _meshes[key]


## A tiny swirl, the kind that falls into the bucket. Stands on its foot, 4.5 cm across.
static func squirt(c: Color) -> ArrayMesh:
	var key := "squirt " + c.to_html(false)
	if not _meshes.has(key):
		var k := MeshKit.new()
		var points: Array = []
		for i in 40:
			var t := i / 39.0
			var r := 0.0165 * (1.0 - t) + 0.001
			points.append(Vector3(cos(t * TAU * 3.1) * r, 0.008 + 0.036 * t, sin(t * TAU * 3.1) * r))
		thread(k, points, 0.0085, c, 7)
		k.blob(Vector3(0, 0.012, 0), Vector3(0.017, 0.012, 0.017), c, 5, 9)
		k.blob(Vector3(0.0, 0.047, 0.0), Vector3(0.0085, 0.011, 0.0085), c, 5, 7)
		_meshes[key] = k.commit()
	return _meshes[key]


# ------------------------------------------------------------------ standing about as decoration

static func sample() -> ArrayMesh:
	return mesh(held if is_one(held) else PrintData.id("duck", 3, ["sunflower"]))


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var item: Variant = p.data.get("item")
	if not learn(item):
		return
	if BrassData.THINGS.has(PrintData.read(item).get("model", "")):
		BrassToys.furnish(base, p, root, body)          # some of them do something
		return
	var node := base._mesh(root, mesh(item))
	node.set_meta("keep_color", true)
	var box := node.mesh.get_aabb()
	KitchenLooks._round_shape(body, Vector3(0, box.size.y * 0.5, 0), maxf(0.07, minf(box.size.x, box.size.z) * 0.46), box.size.y)
	light(base, root, item)


static func light(base: Base, root: Node3D, item: String) -> OmniLight3D:
	var it := PrintData.read(item)
	if it.get("model", "") != "mushroom":
		return null
	return base._glow(root, Vector3(0, 0.30, 0.10), PrintData.color(it.colors[0]).lerp(Color("ffdca0"), 0.55), 3.2, 0.55)


## Looking at one that stands somewhere: what it is.
static func words(p: Base.Piece) -> String:
	var item: Variant = p.data.get("item")
	if not learn(item):
		return ""
	var it := PrintData.read(item)
	return Items.name_of(item) + ("  " + "★".repeat(it.stars) if not it.is_empty() else "")
