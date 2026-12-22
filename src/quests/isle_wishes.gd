class_name IsleWishes
## Fish the islanders wish for, so fishing feeds the islands. Every other day an islander's
## small wish is a fish instead of a thing: common ones at first, deeper ones as you get
## closer, and their island's own fish once their fourth letter has told you where it bites.
## They pay better than the shop, add a heart or two, and send some of their island's crop.
##
## A wish is stored as {"fish", "count", "kg"} and must match a row below, so a saved wish
## survives reordering. The pack owner pays from their own bag, picking fish that are big
## enough; the payment keeps the fish records so a refused answer gives back the same fish.

## kg: the least a fish may weigh. hearts: hearts needed first. letter: the islander's letter
## that opens the hook for their island fish.
const FISH := [
	[
		{"fish": "sprat", "count": 3, "line": "The gulls on my mill have gone quiet. Could you catch %s for them? They sing for their supper."},
		{"fish": "twain", "line": "I'd like %s. It comes apart at the seam, and I want to see how it's stitched."},
		{"fish": "noodle_eel", "kg": 6.0, "hearts": 3, "line": "Bring me %s. I want to know if it's longer than my longest scarf."},
		{"fish": "seam_fin", "letter": 3, "line": "Now you know where they turn up. Could you catch me %s from the far bank?"},
		{"fish": "seam_fin", "kg": 1.4, "letter": 3, "line": "The big ones keep the neatest hem. Could you bring me %s?"},
	],
	[
		{"fish": "sprat", "count": 2, "line": "Could you catch %s for the pan? They're best the same day."},
		{"fish": "butterbelly", "kg": 1.5, "line": "I have a pan that misses being useful. Could you catch me %s?"},
		{"fish": "grumpfish", "kg": 4.0, "hearts": 3, "line": "I'm making chili. Bring me %s, the grumpier the better."},
		{"fish": "brickback", "letter": 3, "line": "Bring me %s from the warm side of the bank. It keeps its shape in a stew."},
		{"fish": "brickback", "kg": 1.4, "letter": 3, "line": "Visitors are coming and they eat like sailors. I need %s."},
	],
	[
		{"fish": "lampion", "count": 2, "line": "Could you catch %s? I want to see if they glow brighter next to my lamps."},
		{"fish": "nightbloom", "line": "Bring me %s. It opens like a lamp being lit, and I never tire of that."},
		{"fish": "lantern_gob", "hearts": 5, "line": "Someone told me %s shines brighter than my best wick. Bring one and we'll settle it."},
		{"fish": "wickflash", "letter": 3, "line": "Could you catch me %s off the outer point? I'd like to borrow its colour again."},
		{"fish": "wickflash", "kg": 1.4, "letter": 3, "line": "The big ones burn the longest. Could you bring me %s?"},
	],
	[
		{"fish": "nightbloom", "line": "I'm up anyway. Catch me %s, they only open when it's late."},
		{"fish": "beadle", "line": "Bring me %s. Its spots look like someone put them on by hand."},
		{"fish": "prismit", "hearts": 3, "line": "I'd like %s. I want to see which colour my brim should have been."},
		{"fish": "velvet_dace", "letter": 3, "line": "Drop the hook gently behind the caps and bring me %s."},
		{"fish": "velvet_dace", "kg": 1.4, "letter": 3, "line": "A big one has the softest cape. Could you find me %s?"},
	],
	[
		{"fish": "butterbelly", "line": "I'm sizing a dish. Could you catch me %s? I'll measure twice."},
		{"fish": "grumpfish", "kg": 4.5, "line": "I need a weight for my new shelf. Would you catch %s?"},
		{"fish": "noodle_eel", "hearts": 3, "line": "How long is a Noodle Eel really? Bring me %s. I have a tape."},
		{"fish": "acorn_skate", "letter": 3, "line": "The skates are turning in the sandy dip. Could you bring me %s?"},
		{"fish": "acorn_skate", "kg": 1.4, "letter": 3, "line": "I want to measure a proper big one. Could you catch %s?"},
	],
]
## Words that don't take an s.
const SAME_MANY := ["sailgrass", "kettle_mint"]
const MAX_STOCK := 20


## Every other day the small wish is a fish.
static func fish_day(isle: int, day: int) -> bool:
	return posmod(day + isle, 2) == 1


static func rows(isle: int) -> Array:
	return FISH[isle] if isle >= 0 and isle < FISH.size() else []


## The rows this player can do now: hearts and letters open the harder ones.
static func open_rows(book: Dictionary, isle: int) -> Array:
	var hearts := int(book.get("hearts", {}).get(IsleStories.PEOPLE[isle].id, 0))
	return rows(isle).filter(func(row: Dictionary) -> bool:
		return hearts >= int(row.get("hearts", 0)) and (not row.has("letter") or IsleBook.has_letter(book, isle, row.letter)) \
			and FishDB.ids().has(row.fish))


static func wish_of(row: Dictionary) -> Dictionary:
	return {"fish": row.fish, "count": int(row.get("count", 1)), "kg": float(row.get("kg", 0.0))}


## Today's fish wish, preferring one the player already has in the bag.
static func pick(book: Dictionary, isle: int, stock: Dictionary, day: int, season: int) -> Dictionary:
	var open := open_rows(book, isle)
	if open.is_empty():
		return {}
	var all := rows(isle)
	var at := posmod(day * 3 + isle + season, open.size())
	for i in open.size():
		var row: Dictionary = open[(at + i) % open.size()]
		if int(stock.get(stock_key(all.find(row)), 0)) >= int(row.get("count", 1)):
			return wish_of(row)
	return wish_of(open[at])


## The row a stored wish came from, or {}.
static func row_of(isle: int, wish: Variant) -> Dictionary:
	if wish is not Dictionary or not wish.has("fish"):
		return {}
	var count := IsleBook.number(wish.get("count"), 1, 3)
	var kg := _kg(wish.get("kg"))
	for row: Dictionary in rows(isle):
		if row.fish == wish.get("fish") and int(row.get("count", 1)) == count and absf(float(row.get("kg", 0.0)) - kg) < 0.01:
			return row
	return {}


static func _kg(raw: Variant) -> float:
	return clampf(float(raw), 0.0, 99.0) if (raw is float or raw is int) and is_finite(raw) else 0.0


## A saved wish if it is a real one, cleaned, or {}.
static func clean(isle: int, raw: Variant) -> Dictionary:
	var row := row_of(isle, raw)
	return {} if row.is_empty() else wish_of(row)


static func is_fish(wish: Variant) -> bool:
	return wish is Dictionary and wish.has("fish")


static func species(wish: Dictionary) -> int:
	return FishDB.ids().find(wish.fish)


## "a Seamfin", "3 Puddle Sprats", "a Grumpfish of 4.0 kg or more".
static func fish_text(wish: Dictionary) -> String:
	var n := species(wish)
	var name: String = FishDB.get_species(n).name if n >= 0 else str(wish.fish)
	var count := int(wish.get("count", 1))
	var text := "%d %ss" % [count, name] if count > 1 else ("an " if name.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + name
	if float(wish.get("kg", 0.0)) > 0.0:
		text += " of %.1f kg or more" % float(wish.kg)
	return text


static func line(isle: int, wish: Dictionary) -> String:
	var row := row_of(isle, wish)
	return str(row.get("line", "Could you catch me %s?")) % fish_text(wish)


## Money, hearts and some of the island's own crop. Better than the shop, always.
static func reward(isle: int, wish: Dictionary) -> Dictionary:
	var n := species(wish)
	var count := int(wish.get("count", 1))
	var special := float(wish.get("kg", 0.0)) > 0.0 or row_of(isle, wish).has("letter")
	var money := 15
	if n >= 0:
		var s := FishDB.get_species(n)
		var w := maxf(float(wish.get("kg", 0.0)), lerpf(s.weight.x, s.weight.y, 0.35))
		money = maxi(15, roundi(FishDB.value_of(n, w) * 1.5) * count)
	var crop: String = IsleStories.PEOPLE[isle].crop
	return {"money": money, "hearts": 2 if special else 1, "gift": {crop: 3 if special else 2}}


static func reward_text(isle: int, wish: Dictionary) -> String:
	var r := reward(isle, wish)
	var gift: Dictionary = r.gift
	var crop: String = gift.keys()[0]
	return "In return: $%d, %s and %d %s" % [r.money, _many(crop, gift[crop]), r.hearts, "heart" if r.hearts == 1 else "hearts"]


static func _many(item: String, n: int) -> String:
	var name := Items.name_of(item).to_lower()
	return "%d %s%s" % [n, name, "" if n == 1 or item in SAME_MANY else "s"]


## For the tracked line: "Catch a Seamfin of 1.4 kg or more for Purl".
static func label(isle: int, wish: Dictionary) -> String:
	return "Catch %s for %s" % [fish_text(wish), IsleStories.PEOPLE[isle].name]


# ---------------------------------------------------------------- the bag, on the player's own side

static func fits(record: Dictionary, wish: Dictionary) -> bool:
	return int(record.get("species", -1)) == species(wish) and float(record.get("weight", 0.0)) >= float(wish.get("kg", 0.0)) - 0.001


static func have(wish: Dictionary) -> int:
	return Save.bag.filter(func(f: Dictionary) -> bool: return fits(f, wish)).size()


static func stock_key(i: int) -> String:
	return "fishwish:%d" % i


## What the bag can give each of this islander's wishes, for the host to choose from.
static func stock(isle: int) -> Dictionary:
	var out := {}
	var all := rows(isle)
	for i in all.size():
		var n := mini(have(wish_of(all[i])), 3)
		if n > 0:
			out[stock_key(i)] = n
	return out


## The host keeps only keys it knows, with small whole numbers.
static func keep_stock(isle: int, stock: Dictionary, into: Dictionary) -> void:
	for i in rows(isle).size():
		var key := stock_key(i)
		if stock.has(key):
			var n := IsleBook.number(stock[key], 0, 3)
			if n > 0:
				into[key] = n


## What the host asks for in the answer, so it can compare like any other cost.
static func cost(wish: Dictionary) -> Dictionary:
	return {"fish:%d" % species(wish): int(wish.get("count", 1))}


## Takes the smallest fish that are big enough. All of them, or none.
static func take(wish: Dictionary) -> Array:
	var picked: Array = []
	var rest := Save.bag.duplicate()
	for i in int(wish.get("count", 1)):
		var best := -1
		for j in rest.size():
			if fits(rest[j], wish) and (best < 0 or float(rest[j].weight) < float(rest[best].weight)):
				best = j
		if best < 0:
			return []
		picked.append(rest.pop_at(best))
	Save.bag = rest
	Save.touch()
	return picked.map(func(f: Dictionary) -> Dictionary: return _record(f))


static func _record(f: Dictionary) -> Dictionary:
	return {"fish_id": FishDB.get_species(int(f.species)).id, "weight": float(f.weight), "value": int(f.value)}


## Puts paid fish back in the bag, or aside if a mod that had them is switched off.
static func give_back(records: Array) -> void:
	for r: Variant in records:
		if r is not Dictionary:
			continue
		var n := FishDB.ids().find(r.get("fish_id", ""))
		var fish := {"species": n if n >= 0 else str(r.get("fish_id", "")), "weight": float(r.get("weight", 0.0)), "value": int(r.get("value", 0))}
		if n >= 0:
			Save.bag.append(fish)
		else:
			Save.missing_fish.append(fish)
	Save.touch()


## A paid wish the host answered: fish back if refused, the island's crop if thanked.
static func settle(pay: Dictionary, ok: bool) -> String:
	if not ok:
		give_back(pay.get("fish", []))
		return ""
	var gift: Dictionary = pay.get("gift", {})
	if gift.is_empty():
		return ""
	Save.give(gift)
	var item: String = gift.keys()[0]
	return _many(item, int(gift[item]))


## Keeps a saved fish payment whole, or drops it if it isn't one.
static func tidy_payment(pay: Dictionary) -> Dictionary:
	var fish: Variant = pay.get("fish")
	var cost: Variant = pay.get("cost")
	if fish is not Array or fish.is_empty() or fish.size() > 3 or cost is not Dictionary or cost.size() != 1:
		return {}
	var records: Array = []
	for r: Variant in fish:
		if r is not Dictionary or not IsleBook.valid_id(r.get("fish_id")):
			return {}
		var w: Variant = r.get("weight")
		var v: Variant = r.get("value")
		if not (w is float or w is int) or not is_finite(w) or not (v is float or v is int) or not is_finite(v):
			return {}
		records.append({"fish_id": r.fish_id, "weight": clampf(w, 0.0, 5000.0), "value": clampi(int(v), 0, 100000)})
	var gift := {}
	var raw: Variant = pay.get("gift")
	if raw is Dictionary and raw.size() == 1 and IsleBook.valid_id(raw.keys()[0]):
		gift[raw.keys()[0]] = IsleBook.number(raw.values()[0], 1, 5)
	var key: String = str(cost.keys()[0])
	return {"id": pay.id, "cost": {key: records.size()}, "fish": records, "gift": gift}


## For the fish log: "Purl would like one of 1.4 kg or more", "Marm would like 2".
static func log_line(book: Dictionary, n: int) -> String:
	var lines := PackedStringArray()
	for who: String in book.get("wishes", {}):
		var wish: Variant = book.wishes[who]
		var i := IsleBook.person(who)
		if i < 0 or not is_fish(wish) or species(wish) != n:
			continue
		var count := int(wish.get("count", 1))
		var line := "%s would like %s" % [IsleStories.PEOPLE[i].name, "one" if count == 1 else str(count)]
		if float(wish.get("kg", 0.0)) > 0.0:
			line += " of %.1f kg or more" % float(wish.kg)
		lines.append(line)
	return ", ".join(lines)


## Islanders with an open wish this catch would answer: "Purl" or "Purl and Tuck".
static func asked_by(book: Dictionary, n: int, weight: float) -> String:
	var names := PackedStringArray()
	for who: String in book.get("wishes", {}):
		var wish: Variant = book.wishes[who]
		if is_fish(wish) and species(wish) == n and weight >= float(wish.get("kg", 0.0)) - 0.001:
			var i := IsleBook.person(who)
			if i >= 0:
				names.append(IsleStories.PEOPLE[i].name)
	if names.size() > 1:
		return "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]]
	return names[0] if not names.is_empty() else ""
