class_name SeaGate
extends Node3D
## A rock arch that stands out in the open sea, southwest, a good way past where the current turns
## everybody round. By day one sees it in the haze from the south beaches. Nobody can get to it,
## so it's only a picture: nothing to bump into, nothing in any save.

const AT := Vector3(-310, 0, 420)
const TURN := 2.336                  # the way through runs southwest
const WIDE := 66.0                   # half of the way through, at the water
const HIGH := 114.0                  # and as high it is in the middle


func _ready() -> void:
	name = "SeaGate"
	position = AT
	rotation.y = TURN
	var rng := FastNoiseLite.new()
	rng.seed = 5
	rng.frequency = 0.017
	rng.fractal_octaves = 4
	var kit := {"verts": PackedVector3Array(), "cols": PackedColorArray(), "index": PackedInt32Array()}
	_arch(kit, rng)
	# What's left of others beside it.
	for row: Array in [[Vector3(124, 0, 22), 22.0, 58.0], [Vector3(-128, 0, -26), 26.0, 84.0], [Vector3(-166, 0, 8), 15.0, 33.0], [Vector3(158, 0, -34), 13.0, 25.0]]:
		_stack(kit, rng, row[0], row[1], row[2])
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(kit)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func _arch(kit: Dictionary, rng: FastNoiseLite) -> void:
	const RINGS := 84
	const SIDES := 26
	var start: int = kit.verts.size()
	for i in RINGS + 1:
		# Up one leg, over, and down the other. The legs go on down below the water.
		var u := float(i) / RINGS
		var a := lerpf(-0.42, PI + 0.42, u)
		var leg := 1.0 - sin(clampf(a, 0.0, PI))
		var thick := lerpf(19.0, 34.0, pow(leg, 1.4))
		var deep := lerpf(20.0, 33.0, pow(leg, 1.2))
		var out_ := Vector3(cos(a), sin(a), 0)
		var mid := Vector3(cos(clampf(a, 0.0, PI)) * (WIDE + thick), maxf(sin(clampf(a, 0.0, PI)), 0.0) * (HIGH + thick), 0)
		if a < 0.0 or a > PI:
			mid.y = -90.0 * sin(minf(absf(a), absf(a - PI)))
			out_ = Vector3(signf(cos(a)), 0, 0)
		for j in SIDES + 1:
			var b := j % SIDES * TAU / SIDES
			var way := out_ * cos(b) + Vector3(0, 0, 1) * sin(b)
			_point(kit, rng, mid + out_ * cos(b) * thick + Vector3(0, 0, sin(b) * deep), way, 11.0)
	_net(kit, start, RINGS, SIDES)


static func _stack(kit: Dictionary, rng: FastNoiseLite, at: Vector3, wide: float, high: float) -> void:
	const RINGS := 20
	const SIDES := 16
	var start: int = kit.verts.size()
	for i in RINGS + 1:
		var u := float(i) / RINGS
		var y := lerpf(-50.0, high, u)
		var r := wide * (1.25 - 0.55 * u) * (sqrt(1.0 - pow(maxf(u - 0.72, 0.0) / 0.281, 2.0)) if u > 0.72 else 1.0)
		for j in SIDES + 1:
			var b := j % SIDES * TAU / SIDES
			var way := Vector3(cos(b), 0, sin(b))
			_point(kit, rng, at + Vector3(0, y, 0) + way * r, way, 6.0 * minf(1.0, r / wide * 1.6))
	_net(kit, start, RINGS, SIDES)


## Big lumps, and ledges where the hard layers stand out. Moss on top, a dark wet foot with a pale line of barnacles.
static func _point(kit: Dictionary, rng: FastNoiseLite, p: Vector3, way: Vector3, rough: float) -> void:
	var lump := rng.get_noise_3dv(p) * rough * 1.5
	var layer := p.y * 0.115 + rng.get_noise_3dv(p * 0.35) * 2.2
	var ledge := smoothstep(0.30, 0.52, absf(fposmod(layer, 1.0) - 0.5) * 2.0 * 0.75) * 2.6 - 1.2
	p += way * (lump + ledge)
	var stone := Color("8d8478").lerp(Color("6c6660"), fposmod(floorf(layer) * 0.37, 1.0))
	stone = stone.lerp(Color("a5988a"), clampf(rng.get_noise_3dv(p * 2.3) * 1.2, 0.0, 0.6))
	stone = stone.lerp(Color("4b4a49"), smoothstep(9.0, 1.0, p.y) * 0.85)
	stone = stone.lerp(Color("c9c2b0"), 0.55 * smoothstep(1.5, 0.0, absf(p.y - 4.2 - rng.get_noise_3dv(p * 3.0) * 2.0)))
	kit.verts.append(p)
	kit.cols.append(stone)


static func _net(kit: Dictionary, start: int, rings: int, sides: int) -> void:
	for i in rings:
		for j in sides:
			var k := start + i * (sides + 1) + j
			kit.index.append_array([k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1])


static func _mesh(kit: Dictionary) -> ArrayMesh:
	var verts: PackedVector3Array = kit.verts
	var cols: PackedColorArray = kit.cols
	var index: PackedInt32Array = kit.index
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for i in range(0, index.size(), 3):
		var n := (verts[index[i + 2]] - verts[index[i]]).cross(verts[index[i + 1]] - verts[index[i]])
		for k in 3:
			norms[index[i + k]] += n
	for i in norms.size():
		norms[i] = norms[i].normalized()
		# Whatever looks up is green.
		if verts[i].y > 14.0:
			cols[i] = cols[i].lerp(Color("5f8a45").lerp(Color("7ba04f"), fposmod(i * 0.37, 1.0)), smoothstep(0.55, 0.80, norms[i].y))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
