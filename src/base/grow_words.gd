class_name GrowWords
## Short words for the garden and the kitchen: when something will be ready, what a meal
## does and for how long, what a crop goes into, and what each seed bag is like.

## Parts of the day by Clock.part(), with how each is said today and tomorrow.
const PARTS := [
	[0.2, "this morning", "tomorrow morning"],
	[0.35, "around midday", "tomorrow at midday"],
	[0.52, "this afternoon", "tomorrow afternoon"],
	[0.68, "this evening", "tomorrow evening"],
	[1.01, "tonight", "tomorrow night"],
]
## What each buff does, after its name in Items.BUFFS.
const EFFECTS := {
	"full": "stay full twice as long",
	"lungs": "a third more air",
	"grip": "the line holds more",
	"eyes": "see in the dark deep",
	"legs": "run and swim faster",
	"warm": "cold won't slow you",
	"cool": "get thirsty half as fast",
}
## A word on each seed bag. Seasonal crops and cocoa bring their own.
const SEED_NOTES := {
	"seed_potato": "Easy and filling, likes damp soil",
	"seed_carrot": "Quick and sweet, likes damp soil",
	"seed_pea": "Quick, likes damp soil",
	"seed_tomato": "Thirsty, fruits three times",
	"seed_flax": "Likes it dry, gives fibre for rope",
	"seed_pumpkin": "Loves autumn, thirsty and slow. Two can grow into a giant",
}
const MOST_NAMES := 2


## "soon", "this evening", "tomorrow morning", "in about 3 days".
static func when(seconds: float, from := Clock.now) -> String:
	if seconds < Clock.DAY / 16.0:
		return "soon"
	var at := from + seconds
	var days := floori(at / Clock.DAY) - floori(from / Clock.DAY)
	var part := fposmod(at / Clock.DAY, 1.0)
	var row: Array = PARTS[-1]
	for r: Array in PARTS:
		if part < float(r[0]):
			row = r
			break
	if days <= 0:
		return row[1]
	if days == 1:
		# Seen from the night before, the next morning is just "by morning".
		if fposmod(from / Clock.DAY, 1.0) >= Clock.NIGHT_AT and part < 0.2:
			return "by morning"
		return row[2]
	return "in about %d days" % maxi(2, roundi(seconds / Clock.DAY))


## "Quick legs for 4 min: run and swim faster".
static func effect(buff: String, seconds: float) -> String:
	if not Items.BUFFS.has(buff):
		return ""
	var minutes := maxi(1, roundi(seconds / 60.0))
	return "%s for %d min: %s" % [Items.BUFFS[buff], minutes, EFFECTS.get(buff, "")]


## Every dish, slice and bun says what eating it does. Called once, after the kitchen and
## the oven have made their items.
static func install(list: Dictionary) -> void:
	for id: String in list.keys():
		var info: Dictionary = list[id]
		if not info.has("buff") or not info.has("food"):
			continue
		var line := effect(info.buff, float(info.get("buff_seconds", Items.BUFF_SECONDS)))
		if line.is_empty():
			continue
		if info.has("stars"):
			info = info.duplicate()
			info["about"] = line                                 # the stars are on its picture
			list[id] = info
		elif not info.has("buff_seconds"):
			info = info.duplicate()
			info["about"] = line                                 # campfire dishes: the same words, with the time
			list[id] = info
	for seed: String in SEED_NOTES:
		if list.has(seed):
			list[seed] = list[seed].duplicate()
			list[seed]["shop"] = SEED_NOTES[seed]


## What an ingredient goes into, for the pack: dishes you know by name, then how many
## more there are. Campfire recipes count as known, they're in its window.
static func uses(id: String, most_names := MOST_NAMES) -> String:
	var key := Honey.plain(id)
	if not Items.LIST.has(id) or Items.LIST[id].has("dish"):
		return ""
	var known := PackedStringArray()
	var hidden := 0
	for recipe: Dictionary in Items.RECIPES:
		var made := Items.name_of(recipe.gives).to_lower()
		if recipe.at == "campfire" and recipe.cost.has(key) and not known.has(made):
			known.append(made)
	for dish: String in Cookbook.DISHES:
		var spec: Array = Cookbook.DISHES[dish]
		if key in spec[2]:
			if Save.kitchen_learned.has(dish):
				known.append(str(spec[0]).to_lower())
			else:
				hidden += 1
	for bake: String in Baking.BAKES:
		if key in Baking.BAKES[bake].needs:
			if Save.kitchen_learned.has(Baking.learned_key(bake)):
				known.append(str(Baking.BAKES[bake].name).to_lower())
			else:
				hidden += 1
	if known.is_empty():
		return "" if hidden == 0 else "Goes into %d %s still to find" % [hidden, "recipe" if hidden == 1 else "recipes"]
	if most_names <= 0:
		return "Goes into %d recipes" % (known.size() + hidden) if known.size() + hidden > 1 else "Goes into " + known[0]
	var names := Array(known.slice(0, most_names))
	var rest := known.size() - names.size() + hidden
	if rest > 0:
		names.append("%d more" % rest)
	if names.size() == 1:
		return "Goes into " + str(names[0])
	return "Goes into %s and %s" % [", ".join(PackedStringArray(names.slice(0, -1))), names[-1]]


## The pack's one line about an item, with what it goes into when that still fits.
static func with_uses(text: String, id: String, width := 850.0, size := 23) -> String:
	for most in range(MOST_NAMES, -1, -1):
		var line := uses(id, most)
		if line.is_empty():
			return text
		var whole := text + ". " + line
		if UiKit.FONT.get_string_size(whole, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
			return whole
	return text
