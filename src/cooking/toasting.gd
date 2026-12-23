class_name Toasting
extends Node
## Marshmallows on a stick over any lit fire. The host checks the fire, the payment and the pace.

const REACH := 2.5          # from your feet to over the flames, along the ground
const HIGH := 1.6           # and up or down
const PAW := Vector3(0.24, -0.34, -0.36)   # where our own paw holds the stick, from the eyes
const SLACK := 0.9          # seconds of network delay the host lets pass
const RATE := 1.5           # a finished toast at most this often
const CODE := 64            # held codes from here up: a stick out over a fire, in quarter seconds
const LONGEST := 191
const OUT_TIME := 0.3       # seconds to reach out or pull back
const LOOK_AROUND := 60.0   # fires further than this from us aren't drawn to
const FIRESIDE_EVERY := 30.0  # islanders and neighbours toast one every this many seconds
const FIRESIDE_EAT := 12.0    # after this long over the fire it gets eaten

var world: World
var seconds := -1.0         # our own marshmallow over the flames, -1 while it's in the paw
var by_fire := false        # we hold a marshmallow close enough to a fire
var _spot := Vector3.INF    # the fire we hold it over
var _raw := ""              # what we hold over it
var _ready_for_fire := false
var _serial := 0
var _pending := {}          # receipt -> what we paid, until the host answers
var _fires: Array[Vector3] = []
var _fires_left := 0.0
var _seen := {}             # peer -> [seconds, Clock.now] from their held code
var _reach := {}            # peer -> 0 in the paw, 1 over the fire
var _shade := {}            # peer -> the colour to keep while it comes back
var _sticks := {}           # peer -> ToastStick
var _started := {}          # host: peer -> Clock.now their stick went out
var _finished := {}         # host: peer -> Clock.now of their last toast
var _asked := {}            # host: peer -> Clock.now of their last start

signal toasted(item: String)


func _ready() -> void:
	Net.ended.connect(_on_ended)
	Net.roster_changed.connect(_forget_gone)


# ------------------------------------------------------------------ fires

## Points just over each lit fire: built campfires and fireplaces, the islanders' fires, the autumn festival fire.
func fires() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Base.Piece in world.base.pieces.values():
		var spot := spot_of(p)
		if spot.is_finite():
			out.append(spot)
	for site: IsleSite in world.isles.sites.values():
		out.append(isle_spot(site))
	if world.festivals.showing == Seasons.AUTUMN:
		var at := Festivals.FIRE_AT
		out.append(Vector3(at.x, world.terrain.height(at.x, at.y) + 0.74, at.y))
	return out


static func spot_of(p: Base.Piece) -> Vector3:
	if p == null:
		return Vector3.INF
	match p.kind:
		"campfire":
			return p.pos + Vector3.UP * 0.7
		"fireplace":
			if p.data.get("on", false) and not p.data.get("neighbour_dark", false):
				return p.pos + Vector3(0, 0.56, 0.3).rotated(Vector3.UP, p.yaw)
	return Vector3.INF


static func isle_spot(site: IsleSite) -> Vector3:
	var fire := site.fire + Vector3(0.85, 0, 0.15)
	return Vector3(fire.x, site.world.terrain.height(fire.x, fire.z) + 0.82, fire.z)


## The nearest of `list` someone standing at `feet` can hold a stick over, or INF.
static func fire_near(feet: Vector3, list: Array[Vector3]) -> Vector3:
	var best := Vector3.INF
	var most := REACH * REACH
	for spot: Vector3 in list:
		var flat := Vector2(spot.x - feet.x, spot.z - feet.z).length_squared()
		if flat < most and absf(spot.y - feet.y - 0.55) < HIGH:
			best = spot
			most = flat
	return best


## Just over the near edge of the flames, as seen from `from`.
static func over(spot: Vector3, from: Vector3) -> Vector3:
	var side := Vector3(from.x - spot.x, 0, from.z - spot.z)
	return spot + side.normalized() * 0.18 if side.length_squared() > 0.0001 else spot


func _where(p: Player) -> Vector3:
	return p.global_position if p.local else p.net_position


# ------------------------------------------------------------------ our own hands

## Can this go over a fire? Marshmallows, and noodle kelp from the sea floor.
static func raw(item: String) -> bool:
	return item == Smores.RAW or SeaFood.OVER_FIRE.has(item)


## Hands asks first each frame. True while the stick is out, so nothing else takes the click.
func hands(h: Hands, delta: float) -> bool:
	var p := h.player
	var mounted := p.companion != null and p.companion.mounted
	var holding := p.held == "item" and raw(p.held_item) and (seconds < 0.0 or p.held_item == _raw) and Save.count(p.held_item) > 0 and not p.swimming and not p.asleep and p.riding == null and not mounted
	if holding and not _ready_for_fire:
		_fires_left = 0.0          # just taken in the paw: look for a fire now, not in half a second
		_process(0.0)
	_ready_for_fire = holding
	var spot := fire_near(p.global_position, _fires) if holding else Vector3.INF
	by_fire = spot.is_finite()
	if seconds < 0.0:
		if not spot.is_finite():
			return false
		h.keys = "LMB  Hold over the fire"
		if Controls.tapped("reel"):
			seconds = 0.0
			_raw = p.held_item
			_spot = spot
			_went_out.rpc_id(1)
			return true
		return false
	if not holding or not spot.is_finite() or not _keep_out():
		_pull_back()
		return false
	_spot = spot
	seconds += delta
	h.keys = "LMB  Let go to take it back" if not Settings.now.reel_tap else "LMB  Take it back"
	h.prompt = Smores.word(seconds) if _raw == Smores.RAW else ("Warming up" if seconds < Smores.GOLDEN else "Ready")
	return true


## With tap to reel, a second click brings it back instead of letting go.
func _keep_out() -> bool:
	if Settings.now.reel_tap:
		return not Controls.tapped("reel")
	return Controls.held("reel")


func _pull_back() -> void:
	var held := seconds
	seconds = -1.0
	_shade[Net.my_id()] = held
	var got := Smores.outcome(held)
	if got.is_empty():
		return          # still white, it just goes back in the paw
	var squish := _raw == Smores.RAW and Smores.golden(held) and Save.count("chocolate") > 0 and Save.count("honey_biscuit") > 0
	var paid := {_raw: 1}
	if squish:
		paid.merge(Smores.SQUISH)
	if not Save.take(paid):
		return
	_serial += 1
	_pending[_serial] = paid
	_ask.rpc_id(1, held, squish, paid, _serial)


## For the held code everyone sees: a stick out, and how long it has been out.
func code() -> int:
	return CODE + clampi(int(seconds * 4.0), 0, LONGEST)


## Someone's held code arrived. Returns the code for what's in their paw.
func seen(p: Player, held_code: int) -> int:
	if held_code < CODE:
		_seen.erase(p.id)
		return held_code
	if raw(p.held_item):
		_seen[p.id] = [(held_code - CODE) / 4.0, Clock.now]
	return 62


func _seconds_of(p: Player) -> float:
	if p.local:
		return seconds
	var heard: Array = _seen.get(p.id, [])
	if heard.is_empty():
		return -1.0
	return float(heard[0]) + clampf(Clock.now - float(heard[1]), 0.0, 0.4)


# ------------------------------------------------------------------ what everyone sees

## Each frame for every player. True while their stick is out, so the paw shows only the stick.
func draw(p: Player, critter: Critter, delta: float) -> bool:
	if Net.dedicated:
		return false
	var now := _seconds_of(p)
	var reach := move_toward(float(_reach.get(p.id, 0.0)), 1.0 if now >= 0.0 else 0.0, delta / OUT_TIME)
	_reach[p.id] = reach
	var stick: ToastStick = _sticks.get(p.id)
	if not p.local and critter != null:
		critter.working = 0.62 * smoothstep(0.0, 1.0, reach)
	if reach <= 0.0:
		if stick != null and stick.visible:
			stick.hide()
		return false
	if now >= 0.0:
		_shade[p.id] = now
	if stick == null:
		stick = ToastStick.new()
		add_child(stick)
		_sticks[p.id] = stick
	var from := p.camera.global_transform * PAW if p.local else critter.hand.global_position
	var spot := _spot if p.local and _spot.is_finite() else fire_near(_where(p), _fires)
	var to := over(spot, from) if spot.is_finite() else from + p.look_basis() * Vector3(0, -0.25, -0.9)
	stick.visible = not (p.local and Controls.clean)
	stick.hang(_raw if p.local else p.held_item)
	stick.aim(from, from.lerp(to, smoothstep(0.0, 1.0, reach)), float(_shade.get(p.id, 0.0)), 1.0, now >= 0.0, delta)
	return true


func _process(delta: float) -> void:
	_fires_left -= delta
	var me := world.me
	if me == null or _fires_left > 0.0:
		return
	_fires_left = 0.5
	_forget_gone()
	var wanted := seconds >= 0.0 or not _seen.is_empty() or raw(me.held_item)
	if not wanted:
		if not _fires.is_empty():
			_fires.clear()
		return
	_fires.clear()
	var at := me.global_position
	for spot: Vector3 in fires():
		if spot.distance_squared_to(at) < LOOK_AROUND * LOOK_AROUND:
			_fires.append(spot)


func _forget_gone() -> void:
	for peer: int in _sticks.keys():
		if not world.players.has(peer):
			_sticks[peer].queue_free()
			_sticks.erase(peer)
			_seen.erase(peer)
			_reach.erase(peer)
			_started.erase(peer)
			_finished.erase(peer)
			_asked.erase(peer)


func _on_ended(_why: String) -> void:
	for receipt: int in _pending:
		Save.give(_pending[receipt])
	_pending.clear()
	seconds = -1.0
	for stick: ToastStick in _sticks.values():
		stick.queue_free()
	for list: Dictionary in [_sticks, _seen, _reach, _shade, _started, _finished, _asked]:
		list.clear()
	_fires.clear()


# ------------------------------------------------------------------ on the host

@rpc("any_peer", "reliable", "call_local")
func _went_out() -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	if who == null or Clock.now - float(_asked.get(peer, -INF)) < 0.25:
		return
	_asked[peer] = Clock.now
	if not who.asleep and not who.frozen and fire_near(_where(who), fires()).is_finite():
		_started[peer] = Clock.now
	else:
		_started.erase(peer)


@rpc("any_peer", "reliable", "call_local")
func _ask(held: float, squish: bool, paid: Dictionary, receipt: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var why := check(peer, held, squish, paid)
	var gives := {}
	if why.is_empty():
		var kelp: String = SeaFood.OVER_FIRE.get(paid.keys()[0], "")
		gives[kelp if kelp else (Smores.SMORE if squish else Smores.outcome(held))] = 1
	_answer.rpc_id(peer, receipt, why, gives)


## "" when this toast is fine: a real lit fire in reach, the right payment, not faster than the fire allows.
func check(peer: int, held: float, squish: bool, paid: Dictionary) -> String:
	var who: Player = world.players.get(peer)
	var began: float = _started.get(peer, -1.0)
	_started.erase(peer)
	if who == null or who.asleep or who.frozen:
		return "Not now"
	if not is_finite(held) or held < Smores.GOLDEN or held > 600.0:
		return "It needs longer over the fire"
	if began < 0.0 or held > Clock.now - began + SLACK:
		return "It needs longer over the fire"
	if Clock.now - float(_finished.get(peer, -INF)) < RATE:
		return "One at a time"
	if not fire_near(_where(who), fires()).is_finite():
		return "Come closer to the fire"
	var cost := {Smores.RAW: 1}
	if paid.size() == 1 and SeaFood.OVER_FIRE.has(paid.keys()[0]) and not squish:
		cost = {paid.keys()[0]: 1}
	if squish:
		if not Smores.golden(held):
			return "Only a golden one squishes"
		cost.merge(Smores.SQUISH)
	if not Power.paid_for(cost, paid, {}):
		return "Hold something for the fire"
	_finished[peer] = Clock.now
	return ""


@rpc("authority", "reliable", "call_local")
func _answer(receipt: int, why: String, gives: Dictionary) -> void:
	if not _pending.has(receipt):
		return
	var paid: Dictionary = _pending[receipt]
	_pending.erase(receipt)
	if not why.is_empty():
		Save.give(paid)
		world.base.said.emit(why)
		return
	if gives.size() != 1 or not Smores.ITEMS.has(gives.keys()[0]) and gives.keys()[0] not in SeaFood.OVER_FIRE.values():
		Save.give(paid)
		return
	var item: String = gives.keys()[0]
	Save.give({item: 1})
	if world.me != null:
		world.me.hold_item(item)
	Sfx.play("pickup", -8.0, 1.2)
	toasted.emit(item)


## Islanders and neighbours toast now and then by their fire, all from the shared world time.
static func fireside(stick: ToastStick, critter: Critter, spot: Vector3, at: float, pace: float, delta: float) -> void:
	var t := fposmod(at, FIRESIDE_EVERY)
	var hand := critter.hand.global_position
	if t > FIRESIDE_EAT + 2.4 or not spot.is_finite() or hand.distance_squared_to(spot) > 2.6 * 2.6:
		stick.hide()
		critter.talking = 0.0
		return
	var forward := -critter.global_basis.z
	var reach := smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(FIRESIDE_EAT - 0.6, FIRESIDE_EAT, t))
	var toasted := minf(t, FIRESIDE_EAT) * pace
	var mouth := critter.head.global_position + forward * 0.16 + Vector3.DOWN * 0.06
	var size := 1.0
	var to := hand.lerp(over(spot, hand), reach)
	if t > FIRESIDE_EAT:
		# Three bites, then it's gone.
		var bites := (t - FIRESIDE_EAT) / 2.4
		size = 1.0 - floorf(bites * 3.0) / 3.0
		to = hand.lerp(mouth, smoothstep(0.0, 0.25, bites))
		critter.talking = absf(sin(bites * PI * 6.0)) * 0.8
	critter.working = 0.62 * reach + (1.05 if t > FIRESIDE_EAT else 0.0)
	stick.aim(hand, to, toasted, size, reach > 0.9, delta)
