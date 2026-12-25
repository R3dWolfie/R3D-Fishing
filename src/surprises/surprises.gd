class_name Surprises
extends Node3D
## Some mornings there's something at the pier that wasn't there yesterday. About every second day,
## and never on a festival. The host picks one from the world's own number and the day, so a
## world that is opened again has the same one, and everybody sees the same thing.
##
##   kind, day    what is on today, "" for an ordinary day
##   node         its node, a Surprise: what it looks like and what can be done with it
##   log          kind -> the last day it was here
##
## Each kind is a file here that extends Surprise. How often, and when not, is all in this one.

signal said(line: String)
signal began(id: String)           # on every computer, also for whoever joins in the middle
signal far(what: String)           # on every computer, the evening before: that one is heard far out

## What comes from the sea. All of these begin the same way: the evening before, once, there's a dull
## thud or a long rush of water from far out, from where the arch stands. Nobody says what it was.
const SEA := {"sprats": "odd_thud", "tide": "odd_rush", "whale": "odd_rush"}
const FAR := 0.655                 # part of the day when it's heard
const LATER := 7.0                 # seconds from the signal to the sound, once a world has come that far

## Whichever is named here never comes by itself. Nothing else has to change: what somebody has from it stays.
const LEFT_OUT := ["crate", "tide", "market", "whale"]

const FROM_DAY := 3                # the first two days are for finding your way about
const AGAIN := 10                  # days until the same thing may come back
const LATE := 0.25                 # a day that got no surprise by then stays an ordinary one
const ENDS := 0.80                 # by then, in the dark, everything has gone
const TICK := 0.25
const RATE := 0.22                 # seconds between two things one player asks for
## The ordinary days of a week. The fourth is the festival, so there's something on the third and on
## the fifth, and as the seventh always has something there are never two ordinary days in a row.
const QUIET := [[1, 4, 6], [2, 4, 6]]
## Those that only belong to some of the seasons.
const SEASONS := {"snail": [0, 1, 2], "sprats": [0, 1, 2]}

var world: World
var seed_ := 0
var kind := ""
var day := 0
var node: Surprise
var log_ := {}
var mine := {}                     # on this computer: what it knows about me
var _own := {}                     # host: token -> the same for everybody
var _picked := 0                   # host: the last day there was a decision
var _left := 0.0
var _rates := {}
var _clock := 0.0
var _started := false
var _told_of := ""
var _heard := 0                    # host: the last evening something was heard from far out
var _pays := {}                    # what went out of the pack and hasn't been answered yet
var _serial := 0


static func kinds() -> Dictionary:
	return {"raft": RaftDay, "snail": SnailDay, "sprats": SpratDay, "crate": CrateDay, "tide": TideDay, "market": MarketDay, "whale": WhaleDay}


## For anybody who wants to add to a day: {} on an ordinary one, else its id, whether it's one of the
## sea's, and when it began and is over, in the world's seconds.
func today() -> Dictionary:
	if node == null:
		return {}
	return {"id": kind, "sea": SEA.has(kind), "from": (day - 1) * Clock.DAY, "until": (day - 1 + node.until()) * Clock.DAY}


func _init() -> void:
	name = "Surprises"
	process_priority = 31              # after the walking, like the bay


## Everything somebody says on that day, for the test that it fits in one breath.
static func lines(one: String) -> Array:
	var out: Array = []
	var words: Dictionary = (kinds()[one] as GDScript).get_script_constant_map()
	for key: String in words.get("SPOKEN", []):
		if words[key] is Dictionary:
			for some: Array in words[key].values():
				out.append_array(some)
		else:
			out.append_array(words[key] if words[key] is Array else [words[key]])
	return out


# ------------------------------------------------------------------ keeping it

func reset() -> void:
	_return_pays()
	_end()
	seed_ = 0
	log_ = {}
	_own = {}
	_picked = 0
	_heard = 0
	_told_of = ""
	_started = false
	_rates.clear()


func save_state() -> Dictionary:
	return {"seed": seed_, "day": day, "picked": _picked, "kind": kind, "state": node.state if node != null else {}, "own": _own, "log": log_, "heard": _heard}


func load_state(data: Variant) -> void:
	var from: Dictionary = data if data is Dictionary else {}
	seed_ = int(from.get("seed", 0)) if from.get("seed") is int else 0
	_picked = int(from.get("picked", 0)) if from.get("picked") is int else 0
	_heard = int(from.get("heard", 0)) if from.get("heard") is int else 0
	log_ = {}
	var had: Variant = from.get("log", {})
	if had is Dictionary:
		for one: Variant in had:
			if one is String and had[one] is int:
				log_[one] = had[one]
	var was: Variant = from.get("kind", "")
	if was is String and kinds().has(was) and from.get("day") is int and from.day == Clock.day() and from.get("state") is Dictionary:
		_own = from.own if from.get("own") is Dictionary else {}
		_begin_with(was, from.day, from.state)


## Called once the world is open, by everybody.
func begin() -> void:
	_started = true
	if not world.hosting:
		return
	if seed_ == 0:
		seed_ = randi_range(1, 0x3fffffff)
		# A world from before this: what's left of today is an ordinary day.
		if Clock.part() > LATE:
			_picked = Clock.day()


func send_to(peer: int) -> void:
	if node != null:
		_start.rpc_id(peer, kind, day, node.state)
		_yours.rpc_id(peer, own(peer))


# ------------------------------------------------------------------ which one, and when

static func roll(from: int, on: int, salt: int) -> float:
	return Weather._roll(on + (from & 0xfffff) * 53, 7000 + salt)


## Is this one of the days when nothing happens?
static func quiet(from: int, on: int) -> bool:
	if on < FROM_DAY or Seasons.festival(on) >= 0:
		return true
	var week := (on - 1) / Seasons.LENGTH
	return Seasons.day_in(on) in QUIET[int(roll(from, week, 1) * QUIET.size())]


## Everything that could be here on that day, in the order it would be asked. Those that were never
## here come first, then whoever has been away longest, with some luck.
func order(on: int) -> Array:
	var all := kinds().keys().filter(func(one: String) -> bool: return one not in LEFT_OUT and Seasons.of(on) in SEASONS.get(one, [0, 1, 2, 3]) and (not log_.has(one) or on - int(log_[one]) >= AGAIN or on < int(log_[one])))
	var rank := {}
	for i in all.size():
		var one: String = all[i]
		rank[one] = roll(seed_, on, 10 + hash(one) % 997) + (2.0 if not log_.has(one) else minf((on - int(log_[one])) / 60.0, 1.0))
	all.sort_custom(func(a: String, b: String) -> bool: return rank[a] > rank[b] if rank[a] != rank[b] else a < b)
	return all


func choose(on: int) -> String:
	if quiet(seed_, on):
		return ""
	for one: String in order(on):
		if kinds()[one].fits(world, on):
			return one
	return ""


## Not in the middle of something bigger.
func _held_up() -> bool:
	return world.dawn.running() or world.great.showing() or not world.racing.sessions.is_empty()


func _look() -> void:
	var on := Clock.day()
	if node != null and (on != day or Clock.part() > node.until() or world.great.showing()):
		_stop.rpc()
	if Clock.part() > FAR and Clock.part() < 0.9 and _heard != on and not _held_up():
		_heard = on
		var next := choose(on + 1)
		if SEA.has(next):
			_far.rpc(next)
	if _picked >= on and _picked <= on + 1 or node != null:
		return
	if Clock.part() > LATE:
		_picked = on
		return
	if _held_up() or world.players.is_empty():
		return
	_picked = on
	var one := choose(on)
	if one:
		start(one)


## Host: today it's this. Also for tests and pictures.
func start(one: String) -> void:
	if node != null:
		_stop.rpc()
	log_[one] = Clock.day()
	_own = {}
	_begin_with(one, Clock.day(), {})
	node.state = node.first()
	_start.rpc(one, day, node.state)


func _begin_with(one: String, on: int, state: Dictionary) -> void:
	_end()
	kind = one
	day = on
	node = kinds()[one].new()
	node.all = self
	node.world = world
	node.day = on
	node.state = state
	add_child(node)


func _end() -> void:
	mine = {}
	kind = ""
	if node != null:
		node.process_mode = Node.PROCESS_MODE_DISABLED      # or it lowers the sea once more on its way out
		node.leave()
		node.queue_free()
		node = null


@rpc("authority", "reliable", "call_local")
func _start(one: String, on: int, state: Dictionary) -> void:
	if not kinds().has(one):
		return
	if node == null or kind != one or day != on:
		_begin_with(one, on, state)
	node.state = state
	node.changed(state.keys())
	if _told_of != "%s %d" % [one, on]:
		_told_of = "%s %d" % [one, on]
		began.emit(one)


## From the arch, so far off that it could be anything.
@rpc("authority", "reliable", "call_local")
func _far(what: String) -> void:
	if not SEA.has(what):
		return
	if world.great.done:
		get_tree().create_timer(LATER).timeout.connect(_hear.bind(what))
	else:
		_hear(what)
	far.emit(what)


func _hear(what: String) -> void:
	if not Net.dedicated and Net.active and world.me != null:
		far_sound(SEA[what], world.me.global_position)


static func far_sound(what: String, ear: Vector3, db := 0.0) -> void:
	if not Sfx._streams.has(what):
		Sfx._streams[what] = load("res://assets/sounds/%s.wav" % what)
	if Settings.now.captions:
		Sfx.captioned.emit("a dull thud, far out" if what == "odd_thud" else "water rushes, far out")
	Sfx.play_at(what, ear + (SeaGate.AT - ear).normalized() * 40.0, db, 1.0, 220.0)


@rpc("authority", "reliable", "call_local")
func _stop() -> void:
	_end()


# ------------------------------------------------------------------ in step

func share(what: Dictionary) -> void:
	_now.rpc(day, what)


@rpc("authority", "reliable", "call_local")
func _now(on: int, what: Dictionary) -> void:
	if node == null or on != day:
		return
	node.state.merge(what, true)
	node.changed(what.keys())


## Something that is over in a moment: a sound, a jump, a word.
func happen(what: String, arg: Variant = null) -> void:
	_happened.rpc(day, what, arg)


@rpc("authority", "reliable", "call_local")
func _happened(on: int, what: String, arg: Variant) -> void:
	if node == null or on != day:
		return
	if what == "say":
		node.speak(arg[0], arg[1])
	else:
		node.happened(what, arg)


## Host: what it knows about this player. It goes with them when they come back.
func own(peer: int) -> Dictionary:
	return _own.get(_key(peer), {})


func set_own(peer: int, what: String, value: Variant) -> void:
	var key := _key(peer)
	if not _own.has(key):
		_own[key] = {}
	_own[key][what] = value
	_yours.rpc_id(peer, _own[key])


func _key(peer: int) -> String:
	var token := Pets.owner_token(peer)
	return token if token else "peer %d" % peer


@rpc("authority", "reliable", "call_local")
func _yours(what: Dictionary) -> void:
	mine = what.duplicate()


# ------------------------------------------------------------------ what players do

func ask(what: String, arg: Variant = null) -> void:
	_ask.rpc_id(1, day, what, arg)


@rpc("any_peer", "reliable", "call_local")
func _ask(on: int, what: String, arg: Variant) -> void:
	var p := _asker(on, what)
	if p != null:
		node.asked(Net.sender(), p, what, arg)


func _asker(on: int, what: String) -> Player:
	if not multiplayer.is_server() or not Net.active or node == null or on != day or what.length() > 24:
		return null
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	if p == null or p.frozen or p.asleep or _clock < float(_rates.get(peer, -1.0)):
		return null
	_rates[peer] = _clock + RATE
	return p


## Something out of our pack for one of them. It's gone from the pack at once, and it comes back
## when the host says no or the connection ends.
func pay(item: String, count: int, what: String, arg: Variant = null) -> void:
	if not Save.take({item: count}):
		return
	_serial += 1
	_pays[_serial] = {item: count}
	Save.touch()
	if rpc_id(1, &"_paid", day, _serial, item, count, what, arg) != OK:
		_answer(_serial, false)


@rpc("any_peer", "reliable", "call_local")
func _paid(on: int, serial: int, item: String, count: int, what: String, arg: Variant) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p := _asker(on, what)
	var ok := p != null and Items.LIST.has(item) and count > 0 and count <= 9 and node.paid(peer, p, item, count, what, arg)
	_answer.rpc_id(peer, serial, ok)


@rpc("authority", "reliable", "call_local")
func _answer(serial: int, ok: bool) -> void:
	if not _pays.has(serial):
		return
	var items: Dictionary = _pays[serial]
	_pays.erase(serial)
	if not ok:
		Save.give(items)
	Save.touch()


func _return_pays() -> void:
	for items: Dictionary in _pays.values():
		Save.give(items)
	_pays.clear()


## Host: something for this player to keep.
func give(peer: int, items: Dictionary, line := "") -> void:
	_given.rpc_id(peer, items, line)


@rpc("authority", "reliable", "call_local")
func _given(items: Dictionary, line: String) -> void:
	var clean := {}
	for item: Variant in items:
		if item is String and Items.LIST.has(item) and items[item] is int and items[item] > 0 and items[item] <= 9:
			clean[item] = items[item]
	if not clean.is_empty():
		world.harvest.got.emit(clean)
	if items.keys().any(func(item: Variant) -> bool: return item is String and OddThings.has(item)):
		Save.tally_up("odd_things")
	if line:
		said.emit(line)


func tell(peer: int, line: String) -> void:
	_told.rpc_id(peer, line)


@rpc("authority", "reliable", "call_local")
func _told(line: String) -> void:
	said.emit(line)


## What we look at, and what our paws do with it.
func hands(h: Hands, delta: float) -> bool:
	return node != null and node.hands(h, delta)


# ------------------------------------------------------------------ the clock

func _process(delta: float) -> void:
	_clock += delta
	if not Net.active or not _started:
		return
	if world.hosting:
		_left -= delta
		if _left <= 0.0:
			_left = TICK
			_look()
			if node != null:
				node.tick(TICK)
	if node != null and not Net.dedicated:
		node.draw(delta)


## Everybody out and about because of today, so nobody is in two places.
func out() -> Array[String]:
	var list: Array[String] = []
	if node != null:
		for one: Dictionary in node.state.get("folk", {}).values():
			list.append(one.who)
		for who: String in node.state.get("busy", []):
			list.append(who)
	return list


## Its own sounds, and what they are for people who read them.
static func sound(what: String, at: Vector3, db := -6.0, pitch := 1.0, reach := 40.0) -> void:
	if not Net.dedicated:
		Sfx.play_at(what, at, db, pitch, reach)
