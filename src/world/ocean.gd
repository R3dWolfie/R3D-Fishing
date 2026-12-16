class_name Ocean
extends Node3D
## The water surface. The shader and height() use the same waves and the same clock.

static var clock := 0.0


## Surface height at a spot. Keep in step with shaders/water.gdshader.
static func height(x: float, z: float) -> float:
	var fade := 1.0 - smoothstep(170.0, 230.0, maxf(absf(x), absf(z)))
	return fade * (0.16 * sin(x * 0.23 + clock * 0.9)
		+ 0.12 * sin(z * 0.31 - clock * 1.1 + x * 0.1)
		+ 0.06 * sin((x + z) * 0.6 + clock * 1.7))


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	var near := PlaneMesh.new()
	near.size = Vector2(480, 480)
	near.subdivide_width = 159
	near.subdivide_depth = 159
	_add(near, mat, Vector3.ZERO)
	for side: Array in [[Vector2(2480, 1000), Vector3(0, 0, -740)], [Vector2(2480, 1000), Vector3(0, 0, 740)], [Vector2(1000, 480), Vector3(-740, 0, 0)], [Vector2(1000, 480), Vector3(740, 0, 0)]]:
		var far := PlaneMesh.new()
		far.size = side[0]
		_add(far, mat, side[1])


func _add(mesh: Mesh, mat: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _process(delta: float) -> void:
	clock += delta
	RenderingServer.global_shader_parameter_set("wave_time", clock)
