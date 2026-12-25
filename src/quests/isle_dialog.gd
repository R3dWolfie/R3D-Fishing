class_name IsleDialog
extends Control
## What somebody says and up to four answers. The answers have places, two by two, and a place has its
## number: what stays from one card to the next stays where it was, the way back is always the last,
## and nothing is ever given away or sent off where the click before went.

const PAUSE := 300                # ms: a click this soon after a new card was meant for the one before
const RISKY := ["give", "present", "wish_drop", "farewell", "cafe_sure"]

var quests: IsleQuests
var neighbours: NeighbourTalk
var pets: Pets
var _source := ""
var _box: PanelContainer
var _opened := 0
var _hush_until := 0
var _ready_at := 0
var _buttons: Array[Button] = []
var _on: Array[int] = [-1, -1, -1, -1]      # which answer is on each place
var _homes := {}                  # where each kind of answer has been since they began to talk
var _last := -1                   # the place that was pressed last
var _tall := false                # there have been two rows: from then on they count from the top one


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
		_homes.clear()
		_last = -1
		_tall = false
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
	_buttons.clear()
	_ready_at = Time.get_ticks_msec() + PAUSE
	set_process(true)
	if _source == "pet":
		var row := UiKit.row(col, 8)
		for i in card.picks.size():
			row.add_child(_button(card.picks[i], i, i))
	else:
		_arrange(card.picks)
		for two: Array in [[0, 1], [2, 3]]:
			var here := two.filter(func(place: int) -> bool: return _on[place] >= 0)
			if here.is_empty() and (two[0] == 0 or _on[0] < 0 and _on[1] < 0):
				continue
			var row := UiKit.row(col, 8)
			row.custom_minimum_size.y = 37            # the lower one is there even with nothing in it, or the upper one drops
			for place: int in two:
				if place in here:
					row.add_child(_button(card.picks[_on[place]], _on[place], place))
				elif _last == place and not here.is_empty() and _risky(card.picks[_on[here[0]]]):
					var gap := Control.new()          # alone in its row it gets all of it, but not this bit
					gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					row.add_child(gap)
	_place_box.call_deferred()


func _button(choice: Dictionary, i: int, place: int) -> Button:
	var b := UiKit.button("%d   %s" % [_number(place), choice.text], UiKit.SEA.darkened(0.24))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 37
	b.add_theme_font_size_override("font_size", 21)
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text = str(choice.text) if choice.cost.is_empty() else Items.list_text(choice.cost)
	b.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT      # the button that began the talk will do
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE                        # until _process says so
	b.pressed.connect(func() -> void:
		_last = place
		_answer(i))
	_buttons.append(b)
	return b


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() < _ready_at:
		return
	for b in _buttons:
		if is_instance_valid(b):
			b.mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)


func _number(place: int) -> int:
	return place + 1 if _tall or _source == "pet" else place - 1


static func _risky(choice: Dictionary) -> bool:
	return not choice.cost.is_empty() or choice.get("action", "") in RISKY


static func _kind(choice: Dictionary) -> String:
	return choice.text if _risky(choice) else str(choice.get("action", choice.text))


## Which answer goes where. One or two only need the lower row.
func _arrange(picks: Array) -> void:
	_on = [-1, -1, -1, -1]
	var low := picks.size() < 3
	_tall = _tall or not low
	var rest: Array[int] = []
	if low and not _tall and picks.size() == 2 and _last >= 2 and _risky(picks[0]) != _risky(picks[1]):
		var firm := 0 if _risky(picks[0]) else 1          # "Take care" after "Wish a good journey": the other one goes there
		_on[_last] = 1 - firm
		_on[5 - _last] = firm
		return
	for i in mini(picks.size(), 4):
		var home: int = _homes.get(_kind(picks[i]), -1)
		if picks[i].get("action", "") in ["back", "close"] and (_tall or picks.size() > 1):
			home = 3
		if home >= 0 and _on[home] < 0 and not (home == _last and _risky(picks[i])):
			_on[home] = i
		else:
			rest.append(i)
	for i in rest:
		var free := ([2, 3, 0, 1] if low else [0, 1, 2, 3]).filter(func(place: int) -> bool: return _on[place] < 0)
		if _risky(picks[i]) and free.size() > 1:
			free.erase(_last)
		_on[free[0]] = i
		_tall = _tall or free[0] < 2
	for place in 4:
		if _on[place] >= 0:
			_homes[_kind(picks[_on[place]])] = place


func _place_box() -> void:
	if _box != null:
		_box.reset_size()
		var screen := get_viewport_rect().size
		_box.position = Vector2((screen.x - _box.size.x) * 0.5, screen.y - _box.size.y - 25.0)


func _input(event: InputEvent) -> void:
	if not visible or not Net.active:
		return
	var late := Time.get_ticks_msec() - _opened > PAUSE
	# Beside the box, the button that began the talk ends it.
	var away: bool = late and Controls.block() and event is InputEventMouseButton and event.is_action_pressed("use") \
		and _box != null and not _box.get_global_rect().has_point(make_input_local(event).position)
	if event.is_action_pressed("menu") or away or late and (event.is_action_pressed("interact") or Controls.block() and (event.is_action_pressed("log") or event.is_action_pressed("friends"))):
		_close()
		Controls.spent()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_4:
		var place := place_of(event.physical_keycode - KEY_0)
		var now := Time.get_ticks_msec()
		if place >= 0 and now >= maxi(_hush_until, _ready_at):
			_hush_until = now + 155
			_last = place
			_answer(place if _source == "pet" else _on[place])
			if not visible:
				Controls.spent()          # or the 4 of "Walk with me" takes what's in the fourth pocket as well
		get_viewport().set_input_as_handled()


## The place with this number on it, if there's an answer there.
func place_of(number: int) -> int:
	for place in 4:
		if _number(place) == number and (place < _buttons.size() if _source == "pet" else _on[place] >= 0):
			return place
	return -1


## The number on this answer.
func number_of(answer: int) -> int:
	return answer + 1 if _source == "pet" else _number(_on.find(answer))
