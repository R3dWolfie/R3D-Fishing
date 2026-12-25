class_name FishFight
## The fish's motion and the bend of the line share one simulation.

enum Move { REST, RUN, LEFT, RIGHT, DIVE, SULK, CIRCLE, SHAKE, JUMP, LAST_RUN, NET }

const CLEAN_MARK := 0.84
const CLICKS := 7
const START_DRAG := 3
const LONGEST_PASS := 3.5

var move := Move.REST
var phase_left := 0.0
var duration := 0.0
var elapsed := 0.0
var stamina := 1.0
var tension := 0.28
var lift := 0.0
var direction := Vector3.ZERO
var drift := Vector3.ZERO
var paying := false
var pumping := false
var snapped := false
var clean := true
var passes := 0
var drag := START_DRAG
const LITTLE := 0.8              # up to here a fish is no trouble at the net
var power := 1.0
var mode := 1
var help := 0                    # friends holding on to us
var trick: FishTrick             # what only this kind does (BayTricks), or null
var leaves := ""                 # said when it has had enough of us and goes home
var post := Vector3.INF           # what our line is once round, see HeavyPull
var strain := 0.0                # 1 when that has had enough
var dizzy := 0.0                 # seconds it lets itself be pulled along, after its trick went wrong
var _energy := 10.0
var _speed := 2.0
var _flex := 1.0
var _hold := 1.0
var _reel := 1.0
var _damping := 0.0
var _net := 3.2
var _hurt := 0.0
var _pump := 0.0
var _heave := 0.0                # seconds left of a heave together
var _side := 1.0
var _last_from := Vector3.ZERO
var _habits: Array = []
var _rng := RandomNumberGenerator.new()


func begin(species: int, weight: float, id: int, rod: Dictionary, setting: int) -> void:
	var spec := FishDB.get_species(species)
	var size_of_fish := clampf(inverse_lerp(float(spec.weight.x), float(spec.weight.y), weight), 0.0, 1.0) if spec.weight.y > spec.weight.x else 0.5
	_rng.seed = id * 17233 + roundi(weight * 100.0) * 263
	mode = setting
	power = clampf(float(spec.get("strength", 0.7)), 0.15, 4.0) * lerpf(0.81, 1.18, size_of_fish)
	_energy = (4.7 + 15.5 * pow(power, 1.72)) * float(spec.get("stamina", 1.0)) * [0.67, 1.0, 1.14][mode]
	_speed = clampf(float(spec.get("speed", 2.0)), 0.75, 6.0)
	for habit: String in spec.get("habits", ["run", "left", "right", "dive", "shake", "circle"]):
		var key := habit.to_upper()
		if Move.has(key) and int(Move[key]) < Move.LAST_RUN:
			_habits.append(Move[key])
	_flex = float(rod.get("give", 1.0))
	_hold = float(rod.get("hold", 1.0)) * (1.0 + (Save.gear_value("strength") - 100.0) * 0.0065)
	if Save.buffs.has("grip"):
		_hold *= 1.2
	_reel = float(rod.get("reel", 1.0)) * Save.gear_value("reel") * 0.01
	if Save.tools.has("turned_rod"):
		_reel *= 1.2
	if rod.get("special", "") == "small" and weight <= Rods.SMALL_FISH:
		_reel *= float(Rods.ALSO.small[1])
	_damping = Save.gear_value("drag") * 0.01
	_net = Save.gear_value("net")
	_side = -1.0 if _rng.randf() < 0.5 else 1.0
	trick = BayTricks.make(str(spec.get("trick", spec.get("id", ""))))
	if trick != null:
		trick.begin(id, size_of_fish, mode)
		_energy *= float(BayTricks.BREATH.get(trick.kind, 1.0))
	_set_move(Move.REST, lerpf(0.65, 1.3, clampf(power * 0.5, 0.0, 1.0)))


func _set_move(next: Move, seconds: float) -> void:
	move = next
	duration = seconds
	phase_left = seconds


## A breather, and the line stops where it is.
func rest(seconds: float) -> void:
	_set_move(Move.REST, seconds)
	drift = Vector3.ZERO


## A little fish needs nothing but reeling: no brake to set, no rod to lift, and nothing on the screen about them.
func easy() -> bool:
	return mode == 0 or power < LITTLE


## How fast our rod winds, 1 for a plain one.
func reel_speed() -> float:
	return _reel


func _next(depth: float, bottom_gap: float) -> void:
	if move != Move.REST and _rng.randf() < (0.65 if power < 0.65 else 0.38):
		_set_move(Move.REST, _rng.randf_range(1.0, 2.5))
		return
	var next: int = _habits[_rng.randi_range(0, _habits.size() - 1)] if not _habits.is_empty() else Move.RUN
	if next == Move.JUMP and depth > 6.0:
		next = Move.CIRCLE if depth < 18.0 else Move.RUN
	if next == Move.SULK and bottom_gap > 5.0:
		next = Move.DIVE
	if next == move:
		next = Move.RIGHT if next == Move.LEFT else Move.LEFT
	match next:
		Move.JUMP: _set_move(Move.JUMP, maxf(1.2, depth / 3.4 + 0.95))
		Move.SHAKE: _set_move(Move.SHAKE, _rng.randf_range(0.85, 1.55))
		Move.SULK: _set_move(Move.SULK, _rng.randf_range(2.5, 4.6))
		_: _set_move(next as Move, _rng.randf_range(1.5, 3.5) * (0.72 if power < 0.6 else 1.0))


## It lets itself be scooped now, whatever breath it has left.
func give_up(at: Vector3, away: Vector3) -> void:
	stamina = 0.0
	direction = away
	_last_from = at
	passes = maxi(passes, 1)
	_set_move(Move.NET, LONGEST_PASS)


## A friend who holds on pulls with us for a moment: line comes in, and the rod bends harder.
## With more of them at the same moment it does more.
func heave(many := 1) -> void:
	if move < Move.LAST_RUN:
		_heave = 0.5
		stamina = maxf(0.0, stamina - 0.012 * clampi(many, 1, 3))


func working_drag() -> float:
	# The last click has a firmer spring. The first always lets the fish run.
	var base: float = [0.10, 0.20, 0.33, 0.47, 0.61, 0.76, 0.94][drag]
	var fine: float = [0.10, 0.27, 0.38, 0.48, 0.57, 0.69, 0.94][drag]
	return lerpf(base, fine, _damping / 0.42)


## What pulls on the line, felt through the rod. Too much of it for too long and it snaps.
func bear(load: float, delta: float) -> void:
	# Give in the rod and drag washers take the edge off sudden changes.
	var response := (4.4 if load > tension else 6.6) / maxf(0.55, _flex + _damping * 1.55)
	tension = lerpf(tension, clampf(load, 0.07, 1.25), 1.0 - exp(-delta * response))
	if tension > CLEAN_MARK:
		clean = false
	var danger := smoothstep(0.925, 1.15, tension)
	_hurt = maxf(0.0, _hurt + delta * (danger - (0.38 if tension < 0.84 else 0.0)))
	snapped = _hurt > (1.06 if mode == 2 else 1.48)


## The post has it. Nothing comes in and nothing goes out, it swings to and fro on the end of it
## and tires itself, and our paws have a rest.
func _on_a_post(delta: float, at: Vector3, top: float) -> Vector3:
	strain += delta / HeavyPull.HOLDS * lerpf(0.75, 1.15, stamina)
	bear(0.22 + 0.05 * sin(elapsed * 2.6), delta)
	_hurt = maxf(0.0, _hurt - delta * 0.4)
	stamina = maxf(0.0, stamina - 0.95 * (1.0 + 0.16 * help) * delta / _energy)
	lift = move_toward(lift, 0.0, delta * 2.5)
	_pump = 0.0
	paying = false
	pumping = false
	drift = Vector3.ZERO
	phase_left = maxf(phase_left, 0.4)
	var out := Vector3(at.x - post.x, 0, at.z - post.z)
	var far := out.length()
	if far < 0.5:
		return at
	var way := out.cross(Vector3.UP) / far * sin(elapsed * 1.45) * _speed * lerpf(0.45, 1.1, stamina)
	direction = way.normalized() * 0.8 + out / far * 0.4
	out = (out + way * delta).normalized() * far
	return Vector3(post.x + out.x, lerpf(at.y, top - 0.5, 1.0 - exp(-0.35 * delta)), post.z + out.z)


func surface_pass_at(goal: Vector3, away: Vector3, t: float) -> Vector3:
	var side := away.cross(Vector3.UP) * _side
	# Pass across the net, then veer away on a miss.
	return goal + away * lerpf(1.2, 0.5, sin(t * PI)) + side * lerpf(-1.35, 1.35, t)


func step(delta: float, at: Vector3, goal: Vector3, aim: Vector3, bottom: float, top: float, rock: float,
		reeling: bool, raising: bool, twitch: bool, followed: bool, line_limit: float, can_jump: bool) -> Vector3:
	elapsed += delta
	phase_left -= delta
	var to_goal := goal - at
	var away := Vector3(-to_goal.x, 0, -to_goal.z).normalized()
	if away == Vector3.ZERO:
		away = Vector3.FORWARD
	if move >= Move.LAST_RUN:
		paying = false
		pumping = false
		lift = move_toward(lift, 0.0, delta * 1.7)
	if move == Move.NET:
		tension = move_toward(tension, 0.24, delta * 0.7)
		if phase_left > 0.0:
			return at.move_toward(surface_pass_at(goal, direction, 1.0 - phase_left / duration), delta * 5.8)
		_side *= -1.0
		_last_from = at
		_set_move(Move.LAST_RUN, 2.35)
	if move == Move.LAST_RUN:
		tension = move_toward(tension, 0.38, delta * 0.7)
		var t := clampf(1.0 - phase_left / duration, 0.0, 1.0)
		var out := sin(PI * t)
		var end := surface_pass_at(goal, direction, 0.0)
		var wander := direction * out * (1.6 + minf(power, 2.4)) + direction.cross(Vector3.UP) * sin(t * TAU) * _side
		if t >= 1.0:
			passes += 1
			_set_move(Move.NET, clampf(1.85 + (_net - 3.2) * 0.72, 1.85, LONGEST_PASS))
		return _last_from.lerp(end, t) + wander - Vector3.UP * out * 0.65

	if post.is_finite():
		return _on_a_post(delta, at, top)
	if trick != null and not followed:
		trick.at = at
		trick.goal = goal
		trick.away = away
		trick.aim = aim
		trick.bottom = bottom
		trick.top = top
		trick.reeling = reeling
		trick.raising = raising
		trick.tug = twitch
		trick.can_jump = can_jump
		pumping = false
		paying = false
		var to: Variant = trick.step(self, delta)
		if to != null:
			lift = move_toward(lift, float(raising), delta * (0.87 if raising else 2.5))
			_pump = 0.0
			return to
	elif trick != null and trick.stage != FishTrick.Stage.OFF:
		trick.over(self, 0.0)                # no time for that now

	if phase_left <= 0.0:
		_next(top - at.y if can_jump else INF, at.y - bottom)
	if move == Move.SULK and twitch:
		_set_move(Move.REST, 1.65)
		stamina = maxf(0.0, stamina - 0.028)
		rock *= 0.2

	var side := away.cross(Vector3.UP)
	var beat := sin(Clock.now * 2.35 + _side * 1.7)
	var effort := 0.42
	var want := away * 0.30 + side * beat * 0.32
	match move:
		Move.RUN:
			effort = 1.03
			want = away + side * beat * 0.29 - Vector3.UP * 0.10
		Move.LEFT, Move.RIGHT:
			effort = 0.91
			want = away * 0.26 + side * (-1.0 if move == Move.LEFT else 1.0)
		Move.DIVE:
			effort = 1.13
			want = away * 0.50 + side * beat * 0.22 - Vector3.UP * 1.24
		Move.SULK:
			effort = 0.56
			want = away * 0.08 - Vector3.UP * 0.39
		Move.CIRCLE:
			effort = 0.78
			want = side * _side - away * 0.24 + Vector3.UP * maxf(0.18, beat * 0.55)
		Move.SHAKE:
			effort = 0.96 + 0.24 * sin(Clock.now * 25.0)
			want = side * sin(Clock.now * 14.0) * 0.55 + away * 0.27
		Move.JUMP:
			effort = 1.2
			want = away * 0.44 + side * _side * 0.76 + Vector3.UP * 0.85

	direction = want
	var horizontal := Vector3(want.x, 0, want.z).normalized()
	var lean := clampf(0.5 - horizontal.dot(aim) * 0.5, 0.0, 1.0)
	if mode == 0:
		lean = 0.55
	var was_lift := lift
	lift = move_toward(lift, float(raising), delta * (0.87 if raising else 2.5))
	var raising_now := maxf(0.0, lift - was_lift) / delta
	if raising_now > 0.0:
		_pump = minf(1.0, _pump + (lift - was_lift) * (0.9 if tension > 0.22 else 0.45))
	var winding := minf(_pump, maxf(0.0, was_lift - lift) * 1.45) if reeling else 0.0
	_pump = maxf(0.0, _pump - maxf(0.0, was_lift - lift) * 1.45)
	pumping = winding > 0.0001

	var drag_force := working_drag() if mode != 0 else 0.38
	var steady := clampf(power, 0.25, 2.85)
	var strength := (0.39 + steady * 0.26) * lerpf(0.50, 1.0, stamina)
	var snag := rock * (1.0 - lean) * (1.0 - lift * 0.63)
	var room := clampf((line_limit - at.distance_to(goal)) / 7.0, 0.05, 1.0)
	var load := (effort * strength * drag_force + float(reeling) * (0.19 + 0.25 * strength) +
		lift * 0.13 + snag * drag_force * 0.34) * (1.0 + (1.0 - room) * drag_force * 0.45)
	# Friends holding on bear some of it.
	var hold := _hold * (1.0 + 0.14 * help)
	_heave = maxf(0.0, _heave - delta)
	load = load * [0.64, 1.0, 1.15][mode] / hold + 0.065
	if _heave > 0.0:
		load += 0.17 / hold
	if move == Move.JUMP and at.y >= top - 0.45:
		load += (float(reeling) * 0.24 + lift * 0.12 + drag_force * 0.10) * (0.0 if mode == 0 else 1.0) / _hold
	if move == Move.DIVE:
		load -= lift * 0.16
	if mode != 0 and drag == 0:
		load = minf(0.68, load)
	if followed:
		load = minf(0.52, load)
	if trick != null:
		load += trick.extra / hold
	bear(load, delta)
	paying = not followed and drag_force < 0.67 and effort * strength > 0.40 and room > 0.1

	var contact := smoothstep(0.13, 0.47, tension)
	var work := (0.27 + contact * (0.48 + lean * 0.62) + drag_force * 0.20 +
		lift * (0.12 + (0.34 if move == Move.DIVE else 0.0))) * (1.0 if reeling or raising else 0.72)
	if move == Move.SULK:
		work *= 0.44
	if move == Move.JUMP and at.y >= top - 0.6 and not reeling:
		work += 0.6
	if followed:
		work += 1.7 if reeling else 0.0
	work *= 1.0 + 0.16 * help
	stamina = maxf(0.0, stamina - work * delta / _energy)

	var swim := _speed * effort * lerpf(0.24, 1.0, stamina) * lerpf(1.19, 0.38, drag_force) * room
	swim *= 1.0 - lean * 0.26
	dizzy = maxf(0.0, dizzy - delta)
	if dizzy > 0.0:
		swim *= 0.25
	var motion := want * swim
	if mode != 0:
		var across := aim - horizontal * aim.dot(horizontal)
		motion += across * swim * contact * (0.10 + 0.22 * lean)
	if move == Move.JUMP and can_jump:
		var t := 1.0 - phase_left / duration
		if at.y < top and t < 0.70:
			motion.y = maxf(3.5, (top - at.y) * 2.6)
		elif at.y >= top - 0.45:
			motion.y = (top + sin(clampf(t, 0.0, 1.0) * PI) * (0.68 + steady * 0.46) - at.y) * 9.0
	elif move == Move.DIVE and lift > 0.0:
		motion.y += lift * (1.0 + steady * 0.25)
	var wind := (3.7 - minf(1.6, steady * 0.42) * stamina) * _reel
	if mode != 0 and not followed:
		wind *= lerpf(0.56, 1.02, smoothstep(0.11, 0.62, drag_force))
	if move == Move.SULK:
		wind *= 0.19
	elif move == Move.JUMP and at.y > top - 0.5:
		wind *= 0.45
	if dizzy > 0.0:
		wind *= 1.9
	if trick != null:
		wind += trick.along
		motion.y += trick.floats
		motion += trick.tow
	wind = (wind * (1.0 - lift * 0.67) + winding / delta * 4.2) if reeling else 0.0
	wind += raising_now * (1.35 + lift * 0.72)
	if _heave > 0.0 and move != Move.JUMP:
		wind += 2.4
	if followed:
		motion = Vector3.ZERO
		wind = (6.8 - steady * 0.62) * _reel if reeling else raising_now * 0.8
	if mode == 0 and reeling:
		wind += 1.20
	var near := Vector2(to_goal.x, to_goal.z).length()
	var tired := stamina < (0.15 if power > 0.8 else 0.22) or followed and stamina < 0.94
	if not tired and near < 4.6 and absf(to_goal.y) < 2.0:
		wind *= smoothstep(1.5, 4.6, near)
		motion += away * maxf(0.0, 3.3 - near) * 0.9
	if tired and to_goal.length() < _net and at.y > top - 1.7:
		direction = away
		_last_from = at
		_side = -1.0 if _rng.randf() < 0.5 else 1.0
		_set_move(Move.LAST_RUN, 2.15)
		return at

	var want_motion := motion * (1.0 + snag * 0.35) + to_goal.normalized() * wind
	if move == Move.JUMP and can_jump and at.y > top - 0.5:
		want_motion.y = motion.y
	drift = drift.lerp(want_motion, 1.0 - exp(-delta * 8.0))
	return at + drift * delta
