class_name OwnPage
## The cookbook: a picture for every dish somebody here thought of, and the page of one of them
## with its name to write in. At the foot, how many recipes are found and that there's always one
## more. The only window there is for them, and nobody has to open it.

const KIND := "own_dish"
const SLOT := 108.0


static func fill(panels: Panels) -> void:
	var own := panels.world.base.kitchen.own
	own.watch(panels)
	var all := OwnBook.keys()
	var holding := OwnDish.key_in(panels.world.me.held_item)
	var fresh := not holding.is_empty() and not OwnDish.pages.has(holding)
	if own.page.is_empty() or not OwnDish.is_key(own.page):
		own.page = holding if fresh else (all[0] if not all.is_empty() else "")
	var middle := panels._window("The cookbook", "%d of %d pages" % [all.size(), OwnBook.PAGES])
	var both := UiKit.row(middle, 22)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	both.add_child(grid)
	for i in OwnBook.PAGES:
		var key: String = all[i] if i < all.size() else ""
		var slot := panels._slot("", 0, Callable(), SLOT)
		if not key.is_empty():
			slot.disabled = false
			var pic := _picture(panels, key, SLOT - 6.0)
			pic.position = Vector2(3, 3)
			slot.add_child(pic)
			slot.mouse_entered.connect(func() -> void: panels._tell("%s, thought of by %s" % [OwnDish.title(key), OwnDish.pages.get(key, {}).get("by", "somebody")]))
			slot.pressed.connect(func() -> void:
				own.page = key
				panels._show())
			if key == own.page:
				slot.add_theme_stylebox_override("normal", UiKit.box(Color("fff6dc"), UiKit.GOLD))
		grid.add_child(slot)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 7)
	both.add_child(right)
	if own.page.is_empty():
		_line(right, "No dish of your own yet", 27)
		_line(right, "Put what you like into a pan or a pot, and it gets a page here")
		panels._tell(_found())
		return
	var full: bool = fresh and all.size() >= OwnBook.PAGES
	_one(panels, right, own.page if not fresh or OwnDish.pages.has(own.page) else holding, holding if fresh else "")
	panels._tell("The cookbook is full. Click the page %s may have" % OwnDish.title(holding).to_lower() if full and own.page == holding else _found())


## There's always one more to look for.
static func _found() -> String:
	var all := Cookbook.on_stove()
	var found := all.filter(func(key: String) -> bool: return Save.kitchen_learned.has(key)).size()
	var baked := Baking.BAKES.keys().filter(func(key: String) -> bool: return Baking.known(key)).size()
	var bakes := " and %d of %d bakes" % [baked, Baking.BAKES.size()] if baked > 0 else ""
	return "%d of %d recipes%s found. Any other mix is a dish of your own" % [found, all.size(), bakes]


## The dish without its stars: how well it's made is up to whoever cooks it.
static func _picture(panels: Panels, key: String, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = panels.icons.texture(Cookbook.meal(key, 3))
	t.custom_minimum_size = Vector2(size, size)
	t.size = t.custom_minimum_size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func _line(col: Control, words: String, size := 21, tone := UiKit.INK) -> Label:
	var l := UiKit.label(words, size, tone, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(l)
	return l


static func _one(panels: Panels, col: VBoxContainer, key: String, waiting: String) -> void:
	var own := panels.world.base.kitchen.own
	var row: Dictionary = OwnDish.pages.get(key, {})
	var top := UiKit.row(col, 12)
	top.add_child(_picture(panels, key, 132.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 3)
	top.add_child(words)
	_line(words, OwnDish.title(key), 27)
	if not row.is_empty():
		_line(words, "%s thought of it" % row.by, 20, UiKit.SEA.darkened(0.3))
	_line(col, "%s: %s" % [OwnDish.FORMS[OwnDish.vessel(key)], OwnDish.made_of(key)])
	_line(col, "%s. %s" % [OwnDish.tastes_of(key), OwnDish.LIKES[OwnDish.like(key)]], 20, UiKit.INK.lightened(0.12))
	_line(col, "Guests pay about $%d" % CafeMenu.price(key, 1), 20, UiKit.INK.lightened(0.12))
	if key == waiting:
		if OwnDish.pages.size() < OwnBook.PAGES:
			var add := UiKit.button("Write it in")
			add.pressed.connect(func() -> void: own.ask("write", key))
			col.add_child(add)
		return
	if own.may(Net.my_id(), key):
		var write := func(text: String) -> void:
			own.ask("name", key, text)
			Sfx.play("brush", -8.0, 1.5)
			panels.close()
		panels._write_field(col, row.get("name", ""), OwnDish.row(key)[0], OwnDish.NAME_MOST, "Name it", write)
	if not waiting.is_empty() and OwnDish.pages.size() >= OwnBook.PAGES and own.may(Net.my_id(), key):
		var swap := UiKit.button("Let it go for %s" % OwnDish.title(waiting).to_lower(), Color("8a6a5c"))
		swap.add_theme_font_size_override("font_size", 20)
		swap.pressed.connect(func() -> void:
			own.page = waiting
			own.ask("write", waiting, key))
		col.add_child(swap)
	var stove: Base.Piece = panels.world.base.pieces.get(own.stove)
	if own.stove > 0 and stove != null and OwnDish.vessel(key) in ["pan", "pot"]:
		var show := UiKit.button("On the stove's card")
		show.pressed.connect(func() -> void:
			panels.world.base.kitchen.work(stove, "card", "card", 0.0, key)
			panels.world.me.hands.cooking._guide = stove.id
			panels.close())
		col.add_child(show)
