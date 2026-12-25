class_name ClosePose
## Two bodies that really touch. Everybody has their own size, ears and hats, so how close is close
## comes from the shape itself: how wide the head is, how far the nose sticks out, where a paw ends.
## Everything here is put on top of what the critter did by itself this frame.

const SCALE := Critter.SCALE
const HEAD_AT := 0.64              # where the head starts, in body space
const NO_LEAN := Vector3.ZERO

static var _sizes := {}            # look -> {wide, nose, high}
static var _bare_backs := {}       # look -> the body without what's on its back


## The meshes of one part as it is dressed now. What it wore a moment ago may still hang there.
static func _worn_on(c: Critter, part: Node3D) -> Array[MeshInstance3D]:
	return c._made.filter(func(mi: MeshInstance3D) -> bool: return mi.get_parent() == part and mi.mesh != null and mi.mesh.get_surface_count() > 0)


## {wide: half the head with everything on it, nose: the tip of it, brim: how far a hat sticks out in front}
static func size_of(c: Critter) -> Dictionary:
	var key := hash([c.look, c.dive_bits])
	if _sizes.has(key):
		return _sizes[key]
	var out := {"wide": 0.44, "nose": Vector3(0, 0.27, -0.46), "brim": 0.0}
	var tip := 0.0
	for part: Node3D in [c.head] + c._ears:
		for mi in _worn_on(c, part):
			var at := part.position if part != c.head else Vector3.ZERO
			var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(0, points.size(), 2):
				var p := points[i] + at
				if p.y < 0.75:
					out.wide = maxf(out.wide, absf(p.x))
				if p.z < tip and absf(p.x) < 0.07 and p.y > 0.08 and p.y < 0.36:
					tip = p.z
					out.nose = Vector3(0, p.y, p.z)
				if p.y > 0.5:
					out.brim = maxf(out.brim, -p.z)
	if _sizes.size() > 200:
		_sizes.clear()
	_sizes[key] = out
	return out


## Half the room somebody's head takes, in metres. Big ears and brims may squash a little.
static func half(c: Critter) -> float:
	return clampf(float(size_of(c).wide), 0.44, 0.66) * SCALE


## How far in front of somebody's feet their nose is when they lean forward this much.
static func reach(c: Critter, lean: float) -> float:
	var nose: Vector3 = size_of(c).nose
	var y := (HEAD_AT + nose.y) * SCALE
	return -nose.z * SCALE * cos(lean) + y * sin(lean)


## How far somebody has to move up in the hanging chair so that their hat and whatever else is on
## their head stays in the shell or comes out of its open front, and never goes through the back.
static func hood(c: Critter) -> float:
	var key := hash([c.look, c.dive_bits, "hood"])
	if _sizes.has(key):
		return _sizes[key]
	var out := 0.0
	var foot := Vector3(0, float(CosyCorner.PIECES[CosyCorner.CHAIR].seat) - 0.34 + HEAD_AT * SCALE, Homely.SEAT_IN[CosyCorner.CHAIR])
	for mi in _worn_on(c, c.head):
		var all: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, all.size(), 2):
			var p := all[i]
			out = maxf(out, CosyLooks.short_of_shell(foot + Vector3(-p.x, p.y, -p.z) * SCALE))
	_sizes[key] = out
	return out


## The cheek on one side, in head space, a little out so fur touches fur.
static func cheek(c: Critter, side: float) -> Vector3:
	return c.fig.head_at(0.95 * side, -0.30, 0.0)


# ------------------------------------------------------------------ how close is close

## Points all over a head with everything on it but the ears, which can bend.
static func _head_points(c: Critter) -> PackedVector3Array:
	var key := hash([c.look, c.dive_bits, "head"])
	if _sizes.has(key):
		return _sizes[key]
	var out := PackedVector3Array()
	for mi in _worn_on(c, c.head):
		var all: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, all.size(), 13):
			if ((all[i] - Figure.HEAD) / c.fig.skull).length() > 0.96:
				out.append(all[i])
	_sizes[key] = out
	return out


## A head's place when its owner stands at the origin, looks along -Z, leans and nods like this.
static func head_place(lean_: Vector3, nod_: Vector3) -> Transform3D:
	var body := Transform3D(Basis.from_euler(Vector3(-lean_.x, 0, lean_.z)), Vector3.ZERO)
	return body * Transform3D(Basis.from_scale(Vector3.ONE * SCALE), Vector3.ZERO) * Transform3D(Basis.from_euler(nod_), Vector3(0, HEAD_AT, 0))


## How much further `away` the head at `ta` has to go so that nothing on it is inside the skull at `tb`.
static func _short(a: Critter, ta: Transform3D, b: Critter, tb: Transform3D, away: Vector3) -> float:
	var most := 0.0
	var into := tb.affine_inverse()
	var d := (into.basis * away) / b.fig.skull
	var dd := d.length_squared()
	var way := into * ta
	for p in _head_points(a):
		var q := (way * p - Figure.HEAD) / b.fig.skull
		var c := q.length_squared() - 1.0
		if c >= 0.0:
			continue
		var h := q.dot(d)
		most = maxf(most, (-h + sqrt(h * h - dd * c)) / dd)
	return most


## Two skulls themselves, as balls about as big as they are on that side.
static func _skulls(a: Critter, ta: Transform3D, b: Critter, tb: Transform3D, away: Vector3) -> float:
	var need := 0.0
	var ca := ta * Figure.HEAD
	var cb := tb * Figure.HEAD
	var line := ca - cb
	var ra := (ta.basis.inverse() * line.normalized() / a.fig.skull)
	var rb := (tb.basis.inverse() * line.normalized() / b.fig.skull)
	var touch := 1.0 / maxf(ra.length(), 0.1) + 1.0 / maxf(rb.length(), 0.1)
	if line.length() < touch:
		var along := line.dot(away)
		need = -along + sqrt(maxf(0.0, along * along - line.length_squared() + touch * touch))
	return need


## Brims at the same height would cut through each other.
static func _brims(a: Critter, ta: Transform3D, b: Critter, tb: Transform3D, away: Vector3) -> float:
	if float(size_of(a).brim) < 0.52 or float(size_of(b).brim) < 0.52:
		return 0.0
	var near := INF
	var far := -INF
	for p in _head_points(a):
		if p.y > 0.42:
			near = minf(near, (ta * p).dot(away))
	for p in _head_points(b):
		if p.y > 0.42:
			far = maxf(far, (tb * p).dot(away))
	return maxf(0.0, far - near)


## How much further apart these two have to be, moved along `away` (from b to a), before nothing of
## one is in the other. `squash` is how much of it soft fur may give.
static func room_for(a: Critter, ta: Transform3D, b: Critter, tb: Transform3D, away: Vector3, squash := 0.02) -> float:
	return maxf(0.0, maxf(maxf(_short(a, ta, b, tb, away), _short(b, tb, a, ta, -away)), maxf(_skulls(a, ta, b, tb, away), _brims(a, ta, b, tb, away))) - squash)


# ------------------------------------------------------------------ arms

## The arm as the critter itself holds it this frame.
static func _own(c: Critter, i: int) -> Basis:
	return c.own_arm(i)


## Turns and stretches an arm until the paw is at a place in the world. `on` blends it in, and
## it gets no longer than `most` times what it is.
static func arm_to(c: Critter, i: int, to: Vector3, on: float, most := 2.6) -> void:
	var arm := c._arms[i]
	if on < 0.004:
		return
	c.be_still(0.5 * on)
	var rest: Vector3 = c.fig.hands[i] * 1.06
	var way := c._body.global_transform.affine_inverse() * to - arm.position
	if way.length() < 0.02:
		return
	var own := _own(c, i)
	var turn := Quaternion((own * rest).normalized(), way.normalized())
	var now := Basis(Quaternion.IDENTITY.slerp(turn, on)) * own
	var long := lerpf(1.0, clampf(way.length() / rest.length(), 0.4, most), on)
	var fat := lerpf(1.0, clampf(sqrt(long), 0.95, 1.22), on)
	arm.basis = now * _stretch(rest.normalized(), long, fat)


static func _stretch(along: Vector3, long: float, fat: float) -> Basis:
	var out := Basis.IDENTITY
	for i in 3:
		var e := Vector3.ZERO
		e[i] = 1.0
		out[i] = e * fat + along * along[i] * (long - fat)
	return out


## Where a shoulder is in the world.
static func shoulder(c: Critter, i: int) -> Vector3:
	return c._body.global_transform * c._arms[i].position


# ------------------------------------------------------------------ the rest of the body

## Leans the whole body about its feet: x forward, z to the side. y turns it.
static func lean(c: Critter, how: Vector3) -> void:
	c.rotation.x = -how.x
	c.rotation.z = how.z
	c.be_still()


## Turns the head: x up, y left, z tipped over. On top of where they look.
static func nod(c: Critter, how: Vector3, on: float) -> void:
	c.head.rotation = Vector3(lerpf(c.head.rotation.x, how.x, on), how.y * on, how.z * on)
	c.be_still(on)
	c.hold_head(on)


## 1 closes the eyes: two little hills when they beam, two little bowls when they sleep.
static func shut_eyes(c: Critter, on: float, asleep := false) -> void:
	var lids: MeshInstance3D = c.get_meta("lids") if c.has_meta("lids") else null
	if on < 0.55:
		if lids != null and lids.visible:
			lids.hide()
			c._eyes.show()
		if on > 0.01:
			var open := lerpf(c._eyes.scale.y, 0.25, on)
			c._eyes.scale.y = open
			c._eyes.position.y = c._eye_line * (1.0 - open)
		return
	if c.seen != Critter.Seen.WHOLE:
		return
	var key := hash([c.look, asleep])
	if lids == null:
		lids = MeshInstance3D.new()
		lids.material_override = Critter.felt()
		c.head.add_child(lids)
		c.set_meta("lids", lids)
	if lids.get_meta("key", 0) != key:
		lids.set_meta("key", key)
		lids.mesh = _lids(c, asleep)
	lids.show()
	c._eyes.hide()


static func _lids(c: Critter, asleep: bool) -> ArrayMesh:
	var k := Soft.new()
	var wide := 0.5 if c.look.animal == "rhino" else 0.42
	for s: float in [-1.0, 1.0]:
		var at := c.fig.on_head(wide * s, -0.04, 0.002)
		if asleep:
			k.arc(at * Transform3D(Basis.IDENTITY, Vector3(0, 0.018, -0.008)), Vector2(0.056, 0.042), PI + 0.15, TAU - 0.15, 0.0125, Critter.DARK)
		else:
			k.arc(at * Transform3D(Basis.IDENTITY, Vector3(0, -0.02, -0.008)), Vector2(0.056, 0.055), 0.12, PI - 0.12, 0.013, Critter.DARK)
	return k.commit()


## Points of an ear that matter: the ones furthest out in every direction, from its root.
static func _ear_points(c: Critter, i: int) -> PackedVector3Array:
	var key := hash([c.look, "ear", i])
	if _sizes.has(key):
		return _sizes[key]
	var out := PackedVector3Array()
	for mi in _worn_on(c, c._ears[i]):
		var all: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3(1, 1, 0), Vector3(-1, 1, 0), Vector3(1, -1, 0), Vector3(-1, -1, 0), Vector3.FORWARD, Vector3.BACK]:
			var best := all[0]
			for p in all:
				if p.dot(way) > best.dot(way):
					best = p
			if best not in out:
				out.append(best)
	_sizes[key] = out
	return out


## Bends the ears until they stay on their own side of a plane, `out` pointing across it: to the
## outside if that's enough, else back. Call it when the head is where it will be.
static func ears_aside(c: Critter, plane: Vector3, out: Vector3, on: float) -> void:
	for i in 2:
		var own := Basis.from_euler(Vector3(c._ears[i].rotation.x, 0.0, c._ears[i].rotation.z))
		var root := c._ears[i].position
		var points := _ear_points(c, i)
		if points.is_empty():
			continue
		var into := c.head.global_transform.affine_inverse()
		var at := into * plane
		var n := (into.basis * out).normalized()
		var s := -1.0 if n.x > 0.0 else 1.0      # which way is away, for a turn about the face
		var best := own
		var least := INF
		var most := INF
		for way: Vector3 in [Vector3(0, 0, -s), Vector3(1, 0, 0), Vector3(0, s, 0), Vector3(0.7, 0, -0.7 * s)]:
			for step in 16:
				var angle := step * 0.12
				if angle >= least and most <= 0.0:
					break
				var turned := Basis(way.normalized(), angle) * own if angle > 0.0 else own
				var over := -INF
				for p in points:
					over = maxf(over, (root + turned * p - at).dot(n))
				if over <= 0.0 and (angle < least or most > 0.0) or most > 0.0 and over < most:
					best = turned
					least = angle
					most = maxf(over, 0.0)
				if over <= 0.0:
					break
		c._ears[i].basis = Basis(own.get_rotation_quaternion().slerp(best.get_rotation_quaternion(), on))


## Halfway between two heads, and the way from the first to the second.
static func between(a: Critter, b: Critter) -> Array:
	var pa := a.head.global_transform * Figure.HEAD
	var pb := b.head.global_transform * Figure.HEAD
	return [(pa + pb) * 0.5, (pb - pa).normalized()]


static func ears_apart(a: Critter, b: Critter, on: float) -> void:
	var middle := between(a, b)
	ears_aside(a, middle[0] - middle[1] * 0.01, middle[1], on)
	ears_aside(b, middle[0] + middle[1] * 0.01, -middle[1], on)


## How far an ear stands up from its root.
static func ear_top(c: Critter, i: int) -> float:
	var top := 0.0
	for mi in _worn_on(c, c._ears[i]):
		top = maxf(top, mi.mesh.get_aabb().end.y)
	return top


## Sitting, the feet come out in front, where they can be seen past a round belly.
static func feet_out(c: Critter, down := 1.38) -> void:
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		c._legs[i].position = Vector3((c.fig.hip + 0.045) * s, 0.205, -maxf(c.fig.girth(0.22).y * 0.62, 0.168))     # past the cushion, however slim they are
		c._legs[i].rotation = Vector3(down, -0.20 * s, 0)


## Against the back of a seat there's no room for a tail, a cape or wings: they're put away for as
## long as somebody sits there.
static func lean_back(c: Critter) -> void:
	c._tail.visible = false
	c._back.visible = false          # bags, capes and wings hang here since they fold up in a submarine
	if not c.look.wear.has("back") or c.seen == Critter.Seen.INSIDE:
		return
	for mi in _worn_on(c, c._body):
		if mi.has_meta("with_back"):
			return
		var key := hash([c.look, c.dive_bits])
		if not _bare_backs.has(key):
			var tailor := Critter.new()
			tailor.look = c.look.duplicate(true)
			tailor.look.wear.erase("back")
			tailor.fig = c.fig
			tailor.dive_bits = c.dive_bits
			_bare_backs[key] = tailor._sew(false).torso.commit()
			for loose: Node in [tailor.head, tailor.hand, tailor._body, tailor._tail, tailor._eyes, tailor._mouth, tailor._skirt] + tailor._arms + tailor._legs + tailor._ears + [tailor]:
				if is_instance_valid(loose) and loose.get_parent() == null:
					loose.free()
		mi.set_meta("with_back", mi.mesh)
		mi.mesh = _bare_backs[key]


## Everything we turned goes back to how it was, once.
static func let_be(c: Critter) -> void:
	for part: Node in c._body.get_children():
		(part as Node3D).visible = true
	for mi in _worn_on(c, c._body):
		if mi.has_meta("with_back"):
			mi.mesh = mi.get_meta("with_back")
			mi.remove_meta("with_back")
	if c.fig != null and c.seen != Critter.Seen.INSIDE:
		for i in 2:
			c._legs[i].position = Vector3(c.fig.hip * (-1.0 if i == 0 else 1.0), 0.25, 0)
			c._legs[i].rotation = Vector3.ZERO
	for i in 2:
		c._arms[i].basis = Basis.IDENTITY
	for ear: Node3D in c._ears:
		ear.basis = Basis.IDENTITY
	c.head.rotation.y = 0.0
	c.head.rotation.z = 0.0
	c.rotation = Vector3.ZERO
	c.position = Vector3.ZERO
	shut_eyes(c, 0.0)
