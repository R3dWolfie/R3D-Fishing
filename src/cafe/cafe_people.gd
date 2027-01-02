class_name CafePeople
## Everybody who may come to eat: the neighbours of this world, the five islanders, and a
## dozen travellers who live further out. Each likes some kinds of food, one dish most of all,
## and a sort of table.

## Travellers. Names, faces and tastes are theirs for good, so people get to know them.
const TRAVELLERS := {
	"pip": {"name": "Pip", "animal": "rabbit", "fur": 36, "mark": 23, "voice": 2, "body": "chubby", "wear": {"hat": ["beanie", 14], "top": ["raincoat", 10]},
		"tags": ["garden", "soup"], "best": "garden_soup", "table": "window", "about": "Delivers letters nobody asked for"},
	"barnaby": {"name": "Barnaby", "animal": "rhino", "fur": 24, "mark": 7, "voice": -2, "body": "rounder", "wear": {"neck": ["bow_tie", 17], "top": ["striped_shirt", 13]},
		"tags": ["fish", "fried"], "best": "crab_cakes", "table": "fire", "about": "Moves pianos by rowing boat"},
	"juno": {"name": "Juno", "animal": "cat", "fur": 6, "mark": 7, "voice": 1, "body": "chubby", "wear": {"face": ["round_glasses", 10], "neck": ["scarf", 37]},
		"tags": ["glow", "soup"], "best": "glow_tide", "table": "quiet", "about": "Draws maps of the bottom"},
	"tilly": {"name": "Tilly", "animal": "sheep", "fur": 28, "mark": 18, "voice": 3, "body": "rounder", "wear": {"hat": ["flower_crown", 9], "bottom": ["long_skirt", 4]},
		"tags": ["sweet", "baked"], "best": "bake:honey_cake", "table": "window", "about": "Counts clouds for a living"},
	"oskar": {"name": "Oskar", "animal": "wolf", "fur": 34, "mark": 5, "voice": -3, "body": "normal", "wear": {"hat": ["cap", 31], "top": ["fish_sweater", 2]},
		"tags": ["fish", "soup"], "best": "moon_chowder", "table": "quiet", "about": "Has fished with the same float for thirty years"},
	"minnow": {"name": "Minnow", "animal": "otter", "fur": 22, "mark": 23, "voice": 3, "body": "ball", "wear": {"hat": ["bucket_hat", 27], "top": ["short_sweater", 32]},
		"tags": ["shell", "fried"], "best": "tide_skewers", "table": "company", "about": "Small, and first in every line"},
	"fern": {"name": "Fern", "animal": "dragon", "fur": 29, "mark": 23, "voice": 0, "body": "chubby", "wear": {"top": ["overalls", 30], "neck": ["bandana", 38]},
		"tags": ["garden", "cold"], "best": "spring_greens", "table": "window", "about": "Waters other people's plants"},
	"gus": {"name": "Gus", "animal": "dog", "fur": 21, "mark": 5, "voice": -1, "body": "rounder", "wear": {"hat": ["beret", 1], "top": ["flannel", 1]},
		"tags": ["baked", "fish"], "best": "bake:fish_pie", "table": "fire", "about": "Tunes foghorns"},
	"ida": {"name": "Ida", "animal": "fox", "fur": 11, "mark": 23, "voice": 1, "body": "slim", "wear": {"face": ["goggles", 2], "top": ["sailor_top", 13]},
		"tags": ["shell", "cold"], "best": "mussel_broth", "table": "company", "about": "Races anything that floats"},
	"rolo": {"name": "Rolo", "animal": "lion", "fur": 38, "mark": 23, "voice": -2, "body": "ball", "wear": {"neck": ["heart_choker", 27], "top": ["hoodie", 16]},
		"tags": ["sweet", "fried"], "best": "honey_custard", "table": "fire", "about": "Reviews puddings. Kindly"},
	"birdie": {"name": "Birdie", "animal": "cheetah", "fur": 35, "mark": 12, "voice": 2, "body": "slim", "wear": {"hat": ["straw_hat", 35], "bottom": ["plaid_skirt", 17]},
		"tags": ["cold", "garden"], "best": "lemon_tea", "table": "window", "about": "Always on the way somewhere, never late"},
	"cosmo": {"name": "Cosmo", "animal": "coyote", "fur": 25, "mark": 23, "voice": 0, "body": "chubby", "wear": {"hat": ["party_hat", 10], "back": ["cape", 26]},
		"tags": ["glow", "baked"], "best": "lantern_soup", "table": "quiet", "about": "Knows the moon by its first name"},
}
const ISLANDERS := {
	"purl": {"tags": ["garden", "soup"], "best": "kale_soup", "table": "window"},
	"marm": {"tags": ["fried", "soup"], "best": "grump_hash", "table": "fire"},
	"wicket": {"tags": ["glow", "shell"], "best": "glow_tide", "table": "quiet"},
	"moth": {"tags": ["glow", "sweet"], "best": "glowcap_omelette", "table": "quiet"},
	"tuck": {"tags": ["baked", "garden"], "best": "bake:apple_pie", "table": "company"},
}
const NEIGHBOURS := {
	"briar": {"tags": ["garden", "soup"], "best": "honey_carrots", "table": "window"},
	"fig": {"tags": ["baked", "sweet"], "best": "bake:honey_cake", "table": "fire"},
	"reed": {"tags": ["fish", "fried"], "best": "salt_sprat", "table": "window"},
	"vesper": {"tags": ["glow", "soup"], "best": "glow_tide", "table": "quiet"},
	"stamp": {"tags": ["fish", "baked"], "best": "salted_fish", "table": "company"},
	"dune": {"tags": ["sweet", "cold"], "best": "coconut_toast", "table": "company"},
	"dew": {"tags": ["garden", "soup"], "best": "garden_soup", "table": "quiet"},
	"kip": {"tags": ["sweet", "fried"], "best": "honey_radishes", "table": "company"},
	"sol": {"tags": ["sweet", "soup"], "best": "lemon_tea", "table": "window"},
	"brisk": {"tags": ["fried", "garden"], "best": "corn_fritters", "table": "window"},
	"mica": {"tags": ["fried", "glow"], "best": "grump_hash", "table": "fire"},
	"tansy": {"tags": ["baked", "garden"], "best": "bake:bread_loaf", "table": "fire"},
	"brine": {"tags": ["shell", "soup"], "best": "crab_coconut", "table": "window"},
	"nell": {"tags": ["cold", "sweet"], "best": "cherry_compote", "table": "company"},
	"pike": {"tags": ["fish", "soup"], "best": "eel_pot", "table": "window"},
	"wisp": {"tags": ["glow", "baked"], "best": "baked_apples", "table": "quiet"},
}

## What a neighbour is good at when they work with you. "" is a bit of everything.
const TALENTS := {
	"fig": "cook", "mica": "cook", "brine": "cook", "pike": "cook",
	"brisk": "serve", "stamp": "serve", "sol": "serve", "vesper": "serve",
	"reed": "clear", "tansy": "clear", "dew": "clear", "dune": "clear", "briar": "clear",
	"kip": "greet", "nell": "greet", "wisp": "greet",
}
const TAG_WORDS := {"fish": "fish", "shell": "shellfish", "soup": "soup", "sweet": "anything sweet", "baked": "things from the oven",
	"garden": "anything from the garden", "glow": "food that glows a little", "fried": "crisp edges", "cold": "a cold plate"}


static func everyone() -> Array:
	return NEIGHBOURS.keys() + TRAVELLERS.keys() + ISLANDERS.keys()


static func known(who: String) -> bool:
	return NEIGHBOURS.has(who) or TRAVELLERS.has(who) or ISLANDERS.has(who) or CafeParty.FOLK.has(who) or CafeSeafolk.has(who)


static func taste(who: String) -> Dictionary:
	if CafeSeafolk.has(who):
		return CafeSeafolk.PEOPLE[who]
	return TRAVELLERS.get(who, ISLANDERS.get(who, NEIGHBOURS.get(who, CafeParty.FOLK.get(who, {"tags": [], "best": "", "table": "quiet"}))))


static func _islander(who: String) -> Dictionary:
	for row: Dictionary in IsleStories.PEOPLE:
		if row.id == who:
			return row
	return {}


static func name_of(who: String) -> String:
	if TRAVELLERS.has(who) or CafeSeafolk.has(who):
		return taste(who).name
	if CafeParty.FOLK.has(who):
		return CafeTales.FOLK_NAMES[who]
	if ISLANDERS.has(who):
		return _islander(who).get("name", who)
	return NeighbourPeople.PEOPLE.get(who, {}).get("name", "Somebody")


static func look(who: String) -> Dictionary:
	if NeighbourPeople.PEOPLE.has(who):
		return NeighbourPeople.outfit(who)
	var row: Dictionary = TRAVELLERS.get(who, CafeParty.FOLK.get(who, CafeSeafolk.PEOPLE.get(who, {})))
	var isle := row.is_empty()
	if isle:
		row = _islander(who)
	if row.is_empty():
		return Wardrobe.plain()
	var out := Wardrobe.of_animal(row.animal)
	out.fur = row.fur
	if row.has("mark"):
		out.mark = row.mark
	if row.has("pattern"):
		out.pattern = row.pattern
	out.voice = row.voice
	out.body = row.get("body", "chubby")
	out.wear = row.wear.duplicate(true)
	if not isle and not out.wear.has("feet"):
		out.wear.feet = ["boots", 12]
	return out


## The same person in an apron, for work.
static func apron(who: String, job := "") -> Dictionary:
	var out := look(who).duplicate(true)
	out.wear["top"] = ["cafe_apron", 12 if job == Barista.JOB else (14 if who != "reed" else 17)] if job != StockData.JOB else ["raincoat", 10]
	out.wear.erase("back")
	return out


## One line for the guest book.
static func likes(who: String) -> String:
	var row := taste(who)
	var words := PackedStringArray()
	for tag: String in row.tags:
		words.append(TAG_WORDS[tag])
	return " and ".join(words)
