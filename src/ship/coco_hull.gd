class_name CocoHull
extends RefCounted
## The Coconut's shape as sums: where its husk, its windows, its pool and its sandy deck are,
## and what that means for the sea. All in the ship's own space: zero is the waterline and the
## middle of the nut, the bow points to -Z.

const R := Vector3(3.0, 2.5, 4.5)          # the husk
const IN := Vector3(2.78, 2.05, 4.28)      # the white inside, over the middle
const IN_LOW := 2.25                       # and how deep it goes under the middle
const FLOOR := -1.15
const DECK := 2.17                         # the sand on top
const SAND := Vector2(1.66, 2.36)          # how far it reaches to the sides and along
const FEET := -3.05                        # the lowest part of it
const POOL := Vector2(0, 2.35)
const POOL_R := 0.80
const RIM := 1.10                          # the soft ring round the pool
const RIM_UP := 0.30
const POOL_TOP := FLOOR - 0.10             # its water
const LADDER := Vector2(1.02, 1.02)
const PALM := Vector2(-0.35, -1.10)
const SLOW := 1.3                          # slower than this, somebody can hop out
const REACH := 2.8                         # how far from the husk E still works
## The round windows: a point in the middle, the way it looks out, how wide.
const EYE_L := 0
const EYE_R := 1
const MOUTH := 2
const POOL_HOLE := 9
static var WINDOWS: Array = [
	[Vector3(-1.06, 1.17, -3.65), Vector3(-0.10, 0.06, -1).normalized(), 0.44],
	[Vector3(1.06, 1.17, -3.65), Vector3(0.10, 0.06, -1).normalized(), 0.44],
	[Vector3(0, -0.25, -4.47), Vector3.FORWARD, 1.02],
	[Vector3(-2.80, 0.27, -1.55), Vector3(-1, 0, -0.10).normalized(), 0.42], [Vector3(2.80, 0.27, -1.55), Vector3(1, 0, -0.10).normalized(), 0.42],
	[Vector3(-2.98, 0.27, 0.05), Vector3.LEFT, 0.42], [Vector3(2.98, 0.27, 0.05), Vector3.RIGHT, 0.42],
	[Vector3(-2.76, 0.27, 1.65), Vector3(-1, 0, 0.10).normalized(), 0.42], [Vector3(2.76, 0.27, 1.65), Vector3(1, 0, 0.10).normalized(), 0.42],
	[Vector3(0, -2.13, 2.35), Vector3.DOWN, POOL_R],
]

static var afloat: Array[Ship] = []        # every Coconut there is
static var _shape: ConvexPolygonShape3D
static var _told := false


# ------------------------------------------------------------------ the round of it

## A point of the husk in a direction from its middle, `lip` further out.
static func skin(way: Vector3, lip := 0.0) -> Vector3:
	return R * way + (way / R).normalized() * lip


## The same places the belts of the other hulls use: `a` round it, `t` down from the widest line.
static func bowl(a: float, t: float, lip := 0.0) -> Vector3:
	return skin(Vector3(cos(a) * cos(t), -sin(t), sin(a) * cos(t)), lip)


## Under 1 is inside the husk, `grow` metres further out.
static func out(p: Vector3, grow := 0.0) -> float:
	return (p / (R + Vector3.ONE * grow)).length()


## The same for the white inside, which is less high over the middle than under it.
static func out_in(p: Vector3, shrink := 0.0) -> float:
	return (p / (Vector3(IN.x, IN.y if p.y > 0.0 else IN_LOW, IN.z) - Vector3.ONE * shrink)).length()


## Half the width of the floor and half its length, `shrink` from the wall.
static func floor_size(shrink := 0.0) -> Vector2:
	var k := sqrt(1.0 - pow(FLOOR / IN_LOW, 2.0))
	return Vector2(IN.x, IN.z) * k - Vector2.ONE * shrink


## A window's circle laid onto the husk (or onto the white inside): right and up of its middle.
static func onto(window: int, right: float, up: float, lip := 0.0, inner := false) -> Vector3:
	var w: Array = WINDOWS[window]
	var d: Vector3 = w[1]
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.BACK).normalized()
	var top := side.cross(d).normalized()
	var p: Vector3 = w[0] + side * right + top * up
	for s: Vector3 in ([IN, Vector3(IN.x, IN_LOW, IN.z)] if inner else [R]):
		var q := p / s
		var e := d / s
		var a := e.length_squared()
		var b := q.dot(e)
		var c := q.length_squared() - 1.0
		var hit := p + d * ((-b + sqrt(maxf(0.0, b * b - a * c))) / a)
		if not inner or (hit.y >= 0.0) == (s == IN):
			return hit + (hit / s / s).normalized() * lip
	return p


# ------------------------------------------------------------------ dry inside

static func ship_of(p: Vector3, grow := 0.0) -> Ship:
	for ship in afloat:
		if ship.berth != Ship.Berth.BUILDING and ship.global_position.distance_squared_to(p) < 30.0 and out(ship.global_transform.affine_inverse() * p, grow) < 1.0:
			return ship
	return null


## Air at this spot? The pool is water, the rest inside the husk is dry at any depth.
static func dry(p: Vector3) -> bool:
	for ship in afloat:
		if ship.berth == Ship.Berth.BUILDING or ship.global_position.distance_squared_to(p) > 24.0:
			continue
		var q := ship.global_transform.affine_inverse() * p
		if out(q, -0.06) < 1.0 and not (q.y < POOL_TOP and Vector2(q.x, q.z).distance_squared_to(POOL) < 0.9):
			return true
	return false


## A fish in the way: the nearest place outside the husk, or where it was.
static func push(p: Vector3) -> Vector3:
	for ship in afloat:
		if ship.berth == Ship.Berth.BUILDING or ship.global_position.distance_squared_to(p) > 30.0:
			continue
		var q := ship.global_transform.affine_inverse() * p
		var k := out(q, 0.45)
		if k < 1.0:
			return ship.global_transform * (q / maxf(k, 0.05) if q.length() > 0.05 else Vector3(R.x + 0.5, 0, 0))
	return p


## Where a fish comes up for somebody who fishes from the sand: beside the husk, that way.
static func beside(ship: Ship, from: Vector3, way: Vector3) -> Vector3:
	var level := Vector3(from.x, ship.global_position.y, from.z)
	return near_side(ship, level + way * 9.0) + way * 1.25


## Where a landing net reaches from. It has a long handle, so on the sand it's the husk that
## counts. Inside, at the pool, it's us.
static func reach_from(who: Player, at: Vector3) -> Vector3:
	var ship := who.world.shipyard.aboard(who.id)
	if ship is Crumpet:
		return (ship as Crumpet).edge_near(at)
	if ship is Balloon:                      # the net is on a long rope, see Aloft
		return Vector3(ship.global_position.x, at.y, ship.global_position.z)
	if ship != null and ship.has_room() and who.deck.up and CocoWalk.on_top(who.deck.at):
		return near_side(ship, at)
	return who.global_position if who.local else who.net_position


## How far a point is from the husk, about. Below 0 inside.
static func gap(ship: Ship, p: Vector3) -> float:
	var q := ship.global_transform.affine_inverse() * p
	var k := out(q)
	return -R.y if k < 0.01 else q.length() * (1.0 - 1.0 / k)


## The point of the husk nearest to somebody, about, a little in front of it.
static func near_side(ship: Ship, p: Vector3) -> Vector3:
	var q := ship.global_transform.affine_inverse() * p
	return ship.global_transform * (q / maxf(out(q), 0.01) * 1.02)


## Tells the sea, the rain and the weeds where the two nearest hulls are, as they're drawn.
static func tell(eye: Vector3) -> void:
	if afloat.is_empty() and not _told:
		return
	_told = not afloat.is_empty()
	var near := afloat.filter(func(s: Ship) -> bool: return s.berth != Ship.Berth.BUILDING and s.is_inside_tree())
	if near.size() > 1:
		near.sort_custom(func(a: Ship, b: Ship) -> bool: return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	for i in 2:
		var to := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, 9, 0))
		if i < near.size():
			to = Transform3D(Basis.from_scale(Vector3.ONE / (R - Vector3.ONE * 0.06)), Vector3.ZERO) * (near[i] as Ship).drawn().affine_inverse()
		RenderingServer.global_shader_parameter_set("hull_near" if i == 0 else "hull_next", Projection(to))


# ------------------------------------------------------------------ bumping into things

## The husk and its feet, for sweeping and for looking at it.
static func shape() -> ConvexPolygonShape3D:
	if _shape == null:
		var points := PackedVector3Array()
		for i in 7:
			var t := lerpf(-PI * 0.42, PI * 0.42, i / 6.0)
			for j in 14:
				points.append(skin(Vector3(cos(TAU * j / 14.0) * cos(t), sin(t), sin(TAU * j / 14.0) * cos(t))) * 0.985)
		for foot: Vector3 in CocoModel.FEET:
			for j in 6:
				points.append(Vector3(foot.x + cos(TAU * j / 6.0) * 0.32, FEET, foot.z + sin(TAU * j / 6.0) * 0.32))
		_shape = ConvexPolygonShape3D.new()
		_shape.points = points
	return _shape


static func query(ship: Ship, at: Vector3, heading: float) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = CocoCradle.shape_for(ship)
	q.transform = Transform3D(Basis(Vector3.UP, ship.rotation.y if is_inf(heading) else heading), at)
	q.collision_mask = World.SOLID
	return q


## Somebody swimming or falling against the husk slides off it. Only the pool lets them in.
static func keep_out(who: Player) -> void:
	for ship in afloat:
		if ship.berth == Ship.Berth.BUILDING or ship.global_position.distance_squared_to(who.global_position) > 42.0:
			continue
		var space := ship.global_transform.affine_inverse()
		var push := Vector3.ZERO
		for high: float in [0.35, 0.8, 1.2]:
			var p := space * (who.global_position + Vector3.UP * high)
			if in_well(p):
				continue
			var k := out(p, 0.38)
			if k >= 1.0:
				continue
			# Straight away from the surface, and along the ground when it's right over us.
			var way := (p / R / R).normalized()
			if p.length() < 0.2:
				way = Vector3.BACK
			push += ship.global_basis * way * (1.0 - k) * 3.0
		if push == Vector3.ZERO:
			continue
		push = push.limit_length(0.35)
		if who.test_move(who.global_transform, push):
			push = Vector3(push.x, 0.0, push.z)
			if push.length() < 0.02:
				push = ship.global_basis * Vector3(signf((space * who.global_position).x + 0.01), 0, 0) * 0.12
		who.move_and_collide(push)
		var into := who.velocity.dot(push.normalized())
		if into < 0.0:
			who.velocity -= push.normalized() * into


## In the round hole under the pool, or right below it.
static func in_well(p: Vector3) -> bool:
	return p.y < FLOOR + 0.3 and Vector2(p.x, p.z).distance_squared_to(POOL) < POOL_R * POOL_R and p.z > 0.0


# ------------------------------------------------------------------ in and out by the pool

## Where somebody ends up who goes out through the pool: right below if there's room, or
## between the feet and out behind. INF when it's all sand and rock.
static func way_out(ship: Ship) -> Vector3:
	var yard := ship.yard
	var mouth := ship.global_transform * Vector3(POOL.x, -2.35, POOL.y)
	for local: Vector3 in [Vector3(0, -4.0, 2.35), Vector3(0, -3.6, 3.2), Vector3(0, -2.3, 5.5), Vector3(1.8, -2.6, 4.9), Vector3(-1.8, -2.6, 4.9),
			Vector3(0, -1.6, 5.7), Vector3(3.5, -2.3, 2.9), Vector3(-3.5, -2.3, 2.9), Vector3(0, -0.9, 6.0)]:
		var at := ship.global_transform * local
		if out(local + Vector3.UP * 0.75, 0.30) < 1.0 or ship.tows != null and local.z > 3.0 and absf(local.x) < 1.3:
			continue
		if yard.world.base.is_wet(at + Vector3.UP * 1.1) and yard._exit_clear(mouth, at):
			return at
	return Vector3.INF


## Why nobody can hop out just now, or "".
static func why_in(ship: Ship) -> String:
	if ship.berth in [Ship.Berth.RISING, Ship.Berth.LOWERING, Ship.Berth.BUILDING]:
		return "Wait until it's in"
	if ship.motion.length() > SLOW:
		return "Too fast to hop out. Slow down first"
	return "" if way_out(ship).is_finite() else "No room below. Rise a little first"
