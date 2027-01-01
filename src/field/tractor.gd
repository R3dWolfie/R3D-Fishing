class_name Tractor
extends Ship
## The little tractor. To the yard, to seats, to saves and to the net it's one more ship: whoever sits in front
## steers it on their own computer, the host checks every step, its dock is a shed (TractorShed). What's different is
## that it rolls on the ground, pulls a trailer, and has something hooked on in front (FieldWork). It stops for
## players and never pushes them. For islanders it slows down and they step out of its way (out_of_way). It goes
## round or stops at everything that's solid, and so does its trailer.

const WALK := 3.9                      # metres a second
const RUSHES := 5.3
const WORKS := 3.4                     # with its tool over a field
const CRAWL := 1.15                    # with an empty jar
const TURN := 1.25
const FULL := 75.0                     # sparks in its jar
const USES := 0.30                     # a second, driving. Half as much again while it works
const DEEP := -0.28                    # no further into the sea than this
const STEEP := 0.62                    # metres up for a metre along
const STEP := 0.34                     # a kerb it climbs, and how deep it goes down one
const DROP := 0.62
const NOSE := 1.95                     # from its middle to the end of its tool
const TAIL := 4.15                     # and to the end of its trailer
const WIDE := 0.95
const BOX := Vector3(1.66, 0.55, 2.0)  # of the trailer, for walls
const BOX_AT := Vector3(0, 0.66, 0.10) # its middle, from where its wheels stand
const SWING := 0.75                    # so far a wall turns the trailer on its hook before the tractor has to stop
const INSIST := 0.8                    # seconds of pushing on after which it comes through all the same
const SLOW := 0.9                      # past islanders, metres a second
const ROOM := 1.1                      # where it begins to slow down for somebody
const BENT := 0.95                     # the most the trailer turns from it
const LAMP_OUT := Vector3(0, 0.98, -1.42)
const TOOLS := ["Plough", "Seeder", "Water barrel", "Picker"]
const FOLK := "folk"                   # everybody who is drawn as a NeighbourActor
const PLOUGH := 0
const SOW := 1
const WATER := 2
const PICK := 3

var tool := PLOUGH
var water := 1.0                       # in its barrel, 0 to 1
var busy := 0.0                        # until when it was seen working, by our own clock
var cart := Transform3D()              # the trailer as it's drawn, in the world
var _hook_was := Vector3.INF
var _held := 0.0                       # how long the trailer has kept it from going on. Below 0 it may pass
var _caught := false
var _axle := Vector3.INF               # its wheels, level, and where they stand
var _cart_node: Node3D
var _cart_model := {}
var _cart_grip: Area3D
var _cart_lean := Vector2.ZERO
var _lie := Basis.IDENTITY             # how the ground tips it
var _high := 0.0
var _feet := [Vector3.INF, 0.0, Basis.IDENTITY]
var _turned := [0.0, 0.0]
var _bump := 0.0
var _putt := 0.0
var _creaks := 1.0
var _loaded := ""
var _beep := 0.0
var _rose: CPUParticles3D
var _tool_low := 0.0
var _charge_left := 0.0

static var _shape: CapsuleShape3D
static var _box: BoxShape3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	process_priority = -5
	_body = Node3D.new()
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body)
	crew.resize(spec.seats.size())
	_model = TractorModel.dress(_body)
	_cart_node = Node3D.new()
	_cart_node.top_level = true
	_cart_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cart_node)
	_cart_model = TractorModel.trailer(_cart_node)
	_grip = _handle(self, Vector3(1.5, 1.5, 2.7), Vector3(0, 0.85, -0.25))
	_cart_grip = _handle(_cart_node, Vector3(1.6, 0.95, 2.1), Vector3(0, 0.72, 0.05))
	_cart_grip.set_meta("trailer", true)
	_spot = SpotLight3D.new()
	_spot.position = LAMP_OUT
	_spot.rotation.x = -0.20
	_spot.light_color = Color("fff0c9")
	_spot.spot_angle = 42.0
	_spot.spot_attenuation = 0.8
	_spot.distance_fade_enabled = true
	_spot.distance_fade_begin = 60.0
	_spot.distance_fade_length = 20.0
	_body.add_child(_spot)
	_rose = _rain()
	look_finished()


func _handle(on: Node3D, size: Vector3, at: Vector3) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = GRIP_LAYER
	area.collision_mask = 0
	area.monitorable = false
	area.monitoring = false
	area.set_meta("walnut", id)
	var box := BoxShape3D.new()
	box.size = size
	var col := CollisionShape3D.new()
	col.shape = box
	col.position = at
	area.add_child(col)
	on.add_child(area)
	return area


# ------------------------------------------------------------------ what a ship has to say

func dives() -> bool:
	return false


func floats() -> bool:
	return true                          # let go of in its shed, not lifted out of it


func has_deck() -> bool:
	return false


func sits(_seat: int) -> bool:
	return true


func can_fish(_seat: int) -> bool:
	return false


func at_surface() -> bool:
	return true


func push() -> float:
	return 0.0


func depth_limit() -> float:
	return 0.0


func view_push(_delta: float) -> float:
	return 0.0


func slots() -> int:
	return 24


func lamp_at() -> Vector3:
	return LAMP_OUT


## Close enough to get on or to look into its trailer, from either end.
func in_reach(who: Player) -> bool:
	return Shipyard.near(who, global_position + Vector3.UP * 0.8, REACH + 0.6) or Shipyard.near(who, cart.origin + Vector3.UP * 0.7, REACH + 0.6)


func empty() -> bool:
	return jar <= 0.002


func climb_limit() -> float:
	return 5.0


func top_speed(rush := false) -> float:
	return CRAWL if empty() else (RUSHES if rush else WALK)


func speed_limit() -> float:
	return RUSHES + 0.3


## Of the seats only the driver's is on the tractor itself.
func seat_pose(seat: int, render := false) -> Transform3D:
	if seat > 0:
		return Transform3D(Basis(Vector3.UP, cart_yaw()), cart * (spec.seats[seat] as Vector3))
	var pose := get_global_transform_interpolated() if render else global_transform
	pose.origin = pose * (_body.transform * (spec.seats[0] as Vector3))
	return pose


func seat_turn(seat: int) -> float:
	return angle_difference(rotation.y, cart_yaw()) if seat > 0 else 0.0


## How whoever sits there is tipped.
func seat_lean(seat: int) -> Basis:
	if seat > 0:
		return cart.basis.orthonormalized() * Basis(Vector3.UP, cart_yaw()).inverse()
	return drawn().basis.orthonormalized() * get_global_transform_interpolated().basis.orthonormalized().inverse()


func eye_drop(_up: bool, _asleep: bool) -> float:
	return 0.13


## The view tips with the slope, but only a hint of it.
func view_lean() -> Basis:
	var seat := rider(Net.my_id()) if Net.active else -1
	return Basis.IDENTITY.slerp(seat_lean(maxi(seat, 0)), 0.25 * float(Settings.now.sway))


func cart_yaw() -> float:
	var back := cart.basis.z
	return atan2(back.x, back.z)


# ------------------------------------------------------------------ the ground

## What it would stand on here: earth, a field, a floor. INF where there's nothing near. What is higher than a
## kerb is no ground but something in the way, and for the hull.
func ground(at: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y + 0.95, at.z), Vector3(at.x, at.y - 1.5, at.z), World.SOLID)
	var skip: Array[RID] = []
	for i in 4:
		ray.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			break
		if hit.position.y <= at.y + STEP or hit.collider is Terrain:
			return hit.position.y
		skip.append(hit.rid)
	return INF


func waterline(at: Vector3) -> float:
	var y := ground(at)
	return y if is_finite(y) else at.y


func limits(at: Vector3, _air := false) -> Vector3:
	var flat := SeaMap.hold(Vector2(at.x, at.z), 0.8)
	return Vector3(flat.x, waterline(Vector3(flat.x, at.y, flat.y)), flat.y)


func hull_at(at: Vector3, heading := INF) -> PhysicsShapeQueryParameters3D:
	if _shape == null:
		_shape = CapsuleShape3D.new()
		_shape.radius = 0.56
		_shape.height = 2.5
	var yaw := rotation.y if is_inf(heading) else heading
	var turn := Basis(Vector3.UP, yaw)
	# It tips with the land, or its nose would touch every ramp.
	var long := turn * Vector3.FORWARD
	var front := ground(at + long * 0.9)
	var back := ground(at - long * 0.6)
	var rise := clampf((front - back) / 1.5, -0.7, 0.7) if is_finite(front) and is_finite(back) else 0.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.transform = Transform3D(turn * Basis(Vector3.RIGHT, atan(rise)) * Basis(Vector3.RIGHT, PI / 2), at + Vector3.UP * 0.92 + long * 0.22)
	q.collision_mask = 1                 # the land itself is the wheels' business
	return q


func touches(at: Vector3, heading := INF) -> int:
	return get_world_3d().direct_space_state.intersect_shape(hull_at(at, heading), 8).size()


func fits(at: Vector3, heading := INF) -> bool:
	return touches(at, heading) == 0


## Could its wheels go from here to there? Not into the sea, over an edge or up a wall. Where it stands wrong
## already any way that's better is fine, so it always gets out again.
func rolls(from: Vector3, to: Vector3) -> bool:
	if not is_finite(ground(to)):
		return false
	var along := Vector2(to.x - from.x, to.z - from.z).length()
	var up := to.y - from.y
	if up > STEP or up < -DROP:
		return false
	var land := yard.world.terrain
	if to.y < DEEP and up < 0.0:
		return false
	if land.is_cut(to.x, to.z) and not land.is_cut(from.x, from.z):
		return false
	if absf(land.height(to.x, to.z) - to.y) < 0.2 and up > 0.0 and along > 0.0005:
		var steep := Vector3((land.height(to.x + 0.6, to.z) - land.height(to.x - 0.6, to.z)) / 1.2, 0, (land.height(to.x, to.z + 0.6) - land.height(to.x, to.z - 0.6)) / 1.2)
		if steep.length() > STEEP and steep.dot(to - from) > 0.0:
			return false
	return true


## In small steps, so nothing is jumped over, whatever a guest says.
func sweep(from: Vector3, step: Vector3) -> Vector3:
	var flat := Vector3(step.x, 0, step.z)
	var n := clampi(ceili(flat.length() / 0.25), 1, 12)
	var at := from
	for i in n:
		var to := limits(at + flat / n)
		if not rolls(at, to):
			break
		if touches(to) > touches(at):        # what it's in already it may leave
			break
		at = to
	return at


# ------------------------------------------------------------------ driving

func pilot(delta: float, steer: Vector2, _rise: float, rush := false) -> bool:
	var going := motion.dot(global_basis * Vector3.FORWARD)
	var pace := top_speed(rush)
	if not empty() and FieldWork.over(self):
		pace = minf(pace, WORKS)
	var wanted := -steer.y * pace * (1.0 if steer.y < 0.0 else 0.55)
	var room := space(signf(wanted)) if wanted != 0.0 else INF
	if wanted != 0.0 and absf(wanted) > SLOW and folk_near(signf(wanted)):
		wanted = signf(wanted) * SLOW
	if room < ROOM:
		wanted *= clampf((room - 0.15) / (ROOM - 0.15), 0.0, 1.0)
		if room < 0.4 and _beep <= 0.0:
			_beep = 2.6
			yard.world.fields.ask("horn", id)
	_beep -= delta
	# It turns on its wheels, and slowly on the spot. Backwards the other way round, like anything with wheels.
	var grip := clampf(absf(going) / 1.3, 0.34, 1.0)
	var want_spin := steer.x * TURN * grip * (-1.0 if going < -0.25 and steer.y > 0.0 else 1.0) * (0.6 if empty() else 1.0)
	spin = lerpf(spin, want_spin, 1.0 - exp(-7.0 * delta))
	var heading := wrapf(rotation.y - spin * delta, -PI, PI)
	_held = minf(_held + delta, 0.0) if _held < 0.0 else (_held if _caught else maxf(_held - delta, 0.0))
	_caught = false
	if absf(spin) > 0.0005:
		if touches(global_position, heading) <= touches(global_position) and hauls(global_position, heading, delta * 0.3):
			rotation.y = heading
		else:
			spin = 0.0
	going = move_toward(going, wanted, delta * (7.0 if absf(wanted) < absf(going) else 3.4))
	_roll_on(delta, going)
	return false


func _roll_on(delta: float, going: float) -> void:
	var from := global_position
	var ahead := global_basis * Vector3.FORWARD
	if absf(going) < 0.002:
		motion = Vector3.ZERO
		var still := limits(from)
		if absf(still.y - from.y) < STEP:
			global_position.y = still.y
		return
	var step := ahead * going * delta
	var to := sweep(from, step)
	if to.distance_squared_to(from + Vector3(step.x, to.y - from.y, step.z)) > 0.000001:
		# Along whatever it touches, slower.
		for side: float in [0.5, -0.5, 1.0, -1.0]:
			var slip := sweep(from, step.rotated(Vector3.UP, side) * 0.55)
			if slip.distance_squared_to(from) > to.distance_squared_to(from) + 0.0000001:
				to = slip
	if to != from and not hauls(to, rotation.y, delta * (1.0 if going > 0.0 else 0.3)):
		to = from
	global_position = to
	var went := (to - from) / maxf(delta, 0.0001)
	var along := Vector3(went.x, 0, went.z).dot(ahead)
	motion = ahead * (going if absf(along) > absf(going) * 0.5 else along)


func float_idle(delta: float) -> void:
	spin = move_toward(spin, 0.0, delta * 4.0)
	_roll_on(delta, move_toward(motion.dot(global_basis * Vector3.FORWARD), 0.0, delta * 6.0))


## The waves are none of its business.
func ride_along() -> void:
	pass


## Would the trailer come along to there? It swings on its hook as far as walls make it. What it's in already it
## may leave, and whoever keeps pushing gets through in the end, later backwards, so it never stays stuck.
func hauls(at: Vector3, heading: float, delta: float) -> bool:
	if _held < 0.0 or not _axle.is_finite() or berth != Berth.FREE or _cart_way(at, heading) != Vector3.ZERO or _cart_way(global_position, rotation.y) == Vector3.ZERO:
		return true
	_caught = true
	_held += delta
	if _held > INSIST:
		_held = -1.2
	return false


## Which way the trailer lies behind the hook when the tractor stands there: the way it's pulled, or beside the
## wall that's in between. ZERO when it fits nowhere.
func _cart_way(at: Vector3, heading: float) -> Vector3:
	var turn := Basis(Vector3.UP, heading)
	var hook := at + turn * TractorModel.HITCH
	var back := turn * Vector3.BACK
	var bent := clampf(back.signed_angle_to((_axle - Vector3(hook.x, 0, hook.z)).normalized(), Vector3.UP), -BENT, BENT)
	return _beside_walls(Vector3(hook.x, at.y, hook.z), back, bent)


func _beside_walls(hook: Vector3, back: Vector3, bent: float) -> Vector3:
	var least := BENT + 0.3
	for i in int(SWING / 0.05) * 2 + 1:
		var angle := bent + 0.05 * ((i + 1) / 2) * (1.0 if (i % 2 == 0) == (bent < 0.0) else -1.0)      # towards straight first
		if absf(angle) < least and _cart_fits(hook, back.rotated(Vector3.UP, angle)):
			return back.rotated(Vector3.UP, angle)
	return Vector3.ZERO


func _cart_fits(hook: Vector3, out: Vector3) -> bool:
	if _box == null:
		_box = BoxShape3D.new()
		_box.size = BOX
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _box
	var turn := Basis(Vector3(out.z, 0, -out.x), Vector3.UP, out)
	var foot := hook + out * TractorModel.AXLE
	var y := ground(foot)
	if is_finite(y):
		foot.y = y
	# It lies between its hook and its wheels, as the land goes.
	q.transform = Transform3D(turn * Basis(Vector3.RIGHT, atan((hook.y - foot.y) / TractorModel.AXLE)), foot + turn * BOX_AT)
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# ------------------------------------------------------------------ people

## An islander stands or walks close in front of it, or behind its trailer: it goes slowly until they're aside.
func folk_near(way: float) -> bool:
	for who: NeighbourActor in get_tree().get_nodes_in_group(FOLK):
		if not who.visible or who.deck != null or who.global_position.distance_squared_to(global_position) > 49.0:
			continue
		var here := (cart.affine_inverse() if way < 0.0 else global_transform.affine_inverse()) * who.global_position
		var far := here.z - 1.3 if way < 0.0 else -here.z - NOSE
		if absf(here.y) < 1.7 and absf(here.x) < WIDE + 0.25 and far > -0.5 and far < 1.6:
			return true
	return false


## How far somebody at `at` has to be to the side of every tractor near by, moving or not. Everybody sees them
## step aside on their own screen, whatever they were doing. `was` is where they went a moment ago.
static func out_of_way(world: World, at: Vector3, was: Vector3) -> Vector3:
	for t: Tractor in world.fields.tractors():
		if t.global_position.distance_squared_to(at) > 49.0:
			continue
		var pace := t.motion.dot(t.global_basis * Vector3.FORWARD) if t.berth == Berth.FREE else 0.0
		for box: Array in [[t.global_transform, -NOSE - 0.25 - maxf(pace, 0.0) * 0.55, 1.1], [t.cart, -1.5, 1.35 + maxf(-pace, 0.0) * 0.55]]:
			var here: Vector3 = (box[0] as Transform3D).affine_inverse() * at
			if absf(here.y) > 1.5 or absf(here.x) > WIDE + 0.36 or here.z < box[1] or here.z > box[2]:
				continue
			var side := (box[0] as Transform3D).basis.x.slide(Vector3.UP).normalized()
			var first := signf(was.dot(side)) if was.length_squared() > 0.01 else (-1.0 if here.x < 0.0 else 1.0)
			for way: float in [first, -first]:
				var step := side * (way * (WIDE + 0.38) - here.x)
				var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + step + side * way * 0.25 + Vector3.UP * 0.6, 1)
				if t.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					return step
	return Vector3.ZERO


## Metres to the nearest player in the way, in front of it or behind its trailer. INF when nobody is.
func space(way: float) -> float:
	var least := INF
	for who: Player in yard.world.players.values():
		if rider(who.id) >= 0:
			continue
		var here := to_local(who.global_position if who.local else who.net_position)
		if absf(here.y) > 1.7:
			continue
		if way < 0.0:
			var seen := cart.affine_inverse() * (who.global_position if who.local else who.net_position)
			if absf(seen.x) < WIDE + 0.3 and seen.z > 0.0:
				least = minf(least, seen.z - 1.4)
		elif absf(here.x) < WIDE + 0.3 and here.z < 0.0:
			least = minf(least, -here.z - NOSE - 0.25)
	return maxf(least, 0.0) if is_finite(least) else INF


## Somebody who stands where it is, or where its trailer is, steps aside. Walls still hold them.
static func aside(who: Player) -> Vector3:
	var push := Vector3.ZERO
	for t: Tractor in who.world.fields.tractors():
		if t.rider(who.id) >= 0 or t.global_position.distance_squared_to(who.global_position) > 36.0:
			continue
		push += _out_of(t.global_transform, Vector2(0.95, 1.55), 0.25, who.global_position)
		push += _out_of(t.cart, Vector2(1.0, 1.30), 0.0, who.global_position)
	return push.limit_length(2.6)


static func _out_of(box: Transform3D, half: Vector2, middle: float, at: Vector3) -> Vector3:
	var here := box.affine_inverse() * at
	here.z += middle
	if here.y > 1.5 or here.y < -1.2 or absf(here.x) > half.x or absf(here.z) > half.y:
		return Vector3.ZERO
	var side := half.x - absf(here.x) < half.y - absf(here.z)
	var deep := minf(half.x - absf(here.x), half.y - absf(here.z))
	var way := box.basis * (Vector3(-1.0 if here.x < 0.0 else 1.0, 0, 0) if side else Vector3(0, 0, -1.0 if here.z < 0.0 else 1.0))
	way.y = 0.0
	return way.normalized() * minf(deep * 5.0, 2.4)


# ------------------------------------------------------------------ its shed

func dock_near() -> Base.Piece:
	if berth != Berth.FREE:
		return null
	for p: Base.Piece in yard.world.fields.sheds():
		if not yard.berths.has(p.id) and not yard._removing.has(p.id) and p.pos.distance_squared_to(global_position) < 2.0:
			return p
	return null


func settles_in(shed: Base.Piece) -> bool:
	return Vector2(global_position.x - shed.pos.x, global_position.z - shed.pos.z).length() < 1.0 and motion.length() < 0.3


## The last bit by itself: to the middle, and straight.
func come_in(delta: float) -> void:
	var shed := yard.dock_piece(dock)
	if shed == null:
		yard._release(self)
		return
	var home_ := TractorShed.held_at(shed)
	var from := global_position
	var to := from.move_toward(Vector3(home_.x, from.y, home_.z), delta * 0.9)
	global_position = limits(to)
	var yaw := yard._berth_yaw(self, shed)
	rotation.y = rotate_toward(rotation.y, yaw, delta * 1.2)
	motion = Vector3.ZERO
	blocked_since = yard._time if blocked_since < 0.0 else blocked_since
	if Vector2(global_position.x - home_.x, global_position.z - home_.z).length() < 0.02 and absf(angle_difference(rotation.y, yaw)) < 0.02 or yard._time - blocked_since > 4.0:
		blocked_since = -1.0
		yard._hold(self, shed)


## Beside it, on the left first, and never into a wall. When there's no free spot at all, on its bonnet.
func way_out(seat: int) -> Vector3:
	var space_ := get_world_3d().direct_space_state
	var middle := seat_pose(seat).origin
	var turn := rotation.y if seat == 0 else cart_yaw()
	for far: float in [1.45, 1.9, 2.5, 3.2]:
		for i in 12:
			var a := turn + PI / 2 + TAU / 12.0 * ((i + 1) / 2) * (1.0 if i % 2 else -1.0)
			var high := middle + Vector3(-sin(a), 0, -cos(a)) * far + Vector3.UP * 0.9
			var hit := space_.intersect_ray(PhysicsRayQueryParameters3D.create(high, high - Vector3.UP * 3.4, World.SOLID))
			if hit.is_empty() or hit.normal.y < 0.68 or hit.position.y < Ocean.height(high.x, high.z) - 0.9:
				continue
			var at: Vector3 = hit.position + Vector3.UP * 0.035
			if _out_of(global_transform, Vector2(1.0, 1.6), 0.25, at) == Vector3.ZERO and _out_of(cart, Vector2(1.05, 1.35), 0.0, at) == Vector3.ZERO and yard._exit_clear(middle + Vector3.UP * 1.0, at):
				return at
	return global_position + Vector3.UP * 1.4


# ------------------------------------------------------------------ what's kept

func card() -> Dictionary:
	return {"tool": tool, "wet": water}


func apply(data: Dictionary) -> void:
	var t: Variant = data.get("tool", 0)
	tool = clampi(int(t), 0, TOOLS.size() - 1) if t is int or t is float else 0
	var w: Variant = data.get("wet", 1.0)
	water = clampf(float(w), 0.0, 1.0) if (w is float or w is int) and is_finite(float(w)) else 1.0


## Host: sparks it uses, and what it gets in its shed.
func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	if berth == Berth.FREE and crew[0] != 0:
		if motion.length_squared() > 0.06 and jar > 0.0:
			var before := jar
			jar = maxf(0.0, jar - USES * (1.5 if FieldWork.at_it(self) else 1.0) * delta / FULL)
			if before > 0.0 and jar <= 0.0:
				yard._result(crew[0], 0, "The jar is empty. It still crawls home to its shed")
				yard._publish(self)
		return
	if berth == Berth.FREE and not occupied() and yard._time > clear_until:
		var shed := dock_near()
		if shed != null and settles_in(shed):
			yard._start_lift(self, shed)
		return
	if berth != Berth.HELD:
		return
	_charge_left -= delta
	if _charge_left > 0.0:
		return
	_charge_left = 0.25
	if jar < 1.0:
		jar = minf(1.0, jar + float(yard._take_power.call(dock, minf(FieldData.DRAW * 0.25, (1.0 - jar) * FULL))) / FULL)
	if water < 1.0:
		var was := int(water * 10.0)
		water = minf(1.0, water + 0.02)
		if int(water * 10.0) != was or water >= 1.0:
			yard._publish(self)


# ------------------------------------------------------------------ how it looks

func look_finished() -> void:
	_spot.spot_range = 24.0
	_spot.light_energy = 7.0
	_spot.visible = lamp and berth != Berth.BUILDING
	(_model.wick as MeshInstance3D).set_instance_shader_parameter("paint", Color(1, 1, 1, 0))
	for i in TOOLS.size():
		(_model.tools[i] as Node3D).visible = i == tool
	_dress_load()


## The things on the trailer are the things on the trailer.
func _dress_load() -> void:
	var list: Array = []
	for item: String in PackOrder.tidy_order(items):
		for n in clampi(ceili(int(items[item]) / 20.0), 1, 3):
			list.append(item)
	list = list.slice(0, TractorModel.LOAD)
	if str(list) == _loaded or Net.dedicated:
		return
	_loaded = str(list)
	var root: Node3D = _cart_model.load
	for old in root.get_children():
		root.remove_child(old)
		old.queue_free()
	for i in list.size():
		var mesh := Items.mesh_of(list[i])
		if mesh == null:
			continue
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = Scenery.material()
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		root.add_child(m)
		CafeView._fit_mesh(m, 0.33)
		m.rotation.y = i * 2.4
		m.position = Vector3(-0.48 + 0.32 * (i % 4) + 0.10 * (i / 4 % 2), 0.545 - mesh.get_aabb().position.y * m.scale.y, 0.08 + 0.34 * (i / 4))
		Settings.draw_until(m, 50.0)


## Little drops in front of the barrel.
func _rain() -> CPUParticles3D:
	var drops := CPUParticles3D.new()
	drops.amount = 70
	drops.lifetime = 0.42
	drops.emitting = false
	drops.local_coords = false
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(0.80, 0.01, 0.03)
	drops.direction = Vector3(0, -0.5, -1)
	drops.spread = 24.0
	drops.initial_velocity_min = 0.7
	drops.initial_velocity_max = 1.3
	drops.gravity = Vector3(0, -5.5, 0)
	var bead := SphereMesh.new()
	bead.radius = 0.016
	bead.height = 0.045
	bead.radial_segments = 5
	bead.rings = 2
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.74, 0.93, 1.0, 0.75)
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.roughness = 0.2
	bead.material = skin
	drops.mesh = bead
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.position = TractorModel.TOOL_AT + Vector3(0, 0.26, -0.16)
	_body.add_child(drops)
	return drops


func _process(delta: float) -> void:
	var pose := get_global_transform_interpolated()
	_settle(pose, delta)
	_follow_cart(pose, delta)
	if Net.dedicated:
		return
	var camera := get_viewport().get_camera_3d()
	var far := camera.global_position.distance_to(pose.origin) if camera != null else INF
	if far > 120.0:
		return
	var going := motion.dot(pose.basis * Vector3.FORWARD) if berth == Berth.FREE else 0.0
	_turned[0] = fposmod(float(_turned[0]) - going * delta / TractorModel.BIG, TAU)
	_turned[1] = fposmod(float(_turned[1]) - going * delta / TractorModel.SMALL, TAU)
	var steer := clampf(-spin * 0.42, -0.5, 0.5)
	for i in 4:
		(_model.wheels[i] as Node3D).basis = Basis(Vector3.UP, steer if i > 1 else 0.0) * Basis(Vector3.RIGHT, float(_turned[0 if i < 2 else 1]))
	(_model.helm as Node3D).basis = Basis(Vector3.RIGHT, 0.62) * Basis(Vector3.UP, steer * 3.0)
	for w: Node3D in _cart_model.wheels:
		w.rotation.x = float(_turned[0]) * TractorModel.BIG / TractorModel.CART
	(_model.sparks as Node3D).scale = Vector3(1.0, maxf(0.06, jar), 1.0) * (1.0 + 0.02 * sin(Clock.now * 5.0))
	(_model.shade as Node3D).rotation = Vector3(0.05 * sin(Clock.now * 1.3) + 0.018 * going, 0, 0.05 * sin(Clock.now * 1.7 + 1.0) - spin * 0.08)
	var at_it := FieldWork.at_it(self)
	_tool_low = lerpf(_tool_low, 1.0 if at_it else 0.0, 1.0 - exp(-7.0 * delta))
	(_model.tools[tool] as Node3D).position = TractorModel.TOOL_AT + Vector3.UP * lerpf(0.20, 0.10 if tool != PLOUGH else 0.05, _tool_low) + Vector3.UP * (0.012 * sin(Clock.now * 24.0) * _tool_low if tool == PLOUGH else 0.0)
	(_model.reel as Node3D).rotation.x -= delta * (1.2 * going + 5.0 * _tool_low)
	(_model.drum as Node3D).rotation.x -= delta * going / 0.12 * _tool_low
	_rose.emitting = at_it and tool == WATER and water > 0.0 and far < 70.0
	_sounds(delta, far, absf(going), at_it)


## On four wheels: the ground under each, and the tractor as it lies on them.
func _settle(pose: Transform3D, delta: float) -> void:
	if _feet[0].distance_squared_to(pose.origin) > 0.0004 or Engine.get_process_frames() % 40 == id % 40:
		var turn := pose.basis.orthonormalized()
		var high: Array[float] = []
		for w: Vector3 in TractorModel.WHEELS:
			var foot := pose.origin + turn * Vector3(w.x, 0, w.z)
			var y := ground(foot)
			high.append(clampf(y - pose.origin.y, -0.7, 0.7) if is_finite(y) else 0.0)
		var long := (high[0] + high[1] - high[2] - high[3]) * 0.5 / (TractorModel.WHEELS[0].z - TractorModel.WHEELS[2].z)
		var wide := (high[1] + high[3] - high[0] - high[2]) * 0.5 / 1.21
		_feet = [pose.origin, (high[0] + high[1] + high[2] + high[3]) * 0.25 + 0.06 * long, Basis(Vector3.RIGHT, -atan(long)) * Basis(Vector3.BACK, atan(wide))]
	var share := 1.0 - exp(-13.0 * delta)
	_lie = _lie.slerp(_feet[2], share).orthonormalized()
	_high = lerpf(_high, _feet[1], share)
	var pace := motion.length() if berth == Berth.FREE else 0.0
	_bump += delta * (2.0 + pace * 3.4)
	var shake := minf(pace / WALK, 1.0)
	_body.basis = _lie * Basis.from_euler(Vector3(0.010 * sin(_bump * 1.7), 0, 0.014 * sin(_bump * 1.13) + spin * 0.030) * shake)
	_body.position.y = _high + 0.012 * absf(sin(_bump * 1.4)) * shake


## The trailer goes where its hook goes. Backwards it would fold up, so it's kept fairly straight.
func _follow_cart(pose: Transform3D, delta: float) -> void:
	var hook := pose * (_body.transform * TractorModel.HITCH)
	if _hook_was.distance_squared_to(hook) < 0.0000001 and berth in [Berth.HELD, Berth.FREE] and Engine.get_process_frames() % 30 != id % 30:
		return                               # nothing moves: it lies as it lay
	_hook_was = hook
	var level := Vector3(hook.x, 0, hook.z)
	var back := pose.basis * Vector3.BACK
	back = Vector3(back.x, 0, back.z).normalized()
	if not _axle.is_finite() or _axle.distance_squared_to(level) > 16.0:
		_axle = level + back * TractorModel.AXLE
	var out := (_axle - level).normalized()
	var bent := back.signed_angle_to(out, Vector3.UP)
	if motion.dot(back) > 0.05:
		bent = move_toward(bent, 0.0, motion.length() * delta * 0.62)
	if berth in [Berth.HELD, Berth.RISING]:
		bent = move_toward(bent, 0.0, delta * 0.8)
	bent = clampf(bent, -BENT, BENT)
	var clear := _beside_walls(Vector3(hook.x, pose.origin.y, hook.z), back, bent) if berth == Berth.FREE else Vector3.ZERO
	out = clear if clear != Vector3.ZERO else back.rotated(Vector3.UP, bent)
	_axle = level + out * TractorModel.AXLE
	var wide := Vector3(out.z, 0, -out.x)
	var here := Vector3(_axle.x, hook.y, _axle.z)
	var left := ground(here - wide * 0.8)
	var right := ground(here + wide * 0.8)
	left = left if is_finite(left) else pose.origin.y
	right = right if is_finite(right) else pose.origin.y
	var want := Vector2((left + right) * 0.5, atan((right - left) / 1.6))
	if absf(want.x - _cart_lean.x) > 1.5:
		_cart_lean = want
	_cart_lean = _cart_lean.lerp(want, 1.0 - exp(-12.0 * delta))
	var shake := minf(motion.length() / WALK, 1.0) if berth == Berth.FREE else 0.0
	var foot := Vector3(_axle.x, _cart_lean.x + 0.010 * absf(sin(_bump * 1.9 + 1.0)) * shake, _axle.z)
	var long := (foot + Vector3.UP * 0.455 - hook).normalized()      # from the hook back over the wheels
	var up := long.cross(wide).normalized()
	cart = Transform3D(Basis(wide, up, long).orthonormalized() * Basis(Vector3.BACK, _cart_lean.y), foot)
	_cart_node.global_transform = cart


func drawn() -> Transform3D:
	return get_global_transform_interpolated() * _body.transform


func _sounds(delta: float, far: float, pace: float, at_it: bool) -> void:
	_putt -= delta
	_creaks -= delta
	if far > 34.0 or berth != Berth.FREE or crew[0] == 0:
		return
	if _putt <= 0.0:
		_putt = lerpf(0.46, 0.21, clampf(pace / RUSHES, 0.0, 1.0)) * (1.7 if empty() else 1.0)
		Sfx.play_at("tractor_putt", global_position + Vector3.UP * 0.8, -21.0 + 4.0 * clampf(pace / WALK, 0.0, 1.0), (0.92 + 0.22 * pace / WALK) * randf_range(0.98, 1.02) * (0.8 if empty() else 1.0), 26.0)
	if _creaks <= 0.0 and pace > 0.6:
		_creaks = randf_range(1.6, 3.4)
		Sfx.play_at("walnut_wood", cart.origin, -25.0, randf_range(1.1, 1.35), 14.0)
	if at_it and tool == WATER and water > 0.0 and fmod(Clock.now, 0.7) < delta:
		Sfx.play_at("pour", to_global(TractorModel.TOOL_AT), -19.0, randf_range(1.15, 1.3), 16.0)
