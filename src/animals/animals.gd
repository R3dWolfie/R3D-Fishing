class_name Animals
extends Node
## Owns animal requests, the baskets kept by this world, and the nearby views.

const TILE := 12.0
const PHASES := 12
const VIEW := 32.0
const CARE_REACH := Hands.ARM + 0.55
const SWARM_TIME := 8.0
const CALM_TIME := 32.0
const GIFTS := ["charm_shell", "mussel", "mussel", "scrap", "crystal"]

var base: Base
var world_id := ""
var naming_slot := 0
var baskets: Dictionary = {}
var _sites: Dictionary = {}
var _tiles: Dictionary = {}
var _phase: Array[Dictionary] = []
var _shown: Array[Base.Piece] = []
var _swarms: Array[Base.Piece] = []
var _stride: Dictionary = {}
var _agitated: Dictionary = {}
var _receipts: Dictionary = {}
var _rate: Dictionary = {}
var _host_wait := 0.0
var _view_wait := 0.0
var _sound_at := 0.0
var _beat := 0
var _seen_night := false
var _flying := false


func _ready() -> void:
	for i in PHASES:
		_phase.append({})
	Net.left.connect(_forget_peer)


func _forget_peer(peer: int, _label: String) -> void:
	_receipts.erase(peer)
	_rate.erase(peer)
	_stride.erase(peer)
	_agitated.erase(peer)


func clear_pieces() -> void:
	_sites.clear()
	_tiles.clear()
	_shown.clear()
	_swarms.clear()
	for phase: Dictionary in _phase:
		phase.clear()
	_view_wait = 0.0


func new_world() -> void:
	world_id = _ticket() if multiplayer.is_server() else ""
	baskets.clear()
	_receipts.clear()
	_rate.clear()
	_stride.clear()
	_agitated.clear()
	_beat = 0
	_host_wait = 0.0
	_sound_at = 0.0
	_flying = false
	_seen_night = Clock.is_night()


func save() -> Dictionary:
	return {"world": world_id, "baskets": baskets}


func load_saved(data: Dictionary) -> void:
	if data.has("world"):
		world_id = data.world
		baskets = data.get("baskets", {})


static func _ticket() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()


static func _owner(peer: int) -> String:
	return Save.token.left(64).sha256_text() if peer == 1 else Net.people.get(peer, {}).get("token", "")


func send_baskets(peer: int) -> void:
	if world_id.is_empty():
		return
	var cards := {}
	var saved: Dictionary = baskets.get(_owner(peer), {})
	for ticket: String in saved:
		cards[ticket] = saved[ticket].kind
	_baskets.rpc_id(peer, world_id, cards)


@rpc("authority", "call_local", "reliable")
func _baskets(origin: String, cards: Dictionary) -> void:
	world_id = origin
	var tidy := AnimalHome.clean_baskets({origin: cards})
	if tidy.is_empty():
		if Save.animal_baskets.erase(origin):
			Save.touch()
	else:
		Save.animal_baskets[origin] = tidy[origin]
		Hotbar.add(AnimalHome.BASKET)
		Save.touch()


func has_basket(kind: String) -> bool:
	return kind in Save.animal_baskets.get(world_id, {}).values()


static func _tile(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.z / TILE))


func added(p: Base.Piece) -> void:
	if AnimalHome.managed(p.kind):
		p.data.merge(AnimalHome.fresh(p.kind))
	if p.kind in AnimalHome.HOMES:
		_sites[p.id] = p
		_phase[posmod(p.id, PHASES)][p.id] = p
	if p.kind in AnimalHome.HOMES or p.kind in AnimalFlowers.SOURCES:
		var cell := _tile(p.at())
		var bucket: Dictionary = _tiles.get_or_add(cell, {})
		bucket[p.id] = p
		_view_wait = 0.0


func removed(p: Base.Piece) -> void:
	if p.kind in AnimalHome.HOMES or p.kind in AnimalFlowers.SOURCES:
		var cell := _tile(p.at())
		var bucket: Dictionary = _tiles.get(cell, {})
		bucket.erase(p.id)
		if bucket.is_empty():
			_tiles.erase(cell)
	if _sites.erase(p.id):
		_phase[posmod(p.id, PHASES)].erase(p.id)
		_shown.erase(p)
		_swarms.erase(p)


func nearby(at: Vector3, reach: float, kinds: Array) -> Array[Base.Piece]:
	var found: Array[Base.Piece] = []
	var first := _tile(at - Vector3(reach, 0, reach))
	var last := _tile(at + Vector3(reach, 0, reach))
	var reach_sq := reach * reach
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			for p: Base.Piece in _tiles.get(Vector2i(x, z), {}).values():
				if p.kind in kinds and p.at().distance_squared_to(at) <= reach_sq:
					found.append(p)
	return found


func pollinated(at: Vector3) -> bool:
	if not _flying or base.is_wet(at):
		return false
	for hive: Base.Piece in nearby(at, AnimalFlowers.REACH, AnimalHome.HIVES):
		if hive.data.get("flower_count", 0) > 0 and float(hive.data.get("smoke", -100.0)) + 2.8 <= Clock.now:
			return true
	return false


func improve(at: Vector3, loot: Dictionary) -> void:
	if loot.is_empty() or not pollinated(at):
		return
	for item: String in loot:
		if not item.begins_with("seed_"):
			loot[item] += 1
			return


func _physics_process(delta: float) -> void:
	if not Net.active or _sites.is_empty():
		return
	_host_wait -= delta
	if _host_wait > 0.0:
		return
	_host_wait += AnimalMotion.STEP / PHASES
	_flying = AnimalHome.can_fly(Clock.now)
	if not multiplayer.is_server():
		return
	_watch_players()
	var night := Clock.is_night()
	if night != _seen_night:
		_seen_night = night
		for p: Base.Piece in _sites.values():
			_tick_home(p)
	else:
		for p: Base.Piece in _phase[_beat % PHASES].values():
			_tick_home(p)
	_beat += 1


func _watch_players() -> void:
	for who: Player in base.world.players.values():
		var at := who.global_position if who.local else who.net_position
		var before: Vector3 = _stride.get(who.id, at)
		_stride[who.id] = at
		var drift := at - before
		var hurry := Vector2(drift.x, drift.z).length_squared() > 1.17 * 1.17 or drift.y > 0.40
		if who.local:
			hurry = Vector2(who.velocity.x, who.velocity.z).length_squared() > 5.72 * 5.72 or who.velocity.y > 2.0
		if not who.swimming and not who.frozen and hurry and drift.length_squared() < 9.0:
			_agitated[who.id] = Engine.get_physics_frames() + ceili(0.46 * Engine.physics_ticks_per_second)
			if _flying:
				for hive: Base.Piece in nearby(who.eye(), 4.0, AnimalHome.HIVES):
					var d := hive.data
					if Clock.now >= maxf(float(d.get("calm", -1.0)), float(d.get("grumpy", -1.0))) and who.eye().distance_squared_to(hive.pos + _entrance(hive)) <= 3.1 ** 2 and not BeeWear.dressed(BeeWear.look_of(who)):
						_angry(hive, who.id)
						base._tell(hive)


func _rushing(who: Player) -> bool:
	return int(_agitated.get(who.id, 0)) > Engine.get_physics_frames()


func _tick_home(p: Base.Piece) -> void:
	if p.kind in AnimalHome.HIVES:
		_bees(p)
		return
	var changed := _life(p)
	changed = base.world.pets.tick_home(p) or changed
	if p.data.has("pet_hunt"):
		if changed:
			base._tell(p)
		return
	var pets: Array = p.data.pets
	if not pets.is_empty():
		var friend: Player
		var swimmer: Player
		var nearest := AnimalMotion.FOLLOW ** 2
		var lead: String = p.data.get("leader", "")
		for who: Player in base.world.players.values():
			var dist := p.pos.distance_squared_to(who.global_position)
			if dist > AnimalMotion.FOLLOW ** 2 or who.frozen or who.asleep:
				continue
			if who.swimming and dist < nearest:
				swimmer = who
				nearest = dist
			if not lead.is_empty() and _owner(who.id) == lead:
				friend = who
		var ponds: Array[Base.Piece] = []
		if p.kind == "duck_house" and friend == null:
			ponds = nearby(p.pos, 9.5, ["frog_pond", "otter_den"])
		var trail := AnimalMotion.next(base, p, friend, swimmer, ponds, Clock.now)
		var old: Dictionary = p.data.get("trail", {})
		if old.is_empty() or trail.mode != old.mode or trail.to != old.to or trail.from != old.from or trail.yaw != old.yaw:
			p.data["trail"] = trail
			changed = true
	if changed:
		base._tell(p)


func _life(p: Base.Piece) -> bool:
	var d := p.data
	var today := AnimalHome.day()
	var morning := floori(today)
	var changed := false
	match p.kind:
		"duck_house":
			var laid_before: int = d.dawn
			var last := maxi(laid_before + 1, morning - 1)
			if morning > laid_before:
				for dawn in range(last, morning + 1):
					for duck: Dictionary in d.pets:
						if float(duck.born) + 2.0 <= dawn and int(duck.fed) >= dawn - 1 and AnimalHome.roll(duck.seed, dawn + 199) < 0.87:
							var eggs: int = d.eggs
							d.eggs = mini(6, eggs + 1)
							changed = changed or eggs != d.eggs
				d.dawn = morning
				changed = changed or not d.pets.is_empty()
			var hatching: Array = d.hatching
			while not hatching.is_empty() and float(hatching[0][0]) <= today:
				var egg: Array = hatching.pop_front()
				if d.pets.size() < AnimalHome.DUCKS:
					d.pets.append(AnimalHome.pet(egg[0], egg[1]))
					changed = true
		"otter_den":
			changed = _eat_offering(d, today)
			if d.visits >= 2 and d.pets.is_empty() and today >= float(d.get("move_in", today + 1.0)):
				var pet := AnimalHome.pet(today, randi() & 0x7fffffff)
				pet.fed = d.last_fish
				d.pets.append(pet)
				d.next_gift = today + 0.72
				changed = true
			if not d.pets.is_empty() and not Clock.is_night() and d.gift.is_empty() and today >= d.next_gift and AnimalHome.fed(d.pets[0]):
				var mood := AnimalHome.roll(d.pets[0].seed, morning + 304)
				d.gift = "charm_otter" if mood < 0.055 else GIFTS[mini(GIFTS.size() - 1, floori(mood * GIFTS.size()))]
				d.next_gift = today + 1.22 + mood * 1.4
				changed = true
	return changed


func _bees(p: Base.Piece) -> void:
	var at := p.pos + _entrance(p)
	var r := AnimalFlowers.REACH
	var found := AnimalFlowers.forage(base.world.harvest, nearby(at, r + 1.8, AnimalFlowers.SOURCES), at)
	var d := p.data
	var changed: bool = d.get("flowers") != found.paths or d.get("flower_kinds") != found.kinds or d.get("flower_count") != found.count or d.get("taste", Honey.PLAIN) != found.taste
	# The old forage is what was available since the last check.
	changed = AnimalFlowers.fill(p, Clock.now, d.get("flower_count", 0), d.get("flower_kinds", 0), d.get("taste", Honey.PLAIN)) or changed
	d["flowers"] = found.paths
	d["flower_kinds"] = found.kinds
	d["flower_count"] = found.count
	d["taste"] = found.taste
	if changed:
		base._tell(p)


const ENTRANCE_HEIGHT := Vector3(0, 0.88, 0)


static func _entrance(p: Base.Piece) -> Vector3:
	return Vector3.UP * BeeHouse.DOOR.y if p.kind == BeeHouse.KIND else ENTRANCE_HEIGHT


func _angry(p: Base.Piece, peer: int) -> void:
	if Clock.now >= float(p.data.get("grumpy", -1.0)):
		p.data["grumpy"] = Clock.now + SWARM_TIME
		p.data["bothered"] = peer


func build(kind: String, at: Vector3, yaw: float) -> String:
	var price := Base.price(kind, 0)
	var pay := base.split_cost(price, base.world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	return order(0, "build", {"kind": kind, "at": at, "yaw": yaw, "paid": pay[0], "from": pay[1]}, pay[0])


func take_down(p: Base.Piece) -> String:
	if not Save.room_for(_refund(p)):
		return "Your pack is full"
	return order(p.id, "take_down")


func collect(p: Base.Piece) -> String:
	if not Save.room_for(AnimalHome.produce(p)):
		return "Your pack is full"
	return order(p.id, "collect")


func order(id: int, action: String, data := {}, pay := {}) -> String:
	if not Net.active:
		return "There is no open world"
	var caught: Array = []
	if not pay.is_empty() and not Save.take(pay, caught):
		return "It is no longer in your pack"
	var ticket := base._hold_payment(pay, caught)
	data["paid"] = pay
	if not caught.is_empty():
		data["fish"] = [int(caught[0].species), float(caught[0].weight)]
	if rpc_id(1, &"_order", ticket, id, action, data) != OK:
		base._use_answer(ticket, "Could not reach the host")
	return ""


@rpc("any_peer", "call_local", "reliable")
func _order(ticket: int, id: int, action: String, data: Dictionary) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	var peer := Net.sender()
	var who: Player = base.world.players.get(peer)
	if ticket <= int(_receipts.get(peer, 0)):
		return
	_receipts[peer] = ticket
	if who == null:
		base._use_answer.rpc_id(peer, ticket, "Your player is still joining the world")
		return
	var why := "Wait a moment"
	var rates: Dictionary = _rate.get_or_add(peer, {})
	var now := Engine.get_physics_frames()
	var group := action if action in ["build", "pet", "name", "collect", "smoke", "take_down", "add_box"] else "care"
	if now >= int(rates.get(group, 0)):
		rates[group] = now + ceili((0.25 if group == "build" else 0.33) * Engine.physics_ticks_per_second)
		why = _apply(who, id, action, data)
	base._use_answer.rpc_id(peer, ticket, why)


func _apply(who: Player, id: int, action: String, data: Dictionary) -> String:
	if who.frozen or who.asleep:
		return "Stand close to use it"
	if action == "build":
		return _build(who, data)
	if not _payment_ok(who, action, data):
		return "Check what you are holding"
	var p: Base.Piece = base.pieces.get(id)
	if p == null or not AnimalHome.managed(p.kind):
		return "That home is gone"
	if action in ["pet", "name", "feed_duck"] and data.has("slot"):
		return _touch(who, p, action, data)
	var reach := Builder.REACH if action == "take_down" else CARE_REACH
	var at := p.pos + Vector3.UP * (0.74 if p.kind in AnimalHome.HIVES else 0.28)
	if _eye(who).distance_squared_to(at) > reach * reach:
		return "Stand closer"
	match action:
		"take_down":
			return _take(who, p)
		"unpack":
			if who.held_item != AnimalHome.BASKET:
				return "Hold the animal basket by its new home"
			return _unpack(who, p)
		"collect":
			return _collect(who, p)
		"light":
			if not p.kind in AnimalHome.LIGHTS:
				return "That is not a candle"
			p.data.on = not p.data.on
		"set_egg":
			if p.kind != "duck_house" or data.get("item") != "egg":
				return "Set the egg in a duck house"
			if p.data.pets.size() + p.data.hatching.size() >= AnimalHome.DUCKS:
				return "The duck house is full"
			p.data.hatching.append([AnimalHome.day() + 0.23, AnimalHome.duck_seed(p)])
		"leave_fish":
			return _fish(p, data.get("fish"))
		"feed_duck":
			var hungry := _hungry(p)
			if hungry < 0 or not data.get("item") in AnimalHome.FOOD:
				return "The ducks have eaten today"
			_feed(who, p, hungry)
		"add_box", "paint":
			var why := BeeHouse.change(p, action)
			if why:
				return why
		"smoke":
			if not p.kind in AnimalHome.HIVES or data.get("item") != "smoke_pot" or who.held_item != "smoke_pot":
				return "Hold a smoke pot by the hive"
			p.data["grumpy"] = 0.0
			p.data["bothered"] = 0
			p.data["smoke"] = Clock.now
			p.data["calm"] = Clock.now + CALM_TIME
		_:
			return "That action belongs somewhere else"
	base._tell(p)
	return ""


static func _payment_ok(who: Player, action: String, data: Dictionary) -> bool:
	var paid: Variant = data.get("paid")
	if paid is not Dictionary or paid.size() > 1:
		return false
	if action == "leave_fish":
		return Power.paid_for({"fish:any": 1}, paid, {})
	if action == "add_box":
		return Power.paid_for(BeeHouse.BOX_COST, paid, {})
	if action in ["set_egg", "feed_duck"]:
		var item: Variant = data.get("item")
		if item is not String or who.held_item != item:
			return false
		if not (item == "egg" if action == "set_egg" else item in AnimalHome.FOOD):
			return false
		return Power.paid_for({item: 1}, paid, {})
	return paid.is_empty()


func _build(who: Player, data: Dictionary) -> String:
	var kind: Variant = data.get("kind")
	var at: Variant = data.get("at")
	var yaw: Variant = data.get("yaw")
	var paid: Variant = data.get("paid")
	var from: Variant = data.get("from")
	if kind is not String or not AnimalHome.managed(kind) or at is not Vector3 or not at.is_finite() or yaw is not float or not is_finite(yaw):
		return "That piece cannot go there"
	if paid is not Dictionary or from is not Dictionary or not Power.paid_for(Base.price(kind, 0), paid, from):
		return "Check the materials"
	if _eye(who).distance_squared_to(at) > Builder.REACH ** 2:
		return "Stand close to where you want to build"
	var turn := fposmod(yaw, TAU)
	var why := base.why_not(kind, Vector3i.ZERO, 0, at, turn)
	if why:
		return why
	var word: Variant = Net.ask_mods("on_build", [who.id, kind, at])
	if word is String and not word.is_empty():
		return word
	if not base._pull(from, _eye(who) - Vector3.UP * Player.EYE):
		return "Someone else just used those materials"
	var built := AnimalHome.fresh(kind)
	built["build_cost"] = Base.price(kind, 0)
	if kind in ["duck_house", "otter_den"]:
		PetTarget.mark_home(built, who.id)
	base._add.rpc(base._next_id, kind, Vector3i.ZERO, 0, at, turn, built, true)
	return ""


func _refund(p: Base.Piece) -> Dictionary:
	var cost := base._refund_cost(p)
	for item: String in BeeHouse.BOX_COST:
		if p.kind == BeeHouse.KIND and BeeHouse.boxes(p) > 0:
			cost[item] = int(cost.get(item, 0)) + BeeHouse.BOX_COST[item] * BeeHouse.boxes(p)
	var extra := AnimalHome.produce(p, true)
	for item: String in extra:
		cost[item] = int(cost.get(item, 0)) + extra[item]
	return cost


func _take(who: Player, p: Base.Piece) -> String:
	if p.data.has("pet_hunt"):
		return "Wait for the otter to finish hunting"
	for pet: Dictionary in p.data.get("pets", []):
		if not PetTarget.owns({"piece": p, "record": pet}, who.id, Pets.owner_token(who.id)):
			return "This home belongs to a friend"
	var why := base.why_keep(p.id)
	if why:
		return why
	var word: Variant = Net.ask_mods("on_take_down", [who.id, p.kind])
	if word is String and not word.is_empty():
		return word
	var goods := _refund(p)
	var fish: Dictionary = p.data.get("offering", {})
	var return_fish := not fish.is_empty() and AnimalHome.day() < float(fish.until)
	if who.local and (not Save.room_for(goods) or return_fish and Save.fish_room() == 0):
		return "Your pack is full"
	var parked := false
	if p.kind in AnimalHome.HOMES:
		var d := p.data
		parked = not d.get("pets", []).is_empty() or int(d.get("visits", 0)) > 0 or p.kind in AnimalHome.HIVES
		if parked:
			var own := _owner(who.id)
			if own.is_empty():
				return "Your pack is still joining the world"
			var pocket: Dictionary = baskets.get_or_add(own, {})
			var keeps := {}
			for field: String in ["pets", "leader", "duck_order", "pet_owner", "visits", "last_fish", "move_in", "next_gift", "nectar", "blend"]:
				if d.has(field):
					keeps[field] = d[field]
			pocket[_ticket()] = {"kind": p.kind, "data": keeps.duplicate(true)}
	base._remove.rpc(p.id)
	if parked:
		base.world.save_world()
		send_baskets(who.id)
	base._give.rpc_id(who.id, goods)
	if return_fish:
		_return_fish.rpc_id(who.id, fish.id, fish.weight, fish.value)
	return ""


func _unpack(who: Player, p: Base.Piece) -> String:
	if not p.kind in AnimalHome.HOMES:
		return "Look at an animal home"
	var owner := _owner(who.id)
	var pocket: Dictionary = baskets.get(owner, {})
	var d := p.data
	for ticket: String in pocket:
		var card: Dictionary = pocket[ticket]
		if card.kind != p.kind and not (card.kind in AnimalHome.HIVES and p.kind in AnimalHome.HIVES):
			continue
		var packed: Dictionary = card.data
		if p.kind == "duck_house":
			if d.pets.size() + d.hatching.size() + packed.pets.size() > AnimalHome.DUCKS:
				return "There is not enough room in the duck house"
			d.pets.append_array(packed.pets)
			if packed.has("duck_order"):
				d["duck_order"] = packed.duck_order
			if packed.has("leader"):
				d["leader"] = packed.leader
		elif p.kind == "otter_den":
			if d.visits != 0:
				return "Set the basket down by an empty otter den"
			d.merge(packed, true)
		else:
			if not d.combs.is_empty() or d.nectar > 0.08:
				return "Use an empty hive for the basket"
			d.merge(packed, true)
		pocket.erase(ticket)
		if pocket.is_empty():
			baskets.erase(owner)
		base._tell(p)
		base.world.save_world()
		send_baskets(who.id)
		return ""
	return "There is no basket for this home here"


func _collect(who: Player, p: Base.Piece) -> String:
	var goods := AnimalHome.produce(p)
	if goods.is_empty():
		return "There is nothing to take yet"
	if who.local and not Save.room_for(goods):
		return "Your pack is full"
	match p.kind:
		"duck_house": p.data.eggs = 0
		"otter_den": p.data.gift = ""
		"bee_hive", "bee_house":
			var suited := BeeWear.dressed(BeeWear.look_of(who))
			if not suited and Clock.now >= float(p.data.get("calm", -1.0)) and AnimalHome.can_fly(Clock.now):
				if _rushing(who):
					_angry(p, who.id)
					base._tell(p)
				if Clock.now < float(p.data.get("grumpy", -1.0)):
					return "Wait for the bees to settle"
			p.data.combs.clear()
			p.data.get("tastes", []).clear()
	base._tell(p)
	base._give.rpc_id(who.id, goods)
	return ""


func _fish(p: Base.Piece, fish: Variant) -> String:
	if p.kind != "otter_den" or fish is not Array or fish.size() != 2 or fish[0] is not int or fish[1] is not float:
		return "Leave a caught fish at the otter den"
	var species: int = fish[0]
	var weight: float = fish[1]
	if species < 0 or species >= FishDB.LIST.size() or not is_finite(weight) or weight <= 0.0 or weight > FishDB.get_species(species).weight.y + 0.025:
		return "Leave a caught fish at the otter den"
	var d := p.data
	var now := AnimalHome.day()
	var today := floori(now)
	var eaten := _eat_offering(d, now)
	if d.last_fish == today or d.has("offering"):
		if eaten:
			base._tell(p)
		return "Come back with another fish tomorrow"
	d["offering"] = {"id": FishDB.get_species(species).id, "weight": weight, "value": FishDB.value_of(species, weight), "until": now + 0.018, "day": today}
	base._tell(p)
	return ""


static func _eat_offering(data: Dictionary, now: float) -> bool:
	var fish: Dictionary = data.get("offering", {})
	if fish.is_empty() or now < float(fish.until):
		return false
	data.erase("offering")
	var when := int(fish.get("day", floori(float(fish.until) - 0.018)))
	data.last_fish = when
	if data.visits < 2:
		data.visits += 1
		if data.visits == 2:
			data["move_in"] = float(fish.until) + 0.067
	elif not data.pets.is_empty():
		data.pets[0].fed = when
		Pets._bond(data.pets[0], "pet_fed_at", 4, Clock.DAY * 0.19)
	return true


static func _hungry(p: Base.Piece) -> int:
	if p.kind != "duck_house":
		return -1
	for i in p.data.pets.size():
		if int(p.data.pets[i].fed) < floori(AnimalHome.day()):
			return i
	return -1


func _feed(who: Player, p: Base.Piece, i: int) -> void:
	var duck: Dictionary = p.data.pets[i]
	duck.fed = floori(AnimalHome.day())
	Pets._bond(duck, "pet_fed_at", 4, Clock.DAY * 0.19)
	duck.friend = _owner(who.id)
	if not p.data.has("duck_order"):
		p.data["leader"] = duck.friend


func _touch(who: Player, p: Base.Piece, action: String, data: Dictionary) -> String:
	var i: Variant = data.get("slot")
	var pets: Array = p.data.get("pets", [])
	if i is not int or i < 0 or i >= pets.size():
		return "That animal is out of sight"
	var pet: Dictionary = pets[i]
	if data.get("seed") != pet.seed:
		return "Look at the animal again"
	var at := AnimalMotion.pose(p, i, Clock.now).origin + Vector3.UP * 0.34
	var eye := _eye(who)
	if eye.distance_squared_to(at) > CARE_REACH ** 2 or not _open_view(eye, at, p.id):
		return "Stand closer to the animal"
	match action:
		"pet":
			var previous: Vector2 = p.parts.get("touch_%d" % i, Vector2(-999.0, -1.0))
			if Clock.now - previous.x > 0.52:
				var reaction := posmod(int(previous.y) + 1, 3)
				if not AnimalHome.fed(pet):
					reaction += 3
				_pet_seen.rpc(p.id, i, Clock.now, reaction)
		"name":
			var label: Variant = data.get("text")
			if label is not String or label.length() > 24 or label.contains("\n") or label.contains("\r"):
				return "Use a short name"
			var target := {"piece": p, "record": pet}
			if not PetTarget.owns(target, who.id, Pets.owner_token(who.id)):
				return "This pet belongs to a friend"
			PetTarget.claim(target, Pets.owner_token(who.id))
			pet.name = Base.sign_text(label, 24)
			base._tell(p)
		"feed_duck":
			if p.kind != "duck_house" or not data.get("item") in AnimalHome.FOOD or int(pet.fed) >= floori(AnimalHome.day()):
				return "This duck has eaten today"
			_feed(who, p, i)
			base._tell(p)
	return ""


static func _eye(who: Player) -> Vector3:
	return who.eye() if who.local else who.net_position + Vector3.UP * Player.EYE


@rpc("authority", "call_local", "reliable")
func _return_fish(id: String, weight: float, value: int) -> void:
	var species := FishDB.ids().find(id)
	if species >= 0:
		Save.receive_fish(species, weight)
	else:
		Save.missing_fish.append({"species": id, "weight": weight, "value": value})
		Save.touch()


func _open_view(eye: Vector3, at: Vector3, home: int) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eye, at, World.SOLID)
	var hit := base.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider.get_meta("piece", 0) == home


func aimed(eye: Vector3, direction: Vector3) -> Vector2i:
	var target := Vector2i.ZERO
	var best_distance := Hands.ARM
	for p: Base.Piece in nearby(eye, AnimalMotion.FOLLOW + 5.0, ["duck_house", "otter_den"]):
		for i in p.data.pets.size():
			var who := PetTarget.read(base.world, Vector3i(PetTarget.HOME, p.id, p.data.pets[i].seed))
			if not PetTarget.available(who):
				continue
			var at := PetTarget.origin(who)
			var along := (at - eye).dot(direction)
			if along >= 0.0 and along < best_distance and (eye + direction * along).distance_squared_to(at) <= 0.34 ** 2 and _open_view(eye, at, p.id):
				best_distance = along
				target = Vector2i(p.id, i)
	return target


@rpc("authority", "call_local", "unreliable")
func _pet_seen(id: int, slot: int, at: float, reaction: int) -> void:
	var p: Base.Piece = _sites.get(id)
	if p == null or slot < 0 or slot >= p.data.pets.size():
		return
	p.parts["touch_%d" % slot] = Vector2(at, reaction)
	_actor_pose(p, slot)
	var eye := get_viewport().get_camera_3d()
	var there := AnimalMotion.pose(p, slot, Clock.now).origin
	if eye != null and eye.global_position.distance_squared_to(there) < AnimalView.SOUND_REACH ** 2 and not Clock.is_night():
		_voice(p, there, 1.02 + (reaction % 3) * 0.095)


func _voice(p: Base.Piece, at: Vector3, pitch: float) -> void:
	var key: String = {"duck_house": "duck_talk", "otter_den": "otter_chirp", "bee_hive": "bee_hum", "bee_house": "bee_hum"}[p.kind]
	Sfx.play_at(key, at, -22.0 if p.kind in AnimalHome.HIVES else -16.0, pitch, AnimalView.SOUND_REACH)


func _actor_pose(p: Base.Piece, i: int) -> void:
	var actors: Array = p.parts.get("actors", [])
	if i < actors.size():
		var seen: Vector2 = p.parts.get("touch_%d" % i, Vector2(-100.0, 0))
		AnimalView.posture(actors[i], p.data.pets[i].seed, AnimalMotion.mode(p), seen.x, int(seen.y))


func dress(p: Base.Piece) -> void:
	AnimalView.dress(p)
	if p.kind in ["duck_house", "otter_den"] and p.parts.has("actors"):
		_sync_actors(p)


func _sync_actors(p: Base.Piece) -> void:
	var actors: Array = p.parts.get_or_add("actors", [])
	var pets: Array = p.data.pets
	while actors.size() < pets.size():
		var figure := AnimalView.actor(p, pets[actors.size()])
		p.node.add_child(figure)
		actors.append(figure)
	while actors.size() > pets.size():
		actors.pop_back().queue_free()
	for i in actors.size():
		AnimalView.shape(p, actors[i], pets[i])
		PetLooks.land_dress(actors[i], p, pets[i])
		_actor_pose(p, i)


func _process(delta: float) -> void:
	if not Net.active or Net.dedicated or _sites.is_empty():
		return
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	_view_wait -= delta
	if _view_wait <= 0.0:
		_view_wait = 0.32
		refresh_view(eye.global_position)
	render(Clock.now)


func refresh_view(at: Vector3) -> void:
	var before := _shown
	_shown = nearby(at, VIEW + 4.0, ["duck_house", "otter_den"])
	for p: Base.Piece in before:
		if p not in _shown:
			for actor_node: MeshInstance3D in p.parts.get("actors", []):
				actor_node.hide()
	for p: Base.Piece in _shown:
		_sync_actors(p)
		for actor_node: MeshInstance3D in p.parts.actors:
			actor_node.show()
	for p: Base.Piece in _swarms:
		p.parts.swarm.hide()
	_swarms = nearby(at, VIEW + 7.0, AnimalHome.HIVES)
	var now := Clock.now
	for p: Base.Piece in _swarms:
		AnimalView.swarm(p, _flying, now, base.world.players.get(p.data.get("bothered", 0)))
	BeeWear.refresh_rests(base.world, self, _flying, now)
	if now >= _sound_at or _sound_at - now > 13.6:
		_sound_at = now + 8.0 + fposmod(now * 0.063, 5.5)
		if not Clock.is_night():
			for p: Base.Piece in nearby(at, AnimalView.SOUND_REACH, AnimalHome.HOMES):
				if p.kind in AnimalHome.HIVES and _flying and p.data.get("flower_count", 0) > 0 or not p.data.get("pets", []).is_empty():
					_voice(p, p.pos + Vector3.UP * 0.5, 0.92 + fposmod(now * 0.03, 0.27))
					break


func render(now: float) -> void:
	for p: Base.Piece in _shown:
		var actors: Array = p.parts.actors
		for i in actors.size():
			var trip: Dictionary = p.data.get("pet_hunt", {})
			actors[i].visible = trip.is_empty() or PetHunt.visible_at(trip, now)
			if not actors[i].visible:
				continue
			AnimalView.pose(p, actors[i], i, now)
			if actors[i].has_node("PetHat") or actors[i].has_node("HuntPrize"):
				var touch: Vector2 = p.parts.get("touch_%d" % i, Vector2(-100.0, 0))
				PetLooks.land_pose(actors[i], p.kind == "otter_den", AnimalMotion.mode(p), now, touch)
	for p: Base.Piece in _swarms:
		if now < float(p.data.get("grumpy", -1.0)):
			AnimalView.swarm(p, _flying, now, base.world.players.get(p.data.get("bothered", 0)))
