class_name CocoDrive
extends RefCounted
## What's different about steering something this big: it waits for everybody to come in
## before it dives, and sits down softly.

const WAITS := 4.0                     # seconds, for somebody whose line went dead
const DIP := 0.50                      # how far it sinks while it waits: enough for them to notice

static var _waited := 0.0


## Changes how hard whoever steers is pushing up or down.
static func gently(ship: Ship, delta: float, rise: float) -> float:
	var at := ship.global_position
	if rise < -0.1:
		var deep := ship.waterline(at) - at.y
		if deep < DIP + 0.4 and ship.anybody_on_top():
			_waited += delta
			if _waited < WAITS:
				return rise if deep < DIP else 0.0
		else:
			_waited = 0.0
		# Slower and slower over the ground, so it settles.
		var over := clearance(ship)
		if over < 2.2:
			rise *= clampf(over / 2.0, 0.16, 1.0)
	return rise


## On its feet it stands still: no speed left over from pushing at the ground.
static func rest(ship: Ship, step: Vector3, went: Vector3) -> void:
	if step.y < -0.0005 and went.y > step.y * 0.5:
		ship.motion.y *= 0.4
		ship.motion.x *= 0.92
		ship.motion.z *= 0.92


## Metres of water under its feet.
static func clearance(ship: Ship) -> float:
	var least := INF
	for foot: Vector3 in CocoModel.FEET:
		var at := ship.global_transform * Vector3(foot.x, CocoHull.FEET + 0.6, foot.z)
		least = minf(least, at.y - 0.6 - ship.yard.world.ground_at(at))
	return least
