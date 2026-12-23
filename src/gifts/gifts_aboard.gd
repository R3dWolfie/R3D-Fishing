class_name GiftsAboard
## Presents in the room of a ship, and what else of ours stands there. Every place is kept in the
## ship's own space, so it doesn't matter how fast it goes, whether it's called to its dock while
## somebody holds E, or how late a guest hears of it. A ship can't be taken apart or lost, so what
## lies under its tree stays there until somebody who may takes it.

const OPEN := Vector3i(-1, -1, 0)            # not on the Willow's little grid of walls
const SHELF := "Presents"                    # the node they stand under
const MIDDLE := 0.12                         # sitting closer to the middle of a seat than this is in it
const SLIDE := 5.0

static var _seats := {}                      # peer -> [what they sit on, until when that's known]


## The ship somebody rides, when it has a room for things.
static func ship_of(world: World, peer: int, on: int) -> Ship:
	var ship: Ship = world.shipyard.ships.get(on)
	return ship if ship != null and ship.cabin != null and ship.berth != Ship.Berth.BUILDING and world.shipyard.aboard(peer) == ship else null


## Our eyes in the ship's space, on the host as far as it knows.
static func _eye(who: Player, ship: Ship) -> Vector3:
	who.deck.fit(ship)
	return (who.deck.at if who.deck.up else ship.spec.seats[maxi(0, ship.rider(who.id))] as Vector3) + Vector3.UP * Player.EYE


# ------------------------------------------------------------------ setting one down

## Where the one in our paws would go: {ship, pos, yaw, why}, or {} for nowhere.
static func site(p: Player, ship: Ship) -> Dictionary:
	if not p.deck.up or p.deck.resting:
		return {}
	var out := {"ship": ship, "pos": Vector3.INF, "yaw": 0.0, "why": ""}
	if ship.cabin == null:
		out.why = "It would slide about. Set it down ashore"
		return out
	if ship.has_room() and CocoWalk.on_top(p.deck.at):
		out.why = "Set it down inside, down the hatch"
		return out
	var space := ship._body.global_transform.affine_inverse()
	var from := space * p.eye()
	var look := (space.basis * (p.look_basis() * Vector3.FORWARD)).normalized()
	var spot := WillowHands.plan(ship, Present.KIND, from, look, p.yaw - ship.rotation.y)
	if spot.why == ship.cabin.plan.words or from.distance_to(spot.pos) > Gifts.REACH:
		return {}
	out.pos = spot.pos
	# The tag looks at us, unless only a straight one fits.
	for yaw: float in [atan2(spot.pos.x - from.x, spot.pos.z - from.z), spot.yaw]:
		out.yaw = yaw
		out.why = _fits(ship, spot.pos, yaw)
		if out.why.is_empty():
			break
	return out


static func _fits(ship: Ship, pos: Vector3, yaw: float) -> String:
	var why := ship.cabin.why_not(Present.KIND, OPEN, pos, yaw)
	# Also on a table: the round wall leans in over it.
	return why if why else ship.cabin.plan.why_not(pos, yaw, Pieces.LIST[Present.KIND].size * 0.5)


## Host: why not there, or "".
static func why_not_down(world: World, who: Player, on: int, pos: Vector3, yaw: float) -> String:
	var ship := ship_of(world, who.id, on)
	if ship == null:
		return "Climb aboard first"
	if _eye(who, ship).distance_to(pos) > Gifts.REACH + 0.9:
		return "Come a little closer"
	return _fits(ship, pos, yaw)


static func stand(ship: Ship, data: Dictionary, pos: Vector3, yaw: float) -> void:
	var table := ship.cabin.table_at(pos)
	pos.y = Cabin.top_of(table) if table != null else ship.cabin.plan.floor_y
	ship.cabin.add(Present.KIND, OPEN, pos, yaw, data)
	ship.yard._publish(ship)


## Host: what stands there under that number, {} when it's gone or they aren't on that ship.
static func find(world: World, who: Player, on: int, id: int) -> Dictionary:
	var ship := ship_of(world, who.id, on)
	var room: Cabin.Room = ship.cabin.rooms.get(id) if ship != null else null
	if room == null or room.kind != Present.KIND:
		return {}
	return {"data": room.data, "pos": room.pos, "yaw": room.yaw, "far": _eye(who, ship).distance_to(room.pos + Vector3.UP * 0.2)}


## Host: it isn't there any more, or its tag says something else.
static func changed(world: World, on: int, id: int, gone: bool) -> void:
	var ship: Ship = world.shipyard.ships[on]
	if gone:
		ship.cabin.remove(id)
	else:
		ship.cabin.refresh()
	ship.yard._publish(ship)


## A free place round a tree in there, the side towards the middle of the room first.
static func round_tree(ship: Ship, tree: Cabin.Room) -> Dictionary:
	var best := {}
	var least := INF
	for r: float in [0.70, 0.82, 0.95]:
		for i in 12:
			var a := tree.yaw + TAU * i / 12.0
			var pos := tree.pos + Vector3(sin(a), 0, cos(a)) * r
			var far := Vector2(pos.x, pos.z).length() + r * 0.8
			if far < least and _fits(ship, pos, a + PI).is_empty():
				best = {"ship": ship, "pos": pos, "yaw": a + PI}
				least = far
	return best


# ------------------------------------------------------------------ what it looks like

## Each present is a thing of its own, everything else aboard is one mesh: it wriggles while
## somebody opens it, and its tag can be read. The ship in a bottle stands here too.
static func show(cabin: Cabin) -> void:
	if Net.dedicated:
		return
	var shelf := cabin._root.get_node_or_null(SHELF)
	var stays := {}
	for room: Cabin.Room in cabin.rooms.values():
		if not room.kind in [Present.KIND, CosyCorner.BOTTLE]:
			continue
		if shelf == null:
			shelf = Node3D.new()
			shelf.name = SHELF
			cabin._root.add_child(shelf)
		var is_one := room.kind == Present.KIND
		var key := hash(room.data.get("present", "") if is_one else [room.data.get("ship", ""), room.data.get("looks", {}), room.data.get("coat", -1)])
		var name_ := "%d_%d" % [room.id, key]
		var it: Node3D = shelf.get_node_or_null(name_)
		if it == null:
			it = _present(room) if is_one else CosyCorner.mini_ship(str(room.data.get("ship", "")), room.data.get("looks", {}), int(room.data.get("coat", -1)))
			if it == null:
				continue
			var stand_ := Node3D.new()
			stand_.name = name_
			stand_.add_child(it)
			shelf.add_child(stand_)
			it = stand_
		it.transform = Transform3D(Basis(Vector3.UP, room.yaw), room.pos)
		stays[it.name] = true
		if is_one:
			GiftThings.write_tag(it.get_child(0).get_meta("words"), room.data)
	if shelf != null:
		for old in shelf.get_children():
			if not stays.has(old.name):
				shelf.remove_child(old)
				old.queue_free()


static func _present(room: Cabin.Room) -> Node3D:
	return GiftThings.box(room.data.get("present", ""), func(root: Node3D, mesh: Mesh) -> void: WalnutModel.mesh(root, mesh))


## The box of one of them, to shake it.
static func box_of(cabin: Cabin, id: int) -> Node3D:
	var shelf := cabin._root.get_node_or_null(SHELF)
	if shelf != null:
		for it in shelf.get_children():
			if String(it.name).get_slice("_", 0).to_int() == id:
				return it.get_child(0)
	return null


# ------------------------------------------------------------------ two on one seat

## What somebody sits on aboard, as everyone can see it. Looked up twice a second.
static func seat_kind(who: Player) -> String:
	var ship := who.world.shipyard.aboard(who.id)
	if ship == null or ship.cabin == null or not who.deck.up:
		return ""
	var known: Array = _seats.get(who.id, ["", -1.0])
	if absf(known[1] - ship.yard._time) > 0.5:
		var room := seat_at(ship, who.deck.at)
		known = [room.kind if room != null else "", ship.yard._time]
		_seats[who.id] = known
	return known[0]


static func seat_at(ship: Ship, at: Vector3) -> Cabin.Room:
	var flat := Vector3(at.x, 0, at.z)
	for room: Cabin.Room in ship.cabin.rooms.values():
		if not Pieces.LIST[room.kind].has("seat") or absf(at.y - room.pos.y) > 1.0:
			continue
		var d := (flat - Vector3(room.pos.x, 0, room.pos.z)).rotated(Vector3.UP, -room.yaw)
		var half := Base.size_of(room.kind, room.data) * 0.5
		if absf(d.x) < half.x and absf(d.z) < half.z:
			return room
	return null


## Where the others on this seat are, to the left or right of its middle: peer -> metres.
static func _sharing(me: Player, ship: Ship, room: Cabin.Room) -> Dictionary:
	var out := {}
	for peer: int in ship.crew:
		var who: Player = me.world.players.get(peer) if peer > 0 and peer != me.id else null
		if who != null and who.deck.up and who.sitting and seat_at(ship, who.deck.at) == room:
			out[peer] = (who.deck.at - room.pos).rotated(Vector3.UP, -room.yaw).x
	return out


## Before sitting down on something wide. "" when there's room.
static func why_full(me: Player, ship: Ship, room: Cabin.Room) -> String:
	return "There's room for two" if Snug.wide(room.kind) and _sharing(me, ship, room).size() > 1 else ""


## While we sit: in the middle alone, each on a side with a friend. Everybody works out their own
## side from what they see, and both come to the same answer.
static func make_room(me: Player, ship: Ship, delta: float) -> void:
	var room := seat_at(ship, me.deck.at)
	if room == null or not Snug.wide(room.kind):
		return
	var others := _sharing(me, ship, room)
	var to := 0.0
	for peer: int in others:
		var x: float = others[peer]
		to = Snug.half(room.kind) * (-signf(x) if absf(x) > MIDDLE else (-1.0 if me.id < peer else 1.0))
		break
	var d := (me.deck.at - room.pos).rotated(Vector3.UP, -room.yaw)
	d.x = lerpf(d.x, to, 1.0 - exp(-SLIDE * delta))
	me.deck.at = room.pos + d.rotated(Vector3.UP, room.yaw)
