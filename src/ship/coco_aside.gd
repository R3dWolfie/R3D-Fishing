class_name CocoAside
extends RefCounted
## Others keep clear of the Coconut. Ships slide off its husk, and rays, turtles and whales
## swim round it in a wide bow. A ship with a rock behind it can't, so the Coconut stops against it.
## Only sums: nothing blocks anybody, so nobody gets stuck.

const HALF := {Ship.HAZELNUT: 0.80, Ship.WALNUT: 1.05, Ship.ACORN: 1.35, Ship.WILLOW: 2.4, Ship.COCONUT: 2.9, Ship.BALLOON: 1.6}
const PACE := 1.6                      # metres a second it pushes a ship that's too close
const BOW := 10.0                      # how long before and after it an animal starts to turn


## Called for a ship by whoever moves it, after its step.
static func shove(ship: Ship, delta: float) -> void:
	if ship.berth != Ship.Berth.FREE:
		return
	if ship.has_room():
		_stop_against(ship, delta)
	for coco in CocoHull.afloat:
		if coco == ship or coco.berth == Ship.Berth.BUILDING:
			continue
		var touch := _touch(coco, ship)
		if touch.is_empty():
			continue
		var way: Vector3 = touch[0]
		var k: float = touch[1]
		var into := (ship.motion - coco.motion).dot(way)
		if into < 0.0:
			ship.motion -= way * into
		var step := way * minf((1.0 - k) * 4.0, PACE) * delta - way * minf(coco.motion.dot(-way), 0.0) * delta
		ship.global_position = _slip(ship, step)


## The way off the husk for a ship that's too close, and how close it is. Empty when it isn't.
static func _touch(coco: Ship, ship: Ship) -> Array:
	if coco.global_position.distance_squared_to(ship.global_position) > 100.0:
		return []
	var half: float = HALF.get(ship.kind, 1.0)
	var high := Vector3.UP * (0.33 if ship.dives() and not ship.has_room() else 0.0)
	var p := coco.global_transform.affine_inverse() * (ship.global_position + high)
	var k := CocoHull.out(p, half)
	if k >= 1.0:
		return []
	var grown := CocoHull.R + Vector3.ONE * half
	var way := p / grown / grown
	if not ship.dives() or ship.has_room() and ship.at_surface():
		way.y = 0.0
	way = way.normalized() if way.length() > 0.001 else Vector3.RIGHT
	return [coco.global_basis * way, k]


## A step, or round what's in the way of it.
static func _slip(ship: Ship, step: Vector3) -> Vector3:
	var from := ship.global_position
	var best := from
	for turn: float in [0.0, 0.7, -0.7, 1.3, -1.3]:
		var to := ship.sweep(from, ship.limits(from + step.rotated(Vector3.UP, turn)) - from)
		if (to - from).dot(step) > (best - from).dot(step):
			best = to
		if from.distance_to(best) > step.length() * 0.5:
			break
	return best


## For the Coconut itself: a small ship between it and a rock has nowhere to go, so it's the
## Coconut that waits and drifts back until the two only touch.
static func _stop_against(coco: Ship, delta: float) -> void:
	for ship: Ship in coco.yard.ships.values():
		if ship == coco or ship.has_room() or ship.berth != Ship.Berth.FREE:
			continue
		var touch := _touch(coco, ship)
		if touch.is_empty() or float(touch[1]) > 0.985:
			continue
		var way: Vector3 = touch[0]
		if _slip(ship, way * 0.3).distance_to(ship.global_position) > 0.12:
			continue                         # that one still gets away by itself
		coco.motion -= way * maxf(0.0, coco.motion.dot(way))
		var back := -way * minf((1.0 - float(touch[1])) * 4.0, PACE) * delta
		coco.global_position = coco.sweep(coco.global_position, coco.limits(coco.global_position + back) - coco.global_position)


## Where an animal on its way is really drawn and held on to: the same on every computer, since
## everybody knows where the ship is.
static func part(own: Transform3D, wide: float, long: float, world: World) -> Transform3D:
	for coco in CocoHull.afloat:
		if coco.berth == Ship.Berth.BUILDING:
			continue
		var from := own.origin - coco.global_position
		if from.length_squared() > (long + BOW + 12.0) ** 2:
			continue
		var way := -own.basis.z.normalized()
		var lean := _lean(coco, way, wide, world)
		var there := _round(coco, from, way, wide, long, lean)
		if there == from:
			continue
		# A little further along it's a little further out: that's where it looks.
		var next := _round(coco, from + way * 0.5, way, wide, long, lean)
		var look := (next - there).normalized()
		own = Transform3D(Basis.looking_at(look, own.basis.y) if absf(look.dot(own.basis.y.normalized())) < 0.95 else own.basis, coco.global_position + there)
		own.origin.y = minf(own.origin.y, -1.2)
	return own


## Over it if there's water enough, or else under it, or else past its side.
static func _lean(coco: Ship, way: Vector3, wide: float, world: World) -> Vector3:
	var need := CocoHull.R.y + wide + 0.5
	var at := coco.global_position
	var up := Vector3.UP - way * way.y
	if up.length() < 0.2:
		return way.cross(Vector3.RIGHT).normalized()
	if at.y + need < -1.6:
		return up.normalized()
	if at.y - need > world.terrain.height(at.x, at.z) + 1.2:
		return -up.normalized()
	return way.cross(Vector3.UP).normalized()


static func _round(coco: Ship, from: Vector3, way: Vector3, wide: float, long: float, lean: Vector3) -> Vector3:
	var along := from.dot(way)
	var bow := 1.0 - smoothstep(long + 2.5, long + 2.5 + BOW, absf(along))
	if bow <= 0.0:
		return from
	var aside := from - way * along
	var far := aside.length()
	var most := CocoHull.R.z + wide + 0.5
	if far >= most:
		return from
	var out := (aside / most + lean * (1.0 - far / most)).normalized()
	var n := coco.global_basis.inverse() * out
	var need := (CocoHull.R * n).length() + wide + 0.5
	return way * along + aside.lerp(out * maxf(far, need), bow)
