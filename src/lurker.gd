class_name Lurker
extends Node3D
## The big one in the trench. Normally it's a friend: it keeps divers company,
## gives them air, and pays for the fish it takes. With the "scary" rule on it
## hunts instead. The host decides what it does; everyone draws the body.

signal bit_me()
signal roared()
signal met()

enum Mode { PATROL, STALK_FISH, WARN, CHARGE, LEAVE, VISIT }

const NAME := "the big one"        # what every line calls it, until it has a name of its own
const COMPANY := 11.0            # this close to a friendly one, you can breathe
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
var _body := LittleBody.new()
var _met := false
var _eye_light := OmniLight3D.new()


func _ready() -> void:
	add_child(_body)
	_body.setup("deep", 4.0)
	_body.position = head
	_body.straighten()
	_eye_light.light_color = Color("ff7a55")
	_eye_light.omni_range = 12.0
	_eye_light.position = Vector3(0, 1.4, -4.4)
	_eye_light.light_cull_mask = ~LittleBody.LAYER
	for mi: VisualInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		mi.layers = LittleBody.LAYER
	_body.add_child(_eye_light)


## The name where a line begins with it.
static func name_first() -> String:
	return NAME.left(1).to_upper() + NAME.substr(1)


## Friend or not, it's the same animal in a different light.
func _dress() -> void:
	var scary := Rules.on("scary")
	_body.fierce = 1.0 if scary else 0.0
	_body.flare = 1.0 if scary else 0.8
	_eye_light.light_color = Color("ff7a55") if scary else Color("ffe2a8")
	_eye_light.omni_range = 12.0 if scary else 17.0


func on_rules() -> void:
	_dress()
	if multiplayer.is_server() and not Rules.on("scary") and mode in [Mode.WARN, Mode.CHARGE]:
		_leave(8.0)                # friends don't finish a charge


func reset() -> void:
	mode = Mode.PATROL
	_calm = 20.0
	_odds = 0.4
	_met = false
	_target_fish = -1
	_dress()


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
		Mode.VISIT:
			_visit(delta)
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
		var peer: int = f.peer
		world.shoal.eat(_target_fish)
		if Rules.on("scary"):
			_bite_sound.rpc()
		else:
			world.base._give.rpc_id(peer, [{"glow_bait": 3}, {"crystal": 1}, {"copper": 2}, {"scrap": 1, "glow_bait": 1}].pick_random())
		_leave(14.0)


## Swims rings around someone for a while, lighting the place up.
func _visit(delta: float) -> void:
	var p: Player = world.players.get(_target_peer)
	if p == null or not p.swimming or world.sheltered(p.eye()) or p.global_position.y > -6.0 or _timer <= 0.0:
		_leave(6.0)
		return
	_loop += delta * 0.42
	var ring := Vector3(cos(_loop * 1.5) * 6.5, sin(_loop * 0.9) * 1.6 - 0.5, sin(_loop * 1.5) * 6.5)
	var at := p.eye() + ring
	_go(at, clampf(head.distance_to(at) * 1.3, 3.0, 8.0), delta)


func _look_for_divers() -> void:
	if not Rules.on("scary"):
		for p: Player in world.players.values():
			if p.swimming and not world.sheltered(p.eye()) and -p.global_position.y > 12.0 and head.distance_to(p.global_position) < 40.0:
				_target_peer = p.id
				mode = Mode.VISIT
				_timer = randf_range(45.0, 80.0)
				_roar.rpc(0.5)
				_meet.rpc_id(p.id)
				return
		return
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
	if Rules.on("scary"):
		Sfx.play_at("roar", net_head, 8.0 * strength, 1.1 - 0.15 * strength, 90.0)
	else:
		Sfx.play_at("song", net_head, 3.0, randf_range(0.92, 1.08), 90.0)
		return
	roared.emit()


@rpc("authority", "reliable", "call_local")
func _meet() -> void:
	if not _met:
		_met = true
		met.emit()


@rpc("authority", "reliable", "call_local")
func _bite_sound() -> void:
	Sfx.play_at("chomp", net_head, 6.0, 1.0, 60.0)


@rpc("authority", "reliable", "call_local")
func _bite_player() -> void:
	bit_me.emit()


func _process(delta: float) -> void:
	var scary := Rules.on("scary")
	var hunting := mode in [Mode.STALK_FISH, Mode.WARN, Mode.CHARGE, Mode.VISIT]
	awake = move_toward(awake, 1.0 if hunting else (0.12 if scary else 0.45), delta * (1.2 if hunting else 0.3))
	_body.position = _body.position.lerp(net_head, 1.0 - exp(-12.0 * delta))
	if heading.length() > 0.1 and absf(heading.y) < 0.99:
		_body.basis = _body.basis.orthonormalized().slerp(Basis.looking_at(heading), 1.0 - exp(-6.0 * delta))
	_body.follow(delta)
	var gape := 0.0
	if mode == Mode.CHARGE or mode == Mode.STALK_FISH:
		gape = 1.0
	elif mode == Mode.WARN:
		gape = 0.5 + 0.2 * sin(Time.get_ticks_msec() * 0.007)
	_body.gape = lerpf(_body.gape, gape, 1.0 - exp(-5.0 * delta))
	_body.awake = (0.35 + 1.3 * awake) if scary else 0.25 + 0.9 * awake
	_body.ember = (0.04 + 0.05 * awake) if scary else 0.14 + 0.20 * awake
	_body.pace = 0.75 if mode in [Mode.STALK_FISH, Mode.CHARGE] else 0.35
	_body.purring = move_toward(_body.purring, 1.0 if mode == Mode.VISIT and not scary else 0.0, delta * 0.4)
	_eye_light.light_energy = 3.0 * awake


## Friendly company means air: it breathes out a stream of bubbles.
func gives_air(at: Vector3) -> bool:
	return not Rules.on("scary") and net_head.distance_to(at) < COMPANY
