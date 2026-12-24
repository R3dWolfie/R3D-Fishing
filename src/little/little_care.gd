class_name LittleCare
extends RefCounted
## Looking after them, in numbers and words: what each one likes, how many good days make how
## much fish, where they nap and what that costs.

const ORDER := ["bold", "curious", "sleepy"]                # who comes first, second, third
const LIKES := {"bold": "a fish caught today", "curious": "something cooked", "sleepy": "something sweet"}
const BOWL := 3                          # so many meals wait in a bowl
const TREAT := 0.5                       # a pet treat will do, for half a good day

const SIZES := [0, 3, 13, 35]            # good days until each size
const SMALL := [0.0, 0.12, 0.42]         # the first days, while it still fits on a bed
const ASHORE := 3                        # from here on it lives in the water
const GROWN := 35
const CARRIES := 13                       # good days until four can sit on its back
const STEPS := 2                         # a morning can catch up on one day
const A_DAY := 4                         # and in a real day it grows at most this often
const REAL_DAY := 86400.0

const BASKET := "little_basket"
const RAFT := "little_raft"
const KINDS := [BASKET, RAFT]
const PIECES := {
	BASKET: {"name": "Nap basket", "tab": "Garden", "slot": "free", "size": Vector3(1.24, 0.42, 1.24), "cost": {"fibre": 8, "wood": 3, "rope": 1}, "about": "Room for three small ones, each with its own bowl. Anybody can fill them"},
	RAFT: {"name": "Nap raft", "tab": "Garden", "slot": "free", "size": Vector3(3.3, 0.5, 3.3), "cost": {"plank": 10, "rope": 5}, "about": "For when a basket gets too small. Goes on the sea, with deep water round it"},
}
## What makes the raft bigger, one after the other. It belongs to the world, so nothing is lost
## when the raft is taken up and put somewhere else. `days` is how long there's room to grow.
const STAGES := [
	{"name": "Nap raft", "days": 2, "deep": 1.6, "wide": 4.0},
	{"name": "Nap raft", "buy": "Put a big cushion on it", "money": 300, "cost": {}, "days": 12, "deep": 2.4, "wide": 5.0},
	{"name": "Warm bed", "buy": "Make it a warm bed", "money": 900, "cost": {"warm_stone": 8}, "days": 34, "deep": 3.4, "wide": 7.0},
	{"name": "Nap harbour", "buy": "Make it a harbour", "money": 2000, "cost": {"wish_pearl": 2}, "days": 100000, "deep": 4.2, "wide": 9.0},
]

const KINDS_LANDED := 8                  # so many sorts of fish, and one is curious who lives here
## day it comes at the earliest, days since the one before, good days the others have had
const COMES := [[7, 0, 0.0], [20, 10, 5.0], [32, 10, 14.0]]
const ANYWAY := 12                       # the first one comes then, whatever anybody did

const SWEETS := ["chocolate", "marshmallow", "toasted_marshmallow", "burnt_marshmallow", "honey_biscuit", "smore", "honey_apple", "pumpkin_pie", "cherry"]
const SWEET_DISHES := ["honey_custard", "baked_apples", "cherry_compote", "berry_shell", "coconut_toast"]
const SWEET_BAKES := ["honey", "chocolate", "apple", "cherry", "pumpkin"]


# ------------------------------------------------------------------ what they like

## Which fish count as today's: what anybody landed here since this morning, and the kind the
## shop asks for. The only place that decides it.
static func todays_fish(world: World, species: int) -> bool:
	if species < 0 or species >= FishDB.LIST.size():
		return false
	return world.cafe.caught.caught.has(FishDB.LIST[species].id) or ShopDay.wanted(world) == species


static func is_fish(item: String) -> bool:
	return item.begins_with("catch:") and Cookbook.fish_index(item) >= 0


static func sweet(item: String) -> bool:
	if item in SWEETS or Honey.plain(item) == "honey":
		return true
	var key := _dish(item)
	if key.begins_with("bake:"):
		var bake := key.trim_prefix("bake:")
		if OwnDish.is_key(bake):
			return _own_sweet(bake)
		return Baking.spec(bake).get("needs", []).any(func(id: String) -> bool: return id in SWEET_BAKES)
	return key in SWEET_DISHES or OwnDish.is_key(key) and _own_sweet(key)


static func _own_sweet(key: String) -> bool:
	return OwnDish.needs(key).all(func(id: String) -> bool: return id in OwnDish.FRUIT or id == "flour" or OwnDish.info(id)[0] < 20)


## From a fire, a stove or an oven, or off somebody's pass. A dish of your own counts like any.
static func cooked(item: String) -> bool:
	return not _dish(item).is_empty() and not sweet(item)


static func _dish(item: String) -> String:
	return "" if item.is_empty() or is_fish(item) or Baking.whole(item) else CafeMenu.key_of(item)


## Anything one of them would eat. A whole cake isn't: a slice is plenty.
static func food(item: String) -> bool:
	return item == PetCatalogue.TREAT or is_fish(item) or sweet(item) or cooked(item)


## How good a day this makes for it: 1, a half, or 0 when it only sniffs at it.
static func taste(world: World, who: String, item: String) -> float:
	if item == PetCatalogue.TREAT:
		return TREAT
	var good := false
	match who:
		"bold": good = is_fish(item) and todays_fish(world, Cookbook.fish_index(item))
		"curious": good = cooked(item)
		"sleepy": good = sweet(item)
	return 1.0 if good else 0.0


# ------------------------------------------------------------------ growing

## How grown it is after so many days, on the scale LittleShape goes by.
static func grown_of(days: int) -> float:
	if days < SMALL.size():
		return SMALL[maxi(days, 0)]
	for i in range(1, SIZES.size() - 1):
		if days < SIZES[i + 1]:
			return lerpf(i, i + 1, float(days - SIZES[i]) / (SIZES[i + 1] - SIZES[i]))
	return 3.0


## The days there's room for: with nowhere to nap but a basket it stays small.
static func room(stage: int, raft: bool) -> int:
	return STAGES[clampi(stage, 0, STAGES.size() - 1)].days if raft else STAGES[0].days


# ------------------------------------------------------------------ words

static func bill(stage: int) -> String:
	var row: Dictionary = STAGES[stage]
	var parts := PackedStringArray(["$%d" % row.money])
	for id: String in row.cost:
		parts.append("%d %s%s" % [row.cost[id], Items.name_of(id).to_lower(), "" if row.cost[id] == 1 else "s"])
	return " and ".join(parts)


static func meals(n: int) -> String:
	return ["Its bowl is empty", "One meal in its bowl", "Two meals in its bowl", "Its bowl is full"][clampi(n, 0, BOWL)]


## The colour of what lies in a bowl.
static func crumbs(item: String) -> Color:
	if is_fish(item):
		return FishDB.LIST[Cookbook.fish_index(item)].top
	if item == PetCatalogue.TREAT:
		return Color("be7449")
	var key := _dish(item)
	if Cookbook.DISHES.has(key) or OwnDish.is_key(key):
		return Color(Cookbook.row(key)[5])
	return Color("f0c070") if sweet(item) else Color("d59a5a")
