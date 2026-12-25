class_name DawnBoat
extends Ship
## The small boat a new world begins in. To everybody's seat, eyes and rod it's a ship: whoever
## holds the stick steers it on their own computer, the host checks every step and tells the
## others. It's in no list of ships and no dock knows it. With more than four aboard a second one
## comes along on a rope.

const ID := Crumpet.ID + 5
const PLACES := 8
const HALF := 4                              # from this seat on they sit in the second one
const PLACES_AT := [Vector3(0.05, 0.02, 0.76), Vector3(0.22, 0.10, -0.56), Vector3(-0.49, 0.02, 0.08), Vector3(0.50, 0.03, 0.04)]
const PACE := 2.5
const ROPE := 4.3                            # from one middle to the other
const SEND := Shipyard.SEND_EVERY
const ASLEEP := 1.6                          # so long nobody has steered: then the stick is anybody's

var dawn: Dawn
var parts := {}
var second: Node3D
var second_body: Node3D
var second_parts := {}
var rowing := 0.0                            # -1 to 1, how hard just now
var wind := 1.0                              # how much of it the sail has
var stir := 0.0                              # everything loose aboard trembles
var lit := 1.0                               # the lamp
var rowed := 0.0                             # seconds somebody has steered, all in all
var _float2 := SeaFloat.new()
var _rope: MeshInstance3D
var _phase := 0.0
var _last_steer := -99.0
var _send_left := 0.0
var _want := Vector2.ZERO
var _full := 1.0
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _seen_at := Vector3.INF
var _line_wait := 0.0


func _init(of: Dawn) -> void:
	dawn = of
	name = "DawnBoat"
	id = ID
	kind = "dawn"
	spec = {"name": "", "about": "", "speed": PACE, "turn": 0.85, "dives": false, "seats": [], "berth": [], "dry": 0, "seconds": 1.0, "cost": {}, "upgrades": []}
	for i in PLACES:
		spec.seats.append(PLACES_AT[i % HALF])
	crew.resize(PLACES)
	crew.fill(0)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	process_priority = -5                    # the hull leans first, then whoever sits in it
	process_physics_priority = -2
	yard = dawn.world.shipyard
	_body = Node3D.new()
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body)
	if not Net.dedicated:
		parts = DawnBoatModel.dress(_body)


func _exit_tree() -> void:
	empty()


# ------------------------------------------------------------------ what a ship has to say

func dives() -> bool:
	return false


func has_deck() -> bool:
	return false


func has_room() -> bool:
	return false


func sits(_seat: int) -> bool:
	return true


func at_surface() -> bool:
	return true


func can_fish(seat: int) -> bool:
	return seat >= 0


func push() -> float:
	return 0.0


func top_speed(rush := false) -> float:
	return PACE * (1.18 if rush else 1.0)


func speed_limit() -> float:
	return PACE * 1.18 + 0.4


## It's a bit too small for all of them, so they squeeze up.
func size_of(_seat: int) -> float:
	return 0.86


## Whoever steers with friends in front sits up tall and looks over their heads.
func eye_drop(_up: bool, _asleep: bool) -> float:
	var seat := rider(Net.my_id())
	if seat == 0 and (crew[1] > 0 or crew[2] > 0 or crew[3] > 0) or seat == HALF and (crew[5] > 0 or crew[6] > 0 or crew[7] > 0):
		return -0.36
	return 0.15


## Which hull somebody sits in: where it is and how it leans.
func _pose_of(seat: int, render: bool) -> Transform3D:
	if seat >= HALF and second != null:
		return (second.get_global_transform_interpolated() * second_body.transform) if render else second.global_transform
	return (get_global_transform_interpolated() * _body.transform) if render else global_transform


func seat_pose(seat: int, render := false) -> Transform3D:
	var pose := _pose_of(seat, render)
	var at := pose * ((spec.seats[seat] as Vector3) + (Vector3.UP * 0.06 if seat == 1 or seat == HALF + 1 else Vector3.ZERO))
	return Transform3D(second.global_basis if seat >= HALF and second != null else global_basis, at)


## The second one has its own way to lie.
func seat_turn(seat: int) -> float:
	return angle_difference(rotation.y, second.rotation.y) if seat >= HALF and second != null else 0.0


## Our eyes go along with the hull a little: enough to feel the sea.
func view_lean() -> Basis:
	var seat := maxi(rider(Net.my_id()), 0)
	var body := second_body if seat >= HALF and second != null else _body
	var turn := Basis(Vector3.UP, (second if seat >= HALF and second != null else self as Node3D).rotation.y)
	return turn * Basis.from_euler(Vector3(body.rotation.x * 0.42, 0.0, body.rotation.z * 0.50) * float(Settings.now.sway)) * turn.inverse()


func view_push(_delta: float) -> float:
	return 0.0


func limits(at: Vector3, _air := false) -> Vector3:
	var flat := Vector2(at.x, at.z).limit_length(SeaMap.EDGE - 12.0)
	return Vector3(flat.x, waterline(Vector3(flat.x, 0, flat.y)), flat.y)


# ------------------------------------------------------------------ rowing

func _physics_process(delta: float) -> void:
	if not Net.active or not occupied():
		return
	var host := multiplayer.is_server()
	var me := dawn.world.me
	_send_left -= delta
	var send := _send_left <= 0.0
	if send:
		_send_left = SEND
	if crew[0] > 0 and crew[0] == Net.my_id():
		var move := Vector2.ZERO
		if me != null and not me.frozen and not Controls.menu_open and dawn.may_row():
			move = Controls.move_vector()
			move = _paws_free(me, move, delta)
		row(delta, move, me != null and Controls.held("sprint"))
		last_pilot = yard._time
		if host:
			target = global_position
			target_yaw = rotation.y
		elif send:
			sent += 1
			_went.rpc_id(1, lease, sent, global_position, rotation.y, clampf(_want.y, -1, 1), clampf(_want.x, -1, 1))
	elif host and (crew[0] == 0 or yard._time - last_pilot > 0.7):
		row(delta, Vector2.ZERO, false)
		target = global_position
		target_yaw = rotation.y
	else:
		var from := global_position
		if from.distance_to(target) > 8.0:
			global_position = target
			rotation.y = target_yaw
			reset_physics_interpolation()
		else:
			global_position = from.lerp(Vector3(target.x, from.y, target.z), 1.0 - exp(-10.0 * delta))
			rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-10.0 * delta))
		global_position.y = waterline(global_position)
		motion = motion.lerp(((global_position - from) / maxf(delta, 0.001)).limit_length(PACE * 1.4), 1.0 - exp(-6.0 * delta))
	if host and send:                    # not where it looks to be: it glides after, and they'd pay for that way twice
		for peer: int in multiplayer.get_peers():
			if peer != crew[0] and rider(peer) >= 0:
				_there.rpc_id(peer, lease, target, target_yaw, clampf(_want.y, -1, 1), clampf(_want.x, -1, 1))
	_tow(delta)


## Both paws are on the rod while the line is out. Whoever wants to be off keeps the key down for a
## moment, and the line comes in by itself.
func _paws_free(me: Player, move: Vector2, delta: float) -> Vector2:
	var a := me.angler
	if a.state == Angler.State.IDLE or a.state == Angler.State.CHARGE and move == Vector2.ZERO:
		_line_wait = 0.0
		return move if a.state == Angler.State.IDLE else Vector2.ZERO
	if a.state == Angler.State.WAIT and me.line == Player.Line.OUT and absf(move.y) > 0.3:
		_line_wait += delta
		if _line_wait > 0.55:
			_line_wait = 0.0
			Sfx.play("reel", -10.0)
			a.cancel()
	else:
		_line_wait = 0.0
	return Vector2.ZERO


## One step of it: heavy, slow, and it glides on for a bit.
func row(delta: float, move: Vector2, rush: bool) -> void:
	_want = move
	if move.length_squared() > 0.05:
		_last_steer = yard._time
		rowed += delta
	var go := -move.y
	rowing = lerpf(rowing, go, 1.0 - exp(-3.0 * delta))
	var pace := Vector2(motion.x, motion.z).length()
	# It turns best with some way on.
	spin = lerpf(spin, move.x * float(spec.turn) * lerpf(0.55, 1.0, clampf(pace / 1.5, 0.0, 1.0)), 1.0 - exp(-2.2 * delta))
	rotation.y = wrapf(rotation.y - spin * delta, -PI, PI)
	var wanted := basis * Vector3.FORWARD * go * (top_speed(rush) if go > 0.0 else PACE * 0.5)
	# Out at the edge of the map the sea carries it back.
	var out := Vector2(global_position.x, global_position.z)
	if out.length() > SeaMap.EDGE - 45.0:
		var back := -out.normalized() * smoothstep(SeaMap.EDGE - 45.0, SeaMap.EDGE - 14.0, out.length()) * PACE * 1.1
		wanted += Vector3(back.x, 0, back.y)
	motion = motion.lerp(wanted, 1.0 - exp(-(1.25 if absf(go) > 0.05 else 0.55) * delta))
	motion.y = 0.0
	global_position = limits(global_position + motion * delta)


## The second one hangs on its rope and swings round behind.
func _tow(delta: float) -> void:
	var want := false
	for i in range(HALF, PLACES):
		want = want or crew[i] > 0
	if want and second == null:
		_add_second()
	if second == null:
		return
	var ring := global_position + global_basis * Vector3(0, 0, 1.45)
	var to := ring - second.global_position
	to.y = 0.0
	var far := to.length()
	var at := second.global_position
	if far > ROPE - 1.45:
		at += to.normalized() * (far - (ROPE - 1.45)) * (1.0 - exp(-5.0 * delta))
	elif far < 1.9:
		at -= to.normalized() * (1.9 - far) * (1.0 - exp(-3.0 * delta))
	at.y = waterline(at)
	second.global_position = at
	if far > 0.5:
		second.rotation.y = lerp_angle(second.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-1.6 * delta))


func _add_second() -> void:
	second = Node3D.new()
	second.top_level = true
	second.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(second)
	second.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), global_position + global_basis * Vector3(0.4, 0, ROPE))
	second.reset_physics_interpolation()
	second_body = Node3D.new()
	second_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	second.add_child(second_body)
	if Net.dedicated:
		return
	second_parts = DawnBoatModel.dress(second_body, 1)
	name_it()
	_rope = MeshInstance3D.new()
	_rope.mesh = ImmediateMesh.new()
	_rope.material_override = Scenery.material()
	_rope.top_level = true
	_rope.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_rope)


@rpc("any_peer", "unreliable_ordered")
func _went(on: int, seq: int, to: Vector3, yaw: float, go: float, turn: float) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or crew[0] != peer or on != lease or seq <= accepted or seq > accepted + 96:
		return
	var late := waited()
	accepted = seq
	last_pilot = yard._time
	leeway = minf(leeway + late, Shipyard.LEEWAY)
	if not is_finite(go) or not is_finite(turn):
		return
	if dawn.may_row() and to.is_finite() and is_finite(yaw) and absf(yaw) <= PI + 0.02:
		var from := target
		var needs := maxf((Vector2(to.x - from.x, to.z - from.z).length() - 0.10) / (speed_limit() + 0.3), (absf(angle_difference(target_yaw, yaw)) - 0.08) / (float(spec.turn) + 0.2))
		if needs <= leeway:
			leeway -= maxf(needs, 0.0)
			target = limits(to)
			target_yaw = yaw
			_want = Vector2(clampf(turn, -1, 1), clampf(go, -1, 1))
			if _want.length_squared() > 0.05:
				_last_steer = yard._time
				rowed += minf(late, 0.2)
			return
	_correct_me.rpc_id(peer, on, target, target_yaw)


@rpc("authority", "unreliable_ordered")
func _correct_me(on: int, at: Vector3, yaw: float) -> void:
	if crew[0] == Net.my_id() and on == lease and at.is_finite():
		global_position = at
		rotation.y = yaw
		motion *= 0.5
		reset_physics_interpolation()


@rpc("authority", "unreliable_ordered")
func _there(on: int, at: Vector3, yaw: float, go: float, turn: float) -> void:
	if on == lease and crew[0] != Net.my_id():
		target = at
		target_yaw = yaw
		_want = Vector2(turn, go)


# ------------------------------------------------------------------ who sits where

## Host: a new list for everybody.
func share() -> void:
	_crew_is(crew, lease, global_position, rotation.y, title)
	for peer: int in multiplayer.get_peers():
		if Net.roster.has(peer):
			_crew_is.rpc_id(peer, crew, lease, global_position, rotation.y, title)


@rpc("authority", "reliable")
func _crew_is(who: PackedInt32Array, on: int, at: Vector3, yaw: float, whose: String) -> void:
	for peer: int in yard.riders.keys():
		if yard.riders[peer] == self and not who.has(peer):
			yard.riders.erase(peer)
	var fresh := not occupied()
	crew = who.duplicate()
	for peer: int in crew:
		if peer > 0:
			yard.riders[peer] = self
	if on != lease:
		lease = on
		sent = 0
		accepted = 0
	title = whose
	if not multiplayer.is_server():
		target = at
		target_yaw = yaw
		if fresh or crew[0] != Net.my_id() and global_position.distance_to(at) > 6.0:
			global_position = at
			rotation.y = yaw
			reset_physics_interpolation()
	name_it()


func name_it() -> void:
	for l: Label3D in (parts.get("names", []) as Array).slice(0, 2):
		l.text = title.left(12)
	for l: Label3D in (second_parts.get("names", []) as Array).slice(0, 2):
		l.text = ""


func new_helm() -> void:
	lease += 1
	accepted = 0
	sent = 0
	leeway = 0.3
	last_pilot = yard._time
	target = global_position
	target_yaw = rotation.y


## Host: a place for somebody. The stick first, then the bundle or a bench.
func take_on(peer: int) -> bool:
	if rider(peer) >= 0:
		return true
	for seat: int in [0, 2, 3, 1, 4, 6, 7, 5]:
		if crew[seat] == 0:
			crew[seat] = peer
			yard.riders[peer] = self
			if seat == 0:
				new_helm()
			share()
			return true
	return false


func take_off(peer: int) -> void:
	var seat := rider(peer)
	if yard.riders.get(peer) == self:
		yard.riders.erase(peer)
	if seat < 0:
		return
	crew[seat] = 0
	if seat == 0:
		new_helm()
	share()


## Host: somebody else takes the stick, when nobody is steering just now. They swap places.
func swap(peer: int) -> bool:
	var seat := rider(peer)
	if seat <= 0 or crew[0] > 0 and not stick_free():
		return false
	crew[seat] = crew[0]
	crew[0] = peer
	new_helm()
	share()
	return true


func stick_free() -> bool:
	return crew[0] == 0 or yard._time - _last_steer > ASLEEP


func empty() -> void:
	if yard == null:
		return
	for peer: int in crew:
		if peer > 0 and yard.riders.get(peer) == self:
			yard.riders.erase(peer)
	crew.fill(0)


# ------------------------------------------------------------------ on screen

## Where the paw of whoever steers goes.
func grip() -> Vector3:
	return (parts.helm.stick as Node3D).to_global(DawnBoatModel.TILLER - DawnBoatModel.HELM) if not parts.is_empty() else Vector3.INF


func _process(delta: float) -> void:
	if parts.is_empty():
		return
	if crew[0] != Net.my_id() and _want.length_squared() > 0.05:
		_last_steer = yard._time              # the others see it, too
	rowing = lerpf(rowing, clampf(-_want.y, -1.0, 1.0), 1.0 - exp(-4.0 * delta)) if crew[0] != Net.my_id() else rowing
	var at := global_position
	afloat.step(at, basis, 1.1, 0.66, 3.6, 0.30, delta)
	var much := maxf(SeaFloat.much(), 0.6)
	var rough := 1.0 - CalmPatch.near
	_phase += delta * lerpf(0.0, 4.3, clampf(absf(rowing), 0.0, 1.0))
	var stroke := sin(_phase) * clampf(absf(rowing) * 1.3, 0.0, 1.0)
	_body.rotation.x = afloat.lean.x * 0.95 * much + 0.020 * maxf(rowing, 0.0) + 0.012 * absf(stroke)
	_body.rotation.z = (afloat.lean.y * 0.9 + sin(Ocean.clock * 1.35) * 0.030 * rough) * much + spin * 0.13 + stroke * 0.022
	_body.position.y = afloat.rise(at) * minf(much, 1.0)
	# The stick wags the paddle from side to side to push, and stands to one side to turn.
	var turn := clampf(spin * 0.9, -1.0, 1.0)
	parts.helm.blade.rotation = Vector3(0, stroke * 0.42 + turn * 0.62, stroke * 0.30)
	parts.helm.stick.rotation = Vector3(0.02 * stroke, stroke * 0.085 + turn * 0.13, 0)
	_full = lerpf(_full, wind, 1.0 - exp(-1.6 * delta))
	(parts.sail.material_override as ShaderMaterial).set_shader_parameter("full", clampf(_full * (0.55 + 0.45 * clampf(motion.length() / PACE, 0.0, 1.0)), 0.0, 1.0))
	_lamp(delta)
	var shiver := stir * stir
	parts.thermos.position = DawnBoatModel.THERMOS + Vector3(0.006 * sin(Time.get_ticks_msec() * 0.151), 0.005 * absf(sin(Time.get_ticks_msec() * 0.117)), 0.005 * sin(Time.get_ticks_msec() * 0.133)) * shiver
	parts.thermos.rotation = Vector3(0.035 * sin(Time.get_ticks_msec() * 0.139), 0.0, 0.045 * sin(Time.get_ticks_msec() * 0.127)) * shiver
	_touch_water(delta)
	if second != null:
		_float2.step(second.global_position, second.basis, 1.1, 0.66, 3.4, 0.30, delta)
		second_body.rotation.x = _float2.lean.x * 0.95 * much
		second_body.rotation.z = (_float2.lean.y * 0.9 + sin(Ocean.clock * 1.2 + 1.0) * 0.032 * rough) * much
		second_body.position.y = _float2.rise(second.global_position) * minf(much, 1.0)
		_draw_rope()


## It swings on its hook, and its light flickers a little as long as it burns.
func _lamp(delta: float) -> void:
	var lean := Vector2(_body.rotation.x, _body.rotation.z)
	_swing_v += (-lean * 1.5 - _swing) * 22.0 * delta - _swing_v * 1.4 * delta
	_swing += _swing_v * delta
	var lamp: Dictionary = parts.lamp
	lamp.swing.rotation = Vector3(_swing.x, 0, _swing.y)
	var beat := 1.0 + 0.05 * sin(Ocean.clock * 9.0) + 0.04 * sin(Ocean.clock * 13.7 + 1.0)
	if lit < 0.98 and lit > 0.02:
		beat *= 0.75 + 0.35 * sin(Ocean.clock * 31.0)
	var dusk := 1.0 - smoothstep(0.05, 0.75, 1.0 - Ocean.daytime(dawn.world.mood)) * 0.45
	(lamp.paper as StandardMaterial3D).emission_energy_multiplier = 1.45 * lit * beat * dusk
	(lamp.paper as StandardMaterial3D).albedo_color = Color("c9b68c").lerp(Color("ffdf9a"), lit)
	(lamp.light as OmniLight3D).light_energy = 1.30 * lit * beat * dusk
	lamp.light.visible = lit > 0.01


## Its wake, and rings round it when it lies still.
func _touch_water(delta: float) -> void:
	var now := SeaRipples.now
	if now == null or not now.on:
		_seen_at = global_position
		return
	for hull: Node3D in [self, second] if second != null else [self]:
		var at := hull.global_position
		var way := Vector2.ZERO
		if hull == self:
			if _seen_at.is_finite():
				way = Vector2(at.x - _seen_at.x, at.z - _seen_at.z) / maxf(delta, 0.004)
			_seen_at = at
			if way.length() > 12.0:
				way = Vector2.ZERO
		else:
			way = Vector2(motion.x, motion.z)
		var fast := way.length()
		if fast > 0.3:
			now._add(Vector2(at.x, at.z), 0.82, (0.20 + 0.15 * fast) * 0.82, clampf((fast - 1.4) * 0.30, 0.0, 0.7), way, 0.75)
		elif stir < 0.02:
			now._add(Vector2(at.x, at.z), 0.90, 2.1 * sin(Ocean.clock * 1.5) * lerpf(0.55, 1.0, 1.0 - CalmPatch.near), 0.0)
	if stir > 0.02:
		SeaRipples.touch(global_position, 0.95, 26.0 * stir * sin(Ocean.clock * 19.0))
	if absf(rowing) > 0.3 and hull_blade_wet():
		var blade: Node3D = parts.helm.blade
		SeaRipples.touch(blade.to_global(Vector3(0, -0.6, 0.42)), 0.22, 9.0 * cos(_phase) * absf(rowing), 0.35)


func hull_blade_wet() -> bool:
	return parts.helm.blade.to_global(Vector3(0, -0.62, 0.40)).y < Ocean.height(global_position.x, global_position.z)


func _draw_rope() -> void:
	var a: Vector3 = get_global_transform_interpolated() * _body.transform * Vector3(0, 0.54, 1.46)
	var b: Vector3 = second.get_global_transform_interpolated() * second_body.transform * Vector3(0, 0.74, -1.46)
	var mesh := _rope.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var slack := clampf((ROPE - 1.3 - a.distance_to(b)) * 0.5, 0.05, 0.5)
	var points: Array[Vector3] = []
	for i in 13:
		var t := i / 12.0
		points.append(a.lerp(b, t) - Vector3.UP * slack * sin(PI * t))
	for i in 12:
		var along := (points[i + 1] - points[i]).normalized()
		var side := along.cross(Vector3.UP).normalized() * 0.014
		var up := side.cross(along).normalized() * 0.014
		var ring := [side, up, -side, -up]
		for k in 4:
			var p: Vector3 = ring[k]
			var q: Vector3 = ring[(k + 1) % 4]
			for v: Vector3 in [points[i] + p, points[i] + q, points[i + 1] + q, points[i] + p, points[i + 1] + q, points[i + 1] + p]:
				mesh.surface_set_normal((p + q).normalized())
				mesh.surface_set_color(DawnBoatModel.ROPE)
				mesh.surface_add_vertex(v)
	mesh.surface_end()
