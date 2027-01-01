class_name SubDrive
extends RefCounted
## How a small submarine plays: a burst when you press Shift, hops over the waves, and
## what sparks and the maple twirl add to the push. The pilot's computer moves the ship,
## the host checks it against `slack` and `climb_limit`.

const LEAP := 1.9                    # highest a hop may go over the waves
const GRAVITY := 9.0
const HOP := 3.6                     # from the surface, on Space
const BURST := 0.6                   # seconds a burst lasts
const REST := 2.2                    # and how long until the next one, by pedal
const REST_SPARKS := 0.9
const TWIRL := 1.7                   # what the maple twirl adds
const RUSH_SPARKS := 1.6             # and Shift with sparks aboard, on top of pedalling hard


## Metres a second on top of pedalling.
static func push(ship: Ship, rush: bool) -> float:
	if not ship.dives():
		return 0.0
	return (TWIRL if ship.has_fit("whirl") else 0.0) + (RUSH_SPARKS if rush and ship.sparks() > 0.0 and not ship.has_room() else 0.0)


## What the host allows over the top speed: a burst, and sparks that ran out a moment ago.
static func slack(ship: Ship) -> float:
	var ran_out := ship.has_fit("jar") and ship.sparks() <= 0.0
	return float(ship.spec.get("kick", 0.0)) + (RUSH_SPARKS if ran_out else 0.0)


static func climb_limit(ship: Ship) -> float:
	if ship is Balloon:
		return (ship as Balloon).climb_limit()
	if ship is Tractor:
		return (ship as Tractor).climb_limit()
	return 6.4 if ship.spec.get("leaps", false) else 4.0


## The burst: pressing Shift winds it out, holding only pedals faster.
static func kick(ship: Ship, delta: float, on: bool) -> float:
	var strength: float = ship.spec.get("kick", 0.0)
	if strength <= 0.0:
		return 0.0
	ship.kick_left -= delta
	var rest := REST_SPARKS if ship.sparks() > 1.0 else REST
	if not on:
		ship.kick_ready = true
	elif ship.kick_ready and ship.kick_left < -rest:
		ship.kick_ready = false
		ship.kick_left = BURST
		Sfx.play_at("hazel_burst", ship.global_position, -9.0, randf_range(0.95, 1.08), 24.0)
	return strength * smoothstep(0.0, 0.25, ship.kick_left) if ship.kick_left > 0.0 else 0.0


## Up through the surface and over it. True while the ship is in the air.
static func leap(ship: Ship, delta: float, rise: float, wanted: Vector3) -> bool:
	var at := ship.global_position
	var surface := ship.waterline(at) - Ship.FLOAT_SET
	var pressed := rise > 0.1 and ship.rise_was <= 0.1
	ship.rise_was = rise
	ship.leap_rest -= delta
	ship.from_below = 0.4 if at.y < surface - 0.5 else ship.from_below - delta
	if not ship.aloft:
		if rise < 0.1 or at.y < surface - 0.3 or ship.leap_rest > 0.0 or not is_nan(ship.yard.world.caves.air_line(at)):
			return false
		var going := Vector2(ship.motion.x, ship.motion.z).length()
		if ship.from_below > 0.0 and ship.motion.y > 2.2:
			ship.motion.y = clampf(ship.motion.y * 1.3 + going * 0.12, 3.4, 5.4)
		elif going > 2.4 and (pressed or going > 4.0):
			ship.motion.y = HOP
		else:
			return false
		ship.aloft = true
		ship.diving = false
	ship.motion.y -= GRAVITY * delta
	var flat := ship.motion.lerp(wanted, 1.0 - exp(-0.7 * delta))
	ship.motion.x = flat.x
	ship.motion.z = flat.z
	var to := ship.limits(at + ship.motion * delta, true)
	var arrived := ship.sweep(at, to - at)
	if arrived.distance_squared_to(to) > 0.0004:
		ship.motion.x *= 0.4
		ship.motion.z *= 0.4
		ship.motion.y = minf(ship.motion.y, 0.0)
		arrived = ship.sweep(arrived, Vector3(0, to.y - arrived.y, 0))
		if absf(arrived.y - at.y) < 0.0005:
			ship.aloft = false            # sitting on something
	ship.global_position = arrived
	if ship.motion.y < 0.0 and arrived.y < ship.waterline(arrived) - Ship.FLOAT_SET - 0.04:
		ship.aloft = false
		ship.leap_rest = 0.45
		ship.motion.y *= 0.45
	return true


## Everybody sees and hears it come down, whoever steers.
static func landing(ship: Ship, water: float) -> void:
	if not ship.spec.get("leaps", false):
		return
	var high := ship.global_position.y - water
	if ship.crew[0] != Net.my_id():
		ship.aloft = high > 0.3 and ship.berth == Ship.Berth.FREE
	if high > 0.3 and ship.berth == Ship.Berth.FREE:
		ship.flew = true
	elif ship.flew and high < 0.05:
		ship.flew = false
		ship.outfit.splash()
		Sfx.play_at("splash", ship.global_position, -11.0, randf_range(1.15, 1.35), 30.0)
