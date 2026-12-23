class_name CocoWalk
extends RefCounted
## Walking about in the Coconut: the round room, the soft rim of its pool, and the sand on
## top. DeckWalk keeps the place; this says where the floor is and what stops a step.

const ROOM := 0.30                     # how far our feet stay from the wall
const FLOOR := CocoHull.FLOOR
const DECK := CocoHull.DECK
const RAIL := 0.48                     # the rope round the sand: hop over it to jump in
const SPAN := Vector3(5.2, 4.6, 8.0)
## Things that belong to the ship and are walked round: the middle, how wide.
const POSTS := [
	[Vector2(0, -2.62), 0.44], [Vector2(-1.16, -2.02), 0.33], [Vector2(1.16, -2.02), 0.33],
	[CocoHull.LADDER, 0.26],
]
const AT_POOL := Vector3(0, FLOOR, 0.92)      # where we stand when we come in from the sea
const AT_LADDER := Vector3(0.58, FLOOR, 0.62)
const AT_HATCH := Vector3(0.42, DECK, 1.05)


static func on_top(at: Vector3) -> bool:
	return at.y > 1.2


static func height(at: Vector3) -> float:
	if on_top(at):
		return DECK
	var off := Vector2(at.x, at.z).distance_to(CocoHull.POOL)
	return FLOOR + CocoHull.RIM_UP if off < CocoHull.RIM and off > CocoHull.POOL_R - 0.12 else FLOOR


## Half as wide as the floor is there.
static func half(z: float, high: float) -> float:
	var size := CocoHull.SAND if high > 1.2 else CocoHull.floor_size()
	return size.x * sqrt(maxf(0.0, 1.0 - pow(z / size.y, 2.0)))


## Slides a step along the round wall, the rope and the ship's own things.
static func hold(at: Vector3, rail := true) -> Vector3:
	var top := on_top(at)
	var size := CocoHull.SAND - Vector2.ONE * 0.12 if top else CocoHull.floor_size(ROOM)
	var p := Vector2(at.x, at.z)
	for turn in 2:
		if rail:
			var k := (p / size).length()
			if k > 1.0:
				p /= k
		for post: Array in ([[CocoHull.PALM, 0.30]] if top else POSTS):
			var off: Vector2 = p - post[0]
			if off.length() < post[1]:
				p = post[0] + (off.normalized() if off.length() > 0.001 else Vector2.RIGHT) * post[1]
	return Vector3(p.x, at.y, p.y)


## One step. True when we went over the rope, and `d.fell` when it was into the pool.
static func step(d: DeckWalk, ship: Ship, before: Vector3) -> bool:
	var top := on_top(before)
	var over := top and d.at.y > DECK + RAIL - 0.14
	d.at = hold(d.at, not over)
	if over:
		var q := Vector2(d.at.x, d.at.z) / (CocoHull.SAND + Vector2.ONE * DeckWalk.OVER)
		if q.length() > 1.0:
			return true
	if not top:
		d.at.y = minf(d.at.y, FLOOR + 0.75)
		d.at = ship.cabin.walk(before, d.at)
		if Vector2(d.at.x, d.at.z).distance_to(CocoHull.POOL) < CocoHull.POOL_R - 0.10:
			var no := CocoHull.why_in(ship)
			if no.is_empty():
				d.fell = true
				return true
			d.why = no
			# Not now: we stay on the rim.
			var off := (Vector2(d.at.x, d.at.z) - CocoHull.POOL).normalized() * (CocoHull.POOL_R - 0.08)
			d.at = Vector3(CocoHull.POOL.x + off.x, d.at.y, CocoHull.POOL.y + off.y)
	return false


## How much room there is for what we hold before it would go into the wall, 1 for enough.
static func elbow(ship: Ship, from: Vector3, reach: Vector3) -> float:
	var space := ship.drawn().affine_inverse()
	var a := space * from
	var b := space * (from + reach)
	if on_top(a - Vector3.UP * Player.EYE) or CocoHull.out_in(b, 0.05) < 1.0:
		return 1.0
	var room := 1.0
	for i in 6:
		room -= 0.14
		if CocoHull.out_in(a.lerp(b, room), 0.05) < 1.0:
			break
	return maxf(room, 0.3)


# ------------------------------------------------------------------ in the flags everybody sends

## 0 to 16 is inside, 17 to 31 on top. The floor, the sand and somebody sitting in it each
## lie right on a step, so nobody floats or sinks in for others.
static func code(y: float) -> int:
	if y > 1.2:
		return clampi(roundi((y - DECK) / 0.07) + 22, 17, 31)
	return clampi(roundi((y - FLOOR) / 0.05) + 4, 0, 16)


static func y_of(bits: int) -> float:
	return DECK + (bits - 22) * 0.07 if bits > 16 else FLOOR + (bits - 4) * 0.05


## What somebody else says about their place, held to where a place can be.
static func honest(at: Vector3) -> Vector3:
	var size := CocoHull.SAND if on_top(at) else CocoHull.floor_size(0.1)
	var k := (Vector2(at.x, at.z) / size).length()
	return Vector3(at.x / k, at.y, at.z / k) if k > 1.0 else at


## On the host: whoever is aboard is where the ship is, whatever their message says.
static func tie_down(who: Player) -> void:
	var ship := who.world.shipyard.aboard(who.id)
	if ship == null or not ship.has_room():
		return
	who.deck.fit(ship)
	if who.deck.up:
		who.net_position = ship.deck_pose(who.deck.at).origin
	else:
		who.net_position = ship.seat_pose(ship.rider(who.id)).origin
