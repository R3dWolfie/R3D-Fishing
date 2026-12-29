class_name LensShine
extends Node3D
## The clue to the next piece of the lens: it shines. After dark its light comes out of the sea and
## can be seen from the pier at home, by day it glitters on the water once somebody is close.

signal seen(words: String)

const HIGH := 34.0
const BY_DAY := 0.30
const NEAR := 110.0                  # how close one has to be by day
const TELL := 0.7                    # so dark, and somebody tells you

var world: World
var piece := -1
var glow := 0.0                      # 0 by day, 1 at night
var _parts: Array[MeshInstance3D] = []
var _glitter := CPUParticles3D.new()
var _told := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for kind in 3:
		var part := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = [Vector2(5.0, HIGH), Vector2(20, 20), Vector2(3.4, 10.0)][kind]
		if kind == 1:
			quad.orientation = PlaneMesh.FACE_Y
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/lens_shine.gdshader")
		paint.set_shader_parameter("kind", kind)
		part.mesh = quad
		part.material_override = paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = 40.0
		add_child(part)
		_parts.append(part)
	_parts[0].position.y = HIGH * 0.5 - 0.3
	_parts[1].position.y = 0.32
	var spark := QuadMesh.new()
	spark.size = Vector2(0.16, 0.16)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.albedo_color = Color("fff0b8")
	paint.disable_fog = true
	spark.material = paint
	_glitter.mesh = spark
	_glitter.amount = 22
	_glitter.lifetime = 1.8
	_glitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_glitter.emission_sphere_radius = 3.2
	_glitter.direction = Vector3.UP
	_glitter.spread = 14.0
	_glitter.gravity = Vector3.ZERO
	_glitter.initial_velocity_min = 0.3
	_glitter.initial_velocity_max = 0.9
	var curve := Curve.new()
	for p: Vector2 in [Vector2(0, 0), Vector2(0.3, 1), Vector2(1, 0)]:
		curve.add_point(p)
	_glitter.scale_amount_curve = curve
	_glitter.position.y = 0.4
	_glitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glitter)
	visible = false


## Over the piece nobody has found yet. With all four back there's nothing left to show.
func move_to(i: int) -> void:
	piece = i
	visible = i >= 0
	if i < 0:
		return
	var at: Vector2 = SeaMap.LENS[i].at
	position = Vector3(at.x, 0, at.y)
	var deep := -world.terrain.height(at.x, at.y) - 1.6
	(_parts[2].mesh as QuadMesh).size.y = deep
	_parts[2].position.y = -deep * 0.5


func _process(_delta: float) -> void:
	var next := world.goal.next_piece()
	if next != piece:
		move_to(next)
	if piece < 0 or Net.dedicated or world.me == null:
		return
	glow = night()
	var cam := get_viewport().get_camera_3d()
	var gap := Vector2(cam.global_position.x - position.x, cam.global_position.z - position.z).length() if cam != null else INF
	var near := smoothstep(NEAR, NEAR * 0.6, gap)
	_parts[0].visible = glow > 0.01
	for part: Array in [[0, glow * 0.75], [1, maxf(glow, near * BY_DAY)], [2, maxf(glow * 0.6, near * 0.35)]]:
		(_parts[part[0]].material_override as ShaderMaterial).set_shader_parameter("strength", part[1])
	_glitter.emitting = near > 0.0
	_glitter.visible = near > 0.0
	if glow > TELL and not _told.has(piece) and not world.me.under and not world.me.asleep and not world.me.frozen:
		_told[piece] = true
		seen.emit("Something shines out of the sea in the %s" % FriendView.way(world.me.global_position, position))


## How dark it is: the light comes up with the dusk and goes with the morning.
static func night() -> float:
	var part := Clock.part()
	return maxf(smoothstep(Clock.NIGHT_AT - 0.05, Clock.NIGHT_AT + 0.05, part), 1.0 - smoothstep(0.0, 0.03, part))
