class_name Kitchen
extends Node
## The host runs the kitchen. Pack exchanges have a receipt on both sides.

var base: Base
var journal := {}
var stoves := {}
var boards := {}
var electric := {}                  # stoves, fryers, coffee machines and waffle irons that run on sparks
var _window := {}
var _motion := {}
var _meals := {}
var _next := 0
var _pulse := 0
var _sound_left := 0.0
var own := OwnBook.new()            # dishes people thought of themselves


func _ready() -> void:
	base = get_parent() as Base
	own.kitchen = self
	own.name = "Own"
	add_child(own)
	var view := ElectricView.new()
	view.kitchen = self
	view.name = "Electric"
	add_child(view)
	Net.left.connect(_forget)


func clear() -> void:
	own.reset()
	journal.clear()
	stoves.clear()
	boards.clear()
	electric.clear()
	_window.clear()
	_motion.clear()
	_meals.clear()
	_next = 0
	_pulse = 0
	_sound_left = 0.0


func _forget(peer: int, _who: String) -> void:
	_window.erase(peer)
	_motion.erase(peer)


func forget_piece(id: int) -> void:
	stoves.erase(id)
	boards.erase(id)
	electric.erase(id)
	_meals.erase(id)


func shift_times(list: Array, by: float) -> void:
	if is_zero_approx(by):
		return
	for row: Array in list:
		var data: Dictionary = row[6]
		match row[1]:
			"stove", KitchenRules.LONG, ElectricData.STOVE:
				_shift(data, ["fire_start", "fire_until"], by)
				for lane: String in KitchenRules.lanes(row[1]):
					_shift(data.get(lane, {}), ["flip_at", "stir_at"], by)
			"chopping_board":
				_shift(data.get("board", {}), ["cut_at"], by)
				_shift(data.get("slide", {}), ["at"], by)
			_:
				if row[1] in LivelyData.KINDS:
					Lively.shift(data, by)
				BakeRules.shift(row[1], data, by)


func _shift(data: Dictionary, keys: Array[String], by: float) -> void:
	for key in keys:
		if data.has(key):
			data[key] = float(data[key]) + by


func _process(delta: float) -> void:
	if Net.dedicated or DisplayServer.get_name() == "headless":
		return
	KitchenLooks.time()
	_sound_left -= delta
	if _sound_left <= 0.0:
		_sound_left = KitchenLooks.ambience(stoves, get_viewport().get_camera_3d())


func _actor(peer: int) -> String:
	return Save.token.left(64).sha256_text() if peer == 1 else Net.people.get(peer, {}).get("token", "")


func send_to(peer: int) -> void:
	var actor := _actor(peer)
	if not actor.is_empty():
		_resume.rpc_id(peer, base.world.isles.world_id, journal.get(actor, {}))
		own.send_to(peer)


@rpc("authority", "reliable", "call_local")
func _resume(world_key: String, last: Dictionary) -> void:
	if world_key != base.world.isles.world_id:
		return
	_next = int(last.get("seq", 0)) + 1
	var pending: Dictionary = Save.kitchen_payment.get(world_key, {})
	if not pending.is_empty():
		var seq := int(pending.seq)
		if seq == int(last.get("seq", 0)) and pending.ticket == last.get("ticket"):
			_complete(world_key, last)
		else:
			_complete(world_key, {"seq": seq, "ticket": pending.ticket, "why": "Your things are back in your pack"})


func exchange(p: Base.Piece, action: String, lane: String, item: String, spot := -1) -> void:
	var world_key := base.world.isles.world_id
	if _next <= 0 or Save.kitchen_payment.has(world_key):
		base.said.emit("Wait a moment for the kitchen")
		return
	var pay := item if action in ["load", "fuel", "serve"] else (Cookbook.PREP_PAN if action == "scoop" else "")
	var out := item if action == "take" else ""
	if action == "scoop":
		out = Cookbook.loaded_pan(item)
	elif action == "load" and Items.LIST.get(item, {}).has("pan_load"):
		out = Cookbook.PREP_PAN
	elif action == "slice":
		out = Baking.slice_of(item)
	var many := int(p.data.get("mill", {}).get("flour", 1)) if p.kind in BakeRules.MILLS and action == "take" else BakeRules.count_of(out)
	if item.is_empty() or not (out.is_empty() or _room_for(out, pay, many)):
		if not item.is_empty():
			base.said.emit("Your pack is full")
		return
	var caught: Array = []
	if not pay.is_empty() and not Save.take({Cookbook.pack_id(pay): 1}, caught):
		base.said.emit("You need %s" % Cookbook.name_of(pay).to_lower())
		return
	var fish: Dictionary = caught.front().duplicate() if not caught.is_empty() else {}
	if not fish.is_empty():
		fish["fish_id"] = item.trim_prefix("catch:")
		fish.erase("species")
	var ticket := Crypto.new().generate_random_bytes(12).hex_encode()
	Save.kitchen_payment[world_key] = {"seq": _next, "ticket": ticket, "paid": pay, "fish": fish}
	_save_pack()
	if rpc_id(1, &"_exchange", p.id, action, lane, item, spot, _next, ticket, fish) != OK:
		_complete(world_key, {"seq": _next, "ticket": ticket, "why": "Could not reach the host"})


func _save_pack() -> void:
	Save.store(false)
	# Keep the debit and its receipt together even if the connection drops.
	if Save.guest and Net.active:
		Net._profile.rpc_id(1, Save.profile())


func _room_for(item: String, pay: String, many := 1) -> bool:
	if item.begins_with("catch:"):
		return Save.fish_room() > 0
	if pay.is_empty() or not Save.pack.has(pay):
		return Save.room_for({item: many})
	var rest := Save.pack.duplicate()
	rest[pay] -= 1
	rest[item] = rest.get(item, 0) + many
	return Save.slots_used(rest) <= Save.slots()


@rpc("any_peer", "reliable", "call_local")
func _exchange(id: int, action: String, lane: String, item: String, spot: int, seq: int, ticket: String, fish: Dictionary) -> void:
	if not multiplayer.is_server() or not Net.active or seq <= 0 or fish.size() > 3 or ticket.length() != 24 or not ticket.is_valid_hex_number():
		return
	var peer := Net.sender()
	var actor := _actor(peer)
	if actor.is_empty():
		return
	var last: Dictionary = journal.get(actor, {})
	var last_seq := int(last.get("seq", 0))
	if seq <= last_seq:
		if seq == last_seq and ticket == last.ticket:
			_receipt.rpc_id(peer, base.world.isles.world_id, last)
		return
	if seq != last_seq + 1:
		return
	var p := base.piece_of(id, peer)
	var reply := {"seq": seq, "ticket": ticket, "why": ""}
	var now := _arrival()
	if action.length() > 8 or lane.length() > 8 or item.length() > 64 or not _allowed(peer, "pack", now, 0.13):
		reply.why = "Give it a moment"
	elif not _reach(peer, p, lane, spot):
		reply.why = "Come closer"
	else:
		reply.why = _apply(peer, p, action, lane, item, spot, reply, fish)
	journal[actor] = reply
	if reply.why.is_empty():
		base._tell(p)
		base.world.cafe.stock.board.cooked(p, action, lane, item, reply)
	_receipt.rpc_id(peer, base.world.isles.world_id, reply)
	own.made(peer, reply.get("learn", ""))


func _apply(peer: int, p: Base.Piece, action: String, lane: String, item: String, spot: int, reply: Dictionary, fish: Dictionary) -> String:
	if lane in CafeData.LANES:              # the pass, a guest's table, somebody who comes to work: src/cafe
		return base.world.cafe.apply(peer, p, action, lane, item, spot, reply, fish)
	var who: Player = base.world.players[peer]
	if action in ["load", "fuel", "serve"] and who.held_item != item:
		return "Hold it in your paws"
	if p.kind in ElectricData.KINDS:
		var word: Variant = Electric.apply(self, p, action, lane, item, reply, fish)
		if word != null:                    # the pan and the pot are like any stove's
			return word
	elif p.kind in Baking.PIECES or action == "slice" or Baking.whole(item):
		return BakeRules.apply(self, peer, p, action, lane, item, spot, reply, fish)
	match action:
		"fuel":
			if not KitchenRules.is_stove(p.kind) or lane != "fire" or not Cookbook.FUEL.has(item):
				return "The stove takes wood or charcoal"
			if float(p.data.get("fire_until", 0.0)) - Clock.now > 108.0:
				return "The fire has enough fuel"
			KitchenRules.refuel(p, item)
		"load":
			var raw: String = Items.LIST.get(item, {}).get("ingredient", item)
			if not Cookbook.fresh(raw):
				return "Try a fresh ingredient"
			var paid_fish := {}
			if item.begins_with("catch:"):
				paid_fish = _checked_fish(item, fish)
				if paid_fish.is_empty():
					return "Choose a fish from your pack"
			if p.kind == "chopping_board" and lane == "board" and item == raw:
				if p.data.has("board"):
					return "Clear the board first"
				if not Items.LIST.has(Cookbook.chopped(raw)):
					return "This ingredient goes in whole"
				p.data.board = {"id": raw, "cuts": 0, "fish": paid_fish}
			elif lane in KitchenRules.lanes(p.kind):
				if not KitchenRules.can_add(p, lane):
					return "Serve this batch first"
				KitchenRules.add(p, lane, raw, raw != item)
				if Items.LIST.get(item, {}).has("pan_load"):
					reply.give = Cookbook.PREP_PAN
					reply.hold = true
			else:
				return "Look at the board, pan or pot"
		"scoop":
			if p.kind != "chopping_board" or lane != "board" or who.held_item != Cookbook.PREP_PAN:
				return "Hold your prep pan at the board"
			var b: Dictionary = p.data.get("board", {})
			if b.get("cuts", 0) != KitchenRules.CUTS or KitchenRules.board_output(p) != item:
				return "Chop the food first"
			reply.give = Cookbook.loaded_pan(item)
			reply.hold = true
			p.data.slide = {"item": b.id, "at": Clock.now, "to": p.node.to_local(base.world.isles.player_pos(who))}
			p.data.erase("board")
		"take":
			if p.kind == "chopping_board" and lane == "board":
				if item.is_empty() or item != KitchenRules.board_output(p):
					return "Someone moved the food"
				var b: Dictionary = p.data.board
				p.data.erase("board")
				reply.give = item
				if item.begins_with("catch:"):
					reply.fish = b.get("fish", {})
				reply.hold = true
			elif lane in KitchenRules.lanes(p.kind):
				if item.is_empty() or item != KitchenRules.output(p, lane):
					return "Look again before serving"
				var dish: String = Items.LIST[item].dish
				p.data.erase(lane)
				p.data["card"] = dish
				reply.give = item
				reply.learn = dish
				reply.hold = true
			else:
				return "Look at the food"
		"serve":
			if lane != "table" or not Cookbook.serving(item) or not KitchenRules.spot_clear(base, p, spot):
				return "Find a clear place at the table"
			var plates: Dictionary = p.data.get_or_add("plates", {})
			if plates.has(spot):
				return "There's a plate there already"
			plates[spot] = item
		"eat":
			var plates: Dictionary = p.data.get("plates", {})
			if lane != "table" or not Cookbook.serving(item) or plates.get(spot) != item:
				return "Someone ate that already"
			plates.erase(spot)
			reply.eat = item
			reply.company = _company(peer, p)
		_:
			return "Try the board, stove or table"
	return ""


@rpc("authority", "reliable", "call_local")
func _receipt(world_key: String, reply: Dictionary) -> void:
	if world_key != base.world.isles.world_id:
		return
	if int(reply.seq) >= _next:
		_next = int(reply.seq) + 1
	_complete(world_key, reply)


func _complete(world_key: String, reply: Dictionary) -> void:
	var pending: Dictionary = Save.kitchen_payment.get(world_key, {})
	if pending.is_empty() or int(pending.seq) != int(reply.seq) or pending.ticket != reply.ticket:
		return
	Save.kitchen_payment.erase(world_key)
	var why: String = reply.get("why", "")
	if not why.is_empty():
		var paid: String = pending.paid
		if not pending.fish.is_empty():
			_return_fish(pending.fish)
		elif not paid.is_empty():
			Save.give({paid: 1})
		base.said.emit(why)
	elif reply.has("give"):
		var item: String = reply.give
		if item.begins_with("catch:"):
			_return_fish(reply.get("fish", {}))
		else:
			Save.give({item: maxi(1, int(reply.get("count", 1)))})
		var dish: String = reply.get("learn", "")
		if not dish.is_empty():
			if not OwnDish.is_key(dish):
				Save.kitchen_learned[dish] = true
			base.said.emit(Items.name_of(item) + "  " + "★".repeat(Items.LIST[item].stars))
		if reply.get("tray", false):
			base.world.cafe.hands.trayed(item)
		if reply.get("hold", false) and base.world.me != null:
			base.world.me.hold_item(item)
		if reply.get("company", false):
			_shared_meal()
	elif reply.has("eat"):
		Save.feed(reply.eat)
		Sfx.play("eat", -4.0)
		if reply.get("company", false):
			_shared_meal()
	if why.is_empty():
		base.world.cafe.stock.answered(reply)      # coins for the market boat leave with the same save
	_save_pack()


func _checked_fish(item: String, fish: Dictionary) -> Dictionary:
	var weight: Variant = fish.get("weight")
	var value: Variant = fish.get("value")
	var n := Cookbook.fish_index(item)
	if n < 0 or fish.get("fish_id") != item.trim_prefix("catch:") or not (weight is int or weight is float):
		return {}
	if not is_finite(weight) or weight < 0.0 or weight > 5001.0 or not (value is int or value is float) or not is_finite(value):
		return {}
	var expected := FishDB.value_of(n, weight)
	if value < 0 or value > expected + maxi(1, roundi(expected * 0.08)):
		return {}
	return {"fish_id": fish.fish_id, "weight": weight, "value": int(value)}


func _return_fish(record: Dictionary) -> void:
	if record.is_empty():
		return
	var fish := record.duplicate()
	var n := FishDB.ids().find(fish.get("fish_id", ""))
	fish.species = fish.get("fish_id", "")
	fish.erase("fish_id")
	if n >= 0:
		fish.species = n
		Save.bag.append(fish)
	else:
		Save.missing_fish.append(fish)
	Save.touch()


func _company(peer: int, p: Base.Piece) -> bool:
	var diners: Dictionary = _meals.get_or_add(p.id, {})
	var actor := _actor(peer)
	var shared := false
	for key: String in diners.keys():
		var meal: Dictionary = diners[key]
		if Clock.now - float(meal.at) > 60.0:
			diners.erase(key)
		elif key != actor:
			shared = true
			if not meal.shared and Net.roster.has(meal.peer) and _actor(meal.peer) == key:
				_shared_meal.rpc_id(meal.peer)
				meal.shared = true
	diners[actor] = {"at": Clock.now, "peer": peer, "shared": shared}
	return shared


@rpc("authority", "reliable", "call_local")
func _shared_meal() -> void:
	Save.food = minf(100.0, Save.food + 6.0)
	Save.drink = minf(100.0, Save.drink + 8.0)
	Save.touch()
	base.said.emit("Good food, good company")


func work(p: Base.Piece, action: String, lane: String, phase := 0.0, card := "") -> void:
	_pulse += 1
	_work.rpc_id(1, p.id, action, lane, phase, card, _pulse)


@rpc("any_peer", "reliable", "call_local")
func _work(id: int, action: String, lane: String, phase: float, card: String, pulse: int) -> void:
	if not multiplayer.is_server() or not Net.active or action.length() > 5 or lane.length() > 5:
		return
	var peer := Net.sender()
	if not Net.roster.has(peer):
		return
	var record: Dictionary = _window.get_or_add(peer, {})
	if pulse <= int(record.get("pulse", 0)):
		return
	record.pulse = pulse
	var now := _arrival()
	var p := base.piece_of(id, peer)
	if not _reach(peer, p, lane) or not _allowed(peer, "hands", now, 0.14):
		return
	if p.kind in Baking.PIECES or action == "knob":
		if BakeRules.work(self, peer, p, action, phase, card, now):
			base._tell(p)
		return
	match action:
		"chop":
			if lane != "board" or not p.data.has("board"):
				return
			var b: Dictionary = p.data.board
			var cuts := int(b.cuts)
			if cuts == KitchenRules.CUTS or (b.has("cut_at") and Clock.now - float(b.cut_at) < 0.27):
				return
			b.cuts = cuts + 1
			b.cut_at = Clock.now
		"flip":
			if not KitchenRules.is_pan(lane) or not lane in KitchenRules.lanes(p.kind):
				return
			var v := KitchenRules.get_vessel(p, lane)
			var a := KitchenRules.age(p, v)
			if v.is_empty() or not KitchenRules.lit(p) or a < 1.0 or v.has("flip_heat") or KitchenRules.done(lane, v, a):
				return
			v.flip_heat = a
			v.flip_at = Clock.now
		"stir":
			if not KitchenRules.is_pot(lane) or not lane in KitchenRules.lanes(p.kind) or not is_finite(phase) or absf(phase) > PI or not _stir(peer, p, lane, phase, now):
				return
		"card":
			if not KitchenRules.is_stove(p.kind) or card.length() > 64 or not Cookbook.DISHES.has(card) and not OwnDish.pages.has(card):
				return
			p.data.card = card
		_:
			return
	base._tell(p)


func _stir(peer: int, p: Base.Piece, lane: String, phase: float, now: float) -> bool:
	var v := KitchenRules.get_vessel(p, lane)
	var a := KitchenRules.age(p, v)
	if v.is_empty() or not KitchenRules.lit(p) or a > KitchenRules.POT_DONE:
		return false
	var previous: Dictionary = _motion.get(peer, {})
	var step := 0.0
	if previous.get("id") == p.id and previous.get("lane") == lane and now - float(previous.at) <= 0.8 and float(previous.get("heat", 0.0)) <= a:
		step = wrapf(phase - float(previous.phase), -PI, PI)
	_motion[peer] = {"id": p.id, "lane": lane, "at": now, "phase": phase, "heat": a}
	if absf(step) >= 0.14 and absf(step) <= 2.5:
		var turn := float(v.get("stir_arc", 0.0)) + step
		if absf(turn) >= TAU:
			v.turns = int(v.get("turns", 0)) + 1
		v.stir_arc = fmod(turn, TAU)
		v.caught = KitchenRules.caught(v, a)
		v.stir_heat = a
	v.stir_at = Clock.now
	v.spoon_was = v.get("spoon", phase)
	v.spoon = phase
	return true


func _arrival() -> float:
	# Keep the network limit steady even when a night is skipped.
	return Clock.now if multiplayer.get_peers().is_empty() else Time.get_ticks_msec() * 0.001


func _allowed(peer: int, key: String, now: float, gap: float) -> bool:
	var record: Dictionary = _window.get_or_add(peer, {})
	if record.has(key) and now >= float(record[key]) and now - float(record[key]) < gap:
		return false
	record[key] = now
	return true


func _reach(peer: int, p: Base.Piece, lane: String, spot := -1) -> bool:
	if lane in CafeData.LANES:
		return base.world.cafe.near(peer, p, lane, spot)
	var who: Player = base.world.players.get(peer)
	if who == null or p == null or who.swimming or who.sitting and not Picnic.is_one(p.kind):
		return false
	var local := Vector3.ZERO
	match lane:
		"board":
			if p.kind != "chopping_board":
				return false
			local = KitchenRules.BOARD
		"table":
			var spots := KitchenRules.spots(p)
			if spot < 0 or spot >= spots.size():
				return false
			local = spots[spot]
		"pan", "pot", "pan2", "pot2", "fire", "card":
			if not KitchenRules.is_stove(p.kind):
				return false
			local = KitchenRules.lane_at(p.kind, lane)
			if not local.is_finite():
				return false
		_:
			local = BakeRules.lane_at(p, lane)
			if not local.is_finite():
				return false
	var at := p.node.to_global(local)
	if not base.world.isles.aimed(who, at, Hands.ARM + 0.28, 0.70, false):
		return false
	var eye := base.world.isles.player_pos(who) + Vector3.UP * Player.EYE
	var ray := PhysicsRayQueryParameters3D.create(eye, at, World.SOLID)
	var hit := base.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider.get_meta("piece", -1) == p.id
