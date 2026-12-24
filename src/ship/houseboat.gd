class_name Houseboat
extends RefCounted
## What a houseboat's rooms ask of the host, and what the world asks of them: whose bed
## is where, which chest holds what, and whether a spot is under a roof.

const ACTIONS := ["room", "unroom", "cabin"]


# ------------------------------------------------------------------ on the host

static func act(yard: Shipyard, peer: int, player: Player, receipt: int, id: int, action: String, data: Dictionary) -> void:
	var ship: Ship = yard.ships.get(id)
	if ship == null or ship.cabin == null or ship.berth == Ship.Berth.BUILDING:
		yard._result(peer, receipt, "Only a houseboat has room for that")
		return
	var seat := ship.rider(peer)
	if seat < 0:
		yard._result(peer, receipt, "Climb aboard first")
		return
	player.deck.fit(ship)
	var feet: Vector3 = player.deck.at if player.deck.up else ship.spec.seats[seat]
	match action:
		"room":
			_place(yard, ship, peer, player, receipt, data, feet)
		"unroom":
			_take(yard, ship, peer, receipt, data, feet)
		"cabin":
			_use(yard, ship, peer, receipt, data, feet)


static func _place(yard: Shipyard, ship: Ship, peer: int, player: Player, receipt: int, data: Dictionary, feet: Vector3) -> void:
	var kind: Variant = data.get("kind")
	var slot: Variant = data.get("slot", Vector3i(-1, -1, 0))
	var pos: Variant = data.get("pos", Vector3.ZERO)
	var yaw: Variant = data.get("yaw", 0.0)
	if kind is not String or slot is not Vector3i or pos is not Vector3 or yaw is not float or not Pieces.LIST.has(kind) or kind == Present.KIND:
		yard._result(peer, receipt, "Choose a piece")
		return
	var cabin := ship.cabin
	var why := cabin.why_not(kind, slot, pos, yaw)
	if why.is_empty():
		var at: Vector3 = pos
		if kind in Cabin.EDGES:
			at = Cabin.edge_mid(slot) + Vector3.UP
		elif kind in Cabin.TOPS:
			at = Cabin.cell_mid(slot) + Vector3.UP * Cabin.TALL
		if kind != CosyCorner.LIGHTS and at.distance_to(feet) > Cabin.REACH:
			why = "Too far away"
	var string: Variant = ShipLights.fresh(cabin, pos, data, feet) if why.is_empty() and kind == CosyCorner.LIGHTS else {}
	if string is String:
		why = string
	if why.is_empty():
		var word: Variant = Net.ask_mods("on_build", [peer, kind, ship.global_transform * Vector3(pos)])
		why = word if word is String else ""
	if not why.is_empty():
		yard._result(peer, receipt, why)
		return
	var cost := Base.price(kind, 0)
	if not yard._pay(peer, receipt, cost, data, player.global_position):
		return
	var fresh := GiftThings.fresh(yard.world, kind, Pets.owner_token(peer))      # whose tree, which ship in the bottle
	fresh.merge(string)
	fresh["build_cost"] = cost.duplicate()
	cabin.add(kind, slot, pos, yaw, fresh)
	yard.world.base._count_placement(peer, kind)
	var loose := ShipLights.fallen(cabin)
	yard._publish(ship)
	yard._result(peer, receipt, "", loose)


static func _take(yard: Shipyard, ship: Ship, peer: int, receipt: int, data: Dictionary, feet: Vector3) -> void:
	var id: Variant = data.get("piece")
	var room: Cabin.Room = ship.cabin.rooms.get(id) if id is int else null
	if room == null:
		yard._result(peer, receipt, "It's already gone")
		return
	if ship.cabin.middle(room).distance_to(feet) > Cabin.REACH:
		yard._result(peer, receipt, "Too far away")
		return
	var why := ship.cabin.why_keep(room.id)
	if why.is_empty():
		var word: Variant = Net.ask_mods("on_take_down", [peer, room.kind])
		why = word if word is String else ""
	if not why.is_empty():
		yard._result(peer, receipt, why)
		return
	var cost: Variant = room.data.get("build_cost", Pieces.cost_of(room.kind, 0))
	var back: Dictionary = cost.duplicate() if cost is Dictionary else {}
	if ship.has_room() and room.data.get("flower", "") in Items.FLOWERS:
		back[room.data.flower] = int(back.get(room.data.flower, 0)) + 1
	ship.cabin.remove(room.id)
	var loose := ShipLights.fallen(ship.cabin)       # fairy lights that hung on it come along
	for item: String in loose:
		back[item] = int(back.get(item, 0)) + int(loose[item])
	yard._publish(ship)
	yard._result(peer, receipt, "", back)


static func _use(yard: Shipyard, ship: Ship, peer: int, receipt: int, data: Dictionary, feet: Vector3) -> void:
	var id: Variant = data.get("piece")
	var what: Variant = data.get("what")
	var room: Cabin.Room = ship.cabin.rooms.get(id) if id is int else null
	if room == null or what is not String:
		yard._result(peer, receipt, "It's already gone")
		return
	if ship.cabin.middle(room).distance_to(feet) > Cabin.REACH:
		yard._result(peer, receipt, "Too far away")
		return
	var d := room.data
	var base := yard.world.base
	match what:
		"toggle":
			if room.kind == "door":
				d["open"] = not d.get("open", false)
			elif room.kind == CosyCorner.LIGHTS:
				d["on"] = not d.get("on", true)
			elif Cabin.LIGHTS.has(room.kind):
				d["on"] = not d.get("on", Cabin.LIGHTS[room.kind][4])
			elif ship.has_room() and room.kind in CocoSparks.WORKS and room.kind != GrowShelf.KIND:
				d["power_on"] = not d.get("power_on", room.kind != "music_box")
			else:
				return
			ship.cabin.refresh()
		"put":
			var cargo: Variant = data.get("items")
			if not room.kind in Cabin.HOLDS or receipt <= 0 or not Shipyard._good_items(cargo, 26):
				yard._result(peer, receipt, "Check the chest")
				return
			var after := Base.store_put(d.get("items", {}), cargo, Base.CHEST_SLOTS)
			if after.is_empty():
				yard._result(peer, receipt, "The chest is full")
				return
			d["items"] = after
		"get":
			var want: Variant = data.get("items")
			if not room.kind in Cabin.HOLDS or not Shipyard._good_items(want, 26):
				return
			if not d.has("items"):
				d["items"] = {}
			var got := Base.store_take(d.items, want)
			yard._publish(ship)
			yard._result(peer, receipt, "", got)
			return
		"sleep":
			var nap: Variant = data.get("nap", false)
			if room.kind != "bed" or nap is not bool:
				return
			var owner := Net.name_of(peer)
			forget_beds(yard.world, owner, false)
			d["who"] = owner
			if nap and Clock.is_night():
				base.sleepers[peer] = 0
				base._check_sleep()
			elif nap:
				base._wake.rpc_id(peer)
			else:
				yard._result(peer, 0, "You wake up here from now on. Sleep when it's dark")
		"gift":                        # records, tea and the winter tree: src/gifts
			var no := GiftThings.request_aboard(yard, ship, room, peer, receipt, data)
			if no:
				yard._result(peer, receipt, no)
				return
		"get_up":
			base.sleepers.erase(peer)
			base._nodded.rpc(base.sleepers.size(), yard.world.players.size())
			return
		_:
			return
	yard._publish(ship)
	yard._result(peer, receipt, "")


## One bed each: claiming one lets go of the others, on boats and, unless the bed being
## claimed is ashore, at home too.
static func forget_beds(world: World, owner: String, boats_only: bool) -> void:
	for ship: Ship in world.shipyard.ships.values():
		if ship.cabin == null or ship.cabin.beds == 0:
			continue
		var changed := false
		for room: Cabin.Room in ship.cabin.rooms.values():
			if room.kind == "bed" and room.data.get("who", "") == owner:
				room.data.erase("who")
				changed = true
		if changed:
			world.shipyard._publish(ship)
	if boats_only:
		return
	for p: Base.Piece in world.base.pieces.values():
		if Bedding.is_bed(p.kind) and Bedding.owned(p.data, owner):
			Bedding.disown(p.data, owner)
			world.base._tell(p)


# ------------------------------------------------------------------ for everyone

## [ship, bed] where this person wakes up, or [].
static func bed_of(world: World, owner: String) -> Array:
	for ship: Ship in world.shipyard.ships.values():
		if ship.cabin == null or ship.cabin.beds == 0 or ship.berth == Ship.Berth.BUILDING:
			continue
		for room: Cabin.Room in ship.cabin.rooms.values():
			if room.kind == "bed" and room.data.get("who", "") == owner:
				return [ship, room]
	return []


static func bed_spot(world: World, owner: String) -> Vector3:
	var found := bed_of(world, owner)
	if found.is_empty():
		return Vector3.INF
	var ship: Ship = found[0]
	return ship.global_transform * (WillowHands.beside(ship, found[1]) + Vector3.UP * 0.05)


## After a black out: back on board, by the bed.
static func wake_aboard(world: World, who: Player) -> void:
	var found := bed_of(world, Net.name_of(who.id))
	if found.is_empty():
		return
	WillowHands.waking = [found[0].id, found[1].id, 2.5]
	world.shipyard.order(found[0].id, "board", {"by": "pool"})


## Under a houseboat roof: out of the rain and the wind.
static func roofed(world: World, at: Vector3) -> bool:
	for ship: Ship in world.shipyard.ships.values():
		if ship.cabin == null or not ship.cabin.has_roof() or ship.global_position.distance_squared_to(at) > 36.0:
			continue
		if ship.cabin.roofed(ship._body.global_transform.affine_inverse() * at):
			return true
	return false


## A chest on a boat, by the number the chest window carries: the ship's id, then the piece's.
static func chest(world: World, code: int) -> Cabin.Room:
	var ship: Ship = world.shipyard.ships.get(code >> 16)
	if ship == null or ship.cabin == null:
		return null
	var room: Cabin.Room = ship.cabin.rooms.get(code & 0xffff)
	return room if room != null and room.kind in Cabin.HOLDS else null


static func chest_items(world: World, code: int) -> Dictionary:
	var room := chest(world, code)
	return room.data.get("items", {}) if room != null else {}


static func chest_get(world: World, code: int, items: Dictionary) -> void:
	world.shipyard.order(code >> 16, "cabin", {"piece": code & 0xffff, "what": "get", "items": items})


static func chest_put(world: World, code: int, items: Dictionary) -> String:
	var yard := world.shipyard
	if not Shipyard.supported() or yard._pending.size() >= 4:
		return "Waiting for the chest"
	if not Shipyard._good_items(items, 26) or not Save.take(items):
		return "Check your pack"
	yard._pay_request(code >> 16, "cabin", {"piece": code & 0xffff, "what": "put", "items": items}, items)
	Sfx.play("pickup", -10.0, 0.8)
	return ""
