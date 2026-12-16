class_name Menu
extends CanvasLayer
## Title screen and pause screen.

var _root := Control.new()
var _col: VBoxContainer
var _status := ""
var _joining := false


func _ready() -> void:
	layer = 20
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	Net.started.connect(_on_started)
	Net.ended.connect(_on_ended)
	Net.roster_changed.connect(func() -> void:
		if _root.visible and Net.active:
			_pause())
	_title()


func _on_started() -> void:
	_joining = false
	_status = ""
	close()


func _on_ended(reason: String) -> void:
	_joining = false
	_status = reason
	_title()


func close() -> void:
	_root.visible = false
	Controls.set_menu_open(false)


func open_pause() -> void:
	_pause()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("menu") or not Net.active:
		return
	if _root.visible:
		close()
		get_viewport().set_input_as_handled()
	elif not Controls.menu_open:
		_pause()
		get_viewport().set_input_as_handled()


func _fresh(width: int) -> void:
	UiKit.clear(_root)
	_root.visible = true
	Controls.set_menu_open(true)
	_col = UiKit.card(_root, width)


func _title() -> void:
	_fresh(440)
	var heading := UiKit.label("Fishing Game", 52, UiKit.INK, false)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(heading)

	var who := UiKit.row(_col)
	var field := UiKit.field(Save.player_name, "Name")
	field.max_length = 16
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text_changed.connect(func(t: String) -> void: Save.player_name = t.strip_edges())
	who.add_child(field)
	var swatch := UiKit.button("", Critter.COLORS[Save.color % Critter.COLORS.size()])
	swatch.custom_minimum_size = Vector2(46, 46)
	swatch.tooltip_text = "Fur colour"
	swatch.pressed.connect(func() -> void:
		Save.color = (Save.color + 1) % Critter.COLORS.size()
		Save.store()
		_title())
	who.add_child(swatch)

	var known := World.peek(Save.world_slot)
	var slot := UiKit.button("World %d, %s" % [Save.world_slot, "day %d" % known.day if known else "new"], Color("d08a4a"))
	slot.pressed.connect(func() -> void:
		Save.world_slot = Save.world_slot % 3 + 1
		Save.store()
		_title())
	_col.add_child(slot)
	var solo := UiKit.button("Play solo")
	solo.pressed.connect(func() -> void:
		Save.store()
		Net.play_solo())
	_col.add_child(solo)
	var host := UiKit.button("Host co-op")
	host.pressed.connect(func() -> void:
		Save.store()
		_status = Net.host()
		if _status:
			_title())
	_col.add_child(host)

	var line := UiKit.row(_col)
	var address := UiKit.field(Save.last_address, "Host's IP")
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(address)
	var join := UiKit.button("Joining" if _joining else "Join")
	join.custom_minimum_size.x = 110
	join.disabled = _joining
	var go := func() -> void:
		Save.last_address = address.text.strip_edges()
		Save.store()
		_status = Net.join(address.text)
		_joining = _status.is_empty()
		_title()
	join.pressed.connect(go)
	address.text_submitted.connect(func(_t: String) -> void: go.call())
	line.add_child(join)

	if _status:
		_col.add_child(UiKit.label(_status, 20, UiKit.CORAL.darkened(0.2), false))
	var quit := UiKit.button("Quit", Color("8a6a5c"))
	quit.pressed.connect(func() -> void: get_tree().quit())
	_col.add_child(quit)


func _pause() -> void:
	_fresh(620)
	if Net.roster.size() > 1 or multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		var names: Array[String] = []
		for id: int in Net.roster:
			names.append(Net.name_of(id))
		_col.add_child(UiKit.label(", ".join(names), 22, UiKit.INK, false))
		if multiplayer.is_server():
			_col.add_child(UiKit.label("Friends join: " + " or ".join(_addresses()), 22, UiKit.SEA.darkened(0.3), false))
	var back := UiKit.button("Back to it")
	back.pressed.connect(close)
	_col.add_child(back)
	for item: Array in [["Mouse", "sensitivity"], ["Volume", "volume"], ["Music", "music"]]:
		var r := UiKit.row(_col)
		var l := UiKit.label(item[0], 22, UiKit.INK, false)
		l.custom_minimum_size.x = 100
		r.add_child(l)
		var s := UiKit.slider(Save.get(item[1]))
		s.value_changed.connect(func(v: float) -> void:
			Save.set(item[1], v)
			Sfx.set_volume(Save.volume))
		s.drag_ended.connect(func(_c: bool) -> void: Save.store())
		r.add_child(s)
	var keys := GridContainer.new()
	keys.columns = 4
	keys.add_theme_constant_override("h_separation", 18)
	_col.add_child(keys)
	for pair: Array in [["LMB", "Use what you hold"], ["Wheel", "Hook depth, turn piece"], ["1 to 7", "Tools"], ["Q", "Last tool"], ["E", "Use, pick up"], ["Tab", "Pack, crafting"], ["M", "Map"], ["RMB", "Pick a piece"], ["X", "Take down"], ["B", "Glow bait"], ["F", "Lamp"], ["Space", "Jump, swim up"], ["Ctrl", "Swim down"], ["F11", "Fullscreen"]]:
		keys.add_child(UiKit.label(pair[0], 20, UiKit.SEA.darkened(0.3), false))
		keys.add_child(UiKit.label(pair[1], 20, UiKit.INK, false))
	var leave := UiKit.button("Leave", Color("8a6a5c"))
	leave.pressed.connect(func() -> void: Net.leave())
	_col.add_child(leave)


func _addresses() -> PackedStringArray:
	## Home network and VPN addresses, skipping the usual container ones.
	var out := PackedStringArray()
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("100."):
			out.append(ip)
	return out.slice(0, 3) if out.size() else PackedStringArray(["127.0.0.1"])
