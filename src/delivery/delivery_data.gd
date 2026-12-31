class_name DeliveryData
extends RefCounted
## The delivery boat: the crate it empties in the morning, what it takes and what that brings.
## It pays clearly less than the shop or a stand, so buying things to ship them only loses money.

const IDEA := "delivery_boat"
const CRATE := "delivery_crate"

const PIECES := {
	CRATE: {"name": "Delivery crate", "tab": "Docks", "slot": "free", "cost": {"plank": 10, "rope": 2, "copper": 1}, "size": Vector3(1.62, 2.24, 0.98), "store": true, "dry": true,
		"about": "Put it near the water. A boat takes what's in it every morning and brings the money"},
}
const IDEAS := {
	IDEA: {"name": "Delivery boat", "about": "A boat sells what you don't need on other islands, every day", "price": 3500, "branch": "Big plans", "card": Vector2i(1, 0), "pieces": [CRATE],
		"tip": "Put the crate near the water and fill it. The money is in its tin in the evening"},
}

## A small coin each. What's made of others is worth about what went into it.
const PAYS := {
	"wood": 1, "plank": 1, "stone": 1, "fibre": 1, "sand": 1, "driftwood": 1, "kelp": 1, "charcoal": 1,
	"rope": 3, "glass": 3, "copper_ore": 3, "copper": 7, "gear": 3, "circuit": 11, "filament": 4, "scrap": 6, "crystal": 7,
}
const SHARE := 0.5                 # of what a farm stand gets for something you grew
const SWEETS := ["chocolate", "marshmallow", "honey_biscuit"]      # made, not grown

const MOST := 160                  # things on one trip
const CAP := 600                   # and dollars
const FROM := 0.055                # it comes between these parts of the day
const UNTIL := 0.36
const BACK := 0.52
const REACH := 26.0                # from the crate to where it can lie
const LOAD := 2.6                  # seconds until the crate is empty
const STAY := 7.5
const ROW := 2.72

const OUT := "I'll be back before dark."
const HOME := "Sold. It's in the tin."

const NO := "The boat doesn't take that"
const NO_FOOD := "The boat takes no cooked food and no fish"


static func price(item: String) -> int:
	if PAYS.has(item):
		return PAYS[item]
	if item in SWEETS or not Items.LIST.has(item) or not FarmStand.sellable(item):
		return 0
	var info: Dictionary = Items.LIST[item]
	if info.has("dish") or info.has("goods"):
		return 0
	if OwnPlants.is_item(item):
		return 0 if item.begins_with(OwnPlants.SEED) else maxi(1, int(FarmStand.price_of(item) * SHARE))
	if not (Cookbook.FOODS.has(item) or item in Items.FLOWERS or item in FarmStand.EXTRA or Honey.plain(item) == Honey.PLAIN):
		return 0
	return maxi(1, int(FarmStand.price_of(item) * SHARE))


static func takes(item: String) -> bool:
	return price(item) > 0


## Why something can't go in the crate, or "".
static func refuses(items: Dictionary) -> String:
	for item: String in items:
		if not takes(item):
			var info: Dictionary = Items.LIST.get(item, {})
			return NO_FOOD if info.has("food") or info.has("dish") or info.has("ingredient") else NO
	return ""


## What goes on the boat, the dearest first, and what it brings: {items, n, sum}.
static func cargo(items: Dictionary) -> Dictionary:
	var ids := items.keys().filter(func(item: Variant) -> bool: return item is String and takes(item))
	ids.sort_custom(func(a: String, b: String) -> bool: return price(a) > price(b) if price(a) != price(b) else a < b)
	var out := {"items": {}, "n": 0, "sum": 0}
	for item: String in ids:
		var each := price(item)
		var n := mini(int(items[item]), mini(MOST - int(out.n), (CAP - int(out.sum)) / each))
		if n > 0:
			out.items[item] = n
			out.n = int(out.n) + n
			out.sum = int(out.sum) + n * each
	return out


static func till(p: Base.Piece) -> int:
	return int(p.data.get("till", 0)) if p != null else 0


## Why it can't be taken down yet, or "".
static func why_keep(p: Base.Piece) -> String:
	if p.kind != CRATE:
		return ""
	if till(p) > 0:
		return "Take the money out first"
	return "The boat is still out with your things" if p.data.has("trip") else ""


## One line about the crate: on its prompt and in its window.
static func words(p: Base.Piece) -> String:
	if p.data.has("trip"):
		return "The boat is out with %d things, back towards evening" % int(p.data.trip.n)
	if p.data.get("no_way", false):
		return "The boat can't get here. It needs open water close by"
	var load := cargo(p.data.get("items", {}))
	if int(load.n) == 0:
		return "Empty. The boat comes in the morning"
	var when := "Tomorrow" if int(p.data.get("went", 0)) == Clock.day() or Clock.part() > UNTIL else "Today"
	var all := 0
	for item: String in p.data.items:
		all += int(p.data.items[item])
	return "%s the boat takes %s things for $%d" % [when, "%d of %d" % [load.n, all] if all > int(load.n) else str(load.n), load.sum]
