class_name ReefGarden
## The sea floor round a home. Some of it you put there: pots, hedges, paths. The rest
## comes by itself: a home that has stood for a few days gets anemones on its frames and
## soft corals and grass in the sand around it.

const DAYS := 5.0                  # until a room is fully settled
const MANY := 420                  # of each kind, near the camera
const PINK := Color("ef8f9c")
const LILAC := Color("b99ae0")
const PEACH := Color("f7b27c")
const LEAF := Color("5fae7c")
const LEAF_LIGHT := Color("93cf86")
const SHELL := Color("fbe6cf")
const GOLD := Color("f2d272")

static var _sway: ShaderMaterial


static func sway() -> ShaderMaterial:
	if _sway == null:
		_sway = ShaderMaterial.new()
		_sway.shader = preload("res://shaders/reef_growth.gdshader")
	return _sway


## How settled a room is, 0 to 1. Rooms from before this was counted have had their time.
static func age(p: Base.Piece) -> float:
	var since: Variant = p.data.get("since")
	return 1.0 if not since is float else clampf((Clock.now - float(since)) / (Clock.DAY * DAYS), 0.0, 1.0)


# ------------------------------------------------------------------ what grows by itself

static func sprout(kind: int) -> ArrayMesh:
	return ReefLooks._once("sprout%d" % kind, _sprout.bind(kind))


static func _sprout(s: Soft, kind: int) -> void:
	match kind:
		0:      # an anemone: a fat foot and a crown of arms
			s.ball(Vector3(0, 0.07, 0), Vector3(0.13, 0.11, 0.13), Color.WHITE, Basis.IDENTITY, 7)
			for i in 11:
				var a := i * 2.399
				var r := 0.035 + 0.011 * i
				var foot := Vector3(cos(a) * r * 0.8, 0.13, sin(a) * r * 0.8)
				var tip := foot + Vector3(cos(a) * (0.05 + r * 0.7), 0.2 - r * 0.7, sin(a) * (0.05 + r * 0.7))
				s.limb(foot, tip, 0.026, 0.018, Color(1.0, 0.93, 0.86), false, 6)
				s.ball(tip, Vector3.ONE * 0.029, Color(1.0, 0.98, 0.92), Basis.IDENTITY, 5)
		1:      # soft tubes of coral in a bunch
			for i in 7:
				var a := i * 2.399
				var foot := Vector3(cos(a), 0, sin(a)) * 0.055 * sqrt(float(i))
				var tip := foot * 1.9 + Vector3.UP * (0.42 - 0.032 * i + 0.06 * (i % 2))
				s.limb(foot, tip, 0.052, 0.068, Color.WHITE, false, 8)
				s.ball(tip, Vector3(0.08, 0.05, 0.08), Color(1.0, 0.95, 0.84), Basis.IDENTITY, 6)
		2:      # a tuft of sea grass
			for i in 9:
				var a := i * 2.399
				var foot := Vector3(cos(a), 0, sin(a)) * 0.035 * sqrt(float(i))
				var tip := foot * 3.4 + Vector3.UP * (0.62 - 0.035 * i)
				s.drop(foot, tip, 0.05, 0.016, Color(0.85, 1.0, 0.85) if i % 2 else Color.WHITE, true, Vector3(cos(a), 0, sin(a)))
		3:      # a sea fan
			for i in 7:
				var a := (i - 3) * 0.34
				var tip := Vector3(sin(a) * 0.4, 0.13 + cos(a) * 0.38, 0.03 * (i % 2))
				s.limb(Vector3(0, 0.05, 0), tip, 0.026, 0.016, Color.WHITE, false, 6)
				s.ball(tip, Vector3.ONE * 0.036, Color(1.0, 0.96, 0.88), Basis.IDENTITY, 5)
			s.ball(Vector3(0, 0.03, 0), Vector3(0.09, 0.06, 0.08), Color(0.92, 0.86, 0.8), Basis.IDENTITY, 6)


static func paint(kind: int, n: int) -> Color:
	return [[PINK, PEACH, LILAC, GOLD], [LILAC, PEACH, PINK, Color("7fc7c4")], [LEAF, LEAF_LIGHT, Color("6fbf9a"), LEAF], [PEACH, PINK, Color("e8806a"), LILAC]][kind][n % 4]


## [kind, where, size, colour] of everything a room has gathered so far.
static func grown(base: Base, p: Base.Piece) -> Array:
	var how := age(p)
	if how <= 0.02:
		return []
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = p.id * 131 + 7
	var middle := p.at()
	var dome := p.kind == ReefHome.DOME
	for d in 4:
		if not dome and ReefRooms.join(base, p.cell, d) != ReefRooms.Join.WALL:
			continue
		var way := Vector3(Pieces.DIRS[d])
		var side := Vector3(Pieces.DIRS[(d + 1) % 4])
		# On the frame, along the foot of the glass.
		for i in (3 if dome else 1):
			var at := middle + side * rng.randf_range(-1.0, 1.0) * (3.0 if dome else 0.55) + way * (4.62 if dome else 1.64) + Vector3.UP * 0.02
			var turn := Basis(side, rng.randf_range(0.25, 0.8))
			if rng.randf() < 0.62 and base.world.terrain.height(at.x, at.z) < at.y - 0.1:          # not in the sand it's set into
				out.append([0, Transform3D(turn, at), rng.randf_range(0.75, 1.25), paint(0, rng.randi())])
		# And in the sand in front of it.
		# In little groups, a big one and what came up beside it.
		var group := Vector3.ZERO
		for i in (12 if dome else 6):
			if i % 3 == 0:
				group = middle + way * (rng.randf_range(2.4, 6.2) + (3.0 if dome else 0.0)) + side * rng.randf_range(-2.4, 2.4) * (2.0 if dome else 1.0)
			var at := group + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)) * minf(1.0, i % 3)
			var kind := [1, 2, 2, 3, 1, 0][rng.randi() % 6] as int
			var size := rng.randf_range(1.5, 2.7) if i % 3 == 0 else rng.randf_range(0.8, 1.6)
			var tone := paint(kind, rng.randi())
			var turned := rng.randf() * TAU
			var patience := rng.randf() * 0.6
			at.y = base.world.terrain.height(at.x, at.z)
			if how < patience or at.y > -1.2 or middle.y - at.y > 7.0 or base.world.terrain.is_cut(at.x, at.z) \
					or base.reef.sea.hides(at, 0.35 * size, 0.7 * size) or NightPlaces.close(at, 0.3 * size):
				continue
			out.append([kind, Transform3D(Basis(Vector3.UP, turned), at - Vector3.UP * 0.03), size, tone])
	for row: Array in out:
		row[2] *= 0.35 + 0.65 * how
	return out


# ------------------------------------------------------------------ what you put there

static func piece(kind: String) -> ArrayMesh:
	return ReefLooks._once("yard" + kind, _piece.bind(kind))


static func _piece(s: Soft, kind: String) -> void:
	match kind:
		ReefHome.CORAL_POT:
			for row: Array in [[0.1, 0.24, 0.12], [0.24, 0.31, 0.13], [0.38, 0.27, 0.09]]:
				s.ball(Vector3(0, row[0], 0), Vector3(row[1], row[2], row[1]), Color("d98f6c"), Basis.IDENTITY, 10)
			s.ring(Vector3(0, 0.45, 0), Vector2(0.24, 0.24), 0.045, Color("eaa983"))
			s.ball(Vector3(0, 0.42, 0), Vector3(0.21, 0.06, 0.21), ReefLooks.ROCK, Basis.IDENTITY, 7)
			for i in 5:
				s.ball(Vector3(cos(i * 1.26) * 0.3, 0.24, sin(i * 1.26) * 0.3), Vector3(0.05, 0.05, 0.035), SHELL, Basis(Vector3.UP, -i * 1.26 + PI * 0.5), 6)
			var tones := [PINK, PEACH, LILAC, GOLD, PINK.lightened(0.15), PEACH, LILAC.lightened(0.1)]
			for i in 7:
				var a := i * 2.399
				var foot := Vector3(0, 0.44, 0) + Vector3(cos(a), 0, sin(a)) * 0.055 * sqrt(float(i))
				var tip := foot + Vector3(cos(a) * 0.03 * i, 0.42 - 0.032 * i, sin(a) * 0.03 * i)
				s.limb(foot, tip, 0.048, 0.062, tones[i], false, 8)
				s.ball(tip, Vector3(0.076, 0.05, 0.076), tones[i].lightened(0.25), Basis.IDENTITY, 6)
		ReefHome.HEDGE:
			for i in 5:
				s.ball(Vector3(-1.0 + i * 0.5, 0.06, 0.04 * (i % 2)), Vector3(0.3, 0.13, 0.25), ReefLooks.ROCK.darkened(0.05 * (i % 2)), Basis.IDENTITY, 7)
			for i in 26:
				var x := -1.12 + i * 2.24 / 25.0
				var z := 0.15 * sin(i * 2.4)
				var tall := 0.92 + 0.26 * sin(i * 1.7) * cos(i * 0.6)
				s.drop(Vector3(x, 0.08, z), Vector3(x + 0.09 * sin(i * 1.3), tall, z * 1.7), 0.105, 0.03, [LEAF, LEAF_LIGHT, LEAF.darkened(0.12), Color("7cc09b")][i % 4], true, Vector3(sin(i * 1.1), 0, 1))
				if i % 5 == 2:
					s.ball(Vector3(x + 0.07 * sin(i * 1.3), tall * 0.72, z * 1.4 + 0.05), Vector3.ONE * 0.055, GOLD, Basis.IDENTITY, 6)
		ReefHome.PATH:
			for i in 6:
				var at := Vector3(0.27 * (1.0 if i % 2 else -1.0) + 0.06 * sin(i * 2.0), 0.03, -1.0 + i * 0.4)
				var turn := Basis(Vector3.UP, i * 1.7)
				var tone := [SHELL, Color("f6cdb8"), Color("e9d9ee")][i % 3] as Color
				s.ball(at, Vector3(0.33, 0.055, 0.27), tone, turn, 9)
				for j in 5:
					s.ball(at + turn * Vector3((j - 2) * 0.105, 0.035, 0.0), Vector3(0.028, 0.026, 0.2 - 0.03 * absi(j - 2)), tone.darkened(0.09), turn, 5)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var still := p.kind == ReefHome.PATH
	var made := base._mesh(root, piece(p.kind), ReefLooks.solid() if still else sway())
	if still:
		made.set_meta("reef_shell", true)
		base._block(body, Vector3(0, 0.02, 0), Vector3(1.3, 0.05, 2.3))
		return
	made.extra_cull_margin = 0.4
	if p.kind == ReefHome.HEDGE:
		base._block(body, Vector3(0, 0.45, 0), Vector3(2.2, 0.9, 0.36))
	else:
		base._block(body, Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.5))
