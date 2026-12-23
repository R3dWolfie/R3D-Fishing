class_name ChatBox
extends VBoxContainer
## Chat in the corner. T or Enter to write, Escape to change your mind.

const KEEP := 60
const SHOWN := 8

var world: World
var writing := false
var _lines := VBoxContainer.new()
var _field := UiKit.field("", "Say something, or /help")
var _mine: Array[String] = []
var _look_back := -1


func _ready() -> void:
	# It ends above the line in the middle that says what a key does, so a long one never runs into it.
	anchor_top = 0.6
	anchor_bottom = 0.6
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = 24
	offset_top = -300
	offset_right = 500
	offset_bottom = 0
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_theme_constant_override("separation", 0)
	add_child(_lines)
	_field.visible = false
	_field.max_length = Chat.MOST
	_field.custom_minimum_size.y = 40
	_field.text_submitted.connect(_send)
	_field.gui_input.connect(_on_key)
	Talk.watch(_field, true)
	add_child(_field)
	Chat.heard.connect(_on_heard)
	Net.roster_changed.connect(_on_roster)
	Net.ended.connect(func(_r: String) -> void:
		UiKit.clear(_lines)
		_here = {}
		stop())


var _here := {}


func _on_roster() -> void:
	## Says who came and went. Not for the people who were here before us.
	var now := {}
	for id: int in Net.roster:
		now[id] = Net.name_of(id)
	if not _here.is_empty():
		for id: int in now:
			if not _here.has(id):
				_on_heard(0, "", "%s came by" % now[id])
				Sfx.play("jingle", -12.0, 1.15)
		for id: int in _here:
			if not now.has(id):
				_on_heard(0, "", "%s went home" % _here[id])
	_here = now


func _on_heard(id: int, who: String, text: String) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = false
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size.x = 470
	l.add_theme_font_size_override("normal_font_size", 24)
	l.add_theme_color_override("default_color", UiKit.FOAM)
	l.add_theme_color_override("font_outline_color", UiKit.INK)
	l.add_theme_constant_override("outline_size", 7)
	if id == 0:
		l.push_color(UiKit.GOLD)
		l.add_text(text)
	else:
		l.push_color(Wardrobe.color(int(Net.roster.get(id, {}).get("color", 0))).lightened(0.2))
		l.add_text(who + "  ")
		l.pop()
		l.add_text(text)
		Talk.queue_chat(world, id, text)
	l.set_meta("left", 9.0)
	_lines.add_child(l)
	while _lines.get_child_count() > KEEP:
		var old := _lines.get_child(0)
		_lines.remove_child(old)
		old.queue_free()


func start() -> void:
	writing = true
	_field.visible = true
	_field.text = ""
	_look_back = -1
	Controls.set_menu_open(true)
	_field.grab_focus()


func stop() -> void:
	if writing:
		writing = false
		_field.visible = false
		_field.release_focus()
		Controls.set_menu_open(false)


func _send(text: String) -> void:
	if text.strip_edges():
		_mine.append(text)
		Chat.say(text)
	stop()


func _on_key(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed:
		return
	if event.keycode == KEY_ESCAPE:
		stop()
		_field.accept_event()
	elif event.keycode == KEY_UP and not _mine.is_empty():
		_look_back = clampi(_look_back + 1, 0, _mine.size() - 1)
		_field.text = _mine[-1 - _look_back]
		_field.caret_column = _field.text.length()
		_field.accept_event()


func _process(delta: float) -> void:
	var n := _lines.get_child_count()
	var high := 0.0
	# Between the big words in the upper half and the line that says what a key does. Long lines
	# push the oldest out. While you write there's more to look back on.
	var tall := get_viewport_rect().size.y
	var room := tall * 0.6 - 140.0 if writing else tall * 0.3 - 40.0
	for i in range(n - 1, -1, -1):
		var l: Control = _lines.get_child(i)
		# Behind a window nobody reads it, and over one it's in the way: it waits.
		var window := Controls.menu_open and not writing
		if not window:
			l.set_meta("left", l.get_meta("left") - delta)
		l.visible = i >= n - SHOWN and not window and (writing or l.get_meta("left") > 0.0)
		if l.visible:
			high += l.get_combined_minimum_size().y
			l.visible = high <= room or i == n - 1
		l.modulate.a = 1.0 if writing else clampf(l.get_meta("left"), 0.0, 1.0)
	if not writing and not Controls.menu_open and Controls.tapped("chat"):
		start.call_deferred()
