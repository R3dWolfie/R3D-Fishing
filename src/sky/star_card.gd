class_name StarCard
extends RefCounted
## A round card of the night sky to hang on a wall. The star pictures whoever hung it had found
## are drawn on it, and everybody else can draw theirs in. It hangs like a picture card, so
## NightCards asks here.

const KIND := "star_card"
const R := 0.262
const SIZE := Vector3(0.60, 0.57, 0.07)
const ITEM := {"name": "Star card", "place": KIND, "about": "The star pictures you've found are drawn on it. Hang it on a wall"}
const PIECE := {"name": "Star card", "slot": "free", "cost": {KIND: 1}, "size": SIZE, "small": true, "wall_prop": true, "about": "The star pictures you've found are drawn on it"}
const SKY := Color("24356b")
const EDGE := Color("2c4180")
const LINE := Color("a9c4f2")
const STAR := Color("fff2cf")
## Where each picture lies on the card, in the order of StarData.PICTURES: ten round the edge, as
## they follow each other through the year, and the two by the pole in the middle.
const SCALE := 0.0047


static func clean(value: Variant) -> int:
	return int(value) & ((1 << StarData.PICTURES.size()) - 1) if value is int or value is float and is_finite(value) else 0


static func fresh(code: int) -> Dictionary:
	return {"found": clean(code)}


static func many(bits: int) -> int:
	var n := 0
	for i in StarData.PICTURES.size():
		n += bits >> i & 1
	return n


## The middle of a picture on the card, and how it's turned.
static func place(i: int) -> Vector3:
	var at: Vector2 = StarData.PICTURES[i].at
	if at.y > 45.0:
		return Vector3(-0.054 if at.x < 0.4 else 0.058, 0.004, 0.0)
	var a := at.x * TAU
	return Vector3(sin(a) * 0.172, cos(a) * 0.172, -a)


static func _frame(s: Soft) -> void:
	for i in 40:
		var a := Vector2.from_angle(TAU * i / 40.0) * R
		var b := Vector2.from_angle(TAU * (i + 1) / 40.0) * R
		var mid := Vector3(0, SIZE.y * 0.5, 0)
		for face: Array in [[0.004, Vector3.BACK, EDGE], [-0.020, Vector3.FORWARD, NightCards.HONEY]]:
			var z := Vector3(0, 0, face[0])
			NightCards._tri(s, mid + z, mid + z + Vector3(a.x, a.y, 0), mid + z + Vector3(b.x, b.y, 0), face[1], SKY if face[0] > 0.0 else face[2], face[2], face[2])
	s.ring(Vector3(0, SIZE.y * 0.5, 0), Vector2(R, R), 0.024, NightCards.RIM, Basis(Vector3.RIGHT, PI / 2))
	s.ring(Vector3(0, SIZE.y * 0.5, 0.012), Vector2(R - 0.024, R - 0.024), 0.006, NightCards.HONEY.lightened(0.1), Basis(Vector3.RIGHT, PI / 2))
	# A handful of plain stars.
	for i in 34:
		var p := Vector2.from_angle(i * 2.39996) * sqrt((i + 0.5) / 34.0) * (R - 0.035)
		s.ball(Vector3(p.x, p.y + SIZE.y * 0.5, 0.005), Vector3.ONE * (0.0020 + 0.0010 * (i % 3)), MeshKit.glow(STAR, 0.35), Basis.IDENTITY, 4)


## The pictures in it, each where it belongs.
static func _drawing(s: Soft, bits: int) -> void:
	for i in StarData.PICTURES.size():
		if not bits >> i & 1:
			continue
		var at := place(i)
		var turn := Basis(Vector3.BACK, at.z)
		var to := func(p: Vector2) -> Vector3: return Vector3(at.x, at.y + SIZE.y * 0.5, 0.008) + turn * Vector3(p.x, p.y, 0) * SCALE
		for line in StarData.strokes(i, 4):
			for k in line.size() - 1:
				s.limb(to.call(line[k]), to.call(line[k + 1]), 0.0019, 0.0019, MeshKit.glow(LINE, 0.25), false, 5)
		for star: Vector3 in StarData.PICTURES[i].stars:
			s.ball(to.call(Vector2(star.x, star.y)), Vector3.ONE * (0.0036 + 0.0034 * star.z), MeshKit.glow(STAR, 0.45), Basis.IDENTITY, 5)


static func build(k: MeshKit) -> void:
	var s := Soft.new()
	_frame(s)
	_drawing(s, 0b101001010011)
	DeepLooks.join(k, s)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._block(body, Vector3(0, SIZE.y * 0.5, 0), Vector3(SIZE.x * 0.94, SIZE.y * 0.94, 0.08))
	if Net.dedicated:
		return
	var hang := NightCards.hung_on(base, p.pos, p.yaw)
	var card := Node3D.new()
	root.add_child(card)
	base._mesh(card, NightCards._made("star_card", _frame)).set_meta("keep_color", true)
	var art := base._mesh(card, null)
	art.set_meta("keep_color", true)
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts["art"] = art
	if hang.is_empty():
		card.rotation.x = -0.20
		card.position = Vector3(0, 0.022, 0.05)
		var foot := base._mesh(root, NightCards._made("star_foot", func(s: Soft) -> void:
			for x: float in [-0.13, 0.13]:
				s.limb(Vector3(x, 0.29, -0.030), Vector3(x * 0.8, 0.018, -0.170), 0.014, 0.014, NightCards.RIM, true, 7)
			s.limb(Vector3(-0.108, 0.10, -0.13), Vector3(0.108, 0.10, -0.13), 0.010, 0.010, NightCards.HONEY, true, 6)))
		foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif int(hang[1]) == 2:
		var c := Pieces.cell_of(p.pos + Vector3.UP * 0.05)
		var high := Pieces.center(c).y + 2.20 - p.pos.y
		var cords := Soft.new()
		for x: float in [-0.17, 0.17]:
			cords.limb(Vector3(x, SIZE.y - 0.06, 0.0), Vector3(x, high, -0.10), 0.0065, 0.0065, NightCards.HONEY.lightened(0.2), false, 5)
			cords.ball(Vector3(x, high, -0.10), Vector3.ONE * 0.022, NightCards.HONEY, Basis.IDENTITY, 5)
		base._mesh(root, cords.commit())
	dress(p)


## Again whenever somebody drew one in.
static func dress(p: Base.Piece) -> void:
	var art: Variant = p.parts.get("art")
	if art is not MeshInstance3D or not is_instance_valid(art):
		return
	var bits := clean(p.data.get("found"))
	(art as MeshInstance3D).mesh = NightCards._made("star_art%d" % bits, func(s: Soft) -> void: _drawing(s, bits)) if bits != 0 else null


static func hands(h: Hands, p: Base.Piece, go: bool) -> bool:
	var bits := clean(p.data.get("found"))
	var mine := StarSky.bits()
	h.prompt = "%d of %d star pictures" % [many(bits), StarData.PICTURES.size()]
	if mine & ~bits:
		h.prompt = "E  Draw in %s\n%s" % ["the one you found" if many(mine & ~bits) == 1 else "the %d you found" % many(mine & ~bits), h.prompt]
		if go:
			h.player.world.stars._draw_in.rpc_id(1, p.id, mine)
			Sfx.play("brush", -10.0, 1.3)
	else:
		h.prompt += next_words()
	return not h.player.building() or go


## Where the ones we haven't found are to be looked for.
static func next_words() -> String:
	var season := Seasons.of(Clock.day())
	var here := 0
	for i in StarData.PICTURES.size():
		if not StarSky.found(i) and ["spring", "summer", "autumn", "winter"][season] in StarSky.seasons_of(i):
			here += 1
	if many(StarSky.bits()) == StarData.PICTURES.size():
		return "\nThat's all of them"
	return "\n%s to find in the sky this season" % ("Nothing new" if here == 0 else ("One more" if here == 1 else "%d more" % here))
