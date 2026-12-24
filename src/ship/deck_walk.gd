class_name DeckWalk
extends RefCounted
## Standing up and walking about in an open boat. The place is kept in the boat's own
## space, so nobody slides when it turns or rides a wave. The boat says where its boards
## are; without one it's the Acorn.

const SPEED := 2.0
const RUN := 2.9
const HOP := 3.3
const FALL := 10.5
const ROOM := 0.17                # how far our feet stay from the boards
const OVER := 0.24                # this far past the edge we're gone
const SPAN := Vector3(3.0, 2.0, 5.0)  # what the flags can hold on the Acorn

var up := false
var at := Vector3.ZERO
var pace := Vector2.ZERO          # on the boards, in the boat's space
var landed := true
var resting := false              # sat on a chair or asleep in a bed on board
var span := SPAN
var fell := false                 # out through the Coconut's pool, not over a side
var why := ""                     # and why that isn't possible just now
var boat: Ship                    # the one we walk about in, where the flags need to know
var _rise := 0.0
var _seen := Vector3.ZERO         # other people, between two messages
var _heard := Vector3.ZERO        # the last flags, 0 to 1
var _flags := 0                   # and as they came


func stand(seat: Vector3, ship: Ship = null) -> void:
	up = true
	resting = false
	span = ship.deck_span() if ship != null else SPAN
	boat = ship
	fell = false
	at = Vector3(seat.x, ship.deck_height(seat) if ship != null else AcornModel.deck_height(seat), seat.z)
	_seen = at
	pace = Vector2.ZERO
	_rise = 0.0
	landed = true


func sit() -> void:
	up = false
	resting = false
	pace = Vector2.ZERO


## One step with `move` in the boat's space. True when we went over the side.
func step(move: Vector3, hop: bool, rush: bool, delta: float, ship: Ship = null) -> bool:
	if resting:
		pace = Vector2.ZERO
		return false
	var to := Vector2(move.x, move.z).limit_length(1.0) * (RUN if rush else SPEED)
	if ship is Crumpet:
		to *= CrumpetWalk.BRISK
	elif ship is GreatRide:
		to *= GreatRide.BRISK
	pace = pace.lerp(to, 1.0 - exp(-(12.0 if landed else 3.0) * delta))
	if hop and landed:
		_rise = HOP
		landed = false
	var before := at
	at.x += pace.x * delta
	at.z += pace.y * delta
	if not landed:
		_rise -= FALL * delta
		at.y += _rise * delta
	if ship is Crumpet:
		return CrumpetWalk.step(self, delta)
	if ship != null and ship.has_room():
		if CocoWalk.step(self, ship, before):
			return true
		_land(ship, delta)
		return false
	var ends := ship.deck_ends() if ship != null else AcornModel.DECK
	var long := ship.deck_long() if ship != null else AcornModel.LONG
	var high := at.y > (ship.edge_height(at.z) if ship != null else AcornModel.edge_height(at.z)) - 0.14
	if landed or not high:
		at.z = clampf(at.z, ends.x, ends.y)
		var side := maxf((ship.deck_half(at.z, at.y) if ship != null else AcornModel.deck_half(at.z, at.y)) - ROOM, 0.05)
		at.x = clampf(at.x, -side, side)
	elif absf(at.x) > (ship.deck_half(at.z, 0.5) if ship != null else AcornModel.deck_half(at.z, 0.5)) + OVER or absf(at.z) > long + OVER:
		return true
	if ship != null:
		at = ship.deck_move(before, at)
	var ground := ship.deck_height(at) if ship != null else AcornModel.deck_height(at)
	if landed:
		# Up onto a bench and down again without a jolt.
		at.y = move_toward(at.y, ground, (2.6 if ground > at.y else 3.4) * delta)
	elif _rise < 0.0 and at.y <= ground and absf(at.x) < (ship.deck_half(at.z, 0.5) if ship != null else AcornModel.deck_half(at.z, 0.5)):
		at.y = ground
		_rise = 0.0
		landed = true
	return false


## The same as below for a room with two floors: the one under our feet counts.
func _land(ship: Ship, delta: float) -> void:
	var ground := ship.deck_height(at)
	if landed:
		at.y = move_toward(at.y, ground, (2.6 if ground > at.y else 3.4) * delta)
	elif _rise < 0.0 and at.y <= ground:
		at.y = ground
		_rise = 0.0
		landed = true


## Packed into the flags everybody already sends, above the diving gear: bit 44, then 6, 7 and 5 bits.
func pack() -> int:
	if not up:
		return 0
	if boat is Crumpet:
		return CrumpetWalk.pack(self)
	if boat is GreatRide:
		return GreatRide.pack(self)
	var high := CocoWalk.code(at.y) if _roomy() else _bits(at.y / span.y, 31)
	return 1 << 44 | _bits(at.x / span.x + 0.5, 63) << 45 | _bits(at.z / span.z + 0.5, 127) << 51 | high << 58


func _roomy() -> bool:
	return is_instance_valid(boat) and boat.has_room()


static func _bits(part: float, most: int) -> int:
	return clampi(roundi(part * most), 0, most)


func read(flags: int) -> void:
	var was := up
	up = flags >> 44 & 1 == 1
	if not up:
		return
	_flags = flags
	_heard = Vector3((flags >> 45 & 63) / 63.0, (flags >> 58 & 31) / 31.0, (flags >> 51 & 127) / 127.0)
	at = _unpack()
	if not was:
		_seen = at


func _unpack() -> Vector3:
	if is_instance_valid(boat) and boat is Crumpet:
		return CrumpetWalk.unpack(_flags)
	if is_instance_valid(boat) and boat is GreatRide:
		return GreatRide.unpack(_flags)
	if _roomy():
		return CocoWalk.honest(Vector3((_heard.x - 0.5) * span.x, CocoWalk.y_of(roundi(_heard.y * 31.0)), (_heard.z - 0.5) * span.z))
	return Vector3((_heard.x - 0.5) * span.x, _heard.y * span.y, (_heard.z - 0.5) * span.z)


## Somebody else's boat: its size says what the flags meant.
func fit(ship: Ship) -> void:
	var wanted := ship.deck_span()
	if wanted != span or boat != ship:
		span = wanted
		boat = ship
		if up:
			at = _unpack()
			_seen = at


## Where somebody else is drawn, and how fast their feet go.
func follow(delta: float) -> Vector3:
	var before := _seen
	_seen = _seen.lerp(at, 1.0 - exp(-12.0 * delta))
	pace = Vector2(_seen.x - before.x, _seen.z - before.z) / maxf(delta, 0.001)
	return _seen
