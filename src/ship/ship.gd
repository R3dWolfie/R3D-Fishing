class_name Ship
extends Node3D
## A soft hull: it sweeps through solids and never pushes other bodies.

enum Berth { FREE, BUILDING, RISING, HELD, LOWERING, HUNG }

const FLOAT_SET := 0.07
const BASE_SPEED := 5.2
const PEDAL_BOOST := 0.55
const RUSH := 1.32                 # with the run key held
const TAILWIND := 1.5              # most that wind from behind adds to a sail
const DIVE_SPEED := 2.4
const HULL_RADIUS := 1.14
const HULL_CENTER := Vector3(0, 0.38, 0)
const REACH := 4.3
const BUILD_SECONDS := 30.0
const GRIP_LAYER := 32
const WALNUT := "walnut"
const HAZELNUT := "hazelnut"
const ACORN := "acorn"
const WILLOW := "willow"
const COCONUT := "coconut"
const BALLOON := "balloon"          # up in the air, see src/sky/balloon.gd
const TRACTOR := "tractor"          # on the land, see src/field/tractor.gd
const SEATS := [
	Vector3(-0.30, -0.27, -0.01), Vector3(0.30, -0.27, -0.01),
	Vector3(-1.04, 0.02, 0.61), Vector3(1.04, 0.02, 0.61),
]
const BENCHES := [
	Vector3(0, 0.08, 0.98), Vector3(-0.40, 0.08, 0.06),
	Vector3(0.40, 0.08, 0.06), Vector3(0, 0.08, -1.02),
]
## The Walnut, the Hazelnut and the Coconut dive, the Acorn sails. The first seat steers.
## For ships that dive: `dry` seats are behind glass, `sockets` hold fittings (SubFittings),
## `safe` is how deep the bare, thick and lined shell may go, `hull` is its radius, height
## and middle, `berth` names the docks that take it. `grip`, `helm`, `rise` and `kick` are how it drives.
const KINDS := {
	WALNUT: {"name": "Walnut", "about": "A submarine for four. Dives to 60 m", "speed": BASE_SPEED, "turn": 1.1, "dives": true, "seats": SEATS,
		"dry": 2, "sockets": 8, "safe": DeepData.SAFE, "hull": Vector3(HULL_RADIUS, 2.11, 0.38), "berth": ["boathouse", "walnut_pool"],
		"seconds": BUILD_SECONDS, "cost": {"plank": 26, "copper": 12, "glass": 10, "rope": 5, "gear": 3}, "upgrades": ["shell", "hearth", "bright", "roomy"]},
	HAZELNUT: {"name": "Hazelnut", "about": "A quick little submarine for one, and a friend can hold on. Dives to 40 m", "speed": 6.3, "turn": 2.2, "dives": true, "seats": HazelnutModel.SEATS,
		"dry": 1, "sockets": 4, "safe": [40.0, 75.0, 120.0], "hull": Vector3(0.88, 1.9, 0.33), "berth": ["hazel_branch", "boathouse", "walnut_pool"],
		"grip": 3.3, "helm": 6.5, "rise": 3.5, "kick": 3.6, "leaps": true,
		"seconds": 10.0, "cost": {"plank": 10, "glass": 5, "copper": 3, "rope": 3}, "upgrades": ["shell", "hearth", "bright", "roomy"]},
	ACORN: {"name": "Acorn", "about": "A sailing boat for four. Fish from any seat", "speed": 7.4, "turn": 1.3, "dives": false, "seats": BENCHES, "berth": ["boat_dock"],
		"seconds": 16.0, "cost": {"plank": 18, "rope": 5, "fibre": 12}, "upgrades": ["fast", "bright", "roomy"]},
	WILLOW: {"name": "Willow", "about": "A houseboat for six. Build rooms on its deck", "speed": 3.5, "turn": 0.55, "dives": false, "seats": WillowModel.SEATS, "berth": ["houseboat_dock"],
		"seconds": 24.0, "cost": {"plank": 46, "rope": 10, "fibre": 16, "copper": 4}, "upgrades": ["bright", "roomy"]},
	COCONUT: {"name": "Coconut", "about": "A big slow submarine to live in, for six. Dives to 80 m", "speed": 2.6, "turn": 0.5, "dives": true, "seats": CocoModel.SEATS,
		"dry": 0, "sockets": 8, "safe": [80.0, 130.0, 200.0], "hull": Vector3(3.0, 5.0, 0.0), "berth": [CocoDock.KIND], "leaves_out": ["arm", "drill", "bowl", "jar"],
		"grip": 1.25, "helm": 1.9, "rise": 1.7,
		"seconds": 32.0, "cost": {"plank": 60, "copper": 24, "glass": 20, "fibre": 20, "rope": 10, "gear": 6}, "upgrades": ["shell", "hearth", "bright", "roomy"]},
	BALLOON: {"name": "Dandelion", "about": "A hot air balloon for four. Every height has its own wind", "speed": 6.6, "turn": 1.0, "dives": false, "seats": BalloonModel.SEATS, "berth": [BalloonStage.KIND],
		"seconds": 20.0, "cost": {"fibre": 36, "plank": 12, "rope": 12, "copper": 4}, "upgrades": ["bright", "roomy"]},
	TRACTOR: {"name": "Tractor", "about": "Ploughs, sows, waters and picks. Two can ride on its trailer", "speed": 3.9, "turn": 1.25, "dives": false, "seats": TractorModel.SEATS, "berth": [FieldData.SHED],
		"seconds": 1.0, "cost": {}, "upgrades": []},
}

## Big heads, small bubble: whoever sits inside is drawn this much smaller, on a cushion.
const SNUG := 0.72
const CUSHION := 0.31

var yard: Shipyard
var kind := WALNUT
var spec: Dictionary = KINDS[WALNUT]
var id := 0
var title := "Walnut"
var paint := -1
var looks := {}                    # ShipLooks choices, part -> number
var items := {}
var missing_cargo := {}
var cargo_reserved := 0
var fitted: Array[String] = []       # what sits in its sockets, see SubFittings
var shell: bool:
	get: return fitted.has("shell")
	set(on): put_fit("shell", on)
var hearth: bool:                  # warm stones in the shell, see DeepData
	get: return fitted.has("hearth")
	set(on): put_fit("hearth", on)
var bright: bool:
	get: return fitted.has("bright")
	set(on): put_fit("bright", on)
var roomy: bool:
	get: return fitted.has("roomy")
	set(on): put_fit("roomy", on)
var fast: bool:
	get: return fitted.has("fast")
	set(on): put_fit("fast", on)
var arm: bool:                     # the tools under the bow, see SubTools
	get: return fitted.has("arm")
	set(on): put_fit("arm", on)
var drill: bool:
	get: return fitted.has("drill")
	set(on): put_fit("drill", on)
var bowl: bool:
	get: return fitted.has("bowl")
	set(on): put_fit("bowl", on)
var rig: SubToolRig
var outfit: SubFittingRig          # draws the rest of the fittings
var scuffed := false
var lamp := false
var jar := 1.0
var home := 0
var dock := 0
var berth := Berth.FREE
var hangs := false                 # from a branch, so it swings
var build_left := 0.0
var crew := PackedInt32Array([0, 0, 0, 0])
var pedalling := {}
var lease := 0
var last_motion := 0.0
var last_pilot := 0.0:              # host: when the one at the helm was heard last, by the game's time
	set(when):
		last_pilot = when
		_heard = Time.get_ticks_msec()
var _heard := 0
var leeway := 0.0                  # host: seconds of travel the one at the helm still has to their credit
var blocked_since := -1.0
var clear_until := 0.0
var accepted := 0
var sent := 0
var motion := Vector3.ZERO
var spin := 0.0
var target := Vector3.ZERO
var target_yaw := 0.0
## Somebody else steers. Their word comes 20 times a second; in between the ship glides on, or
## everybody aboard would see the sea in jerks.
var heard := Vector3.INF           # host: where the one at the helm last said it is
var heard_yaw := 0.0
var _glide := Vector3.ZERO         # how fast it goes, evened out
var _glide_spin := 0.0
var _slip := Vector3.ZERO          # what we're still off by
var _slip_yaw := 0.0
var _since_heard := 0.0
var diving := false
var slung := {}                    # a Hazelnut in the ropes under a Coconut, see CocoCradle
var tows: Ship                     # and the other way round: who hangs under us
var tight := false                 # no room for both here, so only our own hull counts
var cabin: Cabin                    # rooms on the Willow's deck, furniture in the Coconut
# Coming when called, see SubCompany.
var last_rider := 0
var coming_to := 0
var coming_left := 0.0
var coming_stuck := 0.0
var _model: Dictionary
var _body: Node3D
var afloat := SeaFloat.new()         # how it lies on the waves, for the eye
var _rolled := NAN
var _spot: SpotLight3D
var _glass: GeometryInstance3D
var _grip: Area3D
var _bubbles: GPUParticles3D
var _drops: GPUParticles3D
var _wake: GPUParticles3D
var _paddle := 0.0
var _fold := 0.0
var _built := false
var _sound_left := 0.0
var _creak_left := 0.0
# The Hazelnut's hops and bursts, see SubDrive.
var aloft := false
var flew := false                  # seen over the waves, a splash is due
var kick_left := 0.0
var kick_ready := true
var rise_was := 0.0
var from_below := 0.0
var leap_rest := 0.0
var _push_seen := 0.0

static var _shapes := {}           # kind -> the round hull of a ship that dives
static var _long_shape: CapsuleShape3D


## Host: seconds since the one at the helm was heard. A computer that can't keep up has less game time than
## everybody else, so the clock on the wall counts too, or it would hold its friends' boats back.
func waited() -> float:
	return maxf(maxf(yard._time - last_pilot, (Time.get_ticks_msec() - _heard) * 0.001), 0.0)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	process_priority = -5              # the hull leans first, then whoever sits in it
	_body = Node3D.new()
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it leans each frame, not each tick
	add_child(_body)
	crew.resize(spec.seats.size())
	if kind == WILLOW:
		_model = WillowModel.dress(_body)
		cabin = Cabin.new(self, _body)
	elif kind == HAZELNUT:
		_model = HazelnutModel.dress(_body)
	elif kind == COCONUT:
		_model = CocoModel.dress(_body)
		cabin = Cabin.new(self, _body)
		CocoHull.afloat.append(self)
	else:
		_model = AcornModel.dress(_body) if kind == ACORN else WalnutModel.dress(_body)
	_glass = _model.glass
	_grip = Area3D.new()
	_grip.collision_layer = GRIP_LAYER
	_grip.collision_mask = 0
	_grip.monitorable = false
	_grip.monitoring = false
	_grip.set_meta("walnut", id)
	var sensor := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.45 if kind == ACORN else (2.9 if kind == WILLOW else 1.05)
	sensor.shape = ball
	sensor.position.y = 0.36
	if kind == COCONUT:
		sensor.shape = CocoHull.shape()
		sensor.position.y = 0.0
	_grip.add_child(sensor)
	add_child(_grip)
	_spot = SpotLight3D.new()
	_spot.position = lamp_at() + Vector3.FORWARD * 0.12
	_spot.rotation.x = -0.15
	_spot.light_color = Color("ffedc7")
	_spot.spot_angle = 36.0
	_spot.spot_attenuation = 0.8
	_spot.light_volumetric_fog_energy = 0.75
	_spot.distance_fade_enabled = true
	_spot.distance_fade_begin = 50.0
	_spot.distance_fade_length = 15.0
	_body.add_child(_spot)
	if dives():
		_bubbles = _spray(_stack() + Vector3.UP * 0.02, true)
		_drops = _spray(Vector3(0, -0.28, 0), false)
	_wake = _foam()
	if dives():
		rig = SubToolRig.new(self)
		_body.add_child(rig)
		outfit = SubFittingRig.new(self, _model)
		_body.add_child(outfit)
	look_finished()


func _exit_tree() -> void:
	CocoHull.afloat.erase(self)


## A room inside that you walk about in, not a seat behind glass.
func has_room() -> bool:
	return kind == COCONUT


## A little submarine: whoever sits in it is drawn small, and fixed to the hull.
func snug() -> bool:
	return dives() and not has_room()


## Lies on the water at its dock, rather than being lifted.
func floats() -> bool:
	return not dives() or has_room()


## In or out of a socket. The host decides who may, see SubFittings.
func put_fit(id: String, on: bool) -> void:
	if on and not fitted.has(id):
		fitted.append(id)
	elif not on:
		fitted.erase(id)


func _lamp_power() -> float:
	return (13.0 if bright else 8.0) * (1.0 + 0.12 * jar + (0.25 if sparks() > 0.0 else 0.0))


func has_fit(id: String) -> bool:
	return fitted.has(id)


## Sparks in the jar aboard. The little lantern jar every ship has doesn't count.
func sparks() -> float:
	if has_room():                     # it has a store of its own
		return jar * CocoSparks.FULL
	return jar * SubFittings.JAR if fitted.has("jar") else 0.0


func _stack() -> Vector3:
	if has_room():
		return CocoModel.STACK
	return HazelnutModel.STACK if kind == HAZELNUT else WalnutModel.STACK


func dives() -> bool:
	return spec.dives


func lamp_at() -> Vector3:
	if kind == WILLOW:
		return WillowModel.LAMP
	if kind == HAZELNUT:
		return HazelnutModel.LAMP
	if kind == COCONUT:
		return CocoModel.LAMP
	return AcornModel.LAMP if kind == ACORN else WalnutModel.LAMP


func float_set() -> float:
	return FLOAT_SET if dives() else 0.0


## Dry and warm behind glass, even under water.
func in_cabin(seat: int) -> bool:
	return seat >= 0 and seat < int(spec.get("dry", 0))


## Whoever rides a submarine is drawn small, inside and out, or they don't fit beside the glass.
func size_of(seat: int) -> float:
	return SNUG if snug() and seat >= 0 else 1.0


func sits(seat: int) -> bool:
	return kind == ACORN or kind == WILLOW or has_room() or in_cabin(seat)


## Who can fish: the two on the Walnut's rails, anyone in a boat that isn't racing along.
func can_fish(seat: int) -> bool:
	if has_room():                     # from the sand on top, or through the pool
		var who: Player = yard.world.players.get(crew[seat]) if seat >= 0 and crew[seat] > 0 else null
		return who != null and (CocoPool.near(self, who) or who.deck.up and CocoWalk.on_top(who.deck.at) and at_surface())
	if kind == ACORN or kind == WILLOW:
		return seat >= 0 and (seat > 0 or motion.length_squared() < 1.2)
	return seat >= int(spec.dry) and at_surface()


## Two soft streaks of foam that stay on the water behind us.
func _foam() -> GPUParticles3D:
	var foam := GPUParticles3D.new()
	foam.amount = 44
	foam.lifetime = 2.1
	foam.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 4, 24))
	foam.emitting = false
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3.BACK
	flow.spread = 55.0
	flow.flatness = 1.0
	flow.gravity = Vector3.ZERO
	flow.initial_velocity_min = 0.25
	flow.initial_velocity_max = 0.75
	flow.damping_min = 0.3
	flow.damping_max = 0.5
	flow.scale_min = 0.5
	flow.scale_max = 1.25
	flow.angle_max = 360.0
	var size := Curve.new()
	size.add_point(Vector2(0.0, 0.35))
	size.add_point(Vector2(0.3, 1.0))
	size.add_point(Vector2(1.0, 0.0))
	var sizes := CurveTexture.new()
	sizes.curve = size
	flow.scale_curve = sizes
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flow.emission_box_extents = Vector3(0.62, 0.01, 0.16)
	foam.process_material = flow
	# Flat scraps of foam. The water lifts them, wherever it is just then (shaders/ship_foam.gdshader).
	var patch := PlaneMesh.new()
	patch.size = Vector2(1.1, 1.1)
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/ship_foam.gdshader")
	skin.render_priority = 2             # after the sea, or it lies under it
	patch.material = skin
	foam.draw_pass_1 = patch
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.position = Vector3(0, float_set() + 0.02, 1.55 if kind == ACORN else (4.5 if kind in [WILLOW, COCONUT] else 0.9))
	if has_room():
		flow.emission_box_extents = Vector3(1.7, 0.01, 0.4)
		patch.size = Vector2(1.7, 1.7)
	add_child(foam)
	return foam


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
	return DeepData.safe_depth(self)


func top_speed(rush := false) -> float:
	return (float(spec.speed) + (1.6 if fast else 0.0) + PEDAL_BOOST * pedalling.size()) * (RUSH if rush else 1.0) * LittleTow.help(self) + SubDrive.push(self, rush)


## The fastest anyone could honestly be going.
func speed_limit() -> float:
	return top_speed(true) + (SubDrive.slack(self) if dives() else TAILWIND)


## What the wind adds to the sail: something from behind, nothing from ahead.
func push() -> float:
	if dives() or kind == WILLOW or Net.dedicated or yard.world.scenery.wind == null:
		return 0.0
	var air := yard.world.wind_at(global_position + Vector3.UP * 2.5)
	var ahead := basis * Vector3.FORWARD
	return clampf(air.dot(Vector2(ahead.x, ahead.z)) * 1.3, 0.0, TAILWIND)


func rider(peer: int) -> int:
	return crew.find(peer) if peer > 0 else -1


func occupied() -> bool:
	return crew.count(0) < crew.size()


func seat_pose(seat: int, render := false) -> Transform3D:
	var pose := get_global_transform_interpolated() if render else global_transform
	if render and dives():
		pose.origin = drawn() * (spec.seats[seat] as Vector3)
		return pose
	pose.origin += pose.basis * spec.seats[seat]
	return pose


const COASTS := 0.13               # seconds without a word before a ship stops where it is
const BIG_SLIP := 2.5              # further off than this it's put there at once

func hear_helm(at: Vector3, heading: float) -> void:
	var fresh := not heard.is_finite()
	heard = at
	heard_yaw = heading
	_since_heard = 0.0
	_glide = motion if fresh else _glide.lerp(motion, 0.3)
	_glide_spin = spin if fresh else lerpf(_glide_spin, spin, 0.3)
	_slip = at - global_position
	_slip_yaw = angle_difference(rotation.y, heading)
	if _slip.length() > BIG_SLIP or absf(_slip_yaw) > 0.7:
		global_position = at
		rotation.y = heading
		_slip = Vector3.ZERO
		_slip_yaw = 0.0
		reset_physics_interpolation()


## The host's own picture of a ship a friend steers.
func glide_on(delta: float) -> void:
	if not heard.is_finite():
		return
	_since_heard += delta
	var share := 1.0 - exp(-7.0 * delta)
	var step := _slip * share
	var turn := _slip_yaw * share
	_slip -= step
	_slip_yaw -= turn
	if _since_heard < COASTS:
		step += _glide * delta
		turn -= _glide_spin * delta
	global_position += step
	rotation.y = wrapf(rotation.y + turn, -PI, PI)


func forget_helm() -> void:
	heard = Vector3.INF
	_glide = Vector3.ZERO
	_slip = Vector3.ZERO
	_slip_yaw = 0.0


## Everybody else: the place we were told moves on until the next word.
func told(at: Vector3, heading: float) -> void:
	target = at
	target_yaw = heading
	_since_heard = 0.0


func follow(delta: float) -> void:
	_since_heard += delta
	if berth == Berth.FREE and _since_heard < COASTS:
		_glide = _glide.lerp(motion, 0.25)
		target += _glide * delta
		target_yaw = wrapf(target_yaw - spin * delta, -PI, PI)
	var share := 1.0 - exp(-13.0 * delta)
	global_position = global_position.lerp(target, share)
	rotation.y = lerp_angle(rotation.y, target_yaw, share)


## The hull as it's drawn this frame, with its lean, its nose up or down and the waves.
func drawn() -> Transform3D:
	return get_global_transform_interpolated() * _body.transform


## Where whoever rides a submarine is drawn: fixed to the hull, however it leans.
func rider_pose(seat: int, snug := {}) -> Transform3D:
	var at: Vector3 = spec.seats[seat]
	if in_cabin(seat):
		at += Vector3(snug.get("aside", 0.0), CUSHION - float(snug.get("low", 0.0)), 0)
	return drawn() * Transform3D(Basis.from_scale(Vector3.ONE * float(snug.get("size", size_of(seat)))), at)


## The eyes of whoever rides it, `high` over their seat. They stay inside the shell with us.
func eye_at(seat: int, high: float) -> Vector3:
	return drawn() * ((spec.seats[seat] as Vector3) + Vector3.UP * high)


## Where somebody standing in the boat is. What we draw leans with the boat.
func deck_pose(at: Vector3, render := false) -> Transform3D:
	var pose := get_global_transform_interpolated() if render else global_transform
	pose.origin = pose * (_body.transform * at if render else at)
	return pose


func has_deck() -> bool:
	return (kind == ACORN or kind == WILLOW or has_room()) and berth != Berth.BUILDING


## Which way whoever sits there looks, from the bow.
func seat_turn(seat: int) -> float:
	return CocoModel.TURNS[seat] if has_room() and seat >= 0 and seat < CocoModel.TURNS.size() else 0.0


## Somebody up on the sand, where the sea would come over them?
func anybody_on_top() -> bool:
	for peer: int in crew:
		var who: Player = yard.world.players.get(peer) if peer > 0 else null
		if who != null and who.deck.up and CocoWalk.on_top(who.deck.at):
			return true
	return false


# Where the boards are, for walking about. The Acorn's are its model's own.

func deck_height(at: Vector3) -> float:
	if has_room():
		return CocoWalk.height(at)
	return WillowModel.deck_height(at) if kind == WILLOW else AcornModel.deck_height(at)


func deck_half(z: float, high: float) -> float:
	if has_room():
		return CocoWalk.half(z, high)
	return WillowModel.deck_half(z) if kind == WILLOW else AcornModel.deck_half(z, high)


func edge_height(z: float) -> float:
	if has_room():
		return CocoHull.DECK + CocoWalk.RAIL
	return WillowModel.edge_height(z) if kind == WILLOW else AcornModel.edge_height(z)


func deck_ends() -> Vector2:
	if has_room():
		return Vector2(-1.0, 1.0) * CocoHull.floor_size(CocoWalk.ROOM).y
	return WillowModel.DECK if kind == WILLOW else AcornModel.DECK


func deck_long() -> float:
	return WillowModel.LONG if kind == WILLOW else AcornModel.LONG


func deck_span() -> Vector3:
	if has_room():
		return CocoWalk.SPAN
	return WillowModel.SPAN if kind == WILLOW else DeckWalk.SPAN


## Walls on the deck stop a step; nothing else on the Acorn does.
func deck_move(from: Vector3, to: Vector3) -> Vector3:
	if has_room():
		return cabin.walk(from, CocoWalk.hold(to)) if not CocoWalk.on_top(to) else CocoWalk.hold(to)
	return cabin.walk(from, to) if cabin != null else to


## How far below the usual eye the view sits.
func eye_drop(up: bool, asleep: bool) -> float:
	if (kind == WILLOW or has_room()) and asleep:
		return Player.EYE - 0.55
	if has_room():
		return 0.0 if up else 0.26
	if kind == WILLOW and not up and rider(Net.my_id()) == 0:
		return -0.3 - cabin.helm_lift()   # the captain sits up tall to see over the roofs
	if kind == HAZELNUT:
		return 0.13 if rider(Net.my_id()) == 0 else -0.24      # a friend behind looks over the hood
	return 0.17 if kind == ACORN and not up else 0.0


## A burst of speed opens the view a little, in degrees.
func view_push(delta: float) -> float:
	var over := clampf((motion.length() - top_speed(false)) / 4.0, 0.0, 1.0) if berth == Berth.FREE else 0.0
	_push_seen = lerpf(_push_seen, over, 1.0 - exp(-5.0 * delta))
	return 9.0 * _push_seen if spec.has("kick") else 0.0


## How much the view tips with the hull, nose and sides: a little, and less with less sway.
func view_lean() -> Basis:
	if not dives():
		return Basis.IDENTITY
	var turn := Basis(Vector3.UP, rotation.y)
	return turn * Basis.from_euler(Vector3(_body.rotation.x * 0.22, 0.0, _body.rotation.z * 0.42) * float(Settings.now.sway)) * turn.inverse()


func at_surface() -> bool:
	if not dives() or has_room() and berth == Berth.HELD:
		return berth != Berth.BUILDING
	return berth == Berth.FREE and global_position.y > Ocean.height(global_position.x, global_position.z) - 0.44


func waterline(at: Vector3) -> float:
	var line := yard.world.caves.air_line(at)
	return Ocean.height(at.x, at.z) if is_nan(line) else line


func limits(at: Vector3, air := false) -> Vector3:
	if Great.sweeps != null or Great.guest != null:
		at += Great.aside(at) * get_physics_process_delta_time()
	var flat := SeaMap.hold(Vector2(at.x, at.z), 0.8)
	var result := Vector3(flat.x, at.y, flat.y)
	if not dives():
		result.y = waterline(result)
		return result
	var low := Ocean.height(flat.x, flat.y) - depth_limit()
	result.y = clampf(at.y, low, maxf(low, waterline(result) - FLOAT_SET + (SubDrive.LEAP if air and spec.get("leaps", false) else 0.07)))
	return result


func pilot(delta: float, steer: Vector2, rise: float, rush := false) -> bool:
	var turn_speed := steer.x * float(spec.turn)
	spin = lerpf(spin, turn_speed, 1.0 - exp(-float(spec.get("helm", 3.8)) * delta))
	var heading := wrapf(rotation.y - spin * delta, -PI, PI)
	var stuck := false
	if snug() or absf(spin) < 0.0001 or fits(global_position, heading) or not fits(global_position):
		rotation.y = heading
	else:
		spin = 0.0
		stuck = true
	var pace := top_speed(rush)
	if steer.y < 0.0:
		pace += push()
	pace += SubDrive.kick(self, delta, rush and steer.y < 0.0)
	var wanted := basis * Vector3.FORWARD * (-steer.y * pace * (1.0 if steer.y < 0.0 else 0.48))
	if not dives():
		return _sail_on(delta, wanted) or stuck
	if spec.get("leaps", false) and SubDrive.leap(self, delta, rise, wanted):
		_rolled = NAN
		return false
	_go_with_the_sea()
	var at := global_position
	var low := Ocean.height(at.x, at.z) - depth_limit()
	var dive_speed: float = spec.get("rise", DIVE_SPEED)
	var floor_push := clampf((low + 2.4 - at.y) * 1.1, 0.0, dive_speed + 0.9)
	var pressing := rise < -0.1 and floor_push > 0.65
	if has_room():
		rise = CocoDrive.gently(self, delta, rise)
	var surface := waterline(at) - FLOAT_SET
	diving = rise < -0.1 or (diving and at.y < surface - 0.24)
	if not diving and rise >= 0.0:
		wanted.y = clampf((surface - at.y) * 5.0, -1.9, 2.8)
	else:
		wanted.y = rise * dive_speed + floor_push
	motion = motion.lerp(wanted, 1.0 - exp(-float(spec.get("grip", 2.15)) * delta))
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
	if has_room():
		CocoDrive.rest(self, step, arrived - at)
	if pressing:
		creak()
		DepthWords.push_on(self)
	return hit


## The Acorn stays on the water. It slides along what it touches.
func _sail_on(delta: float, wanted: Vector3) -> bool:
	motion = motion.lerp(wanted, 1.0 - exp(-1.7 * delta))
	motion.y = 0.0
	var at := global_position
	var to := limits(at + motion * delta)
	var level := Vector3(at.x, to.y, at.z)
	var step := to - level
	var arrived := sweep(level, step)
	var left := to - arrived
	var hit := left.length_squared() > 0.00005
	if hit:
		for part: Vector3 in ([Vector3(left.x, 0, 0), Vector3(0, 0, left.z)] if absf(left.x) < absf(left.z) else [Vector3(0, 0, left.z), Vector3(left.x, 0, 0)]):
			arrived = sweep(arrived, part)
		var travelled := (arrived - level) / maxf(delta, 0.001)
		for axis: int in [0, 2]:
			if absf(travelled[axis]) < absf(motion[axis]) * 0.9:
				motion[axis] = travelled[axis] * 0.63
	global_position = arrived
	return hit


func float_idle(delta: float) -> void:
	motion = motion.move_toward(Vector3.ZERO, delta * (5.5 if dives() else 3.0))
	if not dives():
		_sail_on(delta, motion)
		return
	_go_with_the_sea()
	var at := global_position
	var surface := waterline(at) - FLOAT_SET
	var up := (surface - at.y) * 4.5 if at.y > surface - 0.54 else 0.0
	up = maxf(up, clampf(Ocean.height(at.x, at.z) - depth_limit() - at.y, 0.0, 1.0))
	global_position = sweep(at, limits(at + (motion + Vector3.UP * up) * delta) - at)


## Out where it rolls the long waves lift a nut and set it down, less and less further down.
func _go_with_the_sea() -> void:
	var high := Ocean.roll(global_position.x, global_position.z)
	if not is_nan(_rolled) and high != _rolled and absf(high - _rolled) < 1.0:
		global_position.y += (high - _rolled) * exp(-maxf(waterline(global_position) - global_position.y, 0.0) * 0.18)
	_rolled = high


## Somebody else steers: what comes over the line is a moment old, but the sea is the same here.
func ride_along() -> void:
	if berth != Berth.FREE:
		_rolled = NAN
		return
	var was := global_position.y
	_go_with_the_sea()
	target.y += global_position.y - was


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


func fits(at: Vector3, heading := INF) -> bool:
	return not yard.world.is_rock(at) and get_world_3d().direct_space_state.intersect_shape(hull_at(at, heading), 1).is_empty()


func hull_at(at: Vector3, heading := INF) -> PhysicsShapeQueryParameters3D:
	if kind == WILLOW:
		return Cabin.hull_query(self, at, heading)
	if has_room():
		return CocoHull.query(self, at, heading)
	if not dives():
		if _long_shape == null:
			_long_shape = CapsuleShape3D.new()
			_long_shape.radius = 0.93
			_long_shape.height = 3.50
		var long := PhysicsShapeQueryParameters3D.new()
		long.shape = _long_shape
		# Measured from still water, or every trough would leave it stuck on the beach.
		var still := yard.world.caves.air_line(at)
		long.transform = Transform3D(Basis(Vector3.UP, rotation.y if is_inf(heading) else heading) * Basis(Vector3.RIGHT, PI / 2), Vector3(at.x, 0.42 + (0.0 if is_nan(still) else still), at.z))
		long.collision_mask = World.SOLID
		return long
	var round_hull: Vector3 = spec.hull
	if not _shapes.has(kind):
		var made := CylinderShape3D.new()
		made.radius = round_hull.x
		made.height = round_hull.y
		_shapes[kind] = made
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shapes[kind]
	query.transform.origin = at + Vector3.UP * round_hull.z
	query.collision_mask = World.SOLID
	return query


func creak() -> void:
	if _creak_left <= 0.0:
		_creak_left = 1.8
		Sfx.play_at("walnut_wood", global_position, -16.0, randf_range(0.87, 1.03), 18.0)


func look_finished() -> void:
	RaceLooks.write_name(_model.label, title)
	_model.scuffs.visible = scuffed and berth != Berth.BUILDING
	var dye := Color(1, 1, 1, 0)
	if paint >= 0:
		dye = Items.LIST[Items.FLOWERS[paint]].flower
		dye.a = 0.67
	for part: MeshInstance3D in _model.paint if _model.has("paint") else [_model.shell] + _model.fins:
		part.set_instance_shader_parameter("paint", dye)
	ShipLooks.wear(_model, kind, looks, dye)
	_spot.spot_range = 38.0 if bright else 23.0
	_spot.light_energy = _lamp_power()
	_spot.visible = lamp and berth != Berth.BUILDING
	_model.wick.visible = _spot.visible
	if rig != null:
		rig.refresh()
		outfit.refresh()


func _process(delta: float) -> void:
	_creak_left -= delta
	var camera := get_viewport().get_camera_3d()
	var distance := camera.global_position.distance_squared_to(global_position) if camera != null else INF
	var near := distance < 80.0 * 80.0
	var water := waterline(global_position)
	var going := minf(1.0, motion.length() / 3.4 + absf(spin) * 0.25)
	_wake.emitting = near and berth == Berth.FREE and not SeaRipples.covers(global_position) and absf(water - global_position.y) < 0.35 and motion.length() > 1.6
	_wake.amount_ratio = clampf(motion.length() / 8.0, 0.15, 1.0)
	if kind == WILLOW:
		WillowModel.looks(self, _model, _body, delta, near, going)
		_finish_looks(delta, distance, going)
		return
	if not dives():
		_sail_looks(delta, near, going)
		_finish_looks(delta, distance, going)
		return
	if has_room():
		SubDrive.landing(self, water)
		CocoLooks.animate(self, _model, _body, delta, near, going, water)
		_dive_looks(near, water)
		_finish_looks(delta, distance, going)
		return
	var bob := berth == Berth.FREE and water - global_position.y < 0.9
	var fold := berth != Berth.FREE
	var hung := berth == Berth.HUNG
	if near and not fold:
		fold = yard.near_pool(global_position)
	_fold = move_toward(_fold, float(fold), delta * 2.6)
	SubDrive.landing(self, water)
	if kind == HAZELNUT:
		HazelnutModel.looks(self, _model, _body, delta, near, going, _fold)
		if hung:
			CocoCradle.lean(self, _body)
		_dive_looks(near, water)
		_finish_looks(delta, distance, going)
		return
	_paddle += delta * (2.7 + 5.0 * going)
	if near:
		var tilt := _on_waves(delta, bob, 0.75, 0.62, 5.2, 0.34)
		_body.rotation.x = sin(Ocean.clock * 1.65 + id) * 0.048 * float(bob) + tilt.x
		_body.rotation.z = sin(Ocean.clock * 1.49 + id) * 0.058 * float(bob) + spin * 0.08 + tilt.y
		for i in 4:
			var fin: MeshInstance3D = _model.fins[i]
			var side := -1.0 if i % 2 == 0 else 1.0
			var phase := _paddle + (PI if i >= 2 else 0.0) + side * 0.36
			var flap := sin(phase) * (0.12 + 0.53 * going)
			fin.rotation.y = side * lerpf(0.30 + flap, -1.40 if i < 2 else 1.32, _fold)
			fin.rotation.z = side * lerpf(cos(phase) * (0.09 + going * 0.24), 0.36, _fold)
	_dive_looks(near, water)
	_finish_looks(delta, distance, going)


## How a floating nut leans with the sea: nothing in the harbour or below, more out where it rolls.
func _on_waves(delta: float, floats: bool, long: float, wide: float, stiff: float, calm: float) -> Vector2:
	if not floats:
		afloat.lean = afloat.lean.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
		return afloat.lean
	afloat.step(global_position, basis, long, wide, stiff, calm, delta)
	return afloat.lean * 0.8 * SeaFloat.much()


func _dive_looks(near: bool, water: float) -> void:
	_bubbles.emitting = near and berth == Berth.FREE and global_position.y + _stack().y < water - 0.15
	_drops.emitting = near and berth == Berth.RISING


## The boat leans with the waves, and the leaf turns into the wind.
func _sail_looks(delta: float, near: bool, going: float) -> void:
	if not near or berth == Berth.BUILDING:
		return
	var at := global_position
	var ease_in := 1.0 - exp(-5.0 * delta)
	var slap := afloat.step(at, basis, 1.3, 0.8, 4.6, 0.36, delta)
	var much := SeaFloat.much()
	_body.rotation.x = afloat.lean.x * 0.95 * much + lerpf(0.0, 0.045, going)
	_body.rotation.z = (afloat.lean.y * 0.85 + sin(Ocean.clock * 1.5 + id) * 0.018) * much + spin * 0.10
	_body.position.y = afloat.rise(at) * minf(much, 1.0)
	if slap > 0.25:
		_slap(at, slap)
	var air := yard.world.wind_at(at + Vector3.UP * 2.5)
	var sail: MeshInstance3D = _model.sail
	var want := clampf(angle_difference(rotation.y, atan2(-air.x, -air.y)), -0.30, 0.30) if air.length_squared() > 0.001 else 0.0
	sail.rotation.y = lerp_angle(sail.rotation.y, want, 1.0 - exp(-1.2 * delta))
	sail.rotation.x = lerpf(sail.rotation.x, 0.09 * going, ease_in)


## The bow comes down after a crest.
func _slap(at: Vector3, hard: float) -> void:
	var bow := at + basis * Vector3.FORWARD * 1.1
	bow.y = Ocean.height(bow.x, bow.z)
	SeaRipples.touch(bow, 0.55, -20.0 * hard, 16.0 * hard)
	WaterLooks.splash(yard, bow + Vector3.UP * 0.05, 1.0 + 1.2 * hard)
	Sfx.play_at("splash", bow, -21.0 + 8.0 * hard, randf_range(0.8, 0.95), 18.0)


func _finish_looks(delta: float, distance: float, going: float) -> void:
	var near := distance < 80.0 * 80.0
	if near and _spot.visible:
		_spot.light_energy = _lamp_power()
	_sound_left -= delta
	var bubbling := _bubbles != null and _bubbles.emitting
	var dripping := _drops != null and _drops.emitting
	if distance < 20.0 * 20.0 and _sound_left <= 0.0 and (going > 0.20 or bubbling or dripping):
		_sound_left = (0.95 if going > 0.20 else 2.1) + randf_range(0.0, 0.25)
		var hush := -9.0 if has_fit("moss") else 0.0
		var sound := "walnut_pedal" if going > 0.20 else ("walnut_bubbles" if bubbling else "drip")
		if not dives():
			sound = "acorn_wash"
			_sound_left = randf_range(1.0, 1.35)
		Sfx.play_at(sound, global_position, -18.0 + hush + (4.0 * going if not dives() else 0.0), randf_range(0.92, 1.08) * (1.28 if kind == HAZELNUT else (0.72 if has_room() else 1.0)), 24.0 if has_room() else 16.0)
	var finished := berth != Berth.BUILDING
	if finished and _built:
		return
	_built = finished
	# It grows from the keel up.
	var cut := 10.0 if finished else lerpf(-0.67, 1.44 if dives() else 3.6, 1.0 - build_left / float(spec.seconds))
	if has_room() and not finished:
		cut = lerpf(-2.6, 2.6, 1.0 - build_left / float(spec.seconds))
	for part: String in ["fixed", "shell"] + (["cap"] if kind == HAZELNUT else []):
		_model[part].set_instance_shader_parameter("cut", cut)
	if kind == WILLOW:
		Cabin.building(_model, cut, finished)
	for fin: MeshInstance3D in _model.fins:
		fin.visible = finished or cut > -0.28
	if _model.has("sail"):
		for part: MeshInstance3D in _model.paint:
			part.set_instance_shader_parameter("cut", cut - part.position.y)
	for part: MeshInstance3D in _model.get("dressed", []):
		part.set_instance_shader_parameter("cut", cut - part.position.y)
	if _glass != null:
		_glass.visible = finished
	_model.label.visible = finished
