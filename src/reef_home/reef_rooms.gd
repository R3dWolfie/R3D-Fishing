class_name ReefRooms
## Which rooms open to which, where they may stand, and their solid parts.

enum Join { WALL, WIDE, PORT, DOOR, WINDOW, CHUTE }

const SINK := 1.2                # how far the sand may stand up beside a room set into it
const UP := Vector3i(0, 1, 0)
const NO_DOOR := -1              # none needed
const NO_ROOM := -2              # one needed, and no side for it


## The cells a piece takes in the room layer. A dome has nine and the air above them.
static func cells(kind: String, c: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = [c]
	if kind == ReefHome.DOME:
		out.clear()
		for l in 2:
			for x in range(-1, 2):
				for z in range(-1, 2):
					out.append(c + Vector3i(x, l, z))
	return out


static func kind_at(base: Base, c: Vector3i) -> String:
	return base.rooms.get(c, "")


## What happens at one side of a glass room.
static func join(base: Base, c: Vector3i, d: int) -> Join:
	var n := c + Pieces.DIRS[d]
	var mine := kind_at(base, c)
	var other := kind_at(base, n)
	if other.is_empty():
		match base.kind_in(Base.edge_key(c, d)):
			ReefHome.DOOR: return Join.DOOR
			ReefHome.WINDOW: return Join.WINDOW
			ReefHome.CHUTE: return Join.CHUTE
		return Join.WALL
	if ReefHome.TUNNEL in [mine, other]:
		return Join.WIDE if mine == other else Join.PORT
	if mine == ReefHome.DOME and other == ReefHome.DOME and base.slots.get(Base.key(c, 1)) == base.slots.get(Base.key(n, 1)):
		return Join.WIDE
	return Join.PORT if mine == ReefHome.DOME or other == ReefHome.DOME else Join.WIDE


## Is there a round way through the floor of this cell, made by a hatch or a ladder?
static func way_down(base: Base, c: Vector3i) -> bool:
	return base.has_hatch(c) or laddered(base, c)


## A pod put on top of another, or under one, with nothing beside it, brought a ladder.
static func laddered(base: Base, c: Vector3i) -> bool:
	return base.is_room(c) and base.is_room(c - UP) and (_rungs_of(base, c) & 1 or _rungs_of(base, c - UP) & 2)


## In the hole of a tower, somewhere along its ladder?
static func on_ladder(base: Base, at: Vector3) -> bool:
	var c := Pieces.cell_of(at + Vector3.UP * 0.4)
	var middle := Pieces.center(c)
	return Vector2(at.x - middle.x, at.z - middle.z).length() < ReefShape.HOLE and (laddered(base, c) or laddered(base, c + UP))


## Bit 0: a ladder down from this room, bit 1: one up.
static func _rungs_of(base: Base, c: Vector3i) -> int:
	var p := base.piece_in(Base.key(c, 1))
	return int(p.data.get("ladder", 0)) if p != null and p.kind == ReefHome.POD else 0


static func way_up(base: Base, c: Vector3i) -> bool:
	if base.is_room(c + UP):
		return way_down(base, c + UP)
	return base.kind_in(Base.key(c + UP, 0)) == "hatch"


## Does such a ladder join this cell to the one over it?
static func _rungs(base: Base, c: Vector3i) -> bool:
	return laddered(base, c + UP) and not base.has_hatch(c + UP)


## [lowest floor, highest floor, the way you step off] of the ladder through this cell. It
## stands against a side that's closed on every storey, out of the way of whoever walks by.
static func ladder_run(base: Base, c: Vector3i) -> Array:
	var low := c
	while _rungs(base, low - UP):
		low -= UP
	var top := c
	while _rungs(base, top):
		top += UP
	var p := base.piece_in(Base.key(top, 1))
	var dir := p.dir if p != null else 0
	for turn: int in [0, 2, 1, 3]:
		var free := true
		for l in range(low.y, top.y + 1):
			free = free and join(base, Vector3i(low.x, l, low.z), (dir + turn) % 4) == Join.WALL
		if free:
			return [low, top, (dir + turn) % 4]
	return [low, top, dir]


## Rooms of the towers beside a piece: their ladders may have to move to another side.
static func towers_at(base: Base, p: Base.Piece) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for cell in cells(p.kind, p.cell):
		for step: Vector3i in [Vector3i.ZERO, Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD, UP, -UP]:
			var c := cell + step
			if c in out or not (_rungs(base, c) or _rungs(base, c - UP)):
				continue
			var run := ladder_run(base, c)
			for l in range(run[0].y, run[1].y + 1):
				out.append(Vector3i(c.x, l, c.z))
	return out


static func ladders(base: Base, c: Vector3i, out: Array) -> void:
	var seen := {}
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for dl in range(-1, 2):
				var k := c + Vector3i(dx, dl, dz)
				if not _rungs(base, k):
					continue
				var run := ladder_run(base, k)
				if seen.has(run[0]):
					continue
				seen[run[0]] = true
				var at := Pieces.center(run[1])
				var inward := Vector3(Pieces.DIRS[run[2]])
				out.append([Vector2(at.x + inward.x * 0.35, at.z + inward.z * 0.35), at.y, inward, Pieces.level_y(run[0].y)])


# ------------------------------------------------------------------ where they may stand

## Slots of a dome hold on to each other for nothing.
static func links(base: Base, c: Vector3i, out: Array) -> void:
	var id: int = base.slots.get(Base.key(c, 1), 0)
	for step: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD, UP, -UP]:
		var k := Base.key(c + step, 1)
		if base.slots.get(k, 0) == id:
			out.append([k, 0])


static func why_not(base: Base, kind: String, c: Vector3i) -> String:
	var whole := cells(kind, c)
	var big := whole.size() > 1
	if c.y > -1:
		return "Pods go under water"
	if c.y < ReefHome.LOWEST:
		return "As deep as the sea goes"
	for cell in whole:
		if base.slots.has(Base.key(cell, 1)):
			return "Something is already there" if not big else "A dome needs three by three free cells"
		var at := Pieces.center(cell)
		if base.piece_in(Base.key(cell - UP, 1)) != null and base.kind_in(Base.key(cell - UP, 1)) == ReefHome.DOME and not base.is_room(cell - UP):
			return "The dome is round on top. Build beside it"
		if kind_at(base, cell - UP) == ReefHome.TUNNEL:
			return "The tunnel is round on top. Build beside it"
		if cell.y > c.y:
			if base.slots.has(Base.key(cell, 0)) or base.slots.has(Base.key(cell + UP, 0)) or base.is_room(cell + UP):
				return "A dome is two storeys high. Leave the sea over it free"
			continue
		if Pieces.role(base.kind_in(Base.key(cell, 0))) == "floor":
			return "Something is already there"
		if base.kind_in(Base.key(cell + UP, 0)) == ShipDock.POOL:
			return "Leave the water under the pool open"
		if not base.is_wet(at + Vector3(0, 0.4, 0)):
			return "Pods go under water"
		if base.world.isles.blocks(at - Vector3.UP * 0.14, Vector3(3, 2.5, 3)):
			return "Leave room for the islander"
		if base.world.reef.blocks_build(at - Vector3.UP * 0.14, Vector3(3, 2.5, 3), 0.0):
			return "The rock is in the way"
		if base.world.deep._in_a_chimney(at, 2.3) and at.y < base.world.terrain.height(at.x, at.z) + 9.0:
			return "Too close to a smoker"
		for i in base.world.goal._nodes.size():
			if base.world.goal._nodes[i].visible and at.distance_to(base.world.goal._nodes[i].position) < 4.5:
				return "Leave room round the lens piece"
		if base.world.caves.is_inside(at + Vector3.UP):
			for x: float in [-1.4, 0.0, 1.4]:
				for z: float in [-1.4, 0.0, 1.4]:
					if base.world.ground_at(at + Vector3(x, 1.0, z)) > at.y + 0.05:
						return "The rock is in the way. Look a little higher"
		elif base._ground_max(at, 1.2) > at.y + SINK:          # up to there the sand gives way
			return "The sea floor is in the way. Look a little higher"
		for d in 4:
			var edge := base.kind_in(Base.edge_key(cell, d))
			if edge in ReefHome.SKINS and edge != ReefHome.DOOR:
				return "Take the %s off that side first" % Pieces.LIST[edge].name.to_lower()
			if base.kind_in(Base.edge_key(cell + Pieces.DIRS[d], d)) == ReefHome.CHUTE:
				return "A splash chute comes out here"
	if kind == ReefHome.TUNNEL:
		var no := Tunnel.why_not(base, c)
		if no:
			return no
	return _in_the_way(base, whole)


## What stands on the sea floor or floats here already. A room went right through a lantern, a
## leaf's line, the way of the bell or a submarine that was waiting there.
static func _in_the_way(base: Base, whole: Array[Vector3i]) -> String:
	var low := Pieces.level_y(whole[0].y) - 0.14
	var half := Vector3(1.4, 0, 1.4)
	for p: Base.Piece in base.pieces.values():
		var info: Dictionary = Pieces.LIST[p.kind]
		if info.slot != "free" or p.pos.y > 1.5:
			continue
		var top := p.pos.y + Base.size_of(p.kind, p.data).y
		var line := 0.0                    # how far round its middle something goes on upwards
		if p.kind == ReefHome.LIFT:
			top = 2.0
			line = 0.9
		elif p.kind == SeaPower.LEAF:
			top = SeaPower.leaf_at(p.pos).y
			line = 0.2
		if top < low + 0.2:
			continue
		for cell in whole:
			var at := Pieces.center(cell)
			if absf(p.pos.x - at.x) > 4.0 or absf(p.pos.z - at.z) > 4.0 or p.pos.y > at.y + Pieces.LEVEL - 0.2 or top < at.y + 0.06:
				continue
			if line > 0.0 and absf(p.pos.x - at.x) < 1.5 + line and absf(p.pos.z - at.z) < 1.5 + line:
				return "The bell comes up here" if p.kind == ReefHome.LIFT else "The line of a sun leaf runs here"
			if p.pos.y + Base.size_of(p.kind, p.data).y > at.y + 0.06 and Base._overlap(at, 0.0, half, p.pos, p.yaw, Base.size_of(p.kind, p.data) * 0.5):
				return "The %s is in the way" % str(info.name).to_lower()
	for ship: Ship in base.world.shipyard.ships.values():
		if ship.berth != Ship.Berth.FREE:
			continue
		var hull: Vector3 = ship.spec.hull if ship.spec.has("hull") else Vector3(1.2, 1.5, 0)
		for cell in whole:
			var to := ship.global_position - Pieces.center(cell)
			if absf(to.x) < 1.5 + hull.x and absf(to.z) < 1.5 + hull.x and to.y > -hull.y and to.y < Pieces.LEVEL:
				return "%s is in the way" % ship.title
	return ""


# ------------------------------------------------------------------ the way in comes along

## Every home has a way in. A room that starts one brings a sea door, and a door that's in
## the way of a new room moves to the outside of it.
static func door_side(base: Base, kind: String, c: Vector3i, dir: int) -> int:
	if doors_in_the_way(base, kind, c).is_empty() and _joined(base, kind, c):
		return NO_DOOR
	for turn: int in [0, 2, 1, 3]:
		var d := (dir + turn) % 4
		var room := c + (Pieces.DIRS[d] if kind == ReefHome.DOME else Vector3i.ZERO)
		if not base.is_room(room + Pieces.DIRS[d]) and base.kind_in(Base.edge_key(room, d)).is_empty() and why_side(base, ReefHome.DOOR, room, d).is_empty():
			return d
	return NO_ROOM


static func doors_in_the_way(base: Base, kind: String, c: Vector3i) -> Array[Base.Piece]:
	var out: Array[Base.Piece] = []
	for cell in cells(kind, c):
		for d in 4:
			var p := base.piece_in(Base.edge_key(cell, d))
			if p != null and p.kind == ReefHome.DOOR and p not in out:
				out.append(p)
	return out


## Can you walk into a new room here from one that has a way in?
static func _joined(base: Base, kind: String, c: Vector3i) -> bool:
	for cell in cells(kind, c):
		if cell.y != c.y:
			continue
		for d in 4:
			if base.is_room(cell + Pieces.DIRS[d]) and base.reef.can_get_in(cell + Pieces.DIRS[d]):
				return true
	var rungs := ladder_for(base, kind, c)
	return (rungs & 1 or base.has_hatch(c)) and base.reef.can_get_in(c - UP) or rungs & 2 and base.reef.can_get_in(c + UP)


## A pod with others over or under it but none beside it needs a way up or down.
static func ladder_for(base: Base, kind: String, c: Vector3i) -> int:
	if kind != ReefHome.POD:
		return 0
	for d in 4:
		if base.is_room(c + Pieces.DIRS[d]):
			return 0
	var out := 0
	if kind_at(base, c - UP) == ReefHome.POD and not base.has_hatch(c) and base.reef.free_middle(c - UP):
		out |= 1
	if kind_at(base, c + UP) in ReefHome.GLASS and base.kind_in(Base.key(c + UP, 0)).is_empty() and base.reef.free_middle(c + UP):
		out |= 2
	return out


## On the host, once the room stands: the doors that made way, or a new one that came with it.
static func hang_door(base: Base, kind: String, c: Vector3i, side: int, moved: Array[Base.Piece]) -> void:
	var data := {"build_cost": {}}             # came for nothing, so nothing comes back for it
	if not moved.is_empty():
		data = moved[0].data
	_put_door(base, c + (Pieces.DIRS[side] if kind == ReefHome.DOME else Vector3i.ZERO), side, data)


static func _put_door(base: Base, room: Vector3i, side: int, data: Dictionary) -> void:
	base._add.rpc(base._next_id, ReefHome.DOOR, room, side, Vector3.ZERO, 0.0, data, true)


## A room goes and takes its sea doors along. When the rooms beside it would be shut in, one
## of the doors goes there. What's left over is for the pack.
static func took_down(base: Base, kind: String, c: Vector3i, doors: Array[Base.Piece]) -> Array[Base.Piece]:
	if doors.is_empty():
		return doors
	for cell in cells(kind, c):
		for d in 4:
			var n := cell + Pieces.DIRS[d]
			if base.is_room(n) and not base.reef.can_get_in(n) and why_side(base, ReefHome.DOOR, n, (d + 2) % 4).is_empty():
				_put_door(base, n, (d + 2) % 4, doors[0].data)
				return doors.slice(1)
	return doors


## Sea doors and bubble windows go in a side of a glass room with the sea behind it.
static func why_skin(base: Base, kind: String, k: Vector4i) -> String:
	var a := Vector3i(k.x, k.y, k.z)
	var b := a + (Vector3i(1, 0, 0) if k.w == 2 else Vector3i(0, 0, 1))
	var one := kind_at(base, a) in ReefHome.GLASS
	var two := kind_at(base, b) in ReefHome.GLASS
	if not one and not two:
		return "Goes in the side of a room under water"
	if base.is_room(a) and base.is_room(b):
		return "Goes in a side with the sea behind it"
	return why_side(base, kind, a if one else b, (0 if k.w == 2 else 1) if one else (2 if k.w == 2 else 3))


## Is there sea enough outside this side of a room?
static func why_side(base: Base, kind: String, room: Vector3i, d: int) -> String:
	var out := Pieces.center(room) + Vector3(Pieces.DIRS[d]) * 2.4
	if base.world.is_rock(out + Vector3.UP * (1.0 if kind == ReefHome.WINDOW else 0.9)):
		return "The sea floor is in the way out there"
	if not base.is_wet(out + Vector3.UP * 0.3):
		return "%ss need the sea outside" % Pieces.LIST[kind].name
	if kind == ReefHome.CHUTE:
		var way := Vector3(Pieces.DIRS[d])
		var from := Pieces.center(room) + way * 1.5
		for far: float in [1.5, 3.0, 4.6, 6.0]:
			if base.world.is_rock(from + way * far + Vector3.UP * (-0.45 if far < 5.0 else 0.0)):
				return "Needs open sea in front of it"
		for n in [1, 2]:
			if base.slots.has(Base.key(room + Pieces.DIRS[d] * n, 1)) or base.slots.has(Base.key(room + Pieces.DIRS[d] * n, 0)):
				return "Needs open sea in front of it"
	return ""


## Furniture has to fit under the curve of a dome.
static func inside(base: Base, pos: Vector3, yaw: float, half: Vector3) -> bool:
	var c := Pieces.cell_of(pos + Vector3(0, 0.2, 0))
	if kind_at(base, c) != ReefHome.DOME:
		return true
	var turn := Basis(Vector3.UP, yaw)
	var dome := base.piece_in(Base.key(c, 1))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p := pos + turn * Vector3(corner.x * half.x, 0, corner.y * half.z) * 0.92
		if not ReefShape.in_dome(p - Pieces.center(dome.cell) + Vector3.UP * 0.3):
			return false
	return true


## Is this point in the air of a room? A dome fills its cells only as far as its glass.
static func holds(base: Base, c: Vector3i, p: Vector3) -> bool:
	var dome := base.piece_in(Base.key(c, 1))
	if dome == null or dome.kind != ReefHome.DOME or ReefShape.in_dome(p - Pieces.center(dome.cell)):
		return true
	if c.y != dome.cell.y:
		return false
	# In a round opening, between the curve of the dome and the edge of its cell.
	var off := p - Pieces.center(c)
	for d in 4:
		var way := Vector3(Pieces.DIRS[d])
		if off.dot(way) > 0.0 and absf(off.dot(way.cross(Vector3.UP))) < ReefShape.HALF and join(base, c, d) not in [Join.WALL, Join.WIDE]:
			return true
	return false


# ------------------------------------------------------------------ building them

static func _pod_at(base: Base, c: Vector3i) -> bool:
	return kind_at(base, c) in [ReefHome.POD, "dug"]


static func _low(base: Base, c: Vector3i) -> bool:
	return kind_at(base, c) == "dug" or base.is_room(c + UP) or base.slots.has(Base.key(c + UP, 0))


## Two pods either side of a pod that turns a corner, with plain walls facing the gap:
## their skin runs round the corner in one curve.
static func _filled(base: Base, c: Vector3i, d: int) -> bool:
	var e := (d + 1) % 4
	var one := c + Pieces.DIRS[d]
	var two := c + Pieces.DIRS[e]
	return kind_at(base, c) == ReefHome.POD and kind_at(base, one) == ReefHome.POD and kind_at(base, two) == ReefHome.POD \
		and not base.is_room(one + Pieces.DIRS[e]) and join(base, one, e) == Join.WALL and join(base, two, d) == Join.WALL


static func shape_of(base: Base, c: Vector3i) -> ReefShape.Pod:
	var pod := ReefShape.Pod.new()
	for d in 4:
		var one := c + Pieces.DIRS[d]
		if join(base, c, d) == Join.WIDE:
			pod.open |= 1 << d
			if _low(base, one):
				pod.low |= 1 << d
	for d in 4:
		var e := (d + 1) % 4
		var past := c + Pieces.DIRS[d] + Pieces.DIRS[e]
		if pod.has(d) and pod.has(e):
			if _pod_at(base, past):
				pod.open |= 16 << d
				if _low(base, past):
					pod.low |= 16 << d
				elif (pod.low >> d & 1) == 0 and (pod.low >> e & 1) == 0:
					pod.lift |= 1 << d
			elif _filled(base, c, d):
				pod.fill |= 1 << d
		elif not pod.has(d):
			if pod.has(d + 3) and _filled(base, c + Pieces.DIRS[(d + 3) % 4], d):
				pod.ends |= 1 << d
			if pod.has(e) and _filled(base, c + Pieces.DIRS[e], (d + 3) % 4):
				pod.ends |= 16 << d
	var above := base.is_room(c + UP) or base.slots.has(Base.key(c + UP, 0))
	if above:
		pod.low |= 256
		pod.lift = 0
		pod.hole = way_up(base, c)
	var plane := base.kind_in(Base.key(c, 0))
	pod.square = plane == ShipDock.POOL or plane == "glass_floor"
	pod.tight = base.reef.corners(c)
	return pod


## One in every few pods of a hall carries the lamp and the column for the ones round it.
static func leads(base: Base, c: Vector3i) -> bool:
	if posmod(c.x, 2) == 0 and posmod(c.z, 2) == 0:
		return true
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var n := c + Vector3i(dx, 0, dz)
			if posmod(n.x, 2) == 0 and posmod(n.z, 2) == 0 and kind_at(base, n) == ReefHome.POD:
				return false
	if posmod(c.x + c.z, 2) == 0:
		return true
	for way: Vector3i in Pieces.DIRS:
		if kind_at(base, c + way) == ReefHome.POD:
			return false
	return true


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var tier := ReefHome.tier(p.cell.y)
	p.parts["shell"] = []
	match p.kind:
		ReefHome.POD: _pod(base, p, root, body, tier)
		ReefHome.DOME: _dome(base, p, root, body, tier)
		ReefHome.TUNNEL: Tunnel.furnish(base, p, root, body, tier)
	ReefPit.dig(base, p, root)
	base.reef.shells(p)


## Rooms are drawn in batches: this only notes which shape goes where.
static func _part(p: Base.Piece, mesh: ArrayMesh, at := Transform3D.IDENTITY, ports := -1, dome := false, painted := true) -> void:
	if mesh != null:
		p.parts.shell.append([mesh, at, ports, dome, painted])


## The same for stones and ladders, which no brush reaches.
static func _bare(p: Base.Piece, mesh: ArrayMesh, at: Transform3D) -> void:
	_part(p, mesh, at, -1, false, false)


## For doors, windows and things that stand by themselves.
static func _shell(base: Base, root: Node3D, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := base._mesh(root, mesh, ReefLooks.solid())
	mi.set_meta("reef_shell", true)
	return mi


static func _pane(base: Base, root: Node3D, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := base._mesh(root, mesh, ReefLooks.glass())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _light(base: Base, p: Base.Piece, root: Node3D, at: Vector3, reach: float, energy: float) -> void:
	if Net.dedicated:
		return
	var light := base._glow(root, at, Color("ffd998"), reach, energy * base.reef.glow(p.id))
	light.light_cull_mask &= ~ReefPit.LAYER
	light.distance_fade_begin = 52.0
	light.distance_fade_length = 18.0
	light.set_meta("full", energy)
	p.parts.get_or_add("reef_lights", []).append(light)


static func _pod(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D, tier: int) -> void:
	var c := p.cell
	var pod := shape_of(base, c)
	var above := pod.covered()
	var down := way_down(base, c)
	var mask := pod.open & 15
	var walls := 0
	var ports := 0
	for d in 4:
		var turn := Pieces.dir_basis(d)
		var how := join(base, c, d)
		if how == Join.WALL:
			base._block(body, turn * Vector3(0, 1.25, -1.46), Vector3(3, 2.5, 0.12), turn)
		elif how != Join.WIDE:
			ports |= 1 << d
			mask |= 1 << d
			_jambs(base, body, turn, 0.12)
			if how == Join.PORT:
				_part(p, ReefLooks.collar(tier), Transform3D(turn, turn * Vector3(0, 0, -1.5)))
		elif Pieces.role(base.kind_in(Base.edge_key(c, d))) in ["wall", "window", "door"]:
			walls |= 1 << d
	for d in 4:
		var one := Pieces.DIRS[d]
		var two := Pieces.DIRS[(d + 1) % 4]
		if base.is_room(c + one) and base.is_room(c + two) and base.is_room(c + one + two):
			mask |= 64 << d
		elif base.is_room(c + one) and base.is_room(c + two):
			base._block(body, (Vector3(one) + Vector3(two)) * 1.42 + Vector3(0, 1.25, 0), Vector3(0.2, 2.5, 0.2))
	if above:
		mask |= 16
	else:
		var high := pod.roof(Vector2.ZERO) - 2.5
		base._block(body, Vector3(0, 2.5 + high * 0.5, 0), Vector3(3, high, 3))
	var plane := base.piece_in(Base.key(c, 0))
	var gone := 0
	if plane != null:
		gone = 1 if plane.kind == "hatch" else 2
	elif down:
		gone = 1
		_holed_floor(base, body)
	else:
		base._block(body, Vector3(0, -0.08, 0), Vector3(3, 0.16, 3))
	if gone > 0:
		mask |= 32
	p.parts["paper_shape"] = 0            # a carpet is cut to the same corners
	for d in 4:
		if not pod.has(d) and not pod.has(d + 1) and not pod.square:
			p.parts["paper_shape"] |= (1 << d) | ((16 << d) if pod.tight >> d & 1 else 0)
	p.parts["room_shell"] = mask
	p.parts["tight"] = pod.tight
	p.parts["curve"] = pod.key()
	var lead := leads(base, c)
	_part(p, ReefLooks.pod_glass(pod), Transform3D.IDENTITY, ports)
	_part(p, ReefLooks.pod_frame(pod, tier, walls, lead))
	var middle: bool = lead and [0, 1, 1, 2, 1, 2, 2, 3, 1, 2, 2, 3, 2, 3, 3, 4][pod.lift] >= 3
	_part(p, ReefLooks.pod_floor(pod, gone, base.is_room(c - UP), tier, middle))
	if middle:
		p.parts["mobile"] = [Vector3(0, pod.roof(Vector2.ZERO) - 0.25, 0), 1.0]
	else:
		p.parts.erase("mobile")
	if _rungs(base, c):
		_rung(base, p, c)
	if laddered(base, c) and plane == null:
		_part(p, ReefLooks.hole_rim(tier))
	if c.y == -1 and not above:
		_part(p, ReefLooks.surface_ring(pod))
		if lead:
			_part(p, ReefLooks.top_hatch(pod.roof(Vector2.ZERO)))
			p.parts["lid"] = pod.roof(Vector2.ZERO)
	elif c.y == -1 and not _pod_at(base, c + UP):
		_part(p, ReefLooks.surface_ring(pod))
	if gone > 0:
		_legs(base, p, [Vector2(-1.12, -1.12), Vector2(1.12, -1.12), Vector2(-1.12, 1.12), Vector2(1.12, 1.12)] if not (pod.open & 15) else [Vector2(1.2, 1.2), Vector2(-1.2, -1.2)])
	elif lead:
		_column(base, p, Vector2.ZERO, 1.0)
	_banks(base, p)
	if lead:
		var hall := (pod.open & 15) != 0
		# Under another room the light hangs lower, or it bleaches the ceiling.
		_light(base, p, root, Vector3(0, 1.4 if above else 1.95, 0), 8.6 if hall else 5.6, (0.9 if above else 1.45) if hall else 1.05)


## The posts either side of a round opening.
static func _jambs(base: Base, body: StaticBody3D, turn: Basis, thick: float) -> void:
	var wide := 1.5 - ReefShape.WALK
	for s: float in [-1.0, 1.0]:
		base._block(body, turn * Vector3(s * (1.5 - wide * 0.5), 1.25, -1.52 + thick * 0.5), Vector3(wide, 2.5, thick), turn)


static func _holed_floor(base: Base, body: StaticBody3D) -> void:
	var rim := 1.5 - Pieces.HOLE
	for s: float in [-1.0, 1.0]:
		base._block(body, Vector3(s * (Pieces.HOLE + rim * 0.5), -0.08, 0), Vector3(rim, 0.16, 3))
		base._block(body, Vector3(0, -0.08, s * (Pieces.HOLE + rim * 0.5)), Vector3(Pieces.HOLE * 2, 0.16, rim))


static func _rung(base: Base, p: Base.Piece, c: Vector3i) -> void:
	var run := ladder_run(base, c)
	var turn := Pieces.dir_basis(run[2])
	var top: bool = run[1] == c + UP
	_bare(p, ReefLooks.ladder(Pieces.LEVEL + (0.55 if top else 0.0)), Transform3D(turn, turn * Vector3(0, 0, -0.62)))


static func _dome(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D, tier: int) -> void:
	var ports := 0
	var gone := 0
	var gaps: Array = []              # [side, middle along it, whether the other side of that corner is open too]
	var corners := 0                  # bit d: a way out at the corner after side d
	for x in range(-1, 2):
		for z in range(-1, 2):
			var c := p.cell + Vector3i(x, 0, z)
			var off := Vector3(x, 0, z) * Pieces.CELL
			var plane := base.piece_in(Base.key(c, 0))
			if plane != null or way_down(base, c):
				gone |= 1 << ((x + 1) + (z + 1) * 3)
				if plane == null or plane.kind == "hatch":
					_part(p, _hole_tile(tier), Transform3D(Basis.IDENTITY, off))
				if plane == null:
					for s: float in [-1.0, 1.0]:
						var rim := 1.5 - Pieces.HOLE
						base._block(body, off + Vector3(s * (Pieces.HOLE + rim * 0.5), -0.08, 0), Vector3(rim, 0.16, 3))
						base._block(body, off + Vector3(0, -0.08, s * (Pieces.HOLE + rim * 0.5)), Vector3(Pieces.HOLE * 2, 0.16, rim))
			elif x == 0 or z == 0:
				base._block(body, off + Vector3(0, -0.08, 0), Vector3(3, 0.16, 3))
			else:
				_corner_floor(body, off, x, z)
			for d in 4:
				var how := join(base, c, d)
				if how in [Join.WALL, Join.WIDE]:
					continue
				var along := z if d % 2 == 0 else x
				ports |= 1 << (d * 3 + along + 1)
				var both := false
				if along != 0:
					var e := (d + 1) % 4 if Pieces.DIRS[(d + 1) % 4] == (Vector3i(0, 0, z) if d % 2 == 0 else Vector3i(x, 0, 0)) else (d + 3) % 4
					corners |= 1 << (d if e == (d + 1) % 4 else e)
					both = join(base, c, e) not in [Join.WALL, Join.WIDE]
				gaps.append([d, along * Pieces.CELL, both])
				var turn := Pieces.dir_basis(d)
				_part(p, _dome_collar(d, along, tier, both), Transform3D(turn, off + turn * Vector3(0, 0, -1.5)))
				if how == Join.PORT and kind_at(base, c + Pieces.DIRS[d]) == "dug":
					_part(p, ReefLooks.plate(), Transform3D(turn, off + turn * Vector3(0, 0, -1.54)))
	p.parts["room_shell"] = gone
	p.parts["paper_shape"] = gone
	var high := base.reef.balcony_in(p)
	p.parts["balcony"] = high
	if high:
		p.parts.erase("mobile")            # it would hang in people's faces
	else:
		p.parts["mobile"] = [Vector3(0, 3.68, 0), 1.7]
	_part(p, ReefLooks.dome_glass(), Transform3D.IDENTITY, ports, true)
	_part(p, ReefLooks.dome_frame(tier, corners, high))
	_part(p, ReefLooks.dome_floor(gone, tier))
	_dome_walls(base, body, gaps)
	if gone >> 4 & 1 == 0:
		_column(base, p, Vector2.ZERO, 2.0)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		if gone >> (int(corner.x + 1.0) + int(corner.y + 1.0) * 3) & 1 == 0:
			_column(base, p, corner * 2.75, 0.8)
	_light(base, p, root, Vector3(0, 4.3 if high else 3.4, 0), 10.5, 1.9)


static func _hole_tile(tier: int) -> ArrayMesh:
	return ReefLooks._once("hole%d" % tier, func(s: Soft) -> void:
		var ring := PackedVector2Array()
		for d in 4:
			var n := ReefShape.way(d)
			var along := ReefShape.way((d + 1) % 4)
			for t: float in [-1.0, -0.5, 0.0, 0.5]:
				ring.append(n * 1.5 + along * 1.5 * t)
		ReefLooks._round_boards(s, ring, ReefShape.HOLE))


static func _corner_floor(body: StaticBody3D, off: Vector3, x: int, z: int) -> void:
	var points := PackedVector3Array()
	for y: float in [0.0, -0.16]:
		points.append(off + Vector3(-1.5 * x, y, -1.5 * z))
		for i in 5:
			var px := (absf(off.x) - 1.5) + 0.7 * i
			points.append(Vector3(minf(px, 4.4) * x, y, maxf(1.5, ReefShape.dome_reach(minf(px, 4.4))) * z))
		points.append(Vector3(ReefShape.DOME * x, y, 1.5 * z))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)


## A ring that runs from the edge of the cell in to the curve of the dome. With a way out on
## `both` sides of a corner each stops where it meets the other, so they make one wide opening.
static func _dome_collar(d: int, along: int, tier: int, both := false) -> ArrayMesh:
	var inward := PackedFloat32Array()
	var way := ReefShape.way(d)
	var turn := Pieces.dir_basis(d)
	for i in 26:
		var a := TAU * i / 26.0
		var at := Vector3(cos(a), sin(a), 0) * ReefShape.TUBE + Vector3.UP * ReefShape.TUBE_Y
		var side := turn * Vector3(at.x, 0, 0) + Vector3(Pieces.DIRS[(d + 1) % 4]).abs() * along * Pieces.CELL
		var low := 0.0
		var high := 3.2
		for k in 9:
			var mid := (low + high) * 0.5
			var p := side + Vector3(way.x, 0, way.y) * (4.5 - mid) + Vector3.UP * maxf(at.y, 0.1)
			if ReefShape.in_dome(p):
				high = mid
			else:
				low = mid
		var out := side.dot(Vector3(Pieces.DIRS[(d + 1) % 4]).abs()) * along
		inward.append(minf(high + 0.05, 4.5 - out) if both else high + 0.05)
	return ReefLooks.collar(tier, inward, ",%d,%d,%s" % [d, along, both])


## Boxes round the foot of a dome with gaps at the openings, and its skin over them.
static func _dome_walls(base: Base, body: StaticBody3D, gaps: Array) -> void:
	var ring := ReefShape.dome_ring(ReefShape.DOME_WAIST)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		for part in 2:
			var p := a.lerp(b, part * 0.5)
			var q := a.lerp(b, part * 0.5 + 0.5)
			var mid := (p + q) * 0.5
			var free := false
			for gap: Array in gaps:
				var n := ReefShape.way(gap[0])
				var along := Vector2(absf(n.y), absf(n.x))
				free = free or (mid.dot(n) > 1.3 and absf(mid.dot(along) - float(gap[1])) < ReefShape.WALK)
			if free:
				continue
			var out := mid.normalized()
			base._block(body, Vector3(mid.x + out.x * 0.05, 1.2, mid.y + out.y * 0.05), Vector3(p.distance_to(q) + 0.12, 2.4, 0.14), Basis(Vector3.UP, -(q - p).angle()))
	for gap: Array in gaps:
		var turn := Pieces.dir_basis(gap[0])
		var side := Vector3(Pieces.DIRS[(int(gap[0]) + 1) % 4]).abs() * float(gap[1])
		for s: float in [-1.0, 1.0]:
			var x := s * (ReefShape.WALK + 0.09)
			var at := turn * Vector3(x, 0, 0) + side
			var along := absf(at.dot(side.normalized())) if side != Vector3.ZERO else absf(x)
			var start := ReefShape.dome_reach(minf(along, ReefShape.DOME)) if along < ReefShape.DOME else 1.5
			if gap[2] and along > absf(gap[1]):
				start = maxf(start, along)          # or it would stand across the other way out
			var long := 4.52 - start
			if long > 0.05:
				base._block(body, at + turn * Vector3(0, 1.2, -(start + 4.52) * 0.5), Vector3(0.18, 2.4, long), turn)
		if gap[1] != 0.0:
			base._block(body, side + turn * Vector3(0, 2.42, -3.7), Vector3(2.5, 0.16, 1.6), turn)
			base._block(body, side + turn * Vector3(0, -0.08, -3.75), Vector3(2.0 * ReefShape.WALK + 0.36, 0.16, 1.5), turn)      # the round floor ends before the cell does
	var faces := PackedVector3Array()
	var rows: Array = []
	for y: float in [2.3, 3.2, 4.05, 4.75, 5.15, 5.29]:
		rows.append([y, ReefShape.dome_ring(y)])
	for i in rows.size() - 1:
		var low: PackedVector2Array = rows[i][1]
		var high: PackedVector2Array = rows[i + 1][1]
		for j in range(0, low.size(), 2):
			var k := (j + 2) % low.size()
			var a := Vector3(low[j].x, rows[i][0], low[j].y)
			var b := Vector3(low[k].x, rows[i][0], low[k].y)
			var c := Vector3(high[k].x, rows[i + 1][0], high[k].y)
			var e := Vector3(high[j].x, rows[i + 1][0], high[j].y)
			faces.append_array([a, b, c, a, c, e])
	var skin := ConcavePolygonShape3D.new()
	skin.backface_collision = true
	skin.set_faces(faces)
	var col := CollisionShape3D.new()
	col.shape = skin
	body.add_child(col)


## What a group stands on: a stone column that opens under the floor, or a low cushion of
## stones where the sand is close. None where something below already carries it.
static func _column(base: Base, p: Base.Piece, spot: Vector2, size: float) -> void:
	var middle := Pieces.center(p.cell)
	var at := middle + Vector3(spot.x, 0, spot.y)
	var c := Pieces.cell_of(at + Vector3.UP * 0.2)
	if base.slots.has(Base.key(c - UP, 0)) or base.slots.has(Base.key(c - UP, 1)):
		return
	var ground := base.world.ground_at(Vector3(at.x, middle.y + 0.3, at.z))
	var tall := middle.y - ground
	if tall > Base.MAX_POD_LEG + 0.5:
		return                      # further up it hangs from its neighbours
	p.parts.get_or_add("feet", []).append([Vector3(at.x, ground, at.z), 1.25 * size])
	var under := 0.36 if size > 1.5 else 0.0          # below the belly of a dome
	if tall < 1.5 * size + under:
		var high := maxf(0.42, tall + 0.3 - under)
		_bare(p, ReefLooks.plinth(), Transform3D(Basis.from_scale(Vector3(size, high, size)), Vector3(spot.x, -under - 0.12, spot.y)))
		return
	_bare(p, ReefLooks.column_top(), Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(spot.x, -under + 0.02, spot.y)))
	var from := -under - 1.4 * size
	_bare(p, ReefLooks.column_stem(), Transform3D(Basis.from_scale(Vector3(size, maxf(0.05, tall + from + 0.2), size)), Vector3(spot.x, from, spot.y)))
	var lie := Basis.IDENTITY if base.world.caves.is_inside(at + Vector3.UP) else base.world.terrain.lean(at.x, at.z, 1.0)
	_bare(p, ReefLooks.column_foot(), Transform3D(lie * Basis.from_scale(Vector3.ONE * size), Vector3(spot.x, -tall, spot.y)))


## Round a way out through the floor there's only room for thin ones.
static func _legs(base: Base, p: Base.Piece, spots: Array) -> void:
	var middle := Pieces.center(p.cell)
	if base.slots.has(Base.key(p.cell - UP, 0)) or base.slots.has(Base.key(p.cell - UP, 1)):
		return
	for spot: Vector2 in spots:
		var ground := base.world.ground_at(Vector3(middle.x + spot.x, middle.y + 0.3, middle.z + spot.y))
		var tall := middle.y - ground
		if tall < 0.3 or tall > Base.MAX_POD_LEG + 0.5:
			continue
		p.parts.get_or_add("feet", []).append([Vector3(middle.x + spot.x, ground, middle.z + spot.y), 0.45])
		_bare(p, ReefLooks.leg(), Transform3D(Basis.from_scale(Vector3(1, maxf(0.1, tall - 0.1), 1)), Vector3(spot.x, -0.14, spot.y)))
		_bare(p, ReefLooks.foot(), Transform3D(Basis.IDENTITY, Vector3(spot.x, -tall, spot.y)))


## Set into a slope: a row of round stones along the glass keeps the sand out.
static func _banks(base: Base, p: Base.Piece) -> void:
	if not base.cleared.has(p.cell) and base._ground_max(Pieces.center(p.cell), 1.9) < Pieces.level_y(p.cell.y) + 0.1:
		return
	var middle := Pieces.center(p.cell)
	for d in 4:
		if join(base, p.cell, d) != Join.WALL:
			continue
		var turn := Pieces.dir_basis(d)
		for i in 5:
			var out := turn * Vector3(-1.2 + i * 0.6, 0, -1.78)
			var ground := base.world.terrain.height(middle.x + out.x, middle.z + out.z) - middle.y
			if ground < 0.12 or ground > SINK + 1.0 or base.world.caves.is_inside(middle + Vector3.UP):
				continue
			_bare(p, ReefLooks.bank_stone(i), Transform3D(Basis(Vector3.UP, d * PI * 0.5 + i), out + Vector3.UP * (ground - 0.02)))


## Where a piece of furniture stands with its back to the glass: [position, yaw], or [] when
## there's none near. In a dome that follows the curve.
static func against(base: Base, kind: String, at: Vector3, floor_y: float, turns: int) -> Array:
	var c := Pieces.cell_of(Vector3(at.x, floor_y + 0.2, at.z))
	var size: Vector3 = Pieces.LIST[kind].size
	var sideways := posmod(turns, 2) == 1
	var deep := (size.x if sideways else size.z) * 0.5
	var wide := (size.z if sideways else size.x) * 0.5
	var out := Vector3.ZERO
	var pos := Vector3.ZERO
	match kind_at(base, c):
		ReefHome.POD, ReefHome.TUNNEL:
			var middle := Pieces.center(c)
			var nearest := WallSnap.NEAR
			for d in 4:
				if join(base, c, d) != Join.WALL:
					continue
				var gap := Pieces.CELL * 0.5 - (at - middle).dot(Vector3(Pieces.DIRS[d]))
				if gap < nearest:
					nearest = gap
					out = Vector3(Pieces.DIRS[d])
			if out == Vector3.ZERO:
				return []
			var along := Vector3(-out.z, 0, out.x)
			var room := maxf(0.0, Pieces.CELL * 0.5 - wide - 0.1)
			pos = middle + out * (Pieces.CELL * 0.5 - 0.19 - deep) + along * clampf(snappedf((at - middle).dot(along), 0.25), -room, room)
		ReefHome.DOME:
			var dome := base.piece_in(Base.key(c, 1))
			var middle := Pieces.center(dome.cell)
			var p := Vector2(at.x - middle.x, at.z - middle.z)
			var inside_by := ReefShape.dome_in(p)
			if inside_by > WallSnap.NEAR + 0.35:
				return []
			var n := Vector2(ReefShape.dome_in(p - Vector2(0.05, 0)) - ReefShape.dome_in(p + Vector2(0.05, 0)), ReefShape.dome_in(p - Vector2(0, 0.05)) - ReefShape.dome_in(p + Vector2(0, 0.05))).normalized()
			# Far enough in that its back corners clear the curve too.
			var spot := p + n * inside_by
			for i in 12:
				var back := spot - n * (0.2 + i * 0.07)
				if minf(ReefShape.dome_in(back + n.orthogonal() * wide), ReefShape.dome_in(back - n.orthogonal() * wide)) > 0.14:
					spot = back
					break
			out = Vector3(n.x, 0, n.y)
			pos = middle + Vector3(spot.x, 0, spot.y) - out * deep
		_:
			return []
	pos.y = floor_y
	var info: Dictionary = Pieces.LIST[kind]
	var flip := PI if info.has("seat") and kind not in Homely.SEAT_IN and kind not in RoomFurniture.SEAT_IN else 0.0
	return [pos, atan2(-out.x, -out.z) + flip + turns * PI * 0.5]


## Rooms like to join on: of the places near where you look, the ones beside a room that
## stands already come first.
static func prefer(base: Base, kind: String, options: Array) -> void:
	if not ReefHome.is_room(kind) and kind not in ReefHome.SKINS:
		return
	for option: Array in options:
		var c: Vector3i = option[1]
		if kind in ReefHome.SKINS:
			if why_skin(base, kind, Base.edge_key(c, option[2])) != "":
				option[0] += 1.0
			continue
		for step: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD, UP, -UP]:
			if base.is_room(c + step * (2 if kind == ReefHome.DOME and step.y == 0 else 1)):
				option[0] -= 0.12
				break
