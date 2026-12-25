class_name Great
extends Node3D
## A bell at the end of the home pier that hangs there once the world is ready for it, and the
## one night that begins when it's rung. The night has acts (GreatTimes.Act). The host says which
## one it is and since when; everything else follows from that. Once in a world.

const T := preload("res://src/great/great_times.gd")
const BELL := Vector3(-1.22, Scenery.DECK, -60.75)
const PIER := Vector3(0, Scenery.DECK, -61.0)
const REACH := 3.4
const ASKED := 14.0                # a second ring within so many seconds begins it
const NEAR := 46.0                 # from the pier's end: whoever is this close is part of it
const TOO_FAR := 150.0             # from the pier's end
const REMEMBER := 20               # days until somebody who doesn't come isn't missed any more

## What the rest of the game asks for. All as usual unless it's that night.
static var calm := 0.0             # 1: no rain, no wind, no clouds
static var scare := 0.0            # 1: the small fish are gone
static var fright := Vector4.ZERO  # on other days only the fish round a place far out are gone: x, z, how far, how much
static var words := 1.0            # how much of the writing on the screen is there
static var gust := 0.0             # the air she takes along
static var wet := 0.0              # how hard it rains off her where we are

static var sweeps: GreatMotion      # while she rushes low over the sea: her way, for aside()
static var sweeps_t := 0.0
static var guest: GreatVisit        # while she's beside somebody far out: aside() asks her, too
const KEEP := 60.0                  # so far from the middle of her head nothing afloat is left
const FLOWS := 1.4                  # so many seconds one act takes to flow into the next
var world: World
var open_for_tests := false        # hangs the bell up without waiting for anything
var grown := func() -> int: return 0         # how many of the three little ones are grown, World connects it
var act := T.Act.NONE
var began := -1.0                  # world time when this act began
var done := false
var t := -1.0                      # seconds in this act
var motion: GreatMotion            # how she moves in this act, once it's worked out
var ride: GreatRide                # the top of her head
var joined := {}                   # who calls along: peer -> [their number, second in the act, how]
var call_took := T.CALL_LASTS      # so long she was called for
var carry_since := -1.0            # face to face: when the three set off with whoever sits on them
var petted: Array = []             # [[second, where along her face]], the last few
var waved: Array = []              # seconds at which somebody waved at her
var show_node: GreatShow
var music: GreatMusic
var _known := {}                   # who has been in this world: token -> [name, day]
var _hangs := false
var _bell: Node3D
var _swing := 9.0
var _after := {}                   # peer -> when they may ring again
var _asked_left := 0.0
var _first_up := -1.0              # host: when the first one got onto her head
var _waved := {}                   # peer -> the wave we saw last
var _fetch := {}                   # who fell: peer -> which of the three brings them home
var _flicker := -1.0
static var fall_limit := -INF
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
var _task := -1
var _told := {}                    # which lines were said on this night
static var _carried := NAN
var outside := GreatOutside.new()   # what happens far out, before that night and after it
var den := GreatHome.new()          # her nest, once she has been here


func _ready() -> void:
	ride = GreatRide.new(self)
	add_child(ride)
	outside.great = self
	add_child(outside)
	den.great = self
	add_child(den)
	Net.roster_changed.connect(_remember)
	RenderingServer.global_shader_parameter_set("lamp_hush", Vector4.ZERO)
	if Net.dedicated or DisplayServer.get_name() == "headless" and not OS.get_cmdline_user_args().has("--great-looks"):
		return
	_layer = CanvasLayer.new()
	_layer.layer = 12                       # over windows, for whoever has one open
	add_child(_layer)
	music = GreatMusic.new()
	music.great = self
	add_child(music)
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


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func reset() -> void:
	_stop()
	act = T.Act.NONE
	began = -1.0
	done = false
	t = -1.0
	_known.clear()
	_after.clear()
	_asked_left = 0.0
	outside.reset()
	den.reset()
	_hang(false)


func save_state() -> Dictionary:
	return {"done": done, "known": _known, "out": outside.save_state(), "nest": den.save_state()}


func load_state(data: Variant) -> void:
	var state: Dictionary = data if data is Dictionary else {}
	done = state.get("done") is bool and state.done
	outside.load_state(state.get("out"))
	den.load_state(state.get("nest"))
	var known: Variant = state.get("known")
	if known is Dictionary:
		for token: Variant in known:
			var row: Variant = known[token]
			if token is String and row is Array and row.size() == 2 and row[0] is String and row[1] is int and _known.size() < 64:
				_known[token] = [str(row[0]).left(24), int(row[1])]


## What stands along her way, before anything is worked out.
@rpc("authority", "reliable", "call_local")
func _houses(list: PackedVector3Array) -> void:
	if GreatFog.roofs_ok(list) and _task < 0:
		GreatFog.use(list)


func send_to(peer: int) -> void:
	if showing():
		_houses.rpc_id(peer, GreatFog.roofs)
	_state.rpc_id(peer, act, began, done, _hangs)
	if not _due.is_empty():
		_state.rpc_id(peer, _due[0], _due[1], done, _hangs)
	for who: int in joined:
		_joins.rpc_id(peer, who, joined[who][0], joined[who][1], joined[who][2])
	if carry_since >= 0.0:
		_carry.rpc_id(peer, carry_since)
	ride.send_to(peer)
	outside.send_to(peer)
	den.send_to(peer)


## The host changed how long a day is.
func shift(by: float) -> void:
	outside.shift(by)
	if began >= 0.0:
		began += by


func showing() -> bool:
	return began >= 0.0


## How she moves is worked out for each act. The last one depends on whether she flew.
func _motion_for(which: int) -> int:
	return which if which in [T.Act.LEAP, T.Act.FACE, T.Act.RIDE, T.Act.BYE] else -1


## Where her head is, right now, for whoever is on it and for whoever draws it.
func head_now() -> Transform3D:
	if motion == null:
		return Transform3D(Basis.IDENTITY, Vector3(0, -200, -400))
	var h := motion.head_at(t)
	h = Transform3D(h.basis.orthonormalized(), h.origin)
	if act == T.Act.FACE:
		h *= _lean()
	# An act begins where the last one ended, breathing and all: no jolt for those who sit on her.
	return _head_was.interpolate_with(h, smoothstep(0.0, FLOWS, t)) if _blends and t < FLOWS else h


## She leans into the paw that pets her, and turns to whoever waves.
func _lean() -> Transform3D:
	var much := 0.0
	for row: Array in petted:
		much = maxf(much, T.between(t, row[0], row[0] + 0.7, row[0] + 1.8, row[0] + 3.4))
	var nod := 0.0
	for at: float in waved:
		nod = maxf(nod, T.between(t, at + 0.2, at + 0.9, at + 1.4, at + 2.6))
	return Transform3D(Basis.from_euler(Vector3(0.018 * nod, -0.022 * much, 0.07 * much)), Vector3(1.5 * much, 0.5 * much, 0))


## Is this world ready for it? All three are grown and the lighthouse burns.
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


## What E does at the bell, on one of the three, and by her face. True when it has the prompt.
func hands(h: Hands) -> bool:
	var who := h.player
	if outside.hands(h) or den.hands(h):
		return true
	if world.shipyard.aboard(who.id) == ride:
		return _on_top(h)
	if act == T.Act.FACE and _by_her_face(h):
		return true
	if world.little.way.boards() and _by_the_three(h):
		return true
	if not _hangs or act in [T.Act.ANSWER, T.Act.LEAP, T.Act.FACE, T.Act.RIDE]:
		return false
	var to := BELL + Vector3(0, 1.45, 0) - who.eye()
	if to.length() > REACH or to.normalized().dot(who.look_basis() * Vector3.FORWARD) < 0.90 or who.swimming:
		return false
	h.prompt = "E  Ring"
	if Controls.tapped("interact"):
		_ring.rpc_id(1)
	return true


@rpc("any_peer", "reliable", "call_local")
func _ring() -> void:
	if not multiplayer.is_server() or not Net.active or not _hangs or act not in [T.Act.NONE, T.Act.CALL]:
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	var now := Clock.now
	if p == null or absf(now - float(_after.get(peer, -9.0))) < 0.4 or p.global_position.distance_to(BELL) > REACH + 1.5 or p.asleep:
		return
	_after[peer] = now
	# By day it swings, and that's all.
	_rung.rpc(done or Clock.is_night())
	if act == T.Act.CALL:
		_join(peer, "bell")
	elif not done and Clock.is_night() and ready():
		if _asked_left > 0.0:
			start(peer)
		else:
			_asked_left = ASKED
			_here.rpc_id(peer, who_is_where(peer))


## One plain line: who isn't close by, or that nobody's missing.
func who_is_where(asker: int) -> String:
	var out := PackedStringArray()
	var here := {}
	for id: int in world.players:
		here[_token(id)] = true
		var p: Player = world.players[id]
		if id == asker:
			continue
		if p.asleep:
			out.append("%s is asleep" % Net.name_of(id))
		elif p.global_position.distance_to(BELL) > NEAR:
			out.append("%s is far away" % Net.name_of(id))
	for token: String in _known:
		if not here.has(token) and Clock.day() - int(_known[token][1]) <= REMEMBER:
			out.append("%s isn't here" % _known[token][0])
	var more := out.size() - 3
	if more > 0:
		out = out.slice(0, 3)
		out.append("and %d more" % more)
	return ", ".join(out) if not out.is_empty() else "Everybody is here"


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
func _here(line: String) -> void:
	say(line, 7.0)


@rpc("authority", "reliable", "call_local")
func _rung(sounds: bool) -> void:
	_swing = 0.0
	if not Net.dedicated and sounds:
		Sfx.play_at("pier_bell", BELL + Vector3(0, 1.4, 0), 3.0, 0.72, 220.0)


# ------------------------------------------------------------------ calling together

## Host: it begins now, for everybody.
func start(peer := 1) -> void:
	if showing() or done:
		return
	world.base.wake_sleepers()
	_houses.rpc(GreatFog.survey(world))
	_to(T.Act.CALL)
	_join(peer, "bell")


## Host: the next act, from this moment on or from the end of the last one.
func _to(which: int, since := Clock.now) -> void:
	if which == T.Act.RIDE:
		for back: LittleRide in world.little.rides:
			for peer: int in back.crew.duplicate():
				if peer > 0:
					ride.let_on(peer)
	_state.rpc(which, since, done, true)


## Host: is somebody doing something one can hear or see from far off?
func _how(p: Player) -> String:
	if world.play.band.playing(p.id):
		return "music"
	if world.together.gestures.kind_of(p.id) != Gestures.NONE:
		return "wave"
	if world.shipyard.aboard(p.id) is LittleRide:
		return "back"
	if p.lamp:
		return "light"
	return ""


func near_pier() -> Array:
	return world.players.values().filter(func(p: Player) -> bool: return not p.asleep and _where(p).distance_to(PIER) < NEAR)


func _where(p: Player) -> Vector3:
	return p.global_position if p.local else p.net_position


func _join(peer: int, how: String) -> void:
	if not joined.has(peer) and joined.size() < 32:
		_joins.rpc(peer, joined.size(), maxf(t, 0.0) if act == T.Act.CALL else 0.0, how)


@rpc("authority", "reliable", "call_local")
func _joins(peer: int, number: int, at: float, how: String) -> void:
	joined[peer] = [number, at, how]


func _calling() -> void:
	for p: Player in near_pier():
		if not joined.has(p.id):
			var how := _how(p)
			if how:
				_join(p.id, how)
	if t >= T.CALL_LASTS - 0.3:
		_to(T.Act.ANSWER, began + T.CALL_LASTS)


# ------------------------------------------------------------------ face to face

func can_board() -> bool:
	return act == T.Act.FACE and t > GreatFace.LIES


func can_leave() -> bool:
	return act == T.Act.RIDE and t > GreatFlight.LAND + 0.8 or act == T.Act.FACE


## Up along her cheek, or a paw on her nose.
func _by_her_face(h: Hands) -> bool:
	var who := h.player
	if t < GreatFace.LIES or ride.gap(who.eye()) > 11.0 or who.swimming:
		return false
	var look := head_now().basis.inverse() * (who.look_basis() * Vector3.FORWARD)
	var at := head_now().affine_inverse() * who.eye()
	if signf(at.x) * look.x > 0.35:
		return false                        # away from her
	# By her snout a paw comes first. After that it's up, or one more.
	var snout := at.z < -30.0
	if snout and not _met:
		h.prompt = "E  Pet"
		if Controls.tapped("interact") and h._cooldown <= 0.0:
			_met = true
			_paw(h)
		return true
	if snout and Controls.tapped("pick_piece") and h._cooldown <= 0.0:
		_paw(h)
	h.prompt = "E  Climb up    RMB  Pet" if snout else "E  Climb up"
	if Controls.tapped("interact") and h._cooldown <= 0.0:
		h._cooldown = 0.8
		ride.ask("board")
	return true


func on_her(who: Player) -> bool:
	return world.shipyard.aboard(who.id) == ride


## Somebody one of the three has carried to her face.
func from_a_back(h: Hands) -> bool:
	return act == T.Act.FACE and world.shipyard.aboard(h.player.id) is LittleRide and _by_her_face(h)


func _paw(h: Hands) -> void:
	h._cooldown = 0.8
	h.player.swing()
	_pet.rpc_id(1)


func _by_the_three(h: Hands) -> bool:
	var who := h.player
	if world.shipyard.aboard(who.id) != null:
		return false
	for one in world.little.ones:
		var to := one.seen + Vector3.UP * 0.5 - who.eye()
		if one.carries() and to.length() < 5.5 and (to.normalized().dot(who.look_basis() * Vector3.FORWARD) > 0.72 or to.length() < 2.4):
			h.prompt = "E  Get on"
			if Controls.tapped("interact"):
				world.little.ride(one.n, "on")
			return true
	return false


func _on_top(h: Hands) -> bool:
	if act == T.Act.RIDE and t < GreatFlight.LAND + 0.8:
		h.keys = "Space  Hop    Ctrl  Sit"
	else:
		h.prompt = "E  Climb down"
		h.keys = "Space  Hop    Ctrl  Sit"
		if Controls.tapped("interact") and h._cooldown <= 0.0:
			h._cooldown = 0.8
			ride.ask("off")
	if Controls.tapped("down") or h.player.sitting and (Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO):
		ride.sit_down(h.player)
	return true


@rpc("any_peer", "reliable", "call_local")
func _pet() -> void:
	if not multiplayer.is_server() or not can_board():
		return
	var p: Player = world.players.get(Net.sender())
	if absf(t - float(_paws.get(Net.sender(), -9.0))) < 0.5:
		return
	_paws[Net.sender()] = t
	if p != null and ride.gap(_where(p) + Vector3.UP * Player.EYE) < 10.0:
		_petted.rpc(p.id, t)


@rpc("authority", "reliable", "call_local")
func _petted(peer: int, at: float) -> void:
	var p: Player = world.players.get(peer)
	if p != null and not Net.dedicated:
		world.together.gestures.burst(p.eye() + p.look_basis() * Vector3(0.25, 0.1, -1.5), true)
	petted.append([at])
	if petted.size() > 6:
		petted.pop_front()


@rpc("authority", "reliable", "call_local")
func _carry(since: float) -> void:
	carry_since = since


## Host: who's up, who's on the three, who do we wait for.
func _meeting() -> void:
	if t < GreatFace.LIES:
		return
	var up := ride.many()
	if up > 0 and _first_up < 0.0:
		_first_up = t
	var carried := 0
	for back: LittleRide in world.little.rides:
		carried += int(back.occupied())
	if carried > 0 and carry_since < 0.0:
		var wants: Array = near_pier().filter(func(p: Player) -> bool: return world.shipyard.aboard(p.id) == null)
		_riders_left = 5.0 if carried > 0 and _riders_left < 0.0 else _riders_left - 0.25
		if wants.is_empty() or _riders_left <= 0.0:
			_carry.rpc(t + 0.4)
	# Those on their way to her face aren't up yet.
	var on_the_way := carry_since >= 0.0 and t < carry_since + LittleWay.CARRY + 6.0 and carried > 0
	# Whoever one of the three has brought to her face is lifted up when she sets off.
	var there := carry_since >= 0.0 and t > carry_since + LittleWay.CARRY - 2.5
	var missing := near_pier().filter(func(p: Player) -> bool: return ride.rider(p.id) < 0 and not (there and world.shipyard.aboard(p.id) is LittleRide))
	if _first_up >= 0.0:
		if missing.is_empty() and t > _first_up + 2.6 or t > _first_up + T.WAITS and not on_the_way or t > T.FACE_MOST:
			_set_off = true
		elif _wait_told <= 0.0 and not missing.is_empty() and not on_the_way:
			_wait_told = 6.0
			_here.rpc("Waiting for %s" % Net.name_of(missing[0].id))
	# The music goes in rounds, and she leaves with the last note of one.
	var rounds := int((t + 0.3) / T.ROUND)
	if rounds > _rounds:
		_rounds = rounds
		if _set_off or _first_up < 0.0 and t > T.FACE_MOST - 1.0:
			_to(T.Act.RIDE if _set_off else T.Act.BYE, began + rounds * T.ROUND)


var _riders_left := -1.0
var _set_off := false
var _rounds := 0                   # how often the music has gone round
var _met := false                  # we've had a paw on her
var _side := 1.0                   # round which side of an island we're carried
var _let_go := 0.0                 # so long we're in the air for certain
var _paws := {}                    # host: peer -> when they last petted her
var _wait_told := 0.0


## Host: somebody hopped off her head up there. They float down, and one of the three is there.
func fell(peer: int) -> void:
	if act == T.Act.RIDE:
		_falls.rpc(peer, peer % 3)


@rpc("authority", "reliable", "call_local")
func _falls(peer: int, n: int) -> void:
	_fetch[peer] = n
	_let_go = 0.8


## The slowest one falls after hopping off, and the way back to the pier on somebody's back.
func _bring_home() -> void:
	var me := world.me
	fall_limit = -INF
	world.little.way.fetching.clear()
	for peer: int in _fetch.keys():
		var p: Player = world.players.get(peer)
		if p == null:
			_fetch.erase(peer)
			continue
		if p.swimming:
			world.little.way.fetching[_fetch[peer]] = peer
		if p == me:
			fall_limit = -21.0
			_let_go -= get_process_delta_time()
			if world.shipyard.aboard(peer) != null and _let_go < 0.0 or _let_go < 0.0 and me.is_on_floor() and not me.swimming:
				_lands.rpc_id(1)
				_fetch.erase(peer)


@rpc("any_peer", "reliable", "call_local")
func _lands() -> void:
	if multiplayer.is_server():
		_home.rpc(Net.sender())


@rpc("authority", "reliable", "call_local")
func _home(peer: int) -> void:
	_fetch.erase(peer)


# ------------------------------------------------------------------ that night

@rpc("authority", "reliable", "call_local")
func _state(which: int, since: float, over: bool, hangs: bool) -> void:
	if over and not done and showing():
		MovingDrawing.met()
	done = over
	_hang(hangs)
	# The host says it a moment before: until then the last act goes on.
	_due = []
	if showing() and which > act and since > Clock.now + 0.004 and since < Clock.now + 1.0:
		_due = [which, since]
		return
	if since < 0.0 or not is_finite(since) or which <= T.Act.NONE or which > T.Act.BYE:
		if showing():
			_stop()
		act = T.Act.NONE
		began = -1.0
		return
	var flew := act == T.Act.RIDE
	if act == T.Act.CALL and which == T.Act.ANSWER:
		call_took = since - began
	if which == T.Act.CALL:
		joined.clear()
		if world.me != null and _hidden(world.me):
			_flicker = 0.0
	if which != act:
		_head_was = head_now() if motion != null else Transform3D()
		_blends = motion != null and which >= T.Act.RIDE and act >= T.Act.FACE
		motion = null
		petted.clear()
		waved.clear()
		if which == T.Act.FACE:
			carry_since = -1.0
			_first_up = -1.0
			_riders_left = -1.0
			_set_off = false
			_rounds = 0
			_met = false
	act = which as T.Act
	began = since
	t = Clock.now - began
	if act == T.Act.BYE:
		_flew = flew
	_prepare()


var _due: Array = []               # the act that begins in a moment, and when
var _flew := false
var _head_was := Transform3D()     # where her head was as this act began
var _blends := false


## All of them are worked out on a thread while she's being called, and used when it's their turn.
func _prepare() -> void:
	if _task < 0 and not GreatMotion.ready_for(T.Act.BYE, 1):
		_task = WorkerThreadPool.add_task(func() -> void:
			GreatRide.survey()
			for which: int in [T.Act.LEAP, T.Act.FACE, T.Act.RIDE, T.Act.BYE]:
				GreatFog.look_through(which, GreatMotion.made(which))
			GreatFog.look_through(T.Act.BYE, GreatMotion.made(T.Act.BYE, 1)))
	_take_motion()


func _take_motion() -> void:
	var which := _motion_for(act)
	var after := int(act == T.Act.BYE and _flew)
	if motion == null and which >= 0 and GreatMotion.ready_for(which, after):
		motion = GreatMotion.made(which, after)


func _process(delta: float) -> void:
	_swing += delta
	if _bell != null:
		GreatBell.swing(_bell, _swing, world.wind.now)
	_asked_left -= delta
	_wait_told -= delta
	_count_left -= delta
	if _count_left <= 0.0:
		_count_left = 1.0
		if Net.active and multiplayer.is_server() and not showing():
			var hangs := done or ready()
			if hangs != _hangs:
				_state.rpc(T.Act.NONE, -1.0, done, hangs)
	_words(delta)
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if not showing() or not Net.active:
		return
	if not _due.is_empty() and Clock.now >= float(_due[1]):
		_state(_due[0], _due[1], done, _hangs)
	_take_motion()
	# Our own clock, pulled gently towards the shared one: that jumps a little now and then.
	var should := Clock.now - began
	t += delta
	t = should if absf(should - t) > 1.5 else t + clampf(should - t, -0.3 * delta, 0.3 * delta)
	if multiplayer.is_server():
		_host_left -= delta
		if _host_left <= 0.0 and _due.is_empty():
			_host_left = 0.25
			_go_on()
	elif t > 200.0:
		_stop()                          # the host said so, or it's gone
		act = T.Act.NONE
		began = -1.0
	if not showing():
		return
	_all_of_it(delta)


var _host_left := 0.0


## Host: is this act over?
func _go_on() -> void:
	if t < -3.0:
		_state.rpc(T.Act.NONE, -1.0, done, _hangs)
		return
	match act:
		T.Act.CALL: _calling()
		T.Act.ANSWER:
			if t >= T.ANSWER_LASTS - 0.3:
				_to(T.Act.LEAP, began + T.ANSWER_LASTS)
		T.Act.LEAP:
			if t >= T.LEAP_LASTS - 0.3:
				_to(T.Act.FACE, began + T.LEAP_LASTS)
		T.Act.FACE: _meeting()
		T.Act.RIDE:
			if t > T.OFF_BY:
				for peer: int in ride.crew.duplicate():
					if peer > 0:
						ride.put_down(peer)
			if t > T.RIDE_LASTS - 0.3 and ride.many() == 0:
				_to(T.Act.BYE, began + maxf(t, T.RIDE_LASTS))
		T.Act.BYE:
			if t > T.BYE_LASTS:
				_state.rpc(T.Act.NONE, -1.0, true, true)
				world.save_world()


func _all_of_it(delta: float) -> void:
	var before := act in [T.Act.CALL, T.Act.ANSWER]
	var last := t if act == T.Act.BYE else -1.0
	var begin := (smoothstep(0.0, 10.0, t) if act == T.Act.CALL else 1.0)
	var end := 1.0 - smoothstep(T.LAMPS + 3.0, T.BYE_LASTS - 1.0, last)
	scare = 0.0 if before or last > T.LAMPS or act == T.Act.LEAP and t < T.HUSH else 1.0
	calm = begin * end
	_sea()
	_bring_home()
	if multiplayer.is_server():
		_nobody_hurt()
	if Net.dedicated:
		return
	Mood.night_held = begin * end
	words = 1.0
	if act == T.Act.LEAP:
		words = 1.0 - smoothstep(0.0, 1.5, t)
	elif act == T.Act.FACE:
		words = smoothstep(GreatFace.LIES, GreatFace.LIES + 1.5, t)
	elif act == T.Act.RIDE:
		words = 1.0 - T.between(t, 1.0, 3.0, GreatFlight.LAND, GreatFlight.LAND + 1.0)
	elif act == T.Act.BYE:
		words = 1.0 - T.between(t, 0.0, 1.5, T.LAMPS + 3.0, T.LAMPS + 6.0)
	if world.me != null and world.me.angler.state == Angler.State.FIGHT:
		words = 1.0                    # whoever has a fish on still needs to see it
	_waves()
	_sky()
	_lamps(delta)
	_tell()
	if show_node == null:
		show_node = GreatShow.new()
		show_node.great = self
		show_node.world = world
		add_child(show_node)


## Somebody waves at her: she blinks back, slowly. Everybody sees both.
func _waves() -> void:
	if act != T.Act.FACE or t < GreatFace.LIES:
		return
	for p: Player in world.players.values():
		var now := world.together.gestures.kind_of(p.id)
		if now == Gestures.WAVE and _waved.get(p.id, 0) != now and _where(p).distance_to(PIER) < NEAR:
			waved.append(t)
			if waved.size() > 6:
				waved.pop_front()
		_waved[p.id] = now


## Everything as it was.
func _stop() -> void:
	motion = null
	sweeps = null
	joined.clear()
	petted.clear()
	waved.clear()
	_fetch.clear()
	carry_since = -1.0
	fall_limit = -INF
	_flicker = -1.0
	_due = []
	if ride != null:
		ride.empty()
	calm = 0.0
	scare = 0.0
	gust = 0.0
	wet = 0.0
	words = 1.0
	Mood.night_held = 0.0
	Ocean.level = Vector4(0, 0, 0, 1)
	RenderingServer.global_shader_parameter_set("sea_level", Ocean.level)
	if GreatSea.on:
		GreatSea.stop()
	if world != null and world.ocean != null:
		world.ocean.widen(false)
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


## The water lies still, sinks by a hand when she takes her run, and then it's anything but still.
## What she does to it herself is in GreatSea.
func _sea() -> void:
	sweeps = motion if act == T.Act.LEAP and t > 9.0 and t < 24.0 or act == T.Act.RIDE and t > 5.0 and t < 60.0 else null
	sweeps_t = t
	if act < T.Act.LEAP:
		return
	var rough := 1.0
	var sunk := 0.0
	if act == T.Act.LEAP:
		rough = lerpf(1.0 - 0.82 * smoothstep(T.HUSH, T.LIGHT, t), 1.5, smoothstep(GreatLeap.BURST, GreatLeap.BURST + 3.0, t))
		rough = lerpf(rough, 0.75, smoothstep(29.0, T.LEAP_LASTS, t))
		sunk = 0.32 * T.between(t, T.HOLD - 1.0, GreatLeap.BURST - 0.1, GreatLeap.BURST + 0.6, GreatLeap.BURST + 3.0)
	elif act == T.Act.FACE:
		rough = lerpf(0.75, 0.55, smoothstep(4.0, 12.0, t))
	elif act == T.Act.RIDE:
		rough = 0.55 + 0.5 * T.between(t, 38.0, 44.0, 60.0, 66.0)
	else:
		rough = lerpf(0.55, 1.0, smoothstep(T.LAMPS, T.BYE_LASTS, t))
	Ocean.level = Vector4(-sunk, 0, 0, rough)
	RenderingServer.global_shader_parameter_set("sea_level", Ocean.level)
	if motion != null and t > motion.begin:
		GreatSea.step(t, motion, act in [T.Act.LEAP, T.Act.FACE])
		# What still runs over the bay when this act ends goes on in the next: its map has to be there by then.
		if act == T.Act.LEAP and t > 28.0 and GreatMotion.ready_for(T.Act.FACE):
			GreatShores.of(GreatMotion.made(T.Act.FACE))
		elif act == T.Act.RIDE and t > 59.0 and GreatMotion.ready_for(T.Act.BYE, 1):
			GreatShores.of(GreatMotion.made(T.Act.BYE, 1))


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


## From the end of the pier inland, one after the other, and the lighthouse last. Back the same
## way, and the lighthouse first.
func _lamps(delta: float) -> void:
	var out := 1.0
	var beam := world.goal.burning
	var from := Vector2(0, Scenery.PIER_END - 4.0)
	match act:
		T.Act.CALL, T.Act.ANSWER: out = 0.0
		T.Act.LEAP: out = smoothstep(0.0, T.DARK, t)
		T.Act.RIDE:
			# Everything lights up again as she rises, so there's something to see from up there. When
			# she comes back to the pier it goes quiet round her once more.
			out = 1.0 - T.ease(t, 0.8, 5.6) + T.ease(t, 59.5, 64.5)
			beam = beam and t > 3.4
		T.Act.BYE:
			out = 1.0 - T.ease(t, T.LAMPS, T.LAMPS + 7.0)
			beam = beam and (_flew or out < 0.97)
	if act in [T.Act.LEAP, T.Act.FACE]:
		beam = beam and out < 0.97
	var reach := out * 190.0
	if _flicker >= 0.0:
		# Somebody who's far off or indoors: the lamps round them go out for a moment.
		_flicker += delta
		if _flicker > 1.0 and not _said("far"):
			_far_bell()
		if _flicker > 5.0:
			_flicker = -1.0
		elif world.me != null:
			from = Vector2(world.me.global_position.x, world.me.global_position.z)
			reach = maxf(reach, 45.0 * T.between(_flicker, 0.6, 0.9, 2.4, 3.4))
	RenderingServer.global_shader_parameter_set("lamp_hush", Vector4(from.x, from.y, reach, 0))
	world.scenery.beam.visible = beam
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


## One line that says what to do, once. Nothing says what it's for.
func _tell() -> void:
	if _line == null or world.me == null:
		return
	var me := world.me
	if act == T.Act.CALL and t > 1.2 and t < 12.0 and _where(me).distance_to(PIER) < NEAR and not _said("join"):
		say("Play something, wave, or hold up a light", 6.0)
	if act == T.Act.CALL and t > 14.0 and _hidden(me) and not _said("again"):
		_told.erase("far %d" % int(began))
		_flicker = 0.0


## A low bell, from where the pier is.
func _far_bell() -> void:
	var me := world.me
	var to := (BELL - me.global_position)
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/sounds/pier_bell.wav")
	p.pitch_scale = 0.52
	p.bus = "Effects"
	p.volume_db = -3.0
	p.unit_size = 30.0
	p.max_distance = 400.0
	add_child(p)
	p.global_position = me.global_position + to.limit_length(24.0)
	p.finished.connect(p.queue_free)
	p.play()
	write_down("a bell, far away")


func _said(what: String) -> bool:
	var key := "%s %d" % [what, int(began)]
	var had := _told.has(key)
	_told[key] = true
	return had


func _hidden(me: Player) -> bool:
	return me.under or me.asleep or not _under_the_sky(me) or me.global_position.distance_to(PIER) > NEAR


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

## The wind goes. What moves the air then is her.
static func stir(air: Vector4) -> Vector4:
	if calm <= 0.0 and gust <= 0.0:
		return air
	var still := air * Vector4(1, 1, 1.0 - 0.94 * calm, 1)
	if gust > 0.0:
		var way := Vector2(still.x, still.y).lerp(Vector2(0.98, 0.20), gust).normalized()
		still = Vector4(way.x, way.y, lerpf(still.z, 1.45, gust), still.w)
	return still


## Whoever swims goes up and down with the hill and the rings. And whoever fell off her head is
## carried back to the pier.
## The wave that runs ahead of her carries boats and swimmers aside, so she never comes over anybody: which way
## and how fast, in metres a second. Nothing as long as she's high up or far off.
static func aside(at: Vector3) -> Vector3:
	if sweeps == null:
		return guest.shove(at) if guest != null else Vector3.ZERO
	var spot := Vector2(at.x, at.z)
	var most := 0.0
	var way := Vector2.ZERO
	# Where her head will be in the next few seconds: until then it has to be out of there.
	for k in 11:
		var soon := k * 0.4
		var h := sweeps.head_at(sweeps_t + soon)
		if h.origin.y > 70.0 or h.origin.y < -60.0:
			continue
		var ahead := Vector2(-h.basis.z.x, -h.basis.z.z).normalized()
		var off := spot - Vector2(h.origin.x, h.origin.z)
		var along := off.dot(ahead)
		var side := off - ahead * along
		var far := side.length()
		if along < -40.0 or along > 110.0 or far > KEEP:
			continue
		var need := (KEEP + 3.0 - far) / maxf(soon - 0.5, 0.35)
		if need > most:
			most = need
			way = side / far if far > 0.5 else ahead.orthogonal()
	# And the rest of her, where she lies in the water or close over it right now.
	for i in range(2, GreatBody.BONES - 3):
		var p := sweeps.point(sweeps_t, i)
		var r: float = sweeps.thick[i]
		if absf(p.y) > r + 3.0:
			continue
		var off := spot - Vector2(p.x, p.z)
		# As wide as she is at the height of the water.
		var gap := sqrt((r + 3.0) * (r + 3.0) - p.y * p.y) + 8.0 - off.length()
		if gap > 0.0 and gap * 2.0 > most:
			most = gap * 2.0
			way = off.normalized() if off.length() > 0.5 else Vector2.RIGHT
	most = minf(most, 36.0)
	return Vector3(way.x * most, 0, way.y * most)


static func carry(p: Player) -> void:
	if not p.local:
		return
	if (sweeps != null or guest != null) and not p.world.great._fetch.has(p.id):
		p.move_and_collide(aside(p.global_position) * p.get_physics_process_delta_time())
	var it := p.world.great
	if it._fetch.has(p.id):
		var to := Vector3(2.4, p.global_position.y, -52.0) - p.global_position
		if Vector2(to.x, to.z).length() < 2.5:
			it._fetch.erase(p.id)
			it._lands.rpc_id(1)
			p.step_off_ship(Vector3(0.6, Scenery.DECK + 0.05, -52.0))
			return
		# From far out it hurries: nobody wants to miss the end of the night.
		var fast := clampf(Vector2(to.x, to.z).length() * 0.10, 18.0, 46.0)
		p.velocity = it._round_land(p.global_position, to) * fast + Vector3.UP * (Ocean.height(p.global_position.x, p.global_position.z) - Player.FLOAT_AT - p.global_position.y) * 4.0
	if not GreatSea.on:
		_carried = NAN
		return
	var high := GreatSea.height(p.global_position.x, p.global_position.z)
	if not is_nan(_carried) and absf(high - _carried) < 3.0:
		p.move_and_collide(Vector3.UP * (high - _carried) * exp(-maxf(p.depth, 0.0) * 0.07))
	_carried = high


## Which way it swims with somebody on its back: straight to the pier, but round the islands.
func _round_land(at: Vector3, to: Vector3) -> Vector3:
	var way := Vector3(to.x, 0, to.z).normalized()
	for turn: float in [0.0, 0.4, 0.8, 1.2, 1.6, 2.0, 2.4, -0.4, -0.8, -1.2, -1.6]:
		var dir := way.rotated(Vector3.UP, turn * _side)
		var free := true
		for far: float in [5.0, 13.0, 24.0]:
			if far < Vector2(to.x, to.z).length() + 3.0:
				free = free and world.terrain.height(at.x + dir.x * far, at.z + dir.z * far) < -1.7
		if free:
			if turn < 0.0:
				_side = -_side
			return dir
	return way


## How much the small fish at that place want to be somewhere else.
static func flees(at: Vector3) -> float:
	if scare > 0.0 or fright.w <= 0.0:
		return scare
	return fright.w * smoothstep(fright.z, fright.z * 0.75, Vector2(at.x - fright.x, at.z - fright.y).length())


## All the small fish turn away at once.
static func scatter(at: Vector3) -> Vector3:
	if scare <= 0.0:
		if flees(at) < 0.1:
			return Vector3.ZERO
		var off := Vector2(at.x - fright.x, at.z - fright.y)
		off = off.normalized() if off.length() > 1.0 else Vector2.RIGHT
		return Vector3(off.x, -0.12, off.y) * 90.0
	var way := Vector2(at.x, at.z + 420.0).normalized()             # she comes from the north
	return Vector3(way.x, -0.12, way.y) * 90.0
