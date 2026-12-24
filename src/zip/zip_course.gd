class_name ZipCourse
extends RefCounted
## One rope from a post to a lower one: how it hangs, how fast you go where, and whether somebody who
## hangs on it bumps into anything. The same on every computer, so nobody has to say where they are.

const PIN := 3.22                    # where the rope is tied, over the foot of a post
const HANG := 2.62                   # from the rope down to the feet
const SAG := 0.020                   # how far it hangs through in the middle, for each metre
const LONGEST := 90.0
const SHORTEST := 8.0
const FLAT := 0.055                  # less fall than this and you'd only dangle
const STEEP := 0.95
const START := 0.95                  # where you wait, along the rope
const STOP := 1.55                   # and where you let go, before the other end
const PULL := 9.4
const DRAG := 0.0135
const FASTEST := 13.0
const STEP := 0.05
const WIDE := 0.62                   # half of the room somebody needs beside the rope

var from := Vector3.ZERO             # both ends of the rope
var to := Vector3.ZERO
var long := 0.0
var way := Vector3.FORWARD           # flat, down the line
var side := Vector3.RIGHT
var at := PackedFloat32Array()       # metres along, every STEP seconds


static func pin(post: Vector3) -> Vector3:
	return post + Vector3.UP * PIN


## Between the feet of two posts. The higher one is where it begins.
static func between(a: Vector3, b: Vector3) -> ZipCourse:
	var c := ZipCourse.new()
	c.from = pin(a if a.y >= b.y else b)
	c.to = pin(b if a.y >= b.y else a)
	c.long = c.from.distance_to(c.to)
	var flat := (c.to - c.from) * Vector3(1, 0, 1)
	c.way = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	c.side = c.way.cross(Vector3.UP).normalized()
	return c


## A place on the rope, `s` metres from its upper end.
func rope(s: float) -> Vector3:
	var t := clampf(s / maxf(long, 0.01), 0.0, 1.0)
	return from.lerp(to, t) + Vector3.DOWN * SAG * long * 4.0 * t * (1.0 - t)


## Which way the rope goes there.
func along(s: float) -> Vector3:
	return (rope(minf(s + 0.3, long)) - rope(maxf(s - 0.3, 0.0))).normalized()


## How long the ride takes.
func seconds() -> float:
	_ride()
	return (at.size() - 1) * STEP


## How far along somebody is this long after the push.
func reached(t: float) -> float:
	_ride()
	var n := clampf(t, 0.0, seconds()) / STEP
	var i := mini(int(n), at.size() - 2)
	return lerpf(at[i], at[i + 1], n - i) if at.size() > 1 else START


func pace(t: float) -> float:
	return (reached(t + STEP) - reached(maxf(0.0, t - STEP))) / (STEP * (2.0 if t > STEP else 1.0)) if t < seconds() else 0.0


func _ride() -> void:
	if not at.is_empty():
		return
	var s := START
	var v := 1.6
	at.append(s)
	while s < long - STOP and at.size() < 1200:
		var fall := -along(s).y
		v += (PULL * fall - 0.18 - DRAG * v * v) * STEP
		# It slows down softly at the end, there's a spring on the rope.
		v = clampf(v, 0.7, minf(FASTEST, sqrt(2.0 * 5.0 * maxf(0.0, long - STOP - s)) + 0.7))
		s = minf(long - STOP, s + v * STEP)
		at.append(s)


## Where the feet of somebody are. `beside`: -1 and 1 with a friend, 0 alone.
func feet(s: float, beside := 0) -> Vector3:
	return rope(s) + Vector3.DOWN * HANG + side * ZipLooks.APART * beside


func turn() -> float:
	return atan2(-way.x, -way.z)


# ------------------------------------------------------------------ whether it can be

## "" when it's fine, else what to change, in one short line.
func why_shape() -> String:
	if long > LONGEST:
		return "Too far for one rope, %d m of %d" % [roundi(long), roundi(LONGEST)]
	if long < SHORTEST:
		return "A bit further apart"
	var fall := from.y - to.y
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	if fall < flat * FLAT:
		return "Too flat to slide. One end higher, or nearer"
	if fall > flat * STEEP:
		return "Too steep. The lower end further away"
	return ""


## What a rider would bump into on the way, or "". `but` are pieces that don't count.
func blocked(world: World, but: Array) -> String:
	var space := world.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.46
	body.height = 2.05
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.collision_mask = World.SOLID
	var n := ceili((long - START - STOP) / 0.7)
	for i in n + 1:
		var s := lerpf(START, long - STOP, float(i) / maxf(n, 1))
		# Near the ends the feet may brush the ground, that's where you get on and off.
		var lift := 0.06 if s < 3.0 or s > long - 4.0 else 0.0
		ask.transform = Transform3D(Basis.IDENTITY, rope(s) + Vector3.DOWN * (HANG - 1.10 - lift))
		for hit: Dictionary in space.intersect_shape(ask, 6):
			var what := _name_of(world, hit.collider, but)
			if what:
				return what
	return _leaves(world, but)


static func _name_of(world: World, what: Object, but: Array) -> String:
	if what is Terrain:
		return "The hill"
	if what is Node and what.has_meta("piece"):
		var id: int = what.get_meta("piece")
		if id in but:
			return ""
		var p: Base.Piece = world.base.pieces.get(id)
		if p == null or p.kind == ZipLines.KIND:
			return ""
		return "A tree" if Trees.SECONDS.has(p.kind) else "The %s" % str(Pieces.LIST[p.kind].name).to_lower()
	if what is Node and what.has_meta("snow"):
		return ""                                # that's gone in spring
	if what is Node and what.has_meta("tree"):
		return "A tree"
	return "Something" if what is StaticBody3D else ""


## Crowns have nothing solid in them, but nobody wants to fly through one.
func _leaves(world: World, but: Array) -> String:
	var middle := (from + to) * 0.5
	var reach := long * 0.5 + 4.0
	var forest := world.harvest
	for i in forest.spots.size():
		if forest.kinds[i] in ["palm", "pine"] and _near(forest.spots[i], middle, reach) and forest.is_there(i) and _touches(Harvest.tree_mesh(forest.kinds[i]), forest._nodes[i].global_transform):
			return "A tree"
	for p: Base.Piece in world.base.pieces.values():
		if p.id in but or p.node == null or not _near(p.pos, middle, reach):
			continue
		if Trees.SECONDS.has(p.kind):
			var kind := Trees.species(p.kind)
			if kind in ["palm", "pine"] and _touches(Harvest.tree_mesh(kind), p.node.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * float(Trees.SIZES[Trees.stage(p)])), Vector3.ZERO)):
				return "A tree"
		elif Pieces.LIST[p.kind].slot == "free" and p.kind != ZipLines.KIND and _in_box(p):
			return "The %s" % str(Pieces.LIST[p.kind].name).to_lower()
	return ""


func _near(spot: Vector3, middle: Vector3, reach: float) -> bool:
	return Vector2(spot.x - middle.x, spot.z - middle.z).length() < reach and absf((spot - from).dot(side)) < 5.0


## Does any corner of this shape stick into where somebody flies past?
func _touches(mesh: Mesh, place: Transform3D) -> bool:
	if mesh == null or mesh.get_surface_count() == 0:
		return false
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p := place * v
		if absf((p - from).dot(side)) > WIDE + 0.25:
			continue
		var s := (p - from).dot(way) / flat * long
		if s < START or s > long - STOP:
			continue
		var high := rope(s).y - p.y
		if high > -0.35 and high < HANG:
			return true
	return false


## Things without anything solid at the top, like an awning, by the room they take.
func _in_box(p: Base.Piece) -> bool:
	var half := Base.size_of(p.kind, p.data) * 0.5
	if absf((p.pos - from).dot(side)) > half.length() + WIDE:
		return false
	var into := Transform3D(Basis(Vector3.UP, p.yaw), p.pos).affine_inverse()
	var s := START + 1.5
	while s < long - STOP - 1.5:
		var low := into * (rope(s) + Vector3.DOWN * HANG)
		if absf(low.x) < half.x + 0.40 and absf(low.z) < half.z + 0.40 and low.y < half.y * 2.0 and low.y + HANG - 0.4 > 0.0:
			return true
		s += 0.4
	return false
