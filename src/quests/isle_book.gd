class_name IsleBook
## The player book uses names that survive added quests, reordered mods and old saves.

const MAX_STORIES := 128
const PARTS := ["progress", "hearts", "talked", "given", "wishes", "wish_day", "letters", "seen", "visits"]
const DAYS := ["talked", "given", "wish_day"]
const WORLDS := 24


static func person(id: String) -> int:
	for i in IsleStories.PEOPLE.size():
		if IsleStories.PEOPLE[i].id == id:
			return i
	return -1


static func empty() -> Dictionary:
	return {"progress": {}, "hearts": {}, "talked": {}, "given": {}, "wishes": {}, "wish_day": {},
		"letters": {}, "seen": {}, "visits": {}, "earned": 0}


static func tidy(raw: Variant) -> Dictionary:
	var out := empty()
	if raw is not Dictionary:
		return out
	for part in PARTS:
		var values: Variant = raw.get(part)
		if values is not Dictionary:
			continue
		var count := 0
		for id: Variant in values:
			count += 1
			if count > MAX_STORIES:
				break
			if not valid_id(id) or (part != "progress" and person(id) < 0):
				continue
			var value: Variant = values[id]
			match part:
				"progress":
					if valid_id(value):
						out[part][id] = value
				"hearts":
					out[part][id] = number(value, 0, 10)
				"letters":
					out[part][id] = number(value, 0, 31)
				"seen", "visits":
					if value == true:
						out[part][id] = true
				"talked", "given", "wish_day":
					out[part][id] = _dates(value)
				"wishes":
					if value is Dictionary and value.get("item") in IsleStories.WISHES[person(id)]:
						out[part][id] = {"item": value.item, "count": number(value.get("count"), 1, 3)}
					elif IsleWishes.is_fish(value) and not IsleWishes.clean(person(id), value).is_empty():
						out[part][id] = IsleWishes.clean(person(id), value)
	out.earned = number(raw.get("earned"), 0, 1_000_000_000)
	return out


static func tidy_payments(raw: Variant) -> Dictionary:
	var out := {}
	if raw is not Dictionary:
		return out
	for key: Variant in raw.keys().slice(-WORLDS):
		var pay: Variant = raw[key]
		if key is not String or key.length() != 24 or not key.is_valid_hex_number() or pay is not Dictionary:
			continue
		var ticket: Variant = pay.get("id")
		var cost: Variant = pay.get("cost")
		if ticket is not String or ticket.length() != 24 or not ticket.is_valid_hex_number() or cost is not Dictionary or cost.size() != 1:
			continue
		if pay.has("fish"):
			var kept := IsleWishes.tidy_payment(pay)
			if not kept.is_empty():
				out[key] = kept
			continue
		var item: Variant = cost.keys()[0]
		if valid_id(item) and number(cost[item], 0, 12) > 0:
			out[key] = {"id": ticket, "cost": {item: number(cost[item], 1, 12)}}
	return out


static func _dates(raw: Variant) -> Dictionary:
	if raw is String:
		raw = {raw.get_slice(":", 0): raw.get_slice(":", 1).to_int()}
	var dates := {}
	if raw is Dictionary:
		for key: Variant in raw.keys().slice(-WORLDS):
			if key is String and key.length() == 24 and key.is_valid_hex_number():
				dates[key] = number(raw[key], 0, 1_000_000_000)
	return dates


static func day_seen(book: Dictionary, part: String, who: String, world: String) -> bool:
	return int(book[part].get(who, {}).get(world, 0)) >= Clock.day()


static func mark_day(book: Dictionary, part: String, who: String, world: String) -> void:
	var known: Dictionary = book[part].get_or_add(who, {})
	known.erase(world)
	known[world] = Clock.day()
	if known.size() > WORLDS:
		known.erase(known.keys()[0])


static func merge_days(book: Dictionary, old: Dictionary) -> void:
	for part in DAYS:
		for who: String in old[part]:
			var dates: Dictionary = book[part].get_or_add(who, {})
			for key: String in old[part][who]:
				dates[key] = maxi(dates.get(key, 0), old[part][who][key])
			book[part][who] = _dates(dates)


static func number(raw: Variant, lo: int, hi: int) -> int:
	return int(clampf(raw, lo, hi)) if (raw is float or raw is int) and is_finite(raw) else lo


static func valid_id(raw: Variant) -> bool:
	return raw is String and raw.length() <= 48 and Mods.good_id(raw)


static func clean_mod(raw: Variant, prefix: String) -> Array:
	var result: Array = []
	if raw is not Array:
		return result
	for data: Variant in raw.slice(0, 16):
		if data is not Dictionary or not valid_id(data.get("id")) or not valid_id(data.get("who")):
			continue
		var who := person(data.who)
		var steps: Variant = data.get("steps")
		var id: String = data.id if data.id.begins_with(prefix + "_") else "%s_%s" % [prefix, data.id]
		if who < 0 or not valid_id(id) or steps is not Array or steps.size() < 1 or steps.size() > 12:
			continue
		var out := {"id": id, "who": data.who, "name": Mods.text(data.get("name"), "A little story", 43),
			"steps": [], "rewards": {"hearts": 1, "money": 10}}
		var used := {}
		for step: Variant in steps:
			var cleaned := _clean_step(step, who)
			if cleaned.is_empty() or used.has(cleaned.id):
				break
			out.steps.append(cleaned)
			used[cleaned.id] = true
		if out.steps.size() != steps.size():
			continue
		var gift: Variant = data.get("rewards")
		if gift is Dictionary:
			out.rewards = {"hearts": number(gift.get("hearts"), 0, 3), "money": number(gift.get("money"), 0, 100)}
		result.append(out)
	return result


static func _clean_step(raw: Variant, who: int) -> Dictionary:
	if raw is not Dictionary or not valid_id(raw.get("id")) or raw.id == "done":
		return {}
	var kind: Variant = raw.get("kind")
	if kind not in ["talk", "bring", "find", "build", "photo"]:
		return {}
	var out := {"id": raw.id, "kind": kind, "line": Mods.text(raw.get("line"), "Have a look around.", 175),
		"answer": Mods.text(raw.get("answer"), "All right", 30), "label": Mods.text(raw.get("label"), "Talk to %s" % IsleStories.PEOPLE[who].name, 83)}
	match kind:
		"bring":
			if not valid_id(raw.get("item")):
				return {}
			out.item = raw.item
			out.count = number(raw.get("count"), 1, 12)
		"build":
			if not valid_id(raw.get("piece")):
				return {}
			out.piece = raw.piece
		"find":
			if not IsleSite.CLUES[who].has(raw.get("mark", "")):
				return {}
			out.mark = raw.mark
		"photo":
			if not valid_id(raw.get("fish")):
				return {}
			out.fish = raw.fish
	return out


static func stories() -> Array:
	var out := IsleStories.STORIES.duplicate()
	var used := {}
	for mod: Dictionary in Mods.active:
		for entry: Dictionary in mod.get("quests", []):
			if out.size() >= MAX_STORIES:
				return out
			if used.has(entry.id):
				continue
			used[entry.id] = true
			out.append(entry)
	return out


static func step(book: Dictionary, story: Dictionary) -> Dictionary:
	var at: String = book.progress.get(story.id, story.steps[0].id)
	if at == "done":
		return {}
	for s: Dictionary in story.steps:
		if s.id == at:
			return s
	return story.steps[0]


static func advance(book: Dictionary, story: Dictionary, now: Dictionary) -> bool:
	var i: int = story.steps.find(now)
	if i < 0:
		return false
	if i + 1 == story.steps.size():
		book.progress[story.id] = "done"
		add_hearts(book, story.who, story.rewards.hearts)
		book.earned += int(story.rewards.money)
		return true
	book.progress[story.id] = story.steps[i + 1].id
	return false


static func add_hearts(book: Dictionary, who: String, n: int) -> void:
	book.hearts[who] = mini(10, int(book.hearts.get(who, 0)) + n)


static func has_letter(book: Dictionary, isle: int, level: int) -> bool:
	var who: String = IsleStories.PEOPLE[isle].id
	return int(book.letters.get(who, 0)) & (1 << level) != 0


static func has_hearts(book: Dictionary, isle: int, need: int) -> bool:
	return int(book.hearts.get(IsleStories.PEOPLE[isle].id, 0)) >= need
