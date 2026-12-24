class_name LittleAboard
extends RefCounted
## A small one on the boards of a ship: it stays with its friend, and its place is kept in the
## ship's own space, so it neither slides nor lags behind when the ship turns or rides a wave.

const PACE := 2.3
const ROOM := 0.26                         # from the rail


## The ship it stands on, or null.
static func ship_of(one: LittleOne) -> Ship:
	if one.deck <= 0:
		return null
	return one.little.world.crumpet if one.deck == Crumpet.ID else one.little.world.shipyard.ships.get(one.deck)


## Is there a floor on that ship where we'd walk about ourselves?
static func fits(ship: Ship) -> bool:
	return ship != null and ship is not LittleRide and ship.has_deck()


## Host: after its friend, who sits or walks about on that ship.
static func along(one: LittleOne, friend: Player, ship: Ship, delta: float) -> void:
	var them: Vector3 = friend.deck.at if friend.deck.up else ship.spec.seats[maxi(ship.rider(friend.id), 0)]
	var gap := 0.95 + 0.5 * one.little.place_in_line(one)
	var off := Vector3(one.deck_at.x - them.x, 0, one.deck_at.z - them.z)
	if one.deck != ship.id or off.length() > 5.0 or absf(one.deck_at.y - them.y) > 1.5:
		if one.deck != ship.id:
			one.little.plop(one.n, one.at)
		one.deck = ship.id
		one.crumbs.clear()
		var side := Vector3(gap * (1.0 if one.n % 2 else -1.0), 0, 0.35)
		one.deck_at = _hold(ship, them, them + side)
		off = one.deck_at - them
		one.doing = LittleOne.Do.SIT
	if off.length() > gap + (0.05 if one.doing == LittleOne.Do.WALK else 0.55):
		one.deck_at = _hold(ship, one.deck_at, one.deck_at - off.normalized() * minf(PACE * delta, off.length() - gap))
		one.deck_yaw = rotate_toward(one.deck_yaw, atan2(off.x, off.z), 8.0 * delta)
		one.doing = LittleOne.Do.WALK
	else:
		one.doing = LittleOne.Do.SLEEP if friend.asleep else LittleOne.Do.SIT
		if off.length() > 0.2:
			one.deck_yaw = rotate_toward(one.deck_yaw, atan2(off.x, off.z), 3.0 * delta)
	one.wet = false
	one.pitch = 0.0
	place(one, ship)


## From the ship's space into the world.
static func place(one: LittleOne, ship: Ship) -> void:
	one.at = ship.deck_pose(one.deck_at).origin
	one.yaw = wrapf(one.deck_yaw + ship.rotation.y, -PI, PI)


static func _hold(ship: Ship, from: Vector3, to: Vector3) -> Vector3:
	var at := to
	if ship is not Crumpet and not ship.has_room():
		var ends := ship.deck_ends()
		at.z = clampf(at.z, ends.x + 0.1, ends.y - 0.1)
		var side := maxf(ship.deck_half(at.z, 0.5) - ROOM, 0.05)
		at.x = clampf(at.x, -side, side)
	at.y = from.y
	at = ship.deck_move(Vector3(from.x, at.y, from.z), at)
	at.y = ship.deck_height(at)
	return at


## On screen: with the ship as it's drawn this very frame. False when it isn't on one.
static func see(one: LittleOne, delta: float) -> bool:
	var ship := ship_of(one)
	if ship == null:
		one.deck_seen = Vector3.INF
		return false
	if not one.deck_seen.is_finite() or one.deck_seen.distance_to(one.deck_at) > 3.0:
		one.deck_seen = one.deck_at
	var before := one.deck_seen
	one.deck_seen = one.deck_seen.lerp(one.deck_at, 1.0 - exp(-9.0 * delta))
	one.seen = ship.deck_pose(one.deck_seen, true).origin
	one.seen_yaw = lerp_angle(one.seen_yaw, ship.get_global_transform_interpolated().basis.get_euler().y + one.deck_yaw, 1.0 - exp(-10.0 * delta))
	one._pace = lerpf(one._pace, before.distance_to(one.deck_seen) / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	return true
