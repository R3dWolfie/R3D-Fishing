class_name PackOrder
extends RefCounted
## Where things sit in the pack and in chests, and tidying them up by kind.
## A layout has one entry per place: an item, or "" for an empty place. It follows what is
## really there: a place keeps its item while some is left, and new things take the first
## free place (next to their own stacks when there's room). Old saves have no layout yet and
## come out tidied.

const FIELDS := ["pack_slots"]          # kept with the player: Save.PART_FIELDS
const LONGEST := 120                    # places read from a layout, the biggest pack is 40

enum { TOOLS, BAIT, SEEDS, CROPS, FOOD, MATERIALS, HOME, FINDS, GOODS }
## What a whole kind is called in a line: "all seeds into the chest".
const KIND_WORDS := ["tools", "bait", "seeds", "crops", "food", "materials", "home things", "finds", "goods"]
const BAIT_IDS := ["glow_bait", "treat", "spoiled_fish", "weed"]
const TOOL_IDS := ["paint_pot", "crab_pot", "drift_net", "prep_pan", "bee_suit_folded"]

static var _kinds := {}                 # item -> kind, worked out once each
static var _coming := {}                # item -> until when a place waits for it


static func kind_of(item: String) -> int:
	if not _kinds.has(item):
		_kinds[item] = _work_out(item)
	return _kinds[item]


static func _work_out(item: String) -> int:
	if Goods.is_one(item):
		return GOODS
	var info: Dictionary = Items.LIST.get(item, {})
	if Items.TOOLS.has(item) or info.has("charm") or item in TOOL_IDS or item == AnimalHome.BASKET:
		return TOOLS
	if AnimalHome.ITEMS.has(item) or DiveGear.ITEMS.has(item) or RoomFinishes.ITEMS.has(item) or item in PetCatalogue.HATS or item.begins_with(SubFittings.ITEM) or PlayThings.ITEMS.has(item) or SnowThings.ITEMS.has(item):
		return TOOLS
	if item in BAIT_IDS:
		return BAIT
	if FindData.is_chart(item) or FindData.ITEMS.has(item) or RacePieces.ITEMS.has(item) or NeighbourPeople.ITEMS.has(item) or item.begins_with("sea_glass_"):
		return FINDS
	var place := str(info.get("place", ""))
	if info.has("crop") and not info.has("food") and not info.has("flower") or place.begins_with("tree_") or item == "compost":
		return SEEDS
	if info.has("flower") or _grown(item) or Larder.ITEMS.has(item) and item != "beeswax" or item in Items.honey_kinds() or item == "coconut":
		return CROPS
	for key: String in ["food", "ingredient", "tin", "bake", "dish", "pan_load"]:
		if info.has(key):
			return FOOD
	if place or ShipLooks.ITEMS.has(item) or item == Present.BOX or info.has("present"):
		return HOME
	return MATERIALS


## Something a bed or a tree gives, apart from seeds and fibre, which is for building.
static func _grown(item: String) -> bool:
	if item == "fibre":
		return false
	for crop: String in Items.CROPS:
		if Items.CROPS[crop].get("gives", {}).has(item):
			return true
	for fruit: Variant in Orchard.FRUIT.values():
		if fruit == item:
			return true
	return false


static func kind_words(item: String) -> String:
	return KIND_WORDS[kind_of(item)]


## Tools, bait, seeds, crops, food, materials, home things, finds; then by name.
static func tidy_order(items: Dictionary) -> Array:
	var out: Array = items.keys().filter(func(item: Variant) -> bool: return item is String and Items.LIST.has(item))
	out.sort_custom(func(a: String, b: String) -> bool:
		var ka := kind_of(a)
		var kb := kind_of(b)
		if ka != kb:
			return ka < kb
		var na := Items.name_of(a).to_lower()
		var nb := Items.name_of(b).to_lower()
		return na < nb if na != nb else a < b)
	return out


static func stacks(n: int) -> int:
	return ceili(n / float(Items.STACK))


## The places for these items, following an earlier layout as far as it still fits.
static func lay_out(items: Dictionary, layout: Variant, room: int) -> Array:
	var need := {}
	for item: Variant in items:
		if item is String and Items.LIST.has(item) and (items[item] is int or items[item] is float) and int(items[item]) > 0:
			need[item] = stacks(int(items[item]))
	var ids: Array = []
	if layout is Array:
		for entry: Variant in layout.slice(0, LONGEST):
			var id: String = entry if entry is String else ""
			if need.get(id, 0) > 0:
				need[id] -= 1
				ids.append(id)
			else:
				ids.append("")
	while ids.size() < room:
		ids.append("")
	# New stacks: the first free place after their own first stack, else the first free one.
	for item: String in tidy_order(need):
		for i in need[item]:
			var at := ids.find("", ids.find(item)) if ids.has(item) else -1
			if at < 0:
				at = ids.find("")
			if at < 0:
				ids.append(item)
			else:
				ids[at] = item
	# Too long for the room: empty places go, the last ones first.
	var i := ids.size() - 1
	while ids.size() > room and i >= 0:
		if ids[i] == "":
			ids.remove_at(i)
		i = mini(i - 1, ids.size() - 1)
	while ids.size() < room:
		ids.append("")
	return ids


## How many sit in each place: full stacks first, the rest in the last place.
static func counts(items: Dictionary, ids: Array) -> Array:
	var left := {}
	var out: Array = []
	for id: String in ids:
		if id.is_empty():
			out.append(0)
			continue
		var have: int = left.get(id, int(items.get(id, 0)))
		var n := mini(have, Items.STACK)
		left[id] = have - n
		out.append(n)
	return out


## Everything tidied by kind, with no gaps.
static func tidied(items: Dictionary, room: int) -> Array:
	return lay_out(items, [], room)


## A layout to keep: without the empty places at the end.
static func trimmed(ids: Array) -> Array:
	var out := ids.duplicate()
	while not out.is_empty() and out.back() == "":
		out.pop_back()
	return out


## Swaps two places, either of which may be empty.
static func swapped(ids: Array, a: int, b: int) -> Array:
	var out := ids.duplicate()
	while out.size() <= maxi(a, b):
		out.append("")
	var keep: String = out[a]
	out[a] = out[b]
	out[b] = keep
	return out


## A free place kept for something about to arrive, so it lands where it was dropped.
static func kept_for(ids: Array, at: int, item: String) -> Array:
	var out := ids.duplicate()
	if at >= 0 and at < out.size() and out[at] == "":
		out[at] = item
	return out


## The biggest part of `add` that fits beside `store` in `room` places.
static func fit(store: Dictionary, add: Dictionary, room: int) -> Dictionary:
	var after := store.duplicate()
	var out := {}
	for item: String in add:
		var lo := 0
		var hi := int(add[item])
		var was := int(after.get(item, 0))
		while lo < hi:
			var mid := (lo + hi + 1) / 2
			after[item] = was + mid
			if Save.slots_used(after) <= room:
				lo = mid
			else:
				hi = mid - 1
		after[item] = was + lo
		if after[item] <= 0:
			after.erase(item)
		if lo > 0:
			out[item] = lo
	return out


## Every stack of everything of the same kind: all seeds, all food.
static func same_kind(items: Dictionary, item: String) -> Dictionary:
	var kind := kind_of(item)
	var out := {}
	for other: Variant in items:
		if other is String and Items.LIST.has(other) and kind_of(other) == kind and int(items[other]) > 0:
			out[other] = int(items[other])
	return out


## The pack laid out. The result is remembered, so things stay where they are.
static func pack() -> Array:
	var ids := lay_out(Save.pack, Save.pack_slots, Save.slots())
	var keep := ids.duplicate()
	var now := Time.get_ticks_msec()
	for i in mini(Save.pack_slots.size(), keep.size()):
		var was: Variant = Save.pack_slots[i]
		if keep[i] == "" and was is String and int(_coming.get(was, 0)) > now:
			keep[i] = was           # still on its way out of a chest
	Save.pack_slots = trimmed(keep)
	return ids


## A whole stack left this place: it's the one that empties, the others stay put.
static func vacate(at: int, item: String) -> void:
	var ids := pack()
	if at >= 0 and at < ids.size() and ids[at] == item:
		ids[at] = ""
		Save.pack_slots = trimmed(ids)


## Something dropped on a free place in the pack, on its way from a chest.
static func expect(item: String, at: int) -> void:
	Save.pack_slots = trimmed(kept_for(pack(), at, item))
	_coming[item] = Time.get_ticks_msec() + 4000


## Puts the pack in a new order the player chose.
static func arrange_pack(ids: Array) -> void:
	Save.pack_slots = trimmed(lay_out(Save.pack, ids, Save.slots()))
	Save.touch()


static func tidy_pack() -> void:
	arrange_pack(tidied(Save.pack, Save.slots()))


## What a chest says when you look at it: how full, and what most of it is.
static func chest_words(p: Base.Piece) -> String:
	if p == null or not Base.is_store(p.kind):
		return ""
	var items: Dictionary = p.data.get("items", {})
	var known: Array = items.keys().filter(func(item: Variant) -> bool: return item is String and Items.LIST.has(item))
	if known.is_empty():
		return "  ·  empty"
	known.sort_custom(func(a: String, b: String) -> bool: return int(items[a]) > int(items[b]) or int(items[a]) == int(items[b]) and a < b)
	var names: Array = known.slice(0, 2).map(func(item: String) -> String: return Items.name_of(item).to_lower())
	return "  ·  %d/%d: %s%s" % [Save.slots_used(items), Base.CHEST_SLOTS, ", ".join(names), " and more" if known.size() > 2 else ""]


## The part of a list that passes a test on its names.
static func only(items: Dictionary, test: Callable) -> Dictionary:
	var out := {}
	for item: String in items:
		if test.call(item):
			out[item] = items[item]
	return out


# Chests, on the host

const CHEST_ACTIONS := ["arrange"]
const REACH := 7.5              # a guest's chest window works this far from the chest


## Something put into a chest: checked, and a place dropped on is kept for it. Whatever is
## refused goes back to whoever sent it, so nothing is lost.
static func chest_put(base: Base, p: Base.Piece, who: Player, peer: int, with: Dictionary) -> void:
	var paid: Variant = with.get("paid")
	if not Shipyard._good_items(paid, LONGEST, true):
		return                  # not a list of things anyone could have paid
	var why := ""
	if not Base.is_store(p.kind):
		why = "That doesn't hold things"
	elif not Shipyard._good_items(paid, Base.CHEST_SLOTS):
		why = "That can't go in a chest"
	elif p.kind == DeliveryData.CRATE and not DeliveryData.refuses(paid).is_empty():
		why = DeliveryData.refuses(paid)
	elif not who.local and not near(who, p):
		why = "Come closer to the chest"
	elif not who.local and base.power.limited(peer, "chest put", 0.06):
		why = "One thing at a time"
	if why.is_empty():
		var items: Dictionary = p.data.get("items", {})
		var after := Base.store_put(items, paid, Base.CHEST_SLOTS)
		if after.is_empty():
			why = "The chest is full"
		else:
			var layout := lay_out(items, p.data.get("slots", []), Base.CHEST_SLOTS)
			var at: Variant = with.get("at")
			if at is int and paid.size() == 1:
				layout = kept_for(layout, at, paid.keys()[0])
			p.data["items"] = after
			settle_chest(p, layout)
			return
	base._refund.rpc_id(peer, paid, why)


## Something taken out: what's there of it, no more.
static func chest_get(base: Base, p: Base.Piece, who: Player, peer: int, with: Dictionary) -> void:
	var want: Variant = with.get("items")
	if not Base.is_store(p.kind) or not Shipyard._good_items(want, LONGEST, true):
		return
	if not who.local and (not near(who, p) or base.power.limited(peer, "chest get", 0.06)):
		base._refund.rpc_id(peer, {}, "Come closer to the chest" if not near(who, p) else "One thing at a time")
		return
	var items: Dictionary = p.data.get_or_add("items", {})
	var layout := lay_out(items, p.data.get("slots", []), Base.CHEST_SLOTS)
	var from: Variant = with.get("from")
	if from is int and from >= 0 and from < layout.size() and want.size() == 1 and layout[from] == want.keys()[0]:
		layout[from] = ""           # the stack taken leaves its own place empty
	base._give.rpc_id(peer, Base.store_take(items, want))
	settle_chest(p, layout)


## A guest's new order for a chest: any list of names, checked against what's inside.
static func arrange_chest(base: Base, p: Base.Piece, who: Player, peer: int, with: Dictionary) -> void:
	var wanted: Variant = with.get("slots")
	if p == null or who == null or not Base.is_store(p.kind) or wanted is not Array or wanted.size() > LONGEST:
		return
	if not who.local and (base.power.limited(peer, "chest arrange", 0.06) or not near(who, p)):
		return
	for entry: Variant in wanted:
		if entry is not String or entry.length() > 64:
			return
	settle_chest(p, wanted)
	base._tell(p)


## Keeps a chest's places in step with what's inside after something went in or out.
static func settle_chest(p: Base.Piece, layout: Variant = null) -> void:
	var items: Dictionary = p.data.get("items", {})
	p.data["slots"] = trimmed(lay_out(items, p.data.get("slots", []) if layout == null else layout, Base.CHEST_SLOTS))


static func near(who: Player, p: Base.Piece) -> bool:
	return who.eye().distance_squared_to(p.pos + Vector3.UP * 0.4) <= REACH * REACH and not who.asleep
