class_name NeighbourTalk
extends Node
## The host chooses replies and checks them again before changing a room or a pack.

signal dialog(card: Dictionary)

const REPLY_MS := 260
const LIVE_MS := 45_000
const TALL := 1.2                 # up to here somebody standing can be looked at

var neighbours: Neighbours
var journal: Dictionary = {}
var panel: Dictionary = {}
var _peers: Dictionary = {}
var _cards: Dictionary = {}
var _rates: Dictionary = {}
var _serial := 0


func _ready() -> void:
	Net.left.connect(_left)


func _left(peer: int, _who: String) -> void:
	_peers.erase(peer)
	_cards.erase(peer)
	_rates.erase(peer)


func reset() -> void:
	close()
	journal = {}
	_peers.clear()
	_cards.clear()
	_rates.clear()


func _person_key(peer: int) -> String:
	return Save.token.left(64).sha256_text() if peer == 1 else Net.people.get(peer, {}).get("token", "")


func join(peer: int, raw: Dictionary) -> void:
	var token := _person_key(peer)
	if token.is_empty():
		return
	if _peers.has(peer):
		return
	var incoming := NeighbourBook.tidy(raw)
	if peer != 1 and Net.settings.keep_packs == "server":
		var old: Variant = Net._read_profile(token)
		incoming = NeighbourBook.tidy(old.get("neighbour_book", {}) if old is Dictionary else {})
	var row: Dictionary = journal.get_or_add(token, {"hearts": {}, "days": {}})
	var previous := NeighbourBook.tidy(row.hearts)
	for who: String in previous:
		incoming[who] = maxi(previous[who], incoming.get(who, 0))
	row.hearts = incoming
	_peers[peer] = row
	for who: String in incoming:
		_unlock(who, incoming[who])
	_sync.rpc_id(peer, neighbours.world.isles.world_id, incoming, row.get("gift", ""), row.get("delivery", {}), true)


func server_book(peer: int) -> Dictionary:
	if _peers.has(peer):
		return _peers[peer].hearts
	var old: Variant = Net._read_profile(_person_key(peer))
	return NeighbourBook.tidy(old.get("neighbour_book", {}) if old is Dictionary else {})


func _limited(peer: int) -> bool:
	var now := Time.get_ticks_msec()
	if now < int(_rates.get(peer, 0)):
		return true
	_rates[peer] = now + REPLY_MS
	return false


func _valid_player(peer: int) -> Player:
	var p: Player = neighbours.world.players.get(peer)
	return p if p != null and not p.frozen and not p.asleep else null


func _at_actor(peer: int, id: int, aimed: bool) -> bool:
	var p := _valid_player(peer)
	var record: Dictionary = neighbours.homes.get(id, {})
	if p == null or p.swimming or record.is_empty() or record.leaving:
		return false
	var pose := NeighbourPose.read(record.plan)
	var at := NeighbourPose.rest_at(pose, neighbours.world)
	var job: String = pose.job
	if job in [NeighbourPose.SLEEP, NeighbourPose.BOAT]:
		return false
	return neighbours.world.isles.looks_at(p, at, TALL, Neighbours.NEAR, INF) if aimed else neighbours.world.isles.aimed(p, at + Vector3.UP * 0.7, Neighbours.NEAR, -1.0)


func _at_mat(peer: int, id: int, aimed: bool) -> bool:
	var p := _valid_player(peer)
	var mat: Base.Piece = neighbours.world.base.pieces.get(id)
	if p == null or mat == null or mat.kind != NeighbourPeople.MAT:
		return false
	var at := mat.pos + Vector3.UP * 0.12
	return neighbours.world.isles.aimed(p, at, Neighbours.NEAR, 0.70 if aimed else -1.0)


func hands(p: Player) -> String:
	if p.swimming:
		return ""
	for id: int in neighbours.homes:
		var record: Dictionary = neighbours.homes[id]
		if record.leaving:
			continue
		var actor: NeighbourActor = neighbours.actors.get(id)
		if actor != null and (not actor.visible or actor.position.distance_squared_to(p.global_position) > 6.8 ** 2):
			continue
		var pose := NeighbourPose.read(record.plan)
		var at := NeighbourPose.rest_at(pose, neighbours.world)
		if p.global_position.distance_squared_to(at) > 6.2 ** 2:
			continue
		var job: String = pose.job
		if job == NeighbourPose.BOAT:
			continue
		if not neighbours.world.isles.looks_at(p, at, TALL if job != NeighbourPose.SIT else 0.9, Neighbours.NEAR, NeighbourLead.aim(record.plan, p.id)):
			continue
		var row: Dictionary = NeighbourPeople.PEOPLE[record.who]
		if job == NeighbourPose.SLEEP:
			return "%s is asleep" % row.name
		if Controls.tapped("interact"):
			var fish := ""
			if not Save.bag.is_empty():
				fish = FishDB.get_species(int(Save.bag[-1].species)).get("id", "")
			_hello.rpc_id(1, id, _stock(record.who), fish)
		return "E  Talk to %s" % row.name
	return ""


func _stock(who: String) -> Array:
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	var options: Array = row.likes.duplicate()
	if Honey.PLAIN in options:
		options.append_array(Honey.ITEMS.keys())
	options.append(row.dislike)
	options.append_array(Baking.pack_family(row.get("adores", "")))
	var held := Hotbar.now()
	if Items.LIST.has(held) and not held in options:
		options.push_front(held)
	var have: Array = []
	for item: String in options:
		if Items.LIST.has(item) and Save.count(item) > 0:
			have.append(item)
	return have


func mat_hint(mat: Base.Piece) -> String:
	var id := neighbours.home_at(mat.id)
	if id > 0:
		var record: Dictionary = neighbours.homes[id]
		var room := neighbours.home_room(record)
		var who: String = NeighbourPeople.PEOPLE[record.who].name
		if record.leaving:
			return "%s is packing for the journey" % who
		var suffix := "    RMB  Mat choices"
		if not String(record.parcel).is_empty() or _parcel_waiting():
			suffix = "    E  Take parcel" + suffix
		return (room.why if room.why else "%s's home" % who) + suffix
	var room := neighbours.check_room(mat.id)
	if room.why:
		return room.why
	if not neighbours.unclaimed(mat.id, room):
		return "Someone already lives in this room"
	if neighbours.homes.size() >= Neighbours.LIMIT:
		return "Eight neighbours already live here"
	return "Ready for a neighbour    RMB  Invite"


func choices(mat: int) -> void:
	_mat.rpc_id(1, mat)


func collect(mat: int) -> void:
	if _parcel_waiting():
		var key := neighbours.world.isles.world_id
		var old: Dictionary = Save.neighbour_deliveries[key]
		_delivery(key, old)
		return
	var id := neighbours.home_at(mat)
	if id == 0:
		neighbours.notice.emit(neighbours.check_room(mat).why)
		return
	var item: String = neighbours.homes[id].parcel
	if not item.is_empty() and not Save.room_for({item: 1}):
		neighbours.notice.emit("Your pack is full")
		return
	_take_parcel.rpc_id(1, mat, item)


func _parcel_waiting() -> bool:
	return not String(Save.neighbour_deliveries.get(neighbours.world.isles.world_id, {}).get("item", "")).is_empty()


func _reply(text: String, action: String, value: Variant = "", cost := {}) -> Dictionary:
	return {"text": text, "action": action, "value": value, "cost": cost}


@rpc("any_peer", "reliable", "call_local")
func _mat(mat: int) -> void:
	var peer := Net.sender()
	if not _can(peer) or _limited(peer) or not _at_mat(peer, mat, true):
		return
	var id := neighbours.home_at(mat)
	if id > 0:
		var record: Dictionary = neighbours.homes[id]
		var who: String = NeighbourPeople.PEOPLE[record.who].name
		var room := neighbours.home_room(record)
		var line: String = room.why if room.why else "This room is home to %s." % who
		var picks := []
		if not record.leaving:
			picks.append(_reply("Wish a good journey", "leave", id))
		_card(peer, mat, record.who, who + "'s mat", line, picks, true)
		return
	var room := neighbours.check_room(mat)
	if not neighbours.unclaimed(mat, room) or neighbours.homes.size() >= Neighbours.LIMIT:
		var why: String = room.why if room.why else ("Eight neighbours already live here" if neighbours.homes.size() >= Neighbours.LIMIT else "Someone already lives in this room")
		_card(peer, mat, "", "Welcome mat", why, [], true)
		return
	var picks := []
	for who: String in neighbours.offers(mat):
		var row: Dictionary = NeighbourPeople.PEOPLE[who]
		picks.append(_reply("%s, %s" % [row.name, row.job], "invite", who))
	var pending: Dictionary = neighbours.invitations.get(mat, {})
	var invited: Dictionary = NeighbourPeople.PEOPLE.get(pending.get("who", ""), {})
	var title := "Who should visit tomorrow?" if invited.is_empty() else "%s has been asked. You can change your mind." % invited.name
	_card(peer, mat, "", "Welcome mat", title, picks, true)


func _can(peer: int) -> bool:
	return multiplayer.is_server() and Net.active and _peers.has(peer) and Net.roster.has(peer)


@rpc("any_peer", "reliable", "call_local")
func _hello(id: int, stock: Array, fish: String) -> void:
	var peer := Net.sender()
	if not _can(peer) or _limited(peer) or not _at_actor(peer, id, true) or stock.size() > 5 or fish.length() > 50:
		return
	var record: Dictionary = neighbours.homes[id]
	var who: String = record.who
	var row: Dictionary = _peers[peer]
	var days: Dictionary = row.days.get_or_add(who, {})
	var first := not days.has("talk")
	if int(days.get("talk", 0)) != Clock.day():
		days.talk = Clock.day()
		_heart(peer, who, 1)
	neighbours.chat_pause(id, _valid_player(peer))
	var turn: int = days.get("turn", 0)
	var words := _banter(peer, record, fish, turn)
	if first and neighbours.home_room(record).why.is_empty():
		words = "%s %s" % [NeighbourWords.line(who, "intro"), record.welcome]
	days.turn = (int(days.get("turn", 0)) + 1) % 15000
	_chat(peer, id, words, _clean_stock(stock), fish)


func _clean_stock(stock: Array) -> Array[String]:
	var clean: Array[String] = []
	for item: Variant in stock:
		if item is String and Items.LIST.has(item) and not Items.is_gear(item) and not item in clean:
			clean.append(item)
	return clean


func _chat(peer: int, id: int, text: String, stock: Array, fish := "") -> void:
	var record: Dictionary = neighbours.homes[id]
	var who: String = record.who
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	var days: Dictionary = _peers[peer].days.get(who, {})
	var picks := [_reply("Talk a little", "chat")]
	var company := neighbours.company
	if int(company.walking.get(id, {}).get("peer", 0)) == peer:
		picks.append(_reply("That's all, thanks", "part"))
	elif company.can_come(id, peer):
		picks.append(_reply("Come along", "follow"))
	if int(days.get("gift_day", 0)) != Clock.day() and not stock.is_empty():
		picks.append(_reply("Offer a present", "gifts", 0))
	if not neighbours.world.cafe.staff.row_of(id).is_empty():
		picks.append(_reply("About work", "cafe_work"))      # one of yours: src/cafe/cafe_staff.gd
	var wish := _wish_index(who)
	if wish >= 0 and picks.size() < 4 and int(days.get("wish_day", 0)) != Clock.day():
		var label := "Check the wish" if int(days.get("asked", 0)) == Clock.day() else "Any little wishes?"
		picks.append(_reply(label, "wish", wish))
	_card(peer, id, who, row.name, text, picks, false, stock, fish)


func _wish_index(who: String) -> int:
	var order := NeighbourPeople.PEOPLE.keys().find(who)
	return (order / 2 + Clock.day()) % NeighbourPeople.WISHES.size() if (order + Clock.day()) % 2 == 0 else -1


func _banter(peer: int, record: Dictionary, fish: String, turn: int) -> String:
	var who: String = record.who
	var room := neighbours.home_room(record)
	if room.why:
		return "%s. I'll wait nearby until it's ready again." % room.why
	var world := neighbours.world
	var cue := "morning" if Clock.part() < 0.19 else ("evening" if Clock.part() > 0.53 else "day")
	if world.weather.is_raining() and turn % 3 != 2:
		return NeighbourWords.line(who, "rain", "", turn)
	var festive := SeasonWords.neighbour(who, turn) if turn % 2 == 0 else ""
	if festive:
		return festive
	var options := [[cue, ""], ["work", ""], ["idle", ""]]
	var species := FishDB.ids().find(fish)
	if species >= 0:
		options.append(["fish", FishDB.get_species(species).name])
	var p: Player = world.players.get(peer)
	if p != null:
		var look: Dictionary = Net.roster.get(peer, {}).get("look", {}).get("character", {})
		for article: Array in look.get("wear", {}).values():
			var piece := String(Wardrobe.CLOTHES.get(article[0], {}).get("name", "")).to_lower()
			if not piece.is_empty() and (not piece.ends_with("s") or piece.ends_with("ss")):      # "your hat is", never "your boots is"
				options.append(["wear", piece])
				break
		if BeeWear.dressed(look) and posmod(turn, 3) == 1:
			return BeeWear.remark(turn)
	if neighbours.recent_build(record.at):
		options.append(["build", ""])
	for other: Dictionary in neighbours.homes.values():
		if other.who != who and not other.leaving and record.at.distance_squared_to(other.at) < 35.0 ** 2:
			options.append(["company", NeighbourPeople.PEOPLE[other.who].name])
			break
	for kind: String in ["duck_house", "otter_den", "bee_hive", "stove"]:
		if Pieces.LIST.has(kind) and neighbours._closest(AnimalHome.HIVES if kind == "bee_hive" else [kind], record.at, 37.0) != null:
			options.append([kind, ""])
	var choice: Array = options[posmod(turn, options.size())]
	return NeighbourWords.line(who, choice[0], choice[1], turn / options.size())


func _card(peer: int, target: int, who: String, title: String, words: String,
		picks: Array, mat: bool, stock := [], fish := "") -> void:
	_serial += 1
	var value := {"serial": _serial, "target": target, "who": who, "title": title, "line": words,
		"mat": mat, "hearts": int(_peers[peer].hearts.get(who, -1)) if not mat else -1, "picks": picks}
	_cards[peer] = {"card": value, "until": Time.get_ticks_msec() + LIVE_MS, "stock": stock, "fish": fish}
	_show.rpc_id(peer, value)


@rpc("authority", "reliable", "call_local")
func _show(card: Dictionary) -> void:
	if card.is_empty():
		_hush()
	panel = card
	dialog.emit(card)
	if not card.is_empty() and not card.mat:
		var actor: NeighbourActor = neighbours.actors.get(card.target)
		if actor != null:
			actor.speak(card.line, true)


func close() -> void:
	if panel.is_empty():
		return
	_hush()
	panel = {}
	dialog.emit({})


## The box closes: the voice that read it out stops as well. What they say out loud goes on.
func _hush() -> void:
	var actor: NeighbourActor = neighbours.actors.get(panel.get("target", 0)) if not panel.get("mat", true) else null
	if is_instance_valid(actor) and actor.speech != null and actor.speech.wordless:
		actor.speech.stop()


func answer(index: int) -> void:
	if panel.is_empty() or index < 0 or index >= panel.picks.size():
		return
	var pick: Dictionary = panel.picks[index]
	var payment := ""
	if not pick.cost.is_empty():
		var key := neighbours.world.isles.world_id
		if Save.neighbour_payment.has(key):
			neighbours.notice.emit("The last present is still being checked")
			return
		if not Save.take(pick.cost):
			neighbours.notice.emit("That present isn't in your pack")
			return
		payment = Crypto.new().generate_random_bytes(12).hex_encode()
		Save.neighbour_payment[key] = {"id": payment, "item": pick.value}
		Save.store()
		_flush_profile()
	if rpc_id(1, &"_answer", panel.serial, index, payment) != OK and not payment.is_empty():
		_paid(neighbours.world.isles.world_id, payment, false)


@rpc("any_peer", "reliable", "call_local")
func _answer(serial: int, which: int, payment: String) -> void:
	var peer := Net.sender()
	if not _can(peer):
		return
	var data: Dictionary = _peers[peer]
	var key := neighbours.world.isles.world_id
	if payment.length() == 24 and data.get("gift", "") == payment:
		_paid.rpc_id(peer, key, payment, true)
		return
	var session: Dictionary = _cards.get(peer, {})
	if _limited(peer) or session.is_empty() or session.card.serial != serial 			or Time.get_ticks_msec() > session.until or which < 0 or which >= session.card.picks.size():
		_reject(peer, payment, "Try asking again")
		return
	var card: Dictionary = session.card
	var pick: Dictionary = card.picks[which]
	var id: int = card.target
	var who: String = card.who
	if (card.mat and not _at_mat(peer, id, false)) or (not card.mat and not _at_actor(peer, id, false)):
		_reject(peer, payment, "Move a little closer")
		return
	if (pick.cost.is_empty() and not payment.is_empty()) or (not pick.cost.is_empty() and (payment.length() != 24 or not payment.is_valid_hex_number())):
		_reject(peer, payment, "That present couldn't be checked")
		return
	_cards.erase(peer)
	if not card.mat:
		neighbours.chat_pause(id, _valid_player(peer))
	match String(pick.action):
		"invite":
			if neighbours.invite(id, pick.value):
				_note.rpc_id(peer, "Asked %s to come tomorrow" % NeighbourPeople.PEOPLE[pick.value].name)
			else:
				_note.rpc_id(peer, "That room or invitation has changed")
			_show.rpc_id(peer, {})
		"leave":
			if neighbours.home_at(id) == int(pick.value):
				var name_: String = NeighbourPeople.PEOPLE[who].name
				_card(peer, id, who, name_ + "'s mat", "Should %s pack up and leave?" % name_,
					[_reply("Take care, " + name_, "farewell", pick.value), _reply("Stay here", "close")], true)
		"farewell":
			if neighbours.home_at(id) == int(pick.value):
				neighbours.farewell(pick.value)
			_show.rpc_id(peer, {})
		"close":
			_show.rpc_id(peer, {})
		"follow":
			var name_: String = NeighbourPeople.PEOPLE[who].name
			if neighbours.company.come_along(id, _valid_player(peer)):
				_note.rpc_id(peer, "%s walks with you" % name_)
				neighbours._greet.rpc(id, NeighbourCompany.COME[posmod(Clock.day() + id, NeighbourCompany.COME.size())])
			else:
				# Two people asked at once: say plainly who has them.
				var other := int(neighbours.company.walking.get(id, {}).get("peer", 0))
				_note.rpc_id(peer, "%s is already walking with %s" % [name_, Net.name_of(other)] if other not in [0, peer] else "%s can't come right now" % name_)
			_show.rpc_id(peer, {})
		"part":
			neighbours.company.send_home(id, NeighbourCompany.PART[posmod(Clock.day() + id, NeighbourCompany.PART.size())])
			_show.rpc_id(peer, {})
		"chat", "back":
			var days: Dictionary = data.days[who]
			days.turn = (int(days.get("turn", 0)) + 1) % 15000
			_chat(peer, id, _banter(peer, neighbours.homes[id], session.fish, int(days.turn)), session.stock, session.fish)
		"gifts":
			_gift_picks(peer, id, who, session, int(pick.value))
		"cafe_work", "cafe_thank", "cafe_letgo", "cafe_sure":
			neighbours.world.cafe.staff.talk_about(self, peer, id, pick.action, session)
		"give":
			_gift(peer, id, pick.value, payment, session)
		"wish":
			_wish(peer, id, pick.value, session)


func _reject(peer: int, payment: String, words: String) -> void:
	if payment.length() == 24:
		_paid.rpc_id(peer, neighbours.world.isles.world_id, payment, false)
	_note.rpc_id(peer, words)


@rpc("authority", "reliable", "call_local")
func _note(words: String) -> void:
	neighbours.notice.emit(words)


func _gift_picks(peer: int, id: int, who: String, session: Dictionary, page: int) -> void:
	var picks := []
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	var stock: Array = session.stock
	for i in range(page * 2, mini((page + 1) * 2, stock.size())):
		var item: String = stock[i]
		var cost := {} if item == row.dislike else {item: 1}
		picks.append(_reply(Items.name_of(item), "give", item, cost))
	if stock.size() > 2:
		picks.append(_reply("More choices", "gifts", (page + 1) % ceili(stock.size() / 2.0)))
	picks.append(_reply("Back", "back"))
	_card(peer, id, who, row.name, "What would you like to offer?", picks, false, stock, session.fish)


func _gift(peer: int, id: int, item: String, payment: String, session: Dictionary) -> void:
	var who: String = neighbours.homes[id].who
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	var data: Dictionary = _peers[peer]
	var days: Dictionary = data.days[who]
	if item == row.dislike and payment.is_empty():
		_chat(peer, id, "That's not for me. Do you know anybody who'd like it?", session.stock, session.fish)
		return
	if not Items.LIST.has(item) or item not in session.stock or int(days.get("gift_day", 0)) == Clock.day():
		_reject(peer, payment, "Save that for another day")
		return
	if peer != 1 and Net.settings.keep_packs == "server":
		var kept: Variant = Net._read_profile(_person_key(peer))
		var staged: Dictionary = kept.get("neighbour_payment", {}).get(neighbours.world.isles.world_id, {}) if kept is Dictionary else {}
		if staged.get("id") != payment or staged.get("item") != item:
			_reject(peer, payment, "The pack hasn't reached the host yet. Try again")
			return
	data.gift = payment
	days.gift_day = Clock.day()
	var adored: bool = not Baking.family(item).is_empty() and Baking.family(item) == row.get("adores", "")
	_heart(peer, who, 3 if adored else (2 if Honey.likes(row.likes, item) else 1))
	neighbours.world.save_world()
	_paid.rpc_id(peer, neighbours.world.isles.world_id, payment, true)
	var thanks: String = Baking.ADORED_THANKS if adored else NeighbourWords.line(who, "thanks")
	if not adored and Honey.likes(row.likes, item) and not days.has("bow"):
		days["bow"] = true                   # once each: that's how you hear of gift boxes
		thanks += " Next time try a gift box. I do love a bow."
	_chat(peer, id, thanks, session.stock, session.fish)


## A wrapped present, for Gifts: [why not, what they say when it's open]. It's one of the presents
## for today like any other, and the bow counts for something.
func unwrap(peer: int, id: int, item: String) -> Array:
	var who: String = neighbours.homes[id].who
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	var days: Dictionary = _peers[peer].days.get_or_add(who, {})
	if int(days.get("gift_day", 0)) == Clock.day():
		return ["%s had a present from you today. Tomorrow is another day" % row.name, ""]
	days.gift_day = Clock.day()
	var adored: bool = not Baking.family(item).is_empty() and Baking.family(item) == row.get("adores", "")
	var liked: bool = Honey.likes(row.likes, item)
	_heart(peer, who, 4 if adored else (3 if liked else 1))
	neighbours.chat_pause(id, _valid_player(peer))
	if item == row.dislike:
		return ["", "Oh. The bow's nice. Thank you."]
	return ["", Baking.ADORED_THANKS if adored else ("You wrapped it, and I like these. " if liked else "You wrapped it for me. ") + NeighbourWords.line(who, "thanks")]


func _wish(peer: int, id: int, wish: int, session: Dictionary) -> void:
	var record: Dictionary = neighbours.homes[id]
	var who: String = record.who
	var days: Dictionary = _peers[peer].days[who]
	if wish < 0 or wish != _wish_index(who) or int(days.get("wish_day", 0)) == Clock.day():
		_chat(peer, id, "I don't need anything today.", session.stock, session.fish)
		return
	if int(days.get("asked", 0)) == Clock.day() and neighbours.wish_done(record, wish):
		days.wish_day = Clock.day()
		_heart(peer, who, 2)
		_chat(peer, id, "I went and looked. It's just what I asked for. Thank you.", session.stock, session.fish)
		return
	days.asked = Clock.day()
	_chat(peer, id, NeighbourPeople.WISHES[wish], session.stock, session.fish)


func _heart(peer: int, who: String, amount: int) -> void:
	var data: Dictionary = _peers[peer]
	var old: int = data.hearts.get(who, 0)
	var now := mini(NeighbourBook.LIMIT, old + amount)
	data.hearts[who] = now
	_unlock(who, now)
	_sync.rpc_id(peer, neighbours.world.isles.world_id, data.hearts, "", {}, false)
	if old < 6 and now >= 6:
		_note.rpc_id(peer, "%s taught you to make %s" % [NeighbourPeople.PEOPLE[who].name, NeighbourPeople.PEOPLE[who].plan])
	elif old < 4 and now >= 4:
		_note.rpc_id(peer, "%s left you clothes on the Character page" % NeighbourPeople.PEOPLE[who].name)
	elif old < 2 and now >= 2:
		_note.rpc_id(peer, "%s's picture is in the hammer's Home tab" % NeighbourPeople.PEOPLE[who].name)


## A little closer after a visit by boat.
func friend(peer: int, who: String) -> void:
	if _peers.has(peer):
		_heart(peer, who, 1)


func _unlock(who: String, hearts: int) -> void:
	if hearts >= 2:
		neighbours.learn(NeighbourPeople.PORTRAIT + who)
	if hearts >= 6:
		neighbours.learn(NeighbourPeople.PLAN + who)


@rpc("authority", "reliable", "call_local")
func _sync(key: String, book: Dictionary, gift: String, parcel: Dictionary, first: bool) -> void:
	Save.neighbour_book = NeighbourBook.tidy(book)
	for who: String in Save.neighbour_book:
		if Save.neighbour_book[who] >= 4:
			var article := NeighbourPeople.clothing(who)
			if not Save.owned.has(article):
				Save.owned.append(article)
				Save.unseen_clothes.append(article)
	if first:
		var row: Dictionary = Save.neighbour_payment.get(key, {})
		if not row.is_empty():
			var receipt: String = row.get("id", "")
			_paid(key, receipt, receipt == gift)
		if not parcel.is_empty():
			_delivery(key, parcel)
	Save.store()


@rpc("authority", "reliable", "call_local")
func _paid(key: String, receipt: String, accepted: bool) -> void:
	var pending: Dictionary = Save.neighbour_payment.get(key, {})
	if pending.is_empty() or pending.get("id") != receipt:
		return
	if not accepted and pending.get("item") is String:
		Save.give({pending.item: 1})
	Save.neighbour_payment.erase(key)
	Save.store()
	_flush_profile()


func _flush_profile() -> void:
	if Save.guest and Net.active and not multiplayer.is_server():
		Net._profile.rpc_id(1, Save.profile())


@rpc("any_peer", "reliable", "call_local")
func _take_parcel(mat: int, item: String) -> void:
	var peer := Net.sender()
	if not _can(peer) or _limited(peer) or not _at_mat(peer, mat, true):
		return
	var data: Dictionary = _peers[peer]
	var key := neighbours.world.isles.world_id
	var waiting: Dictionary = data.get("delivery", {})
	if not waiting.is_empty() and int(data.get("ack", 0)) != int(waiting.serial):
		_delivery.rpc_id(peer, key, waiting)
		return
	var id := neighbours.home_at(mat)
	if id <= 0:
		return
	var record: Dictionary = neighbours.homes[id]
	if item.is_empty() or record.parcel != item or not Items.LIST.has(item):
		return
	var parcel := {"serial": int(waiting.get("serial", 0)) + 1, "item": item}
	data.delivery = parcel
	record.parcel = ""
	neighbours.world.save_world()
	neighbours.publish(id)
	_delivery.rpc_id(peer, key, parcel)


@rpc("authority", "reliable", "call_local")
func _delivery(key: String, parcel: Dictionary) -> void:
	var latest: Dictionary = Save.neighbour_deliveries.get(key, {})
	var serial: int = parcel.serial
	if int(latest.get("serial", 0)) > serial or not Items.LIST.has(parcel.item):
		return
	if int(latest.get("serial", 0)) == serial and latest.get("item", "") == "":
		_ack.rpc_id(1, serial)
		return
	var got := {parcel.item: 1}
	if not Save.room_for(got):
		Save.neighbour_deliveries[key] = parcel
		Save.store()
		neighbours.notice.emit("Make room in your pack, then check the mat")
		return
	Save.give(got)
	Save.neighbour_deliveries[key] = {"serial": serial, "item": ""}
	Save.store()
	_flush_profile()
	_ack.rpc_id(1, serial)


@rpc("any_peer", "reliable", "call_local")
func _ack(serial: int) -> void:
	var peer := Net.sender()
	if not _can(peer):
		return
	var row: Dictionary = _peers[peer]
	if serial > int(row.get("ack", 0)) and int(row.get("delivery", {}).get("serial", 0)) == serial:
		row.ack = serial
