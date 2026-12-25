class_name Crumpet
extends Ship
## A very old, very big turtle with a meadow on its back. To everybody's feet, hands and eyes it's
## a ship with a deck, so whatever works on a deck works on it. But it's in nobody's dock and in no
## list of ships: there's one in every world, and where it is follows from the clock (CrumpetWay).
## Only when somebody steered it, or built where it wants to go, the host makes a plan of its own
## and tells everybody.

const ID := 1000000
const SEATS_FOR := 64
const SPEED := 1.75                     # steered, and with the run key
const SPEED_FAST := 2.5
const BOARD := 3.6                      # how far from its shell somebody can climb on
const ARM := 4.5                        # and from its mouth, to hold out something to eat
const NEAR := 260.0
const SHADE := 12.0                     # how far round its shell fish like to be
const APPLES_BACK := 0.22               # the part of the day they're ripe again

var world: World
var plan := {}                          # {at, yaw, legs, until}: off its round, see _plan_on
var fed := 0
var apples_day := -1
var apples_gone := 0                    # which of them were picked today, a bit each
var kept := {}                          # who was on it when they left: name -> place
var face: CrumpetFace
var kids: CrumpetKids
var chart: CrumpetChart
var model := {}
var today := 0.0                        # the clock in days, as of the last tick
var wake_at := Vector3.INF              # the host put us back where we stood
var _legs: Array[CrumpetWay.Leg] = []
var _pending := {}                      # what we gave out of our pack, until the host has it
var _receipt := 0
var _asked := {}                        # host: when somebody last asked for something
var _places := {}                       # where each of them stood last
var _led := {}                          # when its fish last moved house
var _names := {}                        # and who's on it, since nobody has a name any more when a world closes
var _coming := Vector3.INF              # where we'll stand, once the host lets us on
var _coming_at := -9.0
var _think_left := 1.0
var _send_left := 0.0
var _far_left := 0.0
var _seen := false
var _shape: ConvexPolygonShape3D


func _init() -> void:
	kind = "crumpet"
	id = ID
	title = "Crumpet"
	var seats: Array[Vector3] = [CrumpetHull.SEAT]
	for i in SEATS_FOR:
		seats.append(Vector3(0, 1.4, 6.0))
	spec = {"name": "Crumpet", "about": "", "speed": SPEED, "turn": 0.30, "helm": 1.3, "dives": false, "seats": seats, "berth": [], "dry": 0, "seconds": 1.0, "cost": {}, "upgrades": []}
	crew.resize(seats.size())
	crew.fill(0)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	process_priority = -5
	process_physics_priority = -2       # before whoever stands on it
	yard = world.shipyard
	_body = Node3D.new()
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body)
	face = CrumpetFace.new(self)
	kids = CrumpetKids.new(self)
	chart = CrumpetChart.new(world)
	if not Net.dedicated:
		model = CrumpetModel.dress(_body)
		kids.dress(_body)
	Net.left.connect(_peer_left)
	_settle()


func reset() -> void:
	plan = {}
	_legs.clear()
	fed = 0
	apples_day = -1
	apples_gone = 0
	kept = {}
	crew.fill(0)
	lease = 0
	wake_at = Vector3.INF
	# The yard's clock starts again in every world.
	_coming = Vector3.INF
	_coming_at = -9.0
	last_pilot = 0.0
	face.reset()
	motion = Vector3.ZERO
	spin = 0.0
	_asked.clear()
	_names.clear()
	_led.clear()
	_places.clear()
	_seen = false
	kids.reset()
	chart.forget()
	_settle()


func return_pending() -> void:
	var paid := _pending.values()
	_pending.clear()
	for items: Dictionary in paid:
		Save.give(items)


# ------------------------------------------------------------------ what a deck has to say

func dives() -> bool:
	return false


func has_deck() -> bool:
	return true


func can_fish(seat: int) -> bool:
	return seat >= 0


func sits(_seat: int) -> bool:
	return true


func at_surface() -> bool:
	return true


func top_speed(rush := false) -> float:
	return SPEED_FAST if rush else SPEED


func speed_limit() -> float:
	return SPEED_FAST


func push() -> float:
	return 0.0


func depth_limit() -> float:
	return 0.0


func view_push(_delta: float) -> float:
	return 0.0


func deck_height(at: Vector3) -> float:
	return CrumpetWalk.height(at.x, at.z)


func deck_half(z: float, _high: float) -> float:
	return CrumpetHull.HALF.x * sqrt(maxf(0.0, 1.0 - pow(z / CrumpetHull.HALF.y, 2.0)))


func edge_height(_z: float) -> float:
	return CrumpetHull.RIM


func deck_ends() -> Vector2:
	return Vector2(-1.0, 1.0) * (CrumpetHull.HALF.y - 0.3)


func deck_long() -> float:
	return CrumpetHull.HALF.y


func deck_span() -> Vector3:
	return Vector3(CrumpetWalk.X * 2.0, 1.0, CrumpetWalk.Z * 2.0)


func deck_move(_from: Vector3, to: Vector3) -> Vector3:
	var at := CrumpetWalk.hold(to)
	return Vector3(at.x, CrumpetWalk.height(at.x, at.z), at.z)


func eye_drop(up: bool, _asleep: bool) -> float:
	return 0.0 if up and not (world.me != null and world.me.deck.resting) else 0.22


## Whoever sits on the head goes where the head goes.
func seat_pose(seat: int, render := false) -> Transform3D:
	var pose := get_global_transform_interpolated() if render else global_transform
	if seat == 0:
		if render and not model.is_empty():
			pose.origin = drawn() * ((model.head as Node3D).transform * (CrumpetHull.SEAT - CrumpetHead.JOINT))
		else:
			pose.origin = pose * CrumpetHull.SEAT
	else:
		pose.origin = pose * CrumpetHull.ground(spec.seats[seat])
	return pose


func hull_at(at: Vector3, heading := INF) -> PhysicsShapeQueryParameters3D:
	if _shape == null:
		_shape = ConvexPolygonShape3D.new()
		_shape.points = CrumpetHull.outline()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.transform = Transform3D(Basis(Vector3.UP, rotation.y if is_inf(heading) else heading), Vector3(at.x, 0.0, at.z))
	q.collision_mask = World.SOLID
	return q


func limits(at: Vector3, _air := false) -> Vector3:
	var flat := Vector2(at.x, at.z).limit_length(SeaMap.EDGE - 14.0)
	return Vector3(flat.x, _level(flat, rotation.y), flat.y)


## It's too big to bob: it feels half of what the waves do under its nose, middle and tail.
static func _level(at: Vector2, heading: float) -> float:
	var ahead := Vector2(-sin(heading), -cos(heading)) * 6.0
	return (Ocean.height(at.x + ahead.x, at.y + ahead.y) + Ocean.height(at.x, at.y) + Ocean.height(at.x - ahead.x, at.y - ahead.y)) / 3.0 * 0.6 + Ocean.level.x * 0.4


# ------------------------------------------------------------------ where it is

## x, which way it looks, z, at a time in days.
func pose_at(day: float) -> Vector3:
	if not plan.is_empty() and day < float(plan.until):
		var out := Vector3(plan.at.x, plan.yaw, plan.at.y)
		for leg in _legs:
			if day >= leg.from:
				out = leg.pose(day)
		return out
	return CrumpetWay.pose(day)


func swimming_at(day: float) -> bool:
	if not plan.is_empty() and day < float(plan.until):
		return _legs.any(func(leg: CrumpetWay.Leg) -> bool: return leg.moving(day))
	return CrumpetWay.moving(day)


func _settle() -> void:
	today = Clock.now / Clock.DAY
	var p := pose_at(today)
	_stand_at(Vector3(p.x, 0, p.z), p.y)


func _stand_at(at: Vector3, heading: float) -> void:
	position = Vector3(at.x, _level(Vector2(at.x, at.z), heading), at.z)
	rotation.y = heading
	target = position
	target_yaw = heading
	motion = Vector3.ZERO
	spin = 0.0
	reset_physics_interpolation()


func steered() -> bool:
	return crew[0] > 0


func _physics_process(delta: float) -> void:
	today = Clock.now / Clock.DAY
	var host := Net.active and multiplayer.is_server()
	_send_left -= delta
	var send := _send_left <= 0.0
	if send:
		_send_left = Shipyard.SEND_EVERY
	var from := global_position
	var was := rotation.y
	if Net.active and steered():
		if crew[0] == Net.my_id():
			_steer(delta, send, host)
		else:
			_toward(target, target_yaw, delta, 11.0)
			if host and yard._time - last_pilot > 0.6:
				motion = motion.move_toward(Vector3.ZERO, delta * 2.0)
	else:
		var p := pose_at(today)
		_toward(Vector3(p.x, 0, p.z), p.y, delta, 5.0)
	if not steered() or crew[0] != Net.my_id():
		var step := global_position - from
		var going := Vector3(step.x, 0, step.z) / maxf(delta, 0.001)
		motion = motion.lerp(going.limit_length(3.0), 1.0 - exp(-4.0 * delta)) if step.length() < 1.0 else Vector3.ZERO
		spin = lerpf(spin, clampf(-angle_difference(was, rotation.y) / maxf(delta, 0.001), -0.5, 0.5), 1.0 - exp(-4.0 * delta))
	if not Net.active:
		return
	if host:
		_think(delta)
		kids.live(delta)
		if send and steered():
			_tell_where(delta)
	_make_room(delta)


## Softly, so a late message or a corrected clock doesn't show. A jump of the clock is a jump.
func _toward(at: Vector3, heading: float, delta: float, quick: float) -> void:
	var flat := Vector2(global_position.x, global_position.z)
	if flat.distance_to(Vector2(at.x, at.z)) > 4.0:
		_stand_at(at, heading)
		var me := world.me
		if me != null and yard.aboard(me.id) == self:
			me.global_position = _boat_place(me)
			me.reset_physics_interpolation()
		return
	flat = flat.lerp(Vector2(at.x, at.z), 1.0 - exp(-quick * delta))
	rotation.y = lerp_angle(rotation.y, heading, 1.0 - exp(-quick * delta))
	global_position = Vector3(flat.x, _level(flat, rotation.y), flat.y)


func _boat_place(who: Player) -> Vector3:
	return deck_pose(who.deck.at).origin if who.deck.up else seat_pose(rider(who.id)).origin


# ------------------------------------------------------------------ steering

func _steer(delta: float, send: bool, host: bool) -> void:
	var me := world.me
	var move := Vector2.ZERO
	if me != null and not me.frozen and not Controls.menu_open and me.angler.state != Angler.State.FIGHT:
		move = Controls.move_vector()
	pilot(delta, move, 0.0, Controls.held("sprint"))
	last_pilot = yard._time
	if host:
		target = global_position
		target_yaw = rotation.y
	if send and not host:
		sent += 1
		_swim.rpc_id(1, lease, sent, Vector3(global_position.x, rotation.y, global_position.z))


@rpc("any_peer", "unreliable_ordered")
func _swim(on: int, seq: int, to: Vector3) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or crew[0] != peer or on != lease or seq <= accepted or seq > accepted + 96:
		return
	var waited := maxf(yard._time - last_pilot, 0.0)
	accepted = seq
	last_pilot = yard._time
	leeway = minf(leeway + waited, 1.2)
	var from := target
	if to.is_finite() and absf(to.y) <= PI + 0.02:
		var along := Vector2(to.x - from.x, to.z - from.z).length()
		var turned := absf(angle_difference(target_yaw, to.y))
		var needs := maxf((along - 0.075) / (SPEED_FAST + 0.3), (turned - 0.065) / float(spec.turn))
		if needs <= leeway:
			leeway -= maxf(needs, 0.0)
			var want := limits(Vector3(to.x, 0, to.z))
			var arrived := sweep(Vector3(from.x, want.y, from.z), Vector3(want.x - from.x, 0, want.z - from.z))
			target = arrived
			target_yaw = to.y
			if Vector2(arrived.x - to.x, arrived.z - to.z).length() < 0.08:
				return
	_correct_me.rpc_id(peer, on, Vector3(target.x, target_yaw, target.z))


@rpc("authority", "unreliable_ordered")
func _correct_me(on: int, at: Vector3) -> void:
	if crew[0] == Net.my_id() and on == lease:
		_stand_at(Vector3(at.x, 0, at.z), at.y)


## Host: where it's being steered, often to those close by and now and then to the rest.
func _tell_where(delta: float) -> void:
	_far_left -= maxf(delta, Shipyard.SEND_EVERY)
	var everybody := _far_left <= 0.0
	if everybody:
		_far_left = 1.5
	for peer: int in multiplayer.get_peers():
		var p: Player = world.players.get(peer)
		if p != null and peer != crew[0] and (everybody or p.net_position.distance_squared_to(global_position) < 200.0 * 200.0):
			_there.rpc_id(peer, lease, Vector3(target.x, target_yaw, target.z))


@rpc("authority", "unreliable_ordered")
func _there(on: int, at: Vector3) -> void:
	if on == lease and crew[0] != Net.my_id():
		target = Vector3(at.x, 0, at.z)
		target_yaw = at.y


# ------------------------------------------------------------------ the host thinks ahead

func _think(delta: float) -> void:
	_think_left -= delta
	if _think_left > 0.0:
		return
	_think_left = 1.5
	chart.look(5)
	if steered():
		return
	if not plan.is_empty() and today >= float(plan.until):
		plan = {}
		_legs.clear()
	if not fits(global_position):
		_step_aside()
		return
	var next := _next_leg()
	if next == null or next.from > today + 0.25:
		return
	if not _blocked(next):
		return
	# Somebody has built in its way, or where it wants to rest.
	_plan_on(maxf(today, next.from))


## In an older world somebody may live where the clock would have it lie. Then it lies beside.
func _step_aside() -> void:
	var at := _beside(Vector2(global_position.x, global_position.z))
	if not at.is_finite():
		return
	_stand_at(Vector3(at.x, 0, at.y), rotation.y)
	var next := _next_leg()
	_plan_on(maxf(today, next.from) if next != null else today)


## The stretch it's swimming, or the next one.
func _next_leg() -> CrumpetWay.Leg:
	if not plan.is_empty() and today < float(plan.until):
		for leg in _legs:
			if leg.to > today and leg.long > 0.5:
				return leg
		if today < float(plan.until) - 0.25:
			return null
	var n := CrumpetWay.stop_at(today)
	if n > 0:
		var now := CrumpetWay.leg(n)
		if now.to > today:
			return now
	return CrumpetWay.leg(n + 1)


func _blocked(leg: CrumpetWay.Leg) -> bool:
	if world.base.pieces.is_empty():
		return false
	var m := leg.metres(today)
	while m < leg.long:
		if m > leg.metres(today) + 3.0 and chart.crowded(leg.at(m), CrumpetChart.WIDE - 1.0):
			return true
		m += 4.0
	return chart.crowded(leg.points[-1])


## Host: from here back onto the round trip, setting off at `start` or the morning after. It goes
## to the first stop it can reach before the round leaves from there.
func _plan_on(start: float) -> void:
	var here := Vector2(global_position.x, global_position.z)
	var made := {"at": here, "yaw": rotation.y, "legs": [], "until": 0.0}
	for skip in 4:
		var n := maxi(1, CrumpetWay.stop_at(start) + skip)
		var goal := _beside(CrumpetWay.place(n))
		if not goal.is_finite():
			continue
		var path := chart.find(here, goal)
		if path.size() < 2:
			continue
		var legs := _by_day(path, start)
		var there: float = legs[-1][0] + _long(legs[-1][1]) / CrumpetWay.PACE
		var leaves := CrumpetWay.start(n + 1)
		if there > leaves - 0.05:
			continue
		legs[-1].append(CrumpetWay.look(n))
		made.legs = legs
		made.until = leaves
		if goal != CrumpetWay.place(n):
			# From beside its place it needs a way of its own to the next one, too.
			var on := chart.find(goal, CrumpetWay.place(n + 1))
			if on.size() > 1:
				var more := _by_day(on, leaves)
				if more[-1][0] + _long(more[-1][1]) / CrumpetWay.PACE < CrumpetWay.start(n + 2) - 0.05:
					more[-1].append(CrumpetWay.look(n + 1))
					made.legs.append_array(more)
					made.until = CrumpetWay.start(n + 2)
		break
	if made.legs.is_empty():
		made.until = _morning(start + 0.5) + 0.01        # no way today. It stays and looks again
	_set_plan(made)
	_share()


static func _long(path: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(1, path.size()):
		sum += path[i].distance_to(path[i - 1])
	return sum


## The first morning from `day` on, or now when it's still early enough to swim.
static func _morning(day: float) -> float:
	var part := fposmod(day, 1.0)
	if part >= CrumpetWay.GO and part < CrumpetWay.DONE - 0.08:
		return day
	return floorf(day) + CrumpetWay.GO + (1.0 if part >= CrumpetWay.GO else 0.0)


## A long way in pieces, each one done by evening: [[day it starts, points], ...].
static func _by_day(path: PackedVector2Array, start: float) -> Array:
	var out: Array = []
	var at := _morning(start)
	var piece := PackedVector2Array([path[0]])
	var room := (CrumpetWay.DONE - fposmod(at, 1.0)) * CrumpetWay.PACE
	for i in range(1, path.size()):
		var a := path[i - 1]
		while a.distance_to(path[i]) > room:
			a = a.move_toward(path[i], room)
			piece.append(a)
			out.append([at, piece])
			at = floorf(at) + 1.0 + CrumpetWay.GO
			room = (CrumpetWay.DONE - CrumpetWay.GO) * CrumpetWay.PACE
			piece = PackedVector2Array([a])
		room -= a.distance_to(path[i])
		piece.append(path[i])
	out.append([at, piece])
	return out


## Its place, or the nearest free water beside it.
func _beside(place: Vector2) -> Vector2:
	if chart.open(place):
		return place
	for far: float in [14.0, 20.0, 27.0, 36.0, 48.0]:
		for i in 12:
			var at := place + Vector2.from_angle(TAU * (i + 0.5 * fposmod(far, 2.0)) / 12.0) * far
			if chart.open(at):
				return at
	return Vector2.INF


func _set_plan(value: Dictionary) -> void:
	plan = value
	_legs.clear()
	var turn: float = plan.get("yaw", 0.0)
	for row: Array in plan.get("legs", []):
		var leg := CrumpetWay.Leg.new(row[0], row[1], turn, row[2] if row.size() > 2 else INF)
		turn = leg.after
		_legs.append(leg)


static func tidy_plan(value: Variant) -> Dictionary:
	if value is not Dictionary or value.get("at") is not Vector2 or not value.at.is_finite() or value.at.length() > SeaMap.EDGE:
		return {}
	for key: String in ["yaw", "until"]:
		if value.get(key) is not float or not is_finite(value[key]):
			return {}
	if value.get("legs") is not Array or value.legs.size() > 24:
		return {}
	for row: Variant in value.legs:
		if row is not Array or row.size() < 2 or row[0] is not float or row[1] is not PackedVector2Array or row[1].size() < 2 or row[1].size() > 900 or row.size() > 2 and (row[2] is not float or not is_finite(row[2])):
			return {}
		for p: Vector2 in row[1]:
			if not p.is_finite() or p.length() > SeaMap.EDGE:
				return {}
	return value


# ------------------------------------------------------------------ others make room

## Whoever swims or falls against it slides off, and whoever comes down on its back stands on it.
## Every step while we're not on it.
func outside(who: Player) -> void:
	if global_position.distance_squared_to(who.global_position) > 17.0 * 17.0:
		return
	var space := global_transform.affine_inverse()
	var feet := space * who.global_position
	var flat := Vector2(feet.x, feet.z)
	if not who.swimming and who.velocity.y <= 0.1 and CrumpetWalk.inside(flat, 0.0) and who._overboard <= 0.0:
		var ground := CrumpetWalk.height(feet.x, feet.z)
		if feet.y < ground + 0.12 and feet.y > ground - 1.3:
			if yard._time - _coming_at > 0.8 or not _coming.is_finite():
				_come(feet)
				Sfx.play("step", -8.0, 0.8)
			who.velocity = Vector3.ZERO
			who.global_position = global_transform * Vector3(feet.x, ground, feet.z)
			return
	if not who.swimming and (who.is_on_floor() or CrumpetWalk.inside(flat, 0.0) and feet.y > CrumpetWalk.height(feet.x, feet.z) - 0.1):
		return                             # on a pier beside it, or on the way down to it
	var push := Vector3.ZERO
	for high: float in [0.35, 0.8, 1.2]:
		push += CrumpetHull.push(feet + Vector3.UP * high, 0.38)
	if push == Vector3.ZERO:
		return
	push = global_basis * push
	if who.swimming and who.global_position.y > -1.8:
		push.y = minf(push.y, 0.0)
	push = push.limit_length(0.35)
	who.move_and_collide(push)
	var way := push.normalized()
	var into := (who.velocity - motion).dot(way)
	if into < 0.0:
		who.velocity -= way * into


## Ships slide off it, each pushed by whoever moves it. Nothing blocks anybody, so nobody gets stuck.
func _make_room(delta: float) -> void:
	for ship: Ship in yard.ships.values():
		if ship.berth != Berth.FREE or ship.global_position.distance_squared_to(global_position) > 20.0 * 20.0 or ship is Balloon:
			continue
		var i_drive := ship.crew[0] == Net.my_id()
		if not i_drive and not (multiplayer.is_server() and ship.crew[0] == 0):
			continue
		_shove(ship, delta)


func _shove(ship: Ship, delta: float) -> void:
	var half: float = CocoAside.HALF.get(ship.kind, 1.0)
	var p := global_transform.affine_inverse() * (ship.global_position + Vector3.UP * (0.33 if ship.dives() else 0.0))
	var out_ := CrumpetHull.push(p, half, not ship.dives() or ship.at_surface())
	if out_ == Vector3.ZERO:
		return
	out_ = global_basis * out_
	var way := out_.normalized()
	var into := (ship.motion - motion).dot(way)
	if into < 0.0:
		ship.motion -= way * into
	var step := way * minf(out_.length() * 2.5, 1.8 + motion.length()) * delta
	ship.global_position = ship.sweep(ship.global_position, ship.limits(ship.global_position + step) - ship.global_position)


## A float, a hook or a fish in its way: the nearest place beside it.
func beside(p: Vector3, wide := 0.45) -> Vector3:
	if global_position.distance_squared_to(p) > 15.0 * 15.0 or p.y > 3.4:
		return p
	var q := global_transform.affine_inverse() * p
	var out_ := CrumpetHull.push(q, wide, p.y > -1.6)
	return p if out_ == Vector3.ZERO else global_transform * (q + out_)


## The water beside it that way, for a fish that comes up to somebody on its back.
func beside_way(from: Vector3, way: Vector3) -> Vector3:
	var space := global_transform.affine_inverse()
	var a := space * from
	var d := (space.basis * way).normalized()
	for i in 40:
		var p := a + d * (i * 0.5)
		p.y = 0.0
		if CrumpetHull.push(p, 0.6, true) == Vector3.ZERO and not CrumpetWalk.inside(Vector2(p.x, p.z), 0.0):
			return global_transform * (p + d * 0.6)
	return from + way * 9.0


## Where a net with a long handle reaches from: the edge nearest to the fish.
func edge_near(at: Vector3) -> Vector3:
	var q := global_transform.affine_inverse() * at
	q.y = 0.0
	var on := CrumpetWalk.hold(q, 0.0)
	return global_transform * Vector3(on.x, 0.0, on.z)


## How far somebody's middle is from its shell or head.
func gap(at: Vector3) -> float:
	return CrumpetHull.gap(global_transform.affine_inverse() * at)


## Under it or beside it, where fish like the shade.
func in_shade(at: Vector3) -> bool:
	var q := global_transform.affine_inverse() * at
	return at.y > -22.0 and Vector2(q.x / (CrumpetHull.HALF.x + SHADE), q.z / (CrumpetHull.HALF.y + SHADE)).length() < 1.0


func bite_rate(at: Vector3) -> float:
	return 1.6 if in_shade(at) else 1.0


## Somewhere below it for a fish that lives there.
func shade_home(n: int, low: float, high: float) -> Vector3:
	var a := n * 2.4
	var at := global_transform * Vector3(sin(a) * 6.5, 0, cos(a) * 8.5)
	return Vector3(at.x, -clampf(lerpf(low, high, fposmod(n * 0.618, 1.0)), low, maxf(low, -world.terrain.height(at.x, at.z) - 1.0)), at.z)


## Its fish come along when it moves on, one by one.
func lead(f: Shoal.Fish) -> void:
	var there := in_shade(f.home)
	if there and today - _led.get(f.id, 0.0) < 0.02:
		return
	_led[f.id] = today
	var band: Vector2 = FishDB.get_species(f.species).depth
	f.home = shade_home(f.id * 7 + int(today * 50.0), band.x, band.y)
	if f.pos.distance_to(f.home) > 45.0:
		f.pos = f.home
	if not there:
		f.goal = f.home
		f.goal_left = 6.0


## Does it lie on the water between two places? Boats and swimmers go another way then.
func blocks(from: Vector3, to: Vector3, room := 1.4) -> bool:
	if Geometry3D.get_closest_point_to_segment(global_position, from, to).distance_squared_to(global_position) > 16.0 * 16.0:
		return false
	var space := global_transform.affine_inverse()
	var steps := maxi(1, ceili(from.distance_to(to) / 1.5))
	for i in steps + 1:
		var q := space * from.lerp(to, float(i) / steps)
		q.y = 0.0
		if CrumpetHull.push(q, room, true) != Vector3.ZERO:
			return true
	return false


## Why nothing can be built here just now, or "".
func why_not_build(at: Vector3) -> String:
	if at.y < -4.0 or at.y > 7.0 or global_position.distance_squared_to(at) > 17.0 * 17.0:
		return ""
	var q := global_transform.affine_inverse() * at
	q.y = 0.0
	return "Crumpet is lying here" if CrumpetHull.push(q, 1.9, true) != Vector3.ZERO else ""


# ------------------------------------------------------------------ getting on and off

## We'd like to stand there, in its own space.
func _come(at: Vector3) -> void:
	_coming = at
	_coming_at = yard._time
	ask("board", {"at": at})


## Up from the water or over from a boat: to the nearest place on the edge.
func climb_on(who: Player) -> void:
	var at := global_transform.affine_inverse() * who.global_position
	if yard._time - _coming_at > 0.8:
		_come(CrumpetWalk.hold(Vector3(at.x, 0, at.z), 0.5))


## Our first step on it, from Player._ride_ship.
func arrive(who: Player) -> void:
	var seat := rider(who.id)
	who.asleep = false
	who.sitting = false
	if seat == 0:
		who.yaw = rotation.y
		return
	var at := CrumpetWalk.hold(global_transform.affine_inverse() * who.global_position, 0.5)
	if wake_at.is_finite():
		at = wake_at
	elif _coming.is_finite() and yard._time - _coming_at < 6.0:
		at = _coming
	who.deck.stand(CrumpetWalk.hold(at), self)
	if who.global_position.y < 0.6 and not wake_at.is_finite():
		who.yaw = wrapf(rotation.y + atan2(at.x, at.z), -PI, PI)          # up out of the water, looking inland
		who.pitch = -0.04
	if wake_at.is_finite():
		WillowHands.waking = []
	elif who.global_position.y < 0.0:
		Sfx.play("splash", -13.0, 1.3)
	wake_at = Vector3.INF
	_coming = Vector3.INF
	if not Save.crumpet.met:
		Save.crumpet.met = true
		Save.touch()
		who.angler.message.emit("This is Crumpet. It likes vegetables")


## Down from the steering place, onto our feet where we are.
func get_up() -> void:
	_coming = CrumpetHull.SEAT
	_coming_at = yard._time
	ask("up")


func ask(action: String, data := {}) -> void:
	if Net.active:
		_ask.rpc_id(1, action, data, 0)


## Something out of our pack, that comes back when the host says no.
func offer(action: String, item: String, data := {}) -> void:
	if not Net.active or _pending.size() >= 3 or not Save.take({item: 1}):
		return
	_receipt += 1
	_pending[_receipt] = {item: 1}
	data["item"] = item
	if rpc_id(1, &"_ask", action, data, _receipt) != OK:
		_answer(_receipt, "Could not reach the host", {})


@rpc("authority", "reliable", "call_local")
func _answer(receipt: int, why: String, got: Dictionary) -> void:
	var paid: Dictionary = _pending.get(receipt, {})
	_pending.erase(receipt)
	if not why.is_empty():
		if not paid.is_empty():
			Save.give(paid)
		if world.me != null:
			world.me.angler.message.emit(why)
	if not got.is_empty() and Shipyard._good_items(got, 2):
		Save.give(got)


@rpc("any_peer", "reliable", "call_local")
func _ask(action: String, data: Dictionary, receipt: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	if who == null or data.size() > 3:
		return
	if action != "detach":
		if yard._time < float(_asked.get(peer, -1.0)):
			if receipt > 0:
				_answer.rpc_id(peer, receipt, "Give it a moment", {})
			return
		_asked[peer] = yard._time + 0.15
	match action:
		"board": _let_on(peer, who, data)
		"detach": clear_rider(peer)
		"head": _onto_head(peer, who)
		"up": _off_head(peer)
		"feed": _feed(peer, who, data, receipt)
		"apple": _pick(peer, who, data)
		"pet": kids.petted(peer, who, data)
		"sneeze": _nose(who)


func _eye_of(who: Player) -> Vector3:
	return who.eye() if who.local else who.net_position + Vector3.UP * Player.EYE


func _let_on(peer: int, who: Player, data: Dictionary) -> void:
	var ship := yard.aboard(peer)
	var at: Variant = data.get("at")
	if ship == self or who.frozen or who.asleep or at is not Vector3 or not at.is_finite():
		return
	var eye := _eye_of(who)
	if minf(gap(eye), gap(eye - Vector3.UP * 0.9)) > BOARD + (1.6 if ship != null else 0.0):
		_answer.rpc_id(peer, 0, "Come closer", {})
		return
	if ship != null:
		yard._clear_seat(ship, peer)
	_seat(peer)
	kept.erase(Net.name_of(peer))
	_share()


## A free number for somebody on its back.
func _seat(peer: int) -> void:
	for n in range(1, crew.size()):
		if crew[n] == 0:
			crew[n] = peer
			_names[peer] = Net.name_of(peer)
			yard.riders[peer] = self
			return


func clear_rider(peer: int) -> void:
	var seat := rider(peer)
	if yard.riders.get(peer) == self:
		yard.riders.erase(peer)
	if seat < 0:
		return
	crew[seat] = 0
	if seat == 0:
		_rest_here()
	_share()


## Host: somebody lost the line. Their place waits for them.
func _peer_left(peer: int, who: String) -> void:
	_asked.erase(peer)
	if Net.active and multiplayer.is_server() and rider(peer) >= 0:
		if who and _places.has(peer):          # they're gone from the world by now
			kept[who] = _places[peer]
		clear_rider(peer)
	_places.erase(peer)


func _place_of(p: Player) -> Vector2:
	return Vector2(p.deck.at.x, p.deck.at.z) if p.deck.up else Vector2(0.5, -6.7)


## Host: somebody who left while standing on it is back.
func put_back(peer: int) -> void:
	var who := Net.name_of(peer)
	if not kept.has(who) or yard.aboard(peer) != null:
		return
	var at: Vector2 = kept[who]
	kept.erase(who)
	_seat(peer)
	_wake_here.rpc_id(peer, Vector3(at.x, 0, at.y))
	_share()


@rpc("authority", "reliable", "call_local")
func _wake_here(at: Vector3) -> void:
	if at.is_finite():
		wake_at = at


## On the host: whoever is on it is where it is, whatever their message says.
func tie_down(who: Player) -> void:
	if yard.aboard(who.id) != self:
		return
	who.deck.fit(self)
	who.net_position = _boat_place(who)
	_places[who.id] = _place_of(who)


# ------------------------------------------------------------------ on its head

func _onto_head(peer: int, who: Player) -> void:
	if rider(peer) < 0 or crew[0] == peer:
		return
	if fed < CrumpetData.LIFTS:
		_answer.rpc_id(peer, 0, "It doesn't know you well enough yet", {})
	elif crew[0] != 0:
		_answer.rpc_id(peer, 0, "Somebody sits there", {})
	elif _place_of(who).distance_to(Vector2(CrumpetHull.HEAD.x, CrumpetHull.HEAD.z)) > 4.4:
		_answer.rpc_id(peer, 0, "Come closer", {})
	else:
		crew[rider(peer)] = 0
		crew[0] = peer
		lease += 1
		accepted = 0
		sent = 0
		leeway = 0.3
		last_pilot = yard._time
		target = global_position
		target_yaw = rotation.y
		_share()


func _off_head(peer: int) -> void:
	if crew[0] != peer:
		return
	crew[0] = 0
	_seat(peer)
	_rest_here()
	_share()


## Host: nobody steers any more. It stays for a day, then goes on with its round.
func _rest_here() -> void:
	lease += 1
	var on := _morning(today + 0.7)
	if fposmod(on, 1.0) > CrumpetWay.GO + 0.01:
		on = floorf(on) + 1.0 + CrumpetWay.GO
	_stand_at(target, target_yaw)
	_plan_on(on)


# ------------------------------------------------------------------ vegetables, apples and its nose

func _feed(peer: int, who: Player, data: Dictionary, receipt: int) -> void:
	var item: Variant = data.get("item")
	var no := ""
	if receipt <= 0 or item is not String or not CrumpetData.likes(item):
		no = "It only likes vegetables"
	elif not who.local and who.held_item != item:
		no = "Hold it out first"
	elif face.asleep():
		no = "It's asleep"
	elif CrumpetHull.MOUTH.distance_to(global_transform.affine_inverse() * _eye_of(who)) > ARM + 1.2:
		no = "Come closer"
	elif face.busy():
		no = "It's still chewing"
	if no:
		_answer.rpc_id(peer, receipt, no, {})
		return
	fed += 1
	_answer.rpc_id(peer, receipt, "", {})
	_ate.rpc(peer, item, fed)


@rpc("authority", "reliable", "call_local")
func _ate(peer: int, item: String, count: int) -> void:
	fed = count
	face.chew(item)
	if peer == Net.my_id() and not Net.dedicated:
		Save.crumpet.fed += 1
		Save.touch()
	var me := world.me
	if me != null and (peer == me.id or (count in [CrumpetData.KNOWS, CrumpetData.LIFTS] and me.global_position.distance_to(global_position) < 40.0)):
		me.angler.message.emit(CrumpetData.thanks(count))


## The apples that are ripe, a bit each.
func ripe() -> int:
	var day := floori(today - APPLES_BACK)
	return (1 << CrumpetModel.APPLES) - 1 & ~(apples_gone if day == apples_day else 0)


func _pick(peer: int, who: Player, data: Dictionary) -> void:
	var n: Variant = data.get("n")
	if n is not int or n < 0 or n >= CrumpetModel.APPLES or not ripe() & (1 << n):
		return
	var at: Vector3 = global_transform * (CrumpetModel.tree_at() + CrumpetModel.HANGS[n])
	if not Shipyard.near(who, at, 5.2):
		_answer.rpc_id(peer, 0, "Come closer", {})
		return
	var day := floori(today - APPLES_BACK)
	if day != apples_day:
		apples_day = day
		apples_gone = 0
	apples_gone |= 1 << n
	_answer.rpc_id(peer, 0, "", {CrumpetData.APPLE: 1})
	_share()


func _nose(who: Player) -> void:
	if not face.asleep() and not face.busy() and face.since_sneeze() > 14.0 and rider(who.id) > 0:
		_sneeze.rpc()


@rpc("authority", "reliable", "call_local")
func _sneeze() -> void:
	face.sneeze()


@rpc("authority", "unreliable_ordered")
func _kids_are(where: PackedFloat32Array) -> void:
	kids.hear(where)


@rpc("authority", "reliable", "call_local")
func _kid_glad(n: int, _peer: int) -> void:
	kids.glad(n)


@rpc("authority", "reliable", "call_local")
func _kid_plop(n: int) -> void:
	kids.plop(n)


# ------------------------------------------------------------------ telling and keeping

func _card() -> Dictionary:
	return {"crew": crew, "lease": lease, "fed": fed, "plan": plan, "apples": [apples_day, apples_gone], "at": Vector3(target.x, target_yaw, target.z) if steered() else Vector3.INF}


func _share() -> void:
	if not Net.active or not multiplayer.is_server():
		return
	for peer: int in multiplayer.get_peers():
		_state.rpc_id(peer, _card())


func send_to(peer: int) -> void:
	put_back(peer)
	_state.rpc_id(peer, _card())
	kids.send_to(peer)


@rpc("authority", "reliable")
func _state(data: Dictionary) -> void:
	for peer: int in yard.riders.keys():
		if yard.riders[peer] == self:
			yard.riders.erase(peer)
	var before := lease
	crew = data.crew
	lease = data.lease
	fed = data.fed
	apples_day = data.apples[0]
	apples_gone = data.apples[1]
	_set_plan(tidy_plan(data.plan))
	for peer: int in crew:
		if peer > 0:
			yard.riders[peer] = self
	if lease != before:
		sent = 0
		accepted = 0
		motion = Vector3.ZERO
	if data.at.is_finite():
		target = Vector3(data.at.x, 0, data.at.z)
		target_yaw = data.at.y
	if not _seen:
		_seen = true
		if steered():
			_stand_at(target, target_yaw)
		else:
			_settle()


func save_state() -> Dictionary:
	var where := kept.duplicate()
	for peer: int in crew:
		var p: Player = world.players.get(peer) if peer > 0 else null
		if p != null:
			where[_names.get(peer, Net.name_of(peer))] = _place_of(p)
	var now := plan
	if steered():
		now = {"at": Vector2(target.x, target.z), "yaw": target_yaw, "legs": [], "until": floorf(today) + 1.0 + CrumpetWay.GO}
	return {"fed": fed, "plan": now, "apples": [apples_day, apples_gone], "on": where}


## Saved times are in days, so a new length of the day changes nothing.
func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	fed = clampi(int(data.get("fed", 0)), 0, 1000000)
	_set_plan(tidy_plan(data.get("plan")))
	var picked: Variant = data.get("apples")
	if picked is Array and picked.size() == 2 and picked[0] is int and picked[1] is int:
		apples_day = picked[0]
		apples_gone = picked[1]
	var on: Variant = data.get("on")
	if on is Dictionary:
		for who: Variant in on:
			if who is String and on[who] is Vector2 and on[who].is_finite() and kept.size() < 64:
				kept[who] = on[who]
	_settle()


# ------------------------------------------------------------------ on the map

## Its place once we've been aboard, and its way round once it knows this world.
func draw_on(chart_: Control) -> void:
	if not Save.crumpet.met:
		return
	var spot := func(p: Vector2) -> Vector2: return (p + Vector2(500, 500)) / 1000.0 * chart_.size
	var green := Color("9fd06a")
	if fed >= CrumpetData.KNOWS:
		for i in CrumpetWay.PLACES.size():
			var way := CrumpetWay.path(i)
			var last := 0.0
			for j in range(1, way.size()):
				# A dotted line, as on old charts.
				last += way[j].distance_to(way[j - 1])
				if last > 13.0:
					last = 0.0
					chart_.draw_circle(spot.call(way[j]), 2.6, UiKit.INK)
					chart_.draw_circle(spot.call(way[j]), 1.7, green)
			chart_.draw_circle(spot.call(CrumpetWay.place(i)), 4.4, UiKit.INK)
			chart_.draw_circle(spot.call(CrumpetWay.place(i)), 2.9, green)
	var at: Vector2 = spot.call(Vector2(global_position.x, global_position.z))
	var ahead := Vector2(-sin(rotation.y), -cos(rotation.y))
	var side := ahead.orthogonal()
	for size: float in [1.0, 0.68]:
		var c := UiKit.INK if size == 1.0 else green
		var grow := 2.0 if size == 1.0 else 0.0
		for fin: Vector2 in [side + ahead * 0.6, -side + ahead * 0.6, side - ahead * 0.7, -side - ahead * 0.7]:
			chart_.draw_circle(at + fin * 7.5, 2.0 + grow, c)
		chart_.draw_circle(at + ahead * 9.0, 3.0 + grow, c)
		chart_.draw_circle(at, 6.0 + grow, c)
	var font := UiKit.FONT
	chart_.draw_string_outline(font, at + Vector2(13, 6), "Crumpet", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, UiKit.INK)
	chart_.draw_string(font, at + Vector2(13, 6), "Crumpet", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, green)


# ------------------------------------------------------------------ on screen

func _process(delta: float) -> void:
	if Net.dedicated:
		return
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(global_position) if cam != null else INF
	# It breathes: the whole shell lifts a hand's width, slower when it sleeps.
	var breath := 0.5 + 0.5 * sin(Clock.now * TAU / (9.0 if face.asleep() else 6.5))
	_body.position.y = 0.11 * breath
	var ahead := Vector2(-sin(rotation.y), -cos(rotation.y)) * 6.0
	var beam := Vector2(ahead.y, -ahead.x) * 0.7
	var at := Vector2(global_position.x, global_position.z)
	var ease_in := 1.0 - exp(-3.0 * delta)
	var pitch_ := (Ocean.height(at.x + ahead.x, at.y + ahead.y) - Ocean.height(at.x - ahead.x, at.y - ahead.y)) / 12.0 * 0.35
	var roll := (Ocean.height(at.x + beam.x, at.y + beam.y) - Ocean.height(at.x - beam.x, at.y - beam.y)) / 8.4 * 0.35
	_body.rotation.x = lerpf(_body.rotation.x, pitch_ + 0.006 * breath, ease_in)
	_body.rotation.z = lerpf(_body.rotation.z, roll + spin * 0.10, ease_in)
	face.show(delta, far, breath)
	(_body.get_node("Gulls") as Node3D).visible = Settings.now.wildlife
	if far < NEAR:
		kids.show(delta)
		var left := ripe()
		for i in model.apples.size():
			model.apples[i].visible = left & (1 << i) != 0
			model.apples[i].rotation = Vector3(sin(Clock.now * 1.3 + i) * 0.06, i * 1.4, cos(Clock.now * 1.1 + i * 2.0) * 0.06)
