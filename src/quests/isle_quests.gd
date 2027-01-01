class_name IsleQuests
extends Node
## Dialog and all quest decisions run here on the host. Only the pack owner
## can spend from their own pack, using the same payment split as building.

signal dialog(card: Dictionary)
signal delivery(at: Vector3)

const NEAR := 4.7
const PHOTO_REACH := 11.5
const PHOTO_DOT := 0.955
const PHOTO_HOST_DOT := 0.87

var isles: Isles
var catalog: Array = []
var panel: Dictionary = {}
var focus := ""
var tracked_line := ""
var tracked_at := Vector3.INF
var _valid_book: Dictionary = {}
var _books: Dictionary = {}
var _talking: Dictionary = {}
var _rates: Dictionary = {}
var _banter: Dictionary = {}
var _stamp := 0
var _last_photo := 0
var _pending := false
var _first_sync := true


func _ready() -> void:
	Net.left.connect(_forget)


func _forget(peer: int, _name: String) -> void:
	_books.erase(peer)
	_talking.erase(peer)
	_rates.erase(peer)
	_banter.erase(peer)


func reset() -> void:
	close()
	catalog = IsleBook.stories()
	_valid_book = {}
	_first_sync = true
	_books.clear()
	_talking.clear()
	_rates.clear()
	_banter.clear()
	focus = ""
	tracked_line = ""
	tracked_at = Vector3.INF


func local_book() -> Dictionary:
	if _valid_book.is_empty():
		_valid_book = IsleBook.tidy(Save.islander_book)
	return _valid_book


func book_for(peer: int) -> Dictionary:
	return _books[peer] if _books.has(peer) else IsleBook.empty()


func day_seen(book: Dictionary, part: String, who: String) -> bool:
	return IsleBook.day_seen(book, part, who, isles.world_id)


func _mark_day(book: Dictionary, part: String, who: String) -> void:
	IsleBook.mark_day(book, part, who, isles.world_id)


func start_local() -> void:
	_books[1] = IsleBook.tidy(Save.islander_book)
	_learn_carried(_books[1])
	_sync(1)


func join(peer: int, raw: Dictionary) -> void:
	if _books.has(peer):
		_sync(peer)
		return
	var kept: Variant = raw
	var token := _token(peer)
	if token.is_empty():
		return
	if Net.settings.keep_packs == "server":
		var profile: Variant = Net._read_profile(token)
		kept = profile.get("islander_book", {}) if profile is Dictionary else {}
	var incoming := IsleBook.tidy(kept)
	var previous: Dictionary = isles.journal.get(token, {})
	if previous.has("book"):
		_merge(incoming, previous.book)
	_books[peer] = incoming
	_talking.erase(peer)
	_rates.erase(peer)
	_banter.erase(peer)
	_learn_carried(incoming)
	_sync(peer)


func _learn_carried(book: Dictionary) -> void:
	for i in IsleStories.PEOPLE.size():
		if IsleBook.has_letter(book, i, 1):
			isles.learn(IsleStories.PEOPLE[i].piece)


func authoritative_book(peer: int) -> Dictionary:
	return _books.get(peer, {})


func _token(peer: int) -> String:
	return Net.people.get(peer, {}).get("token", "")


func _merge(newer: Dictionary, old: Dictionary) -> void:
	for who: String in old.hearts:
		newer.hearts[who] = maxi(newer.hearts.get(who, 0), old.hearts[who])
	for who: String in old.letters:
		newer.letters[who] = int(newer.letters.get(who, 0)) | int(old.letters[who])
	for part: String in ["seen", "visits", "wishes"]:
		newer[part].merge(old[part])
	IsleBook.merge_days(newer, old)
	var known := {}
	for story: Dictionary in catalog:
		known[story.id] = true
		var ids: Array = story.steps.map(func(s: Dictionary) -> String: return s.id)
		ids.append("done")
		if ids.find(old.progress.get(story.id, "")) > ids.find(newer.progress.get(story.id, "")):
			newer.progress[story.id] = old.progress[story.id]
	for id: String in old.progress:
		if not known.has(id) and not newer.progress.has(id):
			newer.progress[id] = old.progress[id]
	newer.earned = maxi(newer.earned, old.earned)


func _sync(peer: int, message := "", receipt := "", accepted := false, gull := false) -> void:
	var token := _token(peer)
	var last := {}
	if not token.is_empty():
		var record: Dictionary = isles.journal.get_or_add(token, {})
		record.book = _books[peer].duplicate(true)
		if accepted and not receipt.is_empty() and record.get("receipt", {}).get("id") != receipt:
			record.receipt = {"id": receipt, "ok": true}
			isles.world.save_world()
		last = record.get("receipt", {}) if accepted or receipt.is_empty() else {"id": receipt, "ok": false}
	elif not receipt.is_empty():
		last = {"id": receipt, "ok": accepted}
	_book.rpc_id(peer, _books[peer], message, last, gull)


@rpc("authority", "reliable", "call_local")
func _book(raw: Dictionary, message: String, receipt: Dictionary, gull: bool) -> void:
	_valid_book = IsleBook.tidy(raw)
	Save.islander_book = _valid_book.duplicate(true)
	var pay: Variant = Save.islander_payment.get(isles.world_id)
	if pay is Dictionary and (_first_sync or receipt.get("id") == pay.get("id")):
		if pay.has("fish"):
			var got := IsleWishes.settle(pay, receipt.get("id") == pay.get("id") and receipt.get("ok") == true)
			if got and message:
				message += ", with %s" % got
		elif receipt.get("id") != pay.get("id") or receipt.get("ok") != true:
			for item: String in pay.cost:
				if Items.LIST.has(item):
					Save.give({item: pay.cost[item]})
				else:
					Save.strangers[item] = int(Save.strangers.get(item, 0)) + int(pay.cost[item])
		Save.islander_payment.erase(isles.world_id)
		_pending = false
	_first_sync = false
	var earned: int = _valid_book.earned
	if earned > Save.islander_credit:
		Save.money += earned - Save.islander_credit
		Save.islander_credit = earned
	for i in IsleStories.PEOPLE.size():
		var person: Dictionary = IsleStories.PEOPLE[i]
		if IsleBook.has_letter(_valid_book, i, 0) and not Save.islander_parcels.has(person.id) and Save.room_for(person.mail):
			Save.give(person.mail)
			Save.islander_parcels[person.id] = true
		if IsleBook.has_letter(_valid_book, i, 2) and person.clothes not in Save.owned:
			Save.owned.append(person.clothes)
			Save.unseen_clothes.append(person.clothes)
	Save.store()
	if gull and isles.world.me != null:
		delivery.emit(isles.world.me.global_position)
	if message:
		isles.notice.emit(message)
	isles.changed.emit()
	refresh()


func limited(peer: int, key: String, ms: int) -> bool:
	var now := Time.get_ticks_msec()
	var rates: Dictionary = _rates.get_or_add(peer, {})
	if now < int(rates.get(key, 0)):
		return true
	rates[key] = now + ms
	return false


func discover(peer: int, isle: int) -> void:
	if not _books.has(peer):
		return
	var who: String = IsleStories.PEOPLE[isle].id
	var book: Dictionary = _books[peer]
	if not book.seen.has(who):
		book.seen[who] = true
		_sync(peer)


func _at_resident(peer: int, isle: int, aimed: bool) -> bool:
	var p: Player = isles.world.players.get(peer)
	if p == null or p.frozen or p.asleep or p.swimming or not isles.sites.has(isle):
		return false
	var pose: Dictionary = isles.sites[isle].actor.schedule(Clock.now)
	if pose.job == 4:
		return false
	return isles.looks_at(p, pose.at, 1.45, NEAR, INF) if aimed else isles.aimed(p, pose.at + Vector3.UP * 0.9, NEAR, -1.0)


func talk(isle: int) -> void:
	if isles.world.me == null:
		return
	if isles.sites[isle].actor.schedule(Clock.now).job == 4:
		isles.notice.emit("They're asleep. Try after sunrise.")
		return
	var stock := {}
	for item: String in IsleStories.WISHES[isle] + IsleStories.PEOPLE[isle].likes:
		var n := clampi(Save.count(item), 0, 3)
		if n > 0:
			stock[item] = n
	var held := isles.world.me.held_item
	var meal := held if Cookbook.serving(held) and Save.count(held) > 0 else Cookbook.gift_in(Save.pack)
	if not meal.is_empty():
		stock[meal] = 1
	var fish := ""
	for found: Dictionary in Save.bag:
		fish = FishDB.get_species(int(found.species)).id
	stock.merge(IsleWishes.stock(isle))
	_request_talk.rpc_id(1, isle, stock, fish)


@rpc("any_peer", "reliable", "call_local")
func _request_talk(isle: int, stock: Dictionary, fish: String) -> void:
	if not multiplayer.is_server() or not Net.active or isle < 0 or isle >= IsleStories.PEOPLE.size() or stock.size() > IsleWishes.MAX_STOCK:
		return
	var peer := Net.sender()
	if limited(peer, "talk", 360) or not _books.has(peer) or not _at_resident(peer, isle, true):
		return
	var book: Dictionary = _books[peer]
	var person: Dictionary = IsleStories.PEOPLE[isle]
	var at: IsleResident = isles.sites[isle].actor
	var visit := at.visit_peer == peer
	if visit and not book.visits.has(person.id):
		book.visits[person.id] = true
	if not day_seen(book, "talked", person.id):
		_mark_day(book, "talked", person.id)
		IsleBook.add_hearts(book, person.id, 1)
	var have := {}
	for item: String in IsleStories.WISHES[isle] + person.likes:
		if stock.has(item):
			var n := IsleBook.number(stock[item], 0, 3)
			if n > 0 and Items.LIST.has(item):
				have[item] = n
	var meal := Cookbook.gift_in(stock)
	if not meal.is_empty() and stock[meal] is int and stock[meal] == 1:
		have[meal] = 1
	IsleWishes.keep_stock(isle, stock, have)
	_sync(peer)
	var line: String = isles.what_they_saw(isle, at.visiting) if visit else _line(peer, isle, fish if FishDB.ids().has(fish) else "")
	_page(peer, isle, "main", line, have)


func _line(peer: int, isle: int, caught: String) -> String:
	var seen: Dictionary = _banter.get_or_add(peer, {})
	var festive := SeasonWords.islander(isle, seen.get_or_add("seasons_%d" % isle, {}))
	if festive:
		return festive
	var topic := "contest_%d" % isle
	var today := FishingContest.day_at()
	if seen.get(topic, 0) != today:
		seen[topic] = today
		return IsleBanter.contest_line(isle, isles.world.contest.card)
	var old := isles.world.shoal.legends.rumour(peer, isle, seen)
	if old:
		return old
	var grown := isles.world.base.own_plants.abroad.line(isle, seen)      # a plant of yours, in their bed
	if grown:
		return grown
	var lamps := isles.world.island_cable.line(isle, seen)      # what they make of the sparks you send
	if lamps:
		return lamps
	var count: int = seen.get(isle, int(Clock.day() + isle * 7) % 34)
	seen[isle] = count + 1
	var lines: Array = IsleBanter.LINES[isle]
	var p: Player = isles.world.players[peer]
	var outfit: Dictionary = Save.look_of_me if p.local else Net.roster.get(peer, {}).get("look", {}).get("character", {})
	if count % 4 == 0:
		if isles.raining():
			return lines[3]
		if outfit.get("wear", {}).has("hat") and count % 8 == 0:
			return lines[5]
		if caught:
			var fish := FishDB.get_species(FishDB.ids().find(caught))
			return "A %s, by the look of it. %s" % [fish.name, lines[4]]
		return lines[2 if Clock.is_night() else (0 if Clock.part() < 0.27 else 1)]
	if count % 7 == 0 and Wind.weather(Clock.now, Clock.DAY).z > 0.64:
		return lines[6]
	if p.depth > 0.0 and count % 6 == 0:
		return lines[7]
	return lines[8 + posmod(count, lines.size() - 8)]


func _story(book: Dictionary, who: String) -> Dictionary:
	for story: Dictionary in catalog:
		if story.who == who and not IsleBook.step(book, story).is_empty():
			return story
	return {}


func _wish(book: Dictionary, isle: int, stock: Dictionary) -> Dictionary:
	var person: Dictionary = IsleStories.PEOPLE[isle]
	if book.wishes.has(person.id):
		return book.wishes[person.id]
	if day_seen(book, "wish_day", person.id):
		return {}
	var season := ((Clock.day() - 1) / 7) % 4
	# Every other day a fish, so fishing feeds the islands too.
	if IsleWishes.fish_day(isle, Clock.day()):
		var fish := IsleWishes.pick(book, isle, stock, Clock.day(), season)
		if not fish.is_empty():
			return fish
	var items: Array = IsleStories.WISHES[isle]
	var at := posmod(Clock.day() * 3 + isle + season, items.size())
	for i in items.size():
		var item: String = items[(at + i) % items.size()]
		if stock.has(item):
			return {"item": item, "count": mini(stock[item], 1 + (Clock.day() + season + i) % 3)}
	return {"item": person.crop, "count": 2}


func _option(text: String, action: String, cost := {}) -> Dictionary:
	return {"text": text, "action": action, "cost": cost}


func _page(peer: int, isle: int, page: String, line: String, stock: Dictionary) -> void:
	var book: Dictionary = _books[peer]
	var who: String = IsleStories.PEOPLE[isle].id
	var picks: Array = []
	var story := _story(book, who)
	var step := IsleBook.step(book, story) if not story.is_empty() else {}
	match page:
		"main":
			if not story.is_empty():
				picks.append(_option(story.name, "story"))
			else:
				picks.append(_option("A little chat", "chat"))
			picks.append(_option("A small wish", "wish"))
			picks.append(_option("Give a present", "gift"))
			if isles.walks.walking_with(isle) == peer:
				picks.append(_option("That's all, thanks", "part"))
			elif isles.walks.walking_with(isle) == 0 and not isles.sites[isle].actor.visiting.is_finite():
				picks.append(_option("Walk with me", "walk"))
		"story":
			if story.is_empty():
				_page(peer, isle, "main", line, stock)
				return
			line = str(step.line)
			var kind: String = step.kind
			if kind == "bring" and Items.LIST.has(step.item):
				picks.append(_option(step.get("answer", "Here you are"), "step", {step.item: step.count}))
			elif kind == "talk" or (kind == "build" and isles.built(isle, step.piece)):
				picks.append(_option(step.get("answer", "Let's talk"), "step"))
			elif kind == "find" or kind == "photo" or kind == "build":
				picks.append(_option("I'll have a look", "track"))
			picks.append(_option("Back", "back"))
		"wish":
			var wish := _wish(book, isle, stock)
			if wish.is_empty():
				line = "That's all I needed today. Do you want to sit down?"
			elif IsleWishes.is_fish(wish):
				var open: bool = book.wishes.has(who)
				line = "%s\n%s" % [IsleWishes.line(isle, wish), IsleWishes.reward_text(isle, wish)]
				picks.append(_option("Here it is" if open else "I'll catch it", "wish_done" if open else "wish_take", IsleWishes.cost(wish) if open else {}))
				if open:
					picks.append(_option("Another time", "wish_drop"))
			else:
				line = IsleStories.WISH_LINES[isle] % ("%d %s" % [wish.count, Items.name_of(wish.item).to_lower()])
				picks.append(_option("Here you are" if book.wishes.has(who) else "I'll bring it", "wish_done" if book.wishes.has(who) else "wish_take",
					{wish.item: wish.count} if book.wishes.has(who) else {}))
			picks.append(_option("Back", "back"))
		"gift", "gift_more":
			if day_seen(book, "given", who):
				line = "You've brought me something today already. Come and see me tomorrow."
			else:
				var likes: Array = IsleStories.PEOPLE[isle].likes
				line = "I like %s and %s." % [Items.name_of(likes[0]).to_lower(), Items.name_of(likes[1]).to_lower()]
				var gifts := likes.filter(func(item: String) -> bool: return stock.has(item))
				var meal := Cookbook.gift_in(stock)
				if not meal.is_empty():
					gifts.push_front(meal)
				var first := 2 if page == "gift_more" else 0
				for item: String in gifts.slice(first, first + 2):
					picks.append(_option(Items.name_of(item), "present", {item: 1}))
				if gifts.size() > 2 and first == 0:
					picks.append(_option("Other gifts", "gift_more"))
			if picks.size() < 3:
				picks.append(_option("Back", "back"))
	_stamp += 1
	isles.walks.hold(isle, isles.world.players.get(peer))
	_talking[peer] = {"isle": isle, "stamp": _stamp, "picks": picks, "stock": stock,
		"story": story.get("id", ""), "step": step.get("id", "")}
	_card.rpc_id(peer, isle, _stamp, line, picks)


@rpc("authority", "reliable", "call_local")
func _card(isle: int, stamp: int, line: String, picks: Array) -> void:
	if isle < 0 or not isles.sites.has(isle):
		close()
		return
	else:
		panel = {"isle": isle, "stamp": stamp, "line": line, "picks": picks}
		isles.sites[isle].actor.say(line.get_slice("\nIn return: ", 0), true)
	_pending = false
	dialog.emit(panel)


func close() -> void:
	if panel.is_empty():
		return
	var site: IsleSite = isles.sites.get(panel.isle)
	if site != null and is_instance_valid(site.actor.speech) and site.actor.speech.wordless:
		site.actor.speech.stop()            # but not what they say out loud as they set off with you
	panel = {}
	_pending = false
	dialog.emit(panel)


func answer(index: int) -> void:
	if _pending or panel.is_empty() or index < 0 or index >= panel.picks.size():
		return
	var choice: Dictionary = panel.picks[index]
	var cost: Dictionary = choice.cost
	var receipt := ""
	var pay := {"cost": cost}
	if not cost.is_empty():
		if Save.islander_payment.has(isles.world_id):
			isles.notice.emit("Wait a moment for the host")
			return
		# A fish wish pays with fish big enough, and the island's crop needs room.
		var wish: Variant = local_book().wishes.get(IsleStories.PEOPLE[panel.isle].id)
		if IsleWishes.is_fish(wish) and cost == IsleWishes.cost(wish):
			var gift: Dictionary = IsleWishes.reward(panel.isle, wish).gift
			if not Save.room_for(gift):
				isles.notice.emit("Make a little room in your pack first")
				return
			var paid := IsleWishes.take(wish)
			if paid.is_empty():
				isles.notice.emit("You need %s" % IsleWishes.fish_text(wish))
				return
			pay.merge({"fish": paid, "gift": gift})
		elif not Save.take(cost):
			isles.notice.emit("You need %s" % Items.list_text(cost))
			return
		receipt = Crypto.new().generate_random_bytes(12).hex_encode()
		pay.id = receipt
		Save.islander_payment[isles.world_id] = pay
		Save.store(false)
	_pending = true
	if rpc_id(1, &"_choose", panel.stamp, index, cost, receipt) != OK:
		_pending = false
		if not receipt.is_empty():
			if pay.has("fish"):
				IsleWishes.give_back(pay.fish)
			else:
				Save.give(cost)
			Save.islander_payment.erase(isles.world_id)
			Save.store()
		isles.notice.emit("Could not reach the host")


@rpc("any_peer", "reliable", "call_local")
func _choose(stamp: int, pick: int, paid: Dictionary, receipt: String) -> void:
	if not multiplayer.is_server() or not Net.active or paid.size() > 1 or receipt.length() > 24:
		return
	var peer := Net.sender()
	if not _books.has(peer):
		return
	var last: Dictionary = isles.journal.get(_token(peer), {}).get("receipt", {})
	if not receipt.is_empty() and last.get("id") == receipt:
		_sync(peer)
		return
	var session: Dictionary = _talking.get(peer, {})
	var ok: bool = not limited(peer, "answer", 110) and session.get("stamp", -1) == stamp and pick >= 0 and pick < session.get("picks", []).size()
	if not ok or not _at_resident(peer, int(session.get("isle", -1)), false):
		_sync(peer, "Go back to finish talking", receipt)
		_card.rpc_id(peer, -1, 0, "", [])
		return
	var isle: int = session.isle
	var who: String = IsleStories.PEOPLE[isle].id
	var choice: Dictionary = session.picks[pick]
	var stock: Dictionary = session.stock
	var book: Dictionary = _books[peer]
	var story := _story(book, who)
	var step := IsleBook.step(book, story) if not story.is_empty() else {}
	var expected: Dictionary = choice.cost
	var same_step: bool = session.story == story.get("id", "") and session.step == step.get("id", "")
	var right_types := paid.keys().all(func(id: Variant) -> bool: return id is String and paid[id] is int)
	if (choice.action in ["step", "track"] and not same_step) or not right_types or paid != expected or (not expected.is_empty() and (receipt.length() != 24 or not receipt.is_valid_hex_number())):
		_sync(peer, "The pack has changed", receipt)
		_card.rpc_id(peer, -1, 0, "", [])
		return
	# A single answer can consume this card, even if a guest sends it twice.
	_talking.erase(peer)
	isles.walks.hold(isle, null, 0.0)
	match str(choice.action):
		"back", "chat":
			_page(peer, isle, "main", _line(peer, isle, ""), stock)
		"walk":
			if not isles.walks.start(isle, isles.world.players.get(peer)):
				var other := isles.walks.walking_with(isle)
				var name_: String = IsleStories.PEOPLE[isle].name
				_sync(peer, "%s is already walking with %s" % [name_, Net.name_of(other)] if other not in [0, peer] else "%s can't come right now" % name_)
			_card.rpc_id(peer, -1, 0, "", [])
		"part":
			isles.walks.stop(isle, IsleWalks.PART[posmod(Clock.day() + isle, IsleWalks.PART.size())])
			_card.rpc_id(peer, -1, 0, "", [])
		"story", "wish", "gift", "gift_more":
			_page(peer, isle, choice.action, "", stock)
		"track":
			if not step.is_empty():
				book.progress[story.id] = step.id
				_focus.rpc_id(peer, story.id)
			_sync(peer)
			_card.rpc_id(peer, -1, 0, "", [])
		"step":
			if step.is_empty() or (step.kind == "build" and not isles.built(isle, step.piece)):
				_sync(peer, "Something has changed at the marked patch", receipt)
				_page(peer, isle, "story", "", stock)
				return
			var done := IsleBook.advance(book, story, step)
			_focus.rpc_id(peer, story.id)
			_sync(peer, "%s finished" % story.name if done else "", receipt, true)
			_page(peer, isle, "main", "Thanks. Mind the step on your way out." if done else "That's one thing settled.", stock)
		"wish_take":
			var wish := _wish(book, isle, stock)
			if not wish.is_empty():
				book.wishes[who] = wish
				_focus.rpc_id(peer, "wish_" + who)
			_sync(peer)
			_card.rpc_id(peer, -1, 0, "", [])
		"wish_done":
			var fish := false
			if book.wishes.has(who):
				var wish: Dictionary = book.wishes[who]
				var thanks := IsleWishes.reward(isle, wish) if IsleWishes.is_fish(wish) else {"hearts": 1, "money": 8}
				fish = IsleWishes.is_fish(wish)
				book.wishes.erase(who)
				_mark_day(book, "wish_day", who)
				IsleBook.add_hearts(book, who, thanks.hearts)
				book.earned += int(thanks.money)
			_sync(peer, "Wish finished", receipt, true)
			_page(peer, isle, "main", "What a fine catch. Thank you." if fish else "That's just what I needed. Thank you.", stock)
		"wish_drop":
			if IsleWishes.is_fish(book.wishes.get(who)):
				book.wishes.erase(who)
				_mark_day(book, "wish_day", who)
			_sync(peer)
			_page(peer, isle, "main", "Another day, then.", stock)
		"present":
			if not day_seen(book, "given", who):
				_mark_day(book, "given", who)
				var item: String = paid.keys()[0]
				IsleBook.add_hearts(book, who, 2 if Items.LIST.get(item, {}).get("stars", 0) == 3 else 1)
			_sync(peer, "", receipt, true)
			var present: String = paid.keys()[0]
			var thanks := "Thank you. I know where that goes."
			if Cookbook.serving(present):
				thanks = "Three stars. Is there any more of it?" if Items.LIST[present].stars == 3 else "Something you cooked. Thank you."
			elif present in IsleStories.PEOPLE[isle].likes:
				# They like it better still with a bow on, and that's how you hear of gift boxes.
				thanks = "I like these. Can you get them in a box with a bow?"
			_page(peer, isle, "main", thanks, stock)


## A wrapped present, for Gifts: [why not, what they say when it's open]. Once a day, like a bare one.
func unwrap(peer: int, isle: int, item: String) -> Array:
	var person: Dictionary = IsleStories.PEOPLE[isle]
	var book: Dictionary = _books[peer]
	if day_seen(book, "given", person.id):
		return ["%s had a present from you today. Tomorrow is another day" % person.name, ""]
	_mark_day(book, "given", person.id)
	var liked: bool = item in person.likes
	IsleBook.add_hearts(book, person.id, 3 if Items.LIST.get(item, {}).get("stars", 0) == 3 else (2 if liked or Cookbook.serving(item) else 1))
	_sync(peer)
	if liked:
		return ["", "You wrapped it, too. And I like these. Thank you."]
	return ["", "Something you cooked, in paper with a bow. Thank you." if Cookbook.serving(item) else "There's a bow on it. I'm keeping the bow. Thank you for the other thing, too."]


## A cone or a glass of juice, just like that: a heart, once a day with everything else they're given.
func treated(peer: int, isle: int) -> void:
	if not _books.has(peer) or day_seen(_books[peer], "given", IsleStories.PEOPLE[isle].id):
		return
	_mark_day(_books[peer], "given", IsleStories.PEOPLE[isle].id)
	IsleBook.add_hearts(_books[peer], IsleStories.PEOPLE[isle].id, 1)
	_sync(peer)


func advance(peer: int, book: Dictionary, story: Dictionary, message: String) -> void:
	var step := IsleBook.step(book, story)
	if step.is_empty():
		return
	var done := IsleBook.advance(book, story, step)
	_focus.rpc_id(peer, story.id)
	_sync(peer, message + ("  %s finished" % story.name if done else ""))


@rpc("authority", "reliable", "call_local")
func _focus(id: String) -> void:
	track(id)


func track(id: String) -> void:
	focus = id
	refresh()


func refresh() -> void:
	if not panel.is_empty() and not _at_resident(Net.my_id(), panel.isle, false):
		close()
	var book := local_book()
	var available := objectives(book)
	var row: Dictionary = {}
	for entry: Dictionary in available:
		if entry.id == focus:
			row = entry
			break
	if row.is_empty() and not available.is_empty():
		row = available[0]
	tracked_line = row.get("label", "")
	tracked_at = row.get("at", Vector3.INF)
	for site: IsleSite in isles.sites.values():
		site.plot_mark.visible = not Controls.clean and available.any(func(ob: Dictionary) -> bool:
			return ob.isle == site.index and ob.get("kind") == "build")


func objectives(book: Dictionary) -> Array:
	var list: Array = []
	for story: Dictionary in catalog:
		if not book.progress.has(story.id):
			continue
		var s := IsleBook.step(book, story)
		var i := IsleBook.person(story.who)
		if s.is_empty():
			continue
		var site: IsleSite = isles.sites.get(i)
		var at := Vector3.INF
		var stands: bool = s.kind == "build" and isles.built(i, s.piece)          # done, only they don't know yet
		if site != null:
			at = site.home if site.actor.dining else site.actor.schedule(Clock.now).at
			match str(s.kind):
				"find": at = site.marks.get(s.mark, at)
				"photo": at = site.ground(Vector2(-2, -4)) if s.fish == "wickflash" and i == 2 else site.secret
				"build": at = at if stands else site.plot
		list.append({"id": story.id, "name": story.name, "label": "It's there. Tell %s" % IsleStories.PEOPLE[i].name if stands else s.get("label", "Talk to %s" % IsleStories.PEOPLE[i].name),
			"isle": i, "at": at, "kind": s.kind})
	for who: String in book.wishes:
		var i := IsleBook.person(who)
		var wish: Dictionary = book.wishes[who]
		var site: IsleSite = isles.sites.get(i)
		var label := IsleWishes.label(i, wish) if IsleWishes.is_fish(wish) else "Bring %d %s to %s" % [
			wish.count, Items.name_of(wish.item).to_lower(), IsleStories.PEOPLE[i].name]
		list.append({"id": "wish_" + who, "name": "A small wish", "label": label, "isle": i,
			"at": (site.home if site.actor.dining else site.actor.schedule(Clock.now).at) if site != null else Vector3.INF})
	return list


## Something to tell you that you haven't heard: not what you're out fetching for them already.
func has_news(isle: int) -> bool:
	var book := local_book()
	var id: String = IsleStories.PEOPLE[isle].id
	var story := _story(book, id)
	if not story.is_empty() and (not book.progress.has(story.id) or IsleBook.step(book, story).get("kind") == "talk"):
		return true
	return not book.wishes.has(id) and not day_seen(book, "wish_day", id)


func photo() -> void:
	var p := isles.world.me
	if p == null or Controls.menu_open or not Net.active or Time.get_ticks_msec() < _last_photo:
		return
	_last_photo = Time.get_ticks_msec() + 350
	var wanted := {}
	var book := local_book()
	for story: Dictionary in catalog:
		var s := IsleBook.step(book, story)
		if book.progress.has(story.id) and s.get("kind") == "photo":
			wanted[s.fish] = true
	if wanted.is_empty():
		return
	var best := 0
	var distance := INF
	for id: int in isles.world.shoal.views:
		var fish: FishView = isles.world.shoal.views[id]
		var at := fish.global_position
		if wanted.has(FishDB.get_species(fish.species).id) and isles.aimed(p, at, PHOTO_REACH, PHOTO_DOT):
			var d := p.eye().distance_squared_to(at)
			if d < distance:
				distance = d
				best = id
	if best == 0:
		isles.notice.emit("Get closer and put the fish in the middle of the picture")
	else:
		_photo.rpc_id(1, best)


@rpc("any_peer", "reliable", "call_local")
func _photo(id: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = isles.world.players.get(peer)
	var f: Shoal.Fish = isles.world.shoal.fish.get(id)
	var reach := PHOTO_REACH if peer == 1 else PHOTO_REACH + 2.3
	if limited(peer, "photo", 500) or not _books.has(peer) or f == null or not isles.aimed(p, f.pos, reach, PHOTO_DOT if peer == 1 else PHOTO_HOST_DOT):
		return
	var book: Dictionary = _books[peer]
	for story: Dictionary in catalog:
		var s := IsleBook.step(book, story)
		if book.progress.has(story.id) and s.get("kind") == "photo" and s.fish == FishDB.get_species(f.species).id:
			advance(peer, book, story, "That is the fish")
			return


func allows_hook(peer: int, isle: int) -> bool:
	return isle < 0 or IsleBook.has_letter(book_for(peer), isle, 3)


func claim(isle: int, level: int, mailbox := 0) -> void:
	if isle < 0 or isle >= IsleStories.PEOPLE.size() or level < 0 or level > 4:
		return
	if level == 0 and not Save.room_for(IsleStories.PEOPLE[isle].mail):
		isles.notice.emit("Make a little room in your pack first")
		return
	if level == 0 and IsleBook.has_letter(local_book(), isle, level):
		_book(local_book(), "Parcel collected", {}, mailbox == 0)
		return
	_claim.rpc_id(1, isle, level, mailbox)


@rpc("any_peer", "reliable", "call_local")
func _claim(isle: int, level: int, mailbox: int) -> void:
	if not multiplayer.is_server() or not Net.active or isle < 0 or isle >= IsleStories.PEOPLE.size() or level < 0 or level > 4:
		return
	var peer := Net.sender()
	var player: Player = isles.world.players.get(peer)
	if player == null or not _books.has(peer) or limited(peer, "mail", 240):
		return
	var at := isles.player_pos(player)
	var piece: Base.Piece = isles.world.base.pieces.get(mailbox)
	if mailbox != 0 and (piece == null or piece.kind != "isle_mailbox" or piece.pos.distance_to(at) > NEAR):
		return
	if mailbox == 0 and (isles.world.base.is_wet(at + Vector3.UP) or isles.world.cover_at(at + Vector3.UP) > 0.25):
		_sync(peer, "The post gull needs open air")
		return
	var book: Dictionary = _books[peer]
	if not IsleBook.has_hearts(book, isle, 2 + level * 2) or IsleBook.has_letter(book, isle, level):
		return
	var who: String = IsleStories.PEOPLE[isle].id
	book.letters[who] = int(book.letters.get(who, 0)) | (1 << level)
	if level == 1:
		isles.learn(IsleStories.PEOPLE[isle].piece)
	_sync(peer, "Letter from %s" % IsleStories.PEOPLE[isle].name, "", true, mailbox == 0)
