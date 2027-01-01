class_name Sweet
extends Node3D
## What two people do who are fond of each other: walk paw in paw, a kiss on the cheek, a slow
## dance, leaning on each other. One asks, the other says yes, and either can stop at any
## moment. The host checks both and says when it began; every computer works the rest out from the
## shared world time, so whoever comes later sees the same.
##
## An ask is a paw held out for a few seconds. A tie is what the two do once both agreed.

enum { NONE, WALK, KISS, DANCE, LEAN, KEEP, AGAIN }
## What E does to a friend we look at, when it's the moment for it. See fits().
const OFFER := {WALK: "E  Walk paw in paw with %s", KISS: "E  Kiss %s's cheek", DANCE: "E  Ask %s to dance"}
const WARM := 20.0                # seconds after a hug in which E is for a walk
const DANCED := 90.0              # and after a dance, before the music asks for the next
const LASTS := {WALK: 12.0, KISS: 10.0, DANCE: 14.0, LEAN: 20.0, KEEP: 45.0, AGAIN: 45.0}
const TIMES := {KISS: 2.7}        # these end by themselves
const TOUCH := 0.95               # when fur meets fur
const REACH := 3.6                # to ask and to answer, on the host
const STRAY := 4.8                # further apart than this nobody holds a paw
const TURN := 0.40                # radians a second in a dance
const BEAT := 1.8                 # seconds for one sway, two notes of the music box
const TWIRL := 1.7
const KISS_LEAN := 0.20
const KISS_SQUASH := 0.006         # fur gives a little, and a breath brings two heads closer than they stand
const EVERYONE := 2
const PAIR_ONLY := 1
const NOBODY := 0
## What somebody else reads when a paw goes out to them, and what E does then.
const ASKED := {
	WALK: ["%s holds out a paw to walk with you", "E  Take %s's paw"],
	KISS: ["%s would like to kiss your cheek", "E  Let %s kiss your cheek"],
	DANCE: ["%s asks you to dance", "E  Dance with %s"],
	LEAN: ["%s would like to lean on you", "E  Lean on %s too"],
}
const MINE := {
	WALK: "Paw out to %s, to walk together", KISS: "Asking to kiss %s's cheek",
	DANCE: "Asking %s to dance", LEAN: "Asking to lean on %s",
}


## Two people and what they're doing. `a` asked.
class Tie:
	var kind := NONE
	var a := 0
	var b := 0
	var began := 0.0
	var side := -1.0               # where b walks: -1 is on a's left
	var turn := 0.0                # which way the two go, or where the dance began
	var spot := Vector3.ZERO       # the middle of the dance, in the boat's space on a boat
	var tuck := false              # b walks behind, it's narrow here
	var twirl := -99.0
	var back: Tie                  # what they go back to when this one is over
	# Worked out on each computer.
	var on := 0.0
	var gone := false
	var last := Vector3.INF
	var real := Vector3.INF         # where a is, smoothly, before being drawn closer to b
	var pace := Vector3.ZERO
	var tight := 0.0
	var trail: Array[Vector3] = []     # where a has just been, for b to follow through a door
	var behind := 0.0
	var lost := 0.0
	var paws := [0, 1]             # which paw of a and of b is held
	var played := false

	func pack() -> Array:
		return [kind, a, b, began, side, turn, spot, tuck]

	func other(peer: int) -> int:
		return b if peer == a else a

	func has(peer: int) -> bool:
		return peer == a or peer == b


var together: Together
var asks := {}                    # peer -> {what, to, began, more}
var ties: Array[Tie] = []
var fading: Array[Tie] = []
var limits := {}                  # peer -> who may ask them
var _when := {}                   # host: peer -> when they last asked something
var _clock := 0.0
var _wait := 0.0
var _runs := 0.0
var _told := -1
var _roster := 0
var _extra := {}                  # tie key -> somebody else's arm in our own view
var _hush := 0.0
var _warm := [0, -99.0]           # who we just hugged, and when
var _spent := -99.0               # the hug after which we asked already
var _clap := [0, -99.0]           # the last high five, the same way
var _danced := -99.0
var _fire := [false, -99.0]       # is there a fire close by, and when we last looked
var _tune: AudioStreamPlayer3D


func _ready() -> void:
	process_priority = 60          # after the critters have moved themselves
	Net.ended.connect(func(_why: String) -> void: _clear())
	Net.roster_changed.connect(_people_changed)
	Net.left.connect(_on_left)


func _clear() -> void:
	asks.clear()
	ties.clear()
	fading.clear()
	limits.clear()
	_when.clear()
	_told = -1
	_extra.clear()                 # they hung on our own arms and went with them


func _people_changed() -> void:
	if Net.active and Net.roster.size() > _roster:
		_told = -1                  # somebody new hears what we'd rather not
	_roster = Net.roster.size()
	for list: Dictionary in [asks, limits]:
		for peer: int in list.keys():
			if not Net.roster.has(peer):
				list.erase(peer)
	for tie: Tie in ties.duplicate():
		if not Net.roster.has(tie.a) or not Net.roster.has(tie.b):
			_drop(tie)


func _on_left(peer: int, _who: String) -> void:
	_when.erase(peer)


# ------------------------------------------------------------------ who with whom

func tie_of(peer: int) -> Tie:
	for tie in ties:
		if tie.has(peer):
			return tie
	return null


func asking(peer: int) -> int:
	var it: Dictionary = asks.get(peer, {})
	return it.what if not it.is_empty() and Clock.now - float(it.began) < float(LASTS[it.what]) else NONE


## What this player asked us, if they still do.
func asked_us(peer: int) -> int:
	return asking(peer) if asks.get(peer, {}).get("to", 0) == Net.my_id() else NONE


## Whether these two may ask each other. Both have a say.
func may(a: int, b: int) -> bool:
	var least := mini(int(limits.get(a, EVERYONE)), int(limits.get(b, EVERYONE)))
	return least >= EVERYONE or least == PAIR_ONLY and together.pairs.are(a, b)


## The two of them are busy with something short: a hug, a kiss. Paws let go for it.
func _hugging(tie: Tie) -> bool:
	return together.gestures.kind_of(tie.a) in [Gestures.CLAP, Gestures.HUG] or together.gestures.kind_of(tie.b) in [Gestures.CLAP, Gestures.HUG]


# ------------------------------------------------------------------ asking

func ask(what: int, to: int, more := "") -> void:
	_ask_for.rpc_id(1, what, to, more)


func answer(asker: int, yes: bool, more := "") -> void:
	_answer.rpc_id(1, asker, yes, more)


func let_go() -> void:
	_let_go.rpc_id(1)


## Both of them there, awake and near enough. Sitting counts.
func _close(a: Player, b: Player, reach := REACH) -> bool:
	return together.close(a, b, reach)


@rpc("any_peer", "reliable", "call_local")
func _ask_for(what: int, to: int, more: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	if what == NONE:
		if asks.has(peer):
			_asked.rpc(peer, NONE, 0, 0.0, "")
		return
	var p: Player = together.world.players.get(peer)
	var q: Player = together.world.players.get(to)
	if not LASTS.has(what) or more.length() > 80 or p == null or q == null or to == peer or _clock < float(_when.get(peer, -1.0)) + 0.2:
		return
	if not may(peer, to) or not _close(p, q) or p.swimming != q.swimming:
		return
	var with := tie_of(peer)
	if with != null and not with.has(to) or what == LEAN and not together.snug.beside(peer, to) or what != LEAN and (p.sitting or q.sitting) and what not in [KISS, KEEP, AGAIN]:
		return
	if what in [KEEP, AGAIN] and not together.pairs.can_ask(what, peer, to, more):
		return
	if p.swimming and what in [KISS, DANCE]:
		return
	_when[peer] = _clock
	together.gestures.lower(peer)
	_asked.rpc(peer, what, to, Clock.now, more)


@rpc("any_peer", "reliable", "call_local")
func _answer(asker: int, yes: bool, more: String) -> void:
	if not multiplayer.is_server() or not Net.active or more.length() > 80:
		return
	var peer := Net.sender()
	var it: Dictionary = asks.get(asker, {})
	if it.is_empty() or it.to != peer or asking(asker) == NONE:
		return
	if not yes:
		_asked.rpc(asker, NONE, 0, 0.0, "")
		return
	var p: Player = together.world.players.get(asker)
	var q: Player = together.world.players.get(peer)
	if p == null or q == null or not may(asker, peer) or not _close(p, q, REACH + 0.8):
		return
	if it.what in [KEEP, AGAIN]:
		if together.pairs.agreed(it.what, asker, peer, it.more, more):
			_asked.rpc(asker, NONE, 0, 0.0, "")
		return
	if it.what == LEAN and not together.snug.beside(asker, peer):
		return
	var old := tie_of(asker)
	if old != null and not old.has(peer) or tie_of(peer) != null and tie_of(peer) != old:
		return
	_asked.rpc(asker, NONE, 0, 0.0, "")
	if asks.has(peer):
		_asked.rpc(peer, NONE, 0, 0.0, "")
	var from := Together.where(p)
	var to := Together.where(q)
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var turn := atan2(-flat.x, -flat.z) if flat.length() > 0.05 else p.yaw
	var spot := (from + to) * 0.5
	var ship := together.world.shipyard.aboard(asker)
	if ship != null:
		spot = ship.global_transform.affine_inverse() * spot
		if it.what == DANCE:
			turn -= ship.rotation.y
	_tied.rpc([it.what, asker, peer, Clock.now, -1.0, turn, spot, false])


@rpc("any_peer", "reliable", "call_local")
func _let_go() -> void:
	if multiplayer.is_server():
		var tie := tie_of(Net.sender())
		if tie != null:
			_untied.rpc(tie.a, tie.b)


## Whoever walks while the other stands still goes ahead from now on.
@rpc("any_peer", "reliable", "call_local")
func _lead() -> void:
	if not multiplayer.is_server():
		return
	var tie := tie_of(Net.sender())
	if tie != null and tie.kind == WALK and tie.b == Net.sender() and _clock > float(_when.get(-tie.b, -1.0)) + 0.4:
		_when[-tie.b] = _clock
		_led.rpc(tie.a, tie.b)


@rpc("any_peer", "reliable", "call_local")
func _narrow(on: bool, side: float) -> void:
	if not multiplayer.is_server():
		return
	var tie := tie_of(Net.sender())
	if tie != null and tie.kind == WALK and tie.b == Net.sender() and absf(side) == 1.0 and (tie.tuck != on or tie.side != side):
		_narrowed.rpc(tie.b, on, side)


@rpc("any_peer", "reliable", "call_local")
func _twirl() -> void:
	if not multiplayer.is_server():
		return
	var tie := tie_of(Net.sender())
	if tie != null and tie.kind == DANCE and Clock.now > tie.twirl + TWIRL + 0.8:
		_twirled.rpc(tie.a, Clock.now)


@rpc("any_peer", "reliable", "call_local")
func _limit(who: int) -> void:
	if multiplayer.is_server() and Net.active and Net.roster.has(Net.sender()):
		_limited.rpc(Net.sender(), clampi(who, NOBODY, EVERYONE))


func send_to(peer: int) -> void:
	for other: int in limits:
		_limited.rpc_id(peer, other, limits[other])
	for other: int in asks:
		if asking(other) != NONE:
			_asked.rpc_id(peer, other, asks[other].what, asks[other].to, asks[other].began, asks[other].more)
	for tie in ties:
		_tied.rpc_id(peer, tie.pack())


# ------------------------------------------------------------------ everyone hears

@rpc("authority", "reliable", "call_local")
func _asked(peer: int, what: int, to: int, began: float, more: String) -> void:
	if what == NONE:
		asks.erase(peer)
		return
	var before := asks.has(peer)
	asks[peer] = {"what": what, "to": to, "began": began, "more": more}
	if to != Net.my_id() or Clock.now - began > 2.0 or together.world.me == null:
		return
	var line := ""
	if what in [KEEP, AGAIN]:
		line = together.pairs.asked_words(what, peer, more)
	else:
		line = ASKED[what][0] % Net.name_of(peer)
	together.noted.emit(line)
	if not before:
		var p: Player = together.world.players.get(peer)
		if p != null:
			Sfx.play_at("ask", p.global_position + Vector3.UP * 1.2, -7.0, 1.0, 14.0)


@rpc("authority", "reliable", "call_local")
func _tied(row: Array) -> void:
	var tie := Tie.new()
	tie.kind = row[0]
	tie.a = row[1]
	tie.b = row[2]
	tie.began = row[3]
	tie.side = row[4]
	tie.turn = row[5]
	tie.spot = row[6]
	tie.tuck = row[7]
	tie.behind = 1.0 if tie.tuck else 0.0
	for old: Tie in ties.duplicate():
		if old.has(tie.a) or old.has(tie.b):
			if TIMES.has(tie.kind) and old.has(tie.a) and old.has(tie.b) and not TIMES.has(old.kind):
				tie.back = old          # a kiss on the way, then on they go
			_drop(old, tie.back == old)
	if TIMES.has(tie.kind) and Clock.now - tie.began > float(TIMES[tie.kind]):
		return
	tie.played = Clock.now - tie.began > 1.0
	if tie.kind == WALK:
		tie.paws = [0 if tie.side < 0.0 else 1, 1 if tie.side < 0.0 else 0]
	ties.append(tie)
	var me := together.world.me
	if me == null or not tie.has(me.id):
		return
	me.angler.cancel()
	_runs = 0.0
	if not TIMES.has(tie.kind):
		Save.tally_up("tied")
	if tie.kind in [WALK, DANCE]:
		me.rest_paws()
	if tie.kind == WALK:
		together.noted.emit("Paw in paw. X  Let go" if tie.a == me.id else "Paw in paw. %s goes ahead" % Net.name_of(tie.a))


@rpc("authority", "reliable", "call_local")
func _untied(a: int, b: int) -> void:
	for tie: Tie in ties.duplicate():
		if tie.a == a and tie.b == b:
			tie.back = null
			_drop(tie)


@rpc("authority", "reliable", "call_local")
func _led(a: int, b: int) -> void:
	var tie := tie_of(a)
	if tie == null or tie.a != a or tie.b != b:
		return
	tie.a = b
	tie.b = a
	tie.side = -tie.side
	tie.paws.reverse()
	tie.last = Vector3.INF
	tie.tuck = false


@rpc("authority", "reliable", "call_local")
func _narrowed(b: int, on: bool, side: float) -> void:
	var tie := tie_of(b)
	if tie != null:
		tie.tuck = on
		tie.side = side


@rpc("authority", "reliable", "call_local")
func _twirled(a: int, at: float) -> void:
	var tie := tie_of(a)
	if tie != null:
		tie.twirl = at


@rpc("authority", "reliable", "call_local")
func _limited(peer: int, who: int) -> void:
	limits[peer] = who
	if not multiplayer.is_server():
		return
	for tie: Tie in ties.duplicate():
		if tie.has(peer) and not may(tie.a, tie.b):
			_untied.rpc(tie.a, tie.b)
	for other: int in asks.keys():
		if not may(other, asks[other].to):
			_asked.rpc(other, NONE, 0, 0.0, "")


## Over: everything eases back to how it was.
func _drop(tie: Tie, soon_back := false) -> void:
	ties.erase(tie)
	tie.gone = true
	if tie.on > 0.0 and not Net.dedicated:
		fading.append(tie)
	var me := together.world.me
	if me == null or not tie.has(me.id) or soon_back:
		return
	if tie.kind in [WALK, DANCE]:
		me.take_up_again()
	if tie.kind == DANCE:
		_danced = Clock.now
		_warm = [tie.other(me.id), Clock.now]      # a walk after the dance?
	if tie.kind == WALK and together.world.players.has(tie.other(me.id)):
		Sfx.play("step", -20.0, 1.5)


# ------------------------------------------------------------------ our own paws

## Before anything else gets the keys. True when they're ours this tick.
func hands(h: Hands, delta: float) -> bool:
	var p := h.player
	_wait -= delta
	match together.gestures.kind_of(p.id):
		Gestures.HUG:
			if together.gestures.acts[p.id].began != _spent:
				_warm = [together.gestures.acts[p.id].other, Clock.now]
		Gestures.CLAP:
			# One high five leaves room for a hug. A second one is as good as a hug.
			var act: Dictionary = together.gestures.acts[p.id]
			if act.began != _clap[1]:
				if _clap[0] == act.other and act.began - float(_clap[1]) < 90.0:
					_warm = [act.other, Clock.now]
				_clap = [act.other, act.began]
	var tie := tie_of(p.id)
	if tie != null and TIMES.has(tie.kind):
		return true                 # for two seconds there's nothing else
	# Somebody asks us: look at them, or just sit there when they sit beside us.
	for peer: int in asks:
		var what := asked_us(peer)
		if what == NONE:
			continue
		var who: Player = together.world.players.get(peer)
		var by := p.sitting and together.snug.beside(p.id, peer) or tie != null and tie.kind == DANCE and tie.has(peer)
		if who == null or not (by or together.friend_at(p, REACH - 0.5) == who or still_here(p) == who):
			continue
		if by and p.sitting and (Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO):
			p.stand_up()
			return true
		if what in [KEEP, AGAIN]:
			return together.pairs.answer_hands(h, what, peer, asks[peer].more)
		h.prompt = ASKED[what][1] % Net.name_of(peer)
		h.keys = "X  Not now"
		if _wait > 0.0:
			return true
		if Controls.tapped("interact"):
			_wait = 0.4
			answer(peer, true)
		elif Controls.tapped("take_down"):
			_wait = 0.4
			answer(peer, false)
		return true
	var mine := asking(p.id)
	if mine != NONE:
		return _asking_hands(h, mine)
	if tie != null:
		return _tied_hands(h, tie)
	return _seat_hands(h) if p.sitting else false


## Who we just hugged. After a hug you look past each other's cheek, and they still count as looked at.
func still_here(p: Player) -> Player:
	var who: Player = together.world.players.get(_warm[0])
	if who == null or Clock.now - float(_warm[1]) > 6.0:
		return null
	var to := who.global_position - p.global_position
	var look := p.look_basis() * Vector3.FORWARD
	return who if to.length() < 2.0 and Vector2(look.x, look.z).normalized().dot(Vector2(to.x, to.z).normalized()) > 0.3 else null


## What E asks of a friend right now. One thing at a time, the one that fits: a dance by the music
## or by a fire in the evening, a walk after a hug or two high fives, a kiss while walking. NONE is a paw held up, for
## a high five or a hug, and that's how it begins.
func fits(p: Player, friend: Player) -> int:
	if not may(p.id, friend.id) or p.sitting or friend.sitting or p.swimming != friend.swimming or tie_of(friend.id) != tie_of(p.id):
		return NONE
	var walking := tie_of(p.id) != null
	if p.swimming:
		return NONE if walking else WALK
	if Clock.now - _danced > DANCED and (music_near(p.global_position) or _by_a_fire(p.global_position)):
		return DANCE
	if walking:
		return KISS
	return WALK if _warm[0] == friend.id and Clock.now - float(_warm[1]) < WARM else NONE


## True when E was ours: the one thing there is to ask.
func offer_hands(h: Hands, friend: Player) -> bool:
	var p := h.player
	var what := fits(p, friend)
	if what == NONE:
		return false
	h.prompt = OFFER[what] % Net.name_of(friend.id)
	h.keys = "X  Let go" if tie_of(p.id) != null else ""
	if _wait <= 0.0 and Controls.tapped("interact"):
		_wait = 0.4
		_warm[1] = minf(_warm[1], Clock.now - WARM)
		_spent = together.gestures.acts.get(p.id, {}).get("began", -99.0)
		if what == DANCE:
			_danced = Clock.now
		ask(what, friend.id)
	return true


## A fire burns close by, and the sun is low or gone.
func _by_a_fire(at: Vector3) -> bool:
	if Clock.sun() > 0.25 or Clock.part() < 0.4:
		return false
	if absf(Clock.now - float(_fire[1])) > 0.7:
		_fire = [together.world.toasting.fires().any(func(spot: Vector3) -> bool: return spot.distance_to(at) < 7.0), Clock.now]
	return _fire[0]


## A paw is out: they answer, or we take it back.
func _asking_hands(h: Hands, what: int) -> bool:
	var p := h.player
	var to: int = asks[p.id].to
	var who: Player = together.world.players.get(to)
	if who == null or Together.where(who).distance_to(p.global_position) > REACH + 1.0 or Controls.tapped("take_down"):
		ask(NONE, 0)
		return true
	if what in [KEEP, AGAIN]:
		h.prompt = together.pairs.asking_words(what, to, asks[p.id].more)
		h.keys = "X  Never mind"
		return true
	h.prompt = MINE[what] % Net.name_of(to)
	h.keys = "X  Never mind"
	return true


func _tied_hands(h: Hands, tie: Tie) -> bool:
	var p := h.player
	var who := Net.name_of(tie.other(p.id))
	match tie.kind:
		DANCE:
			h.prompt = "Dancing with %s" % who
			h.keys = "LMB  Twirl    X  Stop"
			if Controls.tapped("take_down") or Controls.move_vector() != Vector2.ZERO or Controls.tapped("up"):
				let_go()
			elif Controls.tapped("reel"):
				_twirl.rpc_id(1)
			return true
		LEAN:
			return together.snug.lean_hands(h, tie, who)
		WALK:
			if Controls.tapped("take_down"):
				let_go()
				return true
	return false


## The line above the hotbar while something of ours goes on.
func keys(p: Player) -> String:
	var tie := tie_of(p.id)
	return "X  Let go" if tie != null and tie.kind == WALK else ""


## Side by side on a seat: E is for the one beside us when we look at them, else it stands up.
func _seat_hands(h: Hands) -> bool:
	var p := h.player
	var by := together.snug.neighbour(p.id)
	if by == 0 or not may(p.id, by):
		return false
	var who: Player = together.world.players.get(by)
	if who == null or together.friend_at(p) != who or together.hand_over.offers.has(by):
		return false
	h.prompt = "E  Lean on %s" % Net.name_of(by)
	h.keys = "Space  %s" % ("Stand up" if together.world.fair.wheel.ridden(p) == null else "Get off at the bottom")
	if _wait <= 0.0 and Controls.tapped("interact"):
		_wait = 0.4
		ask(LEAN, by)
	elif Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO:
		p.stand_up()
	return true


# ------------------------------------------------------------------ walking together, on our own computer

func _heading(tie: Tie, delta: float) -> void:
	var a: Player = together.world.players[tie.a]
	if not tie.real.is_finite() or tie.real.distance_to(Together.where(a)) > 3.0:
		tie.real = Together.where(a)
	tie.real = a.global_position if a.local else tie.real.lerp(a.net_position, 1.0 - exp(-14.0 * delta))
	var at := tie.real
	var ship := a.boat()
	if ship != null and a.deck.up:
		at = a.deck.at if a.local else a.deck._seen
	if not tie.last.is_finite() or tie.last.distance_to(at) > 3.0:
		tie.last = at
	var v := (at - tie.last) / maxf(delta, 0.001)
	v.y = 0.0
	tie.last = at
	tie.pace = tie.pace.lerp(v, 1.0 - exp(-10.0 * delta))
	if tie.pace.length() > 0.7:
		var off := angle_difference(tie.turn, atan2(-tie.pace.x, -tie.pace.z))
		if absf(off) < 2.2:         # a few steps back is not a turn
			tie.turn = wrapf(tie.turn + clampf(off * (1.0 - exp(-4.5 * delta)), -3.2 * delta, 3.2 * delta), -PI, PI)
	tie.behind = move_toward(tie.behind, 1.0 if tie.tuck else 0.0, delta * 3.0)
	if tie.trail.is_empty() or tie.trail[-1].distance_to(tie.real) > 0.18:
		tie.trail.append(tie.real)
		if tie.trail.size() > 22:
			tie.trail.pop_front()


## How far apart they walk: ears, hats and hair of both fit in between.
func gap(tie: Tie) -> float:
	var a: Player = together.world.players[tie.a]
	var b: Player = together.world.players[tie.b]
	return clampf(ClosePose.half(body_of(a)) + ClosePose.half(body_of(b)) + 0.04, 1.08, 1.40)


## Where b goes, seen from where a is.
func _beside(tie: Tie) -> Vector3:
	var out := Vector3(tie.side * gap(tie), 0, 0).lerp(Vector3(tie.side * 0.22, 0, 1.0), smoothstep(0.0, 1.0, tie.behind))
	return out.rotated(Vector3.UP, tie.turn)


static func body_of(p: Player) -> Critter:
	return p._shadow if p.local else p._critter


## We walk with somebody who goes ahead: our own feet take us beside them.
## Called with what the keys say, in our own directions; gives back what the feet do.
func steer(p: Player, move: Vector2, delta: float) -> Vector2:
	var tie := tie_of(p.id)
	if tie == null or tie.kind != WALK or _hugging(tie):
		return move if tie == null or tie.kind == WALK else Vector2.ZERO
	if tie.a == p.id:
		return move
	# Not where they're drawn: that leans over to us, and we'd run after our own shadow.
	if not together.world.players.has(tie.a) or not tie.real.is_finite():
		return move
	var still := tie.pace.length() < 0.4
	if move != Vector2.ZERO and still:
		_runs += delta
		if _runs > 0.12:
			_runs = 0.0
			_lead.rpc_id(1)
		return move
	if move != Vector2.ZERO and Controls.held("sprint") and (Basis(Vector3.UP, p.yaw) * Vector3(move.x, 0, move.y)).normalized().dot(tie.pace.normalized()) < 0.3:
		_runs += delta
		if _runs > 0.35:
			let_go()                # off they run
		return move
	if move == Vector2.ZERO:
		_runs = 0.0
	var to := tie.real + (_beside(tie) if not tie.tuck else Vector3.ZERO) - p.global_position
	if tie.tuck:
		to = _step_behind(tie, p)
	elif tie.pace.length() > 1.5:
		to += tie.pace * 0.07           # they're a little further than we see
	to.y = 0.0
	var wish := to * 7.0 + tie.pace * (0.75 if not tie.tuck else 0.0)
	if to.length() < 0.05 and still:
		wish = Vector3.ZERO
	wish = wish.limit_length(Player.RUN * 1.25)
	if p.is_on_floor() and wish.length() > 0.1 and not _no_floor(tie.real):
		# They walk on the edge: we go along it with them, not over it.
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, tie.turn)
		var across := ahead.rotated(Vector3.UP, PI * 0.5)
		for way: Vector3 in [wish, ahead * wish.dot(ahead), across * wish.dot(across), Vector3.ZERO]:
			wish = way
			if way.length() < 0.05 or not _no_floor(p.global_position + way.normalized() * 0.42):
				break
	var top := (Player.RUN if p.can_rush() else Player.WALK) * p.speed_up() * Save.gear_value("boots") * 0.01
	var local := Basis(Vector3.UP, -p.yaw) * wish / maxf(top, 0.1)
	return Vector2(local.x, local.z)


## It's narrow: we go where they went, to the last spot we can reach in a straight line.
func _step_behind(tie: Tie, p: Player) -> Vector3:
	var at := p.global_transform.translated(Vector3.UP * 0.47)       # what we can step over isn't in the way
	var nearest := -1
	for i in range(tie.trail.size() - 1, -1, -1):
		var spot := tie.trail[i]
		if Vector2(spot.x - tie.real.x, spot.z - tie.real.z).length() < 0.92:
			continue
		var to := spot - p.global_position
		to.y = 0.0
		if nearest < 0 or to.length() < Vector2(tie.trail[nearest].x - p.global_position.x, tie.trail[nearest].z - p.global_position.z).length():
			nearest = i
		if not p.test_move(at, to):
			return to
	# Nothing in a straight line: back onto their trail where it's closest, and along it.
	if nearest < 0:
		return Vector3.ZERO
	var next := tie.trail[mini(nearest + 1, tie.trail.size() - 1)] - p.global_position
	next.y = 0.0
	return next


## The same on the boards of a boat, in the boat's space.
func steer_deck(p: Player, ship: Ship, move: Vector2) -> Vector2:
	var tie := tie_of(p.id)
	if tie == null or tie.kind != WALK or _hugging(tie):
		return move if tie == null or tie.kind == WALK else Vector2.ZERO
	var a: Player = together.world.players.get(tie.a)
	if tie.a == p.id or a == null or a.boat() != ship or not a.deck.up:
		return move
	if move != Vector2.ZERO and tie.pace.length() < 0.3:
		_lead.rpc_id(1)
		return move
	var to := a.deck._seen + _beside(tie) - p.deck.at
	to.y = 0.0
	if to.length() < 0.08:
		return Vector2.ZERO
	var out := (Basis(Vector3.UP, ship.rotation.y - p.yaw) * (to * 5.0 + tie.pace)) / DeckWalk.SPEED
	return Vector2(out.x, out.z).limit_length(1.0)


## In the water we're drawn along at the other's side.
func tow(p: Player, delta: float) -> bool:
	var tie := tie_of(p.id)
	if tie == null or tie.kind != WALK or tie.b != p.id or Controls.move_vector() != Vector2.ZERO:
		return false
	var a: Player = together.world.players.get(tie.a)
	if a == null or not a.swimming or not tie.real.is_finite():
		return false
	var to := tie.real + _beside(tie) - p.global_position
	var wish := (to * 2.6 + tie.pace * 0.8).limit_length(Player.SWIM_FAST * 1.2)
	p.velocity = p.velocity.lerp(wish, 1.0 - exp(-5.0 * delta))
	return true


## Nothing to stand on there: the edge of a pier, a hole, a cliff.
func _no_floor(at: Vector3, low := 0.75) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.95, at - Vector3.UP * low, together.world.me.collision_mask)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Moves us a little, unless something is in the way. Never over an edge.
func nudge(p: Player, step: Vector3) -> bool:
	var ship := p.boat()
	if ship != null:
		if not p.deck.up:
			return false
		var before := p.deck.at
		var to := before + ship.basis.inverse() * step
		var ends := ship.deck_ends()
		to.z = clampf(to.z, ends.x, ends.y)
		var half := maxf(ship.deck_half(to.z, to.y) - DeckWalk.ROOM, 0.05)
		to.x = clampf(to.x, -half, half)
		p.deck.at = ship.deck_move(before, to)
		return true
	if p.sitting or p.swimming or p.test_move(p.global_transform, step):
		return false
	if p.is_on_floor() and _no_floor(p.global_position + step + Vector3(step.x, 0, step.z).normalized() * 0.22):
		return false
	p.global_position += step
	return true


func _physics_process(delta: float) -> void:
	_clock += delta
	if not Net.active:
		return
	if multiplayer.is_server():
		_keep_watch(delta)
	for tie in ties:
		if tie.kind == WALK and together.world.players.has(tie.a) and together.world.players.has(tie.b):
			_heading(tie, delta)
	var me := together.world.me
	if me == null:
		return
	_hush -= delta
	_say_limit()
	var tie := tie_of(me.id)
	if tie == null or not together.world.players.has(tie.other(me.id)):
		return
	var other: Player = together.world.players[tie.other(me.id)]
	if me.frozen or me.asleep or me.riding != null or me.companion != null and me.companion.mounted:
		_give_up(tie)
		return
	match tie.kind:
		WALK: _walk(tie, me, other, delta)
		KISS: _face_each_other(tie, me, other, delta)
		DANCE: _dance(tie, me, other, delta)
		LEAN:
			if not me.sitting and me.boat() == null or not together.snug.beside(me.id, other.id):
				_give_up(tie)


func _give_up(tie: Tie) -> void:
	if not tie.gone and _hush <= 0.0:
		_hush = 0.6                 # the host's answer takes a moment
		let_go()


## Lets go by itself where two can't go on: a ladder, a gap too narrow, somebody running off.
func _walk(tie: Tie, me: Player, other: Player, delta: float) -> void:
	var mine := me.boat()
	if me.climbing or me.sitting or mine != null and not me.deck.up or me.angler.state == Angler.State.FIGHT or me._pull > 0.0:
		_give_up(tie)
		return
	if me.held != "hand" and (tie.paws[0 if tie.a == me.id else 1] == 1 or me.building()):
		_give_up(tie)               # that paw is needed for something else
		return
	var there := Together.where(other)
	var apart := Vector2(there.x - me.global_position.x, there.z - me.global_position.z).length()
	var limit := (3.4 if tie.tuck else 2.4) if Clock.now - tie.began > 1.5 else 4.0
	if apart > 4.3:
		_give_up(tie)
	elif apart > limit or absf(there.y - me.global_position.y) > 1.6 or mine != other.boat():
		tie.lost += delta
		if tie.lost > 0.55:
			_give_up(tie)
	else:
		tie.lost = 0.0
	if tie.b != me.id or mine != null or me.swimming:
		return
	# No room beside them, or no ground: walk behind for a bit, still holding on. If there's room on
	# their other side, that's where we come out again.
	var blocked := _blocked(tie, me, other, tie.side)
	tie.tight = move_toward(tie.tight, 1.0 if blocked else 0.0, delta * (7.0 if blocked else 2.2))
	if _hush > 0.0:
		return
	if tie.tight >= 1.0 and tie.tuck and not _blocked(tie, me, other, -tie.side):
		_hush = 0.3
		tie.tight = 0.6
		_narrow.rpc_id(1, true, -tie.side)
	elif tie.tight >= 1.0 and not tie.tuck or tie.tight <= 0.0 and tie.tuck:
		_hush = 0.15
		_narrow.rpc_id(1, tie.tight >= 1.0, tie.side)


## Whether there's a wall or a drop on one side of whoever goes ahead, here or where they'll be in a moment.
func _blocked(tie: Tie, me: Player, other: Player, s: float) -> bool:
	var from := (tie.real if tie.real.is_finite() else Together.where(other)) + Vector3.UP * 0.12
	var side := Vector3(s * gap(tie), 0, 0).rotated(Vector3.UP, tie.turn)
	for ahead: float in [0.0, 0.32]:
		var body := Transform3D(Basis.IDENTITY, from + tie.pace * ahead)
		if me.test_move(body, side) and me.test_move(body.translated(Vector3.UP * 0.4), side) or _no_floor(body.origin + side * 1.12):
			return true
	return false


func _face_each_other(tie: Tie, me: Player, other: Player, delta: float) -> void:
	if me.sitting:
		return
	var dir := Vector3.FORWARD.rotated(Vector3.UP, tie.turn) * (1.0 if tie.a == me.id else -1.0)
	me.yaw = lerp_angle(me.yaw, atan2(-dir.x, -dir.z), 1.0 - exp(-7.0 * delta))
	me.pitch = lerpf(me.pitch, -0.08, 1.0 - exp(-4.0 * delta))
	if Clock.now - tie.began > 1.2:
		return
	# Where they really are: we see them a little to the side.
	var to := Together.where(other) - me.global_position
	var step := (Vector3(to.x, 0, to.z) - dir * _nose_gap(tie)).limit_length(1.5) * (1.0 - exp(-4.5 * delta))
	nudge(me, step)


## Nose to cheek, for these two, unless a brim or a horn needs more room than that.
func _nose_gap(tie: Tie) -> float:
	var a := body_of(together.world.players[tie.a])
	var b := body_of(together.world.players[tie.b])
	var key := hash([tie.kind, a.look, b.look])
	if int(tie.get_meta("fits", 0)) == key:
		return tie.get_meta("gap")
	var gap_ := ClosePose.reach(a, KISS_LEAN) + absf(ClosePose.cheek(b, 1.0).length() - 0.02) * 0.98 * Critter.SCALE - 0.02
	var there := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -gap_)) * ClosePose.head_place(Vector3.ZERO, Vector3(0.05, 0.85, -0.08))
	gap_ += ClosePose.room_for(a, ClosePose.head_place(Vector3(KISS_LEAN, 0, 0), kiss_nod(a)), b, there, Vector3.BACK, KISS_SQUASH)
	tie.set_meta("fits", key)
	tie.set_meta("gap", gap_)
	return gap_


## A hat is tipped back for it.
static func kiss_nod(c: Critter) -> Vector3:
	return Vector3(0.30, 0, 0.16) if float(ClosePose.size_of(c).brim) > 0.52 else Vector3(-0.05, 0, 0.10)


func _round(tie: Tie) -> float:
	return tie.turn + (Clock.now - tie.began) * TURN


func _dance(tie: Tie, me: Player, other: Player, delta: float) -> void:
	var ship := me.boat()
	if me.sitting or me.swimming or me.climbing or other.global_position.distance_to(me.global_position) > 3.6 or ship != other.boat():
		_give_up(tie)
		return
	var turn := _round(tie) + (ship.rotation.y if ship != null else 0.0)
	var middle := ship.global_transform * tie.spot if ship != null else tie.spot
	var dir := Vector3.FORWARD.rotated(Vector3.UP, turn) * (-0.5 if tie.a == me.id else 0.5) * dance_gap(tie)
	var sway := Vector3.RIGHT.rotated(Vector3.UP, turn) * 0.07 * sin(Clock.now * TAU / BEAT)
	var to := middle + dir + sway - me.global_position
	to.y = 0.0
	nudge(me, to * (1.0 - exp(-5.0 * delta)))
	# The room turns with us, and the one we dance with stays where we look.
	me.yaw = wrapf(me.yaw + TURN * delta, -PI, PI)
	if Clock.now - tie.began < 1.2:
		var at := other.global_position - me.global_position
		me.yaw = lerp_angle(me.yaw, atan2(-at.x, -at.z), 1.0 - exp(-6.0 * delta))


func dance_gap(tie: Tie) -> float:
	var a := body_of(together.world.players[tie.a])
	var b := body_of(together.world.players[tie.b])
	return ClosePose.reach(a, 0.0) + ClosePose.reach(b, 0.0) + 0.10


## The host ends what can't be true any more, whatever the two computers say.
func _keep_watch(delta: float) -> void:
	for tie: Tie in ties.duplicate():
		var a: Player = together.world.players.get(tie.a)
		var b: Player = together.world.players.get(tie.b)
		if TIMES.has(tie.kind):
			continue
		var far := a == null or b == null or a.frozen or b.frozen or a.asleep or b.asleep or Together.where(a).distance_to(Together.where(b)) > STRAY
		tie.set_meta("far", float(tie.get_meta("far", 0.0)) + delta if far else 0.0)
		if float(tie.get_meta("far")) > 0.8:
			_untied.rpc(tie.a, tie.b)


func _say_limit() -> void:
	var now := int(Settings.now.close)
	if now != _told:
		_told = now
		_limit.rpc_id(1, now)


# ------------------------------------------------------------------ what everybody sees

func _process(delta: float) -> void:
	for peer: int in asks.keys():
		if asking(peer) == NONE:
			asks.erase(peer)
	for tie: Tie in ties.duplicate():
		if TIMES.has(tie.kind) and Clock.now - tie.began > float(TIMES[tie.kind]):
			var back := tie.back
			tie.back = null
			ties.erase(tie)
			tie.gone = true
			fading.append(tie)
			if back != null and tie_of(back.a) == null and tie_of(back.b) == null:
				back.gone = false
				back.last = Vector3.INF
				fading.erase(back)
				ties.append(back)
			elif together.world.me != null and tie.has(together.world.me.id) and back != null:
				together.world.me.take_up_again()
	if Net.dedicated:
		return
	for tie in ties:
		tie.on = move_toward(tie.on, 0.0 if tie.kind == WALK and _hugging(tie) else 1.0, delta * 3.2)
		_draw(tie, delta)
	for tie: Tie in fading.duplicate():
		tie.on = move_toward(tie.on, 0.0, delta * 3.6)
		_draw(tie, delta)
		if tie.on <= 0.0:
			fading.erase(tie)
			for peer: int in [tie.a, tie.b]:
				var p: Player = together.world.players.get(peer)
				if p != null and tie_of(peer) == null:
					ClosePose.let_be(body_of(p))
	# Two who hug bend their ears for it as well.
	for peer: int in together.gestures.acts:
		var act: Dictionary = together.gestures.acts[peer]
		if act.kind == Gestures.HUG and peer < int(act.other) and together.gestures.kind_of(peer) == Gestures.HUG and together.world.players.has(peer) and together.world.players.has(act.other):
			var t := Gestures.age(act)
			ClosePose.ears_apart(body_of(together.world.players[peer]), body_of(together.world.players[act.other]), smoothstep(0.1, 0.55, t) * (1.0 - smoothstep(2.3, 2.75, t)))
	_music()


func _draw(tie: Tie, delta: float) -> void:
	var a: Player = together.world.players.get(tie.a)
	var b: Player = together.world.players.get(tie.b)
	if a == null or b == null:
		return
	# Nose to nose nobody needs to read who it is.
	for p: Player in [a, b]:
		if not p.local and tie.has(Net.my_id()) and tie.kind != WALK and not tie.gone:
			p._name_tag.visible = false
	var on := smoothstep(0.0, 1.0, tie.on)
	match tie.kind:
		WALK: _draw_walk(tie, a, b, on, delta)
		KISS: _draw_kiss(tie, a, b, on)
		DANCE: _draw_dance(tie, a, b, on)
		LEAN: together.snug.draw_lean(tie, a, b, on, delta)


## Puts somebody else's body where it belongs beside ours. Our own stays where our feet are.
static func _place(p: Player, at: Vector3, on: float) -> void:
	if not p.local and at.is_finite() and at.distance_to(p.global_position) < 2.2:
		p.global_position = p.global_position.lerp(at, on)


func _floor_under(at: Vector3, high: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, high + 0.9, at.z), Vector3(at.x, high - 1.1, at.z), World.SOLID)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if not hit.is_empty() else NAN


static func seen_at(p: Player) -> Vector3:
	if not p.local:
		return p.global_position
	var ship := p.boat()
	return p._boat_pose(ship, true).origin if ship != null else p.get_global_transform_interpolated().origin


func _draw_walk(tie: Tie, a: Player, b: Player, on: float, delta: float) -> void:
	var ship := a.boat()
	if not tie.gone and on > 0.0:
		var out := _beside(tie)
		if ship != null:
			out = ship.basis.orthonormalized() * out
		# b is drawn beside a, wherever the last message had them.
		if not b.local:
			var at := seen_at(a) + out
			if ship != null or b.swimming:
				at.y = b.global_position.y
			else:
				var ground := _floor_under(at, seen_at(a).y)
				at.y = ground if not is_nan(ground) and absf(ground - b.net_position.y) < 1.3 else b.global_position.y
			_place(b, at, on)
		elif not a.local:
			var at := seen_at(b) - out
			if Vector2(at.x - a.global_position.x, at.z - a.global_position.z).length() < 0.5:
				at.y = a.global_position.y
				_place(a, a.global_position.lerp(at, 0.5), on)
	var turn := tie.turn + (ship.rotation.y if ship != null else 0.0)
	var moving := clampf(tie.pace.length() / 1.5, 0.0, 1.0)
	_body_turn(a, turn, moving * on)
	_body_turn(b, turn, moving * on)
	_float_like_otters(tie, a, b, on)
	# The two paws meet in the middle, a little lower, and swing with the steps.
	var ca := body_of(a)
	var cb := body_of(b)
	ClosePose.ears_apart(ca, cb, on)
	_choose_paws(tie, a, b)
	var sa := ClosePose.shoulder(ca, tie.paws[0])
	var sb := ClosePose.shoulder(cb, tie.paws[1])
	var swing := sin(ca._t) * 0.075 * clampf(tie.pace.length() / 3.0, 0.0, 1.0)
	var hold := (sa + sb) * 0.5 + Vector3.DOWN * lerpf(0.17, 0.02, clampf(sa.distance_to(sb) - 0.5, 0.0, 1.0)) + Vector3.FORWARD.rotated(Vector3.UP, turn) * (0.05 + swing)
	tie.set_meta("hold", hold)
	for i in 2:
		var c: Critter = [ca, cb][i]
		var way: Vector3 = (hold - ClosePose.shoulder(c, tie.paws[i])).normalized()
		ClosePose.arm_to(c, tie.paws[i], hold - way * 0.035, on)
	var me := together.world.me
	if me != null and tie.has(me.id) and not Controls.clean:
		_friend_paw(tie, together.world.players[tie.other(me.id)], tie.paws[1 if tie.a == me.id else 0], on, delta)


## The paw nearest to the other one is the one that's held. It only changes when it has to.
func _choose_paws(tie: Tie, a: Player, b: Player) -> void:
	for i in 2:
		var p: Player = [a, b][i]
		var q: Player = [b, a][i]
		var side := (q.global_position - p.global_position).rotated(Vector3.UP, -(p._facing if p.local else p.rotation.y + p._critter.rotation.y)).x
		if side > 0.45 and p.held == "hand":
			tie.paws[i] = 1
		elif side < -0.45:
			tie.paws[i] = 0


## While they walk, bodies face where they go and heads look where they look.
static func _body_turn(p: Player, turn: float, on: float) -> void:
	if p.local:
		return
	var off := clampf(angle_difference(p.rotation.y, turn), -1.15, 1.15) * on
	p._critter.rotation.y = off
	p._critter.head.rotation.y = -off * 0.92


## Otters hold paws while they rest on the water, so neither drifts away.
func _float_like_otters(tie: Tie, a: Player, b: Player, on: float) -> void:
	var calm := a.swimming and b.swimming and tie.pace.length() < 0.45 and minf(a.global_position.y, b.global_position.y) > -1.35
	var part := move_toward(float(tie.get_meta("float", 0.0)), 1.0 if calm and not tie.gone else 0.0, get_process_delta_time() * 0.8)
	tie.set_meta("float", part)
	if part <= 0.0:
		return
	var lie := smoothstep(0.0, 1.0, part) * on
	for p: Player in [a, b]:
		var c := body_of(p)
		c._body.rotation.x = lerp_angle(c._body.rotation.x, 1.28 + 0.05 * sin(Clock.now * 1.3 + p.id), lie)
		c._body.position.y = lerpf(c._body.position.y, 0.80 + 0.03 * sin(Clock.now * 1.6 + p.id), lie)
		c._body.position.z = lerpf(0.0, -0.45, lie)
		c.head.rotation.x = lerpf(c.head.rotation.x, -0.35, lie)
		c.be_still(lie)
		c.hold_head(lie)
		c._legs[0].rotation.x = lerpf(c._legs[0].rotation.x, 0.25 + 0.12 * sin(Clock.now * 1.9), lie)
		c._legs[1].rotation.x = lerpf(c._legs[1].rotation.x, 0.25 - 0.12 * sin(Clock.now * 1.9), lie)


func _draw_kiss(tie: Tie, a: Player, b: Player, on: float) -> void:
	var t := Clock.now - tie.began
	var close := smoothstep(0.15, TOUCH, t) * (1.0 - smoothstep(TOUCH + 0.75, TOUCH + 1.3, t))
	var seated := a.sitting or b.sitting
	var dir := Vector3.FORWARD.rotated(Vector3.UP, tie.turn)
	if not seated:
		# Exactly as far apart as nose and cheek need, by moving whoever isn't us.
		var pa := seen_at(a)
		var pb := seen_at(b)
		var middle := (pa + pb) * 0.5
		var want := dir * _nose_gap(tie)
		var near := smoothstep(0.1, TOUCH * 0.9, t) * on
		if b.local:
			# We don't see our own cheek: whoever kisses it comes from that side.
			want = want.rotated(Vector3.UP, -0.42)
			a._critter.rotation.y = -0.42 * near
		_place(b, Vector3((pa if a.local else middle - want * 0.5).x + want.x, b.global_position.y, (pa if a.local else middle - want * 0.5).z + want.z), near)
		_place(a, Vector3((pb if b.local else middle + want * 0.5).x - want.x, a.global_position.y, (pb if b.local else middle + want * 0.5).z - want.z), near)
	var ca := body_of(a)
	var cb := body_of(b)
	var side := 1.0
	if seated:
		side = signf((a.global_position - b.global_position).rotated(Vector3.UP, -b.rotation.y).x) if not b.local else signf((a.global_position - b.global_position).rotated(Vector3.UP, -b._facing).x)
	if not a.local:
		ClosePose.lean(ca, Vector3(KISS_LEAN * close, 0, 0.0) if not seated else Vector3(0.05 * close, 0, side * 0.10 * close))
	var nod_a := kiss_nod(ca)
	ClosePose.nod(ca, Vector3(nod_a.x, 0.0 if not seated else side * 1.15, nod_a.z), close * on)
	ClosePose.shut_eyes(ca, smoothstep(0.5, 0.9, close))
	# The one who gets it turns a cheek, and beams.
	var after := smoothstep(TOUCH, TOUCH + 0.3, t) * (1.0 - smoothstep(2.2, 2.7, t))
	ClosePose.nod(cb, Vector3(0.05, side * lerpf(0.85, 0.0, float(seated)), -0.08 * side), close * on)
	ClosePose.shut_eyes(cb, maxf(smoothstep(0.7, 1.0, close), after * 0.9))
	for i in 2:
		# Paws together under the chin.
		var at := cb._body.global_transform * Vector3(0.05 * (-1.0 if i == 0 else 1.0), 0.50, -cb.fig.girth(0.50).y - 0.07)
		ClosePose.arm_to(cb, i, at, close * on)
	ClosePose.ears_apart(ca, cb, close * on)
	if not tie.played and t > TOUCH:
		tie.played = true
		if DisplayServer.get_name() != "headless":
			var at := (ca.head.global_transform * (ClosePose.size_of(ca).nose as Vector3))
			Sfx.play_at("kiss", at, -5.0, 1.0, 16.0)
			together.gestures.burst(at + Vector3.UP * 0.22, true)
			if together.world.me != null and tie.has(together.world.me.id):
				Save.tally_up("kissed")


func _draw_dance(tie: Tie, a: Player, b: Player, on: float) -> void:
	var ship := a.boat()
	var turn := _round(tie) + (ship.rotation.y if ship != null else 0.0)
	var sway := sin(Clock.now * TAU / BEAT)
	var dir := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var side := Vector3.RIGHT.rotated(Vector3.UP, turn)
	var gap_ := dance_gap(tie)
	if not tie.gone:
		# Where the dance is, everybody knows; with us in it, the other one is where we are not.
		var middle_ := ship.global_transform * tie.spot if ship != null else tie.spot
		if a.local:
			middle_ = seen_at(a) + dir * gap_ * 0.5
		elif b.local:
			middle_ = seen_at(b) - dir * gap_ * 0.5
		else:
			middle_ += side * 0.07 * sway
		for i in 2:
			var p: Player = [a, b][i]
			var at := middle_ + dir * gap_ * (-0.5 if i == 0 else 0.5)
			_place(p, Vector3(at.x, p.global_position.y, at.z), on)
	var spin := clampf((Clock.now - tie.twirl) / TWIRL, 0.0, 1.0)
	var twirling := sin(spin * PI) if spin < 1.0 else 0.0
	var ca := body_of(a)
	var cb := body_of(b)
	for i in 2:
		var p: Player = [a, b][i]
		var c: Critter = [ca, cb][i]
		if not p.local:
			var way := turn if i == 0 else turn + PI
			if i == 1 and spin < 1.0:
				way += TAU * smoothstep(0.0, 1.0, spin)
			c.rotation.y = angle_difference(p.rotation.y, way) * on
			ClosePose.lean(c, Vector3(0, 0, 0.055 * sway * (1.0 if i == 0 else -1.0) * on))
			c.position.y = 0.025 * absf(sway) * on
		ClosePose.nod(c, Vector3(0.0, 0.0, 0.10 * sin(Clock.now * TAU / BEAT + 0.6) * (1.0 if i == 0 else -1.0)), on)
		ClosePose.shut_eyes(c, (0.85 if posmod(floori(Clock.now / 5.0) + i, 3) == 0 else 0.0) * on)
	ClosePose.ears_apart(ca, cb, on)
	# One pair of paws held out to the side, the other low between them.
	var middle := (ca.global_position + cb.global_position) * 0.5
	var out := middle - side * lerpf(0.52, 0.10, twirling) + Vector3.UP * lerpf(0.80, 1.62, twirling) + side * 0.03 * sway
	ClosePose.arm_to(ca, 0, out, on)
	ClosePose.arm_to(cb, 1, out, on)
	var calm := on * (1.0 - twirling)
	var low := middle + side * 0.36 + Vector3.UP * 0.52 - side * 0.03 * sway
	ClosePose.arm_to(ca, 1, low, calm)
	ClosePose.arm_to(cb, 0, low, calm)
	tie.set_meta("hold", out)


## A soft tune for the two of them, unless a music box plays close by.
func _music() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var me := together.world.me
	var cam := get_viewport().get_camera_3d()
	var dance: Tie = null
	for tie in ties:
		if tie.kind == DANCE and cam != null and together.world.players.has(tie.a) and together.world.players[tie.a].global_position.distance_to(cam.global_position) < 16.0:
			dance = tie
			if me != null and tie.has(me.id):
				break
	var quiet := dance == null or music_near(together.world.players[dance.a].global_position)
	if quiet:
		if _tune != null:
			_tune.volume_db = move_toward(_tune.volume_db, -60.0, get_process_delta_time() * 40.0)
			if _tune.volume_db <= -59.0:
				_tune.queue_free()
				_tune = null
		return
	if _tune == null:
		_tune = AudioStreamPlayer3D.new()
		_tune.stream = load("res://assets/sounds/slow_dance.wav")
		var wave := _tune.stream as AudioStreamWAV
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = int(wave.get_length() * wave.mix_rate)
		_tune.bus = "Music"
		_tune.max_distance = 20.0
		_tune.unit_size = 4.0
		_tune.volume_db = -30.0
		add_child(_tune)
		_tune.play()
	_tune.volume_db = move_toward(_tune.volume_db, -9.0, get_process_delta_time() * 14.0)
	_tune.global_position = together.world.players[dance.a].global_position + Vector3.UP


func music_near(at: Vector3) -> bool:
	for p: Base.Piece in together.world.base.power._sounds.values():
		if p.kind == "music_box" and p.pos.distance_to(at) < 12.0 and p.data.get("power_on", false):
			return true
	return together.gifts.record_at(at, 12.0) or together.world.play.band.slow_near(at, 12.0)       # somebody plays the slow song


# ------------------------------------------------------------------ asking with the body

## For Gestures.pose: how somebody stands who asks. See Gestures.shape for the numbers.
static func ask_shape(what: int, t: float) -> Array:
	var out := Gestures.REST.duplicate()
	var hope := sin(t * 3.2)
	match what:
		WALK:
			out[0] = Vector3(0.95 + 0.05 * hope, 0.16, 0.80)
			out[4] = 0.10
		KISS:
			out[0] = Vector3(1.05, 0.62, 0.35)
			out[1] = Vector3(0.45, 0.45, 0.15)
			out[2] = -0.10 - 0.02 * hope
			out[4] = 0.16
		DANCE:
			# A little bow with one paw out and one behind.
			out[0] = Vector3(1.05, -0.28, 0.75)
			out[1] = Vector3(-1.1, -0.2, 0.0)
			out[2] = -0.22 * smoothstep(0.0, 0.5, t) * (1.0 - 0.55 * smoothstep(1.2, 1.9, t))
			out[4] = 0.06
		LEAN:
			out[4] = 0.10
		KEEP, AGAIN:
			out[0] = Vector3(1.0, 0.45, 0.55)
			out[1] = Vector3(0.30, 0.42, 0.25)
			out[2] = -0.05
			out[4] = 0.12
	return out


## Our own paws as we see them.
func paws(view: Paws, who: Player, want: Array[Vector3], sure: Array) -> void:
	var tie := tie_of(who.id)
	if tie == null:
		var mine := asking(who.id)
		var bob := 0.012 * sin(Clock.now * 3.0)
		match mine:
			WALK, DANCE: want[0] = Vector3(-0.10, -0.22 + bob, -0.70)
			KISS: want[0] = Vector3(-0.13, -0.27 + bob, -0.62); want[1] = Vector3(0.13, -0.27 + bob, -0.62)
			KEEP, AGAIN: want[0] = Vector3(-0.13, -0.22 + bob, -0.62); want[1] = Vector3(0.13, -0.22 + bob, -0.62)
		return
	match tie.kind:
		WALK:
			var i: int = tie.paws[0 if tie.a == who.id else 1]
			want[i] = view_paw(view, tie, i)
			sure[i] = tie.on > 0.98
		KISS:
			if tie.b == who.id:
				want[0] = Vector3(-0.15, -0.37, -0.56)
				want[1] = Vector3(0.15, -0.37, -0.56)
		DANCE:
			if tie.has_meta("hold"):
				var i := 0 if tie.a == who.id else 1
				var at := view.to_local(tie.get_meta("hold"))
				want[i] = Vector3(clampf(at.x, -0.44, 0.44), clampf(at.y, -0.34, 0.20), -0.62)
				want[1 - i] = Vector3(0.20 if i == 0 else -0.20, -0.30, -0.78)
		LEAN:
			together.snug.paws(want)


## Where our held paw is in our view: down in the corner on their side, and out to
## the real place when we look at the two paws.
func view_paw(view: Paws, tie: Tie, i: int) -> Vector3:
	var s := -1.0 if i == 0 else 1.0
	var step := sin(Clock.now * 5.2) * 0.018 * clampf(tie.pace.length() / 3.0, 0.0, 1.0)
	var corner := Vector3(0.36 * s, -0.315 + absf(step), -0.60 - step)
	if not tie.has_meta("hold"):
		return corner
	var at := view.to_local(tie.get_meta("hold"))
	var seen := clampf(-at.z / maxf(at.length(), 0.01), 0.0, 1.0)
	return corner.lerp((at as Vector3).limit_length(0.95), smoothstep(0.62, 0.86, seen))


## Their paw in ours, in our own view. Their real arm is beside us, out of sight, until we look.
func _friend_paw(tie: Tie, who: Player, i: int, on: float, _delta: float) -> void:
	var me := together.world.me
	var arm: MeshInstance3D = _extra.get(who.id) if is_instance_valid(_extra.get(who.id)) else null
	var mine: int = tie.paws[0 if tie.a == me.id else 1]
	if on < 0.05 or tie.gone and tie.on < 0.3:
		if arm != null:
			arm.queue_free()
			_extra.erase(who.id)
		return
	var look := who._critter.look
	if arm == null or arm.get_meta("look", 0) != hash([look, i]):
		if arm != null:
			arm.queue_free()
		arm = MeshInstance3D.new()
		arm.mesh = Critter.arms_of(look, Paws.LONG)[i]
		arm.material_override = Critter.felt()
		arm.layers = RodModel.HELD_LAYER
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.set_meta("look", hash([look, i]))
		me._grip.add_child(arm)
		_extra[who.id] = arm
	var s := -1.0 if mine == 0 else 1.0
	var paw: Vector3 = me._paws._at[mine] + Vector3(0.030 * s, 0.028, -0.012)
	var from := Vector3(1.02 * s, -0.62, -0.42)
	var way := (paw - from).normalized()
	arm.basis = Basis.looking_at(way, Vector3.UP).scaled(Vector3.ONE * Paws.SMALL)
	arm.position = paw - way * Paws.LONG * 1.06 * Paws.SMALL
	# When the real one comes into view this one steps aside.
	var at := me._paws.to_local(tie.get_meta("hold")) if tie.has_meta("hold") else Vector3.BACK
	arm.visible = -at.z / maxf(at.length(), 0.01) < 0.80


## Both paws are somebody else's, or the one a tool was in.
func full(p: Player) -> bool:
	if p.local:
		# The rod comes down while somebody asks us something.
		for peer: int in asks:
			if asked_us(peer) != NONE and together.world.players.has(peer) and together.world.players[peer].global_position.distance_to(p.global_position) < 3.2:
				return true
	var tie := tie_of(p.id)
	return tie != null and tie.kind in [DANCE, KISS] or asking(p.id) in [KISS, DANCE, KEEP, AGAIN]
