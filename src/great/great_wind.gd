class_name GreatWind
extends Node3D
## What the wind of the ride looks like for whoever sits on her: fine streaks that shoot past, drops
## of spray torn off the water when she's low, and the loose end of a scarf that stands straight back.

var _streaks := ShaderMaterial.new()
var _node: MultiMeshInstance3D
var _ends := {}                      # Critter -> the loose end of its scarf


func _ready() -> void:
	name = "Wind"
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 1)
	many.mesh = quad
	many.instance_count = 420
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_streaks.shader = preload("res://shaders/great_wind.gdshader")
	_streaks.render_priority = 9
	_node = MultiMeshInstance3D.new()
	_node.multimesh = many
	_node.material_override = _streaks
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.custom_aabb = AABB(-Vector3.ONE * 3000.0, Vector3.ONE * 6000.0)
	_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_node)
	hide()


## `way`: which way we go. `fast`: metres a second. `spray`: 0 to 1, how much water is in the air.
func show_state(eye: Vector3, way: Vector3, fast: float, come: float, spray: float) -> void:
	visible = fast > 28.0
	if not visible:
		return
	_streaks.set_shader_parameter("eye", eye)
	_streaks.set_shader_parameter("way", way)
	_streaks.set_shader_parameter("fast", fast)
	_streaks.set_shader_parameter("come", fposmod(come, 7200.0))
	_streaks.set_shader_parameter("spray", spray)


## Everybody on her: ears back, tail back, and the scarf flies. `blow` is 0 to 1.
func ruffle(c: Critter, wind_from: Vector3, blow: float) -> void:
	c.blown = blow
	var to := (c.global_basis.orthonormalized().inverse() * wind_from).normalized()
	c.blown_way = Vector2(to.x, to.z)
	var end: MeshInstance3D = _ends.get(c)
	var neck: Array = c.look.wear.get("neck", [])
	if blow < 0.05 or neck.is_empty() or neck[0] not in ["scarf", "bandana"]:
		if end != null and is_instance_valid(end):
			end.queue_free()
		_ends.erase(c)
		return
	if end == null or not is_instance_valid(end):
		end = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.15, 0.74)
		plane.subdivide_depth = 10
		plane.center_offset = Vector3(0, 0, 0.37)
		end.mesh = plane
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/great_scarf.gdshader")
		m.set_shader_parameter("dye", Wardrobe.color(int(neck[1])))
		end.material_override = m
		end.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.sway.add_child(end)
		_ends[c] = end
	# From the back of the neck straight down the wind, a little up and down.
	var away := -Vector3(to.x, to.y, to.z)
	end.position = Vector3(0.09, 0.70, 0.0) + Vector3(away.x, 0, away.z) * 0.27
	end.basis = Basis.looking_at(-(away + Vector3.UP * lerpf(-0.6, 0.12, blow)).normalized(), Vector3.UP)
	(end.material_override as ShaderMaterial).set_shader_parameter("blow", blow)


func calm() -> void:
	for c: Variant in _ends:
		if is_instance_valid(c):
			(c as Critter).blown = 0.0
			if is_instance_valid(_ends[c]):
				(_ends[c] as Node).queue_free()
	_ends.clear()


func _exit_tree() -> void:
	calm()
