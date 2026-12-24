class_name Ocean
extends Node3D
## The water surface. The shader and height() use the same waves and the same clock.

const FAR := 4200.0             # from up in a balloon you see a long way, until the haze has it all

static var clock := 0.0
static var level := Vector4(0, 0, 0, 1)       # how far it has sunk, one long wave, how rough it is: shaders/sea_level.gdshaderinc

var mat: ShaderMaterial


## Surface height at a spot. Keep in step with shaders/water.gdshader.
static func height(x: float, z: float) -> float:
	return level.w * (0.16 * sin(x * 0.23 + clock * 0.9)
		+ 0.12 * sin(z * 0.31 - clock * 1.1 + x * 0.1)
		+ 0.06 * sin((x + z) * 0.6 + clock * 1.7)) + swell(z)


## The same as sea_swell() in shaders/sea_level.gdshaderinc.
static func swell(z: float) -> float:
	if level.x == 0.0 and level.z == 0.0:
		return 0.0
	var off := (z - level.y) / 21.0
	return level.x + level.z * exp(-off * off)


func _ready() -> void:
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	var near := PlaneMesh.new()
	near.size = Vector2(480, 480)
	near.subdivide_width = 159
	near.subdivide_depth = 159
	_add(near, mat, Vector3.ZERO)
	for side: Array in [[Vector2(FAR * 2.0, FAR - 240.0), Vector3(0, 0, -FAR * 0.5 - 120.0)], [Vector2(FAR * 2.0, FAR - 240.0), Vector3(0, 0, FAR * 0.5 + 120.0)], [Vector2(FAR - 240.0, 480), Vector3(-FAR * 0.5 - 120.0, 0, 0)], [Vector2(FAR - 240.0, 480), Vector3(FAR * 0.5 + 120.0, 0, 0)]]:
		var far := PlaneMesh.new()
		far.size = side[0]
		_add(far, mat, side[1])


func _add(mesh: Mesh, with: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = with
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _process(delta: float) -> void:
	clock = Clock.now if Net.active else clock + delta      # shared time, so everyone sees the same waves
	# The sheet follows the camera in whole grid steps, so the waves don't slide.
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		position = Vector3(snappedf(cam.global_position.x, 3.0), 0, snappedf(cam.global_position.z, 3.0))
	RenderingServer.global_shader_parameter_set("wave_time", clock)
