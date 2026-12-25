class_name Pets
extends Node
## The host keeps ownership, care and hunting. The pack stays with its player.

signal dialogue(card: Dictionary)

var world: World
var choices := Vector3i.ZERO
var naming := Vector3i.ZERO
var payments := PetPayments.new()
var _serial := 0
var _menu: Array[String] = []
var _companions: Dictionary = {}
var _days: Dictionary = {}
var _sent: Dictionary = {}
var _after: Dictionary = {}
var _offered: Dictionary = {}
var _touched: Dictionary = {}
var _next_tick := 0.0


static func owner_token(peer: int) -> String:
	return Save.token.left(64).sha256_text() if peer == 1 and not Net.dedicated else str(Net.people.get(peer, {}).get("token", ""))


func _ready() -> void:
	payments.name = "Payments"
	payments.pets = self
	add_child(payments)
	Net.left.connect(_left)


func _left(peer: int, _name: String) -> void:
	_after.erase(peer)
	_sent.erase(peer)
	_offered.erase(peer)
	_touched.erase(Vector3i(PetTarget.SEA, peer, 0))


func reset() -> void:
	close()
	naming = Vector3i.ZERO
	_companions.clear()
	_days.clear()
	_sent.clear()
	_after.clear()
	_offered.clear()
	_touched.clear()
	_next_tick = 0.0
	_serial = 0
	payments.reset()


func save() -> Dictionary:
	return {"companions": _companions, "days": _days, "paid": payments.journal}


func restore(data: Dictionary, offset: float) -> void:
	_companions = data.get("companions", {})
	_days = data.get("days", {})
	payments.journal = data.get("paid", {})
	shift(offset)


func shift(offset: float) -> void:
	for row: Dictionary in _companions.values():
		_shift(row.get("trip", {}), offset)
		_shift_care(row.care, offset)


func shift_homes(offset: float, tell := false) -> void:
	for p: Base.Piece in world.base.animals._sites.values():
		_shift(p.data.get("pet_hunt", {}), offset)
		for pet: Dictionary in p.data.get("pets", []):
			_shift_care(pet, offset)
		if tell and p.data.has("pet_hunt"):
			world.base._tell(p)


func retime(offset: float) -> void:
	shift(offset)
	shift_homes(offset, true)
	for peer: int in world.players:
		share(peer)


static func _shift(job: Dictionary, offset: float) -> void:
	if job.has("start"):
		job.start += offset
		if job.has("recall_at"):
			job.recall_at += offset


static func _shift_care(row: Dictionary, offset: float) -> void:
	for key: String in ["pet_fed_at", "pet_touch_at", "pet_time"]:
		if row.has(key):
			row[key] += offset


static func _signature(card: Dictionary) -> String:
	return str(card.get("pet_id", "%s/%s/%s" % [card.kind, card.get("look_seed", -1), card.get("span", 0)]))


func offer(peer: int, card: Dictionary, profile: Variant) -> void:
	var token := owner_token(peer)
	if token.is_empty():
		return
	var old: Dictionary = _companions.get(token, {})
	var first := not _offered.has(peer)
	if card.is_empty():
		_offered.erase(peer)
		_companions.erase(token)
		return
	_offered[peer] = true
	var identity := _signature(card)
	var carried := PetCatalogue.clean_care(profile)
	if old.get("card", "") == identity:
		if first:
			# The same hat can travel through several worlds in a player-kept pack.
			# A world last visited before it was removed must not recreate it.
			var care: Dictionary = old.care
			if int(carried.wear_rev) > int(care.get("wear_rev", 0)):
				care["hat"] = carried.hat
				care["wear_rev"] = carried.wear_rev
			care["bond"] = maxi(int(care.get("bond", 0)), int(carried.bond))
		return
	var care := carried if first else PetCatalogue.clean_care(null)
	var waiting: Dictionary = old.get("trip", {}) if first else {}
	_touched.erase(Vector3i(PetTarget.SEA, peer, 0))
	_companions[token] = {"card": identity, "care": care, "stay": Vector3.INF, "trip": waiting}


func allows_card(peer: int, card: Dictionary) -> bool:
	if not _offered.has(peer) and not card.is_empty():
		return true
	var old: Dictionary = _companions.get(owner_token(peer), {})
	if old.get("trip", {}).is_empty() and old.get("care", {}).get("hat", "") == "":
		return true
	return not card.is_empty() and old.get("card", "") == _signature(card)


func share(peer: int) -> void:
	var row: Dictionary = _companions.get(owner_token(peer), {})
	if not row.is_empty():
		_companion_care.rpc(peer, row.care, row.trip, row.stay)


func send_to(guest: int) -> void:
	payments.send_to(guest)
	for peer: int in world.players:
		var row: Dictionary = _companions.get(owner_token(peer), {})
		if not row.is_empty():
			_companion_care.rpc_id(guest, peer, row.care, row.trip, row.stay)


@rpc("authority", "reliable", "call_local")
func _companion_care(peer: int, care: Dictionary, trip: Dictionary, stay: Vector3) -> void:
	var who: Player = world.players.get(peer)
	if who == null or who.companion == null:
		return
	var pet := who.companion
	var old: Dictionary = pet.trip
	pet.care = care.duplicate()
	pet.trip = trip.duplicate(true)
	pet.staying = stay
	if who.local and not old.is_empty() and (trip.is_empty() or trip.get("follow", false) and not old.get("follow", false)):
		pet.call_over()
	if not trip.is_empty() and not PetHunt.ready(trip, Clock.now):
		if pet.mounted and who.local:
			who.dismount()
		pet.calling = false
	pet.dress_pet()
	if who.local:
		var tidy := PetCatalogue.clean_care(care)
		if Save.pet_care != tidy:
			Save.pet_care = tidy
			Save.touch()


func request(key: Vector3i, action: String, item := "", words := "", pane := Vector3.ZERO) -> String:
	if not Net.active or world.me == null:
		return ""
	if action in ["dress", "feed"]:
		return payments.pay(key, action, item, pane)
	if action == "finger":
		_request_finger.rpc_id(1, key, pane)
		return ""
	_serial += 1
	if rpc_id(1, &"_request", _serial, key, action, words, pane) != OK:
		return "Could not reach the host"
	return ""


@rpc("any_peer", "reliable", "call_local")
func _request(serial: int, key: Vector3i, action: String, words: String, pane: Vector3) -> void:
	if not world.hosting or not Net.active or action not in ["pet", "name", "hunt", "take", "recall", "stay", "follow", "unhat"] + Little.ASKS:
		return
	var peer := Net.sender()
	if serial <= int(_sent.get(peer, 0)):
		return
	_sent[peer] = serial
	var who: Player = world.players.get(peer)
	if who == null:
		return
	var why := checked(who, key, action, "", words, pane, {}, [])
	if not why.is_empty():
		_notice.rpc_id(peer, why)


@rpc("any_peer", "call_local", "unreliable_ordered")
func _request_finger(key: Vector3i, pane: Vector3) -> void:
	if not world.hosting or not Net.active:
		return
	var who: Player = world.players.get(Net.sender())
	if who != null:
		checked(who, key, "finger", "", "", pane, {}, [])


@rpc("authority", "call_local", "reliable")
func _notice(words: String) -> void:
	world.base.said.emit(words)                 # the screen puts the keys in


func checked(who: Player, key: Vector3i, action: String, item: String, words: String, pane: Vector3,
		pay: Dictionary, fish: Array) -> String:
	var now := Engine.get_physics_frames()
	var timers: Dictionary = _after.get_or_add(who.id, {})
	var interval := 0.17 if action == "finger" else (0.48 if action == "pet" else 0.22)
	var lane := action if action in ["finger", "pet", "recall"] else "care"
	if now < int(timers.get(lane, 0)):
		return "Give it a moment"
	timers[lane] = now + ceili(interval * Engine.physics_ticks_per_second)
	return _apply(who, key, action, item, words, pane, pay, fish)


func _apply(who: Player, key: Vector3i, action: String, item: String, words: String, pane: Vector3,
		pay: Dictionary, fish: Array) -> String:
	if who.frozen or who.asleep or pay.size() > 1 or fish.size() > 2 or words.length() > 32 or item.length() > 80:
		return "Wait a moment"
	if action == "recall" and pay.is_empty() and fish.is_empty():
		_recall(who)
		return ""
	var pet := PetTarget.read(world, key)
	if pet.is_empty() or not PetTarget.reachable(world, who, pet):
		return "" if action == "finger" else "Stand closer to the pet"
	var token := owner_token(who.id)
	var owner := PetTarget.owns(pet, who.id, token)
	if action not in ["pet", "feed", "finger"] and not owner:
		return "This pet belongs to a friend"
	if action not in ["dress", "feed"] and (not pay.is_empty() or not fish.is_empty()):
		return "Check what you are holding"
	if key.x == PetTarget.LITTLE:
		var said: Variant = world.little.asked(who, key, action, item, pay, fish)
		if said is String:
			return said
	var record: Dictionary = pet.record
	match action:
		"finger":
			_move_finger(who, key, pet, pane)
			return ""
		"pet":
			var previous: Dictionary = _touched.get(key, {})
			if Clock.now - float(previous.get("at", -100.0)) < 0.72:
				return ""
			_react(who, key, pet, pane)
			if key.x != PetTarget.LITTLE and owner and _bond(record, "pet_touch_at", 1, 18.0):
				_publish(key, pet)
			return ""
		"feed":
			if item != who.held_item or not _food_ok(pet.kind, item, pay, fish):
				return "Hold a pet treat or a small fish"
			if not _bond(record, "pet_fed_at", 8 if item == PetCatalogue.TREAT else 4, Clock.DAY * 0.19):
				return "This pet is full"
			if pet.kind == "duck":
				world.base.animals._feed(who, pet.piece, pet.slot)
			elif pet.kind == "otter":
				record.fed = floori(AnimalHome.day())
			_react(who, key, pet, pane)
		"dress":
			if item not in PetCatalogue.HATS or item != who.held_item or not Power.paid_for({item: 1}, pay, {}) or not fish.is_empty():
				return "Hold a pet hat"
			if not String(record.get("hat", "")).is_empty():
				return "Take off the hat first"
			_change_hat(key, record, item)
			PetTarget.claim(pet, token)
		"unhat":
			var hat: String = record.get("hat", "")
			if hat not in PetCatalogue.HATS:
				return "There is no hat to take"
			if not _can_mail(who, token, {"items": {hat: 1}}):
				return "Make space in your pack"
			_change_hat(key, record, "")
			_publish(key, pet)
			_mail(who.id, token, {"items": {hat: 1}})
			return ""
		"name":
			if words.length() > 24 or words.contains("\n") or words.contains("\r") or pet.has("animal"):
				return "Use a short name"
			var name_: String = Base.sign_text(words, 24)
			if name_.is_empty() and pet.kind == "fish":
				record.erase("name")
			else:
				record["name"] = name_
			PetTarget.claim(pet, token)
		"hunt":
			return _hunt(who, key, pet, token)
		"take":
			return _take(who, key, pet, token)
		"stay", "follow":
			if pet.has("animal"):
				var animal: Companion = pet.animal
				var row: Dictionary = _companions.get(token, {})
				if row.is_empty() or not animal.trip.is_empty() or animal.mounted:
					return "Wait for your companion"
				row.stay = PetTarget.origin(pet, true) if action == "stay" else Vector3.INF
				share(who.id)
				return ""
			if pet.kind != "duck":
				return "This pet stays at home"
			var p: Base.Piece = pet.piece
			p.data["duck_order"] = action
			if action == "follow":
				p.data["leader"] = token
			else:
				p.data.erase("leader")
			PetTarget.mark_home(p.data, who.id)
		_:
			return "That choice is gone"
	_publish(key, pet)
	return ""


static func _change_hat(key: Vector3i, record: Dictionary, item: String) -> void:
	if item.is_empty():
		record.erase("hat")
	else:
		record["hat"] = item
	if key.x == PetTarget.SEA:
		record["wear_rev"] = int(record.get("wear_rev", 0)) + 1


static func _food_ok(kind: String, item: String, pay: Dictionary, fish: Array) -> bool:
	if item == PetCatalogue.TREAT or kind == "duck" and item in AnimalHome.FOOD:
		return fish.is_empty() and Power.paid_for({item: 1}, pay, {})
	var species := Cookbook.fish_index(item) if item.begins_with("catch:") else -1
	return species >= 0 and fish.size() == 2 and fish[0] is int and fish[0] == species 		and (fish[1] is int or fish[1] is float) and PetCatalogue.small_fish(species, float(fish[1])) 		and Power.paid_for({"fish:%d" % species: 1}, pay, {})


static func _bond(record: Dictionary, field: String, amount: int, wait: float) -> bool:
	if Clock.now - float(record.get(field, -100000.0)) < wait:
		return false
	record[field] = Clock.now
	record["bond"] = mini(100, int(record.get("bond", 0)) + amount)
	record.get_or_add("pet_time", Clock.now)
	return true


static func _age_care(record: Dictionary) -> bool:
	var before: float = record.get_or_add("pet_time", Clock.now)
	var grew := clampi(floori((Clock.now - before) / (Clock.DAY * 0.55)), 0, 100)
	if grew == 0 or int(record.get("bond", 0)) >= 100:
		return false
	record.pet_time = Clock.now
	record["bond"] = mini(100, int(record.get("bond", 0)) + grew)
	return true


func _publish(key: Vector3i, pet: Dictionary) -> void:
	if key.x == PetTarget.SEA:
		var row: Dictionary = _companions.get(owner_token(key.y), {})
		if not row.is_empty():
			row.care = pet.record
			share(key.y)
	elif key.x == PetTarget.LITTLE:
		world.little.share(key.y)
	else:
		world.base._tell(pet.piece)


func _hunt(who: Player, key: Vector3i, pet: Dictionary, token: String) -> String:
	if pet.kind not in ["manta", "turtle", "stingray", "otter"]:
		return "This pet stays at home"
	if not pet.job.is_empty():
		return "Take the last find first"
	var count: int = _days.get(token, {}).get(Clock.day(), 0)
	if count >= PetHunt.DAILY:
		return "Your pets have hunted four times today"
	var start := PetTarget.origin(pet, true)
	var wide := 1.0
	if pet.has("animal"):
		var animal: Companion = pet.animal
		if animal.mounted:
			return "Get off your companion first"
		wide = animal.fin_reach() * 2.0
	else:
		start -= Vector3.UP * 0.26
	var seed_: int = hash([token, key, Clock.day(), count, floori(Clock.now)])
	var job := PetHunt.plan(world, pet.kind, start, wide, int(pet.record.get("bond", 0)), seed_)
	if job.is_empty():
		return "Try closer to open water"
	job.owner = token.sha256_text().left(24)
	PetTarget.claim(pet, token)
	_days[token] = {Clock.day(): count + 1}
	if key.x == PetTarget.SEA:
		var row: Dictionary = _companions[token]
		row.trip = job
		row.stay = Vector3.INF
		share(who.id)
	else:
		var p: Base.Piece = pet.piece
		p.data["pet_hunt"] = job
		world.base._tell(p)
	world.save_world()
	_notice.rpc_id(who.id, "%s went hunting. H  Call it back" % pet.name)
	return ""


func _take(who: Player, key: Vector3i, pet: Dictionary, token: String) -> String:
	var job: Dictionary = pet.job
	if not PetHunt.ready(job, Clock.now):
		return "Your pet is still on its way"
	var gift: Dictionary = job.get("gift", {})
	if gift.is_empty():
		return "Your pet came back"
	if not _can_mail(who, token, gift):
		return "Make room for what your pet found"
	_end_trip(key, pet)
	_mail(who.id, token, gift)
	return ""


func _end_trip(key: Vector3i, pet: Dictionary) -> void:
	if key.x == PetTarget.SEA:
		var row: Dictionary = _companions.get(owner_token(key.y), {})
		if not row.is_empty():
			row.trip = {}
			share(key.y)
	else:
		var p: Base.Piece = pet.piece
		_rest_otter(p, pet.job)
		world.base._tell(p)


func _rest_otter(p: Base.Piece, job: Dictionary) -> void:
	var at := PetHunt.pose(world, job, Clock.now).origin
	p.data["trail"] = AnimalMotion._trail(at, at, Clock.now, AnimalMotion.Mode.WAIT, p.yaw, AnimalMotion.STEP)
	p.data.erase("pet_hunt")


func _can_mail(who: Player, token: String, gift: Dictionary) -> bool:
	return not token.is_empty() and world.finds._mail.get(token, []).size() < SeaFinds.MAX_MAIL 		and (not who.local or SeaFinds._fits(gift))


func _mail(peer: int, token: String, gift: Dictionary) -> void:
	# Save the removed hat or catch with its pending delivery.
	world.finds._send_gift(peer, token, gift, true)


func _recall(who: Player) -> void:
	var token := owner_token(who.id)
	if token.is_empty():
		return
	var row: Dictionary = _companions.get(token, {})
	var job: Dictionary = row.get("trip", {})
	if not job.is_empty():
		if PetHunt.ready(job, Clock.now):
			job["follow"] = true
		else:
			job["call_home"] = true
			PetHunt.abort(world, job)
		share(who.id)
	elif not row.is_empty() and (row.stay as Vector3).is_finite():
		row.stay = Vector3.INF
		share(who.id)
	for p: Base.Piece in world.base.animals._sites.values():
		var outing: Dictionary = p.data.get("pet_hunt", {})
		if not outing.is_empty() and outing.owner == token.sha256_text().left(24) and not PetHunt.ready(outing, Clock.now):
			PetHunt.abort(world, outing)
			world.base._tell(p)


func tick_home(p: Base.Piece) -> bool:
	var changed := false
	for pet: Dictionary in p.data.get("pets", []):
		changed = _age_care(pet) or changed
	var job: Dictionary = p.data.get("pet_hunt", {})
	if not job.is_empty() and PetHunt.ready(job, Clock.now) and job.get("gift", {}).is_empty():
		_rest_otter(p, job)
		changed = true
	return changed


func _physics_process(delta: float) -> void:
	if not Net.active or not world.hosting:
		return
	_next_tick -= delta
	if _next_tick > 0.0:
		return
	_next_tick = 0.7
	for peer: int in world.players:
		var row: Dictionary = _companions.get(owner_token(peer), {})
		if row.is_empty():
			continue
		var changed := _age_care(row.care)
		if PetHunt.ready(row.trip, Clock.now):
			if row.trip.gift.is_empty():
				row.trip = {}
				changed = true
			elif row.trip.get("call_home", false) and not row.trip.get("follow", false):
				row.trip["follow"] = true
				changed = true
		if changed:
			share(peer)


func _react(who: Player, key: Vector3i, pet: Dictionary, pane: Vector3) -> void:
	var old: Dictionary = _touched.get(key, {})
	var reaction := (int(old.get("reaction", -1)) + 1) % 3
	var finger := Vector3.ZERO
	if pet.kind == "fish":
		var hit := _glass_hit(who, pet, pane)
		finger = PetFish.finger(pet.piece, hit)
	var row := {"at": Clock.now, "reaction": reaction, "finger": finger, "peer": who.id}
	_seen.rpc(key, row)


func _glass_hit(who: Player, pet: Dictionary, fallback: Vector3) -> Vector3:
	var eye_ := PetTarget.eye(who)
	var ray := PhysicsRayQueryParameters3D.create(eye_, eye_ + who.look_basis() * Vector3.FORWARD * Hands.ARM, World.SOLID)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	var p: Base.Piece = pet.piece
	if not hit.is_empty() and hit.collider.get_meta("piece", 0) == p.id:
		return hit.position
	if fallback.is_finite() and fallback.distance_squared_to(p.pos) < 20.0 and eye_.distance_squared_to(fallback) <= Hands.ARM ** 2:
		return fallback
	return PetTarget.origin(pet)


func _move_finger(who: Player, key: Vector3i, pet: Dictionary, pane: Vector3) -> void:
	var row: Dictionary = _touched.get(key, {})
	if pet.kind != "fish" or row.get("peer", 0) != who.id or Clock.now - float(row.at) > PetFish.FINGER_TIME:
		return
	var finger := PetFish.finger(pet.piece, _glass_hit(who, pet, pane))
	if finger.distance_squared_to(row.finger) > 0.025 ** 2:
		_finger.rpc(key, finger, Clock.now)


@rpc("authority", "unreliable_ordered", "call_local")
func _finger(key: Vector3i, to: Vector3, now: float) -> void:
	var row: Dictionary = _touched.get(key, {})
	if not row.is_empty():
		row.before = row.finger
		row.finger = to
		row.moved = now


@rpc("authority", "reliable", "call_local")
func _seen(key: Vector3i, row: Dictionary) -> void:
	var pet := PetTarget.read(world, key)
	if pet.is_empty():
		return
	_touched[key] = row
	if key.x == PetTarget.LITTLE:
		world.little.petted(key.y, int(row.reaction))
		return
	var kind: String = pet.kind
	var at := PetTarget.origin(pet)
	var reaction: int = row.reaction
	match key.x:
		PetTarget.SEA:
			pet.animal.petted = Vector2(row.at, reaction)
		PetTarget.HOME:
			pet.piece.parts["touch_%d" % pet.slot] = Vector2(row.at, reaction)
			world.base.animals._actor_pose(pet.piece, pet.slot)
		PetTarget.GLASS:
			var touches: Dictionary = pet.piece.parts.get_or_add("pet_touches", {})
			touches[key.z] = row
	if world.me != null and world.me.eye().distance_squared_to(at) < 13.0 ** 2:
		var sound: String = {"manta": "manta_call", "stingray": "manta_call", "turtle": "squeak",
			"duck": "duck_talk", "otter": "otter_chirp", "fish": "plop"}[kind]
		Sfx.play_at(sound, at, -23.0, 0.88 + reaction * 0.15, 13.0)
		if reaction != 1:
			PetLooks.hearts(world, at + Vector3.UP * (0.48 if key.x == PetTarget.SEA else 0.19), reaction)


func open(key: Vector3i) -> void:
	var pet := PetTarget.read(world, key)
	if pet.is_empty():
		return
	choices = key
	var hunt: bool = pet.kind in ["manta", "turtle", "stingray", "otter"]
	var ours: LittleOne = pet.get("little")
	var follow: bool = key.x == PetTarget.SEA or pet.kind == "duck" or ours != null and ours.small()
	var menu: Array[Dictionary] = []
	_menu.clear()
	if hunt and pet.job.is_empty():
		_menu.append("hunt")
		menu.append({"text": "Go hunting", "cost": {}})
	if follow and pet.job.is_empty():
		var staying: bool = world.little.friend_of(ours) != world.me if ours != null else (pet.animal.staying.is_finite() if key.x == PetTarget.SEA else pet.piece.data.get("duck_order", "") != "follow")
		_menu.append("follow" if staying else "stay")
		var words := "Come along" if staying else ("Go home" if pet.kind == "duck" or ours != null and world.little.basket() != null else "Stay here")
		menu.append({"text": words, "cost": {}})
	if ours != null:
		for row: Array in world.little.choices(ours):
			_menu.append(row[0])
			menu.append({"text": row[1], "cost": {}})
	_menu.append_array(["hat", "name"])
	menu.append({"text": "Hat", "cost": {}})
	menu.append({"text": "Name and colours" if key.x == PetTarget.SEA else "Name", "cost": {}})
	dialogue.emit({"title": pet.name if ours == null or pet.name else "No name yet", "line": "", "hearts": int(pet.record.get("bond", 0)) / 10 if ours == null else -1, "picks": menu})


func close() -> void:
	if choices != Vector3i.ZERO:
		choices = Vector3i.ZERO
		_menu.clear()
		dialogue.emit({})


func answer(index: int) -> void:
	if index < 0 or index >= _menu.size() or world.me == null:
		return
	var key := choices
	var action := _menu[index]
	var pet := PetTarget.read(world, key)
	close()
	if pet.is_empty():
		return
	match action:
		"hat":
			var hat: String = pet.record.get("hat", "")
			var tip := "Hold a pet hat and look at your pet" if hat.is_empty() else Controls.say("X  Take off the %s" % Items.name_of(hat).to_lower())
			world.me.hands._say(tip)
		"name":
			naming = key
			world.me.hands.wants_panel.emit("companion" if key.x == PetTarget.SEA else "animal_name", 0 if key.x == PetTarget.SEA else key.y)
		_:
			world.me.hands._say(request(key, action))
