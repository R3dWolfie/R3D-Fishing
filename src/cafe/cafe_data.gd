class_name CafeData
## Your own restaurant: its pieces, the things you hand to people who help, and the numbers
## worth tuning. A restaurant is a sign, a table with a seat, and something you cooked. All the
## rest comes later, one thing for every shell, and none of it is needed.

const SIGN := "cafe_sign"
const BOARD := "cafe_board"
const PASS := "cafe_pass"
const ICEBOX := "cafe_icebox"
const LANTERN := "cafe_lantern"
const TANK := "cafe_tank"
const KINDS := [SIGN, BOARD, PASS, ICEBOX, LANTERN, TANK, StockData.BOARD] + CafeBelt.KINDS + LivelyData.KINDS

const TRAY := "cafe_tray"
const CLOTH := "cafe_cloth"
const BELL := "cafe_bell"

const PIECES := {
	"cafe_sign": {"name": "Restaurant sign", "tab": "Home", "slot": "free", "cost": {"plank": 4}, "size": Vector3(1.30, 2.02, 0.44), "dry": true,
		"about": "Put it by a table, ashore or on the Willow. It says what to do next"},
	"cafe_board": {"name": "Menu board", "tab": "Home", "slot": "free", "cost": {"plank": 3, "stone": 2}, "size": Vector3(1.22, 1.72, 0.66), "dry": true,
		"about": "Your own menu, with prices and names. Hold a dish up to it"},
	"cafe_pass": {"name": "Pass", "tab": "Home", "slot": "free", "cost": {"plank": 6, "copper": 3, "stone": 2}, "size": Vector3(2.24, 1.62, 0.92), "dry": true,
		"about": "Finished plates stay warm on it, and it has a till"},
	"long_stove": {"name": "Long stove", "tab": "Home", "slot": "free", "cost": {"stone": 18, "copper": 5, "glass": 1}, "size": Vector3(2.96, 1.40, 1.36), "dry": true,
		"about": "Two pans and two pots over one fire, for a busy kitchen or two cooks"},
	"cafe_icebox": {"name": "Icebox", "tab": "Home", "slot": "free", "cost": {"plank": 6, "copper": 2, "glass": 1}, "size": Vector3(1.24, 1.24, 0.84), "store": true, "dry": true,
		"about": "Keeps fish and everything else a kitchen needs. A cook within 14 m takes from it"},
	"cafe_lantern": {"name": "Fish lantern", "tab": "Home", "slot": "free", "cost": {"plank": 2, "fibre": 3, "glass": 1}, "size": Vector3(0.62, 2.10, 0.62), "dry": true,
		"light": {"height": 1.58, "color": "ffc27a", "reach": 8.5, "energy": 1.5},
		"about": "A paper fish with a light in its belly. It turns in the air"},
	"cafe_tank": {"name": "Pearl tank", "tab": "Home", "slot": "free", "cost": {"glass": 6, "copper": 3, "sand": 3, "crystal": 1}, "size": Vector3(1.72, 1.86, 1.02), "dry": true,
		"light": {"height": 1.2, "color": "bfeaff", "reach": 5.5, "energy": 1.1},
		"about": "Snails, a sleepy crab and two pearls. They work here. Nobody in the tank is on the menu"},
}
## Earned by the restaurant: kind -> shells. Until then the hammer doesn't show them.
const EARNED := {"cafe_pass": 1, "cafe_board": 2, CafeShow.KIND: CafeShow.SHELLS, "cafe_lantern": 3, "cafe_tank": 5, CafeBelt.KIND: 3, CafeBelt.LONG: 3}

const IDEAS := {
	"cafe": {"name": "A restaurant", "price": 60, "branch": "Home", "card": Vector2i(2, 3), "pieces": ["cafe_sign"],
		"about": "Guests come by boat to eat what you cook", "tip": "Put the restaurant sign by a table. It says what to do next"},
	"cafe_help": {"name": "Helping paws", "price": 240, "needs": "cafe", "branch": "Home", "card": Vector2i(3, 3), "pieces": ["cafe_icebox", "long_stove", "cafe_wanted"], "recipes": ["cafe_tray", "cafe_cloth", "cafe_bell", "helper_rod", "helper_rod_long"],
		"about": "Neighbours can work in your restaurant", "tip": "Make a serving tray and hold it out to a neighbour who lives with you"},
}

const ITEMS := {
	"cafe_tray": {"name": "Serving tray", "hold": true, "about": "Carries several plates from the pass. Hold it out to a neighbour and they serve for you"},
	"cafe_cloth": {"name": "Dish cloth", "hold": true, "about": "Clears a whole table at once. Hold it out to a neighbour and they clear for you"},
	"cafe_bell": {"name": "Hand bell", "hold": true, "about": "Ring it by an open restaurant to call a boat over. Hold it out to a neighbour and they greet for you"},
}
## Appended after every other recipe, so older recipe numbers keep their meaning.
const RECIPES := [
	{"at": "workbench", "gives": "cafe_tray", "cost": {"plank": 1, "copper": 1}},
	{"at": "workbench", "gives": "cafe_cloth", "cost": {"fibre": 4}},
	{"at": "workbench", "gives": "cafe_bell", "cost": {"copper": 2, "plank": 1}},
]

## Kept with the player: money received per world, plates served, and what stands on the tray.
const FIELDS := ["cafe_paid", "cafe_served", "cafe_tray"]

const REACH := 24.0                 # how far from its sign a restaurant goes
const HIGH := 6.0                   # and up or down
const ROOMY := 7.5                  # where no wall ends it, guests sit up to here from the sign, until somebody paints it
const HALL := 18.0                  # the far corner of a walled room may be this far from its sign
const FLOOR := 1.3                  # this far over or under a square still counts as on it
const TILES := 200                  # squares somebody can paint
const BY_DOOR := 4.5                # a sign this near a door may stand for the room behind it
const NAME_MOST := 26
const DISH_MOST := 28
const LANES := ["pass", "guest", "gift", "trim", "hire", "slab", CafeBelt.LANE] + StockData.LANES + ScoopData.LANES + PrintShopData.LANES + LivelyData.LANES

## Hearts it takes for each shell. The first guest always brings the first one.
const SHELLS := [0, 1, 20, 90, 240, 460]
const LINES := [3, 3, 4, 5, 6, 7]             # dishes on the menu at each number of shells
const AT_ONCE := [2, 2, 3, 4, 6, 7]           # guests at the same time
const WORLD_MOST := 20                        # guests in the whole world
## Every shell brings one thing. For the sign, and for the moment it's there.
const NEXT := ["a pass that keeps plates warm", "a menu board and a little stage", "bigger boats and a nutshell belt", "full moon dinners", "a pearl tank"]
const STEP_WORDS := [
	"",
	"Now you can build the pass. It keeps plates warm",
	"Now you can build the menu board, and a little stage to play on",
	"Bigger boats come now. You can build a nutshell belt and lanterns",
	"Full moon dinners now, every seventh evening. More guests come, and they pay more",
	"Now you can build the pearl tank. Nobody in it is on the menu",
]

const GAP := 30.0                   # seconds between guests of a new place at a fair price
const PLATES := 6                   # places on the pass
const STACK := 4                    # of the same dish by the same cook
const PRICE := [0.8, 1.0, 1.2]
const PRICE_PULL := [0.78, 1.0, 1.55] # what each does to the time between guests
const TIPS := [0.0, 0.0, 0.05, 0.10, 0.17, 0.26]    # of the price, by hearts

const OPENS := 0.03                 # share of the day: guests come between these
const LAST_BOAT := 0.70
const LIGHTS_OUT := 0.80            # and everybody has gone home by now
const LAMP_LATER := 0.15            # while the lighthouse burns, all of it goes on for this much longer

## A sprig, slice or flower that goes on a plate before it's served.
const TRIMS := ["lemon", "kale", "cherry", "radish", "sea_salt", "daisy", "poppy", "tulip", "sunflower", "bluebell", "lavender",
	"peachbloom", "plum_bell", "honey_spire", "glowcap", "kettle_mint", "sea_grape", "sea_berry", StockData.SPICE]


## The last boat of the day, and when the last helper goes home. The light keeps the bay awake.
static func last_boat(world: World) -> float:
	return LAST_BOAT + (LAMP_LATER if ShopDay.burning(world) else 0.0)


static func lights_out(world: World) -> float:
	return LIGHTS_OUT + (LAMP_LATER if ShopDay.burning(world) else 0.0)


## Only whole numbers for worlds with a name.
static func tidy_paid(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for key: Variant in raw:
			var n: Variant = raw[key]
			if key is String and key.length() <= 64 and (n is int or n is float) and is_finite(float(n)) and n > 0:
				out[key] = int(n)
	return out


static func shells_for(hearts: float) -> int:
	var n := 0
	for i in range(1, SHELLS.size()):
		if hearts >= float(SHELLS[i]):
			n = i
	return n


## Written on a sign or a board: one line, the length the sign holds.
static func tidy_name(words: Variant, most: int) -> String:
	if words is not String:
		return ""
	return String(words).replace("\n", " ").replace("\t", " ").strip_edges().left(most)
