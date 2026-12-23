class_name CocoPool
extends RefCounted
## Fishing through the pool in the Coconut's floor: a cast from beside it always goes in, the
## line hangs from the ship and not from the sea, and the catch comes up the same way.

const ARM := 2.3                       # how near the pool we stand for it
const STILL := 0.55                    # with more way on, the line comes in
const LEAST := 1.6                     # the hook hangs clear of the hull, if there's water for it
const FALL := 0.62                     # seconds in the air


## Can whoever is in this seat, or stands there, fish through the pool now?
static func near(ship: Ship, who: Player) -> bool:
	if not ship.berth in [Ship.Berth.FREE, Ship.Berth.HELD] or ship.motion.length() > STILL:
		return false
	var at: Vector3 = who.deck.at if who.deck.up else ship.spec.seats[maxi(ship.rider(who.id), 0)]
	return not CocoWalk.on_top(at) and Vector2(at.x, at.z).distance_to(CocoHull.POOL) < ARM


## The ship whose pool a cast from here goes into, or null.
static func for_cast(who: Player) -> Ship:
	var ship := who.boat()
	return ship if ship != null and ship.has_room() and near(ship, who) else null


## The middle of its water, in the world.
static func middle(ship: Ship) -> Vector3:
	return ship.global_transform * Vector3(CocoHull.POOL.x, CocoHull.POOL_TOP, CocoHull.POOL.y)


## The middle of the pool this point is in or over, or null. For Base.pool_at.
static func at(p: Vector3) -> Variant:
	for ship in CocoHull.afloat:
		if ship.berth != Ship.Berth.BUILDING and ship.global_position.distance_squared_to(p) < 30.0:
			var q := ship.global_transform.affine_inverse() * p
			if q.y > -2.7 and q.y < CocoHull.FLOOR + 0.6 and Vector2(q.x, q.z).distance_to(CocoHull.POOL) < CocoHull.POOL_R:
				return middle(ship)
	return null


## How high the water stands in the hole under it, or INF anywhere else.
static func top(p: Vector3) -> float:
	var pool: Variant = at(p)
	return INF if pool == null else (pool as Vector3).y


## The way a float is thrown so that it lands in the middle, wherever we look.
static func throw(ship: Ship, from: Vector3, pull: float) -> Vector3:
	return (middle(ship) - from) / FALL + ship.motion + Vector3.UP * 0.5 * pull * FALL


## The ship moves a little, and the float with it.
static func carry(a: Angler) -> void:
	var now := middle(a.well)
	if a.pool != null:
		a.player.bobber += now - (a.pool as Vector3)
	a.pool = now


## A hooked fish goes round the hull, and up through the hole.
static func round_hull(ship: Ship, p: Vector3) -> Vector3:
	return p if CocoHull.in_well(ship.global_transform.affine_inverse() * p) else CocoHull.push(p)
