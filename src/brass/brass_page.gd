class_name BrassPage
extends RefCounted
## The window for making something by hand: what, and for wooden things a flower for its colour. The printer's
## window, with what this machine can make.

const KIND := "made_by_hand"

static var _model := {BrassData.LATHE: "top", BrassData.ROUTER: "rocker"}
static var _flower := PrintData.PLAIN


static func fill(p: Panels) -> void:
	var at: Base.Piece = p.world.base.pieces.get(p.id)
	if not BrassData.is_bench(at) or not BrassWork.job(at).is_empty():
		p.close()
		return
	var model: String = _model[at.kind]
	var col := p._window("By hand", "$%d" % Save.money)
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
	var stock := p.world.base.stock_near(p.world.me.global_position)
	var have := func(item: String) -> int: return Save.count(item) + int(stock.get(item, 0))
	_things(p, left, at, model)
	if not BrassData.metal(model):
		left.add_child(UiKit.label("A flower gives it a colour", 17, UiKit.INK, false))
		var row := UiKit.row(left, 6)
		for c: String in PrintData.COLORS:
			var dot := PrintPage.Dot.new()
			dot.flower = c
			dot.many = have.call(c) if c != PrintData.PLAIN else -1
			dot.on = _flower == c
			dot.name = "Paint_" + c
			dot.custom_minimum_size = Vector2(43, 43)
			dot.pressed.connect(func() -> void:
				_flower = c
				p._show())
			row.add_child(dot)
	_order(p, right, at, model, have)


static func _things(p: Panels, left: VBoxContainer, at: Base.Piece, chosen: String) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	left.add_child(grid)
	var asked := {}
	var shop := p.world.print_shop.counter()
	if shop != null:
		for s: Dictionary in PrintShopData.slips(shop) + [PrintShopData.big(shop)]:
			asked[s.get("model", "")] = true
	for model: String in BrassData.at(at.kind):
		var b := UiKit.button("", UiKit.SEA if model == chosen else (Color("c08a35") if asked.has(model) else Color("a98c74")))      # somebody wants this one
		b.custom_minimum_size = Vector2(117, 104)
		b.name = "Thing_" + model
		var inside := VBoxContainer.new()
		inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		inside.add_theme_constant_override("separation", -2)
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
		b.add_child(inside)
		var icon: TextureRect = p.icons.rect(PrintData.id(model, 1, [PrintData.PLAIN]), 66)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inside.add_child(icon)
		var name_ := UiKit.label(BrassData.THINGS[model].name, 15, Color("fff6e2"), false)
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_child(name_)
		b.pressed.connect(func() -> void:
			_model[at.kind] = model
			p._show())
		grid.add_child(b)


static func _order(p: Panels, right: VBoxContainer, at: Base.Piece, model: String, have: Callable) -> void:
	var colors := [PrintData.PLAIN if BrassData.metal(model) else _flower]
	var picture := PrintPage.Picture.new()
	picture.show_item(PrintData.id(model, 3, colors))
	right.add_child(picture)
	right.add_child(PrintPage._middle(PrintLooks.title(model, colors), 24))
	var cost := BrassData.cost(at.kind, model, colors)
	var short := cost.keys().filter(func(item: String) -> bool: return have.call(item) < int(cost[item]))
	var parts := PackedStringArray()
	for item: String in cost:
		parts.append("%d %s" % [cost[item], Items.name_of(item).to_lower()])
	right.add_child(PrintPage._middle(", ".join(parts), 17, UiKit.bad() if not short.is_empty() else UiKit.INK.lightened(0.1)))
	var go := UiKit.button("Make it", Color("cf6f5a"))
	go.name = "Go"
	go.disabled = not short.is_empty()
	go.pressed.connect(func() -> void:
		var why := p.world.benches.start(at, model, colors)
		if why:
			p._tell(why)
			Sfx.play("tick", -4.0, 0.6)
			return
		p.close())
	right.add_child(go)
	var wait := p.world.print_shop.counter()
	var words := "You do it yourself, it takes ten seconds" if at.kind == BrassData.LATHE else "You clamp it, the router carves, you brush it clean"
	if wait != null:
		for s: Dictionary in PrintShopData.slips(wait):
			if s.model == model:
				words = "%s asked for %s" % [CafePeople.name_of(s.who), PrintData.words(s.model, s.colors)]
	if not short.is_empty():
		words = "Not enough %s for that" % Items.name_of(short[0]).to_lower()
	elif not at.data.get("queue", []).is_empty():
		words = "What it makes now waits meanwhile"
	p._tell(words)
