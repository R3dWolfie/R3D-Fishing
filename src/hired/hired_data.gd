class_name HiredData
extends RefCounted
## People who gather for a chest: what they can bring, what it costs, and the bunk bed they sleep in.

const FISH := "fish"
const IDEA := "hired_hands"
const BUNK := "bunk_bed"
const CHESTS := ["chest", "parts_shelf"]

const PIECES := {
	BUNK: {"name": "Bunk bed", "tab": "Home", "slot": "free", "cost": {"plank": 9, "fibre": 12, "rope": 1}, "size": Vector3(1.26, 2.44, 2.24), "dry": true,
		"about": "Two people who work for you sleep here at night. Without one they row home"},
}
const IDEAS := {
	IDEA: {"name": "Hired hands", "about": "Neighbours gather what you need, or fish, and put it in a chest", "price": 1800, "branch": "Big plans", "card": Vector2i(0, 0), "pieces": [BUNK],
		"tip": "Open a chest and press Workers bring. A bunk bed nearby gives them a place to sleep"},
}

## What a chest can ask for. `land` are the things in the world that give it, `load` is what somebody
## carries home from ashore, `sea` what they bring from a trip in their boat, `out` how long that takes.
## "fish" is whatever the kitchen likes best of what bites, cleaned.
const BRINGS := {
	"wood": {"land": ["palm", "pine", "driftwood"], "load": 12, "sea": 16, "out": 45.0, "wage": 40},
	"stone": {"land": ["boulder", "pebble"], "load": 12, "sea": 16, "out": 45.0, "wage": 40},
	"fibre": {"land": ["tuft"], "load": 12, "sea": 16, "out": 45.0, "wage": 40},
	"sand": {"land": ["sandpile"], "load": 12, "sea": 18, "out": 45.0, "wage": 40},
	"copper_ore": {"land": ["copper"], "load": 8, "sea": 8, "out": 60.0, "wage": 80},
	"scrap": {"land": ["scrap"], "load": 4, "sea": 4, "out": 75.0, "wage": 80},
	"crystal": {"land": ["crystal"], "load": 4, "sea": 4, "out": 75.0, "wage": 80},
	FISH: {"land": [], "load": 5, "sea": 5, "out": 52.0, "wage": 120},
}
const FISH_DEEP := 24.0            # metres of line
const FISH_DEAREST := 52.0         # nothing dearer at the shop than this: those are yours to catch
const FISH_MOST := 40              # cleaned fish in one chest. After that they wait
const MOST := 3                    # sorts for one chest
const DAYS := [1, 3, 7]            # to pay ahead
const TIN := 840                   # and so much at most

const FROM := 0.04                 # they work between these parts of the day
const UNTIL := 0.66
const LAST_TRIP := 0.55            # nobody rows out after this
const COMMUTE := 70.0
const AROUND := 60.0               # how far from the chest they look ashore
const HIT := 1.9                   # seconds between two swings
const PICK_UP := 2.2               # for what needs no tool
const POUR := 1.5
const BUNK_REACH := 70.0

const YES := ["Yes. I'll start with the %s.", "I can do that. Where does the %s go? Ah, here.", "All right. I like getting %s."]
const FULL := "The chest is full."
const TIRED := ["That's it for today.", "I'm going to bed.", "Good night. My arms are heavy."]
const LET_GO := "All right. Thanks for the work."
## Under the chest's name, and in its window.
const WHY := {"pay": "%s waits to be paid", "full": "%s can't put more in, it's full", "enough": "%s waits, there's fish enough in here", "way": "%s can't get out from here", "gone": "Whoever worked here moved away"}


static func wage(want: Array) -> int:
	var most := 0
	for item: Variant in want:
		most = maxi(most, PrintShopData.WAGE if item is String and item == PrintShopData.JOB else int(BRINGS.get(item, {}).get("wage", 0)))
	return most


static func days(row: Dictionary) -> int:
	return int(row.get("pay", 0)) / maxi(1, wage(row.get("want", [])))


static func name_of(item: String) -> String:
	return "Fish" if item == FISH else Items.name_of(item)


## What a thing in the sack or the chest was asked for as: a cleaned sprat is fish.
static func sort_of(item: String) -> String:
	return FISH if is_fish(item) else item


static func is_fish(item: String) -> bool:
	return item.begins_with("chopped_") and String(Items.LIST.get(item, {}).get("ingredient", "")).begins_with("catch:")


## How much of something a chest was asked for is in it.
static func count(items: Dictionary, sort: String) -> int:
	if sort != FISH:
		return int(items.get(sort, 0))
	var n := 0
	for item: String in items:
		n += int(items[item]) if is_fish(item) else 0
	return n


## Only what exists, each once, three at most.
static func tidy_want(raw: Variant) -> Array:
	var out := []
	if raw is Array:
		for item: Variant in raw.slice(0, 16):
			if item is String and BRINGS.has(item) and not item in out and out.size() < MOST:
				out.append(item)
	return out


static func list(want: Array) -> String:
	var names := want.map(func(item: String) -> String: return name_of(item).to_lower())
	return names[0] if names.size() == 1 else (", ".join(names.slice(0, -1)) + " and " + str(names[-1]) if names.size() > 1 else "nothing")


static func row_of(p: Base.Piece) -> Dictionary:
	return p.data.get("hired", {}) if p != null else {}


## The line under a chest's own words.
static func words(p: Base.Piece) -> String:
	var row := row_of(p)
	var room := "\nThe restaurant takes from here" if p != null and p.data.get("kitchen", false) else ""
	if row.is_empty():
		return room
	var name_ := CafePeople.name_of(row.who) if int(row.home) > 0 else ""
	if not String(row.why).is_empty():
		var why: String = WHY.get(row.why, "")
		return room + "\n" + (why % name_ if why.contains("%s") else why)
	var left := days(row)
	return room + "\n%s brings %s  ·  %s" % [name_, list(row.want), "last day paid" if left == 0 else "%d more day%s paid" % [left, "" if left == 1 else "s"]]
