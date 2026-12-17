class_name CharacterPage
extends HBoxContainer
## The saved outfit and a separate fitting room.

const STAGE := Color("244b58")
const CARD := Color("eee1bc")
const SELECTED := Color("def1db")
const MUTED := Color("566866")
const SWATCHES := ["Brown", "Red", "Blue", "Leaf", "Purple", "Cream", "Charcoal", "White", "Grey", "Pink",
	"Yellow", "Orange", "Dark brown", "Denim", "Teal", "Mint", "Lavender", "Wine"]


class Portraits extends Node:
	var _pieces := {}
	var _animals := {}
	var _head: SubViewport

	func head(look: Dictionary) -> Texture2D:
		var face := look.duplicate(true)
		face.wear = {}
		if _head == null or _head.get_node("Critter").look != face:
			if _head != null:
				_head.queue_free()
			_head = _draw(face, "head")
		return _head.get_texture()

	func animal(id: String) -> Texture2D:
		if not _animals.has(id):
			_animals[id] = _draw(CharacterPage.animal_look(id), "head")
		return _animals[id].get_texture()

	func piece(id: String) -> Texture2D:
		if not _pieces.has(id):
			var look := Wardrobe.plain()
			look.wear = {}
			var slot := ""
			if not id.is_empty():
				var info: Dictionary = Wardrobe.CLOTHES[id]
				slot = info.slot
				look.wear[slot] = [id, info.dye]
			_pieces[id] = _draw(look, slot)
		return _pieces[id].get_texture()

	func _draw(look: Dictionary, slot: String) -> SubViewport:
		var vp := SubViewport.new()
		vp.size = Vector2i(74, 62)
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		CharacterPage.light(vp)

		var center := 0.84
		var span := 2.1
		var yaw := -0.18
		match slot:
			"head", "hat", "face":
				center = 1.35
				span = 1.07 if slot == "hat" else 0.9
			"neck", "top":
				center = 0.88
				span = 1.2
			"bottom", "feet":
				center = 0.34
				span = 0.85
			"back":
				yaw = PI + 0.45
		CharacterPage.camera(vp, center, span, 0.10)
		var model := Critter.new()
		model.name = "Critter"
		model.fur = Wardrobe.color(look.fur)
		model.look = look
		model.rotation.y = yaw
		vp.add_child(model)
		add_child(vp)
		model.dress(look)
		model.set_process(false)
		return vp


var portraits: Portraits
var tab := "animal"
var _viewport: SubViewport
var _model: Critter
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tray: VBoxContainer
var _tabs := {}
var _cards := {}
var _achievement_rows := {}
var _swatches := {}
var _buy: Button
var _details: Label
var _wallet: Label
var _picked := ""
var _hovered := ""
var _hovering := false
var _dyes := {}
var _card_plain := UiKit.box(CARD, UiKit.INK, 3)
var _card_try := UiKit.box(CARD.lightened(0.12), Color("a86d33"), 3)
var _dragging := false
var _still := 0.0


static func animal_look(id: String) -> Dictionary:
	var def: Dictionary = Wardrobe.ANIMALS[id]
	return {"animal": id, "fur": def.fur, "mark": def.mark, "eyes": 6, "wear": {}}


static func light(vp: SubViewport, background := Color.TRANSPARENT) -> void:
	vp.own_world_3d = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = background
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("eff8ff")
	env.ambient_light_energy = 0.62
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	vp.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0d8")
	sun.light_energy = 1.2
	sun.rotation_degrees = Vector3(-45, -28, 0)
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("accfff")
	fill.light_energy = 0.48
	fill.rotation_degrees = Vector3(-28, 148, 0)
	vp.add_child(fill)


static func camera(vp: SubViewport, center: float, span: float, rise: float) -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = span
	cam.basis = Basis.looking_at(Vector3(0.0, -rise, 5.0))
	cam.position = Vector3(0.0, center + rise, -5.0)
	vp.add_child(cam)


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage()
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 9)
	add_child(right)
	var tabs := UiKit.row(right, 3)
	_add_tab(tabs, "animal", "Animal")
	for slot: String in Wardrobe.SLOTS:
		_add_tab(tabs, slot, Wardrobe.SLOTS[slot])
	_add_tab(tabs, "achievements", "Achievements")
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	right.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 7)
	_scroll.add_child(_list)
	_tray = VBoxContainer.new()
	_tray.add_theme_constant_override("separation", 6)
	right.add_child(_tray)
	select_tab("animal")
	Save.changed.connect(_refresh)
	Save.see_clothes()


func _stage() -> void:
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 282
	left.add_theme_constant_override("separation", 8)
	add_child(left)

	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UiKit.box(STAGE, UiKit.INK, 4))
	left.add_child(frame)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.stretch_shrink = maxi(1, roundi(1.0 / get_viewport().scaling_3d_scale))
	holder.texture_filter = TEXTURE_FILTER_NEAREST
	holder.mouse_default_cursor_shape = CURSOR_DRAG
	holder.gui_input.connect(_turn)
	frame.add_child(holder)
	_viewport = SubViewport.new()
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_viewport)
	light(_viewport, STAGE)
	camera(_viewport, 0.86, 2.73, 0.92)
	var plinth := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.83
	shape.bottom_radius = 0.92
	shape.height = 0.13
	shape.radial_segments = 24
	plinth.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("61938d")
	mat.roughness = 0.95
	plinth.material_override = mat
	plinth.position.y = -0.075
	_viewport.add_child(plinth)
	_model = Critter.new()
	_model.fur = Wardrobe.color(Save.look_of_me.fur)
	_model.look = Save.look_of_me.duplicate(true)
	_model.rotation.y = -0.35
	_viewport.add_child(_model)
	_model.dress(Save.look_of_me)

	var hint := _words("Drag to turn", 18, MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(hint)
	var surprise := UiKit.button("Surprise me")
	surprise.pressed.connect(_surprise)
	left.add_child(surprise)


func _turn(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_still = 1.6
	elif event is InputEventMouseMotion and _dragging:
		_model.rotate_y(event.relative.x * 0.015)


func _process(delta: float) -> void:
	_still = maxf(0.0, _still - delta)
	if not _dragging and _still <= 0.0:
		_model.rotate_y(delta * 0.48)


func _add_tab(parent: Control, id: String, title: String) -> void:
	var b := _button(title, UiKit.SEA, 20, 5)
	b.custom_minimum_size.y = 36
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(select_tab.bind(id))
	_tabs[id] = b
	parent.add_child(b)


func select_tab(id: String) -> void:
	tab = id
	_hovering = false
	_dyes.clear()
	_swatches.clear()
	_cards.clear()
	_achievement_rows.clear()
	UiKit.clear(_list)
	UiKit.clear(_tray)
	_scroll.scroll_vertical = 0
	for key: String in _tabs:
		var b: Button = _tabs[key]
		b.set_pressed_no_signal(key == tab)
	match tab:
		"animal": _animals()
		"achievements": _achievements()
		_: _clothes()
	_refresh()


static func _button(title: String, fill: Color, font_size: int, pad: int) -> Button:
	var b := UiKit.button(title, fill)
	b.toggle_mode = true
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", UiKit.box(fill, UiKit.INK, pad))
	b.add_theme_stylebox_override("hover", UiKit.box(fill.lightened(0.12), UiKit.INK, pad))
	b.add_theme_stylebox_override("pressed", UiKit.box(fill.darkened(0.25), UiKit.GOLD, pad))
	return b


static func _words(title: String, font_size: int, color := UiKit.INK) -> Label:
	var label := UiKit.label(title, font_size, color, false)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _grid(gap: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", gap)
	grid.add_theme_constant_override("v_separation", gap)
	_list.add_child(grid)
	return grid


func _animals() -> void:
	var grid := _grid(7)
	for id: String in Wardrobe.ANIMALS:
		var b := _button(Wardrobe.ANIMALS[id].name, Color("4c7c79"), 22, 7)
		b.custom_minimum_size = Vector2(106, 53)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon = portraits.animal(id)
		b.add_theme_constant_override("icon_max_width", 38)
		b.pressed.connect(_choose_animal.bind(id))
		_cards[id] = {"button": b}
		grid.add_child(b)
	for pair: Array in [["fur", "Fur"], ["mark", "Markings"], ["eyes", "Eyes"]]:
		_color_row(pair[0], pair[1])


func _choose_animal(id: String) -> void:
	if Save.look_of_me.animal != id:
		var look := animal_look(id)
		look.wear = Save.look_of_me.wear.duplicate(true)
		Save.set_look(look)
	_refresh()


func _clothes() -> void:
	_picked = str(Save.look_of_me.wear.get(tab, ["", 0])[0])
	var grid := _grid(7)
	_clothing_card(grid, "")
	for id: String in Wardrobe.CLOTHES:
		if Wardrobe.CLOTHES[id].slot == tab:
			_clothing_card(grid, id)
	_color_row("dye", "Colour")
	var line := UiKit.row(_tray, 8)
	_details = _words("", 17, MUTED)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(_details)
	_wallet = _words("", 19)
	line.add_child(_wallet)
	_buy = UiKit.button("")
	_buy.custom_minimum_size = Vector2(134, 40)
	_buy.add_theme_font_size_override("font_size", 21)
	_buy.pressed.connect(_buy_piece)
	line.add_child(_buy)
	line.custom_minimum_size.y = 40


func _clothing_card(grid: GridContainer, id: String) -> void:
	var piece: Dictionary = Wardrobe.CLOTHES.get(id, {})
	var title: String = piece.get("name", "Nothing")
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(124, 110)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiKit.box(Color.TRANSPARENT, Color.TRANSPARENT, 0))
	grid.add_child(card)

	var b := _button("", CARD, 16, 3)
	b.add_theme_stylebox_override("hover", _card_try)
	b.add_theme_stylebox_override("pressed", UiKit.box(SELECTED, UiKit.good(), 3))
	b.accessibility_name = title
	b.tooltip_text = title
	b.mouse_entered.connect(_try_on.bind(id))
	b.mouse_exited.connect(_stop_trying.bind(id))
	b.pressed.connect(_pick.bind(id))
	card.add_child(b)

	var margin := MarginContainer.new()
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 7)
	card.add_child(margin)
	var content := VBoxContainer.new()
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 0)
	margin.add_child(content)
	var picture := TextureRect.new()
	picture.texture = portraits.piece(id)
	picture.custom_minimum_size.y = 50
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_child(picture)
	var name_label := _words(title, 18)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(name_label)
	var status := _words("", 15, MUTED)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(status)
	_cards[id] = {"button": b, "card": card, "status": status, "title": title}


func _try_on(id: String) -> void:
	_hovered = id
	_hovering = true
	_refresh_fitting()


func _stop_trying(id: String) -> void:
	if _hovering and _hovered == id:
		_hovering = false
		_refresh_fitting()


func _pick(id: String) -> void:
	_picked = id
	if Save.can_wear(id):
		Save.set_look(_with_piece(id))
	_refresh()


func _buy_piece() -> void:
	var id := _picked
	if Save.buy_clothes(id, _dye(id)):
		_refresh()


func _dye(id: String) -> int:
	var worn: Array = Save.look_of_me.wear.get(tab, [])
	var base: int = worn[1] if not worn.is_empty() and worn[0] == id else Wardrobe.CLOTHES.get(id, {}).get("dye", 0)
	return _dyes.get(id, base)


func _with_piece(id: String) -> Dictionary:
	var look := Save.look_of_me.duplicate(true)
	if id.is_empty():
		look.wear.erase(tab)
	else:
		look.wear[tab] = [id, _dye(id)]
	return look


func _color_row(key: String, title: String) -> void:
	var row := UiKit.row(_tray, 3)
	var name_label := _words(title, 18)
	name_label.custom_minimum_size.x = 72
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	var buttons: Array[Button] = []
	for i in Wardrobe.COLORS.size():
		var fill := Wardrobe.color(i)
		var b := _button("", fill, 18, 0)
		b.custom_minimum_size = Vector2(23, 25)
		b.tooltip_text = SWATCHES[i]
		b.accessibility_name = SWATCHES[i]
		var frame := UiKit.box(fill, UiKit.INK, 0)
		frame.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", frame)
		b.add_theme_stylebox_override("pressed", UiKit.box(fill, UiKit.INK, 0))
		var ink := UiKit.INK if fill.get_luminance() > 0.35 else Color.WHITE
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, ink)
		b.pressed.connect(_color.bind(key, i))
		row.add_child(b)
		buttons.append(b)
	_swatches[key] = buttons


func _color(key: String, index: int) -> void:
	if key == "dye":
		var id := _hovered if _hovering else _picked
		if not id.is_empty():
			_dyes[id] = index
			var worn: Array = Save.look_of_me.wear.get(tab, ["", 0])
			if worn[0] == id:
				Save.set_look(_with_piece(id))
	else:
		var look := Save.look_of_me.duplicate(true)
		look[key] = index
		Save.set_look(look)
	_refresh()


func _show_color(key: String, chosen: int) -> void:
	for i in Wardrobe.COLORS.size():
		var b: Button = _swatches[key][i]
		b.disabled = chosen < 0
		b.text = "✓" if i == chosen else ""
		b.set_pressed_no_signal(i == chosen)


func _achievements() -> void:
	for id: String in Wardrobe.TROPHIES:
		var info: Dictionary = Wardrobe.TROPHIES[id]
		var card := PanelContainer.new()
		_list.add_child(card)
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 1)
		var heading := UiKit.row(body, 6)
		card.add_child(body)
		var title := _words(info.name, 22)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(title)
		var count := _words("", 18)
		heading.add_child(count)
		body.add_child(_words(info.about, 18))
		var bar := ProgressBar.new()
		bar.custom_minimum_size.y = 9
		bar.max_value = info.goal
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", UiKit.box(Color("d4c5a0"), Color.TRANSPARENT, 0))
		body.add_child(bar)
		var names := PackedStringArray()
		for piece: String in Wardrobe.rewards(id):
			names.append(Wardrobe.CLOTHES[piece].name)
		body.add_child(_words("Wear " + ", ".join(names), 17, MUTED))
		_achievement_rows[id] = {"card": card, "title": title, "count": count, "bar": bar}


func _refresh() -> void:
	match tab:
		"animal":
			for id: String in _cards:
				_cards[id].button.set_pressed_no_signal(id == Save.look_of_me.animal)
			for key: String in _swatches:
				_show_color(key, Save.look_of_me[key])
			_show(Save.look_of_me)
		"achievements":
			_refresh_achievements()
			_show(Save.look_of_me)
		_:
			for id: String in _cards:
				var row: Dictionary = _cards[id]
				var piece: Dictionary = Wardrobe.CLOTHES.get(id, {})
				var worn: Array = Save.look_of_me.wear.get(tab, ["", 0])
				row.button.set_pressed_no_signal(worn[0] == id)
				row.status.text = ""
				if not Save.can_wear(id):
					if piece.has("price"):
						row.status.text = "$%d" % piece.price
					else:
						var trophy: Dictionary = Wardrobe.TROPHIES[piece.trophy]
						row.status.text = "%s\n%s" % [trophy.about, _progress(trophy)]
						row.button.tooltip_text = "%s\n%s" % [row.title, trophy.name]
				row.status.visible = not row.status.text.is_empty()
			_refresh_fitting()


func _refresh_fitting() -> void:
	var preview := _hovered if _hovering else _picked
	_show(_with_piece(preview))
	var worn: Array = Save.look_of_me.wear.get(tab, ["", 0])
	for id: String in _cards:
		var b: Button = _cards[id].button
		b.add_theme_stylebox_override("normal", _card_try if id == preview and id != worn[0] else _card_plain)
	_show_color("dye", _dye(preview) if not preview.is_empty() else -1)
	var piece: Dictionary = Wardrobe.CLOTHES.get(_picked, {})
	var can_buy := piece.has("price") and not Save.can_wear(_picked)
	_wallet.text = "$%d" % Save.money
	_buy.visible = can_buy
	_buy.disabled = not can_buy or Save.money < int(piece.get("price", 0))
	_buy.text = "Buy for $%d" % piece.get("price", 0)
	_details.text = "Trying on %s" % Wardrobe.CLOTHES[preview].name if preview != worn[0] and not preview.is_empty() else ""
	var viewed: Dictionary = Wardrobe.CLOTHES.get(preview, {})
	if not Save.can_wear(preview):
		if viewed.has("trophy"):
			_details.text = Wardrobe.TROPHIES[viewed.trophy].name
		elif can_buy and Save.money < int(piece.price):
			_details.text = "You need $%d more" % (int(piece.price) - Save.money)


func _refresh_achievements() -> void:
	var index := 0
	for id: String in _achievement_rows:
		if Save.trophies.has(id):
			_list.move_child(_achievement_rows[id].card, index)
			index += 1
	for id: String in _achievement_rows:
		var row: Dictionary = _achievement_rows[id]
		var info: Dictionary = Wardrobe.TROPHIES[id]
		var done := Save.trophies.has(id)
		row.title.text = ("✓ " if done else "") + str(info.name)
		row.count.text = "Done" if done else _progress(info)
		row.bar.value = info.goal if done else float(Save.tally.get(info.count, 0))
		row.bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.good(), Color.TRANSPARENT, 0))
		row.card.add_theme_stylebox_override("panel", UiKit.box(SELECTED if done else CARD, UiKit.good() if done else Color.TRANSPARENT, 7))


static func _progress(info: Dictionary) -> String:
	return "%d of %d" % [mini(int(Save.tally.get(info.count, 0)), int(info.goal)), info.goal]


func _show(look: Dictionary) -> void:
	if _model.look != look:
		_model.dress(look)


func _surprise() -> void:
	var animal: String = Wardrobe.ANIMALS.keys().pick_random()
	var look := animal_look(animal)
	for key: String in ["fur", "mark", "eyes"]:
		look[key] = randi_range(0, Wardrobe.COLORS.size() - 1)
	var pool := {}
	for slot: String in Wardrobe.SLOTS:
		pool[slot] = [""]
	for id: String in Wardrobe.CLOTHES:
		if Save.can_wear(id):
			pool[Wardrobe.CLOTHES[id].slot].append(id)
	for slot: String in pool:
		var id: String = pool[slot].pick_random()
		if not id.is_empty():
			look.wear[slot] = [id, randi_range(0, Wardrobe.COLORS.size() - 1)]
	Save.set_look(look)
	select_tab(tab)
