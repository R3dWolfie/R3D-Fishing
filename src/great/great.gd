class_name Great
extends Node3D
## A bell at the end of the home pier that hangs there once the world is ready for it, and the
## one night that begins when it's rung. The host says when; from then on it all follows from
## how long ago that was. Once in a world.

const T := preload("res://src/great/great_times.gd")
const BELL := Vector3(-1.22, Scenery.DECK, -60.75)
const REACH := 3.4
const ASKED := 14.0                # so long the question stands
const TOO_FAR := 150.0             # from the pier's end
const REMEMBER := 20               # days until somebody who doesn't come isn't missed any more

## What the rest of the game asks for. All as usual unless it's that night.
static var calm := 0.0             # 1: no rain, no wind, no clouds
static var scare := 0.0            # 1: the small fish are gone
static var words := 1.0            # how much of the writing on the screen is there
static var breath := 0.0           # a warm wind from the north

var world: World
var open_for_tests := false        # hangs the bell up without waiting for anything
var grown := func() -> int: return 0         # how many of the three little ones are grown: to be connected
var began := -1.0                  # world time when the bell was rung
var done := false
var t := -1.0
var show_node: GreatShow
var _known := {}                   # who has been in this world: token -> [name, day]
var _hangs := false
var _bell: Node3D
var _swing := 9.0
var _question := ""
var _question_left := 0.0
var _after := {}                   # peer -> when they may ask again
var _dark := {}                    # lamp -> the mask it had
var _lights: Array = []
var _lights_stamp := Vector3i(-1, 0, 0)
var _look_left := 0.0
var _count_left := 0.0
var _layer: CanvasLayer
var _line: Label
var _caption: Label
var _line_left := 0.0
var _caption_left := 0.0
var _far_before := 0.0
var _told := {}                    # which lines were said on this night


func _ready() -> void:
	Net.roster_changed.connect(_remember)
	RenderingServer.global_shader_parameter_set("lamp_hush", Vector4.ZERO)
	if Net.dedicated or DisplayServer.get_name() == "headless" and not OS.get_cmdline_user_args().has("--great-looks"):
		return
	_layer = CanvasLayer.new()
	_layer.layer = 12                       # over windows, for whoever has one open
	add_child(_layer)
	_line = _label(30, 0.24)
	_caption = _label(22, 0.90)


func _label(size: int, at: float) -> Label:
	var l := UiKit.label("", size, UiKit.FOAM)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.anchor_top = at
	l.anchor_bottom = at
	l.offset_left = 60
	l.offset_right = -60
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.theme = UiKit.theme()
	l.hide()
	_layer.add_child(l)
	return l


func reset() -> void:
	_stop()
	began = -1.0
	done = false
	t = -1.0
	_known.clear()
	_after.clear()
	_question = ""
	_hang(false)


func save_state() -> Dictionary:
	return {"done": done, "known": _known}


func load_state(data: Variant) -> void:
	var state: Dictionary = data if data is Dictionary else {}
	done = state.get("done") is bool and state.done
	var known: Variant = state.get("known")
	if known is Dictionary:
		for token: Variant in known:
			var row: Variant = known[token]
			if token is String and row is Array and row.size() == 2 and row[0] is String and row[1] is int and _known.size() < 64:
				_known[token] = [str(row[0]).left(24), int(row[1])]


func send_to(peer: int) -> void:
	_state.rpc_id(peer, began, done, _hangs)


## The host changed how long a day is.
func shift(by: float) -> void:
	if began >= 0.0:
		began += by


func showing() -> bool:
	return began >= 0.0


## Is this world ready for it? Connected to the little ones and the lighthouse later on.
func ready() -> bool:
	return open_for_tests or int(grown.call()) >= 3 and world.goal.burning


# ------------------------------------------------------------------ the bell

func _hang(on: bool) -> void:
	_hangs = on
	if on and _bell == null and not Net.dedicated:
		_bell = GreatBell.make()
		_bell.position = BELL
		add_child(_bell)
	elif not on and _bell != null:
		_bell.queue_free()
		_bell = null


## The words under the bell and what E does there. True when it has the prompt.
func hands(h: Hands) -> bool:
	if not _hangs or showing():
		return false
	var p := h.player
	var to := BELL + Vector3(0, 1.45, 0) - p.eye()
	if to.length() > REACH or to.normalized().dot(p.look_basis() * Vector3.FORWARD) < 0.90 or p.swimming:
		_question_left = minf(_question_left, 4.0)
		return false
	if done:
		h.prompt = "E  Ring"
	elif not Clock.is_night():
		h.prompt = "An old bell. It's for the night"
		return true
	elif _question_left > 0.0:
		h.prompt = _question + "\nE  Ring it"
	else:
		h.prompt = "An old bell\nE  Ring it"
	if Controls.tapped("interact"):
		_ask.rpc_id(1, _question_left > 0.0)
	return true


@rpc("any_peer", "reliable", "call_local")
func _ask(sure: bool) -> void:
	if not multiplayer.is_server() or not Net.active or not _hangs or showing():
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	var now := Clock.now
	if p == null or absf(now - float(_after.get(peer, -9.0))) < 0.4 or p.global_position.distance_to(BELL) > REACH + 1.5 or p.asleep:
		return
	_after[peer] = now
	if done:
		_rung.rpc()
	elif Clock.is_night() and ready():
		if sure and now < float(_after.get("asked", -1.0)):
			start()
		else:
			_after["asked"] = now + ASKED + 1.0
			_answer.rpc_id(peer, missing(peer))


## Who would miss it. Asked once, before anything happens.
func missing(asker: int) -> String:
	var out := PackedStringArray()
	var here := {}
	for id: int in world.players:
		here[_token(id)] = true
		var p: Player = world.players[id]
		if id == asker:
			continue
		if p.asleep:
			out.append("%s is asleep" % Net.name_of(id))
		elif p.global_position.y < -2.5:
			out.append("%s is under water" % Net.name_of(id))
		elif p.global_position.distance_to(BELL) > TOO_FAR:
			out.append("%s is far away" % Net.name_of(id))
	for token: String in _known:
		if not here.has(token) and Clock.day() - int(_known[token][1]) <= REMEMBER:
			out.append("%s isn't here tonight" % _known[token][0])
	var more := out.size() - 3
	if more > 0:
		out = out.slice(0, 3)
		out.append("and %d more" % more)
	return "Is everybody here?" + (" " + ", ".join(out) if not out.is_empty() else "")


func _token(id: int) -> String:
	return str(Net.people.get(id, {}).get("token", "host" if id == 1 else ""))


## Host: whoever comes is somebody to wait for, the next time.
func _remember() -> void:
	if not Net.active or not multiplayer.is_server():
		return
	for id: int in Net.roster:
		var token := _token(id)
		if token and id != 1:
			_known[token] = [Net.name_of(id).left(24), Clock.day()]


@rpc("authority", "reliable", "call_local")
func _answer(question: String) -> void:
	_question = question
	_question_left = ASKED


@rpc("authority", "reliable", "call_local")
func _rung() -> void:
	_swing = 0.0
	if not Net.dedicated:
		Sfx.play_at("pier_bell", BELL + Vector3(0, 1.4, 0), 3.0, 0.72, 220.0)


# ------------------------------------------------------------------ that night

## Host: it begins now, for everybody.
func start() -> void:
	if showing() or done:
		return
	world.base.wake_sleepers()
	_rung.rpc()
	_state.rpc(Clock.now, false, true)


@rpc("authority", "reliable", "call_local")
func _state(since: float, over: bool, hangs: bool) -> void:
	done = over
	_hang(hangs)
	if since < 0.0:
		if showing():
			_stop()
		began = -1.0
		return
	began = since
	t = Clock.now - began
	_question_left = 0.0


func _process(delta: float) -> void:
	_swing += delta
	if _bell != null:
		GreatBell.swing(_bell, _swing, world.wind.now)
	_question_left -= delta
	_count_left -= delta
	if _count_left <= 0.0:
		_count_left = 1.0
		if Net.active and multiplayer.is_server() and not showing():
			var hangs := done or ready()
			if hangs != _hangs:
				_state.rpc(-1.0, done, hangs)
	_words(delta)
	if not showing() or not Net.active:
		return
	# Our own clock, pulled gently towards the shared one: that jumps a little now and then.
	var should := Clock.now - began
	t += delta
	t = should if absf(should - t) > 1.5 else t + clampf(should - t, -0.3 * delta, 0.3 * delta)
	if t > T.OVER or t < -2.0:
		if multiplayer.is_server():
			done = done or t > T.OVER
			_state.rpc(-1.0, done, _hangs)
			world.save_world()
		elif t > T.OVER + 6.0:
			_stop()                      # the host said so, or it's gone
			began = -1.0
		return
	scare = 1.0 if t > T.HUSH and t < T.LAMPS else 0.0
	calm = smoothstep(0.0, 14.0, t) * (1.0 - smoothstep(T.LAMPS + 1.0, T.OVER, t))
	breath = T.between(t, T.BREATH, T.BREATH + 0.9, T.BREATH + 3.5, T.BREATH + 6.5)
	_sea()
	if multiplayer.is_server():
		_nobody_hurt()
	if Net.dedicated:
		return
	Mood.night_held = smoothstep(0.0, 15.0, t) * (1.0 - smoothstep(T.LAMPS, T.OVER, t))
	words = 1.0 - T.between(t, T.HUSH - 5.0, T.HUSH - 1.0, T.LAMPS + 2.0, T.LAMPS + 5.0)
	if world.me != null and world.me.angler.state == Angler.State.FIGHT:
		words = 1.0                    # whoever has a fish on still needs to see it
	_sky()
	_lamps(delta)
	_tell()
	if show_node == null:
		show_node = GreatShow.new()
		show_node.world = world
		add_child(show_node)
	show_node.t = t


## Everything as it was.
func _stop() -> void:
	calm = 0.0
	scare = 0.0
	breath = 0.0
	words = 1.0
	Mood.night_held = 0.0
	Ocean.level = Vector4(0, 0, 0, 1)
	RenderingServer.global_shader_parameter_set("sea_level", Ocean.level)
	RenderingServer.global_shader_parameter_set("lamp_hush", Vector4.ZERO)
	for lamp: Variant in _dark:
		if is_instance_valid(lamp):
			lamp.light_cull_mask = _dark[lamp]
	_dark.clear()
	_lights.clear()
	_lights_stamp = Vector3i(-1, 0, 0)
	if world != null and world.scenery.beam.is_inside_tree():
		world.scenery.beam.visible = world.goal.burning
	if show_node != null:
		show_node.queue_free()
		show_node = null
	if is_inside_tree() and not Net.dedicated:
		world.mood.stars.scale = Vector3.ONE
		for cloud: GeometryInstance3D in get_tree().get_nodes_in_group("clouds"):
			cloud.transparency = 0.0
			cloud.show()
		if _far_before > 0.0:
			var cam := get_viewport().get_camera_3d()
			if cam != null:
				cam.far = _far_before
			_far_before = 0.0
		if world.me != null and world.me.camera != null:
			world.me.camera.far = 900.0


## The water in the bay sinks by a hand, and comes back with one long soft wave.
func _sea() -> void:
	var down := T.ease(t, T.EBB, T.EBB + 14.0) * (1.0 - T.ease(t, T.WAVE, T.WAVE + 7.0))
	var run := (t - T.WAVE) / 9.0
	var high := 1.44 * smoothstep(-0.05, 0.25, run) * (1.0 - smoothstep(0.86, 1.15, run))
	Ocean.level = Vector4(-0.30 * down, lerpf(-420.0, 20.0, run), high, 1.0 - 0.82 * smoothstep(T.HUSH, T.EBB, t) * (1.0 - smoothstep(T.WAVE + 6.0, T.OVER, t)))
	RenderingServer.global_shader_parameter_set("sea_level", Ocean.level)


## Whatever the weather was: a clear night, and far enough to see.
func _sky() -> void:
	world.mood.stars.scale = Vector3.ONE * lerpf(1.0, 2.1, smoothstep(0.0, 1.0, t))
	world.mood.fog_bank *= 1.0 - calm
	SeasonSky.lights = minf(SeasonSky.lights, 1.0 - calm)
	for cloud: GeometryInstance3D in get_tree().get_nodes_in_group("clouds"):
		cloud.visible = calm < 0.99
		cloud.transparency = calm
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.far < 1900.0:
		if cam != world.me.camera:
			_far_before = cam.far
		cam.far = 1900.0


## From the end of the pier inland, one after the other, and the lighthouse last. Back the same way.
func _lamps(delta: float) -> void:
	var out := T.ease(t, T.DARK, T.DARK + 7.0) * (1.0 - T.ease(t, T.LAMPS, T.LAMPS + 6.0))
	var reach := out * 190.0
	var from := Vector2(0, Scenery.PIER_END - 4.0)
	RenderingServer.global_shader_parameter_set("lamp_hush", Vector4(from.x, from.y, reach, 0))
	world.scenery.beam.visible = world.goal.burning and out < 0.97
	_look_left -= delta
	if reach <= 0.0 and _dark.is_empty():
		return
	if _look_left <= 0.0:
		_look_left = 2.0
		# Going through everything in a big base takes a while: only when something was built or somebody came.
		var stamp := Vector3i(world.base.pieces.size(), world.players.size(), world.shipyard.ships.size())
		if stamp != _lights_stamp:
			_lights_stamp = stamp
			_lights = world.find_children("*", "OmniLight3D", true, false)
	for lamp: Variant in _lights:
		if not is_instance_valid(lamp) or show_node != null and show_node.is_ancestor_of(lamp):
			continue
		var at: Vector3 = lamp.global_position
		var dark := Vector2(at.x, at.z).distance_to(from) < reach
		if dark and not _dark.has(lamp):
			_dark[lamp] = lamp.light_cull_mask
			lamp.light_cull_mask = 0
		elif not dark and _dark.has(lamp):
			lamp.light_cull_mask = _dark[lamp]
			_dark.erase(lamp)


## One line for everybody, and once more for whoever can't see the sky from where they are.
func _tell() -> void:
	if _line == null or world.me == null:
		return
	var me := world.me
	if t < 6.0 and not _said("first"):
		say("Something is out there" if me.global_position.distance_to(BELL) < 90.0 else "Something is out there, north of the home pier", 7.0)
	if t > 14.0 and t < T.LEAN and _hidden(me) and not _said("again%d" % int(t / 22.0)):
		say("Something is out there" + (". Come up and look north" if me.under else "" if _under_the_sky(me) else ". Come outside and look north"), 6.0)


func _said(what: String) -> bool:
	var key := "%s %d" % [what, int(began)]
	var had := _told.has(key)
	_told[key] = true
	return had


func _hidden(me: Player) -> bool:
	return me.under or me.asleep or Controls.menu_open or not _under_the_sky(me)


func _under_the_sky(me: Player) -> bool:
	return world.cover_at(me.eye()) < 0.4 and not world.wind_sheltered(me.eye())


## Host: what lives in the trench leaves everybody alone on this night.
func _nobody_hurt() -> void:
	var other := world.lurker
	other._calm = maxf(other._calm, 6.0)
	if other.mode in [Lurker.Mode.STALK_FISH, Lurker.Mode.WARN, Lurker.Mode.CHARGE]:
		other._leave(8.0)


func say(text: String, seconds: float) -> void:
	if _line != null:
		_line.text = text
		_line_left = seconds


## Captions, which stay when the rest of the writing goes.
func write_down(text: String) -> void:
	if _caption != null and Settings.now.captions:
		_caption.text = "[%s]" % text
		_caption_left = 4.0


func _words(delta: float) -> void:
	if _line == null:
		return
	_line_left -= delta
	_caption_left -= delta
	_line.visible = _line_left > 0.0 and Net.active and not Controls.clean
	_line.modulate.a = clampf(_line_left, 0.0, 1.0)
	_caption.visible = _caption_left > 0.0 and Net.active and not Controls.clean
	_caption.modulate.a = clampf(_caption_left * 2.0, 0.0, 1.0)


# ------------------------------------------------------------------ asked by others

## The wind goes, and later comes once from the north, warm.
static func stir(air: Vector4) -> Vector4:
	if calm <= 0.0 and breath <= 0.0:
		return air
	var still := air * Vector4(1, 1, 1.0 - 0.94 * calm, 1)
	if breath > 0.0:
		var way := Vector2(still.x, still.y).lerp(Vector2(0.10, 0.99), breath).normalized()
		still = Vector4(way.x, way.y, lerpf(still.z, 1.25, breath), still.w)
	return still


## All the small fish turn away at once.
static func scatter(at: Vector3) -> Vector3:
	if scare <= 0.0:
		return Vector3.ZERO
	var way := Vector2(at.x, at.z + 420.0).normalized()
	return Vector3(way.x, -0.12, way.y) * 90.0
