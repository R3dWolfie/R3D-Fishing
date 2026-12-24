class_name StockData
## How a restaurant gets its food when nobody has time to fetch it: a neighbour with a rod, the
## market boat in the morning, and a board that says what the kitchen is short of. All of it is
## extra. Somebody who grills one fish for one guest never has to see any of this.

const BOARD := "cafe_wanted"
const ROD := "helper_rod"
const LONG_ROD := "helper_rod_long"
const RODS := [ROD, LONG_ROD]
const SPICE := "sunset_spice"
const JOB := "fish"
const LANES := ["market", "wanted"]

const PIECES := {
	"cafe_wanted": {"name": "Wanted board", "tab": "Home", "slot": "free", "cost": {"plank": 4, "fibre": 4}, "size": Vector3(1.34, 1.98, 0.46), "dry": true,
		"about": "Shows what your kitchen needs. Whoever brings it is paid from the till"},
}
const ITEMS := {
	"helper_rod": {"name": "Little rod", "hold": true, "about": "Hold it out to a neighbour and they fish for your restaurant"},
	"helper_rod_long": {"name": "Long rod", "hold": true, "about": "Reaches deeper fish. Hold it out to a neighbour who fishes for you, or to a new one"},
	"sunset_spice": {"name": "Sunset spice", "hold": true, "about": "Only from the market boat. A pinch over plates on the pass, and guests love them a heart more"},
}
## Appended after every other recipe, so older recipe numbers keep their meaning.
const RECIPES := [
	{"at": "workbench", "gives": "helper_rod", "cost": {"wood": 2, "rope": 1}},
	{"at": "workbench", "gives": "helper_rod_long", "cost": {"plank": 2, "copper": 3, "rope": 2}},
]

# ------------------------------------------------------------------ somebody who fishes for you

## What each rod can do: metres of line, the dearest kind it lands, and room in the bucket.
const REACH := {"helper_rod": 8.0, "helper_rod_long": 22.0}
const DEAREST := {"helper_rod": 24.0, "helper_rod_long": 52.0}      # at the shop, for the biggest of its kind
const BUCKET := {"helper_rod": 4, "helper_rod_long": 5}
const BITE := 74.0                 # seconds for one fish, about. A player is ten times as quick
const BITE_LEVEL := 0.07           # less for every level
const BITE_SPREAD := 0.28
const WALK := 46.0                 # how far from the sign they go to fish
const PACK_UP := 0.765             # share of the day: the bucket goes home before the lights are out
const ANGLERS := ["pike", "reed", "brine"]      # who has always been good at this

# ------------------------------------------------------------------ the market boat

const COMES := 0.045
const NOON := 0.335
const AFTER := 8                   # guests a place has had before the market boat comes
const DAY_OFF := 6                 # one morning in so many there's no market boat
const GOODS := 6
const ROW := 2.7
const MARKET_REACH := 4.7
const MARKET_TOP := 30             # nothing dearer than this at the shop: deep fish are yours to catch
const SPICE_PRICE := 9
const SPICE_HEARTS := 0.9

# ------------------------------------------------------------------ the wanted board

const NOTES := 4
const NOTE_MOST := 6
const PIN_MOST := 9
const PIN_FIRST := 3
const PAYS := 0.5                  # on top of what the shop would give
const PAYS_MOST := 12              # but never so much that the dish earns nothing for the cook
const LEAST := 4
const FUEL_PAY := 2
const TELL_GAP := 240.0            # seconds between two lines at the side of the screen
const PORTIONS := 3                # of every dish on the menu a kitchen likes to have in the house

const MANY := {"tomato": "tomatoes", "potato": "potatoes", "radish": "radishes"}
## Nobody counts these.
const SOME := ["honey", "sea salt", "sweetcorn", "kale", "flour", "chocolate", "kettle mint", "wood", "charcoal", "pearl barley", "roe", "sea grapes", "noodle kelp"]


## What the board pays for one, and what the market boat asks. The boat is always a coin dearer, so
## carrying things from one to the other earns nothing.
static func pay(id: String) -> int:
	if Cookbook.FUEL.has(id):
		return FUEL_PAY
	var worth := CafeMenu.value_of(id)
	return maxi(LEAST, worth + mini(ceili(worth * PAYS), PAYS_MOST))


static func market_price(id: String) -> int:
	return SPICE_PRICE if id == SPICE else pay(id) + 1


## One of a thing in the middle of a sentence.
static func name_of(id: String) -> String:
	return "any fish" if id == Baking.ANY_FISH else Cookbook.name_of(id).to_lower()


## "3 crabs", "a lemon", "some honey".
static func count_words(id: String, n: int) -> String:
	var one := name_of(id)
	if id == Baking.ANY_FISH:
		return "%d fish of any kind" % n if n > 1 else "any fish"
	if one in SOME or one.ends_with("honey"):
		return "some " + one
	if n <= 1:
		return one if one.ends_with("s") else ("an " if one[0] in "aeiou" else "a ") + one
	if MANY.has(one):
		return "%d %s" % [n, MANY[one]]
	if one.ends_with("s") or one.ends_with("fish"):
		return "%d %s" % [n, one]
	return "%d %s" % [n, one.left(-1) + "ies" if one.ends_with("y") else one + "s"]


## "mussels", "mussels and lemon", "mussels, lemon and more".
static func list_words(ids: Array) -> String:
	if ids.is_empty():
		return ""
	if ids.size() == 1:
		return name_of(ids[0])
	if ids.size() == 2:
		return "%s and %s" % [name_of(ids[0]), name_of(ids[1])]
	return "%s, %s and more" % [name_of(ids[0]), name_of(ids[1])]


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)


# ------------------------------------------------------------------ what people say

## About things, wanting something, a little wrong. Nothing wise and no clever end. What Basil on
## the market boat says is in stock_basil.gd.
const YES := "A rod. Do I get a bucket too?"
const YES_LONG := "It's longer. Here's the old one."
const TALENT := "Good. I already have the coat."
const NO_SPOT := "I can't find a place by the water."
const NO_POOL := "I'd need a pool in the floor to fish."
const NO_BOX := "I've got fish and no icebox."
const FULL_BOX := "The icebox is full. I pushed, too."
const GONE_SPOT := "I was sitting on that."
const CAUGHT := ["Look at this one. It bit my sleeve.", "I think it's the same one as before.", "This one has a good tail. Want to see?", "Can you hold this? No, I've got it."]
const CAUGHT_FIRST := "My first one today. Look."
const WANTED_ONE := "This is one from the board."
const DELIVERED := ["They're in the icebox. Left side.", "The bucket smells. Is there a cloth?", "That's all of them. I counted twice."]
## Two people fishing side by side: one says the first line, the other answers.
const CHATTER := [
	["Anything?", "No. Can I have your bucket?"],
	["Is that my float or yours?", "Mine's the red one."],
	["Did you bring sandwiches?", "One. It's cheese."],
	["Move over a bit.", "I can't. There's a nail."],
	["My foot's wet.", "Mine too. The left one."],
]
