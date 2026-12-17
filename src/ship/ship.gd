class_name Ship
extends Node3D
## A soft hull: it sweeps through solids and never pushes other bodies.

enum Berth { FREE, BUILDING, RISING, HELD, LOWERING }

const FLOAT_SET := 0.07
const BASE_SPEED := 5.2
const PEDAL_BOOST := 0.55
const TURN_RATE := 1.1
const DIVE_SPEED := 2.4
const HULL_RADIUS := 1.14
const HULL_CENTER := Vector3(0, 0.38, 0)
const REACH := 4.3
const BUILD_SECONDS := 30.0
const GRIP_LAYER := 32
const SEATS := [
	Vector3(-0.30, -0.27, -0.01), Vector3(0.30, -0.27, -0.01),
	Vector3(-0.73, 0.02, 0.52), Vector3(0.73, 0.02, 0.52),
]

## Big heads, small bubble: whoever sits inside is drawn this much smaller, on a cushion.
const SNUG := 0.72
const CUSHION := 0.31

var yard: Shipyard
var id := 0
var title := "Walnut"
var paint := -1
var items := {}
var missing_cargo := {}
var cargo_reserved := 0
var shell := false
var bright := false
var roomy := false
var scuffed := false
var lamp := false
var jar := 1.0
var home := 0
var dock := 0
var berth := Berth.FREE
var build_left := 0.0
var crew := PackedInt32Array([0, 0, 0, 0])
var pedalling := {}
var lease := 0
var last_motion := 0.0
var last_pilot := 0.0
var blocked_since := -1.0
var clear_until := 0.0
var accepted := 0
var sent := 0
var motion := Vector3.ZERO
var spin := 0.0
var target := Vector3.ZERO
var target_yaw := 0.0
var diving := false
var _model: Dictionary
var _body: Node3D
var _spot: SpotLight3D
var _glass: GeometryInstance3D
var _grip: Area3D
var _bubbles: GPUParticles3D
var _drops: GPUParticles3D
var _paddle := 0.0
var _fold := 0.0
var _sound_left := 0.0
var _creak_left := 0.0

static var _shape: CylinderShape3D
static var _grip_shape: SphereShape3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_body = Node3D.new()
	add_child(_body)
	_model = WalnutModel.dress(_body)
	_glass = _model.glass
	_grip = Area3D.new()
	_grip.collision_layer = GRIP_LAYER
	_grip.collision_mask = 0
	_grip.monitorable = false
	_grip.monitoring = false
	_grip.set_meta("walnut", id)
	var sensor := CollisionShape3D.new()
	if _grip_shape == null:
		_grip_shape = SphereShape3D.new()
		_grip_shape.radius = 1.05
	sensor.shape = _grip_shape
	sensor.position.y = 0.36
	_grip.add_child(sensor)
	add_child(_grip)
	_spot = SpotLight3D.new()
	_spot.position = WalnutModel.LAMP + Vector3.FORWARD * 0.12
	_spot.rotation.x = -0.15
	_spot.light_color = Color("ffedc7")
	_spot.spot_angle = 36.0
	_spot.spot_attenuation = 0.8
	_spot.light_volumetric_fog_energy = 0.75
	_spot.distance_fade_enabled = true
	_spot.distance_fade_begin = 50.0
	_spot.distance_fade_length = 15.0
	_body.add_child(_spot)
	_bubbles = _spray(WalnutModel.STACK + Vector3.UP * 0.02, true)
	_drops = _spray(Vector3(0, -0.28, 0), false)
	look_finished()


func _spray(offset: Vector3, bubbles: bool) -> GPUParticles3D:
	var spray := GPUParticles3D.new()
	spray.position = offset
	spray.amount = 14 if bubbles else 34
	spray.lifetime = 1.55 if bubbles else 0.66
	spray.visibility_aabb = AABB(Vector3(-2, -3, -2), Vector3(4, 7, 4))
	spray.emitting = false
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3.UP if bubbles else Vector3.DOWN
	flow.spread = 16.0 if bubbles else 9.0
	flow.gravity = Vector3.UP * (0.49 if bubbles else -5.0)
	flow.initial_velocity_min = 0.20 if bubbles else 0.51
	flow.initial_velocity_max = 0.56 if bubbles else 1.2
	flow.scale_min = 0.42
	flow.scale_max = 1.0
	if not bubbles:
		flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		flow.emission_box_extents = Vector3(0.62, 0.16, 0.8)
	spray.process_material = flow
	var bead := SphereMesh.new()
	bead.radius = 0.045 if bubbles else 0.027
	bead.height = 0.085
	bead.radial_segments = 6
	bead.rings = 3
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.67, 0.94, 1.0, 0.58)
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.roughness = 0.18
	bead.material = skin
	spray.draw_pass_1 = bead
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(spray)
	return spray


func slots() -> int:
	return 24 if roomy else 12


func depth_limit() -> float:
	return 120.0 if shell else 60.0


func top_speed() -> float:
	return BASE_SPEED + PEDAL_BOOST * pedalling.size()


func rider(peer: int) -> int:
	return crew.find(peer) if peer > 0 else -1


func occupied() -> bool:
	return crew.count(0) < crew.size()


func seat_pose(seat: int, render := false) -> Transform3D:
	var pose := get_global_transform_interpolated() if render else global_transform
	pose.origin += pose.basis * SEATS[seat]
	return pose


func at_surface() -> bool:
	return berth == Berth.FREE and global_position.y > Ocean.height(global_position.x, global_position.z) - 0.44


func waterline(at: Vector3) -> float:
	var line := yard.world.caves.air_line(at)
	return Ocean.height(at.x, at.z) if is_nan(line) else line


func limits(at: Vector3) -> Vector3:
	var flat := Vector2(at.x, at.z).limit_length(SeaMap.EDGE - 0.8)
	var result := Vector3(flat.x, at.y, flat.y)
	var low := Ocean.height(flat.x, flat.y) - depth_limit()
	result.y = clampf(at.y, low, maxf(low, waterline(result) - FLOAT_SET + 0.07))
	return result


func pilot(delta: float, steer: Vector2, rise: float) -> bool:
	var turn_speed := steer.x * TURN_RATE
	spin = lerpf(spin, turn_speed, 1.0 - exp(-3.8 * delta))
	rotation.y = wrapf(rotation.y - spin * delta, -PI, PI)
	var wanted := basis * Vector3.FORWARD * (-steer.y * top_speed() * (1.0 if steer.y < 0.0 else 0.48))
	var at := global_position
	var low := Ocean.height(at.x, at.z) - depth_limit()
	var floor_push := clampf((low + 2.4 - at.y) * 1.1, 0.0, DIVE_SPEED + 0.9)
	var pressing := rise < -0.1 and floor_push > 0.65
	var surface := waterline(at) - FLOAT_SET
	diving = rise < -0.1 or (diving and at.y < surface - 0.24)
	if not diving and rise >= 0.0:
		wanted.y = clampf((surface - at.y) * 5.0, -1.9, 2.8)
	else:
		wanted.y = rise * DIVE_SPEED + floor_push
	motion = motion.lerp(wanted, 1.0 - exp(-2.15 * delta))
	var step := limits(at + motion * delta) - at
	var arrived := sweep(at, step)
	var hit := (arrived - at - step).length_squared() > 0.00005
	if hit:
		var left := at + step - arrived
		# Keep the part of a stroke that runs along the obstruction.
		var sideways := Vector3(left.x, 0, 0)
		var along := Vector3(0, 0, left.z)
		if absf(left.x) > absf(left.z):
			arrived = sweep(sweep(arrived, along), sideways)
		else:
			arrived = sweep(sweep(arrived, sideways), along)
		arrived = sweep(arrived, Vector3(0, left.y, 0))
		var travelled := arrived - at
		# A grounding stops the downward stroke. The pedals can still back away.
		for axis in 3:
			if absf(travelled[axis] - step[axis]) > 0.001:
				motion[axis] = travelled[axis] / maxf(delta, 0.001) * 0.63
	global_position = arrived
	if pressing:
		creak()
	return hit


func float_idle(delta: float) -> void:
	motion = motion.move_toward(Vector3.ZERO, delta * 5.5)
	var at := global_position
	var surface := waterline(at) - FLOAT_SET
	var up := (surface - at.y) * 4.5 if at.y > surface - 0.54 else 0.0
	up = maxf(up, clampf(Ocean.height(at.x, at.z) - depth_limit() - at.y, 0.0, 1.0))
	global_position = sweep(at, limits(at + (motion + Vector3.UP * up) * delta) - at)


func sweep(from: Vector3, step: Vector3) -> Vector3:
	if step.length_squared() < 0.00000001:
		return from
	var query := hull_at(from)
	query.motion = step
	var safe := get_world_3d().direct_space_state.cast_motion(query)
	if safe.size() != 2:
		return from
	var to := from + step * safe[0]
	# Release contact when a tiny step leads back into clear water.
	if safe[0] < 0.05 and step.length_squared() <= 0.0225 and fits(from + step):
		return from + step
	if not fits(to):
		return from
	return to


func fits(at: Vector3) -> bool:
	return not yard.world.is_rock(at) and get_world_3d().direct_space_state.intersect_shape(hull_at(at), 1).is_empty()


static func hull_at(at: Vector3) -> PhysicsShapeQueryParameters3D:
	if _shape == null:
		_shape = CylinderShape3D.new()
		_shape.radius = HULL_RADIUS
		_shape.height = 2.11
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.transform.origin = at + HULL_CENTER
	query.collision_mask = World.SOLID
	return query


func creak() -> void:
	if _creak_left <= 0.0:
		_creak_left = 1.8
		Sfx.play_at("walnut_wood", global_position, -16.0, randf_range(0.87, 1.03), 18.0)


func look_finished() -> void:
	_model.label.text = title
	_model.scuffs.visible = scuffed and berth != Berth.BUILDING
	var dye := Color(1, 1, 1, 0)
	if paint >= 0:
		dye = Items.LIST[Items.FLOWERS[paint]].flower
		dye.a = 0.67
	_model.shell.set_instance_shader_parameter("paint", dye)
	for fin: MeshInstance3D in _model.fins:
		fin.set_instance_shader_parameter("paint", dye)
	_spot.spot_range = 38.0 if bright else 23.0
	_spot.light_energy = (13.0 if bright else 8.0) * (1.0 + 0.12 * jar)
	_spot.visible = lamp and berth != Berth.BUILDING
	_model.wick.visible = _spot.visible


func _process(delta: float) -> void:
	_creak_left -= delta
	var camera := get_viewport().get_camera_3d()
	var distance := camera.global_position.distance_squared_to(global_position) if camera != null else INF
	var near := distance < 80.0 * 80.0
	var water := waterline(global_position)
	var bob := berth == Berth.FREE and water - global_position.y < 0.9
	var fold := berth != Berth.FREE
	if near and not fold:
		fold = yard.near_pool(global_position)
	var going := minf(1.0, motion.length() / 3.4 + absf(spin) * 0.25)
	_fold = move_toward(_fold, float(fold), delta * 2.6)
	_paddle += delta * (2.7 + 5.0 * going)
	if near:
		_body.rotation.x = sin(Ocean.clock * 1.65 + id) * 0.048 * float(bob)
		_body.rotation.z = sin(Ocean.clock * 1.49 + id) * 0.058 * float(bob) + spin * 0.08
		for i in 4:
			var fin: MeshInstance3D = _model.fins[i]
			var side := -1.0 if i % 2 == 0 else 1.0
			var phase := _paddle + (PI if i >= 2 else 0.0) + side * 0.36
			var flap := sin(phase) * (0.12 + 0.53 * going)
			fin.rotation.y = side * lerpf(0.30 + flap, -1.40 if i < 2 else 1.32, _fold)
			fin.rotation.z = side * lerpf(cos(phase) * (0.09 + going * 0.24), 0.36, _fold)
	_bubbles.emitting = near and berth == Berth.FREE and global_position.y + WalnutModel.STACK.y < water - 0.15
	_drops.emitting = near and berth == Berth.RISING
	if near and _spot.visible:
		_spot.light_energy = (13.0 if bright else 8.0) * (1.0 + 0.12 * jar)
	_sound_left -= delta
	if distance < 20.0 * 20.0 and _sound_left <= 0.0 and (going > 0.20 or _bubbles.emitting or _drops.emitting):
		_sound_left = (0.95 if going > 0.20 else 2.1) + randf_range(0.0, 0.25)
		var sound := "walnut_pedal" if going > 0.20 else ("walnut_bubbles" if _bubbles.emitting else "drip")
		Sfx.play_at(sound, global_position, -18.0, randf_range(0.92, 1.08), 16.0)
	var finished := berth != Berth.BUILDING
	var cut := 10.0 if finished else lerpf(-0.67, 1.44, 1.0 - build_left / BUILD_SECONDS)
	if not finished or not _glass.visible:
		_model.fixed.set_instance_shader_parameter("cut", cut)
		_model.shell.set_instance_shader_parameter("cut", cut)
		for fin: MeshInstance3D in _model.fins:
			fin.visible = finished or cut > -0.28
	_glass.visible = finished
	_model.label.visible = finished
