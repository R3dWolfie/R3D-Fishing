class_name GreatGlow
extends Node3D
## Her light in the water, seen from above it: the bands that lie on the sea over her, the paths
## of light that run towards us from far out, and what wells up from the deep before she comes.

const T := preload("res://src/great/great_times.gd")

var coarse := false
var _under := ShaderMaterial.new()
var _far := ShaderMaterial.new()
var _below := ShaderMaterial.new()
var _parts: Array[MeshInstance3D] = []


func _ready() -> void:
	name = "Glow"
	_under.shader = preload("res://shaders/great_under.gdshader")
	_under.render_priority = 1
	_far.shader = preload("res://shaders/great_halo.gdshader")
	_far.render_priority = 3
	_below.shader = preload("res://shaders/great_below.gdshader")
	_below.render_priority = 2
	_add(_ribbon(200 if coarse else 420, 12), _under)
	_add(_ribbon(200 if coarse else 420, 10 if coarse else 22, 0.0), _far)
	var plane := PlaneMesh.new()
	plane.subdivide_width = 24 if coarse else 48
	plane.subdivide_depth = 24 if coarse else 48
	_add(plane, _below)
	hide()


func _add(mesh: Mesh, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(-Vector3.ONE * 3000.0, Vector3.ONE * 6000.0)
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	_parts.append(mi)


## A band as long as she is. UV: along, and from side to side; UV2.x counts her stripes as the body does.
static func _ribbon(rings: int, across: int, from := -1.0) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	var thick: Array = GreatBody.BIG.thick
	var step := float(GreatBody.BIG.long) / (rings - 1)
	var l := 0.0
	for i in rings:
		var share := float(i) / (rings - 1)
		if i > 0:
			l += step / ((GreatMeshes.radius(share, thick) + GreatMeshes.radius(share - 1.0 / (rings - 1), thick)) / 12.0)
		for j in across + 1:
			verts.append(Vector3.ZERO)
			norms.append(Vector3.UP)
			uv.append(Vector2(share, lerpf(from, 1.0, float(j) / across)))
			uv2.append(Vector2(l, 0))
	GreatMeshes._fields(index, 0, rings, across + 1)
	return GreatMeshes._mesh(verts, norms, uv, uv2, index)


func show_state(t: float, act: int, body: GreatBody, lit: float, pulse: float, from: float, eye_wet: float, well := Vector3.ZERO) -> void:
	show()
	_parts[0].visible = lit > 0.004
	# The paths of light far out belong to the leap; they fade when she's with us.
	var far := 1.0 if act == T.Act.LEAP else 1.0 - smoothstep(0.0, 3.5, t) if act == T.Act.FACE else 0.0
	_parts[1].visible = lit * far > 0.004 and eye_wet < 0.5
	for mat: ShaderMaterial in [_under, _far]:
		mat.set_shader_parameter("bone_at", body.places())
		mat.set_shader_parameter("bone_up", body.backs())
		mat.set_shader_parameter("gap", body.gap)
		mat.set_shader_parameter("lit", lit)
		mat.set_shader_parameter("lit_from", from)
		mat.set_shader_parameter("pulse", pulse)
	_far.set_shader_parameter("lit", lit * far)
	_under.set_shader_parameter("eye_wet", eye_wet)
	var much := 0.0
	if act == T.Act.LEAP and t > 28.0:
		much = 0.8 * T.between(t, 28.6, GreatLeap.UP - 0.2, GreatLeap.UP + 0.1, GreatLeap.UP + 1.2)
		much *= 0.88 + 0.12 * sin((t - 28.6) * TAU / 0.9)
	if well.z > 0.0:
		much = well.z
		_below.set_shader_parameter("place", Vector2(well.x, well.y))
		_below.set_shader_parameter("soft", 0.6)
	_parts[2].visible = much > 0.01 and eye_wet < 0.5
	if _parts[2].visible:
		_below.set_shader_parameter("much", much)
		_below.set_shader_parameter("wide", 24.0 + 460.0 * much if well.z > 0.0 else 70.0 + 75.0 * much)
