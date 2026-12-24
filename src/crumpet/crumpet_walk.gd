class_name CrumpetWalk
extends RefCounted
## Walking about on Crumpet: up the hill of its shell, through the puddle, round the tree, and
## over its neck onto its head. DeckWalk keeps the place; this says where the ground is and
## where it ends. The place is told to others finer than on ships, since this is a big deck.

const BRISK := 1.55                    # faster than on a ship: there's a way to go
const KEEP := 0.22                     # from the edge, unless we hop
const SIT := 0.32                      # how much lower we are when we sit
const X := 6.4                         # half of what the flags hold, to the sides and along
const Z := 13.8
## Its head and neck, as something to walk on: the middle, half as wide and half as long.
const HEAD := Vector2(0, -11.62)
const TOP := Vector2(1.04, 1.78)
const NECK := 0.80                     # half as wide
const NECK_LONG := Vector2(-7.0, -10.4)
const POSTS := [[CrumpetHull.TREE, CrumpetHull.TREE_WIDE + 0.28]]


## Out on the neck or the head, where it holds still for us.
static func on_neck(at: Vector3) -> bool:
	return at.z < -8.15


static func on_head(at: Vector3) -> bool:
	return at.z < -10.1


## The ground: the shell, or the neck and the round of the head.
static func height(x: float, z: float) -> float:
	var y := CrumpetHull.height(x, z) if CrumpetHull.out(x, z) < 1.0 else CrumpetHull.RIM
	if z > -6.6:
		return y
	return maxf(y, CrumpetHead.top(x, z) - 0.02)


static func inside(p: Vector2, keep := KEEP) -> bool:
	if (p / (CrumpetHull.HALF - Vector2.ONE * keep)).length() < 1.0:
		return true
	if absf(p.x) < NECK - keep * 0.5 and p.y < NECK_LONG.x and p.y > NECK_LONG.y:
		return true
	return ((p - HEAD) / (TOP - Vector2.ONE * keep * 0.4)).length() < 1.0


## The nearest place to stand, for a step that would lead off it.
static func hold(at: Vector3, keep := KEEP) -> Vector3:
	var p := Vector2(at.x, at.z)
	for post: Array in POSTS:
		var off: Vector2 = p - post[0]
		if off.length() < post[1]:
			p = post[0] + (off.normalized() if off.length() > 0.001 else Vector2.RIGHT) * post[1]
	if not inside(p, keep):
		var side := NECK - keep * 0.5 - 0.01
		var neck := Vector2(clampf(p.x, -side, side), clampf(p.y, NECK_LONG.y + 0.01, NECK_LONG.x))
		var middle := HEAD if p.y < -8.2 else Vector2.ZERO
		var size := TOP - Vector2.ONE * keep * 0.4 if p.y < -8.2 else CrumpetHull.HALF - Vector2.ONE * keep
		var on := middle + (p - middle) / maxf(((p - middle) / size).length(), 0.001) * 0.998
		# Where the neck joins the shell or the head, its side can be the nearer edge.
		p = neck if neck.distance_to(p) < on.distance_to(p) else on
	return Vector3(p.x, at.y, p.y)


## One step, after DeckWalk has moved us. True when we went over the edge.
static func step(d: DeckWalk, delta: float) -> bool:
	var high := d.at.y > height(d.at.x, d.at.z) + 0.06 and not d.landed
	if high:
		if not inside(Vector2(d.at.x, d.at.z), -DeckWalk.OVER):
			return true
		for post: Array in POSTS:
			d.at = _round_post(d.at, post)
	else:
		d.at = hold(d.at)
	var ground := height(d.at.x, d.at.z)
	if d.landed:
		# Quick enough to stay on it uphill, soft enough for the folds between the plates.
		d.at.y = lerpf(d.at.y, ground, 1.0 - exp(-16.0 * delta))
	elif d._rise < 0.0 and d.at.y <= ground:
		if not inside(Vector2(d.at.x, d.at.z), 0.0):
			return true
		d.at.y = ground
		d._rise = 0.0
		d.landed = true
	return false


static func _round_post(at: Vector3, post: Array) -> Vector3:
	var off: Vector2 = Vector2(at.x, at.z) - post[0]
	if off.length() >= post[1]:
		return at
	var p: Vector2 = post[0] + (off.normalized() if off.length() > 0.001 else Vector2.RIGHT) * post[1]
	return Vector3(p.x, at.y, p.y)


## Straight to a place, on the ground there.
static func put(d: DeckWalk, ship: Ship, at: Vector3) -> void:
	d.stand(hold(at), ship)


# ------------------------------------------------------------------ in the flags everybody sends

## Bit 44 says we're up, then 7 bits across, 8 along and 3 for how high over the ground we are:
## 0 sits, 1 stands, the rest is a hop. So nobody floats or sinks in for others.
static func pack(d: DeckWalk) -> int:
	var over := d.at.y - height(d.at.x, d.at.z)
	var high := 0 if over < -SIT * 0.5 else clampi(roundi(over / 0.12) + 1, 1, 7)
	return 1 << 44 | DeckWalk._bits(d.at.x / X * 0.5 + 0.5, 127) << 45 | DeckWalk._bits(d.at.z / Z * 0.5 + 0.5, 255) << 52 | high << 60


static func unpack(flags: int) -> Vector3:
	var at := Vector3(((flags >> 45 & 127) / 127.0 - 0.5) * X * 2.0, 0, ((flags >> 52 & 255) / 255.0 - 0.5) * Z * 2.0)
	var over := flags >> 60 & 7
	at = hold(at, 0.0 if over < 2 else -DeckWalk.OVER)
	at.y = height(at.x, at.z) + (-SIT if over == 0 else (over - 1) * 0.12)
	return at
