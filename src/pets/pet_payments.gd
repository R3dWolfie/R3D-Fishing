class_name PetPayments
extends Node
## A paid action leaves a receipt in both saves so a lost reply can be reconciled.

var pets: Pets
var journal: Dictionary = {}
var _next := 0


func reset() -> void:
	journal.clear()
	_next = 0


func send_to(peer: int) -> void:
	var owner := Pets.owner_token(peer)
	if not owner.is_empty():
		_resume.rpc_id(peer, pets.world.isles.world_id, journal.get(owner, {}))


@rpc("authority", "reliable", "call_local")
func _resume(world_id: String, last: Dictionary) -> void:
	if world_id != pets.world.isles.world_id:
		return
	var seq := int(last.get("seq", 0))
	_next = seq + 1
	var pending: Dictionary = Save.pet_payment.get(world_id, {})
	if not pending.is_empty():
		if int(pending.seq) == seq and pending.ticket == last.get("ticket"):
			_finish(world_id, last)
		else:
			_finish(world_id, {"seq": pending.seq, "ticket": pending.ticket, "why": "Your pet item is back in your pack"})


func pay(key: Vector3i, action: String, item: String, pane: Vector3) -> String:
	var world_id := pets.world.isles.world_id
	if _next <= 0 or Save.pet_payment.has(world_id):
		return "Wait for the last pet request"
	var fish := {}
	var ours := key.x == PetTarget.LITTLE
	if action == "feed" and item.begins_with("catch:"):
		var species := Cookbook.fish_index(item)
		var index := Save.bag.find_custom(func(f: Dictionary) -> bool:
			return int(f.species) == species and (ours or PetCatalogue.small_fish(species, f.weight)))
		if index < 0:
			return "Hold a small fish or a pet treat"
		fish = Save.bag.pop_at(index).duplicate()
		fish["species"] = FishDB.get_species(species).id
	elif item in PetCatalogue.HATS or item == PetCatalogue.TREAT or item in AnimalHome.FOOD or ours and LittleCare.food(item):
		if not Save.take({item: 1}):
			return "It is no longer in your pack"
	else:
		return "Hold a hat, a small fish or a pet treat"
	var ticket := Crypto.new().generate_random_bytes(12).hex_encode()
	Save.pet_payment[world_id] = {"seq": _next, "ticket": ticket, "item": item, "fish": fish}
	_save_pack()
	var weight: float = fish.get("weight", -1.0)
	if rpc_id(1, &"_pay", key, action, item, pane, _next, ticket, weight) != OK:
		_finish(world_id, {"seq": _next, "ticket": ticket, "why": "Could not reach the host"})
	return ""


@rpc("any_peer", "reliable", "call_local")
func _pay(key: Vector3i, action: String, item: String, pane: Vector3, seq: int, ticket: String, weight: float) -> void:
	if not pets.world.hosting or not Net.active or seq <= 0 or ticket.length() != 24 or not ticket.is_valid_hex_number():
		return
	var peer := Net.sender()
	var owner := Pets.owner_token(peer)
	var who: Player = pets.world.players.get(peer)
	if owner.is_empty() or who == null:
		return
	var last: Dictionary = journal.get(owner, {})
	var before := int(last.get("seq", 0))
	var world_id := pets.world.isles.world_id
	if seq <= before:
		if seq == before and last.ticket == ticket:
			_reply.rpc_id(peer, world_id, last)
		return
	if seq != before + 1:
		return
	var why := "Check what you are holding"
	if item.length() <= 64 and action in ["dress", "feed"]:
		var species := Cookbook.fish_index(item) if item.begins_with("catch:") else -1
		var cost := {"fish:%d" % species: 1} if species >= 0 else {item: 1}
		var fish := [species, weight] if species >= 0 else []
		why = pets.checked(who, key, action, item, "", pane, cost, fish)
	var reply := {"seq": seq, "ticket": ticket, "why": why}
	journal[owner] = reply
	if why.is_empty():
		pets.world.save_world()
	_reply.rpc_id(peer, world_id, reply)


@rpc("authority", "reliable", "call_local")
func _reply(world_id: String, result: Dictionary) -> void:
	if world_id != pets.world.isles.world_id:
		return
	_next = maxi(_next, int(result.seq) + 1)
	_finish(world_id, result)


func _finish(world_id: String, result: Dictionary) -> void:
	var pending: Dictionary = Save.pet_payment.get(world_id, {})
	if pending.is_empty() or pending.ticket != result.ticket or int(pending.seq) != int(result.seq):
		return
	Save.pet_payment.erase(world_id)
	var why: String = result.why
	if not why.is_empty():
		var fish: Dictionary = pending.fish
		if fish.is_empty():
			Save.give({pending.item: 1})
		else:
			var species := FishDB.ids().find(fish.species)
			if species >= 0:
				fish.species = species
				Save.bag.append(fish)
			else:
				Save.missing_fish.append(fish)
		pets.world.base.said.emit(why)
	_save_pack()


static func _save_pack() -> void:
	Save.store(false)
	if Save.guest and Net.active:
		Net._profile.rpc_id(1, Save.profile())


static func tidy(source: Variant) -> Dictionary:
	var clean := {}
	if source is not Dictionary:
		return clean
	for key: Variant in source.keys().slice(0, 80):
		var row: Variant = source[key]
		if key is not String or key.length() != 24 or not key.is_valid_hex_number() or row is not Dictionary:
			continue
		var seq: Variant = row.get("seq")
		var ticket: Variant = row.get("ticket")
		var item: Variant = row.get("item")
		var fish: Variant = row.get("fish")
		if not (seq is int or seq is float) or not is_finite(seq) or seq < 1 or seq >= 2147483647 				or ticket is not String or ticket.length() != 24 or not ticket.is_valid_hex_number() 				or item is not String or item.length() > 64 or fish is not Dictionary:
			continue
		if fish.is_empty():
			if item in PetCatalogue.HATS or item == PetCatalogue.TREAT or item in AnimalHome.FOOD or LittleCare.food(item):
				clean[key] = {"seq": int(seq), "ticket": ticket, "item": item, "fish": {}}
		elif item.begins_with("catch:") and item == "catch:" + str(fish.get("species", "")):
			var weight: Variant = fish.get("weight")
			var value: Variant = fish.get("value")
			if (weight is int or weight is float) and is_finite(weight) and weight >= 0.0 and weight <= 5001.0 					and (value is int or value is float) and is_finite(value) and value >= 0 and value < 10_000_000:
				clean[key] = {"seq": int(seq), "ticket": ticket, "item": item,
					"fish": {"species": fish.species, "weight": float(weight), "value": int(value)}}
	return clean
