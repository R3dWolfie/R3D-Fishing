class_name Shipyard
extends Node3D
## The host owns the berths, seats and cargo. A helm has one lease at a time.

signal changed(ship_id: int, dock_id: int)
signal said(text: String)

const MAX_SHIPS := 24
const SEND_EVERY := 0.067
## Positions of whoever steers arrive in bunches over Wi-Fi. What counts is how far they
## got over a second or so, not between two messages that happen to arrive together.
const LEEWAY := 1.2
const DOCK_REACH := 8.0             # how far off a ship can be brought in
const UPGRADES := {
	"fast": {"name": "Wider leaf", "detail": "Sails faster", "cost": {"plank": 4, "rope": 6, "fibre": 14}},
	"shell": {"name": "Thicker shell", "detail": "Dive to 120 m", "cost": {"plank": 14, "copper": 12, "scrap": 6}},
	"hearth": DeepData.HEARTH,
	"bright": {"name": "Stronger lantern", "detail": "Light farther ahead", "cost": {"glass": 5, "copper": 5, "crystal": 4}},
	"roomy": {"name": "Bigger basket", "detail": "Carry 24 stacks", "cost": {"plank": 8, "fibre": 16, "rope": 4}},
	"arm": {"name": "Claw arm", "detail": "Picks up rocks, ore, chests, pots and bottles", "cost": {"plank": 6, "copper": 10, "gear": 2, "rope": 3}},
	"drill": {"name": "Brass drill", "detail": "Mines twice as fast and digs at a chart's cross", "cost": {"copper": 12, "gear": 3, "glass": 2, "crystal": 2}},
	"bowl": {"name": "Fish bowl", "detail": "Keeps three small fish alive", "cost": {"glass": 6, "copper": 3, "rope": 2}},
}

var world: World
var ships: Dictionary = {}
var berths: Dictionary = {}                 # dock -> ship using it right now
var homes: Dictionary = {}                  # dock -> ship that its bell calls
var riders: Dictionary = {}                 # peer -> ship
var latest: Ship                            # the one we were last aboard, for the compass
var _removing: Dictionary = {}              # dock -> peer taking it down
var _next_id := 1
var _cooldowns: Dictionary = {}
var _helper_due: Dictionary = {}
var _pending: Dictionary = {}               # local payments awaiting a receipt
var _receipt := 0
var _send_left := 0.0
var _far_beat := 0
var _time := 0.0
var _helper_left := 0.0
var _exit_shape := CapsuleShape3D.new()
var _take_power: Callable = Power.take
var tools: SubTools                         # the Walnut's arm, drill and fish bowl
var fittings: SubFittings                   # what sits in the sockets of a submarine
var echo: SubEcho                           # what glimmers for an echo shell
var company: SubCompany                     # an empty Hazelnut comes when it's called
var things: CocoThings                      # beds, lamps and music aboard the Coconut


## After coming back to a world nobody knows any more which ship we were on: then the nearest one
## that isn't at its dock, so the compass still leads to where it was left.
func left_out(who: Player) -> Ship:
	var best: Ship = null
	for ship: Ship in ships.values():
		if ship.berth == Ship.Berth.FREE and ship.crew.count(0) == ship.crew.size() and (best == null or ship.global_position.distance_squared_to(who.global_position) < best.global_position.distance_squared_to(who.global_position)):
			best = ship
	return best


func _ready() -> void:
	tools = SubTools.new(self)
	add_child(tools)
	fittings = SubFittings.new(self)
	add_child(fittings)
	echo = SubEcho.new(self)
	add_child(echo)
	company = SubCompany.new(self)
	add_child(company)
	things = CocoThings.new(self)
	add_child(things)
	_exit_shape.radius = 0.34
	_exit_shape.height = 1.48
	Net.left.connect(_peer_left)
	Net.roster_changed.connect(_clean_peers)


func reset() -> void:
	for ship: Ship in ships.values():
		ship.queue_free()
	ships.clear()
	things.reset()
	berths.clear()
	homes.clear()
	riders.clear()
	latest = null
	_removing.clear()
	_pending.clear()
	_cooldowns.clear()
	_helper_due.clear()
	_next_id = 1
	_time = 0.0


func return_pending_payments() -> void:
	var payments := _pending.values()
	_pending.clear()
	for paid: Dictionary in payments:
		if not paid.is_empty():
			Save.give(paid)


static func supported() -> bool:
	return Net.active and (Net.multiplayer.is_server() or Net.remote_settings.get("walnut", false) == true)


static func peer_supports(peer: int) -> bool:
	return peer == 1 or Net.roster.get(peer, {}).get("walnut", false) == true


func _guests() -> Array[int]:
	var out: Array[int] = []
	for peer: int in Net.roster:
		if peer != 1 and peer_supports(peer):
			out.append(peer)
	return out


func moored(dock_id: int) -> Ship:
	return berths.get(dock_id)


func home_ship(dock_id: int) -> Ship:
	return homes.get(dock_id)


func aboard(peer: int) -> Ship:
	return riders.get(peer)


func dock_piece(id: int) -> Base.Piece:
	var p: Base.Piece = world.base.pieces.get(id)
	return p if p != null and (ShipDock.is_dock(p.kind) or p.kind == FieldData.SHED) else null      # the tractor's shed is a dock on land


func _peer_left(peer: int, _who: String) -> void:
	_cooldowns.erase(peer)
	_helper_due.erase(peer)
	for dock_id: int in _removing.keys():
		if _removing[dock_id] == peer:
			_removing.erase(dock_id)
	var ship := aboard(peer)
	if ship is Balloon:
		(ship as Balloon).left_by(peer)
	if ship != null:
		_clear_seat(ship, peer)


func _clean_peers() -> void:
	for peer: int in riders.keys():
		if not Net.roster.has(peer):
			var ship := aboard(peer)
			if ship != null:
				if multiplayer.is_server():
					if ship is Balloon:
						(ship as Balloon).left_by(peer)
					_clear_seat(ship, peer)
				else:
					ship.crew[ship.rider(peer)] = 0
					riders.erase(peer)


func aimed(player: Player) -> Ship:
	if ships.is_empty():
		return null
	var eye := player.eye()
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + player.look_basis() * Vector3.FORWARD * Ship.REACH, World.SOLID | Ship.GRIP_LAYER)
	ray.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return ships.get(hit.collider.get_meta("walnut", 0)) if not hit.is_empty() else null


static func price(cost: Dictionary) -> Dictionary:
	return {} if Rules.on("free_building") else cost


func order(id: int, action: String, data := {}) -> void:
	if id == Crumpet.ID:                     # it looks after itself
		world.crumpet.ask(action, data)
		return
	if id == GreatRide.ID:
		world.great.ride.ask(action)
		return
	if id == DawnBoat.ID:                    # nobody gets out of that one
		return
	if id > Crumpet.ID:                      # and so do they
		world.little.ride(id - LittleRide.FIRST, "off" if action == "leave" else action)
		return
	if not supported():
		return
	_request.rpc_id(1, id, action, data, 0)


func buy(id: int, action: String, cost: Dictionary, details := {}) -> String:
	if not supported():
		return "Ships need a newer host"
	if _pending.size() >= 4:
		return "Waiting for the dock"
	var at := world.me.global_position
	var parts := world.base.split_cost(cost, at)
	if parts.is_empty():
		return "Not enough materials"
	if not Save.take(parts[0]):
		return "Not enough materials"
	var data := details.duplicate()
	data["paid"] = parts[0]
	data["from"] = parts[1]
	_pay_request(id, action, data, parts[0])
	return ""


func place(kind: String, cell: Vector3i, dir: int) -> String:
	return buy(0, "place", Base.price(kind, cell.y), {"kind": kind, "cell": cell, "dir": dir})


func basket_put(id: int, items: Dictionary) -> String:
	if not supported() or _pending.size() >= 4:
		return "Waiting for the basket"
	if not _good_items(items, 26) or not Save.take(items):
		return "Check your pack"
	_pay_request(id, "put", {"items": items}, items)
	return ""


func _pay_request(id: int, action: String, data: Dictionary, paid: Dictionary) -> void:
	_receipt += 1
	_pending[_receipt] = paid
	if rpc_id(1, &"_request", id, action, data, _receipt) != OK:
		_answer(_receipt, "Could not reach the dock", {})


func _result(peer: int, receipt: int, why: String, items := {}) -> void:
	if receipt > 0 or not why.is_empty() or not items.is_empty():
		_answer.rpc_id(peer, receipt, why, items)


@rpc("authority", "reliable", "call_local")
func _answer(receipt: int, why: String, got: Dictionary) -> void:
	var paid: Dictionary = _pending.get(receipt, {})
	_pending.erase(receipt)
	if not why.is_empty():
		if not paid.is_empty():
			Save.give(PieceItems.refused(paid))
		said.emit(why)
	if not got.is_empty() and _good_items(got, 26):
		Save.give(PieceItems.came(got))


static func _good_items(value: Variant, slots: int, allow_missing := false) -> bool:
	if value is not Dictionary or value.size() > slots:
		return false
	Present.meet(value)
	for key: Variant in value:
		if key is not String or key.is_empty() or key.length() > 64 or (not allow_missing and not Items.LIST.has(key)) or Items.is_gear(key) or key == "glow_bait":
			return false
		var n: Variant = value[key]
		if n is not int or n <= 0 or n > slots * Items.STACK:
			return false
	return Save.slots_used(value) <= slots


static func _paid_exact(cost: Dictionary, paid: Variant, from: Variant) -> bool:
	if not _good_items(paid, 26) or not _good_items(from, 26):
		return false
	for item: String in paid:
		if not cost.has(item):
			return false
	for item: String in from:
		if not cost.has(item):
			return false
	for item: String in cost:
		if paid.get(item, 0) + from.get(item, 0) != cost[item]:
			return false
	return true


func _pay(peer: int, receipt: int, cost: Dictionary, data: Dictionary, at: Vector3) -> bool:
	if receipt <= 0 or not _paid_exact(cost, data.get("paid"), data.get("from")):
		_result(peer, receipt, "Check the materials")
		return false
	if not world.base._pull(data.from, at):
		_result(peer, receipt, "Someone else used those materials")
		return false
	return true


@rpc("any_peer", "reliable", "call_local")
func _request(id: int, action: String, data: Dictionary, receipt: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var player: Player = world.players.get(peer)
	if player == null or not peer_supports(peer) or action.length() > 14 or data.size() > 7:
		return
	if action != "detach" and _time < _cooldowns.get(peer, -1.0):
		_result(peer, receipt, "Give it a moment" if receipt > 0 else "")
		return
	_cooldowns[peer] = _time + 0.16
	if action in ["build", "place"]:
		world.deeds.acted(peer)
	match action:
		"place":
			_place(peer, player, receipt, data)
		"build", "bell":
			_dock_action(peer, player, receipt, id, action, data)
		"board", "leave", "detach", "helm", "launch", "lamp", "dock", "sit":
			_crew_action(peer, player, id, action, data)
		"write", "paint", "shell", "hearth", "fast", "bright", "roomy", "put", "get", "looks", "arm", "drill", "bowl":
			_manage(peer, player, receipt, id, action, data)
		"fit", "unfit", "jar", "whirl", "echo", "moss", "bubbles":
			_manage(peer, player, receipt, id, action, data)
		"hang", "hop":
			CocoCradle.act(self, peer, player, ships.get(id), action, data)
		"room", "unroom", "cabin":
			Houseboat.act(self, peer, player, receipt, id, action, data)


func _place(peer: int, player: Player, receipt: int, data: Dictionary) -> void:
	var kind: Variant = data.get("kind")
	var cell: Variant = data.get("cell")
	var dir: Variant = data.get("dir")
	if kind is not String or not ShipDock.is_dock(kind) or cell is not Vector3i or dir is not int or dir < 0 or dir > 3:
		_result(peer, receipt, "Choose a dock")
		return
	if not near(player, Pieces.center(cell), Builder.REACH + 0.6):
		_result(peer, receipt, "Too far away")
		return
	var why := world.base.why_not(kind, cell, dir)
	if why.is_empty():
		var word: Variant = Net.ask_mods("on_build", [peer, kind, Pieces.center(cell)])
		why = word if word is String else ""
	if not why.is_empty():
		_result(peer, receipt, why)
		return
	if not _pay(peer, receipt, Base.price(kind, cell.y), data, player.global_position):
		return
	world.base.put_dock(kind, cell, dir, _guests())
	_result(peer, receipt, "")


func _dock_action(peer: int, player: Player, receipt: int, id: int, action: String, data: Dictionary) -> void:
	var dock := dock_piece(id)
	if dock == null or not near(player, ShipDock.control_at(dock), 5.0) or _removing.has(id):
		_result(peer, receipt, "Go to the dock")
		return
	if moored(id) != null:
		_result(peer, receipt, "This dock is in use")
		return
	var home := home_ship(id)
	var kind := ShipDock.ship_kind(dock.kind)
	if data.get("kind") is String and ShipDock.takes(dock.kind, data.kind):
		kind = data.kind
	if action == "bell":
		if home == null or home.occupied() or CocoCradle.busy(home) or home.berth in [Ship.Berth.BUILDING, Ship.Berth.RISING, Ship.Berth.LOWERING]:
			_result(peer, receipt, "%s is out with its crew" % home.title if home != null else "No ship calls this dock home")
			return
		if not CocoCradle.fits_dock(home, ShipDock.held_at(dock), _yaw_of(dock)):
			_result(peer, receipt, "Something is in the way at the dock")
			return
		world.cafe.afloat.cast_off(home)             # her guests are rowing home before she's gone
		_empty_cradle(home)
		CocoCradle.unhook(home)
		_snap(home, ShipDock.held_at(dock), _yaw_of(dock))
		_hold(home, dock)
		_effect_at("bell", ShipDock.control_at(dock))
		return
	if home != null or ships.size() >= MAX_SHIPS:
		_result(peer, receipt, "Ring for your ship" if home != null else "This world has room for %d ships" % MAX_SHIPS)
		return
	if not _pay(peer, receipt, price(Ship.KINDS[kind].cost), data, player.global_position):
		return
	var ship := _new_ship(_next_id, ShipDock.held_at(dock), _yaw_of(dock), kind)
	ship.home = id
	ship.dock = id
	ship.berth = Ship.Berth.BUILDING
	ship.build_left = ship.spec.seconds
	ship.look_finished()
	homes[id] = ship
	berths[id] = ship
	_publish(ship)
	_result(peer, receipt, "")


func _crew_action(peer: int, player: Player, id: int, action: String, data := {}) -> void:
	var ship: Ship = ships.get(id)
	if ship == null or ship.berth == Ship.Berth.BUILDING:
		return
	var seat := ship.rider(peer)
	if action == "board":
		if aboard(peer) != null or player.frozen or player.asleep or not ship.berth in [Ship.Berth.FREE, Ship.Berth.HELD, Ship.Berth.HUNG]:
			return
		if ship.has_room():
			var no := CocoHands.why_not_board(self, ship, player, data)
			if not no.is_empty():
				_result(peer, 0, no)
				return
		elif not near(player, ship.global_position + Vector3.UP * 0.59, Ship.REACH + 0.35) and not (ship is Tractor and (ship as Tractor).in_reach(player)):
			return
		elif not _visible_from(player.eye(), ship.global_position + Vector3.UP * 0.58, player.collision_mask):
			_result(peer, 0, "Come around to the ship")
			return
		seat = ship.crew.find(0) if not ship.has_room() else CocoHands.place_for(ship, data)
		if seat < 0:
			_result(peer, 0, "All four places are taken" if ship.crew.size() == 4 else ("Both places are taken" if ship.crew.size() == 2 else "Every place is taken"))
			return
		ship.crew[seat] = peer
		ship.last_rider = peer
		ship.coming_to = 0
		riders[peer] = ship
		if ship is Balloon:
			(ship as Balloon).boarded(peer)
		if seat == 0:
			_new_helm(ship)
		_publish(ship)
	elif seat < 0:
		return
	elif action == "detach":
		_clear_seat(ship, peer)
	elif action == "leave":
		var by_pool: bool = ship.has_room() and (data.get("by") == "pool" or ship.berth != Ship.Berth.HELD)
		var stay := CocoHull.why_in(ship) if by_pool else ""
		var at := Vector3.INF
		if stay.is_empty():
			at = CocoHull.way_out(ship) if by_pool else exit_at(ship, seat)
		if at == Vector3.INF:
			_result(peer, 0, stay if not stay.is_empty() else "There's no room to get out here")
			return
		player.net_position = at
		_clear_seat(ship, peer)
		_step_off.rpc_id(peer, at)
	elif action == "sit":
		# A free place, or the place of somebody who is up and about.
		var to: Variant = data.get("seat")
		if to is not int or to < 0 or to >= ship.crew.size() or to == seat:
			return
		var other := ship.crew[to]
		var them: Player = world.players.get(other) if other != 0 else null
		if other != 0 and (them == null or not them.deck.up):
			_result(peer, 0, "Somebody sits there")
			return
		ship.crew[seat] = other
		ship.crew[to] = peer
		ship.pedalling.erase(peer)
		ship.pedalling.erase(other)
		if seat == 0 or to == 0:
			_new_helm(ship)
		_publish(ship)
	elif action == "helm" and ship.crew[0] == 0:
		ship.crew[seat] = 0
		ship.crew[0] = peer
		_new_helm(ship)
		_publish(ship)
	elif action == "launch" and seat == 0 and ship.berth == Ship.Berth.HUNG:
		_result(peer, 0, CocoCradle.let_go(ship))
	elif action == "launch" and seat == 0 and ship.berth == Ship.Berth.HELD:
		if ship.floats():
			_release(ship)
		elif not _lower(ship):
			_result(peer, 0, "Clear the water under the ship first")
	elif action == "dock" and seat == 0 and ship.berth == Ship.Berth.FREE:
		var dock := dock_for(ship)
		if dock == null:
			_result(peer, 0, "Come closer to the dock")
		elif not _start_lift(ship, dock):
			_result(peer, 0, "Something is in the way at the dock")
	elif action == "lamp" and seat == 0:
		ship.lamp = not ship.lamp
		ship.look_finished()
		_publish(ship)
		_effect_at("lamp", ship.global_position + ship.basis * ship.lamp_at())


func _new_helm(ship: Ship) -> void:
	ship.lease += 1
	ship.accepted = 0
	ship.sent = 0
	ship.last_motion = _time
	ship.last_pilot = _time
	ship.leeway = SEND_EVERY * 3.0
	ship.diving = ship.global_position.y < ship.waterline(ship.global_position) - 0.6


func _clear_seat(ship: Ship, peer: int) -> void:
	if ship is Crumpet or ship is LittleRide or ship is GreatRide or ship is DawnBoat:
		return
	var seat := ship.rider(peer)
	if seat < 0:
		return
	riders.erase(peer)
	ship.crew[seat] = 0
	ship.pedalling.erase(peer)
	_helper_due.erase(peer)
	if seat == 0:
		_new_helm(ship)
	_publish(ship)


@rpc("authority", "reliable", "call_local")
func _step_off(at: Vector3) -> void:
	if world.me != null and at.is_finite():
		world.me.step_off_ship(at)


func _manage(peer: int, player: Player, receipt: int, id: int, action: String, data: Dictionary) -> void:
	var ship: Ship = ships.get(id)
	var dock := dock_piece(ship.dock) if ship != null else null
	var at_side := near(player, ShipDock.control_at(dock), 5.0) if dock != null else false
	var at_sea := ship != null and ship.rider(peer) >= 0 and action in ["put", "get"]
	if ship is Tractor:                            # its trailer is open on all sides, and nothing else of it is for sale
		at_sea = action in ["put", "get"] and (ship as Tractor).in_reach(player)
		at_side = false
	if ship == null or not at_sea and (not at_side or ship.berth != Ship.Berth.HELD):
		_result(peer, receipt, "Use the ship's basket or the dock")
		return
	if action in ["put", "get"]:
		var cargo: Variant = data.get("items")
		if not _good_items(cargo, 26) or (action == "put" and receipt <= 0):
			_result(peer, receipt, "Check the basket")
			return
		if action == "put":
			var after := Base.store_put(ship.items, cargo, ship.slots() - ship.cargo_reserved)
			if after.is_empty():
				_result(peer, receipt, "The basket is full")
				return
			ship.items = after
		else:
			var got := Base.store_take(ship.items, cargo)
			_result(peer, receipt, "", got)
	elif action == "write":
		if data.get("text") is not String or data.text.length() > 80:
			return
		var words := Base.sign_text(data.text.replace("\n", " ").replace("\r", " ").replace("\t", " "), 24)
		ship.title = words if not words.is_empty() else str(ship.spec.name)
	elif action == "paint":
		var color: Variant = data.get("color")
		if color is not int or color < -1 or color >= Items.FLOWERS.size():
			_result(peer, receipt, "Pick a flower colour")
			return
		var cost := {} if color < 0 else {Items.FLOWERS[color]: 1}
		if not cost.is_empty() and not _pay(peer, receipt, cost, data, player.global_position):
			return
		ship.paint = color
	elif action == "looks":
		if not _dress(peer, player, receipt, ship, data):
			return
	elif not fittings.change(peer, player, receipt, ship, action, data):
		return
	ship.look_finished()
	_publish(ship)
	_result(peer, receipt, "")


## One change of looks: checked, paid for, and the figurehead taken off goes back to whoever changed it.
func _dress(peer: int, player: Player, receipt: int, ship: Ship, data: Dictionary) -> bool:
	var part: Variant = data.get("part")
	var pick: Variant = data.get("pick")
	var why := ShipLooks.why_not(ship.kind, ship.looks, part, pick)
	if why.is_empty() and ship.occupied() and ship.rider(peer) < 0:
		why = "Only the crew can change it while they're aboard"
	if not why.is_empty():
		_result(peer, receipt, why)
		return false
	var cost := ShipLooks.price(ship.kind, part, pick)
	if not cost.is_empty() and not _pay(peer, receipt, cost, data, player.global_position):
		return false
	if cost.is_empty() and receipt > 0:
		_result(peer, receipt, "Check the materials")
		return false
	var back := ShipLooks.price(ship.kind, part, ShipLooks.pick_of(ship.looks, part)) if part == "figure" else {}
	ship.looks = ShipLooks.changed(ship.looks, part, pick)
	if not back.is_empty():
		_result(peer, 0, "", back)
	return true


static func near(player: Player, at: Vector3, reach: float) -> bool:
	var from := player.eye() if player.local else player.net_position + Vector3.UP * Player.EYE
	return from.is_finite() and at.distance_squared_to(from) <= reach * reach


func _visible_from(from: Vector3, to: Vector3, mask := World.SOLID) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, mask)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func exit_at(ship: Ship, seat: int) -> Vector3:
	if ship is Balloon:
		return (ship as Balloon).way_out(seat)
	if ship is Tractor:
		return (ship as Tractor).way_out(seat)
	var dock := dock_piece(ship.dock)
	var from := ship.global_position
	if ship.berth == Ship.Berth.HELD and dock != null:
		var options: Array[Vector3] = []
		if dock.kind == ShipDock.HOUSEBOAT:
			options.append_array(HouseboatDock.exits())
		elif dock.kind == ShipDock.COCONUT:
			options.append_array(CocoDock.exits())
		elif dock.kind == ShipDock.HAZEL:
			options.append_array([Vector3(0, 0, -1.88), Vector3(0.69, 0, -1.88), Vector3(-0.69, 0, -1.88), Vector3(1.17, 0, -0.75)])
		elif ShipDock.on_surface(dock.kind):
			options.append_array([Vector3(0, 0, -1.88), Vector3(-0.69, 0, -1.88), Vector3(0.69, 0, -1.88), Vector3(-1.34, 0, 0), Vector3(1.34, 0, 0)])
		else:
			for dir: Vector3i in Pieces.DIRS:
				var flat := Vector3(dir)
				var side := flat.cross(Vector3.UP)
				if world.base.side_open(dock.cell, Pieces.DIRS.find(dir)):
					options.append(dock.node.basis.inverse() * (flat * 1.91 + side * 0.43))
			for x: float in [-1.10, 1.10]:
				for z: float in [-1.10, 1.10]:
					options.append(Vector3(x, 0, z))
		for option: Vector3 in options:
			var at := dock.at() + ShipDock.turn(dock) * option + Vector3.UP * 0.035
			if _exit_clear(from + Vector3.UP * (3.6 if ship.has_room() else 1.08), at) and not world.base.is_wet(at + Vector3.UP * 0.5):
				return at
	var shore := _dry_spot(ship)
	if shore != Vector3.INF:
		return shore
	if ship.has_room():
		return CocoHull.way_out(ship)
	var side := -1.0 if seat in [0, 2] else 1.0
	for distance: float in ([2.65, 3.2, 4.2] if ship.kind == Ship.WILLOW else [1.59, 2.15, 0.68]):
		for offset: Vector3 in [Vector3(side, 0, 0), Vector3(-side, 0, 0), Vector3.BACK, Vector3.FORWARD, Vector3.UP, Vector3.DOWN]:
			var at := from + ship.basis * (offset * distance) - Vector3.UP * 0.50
			if _exit_clear(from + Vector3.UP * 0.26, at):
				return at
	return Vector3.INF


## Somewhere to step off with dry feet: a beach, a pier, somebody's floor.
func _dry_spot(ship: Ship) -> Vector3:
	var from := ship.global_position
	if not ship.at_surface():
		return Vector3.INF
	var space := get_world_3d().direct_space_state
	for distance: float in ([3.6, 4.3, 5.0, 5.8, 6.6] if ship.has_room() else [2.6, 3.3, 4.0, 4.8, 5.6] if ship.kind == Ship.WILLOW else [1.7, 2.3, 2.9, 3.6, 4.3]):
		for i in 12:
			var out := ship.basis * Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
			var high := from + out * distance + Vector3.UP * 1.9
			if world.is_rock(high) or not _visible_from(from + Vector3.UP * 1.1, high):
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(high, high - Vector3.UP * 2.6, World.SOLID))
			if hit.is_empty() or hit.normal.y < 0.75 or hit.position.y < ship.waterline(hit.position) + 0.05:
				continue
			var at: Vector3 = hit.position + Vector3.UP * 0.035
			if _exit_clear(from + Vector3.UP * 1.1, at):
				return at
	return Vector3.INF


func _exit_clear(from: Vector3, at: Vector3) -> bool:
	var mid := at + Vector3.UP * 0.75
	if world.is_rock(at + Vector3.UP * 0.12) or world.is_rock(mid):
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _exit_shape
	q.collision_mask = 1 if world.base.in_dug(mid) else World.SOLID
	q.transform = Transform3D(Basis.IDENTITY, mid)
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() and _visible_from(from, mid, q.collision_mask)


## Ships lie with the bow out to sea, so you can go straight off.
func _yaw_of(dock: Base.Piece) -> float:
	var out := ShipDock.turn(dock) * Vector3.BACK
	return atan2(-out.x, -out.z)


## A long boat that's already in its slip has no room to turn round.
func _berth_yaw(ship: Ship, dock: Base.Piece) -> float:
	var yaw := _yaw_of(dock)
	if ShipDock.floats_in(dock.kind) and absf(angle_difference(ship.rotation.y, yaw)) > PI / 2 and _in_slip(ship, dock):
		return wrapf(yaw + PI, -PI, PI)
	return yaw


func _in_slip(ship: Ship, dock: Base.Piece) -> bool:
	var seen := ShipDock.seen_from(dock, ship.global_position)
	if dock.kind == ShipDock.HOUSEBOAT:
		return absf(seen.x) < 0.5 and seen.z < HouseboatDock.SLIP.y and seen.z > HouseboatDock.SLIP.x
	if dock.kind == ShipDock.COCONUT:
		return absf(seen.x) < 0.4 and seen.z < CocoDock.SLIP.y and seen.z > CocoDock.SLIP.x
	return absf(seen.x) < 0.5 and seen.z < 1.8 and seen.z > -0.6


## The free dock a ship could come into from here, or null.
func dock_for(ship: Ship) -> Base.Piece:
	if ship.berth != Ship.Berth.FREE:
		return null
	if ship is Balloon:
		return (ship as Balloon).dock_near()
	if ship is Tractor:
		return (ship as Tractor).dock_near()
	var at := ship.global_position
	var c := Pieces.cell_of(at)
	var best: Base.Piece = null
	var long := ship.kind == Ship.WILLOW or ship.has_room()       # it lines up further out
	var closest := (DOCK_REACH + (4.0 if ship.has_room() else (2.0 if long else 0.0))) ** 2
	var span := 6 if ship.has_room() else (4 if long else 3)
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			for dy in (range(0, 5) if ship.dives() and not ship.at_surface() else [0]):
				for slot in 2:
					var cell := Vector3i(c.x + dx, (c.y + dy) if slot == 0 else 0, c.z + dz)
					var p := world.base.piece_in(Base.key(cell, slot))
					if p == null or not ShipDock.is_dock(p.kind) or not ShipDock.takes(p.kind, ship.kind) or berths.has(p.id) or _removing.has(p.id):
						continue
					var far := at.distance_squared_to(ShipDock.released_at(p))
					if far >= closest:
						continue
					if ShipDock.on_surface(p.kind):
						# Not from behind, through the walkway.
						if not ship.at_surface() or ShipDock.seen_from(p, at).z < 0.1 and not _in_slip(ship, p):
							continue
					elif at.y > p.at().y - 0.9:
						continue
					best = p
					closest = far
	return best


func near_pool(at: Vector3) -> bool:
	var cell := Pieces.cell_of(at)
	for dy in range(0, 3):
		var c := cell + Vector3i(0, dy, 0)
		var p := world.base.piece_in(Base.key(c, 0))
		if p != null and p.kind == ShipDock.POOL and at.distance_squared_to(p.at()) < 15.0:
			return true
	return false


## Coming in slowly by hand works too.
func _catch_dock(ship: Ship) -> void:
	if _time < ship.clear_until or ship.motion.length_squared() > 4.0:
		return
	var dock := dock_for(ship)
	if dock == null:
		return
	if ship is Balloon:
		if (ship as Balloon).settles_on(dock):
			_start_lift(ship, dock)
		return
	if ship is Tractor:
		if (ship as Tractor).settles_in(dock):
			_start_lift(ship, dock)
		return
	var off := ship.global_position - ShipDock.released_at(dock)
	var flat := Vector2(off.x, off.z).length()
	if ShipDock.on_surface(dock.kind):
		if flat < 0.75 and _in_slip(ship, dock):
			_start_lift(ship, dock)
	elif ship.motion.y > 0.04 and flat < 0.6 and off.y > -0.8:
		_start_lift(ship, dock)


func _start_lift(ship: Ship, dock: Base.Piece) -> bool:
	if berths.has(dock.id) or _removing.has(dock.id):
		return false
	if not CocoCradle.fits_dock(ship, ShipDock.held_at(dock), _berth_yaw(ship, dock)):
		return false
	ship.berth = Ship.Berth.RISING
	ship.dock = dock.id
	ship.blocked_since = -1.0
	berths[dock.id] = ship
	ship.motion = Vector3.ZERO
	ship.spin = 0.0
	_new_helm(ship)
	_publish(ship)
	return true


func _hold(ship: Ship, dock: Base.Piece) -> void:
	if ship.home == 0 and not homes.has(dock.id):
		ship.home = dock.id
		homes[dock.id] = ship
	ship.berth = Ship.Berth.HELD
	ship.dock = dock.id
	ship.coming_to = 0
	ship.scuffed = false
	berths[dock.id] = ship
	ship.look_finished()
	_publish(ship)


func _lower(ship: Ship) -> bool:
	var dock := dock_piece(ship.dock)
	if dock == null:
		return false
	if ship.floats():
		_release(ship)
		return true
	var target := ShipDock.released_at(dock)
	if not ship.fits(target) or ship.sweep(ship.global_position, target - ship.global_position).distance_to(target) > 0.06:
		return false
	ship.berth = Ship.Berth.LOWERING
	ship.blocked_since = -1.0
	_new_helm(ship)
	_publish(ship)
	return true


func _empty_cradle(ship: Ship) -> void:
	if ship.dock == 0:
		return
	var dock := dock_piece(ship.dock)
	if dock != null:
		ShipDock.show_lift(dock, HazelDock.REST if dock.kind == ShipDock.HAZEL else -1.62)
		ShipDock.tie(dock, null)
		berths.erase(dock.id)
	ship.dock = 0


func _release(ship: Ship) -> void:
	var dock_id := ship.dock
	_empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	ship.clear_until = _time + 4.0
	ship.motion = Vector3.ZERO
	ship.diving = ship.global_position.y < ship.waterline(ship.global_position) - 0.6
	_new_helm(ship)
	_publish(ship)
	if dock_id > 0:
		changed.emit(ship.id, dock_id)
	if _removing.has(dock_id):
		var peer: int = _removing[dock_id]
		_removing.erase(dock_id)
		if dock_piece(dock_id) != null:
			_remove_dock(dock_id, peer)


func take_down(dock: Base.Piece, peer: int) -> String:
	var player: Player = world.players.get(peer)
	if player == null or not near(player, dock.at(), Builder.REACH + 0.6):
		return "Too far away"
	if _removing.has(dock.id):
		return "The ship is coming down first"
	var ship := moored(dock.id)
	if ship == null:
		_remove_dock(dock.id, peer)
	elif ship.berth != Ship.Berth.HELD:
		return "Wait until the ship is in"
	elif not _lower(ship):
		return "Clear the water under the ship first"
	elif ship.floats():
		_remove_dock(dock.id, peer)
	else:
		_removing[dock.id] = peer
	return ""


func _remove_dock(id: int, peer: int) -> void:
	var why := world.base.why_keep(id)
	if not why.is_empty():
		_result(peer, 0, why)
		return
	var dock := dock_piece(id)
	var home := home_ship(id)
	if home != null:
		home.home = 0
		homes.erase(id)
		_publish(home)
	world.base.remove_dock(dock, peer, _guests())


## The next point on the way in: line up outside, come in, go up.
func _way_in(ship: Ship, dock: Base.Piece) -> Vector3:
	var from := ship.global_position
	var enter := ShipDock.released_at(dock)
	if dock.kind == ShipDock.POOL:
		var aside := Vector2(enter.x - from.x, enter.z - from.z).length()
		if aside < 0.03:
			return ShipDock.held_at(dock)
		return Vector3(enter.x, enter.y, enter.z) if from.y < enter.y + 0.12 else Vector3(from.x, enter.y, from.z)
	var seen := ShipDock.seen_from(dock, from)
	var to := seen
	var straight := not ship.floats() or absf(angle_difference(ship.rotation.y, _berth_yaw(ship, dock))) < 0.06
	if _in_slip(ship, dock) and absf(seen.x) > 0.04:
		to.x = 0.0
	elif absf(seen.x) > 0.05 or not straight and not _in_slip(ship, dock):
		var lane := ShipDock.lane(dock.kind)
		to.z = maxf(seen.z, lane)
		if seen.z > lane - 0.15:
			to.x = 0.0
	else:
		to = ShipDock.seen_from(dock, enter)
	var out := dock.at() + ShipDock.turn(dock) * to
	out.y = ship.waterline(out) - ship.float_set()
	if Vector2(from.x - enter.x, from.z - enter.z).length() < 0.03:
		return ShipDock.held_at(dock)
	return out


func _lift_tick(ship: Ship, delta: float) -> void:
	if ship is Balloon:
		(ship as Balloon).come_in(delta)
		return
	if ship is Tractor:
		(ship as Tractor).come_in(delta)
		return
	var dock := dock_piece(ship.dock)
	if dock == null:
		_release(ship)
		return
	var down := ship.berth == Ship.Berth.LOWERING
	var from := ship.global_position
	var target := ShipDock.released_at(dock) if down else _way_in(ship, dock)
	var final := ShipDock.released_at(dock) if down else ShipDock.held_at(dock)
	var up := absf(target.x - from.x) + absf(target.z - from.z) < 0.04
	var powered := _power(dock.id, delta * 4.0) if up and not ship.floats() else 0.0
	var pace := (0.67 if down else 0.81 + 0.86 * powered) if up else 2.4
	if not up and ShipDock.on_surface(dock.kind) and _in_slip(ship, dock):
		pace = 1.3
	var wanted := (target - from).limit_length(delta * pace)
	# Set off and arrive softly.
	ship.motion = ship.motion.lerp(wanted / maxf(delta, 0.001), 1.0 - exp(-4.0 * delta)).limit_length(pace)
	var step := wanted if up else (ship.motion * delta).limit_length(from.distance_to(target))
	var arrived := ship.sweep(from, step)
	if ship.floats():
		arrived.y = ship.waterline(arrived) - ship.float_set()
	ship.global_position = arrived
	var yaw := rotate_toward(ship.rotation.y, _berth_yaw(ship, dock), delta * (0.6 if ship.has_room() else (1.2 if ship.dives() else 1.0)))
	var turned := 0.0
	if not ship.floats() or _in_slip(ship, dock) or ship.fits(arrived, yaw):
		turned = absf(angle_difference(ship.rotation.y, yaw))
		ship.rotation.y = yaw
	if arrived.distance_squared_to(final) < 0.001:
		ship.motion = Vector3.ZERO
		if down:
			_release(ship)
		else:
			_hold(ship, dock)
		return
	if Vector2(arrived.x - from.x, arrived.z - from.z).length_squared() < 0.0000001 and (not up or absf(arrived.y - from.y) < 0.0003) and turned < 0.0001:
		if ship.blocked_since < 0.0:
			ship.blocked_since = _time
		elif _time - ship.blocked_since > 2.0:
			var peer: int = _removing.get(dock.id, 0)
			_removing.erase(dock.id)
			if peer == 0:
				peer = ship.crew[0]
			if peer > 0:
				_result(peer, 0, "Something is in the way at the dock")
			if down:
				ship.berth = Ship.Berth.RISING
				ship.blocked_since = -1.0
				_publish(ship)
			else:
				_release(ship)
	else:
		ship.blocked_since = -1.0


## How much of the power it asked for the dock got, 0 to 1. It works without, only slower.
func _power(piece_id: int, amount: float) -> float:
	return clampf(_take_power.call(piece_id, amount) / amount, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if ships.is_empty() or not Net.active:
		return
	_time += delta
	var host := multiplayer.is_server()
	var me := world.me
	var my_ship := aboard(me.id) if me != null else null
	if my_ship != null:
		latest = my_ship
	var move := Vector2.ZERO
	var rise := 0.0
	# With a fish on, both paws are on the rod and the ship drifts.
	if my_ship != null and not me.frozen and not Controls.menu_open and not me.deck.up and me.angler.state != Angler.State.FIGHT:
		move = Controls.move_vector()
		rise = float(Controls.held("up")) - float(Controls.held("down"))
	_helper_left -= delta
	if my_ship != null and my_ship.crew[0] != me.id and _helper_left <= 0.0:
		_helper_left = 0.27
		_pedal.rpc_id(1, my_ship.id, move.length_squared() > 0.1 or absf(rise) > 0.1)
	_send_left -= delta
	var send := _send_left <= 0.0
	if send:
		_send_left = SEND_EVERY
	for ship: Ship in ships.values():
		if ship.berth == Ship.Berth.HUNG:
			continue                     # goes where the Coconut goes, below
		var i_drive := ship == my_ship and ship.crew[0] == me.id
		if ship.berth == Ship.Berth.FREE and i_drive:
			var bump := ship.pilot(delta, move, rise, me.can_rush())
			if bump and ship.motion.length_squared() < 1.0 and move.length_squared() > 0.3:
				ship.creak()
			if host and bump and not ship.scuffed:
				_scuff(ship)
			if send and not host:
				ship.sent += 1
				_sail.rpc_id(1, ship.id, ship.lease, ship.sent, ship.global_position, ship.rotation.y, bump)
		elif not host:
			ship.ride_along()                # the waves are ours, only the way is sent
			ship.follow(delta)
			if ship.berth == Ship.Berth.BUILDING:
				ship.build_left = maxf(0.0, ship.build_left - delta)
		if host:
			if ship.berth == Ship.Berth.FREE and ship.crew[0] != 0 and not i_drive:
				ship.glide_on(delta)
			else:
				ship.forget_helm()
			_host_tick(ship, delta, i_drive, send)
		if not CocoHull.afloat.is_empty() and (i_drive or host and ship.crew[0] == 0):
			CocoAside.shove(ship, delta)
		if ship.dock > 0:
			var dock := dock_piece(ship.dock)
			if dock != null:
				ShipDock.show_lift(dock, ship.global_position.y - dock.at().y)
				ShipDock.tie(dock, ship)
	if not CocoHull.afloat.is_empty():
		CocoCradle.tick(self, delta)
	if host and send:
		_send_motion()


func _process(delta: float) -> void:
	# Requests and receipts run even before the first ship is built.
	if ships.is_empty() and Net.active:
		_time += delta


func _host_tick(ship: Ship, delta: float, i_drive: bool, send: bool) -> void:
	if send:
		for peer: int in ship.pedalling.keys():
			if _helper_due.get(peer, -1.0) < _time:
				ship.pedalling.erase(peer)
	if ship.berth == Ship.Berth.FREE:
		if ship.crew[0] == 0 or not i_drive and _time - ship.last_pilot > 0.53:
			ship.forget_helm()
			if ship.crew[0] != 0 or not company.lead(ship, delta):
				ship.float_idle(delta)
		elif send:
			_catch_dock(ship)
	elif ship.berth == Ship.Berth.BUILDING:
		ship.build_left = maxf(ship.build_left - delta, 0.0)
		if ship.floats():
			ship.global_position.y = ship.waterline(ship.global_position) - ship.float_set()
		if is_zero_approx(ship.build_left):
			var dock := dock_piece(ship.dock)
			if dock != null:
				_hold(ship, dock)
				for who: Player in world.players.values():
					if near(who, ShipDock.control_at(dock), 14.0):
						_result(who.id, 0, "The %s is ready. Go and climb in" % ship.title)
			else:
				_release(ship)
	elif ship.berth in [Ship.Berth.RISING, Ship.Berth.LOWERING]:
		_lift_tick(ship, delta)
	else:
		if ship.floats():
			ship.global_position.y = ship.waterline(ship.global_position) - ship.float_set()
		if send and ship.jar < 0.999 and not ship.has_fit("jar") and not ship.has_room() and ship is not Tractor:
			ship.jar = minf(1.0, ship.jar + 0.07 * _power(ship.dock, SEND_EVERY * 2.0))
	if ship.lamp and ship.berth == Ship.Berth.FREE and not ship.has_fit("jar") and not ship.has_room():
		ship.jar = maxf(0.0, ship.jar - delta * 0.0018)


@rpc("any_peer", "unreliable_ordered", "call_local")
func _pedal(id: int, active: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var ship := aboard(peer)
	if ship == null or ship.id != id or ship.crew[0] == peer or _helper_due.get(peer, -1.0) > _time + 0.58:
		return
	_helper_due[peer] = _time + 0.72
	if active:
		ship.pedalling[peer] = true
	else:
		ship.pedalling.erase(peer)


@rpc("any_peer", "unreliable_ordered")
func _sail(id: int, lease: int, seq: int, to: Vector3, yaw: float, bump: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var ship := aboard(peer)
	if ship == null or ship.id != id or ship.crew[0] != peer or ship.lease != lease or ship.berth != Ship.Berth.FREE:
		return
	if seq <= ship.accepted or seq > ship.accepted + 96 or _time - ship.last_motion < 0.031:
		return
	var waited := ship.waited()
	var elapsed := clampf(waited, SEND_EVERY, 0.4)
	ship.last_motion = _time
	ship.accepted = seq
	# From where they last said, not from where it has glided to since.
	var from := ship.heard if ship.heard.is_finite() else ship.global_position
	var from_yaw := ship.heard_yaw if ship.heard.is_finite() else ship.rotation.y
	if not to.is_finite() or not is_finite(yaw) or absf(yaw) > PI + 0.02 or not _in_map(to, ship.kind):
		_correct.rpc_id(peer, id, lease, seq, from, from_yaw)
		return
	var step := to - from
	var horizontal := Vector2(step.x, step.z)
	var turn := angle_difference(from_yaw, yaw)
	if not _honest(ship, horizontal.length(), absf(step.y), absf(turn), waited):
		ship.last_pilot = _time
		_correct.rpc_id(peer, id, lease, seq, from, from_yaw)
		return
	var target := ship.limits(to, true)
	var arrived := ship.sweep(from, target - from)
	ship.motion = ((arrived - from) / elapsed).limit_length(ship.speed_limit() + 1.0)
	ship.spin = -turn / elapsed
	ship.last_pilot = _time
	ship.hear_helm(arrived, yaw)
	var blocked := arrived.distance_squared_to(to) > 0.0064
	if blocked:
		_correct.rpc_id(peer, id, lease, seq, arrived, yaw)
	if (blocked or bump) and not ship.scuffed:
		_scuff(ship)


## Could a ship have gone this far since the last message? Time it didn't use is saved up,
## but never much, so messages may bunch up and nobody can go faster than their ship.
static func _honest(ship: Ship, along: float, height: float, turned: float, waited: float) -> bool:
	var needs := maxf(maxf((along - 0.075) / (ship.speed_limit() + 0.32), (height - 0.06) / SubDrive.climb_limit(ship)), (turned - 0.065) / float(ship.spec.turn))
	ship.leeway = minf(ship.leeway + waited, LEEWAY)
	if needs > ship.leeway:
		return false
	ship.leeway -= maxf(needs, 0.0)
	return true


@rpc("authority", "unreliable_ordered")
func _correct(id: int, lease: int, seq: int, at: Vector3, yaw: float) -> void:
	var ship: Ship = ships.get(id)
	if ship == null or ship.crew[0] != Net.my_id() or ship.lease != lease or seq < ship.accepted:
		return
	ship.accepted = seq
	# Only something in the way takes the speed out of a ship.
	var going := ship.motion
	var turning := ship.spin
	_snap(ship, at, yaw)
	var ahead := going * 0.25
	if ship.sweep(at, ahead).distance_squared_to(at + ahead) < 0.01:
		ship.motion = going
		ship.spin = turning


func _scuff(ship: Ship) -> void:
	if world.racing.racing_ship(ship) or ship is Tractor:
		return
	ship.scuffed = true
	ship.look_finished()
	_publish(ship)


func _send_motion() -> void:
	_far_beat = (_far_beat + 1) % 8                 # a balloon is seen from far off: a few times a second will do
	for peer: int in _guests():
		var player: Player = world.players.get(peer)
		if player == null:
			continue
		var group: Array = []
		for ship: Ship in ships.values():
			if ship.rider(peer) < 0 and player.net_position.distance_squared_to(ship.global_position) > 190.0 * 190.0 and not (ship is Balloon and _far_beat == 0):
				continue
			group.append([ship.id, ship.lease, ship.global_position, ship.rotation.y, ship.motion, ship.spin, ship.pedalling.keys(), ship.jar])
		if not group.is_empty():
			_positions.rpc_id(peer, group)


@rpc("authority", "unreliable_ordered")
func _positions(group: Array) -> void:
	for entry: Array in group:
		var ship: Ship = ships.get(entry[0])
		if ship == null or ship.lease != entry[1]:
			continue
		ship.told(entry[2], entry[3])
		if ship.crew[0] != Net.my_id() or ship.berth != Ship.Berth.FREE:
			ship.motion = entry[4]
			ship.spin = entry[5]
		ship.pedalling.clear()
		for peer: int in entry[6]:
			ship.pedalling[peer] = true
		if absf(ship.jar - float(entry[7])) > 0.02 and not ship.has_fit("jar"):
			ship.jar = entry[7]
			ship.look_finished()
		elif ship.has_fit("jar") or ship.has_room():
			ship.jar = entry[7]


func _effect_at(effect: String, at: Vector3) -> void:
	_effect(effect, at)
	for peer: int in _guests():
		_effect.rpc_id(peer, effect, at)


@rpc("authority", "reliable")
func _effect(effect: String, at: Vector3) -> void:
	if effect == "bell":
		Sfx.play_at("walnut_bell", at, -12.0, 1.0, 42.0)
	elif effect == "cradle":
		Sfx.play_at("walnut_wood", at, -9.0, 1.35, 22.0)
	elif effect == "lamp":
		Sfx.play_at("click", at, -13.0, 0.76, 18.0)
		if world.base.is_wet(at):
			world.sealife.call_out(at)


func _new_ship(id: int, at: Vector3, yaw: float, kind := Ship.WALNUT) -> Ship:
	var ship: Ship = Balloon.new() if kind == Ship.BALLOON else (Tractor.new() if kind == Ship.TRACTOR else Ship.new())
	ship.id = id
	ship.kind = kind if Ship.KINDS.has(kind) else Ship.WALNUT
	ship.spec = Ship.KINDS[ship.kind]
	ship.title = ship.spec.name
	ship.name = "Ship%d" % id
	ship.yard = self
	ship.position = at
	ship.rotation.y = yaw
	ship.target = at
	ship.target_yaw = yaw
	ships[id] = ship
	_next_id = maxi(_next_id, id + 1)
	add_child(ship)
	return ship


static func _in_map(at: Vector3, kind := "") -> bool:
	return SeaMap.inside(Vector2(at.x, at.z)) and at.y >= -DeepData.SAFE[-1] - 2.0 and at.y < (Balloon.MOST + 2.0 if kind in [Ship.BALLOON, Ship.TRACTOR] else 6.0)


func _snap(ship: Ship, at: Vector3, yaw: float) -> void:
	ship.global_position = at
	ship.rotation.y = yaw
	ship.target = at
	ship.target_yaw = yaw
	ship.motion = Vector3.ZERO
	ship.spin = 0.0
	ship.forget_helm()
	ship.reset_physics_interpolation()


func _card(ship: Ship, for_save := false) -> Dictionary:
	var cargo := ship.items.duplicate()
	if for_save:
		cargo.merge(ship.missing_cargo)
	var card := {"id": ship.id, "kind": ship.kind, "fits": ship.fitted.duplicate(), "at": ship.position, "yaw": ship.rotation.y, "title": ship.title,
		"paint": ship.paint, "items": cargo, "reserved": ship.cargo_reserved,
		"scuffed": ship.scuffed, "lamp": ship.lamp, "jar": ship.jar,
		"home": ship.home, "dock": ship.dock, "berth": ship.berth, "left": ship.build_left, "looks": ship.looks}
	if ship.berth == Ship.Berth.HUNG:
		card["slung"] = CocoCradle.card(ship)
	card.merge(SubTools.card(ship))
	if ship.cabin != null:
		card["rooms"] = ship.cabin.save()
	if ship is Balloon:
		card.merge((ship as Balloon).card(for_save))
	elif ship is Tractor:
		card.merge((ship as Tractor).card())
	return card


func _publish(ship: Ship) -> void:
	for peer: int in _guests():
		_ship_card.rpc_id(peer, _card(ship), ship.crew, ship.lease)
	changed.emit(ship.id, ship.dock)


func send_to(peer: int) -> void:
	if peer_supports(peer):
		for ship: Ship in ships.values():
			_ship_card.rpc_id(peer, _card(ship), ship.crew, ship.lease)


@rpc("authority", "reliable")
func _ship_card(data: Dictionary, crew: PackedInt32Array, lease: int) -> void:
	var id: int = data.id
	var ship: Ship = ships.get(id)
	if ship == null:
		ship = _new_ship(id, data.at, data.yaw, str(data.get("kind", Ship.WALNUT)))
	elif lease != ship.lease or ship.berth != data.berth or ship.global_position.distance_to(data.at) > 6.0:
		_snap(ship, data.at, data.yaw)
	for peer: int in ship.crew:
		if aboard(peer) == ship:
			riders.erase(peer)
	var old_dock := ship.dock
	if old_dock > 0 and old_dock != data.dock:
		_empty_cradle(ship)
	if ship.home > 0 and homes.get(ship.home) == ship:
		homes.erase(ship.home)
	if ship.lease != lease:
		ship.accepted = 0
		ship.sent = 0
		ship.diving = data.at.y < ship.waterline(data.at) - 0.6
	ship.crew = crew
	ship.lease = lease
	for peer: int in crew:
		if peer > 0:
			riders[peer] = ship
	_apply(ship, data)
	changed.emit(id, ship.dock)
	if old_dock > 0 and old_dock != ship.dock:
		changed.emit(id, old_dock)


func _apply(ship: Ship, data: Dictionary) -> void:
	ship.title = data.get("title", ship.spec.name)
	ship.fitted = SubFittings.from_card(ship, data)
	ship.paint = clampi(data.get("paint", -1), -1, Items.FLOWERS.size() - 1)
	ship.looks = ShipLooks.tidy(ship.kind, data.get("looks", {}))
	var cargo: Variant = data.get("items", {})
	ship.items = {}
	ship.missing_cargo = {}
	if _good_items(cargo, ship.slots(), true):
		for id: String in cargo:
			if Items.LIST.has(id):
				ship.items[id] = cargo[id]
			else:
				ship.missing_cargo[id] = cargo[id]
	ship.cargo_reserved = Save.slots_used(ship.missing_cargo) if multiplayer.is_server() else int(data.get("reserved", 0))
	ship.scuffed = data.get("scuffed", false)
	ship.lamp = data.get("lamp", false)
	ship.jar = clampf(data.get("jar", 1.0), 0.0, 1.0)
	ship.home = data.get("home", 0)
	ship.dock = data.get("dock", 0)
	ship.berth = clampi(data.get("berth", 0), 0, Ship.Berth.HUNG) as Ship.Berth
	CocoCradle.apply(ship, data.get("slung"))
	ship.build_left = clampf(data.get("left", 0.0), 0.0, float(ship.spec.seconds))
	if ship.home > 0:
		homes[ship.home] = ship
	if ship.dock > 0:
		berths[ship.dock] = ship
	SubTools.apply(ship, data)
	if ship.cabin != null:
		ship.cabin.load_rows(data.get("rooms", []))
	if ship is Balloon:
		(ship as Balloon).apply(data)
	elif ship is Tractor:
		(ship as Tractor).apply(data)
	ship.look_finished()


func save_state() -> Array:
	var out: Array = []
	for ship: Ship in ships.values():
		out.append(_card(ship, true))
	return out


func load_state(list: Array) -> void:
	reset()
	var hung := {}
	for data: Variant in list.slice(0, MAX_SHIPS):
		if data is not Dictionary:
			continue
		var at: Variant = data.get("at")
		var id: Variant = data.get("id")
		var yaw: Variant = data.get("yaw", 0.0)
		if at is not Vector3 or not at.is_finite() or not _in_map(at, str(data.get("kind", ""))) or id is not int or id <= 0 or ships.has(id) or yaw is not float or not is_finite(yaw):
			continue
		var home: Variant = data.get("home", 0)
		if home is not int or dock_piece(home) == null or homes.has(home):
			data["home"] = 0
		var dock_id: Variant = data.get("dock", 0)
		var dock := dock_piece(dock_id) if dock_id is int else null
		var kind := str(data.get("kind", Ship.WALNUT))
		if dock == null or berths.has(dock_id) or not ShipDock.takes(dock.kind, kind):
			data["dock"] = 0
			data["berth"] = Ship.Berth.FREE
		else:
			at = ShipDock.held_at(dock)
			yaw = _yaw_of(dock) if Ship.KINDS.get(kind, {}).get("dives", true) or absf(angle_difference(yaw, _yaw_of(dock))) < PI / 2 else wrapf(_yaw_of(dock) + PI, -PI, PI)
			if data.get("berth") != Ship.Berth.BUILDING:
				data["berth"] = Ship.Berth.HELD
		var ropes: Variant = data.get("slung")
		if data.berth == Ship.Berth.FREE and ropes is Array and not ropes.is_empty() and ropes[0] is int:
			hung[id] = ropes[0]
		var ship := _new_ship(id, at, yaw, kind)
		_apply(ship, data)
	CocoCradle.load_all(self, hung)
