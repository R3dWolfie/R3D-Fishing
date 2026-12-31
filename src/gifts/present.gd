class_name Present
## A wrapped present is one thing in the pack, and its name in there is what it is: who wrapped
## it, the paper, and what's inside. So it can lie in a chest, go from paw to paw, wait in the
## world or travel to another one, and there's never a second place that has to agree with it.
## Two presents never have the same name, so they never stack.

const FIELDS := ["gift_book"]            # Save: what we let go of until the host has it, and what we've had
const BOX := "gift_box"
const KIND := "present"                  # standing somewhere, as a piece
const START := "wrap_"
const PATTERNS := ["dots", "stripes", "little fish", "stars"]
const PLAIN := 0                         # paper as it comes; 1 and up are Items.FLOWERS
const PAPER := {"fibre": 2}              # what you get back from the paper
const PLAIN_PAPER := Color("e2c392")
const HEAVY := ["stone", "copper_ore", "copper", "scrap", "wood", "plank", "charcoal", "sea_salt", "sand", "gear", "warm_stone", "pumpkin", "coconut", "chopping_board"]
const FRAGILE := ["glass", "vase", "crystal", "circuit", "moon_lamp", "heart_locket", "figurine"]

const ITEMS := {BOX: {"name": "Gift box", "hold": true, "about": "Put something in and give it to somebody. A flower from your pack colours the paper"}}
const RECIPES := [{"at": "hand", "gives": BOX, "cost": {"fibre": 3, "wood": 1}}]
const PIECES := {KIND: {"name": "Present", "slot": "free", "cost": {BOX: 1}, "size": Vector3(0.39, 0.44, 0.39), "small": true, "dry": true}}

static var _read := {}                   # name -> what's in it
static var _names := {}                  # hash -> item
static var _named := 0                   # how many items there were when we looked


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)


static func is_one(item: Variant) -> bool:
	return item is String and item.begins_with(START)


# ------------------------------------------------------------------ the name

static func _short(words: String, n: int) -> PackedByteArray:
	return words.sha1_buffer().slice(0, n)


## Six bytes stand for the thing inside, so names stay short enough for every list in the game.
static func _item_of(code: PackedByteArray) -> String:
	var now := Items.LIST.size() + FishDB.LIST.size() * 1000
	if now != _named:
		_named = now
		_names = {_short("glow_bait", 6): "glow_bait"}
		for item: String in Items.LIST:
			if not is_one(item):
				_names[_short(item, 6)] = item
		for id: String in FishDB.ids():
			_names[_short("catch:" + id, 6)] = "catch:" + id
	return _names.get(code, "")


## `fish` is the record from the tackle box, {} for anything else.
static func pack(item: String, n: int, fish: Dictionary, paper: int, pattern: int, token: String, by: String) -> String:
	var bytes := Crypto.new().generate_random_bytes(5)
	bytes.append(clampi(paper, 0, Items.FLOWERS.size()) * 8 + clampi(pattern, 0, PATTERNS.size() - 1) + (4 if not fish.is_empty() else 0))
	bytes.append(clampi(n, 1, Items.STACK))
	bytes.append_array(_short(item, 6))
	bytes.append_array(_short(token, 4))
	if not fish.is_empty():
		var more := PackedByteArray()
		more.resize(8)
		more.encode_float(0, float(fish.weight))
		more.encode_u32(4, int(fish.value))
		bytes.append_array(more)
	var name_ := by.replace("\n", " ").strip_edges().left(16).strip_edges()
	while name_.to_utf8_buffer().size() > 44 - bytes.size():
		name_ = name_.left(-1).strip_edges()
	bytes.append_array(name_.to_utf8_buffer())
	return START + Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")


## {id, paper, pattern, n, item, by, name, weight, value}, or {} when that isn't a present.
## `item` is "" when what's in it comes from a mod that isn't here.
static func read(present: String) -> Dictionary:
	if _read.has(present):
		var known: Dictionary = _read[present]
		if known.is_empty() or known.item:
			return known
	var out := _open(present)
	if _read.size() > 600:
		_read.clear()
	_read[present] = out
	return out


static func _open(present: String) -> Dictionary:
	if not is_one(present) or present.length() < START.length() + 22 or present.length() > 64:
		return {}
	var words := present.trim_prefix(START)
	for c in words:
		if not (c >= "a" and c <= "z" or c >= "A" and c <= "Z" or c >= "0" and c <= "9" or c in ["-", "_"]):
			return {}
	if words.length() % 4 == 1:
		return {}
	var bytes := Marshalls.base64_to_raw(words.replace("-", "+").replace("_", "/") + "=".repeat((4 - words.length() % 4) % 4))
	if bytes.size() < 17:
		return {}
	var look := bytes[5]
	var fish := (look & 4) != 0
	var out := {"id": bytes.slice(0, 5).hex_encode(), "paper": look >> 3, "pattern": look & 3, "n": bytes[6],
		"item": _item_of(bytes.slice(7, 13)), "by": bytes.slice(13, 17).hex_encode(), "weight": 0.0, "value": 0}
	if out.paper > Items.FLOWERS.size() or out.n < 1 or out.n > Items.STACK or fish and (bytes.size() < 25 or out.n != 1):
		return {}
	if out.item and fish != out.item.begins_with("catch:") or out.item and not fits(out.item):
		return {}
	if fish:
		out.weight = bytes.decode_float(17)
		out.value = bytes.decode_u32(21)
		if not is_finite(out.weight) or out.weight < 0.0 or out.weight > 5001.0 or out.value > 1_000_000:
			return {}
	var rest := bytes.slice(25 if fish else 17)
	var name_ := rest.get_string_from_utf8()
	if name_.to_utf8_buffer() != rest or name_.length() > 16 or name_ != name_.strip_edges() or name_.contains("\n"):
		return {}
	out["name"] = name_
	return out


static func mark(token: String) -> String:
	return _short(token, 4).hex_encode()


static func mine(present: String) -> bool:
	return read(present).get("by", "") == mark(my_token())


static func my_token() -> String:
	return Save.token.left(64).sha256_text()


## Whether a name is a present, and if so the game knows it from now on.
static func learn(present: Variant) -> bool:
	if OwnDish.learn(present) or Goods.learn(present) or PrintData.is_one(present) and PrintLooks.learn(present):
		return true                         # not a present, but it says itself what it is too
	if not is_one(present):
		return false
	if Items.LIST.has(present):
		return true
	var it := read(present)
	if it.is_empty():
		return false
	var own: bool = it.by == mark(my_token())
	var about := "From %s. Take it in hand to open it" % it.name if it.name else "Take it in hand to open it"
	if own:
		about = "You put %s in it. Give it to somebody, or set it down with their name on it" % words(it)
	_named += 1                             # one more in the list, but nothing new to put in a box
	Items.LIST[present] = {"name": "Present" if own or it.name.is_empty() else "Present from %s" % it.name, "hold": true, "present": true, "about": about}
	return true


static func known(item: Variant) -> bool:
	return Items.LIST.has(item) or learn(item)


## For lists of things that come from somewhere else: a chest, a ship, a save.
static func meet(items: Variant) -> void:
	if items is Dictionary or items is Array:
		for item: Variant in items:
			learn(item)


# ------------------------------------------------------------------ what's in it

## No present in a present, and an empty box isn't one.
static func fits(item: String) -> bool:
	return item != BOX and item != HandOver.COINS and not is_one(item) and HandOver.givable(item)


static func words(it: Dictionary) -> String:
	if str(it.item).is_empty():
		return "something from far away"
	var out := HandOver.words(it.item, it.n)
	return out + (", %s" % Hud.kilos(it.weight) if it.weight > 0.0 else "")


static func paper_colour(paper: int) -> Color:
	return PLAIN_PAPER if paper <= 0 or paper > Items.FLOWERS.size() else Color(Items.LIST[Items.FLOWERS[paper - 1]].flower)


## What you'd say after shaking it.
static func rattle(it: Dictionary) -> String:
	var item: String = it.item
	if item.begins_with("catch:"):
		return "It wobbles, and smells of the sea"
	var many := " It rattles, there's more than one" if int(it.n) > 1 else ""
	if item in FRAGILE or item.begins_with("sea_glass"):
		return "Something that tinkles." + many
	if item in HEAVY or item.begins_with("gear:"):
		return "Something heavy." + many
	match PackOrder.kind_of(item):
		PackOrder.FOOD: return "Something that smells good." + many
		PackOrder.SEEDS: return "Something small that rustles"
		PackOrder.CROPS: return "Something light that smells of the garden"
		PackOrder.FINDS: return "Something small that clicks against the box." + many
	return "Something soft." + many


## Whether everything in it goes into this pack once the present is gone. Says what's in the way.
static func why_not_open(it: Dictionary, held := "") -> String:
	if str(it.item).is_empty():
		return "What's in it comes from a mod that isn't here"
	if it.item.begins_with("catch:") and Save.fish_room() < 1:
		return "Your tackle box is full. It stays wrapped"
	var after: Dictionary = Save.pack.duplicate()
	if held:
		after.erase(held)
	for add: Dictionary in [PAPER] + ([] if it.item.begins_with("catch:") or it.item == "glow_bait" else [{it.item: int(it.n)}]):
		for item: String in add:
			after[item] = int(after.get(item, 0)) + int(add[item])
	return "Your pack is full. It stays wrapped" if Save.slots_used(after) > Save.slots() else ""


static func tidy(raw: Variant) -> Dictionary:
	var clean := {}
	if raw is not Dictionary:
		return clean
	for key: Variant in raw.keys().slice(-80):
		var book: Variant = raw[key]
		if key is not String or key.length() > 40 or book is not Dictionary:
			continue
		var out := {}
		var sent: Variant = book.get("out")
		if sent is Dictionary:
			for ticket: Variant in sent:
				if HandOver._is_ticket(str(ticket)) and is_one(sent[ticket]):
					out[ticket] = sent[ticket]
		var had: Variant = book.get("had")
		var seen: Array = had.filter(func(t: Variant) -> bool: return t is String and HandOver._is_ticket(t)).slice(-80) if had is Array else []
		if not out.is_empty() or not seen.is_empty():
			clean[key] = {"out": out, "had": seen}
	return clean
