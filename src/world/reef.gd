class_name Reef
extends Node3D
## Rock passages are shared by peers and servers. The gardens are local to the picture.

const SEED := 783409
const TILE := 75.0
const REACH := 82.0
const MIN_REACH := 57.0
const MAX_REACH := 111.0
const SHAFT_SPACING := 10.0
const SHAFTS := 4                 # by as many, for the hook glass
const CLOSE := 62.0               # from here on a garden is drawn with fewer sides
## Kelp woods around the home island, on the slope where it goes down. None in front of the pier.
const WOODS := [
	Vector2(14, -62), Vector2(20, -59), Vector2(-15, -63), Vector2(-24, -59), Vector2(31, -52), Vector2(-34, -52),
	Vector2(43, -36), Vector2(-44, -30), Vector2(47, -8), Vector2(-52, -6), Vector2(45, 24), Vector2(-50, 27), Vector2(27, 47), Vector2(-22, 50),
]
const K := ReefModels.Kind
# x, z, heading, outside span. Close neighbours share the same ridge or shelf.
const ARCH_SITES := [
	Vector4(80, 52, 0.42, 11.6), Vector4(95, 59, 0.54, 7.1),
	Vector4(57, 93, 0.1, 10.3), Vector4(63, 110, -0.18, 7.8),
	Vector4(-42, 104, 1.1, 12.8), Vector4(-75, 175, 0.69, 11.0),
	Vector4(148, -18, -0.5, 12.2), Vector4(166, -7, -0.73, 8.2),
	Vector4(203, 49, 0.7, 10.2), Vector4(285, -58, 1.12, 9.3),
	Vector4(-253, 31, 0.55, 11.2), Vector4(-310, 50, -1.14, 13.6),
	Vector4(-115, -217, 0.9, 11.7), Vector4(-195, -283, -0.54, 12.6),
	Vector4(222, -258, -0.69, 10.3), Vector4(289, -329, 0.47, 12.9),
	Vector4(38, -365, 1.36, 13.5), Vector4(-18, -417, -0.78, 9.3),
]
const GARDEN_ZONES := [
	["Home Island", 54], ["Kelp Shelf", 85], ["Coral Steps", 100],
	["Lighthouse Isle", 42], ["Lantern Trench", 22], ["Ferry Flats", 35],
	["Smoker Field", 34], ["The Well", 40],
]
const FEATURE_GARDENS := [
	Vector2(-13, -54), Vector2(-25, -46), Vector2(35, 40), Vector2(41, 44),
	Vector2(82, 46), Vector2(88, 53), Vector2(146, -14), Vector2(157, -17),
	Vector2(167, -12), Vector2(183, -17), Vector2(211, 48), Vector2(-112, -223),
	Vector2(223, -264), Vector2(43, -370), Vector2(-14, -413),
]
const WARM := [Color("ff9b8b"), Color("ffcc73"), Color("fc9fd2"), Color("ffaf75"), Color("a8e6aa")]
const KELP := [Color("ffd17e"), Color("ffa583"), Color("f3a3bd"), Color("eac989"), Color("a8db87")]
const MID := [Color("7ed8ce"), Color("b592ee"), Color("62c9b9"), Color("d296e8"), Color("99beeb")]
const DEEP := [Color("71f4ed"), Color("ac91ff"), Color("6ce6ff"), Color("e19cf0"), Color("a1f6b1")]
const SOFT := [K.GRASS, K.CARPET, K.PENDANT, K.STALKS, K.ANEMONE, K.KELP]

class Arch:
	var at := Transform3D.IDENTITY
	var width := 0.0
	var radius := 0.0
	var floor := 0.0
	var feet := PackedVector3Array()
	var hang := PackedVector3Array()
	var rock: MeshKit
	var bounds := AABB()
	var body: StaticBody3D

class Batch:
	var turns: Array[Transform3D] = []
	var tints := PackedColorArray()
	var reach := PackedFloat32Array()
	var tall := 0.0               # for what stands higher than its foot says
	var meshes: Array[MultiMesh] = []

var world: World
var arches: Array[Arch] = []
var _rng := RandomNumberGenerator.new()
var _pending := {}
var _rocks := {}
var _streams: Array = []
var _dirty := {}
var _dirty_spots := PackedVector2Array()
var _shafts: MultiMeshInstance3D


func _ready() -> void:
	arches = plan_arches()
	for arch in arches:
		_add_solid(arch)
	if DisplayServer.get_name() != "headless":
		_plan_picture()
		_finish_batches()
		_make_shafts()
		var water := Undersea.new()
		water.world = world
		add_child(water)
		world.base.child_entered_tree.connect(_base_changed)
		world.base.child_exiting_tree.connect(_base_changed)
		Settings.changed.connect(_settings_changed)
	set_process(_shafts != null)


## Where bubbles rise between the corals: [foot, how high they go]. For SeaAir. Without
## pictures nothing has been planted yet, so then it's worked out here, once.
func bubble_streams() -> Array:
	if _streams.is_empty():
		_plan_picture()
		_pending.clear()
		_rocks.clear()
	return _streams


func _height(p: Vector3) -> float:
	return world.terrain.height(p.x, p.z)


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func exclusions() -> PackedVector2Array:
	var out := PackedVector2Array([_flat(Scenery.LIGHTHOUSE), Vector2(26, -102)])
	for lens: Dictionary in SeaMap.LENS:
		out.append(lens.at)
	for bed: Vector3 in world.beds.spots:
		out.append(_flat(bed))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/caves.json"))
	for index: float in data.cut:
		var i := int(index)
		out.append(Vector2(i % Terrain.N, floori(float(i) / Terrain.N)) * Terrain.CELL - Vector2.ONE * Terrain.HALF)
	for run: PackedVector3Array in world.caves.runs:
		for end: Vector3 in [run[0], run[-1]]:
			if absf(end.y - _height(end)) < 4.0:
				out.append(_flat(end))
	return out


static func pier_distance(p: Vector2) -> float:
	var near := Vector2(clampf(p.x, -Scenery.PIER_HALF, Scenery.PIER_HALF),
		clampf(p.y, Scenery.PIER_END - 1.0, Scenery.PIER_START + 5.0))
	return p.distance_to(near)


func plan_arches() -> Array[Arch]:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var keep_clear := exclusions()
	var out: Array[Arch] = []
	for i in ARCH_SITES.size():
		var site: Vector4 = ARCH_SITES[i]
		for attempt in 20:
			var xz := Vector2(site.x, site.y) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (2.0 + attempt * 0.34)
			var turn := site.z + rng.randf_range(-0.26, 0.26)
			var arch := _arch(xz, turn, site.w, i % 4, rng)
			if arch == null or xz.length() < 75.0 + arch.radius or pier_distance(xz) < 14.0 + arch.radius:
				continue
			# The ferry is long. Leave room around the whole hull.
			if xz.distance_to(SeaMap.LENS[1].at) < 41.0 + arch.radius:
				continue
			if Array(keep_clear).any(func(p: Vector2) -> bool: return xz.distance_to(p) < 14.0 + arch.radius):
				continue
			if out.any(func(a: Arch) -> bool: return xz.distance_to(_flat(a.at.origin)) < a.radius + arch.radius + 3.0):
				continue
			out.append(arch)
			break
	return out


func _arch(xz: Vector2, turn: float, span: float, profile: int, rng: RandomNumberGenerator) -> Arch:
	var arch := Arch.new()
	var at := Vector3(xz.x, world.terrain.height(xz.x, xz.y), xz.y)
	arch.at = Transform3D(Basis(Vector3.UP, turn), at)
	# Start with a level swim lane, then seat each foot in its own patch of ground.
	var top := -INF
	var low := INF
	for x: float in [-1.0, 0.0, 1.0]:
		for z in range(-5, 6):
			var y := _height(arch.at * Vector3(x, 0, z))
			top = maxf(top, y)
			low = minf(low, y)
	if top - low > 3.2:
		return null
	arch.floor = top
	var y := top - at.y
	var half := span * 0.5
	var thick := rng.randf_range(0.77, 1.28)
	var shoulder := half - thick * 1.18
	var rise := rng.randf_range(4.35, 6.25)
	var lean := rng.randf_range(-0.75, 0.75)
	var feet_y := PackedFloat32Array()
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * shoulder, INF, 0)
		for dx: float in [-1.5, 0.0, 1.5]:
			for dz: float in [-1.6, 0.0, 1.6]:
				var p := arch.at * Vector3(foot.x + dx * thick, 0, dz * thick)
				foot.y = minf(foot.y, _height(p) - at.y - 0.85)
		feet_y.append(foot.y)
		arch.feet.append(arch.at * foot)
	var shelf := [0.68, 0.89, 0.56, 0.78]
	var left: float = shelf[profile]
	var right: float = shelf[(profile + 2) % 4]
	var path := PackedVector3Array([
		Vector3(-shoulder, feet_y[0], 0), Vector3(-shoulder + lean * 0.3, y + 1.4, -0.25),
		Vector3(-shoulder + lean, y + rise * left, -0.3),
		Vector3(-shoulder * 0.49 + lean, y + rise * (0.88 + left * 0.09), -0.39),
		Vector3(lean * 0.85, y + rise + rng.randf_range(-0.22, 0.38), 0.18),
		Vector3(shoulder * 0.55 + lean * 0.48, y + rise * rng.randf_range(0.87, 1.03), 0.12),
		Vector3(shoulder + lean * 0.45, y + rise * right, 0.49),
		Vector3(shoulder - lean * 0.18, y + 1.3, 0.29), Vector3(shoulder, feet_y[1], 0),
	])
	if top + rise + thick * 1.55 > -0.7:
		return null
	arch.rock = _arch_rock(path, half, thick, at.y, rng, arch)
	var first := arch.rock.verts[0]
	arch.bounds = AABB(arch.at * first, Vector3.ZERO)
	var min_x := first.x
	var max_x := first.x
	for p: Vector3 in arch.rock.verts:
		arch.bounds = arch.bounds.expand(arch.at * p)
		arch.radius = maxf(arch.radius, _flat(p).length())
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
	arch.width = max_x - min_x
	return arch


func _arch_rock(path: PackedVector3Array, half: float, thick: float, depth: float,
		rng: RandomNumberGenerator, arch: Arch) -> MeshKit:
	const SIDES := 7
	var rings: Array[PackedVector3Array] = []
	for i in path.size():
		var step := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var out := Vector3(-step.y, step.x, 0).normalized()
		if i == 0 or i == path.size() - 1:
			out = Vector3.LEFT if i == 0 else Vector3.RIGHT
		var ring := PackedVector3Array()
		for s in SIDES:
			var a := (s + 0.29 * (i % 2)) * TAU / SIDES
			var r := thick * rng.randf_range(0.76, 1.26)
			var p := path[i] + out * cos(a) * r + Vector3.BACK * sin(a) * r * 1.2
			p.x = clampf(p.x, -half, half)
			ring.append(p)
		rings.append(ring)
	var kit := MeshKit.new()
	var rock := Color("aaa196").lerp(Color("666987"), smoothstep(10.0, 70.0, -depth))
	var moss := Color("91a94c").lerp(Color("577d72"), smoothstep(13.0, 55.0, -depth))
	for i in rings.size() - 1:
		var inside := (path[i] + path[i + 1]) * 0.5
		for s in SIDES:
			var n := (s + 1) % SIDES
			var a := rings[i][s]
			var b := rings[i][n]
			var c := rings[i + 1][n]
			var d := rings[i + 1][s]
			var face := (a + b + c + d) * 0.25
			var color := rock
			var up := (face - inside).normalized().y
			if up > 0.24 and rng.randf() > 0.14:
				color = moss.lerp(rock, smoothstep(0.7, 1.0, absf(face.x) / half) * 0.42)
			kit.tri_out(a, b, c, color.darkened(rng.randf_range(0.0, 0.23)), inside)
			kit.tri_out(a, c, d, color.darkened(rng.randf_range(0.0, 0.23)), inside)
		if i in [2, 3, 4, 5]:
			# Tuck the roots into the underside, above the swim lane.
			var ring := rings[i]
			var bottom := ring[0]
			for p in ring:
				if p.y < bottom.y:
					bottom = p
			arch.hang.append(bottom + Vector3.UP * 0.09)
	for i: int in [0, rings.size() - 1]:
		for s in SIDES:
			kit.tri_out(path[i], rings[i][s], rings[i][(s + 1) % SIDES], rock, Vector3.UP * 100.0)
	# The exposed sides have slabs and buttresses that break up the arch's outline.
	for side: int in [-1, 1]:
		var step := path[1 if side < 0 else 7]
		var w := minf(0.84, half * 0.17)
		var foot := Vector3(side * (half - w * 1.2), 0, step.z + side * 0.51)
		foot.y = _height(arch.at * foot) - arch.at.origin.y + 0.06
		kit.blob(foot, Vector3(w, rng.randf_range(0.84, 1.7), thick * 1.24),
			moss.darkened(0.21), 4, 6, 0.18, rng, rock.darkened(0.13))
	var ridge := path[3].lerp(path[4], rng.randf_range(0.2, 0.8)) + Vector3.UP * thick * 0.69
	kit.blob(ridge, Vector3(half * 0.24, thick * 0.48, thick * 0.88), moss, 3, 6, 0.19, rng, rock)
	return kit


func _add_solid(arch: Arch) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(arch.rock.verts)
	var col := CollisionShape3D.new()
	col.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = World.ROCK
	body.collision_mask = 0
	body.transform = arch.at
	body.add_child(col)
	add_child(body)
	arch.body = body


## The host rejects new pieces that would reach into an arch.
func blocks_build(at: Vector3, size: Vector3, yaw: float) -> bool:
	var center := at + Vector3.UP * size.y * 0.5
	var r := Vector2(size.x, size.z).length() * 0.5
	var box := AABB(center - Vector3(r, size.y * 0.5, r), Vector3(r * 2.0, size.y, r * 2.0))
	if not arches.any(func(a: Arch) -> bool: return a.bounds.intersects(box)):
		return false
	var probe := BoxShape3D.new()
	probe.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	query.collision_mask = World.ROCK
	query.exclude = [world.terrain.get_rid(), world.caves.get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _plan_picture() -> void:
	_pending.clear()
	_streams.clear()
	_rocks.clear()
	_rng.seed = SEED + 1
	for i in arches.size():
		var arch := arches[i]
		_batch_arch(arch)
		for p in arch.hang:
			for offset: float in [-0.31, 0.32]:
				var local := p + Vector3(offset, 0, 0.09)
				var at := arch.at * local
				var size := clampf((at.y - arch.floor - 2.6) / 1.75, 0.0, 0.94)
				if size > 0.26:
					var tint: Color = Color("c3d5a2") if at.y > -45.0 else _palette(at)[_rng.randi_range(0, 4)]
					_plant(K.PENDANT, at, size, tint, 1.0)
		if i % 3 == 0:
			_garden(_flat(arch.at.origin), 3.4, 17, true)
		if arch.floor > -16.0:
			for side: float in [-1.0, 1.0]:
				var by := arch.at * Vector3(side * arch.width * 0.49, 0, -2.8)
				_meadow(_flat(by), 3.4, 21)
	for center in FEATURE_GARDENS:
		_garden(center, 7.5, 43, true)
	_woods()
	for plan: Array in GARDEN_ZONES:
		var zone := SeaMap.zone_rect(plan[0])
		for i: int in range(plan[1]):
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf())
			var center := Vector2(zone[1] + cos(a) * r * zone[3], zone[2] + sin(a) * r * zone[4])
			var radius := _rng.randf_range(3.0, 10.5)
			_garden(center, radius, _rng.randi_range(14, 35))
			if i % 3 == 0 and world.terrain.height(center.x, center.y) > -22.0:
				_meadow(center + Vector2(cos(a), sin(a)) * radius, 5.4, 27)


## Kelp in clumps, with fans and stones at its foot. It throws its own dice, so the gardens stay
## where they were.
func _woods() -> void:
	var was := _rng.state
	_rng.seed = SEED + 7
	for center: Vector2 in WOODS:
		for i in 13:
			var at := center + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 5.5
			var p := Vector3(at.x, 0, at.y)
			p.y = _height(p)
			var turn := _rng.randf()
			if p.y > -4.0 or p.y < -26.0 or absf(p.x) < 9.5 and p.z < -20.0 or not _garden_ground(p):
				continue
			var kind: K = K.FAN if i % 5 == 1 else (K.BOULDER if i % 6 == 2 else K.KELP)
			if kind == K.KELP:
				# The crowns stay well under the waves, and out of the way of a boat.
				var size := minf(lerpf(0.75, 1.25, turn), (-p.y - 1.9) / 9.2)
				if size > 0.3:
					_plant(kind, p - Vector3(0, 0.1, 0), size, Color.WHITE, 0.6)
			else:
				_plant(kind, p, lerpf(0.9, 1.45, turn), _palette(p)[int(turn * 4.99)] if kind == K.FAN else Color("b9cfb2"), _footprint(kind))
	_rng.state = was


func _meadow(center: Vector2, radius: float, count: int) -> void:
	for i in count:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * radius
		var p := Vector3(center.x + cos(a) * r, 0, center.y + sin(a) * r)
		p.y = _height(p)
		if p.y > -1.3 or p.y < -24.0 or pier_distance(_flat(p)) < 3.0 or not _garden_ground(p):
			continue
		var kind := K.CARPET if i % 5 < 2 and p.y > -14.0 else K.GRASS
		var size := _rng.randf_range(0.65, 1.27)
		var tint := Color("d2e8ab") if i % 3 == 0 else Color("b7d3ac")
		_plant(kind, p, size, tint, size * _footprint(kind))


func _palette(p: Vector3) -> Array:
	if p.y < -45.0:
		return DEEP
	if p.y < -15.0:
		return MID
	return KELP if SeaMap.zone_at(p.x, p.z) == "Kelp Shelf" else WARM


func _garden(center: Vector2, radius: float, count: int, feature := false) -> void:
	var y := world.terrain.height(center.x, center.y)
	if y > -1.5 or world.terrain.is_cut(center.x, center.y) or pier_distance(center) < 4.0:
		return
	var deep := y < -45.0
	var choice: Array = [K.BRAIN, K.TABLE, K.BRANCH, K.FAN, K.SPONGE, K.ANEMONE]
	if deep:
		choice = [K.STALKS, K.STALKS, K.STALKS, K.FAN, K.SPONGE, K.ANEMONE]
	var lead: K = choice[_rng.randi_range(0, choice.size() - 1)]
	var second: K = choice[_rng.randi_range(0, choice.size() - 1)]
	var color := _rng.randi_range(0, 4)
	var meadow := y > -28.0 and _rng.randf() < 0.78
	for i in count:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * radius
		var p := Vector3(center.x + cos(a) * r, 0, center.y + sin(a) * r)
		p.y = _height(p)
		if absf(p.y - y) > (8.0 if deep else 4.5) or p.y > -1.1 or not _garden_ground(p):
			continue
		var kind := lead if i % 7 < 4 else second
		if feature and i in [1, 2, 3, 4, 5, 6]:
			kind = choice[i - 1]
		elif i == 0 or i == 13:
			kind = K.BOULDER
		elif i == 7 and not deep:
			kind = K.CLAM
		elif i == 8 and not deep:
			kind = K.URCHIN
		elif i == 9 and (feature or _rng.randf() < 0.31):
			if deep:
				_plant(K.VENT, p, 1.0, Color.WHITE, 0.74)
			if not deep or p.y < -50.0:
				_plant(K.BUBBLES, p + Vector3.UP * (0.5 if deep else 0.02),
					minf(1.0, -p.y / 7.0), Color.WHITE, 0.38)
			continue
		elif meadow and i % 7 in [3, 5, 6]:
			kind = K.CARPET if p.y > -14.0 and i % 3 == 0 else K.GRASS
		var size := _rng.randf_range(0.56, 1.26)
		if kind in [K.BOULDER, K.TABLE, K.BRANCH, K.FAN, K.STALKS]:
			size *= 1.28 if feature else 1.06
		var tint: Color = _palette(p)[(color + int(i % 4 == 0)) % 5]
		if kind in [K.GRASS, K.CARPET, K.BOULDER]:
			tint = Color("c7dfbe") if p.y > -15.0 else Color("a9cbd2")
			if deep:
				tint = Color("666f92")
		elif kind == K.URCHIN or kind == K.CLAM:
			tint = Color("ffe4e7")
		elif deep and kind == K.FAN:
			tint = tint.darkened(0.12)
		elif kind == K.FAN and not feature:
			size *= 0.83
		if kind == K.CARPET:
			size *= 1.12
		_plant(kind, p, size, tint, size * _footprint(kind))


func _garden_ground(p: Vector3) -> bool:
	if world.terrain.is_cut(p.x, p.z) or world.terrain.slope(p.x, p.z) > 1.2:
		return false
	for arch in arches:
		if _flat(p).distance_squared_to(_flat(arch.at.origin)) > (arch.radius + 1.0) ** 2:
			continue
		var q := arch.at.affine_inverse() * p
		# Keep the lane low and open, with plants along the sides.
		if absf(q.x) < 1.55 and absf(q.z) < 4.8:
			return false
		for foot in arch.feet:
			if _flat(foot).distance_squared_to(_flat(p)) < 1.45 ** 2:
				return false
	return true


static func _footprint(kind: K) -> float:
	match kind:
		K.BOULDER, K.CARPET, K.TABLE: return 1.24
		K.BRANCH, K.FAN, K.CLAM: return 0.99
		_: return 0.75


static func _tile(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.z / TILE))


func _batch_arch(arch: Arch) -> void:
	var tile := _tile(arch.at.origin)
	var kit: MeshKit = _rocks.get_or_add(tile, MeshKit.new())
	for i in arch.rock.verts.size():
		kit.verts.append(arch.at * arch.rock.verts[i] - _tile_center(tile))
		kit.norms.append(arch.at.basis * arch.rock.norms[i])
		kit.cols.append(arch.rock.cols[i])


func _plant(kind: K, p: Vector3, size: float, tint: Color, footprint: float) -> void:
	var tile := _tile(p)
	var by_kind: Dictionary = _pending.get_or_add(tile, {})
	var batch: Batch = by_kind.get(kind)
	if batch == null:
		batch = Batch.new()
		batch.tall = 9.2 if kind == K.KELP else 0.0
		by_kind[kind] = batch
	var turn := Basis(Vector3.UP, _rng.randf() * TAU)
	if kind in [K.CARPET, K.CLAM, K.URCHIN]:
		turn = world.terrain.lean(p.x, p.z, 0.7) * turn
	batch.turns.append(Transform3D(turn.scaled(Vector3.ONE * size), p))
	tint.a = 0.0
	batch.tints.append(tint)
	batch.reach.append(footprint)
	if kind == K.BUBBLES:
		_streams.append([p, 5.6 * size])


## One look for all stone under water.
static var _stone: ShaderMaterial


static func stone_look() -> ShaderMaterial:
	if _stone == null:
		_stone = ShaderMaterial.new()
		_stone.shader = preload("res://shaders/sea_stone.gdshader")
	return _stone


static func _tile_center(tile: Vector2i) -> Vector3:
	return Vector3((tile.x + 0.5) * TILE, 0, (tile.y + 0.5) * TILE)


func _finish_batches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	var lean_rng := RandomNumberGenerator.new()
	lean_rng.seed = SEED + 2
	var models := {}
	var lean := {}
	var materials := {}
	for kind: K in K.values():
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/reef.gdshader")
		match kind:
			K.GRASS, K.ANEMONE, K.STALKS: mat.set_shader_parameter("motion", 1)
			K.PENDANT: mat.set_shader_parameter("motion", 2)
			K.CLAM: mat.set_shader_parameter("motion", 3)
			K.BUBBLES: mat.set_shader_parameter("motion", 4)
			K.FAN: mat.set_shader_parameter("lace", true)
		# At night the soft ones shine a little, each kind in its own measure.
		mat.set_shader_parameter("bloom", {K.ANEMONE: 1.0, K.BRANCH: 0.55, K.FAN: 0.7, K.BRAIN: 0.4, K.TABLE: 0.35, K.SPONGE: 0.25}.get(kind, 0.0))
		mat.set_shader_parameter("mottle", 0.13 if kind == K.CARPET else 0.0)
		mat.set_shader_parameter("shades", {K.CARPET: 0.25, K.VENT: 0.2}.get(kind, 0.45))
		materials[kind] = mat
		if kind == K.BOULDER:
			mat.shader = preload("res://shaders/sea_stone.gdshader")
			mat.set_shader_parameter("in_garden", true)
		if kind == K.KELP:
			mat.shader = preload("res://shaders/kelp.gdshader")
			mat.set_shader_parameter("in_garden", true)
			mat.set_shader_parameter("sway", 0.009)
		if kind != K.BUBBLES:
			Undersea.care(mat)
		if kind != K.ARCH:
			models[kind] = ReefModels.make(kind, rng)
			lean[kind] = ReefModels.make(kind, lean_rng, true)
	for tile: Vector2i in _pending:
		var center := _tile_center(tile)
		var batches: Dictionary = _pending[tile]
		for kind: K in batches:
			var batch: Batch = batches[kind]
			var low := INF
			var high := -INF
			for at in batch.turns:
				low = minf(low, at.origin.y)
				high = maxf(high, at.origin.y)
			for near: bool in [true, false]:
				var node := _multimesh((models if near else lean)[kind], materials[kind], center, batch.turns.size(),
					kind in SOFT, low - 3.0, high + (7.0 if kind == K.BUBBLES else (12.0 if kind == K.KELP else 4.5)), 1 if near else 2)
				batch.meshes.append(node.multimesh)
				node.visible = kind != K.BUBBLES          # SeaAir draws those, round ones
				for i in batch.turns.size():
					var at := batch.turns[i]
					at.origin -= center
					node.multimesh.set_instance_transform(i, at)
			_paint(batch)
	for tile: Vector2i in _rocks:
		var model := FishKit.shared(ReefModels.rounded(_rocks[tile]).commit())
		var bounds := model.get_aabb()
		var node := _multimesh(model, stone_look(), _tile_center(tile), 1, false,
			bounds.position.y, bounds.end.y)
		var mm := node.multimesh
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, Color(1, 1, 1, 0))
	_rocks.clear()


func _multimesh(model: Mesh, mat: Material, center: Vector3, count: int, soft: bool,
		low: float, high: float, tier := 0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = model
	mm.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = center
	# Keep range checks centred on the tile and leave room for wind and bubbles.
	var edge := TILE * 0.5 + 8.0
	node.custom_aabb = AABB(Vector3(-edge, low, -edge), Vector3(edge * 2.0, high - low, edge * 2.0))
	Settings.draw_until(node, CLOSE if tier == 1 else REACH, CLOSE if tier == 2 else 0.0)
	_limit_range(node)
	if soft:
		node.add_to_group("meadow")
		mm.visible_instance_count = ceili(count * Settings.now.plants)
	add_child(node)
	return node


func _make_shafts() -> void:
	var kit := MeshKit.new()
	var a := Vector3(-1, 0, 0)
	var b := Vector3(1, 0, 0)
	var c := Vector3(1, -11, 0)
	var d := Vector3(-1, -11, 0)
	kit.tri(a, b, c, Color.WHITE)
	kit.tri(a, c, d, Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/reef_shafts.gdshader")
	_shafts = _multimesh(kit.commit(), mat, Vector3.ZERO, SHAFTS * SHAFTS, false, -18.0, 0.0)
	for z in SHAFTS:
		for x in SHAFTS:
			var at := Vector3(x - (SHAFTS - 1) * 0.5, 0, z - (SHAFTS - 1) * 0.5) * SHAFT_SPACING + Vector3(0, -0.28, 0)
			_shafts.multimesh.set_instance_transform(z * SHAFTS + x, Transform3D(Basis.IDENTITY, at))
	_shafts.visible = false


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		_shafts.visible = false
		return
	var at := camera.global_position
	# The picture itself has its beams from the veil (Undersea). These are for the hook glass.
	if at.y < 6.0 and HookGlass.looking:
		# They lean the way the sun shines, but never lie down.
		var way := -world.mood.sun.global_basis.z
		var lean := (Vector2(way.x, way.z) / maxf(-way.y, 0.2)).limit_length(0.85)
		(_shafts.material_override as ShaderMaterial).set_shader_parameter("slant", lean)


func _settings_changed(key: String) -> void:
	if key == "distance":
		for child in get_children():
			if child is MultiMeshInstance3D:
				_limit_range(child)


static func _limit_range(node: MultiMeshInstance3D) -> void:
	# Even Near covers a tile corner. Far can reach at most three tile centres per axis.
	if float(node.get_meta("far")) == CLOSE:
		# On the light settings the simple one does for everything.
		node.visibility_range_end = CLOSE if Settings.now.distance >= 1.0 else 0.01
		return
	node.visibility_range_begin = CLOSE if Settings.now.distance >= 1.0 and node.get_meta("near") > 0.0 else 0.0
	node.visibility_range_end = clampf(node.visibility_range_end, MIN_REACH, MAX_REACH)


func _base_changed(node: Node) -> void:
	if not node is Node3D:
		return
	var p: Vector3 = node.position
	var around := Vector3(7.0, 0, 7.0)
	var low := _tile(p - around)
	var high := _tile(p + around)
	if _dirty.is_empty():
		_refresh_cover.call_deferred()
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			_dirty[Vector2i(x, z)] = true
	_dirty_spots.append(Vector2(p.x, p.z))


## A piece only hides the plants right around it, so only those are looked at again.
## Asking the base about every plant of a 75 m tile held up the frame for 10 to 60 ms.
func _refresh_cover() -> void:
	if not is_inside_tree():
		return
	for tile: Vector2i in _dirty:
		var batches: Dictionary = _pending.get(tile, {})
		for batch: Batch in batches.values():
			_paint(batch, _dirty_spots)
	_dirty.clear()
	_dirty_spots.clear()


func _paint(batch: Batch, near := PackedVector2Array()) -> void:
	for i in batch.turns.size():
		var at := batch.turns[i].origin
		if not near.is_empty() and not _close_to(Vector2(at.x, at.z), near, 7.0 + batch.reach[i]):
			continue
		var color := batch.tints[i]
		color.a = float(covered(at, batch.reach[i]) or batch.tall > 0.0 and world.base.reef.sea.hides(at, 1.0, batch.tall * batch.turns[i].basis.y.length()))
		batch.tints[i] = color
		for mesh in batch.meshes:
			mesh.set_instance_custom_data(i, color)


static func _close_to(at: Vector2, spots: PackedVector2Array, reach: float) -> bool:
	for spot: Vector2 in spots:
		if absf(spot.x - at.x) < reach and absf(spot.y - at.y) < reach:
			return true
	return false


func covered(at: Vector3, radius: float) -> bool:
	if WarmSprings.close(at, radius + 1.4) or NightPlaces.close(at, radius):
		return true
	if at.y < -3.0 and not world.caves.is_inside(at + Vector3.UP * 0.5):
		# Under water only what's really in the way goes: a raised room keeps its reef.
		return world.base.reef.sea.hides(at, radius, radius * 1.6 + 0.4) or world.base.reef.stands_on(at, radius) or world.base.reef.boarded(at, radius)
	if at.y < -0.6 and world.base.farm.ground.hides(at, radius * 0.7, radius):
		return true
	return world.base.covers(at, 0.0) or world.base.covers(at, radius)
