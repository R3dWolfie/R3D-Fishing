class_name SubCompany
extends Node
## An empty Hazelnut keeps you company: whistle with H and it pedals over. The host moves it.

const HEARS := 95.0                     # how far off it hears a whistle
const COMES := 4.6                      # metres a second
const BESIDE := 2.3

var yard: Shipyard
var _next := {}                         # host: peer -> when they may whistle again
var _time := 0.0


func _init(on: Shipyard) -> void:
	yard = on
	name = "Company"


# ------------------------------------------------------------------ whistling

## H, for a player in the water or out on a pier.
func whistle(p: Player) -> void:
	if _callable_ship(p) != null:
		Sfx.play("squeak", -13.0, 1.5)
		_come.rpc_id(1)


## The empty little ship that would come: the one we were in last, or the nearest.
func _callable_ship(p: Player) -> Ship:
	if yard.aboard(p.id) != null or p.asleep or p.frozen or not _by_the_water(p):
		return null
	var best: Ship = null
	var least := HEARS
	var from := p.global_position if p.local else p.net_position
	for ship: Ship in yard.ships.values():
		if not ship.spec.get("leaps", false) or ship.berth != Ship.Berth.FREE or ship.occupied():
			continue
		var far := from.distance_to(ship.global_position) - (30.0 if ship.last_rider == p.id else 0.0)
		if far < least and from.distance_to(ship.global_position) < HEARS:
			least = far
			best = ship
	return best


func _by_the_water(p: Player) -> bool:
	var at := p.global_position if p.local else p.net_position
	return p.swimming or at.y < 2.6 and yard.world.terrain.height(at.x, at.z) < -0.5


## Says so while it could come and isn't here yet.
func hint(h: Hands) -> void:
	if not h.player.swimming:
		return
	var ship := _callable_ship(h.player)
	if ship != null and ship.global_position.distance_to(h.player.global_position) > 7.0:
		h.keys += ("    " if h.keys else "") + "H  Call %s" % ship.title


@rpc("any_peer", "reliable", "call_local")
func _come() -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = yard.world.players.get(peer)
	if p == null or _time < float(_next.get(peer, 0.0)):
		return
	_next[peer] = _time + 0.8
	var ship := _callable_ship(p)
	if ship == null:
		return
	ship.coming_to = peer
	ship.coming_left = 30.0
	ship.coming_stuck = 0.0
	if not ship.lamp:
		ship.lamp = true
		ship.look_finished()
		yard._publish(ship)
	yard._result(peer, 0, "%s heard you" % ship.title)


## Moves an empty ship on the host. False when it has nowhere to be.
func lead(ship: Ship, delta: float) -> bool:
	if ship.coming_to == 0:
		return false
	var p: Player = yard.world.players.get(ship.coming_to)
	ship.coming_left -= delta
	if p == null or ship.coming_left <= 0.0 or p.asleep or p.frozen or yard.aboard(p.id) != null:
		ship.coming_to = 0
		return false
	var them := (p.global_position if p.local else p.net_position) + Vector3.UP * 0.4
	var to := them - ship.global_position
	var flat := Vector2(to.x, to.z)
	# Turn the face to whoever called, then come over.
	var want := atan2(-to.x, -to.z)
	var turn := clampf(angle_difference(ship.rotation.y, want), -1.9 * delta, 1.9 * delta)
	ship.rotation.y = wrapf(ship.rotation.y + turn, -PI, PI)
	ship.spin = lerpf(ship.spin, -turn / maxf(delta, 0.001), 1.0 - exp(-6.0 * delta))
	if flat.length() < BESIDE and absf(to.y) < 1.4:
		ship.coming_to = 0
		return false
	var pace := clampf((flat.length() - BESIDE + 0.3) * 1.4, 0.0, COMES) * clampf(1.0 - absf(angle_difference(ship.rotation.y, want)) * 0.8, 0.0, 1.0)
	var go := ship.basis * Vector3.FORWARD * pace + Vector3.UP * clampf(to.y * 1.2, -2.4, 2.4)
	if ship.coming_stuck > 0.7:
		go = Vector3.UP * 2.0 + go * 0.4    # something in the way: over it
	ship.motion = ship.motion.lerp(go, 1.0 - exp(-2.6 * delta))
	var at := ship.global_position
	var goal := ship.limits(at + ship.motion * delta)
	var arrived := ship.sweep(at, goal - at)
	for axis: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)]:
		arrived = ship.sweep(arrived, (goal - arrived) * axis)
	ship.global_position = arrived
	if arrived.distance_to(at) < 0.35 * delta * maxf(1.0, go.length()):
		ship.coming_stuck += delta
		if ship.coming_stuck > 6.0:
			ship.coming_to = 0
			yard._result(p.id, 0, "%s can't find a way to you from there" % ship.title)
	else:
		ship.coming_stuck = maxf(0.0, ship.coming_stuck - delta * 0.5)
	return true


func _process(delta: float) -> void:
	_time += delta
