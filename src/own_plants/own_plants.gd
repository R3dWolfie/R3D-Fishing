class_name OwnPlants
extends RefCounted
## Plants people grow themselves: two ripe crops side by side, a free place, and in the morning
## something new stands there. What it is stands in its name, like a dish of one's own: the number
## in "own_4711" holds the crop it comes from, its shape, colours, pattern and its one quirk. So it
## stays the same plant in any pack, chest or world. Names people give them: OwnGarden.
##
## For everybody else: is_own(id) says whether an item is one of these (dishes start with "own_"
## too), color(id), glows(id), title(id) and price(id) what jars, plates and stalls want to know.

const MARK := "own_"
const SEED := "seed_own_"
## Only ever add at the end: the numbers are in people's packs.
const BASES := ["potato", "tomato", "pumpkin", "carrot", "pea", "sweetcorn", "radish", "kale", "melon"]
enum Shape { USUAL, ROUND, SQUARE, LONG, SPIRAL, STAR, HEART, TINY, CHAIR }
enum Pattern { PLAIN, STRIPED, SPOTTED, DIPPED, STARRY, SWIRLED }
enum Quirk { NONE, GLOWS, HUMS, BOUNCES, FLOATS, PURRS, SMELLS, SQUEAKS, HAT }
const SHAPES := ["", "round", "square", "long", "curly", "star", "heart", "tiny", "chair-sized"]
const PATTERNS := ["", "striped", "spotted", "dipped", "starry", "swirly"]
const QUIRKS := ["", "Glowing", "Humming", "Bouncy", "Floating", "Purring", "Smelly", "Squeaky", "Hatted"]
const COLORS := [["", Color.WHITE], ["red", Color("dc4a3c")], ["orange", Color("f08c3a")], ["golden", Color("f6c744")], ["green", Color("7fbb50")], ["blue", Color("4f8fe0")],
	["violet", Color("a07ade")], ["pink", Color("f590b6")], ["white", Color("fbf4e4")], ["plum", Color("70407a")], ["teal", Color("3cb5aa")], ["chocolate", Color("7d4c33")],
	["peach", Color("f9b98c")], ["mint", Color("abe3bb")], ["midnight", Color("3a4a86")]]
## Room for more of each without changing any number that's out there.
const ROOM := [40, 12, 20, 20, 8, 14]
const NAME_MOST := 24
const FIELDS := ["plant_names"]
const NAMES_MOST := 120

## What a neighbour in the bed rubs off: shape, colour, pattern, quirk.
const RUBS := {
	"potato": [Shape.SQUARE, 11, 0, 0], "tomato": [Shape.ROUND, 1, 0, 0], "pumpkin": [Shape.CHAIR, 2, 0, 0], "carrot": [Shape.LONG, 2, 0, 0],
	"pea": [Shape.TINY, 4, 0, 0], "sweetcorn": [0, 3, Pattern.SPOTTED, 0], "radish": [Shape.HEART, 7, 0, 0], "kale": [Shape.SPIRAL, 10, 0, 0], "melon": [Shape.ROUND, 4, Pattern.STRIPED, 0],
	"daisy": [Shape.STAR, 8, 0, 0], "poppy": [0, 1, Pattern.DIPPED, 0], "tulip": [Shape.HEART, 7, 0, 0], "sunflower": [Shape.STAR, 3, 0, 0], "bluebell": [0, 5, 0, Quirk.HUMS],
	"lavender": [0, 6, 0, Quirk.SMELLS], "peachbloom": [0, 12, Pattern.SWIRLED, 0], "plum_bell": [0, 9, Pattern.STARRY, 0], "honey_spire": [Shape.SPIRAL, 3, 0, 0],
	"cocoa": [0, 11, Pattern.SWIRLED, 0], "coffee": [Shape.ROUND, 1, 0, Quirk.SMELLS], "kettle_mint": [0, 13, 0, Quirk.SMELLS], "velvet_cap": [0, 14, Pattern.STARRY, Quirk.GLOWS], "flax": [Shape.LONG, 5, 0, 0],
}
## What the crop looks like by itself: its colour, and how many come off one plant.
const USUAL := {"potato": [11, Color("cf9c62"), 5], "tomato": [1, Color("e2503c"), 5], "pumpkin": [2, Color("f0923a"), 3], "carrot": [2, Color("ee8a3e"), 5], "pea": [4, Color("8cc152"), 5],
	"sweetcorn": [3, Color("f6cf4f"), 4], "radish": [7, Color("ea5a78"), 5], "kale": [10, Color("4f9a72"), 5], "melon": [4, Color("6fae4c"), 3]}
## What stands beside the bed rubs off too, up to this far.
const BESIDE := 3.2
const THINGS := {
	Quirk.GLOWS: ["lamp", "crystal_lamp", "shell_lamp", "petal_lamp", "string_lights", "garden_light", "wax_lantern", "wall_lantern", "moon_lamp", "pearl_light", "work_light", "candle"],
	Quirk.HUMS: ["bee_hive", "bee_house", "music_box", "wind_chime"],
	Quirk.BOUNCES: ["frog_pond"],
	Quirk.FLOATS: ["bird_house"],
	Quirk.PURRS: ["fireplace", "campfire", "clay_stove"],
	Quirk.SMELLS: ["compost_bin"],
	Quirk.SQUEAKS: ["duck_house", "hen_house", "plush"],
	Quirk.HAT: ["scarecrow"],
}
## What eating one does for a minute, and one line about it.
const DOES := {
	Quirk.GLOWS: ["eyes", "It lights up the bed at night"],
	Quirk.HUMS: ["grip", "It hums, and bees come to listen"],
	Quirk.BOUNCES: ["legs", "It hops on its stalk"],
	Quirk.FLOATS: ["lungs", "It hangs in the air on a string"],
	Quirk.PURRS: ["warm", "It purrs when you water it"],
	Quirk.SMELLS: ["full", "People come to see what smells"],
	Quirk.SQUEAKS: ["legs", "It squeaks when you pick it"],
	Quirk.HAT: ["cool", "It grows a hat, and gulls don't like that"],
}
const BUFF_SECONDS := 75.0
const LEARNED_MOST := 400

static var known := {}               # this world's kinds: id -> {name, by, key, n, sold, at}. Kept by OwnGarden
static var _read := {}               # id -> what the number says, {} when it isn't one
static var _learned: Array[String] = []


# ------------------------------------------------------------------ the number

static func is_own(id: Variant) -> bool:
	return id is String and id.begins_with(MARK) and id.length() <= 12 and not genes(id).is_empty()


## A fruit of one, or its seeds.
static func is_item(id: Variant) -> bool:
	return id is String and (is_own(id) or id.begins_with(SEED) and is_own(plant_of(id)))


## The plant a seed grows into, or the thing itself.
static func plant_of(id: String) -> String:
	return id.trim_prefix("seed_") if id.begins_with(SEED) else id


static func seed_of(id: String) -> String:
	return "seed_" + plant_of(id)


## {base, shape, color, color2, pattern, quirk}, or {} when that's no plant.
static func genes(id: String) -> Dictionary:
	if not _read.has(id):
		if _read.size() > 1500:
			_read.clear()
		_read[id] = _decode(id)
	return _read[id]


static func _decode(id: String) -> Dictionary:
	var text := id.trim_prefix(MARK)
	if not id.begins_with(MARK) or text.length() > 8 or not text.is_valid_int():
		return {}
	var n := text.to_int()
	if n <= 0 or str(n) != text:
		return {}                    # only one way to write each
	var part: Array[int] = []
	for room: int in ROOM:
		part.append(n % room)
		n /= room
	if n > 0 or part[0] >= BASES.size() or part[1] >= SHAPES.size() or part[2] >= COLORS.size() or part[3] >= COLORS.size() or part[4] >= PATTERNS.size() or part[5] >= QUIRKS.size():
		return {}
	var g := {"base": BASES[part[0]], "shape": part[1], "color": part[2], "color2": part[3], "pattern": part[4], "quirk": part[5]}
	return g if oddness(g) > 0 and id_of(g) == id else {}


## The one number for these, "" when nothing about it is out of the ordinary.
static func id_of(g: Dictionary) -> String:
	var it := tidy(g)
	if oddness(it) == 0:
		return ""
	var part: Array[int] = [BASES.find(it.base), it.shape, it.color, it.color2, it.pattern, it.quirk]
	var n := 0
	for i in range(ROOM.size() - 1, -1, -1):
		n = n * ROOM[i] + part[i]
	return MARK + str(n)


## A red tomato is a tomato, and a pattern in its own colour isn't one.
static func tidy(g: Dictionary) -> Dictionary:
	var it := g.duplicate()
	var plain: int = USUAL[it.base][0]
	if it.color == plain:
		it.color = 0
	if it.shape == natural(it.base):
		it.shape = Shape.USUAL
	if it.pattern == Pattern.PLAIN:
		it.color2 = 0
	elif it.color2 == 0 or it.color2 == (it.color if it.color > 0 else plain):
		it.color2 = 8 if (it.color if it.color > 0 else plain) != 8 else 7
	return it


static func natural(base: String) -> int:
	return {"tomato": Shape.ROUND, "melon": Shape.ROUND, "radish": Shape.ROUND, "pumpkin": Shape.ROUND, "carrot": Shape.LONG, "sweetcorn": Shape.LONG}.get(base, Shape.USUAL)


## How many things about it are odd, 0 to 4. A quirk counts twice.
static func oddness(g: Dictionary) -> int:
	return int(g.shape > 0) + int(g.color > 0) + int(g.pattern > 0) + 2 * int(g.quirk > 0)


# ------------------------------------------------------------------ what it's like

static func quirk(id: String) -> int:
	return genes(plant_of(id)).get("quirk", 0)


static func glows(id: String) -> bool:
	return quirk(id) == Quirk.GLOWS


## Its main colour, for jars, plates and labels.
static func color(id: String) -> Color:
	var g := genes(plant_of(id))
	if g.is_empty():
		return Color("ecb091")
	return COLORS[g.color][1] if g.color > 0 else USUAL[g.base][1]


## The second one, or a darker first one when there's no pattern.
static func second(id: String) -> Color:
	var g := genes(plant_of(id))
	return COLORS[g.color2][1] if g.get("color2", 0) > 0 else color(id).darkened(0.18)


## "Glowing blue carrot". The last word is always the crop.
static func auto_name(id: String) -> String:
	var g := genes(plant_of(id))
	if g.is_empty():
		return "Strange plant"
	var crop: String = {"pea": "pea", "sweetcorn": "corn"}.get(g.base, g.base)
	var shape: String = SHAPES[g.shape]
	var tries: Array = [
		[QUIRKS[g.quirk], PATTERNS[g.pattern], COLORS[g.color][0], shape, crop],
		[QUIRKS[g.quirk], COLORS[g.color][0], shape, crop],
		[QUIRKS[g.quirk], shape, crop],
		[shape, crop]]
	for words: Array in tries:
		var line := " ".join(PackedStringArray(words.filter(func(w: String) -> bool: return not w.is_empty()))).to_lower()
		if line.length() <= NAME_MOST:
			return line[0].to_upper() + line.substr(1)
	return crop.capitalize()


## The name it was given, or what one sees.
static func title(id: String) -> String:
	var given: String = known.get(plant_of(id), {}).get("name", "")
	return given if not given.is_empty() else auto_name(id)


## "A tomato, but square and blue"
static func looks_words(id: String) -> String:
	var g := genes(plant_of(id))
	var words: Array = []
	for w: String in [PATTERNS[g.pattern], COLORS[g.color][0], SHAPES[g.shape]]:
		if not w.is_empty():
			words.append(w + " shaped" if w in ["star", "heart"] else w)
	var crop: String = Items.CROPS.get(g.base, {}).get("name", g.base).to_lower()
	var what: String = "Peas" if g.base == "pea" else ("An " if crop[0] in "aeiou" else "A ") + crop
	if words.is_empty():
		return what
	return "%s, but %s" % [what, words[0] if words.size() == 1 else ", ".join(PackedStringArray(words.slice(0, -1))) + " and " + words[-1]]


# ------------------------------------------------------------------ who gets what from whom

## What a crop in the bed rubs off on the one beside it, [] when nothing.
static func rubs(crop: String) -> Array:
	if RUBS.has(crop):
		return RUBS[crop]
	var g := genes(crop) if is_own(crop) else {}
	if g.is_empty():
		return []
	var plain: Array = RUBS[g.base]
	return [g.shape if g.shape > 0 else plain[0], g.color if g.color > 0 else plain[1], g.pattern, g.quirk]


static func base_of(crop: String) -> String:
	return crop if crop in BASES else genes(crop).get("base", "") if is_own(crop) else ""


## Can these two have something new between them? Two flowers can't, they have their own crosses.
static func pair(a: String, b: String) -> bool:
	return a != b and not rubs(a).is_empty() and not rubs(b).is_empty() and (not base_of(a).is_empty() or not base_of(b).is_empty())


## The child of two crops: one of the two, in the other's shape or colour. `rolls` are eight
## numbers from 0 to 1, `beside` the quirks of what stands next to the bed.
static func child(a: String, b: String, beside: Array, rolls: Array) -> String:
	if not pair(a, b):
		return ""
	var one := a
	var other := b
	if base_of(a).is_empty() or not base_of(b).is_empty() and rolls[0] < 0.5:
		one = b
		other = a
	var own := genes(one) if is_own(one) else {"base": one, "shape": 0, "color": 0, "color2": 0, "pattern": 0, "quirk": 0}
	var gift := rubs(other)
	var g := own.duplicate()
	# Most of the time both shape and colour, always at least one of them.
	if gift[0] > 0 and rolls[1] < 0.72:
		g.shape = gift[0]
	if gift[1] > 0 and rolls[2] < 0.66:
		g.color = gift[1]
	if rolls[3] < 0.34:
		g.pattern = gift[2] if gift[2] > 0 else 1 + int(rolls[4] * 2.99)
		g.color2 = gift[1] if g.color != gift[1] else (own.color if own.color > 0 else USUAL[own.base][0])
	var quirks: Array = beside + ([gift[3]] if gift[3] > 0 else []) + ([own.quirk] if own.quirk > 0 else [])
	if not quirks.is_empty() and rolls[5] < 0.62:
		g.quirk = quirks[int(rolls[6] * quirks.size()) % quirks.size()]
	elif rolls[5] > 0.93:
		g.quirk = 1 + int(rolls[6] * (QUIRKS.size() - 1)) % (QUIRKS.size() - 1)      # a surprise
	for i in 3:
		g = tidy(g)
		if oddness(g) > 0 and id_of(g) != one and id_of(g) != other:
			break
		match i:                     # it would have been one of the two again
			0: g.shape = gift[0] if gift[0] > 0 else g.shape
			1: g.color = gift[1] if gift[1] > 0 else g.color
			2:
				g.pattern = 1 + int(rolls[7] * 2.99)
				g.color2 = gift[1]
	return id_of(g)


# ------------------------------------------------------------------ as things in a pack

## Whether that's such a plant, and if so the game knows it from now on: its fruit, its seeds and
## how it grows. OwnDish.learn asks here, so everything that takes things from a save, a chest or
## a friend does.
static func learn(item: Variant) -> bool:
	if not is_item(item):
		return false
	var id := plant_of(item)
	if not Items.LIST.has(id):
		_learn(id)
	return true


static func _learn(id: String) -> void:
	_learned.append(id)
	if _learned.size() > LEARNED_MOST:
		_forget_one()
	var g := genes(id)
	var crop: Dictionary = Items.CROPS.get(g.base, {})
	var plain: Dictionary = Items.LIST.get(g.base, {})
	var many: int = {Shape.TINY: 8, Shape.CHAIR: 1}.get(g.shape, USUAL[g.base][2])
	Items.LIST[id] = {"name": "", "food": int(plain.get("food", 7)) + 2 * oddness(g)}
	if plain.has("drink"):
		Items.LIST[id]["drink"] = plain.drink
	if g.shape == Shape.CHAIR:
		Items.LIST[id]["place"] = OwnSeat.KIND
	if g.quirk > 0:
		Items.LIST[id]["buff"] = DOES[g.quirk][0]
		Items.LIST[id]["buff_seconds"] = BUFF_SECONDS
	Items.LIST[seed_of(id)] = {"name": "", "crop": id}
	Items.CROPS[id] = {"name": "", "days": float(crop.get("days", 0.5)) * 1.1, "liking": crop.get("liking", "middle"), "gives": {id: many, seed_of(id): 2}}
	rename(id)


## The world's list has a new name for it: say it in the pack and in the bed too.
static func rename(id: String) -> void:
	if not Items.LIST.has(id):
		return
	var name_ := title(id)
	var by: String = known.get(id, {}).get("by", "")
	var g := genes(id)
	Items.LIST[id].name = name_
	Items.CROPS[id].name = name_
	Items.LIST[seed_of(id)].name = name_ + " seeds"
	Items.LIST[seed_of(id)]["about"] = looks_words(id)
	var about := "%s grew the first one" % by if not by.is_empty() else looks_words(id)
	if g.quirk > 0:
		about += ". " + String(DOES[g.quirk][1])
	Items.LIST[id]["about"] = about


## Nobody can fill the game's list of things with plants.
static func _forget_one() -> void:
	for i in 40:
		var old: String = _learned.pop_front()
		if known.has(old) or Save.pack.has(old) or Save.pack.has(seed_of(old)):
			_learned.append(old)
			continue
		for item: String in [old, seed_of(old)]:
			Items.LIST.erase(item)
			Items._icons.erase(item)
		Items.CROPS.erase(old)
		return


## A bed tells what stands in it.
static func meet(data: Dictionary) -> void:
	var plots: Variant = data.get("plots")
	if plots is Array:
		for plot: Variant in plots:
			if plot is Dictionary:
				learn(plot.get("crop"))
	learn(data.get("plant"))         # one big enough to sit on


## Other mods, other food.
static func forget() -> void:
	_read.clear()
	_learned.clear()


## A name belongs to a world. In another one the plant is called what one sees, and the sign
## beside it suggests the name one knows it by.
static func remember(id: String) -> void:
	var name_: String = known.get(id, {}).get("name", "")
	if name_.is_empty() or Save.plant_names.get(id) == name_:
		return
	Save.plant_names.erase(id)
	Save.plant_names[id] = name_
	while Save.plant_names.size() > NAMES_MOST:
		Save.plant_names.erase(Save.plant_names.keys()[0])
	Save.touch()


static func tidy_names(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for id: Variant in raw:
			if out.size() < NAMES_MOST and is_own(id) and raw[id] is String and not OwnGarden.tidy_name(raw[id]).is_empty():
				out[id] = OwnGarden.tidy_name(raw[id])
	return out


# ------------------------------------------------------------------ what it's worth

## Dearer the odder it is, and less when everybody has one already: half after two dozen sold,
## but never less than the crop it comes from.
static func price(id: String) -> int:
	var plant := plant_of(id)
	var g := genes(plant)
	if g.is_empty():
		return 0
	var plain := 3.0 + float(Items.LIST.get(g.base, {}).get("food", 6)) * 0.4
	if g.shape == Shape.CHAIR:
		plain *= 4.0                 # there's only one on a plant
	elif g.shape == Shape.TINY:
		plain *= 0.6
	var much := plain * (1.0 + 0.45 * oddness(g)) / (1.0 + tired(plant) / 24.0)
	return roundi(maxf(much, FarmStand.price_of(g.base) + 1.0) * (0.8 if id.begins_with(SEED) else 1.0))


## How many of it went about lately. A sixth of them is forgotten every day.
static func tired(id: String) -> float:
	var row: Dictionary = known.get(id, {})
	return float(row.get("sold", 0.0)) * pow(5.0 / 6.0, maxf(0.0, Clock.now - float(row.get("at", 0.0))) / Clock.DAY)


# ------------------------------------------------------------------ in the pot

## What OwnDish wants to know about an ingredient: weight, tastes, as a describing word, as a thing.
static func as_food(id: String) -> Array:
	var g := genes(id)
	var plain: Array = OwnDish.FOOD.get(g.base, [48, [0, 1, 0, 1, 0], "", g.base])
	var word: String = QUIRKS[g.quirk] if g.quirk > 0 else (COLORS[g.color][0] if g.color > 0 else SHAPES[g.shape])
	return [plain[0], plain[1], (word if not word.is_empty() else String(PATTERNS[g.pattern])).capitalize(), plain[3]]
