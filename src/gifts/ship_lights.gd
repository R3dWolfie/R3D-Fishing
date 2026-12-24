class_name ShipLights
extends RefCounted
## Fairy lights aboard, with the same keys as ashore: two clicks hang a string. Both ends are kept
## in the ship's space, so it goes along wherever she goes. Between two points of the Coconut's
## round wall it follows the wall, from hook to hook. The wires are in the mesh of the furniture and
## the bulbs of all strings in one more, see Cabin.

const KIND := CosyCorner.LIGHTS
const NEAR := 0.10                     # so far from what holds it an end may be, on the host
const ARM := 6.0
const INSET := 0.05                    # off the round wall
const SPAN := 1.3                      # from hook to hook
const ROUND := 1.32                    # a longer way round than this many times the straight one goes across
const NOWHERE := "Aim at a wall, a post or something that stands here"

static var _shapes := {}               # mesh -> its triangles, to hang an end where it's looked at
static var _made := {}                 # what a string looks like: [points, wire, bulbs, bulbs that are out]


# ------------------------------------------------------------------ what holds an end

static func can_hold(kind: String) -> bool:
	return not kind in [KIND, Present.KIND, "door"] and not ShipWalls.hangs(kind) and not Trees.SECONDS.has(kind)


## Posts and rails that belong to the ship: [from, to, how thick].
static func _posts(cabin: Cabin) -> Array:
	if cabin.plan.round:
		return []
	var out: Array = [
		[Vector3(0, WillowModel.DECK_Y, -WillowModel.LONG * 0.93), WillowModel.LAMP + Vector3.UP * 0.30, 0.05],
		[WillowModel.FLAG, WillowModel.FLAG + Vector3.UP * 1.40, 0.028], [WillowModel.CHIMNEY, WillowModel.SMOKE + Vector3.DOWN * 0.16, 0.088],
	]
	for rail: Array in [[8, WillowModel.PORCH, -WillowModel.LONG * 0.955, WillowModel.DECK_Y + 0.78], [6, WillowModel.STEP + 0.12, WillowModel.LONG * 0.955, WillowModel.HIGH + 0.50]]:
		var last := Vector3.INF
		for n in int(rail[0]) + 1:
			var a := lerpf(-PI * 0.5, PI * 0.5, float(n) / rail[0])
			var z := lerpf(rail[1], rail[2], cos(a))
			var at := Vector3(sin(a) * WillowModel.inner(z) * 0.96, rail[3], z)
			if last.is_finite():
				out.append([last, at, 0.048])
			last = at
	if cabin.awning > 0:
		out.append_array(AfloatLooks.poles(cabin.awning))
	return out


## Does anything hold an end there?
static func holds(cabin: Cabin, at: Vector3) -> bool:
	if cabin.plan.round and ShipWalls.hull_at(at):
		return true
	for post: Array in _posts(cabin):
		if Geometry3D.get_closest_point_to_segment(at, post[0], post[1]).distance_to(at) < float(post[2]) + NEAR:
			return true
	for room: Cabin.Room in cabin.rooms.values():
		if not can_hold(room.kind):
			continue
		var box: Array = cabin._box(room)
		var d := ((box[0] as Transform3D).affine_inverse() * at).abs() - (box[1] as Vector3)
		if maxf(d.x, maxf(d.y, d.z)) < NEAR:
			return true
	return false


## Where an end would hang from this look, INF for nowhere.
static func look_for(cabin: Cabin, from: Vector3, look: Vector3) -> Vector3:
	var best := ARM
	var out := Vector3.INF
	if cabin.plan.round:
		var hit := ShipWalls.on_hull(from, look)
		if hit.is_finite():
			best = minf(best, hit.distance_to(from))
			if hit.y < CocoHull.FLOOR:                       # the floor comes first
				best = minf(best, (CocoHull.FLOOR - from.y) / look.y)
			if best < ARM and ShipWalls.hull_at(hit):
				out = hit + ShipWalls.inward(hit) * 0.03
	for post: Array in _posts(cabin):
		var two := Geometry3D.get_closest_points_between_segments(from, from + look * ARM, post[0], post[1])
		var far := two[0].distance_to(from)
		if two[0].distance_to(two[1]) < float(post[2]) + 0.05 and far < best:
			best = far
			out = two[1] - look.slide((post[1] - post[0]).normalized()).normalized() * (float(post[2]) + 0.012)
	for room: Cabin.Room in cabin.rooms.values():
		if room.kind == KIND:
			continue
		var box: Array = cabin._box(room)
		if Cabin._ray_box(from, look, box[0], (box[1] as Vector3) + Vector3.ONE * 0.05) < 0.0:
			continue
		for part: Array in _meshes(cabin, room):
			var hit := _on_mesh(part[0], part[1], from, look)
			if hit.is_empty() or float(hit.far) >= best:
				continue
			best = hit.far
			out = hit.at + hit.out * 0.02 if can_hold(room.kind) else Vector3.INF
	return out if out.is_finite() and holds(cabin, out) else Vector3.INF


static func _meshes(cabin: Cabin, room: Cabin.Room) -> Array:
	if room.kind in Cabin.EDGES:
		return [[Pieces.plain(room.kind), Transform3D(Basis(Vector3.UP, Cabin.edge_yaw(room.slot)) * Basis.from_scale(Cabin.EDGE_LOOK), Cabin.edge_mid(room.slot))]]
	if room.kind in Cabin.TOPS:
		return [[Pieces.roof(cabin._roof_mask(room.slot)), Transform3D(Basis.from_scale(Cabin.ROOF_LOOK), Cabin.cell_mid(room.slot) + Vector3.UP * Cabin.TALL)]]
	return [[Pieces.sample(room.kind), cabin.pose(room)]]


static func _on_mesh(mesh: Mesh, at: Transform3D, from: Vector3, look: Vector3) -> Dictionary:
	if mesh == null or mesh.get_surface_count() == 0:
		return {}
	if not _shapes.has(mesh):
		if _shapes.size() > 80:
			_shapes.clear()
		_shapes[mesh] = mesh.generate_triangle_mesh()
	var inv := at.affine_inverse()
	var hit: Dictionary = (_shapes[mesh] as TriangleMesh).intersect_ray(inv * from, (inv.basis * look).normalized())
	if hit.is_empty():
		return {}
	var spot := at * (hit.position as Vector3)
	var out := (at.basis.inverse().transposed() * (hit.normal as Vector3)).normalized()
	return {"at": spot, "out": out if out.dot(look) < 0.0 else -out, "far": spot.distance_to(from)}


# ------------------------------------------------------------------ how it hangs

## Every few centimetres of the string, in the ship's space.
static func path(round_: bool, a: Vector3, to: Vector3) -> PackedVector3Array:
	if round_ and absf(CocoHull.out_in(a) - 1.0) < 0.06 and absf(CocoHull.out_in(a + to) - 1.0) < 0.06:
		var way := _round_wall(a, a + to)
		if not way.is_empty():
			return way
	var out := PackedVector3Array()
	var steps := clampi(ceili(to.length() * 5.0), 6, 40)
	for i in steps + 1:
		out.append(a + FairyLights.point(to, i / float(steps)))
	return out


static func _wall_point(turn: float, y: float) -> Vector3:
	var s := Vector3(CocoHull.IN.x, CocoHull.IN.y if y > 0.0 else CocoHull.IN_LOW, CocoHull.IN.z)
	var k := sqrt(maxf(0.0, 1.0 - y * y / s.y / s.y))
	var at := Vector3(cos(turn) * s.x * k, y, sin(turn) * s.z * k)
	return at + ShipWalls.inward(at) * INSET


## Along the wall the shorter way round, from hook to hook. Empty when straight across is nearer.
static func _round_wall(a: Vector3, b: Vector3) -> PackedVector3Array:
	var from := atan2(a.z / CocoHull.IN.z, a.x / CocoHull.IN.x)
	var turn := wrapf(atan2(b.z / CocoHull.IN.z, b.x / CocoHull.IN.x) - from, -PI, PI)
	var fine := PackedFloat32Array([0.0])
	var last := _wall_point(from, a.y)
	for i in 64:
		var here := _wall_point(from + turn * (i + 1) / 64.0, lerpf(a.y, b.y, (i + 1) / 64.0))
		fine.append(fine[i] + here.distance_to(last))
		last = here
	var long := fine[64]
	if long > a.distance_to(b) * ROUND + 0.05:
		return PackedVector3Array()
	var hooks := maxi(1, roundi(long / SPAN))
	var dip := 0.05 + 0.075 * long / hooks
	var steps := hooks * 9
	var out := PackedVector3Array()
	var n := 0
	for i in steps + 1:
		var want := long * i / steps
		while n < 63 and fine[n + 1] < want:
			n += 1
		var t := (n + clampf((want - fine[n]) / maxf(fine[n + 1] - fine[n], 0.0001), 0.0, 1.0)) / 64.0
		var u := (i % 9) / 9.0
		out.append(_wall_point(from + turn * t, lerpf(a.y, b.y, t) - dip * 4.0 * u * (1.0 - u)))
	return out


static func length(way: PackedVector3Array) -> float:
	var out := 0.0
	for i in way.size() - 1:
		out += way[i].distance_to(way[i + 1])
	return out


static func wire(s: Soft, way: PackedVector3Array, follows: bool) -> void:
	for i in way.size() - 1:
		s.limb(way[i], way[i + 1], 0.0075, 0.0075, FairyLights.WIRE, false, 6)
	for i in range(0, way.size(), 9 if follows else way.size() - 1):
		s.ball(way[i], Vector3.ONE * 0.026, Color("e2b45f"), Basis.IDENTITY, 6)
	_each(way, func(_i: int, at: Vector3, _along: float) -> void:
		s.limb(at, at - Vector3.UP * 0.034, 0.013, 0.015, FairyLights.WIRE.darkened(0.15), true, 7))


static func bulbs(s: Soft, way: PackedVector3Array, shape: int, out := false) -> void:
	_each(way, func(i: int, at: Vector3, along: float) -> void: FairyLights.bulb(s, at - Vector3.UP * 0.034, along, i, shape, out))


## `what` gets the number, the place and the direction of every bulb.
static func _each(way: PackedVector3Array, what: Callable) -> void:
	var long := length(way)
	var many := clampi(roundi(long / FairyLights.GAP), 2, 26)
	var gone := 0.0
	var i := 0
	for n in many:
		var want := long * (n + 0.5) / many
		while i < way.size() - 2 and gone + way[i].distance_to(way[i + 1]) < want:
			gone += way[i].distance_to(way[i + 1])
			i += 1
		var piece := way[i + 1] - way[i]
		what.call(n, way[i] + piece.normalized() * (want - gone), atan2(-piece.z, piece.x) if Vector2(piece.x, piece.z).length() > 0.01 else 0.0)


static func _look_of(cabin: Cabin, room: Cabin.Room) -> Array:
	var to := FairyLights.reach(room.data)
	var shape := clampi(int(room.data.get("shape", 0)), 0, 2)
	var key := hash([cabin.plan.round, room.pos, to, shape])
	if not _made.has(key):
		if _made.size() > 60:
			_made.clear()
		var way := path(cabin.plan.round, room.pos, to)
		var parts: Array = [way]
		for part: Callable in [wire.bind(way, follows(way, to)), bulbs.bind(way, shape), bulbs.bind(way, shape, true)]:
			var s := Soft.new()
			part.call(s)
			parts.append(s.commit())
		_made[key] = parts
	return _made[key]


static func follows(way: PackedVector3Array, to: Vector3) -> bool:
	return way.size() % 9 == 1 and way[way.size() / 2].distance_to(way[0] + FairyLights.point(to, 0.5)) > 0.02


## Called by the cabin for every string.
static func draw(cabin: Cabin, room: Cabin.Room, solid: Cabin.Merge, glow: Cabin.Merge) -> void:
	var parts := _look_of(cabin, room)
	solid.add(parts[1], Transform3D.IDENTITY)
	if not room.data.get("on", true):
		solid.add(parts[3], Transform3D.IDENTITY)
		return
	glow.add(parts[2], Transform3D.IDENTITY)
	if cabin._lights.size() < Cabin.MOST_LIGHTS:
		var way: PackedVector3Array = parts[0]
		var middle := way[way.size() / 2]
		# Well off the round wall, or it makes one bright spot there.
		var off := 0.55 if cabin.plan.round else 1.0
		cabin._shine([middle * Vector3(off, 1.0, off) + Vector3.DOWN * 0.12, Color("ffcf90"), clampf(2.4 + length(way) * 0.42, 3.0, 5.6), 0.95], true)


## How far away a look meets the string, -1 for not at all.
static func ray(cabin: Cabin, room: Cabin.Room, from: Vector3, look: Vector3) -> float:
	var way: PackedVector3Array = _look_of(cabin, room)[0]
	var best := -1.0
	for i in range(0, way.size() - 1, 2):
		var two := Geometry3D.get_closest_points_between_segments(from, from + look * ARM, way[i] + Vector3.DOWN * 0.04, way[mini(i + 2, way.size() - 1)] + Vector3.DOWN * 0.04)
		var far := two[0].distance_to(from)
		if two[0].distance_to(two[1]) < 0.075 and (best < 0.0 or far < best):
			best = far
	return best


# ------------------------------------------------------------------ hanging one

## The hammer is set to fairy lights. The same keys as in FairyLights.hands.
static func hands(h: Hands, ship: Ship, aimed: Cabin.Room, from: Vector3, look: Vector3) -> bool:
	var p := h.player
	var gifts := p.world.together.gifts
	if FairyLights.from.get("ship", 0) != ship.id:
		FairyLights.from = {}
	if Controls.tapped("pick_piece"):
		FairyLights.from = {}
		h.wants_panel.emit("build", 0)
		return true
	if Controls.tapped("take_down"):
		if not FairyLights.from.is_empty():
			FairyLights.from = {}
		elif aimed == null:
			h._say("Look at the piece you want gone")
		else:
			ship.yard.order(ship.id, "unroom", {"piece": aimed.id})
			p.swing()
		return true
	if Controls.tapped("turn"):
		FairyLights.shape = (FairyLights.shape + 1) % FairyLights.SHAPES.size()
		Sfx.play("click", -12.0, 1.2)
	var shape := FairyLights.shape
	var name_ := (FairyLights.SHAPES[shape] as String).capitalize()
	var at := look_for(ship.cabin, from, look)
	var why := "" if at.is_finite() else NOWHERE
	if FairyLights.from.is_empty():
		h.prompt = why if why else "LMB  Hang one end here"
		h.keys = "LMB  One end    R  %s    RMB  Pieces    X  Take away" % name_
		if Controls.tapped("reel"):
			if why:
				h._say(why)
			else:
				FairyLights.from = {"at": at, "ship": ship.id}
				Sfx.play("click", -6.0)
		return true
	var a: Vector3 = FairyLights.from.at
	var to := (at if at.is_finite() else from + look * 2.0) - a
	if why.is_empty():
		why = why_not(ship.cabin, a, to)
	h.prompt = why if why else "LMB  Hang the other end here"
	h.keys = "LMB  The other end    R  %s    X  Let go" % name_
	if to.length() > 0.1:
		var s := Soft.new()
		var way := path(ship.cabin.plan.round, a, to)
		wire(s, way, follows(way, to))
		bulbs(s, way, shape)
		gifts.string_shape(s.commit(), ship._body.global_transform, why.is_empty())
	if Controls.tapped("reel"):
		if why.is_empty():
			why = ship.yard.buy(ship.id, "room", Base.price(KIND, 0), {"kind": KIND, "pos": a, "to": to, "shape": shape})
		if why:
			h._say(why)
			Sfx.play("tick", -4.0, 0.6)
		else:
			p.swing()
			Sfx.play("build", -7.0)
			FairyLights.from = {}
	return true


## Why it can't hang like that, the same on the host. What it costs and how full the ship is, Cabin knows.
static func why_not(cabin: Cabin, a: Vector3, to: Vector3) -> String:
	if not a.is_finite() or not to.is_finite() or a.length() > 9.0 or to.length() > 12.0 or not holds(cabin, a) or not holds(cabin, a + to):
		return "Nothing holds it there"
	if to.length() < FairyLights.SHORTEST:
		return "A little further apart"
	if length(path(cabin.plan.round, a, to)) > FairyLights.LONGEST + 0.6:
		return "The string is too short for that"
	return ""


## On the host: what goes with a new one, or a String that says why not.
static func fresh(cabin: Cabin, a: Vector3, request: Dictionary, feet: Vector3) -> Variant:
	var to: Variant = request.get("to")
	var shape: Variant = request.get("shape", 0)
	if to is not Vector3 or shape is not int:
		return "Nothing holds it there"
	var why := why_not(cabin, a, to)
	if why.is_empty() and minf(feet.distance_to(a), feet.distance_to(a + to)) > Cabin.REACH + 1.0:
		why = "Too far away"
	return why if why else {"to": to, "shape": clampi(shape, 0, 2), "on": true}


## On the host, after something was built or taken away: strings that hang on nothing now come down,
## into the same pack. Returns what they were made of.
static func fallen(cabin: Cabin) -> Dictionary:
	var back := {}
	for room: Cabin.Room in cabin.rooms.values():
		if room.kind != KIND or holds(cabin, room.pos) and holds(cabin, room.pos + FairyLights.reach(room.data)):
			continue
		var cost: Variant = room.data.get("build_cost", Pieces.cost_of(KIND, 0))
		for item: String in cost if cost is Dictionary else {}:
			back[item] = int(back.get(item, 0)) + int(cost[item])
		cabin.remove(room.id)
	return back


static func use(h: Hands, ship: Ship, room: Cabin.Room, go: bool) -> bool:
	h.prompt = "E  Put them out" if room.data.get("on", true) else "E  Light them"
	if go:
		ship.yard.order(ship.id, "cabin", {"piece": room.id, "what": "toggle"})
		Sfx.play("click", -9.0, 1.1)
	return true
