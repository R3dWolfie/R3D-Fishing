class_name FishingWater
extends MeshInstance3D
## One sheet follows the line's entry into water. Foam ripples share the tide clock.

static var _skin: ShaderMaterial
static var _sheet: PlaneMesh
static var _spray_mesh: ArrayMesh
var _spray: MeshInstance3D
var _last := Vector3.ZERO
var _last_jump := false
var _burst := -99.0


func _ready() -> void:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://shaders/fishing_wake.gdshader")
		_skin.render_priority = 2
		_sheet = PlaneMesh.new()
		_sheet.size = Vector2(2.4, 2.4)
		_sheet.subdivide_width = 4
		_sheet.subdivide_depth = 4
		_spray_mesh = _droplets()
	mesh = _sheet
	material_override = _skin
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false
	_spray = MeshInstance3D.new()
	_spray.mesh = _spray_mesh
	_spray.material_override = Scenery.material()
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spray)


static func _droplets() -> ArrayMesh:
	var k := MeshKit.new()
	for i in 11:
		var a := i * TAU / 11.0
		var r := 0.18 + 0.069 * (i % 5)
		var p := Vector3(cos(a) * r, 0.09 + 0.081 * (i % 4), sin(a) * r)
		k.blob(p, Vector3(0.026, 0.065, 0.025) * (1.0 + 0.34 * (i % 3)), Color("ddfbec"), 3, 5)
	return k.commit()


func follow(p: Player, tip: Vector3, fish: Vector3, net_ready: bool) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or eye.global_position.distance_squared_to(fish) > 6400.0:
		visible = false
		return
	var pool: Variant = p.world.base.pool_at(fish)
	var cave := p.world.caves.air_line(fish)
	var sea := pool == null and is_nan(cave)
	var level: float = Ocean.height(fish.x, fish.z) if sea else (pool.y if pool != null else cave)
	var depth := level - fish.y
	if depth > 32.0 or tip.y < level and depth > 1.0:
		visible = false
		return
	var entry := fish if depth <= 0.0 else tip.lerp(fish, clampf((tip.y - level) / maxf(0.01, tip.y - fish.y), 0.0, 1.0))
	visible = true
	global_position = Vector3(entry.x, 0.0 if sea else level + 0.035, entry.z)
	var move := Vector2(fish.x - _last.x, fish.z - _last.z)
	_last = fish
	var jumping := depth < -0.28
	if jumping != _last_jump:
		_last_jump = jumping
		_burst = Clock.now
	var splash := clampf(1.0 - (Clock.now - _burst) * 1.65, 0.0, 1.0)
	var close := 1.0 - smoothstep(0.3, 4.5, depth)
	var much := clampf(0.28 + p.tension * 0.51 + close * 0.23 + splash * 0.35, 0.18, 1.0)
	var extent := lerpf(0.53, 1.23, close) + splash * 0.53
	scale = Vector3(extent, 1, extent)
	set_instance_shader_parameter("churn", much)
	set_instance_shader_parameter("landing", float(net_ready))
	set_instance_shader_parameter("open_sea", float(sea))
	if move.length_squared() > 0.0002:
		set_instance_shader_parameter("turn", move.angle())
	_spray.visible = splash > 0.06
	if _spray.visible:
		_spray.position.y = (level if sea else 0.0) + sin((1.0 - splash) * PI) * 0.24
		_spray.rotation.y = (1.0 - splash) * 0.72
		_spray.scale = Vector3(lerpf(2.1, 0.53, splash), splash + 0.22, lerpf(2.1, 0.53, splash))
