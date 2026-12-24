class_name IsleDialog
extends Control

var quests: IsleQuests
var neighbours: NeighbourTalk
var pets: Pets
var _source := ""
var _box: PanelContainer
var _opened := 0
var _hush_until := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	quests.dialog.connect(_from_island)
	if neighbours != null:
		neighbours.dialog.connect(_from_neighbour)
	if pets != null:
		pets.dialogue.connect(_from_pet)
	get_viewport().size_changed.connect(_place_box)
	hide()


func _from_neighbour(card: Dictionary) -> void:
	_from("neighbours", card)


func _from_island(card: Dictionary) -> void:
	_from("island", card)


func _from_pet(card: Dictionary) -> void:
	_from("pet", card)


func _from(source: String, card: Dictionary) -> void:
	if card.is_empty() and _source != source:
		return
	_source = source
	_show(card)


func _close() -> void:
	match _source:
		"pet": pets.close()
		"neighbours": neighbours.close()
		_: quests.close()


func _answer(i: int) -> void:
	match _source:
		"pet": pets.answer(i)
		"neighbours": neighbours.answer(i)
		_: quests.answer(i)


func _show(card: Dictionary) -> void:
	var was := visible
	if _box != null:
		remove_child(_box)
		_box.queue_free()
		_box = null
	visible = not card.is_empty()
	var p := quests.isles.world.me
	if not visible:
		if was:
			Controls.set_menu_open(false)
			if p != null:
				p._grip.show()
		return
	if not was:
		Controls.set_menu_open(true)
		_opened = Time.get_ticks_msec()
		if p != null:
			p._grip.hide()
	_box = PanelContainer.new()
	add_child(_box)
	_box.custom_minimum_size.x = 750.0 if _source in ["neighbours", "pet"] else 636.0
	_box.minimum_size_changed.connect(_place_box.call_deferred)

	var paper := UiKit.box(Color("f6ebd3"), Color("5f4b56"), 14)
	paper.set_corner_radius_all(14)
	_box.add_theme_stylebox_override("panel", paper)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	_box.add_child(col)
	var name_: String = card.title if _source != "island" else IsleStories.PEOPLE[card.isle].name
	var title := UiKit.row(col, 8)
	var header := UiKit.label(name_, 25, UiKit.INK, false)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_child(header)
	var hearts: int = card.hearts if _source != "island" else quests.local_book().hearts.get(IsleStories.PEOPLE[card.isle].id, 0)
	if hearts >= 0:
		title.add_child(UiKit.label("%d / 10 hearts" % hearts, 17, Color("8f5063"), false))
	var exit := UiKit.button("X", Color("846975"))
	exit.custom_minimum_size = Vector2(38, 31)
	exit.add_theme_font_size_override("font_size", 22)
	exit.pressed.connect(_close)
	title.add_child(exit)
	if not String(card.line).is_empty():
		# A fish wish ends with what it brings back, set apart in the hearts' colour.
		var parts := String(card.line).split("\nIn return: ")
		var line := UiKit.label(parts[0], 23, UiKit.INK, false)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(line)
		if parts.size() > 1:
			var back := UiKit.label("In return: " + parts[1], 20, Color("8f5063"), false)
			back.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(back)
	var picks: Container
	if card.picks.size() > 3 and _source != "pet":
		# Four answers sit two by two, so none gets cut short.
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		col.add_child(grid)
		picks = grid
	else:
		picks = UiKit.row(col, 8)
	for i in card.picks.size():
		var choice: Dictionary = card.picks[i]
		var b := UiKit.button("%d   %s" % [i + 1, choice.text], UiKit.SEA.darkened(0.24))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 37
		b.add_theme_font_size_override("font_size", 21)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.tooltip_text = str(choice.text) if choice.cost.is_empty() else Items.list_text(choice.cost)
		b.pressed.connect(_answer.bind(i))
		picks.add_child(b)
	_place_box.call_deferred()


func _place_box() -> void:
	if _box != null:
		_box.reset_size()
		var screen := get_viewport_rect().size
		_box.position = Vector2((screen.x - _box.size.x) * 0.5, screen.y - _box.size.y - 25.0)


func _input(event: InputEvent) -> void:
	if not visible or not Net.active:
		return
	if event.is_action_pressed("menu") or ((event.is_action_pressed("interact") or Controls.block() and (event.is_action_pressed("log") or event.is_action_pressed("friends"))) and Time.get_ticks_msec() - _opened > 160):
		_close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode in [KEY_1, KEY_2, KEY_3] or event.physical_keycode == KEY_4 and _answers() > 3):
		var now := Time.get_ticks_msec()
		if now >= _hush_until:
			_hush_until = now + 155
			_answer(event.physical_keycode - KEY_1)
		get_viewport().set_input_as_handled()


func _answers() -> int:
	match _source:
		"pet": return 4
		"neighbours": return neighbours.panel.get("picks", []).size()
		_: return quests.panel.get("picks", []).size()
