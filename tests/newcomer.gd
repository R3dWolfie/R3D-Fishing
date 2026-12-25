class_name Newcomer
extends Bot
## Somebody who starts today: presses real keys, walks, clicks buttons where they are on the
## screen, and writes down every word the game shows, with the money and the time beside it.

const KEYS := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "up": KEY_SPACE, "down": KEY_CTRL, "sprint": KEY_SHIFT, "interact": KEY_E,
	"take_down": KEY_X, "turn": KEY_R, "log": KEY_TAB, "map": KEY_M, "bait": KEY_B, "call": KEY_H, "put_away": KEY_P, "lamp": KEY_F, "point": KEY_Z, "last_tool": KEY_Q,
	"slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3, "slot4": KEY_4, "slot5": KEY_5, "slot6": KEY_6, "slot7": KEY_7, "slot8": KEY_8, "slot9": KEY_9, "menu": KEY_ESCAPE}
const MICE := {"reel": MOUSE_BUTTON_LEFT, "pick_piece": MOUSE_BUTTON_RIGHT}

var folder := ""                   # pictures go here when there's a screen
var shot := 0
var seen := {}
var quiet := false
var began := 0.0
var _watch := false
var _last := ""


func _enter_tree() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")


func stamp() -> String:
	var mins := (Engine.get_physics_frames() - began) / 60.0 / 60.0
	return "[%5.1f min, $%d]" % [mins, Save.money]


func say(words: String) -> void:
	print("%s %s" % [stamp(), words])


## The key itself, as the settings have it.
func _real(action: String, on: bool) -> void:
	var ev := Controls.event_for(Controls.keys_of(action)[0])
	ev.pressed = on
	if ev is InputEventMouseButton:
		ev.position = get_viewport().get_visible_rect().size * 0.5
		ev.global_position = ev.position
	else:
		ev.keycode = ev.physical_keycode
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func press(action: String, on := true) -> void:
	if Controls.block() and (KeySets.HOME.has(action) or _stands_in.has(action)):
		await super(action, on)
		return
	if Controls.block() and KeySets.BLOCK.has(action):
		if on != Input.is_action_pressed(action):
			_real(action, on)
		return
	if on == Input.is_action_pressed(action):
		return
	if KEYS.has(action):
		var k := InputEventKey.new()
		k.physical_keycode = KEYS[action]
		k.keycode = KEYS[action]
		k.pressed = on
		Input.parse_input_event(k)
	elif MICE.has(action):
		var m := InputEventMouseButton.new()
		m.button_index = MICE[action]
		m.position = get_viewport().get_visible_rect().size * 0.5
		m.global_position = m.position
		m.pressed = on
		Input.parse_input_event(m)
	else:
		super(action, on)
	Input.flush_buffered_events()


func tap(action: String) -> void:
	# A window ignores keys for its first eighth of a second, by the clock on the wall.
	while action in ["log", "friends", "map"] and main.hud != null and not main.hud.panels.kind.is_empty() and Time.get_ticks_msec() - main.hud.panels._opened_at < 140:
		await get_tree().process_frame
	if Controls.block() and KeySets.HOME.has(action):
		await super(action)
		return
	press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	press(action, false)
	await get_tree().physics_frame


func begin_watch() -> void:
	began = Engine.get_physics_frames()
	_watch = true
	RenderingServer.render_loop_enabled = false


func _physics_process(_d: float) -> void:
	if not _watch or main == null or not Net.active or me() == null:
		return
	var hud: Hud = main.hud
	for row: Array in [["line", hud.first_line.text if hud.first_line.visible else ""], ["card", hud.deeds.words()], ["prompt", hud._prompt.text], ["note", hud._note.text if hud._note_left > 0.0 else ""], ["side", hud._side.text], ["keys", hud._build_hint.text]] + hud._feed.get_children().map(func(l: Label) -> Array: return ["feed", l.text]):
		for line: String in String(row[1]).split("\n", false):
			if not seen.has(row[0] + line):
				seen[row[0] + line] = true
				if not quiet:
					say("    %s: %s" % [row[0], line])


## All words of the open window, top to bottom.
func window_words() -> PackedStringArray:
	var out := PackedStringArray()
	for n: Node in _windows():
		if (n is Label or n is Button or n is LineEdit) and n.is_visible_in_tree() and not String(n.text).strip_edges().is_empty():
			out.append(("[%s]" if n is Button and not n.disabled else ("(%s)" if n is Button else "%s")) % String(n.text).replace("\n", " / "))
	return out


func _windows() -> Array:
	var from: Node = main.hud.panels if not main.hud.panels.kind.is_empty() else main.menu
	return from.find_children("*", "Control", true, false)


func read_window() -> void:
	say("window %s: %s" % [main.hud.panels.kind, " | ".join(window_words())])


func button(words: String, beside := "") -> Button:
	## The button that says `words`, or the one in the same row as `beside`.
	var best: Button = null
	for n: Node in _windows():
		if beside and n is Label and n.text.split("\n")[0] == beside and n.is_visible_in_tree():
			var up: Node = n
			for i in 5:
				up = up.get_parent()
				if up == null:
					break
				for b: Node in up.find_children("*", "Button", true, false):
					if b.text == words or words.is_empty():
						return b
		elif beside.is_empty() and n is Button and n.is_visible_in_tree():
			var on := PackedStringArray([n.text])
			for l: Node in n.find_children("*", "Label", true, false):
				on.append(l.text)
			if words in on:
				return n
			if best == null and n.text.begins_with(words) and not words.is_empty():
				best = n
	return best


## A real click in the middle of a button, after scrolling it into view.
func click(words: String, beside := "") -> bool:
	var b := button(words, beside)
	if b == null:
		check(false, "there's a button %s %s in %s" % [words, beside, main.hud.panels.kind])
		return false
	return await click_on(b)


func click_on(b: Control, which := MOUSE_BUTTON_LEFT) -> bool:
	var up: Node = b.get_parent()
	while up != null and up is not ScrollContainer:
		up = up.get_parent()
	if up != null:
		(up as ScrollContainer).ensure_control_visible(b)
		await get_tree().process_frame
		await get_tree().process_frame
	if b is Button and b.disabled:
		check(false, "the button %s can be clicked" % b.text)
		return false
	var at := b.get_global_rect().get_center()
	var screen := get_viewport().get_visible_rect()
	if not screen.has_point(at):
		check(false, "the button %s is on the screen (%s)" % [b.get("text"), at])
	for step in 3:
		var ev: InputEventMouse
		if step == 0:
			ev = InputEventMouseMotion.new()
		else:
			ev = InputEventMouseButton.new()
			ev.button_index = which
			ev.pressed = step == 1
		ev.position = at
		ev.global_position = at
		get_viewport().push_input(ev, true)
		await get_tree().process_frame
	await wait(0.15)
	return true


func close_window() -> void:
	if not main.hud.panels.kind.is_empty():
		main.hud.panels.close()
	await wait(0.1)


## Walks (or swims) there with the keys, jumps when stuck. True when close.
func walk_to(to: Vector3, close := 1.2, seconds := 40.0, run := true) -> bool:
	var stuck := 0.0
	var was := me().global_position
	var left := seconds
	press("sprint", run)
	press("forward")
	while left > 0.0:
		var flat := Vector2(to.x - me().global_position.x, to.z - me().global_position.z)
		if flat.length() < close or me().frozen:
			break
		me().yaw = atan2(-flat.x, -flat.y)
		me().pitch = 0.0
		await get_tree().physics_frame
		left -= 1.0 / 60.0
		if me().global_position.distance_to(was) < 0.02:
			stuck += 1.0 / 60.0
		else:
			stuck = maxf(0.0, stuck - 0.5 / 60.0)
		was = me().global_position
		press("up", stuck > 0.3 and fmod(stuck, 0.8) < 0.4)
		if stuck > 1.0:
			# Something is in the way: a few steps to one side of it, then on.
			stuck = 0.0
			press("up", false)
			me().yaw += (1.35 if randf() < 0.5 else -1.35) + randf_range(-0.3, 0.3)
			await wait(randf_range(0.5, 1.3))
			left -= 1.0
	for a: String in ["forward", "sprint", "up", "left", "right"]:
		press(a, false)
	await get_tree().physics_frame
	var there := Vector2(to.x - me().global_position.x, to.z - me().global_position.z).length() < close + 0.4
	if not there:
		say("did not get to %s: at %s, floor %s, sitting %s, menu %s, window '%s', frozen %s" % [to, me().global_position, me().is_on_floor(), me().sitting, Controls.menu_open, main.hud.panels.kind, me().frozen])
	return there


func look_at_piece(p: Base.Piece, up := 0.5) -> void:
	face(p.pos + Vector3.UP * up)
	await wait(0.15)


## Turns the hotbar with number keys to where `entry` is.
func take_up(entry: String) -> bool:
	var i := Save.hotbar.find(entry)
	if i < 0:
		return false
	await tap("slot%d" % (i + 1))
	await wait(0.15)
	return true


func picture(name_: String) -> void:
	shot += 1
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		say("PICTURE %02d %s" % [shot, name_])
		return
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await RenderingServer.frame_post_draw
	var at := folder.path_join("%02d_%s.png" % [shot, name_])
	get_viewport().get_texture().get_image().save_png(at)
	RenderingServer.render_loop_enabled = false      # nothing is drawn between pictures, so it runs fast
	say("PICTURE %s" % at)
