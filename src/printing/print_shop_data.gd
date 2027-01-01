class_name PrintShopData
extends RefCounted
## The shop round the printers: the counter with its shelf and slips, what it costs, who comes and how often.
## Everything of a shop is kept with its counter:
##
##   p.data.shelf   [{item, by, name} or {}] x8     by: whose print it is, a player's key
##   p.data.slips   [{id, who, model, colors, day, back}]     back: when they come by again, on the world's clock
##   p.data.big     {id, line, who, model, colors, n, got [{item, by}], day}     colors []: any
##   p.data.big_at  when the next letter may come, in days
##   p.data.asked   orders so far. The first ones are easy
##   p.data.sold    prints sold, p.data.today {day, n, sum}
##   p.data.owner   key of whoever used it first: money nobody else is owed goes there
##   p.data.hired   who works here, the same row as on a chest: src/hired. print {item, by}: what they carry

const IDEA := "print_shop"
const WALL := "printer_wall"
const JOB := "shop"                 # what somebody hired for a counter "brings"
const WAGE := 60
const LANES := ["pr_shelf", "pr_give", "pr_box", ClawData.LANE]

const PIECES := {
	PrintData.COUNTER: {"name": "Print shop counter", "tab": "Work", "slot": "free", "cost": {"plank": 8, "copper": 2, "fibre": 4}, "size": Vector3(2.46, 2.22, 0.76), "dry": true,
		"about": "People come and say what they'd like printed. Leave them room in front of it"},
}
const IDEAS := {
	IDEA: {"name": "Print shop", "about": "A counter where people order printed things, and a printer that wobbles", "price": 400, "needs": "first_sparks", "branch": "Workshop", "card": Vector2i(3, 3),
		"pieces": [PrintData.COUNTER, PrintData.PRINTER, "winder"], "tip": "Put the counter up, give a printer sparks, and see who comes"},
	WALL: {"name": "Printer wall", "about": "Six printers instead of two, more slips and more people", "price": 3000, "needs": IDEA, "branch": "Big plans", "card": Vector2i(3, 0),
		"pieces": [PrintData.PRINTER], "tip": "Four more printers fit in this world now"},
}

const PRINTERS := 2
const PRINTERS_WALL := 6
const SHELF := 8
const SLIPS := 3
const SLIPS_WALL := 5
const AT_ONCE := 3                  # people here at the same time
const AT_ONCE_WALL := 5

const FROM := 0.04                  # they come between these parts of the day
const UNTIL := 0.62
const SHUT := 0.67                  # and by now all of them are on the way home
const NEAR := 60.0                  # only while somebody is this close, or works here
## Seconds between two new people, by the best printer in the world. Measured: tests/print_shop.gd --part=money
const GAP := {1: 27.0, 2: 20.0, 3: 27.0}
const GAP_WALL := 0.72
const ORDERS := 0.72                # so many of them have a wish, the others look at the shelf
const PASSER := 0.8                 # what those pay of the price
const EASY := 12                    # orders that are easy at first
const LIKES := {1: 0.3, 2: 1.4, 3: 0.75}     # how gladly people ask for models of each size
const PATIENT := 100.0              # seconds near by, then they come back later
const BACK := Vector2(130.0, 260.0)
const DAYS := 2                     # a slip stays this many nights
const TIPS := [0.0, 0.06, 0.15, 0.25]      # by stars, for a print out of somebody's paws
const BIG_MORE := 1.3               # a big order pays this much more for every print
const BIG_GAP := Vector2(1.1, 1.7)  # days
const REACH := 4.4
const ALONG := 1.0

const MADE_LIKES := 0.085           # how gladly for each thing of wood or brass, as a part of all the prints together
const MADE_GAP := 0.9              # with a lathe or a router people come sooner

const WILD := ["daisy", "poppy", "tulip", "sunflower", "bluebell", "lavender"]      # they grow on the islands


static func pick(lines: Array, n: int) -> String:
	return lines[posmod(n * 7 + 3, lines.size())]


# ------------------------------------------------------------------ the shelf

static func shelf(p: Base.Piece) -> Array:
	var list: Array = p.data.get("shelf", [])
	while list.size() < SHELF:
		list.append({})
	return list


static func filled(p: Base.Piece) -> int:
	return shelf(p).filter(func(row: Dictionary) -> bool: return not row.is_empty()).size()


static func free_place(p: Base.Piece) -> int:
	return shelf(p).find({})


static func slips(p: Base.Piece) -> Array:
	return p.data.get("slips", [])


static func most_slips() -> int:
	return SLIPS_WALL if Ideas.has(WALL) else SLIPS


## Is this print what they asked for? Which colour comes first and how many stars it has doesn't matter.
static func fits(item: Variant, want: Dictionary) -> bool:
	var it := PrintData.read(item)
	if it.is_empty() or want.is_empty() or it.model != want.model:
		return false
	if want.colors.is_empty():
		return true
	var a: Array = it.colors.duplicate()
	var b: Array = want.colors.duplicate()
	a.sort()
	b.sort()
	return a == b


## The best one on the shelf for this wish, -1 for none.
static func find(p: Base.Piece, want: Dictionary) -> int:
	var best := -1
	var most := 0
	var list := shelf(p)
	for i in list.size():
		if fits(list[i].get("item"), want) and int(PrintData.read(list[i].item).stars) > most:
			most = PrintData.read(list[i].item).stars
			best = i
	return best


static func big(p: Base.Piece) -> Dictionary:
	return p.data.get("big", {})


static func big_full(p: Base.Piece) -> bool:
	return not big(p).is_empty() and big(p).got.size() >= int(big(p).n)


static func price(item: String) -> int:
	var it := PrintData.read(item)
	return PrintData.price(it.model, it.stars, it.colors) if not it.is_empty() else 0


## Only what belongs there, whatever an old or a strange save says.
static func tidy(data: Dictionary) -> void:
	var rows: Array = data.shelf if data.get("shelf") is Array else []
	var kept: Array = []
	for i in SHELF:
		kept.append(_row(rows[i]) if i < rows.size() else {})
	data["shelf"] = kept
	var wishes: Array = []
	for s: Variant in data.slips if data.get("slips") is Array else []:
		var good := _wish(s, false)
		if not good.is_empty() and wishes.size() < SLIPS_WALL:
			good["back"] = float(s.get("back", 0.0)) if s.get("back", 0.0) is float else 0.0
			wishes.append(good)
	data["slips"] = wishes
	if data.has("big"):
		var good := _wish(data.big, true)
		if good.is_empty():
			data.erase("big")
		else:
			good["n"] = clampi(int(data.big.get("n", 1)), 1, 12)
			good["line"] = int(data.big.get("line", 0))
			good["got"] = (data.big.got if data.big.get("got") is Array else []).map(_row).filter(func(r: Dictionary) -> bool: return not r.is_empty())
			data["big"] = good
	if data.has("hired") and data.hired is Dictionary and data.hired.has("print"):
		if _row(data.hired.print).is_empty():
			data.hired.erase("print")


static func _row(raw: Variant) -> Dictionary:
	if raw is not Dictionary or not PrintData.is_one(raw.get("item")):
		return {}
	PrintLooks.learn(raw.item)
	return {"item": raw.item, "by": str(raw.get("by", "")).left(64), "name": str(raw.get("name", "")).left(16)}


static func _wish(raw: Variant, any: bool) -> Dictionary:
	if raw is not Dictionary or PrintData.info(raw.get("model")).is_empty() or raw.get("colors") is not Array or raw.colors.size() > 2 or raw.colors.is_empty() and not any or not CafePeople.known(str(raw.get("who", ""))):
		return {}
	if not raw.colors.all(func(c: Variant) -> bool: return PrintData.COLORS.has(c)):
		return {}
	return {"id": int(raw.get("id", 0)), "who": str(raw.who), "model": str(raw.model), "colors": raw.colors.duplicate(), "day": int(raw.get("day", 0))}


## Taken down: every print comes along.
static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	var rows: Array = shelf(p) + big(p).get("got", [])
	if p.data.get("hired", {}).has("print"):
		rows.append(p.data.hired.print)
	for row: Dictionary in rows:
		if not row.is_empty():
			cost[row.item] = int(cost.get(row.item, 0)) + 1


# ------------------------------------------------------------------ words

## "6 ducks, any colours", "a pink and white castle"
static func big_words(b: Dictionary) -> String:
	if int(b.n) == 1:
		return PrintData.words(b.model, b.colors) if not b.colors.is_empty() else one(b.model) + ", any colour"
	var many := "%d %s" % [b.n, plural(b.model)]
	return many + (", any colours" if b.colors.is_empty() else ", " + color_words(b.colors, b.model))


static func plural(model: String) -> String:
	var name_ := String(PrintData.info(model).name).to_lower()
	return {"octopus": "octopuses", "box": "button boxes"}.get(model, name_ + "s")


static func color_words(colors: Array, model := "") -> String:
	return " and ".join(PackedStringArray(colors.map(func(c: String) -> String: return BrassData.WOOD[0] if PrintData.shade(model, c) == "wooden" else PrintData.shade(model, c))))


static func one(model: String) -> String:
	var name_ := String(PrintData.info(model).name).to_lower()
	return ("an " if name_[0] in "aeiou" else "a ") + name_


static func item_words(item: String) -> String:
	var it := PrintData.read(item)
	return PrintData.words(it.model, it.colors) if not it.is_empty() else "a print"


static func upper(words: String) -> String:
	return words.left(1).to_upper() + words.substr(1)
