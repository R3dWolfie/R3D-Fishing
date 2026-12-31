class_name Tower
## A lighthouse of your own: where it may stand, what's solid about it, the light at night, and what it
## does. Boats find home by it, and guests find a restaurant near it a little sooner in the evening.

const FOOT := 2.7                  # half of what it stands on
const REACH := 90.0                # from its foot to the sign of a restaurant
const PULL := 0.82                 # of the time between two boats, after noon
const EVENING := 0.42
const TURN := 0.42                 # how fast the light goes round, on the world's clock
const SUN := 0.06                  # it burns while the sun is lower than this

static var _of := {}
static var _made := {}


static func _once(key: String, build: Callable, soft := true) -> ArrayMesh:
	if not _made.has(key):
		var k := MeshKit.new()
		build.call(k)
		if soft:
			k.soften()
		_made[key] = k.commit()
	return _made[key]


## The one that stands in this world, or null.
static func of(base: Base) -> Base.Piece:
	if base == null:
		return null
	var row: Array = _of.get(base.get_instance_id(), [-1, -1, null])
	if row[0] != base.pieces.size() or row[1] != base._next_id or row[2] != null and base.pieces.get(row[2].id) != row[2]:
		row = [base.pieces.size(), base._next_id, null]
		for p: Base.Piece in base.pieces.values():
			if p.kind == GrandData.TOWER:
				row[2] = p
				break
		_of[base.get_instance_id()] = row
	return row[2]


static func why_not(base: Base, pos: Vector3) -> Variant:
	if of(base) != null:
		return "One lighthouse is enough for these waters"
	if Vector2(pos.x - Scenery.SHOP.x, pos.z - Scenery.SHOP.z).length() < 9.0:
		return "Too close to the shop"
	if Vector2(pos.x - Scenery.LIGHTHOUSE.x, pos.z - Scenery.LIGHTHOUSE.z).length() < 16.0:
		return "The old lighthouse is right here"
	if base.is_room(Pieces.cell_of(pos + Vector3.UP * 0.2)):
		return "Needs open sky above it"
	for i in 17:
		var spot := pos + (TowerLooks.way(i * 22.5) * FOOT if i < 16 else Vector3.ZERO)
		var y := base._surface_under(Vector3(spot.x, pos.y, spot.z))
		if absf(y - pos.y) > (0.95 if y < pos.y else 0.32):
			return "Needs level ground, or a floor three by three"
	# Whatever is built from here up to the roof.
	for k: Vector4i in base.slots:
		var at := Base._edge_mid(k) if k.w > 1 else Pieces.center(Vector3i(k.x, k.y, k.z))
		if at.y < pos.y - (2.0 if k.w == 1 else 1.0) or at.y > pos.y + TowerLooks.PEAK:
			continue
		var near := (Vector2(at.x - pos.x, at.z - pos.z).abs() - Vector2(1.5, 1.5)).max(Vector2.ZERO).length() if k.w < 2 else Vector2(at.x - pos.x, at.z - pos.z).length() - 1.0
		if near < FOOT and not (k.w == 0 and absf(at.y - pos.y) < 0.36):
			return "Needs open sky above it" if at.y > pos.y + 1.0 and k.w < 2 else "Leave room round it"
	return null


## Nothing is built through its walls.
static func in_the_way(base: Base, at: Vector3) -> String:
	var p := of(base)
	if p != null and Vector2(at.x - p.pos.x, at.z - p.pos.z).length() < FOOT + 1.3 and at.y > p.pos.y - 2.0 and at.y < p.pos.y + TowerLooks.PEAK:
		return "The lighthouse stands here"
	return ""


static func inside(base: Base, at: Vector3) -> bool:
	var p := of(base)
	return p != null and Vector2(at.x - p.pos.x, at.z - p.pos.z).length() < 1.95 and at.y > p.pos.y - 0.3 and at.y < p.pos.y + TowerLooks.EAVES + 0.5


## Where rain stops over a spot, -INF when it falls past.
static func rain_stop(base: Base, x: float, z: float) -> float:
	var p := of(base)
	if p == null:
		return -INF
	var far := Vector2(x - p.pos.x, z - p.pos.z).length()
	return p.pos.y + (TowerLooks.EAVES + 0.3 if far < 2.6 else TowerLooks.TOP) if far < 3.1 else -INF


## A restaurant with a light by it is easy to find in the evening.
static func pull(base: Base, at: Vector3) -> float:
	var p := of(base)
	return PULL if p != null and Clock.part() > EVENING and Vector2(at.x - p.pos.x, at.z - p.pos.z).length() < REACH else 1.0


static func burns() -> bool:
	return Clock.sun() < SUN


# ------------------------------------------------------------------ in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	_solid(base, body)
	if Net.dedicated:
		return
	for part: Array in [["walls", TowerLooks._walls, true], ["frames", TowerLooks._frames.bind(false), false], ["crown", TowerLooks._crown, false], ["lining", TowerLooks._lining, false], ["frames_in", TowerLooks._frames.bind(true), false], ["inside", TowerLooks._inside, false]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _once(part[0], part[1])
		mi.material_override = base._wood
		if not part[2]:
			mi.set_meta("keep_color", true)
		if part[0] in ["lining", "frames_in", "inside"]:
			Settings.draw_until(mi, 60.0)
		root.add_child(mi)
	var pane := base._mesh(root, _once("panes", TowerLooks._panes, false), base._glass)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.set_meta("keep_color", true)
	var vane := base._mesh(root, _once("vane", TowerLooks._vane))
	vane.position.y = TowerLooks.PEAK + 0.36
	vane.set_meta("keep_color", true)
	var lamp := base._mesh(root, _once("lamp", TowerLooks._lamp))
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.set_meta("keep_color", true)
	Settings.draw_until(lamp, 400.0)
	base._mesh(root, _once("lens", TowerLooks._lens)).set_meta("keep_color", true)
	for y: float in [2.7, 5.6, TowerLooks.EAVES - 0.35]:
		var turn := TowerLooks.FROM + (y - 2.0 - TowerLooks.FLOOR) / TowerLooks.RISE * 360.0 + 180.0
		var at := TowerLooks.at(turn, 0.75, y)
		var light := base._glow(root, at, Color("ffd6a0"), 5.0, 1.15)
		light.distance_fade_begin = 28.0
		light.distance_fade_length = 10.0
	var beam := Node3D.new()
	beam.position.y = TowerLooks.LAMP
	root.add_child(beam)
	var box := BoxMesh.new()
	box.size = Vector3(16, 16, 300)
	var flat := QuadMesh.new()
	flat.size = Vector2(2, 2)
	for part: Array in [[box, preload("res://shaders/own_beam.gdshader"), 160.0], [flat, preload("res://shaders/light_flare.gdshader"), 180.0]]:
		var shine := MeshInstance3D.new()
		shine.mesh = part[0]
		var mat := ShaderMaterial.new()
		mat.shader = part[1]
		mat.render_priority = 12
		shine.material_override = mat
		shine.extra_cull_margin = part[2]
		shine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.add_child(shine)
	var glow := OmniLight3D.new()
	glow.omni_range = 26.0
	glow.light_energy = 2.2
	glow.light_color = Color("ffeabd")
	beam.add_child(glow)
	p.parts["beam"] = beam
	p.parts["lamp"] = lamp
	p.parts["vane"] = vane
	beam.visible = burns()


## Every picture: the light goes round, and the fish on the roof looks into the wind.
static func turn(base: Base) -> void:
	var p := of(base)
	if p == null or not p.parts.has("beam"):
		return
	var beam: Node3D = p.parts.beam
	beam.visible = burns()
	if beam.visible:
		beam.rotation.y = fposmod(Clock.now * TURN, TAU)
	if base.world != null:
		var wind := base.world.wind_at(p.pos + Vector3.UP * 12.0)
		if wind.length_squared() > 0.01:
			var vane: Node3D = p.parts.vane
			vane.rotation.y = lerp_angle(vane.rotation.y, atan2(wind.x, wind.y) - p.yaw + 0.10 * sin(Clock.now * 1.3), 0.03)


static func dress(_base: Base, _p: Base.Piece) -> void:
	pass


static func _wedge(body: StaticBody3D, a: float, b: float, r0: float, r1: float, ya: float, yb: float, thick: float) -> void:
	var points := PackedVector3Array()
	for down: float in [0.0, thick]:
		points.append_array([TowerLooks.at(a, r0, ya - down), TowerLooks.at(a, r1, ya - down), TowerLooks.at(b, r0, yb - down), TowerLooks.at(b, r1, yb - down)])
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)


static func _round(body: StaticBody3D, r: float, low: float, high: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = high - low
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = (low + high) * 0.5
	body.add_child(col)


static func _solid(base: Base, body: StaticBody3D) -> void:
	var L := TowerLooks
	_round(body, 1.95, -0.6, L.FLOOR)
	base._block(body, Vector3(0, L.FLOOR * 0.5 - 0.3, 2.10), Vector3(1.24, L.FLOOR + 0.6, 0.7))
	# The steps outside are a slope as well: a round foot gets stuck on an edge that low.
	var ramp := ConvexPolygonShape3D.new()
	var corners := PackedVector3Array()
	for x: float in [-0.83, 0.83]:
		corners.append_array([Vector3(x, L.FLOOR, 2.44), Vector3(x, L.FLOOR, 2.10), Vector3(x, -0.36, 3.56), Vector3(x, -0.6, 3.56), Vector3(x, -0.6, 2.10)])
	ramp.points = corners
	var slope := CollisionShape3D.new()
	slope.shape = ramp
	body.add_child(slope)
	_round(body, L.POST, L.FLOOR, L.TOP + 1.05)
	# The stairs are a smooth slope for feet, in short bits.
	var bits := ceili((L.TO - L.FROM) / 15.0)
	for i in bits:
		var a := lerpf(L.FROM, L.TO, float(i) / bits)
		var b := lerpf(L.FROM, L.TO, float(i + 1) / bits)
		_wedge(body, a, b, 0.12, 1.88, L.stair(a), L.stair(b), 0.10)
	for i in 7:
		_wedge(body, L.TO + L.LANDING * i / 7.0, L.TO + L.LANDING * (i + 1) / 7.0, 0.12, 1.88, L.TOP, L.TOP, 0.14)
	var end := L.TO + L.LANDING - 2.0
	base._block(body, L.at(end, 1.02, L.TOP + 0.46), Vector3(0.08, 0.92, 1.6), Basis(Vector3.UP, deg_to_rad(end)))
	for i in int(360.0 / L.STEP):
		var a := i * L.STEP
		var middle := a + L.STEP * 0.5
		var turn := Basis(Vector3.UP, deg_to_rad(middle))
		var door := absf(wrapf(middle, -180.0, 180.0)) < L.STEP
		var low := L.FLOOR + L.DOOR_TALL if door else -0.6
		var high := L.TOP - 0.1
		base._block(body, L.at(middle, 1.95, (low + high) * 0.5), Vector3(0.56, high - low, 0.26), turn)
		if not door:
			base._block(body, L.at(middle, 2.22, 0.45), Vector3(0.64, 2.1, 0.46), turn)
			base._block(body, L.at(middle, 1.90, (L.TOP + L.EAVES) * 0.5), Vector3(0.54, L.EAVES - L.TOP + 0.2, 0.14), turn)
		_wedge(body, a, a + L.STEP, 1.80, L.BALCONY + 0.04, L.TOP, L.TOP, 0.2)
		base._block(body, L.at(middle, L.BALCONY - 0.07, L.TOP + 0.95), Vector3(0.84, 1.9, 0.12), turn)       # higher than it looks: a hop mustn't end down there
	_round(body, 2.3, L.EAVES + 0.06, L.EAVES + 0.7)
	_round(body, 1.3, L.EAVES + 0.7, L.EAVES + 1.4)
