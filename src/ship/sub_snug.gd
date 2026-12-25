class_name SubSnug
extends RefCounted
## Fits whoever sits inside a submarine under its glass: a bit smaller, a bit lower, long
## ears laid back and wings folded, only as much as this one needs. The room inside is
## round, so if every outermost point of somebody is inside it, all of them is. They're
## fixed to the hull, so what fits once fits at any lean.

const NOD := 0.30                      # how far the head may still tip in there
const TURN := 0.70                     # and turn
const POSES: Array[Vector2] = [Vector2.ZERO, Vector2(NOD, 0), Vector2(-NOD, 0), Vector2(0, TURN), Vector2(0, -TURN), Vector2(NOD, TURN), Vector2(-NOD, -TURN), Vector2(NOD, -TURN), Vector2(-NOD, TURN)]
const EARS: Array[float] = [0.0, 0.5, 0.95, 1.35]
const LOW: Array[float] = [0.0, 0.07, 0.14]
const TUCK: Array[float] = [1.0, 0.72, 0.5]
const RIB := 0.024                     # the brass ribs reach this far in from the glass
const AIR := 0.041                     # and we stay a little further in than that
const OUTSIDE := {"tail": 0.72, "back": 0.72}     # those who hold on outside keep tail and wings close
const LEG := 1.45                      # Critter sits with its legs this far forward

const SMALL := 0.56                    # smaller than this and they lean towards the middle instead
const ASIDE: Array[float] = [0.0, 0.03, 0.06]

static var _known := {}
static var _bodies := {}


## Puts somebody in their seat: where the hull is drawn this very frame, turned with it,
## their head looking where they look as far as there's room.
static func settle(c: Critter, ship: Ship, seat: int, yaw: float, pitch: float) -> void:
	var inside := ship.in_cabin(seat)
	var was := c.snug_for
	if was.is_empty() or was[0] != ship.kind or was[1] != seat or not is_same(was[2], c.look) or was[3] != c.dive_bits:
		c.snug_for = [ship.kind, seat, c.look, c.dive_bits]
		c.get_snug(fit(ship.kind, seat, c.look, c.dive_bits) if inside else OUTSIDE)
	c.pace = 0.0
	c.swimming = false                   # on the step behind they stand and hold on, also under water
	c.sitting = inside
	# Hands on the bar in front of them.
	c.holding = 0.0 if inside else (1.15 if ship.kind == Ship.HAZELNUT else 1.3)
	c.global_transform = ship.rider_pose(seat, c.snug)
	var nod := NOD if inside else 0.7
	var turn := TURN if inside else 1.1
	c.head.rotation = Vector3(clampf(pitch, -nod, nod), clampf(angle_difference(ship.rotation.y, yaw), -turn, turn), 0.0)


## In the open Acorn there's room for everything but a long tail: at the helm it went through the stern.
static func in_acorn(c: Critter, seat: int) -> void:
	if c.snug_for.is_empty() or c.snug_for[0] != Ship.ACORN or c.snug_for[1] != seat:
		rise(c)
		c.snug_for = [Ship.ACORN, seat]
		c.get_snug({"tail": 0.5 if seat == 0 else 0.8})


## Out of the ship again: nothing stays folded or tipped.
static func rise(c: Critter) -> void:
	if c.snug_for.is_empty():
		return
	c.snug_for = []
	c.get_snug({})
	c.holding = 0.0
	c.head.rotation = Vector3.ZERO
	c.transform = Transform3D.IDENTITY


## {"size", "low", "aside", "ears", "back", "tail"} for somebody with this look in that seat.
static func fit(kind: String, seat: int, look: Dictionary, dive_bits := 0) -> Dictionary:
	var who := hash([look, dive_bits])
	var key := hash([kind, seat, who])
	if not _known.has(key):
		if _known.size() > 400:
			_known.clear()
		_known[key] = _find(kind, Ship.KINDS[kind].seats[seat], body_of(look, dive_bits, who))
	return _known[key]


## The round rooms: a middle and three radii. Under the rim the Walnut is a bowl.
static func room(kind: String, y: float, air := AIR) -> Array[Vector3]:
	if kind == Ship.HAZELNUT:
		return [HazelnutModel.MIDDLE, HazelnutModel.SIZE - Vector3.ONE * air]
	if y > 0.30:
		return [Vector3(0, 0.30, -0.11), Vector3(0.73, 1.13, 0.86) - Vector3.ONE * air]
	return [Vector3(0, 0.24, 0), Vector3(0.83, 0.92, 1.13) - Vector3.ONE * air]


## How far out a point of the ship's space is: under 1 is inside.
static func out(kind: String, at: Vector3, air := AIR) -> float:
	var r := room(kind, at.y, air)
	return ((at - r[0]) / r[1]).length()


## Where a point of somebody is, on the way from their seat: scaled by `size` this is it.
static func _most(kind: String, foot: Vector3, points: PackedVector3Array) -> float:
	var most := Ship.SNUG
	for p in points:
		var r := room(kind, foot.y + p.y * Ship.SNUG)
		var q := (foot - r[0]) / r[1]
		var d := p / r[1]
		var a := d.length_squared()
		if a < 0.0001:
			continue
		var b := q.dot(d)
		var c := q.length_squared() - 1.0
		most = minf(most, (sqrt(maxf(0.0, b * b - a * c)) - b) / a)
	return most


static func _find(kind: String, seat: Vector3, body: Dictionary) -> Dictionary:
	var best := {}
	var most := -INF
	var sink := 0.9 if kind == Ship.HAZELNUT else 0.3      # behind a high rim, sitting low hides a face
	for step in LOW.size() * (ASIDE.size() if absf(seat.x) > 0.01 else 1):
		var low := LOW[step % LOW.size()]
		var aside := -signf(seat.x) * ASIDE[step / LOW.size()]
		if step % LOW.size() == 0 and float(best.get("size", 0.0)) > SMALL:
			break                        # there's somebody in the next seat, so only for the widest hats
		var foot := seat + Vector3(aside, Ship.CUSHION - low, 0)
		var trunk := minf(_most(kind, foot, body.trunk), _most(kind, foot, _posed(body, "face", 0.0)))
		var backs: Array[float] = []
		var tails: Array[float] = []
		for tuck: float in TUCK:
			backs.append(_most(kind, foot, tucked(body.back, body.behind, tuck)))
			tails.append(_most(kind, foot, tucked(body.tail, body.behind, tuck)))
		for ears: float in EARS:
			var top := minf(trunk, _most(kind, foot, _posed(body, "ears", ears)))
			for i in TUCK.size():
				for j in TUCK.size():
					var size := minf(top, minf(backs[i], tails[j]))
					var score := size - 0.06 * ears - sink * low - 0.10 * (1.0 - TUCK[i]) - 0.06 * (1.0 - TUCK[j])
					if score > most + 0.0001:
						most = score
						best = {"size": size, "low": low, "aside": aside, "ears": ears, "back": TUCK[i], "tail": TUCK[j]}
	return best


static func tucked(points: PackedVector3Array, behind: Vector3, by: float) -> PackedVector3Array:
	return Transform3D(Basis.from_scale(Vector3.ONE * by), behind * (1.0 - by)) * points


## The head's points with the head tipped and turned every way it may go.
static func _posed(body: Dictionary, what: String, ears: float) -> PackedVector3Array:
	var all := PackedVector3Array()
	for pose: Vector2 in POSES:
		all.append_array(head_points(body, what, ears, pose))
	return all


static func head_points(body: Dictionary, what: String, ears: float, pose: Vector2) -> PackedVector3Array:
	var head := Transform3D(Basis(Vector3.UP, pose.y) * Basis(Vector3.RIGHT, pose.x), Vector3(0, 0.64, 0) * Critter.SCALE)
	if what == "face":
		return head * (body.face as PackedVector3Array)
	var out_points := PackedVector3Array()
	for i in 2:
		# A little longer than they are: ears twitch.
		out_points.append_array(head * Transform3D(Basis(Vector3.RIGHT, ears) * Basis.from_scale(Vector3.ONE * 1.07), body.roots[i]) * (body["ear%d" % i] as PackedVector3Array))
	return out_points


## Somebody's outermost points, sitting, in metres from the cushion. Sewn once for each look.
static func body_of(look: Dictionary, dive_bits: int, key: int) -> Dictionary:
	if _bodies.has(key):
		return _bodies[key]
	if _bodies.size() > 60:
		_bodies.clear()
	var who := Critter.new()
	who.look = Wardrobe.tidy(look)
	who.dive_bits = dive_bits
	who.fig = Figure.new(who.look.body, Critter.HEADS.get(who.look.animal, Vector3.ONE))
	for i in 2:
		who._ears.append(Node3D.new())
	var kits := who._sew(true)
	var body := {"roots": [who._ears[0].position * Critter.SCALE, who._ears[1].position * Critter.SCALE]}
	for part: String in ["face", "ear0", "ear1", "back"]:
		body[part] = _outermost(kits[part].verts)
	body["behind"] = Vector3(0, 0.40, who.fig.girth(0.4).y * 0.8) * Critter.SCALE
	body["tail"] = Transform3D(Basis.IDENTITY, Vector3(0, 0.27, who.fig.girth(0.27).y - 0.04) * Critter.SCALE) * _outermost(kits.tail.verts)
	var trunk := _outermost(kits.torso.verts)
	for i in 2:
		var hip := Vector3(who.fig.hip * (-1.0 if i == 0 else 1.0), 0.25, 0) * Critter.SCALE
		trunk.append_array(Transform3D(Basis(Vector3.RIGHT, LEG), hip) * _outermost(kits["leg%d" % i].verts))
		trunk.append_array(Transform3D(Basis.IDENTITY, who.fig.shoulders[i] * Critter.SCALE) * _outermost(kits["arm%d" % i].verts))
	trunk.append_array(_outermost(kits.skirt.verts))
	body["trunk"] = trunk
	for loose: Node in who._ears + [who.head, who.hand, who._body, who._tail, who._eyes, who._mouth, who._skirt, who._back, who]:
		loose.free()
	_bodies[key] = body
	return body


## The furthest point in each direction, as seen from the middle of a part.
static func _outermost(points: PackedVector3Array) -> PackedVector3Array:
	if points.is_empty():
		return points
	var box := AABB(points[0], Vector3.ZERO)
	for i in range(0, points.size(), 3):
		box = box.expand(points[i])
	var middle := box.get_center()
	var far := PackedFloat32Array()
	far.resize(128)
	far.fill(-1.0)
	var best := PackedVector3Array()
	best.resize(128)
	for i in points.size():
		var d := points[i] - middle
		var r := d.length_squared()
		var bin := (int((d.y / sqrt(r + 0.000001) + 1.0) * 3.999) << 4) | int((atan2(d.z, d.x) + PI) * 2.546)
		if r > far[bin]:
			far[bin] = r
			best[bin] = points[i]
	var kept := PackedVector3Array()
	for i in 128:
		if far[i] >= 0.0:
			kept.append(best[i] * Critter.SCALE)
	return kept
