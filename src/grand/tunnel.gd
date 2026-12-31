class_name Tunnel
## What's solid about an aquarium tunnel, and how it goes together with its neighbours.

const FISH := 9                    # that swim in a ring over a stretch of it


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D, tier: int) -> void:
	var c := p.cell
	var mask := 0
	var ends := 0
	for d in 4:
		var turn := Pieces.dir_basis(d)
		var how := ReefRooms.join(base, c, d)
		if how == ReefRooms.Join.WALL:
			base._block(body, turn * Vector3(0, 1.25, -1.46), Vector3(3, 2.5, 0.12), turn)
			continue
		mask |= 1 << d
		if how != ReefRooms.Join.WIDE:
			ends |= 1 << d
			ReefRooms._jambs(base, body, turn, 0.12)
			if how == ReefRooms.Join.PORT:
				ReefRooms._part(p, ReefLooks.collar(tier), Transform3D(turn, turn * Vector3(0, 0, -1.5)))
				if ReefRooms.kind_at(base, c + Pieces.DIRS[d]) == "dug":
					ReefRooms._part(p, ReefLooks.plate(), Transform3D(turn, turn * Vector3(0, 0, -1.54)))
	for d in 4:
		var one := Pieces.DIRS[d]
		var two := Pieces.DIRS[(d + 1) % 4]
		if mask >> d & 1 and mask >> ((d + 1) % 4) & 1 and not base.is_room(c + one + two):
			base._block(body, (Vector3(one) + Vector3(two)) * 1.42 + Vector3(0, 1.25, 0), Vector3(0.2, 2.5, 0.2))
	base._block(body, Vector3(0, -0.08, 0), Vector3(3, 0.16, 3))
	base._block(body, Vector3(0, 2.75, 0), Vector3(3, 0.5, 3))
	p.parts["room_shell"] = mask | 16 | 32
	var bare: bool = base.reef.crowded(c)
	p.parts["bare"] = bare
	p.parts["open"] = mask
	ReefRooms._part(p, TunnelLooks.glass(mask, ends), Transform3D.IDENTITY, 0)
	ReefRooms._part(p, TunnelLooks.frame(mask, ends, tier))
	ReefRooms._bare(p, TunnelLooks.ground(mask, posmod(c.x * 5 + c.z * 3 + c.y, 4), bare, tier), Transform3D.IDENTITY)
	if c.y == -1:
		var pod := ReefShape.Pod.new()
		pod.open = mask
		ReefRooms._part(p, ReefLooks.surface_ring(pod))
	if leads(c):
		ReefRooms._column(base, p, Vector2.ZERO, 1.0)
		ReefRooms._light(base, p, root, Vector3(0, 1.5, 0), 6.4, 0.75)
	ReefRooms._banks(base, p)


## Every other one stands on a column and has a lamp in it.
static func leads(c: Vector3i) -> bool:
	return posmod(c.x + c.z, 2) == 0


## Does it run straight on here? The sides it runs between, 0 or 1, or -1.
static func straight(p: Base.Piece) -> int:
	return {5: 0, 10: 1}.get(int(p.parts.get("open", 0)), -1)


## Why the room over or under this cell keeps it from being built.
static func why_not(base: Base, c: Vector3i) -> String:
	var up := Vector3i(0, 1, 0)
	if base.is_room(c + up) or base.slots.has(Base.key(c + up, 0)):
		return "The tunnel is round on top. Leave the sea over it free"
	return ""
