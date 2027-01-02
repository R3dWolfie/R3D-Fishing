class_name ShipDock
extends RefCounted
## Docks use the grid. The two on the surface have their back to a walkway.

const POOL := "walnut_pool"
const HOUSE := "boathouse"
const SLIP := "boat_dock"
const HOUSEBOAT := "houseboat_dock"
const HAZEL := HazelDock.KIND
const COCONUT := CocoDock.KIND
const BERTH_OUT := 0.60            # a moored boat sits this far out of the middle of its slip
const LANE := 3.7                  # where a ship lines up before it comes in
const RADIUS := 1.24
const SIDES := 16
const RING := 1.42                 # how far the short planks round a pool reach
const THICK := 0.16                # the floor round it, and
const SHAFT := 1.33                # how wide the wood under it is: more than the hole, so it is in nobody's way
const DEEP_ENTRY := -2.06
const SEATED := -0.19
const PINE := Color("ad7951")
const HONEY := Color("e4b982")
const BEAM := Color("765139")
const TILE := Color("54887e")
const ROPE := Color("e2c597")

static var _wheel: ArrayMesh
static var _water: ArrayMesh
static var _line: ArrayMesh
static var _cradle: ArrayMesh
static var _cord: ArrayMesh


static func is_dock(kind: String) -> bool:
	return kind == HOUSE or kind == POOL or kind == SLIP or kind == HOUSEBOAT or kind == HAZEL or kind == COCONUT or kind == BalloonStage.KIND


## On the water, with a walkway behind it.
static func on_surface(kind: String) -> bool:
	return kind == HOUSE or kind == SLIP or kind == HOUSEBOAT or kind == "landing" or kind == HAZEL or kind == COCONUT


## Which ship is built here first of all.
static func ship_kind(kind: String) -> String:
	if kind == HOUSEBOAT:
		return Ship.WILLOW
	if kind == HAZEL:
		return Ship.HAZELNUT
	if kind == COCONUT:
		return Ship.COCONUT
	if kind == BalloonStage.KIND:
		return Ship.BALLOON
	return Ship.ACORN if kind == SLIP else Ship.WALNUT


## Which ships can come in here. A small submarine also fits where the big one goes.
static func takes(kind: String, ship: String) -> bool:
	return kind in Ship.KINDS.get(ship, {}).get("berth", [])


## Slips a boat floats in, rather than being lifted.
static func floats_in(kind: String) -> bool:
	return kind == SLIP or kind == HOUSEBOAT or kind == COCONUT


## The long ones reach out several cells.
static func is_long(kind: String) -> bool:
	return kind == HOUSEBOAT or kind == COCONUT


## How far out the ship's middle lies in a slip it floats in, and where it lines up for it.
static func berth_out(kind: String) -> float:
	return HouseboatDock.BERTH_OUT if kind == HOUSEBOAT else (CocoDock.BERTH_OUT if kind == COCONUT else BERTH_OUT)


static func lane(kind: String) -> float:
	return HouseboatDock.LANE if kind == HOUSEBOAT else (CocoDock.LANE if kind == COCONUT else LANE)


## E at a dock. Ringing for a ship and building the Hazelnut need no window.
static func use(h: Hands, dock: Base.Piece, go: bool) -> void:
	var yard: Shipyard = h.player.world.shipyard
	var here := yard.moored(dock.id)
	var home := yard.home_ship(dock.id)
	if here == null and home != null:
		h.prompt = "E  Ring for %s" % home.title
		if go:
			yard.order(dock.id, "bell")
	elif dock.kind == HAZEL and here == null:
		var cost := Shipyard.price(Ship.KINDS[Ship.HAZELNUT].cost)
		h.prompt = "E  Build the Hazelnut" + (": " + Items.list_text(cost) if cost else "")
		if go:
			var stock := h.player.world.base.stock_near(h.player.global_position)
			var short := {}
			for item: String in cost:
				var have: int = Save.count(item) + int(stock.get(item, 0))
				if have < cost[item]:
					short[item] = cost[item] - have
			var no := "Still missing %s" % Items.list_text(short) if short else yard.buy(dock.id, "build", cost)
			if no:
				h._say(no)
	elif here != null and here.berth == Ship.Berth.BUILDING:
		h.prompt = "%s, %d s" % [here.spec.name, ceili(here.build_left)]
	else:
		h.gives_way = here != null
		h.prompt = "E  %s" % (Pieces.LIST[dock.kind].name if here != null else "Build the %s" % Ship.KINDS[ship_kind(dock.kind)].name)
		if go:
			h.wants_panel.emit("dock", dock.id)


## An empty dock is mostly water, and looking into the middle of it hit nothing: only its frame
## said what to do. So whoever stands at one and looks at where the ship will lie gets the same line.
static func empty_before(h: Hands) -> void:
	var p := h.player
	var rooms := p.world.neighbours.rooms
	rooms.index()
	for kind: String in [HOUSE, SLIP, HAZEL, HOUSEBOAT, COCONUT]:
		for dock: Base.Piece in rooms.kinds.get(kind, []):
			if dock.at().distance_squared_to(p.global_position) > 4.4 ** 2 or p.world.shipyard.moored(dock.id) != null:
				continue
			var to := dock.at() + turn(dock) * Vector3(0, -0.4, 0.2) - p.eye()
			if (p.look_basis() * Vector3.FORWARD).dot(to.normalized()) > 0.86:
				use(h, dock, Controls.tapped("interact"))
				return


static func turn(dock: Base.Piece) -> Basis:
	if dock.kind == FieldData.SHED:
		return TractorShed.turn(dock)
	return Pieces.dir_basis(dock.dir)


static func held_at(dock: Base.Piece) -> Vector3:
	if dock.kind == FieldData.SHED:
		return TractorShed.held_at(dock)
	if dock.kind == BalloonStage.KIND:
		return BalloonStage.held_at(dock)
	if floats_in(dock.kind):
		return released_at(dock)
	return dock.at() + Vector3.UP * SEATED + turn(dock) * Vector3(0, 0, HazelDock.OUT if dock.kind == HAZEL else 0.0)


static func released_at(dock: Base.Piece) -> Vector3:
	if dock.kind == FieldData.SHED:
		return TractorShed.held_at(dock)
	if dock.kind == BalloonStage.KIND:
		return BalloonStage.released_at(dock)
	var at := dock.at()
	if floats_in(dock.kind):
		at += turn(dock) * Vector3(0, 0, berth_out(dock.kind))
		at.y = Ocean.height(at.x, at.z) - (Ship.FLOAT_SET if dock.kind == COCONUT else 0.0)
	elif dock.kind == HOUSE or dock.kind == HAZEL:
		at += turn(dock) * Vector3(0, 0, HazelDock.OUT if dock.kind == HAZEL else 0.0)
		at.y = Ocean.height(at.x, at.z) - Ship.FLOAT_SET
	else:
		at.y += DEEP_ENTRY
	return at


## A place seen from the dock: x to the side, z out to sea.
static func seen_from(dock: Base.Piece, at: Vector3) -> Vector3:
	return turn(dock).inverse() * (at - dock.at())


static func control_at(dock: Base.Piece) -> Vector3:
	var offset := Vector3(1.30, 0.72, -1.17) if on_surface(dock.kind) else Vector3(1.25, 0.72, -1.25)
	if dock.kind == HOUSEBOAT:
		offset = HouseboatDock.CONSOLE + Vector3.UP * 0.72
	elif dock.kind == COCONUT:
		offset = CocoDock.CONSOLE + Vector3.UP * 0.72
	elif dock.kind == HAZEL:
		offset = HazelDock.CONSOLE + Vector3.UP * 0.72
	elif dock.kind == BalloonStage.KIND:
		offset = BalloonStage.CONSOLE + Vector3.UP * 0.72
	elif dock.kind == FieldData.SHED:
		offset = TractorShed.CONSOLE
	return dock.at() + turn(dock) * offset


static func _outer(a: float) -> Vector3:
	var flat := Vector3(cos(a), 0, sin(a))
	return flat * (1.5 / maxf(absf(flat.x), absf(flat.z)))


static func _inner(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a)) * RADIUS


static func _rim(k: MeshKit, fittings: bool) -> void:
	# Short planks round the hole, a groove, then plain boards out to the corners.
	for i in SIDES * 2:
		var a := TAU * i / (SIDES * 2)
		var b := TAU * (i + 1) / (SIDES * 2)
		var p := _inner(a)
		var q := _inner(b)
		k.quad_out(p, q, q * RING / RADIUS, p * RING / RADIUS, PINE.lightened(0.22 if i / 2 % 2 else 0.17), Vector3.DOWN)
		k.quad_out(p * RING / RADIUS, q * RING / RADIUS, q * (RING + 0.022) / RADIUS, p * (RING + 0.022) / RADIUS, PINE.darkened(0.25), Vector3.DOWN)
		k.quad_out(p * (RING + 0.022) / RADIUS, q * (RING + 0.022) / RADIUS, _outer(b), _outer(a), PINE.lightened(0.27), Vector3.DOWN)
		k.quad_out(p, q, q - Vector3.UP * 0.16, p - Vector3.UP * 0.16, BEAM, (p + q) * 2)
	if fittings:
		_under(k)
		k.hoop(Vector3.UP * 0.034, RADIUS, 0.046, HONEY, Basis.IDENTITY, SIDES * 2)
		for i in range(0, SIDES, 2):
			var p := _inner(TAU * i / SIDES)
			k.rod(p - Vector3.UP * 0.17, p - Vector3.UP * 0.40, 0.052, 0.065, 9, TILE.darkened(0.15))
			for j in 3:
				var at := p - Vector3.UP * (0.20 + j * 0.068)
				k.rod(at, at - Vector3.UP * 0.033, 0.064, 0.067, 9, ROPE, false)


## What one sees who comes home from below. Without it there was no floor at all from down there.
static func _under(k: MeshKit) -> void:
	var low := Vector3.DOWN * THICK
	for i in SIDES * 2:
		var a := TAU * i / (SIDES * 2)
		var b := TAU * (i + 1) / (SIDES * 2)
		var tone := i / 2 % 2
		k.quad_out(_inner(a) + low, _inner(b) + low, _outer(b) + low, _outer(a) + low, BEAM.lightened(0.10 + 0.07 * tone), Vector3.UP * 3)
		# A short shaft of staves, like half a barrel.
		var p := _inner(a) * SHAFT / RADIUS + low
		var q := _inner(b) * SHAFT / RADIUS + low
		var on := (SHAFT + 0.09) / SHAFT
		var far := Vector3(on, 1, on)
		var end := Vector3.DOWN * 0.34
		var wood := PINE.lightened(0.14 if tone else 0.04)
		k.quad_out(p, q, q + end, p + end, wood, (p + q) * 2)
		k.quad_out(p * far, q * far, q * far + end, p * far + end, wood.darkened(0.12), Vector3.ZERO)
		k.quad_out(p + end, q + end, q * far + end, p * far + end, HONEY, Vector3.UP * 3)
	for y: float in [0.09, 0.27]:
		k.hoop(low + Vector3.DOWN * y, SHAFT + 0.10, 0.026, HONEY.darkened(0.15), Basis.IDENTITY, SIDES * 2)
	for s: float in [-1.43, 1.43]:
		k.box(Vector3(s, -THICK - 0.05, 0), Vector3(0.14, 0.12, 3.0), BEAM)
		k.box(Vector3(0, -THICK - 0.05, s), Vector3(3.0, 0.12, 0.14), BEAM)
	# Small lamps round the edge, so one finds the way in at night.
	for i in 4:
		var at := _inner(TAU * (i + 0.5) / 4.0) * (SHAFT + 0.05) / RADIUS + Vector3.DOWN * (THICK + 0.36)
		k.rod(at, at + Vector3.DOWN * 0.05, 0.045, 0.06, 8, WalnutModel.BRASS)
		k.blob(at + Vector3.DOWN * 0.10, Vector3(0.062, 0.070, 0.062), MeshKit.glow(Color("ffd18d"), 0.75), 6, 9)


static func model(k: MeshKit, kind: String) -> void:
	if kind == POOL:
		_rim(k, true)
		_console(k, Vector3(1.25, 0.0, -1.25))
		return
	if kind == SLIP:
		_slip(k)
		return
	if kind == HOUSEBOAT:
		HouseboatDock.model(k)
		return
	if kind == HAZEL:
		HazelDock.model(k)
		return
	if kind == COCONUT:
		CocoDock.model(k)
		return
	if kind == BalloonStage.KIND:
		BalloonStage.model(k)
		return
	for s: float in [-1, 1]:
		var x := 1.34 * s
		for i in 7:
			k.box(Vector3(x, -0.075, -1.28 + 0.41 * i), Vector3(0.32, 0.15, 0.40), PINE.lightened(0.07 * (i % 3)))
		for z: float in [-1.25, 1.16]:
			k.rod(Vector3(x, -0.88, z), Vector3(x, 2.42, z), 0.108, 0.088, 7, BEAM)
			k.rod(Vector3(x, -0.55, z), Vector3(x, 0.15, z), 0.15, 0.15, 7, PINE)
			k.rod(Vector3(x, 0.15, z), Vector3(x, 0.20, z), 0.16, 0.13, 7, HONEY)
			k.rod(Vector3(x, 1.78, z), Vector3(x, 2.36, z - signf(z) * 0.47), 0.053, 0.053, 5, BEAM)
			k.rod(Vector3(x, 2.34, z), Vector3(s * 0.38, 2.78, z), 0.066, 0.065, 6, BEAM)
		k.box(Vector3(x, -0.27, 0), Vector3(0.19, 0.25, 3.0), BEAM)
		for i in 5:
			var x0 := s * (0.15 + i * 0.29)
			var y := 2.94 - absf(x0) * 0.41
			k.box(Vector3(x0, y, 0), Vector3(0.34, 0.10, 3.10), TILE.lightened(0.05 * (i % 3)), Basis(Vector3.BACK, -s * 0.39))
			for z: float in [-1.56, 1.56]:
				k.box(Vector3(x0, y - 0.046, z), Vector3(0.32, 0.105, 0.08), HONEY, Basis(Vector3.BACK, -s * 0.39))
	for z: float in [-1.25, 1.16]:
		k.box(Vector3(0, 2.36, z), Vector3(2.80, 0.15, 0.16), BEAM)
	k.rod(Vector3(0, 2.95, -1.62), Vector3(0, 2.95, 1.62), 0.086, 0.086, 7, HONEY)
	k.box(Vector3(0, -0.075, -1.39), Vector3(3, 0.15, 0.22), HONEY)
	_console(k, Vector3(1.30, 0, -1.17))
	var lamp := Vector3(-1.12, 1.85, -1.20)
	k.rod(lamp + Vector3.UP * 0.045, lamp + Vector3.UP * 0.52, 0.023, 0.023, 5, BEAM)
	k.blob(lamp, Vector3(0.12, 0.16, 0.12), MeshKit.glow(Color("ffd18d"), 0.65), 5, 8)
	k.rod(lamp - Vector3.UP * 0.15, lamp - Vector3.UP * 0.10, 0.09, 0.13, 8, BEAM)
	k.rod(lamp + Vector3.UP * 0.10, lamp + Vector3.UP * 0.18, 0.13, 0.06, 8, BEAM)


## Two walkways with fat posts, rope fenders and a lifebuoy. Open to the sky, for a sail.
static func _slip(k: MeshKit) -> void:
	for s: float in [-1, 1]:
		var x := 1.34 * s
		for i in 7:
			k.box(Vector3(x, -0.075, -1.28 + 0.41 * i), Vector3(0.34, 0.15, 0.40), PINE.lightened(0.16 + 0.07 * (i % 3)))
		k.box(Vector3(x, -0.25, 0), Vector3(0.20, 0.22, 3.0), BEAM)
		for z: float in [-1.22, 1.20]:
			var tall := 0.56 if z > 0.0 else 0.50
			k.rod(Vector3(x, -1.75, z), Vector3(x, tall, z), 0.135, 0.115, 8, BEAM.lightened(0.05))
			k.blob(Vector3(x, tall, z), Vector3(0.145, 0.085, 0.145), HONEY, 5, 9)
			# Rope wound round the post.
			for j in 4:
				k.rod(Vector3(x, 0.10 + j * 0.062, z), Vector3(x, 0.155 + j * 0.062, z), 0.150, 0.150, 9, ROPE.darkened(0.06 * (j % 2)), false)
		for i in 4:
			# Fenders along the inside, so nothing scrapes.
			var z := -0.72 + i * 0.50
			k.rod(Vector3(s * 1.175, -0.06, z), Vector3(s * 1.135, -0.24, z), 0.014, 0.014, 4, ROPE, false)
			k.blob(Vector3(s * 1.125, -0.42, z), Vector3(0.062, 0.20, 0.085), ROPE.lightened(0.10), 6, 8)
			k.blob(Vector3(s * 1.125, -0.42, z), Vector3(0.066, 0.05, 0.089), TILE, 3, 8)
	k.box(Vector3(0, -0.075, -1.39), Vector3(3, 0.15, 0.22), HONEY)
	_console(k, Vector3(1.30, 0, -1.17))
	# A taller post with the lantern and the lifebuoy.
	var at := Vector3(-1.34, 0, -1.22)
	k.rod(at, at + Vector3.UP * 2.06, 0.092, 0.072, 8, BEAM)
	var last := at + Vector3.UP * 2.02
	for i in range(1, 7):
		var a := PI * 0.62 * i / 6.0
		var next := at + Vector3(0.30 * (1.0 - cos(a)), 2.02 + 0.22 * sin(a), 0)
		k.rod(last, next, 0.040 - 0.003 * i, 0.037 - 0.003 * i, 6, BEAM, false)
		last = next
	var lamp := last - Vector3.UP * 0.34
	k.rod(lamp + Vector3.UP * 0.16, last, 0.012, 0.012, 4, ROPE, false)
	k.blob(lamp, Vector3(0.11, 0.14, 0.11), MeshKit.glow(Color("ffd18d"), 0.65), 5, 8)
	for y: float in [-0.13, 0.12]:
		k.rod(lamp + Vector3.UP * (y - 0.025), lamp + Vector3.UP * (y + 0.035), 0.11, 0.07, 8, WalnutModel.BRASS)
	var ring := at + Vector3(0, 1.10, 0.13)
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		k.rod(ring + Vector3(cos(a), sin(a), 0) * 0.20, ring + Vector3(cos(b), sin(b), 0) * 0.20, 0.062, 0.062, 7, Color("dd6a58") if (i / 2) % 2 else Color("f8ecd2"), false)


static func _console(k: MeshKit, at: Vector3) -> void:
	k.rod(at, at + Vector3.UP * 0.78, 0.080, 0.068, 12, BEAM)
	k.blob(at + Vector3.UP * 0.03, Vector3(0.125, 0.055, 0.125), BEAM.lightened(0.10), 6, 14)
	k.blob(at + Vector3.UP * 0.76, Vector3(0.13, 0.075, 0.14), HONEY, 7, 14)
	var bell := at + Vector3(-0.16, 0.60, 0.03)
	k.rod(bell - Vector3.UP * 0.08, bell, 0.105, 0.055, 14, WalnutModel.BRASS)
	k.blob(bell - Vector3.UP * 0.092, Vector3.ONE * 0.027, BEAM, 5, 8)
	k.rod(bell, bell + Vector3(0.15, 0.14, 0), 0.018, 0.018, 7, BEAM)


static func setup(base: Base, dock: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	root.basis = turn(dock)
	if dock.kind != COCONUT:
		base._mesh(root, Pieces.plain(dock.kind))
	if dock.kind == HOUSEBOAT:
		HouseboatDock.setup(base, dock, root, body)
		return
	if dock.kind == HAZEL:
		HazelDock.setup(base, dock, root, body)
		return
	if dock.kind == COCONUT:
		CocoDock.setup(base, dock, root, body)
		return
	if dock.kind == BalloonStage.KIND:
		BalloonStage.setup(base, dock, root, body)
		return
	var control := Vector3(1.30, 0.45, -1.17) if on_surface(dock.kind) else Vector3(1.25, 0.45, -1.25)
	base._block(body, control, Vector3(0.26, 0.90, 0.26))
	if dock.kind == SLIP:
		for s: float in [-1, 1]:
			base._block(body, Vector3(s * 1.34, -0.08, 0), Vector3(0.34, 0.16, 3))
			for z: float in [-1.22, 1.20]:
				base._block(body, Vector3(s * 1.34, -0.35, z), Vector3(0.24, 1.8, 0.24))
		base._block(body, Vector3(-1.34, 1.0, -1.22), Vector3(0.20, 2.0, 0.20))
		base._block(body, Vector3(0, -0.08, -1.39), Vector3(3, 0.16, 0.22))
		base._glow(root, Vector3(-0.92, 1.80, -1.22), Color("ffcd8b"), 8.0, 1.4)
		make_lines(dock, root)
		return
	if dock.kind == HOUSE:
		for s: float in [-1, 1]:
			base._block(body, Vector3(s * 1.34, -0.08, 0), Vector3(0.32, 0.16, 3))
			for z: float in [-1.25, 1.16]:
				base._block(body, Vector3(s * 1.34, 0.71, z), Vector3(0.21, 3.18, 0.21))
			base._block(body, Vector3(s * 0.74, 2.64, 0), Vector3(1.6, 0.12, 3.12), Basis(Vector3.BACK, -s * 0.39))
		base._block(body, Vector3(0, -0.08, -1.39), Vector3(3, 0.16, 0.22))
		base._glow(root, Vector3(-1.12, 1.85, -1.20), Color("ffcd8b"), 8.0, 1.4)
	else:
		# Solid ring segments follow the same edge as the water surface.
		for i in SIDES:
			var a := TAU * i / SIDES
			var b := TAU * (i + 1) / SIDES
			var points := PackedVector3Array([_inner(a), _inner(b), _outer(a), _outer(b)])
			for j in 4:
				points.append(points[j] - Vector3.UP * 0.17)
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			var col := CollisionShape3D.new()
			col.shape = shape
			body.add_child(col)
		if _water == null:
			var water := MeshKit.new()
			for i in SIDES:
				water.tri_out(Vector3.ZERO, _inner(i * TAU / SIDES), _inner((i + 1) * TAU / SIDES), Color.WHITE, Vector3.DOWN)
			_water = water.commit()
		var surface := base._mesh(root, _water, base._pool)
		surface.position.y = -0.25
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base._glow(root, Vector3(0, -0.95, 0), Color("ffcd8b"), 6.0, 1.1)
	if _wheel == null:
		var wheel := MeshKit.new()
		wheel.hoop(Vector3.ZERO, 0.21, 0.038, BEAM, Basis(Vector3.RIGHT, PI * 0.5), 28)
		for i in 6:
			var out := Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0)
			wheel.rod(Vector3.ZERO, out * 0.275, 0.021, 0.021, 9, HONEY, false)
			wheel.blob(out * 0.285, Vector3.ONE * 0.034, HONEY, 6, 10)
		wheel.rod(Vector3(0, 0, -0.030), Vector3(0, 0, 0.030), 0.074, 0.074, 14, WalnutModel.BRASS)
		for z: float in [-0.032, 0.032]:
			wheel.blob(Vector3(0, 0, z), Vector3(0.072, 0.072, 0.026), WalnutModel.BRASS, 6, 14)
		wheel.soften()
		_wheel = wheel.commit()
	var spin := base._mesh(root, _wheel)
	spin.position = Vector3(1.28, 1.34, -0.93) if dock.kind == HOUSE else Vector3(1.22, 0.85, -1.10)
	dock.parts["wheel"] = spin
	if dock.kind == HOUSE:
		make_cradle(dock, root)


static func make_cradle(dock: Base.Piece, root: Node3D) -> void:
	if _line == null:
		var line := MeshKit.new()
		line.rod(Vector3.ZERO, Vector3.DOWN, 0.017, 0.017, 5, ROPE, false)
		_line = line.commit()
		var cradle := MeshKit.new()
		for z: float in [-0.59, 0.59]:
			var last := Vector3(-1.02, 0.0, z)
			for i in range(1, 11):
				var a := PI * i / 10.0
				var next := Vector3(-cos(a) * 1.02, -sin(a) * 0.47, z)
				cradle.rod(last, next, 0.055, 0.055, 6, BEAM, false)
				cradle.rod(last + Vector3.UP * 0.042, next + Vector3.UP * 0.042, 0.027, 0.027, 5, ROPE, false)
				last = next
		_cradle = cradle.commit()
	dock.parts["cradle"] = WalnutModel.mesh(root, _cradle)
	var ropes: Array[MeshInstance3D] = []
	for z: float in [-0.59, 0.59]:
		for x: float in [-1.02, 1.02]:
			var line := WalnutModel.mesh(root, _line)
			line.position = Vector3(x, 2.37, z)
			ropes.append(line)
	dock.parts["ropes"] = ropes
	show_lift(dock, -1.62)


## Mooring lines from the posts to the boat, only there when something is tied up.
static func make_lines(dock: Base.Piece, root: Node3D) -> void:
	if _cord == null:
		var line := MeshKit.new()
		for i in 8:
			line.rod(Vector3.FORWARD * i / 8.0, Vector3.FORWARD * (i + 1) / 8.0, 0.021, 0.021, 5, ROPE, false)
		_cord = line.commit()
	var lines: Array[MeshInstance3D] = []
	for i in 4:
		var line := WalnutModel.mesh(root, _cord, Scenery.moving(Scenery.Motion.ROPE))
		line.extra_cull_margin = 0.5
		line.visible = false
		lines.append(line)
	dock.parts["lines"] = lines


static func tie(dock: Base.Piece, ship: Ship) -> void:
	if ship != null:
		ship.hangs = dock.kind == HAZEL
	var lines: Array = dock.parts.get("lines", [])
	for i in lines.size():
		var line: MeshInstance3D = lines[i]
		line.visible = ship != null and ship.berth == Ship.Berth.HELD
		if not line.visible:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var out := 1.20 if i >= 2 else -1.22
		var post := Vector3(side * 1.22, 0.16, out)
		var cleat := Vector3(side * 0.82, 0.56, 0.85 if i >= 2 else -0.85)
		if dock.kind == HOUSEBOAT:
			post = HouseboatDock.post(i)
			cleat = HouseboatDock.cleat(i)
		elif dock.kind == COCONUT:
			post = CocoDock.post(i)
			cleat = CocoDock.cleat(i)
		cleat += seen_from(dock, ship.global_position)
		var reach := cleat - post
		line.transform = Transform3D(Basis.looking_at(reach).scaled_local(Vector3(1, 1, reach.length())), post)
		line.set_instance_shader_parameter("rope_slack", clampf(0.30 - reach.length() * 0.10, 0.05, 0.25))


static func show_lift(dock: Base.Piece, height: float) -> void:
	if dock.kind == HAZEL:
		HazelDock.show_lift(dock, height)
		return
	if not dock.parts.has("wheel"):
		return
	dock.parts.wheel.rotation.z = height * 8.0
	if dock.kind == HOUSE:
		dock.parts.cradle.position.y = height
		for line: MeshInstance3D in dock.parts.ropes:
			line.scale.y = 2.37 - height
