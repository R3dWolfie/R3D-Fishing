class_name SettingsPage
extends VBoxContainer
## The settings, one tab at a time. Rows come from Settings.ROWS; only keys,
## people, rules and the microphone bar are made by hand here.

const WIDE := 400.0              # the part of a row you click on
const ROW := 46.0                # eight of these fill the page exactly
const PATIENCE := 10.0           # seconds to say that a risky change is fine

static var page := "Picture"

var say: Callable                # puts a line of help at the bottom of the window
var world_slot := 0              # the slot chosen on the Play screen, if any
var _list: VBoxContainer
var _scroll: ScrollContainer
var _waiting := ""               # "action/place" we're listening for a key for
var _meter: ProgressBar
var _ask: PanelContainer
var _ask_text: Label
var _ask_left := 0.0
var _ask_key := ""
var _ask_was: Variant = null
var _shown := {}                 # key -> Callable that brings its row up to date


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build()
	Settings.changed.connect(_on_changed)


func _exit_tree() -> void:
	if Voice.testing:
		Voice.test(false)
	if _ask_left > 0.0:
		_undo()


func _build() -> void:
	UiKit.clear(self)
	_shown.clear()
	_meter = null
	_waiting = ""
	var tabs := UiKit.row(self, 6)
	for p: String in Settings.PAGES:
		var b := UiKit.button(p, UiKit.SEA if p == page else Color("8a6a5c"))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 36
		_dress(b, UiKit.SEA if p == page else Color("8a6a5c"))
		b.add_theme_font_size_override("font_size", 23)
		b.pressed.connect(func() -> void:
			if Voice.testing:
				Voice.test(false)
			page = p
			_build())
		tabs.add_child(b)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	_scroll.add_child(_list)
	_ask = PanelContainer.new()
	_ask.visible = false
	_ask.add_theme_stylebox_override("panel", UiKit.box(Color("ffe3a8"), UiKit.INK, 10))
	add_child(_ask)
	var asking := UiKit.row(_ask)
	_ask_text = UiKit.label("", 22, UiKit.INK, false)
	_ask_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	asking.add_child(_ask_text)
	for pair: Array in [["Keep", _keep], ["Go back", _undo]]:
		var b := UiKit.button(pair[0], UiKit.SEA if pair[0] == "Keep" else Color("8a6a5c"))
		b.custom_minimum_size.x = 130
		b.pressed.connect(pair[1])
		asking.add_child(b)
	if page == "Picture":
		_looks()
	if page == "Rules":
		_rules()
	for r: Dictionary in Settings.rows_on(page):
		_row(r)
	if page == "Controls":
		_keys()
	if page == "Online":
		_people()
	if page == "Game":
		_folders()
	if page != "Rules":
		_button_row("", "Put this page back to normal", func() -> void:
			Settings.reset(page)
			_build(), Color("a08a78"))


# Rows

func _line(title: String, about := "") -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("ece0bd") if _list.get_child_count() % 2 else Color("f1e6c8"), Color.TRANSPARENT, 5))
	panel.custom_minimum_size.y = ROW
	panel.mouse_entered.connect(_help.bind(about))
	panel.set_meta("about", about)
	_list.add_child(panel)
	var row := UiKit.row(panel, 10)
	var l := UiKit.label(title, 22, UiKit.INK, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	return row


func _help(text: String) -> void:
	if say.is_valid() and _waiting.is_empty():
		say.call(text)


func _small(text: String, act: Callable, wide: float, color := UiKit.SEA) -> Button:
	var b := UiKit.button(text, color)
	b.custom_minimum_size = Vector2(wide, 36)
	b.add_theme_font_size_override("font_size", 23)
	b.clip_text = true
	if act.is_valid():
		b.pressed.connect(act)
	_dress(b, color)
	return b


func _dress(b: Button, color: Color) -> void:
	for state: Array in [["normal", color], ["hover", color.lightened(0.15)], ["pressed", color.darkened(0.2)], ["disabled", Color("a9a08c")]]:
		b.add_theme_stylebox_override(state[0], UiKit.box(state[1], UiKit.INK, 3))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, UiKit.GOLD, 3))


func _button_row(title: String, text: String, act: Callable, color := UiKit.SEA, about := "") -> Button:
	var b := _small(text, act, WIDE, color)
	_line(title, about).add_child(b)
	return b


func _usually(r: Dictionary) -> String:
	## What it starts as, in words.
	match r.kind:
		"toggle":
			return "On" if r.base else "Off"
		"slider":
			return r.show % (r.base * r.get("times", 1.0))
	for o: Array in Settings.options(r.key):
		if typeof(o[1]) == typeof(r.base) and o[1] == r.base:
			return o[0]
	return ""


func _row(r: Dictionary) -> void:
	var usual := _usually(r)
	var about: String = r.about + (". Normally: " + usual if usual else "")
	var row := _line(r.name, about)
	match r.kind:
		"toggle":
			var b := _small("", func() -> void: _put(not Settings.now[r.key], r), 110)
			row.add_child(b)
			_shown[r.key] = func() -> void:
				b.text = "On" if Settings.now[r.key] else "Off"
				_dress(b, UiKit.SEA if Settings.now[r.key] else Color("a08a78"))
		"slider":
			var s := UiKit.slider(0.0)
			s.min_value = r.low
			s.max_value = r.high
			s.step = r.step
			s.custom_minimum_size = Vector2(WIDE - 90, 34)
			s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			s.size_flags_horizontal = Control.SIZE_SHRINK_END
			s.focus_entered.connect(_help.bind(about))
			var n := UiKit.label("", 21, UiKit.INK, false)
			n.custom_minimum_size.x = 80
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			var show_it := func(v: float) -> void: n.text = r.show % roundi(v * r.get("times", 1.0))
			if r.get("risky", false):
				# Changing the size of the menu while you drag it would be a mess.
				s.value_changed.connect(show_it)
				s.drag_ended.connect(func(_c: bool) -> void: _put(s.value, r))
			else:
				s.value_changed.connect(func(v: float) -> void:
					Settings.put(r.key, v)
					show_it.call(v))
			row.add_child(s)
			row.add_child(n)
			_shown[r.key] = func() -> void:
				s.set_value_no_signal(Settings.now[r.key])
				show_it.call(Settings.now[r.key])
		"choice":
			_chooser(row, r.key, func() -> Array: return Settings.options(r.key), func() -> Variant: return Settings.now[r.key], _put.bind(r))
	_shown[r.key].call()


## < what it is now >
func _chooser(row: Control, key: String, options: Callable, read: Callable, write: Callable) -> void:
	var l := UiKit.label("", 22, UiKit.INK, false)
	l.custom_minimum_size.x = WIDE - 108
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	var step := func(by: int) -> void:
		var list: Array = options.call()
		write.call(list[posmod(maxi(_where(list, read.call()), 0) + by, list.size())][1])
	row.add_child(_small("<", step.bind(-1), 44, Color("a08a78")))
	row.add_child(l)
	row.add_child(_small(">", step.bind(1), 44, Color("a08a78")))
	_shown[key] = func() -> void:
		var list: Array = options.call()
		var i := _where(list, read.call())
		l.text = list[i][0] if i >= 0 else str(read.call())


func _where(list: Array, value: Variant) -> int:
	for i in list.size():
		if typeof(list[i][1]) == typeof(value) and list[i][1] == value:
			return i
	return -1


func _put(value: Variant, r: Dictionary) -> void:
	if r.get("risky", false) and Settings.now[r.key] != value:
		if _ask_left > 0.0 and _ask_key != r.key:
			_keep()
		if _ask_left <= 0.0:
			_ask_was = Settings.now[r.key]
		_ask_key = r.key
		_ask_left = PATIENCE
		_ask.visible = true
	Settings.put(r.key, value)


func _keep() -> void:
	_ask_left = 0.0
	_ask.visible = false


func _undo() -> void:
	_ask_left = 0.0
	if is_instance_valid(_ask):
		_ask.visible = false
	Settings.put(_ask_key, _ask_was)


func _on_changed(key: String) -> void:
	if key == "key_set" and page == "Controls":
		_build.call_deferred()           # the other set has other keys
	if _shown.has(key):
		_shown[key].call()
	if page == "Picture" and _shown.has("look"):
		_shown.look.call()


func _process(delta: float) -> void:
	if _ask_left > 0.0:
		_ask_left -= delta
		_ask_text.text = "Does this look right? Going back in %d" % ceili(_ask_left)
		if _ask_left <= 0.0:
			_undo()
	if _meter != null:
		_meter.value = lerpf(_meter.value, Voice.level, minf(1.0, delta * 14.0))


# Picture

func _looks() -> void:
	var row := _line("All at once", "Light is for slow or quiet computers. Pretty has smaller pixels and draws further")
	var buttons := {}
	for title: String in Settings.LOOKS:
		var b := _small(title, func() -> void: Settings.use_look(title), (WIDE - 20) / 3.0)
		row.add_child(b)
		buttons[title] = b
	_shown["look"] = func() -> void:
		for title: String in buttons:
			_dress(buttons[title], UiKit.SEA if Settings.look() == title else Color("a08a78"))
	_shown.look.call()


# Controls

func _keys() -> void:
	for action: String in Controls.list():
		if Controls.block() and action == KeySets.SHORTCUTS[0]:
			_line("Shortcuts", "Nobody needs these. All of it is also in the pack, on the page behind %s or in the settings" % Controls.key("friends"))
		var row := _line(Controls.list()[action][0], "Click one of the two places, then press the new key. Esc leaves it as it was, Delete empties it")
		var both: Array[Button] = []
		for place in 2:
			var b := _small("", _listen.bind(action, place), WIDE * 0.5 - 5, Color("fffaf0"))
			for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(state, UiKit.INK)
			row.add_child(b)
			both.append(b)
		_shown["key/" + action] = func() -> void:
			var has := Controls.keys_of(action)
			for place in 2:
				var asked := _waiting == "%s/%d" % [action, place]
				both[place].text = "Press a key" if asked else (Controls.short(has[place]) if has.size() > place else "")
				_dress(both[place], UiKit.GOLD if asked else Color("fffaf0"))
		_shown["key/" + action].call()


func _refresh_keys() -> void:
	for key: String in _shown:
		if key.begins_with("key/"):
			_shown[key].call()


func _listen(action: String, place: int) -> void:
	_waiting = "%s/%d" % [action, place]
	if say.is_valid():
		say.call("Press a key or mouse button for \"%s\". Esc leaves it, Delete empties it" % Controls.list()[action][0])
	_refresh_keys()


func _input(event: InputEvent) -> void:
	if _waiting.is_empty() or not event.is_pressed() or event.is_echo() or not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	var action := _waiting.get_slice("/", 0)
	var place := _waiting.get_slice("/", 1).to_int()
	var key := Controls.name_of(event)
	_waiting = ""
	if key == "Escape":
		_help("")
	elif key in ["Delete", "Backspace"]:
		Controls.bind(action, place, "")
		_help("\"%s\" has %s now" % [Controls.list()[action][0], "one key" if Controls.keys_of(action).size() else "no key"])
	elif key:
		var robbed := Controls.bind(action, place, key)
		_help("%s is now \"%s\"" % [Controls.short(key), Controls.list()[action][0]] + (", and no longer \"%s\"" % robbed if robbed else ""))
	_refresh_keys()


# Online

func _people() -> void:
	var bar := _line("What the microphone hears", "Hear yourself plays your voice back the way others get it, and moves the bar. Use headphones or it will howl")
	_meter = ProgressBar.new()
	_meter.max_value = 1.0
	_meter.show_percentage = false
	_meter.custom_minimum_size = Vector2(WIDE - 190, 20)
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meter.add_theme_stylebox_override("background", UiKit.box(Color("cfc096"), Color.TRANSPARENT, 0))
	_meter.add_theme_stylebox_override("fill", UiKit.box(UiKit.SEA, Color.TRANSPARENT, 0))
	bar.add_child(_meter)
	# A button that changes itself is connected after it exists.
	var hear := _small("Stop" if Voice.testing else "Hear yourself", Callable(), 180)
	hear.pressed.connect(func() -> void:
		Voice.test(not Voice.testing)
		hear.text = "Stop" if Voice.testing else "Hear yourself")
	bar.add_child(hear)
	for id: int in Net.roster:
		if id == Net.my_id():
			continue
		var who := Net.name_of(id)
		var row := _line(who, "How loud %s is for you. All the way down is muted" % who)
		var s := UiKit.slider(0.0)
		s.max_value = 2.0
		s.value = Settings.person(who)
		s.custom_minimum_size = Vector2(WIDE - 90, 34)
		s.size_flags_horizontal = Control.SIZE_SHRINK_END
		var n := UiKit.label("", 21, UiKit.INK, false)
		n.custom_minimum_size.x = 80
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var show_it := func(v: float) -> void: n.text = "%d%%" % roundi(v * 100.0) if v > 0.0 else "Muted"
		s.value_changed.connect(func(v: float) -> void:
			Settings.set_person(who, v)
			show_it.call(v))
		show_it.call(s.value)
		row.add_child(s)
		row.add_child(n)


# Rules

## rule: [name, choices, what it's about]
const RULES := {
	"scary": ["How %s behaves" % Lurker.NAME, [["Friendly", false], ["Scary", true]], "Friendly keeps you company and leaves presents. Scary bites and steals your fish"],
	"hunger": ["Getting hungry", [["Never", 0.0], ["Slowly", 0.5], ["Normal", 1.0], ["Quickly", 2.0]], "Never means food is only for its bonuses"],
	"thirst": ["Getting thirsty", [["Never", 0.0], ["Slowly", 0.5], ["Normal", 1.0], ["Quickly", 2.0]], "Fresh water from a still or the rain helps. Thirst only makes you a little slower"],
	"air": ["Air under water", [["Half", 0.5], ["Normal", 1.0], ["Double", 2.0], ["Five times", 5.0], ["Hardly runs out", 20.0]], "How long one breath or tank lasts"],
	"growth": ["Plants and machines", [["Half speed", 0.5], ["Normal", 1.0], ["Double speed", 2.0], ["Five times", 5.0], ["Twenty times", 20.0]], "Crops, trees growing back, smelting, printing"],
	"rain": ["Rain", [["None", 0.0], ["Some", 1.0], ["A lot", 2.0]], "How often showers pass over the islands"],
	"day_minutes": ["Length of a day", [["5 minutes", 5.0], ["10 minutes", 10.0], ["14 minutes", 14.0], ["30 minutes", 30.0], ["1 hour", 60.0]], "Day and night together. Normally: 14 minutes"],
	"prices": ["What fish sell for", [["Half", 0.5], ["Normal", 1.0], ["Double", 2.0], ["Five times", 5.0]], "For every fish in this world"],
	"free_ideas": ["Ideas", [["From the shop", false], ["All there already", true]], "Whether the workshop, pods and better gear have to be bought at the shop first"],
	"free_building": ["Building", [["Costs materials", false], ["Is free", true]], "Free building is nice for trying things out"],
}


func _rules() -> void:
	var mine := not Net.active or multiplayer.is_server()
	var slot := world_slot if not Net.active and world_slot > 0 else Save.world_slot
	var kept: Dictionary = Save.world_rules[slot - 1]
	var top := _line("For everyone in \"%s\"" % Save.world_names[slot - 1] if mine else "Only whoever runs this server can change these")
	for key: String in RULES:
		var row := _line(RULES[key][0], RULES[key][2])
		var read := func() -> Variant:
			return Rules.now[key] if Net.active else kept.get(key, Rules.DEFAULTS[key])
		_chooser(row, "rule/" + key, func() -> Array: return RULES[key][1], read, func(value: Variant) -> void:
			if Net.active:
				Net.set_rule(key, value)
			else:
				kept[key] = value
				Save.touch()
			_shown["rule/" + key].call())
		_shown["rule/" + key].call()
		if not mine:
			for b: Button in row.find_children("*", "Button", true, false):
				b.disabled = true
	if mine:
		top.add_child(_small("Put these back to normal", func() -> void:
			for key: String in RULES:
				if Net.active and Rules.now[key] != Rules.DEFAULTS[key]:
					Net.set_rule(key, Rules.DEFAULTS[key])
			kept.clear()
			Save.touch()
			_build(), WIDE, Color("a08a78")))


# Files

func _folders() -> void:
	var row := _line("Folders", "Saves has your worlds, pack and these settings. Take a picture with %s, %s hides everything on screen first" % [Controls.key("photo"), Controls.key("hide")])
	for f: Array in [["Saves", "user://"], ["Pictures", "user://photos"], ["Mods", Mods.folder]]:
		row.add_child(_small(f[0], _open.bind(f[1]), (WIDE - 20) / 3.0))
	_button_row("Credits", "What we use from others", _credits, UiKit.SEA, "The engine, the letters and a dictionary. Everything else is our own")
	var all := _button_row("Every page", "Put everything back to normal", Callable(), Color("a08a78"), "Keys too. Worlds and packs stay as they are")
	all.pressed.connect(func() -> void:
		if all.text != "Really?":
			all.text = "Really?"
			return
		for p: String in Settings.PAGES:
			Settings.reset(p)
		_build())


## Who made what isn't ours, and what they ask for in return: that their words come along.
func _credits() -> void:
	_help("")
	UiKit.clear(_list)
	_button_row(AppName.NAME, "Back", _build, Color("8a6a5c"))
	_words("The world, everybody in it, the sounds, the music and the voices are our own. These come from others:")
	for c: Array in [
			["Godot Engine", "MIT licence", Engine.get_license_text],
			["Jersey 15, the letters", "Open Font License", _text_of.bind("res://assets/fonts/OFL.txt")],
			["CMU Pronouncing Dictionary, for the singing", "BSD licence", _text_of.bind("res://assets/sing/CMUDICT.txt")],
			["What Godot itself is made with", "Many licences", _engine_parts]]:
		_line(c[0]).add_child(_small(c[1], _licence.bind(c[0], c[2]), WIDE * 0.6))


func _licence(title: String, text: Callable) -> void:
	UiKit.clear(_list)
	_scroll.scroll_vertical = 0
	_button_row(title, "Back", _credits, Color("8a6a5c"))
	for part: String in (text.call() as String).split("\n\n", false):
		_words(part.strip_edges(false), 18)


func _words(text: String, size_ := 22) -> void:
	var l := UiKit.label(text, size_, UiKit.INK, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.y = 8
	_list.add_child(l)


func _text_of(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _engine_parts() -> String:
	var out: PackedStringArray = []
	for c: Dictionary in Engine.get_copyright_info():
		var by: PackedStringArray = []
		for part: Dictionary in c.parts:
			by.append("%s\n%s" % ["\n".join(part.copyright), part.license])
		out.append("%s\n%s" % [c.name, "\n".join(by)])
	var all := Engine.get_license_info()
	for title: String in all:
		out.append("%s\n\n%s" % [title, all[title]])
	return "\n\n".join(out)


func _open(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	OS.shell_open(ProjectSettings.globalize_path(folder))
