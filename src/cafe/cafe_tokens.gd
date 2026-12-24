class_name CafeTokens
## The six presents of the regulars: things for a wall or a table that nobody sells. They come
## wrapped, one of each for a world. The three for the wall hang like a picture card, so all of
## them are placed, carried and taken down through NightCards, which asks here.

const START := "token_"
const WALLS := ["minnow", "juno", "barnaby"]
const SIZES := {"oskar": Vector3(0.23, 0.29, 0.23), "gus": Vector3(0.44, 0.27, 0.26), "rolo": Vector3(0.33, 0.26, 0.33)}
const POKES := {"oskar": CafeTales.POKE, "rolo": CafeTales.POKE, "gus": CafeTales.TOOT, "barnaby": CafeTales.PLAY}
const NOTES := [0, 2, 4, 7, 9]           # five keys, five notes that always go together
const SOUNDS := {"table_horn": "a small foghorn toots", "table_goat": "far away, a goat answers", "table_key": "a piano key", "table_tune": "people hum a tune"}


static func has(kind: String) -> bool:
	return kind.begins_with(START) and CafeTales.TOKENS.has(kind.trim_prefix(START))


static func who_of(kind: String) -> String:
	return kind.trim_prefix(START)


static func hangs(kind: String) -> bool:
	return kind.begins_with(START) and who_of(kind) in WALLS


static func install(list: Dictionary) -> void:
	for who: String in CafeTales.TOKENS:
		var row: Array = CafeTales.TOKENS[who]
		list[START + who] = {"name": row[0], "place": START + who, "about": row[1]}


static func pieces() -> Dictionary:
	var out := {}
	for who: String in CafeTales.TOKENS:
		var row: Array = CafeTales.TOKENS[who]
		var kind := START + who
		out[kind] = {"name": row[0], "slot": "free", "cost": {kind: 1}, "size": SIZES.get(who, NightCards.SIZE), "small": true, "about": row[1]}
		if who in WALLS:
			out[kind]["wall_prop"] = true
	return out


## Null leaves it to the rules for small things on tables.
static func why_not(on: Base, kind: String, pos: Vector3, hung: bool) -> Variant:
	if not hangs(kind):
		return null if on.table_at(pos) != null else CafeTales.STANDS
	if not hung and (who_of(kind) == "barnaby" or on.table_at(pos) == null):
		return CafeTales.HOOKS_UP if who_of(kind) == "barnaby" else CafeTales.HANGS_UP
	return null


static func build(k: MeshKit, kind: String) -> bool:
	if not has(kind):
		return false
	var s := Soft.new()
	TokenLooks.whole(s, who_of(kind))
	k.verts.append_array(s.verts)
	k.norms.append_array(s.norms)
	k.cols.append_array(s.cols)
	if who_of(kind) == "juno":
		GiftThings._append(k, NightCards._frame())
	return true


# ------------------------------------------------------------------ standing or hanging somewhere

static func _moving(base: Base, p: Base.Piece, root: Node3D, mesh: Mesh, how: int, pivot: float) -> MeshInstance3D:
	var m := base._mesh(root, mesh, TokenLooks.skin())
	m.set_instance_shader_parameter("keep", Vector4(how, -100.0, fposmod(p.id * 0.37, 1.0), pivot))
	m.set_meta("keep", Vector4(how, -100.0, fposmod(p.id * 0.37, 1.0), pivot))
	m.extra_cull_margin = 0.1
	Settings.draw_until(m, 40.0)
	return m


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var who := who_of(p.kind)
	var size: Vector3 = SIZES.get(who, NightCards.SIZE)
	if who == "barnaby":
		base._block(body, Vector3(0, 0.31, 0.03), Vector3(0.63, 0.28, 0.12))
	else:
		base._block(body, Vector3(0, size.y * 0.5, 0), size * Vector3(0.96, 0.98, 0.96) if not who in WALLS else Vector3(size.x * (0.98 if who == "juno" else 0.62), size.y * 0.98, 0.09))
	if Net.dedicated:
		return
	var on := Node3D.new()
	root.add_child(on)
	p.parts["token"] = on
	match who:
		"oskar":
			base._mesh(on, TokenLooks.made("jar", func(s: Soft) -> void:
				TokenLooks.jar(s)
				TokenLooks.rim(s)))
			p.parts["poked"] = _moving(base, p, on, TokenLooks.made("float", TokenLooks.float_), 1, TokenLooks.WATER)
			Homely._pane(base, on, TokenLooks.made("glass", TokenLooks.glass))
		"rolo":
			base._mesh(on, TokenLooks.made("pudding_plate", TokenLooks.pudding_plate))
			p.parts["poked"] = _moving(base, p, on, TokenLooks.made("pudding", TokenLooks.pudding), 3, 0.012)
		"gus":
			base._mesh(on, TokenLooks.made("horn", TokenLooks.horn))
		"minnow":
			base._mesh(on, TokenLooks.made("ribbon", func(s: Soft) -> void:
				TokenLooks.ribbon_board(s)
				TokenLooks.rosette(s)))
			_moving(base, p, on, TokenLooks.made("tails", TokenLooks.ribbon_tails), 2, 0.30)
			var words := Label3D.new()
			words.text = "First"
			words.font = UiKit.FONT
			words.font_size = 40
			words.pixel_size = 0.00075
			words.outline_size = 0
			words.modulate = TokenLooks.INK
			words.visibility_range_end = 12.0
			words.position = TokenLooks.ROSE + Vector3(0, -0.037, 0.0295)
			on.add_child(words)
		"juno":
			base._mesh(on, NightCards._frame())
			base._mesh(on, TokenLooks.made("map", TokenLooks.map)).set_meta("keep_color", true)
		"barnaby":
			base._mesh(on, TokenLooks.made("rack", TokenLooks.rack))
			var keys: Array = []
			for i in 5:
				var key := base._mesh(on, TokenLooks.made("white%s" % (i == 3), TokenLooks.white.bind(i == 3)))
				key.position = Vector3(TokenLooks.KEYS[i], TokenLooks.KEY_TOP, 0)
				keys.append(key)
			for x: float in [-0.159, -0.053, 0.159]:
				base._mesh(on, TokenLooks.made("black", TokenLooks.black)).position = Vector3(x, TokenLooks.KEY_TOP, 0)
			p.parts["keys"] = keys
	if who in WALLS:
		_put_up(base, p, root, on)


## On cords in a room of glass, leaning on a small foot when it stands on a table.
static func _put_up(base: Base, p: Base.Piece, root: Node3D, on: Node3D) -> void:
	var hang := NightCards.hung_on(base, p.pos, p.yaw)
	if hang.is_empty():
		on.rotation.x = -0.20
		on.position = Vector3(0, 0.022, 0.05)
		base._mesh(root, TokenLooks.made("foot", func(s: Soft) -> void:
			for x: float in [-0.10, 0.10]:
				s.limb(Vector3(x, 0.30, -0.030), Vector3(x * 0.8, 0.018, -0.155), 0.014, 0.014, TokenLooks.DARK, true, 7)
			s.limb(Vector3(-0.083, 0.10, -0.12), Vector3(0.083, 0.10, -0.12), 0.010, 0.010, TokenLooks.HONEY, true, 6)))
	elif int(hang[1]) == 2:
		var c := Pieces.cell_of(p.pos + Vector3.UP * 0.05)
		var high := Pieces.center(c).y + 2.20 - p.pos.y
		var from := 0.42 if who_of(p.kind) == "barnaby" else NightCards.SIZE.y - 0.03
		var cords := Soft.new()
		for x: float in [-0.14, 0.14]:
			cords.limb(Vector3(x, from, 0.0), Vector3(x, high, -0.10), 0.0065, 0.0065, TokenLooks.HONEY.lightened(0.2), false, 5)
			cords.ball(Vector3(x, from + 0.008, 0.0), Vector3.ONE * 0.016, TokenLooks.HONEY, Basis.IDENTITY, 5)
			cords.ball(Vector3(x, high, -0.10), Vector3.ONE * 0.022, TokenLooks.HONEY, Basis.IDENTITY, 5)
		base._mesh(root, cords.commit())


# ------------------------------------------------------------------ touching one

static func hands(h: Hands, p: Base.Piece, go: bool) -> bool:
	var who := who_of(p.kind)
	var row: Array = CafeTales.TOKENS[who]
	h.prompt = "%s\n%s" % [row[0], row[1]] if not POKES.has(who) else "%s\n%s" % [POKES[who], row[1]]
	if go and POKES.has(who):
		h.player.world.cafe.regulars.poke(p, _key_at(p, h._piece_hit.get("position", p.pos)) if who == "barnaby" else 0)
		h.player.swing()
	return not h.player.building() or go


static func _key_at(p: Base.Piece, hit: Vector3) -> int:
	return clampi(roundi(p.node.to_local(hit).x / 0.106) + 2, 0, 4)


## What everybody nearby sees and hears.
static func poked(p: Base.Piece, part: int) -> void:
	if Net.dedicated or p.node == null:
		return
	var at := p.node.global_position + Vector3.UP * 0.2
	match who_of(p.kind):
		"oskar":
			_touch(p)
			sound("plop", at, -10.0, 1.5, 14.0)
		"rolo":
			_touch(p)
			sound("clink", at, -9.0, 0.8, 14.0)
		"gus":
			_toot(p)
		"barnaby":
			sound("table_key", at, -4.0, pow(2.0, NOTES[clampi(part, 0, 4)] / 12.0), 22.0)
			var key: Node3D = p.parts.keys[clampi(part, 0, 4)] if p.parts.has("keys") else null
			if key != null:
				var t := key.create_tween()
				t.tween_property(key, "rotation:x", -0.11, 0.05)
				t.tween_property(key, "rotation:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func _touch(p: Base.Piece) -> void:
	var m: MeshInstance3D = p.parts.get("poked")
	if m != null:
		var keep: Vector4 = m.get_meta("keep")
		keep.y = Ocean.clock
		m.set_instance_shader_parameter("keep", keep)


## It toots, soft rings come out of it, and a little later a goat answers from the west.
static func _toot(p: Base.Piece) -> void:
	var on: Node3D = p.parts.get("token")
	if on == null:
		return
	var at := on.global_position + Vector3.UP * 0.15
	sound("table_horn", at, -2.0, 1.0, 60.0)
	var t := on.create_tween()
	t.tween_property(on, "scale", Vector3(1.07, 0.95, 1.07), 0.07)
	t.tween_property(on, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var way := Basis(Vector3.UP, -0.34)
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = TokenLooks.made("puff", func(s: Soft) -> void: s.ring(Vector3.ZERO, Vector2(0.075, 0.075), 0.011, MeshKit.glow(Color("fff6dd"), 0.3), Basis(Vector3.BACK, PI * 0.5), 1.0))
		m.material_override = Scenery.material()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(m)
		m.basis = way.scaled(Vector3.ONE * 0.01)
		m.position = Vector3(0, 0.15, 0) + way * Vector3(0.17, 0, 0)
		var go := m.create_tween()
		go.tween_interval(0.02 + i * 0.20)
		go.tween_property(m, "scale", Vector3.ONE * 1.5, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		go.parallel().tween_property(m, "position", Vector3(0, 0.15 + 0.02 * i, 0) + way * Vector3(0.44, 0, 0), 0.75)
		go.tween_property(m, "scale", Vector3.ONE * 0.01, 0.22)
		go.tween_callback(m.queue_free)
	var later := on.create_tween()
	later.tween_interval(2.6)
	later.tween_callback(func() -> void: sound("table_goat", at + Vector3(-34, 4, 8), -4.0, 1.0, 130.0))


## Our own sounds aren't in Sfx's list, so they're added the first time one is heard.
static func sound(name_: String, at: Vector3, db: float, pitch: float, reach: float) -> void:
	if SOUNDS.has(name_):
		if not Sfx._streams.has(name_):
			Sfx._streams[name_] = load("res://assets/sounds/%s.wav" % name_)
		var ear := Sfx.get_viewport().get_camera_3d()
		if Settings.now.captions and ear != null and ear.global_position.distance_to(at) < reach * 0.8:
			Sfx.captioned.emit(SOUNDS[name_])
	Sfx.play_at(name_, at, db, pitch, reach)
