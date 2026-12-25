class_name Pickles
extends RefCounted
## Pickles: six open jars in a ring on a tub. Nothing likes it in there. One of them comes up, somebody
## pushes it down, and another one comes up somewhere else, until they've all had enough.
##
##   work.up     [[jar, since], ...]   what sticks out right now
##   work.hits   how often something was pushed down
##   push        [jar, when, whose paw]   the last push, so that everybody sees it

const TOP := 0.48                    # the board the jars stand on: low enough for an arm to go over the first ones
const RING := 0.385
const JAR := 0.27                    # a full one with its lid
const WET := 0.185                   # where the brine stands in an open one
const QUICK := 1.9                   # pushed down before it has settled in, that's a careful one
const LANDS := 0.06                  # seconds our paw needs to get there
const BRINE := Color("bccf5e")
const ROUND := ["radish", "pea", "tomato", "potato", "pumpkin", "glowcap"]


# ------------------------------------------------------------------ the rules (host)

static func pushes(n: int) -> int:
	return 2 + 4 * n


## Something comes up again wherever there's a jar left. True when it did.
static func rise(w: Dictionary) -> bool:
	var up: Array = w.get_or_add("up", [])
	var jars := int(w.n) * Goods.EACH
	var left := pushes(int(w.n)) - int(w.get("hits", 0))
	var want := mini(left, 2 if float(w.done) > 0.45 and jars > 2 else 1)      # two later on, so that two of us have something to do
	var changed := false
	while up.size() < want:
		var free: Array = range(jars).filter(func(j: int) -> bool: return j != int(w.get("last", -1)) and not up.any(func(one: Array) -> bool: return int(one[0]) == j))
		if free.is_empty():
			break
		up.append([free[randi() % free.size()], Clock.now + 0.10])
		changed = true
	return changed


static func push(w: Dictionary, jar: int) -> bool:
	for one: Array in w.get("up", []):
		if int(one[0]) != jar:
			continue
		w.up.erase(one)
		w["last"] = jar
		w["hits"] = int(w.get("hits", 0)) + 1
		w.all = int(w.all) + 1
		if Clock.now - float(one[1]) < QUICK:
			w.good = int(w.good) + 1
		w.done = minf(1.0, float(w.hits) / pushes(int(w.n)))
		rise(w)
		return true
	return false


static func tidy(w: Dictionary) -> void:
	w["hits"] = clampi(int(w.get("hits", 0)), 0, pushes(int(w.n)))
	w["done"] = float(w.hits) / pushes(int(w.n))
	w["up"] = []                      # whoever loads the world gets a new one
	w["last"] = -1


# ------------------------------------------------------------------ shapes

static func place(i: int) -> Vector3:
	var a := PI / 2 + TAU * (i + 0.5) / 6.0
	return Vector3(cos(a) * RING, TOP, sin(a) * RING)


## A fat tub of staves with a round board on it, and salt in the middle.
static func tub(k: MeshKit) -> void:
	var wood := GoodsLooks.WOOD
	var pale := GoodsLooks.PALE
	ScoopLooks._turned(k, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.42], [0.04, 0.465], [0.14, 0.525], [0.24, 0.540], [0.34, 0.520], [0.42, 0.480], [0.42, 0.0]], wood, 40,
		func(row: int, s: int) -> Color: return wood.darkened(0.15) if s % 4 == 3 else (wood if (s / 4) % 2 else wood.lightened(0.10)).darkened(0.10 if row < 2 else 0.0))
	for one: Array in [[0.09, 0.500], [0.335, 0.526]]:
		k.hoop(Vector3(0, one[0], 0), one[1], 0.024, GoodsLooks.CORAL, Basis.IDENTITY, 40, 8)
	ScoopLooks._turned(k, Vector3.ZERO, [[TOP - 0.075, 0.0], [TOP - 0.075, 0.525], [TOP - 0.060, 0.565], [TOP - 0.035, 0.575], [TOP - 0.012, 0.562], [TOP, 0.530], [TOP, 0.0]], pale, 44)
	# Salt, and the scoop that belongs in it.
	ScoopLooks._turned(k, Vector3(0, TOP, 0), [[0.0, 0.0], [0.0, 0.088], [0.03, 0.112], [0.09, 0.122], [0.135, 0.108], [0.150, 0.112], [0.162, 0.108], [0.160, 0.094], [0.135, 0.090], [0.150, 0.05], [0.156, 0.0]], GoodsLooks.CLAY, 24,
		func(row: int, _s: int) -> Color: return Color("fbf7ee") if row >= 8 else (GoodsLooks.CREAM if row in [4, 5, 6] else GoodsLooks.CLAY))
	k.rod(Vector3(0.02, TOP + 0.150, 0.0), Vector3(0.115, TOP + 0.250, -0.045), 0.012, 0.014, 9, wood)
	k.blob(Vector3(0.008, TOP + 0.150, 0.004), Vector3(0.036, 0.018, 0.030), wood, 6, 10)


static func open_jar() -> ArrayMesh:
	return GoodsLooks._cached("pickle_open", func(k: MeshKit) -> void: open_at(k, Vector3.ZERO))


## Open, full of brine, with its foot at `at`.
static func open_at(k: MeshKit, at: Vector3) -> void:
	var glass := BRINE.lerp(Color("f2fbf4"), 0.66)
	ScoopLooks._turned(k, at, [[0.0, 0.0], [0.0, 0.085], [0.010, 0.108], [0.030, 0.118], [0.150, 0.118], [0.180, 0.112], [0.200, 0.104], [0.222, 0.104], [0.232, 0.110], [0.240, 0.106], [0.240, 0.094], [0.226, 0.090], [WET, 0.090], [WET, 0.0]], BRINE, 28,
		func(row: int, _s: int) -> Color: return BRINE.lightened(0.10) if row >= 12 else (glass if row >= 5 or row <= 1 else BRINE.darkened(0.04)))
	for a: float in [0.6, 2.5]:
		var dir := Vector3(cos(a), 0, sin(a))
		k.rod(at + dir * 0.1175 + Vector3.UP * 0.055, at + dir * 0.1175 + Vector3.UP * 0.135, 0.0055, 0.0055, 6, Color("fbfde8"))


## A jar of them with its lid on, one across and as high, like the jam's.
static func jar(k: MeshKit, c: Color, raw: String) -> void:
	var glass := BRINE.lerp(Color("f2fbf4"), 0.66)
	ScoopLooks._turned(k, Vector3.ZERO, [[-0.46, 0.0], [-0.46, 0.31], [-0.42, 0.385], [-0.35, 0.418], [0.10, 0.418], [0.19, 0.395], [0.245, 0.365], [0.29, 0.362]], BRINE, 32,
		func(row: int, _s: int) -> Color: return glass if row >= 5 or row <= 1 else BRINE)
	# They stand in it as they were pushed: every which way, against the glass.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(raw)
	var deep := c.darkened(0.14)
	if raw in ROUND or OwnRaw.fruit(raw):
		for i in 21:
			var a := i * 2.4
			var y := -0.34 + 0.025 * i
			if sin(a) > 0.80 and absf(y + 0.10) < 0.24:
				continue                 # the label goes there
			var r := rng.randf_range(0.105, 0.145)
			k.blob(Vector3(cos(a) * (0.425 - r * 0.72), y, sin(a) * (0.425 - r * 0.72)), Vector3(r, r * 0.94, r), [c, c.lightened(0.16), deep][i % 3], 7, 11)
	else:
		for i in 13:
			var a := TAU * i / 13.0 + rng.randf_range(-0.10, 0.10)
			if sin(a) > 0.86:
				continue
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a)) * rng.randf_range(-0.10, 0.10)
			var low := rng.randf_range(-0.36, -0.28)
			var high := rng.randf_range(0.02, 0.16)
			var r := rng.randf_range(0.072, 0.092)
			var col: Color = [c, c.lightened(0.14), deep][i % 3]
			var from := out * 0.366 - side + Vector3.UP * low
			var to := out * 0.360 + side + Vector3.UP * high
			k.rod(from, to, r * 0.72, r, 9, col)
			k.blob(from, Vector3.ONE * r * 0.72, col, 6, 9)
			k.blob(to, Vector3.ONE * r, col.lightened(0.10), 6, 9)
	for a: float in [0.30, 2.85]:
		var dir := Vector3(cos(a), 0, sin(a))
		k.rod(dir * 0.418 + Vector3.UP * -0.14, dir * 0.418 + Vector3.UP * 0.07, 0.016, 0.016, 7, Color("fdfeee"))
	# The lid: a slice of wood on a red ring, and a knob to push it down with.
	k.hoop(Vector3(0, 0.300, 0), 0.352, 0.028, GoodsLooks.CORAL, Basis.IDENTITY, 34, 8)
	ScoopLooks._turned(k, Vector3.ZERO, [[0.315, 0.350], [0.325, 0.400], [0.350, 0.415], [0.380, 0.400], [0.392, 0.360], [0.396, 0.0]], GoodsLooks.PALE, 34,
		func(row: int, _s: int) -> Color: return GoodsLooks.WOOD if row <= 2 else GoodsLooks.PALE)
	k.blob(Vector3(0, 0.425, 0), Vector3(0.100, 0.070, 0.100), GoodsLooks.WOOD.lightened(0.06), 8, 14)


# ------------------------------------------------------------------ on this computer

## The vegetables in their jars: down under the brine, or up and swaying. Springs, so they overshoot.
static func live(view: TradeView, p: Base.Piece, row: Dictionary, delta: float) -> void:
	var w := GoodsWork.work(p)
	if not row.has("open"):
		row["open"] = []
		row["veg"] = []
		row["lift"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		row["speed"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		row["was_up"] = [false, false, false, false, false, false]
		for i in Goods.BENCH:
			var m := view._drawn(row.root, open_jar())
			m.position = place(i)
			row.open.append(m)
			row.veg.append(view._drawn(row.root, null))
	var b := GoodsWork.bench(p)
	var raw := str(w.get("raw", ""))
	var jars := int(w.get("n", 0)) * Goods.EACH
	if row.get("veg_of", "") != raw and not raw.is_empty():
		row["veg_of"] = raw
		for m: MeshInstance3D in row.veg:
			m.mesh = Items.mesh_of(raw)
	var up := {}
	for one: Array in w.get("up", []):
		var mine: float = view.trade.hands.pushed(p.id, int(one[0]))
		if Clock.now >= float(one[1]) and (float(one[1]) > mine or Clock.now < mine + LANDS):
			up[int(one[0])] = true
	delta = minf(delta, 0.034)
	for i in Goods.BENCH:
		row.open[i].visible = String(b[i]).is_empty()
		var m: MeshInstance3D = row.veg[i]
		m.visible = i < jars and String(b[i]).is_empty() and m.mesh != null
		if not m.visible:
			row.lift[i] = 0.0
			row.speed[i] = 0.0
			row.was_up[i] = false
			continue
		var out := up.has(i)
		var mouth := place(i) + Vector3(0, 0.24, 0)
		if out != row.was_up[i]:
			row.was_up[i] = out
			if out:
				Sfx.play_at("goods_boing", p.node.to_global(mouth), -7.0, 0.90 + 0.07 * i, 14.0)
			else:
				Sfx.play_at("goods_squish", p.node.to_global(mouth), -3.0, 0.92 + 0.05 * i, 16.0)
				view.drops(p.node.to_global(mouth), BRINE.lightened(0.10), 8, 0.55)
		var pull := 260.0 if out else 1500.0
		for step in 2:
			row.speed[i] += (((1.0 if out else 0.0) - row.lift[i]) * pull - row.speed[i] * (9.0 if out else 62.0)) * delta * 0.5
			row.lift[i] += row.speed[i] * delta * 0.5
		var lift: float = row.lift[i]
		_stand(m, place(i), lift, i, float(row.speed[i]))


## One vegetable: its long side up, as wide as the mouth lets through.
static func _stand(m: MeshInstance3D, at: Vector3, lift: float, i: int, speed: float) -> void:
	var box := m.mesh.get_aabb()
	var s := box.size
	var turn := Basis.IDENTITY
	if s.x > s.y * 1.25 and s.x >= s.z:
		turn = Basis(Vector3.BACK, PI / 2)
	elif s.z > s.y * 1.25:
		turn = Basis(Vector3.RIGHT, PI / 2)
	var tall := maxf(s.x, maxf(s.y, s.z)) if turn != Basis.IDENTITY else s.y
	var wide := minf(maxf(s.x, s.y), maxf(s.x, s.z)) if turn != Basis.IDENTITY else maxf(s.x, s.z)
	var fit := minf(0.172 / maxf(wide, 0.01), 0.225 / maxf(tall, 0.01))
	var stretch := clampf(1.0 + speed * 0.035, 0.75, 1.30)
	var sway := Basis(Vector3.BACK, 0.16 * lift * sin(Clock.now * 7.0 + i * 1.9)) * Basis(Vector3.RIGHT, 0.10 * lift * cos(Clock.now * 5.6 + i))
	var foot := at + Vector3(0, WET - tall * fit + 0.022 + (tall * fit - 0.004) * lift, 0)
	var b := sway * Basis.from_scale(Vector3(1.0 / sqrt(stretch), stretch, 1.0 / sqrt(stretch))) * Basis(Vector3.UP, i * 1.3) * turn.scaled(Vector3.ONE * fit)
	m.basis = b
	m.position = foot + sway * Vector3(0, tall * fit * 0.5 * stretch, 0) - b * box.get_center()


## The jar somebody looks at, -1 for none of them.
static func aim(who: Player, p: Base.Piece) -> int:
	var back := p.node.global_transform.affine_inverse()
	var eye := back * who.eye()
	var dir := back.basis * (who.look_basis() * Vector3.FORWARD)
	var best := -1
	var near := 0.17
	for i in Goods.BENCH:
		for y: float in [0.16, 0.30]:              # the jar, and what sticks out of it
			var to := place(i) + Vector3(0, y, 0) - eye
			var along := to.dot(dir)
			var off := (to - dir * along).length()
			if along > 0.0 and off < near:
				near = off
				best = i
	return best
