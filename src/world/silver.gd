class_name Silver
extends Node3D
## Shoals of small silver fish on their rounds through the bay, a few hundred each. They only
## need the clock, so everyone sees the same ones in the same place, and there's no script per
## fish: a shoal is a line of eight points that follows its way, the shader hangs the fish on it.
## They're company, like the clouds of tiny fish round the reef: nothing on a hook, nothing to
## catch, and they make room for whoever swims into them.

const FISH := 340
const POINTS := 8
const SEE := 95.0
const GLIMMER := 60.0              # beyond this it's a glimmer: a few dozen flat flakes
const SHY := 8                     # as many as the shader makes room for
## middle of the round, where to start looking outward, how deep the water must be there, how
## deep they swim, how much water below them, how long a shoal, where on its round (part of it)
const ROUNDS := [
	[Vector2(0, 0), 46.0, 7.0, 4.6, 2.2, 10.0, 0.0],
	[Vector2(0, 0), 46.0, 7.0, 4.6, 2.2, 8.0, 0.53],
	[Vector2(10, 165), 74.0, 9.0, 5.5, 2.6, 11.0, 0.2],
	[Vector2(215, -15), 60.0, 14.0, 9.0, 3.2, 12.0, 0.7],
	[Vector2(0, -105), 14.0, 26.0, 15.0, 6.0, 12.0, 0.35],
]
const PACE := 1.45


class Body:
	var way: Sealife.Way
	var node := MultiMeshInstance3D.new()
	var paint := ShaderMaterial.new()
	var long := 10.0
	var offset := 0.0
	var lead := Callable()              # a film may say itself where the head is after so many metres
	var spine := PackedVector3Array()
	var middle := Vector3.ZERO
	var guests: Array[FishView] = []    # bigger fish swimming through it
	var look_again := 0.0
	var glimmer := false                # so far off that it's drawn as one


var life: Sealife
var bodies: Array[Body] = []
var _mesh: ArrayMesh
var _flake: ArrayMesh


func _ready() -> void:
	var kit := MeshKit.new()
	Sealife._fry(kit)
	_mesh = kit.commit()
	var flake := MeshKit.new()
	flake.fin(Vector3(0, 0, -0.5), Vector3(0, 0.22, 0.05), Vector3(0, 0, 0.5), Color.WHITE)
	flake.fin(Vector3(0, 0, -0.5), Vector3(0, 0, 0.5), Vector3(0, -0.22, 0.05), Color.WHITE)
	_flake = flake.commit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4411
	for plan: Array in ROUNDS:
		var one := Body.new()
		one.long = plan[5]
		_people(one, rng)
		bodies.append(one)
	land_changed()


## Their rounds, over the ground as it is now.
func land_changed() -> void:
	for i in bodies.size():
		var plan: Array = ROUNDS[i]
		var one := bodies[i]
		one.way = life._way(life._round(plan[0], plan[1], plan[2]), plan[3], plan[4])
		one.offset = float(plan[6]) * one.way.length


func _people(one: Body, rng: RandomNumberGenerator) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = _mesh
	many.instance_count = FISH
	for i in FISH:
		# Most are middling, a few are twice the size of the smallest, and those keep to the middle.
		var big := clampf(rng.randfn(0.0, 0.33), -0.6, 1.0)
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.31 + 0.10 * big)), Vector3.ZERO))
		many.set_instance_color(i, Color("d4ecf4").lerp(Color("fff0c8"), 0.18 * rng.randf()))
		var spread := lerpf(1.0, 0.6, clampf(big, 0.0, 1.0))
		many.set_instance_custom_data(i, Color(clampf(0.5 + rng.randfn(0.0, 0.21), 0.01, 0.99),
			clampf(rng.randfn(0.0, 0.52), -1.5, 1.5) * spread, clampf(rng.randfn(0.0, 0.52), -1.5, 1.5) * spread, rng.randf()))
	one.paint.shader = preload("res://shaders/silver.gdshader")
	one.paint.set_shader_parameter("shy", _nobody())
	one.node.multimesh = many
	one.node.material_override = one.paint
	one.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	one.node.visible = false
	add_child(one.node)


## Where a shoal is, from its head to its end. It swerves left and right on its way.
func spine_at(one: Body, now: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var head := one.offset + now * PACE + 1.6 * sin(now * 0.23)
	for i in POINTS:
		var d := head - one.long * i / (POINTS - 1.0)
		var at: Vector3
		if one.lead.is_valid():
			at = one.lead.call(now - one.long * i / (POINTS - 1.0) / PACE)
		else:
			at = one.way.at(d)
			var ahead := one.way.at(d + 0.8) - at
			var side := Vector3(-ahead.z, 0.0, ahead.x).normalized()
			at += side * (2.1 * sin(d * 0.13) + 1.1 * sin(d * 0.31 + 1.0)) + Vector3(0, 0.7 * sin(d * 0.17), 0)
			at.y = clampf(at.y, life.world.terrain.height(at.x, at.z) + 1.7, -1.7)
			at = life.world.base.reef.sea.over(at, 2.4)
		out.append(at)
	return out


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not Settings.now.wildlife:
		for one in bodies:
			one.node.visible = false
		return
	var eye := cam.global_position
	var see := SEE * clampf(float(Settings.now.distance), 0.5, 1.2)
	var now := Clock.now
	for one in bodies:
		var head := one.way.at(one.offset + now * PACE) if not one.lead.is_valid() else one.lead.call(now) as Vector3
		one.node.visible = head.distance_squared_to(eye) < see * see
		if not one.node.visible:
			continue
		one.spine = spine_at(one, now)
		one.middle = one.spine[POINTS / 2]
		var box := AABB(one.spine[0], Vector3.ZERO)
		for p in one.spine:
			box = box.expand(p)
		one.node.custom_aabb = box.grow(5.0)
		var far := one.middle.distance_squared_to(eye) > GLIMMER * GLIMMER
		if far != one.glimmer:
			one.glimmer = far
			one.node.multimesh.mesh = _flake if far else _mesh
			one.paint.set_shader_parameter("far_off", float(far))
		one.node.multimesh.visible_instance_count = ceili(FISH * clampf(float(Settings.now.plants), 0.35, 1.0) * (0.45 if far else 1.0))
		one.paint.set_shader_parameter("spine", one.spine)
		if not far:
			one.paint.set_shader_parameter("shy", _close_to(one, eye))


static func _nobody() -> PackedVector4Array:
	var out := PackedVector4Array()
	out.resize(SHY)
	return out


## You, the nearest friend, the nearest big animal and the bigger fish on their way through get
## some room.
func _close_to(one: Body, eye: Vector3) -> PackedVector4Array:
	var out := _nobody()
	var middle := one.middle
	if eye.y < 0.5:
		out[0] = Vector4(eye.x, eye.y, eye.z, 2.9)
	var near := 256.0
	for p: Player in life.world.players.values():
		if not p.local and p.swimming and p.global_position.distance_squared_to(middle) < near:
			near = p.global_position.distance_squared_to(middle)
			out[1] = Vector4(p.global_position.x, p.global_position.y + 0.9, p.global_position.z, 2.7)
	near = 900.0
	for b in life.beasts:
		var gap := b.node.position.distance_squared_to(middle)
		if b.node.visible and gap < near:
			near = gap
			out[2] = Vector4(b.node.position.x, b.node.position.y, b.node.position.z, 1.6 + minf(b.span(), 9.0) * 0.55)
	# Which fish are about changes slowly, where they are every frame.
	if Clock.now > one.look_again or Clock.now < one.look_again - 2.0:
		one.look_again = Clock.now + 0.35
		one.guests.clear()
		var by := (one.long * 0.5 + 3.0) ** 2
		for v: FishView in life.world.shoal.views.values():
			if v.visible and v.position.distance_squared_to(middle) < by:
				one.guests.append(v)
		one.guests.sort_custom(func(a: FishView, b: FishView) -> bool: return a.scale.z > b.scale.z)
	var n := 3
	for v in one.guests:
		if n >= SHY:
			break
		if is_instance_valid(v):
			out[n] = Vector4(v.position.x, v.position.y, v.position.z, 0.42 + 0.75 * v.scale.z)
			n += 1
	return out
