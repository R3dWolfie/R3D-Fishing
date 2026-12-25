class_name OddThings
## What the surprises leave behind: small things for a table that can't be bought or made. They're
## placed, carried and taken down through NightCards, like the presents of the regulars.

const START := "odd_"
## name, what's written about it, how big it is, and what E does with it.
const LIST := {
	"odd_eggcup": ["Egg cup with a hat on", "Finch had two of them and no more eggs", Vector3(0.22, 0.34, 0.22), "Lift the hat"],
	"odd_house": ["Snail's house", "Nobody's in. The light goes on by itself", Vector3(0.30, 0.34, 0.36), "Knock"],
	"odd_sprat": ["Weather sprat", "It knows whether it'll rain today", Vector3(0.40, 0.42, 0.20), "Ask about the weather"],
	"odd_penguin": ["Tin penguin", "There was one too many of them", Vector3(0.38, 0.47, 0.32), "Wind it up"],
	"odd_key": ["Bubba's spare key", "It fits a buoy. He never locks it", Vector3(0.22, 0.44, 0.22), "Turn it"],
	"odd_jumper": ["Jumper with three sleeves", "Purl made it. Somebody was talking to her", Vector3(0.40, 0.24, 0.38), "Count the sleeves"],
	"odd_fog": ["Jar of fog", "It says fog on it. It was quite thick in May", Vector3(0.26, 0.30, 0.26), "Shake it"],
	"odd_metre": ["Tuck's metre", "It's 94 centimetres long", Vector3(0.40, 0.45, 0.18), "Measure the table"],
	"odd_clock": ["Mossel's clock", "It's always midnight on it", Vector3(0.30, 0.40, 0.18), "Ask what time it is"],
	"odd_duck": ["Bath duck", "It has been in a whale. It still floats", Vector3(0.28, 0.32, 0.40), "Squeeze it"],
	"odd_piano": ["Piano for one paw", "Barnaby lifted it by himself", Vector3(0.46, 0.50, 0.50), "Play it"],
}


## Everything of the odd days that moves by itself, for tests/facing.gd. What stands on a table is a piece.
static func shapes() -> Dictionary:
	var out := {}
	for some: Dictionary in [OddLooks.shapes(), SnailLooks.shapes(), SpratLooks.shapes(), CrateLooks.shapes(), TideLooks.shapes(), MarketLooks.shapes(), WhaleLooks.shapes()]:
		out.merge(some)
	return out


static func has(kind: String) -> bool:
	return kind.begins_with(START) and LIST.has(kind)


static func install(list: Dictionary) -> void:
	for kind: String in LIST:
		list[kind] = {"name": LIST[kind][0], "place": kind, "about": LIST[kind][1]}


static func pieces() -> Dictionary:
	var out := {}
	for kind: String in LIST:
		var row: Array = LIST[kind]
		out[kind] = {"name": row[0], "slot": "free", "cost": {kind: 1}, "size": row[2], "small": true, "about": row[1]}
	return out


## Null leaves it to the rules for small things on tables.
static func why_not(on: Base, pos: Vector3) -> Variant:
	return null if on.table_at(pos) != null else CafeTales.STANDS


static func shape(kind: String) -> ArrayMesh:
	return OddLooks.made(kind, _fill.bind(kind))


static func _fill(s: Soft, kind: String) -> void:
	match kind:
		"odd_eggcup": _eggcup(s)
		"odd_house": SnailLooks.house(s)
		"odd_sprat": SpratLooks.weather(s)
		"odd_penguin": _penguin(s)
		"odd_key": TideLooks.key_stand(s)
		"odd_jumper": MarketLooks.jumper(s)
		"odd_fog": MarketLooks.fog(s)
		"odd_metre": MarketLooks.metre(s)
		"odd_clock": MarketLooks.clock(s)
		"odd_piano": MarketLooks.piano(s)
		"odd_duck": WhaleLooks.duck(s)


static func build(k: MeshKit, kind: String) -> bool:
	if not has(kind):
		return false
	var a := shape(kind).surface_get_arrays(0)
	k.verts.append_array(a[Mesh.ARRAY_VERTEX])
	k.norms.append_array(a[Mesh.ARRAY_NORMAL])
	k.cols.append_array(a[Mesh.ARRAY_COLOR])
	return true


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var size: Vector3 = LIST[p.kind][2]
	base._block(body, Vector3(0, size.y * 0.5, 0), size * Vector3(0.96, 0.98, 0.96))
	if Net.dedicated:
		return
	var on := Node3D.new()
	root.add_child(on)
	p.parts["odd"] = on
	base._mesh(on, shape(p.kind), Critter.felt())


static func hands(h: Hands, p: Base.Piece, go: bool) -> bool:
	h.prompt = "E  %s\n%s" % [LIST[p.kind][3], LIST[p.kind][1]]
	if go:
		h.player.swing()
		_touch(h, p)
	return not h.player.building() or go


## Only for whoever touches it: a small thing on a table.
static func _touch(h: Hands, p: Base.Piece) -> void:
	var on: Node3D = p.parts.get("odd")
	if on == null:
		return
	var t := on.create_tween()
	t.tween_property(on, "scale", Vector3(1.08, 0.90, 1.08), 0.07)
	t.tween_property(on, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var at := on.global_position + Vector3.UP * 0.2
	match p.kind:
		"odd_eggcup":
			Sfx.play_at("pickup", at, -12.0, 1.4, 12.0)
			h._say("No egg")
		"odd_house":
			Sfx.play_at("knock", at, -10.0, 1.5, 16.0)
			h._say("Nobody opens")
		"odd_sprat":
			Sfx.play_at("squeak", at, -14.0, 1.3, 12.0)
			h._say(SpratDay.forecast())
		"odd_penguin":
			Sfx.play_at("wind_key", at, -12.0, 1.4, 14.0)
			for i in 12:
				t.tween_property(on, "rotation", Vector3(0, i * TAU / 12.0 + TAU / 24.0, 0.16 if i % 2 else -0.16), 0.22)
			t.tween_property(on, "rotation", Vector3(0, TAU, 0), 0.2)
			t.tween_callback(func() -> void: on.rotation = Vector3.ZERO)
		"odd_key":
			Sfx.play_at("fit_click", at, -10.0, 0.8, 14.0)
			t.tween_property(on, "rotation:y", PI, 0.5)
			t.tween_property(on, "rotation:y", 0.0, 0.5)
			h._say("Nothing opens here")
		"odd_jumper":
			Sfx.play_at("brush", at, -12.0, 1.0, 12.0)
			h._say("One, two, three")
		"odd_fog":
			Sfx.play_at("jar_fill", at, -12.0, 0.8, 12.0)
			h._say("It has got a bit thinner")
		"odd_metre":
			Sfx.play_at("click", at, -10.0, 0.8, 12.0)
			h._say("One metre. Or 94")
		"odd_clock":
			Sfx.play_at("tick", at, -8.0, 0.9, 12.0)
			h._say("Midnight")
		"odd_duck":
			Sfx.play_at("squeak", at, -6.0, 1.5, 18.0)
		"odd_piano":
			for i in 5:
				t.tween_callback(CafeTokens.sound.bind("table_key", at, -6.0, pow(2.0, [0, 4, 7, 4, 12][i] / 12.0), 22.0))
				t.tween_interval(0.19)


# ------------------------------------------------------------------ shapes

## It looks along +Z, like everything on a table does.
static func _penguin(s: Soft) -> void:
	for part: Array in [[CrateLooks.penguin(), Vector3.ZERO], [CrateLooks.key(), CrateLooks.KEY]]:
		var a: Array = (part[0] as ArrayMesh).surface_get_arrays(0)
		s.add([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL]], Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * Transform3D(Basis.IDENTITY, part[1]), Color.WHITE)
		var paint: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i in paint.size():
			s.cols[s.cols.size() - paint.size() + i] = paint[i]


static func _eggcup(s: Soft) -> void:
	OddLooks._cup(s, 1.75)
	s.ball(Vector3(0, 0.205, 0), Vector3(0.080, 0.075, 0.080), Color("e8b98d"), Basis.IDENTITY, 10)
	# A knitted hat, with a rim and a bobble.
	TokenLooks.turn(s, Vector3(0, 0.205, 0), [[-0.006, 0.086], [0.0, 0.098], [0.022, 0.100], [0.034, 0.092], [0.060, 0.084], [0.086, 0.062], [0.102, 0.030], [0.106, 0.0]], func(i: int, _j: int) -> Color: return OddLooks.CREAM if i < 3 else (OddLooks.RED if i % 2 else OddLooks.TEAL), 22)
	s.ball(Vector3(0, 0.322, 0), Vector3.ONE * 0.026, OddLooks.CREAM, Basis.IDENTITY, 7)
