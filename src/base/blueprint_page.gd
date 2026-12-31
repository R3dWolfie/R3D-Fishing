class_name BlueprintPage
extends FromAbove
## The drawing board: our home from above on blue paper. Pick a piece, draw with the mouse, and it stands
## in the world as a blue ghost until somebody builds it. Opened with R and a hammer with nothing chosen.

const PAPER := Color(0.05, 0.20, 0.48, 0.46)
const LINE := Color(0.86, 0.94, 1.0)
const ERASE := "erase"
const SENDS := 0.15

static var tool := ""

var panels: Panels
var _stroke := 0                      # 1 draws, -1 rubs out
var _add := {}
var _gone: Array = []
var _since := 0.0
var _cost: Label
var _buttons := {}
var _sure := false


static func fill(panels_: Panels) -> void:
	var me := panels_.world.me
	var col := panels_._window("Blueprint")
	col.add_theme_constant_override("separation", 6)
	var page := BlueprintPage.new()
	page.panels = panels_
	page.world = panels_.world
	page.far = 70.0
	page.tall = 24.0
	var row := UiKit.row(col)
	row.add_theme_constant_override("separation", 5)
	if tool == "":
		tool = "pod" if me.global_position.y < -0.9 else "floor"
	for kind: String in Blueprint.TOOLS + [ERASE]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(62, 54) if kind != ERASE else Vector2(92, 54)
		if kind == ERASE:
			b.text = "Rub out"
			b.add_theme_font_size_override("font_size", 20)
			for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(state, UiKit.INK)
		else:
			var pic := panels_.icons.rect("piece:" + kind, 46)
			pic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			b.add_child(pic)
			pic.modulate.a = 1.0 if Ideas.has(Ideas.for_piece(kind)) else 0.45
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(page.choose.bind(kind))
		page._buttons[kind] = b
		row.add_child(b)
	page.open_in(col, me.global_position, 832.0, 306.0)
	var under := UiKit.row(col)
	page._cost = UiKit.label("", 20, UiKit.INK, false)
	page._cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page._cost.clip_text = true
	under.add_child(page._cost)
	for one: Array in [["Floor up", func(_b: Button) -> void: page.climb(1)], ["Floor down", func(_b: Button) -> void: page.climb(-1)],
			["Clear", func(b: Button) -> void: page.clear(b)]]:
		var b := UiKit.button(one[0], UiKit.SEA if one[0] != "Clear" else UiKit.CORAL)
		b.pressed.connect((one[1] as Callable).bind(b))
		under.add_child(b)
	page.choose(tool)


func choose(kind: String) -> void:
	tool = kind
	for k: String in _buttons:
		var on := k == kind
		for state: String in ["normal", "hover", "pressed"]:
			(_buttons[k] as Button).add_theme_stylebox_override(state, UiKit.box(Color("cfe3ff") if on else Color("ece0bd"), Color("2f6fd0") if on else Color("c9b78c")))
	if kind == ERASE:
		panels._tell("Rubs out what's planned. What already stands stays")
	else:
		var need := Ideas.for_piece(kind)
		panels._tell("%s: %s each%s. Draw with the left button, right button moves, wheel zooms" % [Pieces.LIST[kind].name, Blueprint.words(Pieces.cost_of(kind, mini(level, 0))), "" if Ideas.has(need) else ". Needs an idea from the shop"])


func clear(b: Button) -> void:
	if world.blueprint.marks.is_empty():
		return
	if not _sure:
		_sure = true
		b.text = "Really?"
		return
	_sure = false
	b.text = "Clear"
	var all: Array = world.blueprint.marks.keys()
	while not all.is_empty():
		world.blueprint.ask({}, all.slice(0, Blueprint.AT_ONCE))
		all = all.slice(Blueprint.AT_ONCE)


func _may(storey: int) -> bool:
	return storey >= -8 and storey <= Base.TOP_LEVEL


func climb(by: int) -> void:
	super(by)
	choose(tool)


## The place in the plan under the mouse for that piece.
func key_under(at: Vector2, kind: String) -> Vector4i:
	var c := cell_under(at)
	match Blueprint.slot_of(kind):
		0: return Base.key(c, 0)
		1: return Base.key(c + Vector3i.UP if kind == "roof" else c, 1)
	return edge_under(at)


func edge_under(at: Vector2) -> Vector4i:
	var c := cell_under(at)
	var off := to_world(at) - Vector2(c.x, c.z) * Pieces.CELL
	if absf(off.x) > absf(off.y):
		return Base.edge_key(c, 0 if off.x > 0.0 else 2)
	return Base.edge_key(c, 1 if off.y > 0.0 else 3)


func _press(at: Vector2) -> void:
	_stroke = -1
	if tool != ERASE:
		var key := key_under(at, tool)
		var there: Array = world.blueprint.marks.get(key, ["", 0])
		_stroke = -1 if there[0] == tool else 1
		if _stroke > 0:
			var why := world.blueprint.why_not(tool, key)
			if why:
				panels._try(why)
	_stroke_at(at)


func _drag(at: Vector2) -> void:
	_stroke_at(at)


func _let_go() -> void:
	_send()
	_stroke = 0


func _stroke_at(at: Vector2) -> void:
	var plan := world.blueprint
	if tool == ERASE:
		var c := cell_under(at)
		var near := edge_under(at)
		var keys: Array = [Base.key(c, 0), Base.key(c, 1), Base.key(c + Vector3i.UP, 1)]
		if _edge_line(near)[0].lerp(_edge_line(near)[1], 0.5).distance_to(at) < 0.75 * metre():
			keys = [near]
		for key: Vector4i in keys:
			_rub(key)
		return
	var key := key_under(at, tool)
	if _stroke < 0:
		_rub(key)
		return
	if plan.marks.get(key, ["", 0])[0] == tool or not plan.why_not(tool, key).is_empty() or plan.marks.size() >= Blueprint.MOST:
		return
	if tool == ReefHome.DOME:
		for other: Vector4i in Base.slot_keys(tool, Blueprint.cell_of(key), 0):
			_rub(other)
	_gone.erase(key)
	_add[key] = [tool, 1]
	plan._change({key: _add[key]}, [])
	Sfx.play("click", -14.0, 1.2)


func _rub(key: Vector4i) -> void:
	if world.blueprint.marks.has(key):
		_add.erase(key)
		_gone.append(key)
		world.blueprint._change({}, [key])
		Sfx.play("click", -14.0, 0.85)


func _send() -> void:
	if (_add.is_empty() and _gone.is_empty()) or not Net.active:
		return
	world.blueprint.ask(_add, _gone)
	_add = {}
	_gone = []
	_since = 0.0


func _exit_tree() -> void:
	_send()


func _process(delta: float) -> void:
	_since += delta
	if _since > SENDS:
		_send()
	var plan := world.blueprint
	if plan.marks.is_empty():
		_cost.text = "Nothing planned yet"
	else:
		var need := plan.cost()
		var near := world.base.stock_near(world.me.global_position)
		var parts := PackedStringArray()
		for item: String in need:
			parts.append("%d of %d %s" % [mini(Save.count(item) + int(near.get(item, 0)), need[item]), need[item], Items.name_of(item).to_lower()])
		_cost.text = "%d pieces.  %s" % [plan.marks.size(), ", ".join(parts)]
	queue_redraw()


func _edge_line(key: Vector4i) -> Array[Vector2]:
	var x := key.x * Pieces.CELL
	var z := key.z * Pieces.CELL
	if key.w == 2:
		return [to_screen(x + 1.5, z - 1.5), to_screen(x + 1.5, z + 1.5)]
	return [to_screen(x - 1.5, z + 1.5), to_screen(x + 1.5, z + 1.5)]


func _draw() -> void:
	super()
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var one := Pieces.CELL * metre()
	var first := cell_under(Vector2.ZERO)
	var last := cell_under(size)
	for x in range(first.x - 1, last.x + 1):
		var at := to_screen((x + 0.5) * Pieces.CELL, 0).x
		draw_line(Vector2(at, 0), Vector2(at, size.y), Color(LINE, 0.13), 1.0)
	for z in range(first.z - 1, last.z + 1):
		var at := to_screen(0, (z + 0.5) * Pieces.CELL).y
		draw_line(Vector2(0, at), Vector2(size.x, at), Color(LINE, 0.13), 1.0)
	var marks := world.blueprint.marks
	for key: Vector4i in marks:           # a hint of the storeys over and under this one
		var kind: String = marks[key][0]
		if key.w < 2 and kind != "roof" and absi(key.y - level) == 1:
			if kind == ReefHome.DOME:
				draw_arc(square_rect(Blueprint.cell_of(key)).get_center(), one * 1.46, 0, TAU, 32, Color(LINE, 0.28), 1.0)
			else:
				draw_rect(square_rect(Blueprint.cell_of(key)).grow(-one * 0.08), Color(LINE, 0.28), false, 1.0)
	for pass_ in 2:                       # floors and rooms first, walls on top of them
		for key: Vector4i in marks:
			var kind: String = marks[key][0]
			var storey := key.y - 1 if kind == "roof" else key.y
			if storey == level and (key.w >= 2) == (pass_ == 1):
				_mark(kind, key, 0.92)
	if over.x >= 0.0:
		if tool == ERASE:
			draw_circle(over, 0.35 * one * 0.5, Color(1, 0.6, 0.5, 0.35))
		else:
			_mark(tool, key_under(over, tool), 0.45)
	for p: Player in world.players.values():
		if CafeSite.square(p.global_position).y == level and not p.swimming or p == world.me:
			var at := to_screen(p.global_position.x, p.global_position.z)
			draw_circle(at, 6.5, INK)
			draw_circle(at, 4.5, FriendView.color(p.id))


## One planned piece as somebody would draw it on paper.
func _mark(kind: String, key: Vector4i, strong: float) -> void:
	var ink := Color(LINE, strong)
	if key.w >= 2:
		var line := _edge_line(key)
		var a := line[0]
		var b := line[1]
		var side := (b - a).normalized().orthogonal()
		match kind:
			"window":
				for off: float in [-2.5, 2.5]:
					draw_line(a + side * off, b + side * off, ink, 1.6)
			"door":
				draw_line(a, a.lerp(b, 0.25), ink, 4.0)
				draw_line(a.lerp(b, 0.75), b, ink, 4.0)
				draw_arc(a.lerp(b, 0.25), a.distance_to(b) * 0.5, (b - a).angle(), (b - a).angle() + PI * 0.5, 10, ink, 1.5)
			_:
				draw_line(a, b, ink, 5.0)
		return
	var r := square_rect(Blueprint.cell_of(key))
	match kind:
		"floor":
			draw_rect(r.grow(-1.0), Color(0.45, 0.72, 1.0, 0.42 * strong))
			draw_rect(r.grow(-1.0), ink, false, 1.5)
		"pod":
			draw_rect(r.grow(-1.0), Color(0.40, 0.86, 1.0, 0.46 * strong))
			draw_rect(r.grow(-2.0), ink, false, 2.0)
		"glass_tunnel":
			draw_rect(r.grow(-1.0), Color(0.40, 0.86, 1.0, 0.30 * strong))
			draw_arc(r.get_center(), r.size.x * 0.44, 0, TAU, 28, ink, 2.0)
		"big_dome":
			draw_circle(r.get_center(), r.size.x * 1.46, Color(0.40, 0.86, 1.0, 0.46 * strong))
			draw_arc(r.get_center(), r.size.x * 1.46, 0, TAU, 40, ink, 2.5)
		"roof":
			draw_rect(r.grow(-4.0), ink, false, 1.2)
			draw_line(r.position + Vector2(4, 4), r.end - Vector2(4, 4), Color(ink, 0.6 * strong), 1.2)
			draw_line(Vector2(r.end.x - 4, r.position.y + 4), Vector2(r.position.x + 4, r.end.y - 4), Color(ink, 0.6 * strong), 1.2)
		"stairs":
			for i in 5:
				var y := r.position.y + r.size.y * (0.14 + 0.18 * i)
				draw_line(Vector2(r.position.x + r.size.x * 0.2, y), Vector2(r.end.x - r.size.x * 0.2, y), ink, 2.0)
		"hatch":
			draw_rect(r.grow(-r.size.x * 0.24), ink, false, 2.5)
