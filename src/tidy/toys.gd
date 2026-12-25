class_name Toys
extends RefCounted
## The rules for the three wind-up toys: crab, snail and mole. They take over what's a chore
## (picking, watering, planting the same again) and nothing else. Somebody winds them up, they
## work until evening, then they're asleep. On sparks they wind themselves up, and that's all
## sparks do. What a toy had its claws in gets two stars at most.

const MOST := 6                    # toys in one home, however big it is
const HOME := 48.0                 # that far away begins another one
const BESIDE := 0.95               # so close it stands to its bed: one toy, one bed
const SEEDS := 12                  # in the mole's tub
const DRINK := 14.0                # how far a barrel or tank may be from the snail, as for chests
const SPRAYS := 4                  # one fill of water is that many
const DAMP := 0.075                # what one of them does for a bed
const STARS := 2

const PICK := 120.0                # seconds between two ripe ones: the rest are for whoever comes by
const WEED := 5.0                  # weeds go faster
const PLANT := 6.0
const SPRAY := 9.0

const CANS := 25                   # cans of water by paw before the shop shows the snail

const SAYS := {TidyData.CRAB: "Picks what's ripe, one by one", TidyData.SNAIL: "Waters", TidyData.MOLE: "Plants the same again"}


static func is_one(kind: String) -> bool:
	return kind in TidyData.TOYS


# ------------------------------------------------------------------ winding

## Seconds until evening. At night: all of tomorrow's day.
static func until_evening() -> float:
	var part := 0.0 if Clock.is_night() else Clock.part()
	return (Clock.NIGHT_AT - part) * Clock.DAY


static func wound(p: Base.Piece) -> bool:
	return float(p.data.get("wound", 0.0)) > 0.0


static func on_sparks(p: Base.Piece) -> bool:
	return int(p.data.get("pace", 0)) == Tidy.Pace.SPARKS


static func asleep(p: Base.Piece) -> bool:
	return Clock.is_night() or not wound(p) and not on_sparks(p)


## A new one comes wound up.
static func fresh() -> Dictionary:
	return {"out": {}, "wound": until_evening()}


# ------------------------------------------------------------------ which beds

## What a kind of toy can do something for. A greenhouse is for paws: it has walls. Only crabs from
## before that was so (`old`) go on there.
static func serves(kind: String, bed: Base.Piece, old := false) -> bool:
	match kind:
		TidyData.CRAB:
			return Tidy.tends(bed.kind) and (old or bed.kind != Greenhouse.KIND)
		TidyData.MOLE:
			return bed.kind in ["planter", SeaCrops.BED]
	return bed.kind == "planter"


## How far a spot is from the edge of a piece.
static func gap(bed: Base.Piece, at: Vector3) -> float:
	if absf(bed.pos.y - at.y) > 0.8:
		return INF
	var half: Vector3 = Pieces.LIST[bed.kind].size * 0.5
	var local := (at - bed.pos).rotated(Vector3.UP, -bed.yaw)
	return Vector2(maxf(0.0, absf(local.x) - half.x), maxf(0.0, absf(local.z) - half.z)).length()


## The bed it stands beside, as a list of one, or nothing. `taken` are looked after already.
static func beds_at(kind: String, beds: Array[Base.Piece], at: Vector3, taken := {}, old := false) -> Array[Base.Piece]:
	var out: Array[Base.Piece] = []
	var rows: Array = []
	for bed in beds:
		var far := gap(bed, at)
		if far < BESIDE and serves(kind, bed, old) and not taken.has(bed.id):
			rows.append([far, bed])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if absf(a[0] - b[0]) > 0.001 else a[1].id < b[1].id)
	if not rows.is_empty():
		out.append(rows[0][1])
	return out


## How many toys stand in the home round this spot.
static func count(base: Base, at: Vector3) -> int:
	var n := 0
	for p: Base.Piece in base.tidy.gatherers.values():
		if is_one(p.kind) and base.pieces.has(p.id) and p.pos.distance_squared_to(at) < HOME * HOME:
			n += 1
	return n


# ------------------------------------------------------------------ what's to do in them

## The next ripe one or weed for the crab: [bed, place], or []. It goes round the bed, on from
## the place it was at `last`, so none waits for ever behind a quicker one.
static func ripe(beds: Array, last := -1, only_weeds := false) -> Array:
	for bed: Base.Piece in beds:
		if not Garden.bed(bed.kind):
			continue
		var plots: Array = bed.data.get("plots", [])
		for i in plots.size():
			var slot := posmod(last + 1 + i, plots.size())
			var plot: Dictionary = plots[slot]
			if plot.get("weed", false) or not only_weeds and may_pick(plot):
				return [bed, slot]
	return []


## A crab leaves what's something special for paws: three stars, giants, new flowers, and a plant
## somebody still has to give a name.
static func may_pick(plot: Dictionary) -> bool:
	var crop: String = plot.get("crop", "")
	return Items.CROPS.has(crop) and float(plot.grown) >= 1.0 and not plot.has("giant") and not plot.get("crossed", false) and Garden.stars(plot) <= STARS and not unnamed(crop)


## A place where something stood and nothing stands now, and the seed that's wanted there.
static func empty(base: Base, beds: Array, seeds: Dictionary) -> Array:
	var short := []
	for bed: Base.Piece in beds:
		var plots: Array = bed.data.get("plots", [])
		for slot in plots.size():
			var was := again(plots[slot])
			if was.is_empty() or not Garden.can_plant(base, bed, Items.CROPS.get(was, {})).is_empty():
				continue
			var seed := seed_of(was)
			if int(seeds.get(seed, 0)) > 0:
				return [bed, slot, seed, true]
			if short.is_empty():
				short = [bed, slot, seed, false]
	return short


## What stood in this place before, when it's free now.
static func again(plot: Dictionary) -> String:
	var was: String = plot.get("was", "")
	return was if not plot.has("crop") and Items.CROPS.has(was) and not seed_of(was).is_empty() else ""


## Looked up once for each crop, since that goes through the whole list of things.
static var _seeds := {}

static func seed_of(crop: String) -> String:
	if not _seeds.has(crop):
		var seed := Items.seed_of(crop) if Items.CROPS.has(crop) else ""
		if seed.is_empty():
			return ""
		_seeds[crop] = seed
	return _seeds[crop]


## The seeds a mole likes to have in its tub: enough for its beds once over.
static func wishes(beds: Array) -> Dictionary:
	var out := {}
	for bed: Base.Piece in beds:
		for plot: Dictionary in bed.data.get("plots", []):
			var crop: String = plot.get("crop", plot.get("was", ""))
			var seed := seed_of(crop)
			if seed and Tidy.carries(seed):
				out[seed] = int(out.get(seed, 0)) + 1
	return out


## How damp a bed should be for all that grows in it: below x it's watered until y.
static func damp(bed: Base.Piece) -> Vector2:
	var low := 0.0
	var high := 1.0
	for plot: Dictionary in bed.data.get("plots", []):
		var crop: Dictionary = Items.CROPS.get(plot.get("crop", ""), {})
		if crop.is_empty() or Garden.simple(crop) or float(plot.grown) >= 1.0:
			continue
		var span := Garden.liking(crop)
		low = maxf(low, span.x + 0.02)
		high = minf(high, span.y - 0.03)
	return Vector2.ZERO if low <= 0.0 else Vector2(low, clampf(low + 0.1, low, maxf(low + 0.03, high)))


## The bed that's most in need of water, or null.
static func thirsty(base: Base, beds: Array) -> Base.Piece:
	var best: Base.Piece = null
	var most := 0.0
	for bed: Base.Piece in beds:
		if base.is_wet(bed.pos + Garden.WET_OFFSET):
			continue
		var want := damp(bed)
		# Once it has begun it goes on until it's nice and damp.
		var short := (want.y if bed.parts.get("toy_wets", false) else want.x) - float(bed.data.get("moisture", 1.0))
		bed.parts["toy_wets"] = short > 0.0
		if want.x > 0.0 and short > most:
			best = bed
			most = short
	return best


## The nearest barrel or tank with water in it. [null, true] when they're all empty, [null, false] when there's none.
static func drink(base: Base, at: Vector3) -> Array:
	var best: Base.Piece = null
	var any := false
	for p: Base.Piece in base.water._units:
		if p.kind in Waterworks.STORES and p.pos.distance_to(at) <= DRINK:
			any = true
			if Waterworks.fills(p) > 0 and (best == null or p.pos.distance_squared_to(at) < best.pos.distance_squared_to(at)):
				best = p
	return [best, any]


## A toy planted this: two stars at most, and nothing new comes of it. The garden
## asks for "toy".
static func helped(plot: Dictionary) -> void:
	plot["toy"] = true


## The snail's water counts the same, but only on a day no paw brought any. A can of water by
## paw makes it all good again, see `by_paw`.
static func watered(bed: Base.Piece) -> void:
	if int(bed.data.get("paw_day", 0)) == Clock.day():
		return
	for plot: Dictionary in bed.data.plots:
		var crop: String = plot.get("crop", "")
		if Items.CROPS.has(crop) and float(plot.grown) < 1.0 and not plot.get("toy", false):
			plot["toy"] = true
			plot["snail"] = true


## Somebody watered this bed themselves: what they planted is theirs again, snail or not.
static func by_paw(bed: Base.Piece) -> void:
	bed.data["paw_day"] = Clock.day()
	for plot: Dictionary in bed.data.plots:
		if plot.has("snail"):
			plot.erase("snail")
			plot.erase("toy")


## A plant somebody grew that still waits for its name: the crab leaves it to them.
## AT THE JOIN with src/own_plants this one line becomes: return crop in nameless or OwnGarden.wants_name(crop)
static func unnamed(crop: String) -> bool:
	return crop in nameless


static var nameless: Array[String] = []         # for tests


# ------------------------------------------------------------------ what comes back with it

static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	if p.kind == TidyData.MOLE:
		var seeds: Dictionary = p.data.get("seeds", {})
		for seed: Variant in seeds:
			cost[seed] = int(cost.get(seed, 0)) + int(seeds[seed])


static func is_seed(item: String) -> bool:
	return Tidy.carries(item) and Items.CROPS.has(Items.LIST[item].get("crop", ""))


static func seeds_in(p: Base.Piece) -> int:
	return Tidy.held(p.data.get("seeds", {}))


## Why one would want one, in the shop: what somebody has done by paw until now.
static func reason(idea: String, about: String) -> String:
	var watered_ := int(Save.tally.get("watered", 0))
	var planted := int(Save.tally.get("planted", 0))
	var picked := int(Save.tally.get("harvested", 0))
	match idea:
		"tin_snail":
			return "You've watered %d times. There's a snail for that" % watered_ if watered_ >= CANS else about
		"tin_mole":
			return "You've planted %d times. There's a mole for that" % planted if planted >= 15 else about
		"little_helpers":
			return "You've picked %d times. There's a crab for that" % picked if picked >= 15 else about
	return about
