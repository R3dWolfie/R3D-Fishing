class_name Balloon
extends Ship
## The Dandelion, a hot air balloon for four. To the yard, to feet and to hands it's one more
## ship with a deck: bought, named, painted, moored, saved and steered the same way. What's
## different is up and down. Whoever is at the burner goes up and down and nudges, the wind
## of that height (Winds) does the rest. With nobody at the burner it hangs still, and with
## nobody aboard it comes down by itself and waits.

const MOST := 76.0                     # as high as it goes
const RISE := 2.5
const SINK := 2.3
const RUSH_UP := 1.45                  # with the run key
const NUDGE := 2.3
const NUDGE_FAST := 3.4
const SETTLE := 1.25                   # how fast it comes down on its own
const CALM := Vector2(2.5, 14.0)       # this far over the ground the wind begins, and is all there
const RAIN := 0.22                     # rain harder than this keeps it low
const RAIN_LOW := 3.5
const BAGS := 6
const CROWN := 5.0                     # from its middle to a palm's, so the leaves stay clear
const HOP := 1.9                       # what dropping a sandbag does
const SLOW := 1.5                      # slower than this somebody can fish

var bags := BAGS
var gap := 0.0                         # from the floor to whatever is below
var landed := false                    # stands on something firm, or on the water
var burning := false
var kept := {}                         # who was in it when they left the world: name -> where they stood
var aloft_since := 0.0
var _names := {}                       # peer -> name: nobody has one any more when a world closes
var _places := {}                      # peer -> where they stood a moment ago
var _smooth := Vector3.INF             # on the host, where a guest at the burner is taking us
var _hop := 0.0
var _held_up := 0.0                    # seconds an empty one hung on to something high up
var _tries := 0
var _away_left := 0.0
var _wedged := 0.0                     # seconds it couldn't go down any further, close over the ground
var _caught := 0.0                     # and how long something has held it up on its way
var _still := 0.0                      # seconds it stood still, so an empty one costs nothing
var _heat := 0.0
var _tip := Vector3.ZERO               # how the basket swings
var _was := Vector3.ZERO
var _light: OmniLight3D
var _hiss := 0.0
var _creaks := 3.0
var _near_dock: Base.Piece
var _dock_look := 0.0

static var _hull: ConvexPolygonShape3D


## One round shape for the basket and the balloon over it, wide on top. Whatever it touches
## it slides off to the side.
static func hull() -> ConvexPolygonShape3D:
	if _hull == null:
		var points := PackedVector3Array()
		for ring: Vector2 in [Vector2(0.06, 1.20), Vector2(0.42, 1.48), Vector2(0.86, 1.50), Vector2(5.6, 3.0), Vector2(7.2, 3.74), Vector2(8.5, 3.90), Vector2(10.3, 3.38), Vector2(11.6, 2.1), Vector2(12.25, 0.7)]:
			for i in 16:
				points.append(Vector3(sin(TAU * i / 16.0) * ring.y, ring.x, cos(TAU * i / 16.0) * ring.y))
		_hull = ConvexPolygonShape3D.new()
		_hull.points = points
	return _hull


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	process_priority = -5
	_body = Node3D.new()
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body)
	crew.resize(spec.seats.size())
	_model = BalloonModel.dress(_body)
	(_model.cloth as MeshInstance3D).set_instance_shader_parameter("beat", id * 1.7)
	(_model.flame as MeshInstance3D).set_instance_shader_parameter("beat", id * 1.7)
	_grip = Area3D.new()
	_grip.collision_layer = GRIP_LAYER
	_grip.collision_mask = 0
	_grip.monitorable = false
	_grip.monitoring = false
	_grip.set_meta("walnut", id)
	var sensor := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = 1.72
	round_.height = 1.5
	sensor.shape = round_
	sensor.position.y = 0.55
	_grip.add_child(sensor)
	add_child(_grip)
	_spot = SpotLight3D.new()
	_spot.position = lamp_at() + Vector3(-0.05, -0.05, -0.10)
	_spot.rotation = Vector3(-0.95, 0.35, 0)
	_spot.light_color = Color("ffedc7")
	_spot.spot_angle = 48.0
	_spot.spot_attenuation = 0.8
	_spot.distance_fade_enabled = true
	_spot.distance_fade_begin = 120.0
	_spot.distance_fade_length = 30.0
	_body.add_child(_spot)
	_light = OmniLight3D.new()
	_light.position = BalloonModel.BURNER + Vector3.UP * 0.9
	_light.light_color = Color("ffb066")
	_light.omni_range = 9.0
	_light.omni_attenuation = 0.9
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 90.0
	_light.distance_fade_length = 30.0
	_body.add_child(_light)
	look_finished()


# ------------------------------------------------------------------ what a ship has to say

func dives() -> bool:
	return false


func floats() -> bool:
	return true                        # let go of at its dock, not lifted out of it


func has_deck() -> bool:
	return berth != Berth.BUILDING


func sits(_seat: int) -> bool:
	return false                       # everybody stands


## At the burner both paws are busy. Everybody else fishes while it hangs about still.
func can_fish(seat: int) -> bool:
	var who: Player = yard.world.players.get(crew[seat]) if seat >= 0 and crew[seat] > 0 else null
	return who != null and (seat > 0 or who.deck.up) and motion.length() < SLOW


func at_surface() -> bool:
	return berth != Berth.BUILDING


## At its dock it's as high as its dock. The yard sets ships on the water by this.
func waterline(at: Vector3) -> float:
	var at_home := yard.dock_piece(dock) if dock > 0 and berth in [Berth.HELD, Berth.BUILDING] else null
	return BalloonStage.held_at(at_home).y if at_home != null else Ocean.height(at.x, at.z)


func top_speed(_rush := false) -> float:
	return Winds.PACE.y + NUDGE_FAST


func speed_limit() -> float:
	return Winds.PACE.y + NUDGE_FAST + 0.6


func climb_limit() -> float:
	return RISE * RUSH_UP + HOP + 0.6


func push() -> float:
	return 0.0


func depth_limit() -> float:
	return 0.0


func view_push(_delta: float) -> float:
	return 0.0


## The view swings with the basket, but only a hint of it.
func view_lean() -> Basis:
	var turn := Basis(Vector3.UP, rotation.y)
	return turn * Basis.from_euler(Vector3(_body.rotation.x * 0.30, 0, _body.rotation.z * 0.30) * float(Settings.now.sway)) * turn.inverse()


func eye_drop(_up: bool, _asleep: bool) -> float:
	return 0.0


func lamp_at() -> Vector3:
	return BalloonModel.LAMP


func seat_turn(seat: int) -> float:
	return BalloonModel.TURNS[seat] if seat >= 0 and seat < BalloonModel.TURNS.size() else 0.0


# The round floor and the rim.

func deck_height(_at: Vector3) -> float:
	return 0.0


func deck_half(z: float, _high: float) -> float:
	return sqrt(maxf(0.0, BalloonModel.FLOOR_R ** 2 - z * z))


## A real hop takes you over it, walking into it doesn't.
func edge_height(_z: float) -> float:
	return 0.56


func deck_ends() -> Vector2:
	return Vector2(-1.0, 1.0) * (BalloonModel.FLOOR_R - DeckWalk.ROOM)


func deck_long() -> float:
	return BalloonModel.FLOOR_R


func deck_span() -> Vector3:
	return BalloonModel.SPAN


## Round the inside of the rim, not into it. In the air of a hop you may go over it.
func deck_move(_from: Vector3, to: Vector3) -> Vector3:
	if to.y > edge_height(0.0) - 0.14:
		return to
	var flat := Vector2(to.x, to.z).limit_length(BalloonModel.FLOOR_R - DeckWalk.ROOM)
	return Vector3(flat.x, to.y, flat.y)


func hull_at(at: Vector3, heading := INF) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = hull()
	q.transform = Transform3D(Basis(Vector3.UP, rotation.y if is_inf(heading) else heading), at)
	q.collision_mask = World.SOLID
	return q


func limits(at: Vector3, _air := false) -> Vector3:
	var flat := Vector2(at.x, at.z).limit_length(SeaMap.EDGE - 4.0)
	return Vector3(flat.x, clampf(at.y, Ocean.height(flat.x, flat.y) + 0.02, MOST), flat.y)


## The host takes a guest's word for a short way round something, if there's room at the end of it.
func sweep(from: Vector3, step: Vector3) -> Vector3:
	var to := super(from, step)
	if to.distance_squared_to(from + step) > 0.0004 and step.length() < 1.6 and fits(from + step):
		return from + step
	return to


# ------------------------------------------------------------------ flying

static func wet() -> bool:
	return Weather.intensity(Clock.now) > RAIN and not Seasons.snowing()


## Somebody's at the burner, not walking about.
func flown() -> bool:
	var who: Player = yard.world.players.get(crew[0]) if crew[0] > 0 else null
	return who != null and not who.deck.up


## How much of the wind gets to it: none near the ground.
func windy() -> float:
	return smoothstep(CALM.x, CALM.y, gap)


## The wind up here, now.
func air() -> Vector3:
	var blow := Winds.at(global_position.y) * windy()
	return Vector3(blow.x, 0, blow.y)


func pilot(delta: float, steer: Vector2, rise: float, rush := false) -> bool:
	var me := yard.world.me
	if me == null or me.deck.up:
		float_idle(delta)
		return false
	_feel()
	var wanted := air()
	wanted += Basis(Vector3.UP, me.yaw) * Vector3(steer.x, 0, steer.y).limit_length(1.0) * (NUDGE_FAST if rush else NUDGE)
	if landed and rise <= 0.0:
		wanted = Vector3.ZERO                    # it stands. Up first
	wanted.y = rise * (RISE if rise > 0.0 else SINK) * (RUSH_UP if rush else 1.0)
	if wanted.y < 0.0:
		wanted.y *= lerpf(0.30, 1.0, smoothstep(0.4, 6.0, gap))         # softly
	burning = rise > 0.0
	_go(_held_down(wanted), delta)
	return false


## Rain on the cloth: it comes down gently and stays low.
func _held_down(wanted: Vector3) -> Vector3:
	if wet() and gap > RAIN_LOW:
		wanted.y = minf(wanted.y, -SETTLE * smoothstep(RAIN_LOW, RAIN_LOW + 3.0, gap) - 0.05)
	elif wet():
		wanted.y = minf(wanted.y, (RAIN_LOW - gap) * 1.5)
	return wanted


## With nobody at the burner. It hangs where it is while somebody's aboard, and comes down
## and waits when nobody is.
func float_idle(delta: float) -> void:
	burning = false
	if not occupied() and landed and _still > 2.0:
		motion = Vector3.ZERO
		if global_position.y < 0.6 or Engine.get_physics_frames() % 60 == id % 60:
			_feel()                                  # on the waves, or somebody took the floor away
			if global_position.y < 0.6:
				global_position = limits(Vector3(global_position.x, minf(global_position.y, Ocean.height(global_position.x, global_position.z) + 0.02) if landed else global_position.y, global_position.z))
		if not landed:
			_still = 0.0
		return
	_feel()
	var wanted := Vector3.ZERO
	if not occupied():
		wanted.y = 0.0 if landed else -SETTLE * lerpf(0.35, 1.0, smoothstep(0.4, 5.0, gap))
		# Held up between two trees: up again and over to somewhere else.
		_held_up = _held_up + delta if not landed and motion.length() < 0.25 else 0.0
		if _held_up > 5.0:
			_held_up = 0.0
			_tries += 1
			_away_left = 4.0
		_away_left -= delta
		if _away_left > 0.0:
			wanted = Vector3(sin(_tries * 2.4 + id), 0.9, cos(_tries * 2.4 + id)) * 2.0
	_still = _still + delta if landed else 0.0
	_go(_held_down(wanted), delta)


## What's below. Firm ground, a deck and the sea carry it. A tree, a roof or a ledge don't.
func _feel() -> void:
	var at := global_position
	var sea := Ocean.height(at.x, at.z)
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.25, at - Vector3.UP * 60.0, World.SOLID))
	gap = at.y - maxf(sea, hit.position.y if not hit.is_empty() else -INF)
	landed = at.y < sea + 0.05
	if landed or gap > 1.1:
		return
	var firm := 0
	for i in 4:
		var out := Vector3(sin(PI / 2 * i + 0.4), 0, cos(PI / 2 * i + 0.4)) * 0.85
		var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + out + Vector3.UP * 0.3, at + out - Vector3.UP * 1.05, World.SOLID))
		if not ray.is_empty() and ray.normal.y > 0.74 and _carries(ray.collider):
			firm += 1
	landed = motion.y < 0.4 and (firm >= 3 and gap < 0.60 or _wedged > 2.5) and _on_something(space, at)


## Close over the ground isn't on it: does the basket touch?
func _on_something(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	return not space.intersect_shape(hull_at(at - Vector3.UP * 0.06), 1).is_empty()


func _carries(what: Object) -> bool:
	if what.has_meta("tree"):
		return false
	var p: Base.Piece = yard.world.base.pieces.get(what.get_meta("piece", 0))
	return p == null or Pieces.role(p.kind) in ["floor", "hatch"] or p.kind == BalloonStage.KIND


## One step, round whatever is in the way.
func _go(wanted: Vector3, delta: float) -> void:
	_hop = move_toward(_hop, 0.0, delta * HOP * 0.7)
	if _hop > 0.0:
		wanted.y += _hop
	# Held up by a tree or a wall for a moment: up and over it, unless somebody wants down.
	if _caught > 0.8 and wanted.y > -0.3:
		wanted.y = maxf(wanted.y, 1.9)
	var before := motion
	var grip := 1.0 if wanted.x != 0.0 or wanted.z != 0.0 else 1.7
	motion.x = lerpf(motion.x, wanted.x, 1.0 - exp(-grip * delta))
	motion.z = lerpf(motion.z, wanted.z, 1.0 - exp(-grip * delta))
	motion.y = lerpf(motion.y, wanted.y, 1.0 - exp(-2.1 * delta))
	if landed and wanted.y <= 0.0:
		motion.x = move_toward(motion.x, 0.0, delta * 6.0)
		motion.z = move_toward(motion.z, 0.0, delta * 6.0)
	if motion.length_squared() < 0.0001 and wanted == Vector3.ZERO and before.length_squared() < 0.0002 and not _touching():
		motion = Vector3.ZERO
		if landed and global_position.y < 0.6:
			global_position = limits(global_position)
		return
	var from := global_position
	var to := limits(from + motion * delta)
	var arrived := _slide(from, to - from)
	arrived = _mind_trees(_mind_ships(arrived, delta), delta)
	_wedged = _wedged + delta if wanted.y < 0.0 and gap < 2.0 and arrived.distance_to(from) < 0.12 * delta else 0.0
	global_position = arrived
	var went := (arrived - from) / maxf(delta, 0.001)
	var across := Vector2(wanted.x, wanted.z).length()
	if across > 1.0 and not landed and Vector2(went.x, went.z).dot(Vector2(wanted.x, wanted.z) / across) < across * 0.25:
		_caught = minf(_caught + delta, 1.6)
	else:
		_caught = maxf(0.0, _caught - delta)
	for axis: int in [0, 2]:
		if absf(went[axis]) < absf(motion[axis]) * 0.6:
			motion[axis] = lerpf(motion[axis], went[axis], 0.5)
	if went.y > motion.y + 0.05 or absf(went.y) < absf(motion.y) * 0.5:
		motion.y = lerpf(motion.y, went.y, 0.5)


## On the water it rides the waves, so it's never quite still there.
func _touching() -> bool:
	return global_position.y < Ocean.height(global_position.x, global_position.z) + 0.05


## Whatever it touches it goes round. Without room where it is (somebody built there, or a
## tree grew) it goes up and out through it.
func _slide(from: Vector3, step: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var at := from
	var left := step
	var aside := Vector3.ZERO
	for i in 4:
		if left.length_squared() < 0.0000001:
			break
		var q := hull_at(at)
		q.motion = left
		var safe := space.cast_motion(q)
		if safe.size() != 2 or safe[0] >= 1.0:
			at += left
			left = Vector3.ZERO
			break
		var go := left * maxf(0.0, safe[0] - 0.004 / maxf(left.length(), 0.004))
		at += go
		left -= go
		# What is it? The way there stops a little before it touches, so look a bit further on.
		var rest := {}
		for deep: float in [0.04, 0.14, 0.30]:
			rest = space.get_rest_info(hull_at(at + left.normalized() * deep))
			if not rest.is_empty():
				break
		if rest.is_empty():
			break
		var n: Vector3 = rest.normal
		var point: Vector3 = rest.point
		left = left.slide(n)
		if not landed:
			# Something at its side, or a perch or a slope that's no place to stand: off it, gently.
			var out := Vector3(n.x, 0, n.z) if n.y > 0.5 and n.y < 0.995 and point.y < at.y + 0.4 else Vector3(at.x - point.x, 0, at.z - point.z)
			aside += (out.normalized() if out.length() > 0.02 else Vector3(sin(id * 2.4), 0, cos(id * 2.4)))
	if aside != Vector3.ZERO and step.y <= 0.02:
		# It's touching already, so a sweep would say it can't move at all. Away from what it
		# touches is fine as long as it doesn't come to touch more.
		var away := aside.normalized() * 1.1 * get_physics_process_delta_time()
		if space.intersect_shape(hull_at(at + away), 8).size() <= space.intersect_shape(hull_at(at), 8).size():
			at += away
	if at.distance_squared_to(from) < step.length_squared() * 0.0001 and not fits(from + Vector3.UP * 0.13):
		at = limits(from + (Vector3.UP * 1.4 + aside.normalized() * 0.8) * get_physics_process_delta_time())
	return at


## Not down onto somebody's boat.
func _mind_ships(at: Vector3, delta: float) -> Vector3:
	if at.y > 6.0:
		return at
	for ship: Ship in yard.ships.values() + [yard.world.crumpet]:
		if ship == self or ship.berth == Berth.BUILDING:
			continue
		var wide := 13.0 if ship is Crumpet else (1.4 + float(CocoAside.HALF.get(ship.kind, 1.5)) * (1.6 if ship.kind in [WILLOW, COCONUT] else 1.0))
		var off := Vector3(at.x - ship.global_position.x, 0, at.z - ship.global_position.z)
		if off.length() < wide and absf(at.y - ship.global_position.y) < 5.0:
			var away := off.normalized() if off.length() > 0.05 else Vector3.RIGHT
			at = _slide(at, away * minf(wide - off.length(), 1.6 * delta))
	return at


## The leaves of a palm reach out further than its trunk, so near one it drifts off to the side.
func _mind_trees(at: Vector3, delta: float) -> Vector3:
	if landed or gap > 9.0:
		return at
	var away := Vector3.ZERO
	for tree in yard.world.harvest.trees_near(at, CROWN):
		var off := Vector3(at.x - tree.x, 0, at.z - tree.z)
		away += (off.normalized() if off.length() > 0.05 else Vector3.RIGHT) * (1.0 - off.length() / CROWN)
	return _slide(at, away.limit_length(1.0) * 2.2 * delta) if away.length() > 0.02 else at


## Somebody dropped a sandbag: up it goes a bit.
func lighter() -> void:
	_hop = HOP


# ------------------------------------------------------------------ its dock

## The free stage it could come down on from here, or null. Looked for a few times a second.
func dock_near() -> Base.Piece:
	if berth != Berth.FREE:
		return null
	if absf(yard._time - _dock_look) < 0.25:
		return _near_dock if is_instance_valid(_near_dock) and yard.world.base.pieces.has(_near_dock.id) and not yard.berths.has(_near_dock.id) else null
	_dock_look = yard._time
	_near_dock = null
	var c := Pieces.cell_of(global_position)
	var closest := INF
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			for y in range(maxi(0, c.y - 6), c.y + 1):
				var p := yard.world.base.piece_in(Base.key(Vector3i(c.x + dx, y, c.z + dz), 1))
				if p == null or p.kind != BalloonStage.KIND or yard.berths.has(p.id) or yard._removing.has(p.id):
					continue
				var far := global_position.distance_squared_to(BalloonStage.held_at(p))
				if far < closest and far < 14.0 * 14.0:
					closest = far
					_near_dock = p
	return _near_dock


## Set down right on the stage by hand works too.
func settles_on(stage: Base.Piece) -> bool:
	var off := global_position - BalloonStage.held_at(stage)
	return Vector2(off.x, off.z).length() < 1.1 and off.y < 0.5 and off.y > -0.4 and motion.y < 0.2


## The way in: over the stage, then down onto it.
func come_in(delta: float) -> void:
	var stage := yard.dock_piece(dock)
	if stage == null:
		yard._release(self)
		return
	var from := global_position
	var over := BalloonStage.released_at(stage)
	var home_ := BalloonStage.held_at(stage)
	var aside := Vector2(from.x - home_.x, from.z - home_.z).length()
	var target := home_ if aside < 0.05 else Vector3(over.x, maxf(over.y, from.y) if aside > 0.6 else from.y, over.z)
	if aside >= 0.05 and from.y < over.y - 0.6 and aside > 0.6:
		target = Vector3(from.x, over.y, from.z)             # up first, clear of the post
	var pace := 2.4 if aside >= 0.05 else lerpf(0.45, 1.8, smoothstep(0.1, 2.5, from.y - home_.y))
	motion = motion.lerp((target - from).limit_length(1.0) * pace, 1.0 - exp(-3.0 * delta)).limit_length(pace)
	burning = motion.y > 0.4
	var step := (motion * delta).limit_length(from.distance_to(target))
	if from.distance_to(target) < 0.06:
		step = (target - from).limit_length(delta * 0.6)
	global_position = from + step if from.distance_to(home_) < 1.0 else _slide(from, step)
	rotation.y = rotate_toward(rotation.y, yard._yaw_of(stage), delta * 0.9)
	if global_position.distance_squared_to(home_) < 0.0009:
		global_position = home_
		rotation.y = yard._yaw_of(stage)
		motion = Vector3.ZERO
		landed = true
		gap = 0.0
		yard._hold(self, stage)
	elif global_position.distance_squared_to(from) < 0.0000001:
		if blocked_since < 0.0:
			blocked_since = yard._time
		elif yard._time - blocked_since > 2.5:
			if crew[0] > 0:
				yard._result(crew[0], 0, "Something is in the way at the stage")
			yard._release(self)
	else:
		blocked_since = -1.0


## Beside it with dry feet, or into the water when there's nothing else. INF from up in the air.
func way_out(seat: int) -> Vector3:
	_feel()
	if berth != Berth.HELD and not landed and gap > 1.4:
		return Vector3.INF
	var space := get_world_3d().direct_space_state
	var water := Vector3.INF
	var first := rotation.y + seat_turn(seat)
	for distance: float in [2.35, 2.8, 3.4]:
		for i in 12:
			var turn := first + TAU / 12.0 * ((i + 1) / 2) * (1.0 if i % 2 else -1.0)
			var high := global_position + Vector3(-sin(turn), 0, -cos(turn)) * distance + Vector3.UP * 1.2
			if yard.world.is_rock(high):
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(high, high - Vector3.UP * 4.2, World.SOLID))
			var sea := Ocean.height(high.x, high.z)
			if hit.is_empty() or hit.position.y < sea - 0.5:
				if water == Vector3.INF and high.y - sea < 4.2:
					water = Vector3(high.x, sea - 0.55, high.z)
				continue
			if hit.normal.y < 0.70:
				continue
			var at: Vector3 = hit.position + Vector3.UP * 0.035
			if yard._exit_clear(global_position + Vector3.UP * 1.3, at):
				return at
	return water


# ------------------------------------------------------------------ who was aboard, and what's kept

func card(for_save: bool) -> Dictionary:
	var out := {"bags": bags}
	if for_save:
		var who := kept.duplicate()
		for peer: int in crew:
			var p: Player = yard.world.players.get(peer) if peer > 0 else null
			if p != null:
				who[_names.get(peer, Net.name_of(peer))] = place_of(p)
		out["kept"] = who
	return out


func apply(data: Dictionary) -> void:
	bags = clampi(int(data.get("bags", BAGS)), 0, BAGS)
	var who: Variant = data.get("kept")
	if who is Dictionary:
		kept = {}
		for name_: Variant in who:
			if name_ is String and who[name_] is Vector3 and who[name_].is_finite() and kept.size() < 32:
				kept[name_] = Vector3(clampf(who[name_].x, -1.3, 1.3), clampf(who[name_].y, 0.0, 1.0), clampf(who[name_].z, -1.3, 1.3))
	for i in BAGS:
		(_model.bags[i] as MeshInstance3D).visible = i < bags and berth != Berth.BUILDING


## Where they stand. At the burner is written as a height of 1.
func place_of(who: Player) -> Vector3:
	return Vector3(who.deck.at.x, 0, who.deck.at.z) if who.deck.up else Vector3(0, 1, 0)


func boarded(peer: int) -> void:
	_names[peer] = Net.name_of(peer)
	kept.erase(_names[peer])


## They're gone from the world, name and all. When they come back it's into the basket again.
func left_by(peer: int) -> void:
	if _names.has(peer) and rider(peer) >= 0:
		kept[_names[peer]] = _places.get(peer, Vector3.ZERO)
	_names.erase(peer)
	_places.erase(peer)


# ------------------------------------------------------------------ how it looks

func look_finished() -> void:
	RaceLooks.write_name(_model.label, title)
	var dye := Color(1, 1, 1, 0)
	if paint >= 0:
		dye = Items.LIST[Items.FLOWERS[paint]].flower
		dye.a = 0.67
	(_model.cloth as MeshInstance3D).set_instance_shader_parameter("paint", dye)
	ShipLooks.wear(_model, kind, looks, dye)
	_spot.spot_range = 60.0 if bright else 38.0
	_spot.light_energy = 14.0 if bright else 8.0
	_spot.visible = lamp and berth != Berth.BUILDING
	_model.wick.visible = _spot.visible
	for i in BAGS:
		(_model.bags[i] as MeshInstance3D).visible = i < bags and berth != Berth.BUILDING


## Our own number. Asked of our player, since the network has none while a host is just leaving.
func _us() -> int:
	return yard.world.me.id if yard.world.me != null else 1


func _physics_process(delta: float) -> void:
	if Net.active and multiplayer.is_server() and Engine.get_physics_frames() % 10 == 0:
		for peer: int in crew:
			var p: Player = yard.world.players.get(peer) if peer > 0 else null
			if p != null:
				_places[peer] = place_of(p)
	# Whoever only rides along, and the host when a guest flies, looks down now and then too.
	if Net.active and berth == Berth.FREE and crew[0] != _us() and Engine.get_physics_frames() % 6 == id % 6 \
			and (multiplayer.is_server() and crew[0] != 0 or yard.aboard(_us()) == self):
		_feel()
	# On the ground the sacks are filled again.
	if bags < BAGS and Net.active and multiplayer.is_server() and Engine.get_physics_frames() % 30 == id % 30 and berth in [Berth.FREE, Berth.HELD]:
		if berth == Berth.FREE:
			_feel()
		if landed or berth == Berth.HELD:
			bags = BAGS
			yard._publish(self)
	# Between two messages it keeps going the way it went, so it doesn't stutter from far off.
	if Net.active and not multiplayer.is_server() and berth == Berth.FREE and crew[0] != _us():
		target += motion * delta


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var far := camera.global_position.distance_to(global_position) if camera != null else INF
	var finished := berth != Berth.BUILDING
	# While it's being built it fills with warm air.
	var full := 1.0 if finished else 1.0 - build_left / float(spec.seconds)
	var cloth: MeshInstance3D = _model.cloth
	cloth.set_instance_shader_parameter("fill", smoothstep(0.25, 1.0, full))
	_model.crown.visible = finished
	_model.label.visible = finished
	_model.ribbons.visible = full > 0.5
	var fire := 0.0
	if berth in [Berth.FREE, Berth.RISING]:
		var up := burning if Net.active and crew[0] == _us() else motion.y > 0.55
		# Hanging still it puffs now and then, or it would sink.
		var puff := fposmod(Clock.now + id * 3.7, 11.0) < 0.9 and gap > 2.0
		fire = 1.0 if up else (0.62 if puff else 0.17)
	elif finished:
		fire = 0.06
	elif full > 0.12:
		fire = 0.75
	_heat = lerpf(_heat, fire, 1.0 - exp(-(9.0 if fire > _heat else 3.2) * delta))
	var flicker := 1.0 + 0.10 * sin(Clock.now * 23.0 + id) * _heat
	cloth.set_instance_shader_parameter("heat", _heat * flicker)
	var flame: MeshInstance3D = _model.flame
	flame.visible = _heat > 0.08
	flame.set_instance_shader_parameter("heat", _heat * flicker)
	_light.visible = _heat > 0.02 and far < 130.0
	_light.light_energy = (0.25 + _heat * flicker * 2.4) * float(_heat > 0.02)
	if far > 160.0:
		return
	_swing(delta, finished)
	_dial_turns(delta)
	_sounds(delta, far, fire)


## The basket hangs under the balloon, so it swings when that moves off, and never stands quite still.
func _swing(delta: float, finished: bool) -> void:
	var at := get_global_transform_interpolated().origin
	var pulled := (motion - _was) / maxf(delta, 0.001)
	_was = _was.lerp(motion, 1.0 - exp(-2.0 * delta))
	pulled = global_basis.inverse() * (motion - _was)
	var up := 1.0 if berth == Berth.FREE and at.y > waterline(at) + 1.2 else 0.25
	if not finished or berth == Berth.HELD:
		up = 0.12
	var want := Vector3(-pulled.z * 0.045, 0, pulled.x * 0.045).limit_length(0.12)
	var t := Clock.now
	want += Vector3(sin(t * 0.83 + id) * 0.011 + sin(t * 1.9 + id) * 0.004, sin(t * 0.31 + id) * 0.02, cos(t * 0.71 + id * 2.0) * 0.012) * up
	if berth == Berth.FREE and global_position.y < Ocean.height(at.x, at.z) + 0.4:
		want += Vector3(sin(t * 1.5) * 0.022, 0, cos(t * 1.3) * 0.026)          # on the waves
	_tip = _tip.lerp(want, 1.0 - exp(-2.5 * delta))
	_body.rotation = _tip
	_body.position = _evenly(at, delta) + Vector3.UP * sin(t * 0.9 + id) * 0.035 * up
	(_model.handle as Node3D).rotation = Vector3(sin(t * 1.7 + id) * 0.05 - _tip.x * 1.6, 0, cos(t * 1.4 + id) * 0.05 - _tip.z * 1.6)
	for i in BAGS:
		var bag: MeshInstance3D = _model.bags[i]
		if bag.visible:
			bag.rotation.x = sin(t * 1.6 + i * 1.3) * 0.045 * up


## A guest at the burner tells the host where it is fifteen times a second. In between it's
## drawn going on the way it went, or whoever hosts would see the islands jerk along.
func _evenly(at: Vector3, delta: float) -> Vector3:
	if not Net.active or not multiplayer.is_server() or berth != Berth.FREE or crew[0] == 0 or crew[0] == _us():
		_smooth = Vector3.INF
		return Vector3.ZERO
	var ahead := at + motion * clampf(yard._time - last_pilot, 0.0, 0.2)
	if not _smooth.is_finite() or _smooth.distance_to(ahead) > 3.0:
		_smooth = ahead
	_smooth = (_smooth + motion * delta).lerp(ahead, 1.0 - exp(-7.0 * delta))
	return global_basis.inverse() * (_smooth - at)


func _dial_turns(delta: float) -> void:
	var now := Clock.now
	(_model.card as Node3D).rotation.y = -Winds.start(now) - global_rotation.y
	var needle: Node3D = _model.needle
	var want := -Winds.way(global_position.y, now) - global_rotation.y
	needle.rotation.y = lerp_angle(needle.rotation.y, want, 1.0 - exp(-6.0 * delta))


func _sounds(delta: float, far: float, fire: float) -> void:
	_hiss -= delta
	_creaks -= delta
	if far > 60.0:
		return
	if fire > 0.5 and _hiss <= 0.0:
		_hiss = 0.62
		Sfx.play_at("balloon_burn", global_position + Vector3.UP * 3.0, -12.0 if fire > 0.9 else -17.0, randf_range(0.94, 1.05), 60.0)
	elif berth == Berth.FREE and motion.y < -0.9 and _hiss <= 0.0:
		_hiss = 0.95
		Sfx.play_at("balloon_vent", global_position + Vector3.UP * 8.0, -20.0, randf_range(0.92, 1.05), 40.0)
	if _creaks <= 0.0 and far < 14.0 and berth != Berth.BUILDING:
		_creaks = randf_range(4.0, 10.0)
		Sfx.play_at("balloon_creak", global_position, -23.0, randf_range(0.85, 1.1), 12.0)


# ------------------------------------------------------------------ fishing from up here

## How far a float may be from whoever fishes. From up here the line is as long as it takes.
static func leash(who: Player) -> float:
	return 45.0 + maxf(0.0, who.global_position.y) if who.boat() is Balloon else 45.0


## From high up a throw would go on and on. It comes down about where it does from the pier.
static func throw(who: Player, speed: Vector3) -> Vector3:
	if who.boat() is not Balloon:
		return speed
	var high := maxf(0.5, who.eye().y)
	var fall := (speed.y + sqrt(speed.y ** 2 + 2.0 * Angler.FLY_GRAVITY * high)) / Angler.FLY_GRAVITY
	var most := 26.0 / maxf(fall, 0.1)
	var flat := Vector2(speed.x, speed.z)
	flat = flat.limit_length(minf(flat.length(), most))
	return Vector3(flat.x, speed.y, flat.y)


# ------------------------------------------------------------------ leaning out

## How far somebody leans over the rim: they stand by it and look down past it. 0 to 1, and which way.
static func leaning(who: Player) -> Vector3:
	var ship := who.boat() as Balloon
	if ship == null or ship.berth == Berth.BUILDING:
		return Vector3.ZERO
	var at := who.deck.at if who.deck.up else BalloonModel.SEATS[maxi(0, ship.rider(who.id))] as Vector3
	var ahead := Basis(Vector3.UP, who.yaw) * Vector3.FORWARD
	var here := ship.global_basis * Vector3(at.x, 0, at.z)
	# As far as the rim is away in that direction.
	var room := ship.room_ahead(here, ahead)
	var near := 1.0 - smoothstep(0.45, 0.95, room)
	return ahead * near * smoothstep(-0.30, -1.05, who.pitch)


func room_ahead(here: Vector3, ahead: Vector3) -> float:
	var b := here.dot(ahead)
	return -b + sqrt(maxf(0.0, b * b - here.length_squared() + BalloonModel.FLOOR_R ** 2))


## Added to our own eyes.
static func eyes_out(who: Player) -> Vector3:
	return leaning(who) * 0.40


## And everybody sees us do it.
static func lean(who: Player, critter: Critter) -> void:
	if who.boat() is not Balloon:
		if critter.has_meta("leans"):
			critter.remove_meta("leans")
			critter.rotation.x = 0.0
			critter.working = 0.0
		return
	critter.set_meta("leans", true)
	var much := leaning(who).length()
	critter.rotation.x = lerpf(critter.rotation.x, -0.42 * much, 0.15)
	# A paw up on the handle of the burner.
	critter.working = lerpf(critter.working, 0.0 if who.deck.up else 2.35, 0.12)
