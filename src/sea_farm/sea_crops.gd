class_name SeaCrops
## What grows in beds on the sea floor. It's the garden: the same six places, keys, weeds,
## compost and stars. Noodle kelp likes sunny water, pearl barley likes the dark and sea
## grapes grow anywhere. In the wrong water a plant droops and takes longer, no more.

const BED := "reef_planter"
const HAPPY := 1.1                # how fast it grows where it likes it
const DROOPY := 0.4               # and where it doesn't

const CROPS := {
	"sea_grapes": {"name": "Sea grapes", "days": 0.36, "wet": true, "sea": "any", "gives": {"sea_grapes": 5}},
	"noodle_kelp": {"name": "Noodle kelp", "days": 0.42, "wet": true, "sea": "sun", "cuts": 3, "gives": {"noodle_kelp": 4}},
	"pearl_barley": {"name": "Pearl barley", "days": 0.52, "wet": true, "sea": "dark", "gives": {"pearl_barley": 5}},
}
const ITEMS := {
	"sea_grapes": {"name": "Sea grapes", "food": 5, "drink": 9},
	"noodle_kelp": {"name": "Noodle kelp", "food": 6, "about": "Hold it over a fire to make noodles"},
	"pearl_barley": {"name": "Pearl barley", "food": 4},
	"seed_sea_grapes": {"name": "Sea grape seeds", "crop": "sea_grapes", "idea": "sea_beds", "shop": "For the sea floor, grows anywhere", "about": "Plant them in a bed on the sea floor"},
	"seed_noodle_kelp": {"name": "Noodle kelp seeds", "crop": "noodle_kelp", "idea": "sea_beds", "shop": "For the sea floor, likes sun", "about": "Plant them in a bed on the sea floor, in sunny water"},
	"seed_pearl_barley": {"name": "Pearl barley seeds", "crop": "pearl_barley", "about": "Plant them in a bed on the sea floor, in dark water"},
}
const PRICES := {"seed_sea_grapes": 10, "seed_noodle_kelp": 12}
## Pearl barley grows wild where it's dark. Taking some gives you a start.
const WILD_BARLEY := "wild_barley"
const WILD := {"name": "Wild pearl barley", "tool": "", "hp": 1, "gives": {"seed_pearl_barley": 2, "pearl_barley": 1}, "again": 620.0, "reach": 3.2, "tall": 0.45, "range": 80.0}


## Called while Items builds its lists, before the kitchen makes cuts of everything.
static func install(list: Dictionary, crops: Dictionary, prices: Dictionary) -> void:
	list.merge(ITEMS)
	crops.merge(CROPS.duplicate(true))
	prices.merge(PRICES)


static func is_sea(crop: Dictionary) -> bool:
	return crop.has("sea")


static func in_bed(d: Dictionary) -> bool:
	for plot: Dictionary in d.get("plots", []):
		if CROPS.has(plot.get("crop", "")):
			return true
	return false


## A bed in the sea that takes compost and gets weeds: ours, or an old one with our crops.
static func tended(p: Base.Piece) -> bool:
	return p.kind == BED or in_bed(p.data)


static func happy(id: String, sun: bool) -> bool:
	var likes: String = Items.CROPS.get(id, {}).get("sea", "any")
	return likes == "any" or (likes == "sun") == sun


## Does this plant hang its head? For the look of it.
static func droops(base: Base, p: Base.Piece, plot: Dictionary) -> bool:
	return CROPS.has(plot.get("crop", "")) and base.is_wet(p.pos + Garden.WET_OFFSET) and not happy(plot.crop, SeaPlaces.sunny(base, p))


## How fast a plant grows in this bed today, and the care that goes into its stars.
static func growth(d: Dictionary, plot: Dictionary, sun: bool) -> Vector2:
	var weeds := 0
	for other: Dictionary in d.plots:
		weeds += int(other.get("weed", false))
	var tidy := maxf(0.44, 1.0 - weeds * 0.10)
	var rich: bool = d.get("rich", 0) > 0
	var weedy: bool = plot.get("weed", false)
	var glad := happy(plot.crop, sun)
	return Vector2((HAPPY if glad else DROOPY) * tidy * (1.14 if rich else 1.0) * (0.8 if weedy else 1.0),
		(0.58 if glad else 0.0) + (0.28 if rich else 0.0) + (0.0 if weedy else 0.15 * tidy))


## "happy here", or what it likes better.
static func word(id: String, sun: bool) -> String:
	return "happy here" if happy(id, sun) else ("likes sunny water" if not sun else "likes dark water")


## Before you plant, only when it won't be happy.
static func note(base: Base, p: Base.Piece, id: String) -> String:
	if not CROPS.has(id) or not base.is_wet(p.pos + Garden.WET_OFFSET) or happy(id, SeaPlaces.sunny(base, p)):
		return ""
	return "\nIt %s. Here it grows slowly" % word(id, SeaPlaces.sunny(base, p))


## Little patches in the dark, after everything the map and the deep already have, from
## their own seed: kind, x, z, turn, size.
static func wild(terrain: Terrain, rocks: Array[Transform3D]) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2204
	var out: Array = []
	var taken := PackedVector2Array()
	for zone: Array in [["Lantern Trench", 9], ["Coral Steps", 6], ["Ferry Flats", 6]]:
		var rect := SeaMap.zone_rect(zone[0])
		var left: int = zone[1]
		for attempt in 400:
			if left <= 0:
				break
			var at := Vector2(rect[1] + rng.randf_range(-1.0, 1.0) * rect[3], rect[2] + rng.randf_range(-1.0, 1.0) * rect[4])
			var y := terrain.height(at.x, at.y)
			if y > -25.0 or y < -58.0 or terrain.slope(at.x, at.y) > 0.6 or terrain.is_cut(at.x, at.y) or DeepData._near(taken, at, 14.0) or DeepData.in_rock(rocks, at, 0.6):
				continue
			taken.append(at)
			left -= 1
			for i in 2:
				var beside := at + Vector2.from_angle(rng.randf() * TAU) * (1.1 * i)
				out.append([WILD_BARLEY, beside.x, beside.y, rng.randf() * TAU, rng.randf_range(0.9, 1.2)])
	return out
