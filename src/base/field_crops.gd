class_name FieldCrops
## Bed crops that each love one season: quick radishes in spring, tall sweetcorn in
## summer and kale that keeps growing in the cold. The pace comes through Seasons.crop_pace.

const LOVED_PACE := 1.3
## Which season each crop loves, the same numbers as Seasons (spring 0 ... winter 3).
## Pumpkins were already here; they get autumn so every season has a favourite.
const LOVES := {"radish": Seasons.SPRING, "sweetcorn": Seasons.SUMMER, "pumpkin": Seasons.AUTUMN, "kale": Seasons.WINTER}
## These sulk outside in winter like tomatoes do.
const COLD_SHY := ["sweetcorn", "pumpkin"]
const PRODUCE := ["sweetcorn", "radish", "kale"]
const ITEMS := {
	"sweetcorn": {"name": "Sweetcorn", "food": 9, "drink": 3},
	"radish": {"name": "Radishes", "food": 5, "drink": 2},
	"kale": {"name": "Kale", "food": 6},
	"seed_sweetcorn": {"name": "Sweetcorn seeds", "crop": "sweetcorn", "shop": "Loves summer, grows tall", "about": "Grows fastest in summer"},
	"seed_radish": {"name": "Radish seeds", "crop": "radish", "shop": "Loves spring, very quick", "about": "Grows fastest in spring"},
	"seed_kale": {"name": "Kale seeds", "crop": "kale", "shop": "Loves winter, grows in the cold", "about": "Grows fastest in winter, even outside"},
}
const CROPS := {
	"sweetcorn": {"name": "Sweetcorn", "days": 0.72, "gives": {"sweetcorn": 4, "seed_sweetcorn": 1}},
	"radish": {"name": "Radish", "days": 0.22, "gives": {"radish": 6, "seed_radish": 1}},
	"kale": {"name": "Kale", "days": 0.5, "gives": {"kale": 5, "seed_kale": 1}},
}
const PRICES := {"seed_sweetcorn": 18, "seed_radish": 9, "seed_kale": 14}


static func install(list: Dictionary, crops: Dictionary, prices: Dictionary) -> void:
	list.merge(ITEMS)
	if list.has("seed_pumpkin"):
		list.seed_pumpkin["shop"] = "Loves autumn"
	crops.merge(CROPS.duplicate(true))
	prices.merge(PRICES)


## How fast one of these grows in a season. `outside` means no roof or skylight.
static func pace(crop: String, season: int, outside: bool) -> float:
	if season == LOVES[crop]:
		return LOVED_PACE
	if season == Seasons.WINTER and outside:
		return Seasons.WINTER_PACE if crop in COLD_SHY else Seasons.WINTER_HARDY_PACE
	return 1.0


## A few words about the season for a growing crop, "" when nothing is special.
static func season_word(crop: String, pace_now: float) -> String:
	if pace_now < 0.99:
		return "waiting for warmer days"
	if LOVES.has(crop):
		var season: String = Seasons.NAMES[LOVES[crop]]
		return "loving the %s" % season if pace_now > 1.01 else "loves %s" % season
	return ""
