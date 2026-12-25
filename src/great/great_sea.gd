class_name GreatSea
## What the sea does when something that big goes through it: a hill of water that runs ahead of
## her, a swollen rim where she breaks the surface, rings that run over the whole bay, and the
## white water that stays behind. Boats, swimmers and everything that floats ask Ocean.height(),
## which adds height() from here; shaders/sea_level.gdshaderinc does the same sum for what is
## drawn. All of it follows from the second of the act and from how she moves.

const HOME := GreatShores.HOME
const STAYS := 15.0                  # seconds until the last white patches are gone
const LASTS := 21.0                  # and a ring
const MOST := 8                      # rings at once
const RIDGE_WIDE := 33.0
const DOME := 2.0

static var on := false
static var leaping := false          # in the leap and just after it the rain is hers too
static var hill := Vector4.ZERO      # x, z, how high, which way it runs
static var hill_long := Vector4(34, 120, 30, 0)              # how far it reaches ahead, behind and to the side, and what it is: 1 a hill, 2 a dome
static var wells: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]                 # x, z, how high the rim is, how wide
static var rings: Array[Vector4] = []                      # which map of shores, seconds since, how high, how much slower than usual
static var white: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]        # x, z, how wide, how much
static var ridge := PackedVector3Array()        # x, z, how high the sea stands there: along her back, past the end of the pier
static var heaves := 0.0             # how much the bay heaves after all that, 0 to about 1.2
static var rain := Vector4.ZERO      # x, z where it comes from, how far it has come, how heavy it is
static var first := 0.0              # the few big drops that come before it, 0 to 1
static var above := 0.0              # how much runs off her onto us (GreatSplash)
static var shores: GreatShores
static var now := 0.0                # the second of the act
static var _ridge_box := Rect2()


static func step(t: float, m: GreatMotion, leaps := false) -> void:
	on = true
	leaping = leaps
	now = t
	shores = GreatShores.of(m) if not m.live else null            # far out her waves don't reach a beach
	if shores != null:
		shores.use()
	var hits := m.all_hits()
	rings.clear()
	var patches: Array[Vector4] = []
	heaves = 0.0
	for i in hits.size():
		var h: Dictionary = hits[i]
		var since: float = t - float(h.when)
		if shores != null and float(h.ring) > 0.0 and since > 0.0 and since < LASTS and shores.ready:
			var high: float = float(h.ring) * shores.gains[i] * smoothstep(0.0, 0.5, since) * exp(-since / 14.0) * (1.0 - smoothstep(LASTS - 6.0, LASTS, since))
			rings.append(Vector4(i, since, high, shores.paces[i]))
		heaves += minf(float(h.power) / 90.0, 0.9) * smoothstep(0.0, 5.0, since) * exp(-maxf(since, 0.0) / 17.0)
		since = t - float(h.white_when)
		if since > 0.0 and float(h.patch) > 0.0:
			var after := maxf(0.0, since - float(h.rest))
			patches.append(Vector4(h.white_at.x, h.white_at.y, float(h.patch) * (1.0 + 0.6 * (1.0 - exp(-since * 0.9))) + after * 2.0, smoothstep(0.0, 0.5, since) * (1.0 - smoothstep(1.5, STAYS - 2.5, after))))
	heaves = 1.25 * (1.0 - exp(-heaves))
	_rain(t, hits)
	if rings.size() > MOST:
		rings.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.z > b.z)
		rings.resize(MOST)
	patches.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w * a.z > b.w * b.z)
	for i in 4:
		white[i] = patches[i] if i < patches.size() else Vector4.ZERO
	var hump := m.swell(t)
	hill = hump[0]
	hill_long = hump[1]
	if shores != null and hill_long.w > 0.5 and shores.ready and not shores.washes.is_empty():
		hill.z = 0.0                     # the wave that runs over the pier is one of the rings
	hill_long.w = DOME if is_equal_approx(hill_long.x, hill_long.y) else 1.0
	ridge = m.bulge(t)
	_ridge_box = Rect2()
	for i in ridge.size():
		var p := Vector2(ridge[i].x, ridge[i].y)
		_ridge_box = Rect2(p, Vector2.ZERO) if i == 0 else _ridge_box.expand(p)
	_ridge_box = _ridge_box.grow(RIDGE_WIDE * 3.0)
	var cuts := m.cuts(t)
	for i in 2:
		var c: Vector4 = cuts[i]
		if c.w > 0.0:
			wells[i] = Vector4(c.x, c.y, c.w * 3.4 * smoothstep(5.0, 24.0, c.z), c.z * 1.10)
		else:
			wells[i].z = move_toward(wells[i].z, 0.0, 0.12)
	tell()


const FIRST := 1.0                   # seconds from the blow to the first drops
const WALL := 1.6                    # until the wall of rain sets out
const RUNS := 34.0                   # metres a second
const POURS := 5.4                   # from then on it thins
const DRIES := 9.2

## All that water comes down again: first a few heavy drops, then a wall of rain that runs over the
## bay from where she hit it, then less and less. The blow that throws up most is the one that counts.
static func _rain(t: float, hits: Array) -> void:
	rain = Vector4.ZERO
	first = 0.0
	for h: Dictionary in hits:
		if float(h.high) > 0.0:
			continue
		var much := 1.0 if float(h.sheet) > 0.5 else 0.0
		if much <= 0.0:
			continue
		var since: float = t - float(h.when)
		first = maxf(first, GreatTimes.between(since, FIRST, FIRST + 0.5, WALL + 3.5, WALL + 5.0))
		var strong := much * smoothstep(WALL, WALL + 0.8, since) * (1.0 - smoothstep(0.0, 1.0, inverse_lerp(POURS, DRIES, since)) * 0.93) * (1.0 - smoothstep(DRIES + 1.0, DRIES + 5.0, since))
		if strong > rain.w:
			rain = Vector4(h.at.x, h.at.y, maxf(0.0, since - WALL) * RUNS, strong)


## How hard it rains there, 0 to 1. The same as sea_rain_at() in shaders/sea_rain.gdshaderinc.
static func rain_at(at: Vector3) -> float:
	if not on:
		return 0.0
	var off := Vector2(at.x, at.z).distance_to(Vector2(rain.x, rain.y))
	return maxf(maxf(rain.w * smoothstep(rain.z + 7.0, rain.z - 9.0, off), 0.10 * first), above)


static func stop() -> void:
	on = false
	leaping = false
	rain = Vector4.ZERO
	first = 0.0
	above = 0.0
	hill = Vector4.ZERO
	heaves = 0.0
	ridge.clear()
	rings.clear()
	shores = null
	GreatShores.forget()
	for list: Array[Vector4] in [wells, white]:
		list.fill(Vector4.ZERO)
	tell()


static func tell() -> void:
	RenderingServer.global_shader_parameter_set("sea_rain", rain)
	RenderingServer.global_shader_parameter_set("sea_stir", Projection(hill, Vector4(hill_long.x, hill_long.y, hill_long.z, hill_long.w if on else 0.0), wells[0], wells[1]))
	var line := PackedFloat32Array()
	line.resize(32)
	for i in ridge.size():
		line[i * 2] = ridge[i].x
		line[i * 2 + 1] = ridge[i].y
		line[16 + i] = ridge[i].z
	line[24] = float(ridge.size())
	line[25] = heaves
	for k in 2:
		var q: Array[Vector4] = []
		for i in 4:
			var o := k * 16 + i * 4
			q.append(Vector4(line[o], line[o + 1], line[o + 2], line[o + 3]))
		RenderingServer.global_shader_parameter_set("sea_ridge" if k == 0 else "sea_ridge_high", Projection(q[0], q[1], q[2], q[3]))
	var eight: Array[Vector4] = rings.duplicate()
	while eight.size() < MOST:
		eight.append(Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("sea_rings", Projection(eight[0], eight[1], eight[2], eight[3]))
	RenderingServer.global_shader_parameter_set("sea_rings_more", Projection(eight[4], eight[5], eight[6], eight[7]))
	RenderingServer.global_shader_parameter_set("sea_white", Projection(white[0], white[1], white[2], white[3]))


## A big wave from the side, the same as wave_shape() in shaders/sea_level.gdshaderinc.
static func wave_shape(u: float, front: float, back: float) -> float:
	if u > 0.0:
		var e := u / front
		var dip := (e - 2.2) / 0.85
		return exp(-1.9 * e * e / (0.30 + e)) - 0.26 * exp(-dip * dip)
	var b := -u / back
	var low := (b - 1.35) / 0.42
	var next := (b - 2.2) / 0.36
	var last := (b - 3.7) / 0.42
	return exp(-1.5 * b * b / (0.22 + b)) - 0.12 * exp(-low * low) + 0.34 * exp(-next * next) + 0.17 * exp(-last * last)


## The same as hill_shape() there.
static func _hill_shape(u: float) -> float:
	if u > 0.0:
		var e := u / (hill_long.x * 0.85)
		var dip := (e - 2.2) / 0.85
		return exp(-1.9 * e * e / (0.30 + e)) - 0.24 * exp(-dip * dip)
	return exp(-u * u / (hill_long.y * hill_long.y))


const HEAVE := [Vector4(0.30, 0.95, 0.121, 0.46), Vector4(-0.52, 0.85, 0.187, 0.34), Vector4(0.83, 0.56, 0.262, 0.23), Vector4(-0.15, 0.99, 0.395, 0.17), Vector4(-0.91, 0.41, 0.61, 0.10)]

static func _heave(x: float, z: float) -> float:
	var sum := 0.0
	for i in 5:
		var w: Vector4 = HEAVE[i]
		var c := cos((x * w.x + z * w.y) * w.z - Ocean.clock * sqrt(9.8 * w.z) + i * 1.9)
		sum += w.w * (c + 0.85 * w.w * w.z * (2.0 * c * c - 1.0))
	return sum * heaves


## The same as sea_stirred() in shaders/sea_level.gdshaderinc.
static func height(x: float, z: float) -> float:
	var sum := _heave(x, z) if heaves >= 0.01 else 0.0
	if hill.z > 0.01:
		var dx := x - hill.x
		var dz := z - hill.y
		if hill_long.w > 1.5:
			sum += hill.z * exp(-(dx * dx + dz * dz) / (hill_long.x * hill_long.x))
		else:
			var a := dx * cos(hill.w) + dz * sin(hill.w)
			var b := dz * cos(hill.w) - dx * sin(hill.w)
			var half := 0.45 * hill_long.z
			a += 0.60 * (sqrt(b * b + half * half) - half)
			b /= 1.25 * hill_long.z
			if b * b < 12.0:
				sum += hill.z * _hill_shape(a) * exp(-b * b)
	if not ridge.is_empty() and _ridge_box.has_point(Vector2(x, z)):
		var most := 0.0
		for i in 7:
			var ax := ridge[i].x
			var az := ridge[i].y
			var bx := ridge[i + 1].x - ax
			var bz := ridge[i + 1].y - az
			var part := clampf(((x - ax) * bx + (z - az) * bz) / (bx * bx + bz * bz), 0.0, 1.0)
			var ox := x - ax - bx * part
			var oz := z - az - bz * part
			var far := (ox * ox + oz * oz) / (RIDGE_WIDE * RIDGE_WIDE)
			if far < 9.0:
				most = maxf(most, lerpf(ridge[i].z, ridge[i + 1].z, part) * exp(-far))
		sum += most
	for w in wells:
		if w.z > 0.01:
			var r := sqrt((x - w.x) * (x - w.x) + (z - w.y) * (z - w.y))
			if r < w.w * 4.0:
				var off := (r - w.w) / (21.0 if r > w.w else 13.0)
				var wide := r / (w.w * 1.9)
				sum += w.z * (exp(-off * off) + 0.34 * sin(x * 0.19 + Ocean.clock * 3.1) * sin(z * 0.23 - Ocean.clock * 2.7) * exp(-wide * wide))
	var near := ((x - HOME.x) * (x - HOME.x) + (z - HOME.y) * (z - HOME.y)) / 5600.0
	if near < 9.0:
		sum *= 1.0 - 0.45 * exp(-near)
	if not rings.is_empty():
		var pace := -1.0
		for q in rings:
			var f := shores.look(int(q.x), x, z)
			for k in 2:
				var high := q.z * (f.y if k == 0 else f.w)
				if high < 0.02:
					continue
				if pace < 0.0:
					pace = SeaBed.pace(x, z)
				var there := ((f.x if k == 0 else f.z) - q.y) * pace * q.w
				var front := 5.0 + 1.5 * high
				var back := 26.0 + 2.4 * high
				if there < front * 4.6 and there > -back * 4.8:
					sum += high * wave_shape(there, front, back)
	# At the pier it comes no higher than to the knees: the same as sea_lid().
	if sum > 1.0:
		var off := Vector2(maxf(absf(x) - 1.6, 0.0), maxf(absf(z + 45.0) - 16.6, 0.0)).length()
		sum = 1.0 + (sum - 1.0) * lerpf(0.34, 1.0, smoothstep(1.0, 17.0, off))
	return sum
