class_name NightCards
## A picture card for each night place, cut and layered out of soft shapes like a paper scene,
## so it's the same thing in the pack, in the paw and on the wall. Whoever watched gets one.
## Hang it on a wall or stand it on a table; the back says where to look next.

const KIND := "night_card_"
const SIZE := Vector3(0.64, 0.52, 0.07)
const ART_W := 0.272                 # half the width of the picture
const ART_H := 0.172                 # and half its height
const ART_Y := 0.303                 # its middle over the lower edge
const PAPER := Color("fff6e4")
const RIM := Color("9a6247")
const HONEY := Color("d9a36d")
const INK := Color("4b3640")
const REACH := 5.0

static var turned := false           # we're looking at the back of the one in the paw
static var _meshes := {}


static func ours(kind: String) -> bool:
	return kind.begins_with(KIND) and NightPlaces.index_of(kind.trim_prefix(KIND)) >= 0 or kind == NightGlobe.KIND or kind == StarCard.KIND or CafeTokens.has(kind) or OddThings.has(kind)


## Cards, and what regulars of a restaurant bring for the wall: both hang the same way.
static func hangs(kind: String) -> bool:
	return is_card(kind) or kind == StarCard.KIND or CafeTokens.hangs(kind)


static func is_card(kind: String) -> bool:
	return kind.begins_with(KIND) and NightPlaces.index_of(kind.trim_prefix(KIND)) >= 0


static func place_of(kind: String) -> Dictionary:
	return NightPlaces.LIST[NightPlaces.index_of(kind.trim_prefix(KIND))]


## Cards and the globe, for Items.
static func install(list: Dictionary) -> void:
	for place: Dictionary in NightPlaces.LIST:
		list[KIND + place.id] = {"name": "%s, a card" % place.name, "place": KIND + place.id, "about": place.line}
	list[NightGlobe.KIND] = NightGlobe.ITEM.duplicate()
	list[StarCard.KIND] = StarCard.ITEM.duplicate()
	CafeTokens.install(list)
	OddThings.install(list)


static func pieces() -> Dictionary:
	var out := {}
	for place: Dictionary in NightPlaces.LIST:
		out[KIND + place.id] = {"name": "%s, a card" % place.name, "slot": "free", "cost": {KIND + place.id: 1}, "size": SIZE, "small": true, "wall_prop": true, "about": place.line}
	out[NightGlobe.KIND] = NightGlobe.PIECE.duplicate()
	out[StarCard.KIND] = StarCard.PIECE.duplicate()
	out.merge(CafeTokens.pieces())
	out.merge(OddThings.pieces())
	return out


# ------------------------------------------------------------------ hanging it up

## With a card in the paw: what's written on it, and G for the back.
static func tell(hands: Hands, kind: String) -> void:
	var place := place_of(kind)
	if Controls.tapped("flip"):
		turned = not turned
		Sfx.play("brush", -14.0, 1.5)
	hands.prompt = str(place.back) if turned else str(place.line)          # its name stands over the hotbar
	hands.keys = "LMB  Hang it up    G  %s" % ("See the front" if turned else "See the back")


## Where it goes. False leaves the spot to the builder, which knows about tables.
static func aim(builder: Builder, eye: Vector3, look: Vector3, hit: Dictionary) -> bool:
	if hit.is_empty() or hit.position.distance_to(eye) > REACH:
		return _nowhere(builder, eye, look)
	var on := builder.player.world.base
	if absf(hit.normal.y) > 0.5:
		return on.table_at(hit.position) == null and _nowhere(builder, eye, look)
	var site := wall_site(on, hit.position, eye)
	if site.is_empty():
		return _nowhere(builder, eye, look)
	builder._pos = site[0]
	builder._yaw = site[1]
	builder.why = on.why_not(builder.kind, Vector3i.ZERO, 0, builder._pos, builder._yaw)
	return true


static func _nowhere(builder: Builder, eye: Vector3, look: Vector3) -> bool:
	builder._pos = eye + look * 1.7 - Vector3.UP * SIZE.y * 0.5
	builder._yaw = atan2(-look.x, -look.z)
	builder.why = CafeTales.HOOKS_UP if builder.kind == "token_barnaby" else "Hang it on a wall or stand it on a table"
	return true


## [foot, yaw] flat against the wall round there: a wooden one, or the glass side of a room,
## where it hangs on two cords. Its height is where you look.
static func wall_site(on: Base, at: Vector3, eye: Vector3) -> Array:
	var c := Pieces.cell_of(Vector3(eye.x, at.y, eye.z).lerp(at, 0.9))
	var middle := Pieces.center(c)
	for d in 4:
		var out := Vector3(Pieces.DIRS[d])
		var gap := Pieces.CELL * 0.5 - (at - middle).dot(out)
		var side := _side(on, c, d)
		if side == 0 or gap > (0.34 if side == 1 else 0.55):
			continue
		var along := Vector3(-out.z, 0, out.x)
		var room := Pieces.CELL * 0.5 - SIZE.x * 0.5 - (0.08 if side == 1 else 0.34)
		var shift := clampf(snappedf((at - middle).dot(along), 0.05), -room, room)
		var high := clampf(snappedf(at.y - middle.y - SIZE.y * 0.5, 0.05), 0.25, 1.85 if side == 1 else 1.40)
		return [middle + out * (Pieces.CELL * 0.5 - _off(side)) + along * shift + Vector3.UP * high, fposmod(atan2(-out.x, -out.z), TAU)]
	return []


static func _off(side: int) -> float:
	return 0.125 if side == 1 else 0.20


## What's on that side of a cell: 1 a wall, 2 the glass of a room, 0 nothing to hang it on.
static func _side(on: Base, c: Vector3i, d: int) -> int:
	var wall := on.piece_in(Base.edge_key(c, d))
	if wall != null:
		return 1 if Pieces.role(wall.kind) == "wall" else 0
	return 2 if ReefRooms.kind_at(on, c) == ReefHome.POD and ReefRooms.join(on, c, d) == ReefRooms.Join.WALL else 0


## Which side of its cell a hung card is on, and what's there: [dir, side], [] when it stands.
static func hung_on(on: Base, pos: Vector3, yaw: float) -> Array:
	var c := Pieces.cell_of(pos + Vector3.UP * 0.05)
	var out := -(Basis(Vector3.UP, yaw) * Vector3.BACK)
	for d in 4:
		if out.dot(Vector3(Pieces.DIRS[d])) < 0.99:
			continue
		var side := _side(on, c, d)
		if side > 0 and absf(Pieces.CELL * 0.5 - (pos - Pieces.center(c)).dot(out) - _off(side)) < 0.03:
			return [d, side]
	return []


## Null leaves it to the rules for small things on tables.
static func why_not(on: Base, kind: String, pos: Vector3, yaw: float) -> Variant:
	if CafeTokens.has(kind):
		var no: Variant = CafeTokens.why_not(on, kind, pos, not hung_on(on, pos, yaw).is_empty())
		if no != null:
			return no
	if OddThings.has(kind):
		return OddThings.why_not(on, pos)
	if not hangs(kind):
		return null
	if hung_on(on, pos, yaw).is_empty():
		return null if on.table_at(pos) != null else "Hang it on a wall or stand it on a table"
	var c := Pieces.cell_of(pos + Vector3.UP * 0.05)
	var low := pos.y - Pieces.center(c).y
	if low < 0.2 or low > 1.95:
		return "Needs room on a wall"
	for p: Base.Piece in on.pieces.values():
		var info: Dictionary = Pieces.LIST[p.kind]
		if info.slot != "free" or info.get("flat", false) or absf(p.pos.x - pos.x) > 3.0 or absf(p.pos.z - pos.z) > 3.0:
			continue
		var box := Base.size_of(p.kind, p.data)
		if pos.y + SIZE.y < p.pos.y + 0.02 or p.pos.y + box.y < pos.y + 0.02:
			continue
		if Base._overlap(pos, yaw, SIZE * 0.5, p.pos, p.yaw, box * 0.5):
			return "The %s is in the way" % str(info.name).to_lower()
	return ""


## The one we belong with watched this one too: goes along with the build, so the host can
## write their name on it.
static func with_code(kind: String) -> int:
	if kind == StarCard.KIND:
		return StarSky.bits()
	return 1 if is_card(kind) and Save.nights.seen.get(kind.trim_prefix(KIND), {}).get("with", false) else 0


## Host: what a card or the globe starts with.
static func fresh(world: World, peer: int, kind: String, code: int) -> Dictionary:
	if kind == StarCard.KIND:
		return StarCard.fresh(code)
	if not is_card(kind) or code != 1:
		return {}
	var token := Pets.owner_token(peer)
	var row := world.together.pairs._of(token) if token else {}
	return {} if row.is_empty() else {"with": str(row.bn if row.a == token else row.an).left(16)}


## Looking at one that hangs or stands somewhere.
static func hands(h: Hands, p: Base.Piece, go: bool) -> bool:
	if CafeTokens.has(p.kind):
		return CafeTokens.hands(h, p, go)
	if OddThings.has(p.kind):
		return OddThings.hands(h, p, go)
	if p.kind == StarCard.KIND:
		return StarCard.hands(h, p, go)
	if not is_card(p.kind):
		h.prompt = Pieces.LIST[p.kind].name
		return not h.player.building()
	var place := place_of(p.kind)
	if go:
		p.set_meta("back", not p.get_meta("back", false))
		Sfx.play("brush", -14.0, 1.5)
	var with := str(p.data.get("with", ""))
	h.prompt = "%s%s\n%s" % ["E  ", "Turn it back" if p.get_meta("back", false) else "See the back", place.back if p.get_meta("back", false) else ("%s With %s" % [place.line, with] if with else place.line)]
	return not h.player.building() or go


# ------------------------------------------------------------------ what it looks like

static func build(k: MeshKit, kind: String) -> bool:
	if kind == NightGlobe.KIND:
		NightGlobe.build(k)
		return true
	if CafeTokens.build(k, kind) or OddThings.build(k, kind):
		return true
	if kind == StarCard.KIND:
		StarCard.build(k)
		return true
	if not is_card(kind):
		return false
	for part: ArrayMesh in [_frame(), picture(NightPlaces.index_of(kind.trim_prefix(KIND)))]:
		var a := part.surface_get_arrays(0)
		k.verts.append_array(a[Mesh.ARRAY_VERTEX])
		k.norms.append_array(a[Mesh.ARRAY_NORMAL])
		k.cols.append_array(a[Mesh.ARRAY_COLOR])
	# In the paw and in the pack the line is only a few strokes. On the wall it's written out.
	var s := Soft.new()
	var draw := NightPaint.new(s)
	draw.z = 0.0105
	for word: Vector2 in [Vector2(-0.52, -0.22), Vector2(-0.14, 0.02), Vector2(0.10, 0.50)]:
		draw._line(PackedVector2Array([Vector2(word.x, -1.22), Vector2(word.y, -1.22)]), 0.0042, 0.0042, INK.lightened(0.35))
	k.verts.append_array(s.verts)
	k.norms.append_array(s.norms)
	k.cols.append_array(s.cols)
	return true


static func _made(key: String, build_it: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var s := Soft.new()
		build_it.call(s)
		_meshes[key] = s.commit()
	return _meshes[key]


## A slim round frame with a sheet of paper in it. Its foot is the lower edge, it looks along +Z.
static func _frame() -> ArrayMesh:
	return _made("frame", func(s: Soft) -> void:
		var half := Vector2(SIZE.x * 0.5 - 0.028, SIZE.y * 0.5 - 0.028)
		_plate(s, Vector2(0, SIZE.y * 0.5), half, 0.055, -0.004, 0.010, PAPER)
		_plate(s, Vector2(0, SIZE.y * 0.5), half, 0.055, -0.022, -0.012, HONEY)
		# The back: a few lines somebody wrote, and a small cross.
		for i in 3:
			s.limb(Vector3(-0.17, 0.33 - i * 0.065, -0.0245), Vector3(0.17 - 0.09 * float(i == 2), 0.33 - i * 0.065, -0.0245), 0.006, 0.006, PAPER.darkened(0.12), true, 6)
		for x: float in [-1.0, 1.0]:
			s.limb(Vector3(0.10 - 0.024 * x, 0.115, -0.0245), Vector3(0.10 + 0.024 * x, 0.163, -0.0245), 0.006, 0.006, Color("c9584f"), true, 6)
		var line := _round(half, 0.055, 7)
		for i in line.size():
			var a := line[i]
			var b := line[(i + 1) % line.size()]
			var over := (b - a).normalized() * 0.0030
			a -= over
			b += over
			s.limb(Vector3(a.x, a.y + SIZE.y * 0.5, 0), Vector3(b.x, b.y + SIZE.y * 0.5, 0), 0.026, 0.026, RIM, false, 10)
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				s.ball(Vector3(x * (half.x - 0.016), SIZE.y * 0.5 + y * (half.y - 0.016), 0.020), Vector3(0.016, 0.016, 0.010), HONEY.lightened(0.15), Basis.IDENTITY, 6))


## Points round a rectangle with round corners.
static func _round(half: Vector2, r: float, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in 4:
		var mid := Vector2([1, -1, -1, 1][q] * (half.x - r), [1, 1, -1, -1][q] * (half.y - r))
		for i in steps:
			out.append(mid + Vector2.from_angle(PI * 0.5 * (q + float(i) / (steps - 1))) * r)
	return out


static func _tri(s: Soft, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	if (c - a).cross(b - a).dot(n) < 0.0:
		var swap := b
		b = c
		c = swap
		var tone := cb
		cb = cc
		cc = tone
	s.verts.append_array([a, b, c])
	s.norms.append_array([n, n, n])
	s.cols.append_array([ca, cb, cc])


## A flat plate with round corners, both faces.
static func _plate(s: Soft, at: Vector2, half: Vector2, r: float, back: float, front: float, c: Color) -> void:
	var line := _round(half, r, 6)
	for i in line.size():
		var a := line[i] + at
		var b := line[(i + 1) % line.size()] + at
		_tri(s, Vector3(at.x, at.y, front), Vector3(a.x, a.y, front), Vector3(b.x, b.y, front), Vector3.BACK, c, c, c)
		_tri(s, Vector3(at.x, at.y, back), Vector3(a.x, a.y, back), Vector3(b.x, b.y, back), Vector3.FORWARD, c, c, c)


## The scene on the card, in layers of paper. Things that shine there shine here a little too.
static func picture(which: int) -> ArrayMesh:
	return _made("picture%d" % which, func(s: Soft) -> void: NightPaint.new(s).call(NightPlaces.LIST[which].id))


## In the paw, held up so you can see it, and turned over when you look at the back.
static func hold(p: Player, mi: MeshInstance3D, delta: float) -> void:
	if p.held != "item" or not is_card(p.held_item):
		if p.local:
			turned = false
		return
	if p.local:
		var want := PI if turned else 0.0
		var now: float = mi.get_meta("turn", 0.0)
		now = move_toward(now, want, delta * 9.0)
		mi.set_meta("turn", now)
		mi.scale = Vector3.ONE * 0.50
		mi.basis = Basis.from_euler(Vector3(0.10, -0.28 + now, 0.03)) * Basis.from_scale(Vector3.ONE * 0.50)
		mi.position = Vector3(0.36, -0.235, -0.66) - mi.basis * Vector3(0, SIZE.y * 0.5, 0)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	if p.kind == NightGlobe.KIND:
		NightGlobe.furnish(base, p, root, body)
		return
	if CafeTokens.has(p.kind):
		CafeTokens.furnish(base, p, root, body)
		return
	if OddThings.has(p.kind):
		OddThings.furnish(base, p, root, body)
		return
	if p.kind == StarCard.KIND:
		StarCard.furnish(base, p, root, body)
		return
	base._block(body, Vector3(0, SIZE.y * 0.5, 0), Vector3(SIZE.x * 0.98, SIZE.y * 0.98, 0.09))
	if Net.dedicated:
		return
	var hang := hung_on(base, p.pos, p.yaw)
	var card := Node3D.new()
	root.add_child(card)
	base._mesh(card, _frame())
	var art := base._mesh(card, picture(NightPlaces.index_of(p.kind.trim_prefix(KIND))))
	art.set_meta("keep_color", true)
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var place := place_of(p.kind)
	var with := str(p.data.get("with", ""))
	_words(card, str(place.line), 0.101 if with else 0.090, 30, INK)
	if with:
		_words(card, "With %s" % with, 0.071, 21, INK.lightened(0.2))
	if hang.is_empty():
		# It leans back on a little foot.
		card.rotation.x = -0.20
		card.position = Vector3(0, 0.022, 0.05)
		var foot := base._mesh(root, _made("foot", func(s: Soft) -> void:
			for x: float in [-0.13, 0.13]:
				s.limb(Vector3(x, 0.30, -0.030), Vector3(x * 0.8, 0.018, -0.155), 0.014, 0.014, RIM, true, 7)
			s.limb(Vector3(-0.108, 0.10, -0.12), Vector3(0.108, 0.10, -0.12), 0.010, 0.010, HONEY, true, 6)))
		foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif int(hang[1]) == 2:
		# In a room of glass: on two cords from the rail over it.
		var c := Pieces.cell_of(p.pos + Vector3.UP * 0.05)
		var high := Pieces.center(c).y + 2.20 - p.pos.y
		var cords := Soft.new()
		for x: float in [-0.20, 0.20]:
			cords.limb(Vector3(x, SIZE.y - 0.03, 0.0), Vector3(x, high, -0.10), 0.0065, 0.0065, HONEY.lightened(0.2), false, 5)
			cords.ball(Vector3(x, SIZE.y - 0.022, 0.0), Vector3.ONE * 0.016, HONEY, Basis.IDENTITY, 5)
			cords.ball(Vector3(x, high, -0.10), Vector3.ONE * 0.022, HONEY, Basis.IDENTITY, 5)
		base._mesh(root, cords.commit())
	p.parts["night_card"] = card


static func _words(card: Node3D, text: String, y: float, size: int, c: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = UiKit.FONT
	label.font_size = size
	label.pixel_size = 0.00098
	label.outline_size = 0
	label.modulate = c
	label.position = Vector3(0, y, 0.0135)
	label.double_sided = false
	label.visibility_range_end = 5.0      # further away it's only a smudge
	card.add_child(label)
