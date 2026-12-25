class_name VoicePage
extends VBoxContainer
## How you sound: like your animal, or singing, with a knob for everything.

const MUTED := CharacterPage.MUTED
const CARD := CharacterPage.CARD
const SETTLE := 0.28                # seconds a knob rests before you hear it

signal picked                       # the look has changed

var try_line: LineEdit
var model: Critter
var _kinds: Array[Button] = []
var _animal: VBoxContainer
var _singing: VBoxContainer
var _high: HSlider
var _singers := {}
var _knobs := {}
var _friends: Array[Button] = []
var _moods: Array[Button] = []
var _rest := -1.0


func _init(on: Critter, tray: Control) -> void:
	model = on
	add_theme_constant_override("separation", 7)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kinds := UiKit.row(self, 6)
	for pair: Array in [["Animal sounds", false], ["Singing", true]]:
		var b := _choice(kinds, pair[0], 21, 36)
		b.pressed.connect(_sort.bind(pair[1]))
		_kinds.append(b)

	_animal = VBoxContainer.new()
	add_child(_animal)
	_high = HSlider.new()
	_line(_animal, "Low", _high, "High", 6)
	_high.min_value = -3
	_high.value_changed.connect(func(to: float) -> void: _change("voice", int(to)))

	_singing = VBoxContainer.new()
	_singing.add_theme_constant_override("separation", 7)
	add_child(_singing)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_singing.add_child(grid)
	for title: String in Sing.SINGERS:
		var b := _choice(grid, title, 18, 30)
		b.pressed.connect(func() -> void: _sing(Sing.tidy(Sing.SINGERS[title])))
		_singers[title] = b
	var with := UiKit.row(_singing, 4)
	for i in Sing.FRIENDS.size():
		var b := _choice(with, Sing.FRIENDS[i][0], 18, 30)
		b.pressed.connect(func() -> void: _turn("friends", i))
		_friends.append(b)
	var mood := UiKit.row(_singing, 4)
	for i in Sing.MOODS.size():
		var b := _choice(mood, Sing.MOODS[i][0], 18, 30)
		b.pressed.connect(func() -> void: _turn("mood", i))
		_moods.append(b)
	var pairs := GridContainer.new()
	pairs.columns = 2
	pairs.add_theme_constant_override("h_separation", 12)
	pairs.add_theme_constant_override("v_separation", 0)
	_singing.add_child(pairs)
	for key: String in Sing.KNOBS:
		var row: Array = Sing.KNOBS[key]
		var knob := HSlider.new()
		_line(pairs, row[2], knob, row[3], row[0])
		knob.value_changed.connect(func(to: float) -> void: _turn(key, int(to)))
		_knobs[key] = knob

	var row := UiKit.row(tray, 6)
	try_line = UiKit.field(Talk.HELLO, "Write something to try")
	try_line.max_length = 80
	try_line.custom_minimum_size.y = 38
	try_line.add_theme_font_size_override("font_size", 21)
	try_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	try_line.text_submitted.connect(func(_text: String) -> void: listen())
	row.add_child(try_line)
	var b := UiKit.button("Listen")
	b.add_theme_font_size_override("font_size", 21)
	b.custom_minimum_size = Vector2(104, 38)
	b.pressed.connect(listen)
	row.add_child(b)
	set_process(false)
	refresh()


func _exit_tree() -> void:
	Talk.end_sample()


func listen() -> void:
	_rest = -1.0
	set_process(false)
	Talk.sample(Save.look_of_me, try_line.text, model)


func _process(delta: float) -> void:
	_rest -= delta
	if _rest <= 0.0:
		listen()


static func _choice(parent: Control, title: String, font_size: int, high: int) -> Button:
	var b := CharacterPage._button(title, Color("8a6a5c"), font_size, 2)
	b.custom_minimum_size.y = high
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	parent.add_child(b)
	return b


## A slider with a word at each end.
static func _line(parent: Control, left: String, knob: HSlider, right: String, most: int) -> void:
	var row := UiKit.row(parent, 5)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var a := CharacterPage._words(left, 17, MUTED)
	a.custom_minimum_size.x = 74
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(a)
	knob.max_value = most
	knob.step = 1
	knob.custom_minimum_size = Vector2(70, 28)
	knob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	knob.accessibility_name = "%s to %s" % [left, right]
	row.add_child(knob)
	var b := CharacterPage._words(right, 17, MUTED)
	b.custom_minimum_size.x = 74
	row.add_child(b)


func _sort(sings: bool) -> void:
	if sings == Save.look_of_me.song.is_empty():
		_sing(Sing.tidy(_last_song()) if sings else {})
	else:
		refresh()


## The one you had before you listened to your animal again, or the first of the list.
var _before := {}
func _last_song() -> Dictionary:
	return _before if not _before.is_empty() else Sing.SINGERS.values()[0]


func _sing(song: Dictionary) -> void:
	if not Save.look_of_me.song.is_empty():
		_before = Save.look_of_me.song
	_change("song", song)


func _turn(key: String, to: int) -> void:
	var song: Dictionary = Save.look_of_me.song.duplicate()
	song[key] = to
	_change("song", Sing.tidy(song))


func _change(key: String, to: Variant) -> void:
	if Save.look_of_me[key] != to:
		var look := Save.look_of_me.duplicate(true)
		look[key] = to
		Save.set_look(look)
		picked.emit()
	refresh()
	_rest = SETTLE
	set_process(true)


## Another voice altogether. The animal only has high and low.
func surprise() -> void:
	_sing(Sing.surprise())


func start_over() -> void:
	if Save.look_of_me.song.is_empty():
		_change("voice", 0)
	else:
		_sing(Sing.tidy(Sing.SINGERS.values()[0]))


func refresh() -> void:
	var song: Dictionary = Save.look_of_me.song
	var sings := not song.is_empty()
	_kinds[0].set_pressed_no_signal(not sings)
	_kinds[1].set_pressed_no_signal(sings)
	_animal.visible = not sings
	_singing.visible = sings
	_high.set_value_no_signal(Save.look_of_me.voice)
	if not sings:
		return
	for title: String in _singers:
		_singers[title].set_pressed_no_signal(song == Sing.tidy(Sing.SINGERS[title]))
	for key: String in _knobs:
		_knobs[key].set_value_no_signal(song[key])
	for i in _friends.size():
		_friends[i].set_pressed_no_signal(i == song.friends)
	for i in _moods.size():
		_moods[i].set_pressed_no_signal(i == song.mood)
