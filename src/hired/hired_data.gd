class_name HiredData
extends RefCounted
## People who gather for a chest: what they can bring, what it costs, and the bunk bed they sleep in.

const IDEA := "hired_hands"
const BUNK := "bunk_bed"
const CHESTS := ["chest", "parts_shelf"]

const PIECES := {
	BUNK: {"name": "Bunk bed", "tab": "Home", "slot": "free", "cost": {"plank": 9, "fibre": 12, "rope": 1}, "size": Vector3(1.26, 2.44, 2.24), "dry": true,
		"about": "Two people who work for you sleep here at night. Without one they row home"},
}
const IDEAS := {
	IDEA: {"name": "Hired hands", "about": "Neighbours gather what you need and put it in a chest", "price": 1800, "branch": "Big plans", "card": Vector2i(0, 0), "pieces": [BUNK],
		"tip": "Open a chest and press Workers bring. A bunk bed nearby gives them a place to sleep"},
}

## What a chest can ask for. `land` are the things in the world that give it, `load` is what somebody
## carries home from ashore, `sea` what they bring from a trip in their boat, `out` how long that takes.
const BRINGS := {
	"wood": {"land": ["palm", "pine", "driftwood"], "load": 12, "sea": 16, "out": 45.0, "wage": 15},
	"stone": {"land": ["boulder", "pebble"], "load": 12, "sea": 16, "out": 45.0, "wage": 15},
	"fibre": {"land": ["tuft"], "load": 12, "sea": 16, "out": 45.0, "wage": 15},
	"sand": {"land": ["sandpile"], "load": 12, "sea": 18, "out": 45.0, "wage": 15},
	"copper_ore": {"land": ["copper"], "load": 8, "sea": 8, "out": 60.0, "wage": 30},
	"scrap": {"land": ["scrap"], "load": 4, "sea": 4, "out": 75.0, "wage": 30},
	"crystal": {"land": ["crystal"], "load": 4, "sea": 4, "out": 75.0, "wage": 30},
}
const MOST := 3                    # sorts for one chest
const DAYS := [1, 3, 7]            # to pay ahead
const TIN := 420                   # and so much at most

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
const WHY := {"pay": "%s waits to be paid", "full": "%s can't put more in, it's full", "way": "%s can't get out from here", "gone": "Whoever worked here moved away"}


static func wage(want: Array) -> int:
	var most := 0
	for item: Variant in want:
		most = maxi(most, int(BRINGS.get(item, {}).get("wage", 0)))
	return most


static func days(row: Dictionary) -> int:
	return int(row.get("pay", 0)) / maxi(1, wage(row.get("want", [])))


## Only what exists, each once, three at most.
static func tidy_want(raw: Variant) -> Array:
	var out := []
	if raw is Array:
		for item: Variant in raw.slice(0, 16):
			if item is String and BRINGS.has(item) and not item in out and out.size() < MOST:
				out.append(item)
	return out


static func list(want: Array) -> String:
	var names := want.map(func(item: String) -> String: return Items.name_of(item).to_lower())
	return names[0] if names.size() == 1 else (", ".join(names.slice(0, -1)) + " and " + str(names[-1]) if names.size() > 1 else "nothing")


static func row_of(p: Base.Piece) -> Dictionary:
	return p.data.get("hired", {}) if p != null else {}


## The line under a chest's own words.
static func words(p: Base.Piece) -> String:
	var row := row_of(p)
	if row.is_empty():
		return ""
	var name_ := CafePeople.name_of(row.who) if int(row.home) > 0 else ""
	if not String(row.why).is_empty():
		var why: String = WHY.get(row.why, "")
		return "\n" + (why % name_ if why.contains("%s") else why)
	var left := days(row)
	return "\n%s brings %s  ·  %s" % [name_, list(row.want), "last day paid" if left == 0 else "%d more day%s paid" % [left, "" if left == 1 else "s"]]
