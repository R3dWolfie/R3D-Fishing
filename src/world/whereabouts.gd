class_name Whereabouts
extends Node
## Somebody who left comes back where they were: on their feet, in their seat, or at the surface above
## where they dived. The host keeps it with the world, by name like the beds. Crumpet and the balloons
## know their own riders. Who left asleep or out cold wakes up at home, as they would have anyway.

const EVERY := 0.5
const MOST := 64
const HOLD := 24                   # physics frames until what's built there is solid for whoever joins

var world: World
var places := {}                   # name -> [at, yaw, ship or 0, seat]
var _now := {}                     # peer -> the same, for who is here
var _names := {}                   # and who that is: nobody has a name any more when a world closes
var _left := 0.0
var _to := Vector3.INF
var _hold := 0


func _ready() -> void:
	process_physics_priority = 60           # after our own feet
	Net.left.connect(_peer_left)


func reset() -> void:
	places = {}
	_now = {}
	_names = {}
	_to = Vector3.INF
	_hold = 0


func _process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	_left -= delta
	if _left <= 0.0:
		_left = EVERY
		look()


## Host: where everybody is.
func look() -> void:
	if not Net.active or not is_inside_tree():
		return
	for id: int in world.players:
		var p: Player = world.players[id]
		if p.is_inside_tree() and not p.is_queued_for_deletion():        # a game that closes takes its players apart first
			_note(p)


func _note(p: Player) -> void:
	_names[p.id] = Net.name_of(p.id)
	if p.asleep or p.frozen or world.dawn.running() or places.has(_names[p.id]):
		_now.erase(p.id)                      # home is right, or they aren't back yet
		return
	var at := p.global_position if p.local else p.net_position
	var yaw := p.yaw if p.local else p.rotation.y
	if world.fair.wheel.ridden(p) != null:
		at = world.fair.wheel.put_down(p)         # not up there in the air
	var ship := world.shipyard.aboard(p.id)
	if ship is Crumpet or ship is Balloon or ship is GreatRide:
		_now.erase(p.id)
		return
	if ship != null:
		_now[p.id] = [at, yaw, ship.id, ship.rider(p.id)]
		return
	if world.base.is_wet(at + Vector3.UP * 0.6):
		var top := Vector3(at.x, 0.0, at.z)
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, top + Vector3.UP * 1.2, World.SOLID)
		if at.y < -0.5 and not world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return                            # in a cave or under a pod: the last place with sky or air counts
		at = top
	_now[p.id] = [at, yaw, 0, -1]


func _peer_left(peer: int, who: String) -> void:
	if who and _now.has(peer):
		_keep(who, _now[peer])
	_now.erase(peer)
	_names.erase(peer)


func _keep(who: String, row: Array) -> void:
	places.erase(who)                         # the newest stands last
	places[who] = row
	while places.size() > MOST:
		places.erase(places.keys()[0])


## Host: they're here again. After Crumpet and the balloons had their turn.
func put_back(peer: int) -> void:
	var who := Net.name_of(peer)
	var row: Variant = places.get(who)
	places.erase(who)
	var yard := world.shipyard
	if row == null or yard.aboard(peer) != null or world.dawn.running():
		return
	if row[2] > 0:
		var ship: Ship = yard.ships.get(row[2])
		if ship == null or not ship.berth in [Ship.Berth.FREE, Ship.Berth.HELD, Ship.Berth.HUNG]:
			return
		var seat: int = row[3] if row[3] >= 0 and row[3] < ship.crew.size() and ship.crew[row[3]] == 0 else ship.crew.find(0)
		if seat < 0:
			return
		ship.crew[seat] = peer
		ship.last_rider = peer
		ship.coming_to = 0
		yard.riders[peer] = ship
		if seat == 0:
			yard._new_helm(ship)
		yard._publish(ship)
		return
	_back.rpc_id(peer, row[0], row[1])


func send_to(peer: int) -> void:
	put_back(peer)


@rpc("authority", "reliable", "call_local")
func _back(at: Vector3, yaw: float) -> void:
	if not at.is_finite() or not is_finite(yaw) or world.me == null:
		return
	world.me.teleport(at)
	world.me.yaw = yaw
	_to = at
	_hold = HOLD


## What's built there arrives a moment after us, so we hang on until we can tell whether we fit.
func _physics_process(_delta: float) -> void:
	if _hold <= 0:
		return
	var me := world.me
	if me == null or me.boat() != null:
		_hold = 0
		return
	if me.global_position.distance_to(_to) > 0.7:
		_hold = 0                             # something else took us elsewhere since
		return
	_hold -= 1
	me.global_position = _to
	me.velocity = Vector3.ZERO
	if _hold == 0 and not _settle(me):
		me.teleport(world._spawn_point(me.id))


func _settle(me: Player) -> bool:
	if world.is_rock(_to + Vector3.UP * 0.7):
		return false
	if world.base.is_wet(_to + Vector3.UP * 0.1):
		return true
	var space := world.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.26
	body.height = 1.1
	var fits := PhysicsShapeQueryParameters3D.new()
	fits.shape = body
	fits.transform.origin = _to + Vector3.UP * 0.85
	fits.collision_mask = me.collision_mask
	fits.exclude = [me.get_rid()]
	if not space.intersect_shape(fits, 1).is_empty():
		return false                          # somebody put a wall there
	var down := PhysicsRayQueryParameters3D.create(_to + Vector3.UP * 0.5, _to + Vector3.DOWN * 3.5, me.collision_mask)
	down.exclude = [me.get_rid()]
	return _to.y < 3.0 or not space.intersect_ray(down).is_empty()


func save_state() -> Dictionary:
	look()
	var out := places.duplicate()
	for peer: int in _now:
		if _names.get(peer, ""):
			out[_names[peer]] = _now[peer]
	return out


func load_state(raw: Variant) -> void:
	places = {}
	if raw is not Dictionary:
		return
	for who: Variant in raw:
		var row: Variant = raw[who]
		if who is String and row is Array and row.size() == 4 and row[0] is Vector3 and row[0].is_finite() and row[1] is float and is_finite(row[1]) and row[2] is int and row[3] is int and places.size() < MOST:
			places[who] = row
