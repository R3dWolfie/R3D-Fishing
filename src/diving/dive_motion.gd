class_name DiveMotion
extends RefCounted
## Extends the usual swim without owning the player, input map or air tank.

const SNORKEL_DEPTH := 0.64
const SCOOTER_SPEED := 10.8
const BEAT := 0.90
const RING_FLOAT := 0.91
var player: Player
var line: HomeLine
var worn := 0
var light_mode := -1
var weighted := false
var motor := false
var ring := 0
var bell := 0
var resting := false
var resting_air_until := 0.0
var gripping := false
var needs_air := false
var friend_ring := 0
var rest_at := Vector3.ZERO
var roll := 0.0
var roll_left := 0.0
var kick_at := -60.0
var bubbles_until := -INF
var belt_boost := 0.0
var breach_after := 0.0
var _breach_left := 0.0
var entered_soft := false
var dive_entry := 0.0
var bank := 0.0
var _yaw := 0.0
var _wind_after := 0.0
var _step_m := 0.0
var _suit_bits := -1
var _seen_effects := 0
var _picture: DiveView


func _init(who: Player) -> void:
	player = who
	line = HomeLine.new(who)


func flags() -> int:
	var bits := worn | (ring << DiveGear.RING_SHIFT)
	if weighted:
		bits |= DiveGear.FILLED
	if motor:
		bits |= DiveGear.MOTOR
	if roll_left > 0.0:
		bits |= DiveGear.ROLL_LEFT if roll < 0.0 else DiveGear.ROLL_RIGHT
	if bubbles_until > Clock.now:
		bits |= DiveGear.ON_BEAT
	if bell != 0 or resting:
		bits |= DiveGear.REST
	if friend_ring != 0 or gripping:
		bits |= DiveGear.GRIP
	if player.lamp:
		bits |= DiveGear.LIT
	if needs_air or player.local and player.oxygen < Save.tank_seconds() - 0.75:
		bits |= DiveGear.NEEDS_AIR
	return bits


func read_bits(bits: int) -> void:
	worn = bits & DiveGear.WEAR_BITS
	ring = (bits & DiveGear.RING_BITS) >> DiveGear.RING_SHIFT
	resting = bits & DiveGear.REST != 0
	gripping = bits & DiveGear.GRIP != 0
	needs_air = bits & DiveGear.NEEDS_AIR != 0
	weighted = bits & DiveGear.FILLED != 0
	motor = bits & DiveGear.MOTOR != 0
	if bits & ~_seen_effects & DiveGear.ON_BEAT:
		bubbles_until = Clock.now + 0.55
	var turn := bits & (DiveGear.ROLL_LEFT | DiveGear.ROLL_RIGHT)
	if turn & ~_seen_effects:
		roll = -1.0 if turn == DiveGear.ROLL_LEFT else 1.0
		roll_left = 0.68
	_seen_effects = bits


func prepare(delta: float) -> void:
	var bits := 0
	for item: String in DiveGear.WORN:
		if Save.tools.has(item):
			bits |= int(DiveGear.WORN[item])
	worn = bits & ~int(Save.dive_gear.off)
	if not worn & DiveGear.BELT:
		weighted = false
	if not Save.tools.has("swim_ring"):
		ring = 0
	motor = false
	roll_left = maxf(0.0, roll_left - delta)
	belt_boost = maxf(0.0, belt_boost - delta)
	dive_entry = maxf(0.0, dive_entry - delta)
	breach_after = maxf(0.0, breach_after - delta)
	_breach_left = maxf(0.0, _breach_left - delta)
	_wind_after = maxf(0.0, _wind_after - delta)
	var aim := angle_difference(_yaw, player.yaw)
	bank = lerpf(bank, clampf(-aim * 5.0, -0.46, 0.46), 1.0 - exp(-delta * 8.0))
	_yaw = player.yaw


func put_away() -> void:
	_breach_left = 0.0
	dive_entry = 0.0
	belt_boost = 0.0
	roll_left = 0.0
	motor = false
	ring = 0
	friend_ring = 0
	weighted = false
	if bell != 0:
		leave_bell()


func speed(move: Vector2, wish: Vector3, sunk: float, top: float, delta: float) -> bool:
	if player.frozen:
		weighted = false
		ring = 0
	if bell != 0:
		if player.world.base.pieces.has(bell) and not player.frozen:
			player.velocity = (rest_at - player.global_position).limit_length(delta * 4.0) / delta
			return true
		leave_bell()
	if ring > 0:
		if Controls.tapped("down") or weighted:
			ring = 0
			player.angler.cancel()
		else:
			float_ring(move, sunk, delta)
			return true
	if friend_ring != 0:
		var friend: Player = player.world.players.get(friend_ring)
		if friend == null or friend.dive.ring == 0 or Controls.tapped("down") or player.global_position.distance_to(friend.global_position) > 4.4:
			friend_ring = 0
			player.world.diving.ask("leave", 0)
		else:
			var at := friend.global_position + Vector3(0.85, -0.12, 0.46).rotated(Vector3.UP, friend.yaw)
			player.velocity = (at - player.global_position).limit_length(delta * 4.5) / delta
			return true
	if weighted:
		var go := Basis(Vector3.UP, player.yaw) * Vector3(move.x, 0, move.y)
		var fast := Player.RUN if player.can_rush() else Player.WALK
		var flat := Vector3(player.velocity.x, 0, player.velocity.z).lerp(go * fast * 0.88, 1.0 - exp(-delta * 6.0))
		var y := maxf(-5.9, player.velocity.y - 3.7 * delta)
		if player.is_on_floor():
			y = 2.65 if Controls.tapped("up") and not player.frozen else -0.6
			_step_m += flat.length() * delta
			if _step_m > 1.45:
				_step_m = 0.0
				if DisplayServer.get_name() != "headless":
					DiveView.puff(player, player.global_position + Vector3.UP * 0.055)
		player.velocity = Vector3(flat.x, y, flat.z)
		return true
	if player.held == "sea_scooter" and Save.tools.has("sea_scooter") and not player.frozen:
		if Controls.tapped("turn") and _wind_after <= 0.0 and player.velocity.length() < 2.4:
			_wind_after = 0.26
			player.world.diving.ask("wind", 0)
			player.swing()
			Sfx.play("reel", -13.0, 0.96)
		if Controls.held("reel") and float(Save.dive_gear.spring) > 0.0:
			motor = true
			Save.dive_gear.spring = maxf(0.0, float(Save.dive_gear.spring) - delta)
			move_with_motor(move, sunk, delta)
			return true
	if belt_boost > 0.0:
		player.velocity = player.velocity.lerp(Vector3(wish.x * top, 3.0 + maxf(0.0, wish.y), wish.z * top), 1.0 - exp(-delta * 5.0))
		return true
	if not player.frozen:
		swim_moves(move, wish, sunk, top, delta)
	return dive_entry > 0.0 or _breach_left > 0.0 and player.velocity.y > 0.0


func move_with_motor(move: Vector2, sunk: float, delta: float) -> void:
	var want := (player.look_basis() * Vector3(0.32 * move.x, 0, -1.0)).normalized()
	if sunk < Player.FLOAT_AT + 0.28:
		want.y = minf(want.y, (sunk - Player.FLOAT_AT) * 0.38)
	player.velocity = player.velocity.lerp(want * SCOOTER_SPEED, 1.0 - exp(-delta * 5.0))


func float_ring(move: Vector2, sunk: float, delta: float) -> void:
	var want := Basis(Vector3.UP, player.yaw) * Vector3(move.x, 0, move.y) * 2.15
	want += Vector3(cos(Clock.now * 0.37), 0, sin(Clock.now * 0.37)) * 0.28
	want.y = clampf((sunk - RING_FLOAT) * 5.3, -2.8, 3.5)
	player.velocity = player.velocity.lerp(want, 1.0 - exp(-delta * 5.1))


func swim_moves(move: Vector2, wish: Vector3, sunk: float, top: float, delta: float) -> void:
	if dive_entry > 0.0:
		player.velocity = player.velocity.lerp(wish * top + Vector3.DOWN * dive_entry * 5.0, 1.0 - exp(-delta * 2.4))
		return
	if Controls.tapped("sprint") and move.length_squared() > 0.04 and Clock.now - kick_at > 0.45:
		var elapsed := Clock.now - kick_at
		var beat := absf(elapsed - BEAT) < 0.21
		kick_at = Clock.now
		player.velocity += wish.normalized() * (3.65 if beat else 1.8)
		player.velocity = player.velocity.limit_length(8.6)
		if beat:
			bubbles_until = Clock.now + 0.58
			Sfx.play("plop", -20.0, 1.5)
	if Controls.tapped("down") and absf(move.x) > 0.45 and roll_left <= 0.0:
		roll = signf(move.x)
		roll_left = 0.68
		player.velocity += Basis(Vector3.UP, player.yaw) * Vector3(roll * 1.45, 0, 0)
	if breach_after <= 0.0 and sunk < 1.84 and sunk > 1.08 and player.velocity.y > 2.45 and Controls.held("up") and open_surface(player.global_position.y + sunk):
		player.velocity.y = maxf(6.35, player.velocity.y)
		breach_after = 1.45
		_breach_left = 0.56
	if _breach_left > 0.0 and player.velocity.y > 0.0:
		player.velocity.y -= delta * 3.6


func departure() -> void:
	var at := player.global_position
	if player.pitch >= -0.57 or Ocean.height(at.x, at.z) - at.y >= 1.35 or not player.world.base.is_wet(at + Vector3.UP * 0.25):
		return
	dive_entry = 0.67
	player.velocity = player.look_basis() * Vector3.FORWARD * 3.1 + Vector3.DOWN * 2.8
	player.swimming = true
	Sfx.play("plop", -14.0, 0.87)


func open_surface(surface: float) -> bool:
	var at := player.global_position
	return absf(Ocean.height(at.x, at.z) - surface) < 0.27 and is_nan(player.world.caves.air_line(at))


func entry(surface: float) -> void:
	var flat := Vector2(player.velocity.x, player.velocity.z).length()
	var aimed := player.pitch < -0.57 and (flat > 1.35 or Controls.held("down"))
	entered_soft = dive_entry > 0.0 or aimed and player.velocity.y < -2.9 and not weighted and open_surface(surface)
	if entered_soft:
		dive_entry = 0.65
		player.velocity.y = minf(-5.8, player.velocity.y)
		Sfx.play("plop", -14.0, 0.85)


func charge(amount: float) -> void:
	Save.dive_gear.spring = minf(DiveGear.SPRING, float(Save.dive_gear.spring) + amount)
	Save.touch()


func use_item() -> void:
	var gear := player.held
	if gear == "weight_belt":
		if not worn & DiveGear.BELT:
			Save.dive_gear.off = int(Save.dive_gear.off) & ~DiveGear.BELT
		weighted = not weighted
		ring = 0
		if not weighted and player.swimming:
			belt_boost = 1.5
		Sfx.play("pour", -12.0, 1.35 if weighted else 0.85)
	elif gear == "swim_ring":
		if ring > 0:
			ring = 0
			player.angler.cancel()
		elif at_surface():
			weighted = false
			ring = int(Save.dive_gear.ring) + 1
			player.angler.message.emit(DiveGear.SHAPES[ring - 1] + " ring")
		else:
			player.angler.message.emit("Come up to the surface to float")
	elif DiveGear.WORN.has(gear):
		var bit: int = DiveGear.WORN[gear]
		Save.dive_gear.off = int(Save.dive_gear.off) ^ bit
		Save.touch()
		player.angler.message.emit(Items.name_of(gear) + (" off" if int(Save.dive_gear.off) & bit else " on"))
		Sfx.play("click", -13.0)


func next_ring() -> void:
	var next := posmod(int(Save.dive_gear.ring) + 1, DiveGear.SHAPES.size())
	Save.dive_gear.ring = next
	if ring > 0:
		ring = next + 1
	Save.touch()
	player.angler.message.emit(DiveGear.SHAPES[next] + " ring")


func at_surface() -> bool:
	var at := player.global_position
	var top := player.world.base.water_level(at)
	return absf(top - at.y - 1.0) < 0.69 and player.world.base.is_wet(at + Vector3.UP * 0.4)


func snorkels() -> bool:
	if not worn & DiveGear.SNORKEL or weighted:
		return false
	var eye := player.eye()
	if player.world.base.water_level(eye) - eye.y > SNORKEL_DEPTH or not player.world.base.is_wet(eye):
		return false
	var air := eye + Vector3.UP * (SNORKEL_DEPTH + 0.07)
	if player.world.base.is_wet(air):
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, air, player.collision_mask)
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func give_air(seconds: float) -> void:
	player.oxygen = minf(Save.tank_seconds(), player.oxygen + seconds)


func rest(id: int, at: Vector3) -> void:
	bell = id
	if id == 0:
		return
	rest_at = at
	player.angler.cancel()
	player.velocity = Vector3.ZERO


func leave_bell() -> void:
	bell = 0
	resting_air_until = 0.0
	player.world.diving.ask("leave", 0)


func after_move() -> void:
	line.step()
	if line.attached() and player.under:
		if player.oxygen <= Save.tank_seconds() * 0.5 and not line.tugged:
			line.tugged = true
			player.kick.y += 0.08 * signf(sin(player.yaw + 0.1))
			Sfx.play("creak", -20.0, 1.7)
			player.angler.message.emit("A tug on your home line")
	elif player.oxygen > Save.tank_seconds() * 0.72:
		line.tugged = false


func showing() -> bool:
	return ring > 0 and player.world.shipyard.aboard(player.id) == null


func tilt() -> float:
	var turn := 0.0
	if roll_left > 0.0:
		turn = roll * sin(PI * (1.0 - roll_left / 0.68)) * 0.58
	return turn + (bank * 0.68 if motor else 0.0)


func body_bank() -> float:
	var t := 1.0 - roll_left / 0.68
	return roll * TAU * smoothstep(0.0, 1.0, t) + (bank * 0.68 if motor else 0.0)


func render(delta: float, critter: Critter, shadow: Critter, tool: MeshInstance3D) -> void:
	if not player.local:
		roll_left = maxf(0.0, roll_left - delta)
		var aim := angle_difference(_yaw, player.yaw)
		bank = lerpf(bank, clampf(-aim * 4.0, -0.46, 0.46), 1.0 - exp(-delta * 8.0))
		_yaw = player.yaw
	if DisplayServer.get_name() == "headless":
		return
	var bits := flags() & (DiveGear.WEAR_BITS | DiveGear.FILLED | DiveGear.LIT)
	if bits != _suit_bits:
		_suit_bits = bits
		critter.dress_dive(bits)
		if shadow != null:
			shadow.dress_dive(bits)
	if _picture == null:
		_picture = DiveView.new()
		_picture.player = player
		player.add_child(_picture)
	_picture.sync(delta, tool)
