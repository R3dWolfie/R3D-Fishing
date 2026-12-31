class_name ReefFittings
## Doors, windows, lanterns, the feeder and the bell line: what they look like and what's
## solid about them.

const PANE_AT := Vector3(0, ReefShape.TUBE_Y, 0)
const SEAT_OUT := 0.44            # from the wall to where you sit in one
const BUBBLE := 1.28              # how far a bubble window reaches out
const DOOR_LAND := 1.0             # half the round hole of a door in a wall
const BELL_LINES := 0.95           # how far either side the lines run it rides on
const BELL_FLOOR := 0.42           # over the piece's own ground, when it's down
const BELL_SPEED := 5.0
const BELL_WAIT := 1.6             # time for a second one to climb in
const BELL_TOP := -1.5             # where its floor is when it's up


static func _shell(base: Base, root: Node3D, mesh: ArrayMesh) -> MeshInstance3D:
	return ReefRooms._shell(base, root, mesh)


# ------------------------------------------------------------------ in the sides of rooms

## The side of an edge piece that looks out to sea: 1 along its own z, -1 the other way.
static func outward(base: Base, p: Base.Piece) -> float:
	var k := Base.slot_key(p.kind, p.cell, p.dir)
	return 1.0 if base.is_room(Vector3i(k.x, k.y, k.z)) else -1.0


## The middle of a bubble window's cushion, looking out to sea.
static func seat_frame(base: Base, p: Base.Piece) -> Transform3D:
	var k := Base.slot_key(p.kind, p.cell, p.dir)
	var out := (Vector3.RIGHT if k.w == 2 else Vector3.BACK) * outward(base, p)
	return Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), Base._edge_mid(k) + out * SEAT_OUT + Vector3.UP * 0.17)


static func furnish_edge(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var turn := Basis(Vector3.UP, PI) if outward(base, p) > 0.0 else Basis.IDENTITY
	var tier := ReefHome.tier(p.cell.y)
	match p.kind:
		ReefHome.DOOR:
			_shell(base, root, ReefLooks.collar(tier)).basis = turn
			_shell(base, root, porch(tier)).basis = turn
			var skin := base._mesh(root, water_skin(), ReefLooks.membrane())
			skin.transform = Transform3D(turn, turn * Vector3(0, ReefShape.TUBE_Y, -0.06))
			skin.scale = Vector3.ONE * (ReefShape.TUBE - 0.05)
			skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts["skin"] = skin
			base._block(body, turn * Vector3(0, -0.06, -0.58), Vector3(1.5, 0.12, 0.8), turn)
			var light := base._glow(root, turn * Vector3(0, 2.4, -0.5), Color("ffd59a"), 6.0, 0.9)
			light.set_meta("full", 0.9)
			p.parts["reef_lights"] = [light]
		ReefHome.CHUTE:
			_shell(base, root, ReefLooks.collar(tier)).basis = turn
			_shell(base, root, chute_frame(tier)).basis = turn
			ReefRooms._pane(base, root, chute_glass()).basis = turn
			var film := base._mesh(root, water_skin(), ReefLooks.membrane())
			film.transform = Transform3D(turn, turn * Vector3(0, ReefShape.TUBE_Y, -0.06))
			film.scale = Vector3.ONE * (ReefShape.TUBE - 0.05)
			film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts["skin"] = film
			var slope := Basis(Vector3.RIGHT, -atan2(ReefWays.DIP, ReefWays.LONG))
			var mid := ReefWays.along(0.5)
			for s: float in [-1.0, 1.0]:
				base._block(body, turn * (mid + Vector3(s * (ReefWays.WIDE + 0.1), 0, -0.1)), Vector3(0.16, 1.7, ReefWays.LONG - 0.3), turn * slope)
				base._block(body, turn * (mid + Vector3(0, s * (ReefWays.WIDE + 0.1), -0.1)), Vector3(1.7, 0.16, ReefWays.LONG - 0.3), turn * slope)
			var lit := base._glow(root, turn * (ReefWays.along(1.0) + Vector3(0, 1.0, -0.2)), Color("ffd59a"), 6.0, 0.9)
			lit.set_meta("full", 0.9)
			p.parts["reef_lights"] = [lit]
		ReefHome.WINDOW:
			_shell(base, root, ReefLooks.collar(tier)).basis = turn
			_shell(base, root, window_seat(tier)).basis = turn
			ReefRooms._pane(base, root, window_bubble()).basis = turn
			base._block(body, turn * Vector3(0, 0.2, -0.6), Vector3(2.2, 0.44, 1.1), turn)
			base._block(body, turn * Vector3(0, 1.2, -1.2), Vector3(2.1, 2.3, 0.12), turn)
			base._block(body, turn * Vector3(0, 2.22, -0.6), Vector3(2.1, 0.12, 1.2), turn)
			for s: float in [-1.0, 1.0]:
				base._block(body, turn * Vector3(s * 1.30, 1.2, -0.66), Vector3(0.12, 2.3, 1.1), turn)


## A plain door between two rooms of glass is a round one. With wallpaper on it, it stays
## the way it was.
static func round_here(base: Base, p: Base.Piece) -> bool:
	if p.kind != "door" or p.data.has("paper0") or p.data.has("paper1"):
		return false
	var k := Base.slot_key(p.kind, p.cell, p.dir)
	var a := Vector3i(k.x, k.y, k.z)
	var b := a + (Vector3i(1, 0, 0) if k.w == 2 else Vector3i(0, 0, 1))
	return base.is_room(a) and base.is_room(b) and (base.is_pod(a) or base.is_pod(b))


static func round_door(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var k := Base.slot_key(p.kind, p.cell, p.dir)
	var tier := ReefHome.tier(k.y)
	var a := Vector3i(k.x, k.y, k.z)
	var d := 0 if k.w == 2 else 1
	var round_way := ReefRooms.join(base, a, d) == ReefRooms.Join.PORT
	var r := ReefShape.WALK if round_way else DOOR_LAND
	if round_way:
		_shell(base, root, ReefLooks._once("doorring%d" % tier, func(s: Soft) -> void:
			ReefLooks.hoop(s, PANE_AT, ReefShape.TUBE - 0.09, 0.13, ReefLooks.trim_color(tier), Basis(Vector3.RIGHT, PI * 0.5))))
	else:
		_shell(base, root, door_wall())
		for s: float in [-1.0, 1.0]:
			base._block(body, Vector3(s * 1.25, 1.25, 0), Vector3(0.5, 2.5, 0.16))
		base._block(body, Vector3(0, 2.28, 0), Vector3(3, 0.44, 0.16))
	var hinge := StaticBody3D.new()
	hinge.set_meta("piece", p.id)
	hinge.position = Vector3(-r + 0.03, 0, 0)
	root.add_child(hinge)
	_shell(base, hinge, door_leaf(r))
	base._block(hinge, Vector3(r - 0.03, 1.02, 0), Vector3(r * 2.0 - 0.1, 2.02, 0.1))
	p.parts["leaf"] = hinge
	p.parts["round"] = true
	hinge.rotation.y = 1.62 if p.data.get("open", false) else 0.0


## A soap skin of rings, one metre across the middle.
static func water_skin() -> ArrayMesh:
	return ReefLooks._once("skin", func(s: Soft) -> void:
		for i in 9:
			for j in 28:
				var p: Array[Vector3] = []
				for q: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
					var a: float = TAU * q[1] / 28.0
					var r: float = float(q[0]) / 9.0
					p.append(Vector3(cos(a) * r, sin(a) * r, 0))
				ReefLooks._quad(s, p[0], p[1], p[2], p[3], Vector3.BACK, Color.WHITE))


## A half-round step outside a sea door and a lantern over it.
static func porch(tier: int) -> ArrayMesh:
	return ReefLooks._once("porch%d" % tier, func(s: Soft) -> void:
		var frame := ReefLooks.frame_color(tier)
		var edge := PackedVector3Array()
		for i in 13:
			var a := PI * i / 12.0
			edge.append(Vector3(cos(a) * 0.82, -0.01, -0.16 - sin(a) * 0.86))
		ReefLooks.bar(s, edge, 0.085, frame)
		# A ring that shines, to find it from outside in the dark.
		ReefLooks.hoop(s, Vector3(0, ReefShape.TUBE_Y, -0.13), ReefShape.TUBE + 0.11, 0.032, MeshKit.glow(ReefLooks.HONEY, 0.85), Basis(Vector3.RIGHT, PI * 0.5))
		for i in 6:
			var x0 := -0.8 + i * 1.6 / 6.0 + 0.012
			var x1 := x0 + 1.6 / 6.0 - 0.024
			var z0 := 0.16 + 0.86 * sqrt(maxf(0.0, 1.0 - pow(x0 / 0.82, 2.0)))
			var z1 := 0.16 + 0.86 * sqrt(maxf(0.0, 1.0 - pow(x1 / 0.82, 2.0)))
			for y: float in [0.03, -0.09]:
				ReefLooks._quad(s, Vector3(x0, y, -0.1), Vector3(x1, y, -0.1), Vector3(x1, y, -z1), Vector3(x0, y, -z0), Vector3.UP if y > 0.0 else Vector3.DOWN, ReefLooks.BOARD if i % 2 else ReefLooks.BOARD_DARK.lightened(0.12))
		var crook := PackedVector3Array()
		for i in 9:
			var a := PI * i / 8.0
			crook.append(Vector3(0, 2.44 + sin(a) * 0.2, -0.27 + cos(a) * 0.23))
		crook.insert(0, Vector3(0, 2.24, -0.04))
		ReefLooks.bar(s, crook, 0.032, frame, false, 7)
		s.ball(Vector3(0, 2.5, -0.5), Vector3(0.12, 0.05, 0.12), ReefLooks.trim_color(tier), Basis.IDENTITY, 6)
		s.ball(Vector3(0, 2.39, -0.5), Vector3(0.12, 0.14, 0.12), MeshKit.glow(ReefLooks.HONEY, 0.9), Basis.IDENTITY, 8)
		# An open scallop on each side of the ring.
		for x: float in [-1.0, 1.0]:
			var hinge := Vector3(x * 1.42, 0.86, -0.2)
			for i in 7:
				var a := (i - 3) * 0.36 - x * 0.35
				s.drop(hinge, hinge + Vector3(sin(a) * 0.36, cos(a) * 0.36, -0.03), 0.075, 0.04, ReefLooks.CREAM if i % 2 else ReefLooks.CORAL.lightened(0.12), true)
			s.ball(hinge + Vector3(0, 0.02, -0.03), Vector3(0.11, 0.06, 0.06), ReefLooks.CORAL, Basis.IDENTITY, 6))


static func chute_glass() -> ArrayMesh:
	return ReefLooks._once("chuteglass", func(s: Soft) -> void:
		var rows: Array = []
		for i in 11:
			var t := i / 10.0
			var r := lerpf(ReefShape.TUBE - 0.02, ReefWays.WIDE, smoothstep(0.0, 0.32, t)) + 0.16 * smoothstep(0.86, 1.0, t)
			var row := PackedVector3Array()
			for j in 24:
				var a := TAU * j / 24.0
				row.append(ReefWays.along(t) + Vector3(cos(a) * r, sin(a) * r, 0))
			rows.append(row)
		ReefLooks._surface(s, rows, [], ReefWays.along(0.5), Color.WHITE))


## Hoops along a chute, a slide of boards in it and a mouth like an open shell.
static func chute_frame(tier: int) -> ArrayMesh:
	return ReefLooks._once("chute%d" % tier, func(s: Soft) -> void:
		var frame := ReefLooks.frame_color(tier)
		var trim := ReefLooks.trim_color(tier)
		var stand := Basis(Vector3.RIGHT, PI * 0.5)
		for row: Array in [[0.33, 0.055, trim], [0.62, 0.055, trim], [0.985, 0.095, frame]]:
			ReefLooks.hoop(s, ReefWays.along(row[0]), ReefWays.WIDE + (0.1 if row[0] > 0.9 else 0.02), row[1], row[2], stand, 24)
		for i in 9:
			var t := 0.04 + i * 0.1
			var a := ReefWays.along(t) + Vector3(0, -ReefWays.WIDE * lerpf(1.02, 0.84, smoothstep(0.0, 0.32, t)), 0)
			var b := ReefWays.along(t + 0.085) + Vector3(0, -ReefWays.WIDE * lerpf(1.02, 0.84, smoothstep(0.0, 0.32, t + 0.085)), 0)
			ReefLooks._quad(s, a + Vector3(-0.46, 0, 0), a + Vector3(0.46, 0, 0), b + Vector3(0.46, 0, 0), b + Vector3(-0.46, 0, 0), Vector3.UP, ReefLooks.BOARD if i % 2 else ReefLooks.CORAL.lightened(0.25))
		var mouth := ReefWays.along(1.0)
		for i in 14:
			var a := TAU * i / 14.0
			var way := Vector3(cos(a), sin(a), 0)
			s.drop(mouth + way * (ReefWays.WIDE + 0.02), mouth + way * (ReefWays.WIDE + 0.46) + Vector3(0, 0, -0.2), 0.27, 0.07, ReefLooks.CREAM if i % 2 else ReefLooks.CORAL.lightened(0.08), true, Vector3.FORWARD)
		ReefLooks.hoop(s, mouth + Vector3(0, 0, -0.1), ReefWays.WIDE + 0.03, 0.036, MeshKit.glow(ReefLooks.HONEY, 0.85), stand)
		var lamp := mouth + Vector3(0, ReefWays.WIDE + 0.42, -0.1)
		ReefLooks.bar(s, PackedVector3Array([lamp + Vector3(0, -0.3, 0.1), lamp + Vector3(0, 0.02, 0.05), lamp + Vector3(0, 0.1, -0.12)]), 0.03, trim, false, 6)
		s.ball(lamp + Vector3(0, -0.04, -0.14), Vector3(0.11, 0.13, 0.11), MeshKit.glow(ReefLooks.HONEY, 0.9), Basis.IDENTITY, 7))


## A bubble window swells sideways once it's through the wall, so two big heads fit side by side.
static func swell(z: float) -> float:
	return 1.0 + 0.228 * smoothstep(0.0, 0.20, -z)


## And a little upwards, for long ears and tall hats. Not right at the wall: a window over it needs that.
static func rise(z: float) -> float:
	return 1.0 + 0.065 * smoothstep(0.0, 0.46, -z)


## How far to the side the glass is, `b` round from level. Broad in the shoulders, for wide hats.
static func _aside(b: float, z: float) -> float:
	return signf(cos(b)) * pow(absf(cos(b)), lerpf(1.0, 0.70, smoothstep(0.0, 0.20, -z))) * swell(z)


## From the middle of its seat to the edge of the bench, straight ahead of `x`.
static func room_ahead(x: float) -> float:
	var half := 1.09 * swell(-1.0)
	return 1.18 * pow(maxf(0.0, 1.0 - pow(x / half, 2.0)), 0.375) - SEAT_OUT


static func window_bubble() -> ArrayMesh:
	return ReefLooks._once("bubble", func(s: Soft) -> void:
		var rows: Array = []
		for i in 10:
			var t := i / 9.0
			var a := t * PI * 0.5
			var r := pow(cos(a), 0.54) if i < 9 else 0.0
			var row := PackedVector3Array()
			for j in 30:
				var b := TAU * j / 30.0
				row.append(PANE_AT + Vector3(_aside(b, -sin(a) * BUBBLE) * r * ReefShape.TUBE, sin(b) * r * ReefShape.TUBE * (rise(-sin(a) * BUBBLE) if sin(b) > 0.0 else 1.0), -sin(a) * BUBBLE))
			rows.append(row)
		ReefLooks._surface(s, rows, [], PANE_AT, Color.WHITE))


## A round bench that fills the bottom of the bubble, with fat cushions.
static func window_seat(tier: int) -> ArrayMesh:
	return ReefLooks._once("wseat%d" % tier, func(s: Soft) -> void:
		var frame := ReefLooks.frame_color(tier)
		var top := 0.34
		var wide := sqrt(pow(ReefShape.TUBE - 0.02, 2.0) - pow(ReefShape.TUBE_Y - top, 2.0))
		var rows: Array = []
		for i in 5:
			var y := lerpf(top, -0.2, i / 4.0)
			var half := sqrt(maxf(0.0, pow(ReefShape.TUBE + 0.015, 2.0) - pow(ReefShape.TUBE_Y - y, 2.0)))
			var out := BUBBLE * pow(maxf(0.0, 1.0 - pow((ReefShape.TUBE_Y - y) / ReefShape.TUBE, 3.2)), 0.5) + 0.02
			var row := PackedVector3Array()
			for j in 15:
				var a := PI * j / 14.0
				var z := -pow(sin(a), 0.75) * out
				row.append(Vector3(cos(a) * half * swell(z), y, z))
			rows.append(row)
		var shut: Array[bool] = []
		for j in 15:
			shut.append(j < 14)
		ReefLooks._surface(s, rows, shut, Vector3(0, 0.3, -0.2), frame.lerp(ReefLooks.GROOVE, 0.2))
		var rim: PackedVector3Array = rows[0]
		ReefLooks.bar(s, rim, 0.05, ReefLooks.trim_color(tier))
		for j in 14:
			ReefLooks._quad(s, rim[j], rim[j + 1], Vector3(clampf(rim[j + 1].x, -wide, wide), top, 0), Vector3(clampf(rim[j].x, -wide, wide), top, 0), Vector3.UP, ReefLooks.BOARD)
		# The front of the bench, seen from the room.
		ReefLooks._quad(s, Vector3(-wide, 0, 0.01), Vector3(wide, 0, 0.01), Vector3(wide, top + 0.02, 0.01), Vector3(-wide, top + 0.02, 0.01), Vector3.BACK, ReefLooks.GROOVE)
		for i in 6:
			var x0 := -wide + i * wide / 3.0
			ReefLooks._quad(s, Vector3(x0 + 0.01, 0, 0.02), Vector3(x0 + wide / 3.0 - 0.01, 0, 0.02), Vector3(x0 + wide / 3.0 - 0.01, top + 0.02, 0.02), Vector3(x0 + 0.01, top + 0.02, 0.02), Vector3.BACK, ReefLooks.BOARD if i % 2 else ReefLooks.BOARD_DARK.lightened(0.12))
		# One fat cushion with a cream hem and two buttons.
		s.ball(Vector3(0, top + 0.05, -0.47), Vector3(1.10, 0.105, 0.47), ReefLooks.SEA.lightened(0.22), Basis.IDENTITY, 11)
		var hem := PackedVector3Array()
		for i in 30:
			var a := TAU * i / 30.0
			hem.append(Vector3(cos(a) * 1.10, top + 0.05, -0.47 + sin(a) * 0.47))
		ReefLooks.bar(s, hem, 0.022, ReefLooks.CREAM, true, 5)
		for x: float in [-0.34, 0.34]:
			s.ball(Vector3(x, top + 0.147, -0.45), Vector3(0.034, 0.014, 0.034), ReefLooks.CREAM, Basis.IDENTITY, 6)
		for x: float in [-1.0, 1.0]:
			_pillow(s, Vector3(x * 1.05, top + 0.31, -0.38), Basis(Vector3.BACK, -x * 0.30), ReefLooks.CORAL.lightened(0.1) if x > 0.0 else ReefLooks.SEA.lightened(0.3))
		_pillow(s, Vector3(-0.93, top + 0.29, -0.70), Basis(Vector3.UP, -0.55) * Basis(Vector3.BACK, 0.26), ReefLooks.HONEY.lightened(0.2)))


## Square with soft corners, a hem and a button.
static func _pillow(s: Soft, at: Vector3, turn: Basis, tone: Color) -> void:
	var rows: Array = []
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var t := i / 4.0 if side < 0.0 else 1.0 - i / 4.0
			if side > 0.0 and i == 0:
				continue
			var row := PackedVector3Array()
			for j in 20:
				var a := TAU * j / 20.0
				var reach := 1.0 / pow(pow(absf(cos(a)), 3.4) + pow(absf(sin(a)), 3.4), 1.0 / 3.4)
				row.append(at + turn * Vector3(side * 0.085 * pow(1.0 - t * t, 0.6), sin(a) * reach * 0.21 * t, cos(a) * reach * 0.23 * t))
			rows.append(row)
	ReefLooks._surface(s, rows, [], at, tone)
	var hem := PackedVector3Array()
	for j in 24:
		var a := TAU * j / 24.0
		var reach := 1.0 / pow(pow(absf(cos(a)), 3.4) + pow(absf(sin(a)), 3.4), 1.0 / 3.4)
		hem.append(at + turn * Vector3(0, sin(a) * reach * 0.212, cos(a) * reach * 0.232))
	ReefLooks.bar(s, hem, 0.014, ReefLooks.CREAM, true, 5)
	for side: float in [-1.0, 1.0]:
		s.ball(at + turn * Vector3(side * 0.08, 0, 0), Vector3(0.014, 0.024, 0.024), ReefLooks.CREAM, turn, 5)


static func door_wall() -> ArrayMesh:
	return ReefLooks._once("doorwall", func(s: Soft) -> void:
		var steps := 36
		for i in steps:
			var pair: Array[Vector3] = []
			for j in 2:
				var a := TAU * (i + j) / steps
				var dir := Vector2(cos(a), sin(a))
				var reach := minf(1.5 / maxf(absf(dir.x), 0.001), (1.48 if dir.y > 0.0 else 1.02) / maxf(absf(dir.y), 0.001))
				pair.append(Vector3(dir.x, 1.02 + dir.y, 0))
				pair.append(Vector3(dir.x * reach, 1.02 + dir.y * reach, 0))
			for z: float in [-1.0, 1.0]:
				var off := Vector3(0, 0, z * 0.06)
				ReefLooks._quad(s, pair[0] + off, pair[1] + off, pair[3] + off, pair[2] + off, Vector3(0, 0, z), [ReefLooks.BOARD, ReefLooks.BOARD.lightened(0.07), ReefLooks.BOARD.darkened(0.05)][(i / 2) % 3])
		ReefLooks.hoop(s, Vector3(0, 1.02, 0), DOOR_LAND + 0.02, 0.1, ReefLooks.BOARD_DARK.darkened(0.12), Basis(Vector3.RIGHT, PI * 0.5), 30)
		for x: float in [-1.42, 1.42]:
			s.limb(Vector3(x, 0, 0), Vector3(x, 2.5, 0), 0.11, 0.11, ReefLooks.BOARD_DARK.darkened(0.1), false, 10))


## A round leaf with a porthole, hung on its left edge.
static func door_leaf(r: float) -> ArrayMesh:
	return ReefLooks._once("leaf%.2f" % r, func(s: Soft) -> void:
		var mid := Vector2(r - 0.03, ReefShape.TUBE_Y if r > 1.0 else 1.02)
		var rr := r - 0.05
		for i in 8:
			for part in 2:
				var x0 := -rr + (i + part * 0.5) * rr * 0.25 + (0.012 if part == 0 else 0.0)
				var x1 := x0 + rr * 0.125 - 0.012
				var h0 := sqrt(maxf(0.0, rr * rr - x0 * x0))
				var h1 := sqrt(maxf(0.0, rr * rr - x1 * x1))
				var col: Color = [ReefLooks.SEA, ReefLooks.SEA.lightened(0.1)][i % 2]
				for z: float in [-1.0, 1.0]:
					var a := Vector3(mid.x + x0, maxf(0.05, mid.y - h0), z * 0.045)
					var b := Vector3(mid.x + x1, maxf(0.05, mid.y - h1), z * 0.045)
					ReefLooks._quad(s, a, b, Vector3(b.x, mid.y + h1, b.z), Vector3(a.x, mid.y + h0, a.z), Vector3(0, 0, z), col)
		# A dark core behind the boards, so no light comes through the gaps.
		for i in 24:
			var pair: Array[Vector3] = []
			for j in 2:
				var a := TAU * (i + j) / 24.0
				pair.append(Vector3(mid.x + cos(a) * rr, maxf(0.05, mid.y + sin(a) * rr), 0))
			for z: float in [-1.0, 1.0]:
				var off := Vector3(0, 0, z * 0.03)
				ReefLooks._face(s, Vector3(mid.x, mid.y, 0) + off, pair[0] + off, pair[1] + off, Vector3(0, 0, z), Vector3(0, 0, z), Vector3(0, 0, z), ReefLooks.SEA.darkened(0.45))
		var rim := PackedVector3Array()
		for i in 30:
			var a := TAU * i / 30.0
			rim.append(Vector3(mid.x + cos(a) * rr, maxf(0.06, mid.y + sin(a) * rr), 0))
		ReefLooks.bar(s, rim, 0.065, ReefLooks.SEA.darkened(0.25), true)
		var eye := Vector3(mid.x, mid.y + 0.42, 0)
		s.ball(eye, Vector3(0.25, 0.25, 0.065), MeshKit.glow(Color("bff0ea"), 0.35), Basis.IDENTITY, 9)
		ReefLooks.hoop(s, eye, 0.26, 0.05, ReefLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5), 20)
		for z: float in [-1.0, 1.0]:
			s.ball(Vector3(mid.x + rr * 0.72, mid.y - 0.08, z * 0.1), Vector3.ONE * 0.065, ReefLooks.BRASS, Basis.IDENTITY, 7)
		for y: float in [mid.y - 0.55, mid.y + 0.55]:
			ReefLooks.bar(s, PackedVector3Array([Vector3(0.06, y, 0.05), Vector3(0.62, y, 0.07)]), 0.036, ReefLooks.BRASS))


## The rim and ladder of a hatch in the floor of a room: a pool for one swimmer.
static func pool_ring() -> ArrayMesh:
	return ReefLooks._once("poolring", func(s: Soft) -> void:
		var r := ReefShape.HOLE
		ReefLooks.hoop(s, Vector3(0, 0.05, 0), r + 0.05, 0.09, ReefLooks.COPPER, Basis.IDENTITY, 28)
		ReefLooks.hoop(s, Vector3(0, -0.2, 0), r + 0.01, 0.05, ReefLooks.BRASS, Basis.IDENTITY, 24)
		var rows: Array = []
		for y: float in [0.03, -0.34]:
			var row := PackedVector3Array()
			for i in 28:
				row.append(Vector3(cos(TAU * i / 28.0) * r, y, sin(TAU * i / 28.0) * r))
			rows.append(row)
		var start := s.verts.size()
		ReefLooks._surface(s, rows, [], Vector3(0, -0.1, 0), ReefLooks.CREAM.darkened(0.12))
		for i in range(start, s.verts.size(), 3):          # it's looked at from inside
			var keep := s.verts[i + 1]
			s.verts[i + 1] = s.verts[i + 2]
			s.verts[i + 2] = keep
			for j in 3:
				s.norms[i + j] = -s.norms[i + j]
		for x: float in [-0.25, 0.25]:
			ReefLooks.bar(s, PackedVector3Array([Vector3(x, 0.05, -r - 0.32), Vector3(x, 0.5, -r - 0.28), Vector3(x, 0.66, -r - 0.05), Vector3(x, 0.5, -r + 0.16), Vector3(x, 0.0, -r + 0.18), Vector3(x, -2.3, -r + 0.18)]), 0.034, ReefLooks.BRASS, false, 7)
		for i in 6:
			s.limb(Vector3(-0.27, -0.25 - i * 0.38, -r + 0.18), Vector3(0.27, -0.25 - i * 0.38, -r + 0.18), 0.034, 0.034, ReefLooks.ROPE, true, 7))


# ------------------------------------------------------------------ out in the water

static func build(k: MeshKit, kind: String) -> bool:
	if not ReefHome.PIECES.has(kind) and kind not in ReefHome.GLASS:
		return false
	for mesh: ArrayMesh in _whole(kind):
		if mesh != null:
			var a := mesh.surface_get_arrays(0)
			k.verts.append_array(a[Mesh.ARRAY_VERTEX])
			k.norms.append_array(a[Mesh.ARRAY_NORMAL])
			k.cols.append_array(a[Mesh.ARRAY_COLOR])
	return true


## Everything a piece is made of, for icons and the ghost.
static func _whole(kind: String) -> Array:
	match kind:
		ReefHome.POD: return [ReefLooks.pod_frame(ReefShape.Pod.new(), 0, 0, true), ReefLooks.pod_floor(ReefShape.Pod.new(), 0, false, 0)]
		ReefHome.DOME: return [ReefLooks.dome_frame(0), ReefLooks.dome_floor(0, 0)]
		ReefHome.TUNNEL: return TunnelLooks.whole()
		ReefHome.DOOR: return [ReefLooks.collar(0), porch(0)]
		ReefHome.WINDOW: return [ReefLooks.collar(0), window_seat(0)]
		ReefHome.CHUTE: return [ReefLooks.collar(0), chute_frame(0)]
		ReefHome.CORAL_POT, ReefHome.HEDGE, ReefHome.PATH: return [ReefGarden.piece(kind)]
		ReefHome.LANTERN: return [lantern_foot(), lantern_float()]
		ReefHome.FEEDER: return [feeder()]
		ReefHome.LIFT: return [bell_base(), bell(), ReefLooks._once("bellsample", func(s: Soft) -> void:
			for x: float in [-BELL_LINES, BELL_LINES]:
				s.limb(Vector3(x, 0.05, 0), Vector3(x, 2.7, 0), 0.03, 0.03, ReefLooks.ROPE))]
	return []


## A new room as it will stand, with the sea door it brings on side `side`.
static func ghost(kind: String, side: int) -> ArrayMesh:
	if side < 0:
		return Pieces.sample(kind)
	return ReefLooks._once("ghost%s%d" % [kind, side], func(s: Soft) -> void:
		var turn := Pieces.dir_basis(side)
		var out := turn * Vector3(0, 0, -4.5 if kind == ReefHome.DOME else -1.5)
		for part: Array in [[Pieces.sample(kind), Transform3D.IDENTITY], [Pieces.sample(ReefHome.DOOR), Transform3D(turn, out)]]:
			var shape: Array = (part[0] as ArrayMesh).surface_get_arrays(0)
			s.verts.append_array((part[1] as Transform3D) * (shape[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			s.norms.append_array(Transform3D((part[1] as Transform3D).basis, Vector3.ZERO) * (shape[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			s.cols.append_array(shape[Mesh.ARRAY_COLOR]))


static func furnish_free(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	match p.kind:
		ReefHome.CORAL_POT, ReefHome.HEDGE, ReefHome.PATH:
			ReefGarden.furnish(base, p, root, body)
		ReefHome.LANTERN:
			_shell(base, root, lantern_foot())
			var ball := base._mesh(root, lantern_float(), lantern_material())
			ball.extra_cull_margin = 0.6
			p.parts["float"] = ball
			var light := base._glow(root, Vector3(0, 2.25, 0), Color("ffd08a"), 6.5, 0.85)
			light.distance_fade_begin = 60.0
			base._block(body, Vector3(0, 0.12, 0), Vector3(0.5, 0.24, 0.5))
			base._block(body, Vector3(0, 2.2, 0), Vector3(0.5, 0.6, 0.5))
			if Net.dedicated:
				light.hide()
		ReefHome.FEEDER:
			_shell(base, root, feeder())
			base._block(body, Vector3(0, 0.6, 0), Vector3(0.3, 1.2, 0.3))
			base._block(body, Vector3(0, 1.35, 0), Vector3(0.85, 0.6, 0.85))
			var food := _shell(base, root, feed())
			p.parts["food"] = food
		ReefHome.LIFT:
			_shell(base, root, bell_base())
			base._block(body, Vector3(0, 0.12, 0), Vector3(1.7, 0.24, 1.7))
			var tall := -p.pos.y
			# Two lines beside the bell. It rides up between them.
			for x: float in [-BELL_LINES, BELL_LINES]:
				var line := _shell(base, root, ReefLooks._once("bellrope", func(s: Soft) -> void:
					s.limb(Vector3.ZERO, Vector3.UP, 0.024, 0.024, ReefLooks.ROPE, false, 6)))
				line.position = Vector3(x, 0.05, 0)
				line.scale.y = maxf(1.0, tall - 0.2)
			var buoy := _shell(base, root, bell_buoy())
			buoy.position.y = tall
			var lamp := base._glow(root, Vector3(0, tall + 0.9, 0), Color("ffcf87"), 8.0, 1.0)
			lamp.distance_fade_begin = 90.0
			var carrier := AnimatableBody3D.new()
			carrier.sync_to_physics = false
			carrier.set_meta("piece", p.id)
			root.add_child(carrier)
			_shell(base, carrier, bell())
			ReefRooms._pane(base, carrier, bell_glass())
			base._block(carrier, Vector3(0, 0.02, 0), Vector3(1.3, 0.12, 1.3))
			base._block(carrier, Vector3(0, 2.05, 0), Vector3(1.0, 0.3, 1.0))
			base._block(carrier, Vector3(0, 1.0, 0), Vector3(1.1, 1.8, 1.1))
			p.parts["bell"] = carrier
			var glow := base._glow(carrier, Vector3(0, 1.7, 0), Color("ffdf9a"), 4.5, 0.8)
			glow.distance_fade_begin = 50.0


static func dress(base: Base, p: Base.Piece) -> void:
	if p.kind == ReefHome.FEEDER and p.parts.has("food"):
		var left := float(p.data.get("food", 0.0))
		p.parts.food.visible = left > 0.0
		p.parts.food.scale = Vector3(1, clampf(left / FULL, 0.25, 1.0), 1)
		base.reef.touch()


static var _lantern: ShaderMaterial


static func lantern_material() -> ShaderMaterial:
	if _lantern == null:
		_lantern = ShaderMaterial.new()
		_lantern.shader = preload("res://shaders/reef_lantern.gdshader")
	return _lantern


static func lantern_foot() -> ArrayMesh:
	return ReefLooks._once("lfoot", func(s: Soft) -> void:
		s.ball(Vector3(0, 0.08, 0), Vector3(0.28, 0.17, 0.26), ReefLooks.STONE, Basis.IDENTITY, 8)
		s.ball(Vector3(0.18, 0.04, 0.12), Vector3(0.14, 0.1, 0.13), ReefLooks.STONE.lightened(0.1), Basis.IDENTITY, 6)
		s.ring(Vector3(0, 0.25, 0), Vector2(0.07, 0.07), 0.025, ReefLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5)))


## Everything that sways: the line, a glass float in a net with a light in it, a ribbon.
static func lantern_float() -> ArrayMesh:
	return ReefLooks._once("lfloat", func(s: Soft) -> void:
		for i in 6:
			s.limb(Vector3(0, 0.27 + i * 0.28, 0), Vector3(0, 0.27 + (i + 1) * 0.28, 0), 0.018, 0.018, ReefLooks.ROPE, false, 6)
		var mid := Vector3(0, 2.22, 0)
		s.ball(mid, Vector3(0.21, 0.23, 0.21), MeshKit.glow(ReefLooks.HONEY, 0.9), Basis.IDENTITY, 10)
		for i in 3:
			ReefLooks.hoop(s, mid, 0.245, 0.018, ReefLooks.ROPE.darkened(0.15), Basis(Vector3.UP, i * PI / 3.0) * Basis(Vector3.RIGHT, PI * 0.5), 18)
		ReefLooks.hoop(s, mid, 0.25, 0.03, ReefLooks.CORAL, Basis.IDENTITY, 20)
		s.ball(mid + Vector3(0, 0.27, 0), Vector3(0.11, 0.07, 0.11), ReefLooks.COPPER, Basis.IDENTITY, 7)
		s.ball(mid - Vector3(0, 0.26, 0), Vector3(0.08, 0.06, 0.08), ReefLooks.COPPER, Basis.IDENTITY, 6)
		s.ring(mid + Vector3(0, 0.36, 0), Vector2(0.06, 0.06), 0.02, ReefLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5)))


const FULL := 2.0                  # days of food a feeder holds


## A round basket on a stalk under a limpet shell.
static func feeder() -> ArrayMesh:
	return ReefLooks._once("feeder", func(s: Soft) -> void:
		s.ball(Vector3(0, 0.05, 0), Vector3(0.38, 0.13, 0.36), ReefLooks.STONE, Basis.IDENTITY, 8)
		s.limb(Vector3(0, 0.05, 0), Vector3(0, 1.1, 0), 0.075, 0.055, ReefLooks.BOARD_DARK, false, 9)
		var rows: Array = []
		for i in 5:
			var t := i / 4.0
			var row := PackedVector3Array()
			for j in 18:
				var a := TAU * j / 18.0
				var r := lerpf(0.12, 0.44, sin(t * PI * 0.5))
				row.append(Vector3(cos(a) * r, 1.06 + 0.27 * t * t, sin(a) * r))
			rows.append(row)
		for i in 4:
			var loop := PackedVector3Array(rows[i + 1])
			ReefLooks.bar(s, loop, 0.022 if i < 3 else 0.045, ReefLooks.ROPE if i < 3 else ReefLooks.CORAL, true, 6)
		for j in range(0, 18, 2):
			var stake := PackedVector3Array()
			for row: PackedVector3Array in rows:
				stake.append(row[j])
			ReefLooks.bar(s, stake, 0.02, ReefLooks.ROPE.darkened(0.12), false, 5)
		s.ball(Vector3(0, 1.08, 0), Vector3(0.2, 0.05, 0.2), ReefLooks.BOARD_DARK, Basis.IDENTITY, 7)
		for i in 3:
			var a := TAU * i / 3.0 + 0.3
			ReefLooks.bar(s, PackedVector3Array([Vector3(cos(a) * 0.42, 1.33, sin(a) * 0.42), Vector3(cos(a) * 0.4, 1.56, sin(a) * 0.4), Vector3(cos(a) * 0.22, 1.76, sin(a) * 0.22)]), 0.024, ReefLooks.BRASS, false, 6)
		var cap: Array = []
		for i in 6:
			var t := i / 5.0
			var row := PackedVector3Array()
			for j in 20:
				var a := TAU * j / 20.0
				var r := 0.5 * (1.0 - pow(t, 1.5)) * (1.0 + (0.05 if j % 2 else -0.03) * (1.0 - t))
				row.append(Vector3(cos(a) * r, 1.66 + 0.24 * t, sin(a) * r))
			cap.append(row)
		ReefLooks._surface(s, cap, [], Vector3(0, 1.6, 0), ReefLooks.CORAL)
		var under: Array = [cap[0], PackedVector3Array()]
		for j in 20:
			under[1].append(Vector3(0, 1.72, 0))
		ReefLooks._surface(s, under, [], Vector3(0, 1.95, 0), ReefLooks.CREAM)
		s.ball(Vector3(0, 1.91, 0), Vector3(0.07, 0.06, 0.07), ReefLooks.CREAM, Basis.IDENTITY, 6))


static func feed() -> ArrayMesh:
	return ReefLooks._once("feed", func(s: Soft) -> void:
		for i in 11:
			var a := i * 2.399
			var r := 0.09 * sqrt(float(i))
			s.ball(Vector3(cos(a) * r, 1.24 + 0.05 * (i % 3) - r * 0.12, sin(a) * r), Vector3(0.085, 0.06, 0.08), [Color("8fae5a"), Color("c9a14e"), Color("6f9a58"), Color("d98a5a")][i % 4], Basis(Vector3.UP, a), 6))


static func bell_base() -> ArrayMesh:
	return ReefLooks._once("bellbase", func(s: Soft) -> void:
		s.ball(Vector3(0, 0.03, 0), Vector3(0.98, 0.2, 0.98), ReefLooks.STONE, Basis.IDENTITY, 10)
		for i in 8:
			var a := TAU * i / 8.0
			s.ball(Vector3(cos(a) * 0.86, 0.02, sin(a) * 0.86), Vector3(0.23, 0.16, 0.2), ReefLooks.STONE.lightened(0.08 * (i % 2)), Basis(Vector3.UP, -a), 6)
		ReefLooks.hoop(s, Vector3(0, 0.25, 0), 0.62, 0.075, ReefLooks.COPPER, Basis.IDENTITY, 24)
		for i in 4:
			var a := TAU * i / 4.0 + 0.5
			s.limb(Vector3(cos(a) * 0.62, 0.1, sin(a) * 0.62), Vector3(cos(a) * 0.62, 0.27, sin(a) * 0.62), 0.06, 0.06, ReefLooks.BRASS))


## Its own zero is the floor inside.
static func bell() -> ArrayMesh:
	return ReefLooks._once("bell", func(s: Soft) -> void:
		s.ball(Vector3(0, -0.04, 0), Vector3(0.74, 0.12, 0.74), ReefLooks.BOARD_DARK, Basis.IDENTITY, 10)
		s.ball(Vector3(0, 0.02, 0), Vector3(0.68, 0.07, 0.68), ReefLooks.BOARD, Basis.IDENTITY, 10)
		ReefLooks.hoop(s, Vector3(0, 0.04, 0), 0.76, 0.095, ReefLooks.COPPER, Basis.IDENTITY, 28)
		ReefLooks.hoop(s, Vector3(0, 1.02, 0), 0.83, 0.045, ReefLooks.BRASS, Basis.IDENTITY, 28)
		for x: float in [-BELL_LINES, BELL_LINES]:
			s.ring(Vector3(x, 1.02, 0), Vector2(0.06, 0.06), 0.022, ReefLooks.BRASS)
			s.ring(Vector3(x, 0.05, 0), Vector2(0.06, 0.06), 0.022, ReefLooks.BRASS)
		for i in 5:
			var a := TAU * i / 5.0 + 0.31
			var rib := PackedVector3Array()
			for j in 9:
				var t := j / 8.0
				rib.append(Vector3(cos(a), 0, sin(a)) * _bell_wide(t) + Vector3.UP * (0.05 + t * 2.0))
			ReefLooks.bar(s, rib, 0.045, ReefLooks.COPPER, false, 7)
		s.ball(Vector3(0, 2.06, 0), Vector3(0.36, 0.15, 0.36), ReefLooks.COPPER, Basis.IDENTITY, 9)
		s.ball(Vector3(0, 2.2, 0), Vector3(0.16, 0.12, 0.16), ReefLooks.BRASS, Basis.IDENTITY, 8)
		ReefLooks.hoop(s, Vector3(0, 2.36, 0), 0.1, 0.035, ReefLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5), 16)
		s.ball(Vector3(0, 1.84, 0), Vector3(0.12, 0.1, 0.12), MeshKit.glow(Color("ffdf9a"), 0.9), Basis.IDENTITY, 7)
		for x: float in [-1.0, 1.0]:
			s.ball(Vector3(x * 0.4, 0.3, 0), Vector3(0.24, 0.24, 0.3), ReefLooks.CORAL if x > 0.0 else ReefLooks.SEA.lightened(0.15), Basis.IDENTITY, 9)
			s.ball(Vector3(x * 0.4, 0.52, 0), Vector3(0.2, 0.05, 0.25), ReefLooks.CREAM, Basis.IDENTITY, 8))


static func _bell_wide(t: float) -> float:
	return 0.76 + 0.09 * sin(t * PI) if t < 0.5 else 0.85 * sqrt(maxf(0.0, 1.0 - pow((t - 0.5) / 0.52, 2.4)))


static func bell_glass() -> ArrayMesh:
	return ReefLooks._once("bellglass", func(s: Soft) -> void:
		var rows: Array = []
		for i in 12:
			var t := i / 11.0
			var row := PackedVector3Array()
			for j in 26:
				var a := TAU * j / 26.0
				row.append(Vector3(cos(a), 0, sin(a)) * _bell_wide(t) + Vector3.UP * (0.05 + t * 2.0))
			rows.append(row)
		ReefLooks._surface(s, rows, [], Vector3(0, 0.9, 0), Color.WHITE))


## On the surface: a striped float with a lantern, to find the bell from a boat.
static func bell_buoy() -> ArrayMesh:
	return ReefLooks._once("bellbuoy", func(s: Soft) -> void:
		s.ball(Vector3(0, 0.0, 0), Vector3(0.6, 0.3, 0.6), ReefLooks.CORAL, Basis.IDENTITY, 11)
		ReefLooks.bar(s, PackedVector3Array([Vector3(-BELL_LINES, -0.14, 0), Vector3(BELL_LINES, -0.14, 0)]), 0.05, ReefLooks.COPPER)
		ReefLooks.hoop(s, Vector3(0, 0.03, 0), 0.59, 0.075, ReefLooks.CREAM, Basis.IDENTITY, 26)
		s.ball(Vector3(0, 0.26, 0), Vector3(0.34, 0.14, 0.34), ReefLooks.CREAM, Basis.IDENTITY, 9)
		for i in 3:
			var a := TAU * i / 3.0
			ReefLooks.bar(s, PackedVector3Array([Vector3(cos(a) * 0.26, 0.3, sin(a) * 0.26), Vector3(cos(a) * 0.2, 0.75, sin(a) * 0.2), Vector3(0, 1.12, 0)]), 0.03, ReefLooks.COPPER, false, 6)
		s.ball(Vector3(0, 0.82, 0), Vector3(0.14, 0.17, 0.14), MeshKit.glow(ReefLooks.HONEY, 0.95), Basis.IDENTITY, 8)
		s.ball(Vector3(0, 1.13, 0), Vector3(0.12, 0.07, 0.12), ReefLooks.COPPER, Basis.IDENTITY, 7))


# ------------------------------------------------------------------ the bell's ride

## Up at 1, down at 0, by everybody's clock.
static func ride_share(p: Base.Piece, now := Clock.now) -> float:
	var long := maxf(1.0, -p.pos.y - BELL_FLOOR + BELL_TOP)
	var t := clampf((now - float(p.data.get("at", -1000.0))) * BELL_SPEED / long, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	return t if p.data.get("up", false) else 1.0 - t


static func bell_at(p: Base.Piece, now := Clock.now) -> Vector3:
	return Vector3(p.pos.x, lerpf(p.pos.y + BELL_FLOOR, BELL_TOP, ride_share(p, now)), p.pos.z)


static func why_free(base: Base, kind: String, pos: Vector3) -> String:
	if kind == ReefHome.LIFT:
		if pos.y > -5.0:
			return "Goes in deeper water"
		if base.world.caves.is_inside(pos + Vector3.UP) or base.world.cover_at(pos + Vector3.UP * 1.5) > 0.1:
			return "Its line has to reach the surface"
		for x: float in [-0.9, 0.9]:
			for z: float in [-0.9, 0.9]:
				var c := Pieces.cell_of(pos + Vector3(x, 0.3, z))
				for l in range(c.y, 2):
					if base.slots.has(Vector4i(c.x, l, c.z, 0)) or base.slots.has(Vector4i(c.x, l, c.z, 1)):
						return "Something is over it. Its line has to reach the surface"
	return ""
