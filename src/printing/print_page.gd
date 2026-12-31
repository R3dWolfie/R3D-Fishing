class_name PrintPage
extends RefCounted
## The one window of the shop's printer: what to print, in which colour, and a better printer for coins.

const KIND := "shop_printer"
const NOTHING := "none"              # no second colour

static var _model := "duck"
static var _colors := [PrintData.PLAIN, NOTHING]


static func fill(p: Panels) -> void:
	var at: Base.Piece = p.world.base.pieces.get(p.id)
	if at == null or not PrintWork.ours(at.kind):
		p.close()
		return
	var lvl := PrintWork.level(at)
	var col := p._window(PrintWork.spec(at).name, "$%d" % Save.money)
	var both := UiKit.row(col, 20)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 492
	left.add_theme_constant_override("separation", 8)
	both.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	both.add_child(right)
	var watch := Watch.new()
	watch.panels = p
	watch.piece = at
	col.add_child(watch)
	if int(PrintData.MODELS[_model].big) > int(PrintData.LEVELS[lvl].most):
		_model = "duck"
	var stock := p.world.base.stock_near(p.world.me.global_position)
	var have := func(item: String) -> int: return Save.count(item) + int(stock.get(item, 0))
	_models(p, left, lvl)
	_paints(p, left, lvl, have)
	_order(p, right, at, lvl, have)
	_better(p, right, at)


static func _models(p: Panels, left: VBoxContainer, lvl: int) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	left.add_child(grid)
	for model: String in PrintData.MODELS:
		if int(PrintData.MODELS[model].big) > int(PrintData.LEVELS[lvl].most):
			continue
		var b := UiKit.button("", UiKit.SEA if model == _model else Color("a98c74"))
		b.custom_minimum_size = Vector2(117, 104 if lvl < 3 else 88)       # three rows of them still fit
		b.name = "Model_" + model
		var inside := VBoxContainer.new()
		inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		inside.add_theme_constant_override("separation", -2)
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
		b.add_child(inside)
		var icon: TextureRect = p.icons.rect(PrintData.id(model, 1, [PrintData.PLAIN]), 66 if lvl < 3 else 54)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inside.add_child(icon)
		var name_ := UiKit.label(PrintData.MODELS[model].name, 15, Color("fff6e2"), false)
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_child(name_)
		b.pressed.connect(func() -> void:
			_model = model
			p._show())
		grid.add_child(b)


## A dot for every flower there is, and one for none. The big printer has a second row.
static func _paints(p: Panels, left: VBoxContainer, lvl: int, have: Callable) -> void:
	for i in int(PrintData.LEVELS[lvl].colors):
		if i == 1:
			left.add_theme_constant_override("separation", 5)
		left.add_child(UiKit.label(["A flower gives it a colour", "And a second one"][i], 17, UiKit.INK, false))
		var row := UiKit.row(left, 6)
		for c: String in ([NOTHING] if i == 1 else []) + PrintData.COLORS.keys():
			var dot := Dot.new()
			dot.flower = c
			dot.many = have.call(c) if not c in [PrintData.PLAIN, NOTHING] else -1
			dot.on = _colors[i] == c
			dot.name = "Paint%d_%s" % [i, c]
			dot.custom_minimum_size = Vector2(43 if lvl < 3 else 39, 43 if lvl < 3 else 39)
			dot.pressed.connect(func() -> void:
				_colors[i] = c
				p._show())
			row.add_child(dot)


static func chosen(lvl: int) -> Array:
	var out := [_colors[0]]
	if int(PrintData.LEVELS[lvl].colors) > 1 and _colors[1] != NOTHING:
		out.append(_colors[1])
	return out


static func _order(p: Panels, right: VBoxContainer, at: Base.Piece, lvl: int, have: Callable) -> void:
	var colors := chosen(lvl)
	var picture := Picture.new()
	picture.show_item(PrintData.id(_model, 3, colors))
	right.add_child(picture)
	right.add_child(_middle(PrintLooks.title(_model, colors), 24))
	var cost := PrintWork.cost(lvl, _model, colors)
	var short := cost.keys().filter(func(item: String) -> bool: return have.call(item) < int(cost[item]))
	var parts := PackedStringArray()
	for item: String in cost:
		parts.append("%d %s" % [cost[item], Items.name_of(item).to_lower()])
	right.add_child(_middle(", ".join(parts), 17, UiKit.bad() if not short.is_empty() else UiKit.INK.lightened(0.1)))
	var job := PrintWork.job(at)
	var go := UiKit.button("Print it", Color("cf6f5a"))
	go.name = "Go"
	go.disabled = not short.is_empty() or not job.is_empty() or PrintWork.sparks(p.world.base, at) <= 0.0
	go.pressed.connect(func() -> void:
		var why := p.world.printers.start(at, _model, colors)
		if why:
			p._tell(why)
			Sfx.play("tick", -4.0, 0.6)
			return
		p.close())
	right.add_child(go)
	var words := "Takes about %d seconds. You have %d filament" % [roundi(PrintWork.seconds(_model, lvl)), have.call("filament")]
	if not job.is_empty():
		words = "It's busy with a %s" % PrintLooks.title(job.model, job.colors).to_lower()
	elif PrintWork.sparks(p.world.base, at) <= 0.0:
		words = "It needs sparks"
	elif not short.is_empty():
		words = "Not enough %s for that" % Items.name_of(short[0]).to_lower()
	p._tell(words)


static func _better(p: Panels, right: VBoxContainer, at: Base.Piece) -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(gap)
	var price := PrintWork.next_price(at)
	if price <= 0:
		return
	var next: Dictionary = PrintData.LEVELS[PrintWork.level(at) + 1]
	right.add_child(_middle(["", "", "Bigger things, and it's faster", "The biggest things, in two colours"][PrintWork.level(at) + 1], 17))
	var b := UiKit.button("%s  $%d" % [next.name, price], Color("7d679c"))
	b.name = "Better"
	b.disabled = Save.money < price
	b.pressed.connect(func() -> void:
		var why := p.world.printers.upgrade(at)
		if why:
			p._tell(why)
		p.close())
	right.add_child(b)


static func _middle(text: String, size: int, color := UiKit.INK) -> Label:
	var l := UiKit.label(text, size, color, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 320
	return l


## Shows the window again when something about the printer changed, but not for every second of a print.
class Watch extends Control:
	var panels: Panels
	var piece: Base.Piece
	var _was := ""

	func _process(_delta: float) -> void:
		var now := "%s %d %s" % [PrintWork.step(piece), PrintWork.level(piece), PrintWork.sparks(panels.world.base, piece) > 0.0]
		if _was and now != _was:
			panels._stale = true
		_was = now


## A drop of colour with how many flowers of it there are.
class Dot extends Button:
	var flower := ""
	var many := -1
	var on := false

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		pressed.connect(func() -> void: Sfx.play("click", -8.0, 1.1))

	func _ready() -> void:
		tooltip_text = "No second colour" if flower == PrintPage.NOTHING else ("As it is" if flower == PrintData.PLAIN else Items.name_of(flower))

	func _draw() -> void:
		var mid := size * 0.5
		var r := size.x * 0.5 - 3.0
		draw_circle(mid, r + 2.0, UiKit.GOLD if on else UiKit.INK)
		if flower == PrintPage.NOTHING:
			draw_circle(mid, r - 1.0, UiKit.PAPER.darkened(0.08))
			draw_line(mid + Vector2(-0.45, 0.45) * r, mid + Vector2(0.45, -0.45) * r, UiKit.INK, 4.0)
			return
		if on:
			draw_circle(mid, r - 1.0, UiKit.INK)
		var c := PrintData.color(flower)
		draw_circle(mid, r - 3.0 if on else r - 1.0, c if many != 0 else c.lerp(UiKit.PAPER, 0.62))
		if many >= 0:
			var words := str(mini(many, 99))
			var wide := UiKit.FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string(UiKit.FONT, mid + Vector2(-wide * 0.5, 7.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiKit.INK if c.get_luminance() > 0.45 or many == 0 else Color("fff6e2"))


## The thing itself, turning slowly.
class Picture extends TextureRect:
	var _vp := SubViewport.new()
	var _mesh := MeshInstance3D.new()

	func _init() -> void:
		custom_minimum_size = Vector2(320, 172)
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vp.size = Vector2i(400, 344)
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.msaa_3d = Viewport.MSAA_4X
		_mesh.material_override = Scenery.material()
		_mesh.material_override.set_shader_parameter("glow_strength", 0.8)
		_vp.add_child(_mesh)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0, 0, 0, 0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color.WHITE
		env.ambient_light_energy = 0.62
		var cam := Camera3D.new()
		cam.name = "Cam"
		cam.environment = env
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_vp.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-42, 32, 0)
		_vp.add_child(sun)
		add_child(_vp)
		texture = _vp.get_texture()

	func show_item(item: String) -> void:
		_mesh.mesh = PrintLooks.mesh(item)
		var box := _mesh.mesh.get_aabb()
		var cam := _vp.get_node("Cam") as Camera3D
		cam.size = maxf(box.size.y * 1.16, Vector2(box.size.x, box.size.z).length() * 0.98)
		var way := Vector3(0, 0.36, 1.0).normalized()
		cam.transform = Transform3D(Basis.looking_at(-way), Vector3(0, box.get_center().y, 0) + way * 5.0)

	func _process(_delta: float) -> void:
		_mesh.rotation.y = sin(Time.get_ticks_msec() * 0.0007) * 0.75 + 0.15
