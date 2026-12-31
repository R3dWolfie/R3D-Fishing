class_name Drinks
extends RefCounted
## Cups from the coffee machine. What a cup is stands in its name, like a dish of somebody's own:
## "cup_milk_3", or "cup_milk_3_" and the picture somebody drew in the foam. So a cup can go in any
## pack, chest or world and the picture stays on it. The picture is up to sixteen points on a small
## grid, two letters each, and anything that isn't exactly that is no cup at all.

const MARK := "cup_"
const LETTERS := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-."
const LEAST := 3                   # points in a picture
const MOST := 16
const ROOM := 0.90                 # how far from the middle of the cup a point may be, the rim is 1
const SECONDS := 2.0               # to draw in
const MET_MOST := 400

## name, in a sentence, price before stars, food, drink
const KINDS := {
	"coffee": ["Coffee", "a coffee", 7, 2, 22],
	"milk": ["Coconut coffee", "a coconut coffee", 10, 6, 20],
	"iced": ["Iced coffee", "an iced coffee", 9, 2, 30],
}
const LEGS := 180.0                # quick on your feet, a minute more for each star over one

static var _met: Array[String] = []


static func install(list: Dictionary) -> void:
	for kind: String in KINDS:
		for n in range(1, 4):
			list[plain(kind, n)] = _row(kind, n, "")


static func _row(kind: String, stars: int, art: String) -> Dictionary:
	var spec: Array = KINDS[kind]
	var seconds := LEGS + 60.0 * (stars - 1)
	return {"name": spec[0], "cup": kind, "dish": "cup:%s:%s" % [kind, art], "menu": "", "stars": stars, "food": spec[3], "drink": spec[4],
		"buff": "legs", "buff_seconds": seconds, "about": "Quick legs for %d min: run and swim faster" % roundi(seconds / 60.0)}


static func plain(kind: String, stars: int, art := "") -> String:
	return "%s%s_%d%s" % [MARK, kind, stars, "_" + art if art else ""]


static func is_cup(item: Variant) -> bool:
	return item is String and item.begins_with(MARK) and learn(item)


static func kind_of(item: String) -> String:
	return Items.LIST.get(item, {}).get("cup", "")


static func art_of(item: String) -> String:
	return item.get_slice("_", 3) if item.get_slice_count("_") == 4 else ""


## Whether a name is a cup, and if so the game knows it from now on. OwnDish.learn asks here, so
## everything that takes things from a save, a chest or a friend knows them too.
static func learn(item: Variant) -> bool:
	if item is not String or not item.begins_with(MARK) or item.length() > 48:
		return false
	if Items.LIST.has(item):
		return true
	var bits: PackedStringArray = item.split("_")
	if bits.size() != 4 or not KINDS.has(bits[1]) or not bits[2] in ["1", "2", "3"] or clean_art(bits[3]).is_empty():
		return false
	Items.LIST[item] = _row(bits[1], bits[2].to_int(), bits[3])
	_met.append(item)
	if _met.size() > MET_MOST:
		for i in 40:
			var old: String = _met.pop_front()
			if Save.pack.has(old):
				_met.append(old)
				continue
			Items.LIST.erase(old)
			Items._icons.erase(old)
			break
	return true


# ------------------------------------------------------------------ the picture

## The picture as it may be kept, or "" when it isn't one.
static func clean_art(raw: Variant) -> String:
	if raw is not String or raw.length() % 2 or raw.length() < LEAST * 2 or raw.length() > MOST * 2:
		return ""
	for i in raw.length():
		if LETTERS.find(raw[i]) < 0:
			return ""
	for at: Vector2 in points(raw):
		if at.length() > ROOM + 0.03:
			return ""
	return raw


static func points(art: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in art.length() / 2:
		out.append(Vector2(LETTERS.find(art[i * 2]), LETTERS.find(art[i * 2 + 1])) / 31.5 - Vector2.ONE)
	return out


static func write(list: PackedVector2Array) -> String:
	var out := ""
	for at: Vector2 in list.slice(0, MOST):
		var p := (at.limit_length(ROOM) + Vector2.ONE) * 31.5
		out += LETTERS[clampi(roundi(p.x), 0, 63)] + LETTERS[clampi(roundi(p.y), 0, 63)]
	return out


# ------------------------------------------------------------------ what it's worth

## $8 to $14, by what it is, how well it was poured and whether somebody drew on it.
static func price(item: String) -> int:
	var kind := kind_of(item)
	if kind.is_empty():
		return 0
	return clampi(int(KINDS[kind][2]) + int(Items.LIST[item].stars) + (2 if art_of(item) else 0), 8, 14)


static func one(kind: String) -> String:
	return KINDS[kind][1] if KINDS.has(kind) else "a coffee"


static func stars(cup: Dictionary) -> int:
	var fill := float(cup.get("fill", 0.0))
	if cup.get("spilt", false):
		return 2
	return 3 if fill >= ElectricData.FULL else (2 if fill >= ElectricData.HALF else 1)


## The cup under the machine as a thing for the pack, "" while there's too little in it.
static func out_of(cup: Dictionary) -> String:
	if float(cup.get("fill", 0.0)) < 0.2 or float(cup.get("from", 0.0)) > 0.0:
		return ""
	return plain(cup.kind, stars(cup), cup.get("art", ""))
