class_name DeckWalk
extends RefCounted
## Standing up and walking about in an open boat. The place is kept in the boat's own
## space, so nobody slides when it turns or rides a wave.

const SPEED := 2.0
const RUN := 2.9
const HOP := 3.3
const FALL := 10.5
const ROOM := 0.17                # how far our feet stay from the boards
const OVER := 0.24                # this far past the edge we're gone

var up := false
var at := Vector3.ZERO
var pace := Vector2.ZERO          # on the boards, in the boat's space
var landed := true
var _rise := 0.0
var _seen := Vector3.ZERO         # other people, between two messages


func stand(seat: Vector3) -> void:
	up = true
	at = Vector3(seat.x, AcornModel.deck_height(seat), seat.z)
	_seen = at
	pace = Vector2.ZERO
	_rise = 0.0
	landed = true


func sit() -> void:
	up = false
	pace = Vector2.ZERO


## One step with `move` in the boat's space. True when we went over the side.
func step(move: Vector3, hop: bool, rush: bool, delta: float) -> bool:
	var to := Vector2(move.x, move.z).limit_length(1.0) * (RUN if rush else SPEED)
	pace = pace.lerp(to, 1.0 - exp(-(12.0 if landed else 3.0) * delta))
	if hop and landed:
		_rise = HOP
		landed = false
	at.x += pace.x * delta
	at.z += pace.y * delta
	if not landed:
		_rise -= FALL * delta
		at.y += _rise * delta
	var high := at.y > AcornModel.edge_height(at.z) - 0.14
	if landed or not high:
		at.z = clampf(at.z, AcornModel.DECK.x, AcornModel.DECK.y)
		var side := maxf(AcornModel.deck_half(at.z, at.y) - ROOM, 0.05)
		at.x = clampf(at.x, -side, side)
	elif absf(at.x) > AcornModel.deck_half(at.z, 0.5) + OVER or absf(at.z) > AcornModel.LONG + OVER:
		return true
	var ground := AcornModel.deck_height(at)
	if landed:
		# Up onto a bench and down again without a jolt.
		at.y = move_toward(at.y, ground, (2.6 if ground > at.y else 3.4) * delta)
	elif _rise < 0.0 and at.y <= ground and absf(at.x) < AcornModel.deck_half(at.z, 0.5):
		at.y = ground
		_rise = 0.0
		landed = true
	return false


## Packed into the flags everybody already sends, above the diving gear: bit 44, then 6, 7 and 5 bits.
func pack() -> int:
	if not up:
		return 0
	return 1 << 44 | _bits(at.x / 3.0 + 0.5, 63) << 45 | _bits(at.z / 5.0 + 0.5, 127) << 51 | _bits(at.y / 2.0, 31) << 58


static func _bits(part: float, most: int) -> int:
	return clampi(roundi(part * most), 0, most)


func read(flags: int) -> void:
	var was := up
	up = flags >> 44 & 1 == 1
	if not up:
		return
	at = Vector3(((flags >> 45 & 63) / 63.0 - 0.5) * 3.0, (flags >> 58 & 31) / 31.0 * 2.0, ((flags >> 51 & 127) / 127.0 - 0.5) * 5.0)
	if not was:
		_seen = at


## Where somebody else is drawn, and how fast their feet go.
func follow(delta: float) -> Vector3:
	var before := _seen
	_seen = _seen.lerp(at, 1.0 - exp(-12.0 * delta))
	pace = Vector2(_seen.x - before.x, _seen.z - before.z) / maxf(delta, 0.001)
	return _seen
