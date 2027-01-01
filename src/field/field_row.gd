class_name FieldRow
extends RefCounted
## A field: a bed with six places like any other, only wide, low and as steep as the ground it lies on. So
## everything a planter can do it can too, and a tractor can drive over it.

const ACROSS := 0.95                 # from one place to the next
const DEEP := 0.46
const TOP := 0.12                    # the earth over the ground
const SIZE := Vector3(2.9, 0.30, 1.9)
const SNAP := 1.7                    # so close to where the next one would lie it goes there
const STEEP := 0.34                  # metres up for a metre along, more than that washes away

static var land: Terrain


static func center(slot: int) -> Vector3:
	return Vector3((slot % 3 - 1) * ACROSS, TOP, -DEEP if slot < 3 else DEEP)


static func nearest(here: Vector3) -> int:
	return clampi(roundi(here.x / ACROSS), -1, 1) + (1 if here.z < 0.0 else 4)


## Which way it lies, with the slope.
static func turn(p: Base.Piece) -> Basis:
	var level := Basis(Vector3.UP, p.yaw)
	if not p.parts.has("field_turn"):
		if land == null or not is_instance_valid(land):
			return level
		p.parts["field_turn"] = land.lean(p.pos.x, p.pos.z, 0.9) * level
	return p.parts.field_turn


static func at(p: Base.Piece, slot: int) -> Vector3:
	return p.pos + turn(p) * center(slot)


## Where the hammer puts the next one: against a field that lies there already, or where you look.
static func lay(base: Base, aim: Vector3, yaw: float, turns: int) -> Array:
	var rooms := base.world.neighbours.rooms
	rooms.index()
	var fields: Array = rooms.kinds.get(FieldData.ROW, [])
	var best: Array = []
	var least := SNAP
	for p: Base.Piece in fields:
		if p.pos.distance_squared_to(aim) > 30.0:
			continue
		for way: Vector3 in [Vector3(SIZE.x, 0, 0), Vector3(-SIZE.x, 0, 0), Vector3(0, 0, SIZE.z), Vector3(0, 0, -SIZE.z)]:
			var to := p.pos + way.rotated(Vector3.UP, p.yaw)
			var far := Vector2(to.x - aim.x, to.z - aim.z).length()
			if far < least and not fields.any(func(o: Base.Piece) -> bool: return Vector2(o.pos.x - to.x, o.pos.z - to.z).length() < 0.6):
				least = far
				best = [to, p.yaw]
	if best.is_empty():
		best = [aim, snappedf(yaw, PI / 4) + turns * PI / 4]
	best[0].y = base.world.terrain.height(best[0].x, best[0].z)
	return best


## Why it can't lie here, or "". Everything else a field shares with other things that stand about.
static func why_not(base: Base, pos: Vector3) -> String:
	var ground := base.world.terrain
	if absf(ground.height(pos.x, pos.z) - pos.y) > 0.15 or ground.is_cut(pos.x, pos.z):
		return "A field needs open ground"
	if pos.y < 0.35:
		return "Too close to the sea"
	return "Too steep for a field" if ground.slope(pos.x, pos.z) > STEEP else ""


# ------------------------------------------------------------------ how it looks

static func build(k: MeshKit) -> void:
	_earth(k)
	for i in Garden.PLACES:
		_ridge(k, center(i), Color("7f5d47"), false, false)


static func body() -> ArrayMesh:
	return FieldLooks.cached("field_body", _earth)


## Dark earth with soft edges and a furrow between the two rows. It goes down far enough for a hollow.
static func _earth(k: MeshKit) -> void:
	var dark := Color("6b4d3c")
	Homely._soft(k, Vector3(0, -0.10, 0), Vector3(SIZE.x + 0.06, 0.36, SIZE.z + 0.02), 0.07, dark)
	for z: float in [-SIZE.z * 0.5, 0.0, SIZE.z * 0.5]:
		k.blob(Vector3(0, 0.055, z), Vector3(SIZE.x * 0.49, 0.045, 0.055), dark.lightened(0.05), 4, 14)
	for i in 14:                                  # clods, so it isn't a board
		var x := -1.3 + 2.6 * fposmod(i * 0.618, 1.0)
		var z := [-0.90, -0.06, 0.05, 0.88][i % 4] as float
		k.blob(Vector3(x, 0.085, z), Vector3(0.045, 0.026, 0.038) * (1.0 + 0.4 * sin(i * 2.1)), dark.lightened(0.10 * (i % 2)), 3, 6)


static func soil(damp: float, rich: bool, firm: bool) -> ArrayMesh:
	var step := clampi(int(damp * 5.0), 0, 5)
	return FieldLooks.cached("field_soil%d%s%s" % [step, rich, firm], func(k: MeshKit) -> void:
		var c := Color("a67a58").lerp(Color("5e4335"), step / 5.0)
		_ridge(k, Vector3.ZERO, c.darkened(0.20) if rich else c, rich, firm), false)


## One place: a piece of a ridge, as long as the way to the next. Trodden firm it's flat and cracked.
static func _ridge(k: MeshKit, at_: Vector3, c: Color, rich: bool, firm: bool) -> void:
	k.blob(at_ + Vector3(0, -0.055, 0), Vector3(0.56, 0.062 if firm else 0.090, 0.345), c, 5, 14)
	if firm:
		for i in 3:
			k.box(at_ + Vector3(-0.22 + 0.2 * i, 0.007, 0.06 * (i - 1)), Vector3(0.16, 0.004, 0.012), c.darkened(0.25), Basis(Vector3.UP, 0.7 * i - 0.5))
		return
	for i in 9:
		var a := i * 2.4 + 0.3
		var r := 0.05 + i * 0.035
		k.blob(at_ + Vector3(cos(a) * r, 0.022 - 0.006 * (i / 3), sin(a) * r * 0.62), Vector3(0.042, 0.019, 0.032), c.lightened(0.10 + (0.12 if rich else 0.0) * (i % 2)), 3, 6)


## The crop of a place: two plants of it along the ridge. Plants of somebody's own stay one.
static func crop(id: String, step: int) -> ArrayMesh:
	if OwnPlants.is_own(id):
		return Pieces.crop(id, step)
	var key := "field_crop/%s/%d" % [Items.CROPS.get(id, {}).get("looks", id), step]
	if not FieldLooks._mesh.has(key):
		var one := Pieces.crop(id, step)
		var tool := SurfaceTool.new()
		for i in 2:
			var at_ := Transform3D(Basis(Vector3.UP, 2.1 * i + 0.4) * Basis.from_scale(Vector3.ONE * [1.06, 0.98][i]), Vector3(-0.24 + 0.47 * i, 0, [0.05, -0.05][i]))
			for s in one.get_surface_count():
				tool.append_from(one, s, at_)
		FieldLooks._mesh[key] = tool.commit()
	return FieldLooks._mesh[key]


static func furnish(base: Base, p: Base.Piece, root: Node3D, solid: StaticBody3D) -> void:
	root.basis = turn(p)
	Settings.draw_until(base._mesh(root, body()), 140.0)
	base._block(solid, Vector3(0, -0.10, 0), Vector3(SIZE.x, 0.38, SIZE.z))


# ------------------------------------------------------------------ the meadow under it

const MASK := 256                    # dots along the picture of what is ploughed
const DOT := 0.4                     # metres each

static var _mask: ImageTexture


static func inside(p: Base.Piece, at_: Vector3, more := 0.0) -> bool:
	var here := (at_ - p.pos).rotated(Vector3.UP, -p.yaw)
	return absf(here.x) < SIZE.x * 0.5 + more and absf(here.z) < SIZE.z * 0.5 + more and absf(here.y) < 1.5


## Grass doesn't come up through ploughed earth: shaders/plant.gdshader looks at this picture.
static func mow(plants: ShaderMaterial, rows: Array) -> void:
	if rows.is_empty():
		plants.set_shader_parameter("fields_from", Vector3.ZERO)
		return
	var middle := Vector3.ZERO
	for p: Base.Piece in rows:
		middle += p.pos / rows.size()
	var corner := Vector2(middle.x, middle.z) - Vector2.ONE * MASK * DOT * 0.5
	var img := Image.create_empty(MASK, MASK, false, Image.FORMAT_R8)
	for p: Base.Piece in rows:
		for i in range(-5, 6):
			for j in range(-4, 5):
				var at_ := p.pos + Vector3(i * 0.29, 0, j * 0.238).rotated(Vector3.UP, p.yaw)
				var dot := Vector2i(((Vector2(at_.x, at_.z) - corner) / DOT).floor())
				if dot.x >= 0 and dot.y >= 0 and dot.x < MASK and dot.y < MASK:
					img.set_pixelv(dot, Color.WHITE)
	if _mask == null:
		_mask = ImageTexture.create_from_image(img)
	else:
		_mask.update(img)
	plants.set_shader_parameter("fields", _mask)
	plants.set_shader_parameter("fields_from", Vector3(corner.x, corner.y, MASK * DOT))


# ------------------------------------------------------------------ the tractor over it

## Plants bend under something that drives over them and come up again behind it. 1 is upright.
static func bend(p: Base.Piece, over: Callable, delta: float) -> void:
	if not p.parts.has("garden_plants"):
		return
	var low: Dictionary = p.parts.get_or_add("field_low", {})
	for i: int in p.parts.garden_plants:
		var node: MeshInstance3D = p.parts.garden_plants[i]
		if not is_instance_valid(node) or not node.has_meta("garden_skin"):
			continue
		var want: float = over.call(at(p, i))
		var now: float = low.get(i, 1.0)
		if want == 1.0 and now == 1.0:
			continue
		now = lerpf(now, want, 1.0 - exp(-(16.0 if want < now else 5.0) * delta))
		now = 1.0 if now > 0.99 and want == 1.0 else now
		low[i] = now
		node.scale.y = (0.57 if node.get_meta("garden_skin")[3] else 1.0) * now
