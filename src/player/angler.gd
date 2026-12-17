class_name Angler
extends Node
## Casting, waiting, hooking and fighting a fish. Runs only for the owner;
## the fish themselves are real ones from the Shoal.

signal message(text: String)

enum State { IDLE, CHARGE, FLY, WAIT, FIGHT }

const FLY_GRAVITY := 14.0
const BITE_WINDOW := 1.1
const PRISM_IDLE := Color("72ddd6")

var player: Player
var state := State.IDLE
var power := 0.0
var set_depth := 4.0         # how deep the hook should hang
var want_glow := false
var cast_rod := Rods.FIRST
var _rod: Dictionary = Rods.LIST[Rods.FIRST]
var _sense_left := 0.0
var _hummed := false

# Fight
var fish := -1
var species := 0
var weight := 0.0
var surging := false
var followed := false        # something big is after the fish
var line_out := 0.0
var _charge_time := 0.0
var _speed := Vector3.ZERO
var _bite_left := 0.0
var _phase_left := 0.0
var _surge_length := 2.0
var _warned := false
var _drift := 0.0
var _clock := 0.0
var _click := 0.0
var _asked_to_land := false
var _hook_drop := 0.0
var _bottom := 0.0
var _bottom_for := INF
var _tapped_on := false          # with tap to reel
var in_two := false              # our fish has come apart just now
var _caved := false
var _entry := Vector3.ZERO
var _was := Vector3.ZERO
var pool: Variant = null      # middle of the moon pool we're fishing through, if any


func _shoal() -> Shoal:
	return player.world.shoal


func cancel() -> void:
	if state == State.FIGHT and fish >= 0:
		_shoal().request_release.rpc_id(1, fish)
	_reset()


func _reset() -> void:
	state = State.IDLE
	fish = -1
	followed = false
	surging = false
	_bite_left = 0.0
	_asked_to_land = false
	pool = null
	player.line = Player.Line.NONE
	player.view_rod.prism_light(PRISM_IDLE)
	player.tension = 0.0
	power = 0.0


func max_depth() -> float:
	return Save.line_length()


func _physics_process(delta: float) -> void:
	_clock += delta
	if not player.can_fish_aboard():
		if state != State.IDLE:
			cancel()
		return
	if player.frozen or player.asleep or player.held != "rod" or not player.held_item.is_empty():
		return
	if Controls.tapped("bait") and state == State.IDLE and not player.swimming:
		if Save.glow_bait > 0 or want_glow:
			want_glow = not want_glow
			Sfx.play("click", -6.0)
		else:
			message.emit("No glow bait. It grows on the sea floor")
	if Save.glow_bait <= 0 and state == State.IDLE:
		want_glow = false
	player.glow_bait = want_glow
	if state == State.WAIT and Controls.tapped("line_down"):
		set_depth += 1.0 if set_depth < 20.0 else 2.0
		Sfx.play("tick", -16.0)
	if state == State.WAIT and Controls.tapped("line_up"):
		set_depth -= 1.0 if set_depth <= 20.0 else 2.0
		Sfx.play("tick", -16.0, 1.2)
	set_depth = clampf(set_depth, 1.0, max_depth())
	match state:
		State.IDLE:
			if not player.swimming and not player.climbing and Controls.tapped("reel"):
				state = State.CHARGE
				_charge_time = 0.0
		State.CHARGE:
			_charge(delta)
		State.FLY:
			_fly(delta)
		State.WAIT:
			_wait(delta)
		State.FIGHT:
			_fight(delta)


func _charge(delta: float) -> void:
	_charge_time += delta
	power = 0.5 - 0.5 * cos(_charge_time * 2.6)
	if Controls.held("reel"):
		return
	if Controls.menu_open:
		_reset()
		return
	var ahead := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
	cast_rod = Save.rod
	_rod = Rods.LIST[cast_rod]
	_sense_left = 0.0
	_hummed = false
	# Looking down drops the line short, for pools and for fishing off a ledge.
	var short := clampf(remap(player.pitch, -0.45, -1.2, 1.0, 0.1), 0.1, 1.0)
	_speed = (ahead * 0.83 * float(_rod.cast) + Vector3.UP * 0.55) * lerpf(6.0, 19.5, power) * short
	player.bobber = player.rod_tip()
	player.hook = player.bobber
	player.line = Player.Line.OUT
	state = State.FLY
	Sfx.play("cast", -6.0)


func _fly(delta: float) -> void:
	_speed.y -= FLY_GRAVITY * delta
	var from := player.bobber
	player.bobber += _speed * delta
	player.hook = player.bobber
	var b := player.bobber
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, b, player.collision_mask))
	if not hit.is_empty() and player.world.base.pool_at(hit.position) == null:
		_reset()
		message.emit("It hit something" if player.world.sheltered(player.eye()) else "That's land")
		return
	var ground := player.world.ground_at(b + Vector3(0, 0.4, 0))
	if b.y < ground:
		_reset()
		message.emit("That's land")
		return
	var level := player.world.base.water_level(b)
	if b.y <= level:
		pool = player.world.base.pool_at(b)
		if level - ground < 0.7:
			_reset()
			message.emit("Too shallow")
			return
		state = State.WAIT
		_hook_drop = 0.0
		Sfx.play_at("plop", b, 0.0)


func _wait(delta: float) -> void:
	var b := player.bobber
	b.y = _surface(b)
	player.bobber = b
	if _bottom_for != b.x + b.z:
		_bottom_for = b.x + b.z
		_bottom = player.world.ground_at(b - Vector3(0, 0.5, 0))
	var room := maxf(0.5, b.y - _bottom - 0.5)
	_hook_drop = move_toward(_hook_drop, minf(set_depth, room), delta * (7.0 if set_depth > _hook_drop else 10.0))
	player.hook = Vector3(b.x, minf(b.y, 0.0) - _hook_drop, b.z)
	_sense(delta)
	if _bite_left > 0.0:
		_bite_left -= delta
		if _bite_left <= 0.0:
			player.line = Player.Line.OUT
			message.emit("It got away")
	if Controls.tapped("reel"):
		if _bite_left > 0.0 and fish >= 0:
			_shoal().request_hook.rpc_id(1, fish)
			_begin_fight()
		else:
			Sfx.play("reel", -8.0)
			_reset()
	elif player.global_position.distance_to(b) > 45.0:
		_reset()


func _sense(delta: float) -> void:
	var special: String = _rod.get("special", "")
	if special != "prism" and (special != "hum" or _hummed):
		return
	_sense_left -= delta
	if _sense_left > 0.0 or _bite_left > 0.0:
		return
	_sense_left = 0.5
	var nearest := 49.0
	var color := PRISM_IDLE
	for view: FishView in _shoal().views.values():
		var d := player.hook.distance_squared_to(view.position)
		if special == "hum" and view.weight >= Rods.BIG_FISH and d < 144.0:
			_hummed = true
			Sfx.play("song", -19.0, 0.85)
			message.emit("Your rod hums. A big fish is near")
			return
		if special == "prism" and d < nearest:
			var s := FishDB.get_species(view.species)
			if s.has("shine"):
				color = s.shine
				nearest = d
	if special == "prism":
		player.view_rod.prism_light(color)


## The water the float sits on: the sea, a cave pool or a moon pool.
func _surface(at: Vector3) -> float:
	if pool != null:
		return pool.y
	var line := player.world.caves.air_line(at)
	return Ocean.height(at.x, at.z) if is_nan(line) else line


func nibble() -> void:
	if state != State.WAIT:
		return
	player.bobber.y -= 0.12
	player.kick.x -= 0.012
	Sfx.play_at("tick", player.bobber, 2.0, 0.8)


func bite(id: int, kind: int, kilos: float) -> void:
	if state != State.WAIT:
		return
	fish = id
	species = kind
	weight = kilos
	_bite_left = minf(2.6, BITE_WINDOW * float(_rod.give) * [2.0, 1.0, 0.8][Settings.now.fishing])
	if _rod.get("special", "") == "prism":
		player.view_rod.prism_light(FishDB.get_species(kind).get("shine", PRISM_IDLE))
	player.line = Player.Line.BITE
	player.kick.x -= 0.05
	Sfx.play("bite", -2.0)


func _begin_fight() -> void:
	state = State.FIGHT
	_tapped_on = false
	_entry = player.bobber
	_was = player.hook
	_caved = player.world.caves.is_inside(player.hook) and pool == null
	player.line = Player.Line.FIGHT
	player.tension = 0.3
	_bite_left = 0.0
	_drift = randf() * TAU
	_surge_length = 0.9 + 0.7 * float(FishDB.get_species(species).strength)
	surging = false
	_warned = false
	_phase_left = randf_range(0.8, 1.6)
	if want_glow:
		Save.change_bait(-1)
	Sfx.play("splash", -8.0)


func surfacing_point() -> Vector3:
	## Where a tired fish ends up: on the surface under the rod tip, or in the pool.
	if pool != null:
		return pool
	var ahead := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
	var p := player.global_position + ahead * 2.6
	if player.world.cover_at(player.bobber) > 0.0 or _caved:
		# Indoors: bring it to where the float went in, there's rock all around.
		return _entry - Vector3(0, 0.3, 0)
	p.y = Ocean.height(p.x, p.z) - 0.3
	return p


func _fight(delta: float) -> void:
	var s := FishDB.get_species(species)
	var strength: float = s.strength
	if not Settings.now.reel_tap:
		_tapped_on = false
	elif Controls.tapped("reel"):
		_tapped_on = not _tapped_on
	var reeling: bool = (_tapped_on and not Controls.menu_open) if Settings.now.reel_tap else Controls.held("reel")
	var goal := surfacing_point()
	var to_me := goal - player.hook
	line_out = to_me.length()

	if followed:
		# The fish is scared too: no more fighting, it bolts for the top with you.
		surging = false
		_warned = false
		_phase_left = 1.0
	else:
		_phase_left -= delta
	var give: float = _rod.give
	if not surging and not _warned and _phase_left < 0.4 * give:
		# A jerk just before the run, so a quick player can let go in time.
		_warned = true
		player.kick += Vector2(-0.03 - 0.02 * strength, randf_range(-0.02, 0.02))
		Sfx.play("creak", -4.0, 1.2 - 0.15 * strength)
	if _phase_left <= 0.0:
		surging = not surging
		_warned = false
		if surging:
			_phase_left = _surge_length * randf_range(0.8, 1.2)
			_drift += randf_range(-1.2, 1.2)
		else:
			_surge_length = maxf(0.5, _surge_length * 0.88)
			_phase_left = randf_range(1.5, 2.6)

	var away := Vector3(-to_me.x, 0, -to_me.z).normalized()
	if away == Vector3.ZERO:
		away = Vector3.FORWARD
	away = (away + away.cross(Vector3.UP) * sin(_clock * 0.9 + _drift) * 0.8 + Vector3.DOWN * 0.55).normalized()
	var pull := 0.0
	var reel: float = _rod.reel
	if _rod.get("special", "") == "small" and weight <= Rods.SMALL_FISH:
		reel *= 1.32
	if followed and reeling:
		player.hook += to_me.normalized() * (7.4 - strength * 0.7) * reel * (1.15 if Save.tools.has("turned_rod") else 1.0) * delta
		pull = 0.13 + 0.05 * strength
	elif surging:
		player.hook += away * float(s.speed) * (1.5 + strength * 0.4) * (0.3 if reeling else 1.0) * delta
		pull = 0.42 + 0.3 * strength if reeling else -0.18
	elif reeling:
		player.hook += to_me.normalized() * (5.6 - strength * 0.7) * reel * (1.33 if Save.tools.has("turned_rod") else 1.0) * delta
		player.tension = move_toward(player.tension, (0.22 + 0.12 * strength) / float(_rod.hold), 0.4 * delta)
	else:
		player.hook += away * float(s.speed) * 0.25 * delta
		pull = -0.5
	if line_out > max_depth() + 28.0:
		pull = maxf(pull, 0.35)     # no more line to give
	if pull > 0.0:
		pull *= [0.6, 1.0, 1.25][Settings.now.fishing]
	if pull > 0.0 and Save.buffs.has("grip"):
		pull *= 0.65
	pull *= give if pull < 0.0 else 1.0 / float(_rod.hold)
	player.tension = clampf(player.tension + pull * delta, 0.05, 1.2)
	player.bobber = player.hook

	_click -= delta
	if reeling and _click <= 0.0:
		_click = (0.16 if surging else 0.085) / reel
		Sfx.play("reel", -16.0, 0.8 + player.tension * 0.5)
	if player.tension > 0.7:
		player.shake = maxf(player.shake, (player.tension - 0.6) * 0.9)
	if followed:
		player.shake = maxf(player.shake, 0.35 + 0.2 * sin(_clock * 9.0))

	var top: float = pool.y if pool != null else _surface(player.hook) - 0.3
	if _caved:
		# The fish can't swim through walls.
		if player.world.caves.value(player.hook) > -0.3:
			player.hook = _was
		player.hook.y = minf(player.hook.y, top)
	else:
		var ground := player.world.terrain.height(player.hook.x, player.hook.z) + 0.4
		player.hook.y = clampf(player.hook.y, ground, maxf(ground, top))
	_was = player.hook

	if player.tension >= 1.0:
		Sfx.play("snap")
		player.kick.x += 0.12
		message.emit("The line snapped")
		cancel()
	elif player.swimming:
		cancel()
	elif line_out < 1.6 and not _asked_to_land:
		_asked_to_land = true
		_shoal().request_land.rpc_id(1, fish)


func landed() -> void:
	Sfx.play("splash", -4.0)
	_reset()


func stolen() -> void:
	player.shake = 1.4
	player.kick = Vector2(-0.35, 0.12)
	Sfx.play("snap", 2.0, 0.7)
	_reset()


func lost() -> void:
	## The host says this fish is no longer ours.
	if state == State.FIGHT:
		message.emit("It slipped the hook")
		_reset()
	elif state == State.WAIT:
		_bite_left = 0.0
		fish = -1
		player.line = Player.Line.OUT
