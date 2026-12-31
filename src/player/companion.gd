class_name Companion
extends Node3D
## Only the owner swims this animal. Other players blend between its updates.

const BODY := [Color("24435f"), Color("396b62"), Color("985e49"), Color("685179"), Color("535d68")]
const LIGHTS := [Color("7fefff"), Color("ffc780"), Color("ffa6c7"), Color("cbb3ff"), Color("a4ffc1")]
const BODY_NAMES := ["Natural", "Kelp", "Clay", "Plum", "Slate"]
const LIGHT_NAMES := ["Blue", "Gold", "Pink", "Lilac", "Mint"]
const DROP := 0.32
const CLEAR := 1.5
const CALL_RANGE := 60.0
const REACH := 3.8

var player: Player
var data: Dictionary
var heading := Vector3.FORWARD
var bank := 0.0
var mounted := false
var airborne := false
var calling := false
var net_at := Vector3.ZERO
var net_heading := Vector3.FORWARD
var net_bank := 0.0

var care: Dictionary = {}
var trip: Dictionary = {}
var staying := Vector3.INF
var petted := Vector2(-100.0, 0.0)

var _body: MeshInstance3D
var _look: RayLook
var _light: OmniLight3D
var _sparkles: Array[MeshInstance3D] = []
var _celebrate := 0.0
var _phase := 0.0
var _speed := 0.0
var _shore := Vector3.INF
var _shore_from := Vector3.INF
var _stuck := 0.0
var _call_left := 0.0
var _call_near := INF
var _call_wait := 0.0
var _call_retry := 0.0
var _side := 1.0


static func tidy(value: Variant) -> Dictionary:
	if value is not Dictionary or value.get("kind") not in ["manta", "turtle", "stingray"]:
		return {}
	var kind: String = value.kind
	var title: Variant = value.get("name", "")
	var clean := ""
	if title is String:
		title = title.left(64)
		for i in title.length():
			var code: int = title.unicode_at(i)
			if code >= 32 and code != 127 and code not in [0x2028, 0x2029]:
				clean += title[i]
	clean = clean.strip_edges().left(16)
	var out := {"kind": kind, "name": clean if clean else kind.capitalize(),
		"body": _colour(value.get("body")), "lights": _colour(value.get("lights"))}
	var pet_id: Variant = value.get("pet_id")
	if pet_id is String and pet_id.length() == 24 and pet_id.is_valid_hex_number():
		out["pet_id"] = pet_id
	var look_seed: Variant = value.get("look_seed")
	var span: Variant = value.get("span")
	if kind != "turtle" and (look_seed is int or look_seed is float) and is_finite(float(look_seed)) \
			and (span is int or span is float) and is_finite(float(span)):
		out["look_seed"] = int(clampf(float(look_seed), 0.0, 2147483647.0))
		out["span"] = clampf(float(span), 0.6, 3.5) if kind == "stingray" else clampf(float(span), 2.0, 14.0)
	elif kind == "stingray":
		out["look_seed"] = 0
		out["span"] = 1.4
	return out



static func _colour(value: Variant) -> int:
	if value is int:
		return clampi(value, 0, BODY.size() - 1)
	if value is float and is_finite(value):
		return int(clampf(value, 0.0, BODY.size() - 1.0))
	return 0


func _ready() -> void:
	_dress()
	if DisplayServer.get_name() == "headless":
		return
	_body = MeshInstance3D.new()
	_body.material_override = Sealife.skin()
	_body.set_instance_shader_parameter("swim_amount", 0.0)
	Settings.draw_until(_body, 110.0)
	add_child(_body)
	_light = OmniLight3D.new()
	_light.omni_range = 9.0
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = false
	_light.position = Vector3(0, -0.3, -0.6)
	_light.light_energy = 0.0
	add_child(_light)
	_dress()


func dress(details: Dictionary) -> void:
	data = details
	_dress()


func _dress() -> void:
	_look = RayLook.saved(data) if data.has("look_seed") else null
	if _body == null:
		return
	if _look != null:
		_look.apply(_body)
	else:
		_body.material_override = Sealife.skin()
		_body.mesh = Sealife.mesh_of(data.kind, data.body, data.lights)
		_body.custom_aabb = AABB()
		_body.scale = Vector3.ONE * (2.6 if data.kind == "manta" else 2.2)
		_body.set_instance_shader_parameter("swim_amount", 0.0)
		_body.set_instance_shader_parameter("flap", 0.31 if data.kind == "manta" else 0.43)
		_body.set_instance_shader_parameter("wave", 0.02 if data.kind == "manta" else 0.0)
	dress_pet()
	_light.light_color = LIGHTS[data.lights].lerp(Color.WHITE, 0.35)


func celebrate() -> void:
	_celebrate = 2.6
	if _body == null:
		return
	var dot := SphereMesh.new()
	dot.radius = 0.045
	dot.height = 0.09
	dot.radial_segments = 6
	dot.rings = 3
	var amber := StandardMaterial3D.new()
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber.albedo_color = Color("ffdc98") * 1.6
	for i in 22:
		var t := float(i) / 21.0
		var point := MeshInstance3D.new()
		point.mesh = dot
		point.material_override = amber
		point.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _look != null:
			var a := t * TAU
			point.position = Vector3(sin(a) * 0.47, 0.11 + cos(a) * 0.025,
				cos(a) * (0.37 if _look.sting else 0.14)) * _look.span
		elif data.kind == "manta":
			var s := absf(t * 2.0 - 1.0)
			point.position = Vector3((t * 2.0 - 1.0) * 2.75, 0.26 + s * s * 0.24, 0.62 - s * 0.44)
		else:
			var a := t * TAU
			point.position = Vector3(sin(a) * 0.64, 0.28, cos(a) * 0.79)
		_body.add_child(point)
		point.scale = Vector3.ONE / _body.scale.x
		point.position /= _body.scale.x
		_sparkles.append(point)


func call_over() -> void:
	if mounted:
		return
	calling = true
	_call_left = 0.0
	_call_near = INF
	_call_wait = 0.0
	_call_retry = 0.0
	_stuck = 0.0


func follow_start() -> void:
	var at := player.global_position
	var safe := _nearest_water(at)
	if safe.is_finite():
		global_position = safe
		reset_physics_interpolation()


func open_water(at: Vector3) -> bool:
	var world := player.world
	return at.y < Ocean.height(at.x, at.z) - 0.4 and at.y >= world.terrain.height(at.x, at.z) + clearance() and not world.sheltered(at)


func _ray(from: Vector3, to: Vector3, mask := World.SOLID) -> bool:
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask)).is_empty()


## Enough room for the fins and the person above them.
func tight(at: Vector3, forward: Vector3) -> bool:
	var world := player.world
	if world.cover_at(at) > 0.12 or world.sheltered(at):
		return true
	var across := forward.cross(Vector3.UP).normalized() * fin_reach()
	var high := at + Vector3.UP * (1.43 + drop())
	if _ray(at, high) or _ray(at - across, at + across) or _ray(high, high + Vector3.UP * 0.25):
		return true
	return _look != null and (_ray(at, at - Vector3.UP * (_look.span * 0.15))
		or _ray(at, at - forward * _look.span * (0.97 if _look.sting else 0.65)))


func fin_reach() -> float:
	if _look != null:
		return _look.span * 0.53
	return 2.45 if data.kind == "manta" else 1.15


func can_ride() -> bool:
	return data.kind != "stingray" or _look != null and _look.span >= 2.7


func drop() -> float:
	return DROP if _look == null else 0.13 + _look.span * 0.086


func clearance() -> float:
	return CLEAR if _look == null else maxf(1.15, _look.span * 0.23 + 0.55)


func surface_gap() -> float:
	return 0.58 if _look == null else maxf(0.58, 0.27 + _look.span * 0.14)


func reach() -> float:
	return REACH if _look == null else 2.65 + _look.span * 0.31


func steering() -> float:
	return 1.0 if _look == null else minf(1.0, 2.0 / sqrt(_look.span))


func tight_ahead(at: Vector3, ahead: Vector3, forward: Vector3) -> bool:
	if tight(at, forward) or tight(ahead, forward):
		return true
	var to := ahead + forward * 2.5
	if player.world.cover_at(to) > 0.12 or player.world.sheltered(to):
		return true
	var side := forward.cross(Vector3.UP).normalized() * fin_reach()
	return _ray(at - side, ahead - side) or _ray(at + side, ahead + side)


func _clear(from: Vector3, to: Vector3, across: Vector3) -> bool:
	if not open_water(to) or tight(to, (to - from).normalized()):
		return false
	for side: float in [-1.0, 0.0, 1.0]:
		var offset := across * side
		if _ray(from + offset, to + offset):
			return false
	return true


func _water_at(at: Vector3) -> Vector3:
	var floor_y := player.world.terrain.height(at.x, at.z) + clearance() + 0.15
	var surface := Ocean.height(at.x, at.z) - maxf(0.9, surface_gap())
	if floor_y > surface or not SeaMap.inside(Vector2(at.x, at.z)):
		return Vector3.INF
	at.y = clampf(at.y, floor_y, surface)
	return at


func _nearest_water(at: Vector3) -> Vector3:
	var near := _water_at(at)
	if near.is_finite() and open_water(near) and not tight(near, heading):
		return near
	for radius: float in [6.0, 12.0, 20.0, 30.0, 44.0, 62.0, 84.0, 115.0]:
		for i in 16:
			var step := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0) * radius
			var p := _water_at(at + step)
			if p.is_finite() and open_water(p) and not tight(p, heading):
				return p
	return Vector3.INF


func _come_from_behind(to: Vector3) -> bool:
	var eye := player.eye()
	var look := player.look_basis() * Vector3.FORWARD
	var back := Basis(Vector3.UP, player.yaw) * Vector3.BACK
	for gap: float in [10.0, 6.5, 4.0, 18.0, 28.0, 48.0, 75.0]:
		for angle: float in [0.0, -0.65, 0.65, -1.35, 1.35, -2.2, 2.2, PI]:
			var from := _water_at(to + back.rotated(Vector3.UP, angle) * gap)
			if not from.is_finite():
				continue
			var go := (to - from).normalized()
			if not open_water(from) or tight(from, go) or _ray(from, to):
				continue
			if (from - eye).normalized().dot(look) > 0.38 and not _ray(eye, from):
				continue
			global_position = from
			heading = go
			_speed = 4.0
			_stuck = 0.0
			reset_physics_interpolation()
			return true
	return false


func _physics_process(delta: float) -> void:
	if not player.local or mounted:
		return
	if on_trip_route():
		_trip_pose()
		return
	if staying.is_finite():
		return
	var at := global_position
	var owner := player.global_position
	var open := _water_at(owner)
	var wet := player.swimming and open.is_finite() and player.world.base.is_wet(owner) and not player.world.sheltered(owner)
	var to := owner
	var pace := 4.0 if data.kind == "turtle" else 7.0
	if wet:
		_shore_from = Vector3.INF
		var ahead := Basis(Vector3.UP, player.yaw)
		if at.distance_to(owner) < 6.7 and not calling:
			to += Vector3(4.8 * cos(_phase * 0.45), -0.65, 4.8 * sin(_phase * 0.45))
			pace = 2.6
		elif calling:
			to += ahead * Vector3(1.9, -0.35, -0.3)
			if at.distance_to(owner) < 3.5 and not _ray(at, owner):
				_call_wait += delta
				if _call_wait > 4.0:
					calling = false
				pace = maxf(0.0, at.distance_to(to) - 0.45) * 1.8
		else:
			to += ahead * Vector3(2.2, -0.65, 2.8)
		to = _water_at(to)
		if not to.is_finite():
			to = open
	else:
		if _shore_from.distance_to(owner) > 5.0:
			_shore_from = owner
			_shore = _nearest_water(owner + Vector3.DOWN * 3.0)
		if not _shore.is_finite():
			return
		to = _shore
		if at.distance_to(_shore) < 8.0:
			calling = false
			var ring := _water_at(_shore + Vector3(cos(_phase * 0.5), 0, sin(_phase * 0.5)) * 4.2)
			if ring.is_finite() and open_water(ring):
				to = ring
			pace = 2.2
	if not to.is_finite():
		return
	var gap := at.distance_to(to)
	if calling:
		if gap < _call_near - 0.5 or gap < 3.0 and not _ray(at, to):
			_call_near = gap
			_call_left = 0.0
		_call_left += delta
		_call_retry -= delta
	if calling and _call_retry <= 0.0 and (gap > CALL_RANGE or _call_left > 2.5):
		_call_retry = 0.5
		_call_left = 0.0
		_call_near = INF
		if _come_from_behind(to):
			return
	if not open_water(at):
		var place := _nearest_water(at)
		if place.is_finite():
			global_position = place
			reset_physics_interpolation()
		return
	if gap > 16.0 or calling and gap > 3.0:
		pace = 8.0 if data.kind == "turtle" else 13.0
	_glide(to, pace, delta)


func _glide(to: Vector3, pace: float, delta: float) -> void:
	var at := global_position
	var wish := to - at
	if wish.length_squared() < 0.1:
		return
	wish = wish.normalized()
	var wide := fin_reach()
	var go := Vector3.ZERO
	for angle: float in [0.0, 0.62 * _side, -0.62 * _side, 1.25 * _side, -1.25 * _side, 2.1 * _side, -2.1 * _side]:
		var next := wish.rotated(Vector3.UP, angle)
		if _stuck > 0.4:
			next = (next + Vector3.UP * 0.45).normalized()
		var probe := _water_at(at + next * clampf(_speed * 0.55, 1.8, 5.0))
		if probe.is_finite() and _clear(at, probe, next.cross(Vector3.UP).normalized() * wide):
			go = (probe - at).normalized()
			if absf(angle) > 0.1:
				_side = signf(angle)
			break
	if go == Vector3.ZERO:
		_stuck += delta
		_speed = move_toward(_speed, 0.0, 8.0 * delta)
		return
	_stuck = maxf(0.0, _stuck - delta)
	var old := heading
	var axis := old.cross(go)
	if axis.length_squared() < 0.00001:
		axis = Vector3.UP
	heading = old.rotated(axis.normalized(), minf(old.angle_to(go), 1.4 * delta * steering())).normalized()
	bank = lerpf(bank, clampf(old.cross(heading).y / delta * 0.42, -0.57, 0.57), 1.0 - exp(-4.0 * delta))
	_speed = move_toward(_speed, pace * lerpf(0.2, 1.0, maxf(0.0, heading.dot(go))), delta * 5.0)
	var next_at := at + heading * _speed * delta
	var safe := _water_at(next_at)
	if safe.is_finite() and _clear(at, safe, heading.cross(Vector3.UP).normalized() * wide):
		global_position = safe
	else:
		_stuck += delta * 2.0


func sit_under(at: Vector3) -> void:
	global_position = at - Vector3.UP * drop()


func splash(at: Vector3) -> void:
	at.y = Ocean.height(at.x, at.z)
	Sfx.play_at("splash", at, -4.0)
	if _body == null:
		return
	var spray := GPUParticles3D.new()
	spray.one_shot = true
	spray.amount = 24
	spray.lifetime = 0.55
	spray.explosiveness = 1.0
	spray.emitting = false
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = 72.0
	motion.gravity = Vector3.DOWN * 12.0
	motion.initial_velocity_min = 1.7
	motion.initial_velocity_max = 4.5
	motion.scale_min = 0.5
	motion.scale_max = 1.4
	spray.process_material = motion
	var foam := StandardMaterial3D.new()
	foam.albedo_color = Color("ccedf1")
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var drop := BoxMesh.new()
	drop.size = Vector3(0.06, 0.09, 0.06)
	drop.material = foam
	spray.draw_pass_1 = drop
	spray.position = at
	player.world.add_child(spray)
	spray.finished.connect(spray.queue_free)
	spray.emitting = true


func _process(delta: float) -> void:
	_phase += delta
	if on_trip_route():
		_trip_pose()
	elif not player.local:
		var blend := 1.0 - exp(-14.0 * delta)
		if global_position.distance_to(net_at) > 15.0:
			global_position = net_at
		else:
			global_position = global_position.lerp(net_at, blend)
		# Almost there: slerp can't find an axis for a turn that small.
		heading = net_heading if heading.distance_squared_to(net_heading) < 0.000001 else heading.slerp(net_heading, blend).normalized()
		bank = lerp_angle(bank, net_bank, blend)
	elif mounted:
		sit_under(player.get_global_transform_interpolated().origin)
	var facing := heading if absf(heading.y) < 0.995 else (heading + Vector3.FORWARD * 0.15).normalized()
	basis = Basis.looking_at(facing) * Basis(Vector3.BACK, visual_bank())
	_pet_pose()
	if _body == null or not visible:
		return
	_update_look(delta)


func visual_bank() -> float:
	var roll: float = bank
	if trip.is_empty() and not staying.is_finite() and not mounted and not calling and data.kind == "manta" and player.local:
		var turn := fposmod(_phase + 18.0, 39.0)
		if turn < 3.4 and global_position.y < -4.0:
			roll += TAU * smoothstep(0.0, 3.4, turn)
	return roll


func _update_look(delta: float) -> void:
	if _look == null:
		_body.set_instance_shader_parameter("swim_phase", Clock.now * (4.6 if mounted else 3.3))
	var darkness := maxf(smoothstep(10.0, 15.0, -global_position.y), 0.75 if Clock.is_night() else 0.0)
	var glow := darkness * (1.25 if mounted else 0.65)
	if _celebrate > 0.0:
		_celebrate = maxf(0.0, _celebrate - delta)
		var step := (2.6 - _celebrate) * 11.0
		for i in _sparkles.size():
			var dot := _sparkles[i]
			dot.visible = absf(float(i) - step) < 4.0
			var spread := absf(float(i) / 21.0 * 2.0 - 1.0)
			var fin := maxf(0.0, absf(dot.position.x) - 0.08)
			var base_y := 0.26 + spread * spread * 0.24 if data.kind == "manta" else 0.28
			var flap := 0.31 if data.kind == "manta" else 0.43
			if _look == null:
				dot.position.y = base_y / _body.scale.x + sin(_phase * 3.3 * 0.6 - fin * 3.0) * flap * fin
			else:
				dot.position.y = 0.11 + sin(Clock.now * _look.beat - fin * 3.0) * _look.flap * fin
		glow = maxf(glow, sin(_celebrate / 2.6 * PI) * 1.5)
		if _celebrate <= 0.0:
			for dot in _sparkles:
				dot.queue_free()
			_sparkles.clear()
	_light.light_energy = lerpf(_light.light_energy, glow, 1.0 - exp(-4.0 * delta))
	_light.visible = _light.light_energy > 0.01


func dress_pet() -> void:
	if _body == null:
		return
	var fit := PetLooks.sea_hat(data.kind, _look)
	PetHats.put(_body, care.get("hat", ""), fit.origin, fit.basis.x.length())
	var mouth: Vector3
	if _look != null:
		mouth = Vector3(0.0, -0.025, (-0.44 if _look.sting else -0.218) * _look.chord)
	else:
		mouth = Vector3(0.0, 0.0, -0.59 if data.kind == "turtle" else -0.43)
	PetLooks.prize(_body, trip, mouth, fit.basis.x.length() * 3.3, minf(float(trip.get("leg", 0)), 4.0))


func _trip_pose() -> void:
	var pose := PetHunt.sea_pose(trip, Clock.now)
	global_position = pose.origin
	heading = -pose.basis.z
	bank = 0.0
	visible = PetHunt.visible_at(trip, Clock.now)


func _pet_pose() -> void:
	if not on_trip_route():
		visible = true
	if _body == null:
		return
	var since := Clock.now - petted.x
	var finish := smoothstep(0.0, 0.16, since) * (1.0 - smoothstep(0.75, 1.55, since))
	var variant := posmod(int(petted.y), 3)
	var roll: float = finish * [0.24, -0.32, 0.09][variant]
	var tip: float = finish * [0.08, -0.07, 0.18][variant]
	if data.kind == "turtle":
		roll *= 0.36
		tip *= 1.32
		_body.set_instance_shader_parameter("pet_turtle", true)
		_body.set_instance_shader_parameter("pet_blink", clampf(finish * 1.17, 0.0, 1.0))
	elif _look != null:
		_body.set_instance_shader_parameter("pet_ripple", finish * (1.0 + variant * 0.55))
	_body.rotation = Vector3(tip, 0.06 * finish * sin(since * 6.0), roll)
	var held: MeshInstance3D = _body.get_node_or_null("HuntPrize")
	if held != null:
		held.visible = Clock.now >= float(held.get_meta("show_at", INF))


func on_trip_route() -> bool:
	return not trip.is_empty() and not trip.get("follow", false)
