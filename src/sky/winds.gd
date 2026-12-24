class_name Winds
extends RefCounted
## The winds a balloon rides. Every height has its own: on the way up the way it blows turns
## once all the way round, so there's always a height that goes where you want to go. Each day
## starts somewhere else. It all follows from the clock, so everybody has the same winds.

const LOW := 10.0                  # the turning begins here
const TOP := 70.0                  # and is all the way round here
const PACE := Vector2(3.8, 6.6)    # metres a second, down there and up here
const STEP := 10.0                 # the compass and the dial name every tenth metre


## Which way it blows at the bottom of the round. 0 is north, a quarter turn more is east.
static func start(now := Clock.now) -> float:
	var day := floori(now / Clock.DAY)
	var part := fposmod(now / Clock.DAY, 1.0)
	return lerp_angle(Weather._roll(day - 1, 77) * TAU, Weather._roll(day, 77) * TAU, smoothstep(0.0, 0.03, part))


static func way(high: float, now := Clock.now) -> float:
	return wrapf(start(now) + TAU * clampf((high - LOW) / (TOP - LOW), 0.0, 1.0), -PI, PI)


static func pace(high: float) -> float:
	return lerpf(PACE.x, PACE.y, clampf((high - LOW) / (TOP - LOW), 0.0, 1.0))


## x and z, in metres a second.
static func at(high: float, now := Clock.now) -> Vector2:
	return Vector2.UP.rotated(way(high, now)) * pace(high)


## The height where it blows that way, somewhere from LOW to TOP.
static func height_for(there: float, now := Clock.now) -> float:
	return LOW + fposmod(there - start(now), TAU) / TAU * (TOP - LOW)


## Which way something lies from here, the same way round.
static func toward(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, from.z - to.z)
