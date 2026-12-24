class_name ScoopData
## The ice cream and juice counter: one round piece for the beach, what goes in it and what comes
## out. What a treat is stands in its name: juice_cherry, warm_cherry, cone_cherry and
## cone_cherry.honey, the last scoop on top.

const BAR := "scoop_bar"
const KINDS := [BAR]
const LANES := ["scoop", "swim", "treat"]

const PIECES := {
	"scoop_bar": {"name": "Ice cream counter", "tab": "Home", "slot": "free", "cost": {"plank": 6, "glass": 2, "fibre": 4}, "size": Vector3(1.96, 2.44, 1.96), "dry": true,
		"about": "Put it near the water. Swimmers queue up for juice and ice cream made of your fruit"},
}
const IDEAS := {
	"scoop": {"name": "Ice cream and juice", "price": 40, "branch": "Home", "card": Vector2i(1, 3), "pieces": ["scoop_bar"],
		"about": "Swimmers come out of the sea for a juice or a cone", "tip": "Put the counter on the beach, on a pier or on a deck, and click some fruit into it"},
}

## word in a sentence, juice, ice cream, the bits in it. No juice or no ice cream: "".
const FLAVOURS := {
	"coconut": ["coconut", "f6efdc", "fffaf0", "b98a62"],
	"cherry": ["cherry", "c42a50", "f083a2", "a81f3c"],
	"apple": ["apple", "eda63a", "f7b49a", "d8483c"],
	"lemon": ["lemon", "f8e25c", "fdf1a4", "e9c02e"],
	"honey": ["honey", "", "fbcb62", "c97f1e"],
	"chocolate": ["chocolate", "", "8a573d", "5a3324"],
	"kettle_mint": ["mint", "", "a8dfc2", "5a3a2c"],
	"tomato": ["tomato", "e5482f", "", "b8331f"],
	"carrot": ["carrot", "f7893a", "", "d9661c"],
	"sea_grapes": ["sea grape", "5fcf9f", "", "2f9a72"],
}
const EACH := 3                     # glasses or scoops out of one fruit
const WHOLE_MOST := 2               # fruit waiting in the press
const JAR := 6                      # glasses in the jar
const TUB := 6                      # scoops in a tub
const TUBS := 2

const PRICE := {"juice": 7, "warm": 9, "cone1": 5, "cone2": 9}
const WORTH := {"juice": 1, "warm": 1, "cone1": 1, "cone2": 3}      # at the farm stand: a swimmer pays more
const COOL := "cool"
const COOL_SECONDS := 180.0
const COOL_THIRST := 0.5            # a cold treat, and you get thirsty half as fast

# ------------------------------------------------------------------ swimmers, all tuned with tests/scoop.gd --part=econ

const WORLD_MOST := 10              # swimmers in the whole world, for the network and for the eye
const LINE_MOST := 5                # in one queue
const TENDED := 200.0               # seconds they keep coming after somebody last touched the counter
const NEAR := 26.0                  # and only while somebody is this close
const PATIENT := 110.0              # then they'd rather have another swim
const FIRST := 0.035                # share of the day: from early morning
const LAST := 0.66                  # until the evening
const GAP := 19.0                   # seconds between two on a fair spring day
const SEASON := [1.0, 0.62, 1.25, 2.4]      # spring, summer, autumn, winter
const RAIN := 2.0
const NOON := 0.72                  # around midday, when it's hottest
const FEAST := 0.7                  # and on the longest day of the year
const FRIENDS := 0.42               # how often somebody brings a friend


static func install(list: Dictionary) -> void:
	for id: String in FLAVOURS:
		var row: Array = FLAVOURS[id]
		var word: String = row[0]
		if not String(row[1]).is_empty():
			list["juice_" + id] = {"name": word.capitalize().replace("Sea Grape", "Sea grape") + " juice", "food": 3, "drink": 36, "treat": true, "worth": WORTH.juice, "buff": COOL, "buff_seconds": COOL_SECONDS,
				"about": "Cold. You get thirsty half as fast for 3 min"}
			list["warm_" + id] = {"name": "Warm %s juice" % word, "food": 4, "drink": 34, "treat": true, "worth": WORTH.warm, "buff": "warm", "buff_seconds": 240.0,
				"about": "Warm inside for 4 min: cold won't slow you"}
		if not String(row[2]).is_empty():
			list["cone_" + id] = {"name": _big(word) + " cone", "food": 7, "drink": 9, "treat": true, "worth": WORTH.cone1, "buff": COOL, "buff_seconds": COOL_SECONDS * 0.5,
				"about": "One more scoop fits on it. You get thirsty half as fast for a while"}
			for other: String in FLAVOURS:
				if not String(FLAVOURS[other][2]).is_empty():
					list["cone_%s.%s" % [id, other]] = {"name": ("Double %s cone" % word) if other == id else "%s and %s cone" % [_big(word), FLAVOURS[other][0]], "food": 14, "drink": 16, "treat": true,
						"worth": WORTH.cone2, "buff": COOL, "buff_seconds": COOL_SECONDS, "about": "Cold. You get thirsty half as fast for 3 min"}


static func _big(word: String) -> String:
	return word.left(1).to_upper() + word.substr(1)


# ------------------------------------------------------------------ what a treat is

static func treat(item: Variant) -> bool:
	return item is String and Items.LIST.has(item) and Items.LIST[item].has("treat")


## "juice", "warm" or "cone", "" for anything else.
static func kind_of(item: String) -> String:
	return item.get_slice("_", 0) if treat(item) else ""


## The flavours in it, the lowest scoop first.
static func parts(item: String) -> PackedStringArray:
	return item.substr(item.find("_") + 1).split(".")


static func price(item: String) -> int:
	var kind := kind_of(item)
	return int(PRICE["cone%d" % parts(item).size() if kind == "cone" else kind]) if not kind.is_empty() else 0


## Is this what they asked for? Which scoop is on top doesn't matter to anybody.
static func same(a: String, b: String) -> bool:
	if a == b:
		return true
	if kind_of(a) != "cone" or kind_of(b) != "cone":
		return false
	var x := parts(a)
	var y := parts(b)
	x.sort()
	y.sort()
	return x == y


## The flavour an ingredient gives, "" when it doesn't go in here. Any honey is honey.
static func flavour(item: String) -> String:
	var id := Honey.plain(item)
	return id if FLAVOURS.has(id) else ""


static func juicy(id: String) -> bool:
	return FLAVOURS.has(id) and not String(FLAVOURS[id][1]).is_empty()


static func creamy(id: String) -> bool:
	return FLAVOURS.has(id) and not String(FLAVOURS[id][2]).is_empty()


static func juice_color(id: String) -> Color:
	return Color(FLAVOURS[id][1])


static func ice_color(id: String) -> Color:
	return Color(FLAVOURS[id][2])


static func bits_color(id: String) -> Color:
	return Color(FLAVOURS[id][3])


static func word(id: String) -> String:
	return FLAVOURS[id][0]


## "a cherry juice", "an apple cone", "a cherry and honey cone".
static func one(item: String) -> String:
	var name_ := Items.name_of(item).to_lower()
	return ("an " if name_[0] in "aeiou" else "a ") + name_


# ------------------------------------------------------------------ what's in the counter

## {fruit, whole, glasses}
static func press(p: Base.Piece) -> Dictionary:
	return p.data.get("press", {"fruit": "", "whole": 0, "glasses": 0})


## [{id, n}, {id, n}]
static func tubs(p: Base.Piece) -> Array:
	return p.data.get("tubs", [{"id": "", "n": 0}, {"id": "", "n": 0}])


static func empty(p: Base.Piece) -> bool:
	var pr := press(p)
	return int(pr.whole) + int(pr.glasses) <= 0 and tubs(p).all(func(t: Dictionary) -> bool: return int(t.n) <= 0)


## What a swimmer could ask for right now: juice as long as there's fruit for it, cones of what's in the tubs.
static func menu(p: Base.Piece, warm := false) -> Array[String]:
	var out: Array[String] = []
	var pr := press(p)
	if int(pr.whole) + int(pr.glasses) > 0:
		out.append(("warm_" if warm else "juice_") + str(pr.fruit))
	var full: Array = tubs(p).filter(func(t: Dictionary) -> bool: return int(t.n) > 0)
	for t: Dictionary in full:
		out.append("cone_" + str(t.id))
		if int(t.n) > 1:
			out.append("cone_%s.%s" % [t.id, t.id])
	if full.size() == 2 and full[0].id != full[1].id:
		out.append("cone_%s.%s" % [full[0].id, full[1].id])
		out.append("cone_%s.%s" % [full[1].id, full[0].id])
	return out


## What comes back when somebody takes the counter down: whole fruit, and the rest in glasses and cones.
static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	var pr := press(p)
	if int(pr.whole) > 0:
		cost[pr.fruit] = int(cost.get(pr.fruit, 0)) + int(pr.whole)
	if int(pr.glasses) > 0:
		cost["juice_" + str(pr.fruit)] = int(pr.glasses)
	for t: Dictionary in tubs(p):
		if int(t.n) > 0:
			cost["cone_" + str(t.id)] = int(cost.get("cone_" + str(t.id), 0)) + int(t.n)


## Only what belongs there, whatever an old or a strange save says.
static func tidy(data: Dictionary) -> void:
	var pr: Variant = data.get("press")
	if pr is Dictionary:
		if not juicy(str(pr.get("fruit", ""))):
			data.erase("press")
		else:
			data.press = {"fruit": str(pr.fruit), "whole": clampi(int(pr.get("whole", 0)), 0, WHOLE_MOST), "glasses": clampi(int(pr.get("glasses", 0)), 0, JAR)}
			if pr.has("at"):
				data.press["at"] = pr.at
	elif pr != null:
		data.erase("press")
	var list: Variant = data.get("tubs")
	if list is Array and list.size() == TUBS:
		for i in TUBS:
			var t: Variant = list[i]
			if not (t is Dictionary) or not creamy(str(t.get("id", ""))):
				list[i] = {"id": "", "n": 0}
			else:
				t["n"] = clampi(int(t.get("n", 0)), 0, TUB)
	elif list != null:
		data.erase("tubs")
