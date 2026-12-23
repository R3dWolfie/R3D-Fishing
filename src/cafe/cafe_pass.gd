class_name CafePass
## The pass: six warm places for finished plates, a slab of ice for cold ones, the bell and the
## till. Its own data keeps the plates, so they wait there as long as they have to, also when
## the world is closed.
##   hot   [{item, n, by, name, trim} or {}] x6
##   cold  [ingredient ids] on the ice

const TOP := 0.95                 # the counter
## Kitchen side is +Z, guests see the other side.
const SPOTS: Array[Vector3] = [
	Vector3(-0.62, TOP + 0.02, -0.15), Vector3(-0.20, TOP + 0.02, -0.15), Vector3(0.22, TOP + 0.02, -0.15),
	Vector3(-0.62, TOP + 0.02, 0.22), Vector3(-0.20, TOP + 0.02, 0.22), Vector3(0.22, TOP + 0.02, 0.22),
]
const ICE := Vector3(-0.98, TOP + 0.05, 0.03)
const TILL := Vector3(0.84, TOP + 0.17, 0.12)
const BELL := Vector3(0.52, TOP + 0.09, -0.26)
const BOOK := Vector3(0.80, TOP + 0.06, -0.30)
const NEAR := 0.24
const COLD_MOST := 4


static func hot(p: Base.Piece) -> Array:
	var list: Array = p.data.get("hot", [])
	while list.size() < CafeData.PLATES:
		list.append({})
	return list


static func empty(p: Base.Piece) -> bool:
	for row: Dictionary in p.data.get("hot", []):
		if int(row.get("n", 0)) > 0:
			return false
	return p.data.get("cold", []).is_empty()


## Where this dish would go: with its own kind from the same cook, else a free place.
static func spot_for(p: Base.Piece, item: String, by: String) -> int:
	var list := hot(p)
	for i in list.size():
		var row: Dictionary = list[i]
		if row.get("item", "") == item and row.get("by", "") == by and int(row.get("n", 0)) < CafeData.STACK and String(row.get("trim", "")).is_empty():
			return i
	for i in list.size():
		if int(list[i].get("n", 0)) <= 0:
			return i
	return -1


## A whole cake is cut here: it's six plates.
static func portions(item: String) -> Array:
	return [Baking.slice_of(item), Baking.SLICES] if Baking.whole(item) else [item, 1]


static func put(p: Base.Piece, item: String, spot: int, by: String, who: String) -> String:
	if p.kind != CafeData.PASS or CafeMenu.key_of(item).is_empty():
		return "Only finished dishes go on the pass"
	var cut := portions(item)
	var list := hot(p)
	var at := spot if spot >= 0 and spot < list.size() and int(list[spot].get("n", 0)) <= 0 else spot_for(p, cut[0], by)
	if at < 0:
		return "The pass is full"
	var row: Dictionary = list[at]
	if row.is_empty() or int(row.get("n", 0)) <= 0:
		row = {"item": cut[0], "n": 0, "by": by, "name": who, "trim": ""}
		list[at] = row
	row.n = int(row.n) + int(cut[1])
	p.data["hot"] = list
	return ""


static func take(p: Base.Piece, item: String, spot: int) -> Dictionary:
	var list := hot(p)
	if spot < 0 or spot >= list.size() or list[spot].get("item", "") != item or int(list[spot].get("n", 0)) <= 0:
		return {}
	var row: Dictionary = list[spot]
	var out := {"item": row.item, "by": row.by, "trim": row.get("trim", "")}
	row.n = int(row.n) - 1
	if row.n <= 0:
		list[spot] = {}
	p.data["hot"] = list
	return out


## A sprig or a slice on top of every plate that stands there.
static func trim(p: Base.Piece, item: String, spot: int) -> String:
	var list := hot(p)
	if not item in CafeData.TRIMS:
		return "Try a slice of lemon, some green or a flower"
	if spot < 0 or spot >= list.size() or int(list[spot].get("n", 0)) <= 0:
		return "Look at a plate"
	if not String(list[spot].get("trim", "")).is_empty():
		return "That plate looks lovely already"
	list[spot]["trim"] = item
	p.data["hot"] = list
	return ""


## The first plate of that dish, best made first.
static func find(p: Base.Piece, dish: String) -> int:
	if p == null:
		return -1
	var best := -1
	var most := 0
	var list: Array = p.data.get("hot", [])
	for i in list.size():
		var row: Dictionary = list[i]
		if int(row.get("n", 0)) > 0 and CafeMenu.key_of(row.item) == dish:
			var worth := CafeMenu.stars(row.item) * 2 + int(not String(row.get("trim", "")).is_empty())
			if worth > most:
				most = worth
				best = i
	return best


static func count(p: Base.Piece, dish: String) -> int:
	var n := 0
	for row: Dictionary in p.data.get("hot", []) if p != null else []:
		if int(row.get("n", 0)) > 0 and CafeMenu.key_of(row.item) == dish:
			n += int(row.n)
	return n


## The place nearest to where the look lands on the counter, or -1.
static func spot_at(p: Base.Piece, at: Vector3) -> int:
	var local := p.node.to_local(at)
	var best := NEAR
	var out := -1
	for i in SPOTS.size():
		var gap := Vector2(local.x - SPOTS[i].x, local.z - SPOTS[i].z).length()
		if gap < best:
			best = gap
			out = i
	return out


# ------------------------------------------------------------------ cold plates, put together on ice

static func can_chill(item: String) -> bool:
	var raw: String = Items.LIST.get(item, {}).get("ingredient", item)
	return not Items.LIST.get(item, {}).has("pan_load") and (Cookbook.fresh(raw) or cold_dish(item) != "")


## Dishes and bread that are part of another plate: soup in a loaf.
static func cold_dish(item: String) -> String:
	var info: Dictionary = Items.LIST.get(item, {})
	if info.get("bake", "") == "bread_loaf" and info.get("whole", false):
		return "bake:bread_loaf"
	var dish: String = info.get("dish", "")
	return "soup" if Cookbook.DISHES.has(dish) and Cookbook.DISHES[dish][1] == "pot" and not Cookbook.DRINKS.has(dish) else ""


static func cold_key(row: Dictionary) -> String:
	var special := cold_dish(row.id)
	return special if not special.is_empty() else Honey.plain(Items.LIST.get(row.id, {}).get("ingredient", row.id))


## The dish on the ice right now, or "".
static func chilled(p: Base.Piece) -> String:
	var have: Array = p.data.get("cold", []).map(cold_key)
	if have.is_empty():
		return ""
	have.sort()
	for key: String in Cookbook.DISHES:
		var spec: Array = Cookbook.DISHES[key]
		if spec[1] != "slab" or spec[2].size() != have.size():
			continue
		var need: Array = spec[2].duplicate()
		need.sort()
		if need == have:
			return key
	return OwnDish.key_for("slab", have)


static func chilled_item(p: Base.Piece) -> String:
	var dish := chilled(p)
	if dish.is_empty():
		return ""
	var stars := 0.0
	var list: Array = p.data.cold
	for row: Dictionary in list:
		stars += float(Items.LIST[row.id].stars) if Items.LIST.get(row.id, {}).has("stars") else (3.0 if row.cut else 2.0)
	return Cookbook.meal(dish, clampi(roundi(stars / list.size()), 1, 3))


## Bread bowls come out as two.
static func chilled_count(dish: String) -> int:
	return 2 if Cookbook.DISHES.get(dish, ["", "", []])[2].has("bake:bread_loaf") else 1


static func slab(cafe: Cafe, p: Base.Piece, action: String, item: String, reply: Dictionary, fish: Dictionary) -> String:
	var list: Array = p.data.get("cold", [])
	if action == "serve":
		if not can_chill(item):
			return "Fresh things go on the ice, or a loaf and a soup"
		if list.size() >= COLD_MOST:
			return "The ice is full"
		var kept := {}
		if item.begins_with("catch:"):
			kept = cafe.world.base.kitchen._checked_fish(item, fish)
			if kept.is_empty():
				return "Choose a fish from your pack"
		var info: Dictionary = Items.LIST.get(item, {})
		list.append({"id": item, "cut": info.has("ingredient") or item == "sea_salt" or info.has("dish"), "fish": kept})
		p.data["cold"] = list
		return ""
	if list.is_empty():
		return "Nothing on the ice"
	var dish := chilled(p)
	if not dish.is_empty() and item == chilled_item(p):
		p.data.erase("cold")
		reply.give = item
		reply.count = chilled_count(dish)
		reply.learn = dish
		reply.hold = true
		return ""
	# Not a plate yet: the last thing comes back.
	if item != str(list[-1].id):
		return "Someone moved the food"
	var back: Dictionary = list.pop_back()
	if item.begins_with("catch:"):
		reply.fish = back.get("fish", {})
	if list.is_empty():
		p.data.erase("cold")
	reply.give = item
	reply.hold = true
	return ""
