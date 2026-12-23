class_name DeckSkin
extends RefCounted
## What floors, rails, posts, walls and roofs look like up close and from the sea: boards of
## different lengths and tones, a rounded border where a deck ends, shingles, moss at the
## waterline. Shapes to stand on and bump into stay exactly what they were.

enum Face { WOOD, BOARDS, SHINGLES, POST, CLADDING }

const OAK := Homely.OAK
const HONEY := Homely.HONEY
const BARK := Color("7a5638")
const TILE := Color("cf5b4b")
const EAVE := Color("a84338")
const ROPE := DeckModels.ROPE
const PLANK := 0.75                # half as wide as a walkway
const LOW := -0.93                 # how far a landing lies under the deck
const OVER := ["floor", "hatch", "roof"]

static var _material: ShaderMaterial
static var _cache := {}
static var _wet := -1.0


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/deck_skin.gdshader")
	return _material


## Rain darkens and shines everything out in the open, all through this one number.
static func weather() -> void:
	var amount := snappedf(clampf(Weather.intensity(Clock.now) * 1.5, 0.0, 1.0), 0.02) if Net.active and not Seasons.snowing(Clock.now) else 0.0
	if amount != _wet:
		_wet = amount
		material().set_shader_parameter("wet", amount)
		DeckBatches.material().set_shader_parameter("wet", amount)


static func _made(id: String, fill: Callable) -> ArrayMesh:
	if not _cache.has(id):
		var k := MeshKit.new()
		k.parts = true
		fill.call(k)
		_cache[id] = k.commit()
	return _cache[id]


static func _face(k: MeshKit, what: Face) -> void:
	k.parts = true
	k.away = Vector3.ZERO
	k.part = float(what)


static func put(base: Base, root: Node3D, mesh: Mesh) -> MeshInstance3D:
	return base._mesh(root, mesh, material())


# ------------------------------------------------------------------ what is round a floor

static func _deckish(base: Base, cell: Vector3i) -> bool:
	return Pieces.role(base.kind_in(Base.key(cell, 0))) in ["floor", "hatch"] or base.is_room(cell) \
		or base.kind_in(Base.key(cell, 1)) in ["landing", "boat_dock", "houseboat_dock", "coconut_dock"]


## Sides where the deck ends, then corners where only the cell across the corner is missing.
static func open_sides(base: Base, cell: Vector3i) -> int:
	var mask := 0
	for i in 4:
		if not _deckish(base, cell + Pieces.DIRS[i]):
			mask |= 1 << i
	for i in 4:
		var next := (i + 1) % 4
		if mask & (1 << i | 1 << next) == 0 and not _deckish(base, cell + Pieces.DIRS[i] + Pieces.DIRS[next]):
			mask |= 16 << i
	return mask


static func _ways_in(base: Base, cell: Vector3i) -> int:
	var mask := 0
	for i in 4:
		var edge := base.kind_in(Base.edge_key(cell, i))
		if edge in ["door", "gate", "arch"] or Pieces.role(base.kind_in(Base.key(cell + Pieces.DIRS[i], 1))) == "stairs" \
				or base.kind_in(Base.key(cell + Pieces.DIRS[i], 1)) == "landing":
			mask |= 1 << i
	return mask


static func covered(base: Base, cell: Vector3i) -> bool:
	for l in range(1, 5):
		if Pieces.role(base.kind_in(Vector4i(cell.x, cell.y + l, cell.z, 0))) in OVER or Pieces.role(base.kind_in(Vector4i(cell.x, cell.y + l, cell.z, 1))) == "roof":
			return true
	return base.is_room(cell)


static func over_water(base: Base, cell: Vector3i) -> bool:
	var at := Pieces.center(cell)
	return cell.y <= 0 and base.world.terrain.height(at.x, at.z) < -0.1


static func surround(base: Base, cell: Vector3i) -> Vector4:
	return Vector4(open_sides(base, cell), _ways_in(base, cell), int(covered(base, cell)) + 2 * int(over_water(base, cell)), 0.0)


## A roof went up or came down: what lies further down in that column is dry or wet now.
static func shade_below(base: Base, cell: Vector3i) -> void:
	for l in range(1, 5):
		var p := base.piece_in(Base.key(cell - Vector3i(0, l, 0), 0))
		if p != null and p.parts.has("skins"):
			_tell(p, surround(base, p.cell))


static func _tell(p: Base.Piece, around: Vector4) -> void:
	for mi: MeshInstance3D in p.parts.skins:
		mi.set_instance_shader_parameter("deck_rim", around)


# ------------------------------------------------------------------ floors

static func floor_piece(base: Base, p: Base.Piece, root: Node3D) -> void:
	var around := surround(base, p.cell)
	var sides := int(around.x) & 15
	p.parts["skins"] = [put(base, root, floor_mesh(sides))]
	_tell(p, around)


## Half-round front edges on every open side, like the nosing of a stair.
static func _nosing(k: MeshKit, sides: int, half := 1.5, y := 0.0, deep := 0.15) -> void:
	for d in 4:
		if not sides >> d & 1:
			continue
		var turn := Pieces.dir_basis(d)
		var left := half + (0.045 if sides >> ((d + 3) % 4) & 1 else 0.0)
		var right := half + (0.045 if sides >> ((d + 1) % 4) & 1 else 0.0)
		var line := [Vector2(half, y), Vector2(half + 0.035, y - 0.015), Vector2(half + 0.05, y - 0.055), Vector2(half + 0.045, y - deep + 0.03), Vector2(half + 0.015, y - deep)]
		for i in 4:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			# dir_basis turns -Z outward, so right and left swap with x.
			k.quad_out(turn * Vector3(-left, a.y, -a.x), turn * Vector3(right, a.y, -a.x), turn * Vector3(right, b.y, -b.x), turn * Vector3(-left, b.y, -b.x),
				HONEY.darkened(0.06 + 0.1 * i), turn * Vector3(0, y - deep * 0.5, 0))
		k.quad_out(turn * Vector3(-left, y - deep, -half - 0.015), turn * Vector3(right, y - deep, -half - 0.015), turn * Vector3(right, y - deep, -half + 0.12), turn * Vector3(-left, y - deep, -half + 0.12), OAK.darkened(0.3), turn * Vector3(0, y, -half))


static func floor_mesh(sides: int) -> ArrayMesh:
	return _made("floor%d" % sides, func(k: MeshKit) -> void:
		_face(k, Face.BOARDS)
		k.quad_out(Vector3(-1.5, 0, -1.5), Vector3(1.5, 0, -1.5), Vector3(1.5, 0, 1.5), Vector3(-1.5, 0, 1.5), HONEY, Vector3.DOWN)
		_face(k, Face.WOOD)
		k.quad_out(Vector3(-1.5, -0.12, -1.5), Vector3(1.5, -0.12, -1.5), Vector3(1.5, -0.12, 1.5), Vector3(-1.5, -0.12, 1.5), OAK.lightened(0.05), Vector3.UP)
		_nosing(k, sides)
		for x: float in [-1.3, 1.3]:
			k.box(Vector3(x, -0.2, 0), Vector3(0.16, 0.18, 3.0), BARK))


static func hatch_piece(base: Base, p: Base.Piece, root: Node3D) -> void:
	var around := surround(base, p.cell)
	# The hole and its ladder turn with the hatch, the border stays with the deck.
	var top := put(base, root, _made("hatch", _hatch))
	top.basis = Pieces.dir_basis(p.dir)
	var edge := put(base, root, _made("nosing%d" % (int(around.x) & 15), func(k: MeshKit) -> void:
		_face(k, Face.WOOD)
		_nosing(k, int(around.x) & 15)
		k.tri(Vector3.ZERO, Vector3(0.001, 0, 0), Vector3(0, -0.001, 0), OAK)))
	p.parts["skins"] = [top, edge]
	_tell(p, around)


static func _hatch(k: MeshKit) -> void:
	var h := Pieces.HOLE
	var rim := 1.5 - h
	_face(k, Face.BOARDS)
	for s: float in [-1.0, 1.0]:
		var x := s * (h + rim * 0.5)
		k.quad_out(Vector3(x - rim * 0.5, 0, -1.5), Vector3(x + rim * 0.5, 0, -1.5), Vector3(x + rim * 0.5, 0, 1.5), Vector3(x - rim * 0.5, 0, 1.5), HONEY, Vector3(x, -1, 0))
		k.quad_out(Vector3(-h, 0, x - rim * 0.5), Vector3(h, 0, x - rim * 0.5), Vector3(h, 0, x + rim * 0.5), Vector3(-h, 0, x + rim * 0.5), HONEY, Vector3(0, -1, x))
	_face(k, Face.WOOD)
	for s: float in [-1.0, 1.0]:
		var x := s * (h + rim * 0.5)
		k.quad_out(Vector3(x - rim * 0.5, -0.16, -1.5), Vector3(x + rim * 0.5, -0.16, -1.5), Vector3(x + rim * 0.5, -0.16, 1.5), Vector3(x - rim * 0.5, -0.16, 1.5), OAK, Vector3(x, 1, 0))
		k.quad_out(Vector3(-h, -0.16, x - rim * 0.5), Vector3(h, -0.16, x - rim * 0.5), Vector3(h, -0.16, x + rim * 0.5), Vector3(-h, -0.16, x + rim * 0.5), OAK, Vector3(0, 1, x))
		# A thick round frame about the hole.
		k.rod(Vector3(s * (h + 0.04), 0.01, -h - 0.04), Vector3(s * (h + 0.04), 0.01, h + 0.04), 0.075, 0.075, 8, OAK.lightened(0.08), false)
		k.rod(Vector3(-h - 0.04, 0.01, s * (h + 0.04)), Vector3(h + 0.04, 0.01, s * (h + 0.04)), 0.075, 0.075, 8, OAK.lightened(0.08), false)
		k.quad_out(Vector3(s * h, -0.16, -h), Vector3(s * h, -0.16, h), Vector3(s * h, 0.0, h), Vector3(s * h, 0.0, -h), OAK.darkened(0.2), Vector3(s * 2.0, 0, 0))
		k.quad_out(Vector3(-h, -0.16, s * h), Vector3(h, -0.16, s * h), Vector3(h, 0.0, s * h), Vector3(-h, 0.0, s * h), OAK.darkened(0.2), Vector3(0, 0, s * 2.0))
		for t: float in [-1.0, 1.0]:
			k.blob(Vector3(s * (h + 0.04), 0.02, t * (h + 0.04)), Vector3.ONE * 0.09, OAK.lightened(0.14), 4, 8)
	for x: float in [-0.26, 0.26]:
		k.rod(Vector3(x, 0.0, -h + 0.08), Vector3(x, -2.6, -h + 0.08), 0.045, 0.045, 7, Color("e8e0cc"))
	for i in 6:
		k.rod(Vector3(-0.26, -0.25 - i * 0.42, -h + 0.08), Vector3(0.26, -0.25 - i * 0.42, -h + 0.08), 0.035, 0.035, 6, Color("e8e0cc"), false)


static func leg() -> ArrayMesh:
	return _made("leg", func(k: MeshKit) -> void:
		_face(k, Face.POST)
		k.rod(Vector3.ZERO, Vector3(0, -1, 0), 0.135, 0.15, 9, BARK.lightened(0.06), false))


## Legs from these spots down to the ground, unless it's too far.
static func legs(base: Base, p: Base.Piece, root: Node3D, spots: Array, longest: float) -> void:
	var at := Pieces.center(p.cell)
	for spot: Vector3 in spots:
		var foot := at + spot
		var tall := foot.y - base.world.ground_at(foot + Vector3.DOWN * 0.3) + 0.4
		if tall > 0.35 and tall <= longest + 0.5:
			var one := put(base, root, leg())
			one.position = spot + Vector3.DOWN * 0.1
			one.scale = Vector3(1, tall, 1)
			one.set_instance_shader_parameter("deck_rim", Vector4(-1, 0, 2.0 if foot.y - tall < -0.1 else 0.0, 0))


# ------------------------------------------------------------------ rails and walls

static func _post(k: MeshKit, at: Vector3, tall: float, r: float, col: Color) -> void:
	k.rod(at, at + Vector3.UP * (tall - r * 0.6), r, r * 0.88, 8, col, false)
	k.blob(at + Vector3.UP * (tall - r * 0.5), Vector3(r * 1.18, r * 0.75, r * 1.18), col.lightened(0.12), 4, 8)


## A long board with round edges.
static func _bar(k: MeshKit, from: Vector3, to: Vector3, wide: float, thick: float, col: Color) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP).normalized() * wide * 0.5
	var up := side.cross(along).normalized() * thick * 0.5
	var ring := [side + up * 0.35, side * 0.78 + up, -side * 0.78 + up, -side + up * 0.35, -side - up * 0.35, -side * 0.78 - up, side * 0.78 - up, side - up * 0.35]
	var mid := (from + to) * 0.5
	for i in 8:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 8]
		k.quad_out(from + a, from + b, to + b, to + a, col.lightened(0.08) if i == 1 else col, mid)
		k.tri_out(from, from + a, from + b, col.darkened(0.1), mid)
		k.tri_out(to, to + a, to + b, col.darkened(0.1), mid)


## Posts stand where two rails or walls meet, so each of the up to four that share a corner is a
## touch thinner than the others: no two faces in one plane, nothing to flicker.
static func _snug(x: float, turned: bool) -> float:
	return 1.0 - (0.03 if x > 1.0 else 0.0) - (0.055 if turned else 0.0)


static func rail(turned := false) -> ArrayMesh:
	return _made("rail%d" % int(turned), func(k: MeshKit) -> void:
		_face(k, Face.WOOD)
		for x: float in [-1.5, 0.0, 1.5]:
			var snug := _snug(x, turned)
			_post(k, Vector3(x, -0.04, 0), 0.94 + 0.08 * snug, 0.078 * snug, OAK)
		_bar(k, Vector3(-1.5, 0.985, 0), Vector3(1.5, 0.985, 0), 0.2, 0.09, HONEY.lightened(0.08))
		_bar(k, Vector3(-1.5, 0.55, 0), Vector3(1.5, 0.55, 0), 0.085, 0.085, HONEY.darkened(0.06))
		_bar(k, Vector3(-1.5, 0.24, 0), Vector3(1.5, 0.24, 0), 0.075, 0.075, HONEY.darkened(0.1)))


## The old walls with round posts and boards that aren't all alike. Same size, same openings.
static func wall(kind: String, turned := false) -> ArrayMesh:
	return _made("%s%d" % [kind, int(turned)], _wall.bind(kind, turned))


static func _wall(k: MeshKit, kind: String, turned: bool) -> void:
	const PALE := Pieces.PALE
	const DARK := Pieces.DARK
	_face(k, Face.WOOD)
	for x: float in [-1.5, 1.5]:
		var r := 0.112 * _snug(x, turned)
		k.rod(Vector3(x, -0.01, 0), Vector3(x, 2.45 + r * 0.35, 0), r, r, 10, DARK.lightened(0.05))
	_face(k, Face.CLADDING)
	match kind:
		"wall":
			k.box(Vector3(0, 1.25, 0), Vector3(2.8, 2.5, 0.12), PALE)
		"window":
			k.box(Vector3(0, 0.45, 0), Vector3(2.8, 0.9, 0.12), PALE)
			k.box(Vector3(0, 2.3, 0), Vector3(2.8, 0.4, 0.12), PALE)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * 1.1, 1.5, 0), Vector3(0.6, 1.2, 0.12), PALE)
			_face(k, Face.WOOD)
			_bar(k, Vector3(-0.94, 0.93, 0), Vector3(0.94, 0.93, 0), 0.32, 0.09, OAK)
			_bar(k, Vector3(-0.9, 2.12, 0), Vector3(0.9, 2.12, 0), 0.2, 0.09, OAK)
			for x: float in [-0.82, 0.82]:
				k.rod(Vector3(x, 0.93, 0), Vector3(x, 2.12, 0), 0.062, 0.062, 8, OAK, false)
			k.rod(Vector3(0, 0.93, 0), Vector3(0, 2.1, 0), 0.036, 0.036, 7, OAK.lightened(0.05), false)
			k.rod(Vector3(-0.8, 1.5, 0), Vector3(0.8, 1.5, 0), 0.036, 0.036, 7, OAK.lightened(0.05), false)
		"door":
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * 1.02, 1.1, 0), Vector3(0.76, 2.2, 0.12), PALE)
			k.box(Vector3(0, 2.35, 0), Vector3(2.8, 0.3, 0.12), PALE)
			_face(k, Face.WOOD)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(s * 0.67, 0, 0), Vector3(s * 0.67, 2.2, 0), 0.082, 0.082, 9, OAK, false)
			_bar(k, Vector3(-0.76, 2.24, 0), Vector3(0.76, 2.24, 0), 0.24, 0.12, OAK)


## Stairs with rounded treads that aren't all one tone, as steep and as wide as ever.
static func stairs(long: bool) -> ArrayMesh:
	return _made("stairs%d" % int(long), _stairs.bind(-5 if long else 0))


static func _stairs(k: MeshKit, first: int) -> void:
	_face(k, Face.WOOD)
	for i in range(first, 10):
		var t := (i + 0.5) / 10.0
		var at := Vector3(0, t * Pieces.LEVEL, Pieces.STAIR_RUN * (1.0 - t) - 1.5)
		_bar(k, at - Vector3(1.18, 0, 0), at + Vector3(1.18, 0, 0), 0.31, 0.1, [HONEY, HONEY.lightened(0.09), OAK.lightened(0.2), HONEY.darkened(0.06)][posmod(i * 3, 4)])
	var a := Vector3(0, first / 10.0 * Pieces.LEVEL - 0.1, Pieces.STAIR_RUN * (1.0 - first / 10.0) - 1.5)
	var b := Vector3(0, Pieces.LEVEL - 0.1, -1.5)
	for x: float in [-1.15, 1.15]:
		k.rod(a + Vector3(x, 0, 0), b + Vector3(x, 0, 0), 0.1, 0.1, 8, OAK)


# ------------------------------------------------------------------ roofs

## Walls are a little thick, so where a roof comes down their tops used to stick out of it. The
## tiles are drawn this much higher than what you bump into.
const LIFT := 0.045


## Shingles over the same slopes, with round eaves and caps along the ridges.
static func roof(mask: int) -> ArrayMesh:
	return _made("roof%d" % mask, func(k: MeshKit) -> void:
		var top := Vector3(0, Pieces.ROOF_RISE + LIFT, 0)
		var ring := Pieces.roof_ring(mask)
		for i in 8:
			ring[i].y += LIFT
		for i in 8:
			var a := ring[i]
			var b := ring[(i + 1) % 8]
			_face(k, Face.SHINGLES)
			k.tri_out(top, a, b, TILE, Vector3(0, -2, 0))
			_face(k, Face.WOOD)
			k.tri_out(top - Vector3(0, 0.1, 0), a - Vector3(0, 0.1, 0), b - Vector3(0, 0.1, 0), OAK.lightened(0.12), Vector3(0, 6, 0))
			if a.y < 0.0 and b.y < 0.0:
				# The eave: a round roll of tile with a board under it.
				var out := ((a + b) * 0.5 * Vector3(1, 0, 1)).normalized() * 0.01
				k.rod(a + Vector3.DOWN * 0.035 + out, b + Vector3.DOWN * 0.035 + out, 0.078, 0.078, 7, EAVE, false)
				if ring[(i + 2) % 8].y < 0.0:
					k.blob(b + Vector3.DOWN * 0.035 + out, Vector3.ONE * 0.079, EAVE, 4, 7)
			elif a.y < 0.0 or b.y < 0.0:
				k.fin(a, b, b - Vector3(0, 0.1, 0), EAVE)
				k.fin(a, b - Vector3(0, 0.1, 0), a - Vector3(0, 0.1, 0), EAVE)
			# Corner i is on a diagonal when it's odd: a hip where both slopes run down.
			if i % 2 == 1 and a.y < 0.0:
				var d := (i - 1) / 2
				if not mask >> d & 1 and not mask >> ((d + 1) % 4) & 1:
					k.rod(top + Vector3.UP * 0.0, a, 0.072, 0.082, 7, EAVE.lightened(0.05), false)
					k.blob(a + Vector3.DOWN * 0.01, Vector3.ONE * 0.105, EAVE.lightened(0.05), 4, 8)
		if mask & 15 == 0:
			k.blob(top + Vector3.UP * 0.03, Vector3(0.14, 0.12, 0.14), EAVE.lightened(0.1), 5, 9)
			k.blob(top + Vector3.UP * 0.17, Vector3.ONE * 0.07, Homely.BRASS, 4, 8))


# ------------------------------------------------------------------ walkways

## Which way a walkway runs. Bits 0-3: planks reach that side. Bits 4-7: and there's another
## walkway there, so the ropes run on.
static func walk_mask(base: Base, cell: Vector3i) -> int:
	var joined := 0
	var ropes := 0
	for d in 4:
		var next := cell + Pieces.DIRS[d]
		var between := base.kind_in(Base.edge_key(cell, d))
		if between == "fence" or Pieces.role(between) in ["wall", "window", "rail"]:
			continue                   # it runs along a house or a rail, not into it
		if _deckish(base, next) or Pieces.role(base.kind_in(Base.key(next, 1))) == "stairs" or Pieces.role(base.kind_in(Base.key(next - Vector3i(0, 1, 0), 1))) == "stairs":
			joined |= 1 << d
			if base.kind_in(Base.key(next, 0)) == "walkway":
				ropes |= 16 << d
	if joined == 0:
		joined = 1 | 4
	for d in 4:
		if joined == 1 << d:                # the end of a pier runs all the way out and stays open
			joined |= 1 << ((d + 2) % 4)
			break
	return joined | ropes


static func walkway_piece(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var mask := walk_mask(base, p.cell)
	p.parts["walk"] = mask
	var around := surround(base, p.cell)
	around.x = -1.0                          # its own border
	p.parts["skins"] = [put(base, root, walkway_mesh(mask))]
	_tell(p, around)
	base._block(body, Vector3(0, -0.08, 0), Vector3(PLANK * 2, 0.16, PLANK * 2))
	for d in 4:
		var turn := Pieces.dir_basis(d)
		if mask >> d & 1:
			base._block(body, turn * Vector3(0, -0.08, -(1.5 + PLANK) * 0.5), Vector3(PLANK * 2, 0.16, 1.5 - PLANK), turn)
			for x: float in [-PLANK + 0.03, PLANK - 0.03]:
				base._block(body, turn * Vector3(x, 0.42, -(1.5 + PLANK) * 0.5), Vector3(0.07, 0.84, 1.5 - PLANK), turn)
		else:
			base._block(body, turn * Vector3(0, 0.42, -PLANK + 0.03), Vector3(PLANK * 2, 0.84, 0.07), turn)


static func walkway_mesh(mask: int) -> ArrayMesh:
	return _made("walk%d" % mask, walkway_into.bind(mask, mask >> 4))


## Is this spot in a walkway's cell but beside its planks?
static func beside_planks(p: Base.Piece, at: Vector3) -> bool:
	var off := at - Pieces.center(p.cell)
	if absf(off.x) <= PLANK and absf(off.z) <= PLANK:
		return false
	var mask: int = p.parts.get("walk", 15)
	if absf(off.z) <= PLANK:
		return not mask >> (0 if off.x > 0.0 else 2) & 1
	if absf(off.x) <= PLANK:
		return not mask >> (1 if off.z > 0.0 else 3) & 1
	return true


static func walkway_into(k: MeshKit, mask: int, ropes: int) -> void:
	# Short boards lie across the way you walk, each its own piece with a soft edge.
	var straight := mask & 15 == 5 or mask & 15 == 10
	var tones := [HONEY, HONEY.lightened(0.1), OAK.lightened(0.2), HONEY.darkened(0.08), HONEY.lightened(0.04)]
	_face(k, Face.WOOD)
	if straight:
		var turn := Pieces.dir_basis(0) if mask & 1 else Basis.IDENTITY
		for i in 9:
			_slat(k, turn * Vector3(0, 0, -1.5 + (i + 0.5) / 3.0), turn, tones[(i * 3 + mask) % 5], 0.02 * ((i * 7) % 3 - 1))
	else:
		for i in 5:
			_slat(k, Vector3(0, 0, -PLANK + (i + 0.5) * 0.3), Basis.IDENTITY.scaled(Vector3(1, 1, 0.9)), tones[(i * 2 + mask) % 5], 0.0)
		for d in 4:
			if mask >> d & 1:
				var turn := Pieces.dir_basis(d)
				for i in 2:
					_slat(k, turn * Vector3(0, 0, -PLANK - (i + 0.5) * 0.375), turn.scaled_local(Vector3(1, 1, 1.12)), tones[(i * 3 + d) % 5], 0.015 * (i * 2 - 1))
	# Two bearers along each way, under the boards.
	for d in 4:
		if mask >> d & 1:
			var turn := Pieces.dir_basis(d)
			for x: float in [-0.52, 0.52]:
				k.box(turn * Vector3(x, -0.18, -0.75), Vector3(0.13, 0.15, 1.5), BARK, turn)
	# Posts at the corners of the crossing, and ropes that sag between them.
	for d in 4:
		var turn := Pieces.dir_basis(d)
		var out := bool(mask >> d & 1)
		var a := turn * Vector3(-PLANK + 0.03, 0, -PLANK + 0.03)
		k.rod(a + Vector3.DOWN * 0.24, a + Vector3.UP * 0.86, 0.08, 0.066, 8, OAK, false)
		k.blob(a + Vector3.UP * 0.89, Vector3(0.09, 0.065, 0.09), OAK.lightened(0.14), 4, 8)
		k.rod(a + Vector3.UP * 0.68, a + Vector3.UP * 0.78, 0.086, 0.086, 8, ROPE, false)
		if not out:
			var b := turn * Vector3(PLANK - 0.03, 0, -PLANK + 0.03)
			for y: float in [0.73, 0.4]:
				DeckModels.rope(k, a + Vector3.UP * y, b + Vector3.UP * y, 0.1, 0.026, 6)
			continue
		for s: float in [-1.0, 1.0]:
			var near := turn * Vector3(s * (PLANK - 0.03), 0, -PLANK + 0.03)
			var far := turn * Vector3(s * (PLANK - 0.03), 0, -1.5)
			if ropes >> d & 1:
				# The other half of this rope hangs in the next cell.
				for y: float in [0.73, 0.4]:
					_half_rope(k, near + Vector3.UP * y, far + Vector3.UP * y, 0.13)
			else:
				far += turn * Vector3(0, 0, 0.07)
				k.rod(far + Vector3.DOWN * 0.24, far + Vector3.UP * 0.86, 0.08, 0.066, 8, OAK, false)
				k.blob(far + Vector3.UP * 0.89, Vector3(0.09, 0.065, 0.09), OAK.lightened(0.14), 4, 8)
				k.rod(far + Vector3.UP * 0.68, far + Vector3.UP * 0.78, 0.086, 0.086, 8, ROPE, false)
				for y: float in [0.73, 0.4]:
					DeckModels.rope(k, near + Vector3.UP * y, far + Vector3.UP * y, 0.06, 0.028, 4)


static func _slat(k: MeshKit, at: Vector3, turn: Basis, col: Color, shift: float) -> void:
	var mid := at + turn * Vector3(shift, -0.055, 0)
	var half := turn * Vector3(PLANK + 0.05, 0, 0)
	_bar(k, mid - half, mid + half, 0.322 * turn.z.length(), 0.11, col)
	for x: float in [-0.52, 0.52]:
		var nail := at + turn * Vector3(x + shift, 0.004, 0.03)
		for i in 5:
			var a := TAU * i / 5.0
			var b := TAU * (i + 1) / 5.0
			k.tri_out(nail, nail + Vector3(cos(a), 0, sin(a)) * 0.022, nail + Vector3(cos(b), 0, sin(b)) * 0.022, BARK.darkened(0.2), nail + Vector3.DOWN)


static func _half_rope(k: MeshKit, from: Vector3, to: Vector3, sag: float) -> void:
	var last := from
	for i in 4:
		var t := (i + 1) / 4.0
		var p := from.lerp(to, t) + Vector3.DOWN * sag * sin(t * PI * 0.5)
		k.rod(last, p, 0.028, 0.028, 5, ROPE.darkened(0.07 * (i % 2)), false)
		last = p


# ------------------------------------------------------------------ the landing

## Steps lead down from the -Z side to a low platform.
static func landing_piece(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var turn := Pieces.dir_basis(p.dir)
	var mi := put(base, root, _made("landing", landing_into))
	mi.basis = turn
	p.parts["skins"] = [mi]
	var around := surround(base, p.cell)
	around.x = -1.0
	_tell(p, around)
	legs(base, p, root, [turn * Vector3(-1.22, LOW, -0.55), turn * Vector3(1.22, LOW, -0.55), turn * Vector3(-1.22, LOW, 1.3), turn * Vector3(1.22, LOW, 1.3)], 14.0)
	base._block(body, turn * Vector3(0, LOW - 0.08, 0.35), Vector3(2.6, 0.16, 2.1), turn)
	var run := Vector2(0.95, -LOW)
	base._block(body, turn * Vector3(0, LOW * 0.5 - 0.06, -1.02), Vector3(1.5, 0.12, run.length()), turn * Basis(Vector3.RIGHT, atan2(run.y, run.x)))


static func landing_into(k: MeshKit) -> void:
	_face(k, Face.WOOD)
	var tones := [HONEY, HONEY.lightened(0.1), OAK.lightened(0.2), HONEY.darkened(0.08)]
	for i in 6:
		Homely._soft(k, Vector3(0.02 * (i % 3 - 1), LOW - 0.055, -0.52 + i * 0.348), Vector3(2.6, 0.11, 0.335), 0.036, tones[(i * 3) % 4])
	for x: float in [-1.0, 1.0]:
		k.box(Vector3(x, LOW - 0.18, 0.35), Vector3(0.15, 0.16, 2.05), BARK)
	for i in 3:
		var t := (i + 0.5) / 3.0
		Homely._soft(k, Vector3(0, LOW * t - 0.02, -1.42 + t * 0.92), Vector3(1.5, 0.08, 0.31), 0.03, tones[i])
	for x: float in [-0.74, 0.74]:
		k.rod(Vector3(x, -0.08, -1.46), Vector3(x, LOW - 0.02, -0.46), 0.06, 0.06, 7, OAK)
	_face(k, Face.WOOD)
	for x: float in [-1.22, 1.22]:
		for z: float in [-0.55, 1.3]:
			k.rod(Vector3(x, LOW - 0.03, z), Vector3(x, LOW + 0.62, z), 0.115, 0.095, 9, OAK, false)
			k.blob(Vector3(x, LOW + 0.65, z), Vector3(0.125, 0.085, 0.125), OAK.lightened(0.14), 4, 9)
			k.rod(Vector3(x, LOW + 0.44, z), Vector3(x, LOW + 0.55, z), 0.118, 0.118, 9, ROPE, false)
		DeckModels.rope(k, Vector3(x, LOW + 0.5, -0.55), Vector3(x, LOW + 0.5, 1.3), 0.17, 0.032, 8)
	# A short ladder down into the water, and soft rope fenders beside it.
	for x: float in [-0.3, 0.3]:
		k.rod(Vector3(x, LOW + 0.34, 1.44), Vector3(x, LOW - 1.7, 1.46), 0.05, 0.05, 7, Color("e8e0cc"))
		k.rod(Vector3(x, LOW + 0.34, 1.44), Vector3(x, LOW + 0.02, 1.2), 0.05, 0.05, 7, Color("e8e0cc"))
		k.blob(Vector3(x, LOW + 0.34, 1.44), Vector3.ONE * 0.06, Color("f3ecd9"), 4, 7)
	for i in 5:
		k.rod(Vector3(-0.3, LOW - 0.08 - i * 0.36, 1.45), Vector3(0.3, LOW - 0.08 - i * 0.36, 1.45), 0.038, 0.038, 6, Color("e8e0cc"), false)
	for x: float in [-0.82, 0.82]:
		k.blob(Vector3(x, LOW - 0.16, 1.5), Vector3(0.13, 0.2, 0.13), ROPE.darkened(0.08), 6, 10)
		k.rod(Vector3(x, LOW + 0.0, 1.46), Vector3(x, LOW - 0.02, 1.38), 0.02, 0.02, 5, ROPE, false)
