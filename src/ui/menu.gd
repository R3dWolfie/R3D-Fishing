class_name Menu
extends CanvasLayer
## Title screen, servers, hosting, mods and the pause screen.
## Every page has the same frame, so nothing jumps when you move around.

const SIZE := Vector2(900, 600)
## The keys worth knowing on day one. The rest is under Settings, Controls.
const KEYS := ["reel", "interact", "log", "pick_piece", "take_down", "turn", "put_away", "map", "lamp", "bait", "call", "point", "up", "down", "sprint", "chat", "voice"]
## All there is to know in the other set.
const BLOCK_KEYS := ["use", "hit", "log", "choose", "friends", "up", "down", "sprint", "lamp", "map", "point", "chat"]

var shop := ModShop.new()
var _root := Control.new()
var _page := ""
var _status := ""
var _joining := false
var _looking_up := false
var _launcher := ""
var _cards := {}                 # address -> what the server said
var _lan: Array = []
var _public: Array = []          # open to everyone, from the list on the site
var _public_checked := false
var _lan_checked := false
var _lists := {}                 # mod list address -> what it said
var _play_tab := "Singleplayer"
var _tab := "Installed"
var _update_seen := -1
var _portraits := CharacterPage.Portraits.new()


func _ready() -> void:
	layer = 20
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	add_child(shop)
	add_child(_portraits)
	Net.started.connect(_on_started)
	Net.ended.connect(_on_ended)
	Net.roster_changed.connect(func() -> void:
		if _root.visible and Net.active and _page == "pause":
			_pause())
	_title()
	if Settings.now.updates < 2:
		Updates.look(Settings.now.updates == 0)
	Updates.changed.connect(func() -> void:
		# It also says how far a download is. The buttons only change with the state.
		if Updates.state != _update_seen and _page == "title" and not get_viewport().gui_get_focus_owner() is LineEdit:
			_update_seen = Updates.state
			_title())
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--launcher="):
			var program := arg.trim_prefix("--launcher=")
			if program.is_absolute_path() and FileAccess.file_exists(program):
				_launcher = program
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--join="):
			_join_from_command.call_deferred(arg.trim_prefix("--join="))
			break


func _on_started() -> void:
	_joining = false
	_status = ""
	close()


func _on_ended(reason: String) -> void:
	var trying := _joining
	_joining = false
	_status = reason
	if trying:
		if reason == "This server has a password":
			_ask_password(str(Save.last_played.get("address", "")))
		else:
			_servers()
	else:
		_title()


func close() -> void:
	UiKit.clear(_root)           # so a page that was busy, like the microphone test, stops
	_page = ""                   # and one still waiting for an answer doesn't come back
	_root.visible = false
	Controls.set_menu_open(false)


func open_pause() -> void:
	_pause()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("menu"):
		return
	if not Net.active:
		if _page != "title":
			_title()
		return
	if _root.visible and _page in ["settings", "character"]:
		_pause()
		get_viewport().set_input_as_handled()
	elif _root.visible:
		close()
		get_viewport().set_input_as_handled()
	elif not Controls.menu_open:
		_pause()
		get_viewport().set_input_as_handled()


## The frame. `back` is where the button in the corner goes.
func _frame(page: String, text: String, back: Callable = Callable()) -> VBoxContainer:
	UiKit.clear(_root)
	_page = page
	_root.visible = true
	Controls.set_menu_open(true)
	var col := UiKit.card(_root, int(SIZE.x))
	col.custom_minimum_size = SIZE - Vector2(44, 44)
	var top := UiKit.row(col)
	var l := UiKit.label(text, 40, UiKit.INK, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(l)
	if back.is_valid():
		var b := UiKit.button("Back", Color("8a6a5c"))
		b.custom_minimum_size.x = 110
		b.pressed.connect(back)
		top.add_child(b)
	var middle := VBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 10)
	col.add_child(middle)
	var foot := UiKit.label(_status, 20, UiKit.CORAL.darkened(0.2), false)
	foot.custom_minimum_size = Vector2(SIZE.x - 44, 26)
	foot.clip_text = true
	col.add_child(foot)
	return middle


func _scroll(parent: Control) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	s.add_child(list)
	return list


func _wide(text: String, act: Callable, color := UiKit.SEA) -> Button:
	var b := UiKit.button(text, color)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(act)
	return b


## Once, for whoever played with the old keys. New players never see it.
func _new_keys() -> void:
	var col := _frame("keys", "New controls")
	col.get_parent().custom_minimum_size.y = 0.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	var keys := GridContainer.new()
	keys.columns = 2
	keys.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	keys.add_theme_constant_override("h_separation", 34)
	keys.add_theme_constant_override("v_separation", 8)
	col.add_child(keys)
	for row: Array in [["use", "Uses things and puts them down"], ["hit", "Hits, digs and takes away"], ["log", "Opens your pack, with crafting"], ["friends", "What's next, and your friends"]]:
		var first := Controls.keys_of(row[0])
		var name_ := {"Mouse1": "Left click", "Mouse2": "Right click"}.get(first[0] if not first.is_empty() else "", Controls.key(row[0])) as String
		keys.add_child(UiKit.label(name_, 32, UiKit.SEA.darkened(0.3), false))
		keys.add_child(UiKit.label(row[1], 32, UiKit.INK, false))
	var gap := Control.new()
	gap.custom_minimum_size.y = 26
	col.add_child(gap)
	var both := UiKit.row(col, 16)
	for pair: Array in [["Keep", "block", UiKit.SEA], ["Go back to the old ones", "classic", Color("8a6a5c")]]:
		both.add_child(_wide(pair[0], func() -> void:
			Settings.choose_keys(pair[1])
			_title(), pair[2]))
	var note := UiKit.label("You can change them any time in Settings, Controls", 21, UiKit.INK.lightened(0.15), false)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)


func _title() -> void:
	if Settings.ask_keys:
		_new_keys()
		return
	var page := _frame("title", AppName.NAME)
	page.get_parent().custom_minimum_size.y = 0.0          # only as high as what's in it, the bay is behind it
	var both := UiKit.row(page, 30)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 410
	left.add_theme_constant_override("separation", 12)
	both.add_child(left)
	var who := UiKit.row(left)
	var field := UiKit.field(Save.player_name, "Name")
	Talk.watch(field)
	field.max_length = 16
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text_changed.connect(func(t: String) -> void:
		Save.player_name = t.strip_edges()
		Save.touch())
	who.add_child(field)
	who.add_child(_character_button())
	var where := _last_place()
	if where:
		var b := _wide("Resume", _resume, Color("d08a4a"))
		b.custom_minimum_size.y = 74
		left.add_child(b)
		# What you'd go back to, small, under the word.
		var l := UiKit.label(where, 19, UiKit.PAPER, false)
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -30
		l.offset_bottom = -8
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		for state: String in ["normal", "hover", "pressed"]:
			var box: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
			box.content_margin_bottom = 32
			b.add_theme_stylebox_override(state, box)
	_update_button(left)
	left.add_child(_wide("Play", _play))
	left.add_child(_wide("Settings", _settings))
	left.add_child(_wide("Mods", _mods))
	left.add_child(_wide("Quit", func() -> void: get_tree().quit(), Color("8a6a5c")))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.add_child(right)
	_keys(right, 1)


func _character_button() -> Button:
	var b := UiKit.button("Character")
	_portraits.hang(b, "icon", Save.look_of_me, "head")
	b.add_theme_constant_override("icon_max_width", 40)
	b.add_theme_constant_override("h_separation", 7)
	b.pressed.connect(_character)
	var dot := UiKit.label("", 16, UiKit.INK, false)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var circle := UiKit.box(UiKit.GOLD, UiKit.INK, 0)
	circle.set_border_width_all(2)
	circle.set_corner_radius_all(12)
	dot.add_theme_stylebox_override("normal", circle)
	b.add_child(dot)
	dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -23
	dot.offset_top = -5
	dot.offset_right = 1
	dot.offset_bottom = 19
	var refresh := func() -> void:
		var count := Save.unseen_clothes.size()
		dot.visible = count > 0
		dot.text = str(count)
	refresh.call()
	Save.changed.connect(refresh)
	b.tree_exiting.connect(func() -> void: Save.changed.disconnect(refresh))
	return b


func _character() -> void:
	var back := _pause if Net.active else _title
	var col := _frame("character", "Character", back)
	var page := CharacterPage.new()
	page.portraits = _portraits
	col.add_child(page)


## Only there when a new version wants something from you.
func _update_button(left: Control) -> void:
	var gold := Color("c9962e")
	match Updates.state:
		Updates.State.READY:
			left.add_child(_wide("Restart for %s" % Updates.newest, Updates.restart, gold))
		Updates.State.FOUND:
			left.add_child(_wide("Get %s" % Updates.newest, Updates.download, gold))
		Updates.State.NEEDS_FULL:
			left.add_child(_wide("Download %s" % Updates.newest, Updates.open_page, gold))
		Updates.State.DOWNLOADING:
			_status = "Getting %s" % Updates.newest


func _world_name(slot: int) -> String:
	var known := World.peek(slot)
	return "%s, %s" % [Save.world_names[slot - 1], "day %d" % known.day if known else "new"]


## Where Resume goes, in words, or "" when there's nothing to go back to.
func _last_place() -> String:
	var last := Save.last_played
	if last.get("how", "") == "join":
		return "A server" if Settings.now.hide_addresses and last.get("name", "") == last.get("address", "") else str(last.get("name", last.get("address", "")))
	var slot := _resume_slot()
	if World.peek(slot).is_empty():
		return ""
	return _world_name(slot) + (", open to friends" if last.get("how", "") == "host" else "")


func _resume_slot() -> int:
	return clampi(int(Save.last_played.get("slot", Save.world_slot)), 1, 3)


func _resume() -> void:
	match Save.last_played.get("how", "alone"):
		"join": _try(str(Save.last_played.get("address", "")))
		"host": _open_world(_resume_slot())
		_: _start(_resume_slot())


func _start(slot: int) -> void:
	Save.world_slot = slot
	Save.last_played = {"how": "alone", "slot": slot}
	Save.store()
	Net.play_solo()


func _open_world(slot := 0) -> void:
	if slot > 0:
		Save.world_slot = slot
	Save.last_played = {"how": "host", "slot": Save.world_slot}
	Save.store()
	_status = Net.host({"max_players": Save.host_with.max_players, "password": Save.host_with.password})
	if _status:
		_servers()


# Play: your worlds on one side, everybody else's on the other

func _play() -> void:
	var col := _frame("play", "Play", _title)
	var tabs := UiKit.row(col, 8)
	for t: String in ["Singleplayer", "Multiplayer"]:
		tabs.add_child(_wide(t, func() -> void:
			_play_tab = t
			_play(), UiKit.SEA if t == _play_tab else Color("8a6a5c")))
	if _play_tab == "Singleplayer":
		for slot in [1, 2, 3]:
			_world_card(col, slot)
		if float(Save.tally.get("dawn", 0)) > 0.0:
			col.add_child(_wide("See the beginning again", func() -> void: get_parent().world.dawn.see_again(), Color("a08a78")))
	else:
		_multiplayer(col)


func _world_card(col: Control, slot: int) -> void:
	var known := World.peek(slot)
	var gone := World.thrown_away(slot)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("ece0bd"), Color("c9b78c"), 14))
	col.add_child(panel)
	var row := UiKit.row(panel, 14)
	row.custom_minimum_size.y = 92
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var title := UiKit.field(Save.world_names[slot - 1], "World %d" % slot)
	Talk.watch(title)
	title.max_length = 20
	title.custom_minimum_size.y = 40
	title.text_changed.connect(func(t: String) -> void:
		Save.world_names[slot - 1] = t.strip_edges() if t.strip_edges() else "World %d" % slot
		Save.touch())
	words.add_child(title)
	words.add_child(UiKit.label("Day %d, %d pieces built, %d of 4 lens pieces" % [known.day, known.pieces, known.lens] if known else ("Thrown away" if gone else "Nothing here yet"), 20, UiKit.INK.lightened(0.15), false))
	var small := VBoxContainer.new()
	small.alignment = BoxContainer.ALIGNMENT_CENTER
	small.add_theme_constant_override("separation", 6)
	row.add_child(small)
	small.add_child(_little("Rules", func() -> void:
		SettingsPage.page = "Rules"
		_settings(_play, slot)))
	if gone:
		small.add_child(_little("Bring back", func() -> void:
			World.bring_back(slot)
			_play()))
	elif known:
		var bin := _little("Throw away", Callable())
		bin.pressed.connect(func() -> void:
			if bin.text == "Throw away":
				bin.text = "Really?"
				return
			World.throw_away(slot)
			_play())
		small.add_child(bin)
	var go := UiKit.button("Play" if known else "Start")
	go.custom_minimum_size = Vector2(150, 92)
	go.pressed.connect(_start.bind(slot))
	row.add_child(go)


func _little(text: String, act: Callable) -> Button:
	var b := UiKit.button(text, Color("a08a78"))
	b.custom_minimum_size = Vector2(130, 40)
	b.add_theme_font_size_override("font_size", 22)
	if act.is_valid():
		b.pressed.connect(act)
	return b


func _servers() -> void:
	_play_tab = "Multiplayer"
	_play()


## Servers and joining on the left, opening your own world on the right.
func _multiplayer(col: Control) -> void:
	var both := UiKit.row(col, 18)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	both.add_child(left)
	var add := UiKit.row(left, 8)
	var address := UiKit.field("" if Settings.now.hide_addresses else Save.last_address, "Address")
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.secret = Settings.now.hide_addresses
	add.add_child(address)
	var go := func() -> void:
		_remember_and_try(address.text.strip_edges())
	address.text_submitted.connect(func(_t: String) -> void: go.call())
	var busy := _joining or _looking_up
	var join := UiKit.button("Joining" if busy else "Join")
	join.custom_minimum_size.x = 100
	join.disabled = busy
	join.pressed.connect(go)
	add.add_child(join)
	var again := UiKit.button("Refresh", Color("a08a78"))
	again.pressed.connect(func() -> void:
		_cards.clear()
		_lan_checked = false
		_public_checked = false
		_servers())
	add.add_child(again)
	var list := _scroll(left)
	for s: Dictionary in _public:
		# At home you reach your own public server by its home address, not from outside.
		if not _lan.any(func(l: Dictionary) -> bool: return l.name == s.name):
			_server_row(list, s, false)
	for s: Dictionary in _lan:
		_server_row(list, s, false)
	for s: Dictionary in Save.servers:
		if not (_lan + _public).any(func(l: Dictionary) -> bool: return Net.same_place(l.address, s.address) or Net.same_place(l.get("known_as", l.address), s.address)):
			_server_row(list, s, true)
	if list.get_child_count() == 0:
		var none := UiKit.label("No servers yet. Ones on your network show up by themselves, others by their address", 20, UiKit.INK.lightened(0.15), false)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(none)
	_host_card(both)
	if not _public_checked:
		_public_checked = true
		_find_public()
	if not _lan_checked:
		_lan_checked = true
		_lan = await Net.status.look_around()
		if _page == "play" and _play_tab == "Multiplayer" and not _lan.is_empty():
			_servers()


func _find_public() -> void:
	_public = await Net.status.public_ones()
	if _page == "play" and _play_tab == "Multiplayer" and not _public.is_empty():
		_servers()


func _host_card(both: Control) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 300
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("ece0bd"), Color("c9b78c"), 14))
	both.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var head := UiKit.row(col, 10)
	head.add_child(UiKit.label("Host", 26, UiKit.INK, false))
	var which := _little(_world_name(Save.world_slot), func() -> void:
		Save.world_slot = Save.world_slot % 3 + 1
		Save.store()
		_servers())
	which.clip_text = true
	which.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(which)
	var many := UiKit.label("Up to %d players" % Save.host_with.max_players, 21, UiKit.INK, false)
	col.add_child(many)
	var slide := UiKit.slider(0)
	slide.min_value = 2
	slide.max_value = 32
	slide.step = 1
	slide.value = Save.host_with.max_players
	slide.value_changed.connect(func(v: float) -> void:
		Save.host_with.max_players = int(v)
		Save.touch()
		many.text = "Up to %d players" % int(v))
	col.add_child(slide)
	var secret := UiKit.field(Save.host_with.password, "No password")
	secret.text_changed.connect(func(t: String) -> void:
		Save.host_with.password = t
		Save.touch())
	col.add_child(secret)
	col.add_child(_little("Rules", func() -> void:
		SettingsPage.page = "Rules"
		_settings(_servers)))
	col.add_child(_wide("Open", _open_world))
	var note := UiKit.label("For people outside your network, open port %d on your router" % Net.PORT, 16, UiKit.INK.lightened(0.15), false)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 260
	col.add_child(note)


func _keys(parent: Control, pairs: int) -> void:
	var keys := GridContainer.new()
	keys.columns = pairs * 2
	keys.add_theme_constant_override("h_separation", 18)
	keys.add_theme_constant_override("v_separation", 0)
	parent.add_child(keys)
	for action: String in BLOCK_KEYS if Controls.block() else KEYS:
		keys.add_child(UiKit.label(Controls.key(action), 19, UiKit.SEA.darkened(0.3), false))
		keys.add_child(UiKit.label(Controls.list()[action][0], 19, UiKit.INK, false))


func _server_row(list: Control, s: Dictionary, saved: bool) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("ece0bd"), Color("c9b78c"), 10))
	list.add_child(panel)
	var row := UiKit.row(panel, 12)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var hide: bool = Settings.now.hide_addresses
	var title := UiKit.label("A server" if hide and s.name == s.address else s.name, 24, UiKit.INK, false)
	title.clip_text = true
	words.add_child(title)
	var about := UiKit.label("Asking", 18, UiKit.INK.lightened(0.15), false)
	about.clip_text = true
	words.add_child(about)
	var count := UiKit.label("", 20, UiKit.SEA.darkened(0.35), false)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.custom_minimum_size.x = 96
	row.add_child(count)
	var join := UiKit.button("Join")
	join.custom_minimum_size.x = 90
	join.disabled = _joining or _looking_up
	join.pressed.connect(func() -> void: _try(s.address))
	row.add_child(join)
	if saved:
		var x := UiKit.button("X", Color("a08a78"))
		x.custom_minimum_size.x = 44
		x.pressed.connect(func() -> void:
			Save.servers.erase(s)
			Save.store()
			_servers())
		row.add_child(x)
	if not _cards.has(s.address):
		_cards[s.address] = await Net.status.look_at(s.address)
		if not is_instance_valid(title):
			return
	var card: Dictionary = _cards[s.address]
	if card.has("error"):
		about.text = card.error if hide else "%s, %s" % [Net.plain(s.address), card.error.to_lower()]
		return
	title.text = card.name
	if saved and s.name != card.name:
		s.name = card.name
		Save.store(false)
	if card.version != Net.VERSION:
		about.text = _version_message(card)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if _can_switch(s.address, card):
			join.text = "Switch and join"
		else:
			join.disabled = true
	else:
		about.text = (card.message if card.message else ("" if hide else Net.plain(s.address))) + ("   Mods: " + ", ".join(card.mods) if card.mods else "")
	count.text = "%d/%d%s\n%sday %d" % [card.players, card.max, ", locked" if card.locked else "", "%d ms, " % card.ping if card.ping >= 0 else "", card.day]


func _join_from_command(address: String) -> void:
	await get_tree().process_frame
	if not Net.valid_join_address(address):
		_status = "That address doesn't work"
		_title()
		return
	_remember_and_try(address, false)


func _remember_and_try(address: String, allow_switch := true) -> void:
	if address.is_empty() or _joining or _looking_up:
		return
	Save.last_address = address
	# The X in the server list forgets an address.
	if not Save.servers.any(func(s: Dictionary) -> bool: return s.address == address):
		Save.servers.append({"address": address, "name": address})
	Save.store()
	_try(address, allow_switch)


func _try(address: String, allow_switch := true) -> void:
	if _joining or _looking_up or Net.active:
		return
	address = _way_in(address)
	if not _cards.has(address) or _cards[address].has("error"):
		_looking_up = true
		_status = "Looking for the server"
		_servers()
		_cards[address] = await Net.status.look_at(address)
		if _cards[address].has("error") and _page == "play":
			# Maybe it's in this very house.
			if _public.is_empty():
				_public = await Net.status.public_ones()
			if _lan.is_empty() and not _public.is_empty():
				_lan = await Net.status.look_around()
			var near := _way_in(address)
			if near != address:
				address = near
				_cards[address] = await Net.status.look_at(address)
		_looking_up = false
		_status = ""
		if _page != "play" or Net.active:
			return
	var card: Dictionary = _cards.get(address, {})
	if card.get("version", Net.VERSION) != Net.VERSION:
		if allow_switch and _can_switch(address, card):
			_switch_and_join(address, card.game_version)
		else:
			_status = _version_message(card)
			_servers()
		return
	if card.get("locked", false):
		_ask_password(address)
		return
	_connect(address, "")


## Most routers won't let you out and back in by your own front door, so a public server
## in the same house is reached by its home address.
func _way_in(address: String) -> String:
	for open: Dictionary in _public:
		if [open.address, open.get("known_as", ""), open.get("direct", "")].any(func(a: String) -> bool: return not a.is_empty() and Net.same_place(a, address)):
			for near: Dictionary in _lan:
				if near.name == open.name:
					return near.address
			return open.address
	return address


func _version_message(card: Dictionary) -> String:
	var version: String = card.get("game_version", "")
	if version.is_empty():
		return "Other version of the game"
	var line := "This server runs %s" % version
	if _launcher.is_empty():
		line += ". The launcher can switch versions for you."
	return line


func _can_switch(address: String, card: Dictionary) -> bool:
	var version: String = card.get("game_version", "")
	return not _launcher.is_empty() and ServerStatus.valid_release(version) and Net.valid_join_address(address) \
		and version != ProjectSettings.get_setting("application/config/version", "")


func _switch_and_join(address: String, version: String) -> void:
	var args := PackedStringArray()
	if DisplayServer.get_name() == "headless":
		args.append_array(["--headless", "--audio-driver", "Dummy"])
	args.append_array(["--", "--play=" + version, "--join=" + address])
	var pid := 0
	if OS.get_name() == "Linux" and DisplayServer.get_name() == "headless" and OS.has_environment("R3D_LAUNCHER_TEST_LIMITS"):
		var limited := PackedStringArray(["120", "nice", "-n", "19", "taskset", "-c", "16-19", _launcher])
		limited.append_array(args)
		pid = OS.create_process("timeout", limited)
	else:
		pid = OS.create_process(_launcher, args)
	if pid > 0:
		get_tree().quit()
	else:
		_status = "Could not open the launcher"
		_servers()


func _ask_password(address: String) -> void:
	var col := _frame("password", "Password", _servers)
	col.add_child(UiKit.label(_cards.get(address, {}).get("name", address), 24, UiKit.INK, false))
	var field := UiKit.field("", "Password")
	field.secret = true
	col.add_child(field)
	field.text_submitted.connect(func(t: String) -> void: _connect(address, t))
	col.add_child(_wide("Join", func() -> void: _connect(address, field.text)))
	field.grab_focus.call_deferred()


func _connect(address: String, secret: String) -> void:
	Save.last_played = {"how": "join", "address": address, "name": str(_cards.get(address, {}).get("name", address))}
	Save.store()
	_status = Net.join(address, secret)
	_joining = _status.is_empty()
	if _joining:
		_status = "Joining" if Settings.now.hide_addresses else "Joining %s" % Net.plain(address)
	_servers()


# Mods

func _mods() -> void:
	var col := _frame("mods", "Mods", _title)
	var tabs := UiKit.row(col)
	for t: String in ["Installed", "Browse"]:
		tabs.add_child(_wide(t, func() -> void:
			_tab = t
			_status = ""
			_mods(), UiKit.SEA if t == _tab else Color("8a6a5c")))
	if _tab == "Installed":
		_installed(col)
	else:
		_browse(col)


func _mod_row(list: Control, m: Dictionary, note: String) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("ece0bd"), Color("c9b78c"), 10))
	list.add_child(panel)
	var row := UiKit.row(panel, 10)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	words.add_child(UiKit.label("%s  %s" % [m.name, m.version] + ("  by %s" % m.author if m.author else ""), 22, UiKit.INK, false))
	var about := UiKit.label(m.about + ("  " + note if note else ""), 18, UiKit.INK.lightened(0.15), false)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 420
	words.add_child(about)
	return row


func _installed(col: Control) -> void:
	var list := _scroll(col)
	for id: String in Mods.found:
		var m: Dictionary = Mods.found[id]
		var on := Save.mods_on.has(id)
		var code := "Runs code when you host." if m.server_code else ""
		var row := _mod_row(list, m, code)
		if m.client_code:
			var may := Save.mod_scripts.has(id)
			var allow := UiKit.button("Code: allowed" if may else "Allow code", UiKit.SEA if may else UiKit.CORAL)
			allow.pressed.connect(func() -> void:
				if may:
					Save.mod_scripts.erase(id)
					_status = ""
				else:
					Save.mod_scripts.append(id)
					_status = "%s can now do anything a program can on this computer. Only allow mods you trust" % m.name
				Save.store()
				_mods())
			row.add_child(allow)
		var toggle := UiKit.button("On" if on else "Off", UiKit.SEA if on else Color("a08a78"))
		toggle.custom_minimum_size.x = 80
		toggle.pressed.connect(func() -> void:
			if on:
				Save.mods_on.erase(id)
			else:
				Save.mods_on.append(id)
				if m.server_code:
					_status = "%s runs its own code when you host. Only use mods you trust" % m.name
			Save.store()
			_mods())
		row.add_child(toggle)
		var bin := UiKit.button("X", Color("a08a78"))
		bin.pressed.connect(func() -> void:
			if bin.text == "X":
				bin.text = "Sure?"
				return
			ModShop.remove(id)
			_mods())
		row.add_child(bin)
	for dir: String in Mods.broken:
		var l := UiKit.label("%s: %s" % [dir, Mods.broken[dir]], 20, UiKit.bad(), false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)
	if Mods.found.is_empty() and Mods.broken.is_empty():
		list.add_child(UiKit.label("No mods yet. Browse for some, or drop a folder in the mods folder", 21, UiKit.INK.lightened(0.15), false))
	var foot := UiKit.row(col)
	foot.add_child(_wide("Open mods folder", func() -> void: OS.shell_open(ProjectSettings.globalize_path(Mods.folder))))
	foot.add_child(_wide("Look again", func() -> void:
		Mods.scan()
		_mods()))


func _browse(col: Control) -> void:
	var add := UiKit.row(col)
	var field := UiKit.field("", "Address of a mod list")
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.add_child(field)
	var go := func() -> void:
		var at := field.text.strip_edges()
		if at and not Save.mod_sources.has(at):
			Save.mod_sources.append(at)
			Save.store()
		_mods()
	field.text_submitted.connect(func(_t: String) -> void: go.call())
	var b := UiKit.button("Add list")
	b.pressed.connect(go)
	add.add_child(b)
	var list := _scroll(col)
	for source: String in Save.mod_sources:
		var got: Dictionary = _lists.get(source, {})
		var head := UiKit.row(list)
		var l := UiKit.label("%s%s" % [got.get("name", source), ": " + got.error.to_lower() if got.has("error") else ("" if got else ", asking")], 20, UiKit.SEA.darkened(0.35), false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		head.add_child(l)
		var x := UiKit.button("X", Color("a08a78"))
		x.custom_minimum_size = Vector2(40, 34)
		x.pressed.connect(func() -> void:
			Save.mod_sources.erase(source)
			_lists.erase(source)
			Save.store()
			_mods())
		head.add_child(x)
		for m: Dictionary in got.get("mods", []):
			var have: Dictionary = Mods.found.get(m.id, {})
			var row := _mod_row(list, m, "Has code." if m.scripts else "")
			var get_it := UiKit.button("Installed" if have.get("version", "") == m.version else ("Update" if have else "Get"))
			get_it.custom_minimum_size.x = 110
			get_it.disabled = have.get("version", "") == m.version
			get_it.pressed.connect(func() -> void:
				get_it.disabled = true
				get_it.text = "Getting"
				var why := await shop.fetch(m)
				_status = why if why else "%s is installed. Switch it on under Installed" % m.name
				if _page == "mods":
					_mods())
			row.add_child(get_it)
		if got.is_empty():
			_ask_list(source)
	if Save.mod_sources.is_empty():
		var note := UiKit.label("Mods come from lists. Anyone can make one: put your mods in a folder, run tools/pack_mods.py and upload what it makes.", 20, UiKit.INK.lightened(0.15), false)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(note)


func _ask_list(source: String) -> void:
	_lists[source] = await shop.browse(source)
	if _page == "mods" and _tab == "Browse":
		_mods()


# Pause

func _settings(back := Callable(), slot := 0) -> void:
	if not back.is_valid():
		back = _pause if Net.active else _title
	var foot: Array = []
	var page := SettingsPage.new()
	page.world_slot = slot
	page.say = func(text: String) -> void:
		if not foot.is_empty() and is_instance_valid(foot[0]):
			foot[0].text = text
	_status = "Point at something to read what it does"
	var col := _frame("settings", "Settings", back)
	foot.append(col.get_parent().get_child(-1))
	foot[0].add_theme_color_override("font_color", UiKit.INK.lightened(0.1))
	foot[0].add_theme_font_size_override("font_size", 20)
	foot[0].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot[0].custom_minimum_size.y = 48
	_status = ""
	col.add_child(page)
	if Net.active:
		Controls.pausing = true
		Controls.menus_changed.emit()


func _pause() -> void:
	Controls.pausing = true
	var both := UiKit.row(_frame("pause", str(Net.rule("name")) if Net.roster.size() > 1 and Net.rule("name") else "Paused"), 30)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 420
	left.add_theme_constant_override("separation", 10)
	both.add_child(left)
	left.add_child(_wide("Back to it", close))
	left.add_child(_character_button())
	left.add_child(_wide("Settings", _settings))
	left.add_child(_wide("Take a picture", func() -> void:
		close()
		await get_tree().create_timer(0.15).timeout
		Controls.take_photo(), Color("a08a78")))
	if Net.active and multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		left.add_child(_wide("Open to LAN", _open_to_lan, Color("6f8f6a")))
	left.add_child(_wide("Leave", func() -> void: Net.leave(), Color("8a6a5c")))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	both.add_child(right)
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		var names: Array = Net.roster.keys().map(func(id: int) -> String: return Net.name_of(id))
		var who := UiKit.label("%d of %d here: %s" % [names.size(), int(Net.rule("max_players")), ", ".join(names)], 20, UiKit.INK, false)
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		who.max_lines_visible = 2             # a full world has more names than room
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		right.add_child(who)
		if multiplayer.is_server():
			var at := UiKit.label("Your address is hidden, see Settings, Online" if Settings.now.hide_addresses else "Friends join: " + " or ".join(_addresses()), 20, UiKit.SEA.darkened(0.3), false)
			at.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			right.add_child(at)
	_keys(right, 1)


func _open_to_lan(port := Net.PORT) -> void:
	_status = Net.open_to_lan({"port": port, "max_players": Save.host_with.max_players, "password": Save.host_with.password})
	_pause()
	_status = ""
	# Time can't stop for one person any more.
	Controls.menus_changed.emit()


func _addresses() -> PackedStringArray:
	## Home network and VPN addresses, skipping the usual container ones.
	var out := PackedStringArray()
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("100."):
			out.append(ip)
	return out.slice(0, 3) if out.size() else PackedStringArray(["127.0.0.1"])
