class_name BakeRules
## Oven heat counts like the stove's: seconds over a lit fire, so a cold oven just waits.
## The marks below are also in shaders/bakery.gdshader.

const RISEN := 10.0
const PALE := 12.0
const GOLDEN := 22.0
const DARK := 36.0
const HOPPER := 3
const SACK := 8
const TURNS_PER_WHEAT := 2
const MIX_LIMIT := 4
const MIX_TURNS := 3

## Where each lane is aimed, in the piece's own space.
const HEARTH := Vector3(0.0, 0.19, 0.78)
const DOOR := Vector3(0.0, 0.86, 0.93)
const MILL := Vector3(0.0, 0.22, 0.0)
const BOWL := Vector3(-0.14, 0.16, 0.0)
const LANES := {"hearth": ["oven", HEARTH], "oven": ["oven", DOOR], "mill": ["flour_mill", MILL], "bowl": ["mixing_bowl", BOWL],
	SparkMill.LANE: [SparkMill.KIND, SparkMill.AIM]}
const MILLS := ["flour_mill", SparkMill.KIND]


static func lane_at(p: Base.Piece, lane: String) -> Vector3:
	if p.kind in ElectricData.KINDS:
		return ElectricData.LANES[p.kind].get(lane, Vector3.INF)
	var row: Array = LANES.get(lane, [])
	if row.is_empty() or p.kind != row[0]:
		return Vector3.INF
	return row[1]


static func baked(p: Base.Piece) -> float:
	var tin: Dictionary = p.data.get("tin", {})
	return 0.0 if tin.is_empty() else maxf(0.0, KitchenRules.heat(p.data) - float(tin.heat))


static func stars_at(age: float) -> int:
	if age < PALE:
		return 0
	if age < GOLDEN:
		return 2
	return 3 if age < DARK else 1


static func word(age: float) -> String:
	if age < RISEN * 0.5:
		return "Starting to rise"
	if age < PALE:
		return "Rising"
	if age < GOLDEN:
		return "Pale, still soft on top"
	return "Golden" if age < DARK else "A bit dark"


## The bake the oven would give right now, "" while it is still batter.
static func output(p: Base.Piece) -> String:
	var tin: Dictionary = p.data.get("tin", {})
	var stars := stars_at(baked(p))
	if tin.is_empty() or stars == 0:
		return ""
	return Baking.item(tin.bake, stars)


## A tray comes out as several pieces, everything else as one.
static func count_of(id: String) -> int:
	var dish := str(Items.LIST.get(id, {}).get("dish", ""))
	return Baking.TRAY if dish.begins_with("piece:") or dish.begins_with(OwnDish.MARK) and OwnDish.vessel(dish) == "oven" and not id.begins_with("tin_") else 1


static func mill(p: Base.Piece) -> Dictionary:
	return p.data.get("mill", {})


static func bowl(p: Base.Piece) -> Dictionary:
	return p.data.get("bowl", {})


static func mixed(b: Dictionary) -> bool:
	return not b.get("food", []).is_empty() and int(b.get("turns", 0)) >= MIX_TURNS


static func bowl_output(p: Base.Piece) -> String:
	var b := bowl(p)
	return Baking.tin_item(Baking.pick(b.food)) if mixed(b) else ""


static func guarded(p: Base.Piece) -> String:
	match p.kind:
		"oven":
			return "Take the bake out first" if p.data.has("tin") else ""
		"flour_mill", SparkMill.KIND:
			return "Empty the mill first" if int(mill(p).get("wheat", 0)) > 0 or int(mill(p).get("flour", 0)) > 0 else ""
		"mixing_bowl":
			return "Empty the bowl first" if not bowl(p).get("food", []).is_empty() else ""
	return ""


static func shift(kind: String, data: Dictionary, by: float) -> void:
	var keys: Array[String] = []
	if kind in ElectricData.KINDS:
		Electric.shift(data, by)
		return
	match kind:
		"oven":
			keys = ["fire_start", "fire_until", "door_at"]
		"flour_mill", SparkMill.KIND:
			keys = ["turn_at", "puff_at", "motor_at"]
			data = data.get("mill", {})
		"mixing_bowl":
			keys = ["mix_at"]
			data = data.get("bowl", {})
	for key in keys:
		if data.has(key):
			data[key] = float(data[key]) + by


## The host's half of every pack exchange at the oven, mill, bowl and a cake on a table.
static func apply(kitchen: Kitchen, peer: int, p: Base.Piece, action: String, lane: String, item: String, spot: int, reply: Dictionary, fish: Dictionary) -> String:
	if lane == "table":
		return _table(kitchen, peer, p, action, item, spot, reply)
	if p.kind == SparkMill.KIND:
		return SparkMill.apply(p, action, lane, item, reply)
	match [p.kind, action]:
		["oven", "fuel"]:
			if lane != "hearth" or not Cookbook.FUEL.has(item):
				return "The oven takes wood or charcoal"
			if float(p.data.get("fire_until", 0.0)) - Clock.now > 108.0:
				return "The fire has enough fuel"
			KitchenRules.refuel(p, item)
		["oven", "load"]:
			var bake: String = Items.LIST.get(item, {}).get("tin", "")
			if lane != "oven" or bake.is_empty():
				return "Fill a tin at a mixing bowl first"
			if p.data.has("tin"):
				return "There's something baking already"
			p.data.tin = {"bake": bake, "heat": KitchenRules.heat(p.data)}
			p.data.door_at = Clock.now
		["oven", "take"]:
			if lane != "oven" or item.is_empty() or item != output(p):
				return "Look again before taking it out"
			p.data.erase("tin")
			p.data.door_at = Clock.now
			reply.give = item
			reply.count = count_of(item)
			reply.learn = Baking.learned_key(Baking.family(item)) if OwnDish.key_in(item).is_empty() else OwnDish.key_in(item)
			reply.hold = true
		["flour_mill", "load"]:
			var m: Dictionary = p.data.get_or_add("mill", {})
			if lane != "mill" or item != "wheat":
				return "The mill takes wheat"
			if int(m.get("wheat", 0)) >= HOPPER:
				return "Grind what's in there first"
			m.wheat = int(m.get("wheat", 0)) + 1
		["flour_mill", "take"]:
			var m := mill(p)
			var n := int(m.get("flour", 0))
			if lane != "mill" or item != Baking.FLOUR or n <= 0:
				return "No flour in the sack yet"
			m.flour = 0
			reply.give = item
			reply.count = n
			reply.hold = true
		["mixing_bowl", "load"]:
			var b: Dictionary = p.data.get_or_add("bowl", {"food": []})
			if lane != "bowl" or not Baking.bowl_food(item):
				return "That doesn't go in a bowl"
			if mixed(b):
				return "Take the tin first"
			if b.food.size() >= MIX_LIMIT:
				return "The bowl is full"
			var entry := {"id": Items.LIST.get(item, {}).get("ingredient", item)}
			if item.begins_with("catch:"):
				if kitchen._checked_fish(item, fish).is_empty():
					return "Choose a fish from your pack"
			b.food.append(entry)
			b.turns = 0
			b.arc = 0.0
		["mixing_bowl", "take"]:
			if lane != "bowl" or item.is_empty() or item != bowl_output(p):
				return "Keep mixing"
			p.data.erase("bowl")
			reply.give = item
			reply.hold = true
		_:
			return "Try the oven, mill or bowl"
	return ""


static func _table(kitchen: Kitchen, peer: int, p: Base.Piece, action: String, item: String, spot: int, reply: Dictionary) -> String:
	var plates: Dictionary = p.data.get_or_add("plates", {})
	match action:
		"serve":
			if not Baking.whole(item) or spot < 0 or spot >= KitchenRules.spots(p).size() or not KitchenRules.spot_clear(kitchen.base, p, spot):
				return "Find a clear place at the table"
			if plates.has(spot):
				return "There's a plate there already"
			plates[spot] = item
			p.data.get_or_add("slices", {})[spot] = Baking.SLICES
		"slice":
			if not Baking.whole(item) or plates.get(spot) != item:
				return "Someone took the last slice"
			var slices: Dictionary = p.data.get_or_add("slices", {})
			var left := int(slices.get(spot, Baking.SLICES)) - 1
			if left <= 0:
				plates.erase(spot)
				slices.erase(spot)
			else:
				slices[spot] = left
			if slices.is_empty():
				p.data.erase("slices")
			reply.give = Baking.slice_of(item)
			reply.hold = true
			reply.company = kitchen._company(peer, p)
		_:
			return "Take a slice"
	return ""


## Hands at work: the mill's stone, the bowl's spoon and its card. False when nothing changes.
static func work(kitchen: Kitchen, peer: int, p: Base.Piece, action: String, phase: float, card: String, now: float) -> bool:
	if p.kind in ElectricData.KINDS:
		return Electric.work(kitchen, peer, p, action, card)
	match action:
		"grind":
			var m := mill(p)
			if p.kind not in MILLS or int(m.get("wheat", 0)) <= 0 or int(m.get("flour", 0)) >= SparkMill.sack(p):
				return false
			if _turn(kitchen, peer, p, m, phase, now, "turn"):
				m.ground = int(m.get("ground", 0)) + 1
				if m.ground >= TURNS_PER_WHEAT:
					m.ground = 0
					m.wheat = int(m.wheat) - 1
					m.flour = int(m.get("flour", 0)) + 1
					m.puff_at = Clock.now
			return true
		"mix":
			var b := bowl(p)
			if p.kind != "mixing_bowl" or b.get("food", []).is_empty() or mixed(b):
				return false
			if _turn(kitchen, peer, p, b, phase, now, "mix"):
				b.turns = int(b.get("turns", 0)) + 1
			return true
		"bcard":
			if p.kind != "mixing_bowl" or card.length() > 64 or not Baking.BAKES.has(card) and not OwnDish.pages.has(card):
				return false
			p.data.card = card
			return true
	return false


## Follows the paw round and round. True when it has gone all the way once more.
static func _turn(kitchen: Kitchen, peer: int, p: Base.Piece, v: Dictionary, phase: float, now: float, key: String) -> bool:
	if not is_finite(phase) or absf(phase) > PI:
		return false
	var previous: Dictionary = kitchen._motion.get(peer, {})
	var step := 0.0
	if previous.get("id") == p.id and now - float(previous.at) <= 0.8:
		step = wrapf(phase - float(previous.phase), -PI, PI)
	kitchen._motion[peer] = {"id": p.id, "at": now, "phase": phase, "heat": 0.0}
	var whole := false
	if absf(step) >= 0.14 and absf(step) <= 2.5:
		var arc := float(v.get("arc", 0.0)) + step
		whole = absf(arc) >= TAU
		v.arc = fmod(arc, TAU)
	v[key + "_at"] = Clock.now
	v.spin_was = v.get("spin", phase)
	v.spin = phase
	return whole
