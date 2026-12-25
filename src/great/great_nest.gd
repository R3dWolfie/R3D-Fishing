class_name GreatNest
extends Node3D
## Behind the rock gate stands an island that's hollow: a warm hall where she sleeps, curled round a bank of
## sand. In here everything is said in its own measure: the middle of the hall at the height of the water, +Z to
## the way in. The light is hers alone (shaders/nest_light.gdshaderinc).

const FROM_GATE := 480.0
const WIDE := 268.0                  # the hall, from the middle to the wall
const HIGH := 152.0
const ISLE := 332.0                  # and the island round it
const MOUTH := 396.0                 # there the way in begins, out at sea
const SEA := 326.0                   # and there its waves have died down and the still water begins
const DOOR := Vector2(27.0, 40.0)    # half as wide and as high as the way in
const LEVEL := 0.42                  # the water in here
const SAND := Vector2(14.0, -4.0)    # the middle of the bank
const SAND_R := Vector2(88.0, 62.0)
const HEAD := Vector3(-14.0, 18.4, -30.0)
const LOOKS := Vector3(0.80, -0.005, 0.60)
## Where the rest of her lies, from the neck on: once round the bank, high at the back, under the way in, and
## down below herself into the deep.
const RING := [Vector3(-36, 18, -47), Vector3(-72, 13, -78), Vector3(-114, 12, -112), Vector3(-62, 21, -153), Vector3(12, 29, -163), Vector3(86, 21, -139), Vector3(136, 8, -78), Vector3(152, -5, -4), Vector3(133, -27, 62), Vector3(84, -60, 113), Vector3(10, -82, 133), Vector3(-72, -67, 111), Vector3(-128, -34, 60), Vector3(-153, -8, -8), Vector3(-170, -64, -74), Vector3(-132, -110, -152), Vector3(-10, -130, -196), Vector3(120, -160, -150), Vector3(170, -190, 0), Vector3(80, -210, 140), Vector3(-90, -230, 130), Vector3(-160, -250, 0), Vector3(-60, -270, -120)]
const SPRINGS := [Vector3(-46, 0, 34), Vector3(82, 0, 30), Vector3(-60, 0, 6), Vector3(100, 0, -30)]
const BED := Vector3(66, 0, 30)      # the warm shallow where the three sleep

const LEDGE := [0.20, 0.63, 0.74]    # the way up along the wall beside the way in: from where to where it climbs, and where it ends
const LEDGE_HIGH := 31.0

static var open := false             # one can get in (SeaMap.hold, Ocean.height)
var world: World                     # for the light when somebody's inside
var home := true                     # is she in?
var ready_ := false                  # all of it stands
var big: GreatBody
var _rock := ShaderMaterial.new()
var _sand := ShaderMaterial.new()
var _rock_below := ShaderMaterial.new()
var _mirrors: Array[MeshInstance3D] = []            # what shows only in the water, seen from above
var _sand_below := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _steams: Array[ShaderMaterial] = []
var _lights: Array[OmniLight3D] = []
var _her_air: Array = [Color(0.036, 0.018, 0.060), Color(0.030, 0.015, 0.055), 0.0015]
var _glows: Array[OmniLight3D] = []
var _stones: Array[StandardMaterial3D] = []        # the island and the gate
var _breaths: Array = []             # the mist outside, and how much it shines
var _path: GreatPath
var _at := PackedVector4Array()
var _up := PackedVector4Array()
var _noise := FastNoiseLite.new()
var opens := {}                      # her eyes are shut but for these: number -> how far open, 0 to 1
var gaze := Vector3.INF
var purr_at := -99.0                 # when somebody petted her last
var stirred := PackedVector4Array()   # what moves the water: x, z, how much, since when
var coarse := false


static var _place := Transform3D()

static func place() -> Transform3D:
	if _place.origin == Vector3.ZERO:
		var turn := Basis(Vector3.UP, SeaGate.TURN)
		_place = Transform3D(turn, SeaGate.AT - turn.z * FROM_GATE)
	return _place


func _ready() -> void:
	name = "Nest"
	transform = place()
	coarse = coarse or float(Settings.now.distance) < 0.9
	_noise.seed = 11
	_noise.frequency = 0.013
	_noise.fractal_octaves = 4
	_path = GreatPath.new(RING, 4.0, false)
	_at.resize(GreatBody.BONES)
	_up.resize(GreatBody.BONES)
	_task = WorkerThreadPool.add_task(_work)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


var _task := -1
var _standing := false
const COIL := 420.0                  # metres the picture of her in the water covers
var _coil: Image
var on_sand: Array[Vector4] = []     # what stands on the sand: x, z in here, how wide, how dark

## A picture for the water: how far it is to where she breaks the surface, her dark shape below, and her stripes in it.
func _breaks() -> void:
	const MANY := 256
	const STEP := COIL / MANY
	var all := PackedFloat32Array()
	all.resize(MANY * MANY * 4)
	for i in MANY * MANY:
		all[i * 4] = 40.0
	var s := 30.0
	while s < 1100.0:
		var p := _path.at(s)
		var r := GreatMeshes.radius(s / GreatMotion.LONG, GreatBody.BIG.thick) * 10.5 * 0.97
		var w := _path.way(s)
		var ahead := Vector2(w.x, w.z)
		var under := LEVEL - p.y                  # her middle, so far below the surface
		if under < r + 26.0:
			var half := sqrt(maxf(r * r - under * under, 0.0))
			var shade := exp(-maxf(under - r, 0.0) / 9.0) * smoothstep(-r, r * 0.6, under)
			var stripe := exp(-pow((fposmod(s / 65.0, 1.0) - 0.595) / 0.07, 2.0)) * exp(-maxf(under - r, 0.0) / 6.0) * smoothstep(0.0, r, under)
			var reach := int((r + 34.0) / STEP)
			var mid := Vector2i(int((p.x / COIL + 0.5) * MANY), int((p.z / COIL + 0.5) * MANY))
			for y in range(maxi(mid.y - reach, 0), mini(mid.y + reach + 1, MANY)):
				for x in range(maxi(mid.x - reach, 0), mini(mid.x + reach + 1, MANY)):
					var off := Vector2(((x + 0.5) / MANY - 0.5) * COIL - p.x, ((y + 0.5) / MANY - 0.5) * COIL - p.z)
					var far := off.length()
					var k := (y * MANY + x) * 4
					if half > 0.0:
						all[k] = minf(all[k], far - half)
					# Only the slice of her that belongs to this spot, or every stripe would be a disc.
					var slice := exp(-pow(off.dot(ahead) / 3.0, 2.0))
					var inside := (1.0 - smoothstep(r * 0.55, r * 1.05, far)) * slice
					all[k + 1] = maxf(all[k + 1], inside * shade)
					all[k + 2] = maxf(all[k + 2], inside * stripe)
		s += 2.5
	_coil = Image.create_from_data(MANY, MANY, false, Image.FORMAT_RGBAF, all.to_byte_array())
	_coil.convert(Image.FORMAT_RGBAH)

var _jobs: Array = []                # what the thread has made: [mesh, which paint], and [triangles] for what's solid
var _faces: Array[PackedVector3Array] = []

## On a thread: every shape in here, to look at and to walk on.
func _work() -> void:
	_measure()
	if not Net.dedicated:
		_hall(74 if coarse else 128, 110 if coarse else 200)
		_bank(1.6 if coarse else 1.2)
		_teeth(true)
		_surface()
		_island()
		_ledge()
		_breaks()
	_solid = true
	_hall(34, 64)
	_bank(3.2)
	_teeth(false)
	_ledge()
	_solid = false


var _solid := false

func _made(verts: PackedVector3Array, index: PackedInt32Array, paint: String, cols := PackedColorArray(), flip := false) -> void:
	if not _solid:
		_jobs.append([_surface_of(verts, index, cols, flip), paint])
		return
	var all := PackedVector3Array()
	all.resize(index.size())
	for i in index.size():
		all[i] = verts[index[i]]
	_faces.append(all)


## Back on the main thread, one thing with each picture, or the game would stand still for a moment.
func _stand() -> void:
	var body := StaticBody3D.new()
	body.name = "Rock"
	body.collision_layer = World.ROCK
	body.collision_mask = 0
	add_child(body)
	for list in _faces:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(list)
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_faces.clear()
	_her_shape()
	if Net.dedicated:
		ready_ = true
		return
	_rock.shader = preload("res://shaders/nest_rock.gdshader")
	_sand.shader = preload("res://shaders/nest_sand.gdshader")
	_water.shader = preload("res://shaders/nest_water.gdshader")
	for pair: Array in [[_rock_below, _rock.shader], [_sand_below, _sand.shader]]:
		pair[0].shader = pair[1]
		pair[0].set_shader_parameter("flip", -1.0)
	_water.render_priority = 4
	_water.set_shader_parameter("coil", ImageTexture.create_from_image(_coil))
	_water.set_shader_parameter("coil_wide", COIL)
	_coil = null
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.vertex_color_is_srgb = true
	stone.roughness = 1.0
	stone.cull_mode = BaseMaterial3D.CULL_DISABLED
	stone.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_stones.append(stone)
	if world != null:
		var gate := world.find_child("SeaGate", true, false)
		if gate != null:
			_stones.append((gate.get_child(0) as MeshInstance3D).material_override)
	for job: Array in _jobs:
		_add(job[0], {"rock": _rock, "sand": _sand, "water": _water, "stone": stone}[job[1]])
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_jobs.clear()
	_springs()
	for i in 6:
		var l := OmniLight3D.new()
		l.light_color = Color("ff9040")
		l.omni_attenuation = 1.1
		l.light_specular = 0.25
		l.light_cull_mask = 0xFFFFFFFF & ~GreatBody.LAYER
		add_child(l)
		_lights.append(l)
	ready_ = true


# ------------------------------------------------------------------ where one may be

## The nearest place to `at` (x and z in the world) that's on the way through the gate or in the hall.
static func hold(at: Vector2, margin := 0.0) -> Vector2:
	var here := place()
	var q3 := here.affine_inverse() * Vector3(at.x, 0, at.y)
	var q := Vector2(q3.x, q3.z)
	if q.length() <= WIDE - margin:
		return at
	# The way in, wider out at sea, and wide open where it leaves the map.
	var z := clampf(q.y, WIDE * 0.9, FROM_GATE + 150.0)
	var half := lerpf(DOOR.x - 2.0, 54.0, smoothstep(MOUTH + 10.0, MOUTH + 50.0, z)) + 60.0 * smoothstep(FROM_GATE + 40.0, FROM_GATE + 130.0, z) - margin
	var lane := Vector2(clampf(q.x, -half, half), z)
	if lane == q:
		return at
	var ring := q.limit_length(WIDE - margin)
	var best := lane if lane.distance_squared_to(q) < ring.distance_squared_to(q) else ring
	var out := here * Vector3(best.x, 0, best.y)
	return Vector2(out.x, out.z)


## Under the rock: no rain, no wind and no leaves.
static func roofed(at: Vector3) -> bool:
	return open and at.y < HIGH and within(at.x, at.z) > 0.3


static func in_hall(at: Vector3) -> bool:
	if not open or at.y >= HIGH:
		return false
	var q := place().affine_inverse() * at
	return q.x * q.x + q.z * q.z < WIDE * WIDE


## How much that spot belongs to the still water in there: 1 in the hall, 0 at sea.
static func within(x: float, z: float) -> float:
	var q := place().affine_inverse() * Vector3(x, 0, z)
	if q.x * q.x + q.z * q.z < WIDE * WIDE:
		return 1.0
	return 1.0 - smoothstep(SEA, MOUTH + 14.0, q.z) if absf(q.x) < DOOR.x + 14.0 and q.z > 0.0 and q.z < MOUTH + 14.0 else 0.0


## The height of the water there, `sea` is what the waves outside make of it.
static func water(x: float, z: float, sea: float) -> float:
	var k := within(x, z)
	return sea if k <= 0.0 else lerpf(sea, LEVEL, k)


# ------------------------------------------------------------------ rock

func _add(mesh: Mesh, mat: Material, reach := 420.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(-Vector3.ONE * reach, Vector3.ONE * reach * 2.0)
	add_child(mi)
	if mat == _rock or mat == _sand:
		_mirrors.append(_add(mesh, _rock_below if mat == _rock else _sand_below, reach))          # and in the water
	return mi


static func _surface_of(verts: PackedVector3Array, index: PackedInt32Array, cols := PackedColorArray(), flip := false) -> ArrayMesh:
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for i in range(0, index.size(), 3):
		var n := (verts[index[i + 2]] - verts[index[i]]).cross(verts[index[i + 1]] - verts[index[i]])
		for k in 3:
			norms[index[i + k]] += n
	for i in norms.size():
		norms[i] = norms[i].normalized() * (-1.0 if flip else 1.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = index
	if not cols.is_empty():
		arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## How far the wall stands out there: big soft lumps, and ledges where hard layers lie.
func _lump(p: Vector3, rough: float) -> float:
	var layer := p.y * 0.075 + _noise.get_noise_3dv(p * 0.5) * 2.4
	return _noise.get_noise_3dv(p) * rough * 1.7 + (smoothstep(0.25, 0.55, absf(fposmod(layer, 1.0) - 0.5) * 1.5) - 0.5) * rough * 0.17


## Is that place in the way in?
static func _in_door(p: Vector3, more := 0.0) -> bool:
	return p.z > 0.0 and absf(p.x) < DOOR.x + more and p.y < DOOR.y + more and p.y > -34.0


func _hall(rings: int, sides: int) -> void:
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	for i in rings + 1:
		var b := lerpf(-0.90, PI * 0.5, float(i) / rings)          # its floor lies too deep to see
		for j in sides + 1:
			var a := j % sides * TAU / sides
			var out := Vector3(cos(b) * cos(a), sin(b), cos(b) * sin(a))
			var p := Vector3(out.x * WIDE, out.y * HIGH, out.z * WIDE)
			verts.append(p - out * (_lump(p, 25.0) + 9.0))
	for i in rings:
		for j in sides:
			var k := i * (sides + 1) + j
			if _in_door(verts[k], 5.0) and _in_door(verts[k + sides + 2], 5.0):
				continue
			index.append_array([k, k + sides + 1, k + 1, k + 1, k + sides + 1, k + sides + 2])
	_made(verts, index, "rock")
	# The way in: a tunnel that opens into the hall and out to the sea.
	verts = PackedVector3Array()
	index = PackedInt32Array()
	const LONG := 30
	for i in LONG + 1:
		var z := lerpf(WIDE - 40.0, MOUTH, float(i) / LONG)
		for j in AROUND + 1:
			verts.append(_lining(lerpf(-PI * 0.5, PI * 1.5, float(j) / AROUND), z))
	for i in LONG:
		for j in AROUND:
			var k := i * (AROUND + 1) + j
			index.append_array([k, k + 1, k + AROUND + 1, k + 1, k + AROUND + 2, k + AROUND + 1])
	_made(verts, index, "rock")


const AROUND := 64

## The wall of the way in, `a` round it. Its outer end widens a little.
func _lining(a: float, z: float) -> Vector3:
	var way := Vector3(cos(a), sin(a), 0)
	var open_ := 1.0 + 0.42 * smoothstep(WIDE, WIDE - 40.0, z)
	var p := Vector3(cos(a) * DOOR.x * open_, sin(a) * DOOR.y * open_ if sin(a) > 0.0 else sin(a) * 40.0, z)
	var flare := maxf(z - (MOUTH - 34.0), 0.0) / 34.0
	return p + way * (_lump(p, 7.0) * lerpf(1.0, 0.35, smoothstep(MOUTH - 60.0, MOUTH, z)) - 1.0 + 6.0 * flare * flare)


## Stone that has grown down from the ceiling for a very long time, a few pillars, and rocks along the water.
func _teeth(hanging: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	for i in (60 if coarse else 130):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (WIDE - 30.0)
		var x := cos(a) * r
		var z := sin(a) * r
		if z > WIDE - 80.0 and absf(x) < 64.0 or not hanging:
			continue
		var top := HIGH * sqrt(maxf(1.0 - (r / WIDE) * (r / WIDE), 0.0)) + 4.0
		var long := rng.randf_range(7.0, 20.0) * (1.0 + 1.3 * float(rng.randf() < 0.16))
		var wide := rng.randf_range(1.5, 3.4) * (0.6 + long / 26.0)
		_cone(verts, index, Vector3(x, top, z), Vector3(x + rng.randf_range(-1.5, 1.5), top - long - 14.0, z + rng.randf_range(-1.5, 1.5)), wide * 1.9, 0.12, rng.randi())
	# Pillars near the walls.
	for row: Array in [[0.62, 226.0, 16.0], [2.62, 224.0, 14.0], [3.45, 238.0, 18.0], [5.75, 234.0, 15.0], [4.25, 246.0, 13.0], [1.08, 226.0, 11.0], [2.14, 222.0, 10.0]]:
		var x: float = cos(row[0]) * row[1]
		var z: float = sin(row[0]) * row[1]
		var top := HIGH * sqrt(maxf(1.0 - (row[1] / WIDE) * (row[1] / WIDE), 0.0)) + 12.0
		_cone(verts, index, Vector3(x, top, z), Vector3(x, top * 0.42, z), row[2] * 1.5, row[2] * 0.52, rng.randi())
		_cone(verts, index, Vector3(x, -22.0, z), Vector3(x, top * 0.45, z), row[2] * 1.5, row[2] * 0.50, rng.randi())
	# Rocks round the bank.
	for i in 46:
		var a := rng.randf() * TAU
		var far := rng.randf_range(0.98, 1.16)
		var p := Vector3(SAND.x + cos(a) * SAND_R.x * far, 0, SAND.y + sin(a) * SAND_R.y * far)
		if absf(a - PI * 0.5) < 0.75 and rng.randf() < 0.75:
			continue                       # the shore towards the way in stays open
		var big_ := rng.randf_range(0.7, 3.4)
		_cone(verts, index, p + Vector3(0, -3.0, 0), p + Vector3(rng.randf_range(-0.4, 0.4), big_ * 0.9, rng.randf_range(-0.4, 0.4)), big_ * 1.7, big_ * 0.75, rng.randi(), true)
	_made(verts, index, "rock")


func _cone(verts: PackedVector3Array, index: PackedInt32Array, from: Vector3, to: Vector3, r0: float, r1: float, seed_: int, boulder := false) -> void:
	const SIDES := 14
	const RINGS := 12
	var start := verts.size()
	var down := signf(from.y - to.y)
	for i in RINGS + 1:
		var u := float(i) / RINGS
		var mid := from.lerp(to, u)
		# Wide where it grows out of the rock, then slender.
		var r := lerpf(r0, r1, pow(u, 0.55)) + r0 * 0.55 * pow(maxf(1.0 - u * 3.2, 0.0), 2.0)
		if boulder:
			r *= sqrt(maxf(1.0 - pow(u, 4.0), 0.0))         # round on top
		elif i == RINGS:
			r *= 0.25
		for j in SIDES + 1:
			var a := j % SIDES * TAU / SIDES
			var way := Vector3(cos(a), 0, sin(a))
			var p := mid + way * r
			verts.append(p + way * r * 0.42 * _noise.get_noise_3dv(p * 5.0 + Vector3(seed_ % 97, 0, 0)))
	for i in RINGS:
		for j in SIDES:
			var k := start + i * (SIDES + 1) + j
			if down > 0.0:
				index.append_array([k, k + SIDES + 1, k + 1, k + 1, k + SIDES + 1, k + SIDES + 2])
			else:
				index.append_array([k, k + 1, k + SIDES + 1, k + 1, k + SIDES + 2, k + SIDES + 1])


# ------------------------------------------------------------------ sand and water

## A place on the sand by her face: so many metres before the middle of her head, and to the side of the hall.
static func beside(ahead: float, side: float) -> Vector2:
	var way := Vector2(LOOKS.x, LOOKS.z).normalized()
	return Vector2(HEAD.x, HEAD.z) + way * ahead + way.rotated(PI / 2) * side


## How high the sand lies there, and how smooth she has pressed it.
func sand(x: float, z: float) -> Vector2:
	var e := Vector2((x - SAND.x) / SAND_R.x, (z - SAND.y) / SAND_R.y).length() + 0.10 * _noise.get_noise_2d(x * 1.4, z * 1.4)
	var y := 5.4 * (1.0 - smoothstep(0.42, 1.04, e)) - 9.0 * smoothstep(0.98, 1.55, e) - 34.0 * pow(smoothstep(1.06, 1.62, e), 1.4) - 0.2
	y += _noise.get_noise_2d(x * 2.2 + 90.0, z * 2.2) * 1.3 * (1.0 - smoothstep(0.7, 1.0, e))
	# The hollow: as long and as wide as her head and neck, with the sand pushed up beside it.
	var ahead := Vector2(LOOKS.x, LOOKS.z).normalized()
	var off := Vector2(x - HEAD.x, z - HEAD.z)
	var along := off.dot(ahead)
	var part := clampf(along, -60.0, 72.0)
	# As wide as she is down there, so that the sand reaches up to her skin and one can walk up to it.
	var half := lerpf(26.0, maxf(skin(-12.4, -part), 3.0), smoothstep(-24.0, -4.0, part))
	var far := (off - ahead * part).length() / half
	var pressed := 1.0 - smoothstep(0.72, 0.99, far)
	y += 1.15 * exp(-pow((far - 1.09) / 0.12, 2.0)) * (1.0 - smoothstep(0.7, 1.0, e))
	y = lerpf(y, minf(y, 1.7), 1.0 - smoothstep(0.55, 0.99, far))
	# A shallow bowl at the shore for the three.
	var b := Vector2(x - BED.x, z - BED.z).length() / 15.0
	y = lerpf(y, -0.55, 1.0 - smoothstep(0.45, 1.0, b))
	return Vector2(y, pressed)


func _bank(cell: float) -> void:
	var half := Vector2(SAND_R.x + 34.0, SAND_R.y + 34.0)
	var many := Vector2i(int(half.x * 2.0 / cell), int(half.y * 2.0 / cell))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var index := PackedInt32Array()
	for j in many.y + 1:
		for i in many.x + 1:
			var x := SAND.x - half.x + i * cell
			var z := SAND.y - half.y + j * cell
			var s := sand(x, z)
			# Its outer edge goes far down, so that nothing swims in below it.
			verts.append(Vector3(x, s.x if i > 0 and j > 0 and i < many.x and j < many.y else -46.0, z))
			cols.append(Color(s.y, 0, 0))
	for j in many.y:
		for i in many.x:
			var k := j * (many.x + 1) + i
			index.append_array([k, k + 1, k + many.x + 1, k + 1, k + many.x + 2, k + many.x + 1])
	_made(verts, index, "sand", cols, true)


func _surface() -> void:
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	const RINGS := 46
	const SIDES := 72
	for i in RINGS + 1:
		var r := WIDE * 1.02 * float(i) / RINGS
		for j in SIDES + 1:
			var a := j * TAU / SIDES
			verts.append(Vector3(cos(a) * r, LEVEL, sin(a) * r))
	for i in RINGS:
		for j in SIDES:
			var k := i * (SIDES + 1) + j
			index.append_array([k, k + 1, k + SIDES + 1, k + 1, k + SIDES + 2, k + SIDES + 1])
	var start := verts.size()
	for i in 14:
		var z := lerpf(WIDE - 34.0, SEA + 56.0, i / 13.0)
		for x: float in [-1.0, 1.0]:
			verts.append(Vector3(x * lerpf(60.0, DOOR.x + 6.0, smoothstep(WIDE, WIDE + 30.0, z)) + x * 10.0 * smoothstep(SEA, SEA + 40.0, z), LEVEL, z))
	for i in 13:
		var k := start + i * 2
		index.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	_made(verts, index, "water")


# ------------------------------------------------------------------ from outside

func _island() -> void:
	var rng := FastNoiseLite.new()
	rng.seed = 8
	rng.frequency = 0.012
	rng.fractal_octaves = 5
	var kit := {"verts": PackedVector3Array(), "cols": PackedColorArray(), "index": PackedInt32Array()}
	var rings := 46 if coarse else 78
	var sides := 90 if coarse else 168
	for i in rings + 1:
		var u := float(i) / rings
		var y := lerpf(-44.0, 224.0, u)
		var r := ISLE * (1.08 - 0.26 * u) * (sqrt(maxf(1.0 - pow(maxf(u - 0.42, 0.0) / 0.581, 2.0), 0.0)) if u > 0.42 else 1.0)
		for j in sides + 1:
			var a := j % sides * TAU / sides
			var way := Vector3(cos(a), 0, sin(a))
			SeaGate._point(kit, rng, way * r + Vector3(0, y, 0), way, 24.0 * minf(1.0, r / 120.0))
	for i in rings:
		for j in sides:
			var k := i * (sides + 1) + j
			var a: Vector3 = kit.verts[k]
			var b: Vector3 = kit.verts[k + sides + 2]
			if _in_door(a, 16.0) and _in_door(b, 16.0):
				continue
			kit.index.append_array([k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1])
	# Thick old rock round the way in.
	var start: int = kit.verts.size()
	# It begins where the wall of the way in ends, curls round and goes back into the island.
	const LIP := [[0.0, 0.0], [1.4, 2.2], [4.0, 4.0], [8.0, 5.2], [13.0, 5.6], [19.0, 4.6], [25.0, 2.0], [30.0, -3.0], [34.0, -11.0], [37.0, -22.0], [38.0, -36.0], [38.0, -54.0]]
	for i in AROUND + 1:
		var a := lerpf(-PI * 0.5, PI * 1.5, float(i) / AROUND)
		var edge := _lining(a, MOUTH)
		var out := Vector3(cos(a), sin(a), 0)
		for j in LIP.size():
			var p := edge + out * float(LIP[j][0]) + Vector3(0, 0, LIP[j][1])
			var way := (out * float(j) / 5.0 + Vector3(0, 0, 1.0 - 0.7 * smoothstep(5.0, 9.0, j))).normalized()
			var before := p
			SeaGate._point(kit, rng, p, way, 11.0)
			var k: int = kit.verts.size() - 1
			kit.verts[k] = before.lerp(kit.verts[k], smoothstep(0.0, 5.0, j))
	SeaGate._net(kit, start, AROUND, LIP.size() - 1)
	_jobs.append([SeaGate._mesh(kit), "stone"])


## A way up along the wall, from the water beside the way in to a place where one looks down on all of it.
func _ledge() -> void:
	const STEPS := 60
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	for i in STEPS + 1:
		var a := lerpf(float(LEDGE[0]) - 0.03, float(LEDGE[2]), float(i) / STEPS)
		var spot := ledge(a)
		var out := Vector3(sin(a), 0, cos(a))
		var wide := 4.0 + 3.0 * smoothstep(float(LEDGE[1]) - 0.03, float(LEDGE[1]) + 0.04, a) + 1.2 * _noise.get_noise_2d(a * 900.0, 3.0)
		var low := -14.0
		for row: Array in [[-wide - 1.6, low], [-wide - 0.5, spot.y - 2.2], [-wide, spot.y - 0.15], [-wide * 0.4, spot.y + 0.05], [16.0, spot.y + 0.25]]:
			verts.append(Vector3(spot.x, 0, spot.z) + out * float(row[0]) + Vector3.UP * float(row[1]))
	for i in STEPS:
		for j in 4:
			var k := i * 5 + j
			index.append_array([k, k + 5, k + 1, k + 1, k + 5, k + 6])
	# The end of it goes straight down.
	var last := STEPS * 5
	index.append_array([last, last + 4, last + 1, last + 1, last + 4, last + 2, last + 2, last + 4, last + 3])
	_made(verts, index, "rock")


## The middle of that way, `a` round the hall from the way in.
static func ledge(a: float) -> Vector3:
	var r := 236.0
	return Vector3(sin(a) * r, lerpf(0.6, LEDGE_HIGH, smoothstep(0.0, 1.0, (a - float(LEDGE[0])) / (float(LEDGE[1]) - float(LEDGE[0])))), cos(a) * r)


# ------------------------------------------------------------------ warm springs

func _springs() -> void:
	for i in SPRINGS.size():
		var at: Vector3 = SPRINGS[i]
		at.y = maxf(sand(at.x, at.z).x, 0.0)
		_steam(at + Vector3(0, 0.6, 0), 16, 5.0, Vector2(2.5, 6.5), Vector3(1.2, 12.0, -0.6), 0.75, 40 + i)
	# What she breathes out drifts through the way in and over the sea.
	for row: Array in [[-6.0, 10, 13.0, 0.75], [30.0, 9, 22.0, 0.50], [72.0, 8, 32.0, 0.32], [124.0, 7, 40.0, 0.18]]:
		_steam(Vector3(0, 2.6, MOUTH + 6.0 + float(row[0])), row[1], row[2], Vector2(5.0, 12.0), Vector3(2.0, 2.0, 30.0), 0.32, 300 + int(row[0]))
		_steams.back().set_shader_parameter("own", 0.40 * float(row[3]))
		_breaths.append([_steams.back(), 0.40 * float(row[3]), row[0]])
	for i in 2:
		var l := OmniLight3D.new()
		l.light_color = Color("ff8a3c")
		l.omni_range = 130.0
		l.omni_attenuation = 1.0
		l.light_specular = 0.2
		l.light_cull_mask = 0xFFFFFFFF & ~GreatBody.LAYER
		l.position = Vector3(0, 12, MOUTH + 8.0 + 46.0 * i)
		add_child(l)
		_glows.append(l)
	# And thin mist over all of the water.
	_steam(Vector3(0, 2.0, 40), 46, 130.0, Vector2(12.0, 26.0), Vector3(3.0, 4.0, -2.0), 0.20, 77)


func _steam(at: Vector3, many: int, wide: float, size: Vector2, blows: Vector3, thick: float, seed_: int, speed := 1.0) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mm.mesh = quad
	mm.instance_count = many
	for i in many:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * wide
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + Vector3(cos(a) * r, 0, sin(a) * r)))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf_range(size.x, size.y) / 40.0, rng.randf_range(0.7, 1.3) * speed, thick * rng.randf_range(0.6, 1.0)))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/nest_steam.gdshader")
	mat.render_priority = 7
	mat.set_shader_parameter("blows", global_basis * blows if is_inside_tree() else blows)
	_steams.append(mat)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(-Vector3.ONE * 420.0, Vector3.ONE * 840.0)
	add_child(node)
	return node


# ------------------------------------------------------------------ her

var _lies: Array[float] = []         # how high her whiskers lie on the sand

func head_at(t: float) -> Transform3D:
	var h := Transform3D(Basis.looking_at(LOOKS.normalized(), Vector3.UP) * Basis(Vector3.FORWARD, 0.03), HEAD + Vector3.UP * 0.22 * sin(t * 0.62))
	return global_transform * h


func _her(t: float) -> void:
	if big == null:
		big = GreatBody.new(GreatBody.BIG)
		big.coarse = coarse
		big.mirror = true
		big.in_glass = true
		big.top_level = true
		add_child(big)
		big.global_transform = Transform3D.IDENTITY
	big.visible = big.ready_to_show()
	if not big.visible:
		return
	var h := head_at(t)
	for i in GreatBody.BONES:
		var s := maxf((i - 1) * GreatMotion.GAP, 0.0)
		var p := _path.at(s)
		# Her breath runs through her.
		p.y += 0.9 * sin(t * 0.62 - s * 0.004) * smoothstep(20.0, 120.0, s)
		p = global_transform * p
		_at[i] = Vector4(p.x, p.y, p.z, 1.0)
		var way := global_basis * _path.way(s)
		var up := way.cross(Vector3.UP).normalized().cross(way)
		# Rolled over a little, so that her stripes look at the hall.
		var inward := global_transform.origin + Vector3.UP * 40.0 - p
		up = up.rotated(way, 0.34 * signf(way.cross(up).dot(inward)) * smoothstep(120.0, 260.0, s))
		_up[i] = Vector4(up.x, up.y, up.z, 0.0)
	big.pose(h, _at, _up)
	for i in 32:
		big.rays[i] = 0.80 + 0.03 * sin(t * 0.62 - 0.3)
	for w in 6:
		var side := 1.0 if w < 3 else -1.0
		var root: Vector3 = GreatMotion.ROOTS[w % 3] * 10.5
		for i in 8:
			# Whiskers: out from her lip and down onto the sand.
			var a := i / 7.0
			var p := Vector3(side * (root.x + (25.0 + 3.0 * (w % 3)) * a - 5.0 * a * a), root.y, root.z + 13.0 * a * a + 5.0 * a * (w % 3))
			var q := h * p
			if _lies.size() <= w * 8 + i:
				# High enough that they don't go under where the sand rises between two points.
				var floor_here := 0.35
				for k: float in [-0.10, -0.05, 0.0, 0.05, 0.10]:
					var b := clampf(a + k, 0.0, 1.0)
					var local := global_transform.affine_inverse() * (h * Vector3(side * (root.x + (25.0 + 3.0 * (w % 3)) * b - 5.0 * b * b), root.y, root.z + 13.0 * b * b + 5.0 * b * (w % 3)))
					floor_here = maxf(floor_here, sand(local.x, local.z).x)
				_lies.append(floor_here + 0.20)          # one steps over them
			var floor_: float = _lies[w * 8 + i]
			q.y = lerpf(q.y, floor_, smoothstep(0.0, 0.45, a) if i > 0 else 0.0) + 0.5 * sin(a * 9.0 + w) * a * (1.0 - a)
			big.hair[w * 8 + i] = q
	big.lit = 0.92 * breath(t)
	big.tell("pulse", fposmod(t, 10.1) / 10.1 * 1500.0 - 150.0)
	big.tell("travel", 2600.0)
	big.tell("fan", 0.4)
	big.tell("cut", LEVEL)
	big.tell("level", LEVEL)
	big.tell("foam_high", -100.0)           # no white water in here
	# No moon gets in here: what lights her is the gold off the water and the violet above.
	big.tell("MOON", (global_basis * Vector3(0.60, 0.72, 0.34)).normalized())
	big.tell("MOONLIGHT", Vector3(0.72, 0.40, 0.215))
	big.tell("BOUNCE", Vector3(0.40, 0.200, 0.105))
	big.tell("NIGHT", Vector3(0.115, 0.052, 0.098))
	big.air(_her_air[0], _her_air[1], _her_air[2], _wet > 0.0)
	for i in 12:
		big.lids[i] = 1.0 - float(opens.get(i, 0.0))
	big.look_at_spot(gaze if gaze.is_finite() else h * Vector3(0, 10, -90))
	big.tell("pupil", 0.20)
	big.tell("lies_flat", 0.0)
	big.show_state(t)


static func breath(t: float) -> float:
	return 0.90 + 0.13 * sin(t * 0.62)


func _process(_delta: float) -> void:
	if not ready_:
		if _standing or _task < 0 or not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_standing = true
		_stand()
		return
	if Net.dedicated or world == null:
		if world == null:
			show_state(Clock.now)
		return
	var cam := get_viewport().get_camera_3d()
	var eye := to_local(cam.global_position) if cam != null else Vector3.ZERO
	visible = cam != null and Vector2(eye.x, eye.z).length() < 1250.0
	var deep := inside_(eye)
	world.ocean.mat.set_shader_parameter("inland", Vector4(global_position.x, global_position.z, SEA, 46.0) if visible else Vector4.ZERO)
	if not visible:
		return
	# From home it's a light behind the gate, no more: nothing in there has to move at every picture.
	_afar = eye.length() > FROM_GATE + 430.0
	if _afar and Engine.get_process_frames() % 10 != 0:
		return
	_from_outside(deep, eye)
	_from_below(deep, cam.global_position)
	_hear(Clock.now)
	show_state(Clock.now)
	if deep > 0.0:
		_air(deep, eye.y < LEVEL)


## Whoever looks in from the sea sees all of it through the air out there. By night the way in glows.
func _from_outside(deep: float, eye: Vector3) -> void:
	var env := world.mood.env
	# The nearer one comes to the gate the clearer the air is, or the old stone would only be a pale shape.
	var near := (1.0 - deep) * smoothstep(FROM_GATE + 420.0, FROM_GATE + 120.0, eye.length())
	env.fog_density *= 1.0 - 0.5 * near
	for mat in _stones:
		mat.albedo_color = Color.WHITE.darkened(0.30 * near)
	var c := env.fog_light_color.srgb_to_linear() * env.fog_light_energy
	var haze := Vector4(c.r, c.g, c.b, env.fog_density)
	var way := Vector3(global_basis.z.x, global_basis.z.z, MOUTH - 6.0)
	for mat: ShaderMaterial in [_rock, _sand, _water, _rock_below, _sand_below] + _steams:
		mat.set_shader_parameter("sea_haze", haze)
		mat.set_shader_parameter("outwards", way)
	var night := 1.0 - smoothstep(-0.10, 0.25, Clock.sun())
	var light := Vector3(c.r, c.g, c.b) * 0.75 + Vector3(0.62, 0.20, 0.07) * night * breath(Clock.now) * (0.75 if home else 0.10)
	for mat: ShaderMaterial in [_rock, _rock_below]:
		mat.set_shader_parameter("day", light)
	# She lies behind both: the thick air of the hall, and what's between the way in and us.
	var sea := 1.0 - exp(-maxf(eye.z - MOUTH, 0.0) * env.fog_density)
	var own := (1.0 - exp(-0.0015 * eye.length())) * (1.0 - sea)
	_her_air = [Color(0.036, 0.018, 0.060).lerp(Color(c.r, c.g, c.b), sea / maxf(sea + own, 0.001)), Color(0.030, 0.015, 0.055).lerp(Color(c.r, c.g, c.b), sea / maxf(sea + own, 0.001)), -log(maxf(1.0 - sea - own, 0.02)) / maxf(eye.length(), 1.0)]
	var dark := 1.0 - smoothstep(-0.10, 0.25, Clock.sun())
	var much := breath(Clock.now) * (1.0 if home else 0.12)
	for row: Array in _breaths:
		(row[0] as ShaderMaterial).set_shader_parameter("own", float(row[1]) * much * lerpf(0.35, 1.0, dark))
		(row[0] as ShaderMaterial).set_shader_parameter("pale", 0.92 * (1.0 - dark))
		# When the sea is foggy: it comes out of there, in slow breaths.
		(row[0] as ShaderMaterial).set_shader_parameter("more", 1.0 + (4.6 * world.mood.fog_bank * (0.45 + 0.55 * sin(Clock.now * 0.62 - 0.012 * float(row[2]))) if home else 0.0))
	for i in 2:
		_glows[i].visible = deep < 1.0 and dark > 0.02
		_glows[i].light_energy = (9.0 - 3.0 * i) * much * dark


## Eyes below the water see no mirror, only dark warm water, with her stripes in it.
func _from_below(deep: float, eye: Vector3) -> void:
	var under := eye.y < Ocean.height(eye.x, eye.z)
	for mi in _mirrors + (big.in_water if big != null else []):
		mi.visible = not under and not _afar
	var much := within(eye.x, eye.z) if under else 0.0
	var murk := Vector4(0.030, 0.0135, 0.026, 0.021 * much)
	if not home:
		murk = Vector4(0.014, 0.010, 0.030, 0.021 * much)
	for mat: ShaderMaterial in [_rock, _sand, _water] + _steams:
		mat.set_shader_parameter("murk", murk)
	_wet = much
	_water.set_shader_parameter("in_there", smoothstep(0.35, 1.0, much) if under else 1.0)
	if much > 0.0:
		var c := Color(murk.x, murk.y, murk.z).linear_to_srgb()
		var env := world.mood.env
		env.fog_light_color = env.fog_light_color.lerp(c, much)
		env.fog_light_energy = lerpf(env.fog_light_energy, 1.0, much)
		env.fog_density = lerpf(env.fog_density, 0.021, much)
		_her_air = [Color(murk.x, murk.y, murk.z), Color(murk.x, murk.y, murk.z), lerpf(float(_her_air[2]), 0.021, much)]


var _afar := false
var _wet := 0.0                      # how far our eyes are under the dark water


## 1 in the hall, 0 out at sea, and in between in the way in.
static func inside_(q: Vector3) -> float:
	if Vector2(q.x, q.z).length() < WIDE - 2.0 and q.y < HIGH + 8.0:
		return 1.0
	return 1.0 - smoothstep(MOUTH - 46.0, MOUTH - 4.0, q.z) if absf(q.x) < DOOR.x + 12.0 and q.z > 0.0 and q.y < DOOR.y + 10.0 else 0.0


## In here there's no sky, no sun and no weather, only her light on everybody.
func _air(much: float, under: bool) -> void:
	var env := world.mood.env
	world.mood.sun.light_energy *= 1.0 - much
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = env.ambient_light_color.lerp(Color(0.82, 0.60, 0.54), much)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, (0.56 if home else 0.36) * breath(Clock.now), much)
	if not under:
		# Warm air, but against the way in one still sees the day.
		var cam := get_viewport().get_camera_3d()
		var to_day := -cam.global_basis.z.dot((to_global(Vector3(0, 8, MOUTH)) - cam.global_position).normalized())
		var warm := much * (1.0 - smoothstep(0.35, 0.80, to_day))
		env.fog_density = lerpf(env.fog_density, minf(env.fog_density, 0.0012), much)
		env.fog_light_color = env.fog_light_color.lerp(Color(0.24, 0.11, 0.15), warm)


func show_state(t: float) -> void:
	if home:
		_her(t)
	elif big != null:
		big.hide()
	var middle := Vector2(global_position.x, global_position.z)
	if big != null:
		big.tell("hall", middle)
	var lamps := PackedVector4Array()
	for i in 14:
		lamps.append(_lamp(i, t))
	var pools := PackedVector4Array()
	for i in SPRINGS.size():
		var p := global_transform * (SPRINGS[i] as Vector3)
		pools.append(Vector4(p.x, p.z, 11.0, 0.42 if home else 0.30))
	var bed := global_transform * BED
	pools.append(Vector4(bed.x, bed.z, 17.0, 0.95))
	for mat: ShaderMaterial in [_rock, _sand, _rock_below, _sand_below, _water] + _steams:
		mat.set_shader_parameter("lamps", lamps)
		mat.set_shader_parameter("breath", breath(t))
		mat.set_shader_parameter("home", float(home))
		mat.set_shader_parameter("hall", middle)
	_water.set_shader_parameter("pools", pools)
	var rings := stirred.duplicate()
	rings.resize(4)
	_water.set_shader_parameter("rings", rings)
	var feet := PackedVector4Array()
	for one in on_sand:
		var p := global_transform * Vector3(one.x, 0, one.y)
		# Away from her: she's the light in here.
		feet.append(Vector4(p.x, p.z, one.z, one.w))
	feet.resize(28)
	_sand.set_shader_parameter("feet", feet)
	_shine(t)


## Her light, for all that isn't her: along the coil on the side of the hall, before her face, over the bank.
func _lamp(i: int, _t: float) -> Vector4:
	if not home:
		# Only what's left of the warmth: the bowl where the three sleep, the springs, and a pearl here and there.
		var weak: Array = [[BED + Vector3(0, 5, 0), 0.30], [SPRINGS[0] + Vector3(0, 3, 0), 0.16], [SPRINGS[1] + Vector3(0, 3, 0), 0.16], [SPRINGS[2] + Vector3(0, 3, 0), 0.12], [Vector3(14, 11, -4), 0.55], [Vector3(-22, 9, -34), 0.22], [Vector3(40, 9, 10), 0.20], [Vector3(-90, 34, -120), 0.34], [Vector3(110, 30, -110), 0.30]]
		if i >= weak.size():
			return Vector4.ZERO
		var w := global_transform * (weak[i][0] as Vector3)
		return Vector4(w.x, w.y, w.z, weak[i][1])
	if i < 4:
		# Before her face, over the bank, behind her, and one in the way in, so that it glows out onto the sea.
		var before: Vector3 = [Vector3(52, 12, 34), Vector3(-16, 18, 24), Vector3(20, 34, -44), Vector3(40, 26, WIDE - 58.0)][i]
		var q := global_transform * before
		return Vector4(q.x, q.y, q.z, [0.55, 0.55, 0.50, 1.05][i])
	var s := lerpf(95.0, 760.0, (i - 4) / 9.0)
	var p := _path.at(s)
	var r := GreatMeshes.radius(s / GreatMotion.LONG, GreatBody.BIG.thick) * 10.5
	var inward := Vector3(SAND.x - p.x, 0, SAND.y - p.z).normalized()
	var at := p + inward * r * 0.86 + Vector3.UP * r * 0.66
	var w := smoothstep(-6.0, 8.0, at.y) * 1.25
	at = global_transform * at
	return Vector4(at.x, at.y, at.z, w)


## The same light for whoever walks about in here.
func _shine(t: float) -> void:
	var rows: Array = [[Vector3(44, 15, 44), 5.2, 78.0], [Vector3(-30, 24, 22), 5.0, 86.0], [Vector3(82, 24, -8), 5.0, 90.0], [Vector3(-70, 30, -30), 5.0, 95.0], [Vector3(10, 32, 40), 4.0, 95.0], [Vector3(20, 9, 46), 1.8, 40.0]] if home else [[BED + Vector3(-2, 6, 2), 3.2, 34.0], [Vector3(6, 8, -14), 1.6, 36.0], [Vector3(-26, 8, -40), 1.2, 36.0], [Vector3(34, 7, 10), 1.6, 34.0], [Vector3(10, 34, 40), 0.35, 95.0], [Vector3(-40, 5, 32), 0.9, 26.0]]
	for i in _lights.size():
		_lights[i].position = rows[i][0]
		_lights[i].light_energy = float(rows[i][1]) * breath(t)
		_lights[i].omni_range = rows[i][2]


# ------------------------------------------------------------------ her, to lean on

var _her_body: StaticBody3D

## How far out her cheek is from the middle of her head, by height and by how far behind the tip of her nose.
const SKIN := Vector2i(24, 56)       # rows of 1.6 m from 20 m below the middle up, and of 2 m from the nose back
static var _skin := PackedFloat32Array()

static func _measure() -> void:
	if not _skin.is_empty():
		return
	var raw := FileAccess.get_file_as_bytes(GreatMeshes.HEAD).decompress_dynamic(4000000, FileAccess.COMPRESSION_GZIP)
	var at := raw.slice(12, 12 + raw.decode_s32(0) * 12).to_vector3_array()
	var out := PackedFloat32Array()
	out.resize(SKIN.x * SKIN.y)
	for p in at:
		var y := roundi((p.y * 10.5 + 20.0) / 1.6)
		var z := roundi((p.z * 10.5 + 80.0) / 2.0)
		if y >= 0 and y < SKIN.x and z >= 0 and z < SKIN.y:
			out[z * SKIN.x + y] = maxf(out[z * SKIN.x + y], absf(p.x) * 10.5)
	# Where no point of the mesh fell into a square it's as wide as beside it.
	for z in SKIN.y:
		for y in SKIN.x:
			var k := z * SKIN.x + y
			if out[k] <= 0.0 and y > 0 and y < SKIN.x - 1 and out[k - 1] > 0.0 and out[k + 1] > 0.0:
				out[k] = (out[k - 1] + out[k + 1]) * 0.5
	_skin = out


static func skin(y: float, z: float) -> float:
	var f := clampf((y + 20.0) / 1.6, 0.0, SKIN.x - 1.001)
	var g := clampf((z + 80.0) / 2.0, 0.0, SKIN.y - 1.001)
	var k := int(g) * SKIN.x + int(f)
	return lerpf(lerpf(_skin[k], _skin[k + 1], f - int(f)), lerpf(_skin[k + SKIN.x], _skin[k + SKIN.x + 1], f - int(f)), g - int(g))


## Her head and as much of her as lies above the water: one can lean on her, and nobody walks into her.
func _her_shape() -> void:
	_her_body = StaticBody3D.new()
	_her_body.name = "Her"
	_her_body.collision_mask = 0
	add_child(_her_body)
	var faces := PackedVector3Array()
	var spot := func(side: float, y: int, z: int) -> Vector3: return Vector3(side * _skin[z * SKIN.x + y], y * 1.6 - 20.0, z * 2.0 - 80.0)
	for side: float in [-1.0, 1.0]:
		for z in SKIN.y - 1:
			for y in SKIN.x - 1:
				var a: Vector3 = spot.call(side, y, z)
				var b: Vector3 = spot.call(side, y + 1, z)
				var c: Vector3 = spot.call(side, y, z + 1)
				var d: Vector3 = spot.call(side, y + 1, z + 1)
				if maxf(maxf(absf(a.x), absf(b.x)), maxf(absf(c.x), absf(d.x))) > 0.0:
					faces.append_array([a, b, c, b, d, c])
	var hull := ConcavePolygonShape3D.new()
	hull.backface_collision = true
	hull.set_faces(faces)
	var face := CollisionShape3D.new()
	face.shape = hull
	face.transform = global_transform.affine_inverse() * head_at(0.0)
	_her_body.add_child(face)
	var s := 40.0
	while s < 1100.0:
		var r := GreatMeshes.radius(s / GreatMotion.LONG, GreatBody.BIG.thick) * 10.5 * 0.97
		var a := _path.at(s - 18.0)
		var b := _path.at(s + 18.0)
		if maxf(a.y, b.y) + r > -70.0:
			var pill := CapsuleShape3D.new()
			pill.radius = r
			pill.height = 36.0 + r * 2.0
			var col := CollisionShape3D.new()
			col.shape = pill
			var way := (b - a).normalized()
			var side := way.cross(Vector3.UP).normalized()
			col.transform = Transform3D(Basis(side, way, side.cross(way)), (a + b) * 0.5)
			_her_body.add_child(col)
		s += 34.0


## Is she in? What one can lean on goes with her.
func set_home(on: bool) -> void:
	if on != home:
		_said = -1
	home = on
	if _her_body != null:
		_her_body.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


# ------------------------------------------------------------------ pearls

static var _pearl: ShaderMaterial
static var _halo: StandardMaterial3D

## Warm, and it shines by itself. `wide` is from side to side.
static func pearl(wide: float, halo := true) -> Node3D:
	if _pearl == null:
		_pearl = ShaderMaterial.new()
		_pearl.shader = preload("res://shaders/nest_pearl.gdshader")
		var fade := Gradient.new()
		fade.set_color(0, Color(1.0, 0.46, 0.15, 0.55))
		fade.set_color(1, Color(1.0, 0.30, 0.08, 0.0))
		fade.add_point(0.35, Color(1.0, 0.40, 0.12, 0.20))
		var round_ := GradientTexture2D.new()
		round_.fill = GradientTexture2D.FILL_RADIAL
		round_.fill_from = Vector2(0.5, 0.5)
		round_.fill_to = Vector2(0.5, 0.0)
		round_.gradient = fade
		_halo = StandardMaterial3D.new()
		_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_halo.albedo_texture = round_
		_halo.disable_fog = true
		_halo.proximity_fade_enabled = true
		_halo.proximity_fade_distance = 1.4
	var ball := MeshInstance3D.new()
	ball.name = "Pearl"
	var s := SphereMesh.new()
	s.radius = wide * 0.5
	s.height = wide
	ball.mesh = s
	ball.material_override = _pearl
	if not halo:
		return ball
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * wide * 4.6
	glow.mesh = q
	glow.material_override = _halo
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.add_child(glow)
	return ball


# ------------------------------------------------------------------ what one hears

var _voice: AudioStreamPlayer3D
var _purr: AudioStreamPlayer3D
var _said := -1

## She breathes, slowly, and purrs in her sleep when somebody pets her. In here everything drips a little.
func _hear(t: float) -> void:
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.stream = load("res://assets/sounds/great_breath.wav")
		_voice.bus = "Effects"
		_voice.unit_size = 34.0
		_voice.max_distance = 420.0
		add_child(_voice)
		_voice.position = HEAD + LOOKS.normalized() * 74.0
		_purr = AudioStreamPlayer3D.new()
		var s: AudioStreamWAV = load("res://assets/sounds/great_purr.wav").duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		_purr.stream = s
		_purr.bus = "Effects"
		_purr.unit_size = 30.0
		_purr.max_distance = 300.0
		_purr.volume_db = -80.0
		add_child(_purr)
		_purr.position = HEAD
	var purrs := GreatTimes.between(t - purr_at, 0.4, 1.6, 7.0, 11.0) if home else 0.0
	_purr.volume_db = linear_to_db(clampf(0.27 * purrs + (0.05 if home else 0.0), 0.0001, 1.0))
	if _purr.playing != home:
		_purr.playing = home
	# Once with every second breath.
	var n := int(floorf(t * 0.62 / TAU / 2.0))
	if n != _said and home:
		if _said >= 0:
			_voice.pitch_scale = 0.80 + 0.03 * sin(n * 2.1)
			_voice.volume_db = -13.5
			_voice.play()
		_said = n
