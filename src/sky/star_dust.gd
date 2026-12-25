class_name StarDust
extends MeshInstance3D
## The very many small stars one only sees far from every lamp, once the eyes are used to the dark:
## some thousands, big and small, and a pale band of them right across the sky. They turn with the
## others (StarData). `out` says how many have come out so far. One mesh and one draw call, and
## nothing at all while there are none. With `mirrored` they lie in still water (CalmPatch).

const MANY := 9500
const CLOUDS := 260
const IN_BAND := 0.50                         # so many of them belong to the band
const BAND := Vector3(-0.85932, 0.42202, -0.28890)        # it lies all round this, seen from the middle

static var _mesh: ArrayMesh

var out := 0.0
var mirrored := false


func _init(in_water := false) -> void:
	mirrored = in_water
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/star_dust.gdshader")
	look.set_shader_parameter("mirrored", in_water)
	look.render_priority = 3 if in_water else 0
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16000.0
	visible = false


## Made ahead of time, so nothing stops when they come out.
func prepare() -> void:
	mesh = field()


func show_state(mood: Mood, eye: Vector3, glow: float, level := 0.0, shiver := Vector4.ZERO) -> void:
	visible = out > 0.002 and glow > 0.02
	if not visible:
		return
	if mesh == null:
		prepare()
	global_transform = Transform3D(mood.stars.basis, eye)
	var look := material_override as ShaderMaterial
	look.set_shader_parameter("out_", out)
	look.set_shader_parameter("glow_strength", glow)
	look.set_shader_parameter("rows", mood.star_mat.get_shader_parameter("rows"))
	if mirrored:
		look.set_shader_parameter("level", level)
		look.set_shader_parameter("shiver", shiver)


## How far from the middle of the band a direction is, in radians, with bends in it.
static func aside(d: Vector3) -> float:
	return asin(clampf(d.dot(BAND.normalized()), -1.0, 1.0))


static func field() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var all := MANY + CLOUDS
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var own := PackedVector2Array()
	var cols := PackedColorArray()
	var index := PackedInt32Array()
	verts.resize(all * 4)
	uvs.resize(all * 4)
	own.resize(all * 4)
	cols.resize(all * 4)
	index.resize(all * 6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var tones: Array[Color] = [Color("dfe8ff"), Color("cddcff"), Color("eef2ff"), Color("fff1d8"), Color("ffe0c0")]
	var pole := BAND.normalized()
	var a := pole.cross(Vector3.UP).normalized()
	var b := pole.cross(a)
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in all:
		var cloud := i >= MANY
		var d := Vector3.ZERO
		if cloud or i < MANY * IN_BAND:
			var t := rng.randf() * TAU
			# It's wider and brighter in places, and wanders a little.
			var wide := 0.125 + 0.050 * sin(t * 2.0 + 0.6) + 0.025 * sin(t * 5.0)
			var off := rng.randfn(0.0, wide * (0.60 if cloud else 1.0)) + 0.05 * sin(t * 3.0 + 1.0)
			# A dark lane runs along the middle of one half.
			if not cloud and absf(off - 0.03 * sin(t * 4.0)) < 0.022 * maxf(sin(t + 0.4), 0.0) and rng.randf() < 0.85:
				off += 0.06 * signf(off)
			d = ((a * cos(t) + b * sin(t)) * cos(off) + pole * sin(off)).normalized()
		else:
			d = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var bright := pow(rng.randf(), 3.6) * 0.80 + 0.04
		var c := tones[rng.randi() % tones.size()]
		if cloud:
			bright = rng.randf_range(0.35, 1.0)
			c = Color("8fa6dc").lerp(Color("c9a6c8"), rng.randf() * 0.7)
		# The bright ones are there first.
		var order := clampf(rng.randf() * 0.75 + 0.25 * (1.0 - bright), 0.0, 1.0)
		for k in 4:
			verts[i * 4 + k] = d * StarData.FAR
			uvs[i * 4 + k] = corners[k]
			own[i * 4 + k] = Vector2(order, 1.0 if cloud else 0.0)
			cols[i * 4 + k] = Color(c.r, c.g, c.b, bright)
		for k in 6:
			index[i * 6 + k] = i * 4 + [0, 1, 2, 0, 2, 3][k]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = own
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = index
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh
