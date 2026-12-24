class_name LittleRide
extends Ship
## The back of one of them, once it's long enough for four. To everybody's seat, eyes and hands
## it's a ship that swims: whoever sits in front steers it on their own computer, the host checks
## every step and tells the others. But it's in no list of ships and in nobody's dock, and when
## nobody sits on it, it's wherever its fish is (LittleOne).

const FIRST := Crumpet.ID + 1               # the three of them have the numbers after Crumpet's
const PLACES := 8
const APART := 0.84                         # from one to the next on its back
const SINK := 0.13                          # its back gives a little under us
const AIR := 4.5                            # so far round it you can breathe
const GRAVITY := 9.0
const CLIMB := 9.0                          # the fastest it honestly goes up or down, in a leap
const SEND := Shipyard.SEND_EVERY

var little: Little
var n := 0
var tip := 0.0                              # its nose up or down
var bank := 0.0                             # and how it leans into a turn
var air_time := 0.0
var _box := BoxShape3D.new()
var _slim := false
var _send_left := 0.0
var _far_left := 0.0
var _said_deep := -99.0
var _was_wet := true
var _tall := 0.0
var _trail: GPUParticles3D


func _init(of: Little, which: int) -> void:
	little = of
	n = which
	name = "Ride%d" % n
	id = FIRST + n
	kind = "little"
	spec = {"name": "", "about": "", "speed": 6.4, "turn": 1.55, "helm": 4.0, "dives": false, "seats": [], "berth": [], "dry": 0, "seconds": 1.0, "cost": {}, "upgrades": []}
	for i in PLACES:
		spec.seats.append(Vector3(0, 0.5, 0.9 + APART * i))
	crew.resize(PLACES)
	crew.fill(0)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	process_priority = -5                    # its back first, then whoever sits on it
	process_physics_priority = -2
	yard = little.world.shipyard
	_body = Node3D.new()
	add_child(_body)
	if not Net.dedicated:
		_wake = _foam()
		_trail = _bubbles_behind()


func one() -> LittleOne:
	return little.ones[n] if n < little.ones.size() else null


# ------------------------------------------------------------------ what a ship has to say

func dives() -> bool:
	return false


func has_deck() -> bool:
	return false


func has_room() -> bool:
	return false


func sits(_seat: int) -> bool:
	return true


## Whoever sits on it is held by it, so nobody has to swim, over the water or under it.
func at_surface() -> bool:
	return true


func on_top() -> bool:
	return global_position.y > waterline(global_position) - 0.4


func can_fish(seat: int) -> bool:
	return seat >= 0 and on_top() and motion.length_squared() < 1.2


func grown() -> float:
	var it := one()
	return it.shape.grown if it != null else 2.0


func top_speed(rush := false) -> float:
	return lerpf(6.4, 7.4, clampf(grown() - 2.0, 0.0, 1.0)) * (1.42 if rush else 1.0)


func speed_limit() -> float:
	return top_speed(true) + 0.6


func push() -> float:
	return 0.0


## It goes further down the bigger it is. The deepest places are for those who dress for them.
func depth_limit() -> float:
	return lerpf(60.0, 110.0, clampf(grown() - 2.0, 0.0, 1.0))


## So many fit on its back.
func places() -> int:
	var it := one()
	if it == null or not it.carries():
		return 0
	return clampi(int((it.shape.back * 0.87 - _first(it.shape)) / APART) + 1, 4, PLACES)


static func _first(shape: LittleShape) -> float:
	return shape.h * 1.24


func behind_head(seat: int) -> float:
	var it := one()
	return (_first(it.shape) if it != null else 0.9) + APART * maxi(seat, 0)


## Where somebody sits: up away from its back, -Z towards its head. It bends, so they do as well.
func back_at(seat: int, render := true) -> Transform3D:
	var it := one()
	if it == null:
		return global_transform
	var s := behind_head(seat)
	# One a little to the left, the next a little to the right, so nobody sits right behind a head.
	var aside := Vector3((0.0 if seat == 0 else (0.17 if seat % 2 else -0.17)) * it.shape.h / 0.74, 0, 0)
	aside.y = -SINK - 0.35 * absf(aside.x)
	if it.body != null and it.body.visible and it.body.shape != null:
		return it.body.on_back(s).translated_local(aside)
	var pose := get_global_transform_interpolated() if render else global_transform
	return pose * Transform3D(Basis(Vector3.RIGHT, tip), Vector3(0, it.shape.top(s), s) + aside)


func seat_pose(seat: int, render := false) -> Transform3D:
	return Transform3D(global_basis, back_at(seat, render).origin)


func seat_turn(seat: int) -> float:
	var ahead := -back_at(seat).basis.z
	return angle_difference(rotation.y, atan2(-ahead.x, -ahead.z)) if Vector2(ahead.x, ahead.z).length() > 0.05 else 0.0


## The eyes stay over the seat when it leans, and half of that is enough. Whoever has somebody
## in front sits up tall and looks past them.
func eye_at(seat: int, high: float) -> Vector3:
	var at := back_at(seat)
	var tall := 0.0
	if seat > 0 and crew[seat - 1] > 0:
		tall = 0.42
		at.origin += at.basis.x * (0.16 if seat % 2 else -0.16)
	_tall = lerpf(_tall, tall, 0.12)
	return at.origin + at.basis.y.lerp(Vector3.UP, 0.5).normalized() * (high + SINK + _tall)


func eye_drop(_up: bool, _asleep: bool) -> float:
	return 0.24


func view_lean() -> Basis:
	var turn := Basis(Vector3.UP, rotation.y)
	return turn * Basis.from_euler(Vector3(tip * 0.20, 0.0, bank * 0.45) * float(Settings.now.sway)) * turn.inverse()


## A little wider when it's quick.
func view_push(delta: float) -> float:
	_push_seen = lerpf(_push_seen, smoothstep(3.0, 10.0, motion.length()), 1.0 - exp(-3.0 * delta))
	return 10.0 * _push_seen


## How somebody on it is drawn: holding on, and turned with its back this very frame.
func settle(c: Critter, seat: int, yaw: float, pitch: float) -> void:
	if c.snug_for.is_empty() or c.snug_for[0] != kind:
		c.snug_for = [kind, seat, c.look, c.dive_bits]
		c.get_snug(SubSnug.OUTSIDE)
	c.pace = 0.0
	c.swimming = false
	c.riding = false
	c.sitting = true
	c.holding = lerpf(c.holding, 0.35 + 0.75 * smoothstep(1.5, 6.0, motion.length()), 0.1)
	c.global_transform = back_at(seat)
	var ahead := -c.global_basis.z
	c.head.rotation = Vector3(clampf(pitch - asin(clampf(ahead.y, -1.0, 1.0)), -0.7, 0.7), clampf(angle_difference(atan2(-ahead.x, -ahead.z), yaw), -1.25, 1.25), 0.0)


# ------------------------------------------------------------------ room for it and for us

## Its front half with somebody on it. What's behind goes where the front went.
func hull_at(at: Vector3, heading := INF) -> PhysicsShapeQueryParameters3D:
	var h := one().shape.h if one() != null else 0.74
	if _slim:
		_box.size = Vector3(h, h, h * 1.6)
		var thin := PhysicsShapeQueryParameters3D.new()
		thin.shape = _box
		thin.collision_mask = World.SOLID
		thin.transform = Transform3D(Basis(Vector3.UP, rotation.y if is_inf(heading) else heading), at)
		return thin
	var low := h * 0.86
	var high := h * 0.80 + (1.42 if occupied() else 0.0)
	var ahead := h * 1.35
	var behind := h * 1.24 + 0.45
	_box.size = Vector3(maxf(h * 1.8, 1.0), low + high, ahead + behind)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _box
	q.collision_mask = World.SOLID
	q.transform = Transform3D(Basis(Vector3.UP, rotation.y if is_inf(heading) else heading), at)
	q.transform.origin = q.transform * Vector3(0, (high - low) * 0.5, (behind - ahead) * 0.5)
	return q


## Between the sea floor and the waves, and inside the map.
func limits(at: Vector3, air := false) -> Vector3:
	var flat := Vector2(at.x, at.z).limit_length(SeaMap.EDGE - 3.0)
	var line := waterline(at)
	var high := line + (4.0 if air else rides_at())
	var low := maxf(line - depth_limit(), yard.world.terrain.height(flat.x, flat.y) + one().shape.h * 0.95 if one() != null else -900.0)
	return Vector3(flat.x, clampf(at.y, minf(low, high), high), flat.y)


## How high the middle of its head is when it lies on the water: its back well out of it.
func rides_at() -> float:
	return (one().shape.h if one() != null else 0.74) * 0.22


## Along what's in the way, not through it. Where it doesn't fit to begin with, beside a pier or
## its own bed, it may leave whichever way it likes.
func _slide(from: Vector3, step: Vector3) -> Vector3:
	_slim = false
	if not fits(from):
		_slim = true                   # only its own middle counts then
		if not fits(from):
			_slim = false
			return from + step.limit_length(0.12)
	var to := _along_walls(from, step)
	_slim = false
	return to


func _along_walls(from: Vector3, step: Vector3) -> Vector3:
	var to := from + step
	var at := sweep(from, step)
	if at.distance_squared_to(to) > 0.00005:
		for part: Vector3 in [Vector3(to.x - at.x, 0, 0), Vector3(0, 0, to.z - at.z), Vector3(0, to.y - at.y, 0)]:
			at = sweep(at, part)
	return at


## Off the hulls of ships and out from under Crumpet.
func _aside(at: Vector3, delta: float) -> Vector3:
	var h := one().shape.h
	for ship: Ship in yard.ships.values():
		var off := at - ship.global_position
		if off.length_squared() > 200.0 or absf(off.y) > 1.6 + h + (1.4 if off.y < 0.0 else 0.0):
			continue
		var wide: float = CocoAside.HALF.get(ship.kind, 1.3) + h
		var here := ship.to_local(at)
		var k := Vector2(here.x / wide, here.z / (float(Little.HULLS.get(ship.kind, wide - h)) + h))
		if k.length() < 1.0:
			var way := ship.global_basis * Vector3(k.x + 0.001, 0, k.y).normalized()
			at += way * minf((1.0 - k.length()) * 14.0, 12.0) * delta
			motion -= way * minf((motion - ship.motion).dot(way), 0.0)
	var beside := yard.world.crumpet.beside(at, h + 0.4)
	return at.move_toward(beside, 6.0 * delta)


# ------------------------------------------------------------------ swimming with somebody on it

func _physics_process(delta: float) -> void:
	var it := one()
	if it == null or not Net.active:
		return
	var host := multiplayer.is_server()
	_send_left -= delta
	var send := _send_left <= 0.0
	if send:
		_send_left = SEND
	if little.way.on:
		# On that one night it knows its own way.
		var at := little.way.pose(n)
		motion = motion.lerp((at.origin - global_position).limit_length(2.0) / maxf(delta, 0.001), 1.0 - exp(-6.0 * delta)) if occupied() else Vector3.ZERO
		global_position = at.origin
		rotation.y = at.basis.get_euler().y
		target = global_position
		target_yaw = rotation.y
		return
	if not occupied():
		motion = motion.lerp(Vector3.ZERO, 1.0 - exp(-3.0 * delta))
		spin = 0.0
		aloft = false
		var was := global_position
		if host or it.doing != LittleOne.Do.CARRY:
			global_position = it.at
			rotation.y = it.yaw
			if was.distance_to(it.at) > 3.0:
				reset_physics_interpolation()
		return
	var from := global_position
	var turned := rotation.y
	var mine := crew[0] > 0 and crew[0] == Net.my_id()
	if mine:
		_steer(delta, send, host)
	elif host and (crew[0] == 0 or yard._time - last_pilot > 0.6):
		_hover(delta)
		target = global_position
		target_yaw = rotation.y
	else:
		if from.distance_to(target) > 8.0:
			global_position = target
			rotation.y = target_yaw
			reset_physics_interpolation()
		else:
			global_position = from.lerp(target, 1.0 - exp(-12.0 * delta))
			rotation.y = lerp_angle(turned, target_yaw, 1.0 - exp(-12.0 * delta))
		var step := (global_position - from) / maxf(delta, 0.001)
		motion = motion.lerp(step.limit_length(speed_limit() + CLIMB), 1.0 - exp(-6.0 * delta))
		spin = lerpf(spin, clampf(-angle_difference(turned, rotation.y) / maxf(delta, 0.001), -2.0, 2.0), 1.0 - exp(-6.0 * delta))
	if host:
		it.at = global_position
		it.yaw = rotation.y
		it.wet = true
		if send:
			_tell()


func _steer(delta: float, send: bool, host: bool) -> void:
	var me := little.world.me
	var move := Vector2.ZERO
	var rise := 0.0
	var rush := false
	if me != null and not me.frozen and not Controls.menu_open and me.angler.state != Angler.State.FIGHT:
		move = Controls.move_vector()
		rise = float(Controls.held("up")) - float(Controls.held("down"))
		rush = me.can_rush()
	swim(delta, move, rise, rush)
	last_pilot = yard._time
	if host:
		target = global_position
		target_yaw = rotation.y
	elif send:
		sent += 1
		_went.rpc_id(1, lease, sent, global_position, rotation.y)


## One step of it: glides more than it rows, and goes up and down as easily as ahead.
func swim(delta: float, steer: Vector2, rise: float, rush: bool) -> void:
	var at := global_position
	# On the spot it turns slowly, or its back would fold up under whoever sits there.
	var turning := steer.x * float(spec.turn) * lerpf(0.45, 1.0, smoothstep(0.5, 4.0, Vector2(motion.x, motion.z).length()))
	spin = lerpf(spin, turning, 1.0 - exp(-float(spec.helm) * delta))
	var heading := wrapf(rotation.y - spin * delta, -PI, PI)
	if fits(at, heading) or not fits(at):
		rotation.y = heading
	else:
		spin = 0.0
	var line := waterline(at)
	var top := line + rides_at()
	var ahead := -basis.z * (-steer.y * top_speed(rush) * (1.0 if steer.y < 0.0 else 0.4))
	var pressed := rise > 0.1 and rise_was <= 0.1
	rise_was = rise
	if aloft:
		motion.y -= GRAVITY * delta
		motion = Vector3(motion.x, motion.y, motion.z).lerp(Vector3(ahead.x, motion.y, ahead.z), 1.0 - exp(-0.5 * delta))
	else:
		diving = rise < -0.1 or diving and at.y < top - 0.35
		var up := rise * 5.0
		if not diving and rise > -0.1:
			up = clampf((top - at.y) * 4.0, -2.5, 5.0)
		if at.y < line - depth_limit() + 2.0 and rise < -0.1:
			up = maxf(up, (line - depth_limit() - at.y) * 1.5)
			_too_deep()
		motion = motion.lerp(Vector3(ahead.x, up, ahead.z), 1.0 - exp(-1.9 * delta))
		# Up through the waves with some speed, or Space on top of them.
		var quick := Vector2(motion.x, motion.z).length()
		if is_nan(yard.world.caves.air_line(at)) and (at.y > top - 0.25 and quick > 4.0 and pressed or at.y > top - 0.12 and motion.y > 3.4 and rise > 0.1):
			motion.y = clampf(maxf(motion.y, 3.6) + quick * 0.26, 4.0, 6.6)
			aloft = true
			diving = false
	var to := _aside(limits(at + motion * delta, aloft), delta)
	var arrived := _slide(at, to - at)
	for axis in 3:
		if absf(arrived[axis] - to[axis]) > 0.002:
			motion[axis] = (arrived[axis] - at[axis]) / maxf(delta, 0.001) * 0.5
	if aloft and (motion.y < 0.0 and arrived.y < waterline(arrived) + rides_at() - 0.1 or arrived.y <= at.y and absf(arrived.y - to.y) > 0.01):
		aloft = false
		motion.y *= 0.5
	global_position = arrived


## Nobody steers: it hangs there and slowly comes to rest.
func _hover(delta: float) -> void:
	aloft = false
	motion = motion.lerp(Vector3.ZERO, 1.0 - exp(-1.4 * delta))
	spin = lerpf(spin, 0.0, 1.0 - exp(-3.0 * delta))
	var at := global_position
	var top := waterline(at) + rides_at()
	var up := clampf((top - at.y) * 2.0, -4.0, 1.5) if at.y > top - 1.2 else 0.0
	var to := _aside(limits(at + (motion + Vector3.UP * up) * delta, true), delta)
	global_position = _slide(at, to - at)


func _too_deep() -> void:
	if yard._time - _said_deep > 6.0 and little.world.me != null:
		_said_deep = yard._time
		little.world.me.angler.message.emit("It won't go any deeper")


@rpc("any_peer", "unreliable_ordered")
func _went(on: int, seq: int, to: Vector3, yaw: float) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or crew[0] != peer or on != lease or seq <= accepted or seq > accepted + 96 or one() == null:
		return
	var waited := maxf(yard._time - last_pilot, 0.0)
	accepted = seq
	last_pilot = yard._time
	leeway = minf(leeway + waited, Shipyard.LEEWAY)
	var from := target
	if to.is_finite() and is_finite(yaw) and absf(yaw) <= PI + 0.02:
		var needs := maxf(maxf((Vector2(to.x - from.x, to.z - from.z).length() - 0.10) / (speed_limit() + 0.4), (absf(to.y - from.y) - 0.10) / CLIMB), (absf(angle_difference(target_yaw, yaw)) - 0.08) / (float(spec.turn) + 0.1))
		if needs <= leeway:
			leeway -= maxf(needs, 0.0)
			var arrived := _slide(from, limits(to, true) - from)
			target = arrived
			target_yaw = yaw
			if arrived.distance_to(to) < 0.30:
				return
	_correct_me.rpc_id(peer, on, target, target_yaw)


@rpc("authority", "unreliable_ordered")
func _correct_me(on: int, at: Vector3, yaw: float) -> void:
	if crew[0] == Net.my_id() and on == lease and at.is_finite():
		global_position = at
		rotation.y = yaw
		motion *= 0.5
		reset_physics_interpolation()


## Host: where it is, often to those close by and now and then to the rest.
func _tell() -> void:
	_far_left -= SEND
	var everybody := _far_left <= 0.0
	if everybody:
		_far_left = 1.5
	for peer: int in multiplayer.get_peers():
		var p: Player = little.world.players.get(peer)
		if p != null and peer != crew[0] and (everybody or p.net_position.distance_squared_to(global_position) < 170.0 * 170.0):
			_there.rpc_id(peer, lease, target, target_yaw)


@rpc("authority", "unreliable_ordered")
func _there(on: int, at: Vector3, yaw: float) -> void:
	if on == lease and crew[0] != Net.my_id():
		target = at
		target_yaw = yaw


# ------------------------------------------------------------------ getting on and off

## Host: a new list of who sits where, for everybody.
func share() -> void:
	_crew_is(crew, lease, global_position, rotation.y)
	if Net.active and not multiplayer.get_peers().is_empty():
		_crew_is.rpc(crew, lease, global_position, rotation.y)


func send_to(peer: int) -> void:
	if occupied():
		_crew_is.rpc_id(peer, crew, lease, global_position, rotation.y)


@rpc("authority", "reliable")
func _crew_is(who: PackedInt32Array, on: int, at: Vector3, yaw: float) -> void:
	for peer: int in yard.riders.keys():
		if yard.riders[peer] == self and not who.has(peer):
			yard.riders.erase(peer)
	var it := one()
	var was := it != null and it.doing == LittleOne.Do.CARRY
	crew = who.duplicate()
	for peer: int in crew:
		if peer > 0:
			yard.riders[peer] = self
	if on != lease:
		lease = on
		sent = 0
		accepted = 0
	if not multiplayer.is_server():
		target = at
		target_yaw = yaw
		if crew[0] != Net.my_id() and global_position.distance_to(at) > 6.0:
			global_position = at
			rotation.y = yaw
			reset_physics_interpolation()
	if it != null:
		if occupied():
			it.doing = LittleOne.Do.CARRY
			if not was:
				it.touched = Clock.now
				little.voice(n, "little_chirp", -6.0)
		elif was:
			diving = false
			if multiplayer.is_server():
				it.let_down()


## Host: another one steers now, or nobody.
func new_helm() -> void:
	lease += 1
	accepted = 0
	sent = 0
	leeway = 0.3
	last_pilot = yard._time
	target = global_position
	target_yaw = rotation.y


## Host: why somebody can't get on, or "".
func why_not_on(who: Player) -> String:
	var it := one()
	if it == null or not it.carries() or it.doing == LittleOne.Do.OUT and not little.way.boards():
		return "It's too small for that"
	if it.doing == LittleOne.Do.PULL:
		return "It has a rope round it"
	if seat_free() < 0:
		return "Its back is full"
	var eye := PetTarget.eye(who)
	var near := INF
	for i in places():
		near = minf(near, eye.distance_to(back_at(i, false).origin))
	return "" if near < Hands.ARM + 1.6 or eye.distance_to(global_position) < Hands.ARM + it.shape.h + 0.8 else "Come closer"


func seat_free() -> int:
	for i in places():
		if crew[i] == 0:
			return i
	return -1


func take_on(peer: int) -> void:
	var seat := seat_free()
	if not occupied():
		var it := one()
		global_position = it.at
		rotation.y = it.yaw
		motion = Vector3.ZERO
		diving = it.at.y < waterline(it.at) - 0.6
		it.wake_for_ride()
	crew[seat] = peer
	yard.riders[peer] = self
	if seat == 0:
		new_helm()
	share()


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


## The world is closed, or its fish is gone.
func empty() -> void:
	for peer: int in crew:
		if peer > 0 and yard != null and yard.riders.get(peer) == self:
			yard.riders.erase(peer)
	crew.fill(0)
	lease = 0
	motion = Vector3.ZERO
	aloft = false
	diving = false
	last_pilot = 0.0


## Everybody down at once: it has somewhere to be.
func all_off() -> void:
	for seat in PLACES:
		var peer := crew[seat]
		if peer > 0:
			yard._step_off.rpc_id(peer, way_off(seat, 0.0))
			yard.riders.erase(peer)
			crew[seat] = 0
	new_helm()
	share()


## Where somebody gets off: dry land or planks close by, first where they look, else the water beside it.
func way_off(seat: int, look: float) -> Vector3:
	var from := back_at(seat, false).origin
	var chest := from + Vector3.UP * 0.8
	var space := get_world_3d().direct_space_state
	if on_top():
		for far: float in [1.7, 2.4, 3.1, 3.8]:
			for i in 12:
				var turn := look + (TAU / 12.0) * ceilf(i * 0.5) * (1.0 if i % 2 else -1.0)
				var high := from + Vector3.FORWARD.rotated(Vector3.UP, turn) * far + Vector3.UP * 2.3
				if yard.world.is_rock(high) or not yard._visible_from(chest, high):
					continue
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(high, high - Vector3.UP * 3.4, World.SOLID))
				if hit.is_empty() or hit.normal.y < 0.75 or hit.position.y < waterline(hit.position) + 0.05:
					continue
				var at: Vector3 = hit.position + Vector3.UP * 0.035
				if yard._exit_clear(chest, at):
					return at
	var h := one().shape.h if one() != null else 0.8
	for far: float in [h + 0.6, h + 1.1, h + 1.8]:
		for i in 8:
			var turn := look + (TAU / 8.0) * ceilf(i * 0.5) * (1.0 if i % 2 else -1.0)
			var at := from + Vector3.FORWARD.rotated(Vector3.UP, turn) * far - Vector3.UP * 0.6
			if yard._exit_clear(chest, at):
				return at
	return from


# ------------------------------------------------------------------ on screen

func _process(delta: float) -> void:
	var it := one()
	if it == null or Net.dedicated:
		return
	var on := occupied() and it.doing == LittleOne.Do.CARRY
	if it.body != null:
		it.body.carrying = move_toward(it.body.carrying, float(occupied()), delta * 2.5)
	_wake.emitting = false
	_trail.emitting = false
	if not on or it.body == null:
		tip = 0.0
		bank = 0.0
		return
	var flat := Vector2(motion.x, motion.z).length()
	tip = lerpf(tip, clampf(atan2(motion.y, maxf(flat, 2.6)), -1.0, 1.0), 1.0 - exp(-5.0 * delta))
	bank = lerpf(bank, clampf(-spin * (0.12 + flat * 0.055), -0.62, 0.62), 1.0 - exp(-4.0 * delta))
	var pose := get_global_transform_interpolated()
	pose.origin.y += 0.05 * sin(Clock.now * 1.4 + n)
	it.show_carrying(pose.origin, Basis(Vector3.UP, pose.basis.get_euler().y) * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, bank), motion.length(), delta)
	var line := waterline(pose.origin)
	var wet := pose.origin.y < line + it.shape.h * 0.6
	_wake.emitting = wet and pose.origin.y > line - 0.6 and flat > 2.0
	_wake.global_position = Vector3(pose.origin.x, line + 0.03, pose.origin.z) + pose.basis.z * it.shape.h * 1.5
	_wake.amount_ratio = clampf(flat / 9.0, 0.2, 1.0)
	_trail.emitting = pose.origin.y < line - 0.5 and motion.length() > 3.0
	if wet and not _was_wet:
		little.world.play.stones._ripple(Vector3(pose.origin.x, line, pose.origin.z), 1.5 + it.shape.grown * 0.4)
		Sfx.play_at("splash", pose.origin, -5.0, randf_range(0.72, 0.86), 45.0)
	_was_wet = wet


func _bubbles_behind() -> GPUParticles3D:
	var trail := GPUParticles3D.new()
	trail.amount = 40
	trail.lifetime = 1.3
	trail.local_coords = false
	trail.emitting = false
	trail.visibility_aabb = AABB(Vector3(-14, -8, -14), Vector3(28, 16, 28))
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3.UP
	flow.spread = 40.0
	flow.gravity = Vector3.UP * 0.7
	flow.initial_velocity_min = 0.1
	flow.initial_velocity_max = 0.5
	flow.scale_min = 0.35
	flow.scale_max = 1.1
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flow.emission_box_extents = Vector3(1.0, 0.4, 0.5)
	trail.process_material = flow
	var bead := SphereMesh.new()
	bead.radius = 0.05
	bead.height = 0.10
	bead.radial_segments = 6
	bead.rings = 3
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.72, 0.95, 1.0, 0.5)
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.roughness = 0.2
	bead.material = skin
	trail.draw_pass_1 = bead
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.position = Vector3(0, 0, 0.9)
	add_child(trail)
	return trail
