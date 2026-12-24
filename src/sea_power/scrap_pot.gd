class_name ScrapPot
## The scrap pot: a hungry clay pot that turns leftovers into sparks. It eats one thing at
## a time and naps with the rest in its belly while the home has enough. What it leaves is
## nothing: for rich earth there is the compost bin.

const KIND := SeaPower.POT
const ROOM := 12
const WAKE := 0.6                    # eats once the jars fall below this share
const FULL := 0.96                   # and naps again up here
## What E takes from the pack by itself: only things nobody keeps for something better.
const SCRAPS := ["weed", "spoiled_fish", "burnt_marshmallow"]

## Sparks a second and for how many seconds. Greens burn slow and long, fish and sweets bright.
const MEALS := {
	"weed": Vector2(3, 45), "fibre": Vector2(3, 40), "kelp": Vector2(3, 60), "spoiled_fish": Vector2(9, 50),
	"pumpkin": Vector2(4, 150), "potato": Vector2(4, 75), "carrot": Vector2(4, 65), "pea": Vector2(4, 55), "tomato": Vector2(4, 60),
	"coconut": Vector2(7, 70), "glowcap": Vector2(6, 70), "burnt_marshmallow": Vector2(8, 40),
}
const FLOWER := Vector2(3, 40)
const SMALL_FISH := Vector2(8, 45)


## [sparks a second, seconds] for anything it eats, or zero. Another part of the game can
## say its own with "burns" on the item: {"burns": Vector2(5, 80)}.
static func meal(item: String) -> Vector2:
	var info: Dictionary = Items.LIST.get(item, {})
	if info.get("burns") is Vector2:
		var own: Vector2 = info.burns
		return Vector2(clampf(own.x, 1.0, 9.0), clampf(own.y, 5.0, 240.0))
	if MEALS.has(item):
		return MEALS[item]
	if item.begins_with("fish:"):
		return SMALL_FISH if Garden.compostable(item) else Vector2.ZERO
	if item in Items.FLOWERS:
		return FLOWER
	if info.has("food"):
		# Cooked things burn a bit brighter, bigger ones longer.
		var cooked := info.has("buff") or info.has("dish") or int(info.food) > 20
		return Vector2(6.0 if cooked else 4.0, clampf(40.0 + float(info.food) * 1.4, 45.0, 140.0))
	return Vector2(4, 55) if Garden.compostable(item) else Vector2.ZERO


static func belly(p: Base.Piece) -> Array:
	return p.data.get("belly", [])


## Seconds of eating left, and all the sparks still in it.
static func rest(p: Base.Piece, eating := false) -> Vector2:
	var out := Vector2.ZERO
	var first := true
	for item: String in belly(p):
		var m := meal(item)
		var seconds := m.y
		if first:
			seconds = float(p.data.get("left", m.y))
			if eating:
				seconds -= maxf(0.0, Clock.now - float(p.data.get("at", Clock.now)))
			seconds = clampf(seconds, 0.0, m.y)
			first = false
		out += Vector2(seconds, seconds * m.x)
	return out


# ------------------------------------------------------------------ on the host

## One step of a grid. `short` is whether the rest of the grid makes less than it uses,
## `fill` how full its jars are, or -1 without any. Returns the sparks a second it gives.
static func work(power: Power, p: Base.Piece, short: bool, fill: float, seconds: float, time: float) -> float:
	var d := p.data
	var list := belly(p)
	var was: bool = d.get("awake", false)
	var awake := not list.is_empty()
	if awake:
		if fill < 0.0:
			awake = short
		else:
			awake = fill < (FULL if was else WAKE)
	# Telling the others puts a fresh copy of the data in the piece, so that comes last.
	var news := awake != was
	d["awake"] = awake
	if not awake:
		if news:
			power.base._tell(p)
		return 0.0
	var made := 0.0
	var left := seconds
	while left > 0.0 and not list.is_empty():
		var m := meal(list[0])
		if m.y <= 0.0:
			list.pop_front()
			d.erase("left")
			continue
		var bit := minf(left, float(d.get("left", m.y)))
		d["left"] = float(d.get("left", m.y)) - bit
		made += bit * m.x
		left -= bit
		if float(d.left) <= 0.001:
			list.pop_front()
			d.erase("left")
			news = true
			if absf(time - Clock.now) < 5.0:
				power.base.sea.burped.rpc(p.id, true)
	d["at"] = time
	if news:
		power.base._tell(p)
	return made / seconds


static func feed(_sea: SeaPower, p: Base.Piece, with: Dictionary) -> String:
	var item: Variant = with.get("item")
	if p.kind != KIND or item is not String or item.length() > 80 or meal(item) == Vector2.ZERO:
		return "It only eats leftovers and things that grew"
	var list: Array = p.data.get_or_add("belly", [])
	if list.size() >= ROOM:
		return "It can't eat another bite"
	list.append(item)
	p.data["fed_at"] = Clock.now
	_sea.base._tell(p)
	return ""


## Taking the pot down gives back what it hasn't started on.
static func add_meals(p: Base.Piece, cost: Dictionary) -> void:
	var list := belly(p)
	for i in range(1 if p.data.has("left") else 0, list.size()):
		if Items.LIST.has(list[i]):
			cost[list[i]] = int(cost.get(list[i], 0)) + 1


# ------------------------------------------------------------------ the player's side

static func minutes(seconds: float) -> String:
	return "%d s" % maxi(1, roundi(seconds)) if seconds < 55.0 else "%d min" % maxi(1, roundi(seconds / 60.0))


## "Scrap pot, eating for 4 min more"
static func title(power: Power, p: Base.Piece) -> String:
	if belly(p).is_empty():
		return "Scrap pot, hungry"
	if (power._meters.get(p.id, Vector4i.ZERO) as Vector4i).x > 0:
		return "Scrap pot, eating for %s more" % minutes(rest(p, true).x)
	return "Scrap pot, napping"


static func state(power: Power, p: Base.Piece) -> String:
	if belly(p).is_empty():
		return "Eats weeds, spare crops, leftovers and small fish"
	return "" if (power._meters.get(p.id, Vector4i.ZERO) as Vector4i).x > 0 else "It eats when the home needs sparks"


## What it gets without anything for it in your paws.
static func from_pack(h: Hands) -> String:
	for item: String in SCRAPS:
		if Save.count(item) > 0:
			return item
	return h.garden._small_fish()


static func use(sea: SeaPower, h: Hands, p: Base.Piece, go: bool) -> void:
	h.prompt = title(sea.base.power, p)
	var item := h.player.held_item if h.player.held == "item" else ""
	if belly(p).size() >= ROOM:
		h.prompt += "\nIt can't eat another bite"
		return
	var mine := not item.is_empty() and meal(item) != Vector2.ZERO
	var scrap := item if mine else from_pack(h)       # what's in your paws, or else something from the pack
	if scrap:
		h.prompt += "\n" + h.put_line("Feed it %s" % Items.name_of(scrap).to_lower(), mine)
		if h.puts_in(go):
			_give(sea, h, p, scrap)


static func _give(sea: SeaPower, h: Hands, p: Base.Piece, item: String) -> void:
	var fish: Array = []
	if item.begins_with("fish:"):
		var at := -1
		for i in Save.bag.size():
			if "fish:%d" % int(Save.bag[i].species) == item and (at < 0 or Save.bag[i].value < Save.bag[at].value):
				at = i
		if at < 0:
			return
		fish = [Save.bag[at]]
		Save.bag.remove_at(at)
		Save.touch()
	elif not Save.take({item: 1}):
		return
	sea.base._send_paid_use(p.id, "sea_feed", {"item": item}, sea.base._hold_payment({} if fish else {item: 1}, fish))
	h.player.swing()
	Sfx.play("plop", -7.0, randf_range(0.75, 0.95))
