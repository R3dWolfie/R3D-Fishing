extends RefCounted
## Somebody with feet. They are told where to go and what to look at, and get there the way a player
## does: with the game's own speeds, gravity and grip, off a real edge if there is one. They gather speed,
## run a little too far, and turn like something that weighs something. Everybody has their own quickness.

const GRIP := 7.5                    # how fast they get going, and
const STOPS := 6.0                   # how fast they stop: a bit too late
const FLOATS := 1.0                  # feet this far under the surface when floating

var p: Player
var world: World
var at := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var goal := Vector3.INF
var pace := Player.WALK
var eyes: Variant = null             # a place, a Node3D or a Callable: what they look at
var faces: Variant = null            # and where the body turns, if that isn't the same or the way they go
var air := false
var wet := false
var dives := 0.0                     # so far under they want to be
var own := 1.0                       # their own quickness, about 1
var lean := Vector2.ZERO             # forward and to the side, from what the feet do
var bow := 0.0                       # so far forward they want to bend, back if below 0
var slip := 1.0                      # how well the feet hold: 0 slides
var rides := false                   # sits in or on something that moves: it throws them about
var loose := 1.0                     # how much of it: less where there's a sail over their heads
var seat := INF                      # then: which way the seat looks
var spin := 0.0                      # over their middle, for somersaults and trips
var rolls := 0.0
var lands := Callable()              # called when the feet are on something again, with how hard
var falls_in := Callable()
var _turn := 0.0
var _bent := 0.0
var _bent_v := 0.0
var _nod := 0.0
var _lean_v := Vector2.ZERO
var _was := Vector3.ZERO
var _up := 0.0
var _up_v := 0.0
var _new := true
var _lively := false                 # the game moves the body itself (CritterLife): then we only say where and why
var _off := 0.0                      # a little breathing, different for each
var _list: Array = []                # [second, what], in order


func _init(player: Player, start: Vector3, turned := 0.0, quick := 1.0) -> void:
	p = player
	world = player.world
	at = start
	yaw = turned
	own = quick
	_lively = "sway" in player._critter
	_off = player.id * 1.7
	p.global_position = at
	p.net_position = at
	p.rotation.y = yaw
	p.yaw = yaw


## What happens to them, and when.
func when(second: float, what: Callable) -> void:
	var n := _list.size()
	while n > 0 and float(_list[n - 1][0]) > second:
		n -= 1
	_list.insert(n, [second, what])


func to(place: Vector3, speed := Player.WALK) -> void:
	goal = place
	pace = speed


func stay() -> void:
	goal = Vector3.INF


func jump(high := Player.JUMP, on := Vector3.INF) -> void:
	vel.y = high
	if on.is_finite():
		vel.x = on.x
		vel.z = on.z
	air = true


func moods() -> CritterMoods:
	return CritterMoods.of(p._critter)


## Something hits or pulls them: so much speed all at once, and off their feet if it goes up.
func hit(by: Vector3) -> void:
	vel += by
	if by.y > 0.5:
		vel.y = by.y
		air = true


## What is under the feet: planks, sand, or only sea.
func below(spot: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.55, spot + Vector3.DOWN * 12.0, World.SOLID, [p.get_rid()])
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	return maxf(hit.position.y if not hit.is_empty() else -INF, world.ground_at(spot + Vector3.UP * 0.35))


func step(t: float, delta: float) -> void:
	while not _list.is_empty() and t >= float(_list[0][0]) - 0.0001 and delta > 0.0:
		(_list.pop_front()[1] as Callable).call()
	if rides:
		_ride(delta)
		return
	if delta <= 0.0:
		_show()
		return
	var sea := world.base.water_level(at)          # not in a dry room under the sea
	if wet:
		_swim(sea, delta)
	else:
		_walk(delta)
		if at.y < sea - 1.1:
			wet = true
			air = false
			if falls_in.is_valid():
				falls_in.call()
	_look(delta)
	# The body answers to what the feet do: back when they start, forward when they stop, into a turn.
	var pull := (vel - _was) / delta
	_was = vel
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var want := Vector2.ZERO if _lively else Vector2(clampf(pull.dot(ahead) * 0.012, -0.30, 0.30), clampf(-_turn * vel.length() * 0.010 + pull.dot(side) * 0.010, -0.22, 0.22)) if not wet and not air else Vector2.ZERO
	_bent_v += ((bow - _bent) * 150.0 * own - _bent_v * 13.0) * delta
	_bent += _bent_v * delta
	_lean_v += ((want - lean) * 170.0 - _lean_v * 14.0) * delta
	lean += _lean_v * delta
	_show()


## What the seat does the body does a moment later, and a bit too much of it. If the seat drops they
## stay up for a moment.
func _ride(delta: float) -> void:
	var here := p.global_position
	if delta > 0.0:
		var v := (here - at) / delta
		var pull := Vector3.ZERO if _new else ((v - vel) / delta).limit_length(40.0)
		_new = false
		vel = v
		var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
		var side := Vector3(cos(yaw), 0, -sin(yaw))
		at = here
		_look(delta)
		_bent_v += ((bow - _bent) * 150.0 * own - _bent_v * 13.0) * delta
		_bent += _bent_v * delta
		_lean_v += ((Vector2(clampf(pull.dot(ahead) * 0.014, -0.4, 0.4), clampf(pull.dot(side) * 0.016, -0.3, 0.3)) * float(not _lively) - lean) * 120.0 * own - _lean_v * 9.0) * delta
		lean += _lean_v * delta
		_up_v += ((clampf(-pull.y * 0.012, -0.04, 0.24) - _up) * 110.0 * own - _up_v * 10.0) * delta
		_up = maxf(_up + _up_v * delta, -0.05)
	else:
		at = here
	p.yaw = yaw
	p.pitch = pitch
	# They sit in the hull as it's drawn, with all its tilt. The game leaves riders of open boats upright on
	# the level seat, and on a boat that stands on its tail their bellies come out through the bow.
	var stands := Basis.IDENTITY
	var where := Vector3.ZERO
	var boat := p.boat()
	if boat != null and not p.deck.up:
		var turn := Basis(Vector3.UP, p.global_rotation.y)
		# With CritterLife the game itself adds what the drawn hull leans more than the boat.
		var hull := boat.global_transform if _lively else boat.drawn()
		var level := Basis(Vector3.UP, hull.basis.get_euler().y)
		stands = turn.inverse() * hull.basis.orthonormalized() * level.inverse() * turn
		if not _lively:
			where = p.global_transform.affine_inverse() * (hull * (boat.spec.seats[boat.rider(p.id)] as Vector3))
	p._critter.rotation = (stands * Basis(Vector3.RIGHT, (-lean.x - _bent) * loose) * Basis(Vector3.BACK, lean.y * loose)).get_euler()
	p._critter.position = where + stands * Vector3.UP * _up * loose
	p._critter.head.rotation.z = lean.y * 0.7


func _walk(delta: float) -> void:
	var wish := Vector3.ZERO
	if goal.is_finite():
		var way := (goal - at) * Vector3(1, 0, 1)
		var far := way.length()
		if far > 0.12:
			wish = way / far * pace * own * clampf(far / maxf(0.09 * pace, 0.25), 0.25, 1.0)
	var grip := (0.8 if air else (GRIP if wish.length() > 0.2 else STOPS) * own) * slip
	var flat := Vector3(vel.x, 0, vel.z).lerp(wish, 1.0 - exp(-grip * delta)) if not air or wish != Vector3.ZERO else Vector3(vel.x, 0, vel.z)
	vel = Vector3(flat.x, vel.y, flat.z)
	var ground := below(at)
	if air:
		vel.y -= Player.GRAVITY * delta
	_bump()
	at += vel * delta
	ground = below(at)
	if at.y <= ground + 0.01 and vel.y <= 0.0:
		if air and lands.is_valid():
			lands.call(-vel.y)
		at.y = ground
		vel.y = 0.0
		air = false
	elif not air and at.y > ground + 0.45:
		air = true                         # nothing under them any more
	elif not air:
		at.y = lerpf(at.y, ground, 1.0 - exp(-18.0 * delta))


## Walls, chairs and panes stop them, and they slide along.
func _bump() -> void:
	var space := world.get_world_3d().direct_space_state
	for high: float in [0.45, 1.15]:
		var flat := Vector3(vel.x, 0, vel.z)
		if flat.length() < 0.3:
			return
		var from := at + Vector3.UP * high
		for turned: float in [0.0, 0.6, -0.6]:
			var way := flat.normalized().rotated(Vector3.UP, turned)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 0.52, World.SOLID, [p.get_rid()]))
			if not hit.is_empty():
				var wall := (hit.normal as Vector3) * Vector3(1, 0, 1)
				if wall.length() > 0.2 and flat.dot(wall) < 0.0:
					wall = wall.normalized()
					vel -= wall * Vector3(vel.x, 0, vel.z).dot(wall)
					flat = Vector3(vel.x, 0, vel.z)


func _swim(sea: float, delta: float) -> void:
	var wish := Vector3.ZERO
	if goal.is_finite():
		wish = (goal - at).limit_length(1.0) * minf(pace, 4.4) * own
	var depth := sea - at.y
	if dives <= 0.0 and (not goal.is_finite() or goal.y > sea - 1.4):
		wish.y = (depth - FLOATS) * 3.0
	elif not goal.is_finite():
		wish.y = (depth - dives) * 2.0
	vel = vel.lerp(wish, 1.0 - exp(-(2.6 if vel.length() > wish.length() + 1.0 else 3.5) * delta))
	at += vel * delta


static func place(of: Variant) -> Vector3:
	if of is Vector3:
		return of
	if of is Callable:
		return of.call()
	if of is Player:
		return (of as Player).global_position + Vector3.UP * 1.25
	if of is Node3D and is_instance_valid(of):
		return (of as Node3D).global_position
	return Vector3.INF


func _look(delta: float) -> void:
	var spot := place(eyes)
	var head := at + Vector3.UP * 1.25
	var body := place(faces)
	var want := yaw
	var flat := Vector3(vel.x, 0, vel.z)
	if body.is_finite():
		want = atan2(head.x - body.x, head.z - body.z)
	elif flat.length() > 1.2 and not air and not rides:
		want = atan2(-flat.x, -flat.z)
	elif spot.is_finite():
		want = atan2(head.x - spot.x, head.z - spot.z)
	if rides and is_finite(seat):              # nobody turns right round on a seat
		want = seat + clampf(wrapf(want - seat, -PI, PI), -0.85, 0.85)
	# A turn has a beginning, goes a little too far, and comes back.
	_turn += (wrapf(want - yaw, -PI, PI) * (80.0 if _lively else 62.0) * own - _turn * (17.5 if _lively else 12.0)) * delta
	_turn = clampf(_turn, -9.5, 9.5)
	yaw = wrapf(yaw + _turn * delta, -PI, PI)
	var nod := 0.0
	if spot.is_finite():
		nod = atan2(spot.y - head.y, maxf(Vector2(spot.x - head.x, spot.z - head.z).length(), 0.4))
	_nod += ((clampf(nod, -0.85, 0.85) - pitch) * 90.0 - _nod * 15.0) * delta
	pitch += _nod * delta


func _show() -> void:
	# The players of others trail behind what they are told; real ones do too.
	p.net_position = at
	p.yaw = yaw
	p.pitch = pitch + 0.02 * sin(Clock.now * 1.3 + _off)
	p.swimming = wet
	if p.global_position.distance_to(at) > 2.0:
		p.global_position = at
	var c := p._critter
	var turned := Basis(Vector3.RIGHT, -lean.x - _bent + spin) * Basis(Vector3.BACK, rolls)
	c.rotation = turned.get_euler()
	# Whoever turns over does it round their middle, not round their feet.
	var middle := Vector3.UP * 0.80
	c.position = (middle - turned * middle) if absf(spin) + absf(rolls) > 0.001 else Vector3.ZERO
	if absf(lean.y) > 0.002:
		c.head.rotation.z = -lean.y * 0.6
