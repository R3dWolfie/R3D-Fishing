class_name Lurker
extends Node3D
## The thing in the trench. It follows deep fish up the line, and it does not
## like swimmers. The host decides what it does; everyone draws the body.

signal bit_me()
signal roared()

enum Mode { PATROL, STALK_FISH, WARN, CHARGE, LEAVE }

const PARTS := 17
const GAP := 1.05
const FISH_MIN_DEPTH := 20.0     # hooked shallower than this is left alone
const FISH_GIVE_UP := 10.0       # fish reeled above this depth is safe
const RISE_SPEED := 7.6          # a good angler can just about outrun this
const LUNGE_SPEED := 10.0
const DIVER_MIN_DEPTH := 24.0
const DIVER_NIGHT_DEPTH := 14.0
const SIGHT := 15.0
const SIGHT_LIT := 27.0          # it sees lamps from much further
const CHARGE_SPEED := 7.1        # faster than a swimmer, but it gets bored
const CHARGE_TIME := Vector2(6.0, 9.5)

var world: World
var mode := Mode.PATROL
var head := Vector3(0, -54, -105)
var heading := Vector3.RIGHT
var awake := 0.0                 # how lit up it is, 0..1
var net_head := head
var _speed := 0.0
var _loop := 0.0
var _target_fish := -1
var _target_peer := 0
var _timer := 0.0
var _delay := 0.0
var _calm := 20.0                # seconds before it bothers anyone again
var _odds := 0.4
var _snap_left := 0.0
var _parts: Array[Node3D] = []
var _jaw: Node3D
var _eye_light := OmniLight3D.new()
var _mats: Array[ShaderMaterial] = []
var _rumble := 0.0


func _ready() -> void:
	for i in PARTS:
		var part := Node3D.new()
		add_child(part)
		_parts.append(part)
		part.position = head - heading * GAP * i
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/lowpoly.gdshader")
		_mats.append(mat)
		if i == 0:
			_build_head(part, mat)
		else:
			_build_part(part, mat, i)


func _mesh(kit: MeshKit, mat: Material, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.material_override = mat
	parent.add_child(mi)


func _build_head(part: Node3D, mat: Material) -> void:
	var skin := Color("a9a3b0")
	var dark := Color("4a3f57")
	var kit := MeshKit.new()
	kit.loft([[-2.3, 0.22, 0.5, 0.1], [-1.5, 0.5, 0.85, 0.2], [-0.5, 0.8, 1.0, 0.25], [0.6, 0.85, 0.85, 0.1]], 8, skin, dark)
	for i in 7:
		var a := -0.9 + i * 0.3
		var p := Vector3(sin(a) * 0.72, 0.05, -1.45 - cos(a) * 0.75)
		kit.rod(p, p + Vector3(0, -0.5 - 0.15 * (i % 2), -0.08), 0.07, 0.01, 4, Color("efe9d2"))
	# Blind, but a row of little lights where eyes should be.
	for s: float in [-1.0, 1.0]:
		for i in 4:
			kit.box(Vector3((0.62 + i * 0.1) * s, 0.55 - i * 0.02, -1.5 + i * 0.36), Vector3(0.14, 0.14, 0.14), MeshKit.glow(Color("ff6f4d"), 1.0))
	_mesh(kit, mat, part)
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.2, 0.0)
	part.add_child(_jaw)
	var low := MeshKit.new()
	low.loft([[-2.2, 0.1, 0.4, 0], [-1.3, 0.2, 0.72, -0.08], [0.1, 0.35, 0.8, -0.1]], 7, dark, skin)
	for i in 6:
		var a := -0.8 + i * 0.32
		var p := Vector3(sin(a) * 0.6, 0.05, -1.35 - cos(a) * 0.75)
		low.rod(p, p + Vector3(0, 0.5, -0.05), 0.06, 0.01, 4, Color("efe9d2"))
	_mesh(low, mat, _jaw)
	_eye_light.light_color = Color("ff7a55")
	_eye_light.omni_range = 12.0
	_eye_light.position = Vector3(0, 0.6, -2.4)
	part.add_child(_eye_light)


func _build_part(part: Node3D, mat: Material, i: int) -> void:
	var t := float(i) / PARTS
	var r := lerpf(0.95, 0.12, pow(t, 1.4))
	var r2 := lerpf(0.95, 0.12, pow((i + 1.0) / PARTS, 1.4))
	var skin := Color("a9a3b0") if i % 2 else Color("948c9f")
	var kit := MeshKit.new()
	kit.loft([[-0.62, r, r * 0.85, 0], [0.62, r2, r2 * 0.85, 0]], 8, skin, Color("4a3f57"))
	kit.fin(Vector3(0, r * 0.9, -0.5), Vector3(0, r * 0.9 + 0.75 * (1.0 - t * 0.6), 0.35), Vector3(0, r2 * 0.9, 0.55), Color("6b4a66"))
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(r * 0.84 * s, 0.1, 0), Vector3(0.12, 0.16, 0.26), MeshKit.glow(Color("ff8a4a"), 1.0))
	if i == PARTS - 1:
		kit.fin(Vector3(0, 0, 0.5), Vector3(0, 1.1, 2.2), Vector3(0, -1.1, 2.2), Color("6b4a66"))
	_mesh(kit, mat, part)


func reset() -> void:
	mode = Mode.PATROL
	_calm = 20.0
	_odds = 0.4
	_target_fish = -1


## Host: a fish was just hooked. Maybe it noticed.
func on_fish_hooked(_peer: int, id: int, depth: float) -> void:
	if depth < FISH_MIN_DEPTH or mode != Mode.PATROL or world.caves.is_inside(world.shoal.fish[id].pos):
		return
	if randf() > _odds:
		_odds += 0.25
		return
	_odds = 0.2
	_target_fish = id
	_delay = randf_range(1.5, 4.0)
	mode = Mode.STALK_FISH


func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	_calm -= delta
	_timer -= delta
	match mode:
		Mode.PATROL:
			_loop += delta * 0.05
			var goal := Vector3(sin(_loop * 2.0) * 62.0, -53.0 + sin(_loop * 5.0) * 4.0, -105.0 + cos(_loop * 3.0) * 13.0)
			_go(goal, 3.2, delta)
			if _calm <= 0.0:
				_look_for_divers()
		Mode.STALK_FISH:
			_stalk(delta)
		Mode.WARN, Mode.CHARGE:
			_hunt(delta)
		Mode.LEAVE:
			_go(Vector3(signf(head.x + 0.1) * 55.0, -56.0, -108.0), 8.0, delta)
			if _timer <= 0.0:
				mode = Mode.PATROL
	_snap_left -= delta
	if _snap_left <= 0.0:
		_snap_left = 0.066
		_state.rpc(head, heading, mode)


func _go(goal: Vector3, speed: float, delta: float) -> void:
	var to := goal - head
	if to.length() > 0.2:
		heading = heading.slerp(to.normalized(), 1.0 - exp(-2.2 * delta)).normalized()
	_speed = lerpf(_speed, speed, 1.0 - exp(-1.8 * delta))
	head += heading * _speed * delta
	var ground := world.terrain.height(head.x, head.z) + 1.6
	head.y = maxf(head.y, ground)
	head.y = minf(head.y, -4.0)


func _leave(for_seconds: float) -> void:
	if mode == Mode.STALK_FISH:
		world.shoal.set_followed(_target_fish, false)
	mode = Mode.LEAVE
	_target_fish = -1
	_timer = for_seconds
	_calm = for_seconds + randf_range(12.0, 25.0)


func _stalk(delta: float) -> void:
	var f: Shoal.Fish = world.shoal.fish.get(_target_fish)
	if f == null or f.mode != Shoal.Mode.HOOKED or f.pos.y > -FISH_GIVE_UP:
		_leave(8.0)
		return
	if _delay > 0.0:
		_delay -= delta
		_go(f.pos - Vector3(0, 12, 0), 5.0, delta)
		if _delay <= 0.0:
			world.shoal.set_followed(_target_fish, true)
			_roar.rpc(0.7)
		return
	var d := head.distance_to(f.pos)
	heading = heading.slerp((f.pos - head).normalized(), 1.0 - exp(-5.0 * delta)).normalized()
	_go(f.pos, RISE_SPEED if d > 5.0 else LUNGE_SPEED, delta)
	if d < 2.4:
		world.shoal.eat(_target_fish)
		_bite_sound.rpc()
		_leave(14.0)


func _look_for_divers() -> void:
	for p: Player in world.players.values():
		var depth := -p.global_position.y
		if p.swimming and not world.sheltered(p.eye()) and depth > shallowest() and head.distance_to(p.global_position) < (SIGHT_LIT if p.lamp else SIGHT):
			_target_peer = p.id
			mode = Mode.WARN
			_timer = 1.8
			_roar.rpc(1.0)
			return


## It follows the dark: at night it hunts closer to the surface.
func shallowest() -> float:
	return DIVER_NIGHT_DEPTH if Clock.is_night() else DIVER_MIN_DEPTH


func _hunt(delta: float) -> void:
	var p: Player = world.players.get(_target_peer)
	if p == null or not p.swimming or world.sheltered(p.eye()) or p.global_position.y > -shallowest() + 8.0:
		_leave(10.0)
		return
	var at := p.eye()
	if mode == Mode.WARN:
		# Circles to face you first. That's your moment to turn around.
		_go(at, 1.6, delta)
		if _timer <= 0.0:
			mode = Mode.CHARGE
			_timer = randf_range(CHARGE_TIME.x, CHARGE_TIME.y)
		return
	_go(at, CHARGE_SPEED, delta)
	if head.distance_to(at) < 2.3:
		_bite_player.rpc_id(_target_peer)
		_bite_sound.rpc()
		_leave(18.0)
	elif _timer <= 0.0:
		_leave(12.0)


@rpc("authority", "unreliable_ordered", "call_local")
func _state(at: Vector3, toward: Vector3, what: int) -> void:
	net_head = at
	heading = toward
	mode = what as Mode


@rpc("authority", "reliable", "call_local")
func _roar(strength: float) -> void:
	Sfx.play_at("roar", net_head, 8.0 * strength, 1.1 - 0.15 * strength, 90.0)
	roared.emit()


@rpc("authority", "reliable", "call_local")
func _bite_sound() -> void:
	Sfx.play_at("chomp", net_head, 6.0, 1.0, 60.0)


@rpc("authority", "reliable", "call_local")
func _bite_player() -> void:
	bit_me.emit()


func _process(delta: float) -> void:
	var hunting := mode in [Mode.STALK_FISH, Mode.WARN, Mode.CHARGE]
	awake = move_toward(awake, 1.0 if hunting else 0.12, delta * (1.2 if hunting else 0.3))
	var h := _parts[0]
	h.position = h.position.lerp(net_head, 1.0 - exp(-12.0 * delta))
	if heading.length() > 0.1 and absf(heading.y) < 0.99:
		h.basis = h.basis.orthonormalized().slerp(Basis.looking_at(heading), 1.0 - exp(-6.0 * delta))
	var t := Time.get_ticks_msec() * 0.001
	for i in range(1, PARTS):
		var lead := _parts[i - 1].position
		if i == 1:
			lead += h.basis.z * 0.05
		var part := _parts[i]
		var off := part.position - lead
		# A slow ripple runs down the body so it never looks like a stick.
		off += h.basis.x * sin(t * 2.2 - i * 0.55) * 0.02 * i * minf(delta * 60.0, 2.0)
		if off.length() < 0.01:
			off = Vector3.BACK
		part.position = lead + off.normalized() * GAP
		var dir := (lead - part.position).normalized()
		if absf(dir.y) < 0.99:
			part.basis = Basis.looking_at(dir)
	var gape := 0.0
	if mode == Mode.CHARGE or mode == Mode.STALK_FISH:
		gape = 0.75
	elif mode == Mode.WARN:
		gape = 0.4 + 0.15 * sin(t * 7.0)
	_jaw.rotation.x = lerp_angle(_jaw.rotation.x, -gape, 1.0 - exp(-5.0 * delta))
	for i in PARTS:
		var pulse := 0.65 + 0.35 * sin(t * 5.0 - i * 0.7)
		_mats[i].set_shader_parameter("glow_strength", 0.4 + 7.0 * awake * pulse)
	_eye_light.light_energy = 3.0 * awake
