class_name SeaFloat
extends RefCounted
## Something with weight that lies on the waves. It's asked at four places how high the water
## stands, leans with the slope, comes a little late and swings past, and drops back onto the
## water after a crest. Only what's drawn: where a boat is stays where it was. `stiff` is how
## quick it is (a nutshell 5, a houseboat 1.6), `calm` how soon it stops swinging.

const LOOKS := [0.45, 1.0, 1.35]     # the row "Waves" in Settings: how far things lean

var lean := Vector2.ZERO             # nose up, and right side up, in radians
var lift := 0.0                      # how much higher or lower than the water it is just now
var _spin := Vector2.ZERO
var _rise := 0.0
var _water := NAN
var _slapped := 0.0


## How much of it somebody wants to see.
static func much() -> float:
	return LOOKS[clampi(int(Settings.now.waves), 0, 2)]


## `long` and `wide` are half of what lies in the water. Says how hard it came down just now, 0 for not at all.
func step(at: Vector3, turn: Basis, long: float, wide: float, stiff: float, calm: float, delta: float) -> float:
	var ahead := Vector2(-turn.z.x, -turn.z.z).normalized() * long
	var right := Vector2(turn.x.x, turn.x.z).normalized() * wide
	var bow := Ocean.height(at.x + ahead.x, at.z + ahead.y)
	var stern := Ocean.height(at.x - ahead.x, at.z - ahead.y)
	var star := Ocean.height(at.x + right.x, at.z + right.y)
	var port := Ocean.height(at.x - right.x, at.z - right.y)
	var middle := Ocean.height(at.x, at.z)
	# A long hull lies across a short wave.
	var water := (bow + stern + star + port) * 0.25
	var want := Vector2(atan2(bow - stern, long * 2.0), atan2(star - port, wide * 2.0))
	delta = minf(delta, 0.05)
	if is_nan(_water) or absf(water - _water) > 1.5:
		_water = water                  # just come, or put somewhere else
		lean = want
		_rise = 0.0
		lift = water - middle
	var pull := stiff * stiff
	_spin += (pull * (want - lean) - 2.0 * calm * stiff * _spin) * delta
	lean += _spin * delta
	# Up it goes with the water, down it falls no faster than it weighs.
	var high := _water + lift
	var climbs := (water - _water) / maxf(delta, 0.001)
	_water = water
	var push := pull * 2.2 * (water - high) + 2.0 * calm * stiff * 1.5 * (climbs - _rise)
	_rise += maxf(push, -6.5) * delta
	high += _rise * delta
	var slap := 0.0
	_slapped = maxf(_slapped - delta, 0.0)
	if high < water - 0.02 and _rise < climbs - 0.7 and _slapped <= 0.0:
		slap = clampf((climbs - _rise) * 0.5, 0.0, 1.0)
		_slapped = 0.9
	high = clampf(high, water - 0.16 - long * 0.03, water + 0.22 + long * 0.03)
	lift = high - water
	return slap


## Where to draw it, seen from where it is: the height over the water at its middle.
func rise(at: Vector3) -> float:
	return _water + lift - Ocean.height(at.x, at.z)
