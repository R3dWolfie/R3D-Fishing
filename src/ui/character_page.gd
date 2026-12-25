class_name CharacterPage
extends HBoxContainer
## The saved outfit and a separate fitting room.

const STAGE := Color("8fc9c4")
const CARD := Color("eee1bc")
const SELECTED := Color("def1db")
const MUTED := Color("566866")
## Which shapes and colours each page about your body has.
const PAGES := {"body": ["body", "pattern", "ears", "tail"], "features": ["eye_style", "mouth", "cheeks"], "hair": ["hair", "horns"]}
const PAINTS := {"animal": ["fur", "mark", "inner"], "body": ["fur", "mark", "inner"], "features": ["eyes", "nose"], "hair": ["hair_color", "horn_color"]}
const TITLES := {"body": "Size", "pattern": "Markings", "ears": "Ears", "tail": "Tail", "eye_style": "Eyes", "mouth": "Mouth", "cheeks": "Cheeks", "hair": "Hair", "horns": "Horns"}


## Takes small pictures of characters, a few each frame, and hangs them up when they're done.
class Portraits extends Node:
	const SIZE := Vector2i(120, 104)
	const BOOTHS := 3
	## Where the camera looks: height, how much of it, and how far you're turned.
	const FRAMES := {
		"head": [1.17, 1.3, -0.3], "hat": [1.32, 1.35, -0.3], "face": [1.08, 1.0, -0.3], "neck": [0.78, 0.85, -0.3], "top": [0.6, 1.0, -0.3],
		"bottom": [0.36, 0.85, -0.3], "hands": [0.55, 1.0, -0.3], "feet": [0.2, 0.62, -0.45], "back": [0.75, 1.5, PI + 0.5], "tail": [0.6, 1.25, PI + 0.7],
		"body": [0.82, 1.75, -0.3], "pattern": [0.82, 1.75, -0.45], "ears": [1.32, 1.4, -0.3], "hair": [1.18, 1.45, -0.45], "horns": [1.3, 1.4, -0.3],
		"eye_style": [1.1, 0.72, -0.2], "mouth": [1.0, 0.62, -0.2], "cheeks": [1.05, 0.8, -0.3],
	}
	var _done := {}
	var _queue: Array = []
	var _booths: Array = []

	## Puts the picture in `property` of `on`, now or in a moment. The old one stays until then.
	func hang(on: Object, property: String, look: Dictionary, frame: String) -> void:
		var key := "%s %s" % [frame, look]
		on.set_meta("portrait", key)
		if _done.has(key):
			on.set(property, _done[key])
			return
		for job: Dictionary in _queue:
			if job.key == key:
				job.walls.append([weakref(on), property])
				return
		_queue.append({"key": key, "look": look.duplicate(true), "frame": frame, "walls": [[weakref(on), property]]})

	func forget() -> void:
		_queue.clear()
		if _done.size() > 300:
			_done.clear()

	func _process(_delta: float) -> void:
		if _queue.is_empty() or DisplayServer.get_name() == "headless":
			return
		if _booths.is_empty():
			for i in BOOTHS:
				_booths.append(_booth())
		for booth: Dictionary in _booths:
			if not booth.busy:
				while not _queue.is_empty():
					var job: Dictionary = _queue.pop_front()
					if job.walls.any(func(w: Array) -> bool: return _wanted(w, job.key)):
						_take(booth, job)
						break

	func _wanted(wall: Array, key: String) -> bool:
		var on: Object = wall[0].get_ref()
		return on != null and on.get_meta("portrait", "") == key

	func _booth() -> Dictionary:
		var vp := SubViewport.new()
		vp.size = SIZE
		vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it would glide from pose to pose
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		CharacterPage.light(vp)
		var cam := CharacterPage.camera(vp, 1.0, 1.0, 0.1)
		var model := Critter.new()
		vp.add_child(model)
		add_child(vp)
		model.set_process(false)
		return {"view": vp, "cam": cam, "model": model, "busy": false}

	func _take(booth: Dictionary, job: Dictionary) -> void:
		booth.busy = true
		var at: Array = FRAMES[job.frame]
		booth.cam.size = at[1]
		booth.cam.position.y = at[0] + 0.1
		booth.model.rotation.y = at[2]
		booth.model.dress(job.look)
		booth.view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var picture: Image = booth.view.get_texture().get_image()
		booth.busy = false
		if picture == null or picture.is_empty():
			return
		_done[job.key] = ImageTexture.create_from_image(picture)
		for wall: Array in job.walls:
			if _wanted(wall, job.key):
				wall[0].get_ref().set(wall[1], _done[job.key])


var portraits: Portraits
var tab := "animal"
var _viewport: SubViewport
var _model: Critter
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tray: VBoxContainer
var _tabs := {}
var _dots := {}              # on the tabs with something new behind them
var _cards := {}
var _swatches: Array[Button] = []
var _paints := {}            # which colour -> its button
var _paint := "fur"
var _buy: Button
var _details: Label
var _wallet: Label
var _voice: HSlider
var _picked := ""
var _hovered := ""
var _hovering := false
var _dyes := {}
var _card_plain := UiKit.box(CARD, UiKit.INK, 3)
var _card_try := UiKit.box(CARD.lightened(0.12), Color("a86d33"), 3)
var _dragging := false
var _still := 0.0
var _redraw := -1.0
var _fresh: Array = []       # new pieces on this tab that haven't been in sight yet
var _settle := 0.0


static func animal_look(id: String) -> Dictionary:
	return Wardrobe.of_animal(id)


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


static func camera(vp: SubViewport, center: float, span: float, rise: float) -> Camera3D:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = span
	cam.basis = Basis.looking_at(Vector3(0.0, -rise, 5.0))
	cam.position = Vector3(0.0, center + rise, -5.0)
	vp.add_child(cam)
	return cam


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage()
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	add_child(right)
	var you := UiKit.row(right, 4)
	for pair: Array in [["animal", "Animal"], ["body", "Body"], ["features", "Face"], ["hair", "Hair"]]:
		_add_tab(you, pair[0], pair[1])
	var clothes := UiKit.row(right, 4)
	for slot: String in Wardrobe.SLOTS:
		_add_tab(clothes, slot, Wardrobe.SLOTS[slot], Color("8a6a5c"))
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
	portraits.forget()
	select_tab("animal")
	Save.changed.connect(_refresh)


## A gold dot on a corner of what's new, the same one as on the Character button.
static func new_dot(on: Control) -> Label:
	var dot := UiKit.label("", 16, UiKit.INK, false)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var circle := UiKit.box(UiKit.GOLD, UiKit.INK, 0)
	circle.set_border_width_all(2)
	circle.set_corner_radius_all(12)
	dot.add_theme_stylebox_override("normal", circle)
	on.add_child(dot)
	dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -23
	dot.offset_top = -5
	dot.offset_right = 1
	dot.offset_bottom = 19
	return dot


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
	_viewport.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_viewport)
	light(_viewport, STAGE)
	camera(_viewport, 0.92, 2.5, 0.8)
	var plinth := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.83
	shape.bottom_radius = 0.92
	shape.height = 0.13
	shape.radial_segments = 24
	plinth.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("f0dcae")
	mat.roughness = 0.95
	plinth.material_override = mat
	plinth.position.y = -0.075
	_viewport.add_child(plinth)
	_model = Critter.new()
	_model.look = Save.look_of_me.duplicate(true)
	_model.rotation.y = -0.35
	_viewport.add_child(_model)

	var hint := _words("Drag to turn", 18, MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(hint)
	var row := UiKit.row(left, 6)
	for pair: Array in [["Surprise me", _surprise], ["Start over", _start_over]]:
		var b := UiKit.button(pair[0], UiKit.SEA if pair[1] == _surprise else Color("8a6a5c"))
		b.add_theme_font_size_override("font_size", 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(pair[1])
		row.add_child(b)


func _turn(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_still = 1.6
	elif event is InputEventMouseMotion and _dragging:
		_model.rotate_y(event.relative.x * 0.015)


func _process(delta: float) -> void:
	_still = maxf(0.0, _still - delta)
	if not _dragging and _still <= 0.0:
		_model.rotate_y(delta * 0.4)
	_model.be_still(0.5)                   # turned by hand, all of them at once
	_settle -= delta
	if not _fresh.is_empty() and _settle <= 0.0:
		_see()
	if _redraw > 0.0:
		_redraw -= delta
		if _redraw <= 0.0:
			_draw_cards()


## New pieces count as seen once their card has been in sight. It keeps its mark until you leave the tab.
func _see() -> void:
	var window := _scroll.get_global_rect().grow(8.0)
	var seen := _fresh.filter(func(id: String) -> bool: return window.encloses(_cards[id].card.get_global_rect()))
	_fresh = _fresh.filter(func(id: String) -> bool: return not id in seen)
	Save.see_clothes(seen)


func _add_tab(parent: Control, id: String, title: String, fill := UiKit.SEA) -> void:
	var b := _button(title, fill, 20, 4)
	b.custom_minimum_size.y = 34
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = title.length() + 5      # long words get more room
	b.pressed.connect(select_tab.bind(id))
	_tabs[id] = b
	parent.add_child(b)
	if Wardrobe.SLOTS.has(id):
		var dot := new_dot(b)
		dot.position += Vector2(6, -7)        # these are small: beside the word, not on it
		_dots[id] = dot


func select_tab(id: String) -> void:
	tab = id
	_hovering = false
	_dyes.clear()
	_swatches.clear()
	_paints.clear()
	_cards.clear()
	_fresh = []
	_redraw = -1.0
	_still = 0.0
	UiKit.clear(_list)
	UiKit.clear(_tray)
	_scroll.scroll_vertical = 0
	for key: String in _tabs:
		var b: Button = _tabs[key]
		b.set_pressed_no_signal(key == tab)
	match tab:
		"animal": _animals()
		"body", "features", "hair": _shapes()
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


func _grid(gap: int, columns := 4) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", gap)
	grid.add_theme_constant_override("v_separation", gap)
	_list.add_child(grid)
	return grid


## A small card with a picture and a name under it.
func _small_card(grid: GridContainer, key: String, title: String, chosen: Callable, high := 86) -> void:
	var b := _button("", CARD, 16, 2)
	b.add_theme_stylebox_override("hover", _card_try)
	b.add_theme_stylebox_override("pressed", UiKit.box(SELECTED, UiKit.good(), 2))
	b.custom_minimum_size = Vector2(84, high)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = title
	b.pressed.connect(chosen)
	grid.add_child(b)
	var content := VBoxContainer.new()
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", -3)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	b.add_child(content)
	var picture := _picture(content, high - 26)
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var words := _words(title, 16)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_theme_color_override("font_color", UiKit.INK)
	content.add_child(words)
	_cards[key] = {"button": b, "picture": picture}


func _picture(parent: Control, high: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size.y = high
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	return picture


func _animals() -> void:
	var grid := _grid(6, 5)
	for id: String in Wardrobe.ANIMALS:
		_small_card(grid, id, Wardrobe.ANIMALS[id].name, _choose_animal.bind(id), 76)
		portraits.hang(_cards[id].picture, "texture", animal_look(id), "head")
	_palette(PAINTS.animal)
	var row := UiKit.row(_tray, 10)
	row.add_child(_words("Voice", 20))
	row.add_child(_words("Low", 17, MUTED))
	_voice = UiKit.slider(0.0)
	_voice.min_value = -3
	_voice.max_value = 3
	_voice.step = 1
	_voice.value = Save.look_of_me.voice
	_voice.custom_minimum_size.x = 120
	_voice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_voice.value_changed.connect(_tune)
	row.add_child(_voice)
	row.add_child(_words("High", 17, MUTED))
	var listen := _button("Listen", UiKit.SEA, 19, 4)
	listen.toggle_mode = false
	listen.custom_minimum_size = Vector2(120, 34)
	listen.pressed.connect(func() -> void: Talk.sample(Save.look_of_me))
	row.add_child(listen)


func _tune(to: float) -> void:
	var look := Save.look_of_me.duplicate(true)
	if look.voice == int(to):
		return
	look.voice = clampi(int(to), -3, 3)
	Save.set_look(look)
	Talk.sample(look)
	_refresh()


## Another animal keeps what you changed about the last one.
func _choose_animal(id: String) -> void:
	var now: Dictionary = Save.look_of_me
	if now.animal != id:
		var was := animal_look(now.animal)
		var look := animal_look(id)
		for key: String in was:
			if key not in ["animal", "wear"] and now[key] != was[key]:
				look[key] = now[key]
		look.wear = now.wear.duplicate(true)
		Save.set_look(look)
		Talk.sample(look)
	_refresh()


func _start_over() -> void:
	var look := animal_look(Save.look_of_me.animal)
	look.wear = Save.look_of_me.wear.duplicate(true)
	Save.set_look(look)
	_redraw = 0.05
	_refresh()


func _shapes() -> void:
	for key: String in PAGES[tab]:
		_list.add_child(_words(TITLES[key], 21))
		var grid := _grid(5, 6)
		for id: String in Wardrobe.SHAPES[key]:
			_small_card(grid, key + ":" + id, Wardrobe.SHAPES[key][id], _choose_shape.bind(key, id))
	_palette(PAINTS[tab])
	_draw_cards()


func _choose_shape(key: String, id: String) -> void:
	var look := Save.look_of_me.duplicate(true)
	look[key] = id
	Save.set_look(look)
	_redraw = 0.2
	_refresh()


## Every choice as it would look on you, without the clothes that hide it.
func _draw_cards() -> void:
	if not PAGES.has(tab):
		return
	for name_: String in _cards:
		var key := name_.get_slice(":", 0)
		var look := Save.look_of_me.duplicate(true)
		look[key] = name_.get_slice(":", 1)
		look.wear = {}
		portraits.hang(_cards[name_].picture, "texture", look, key)


func _clothes() -> void:
	var fresh := Save.new_clothes(tab)
	_picked = str(Save.look_of_me.wear.get(tab, ["", 0])[0])
	var grid := _grid(7)
	_clothing_card(grid, "")
	for id: String in Wardrobe.CLOTHES:
		if Wardrobe.CLOTHES[id].slot == tab:
			_clothing_card(grid, id)
			if id in fresh:
				var dot := new_dot(_cards[id].button)
				dot.text = "New"
				dot.offset_left = -46
				dot.position += Vector2(-3, 8)        # inside the card, the list cuts off what sticks out
	_fresh = fresh
	_settle = 0.4
	if not fresh.is_empty():
		_bring_up(_cards[fresh[0]].card)
	_palette([])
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


## A new piece may hang far down, and nobody would look for it there.
func _bring_up(card: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(card) and card.is_inside_tree():
		_scroll.ensure_control_visible(card)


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
	var picture := _picture(content, 54)
	var dressed := animal_look("otter") if tab not in ["back"] else animal_look("cat")
	if not id.is_empty():
		dressed.wear[tab] = [id, piece.dye]
	portraits.hang(picture, "texture", dressed, tab)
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


## All colours, and above them what you're painting if there's more than one thing.
func _palette(paints: Array) -> void:
	if not paints.is_empty():
		_paint = paints[0]
		var row := UiKit.row(_tray, 6)
		for key: String in paints:
			var b := _button(Wardrobe.PAINTS[key], Color("8a6a5c"), 19, 4)
			b.custom_minimum_size.y = 36
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			# The colour sits inside the frame, with room around it.
			for state: String in ["normal", "hover", "pressed"]:
				b.get_theme_stylebox(state).content_margin_left = 11
				b.get_theme_stylebox(state).content_margin_right = 11
			b.pressed.connect(func() -> void:
				_paint = key
				_refresh())
			row.add_child(b)
			_paints[key] = b
	else:
		_paint = "dye"
	var grid := GridContainer.new()
	grid.columns = 20
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	_tray.add_child(grid)
	for i in Wardrobe.COLORS.size():
		var fill := Wardrobe.color(i)
		var b := _button("", fill, 17, 0)
		b.custom_minimum_size = Vector2(25, 23)
		b.tooltip_text = Wardrobe.COLOR_NAMES[i]
		b.accessibility_name = Wardrobe.COLOR_NAMES[i]
		var frame := UiKit.box(fill, UiKit.INK, 0)
		frame.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", frame)
		b.add_theme_stylebox_override("pressed", UiKit.box(fill, UiKit.INK, 0))
		var ink := UiKit.INK if fill.get_luminance() > 0.35 else Color.WHITE
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, ink)
		b.pressed.connect(_color.bind(i))
		grid.add_child(b)
		_swatches.append(b)


func _color(index: int) -> void:
	if _paint == "dye":
		var id := _hovered if _hovering else _picked
		if not id.is_empty():
			_dyes[id] = index
			var worn: Array = Save.look_of_me.wear.get(tab, ["", 0])
			if worn[0] == id:
				Save.set_look(_with_piece(id))
	else:
		var look := Save.look_of_me.duplicate(true)
		look[_paint] = index
		Save.set_look(look)
		_redraw = 0.3
	_refresh()


func _show_color(chosen: int) -> void:
	if not _swatches.is_empty():
		# Nothing to paint: keep the room, but don't show a row of grey squares.
		_swatches[0].get_parent().modulate.a = 0.0 if chosen < 0 else 1.0
	for i in _swatches.size():
		var b := _swatches[i]
		b.disabled = chosen < 0
		b.text = "✓" if i == chosen else ""
		b.set_pressed_no_signal(i == chosen)
	for key: String in _paints:
		_paints[key].set_pressed_no_signal(key == _paint)
		_paints[key].icon = _swatch(Wardrobe.color(Save.look_of_me[key]))


## A little square of a colour, with the same dark rim as everything else.
static func _swatch(color: Color) -> ImageTexture:
	var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	img.fill(UiKit.INK)
	img.fill_rect(Rect2i(2, 2, 14, 14), color)
	return ImageTexture.create_from_image(img)


func _refresh() -> void:
	for slot: String in _dots:
		var many := Save.new_clothes(slot).size()
		_dots[slot].visible = many > 0
		_dots[slot].text = str(many)
	match tab:
		"animal":
			for id: String in _cards:
				_cards[id].button.set_pressed_no_signal(id == Save.look_of_me.animal)
			_voice.set_value_no_signal(Save.look_of_me.voice)
			_show_color(Save.look_of_me[_paint])
			_show(Save.look_of_me)
		"body", "features", "hair":
			for id: String in _cards:
				_cards[id].button.set_pressed_no_signal(id.get_slice(":", 1) == Save.look_of_me[id.get_slice(":", 0)])
			_show_color(Save.look_of_me[_paint])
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
					elif piece.has("neighbour"):
						row.status.text = "A gift from %s" % NeighbourPeople.PEOPLE[piece.neighbour].name
					elif piece.has("islander"):
						row.status.text = "A letter from %s" % IsleStories.PEOPLE[piece.islander].name
					elif piece.has("keepsake"):
						row.status.text = "From somebody you belong with"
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
	_show_color(_dye(preview) if not preview.is_empty() else -1)
	var piece: Dictionary = Wardrobe.CLOTHES.get(_picked, {})
	var can_buy := piece.has("price") and not Save.can_wear(_picked)
	_wallet.text = "$%d" % Save.money
	_buy.visible = can_buy
	_buy.disabled = not can_buy or Save.money < int(piece.get("price", 0))
	_buy.text = "Buy for $%d" % piece.get("price", 0)
	_details.text = "Trying on %s" % Wardrobe.CLOTHES[preview].name if preview != worn[0] and not preview.is_empty() else ""
	var viewed: Dictionary = Wardrobe.CLOTHES.get(preview, {})
	if not Save.can_wear(preview):
		if viewed.has("neighbour"):
			_details.text = "A gift from %s" % NeighbourPeople.PEOPLE[viewed.neighbour].name
		elif viewed.has("islander"):
			_details.text = "In a letter from %s" % IsleStories.PEOPLE[viewed.islander].name
		elif viewed.has("keepsake"):
			_details.text = "Give each other a bracelet or a locket"
		elif viewed.has("trophy"):
			_details.text = Wardrobe.TROPHIES[viewed.trophy].name
		elif can_buy and Save.money < int(piece.price):
			_details.text = "You need $%d more" % (int(piece.price) - Save.money)


static func _progress(info: Dictionary) -> String:
	return "%d of %d" % [mini(int(Save.tally.get(info.count, 0)), int(info.goal)), info.goal]


func _show(look: Dictionary) -> void:
	if _model.look != look:
		_model.dress(look)


func _surprise() -> void:
	var look := animal_look(Wardrobe.ANIMALS.keys().pick_random())
	for key: String in Wardrobe.SHAPES:
		if randf() < (0.35 if key != "eye_style" else 0.7):
			look[key] = Wardrobe.SHAPES[key].keys().pick_random()
	for key: String in Wardrobe.PAINTS:
		if randf() < 0.45:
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
