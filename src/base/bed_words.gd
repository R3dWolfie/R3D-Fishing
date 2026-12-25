class_name BedWords
## What a place in a bed says: one line, what it is and the one thing worth knowing now. The
## keys are the second line, and there's no third. Only words: the rules stay in Garden.

## How high the sun is over a whole day, on average, for guessing how fast a crop grows.
const SUN := 0.43
## What an open bed loses in a whole day, on average, see Garden.advance.
const DRIES := 0.42


## Seconds until a growing crop is ripe at today's pace, or INF if it isn't growing.
static func left_seconds(base: Base, p: Base.Piece, plot: Dictionary) -> float:
	var id: String = plot.get("crop", "")
	var crop: Dictionary = Items.CROPS.get(id, {})
	if crop.is_empty() or float(plot.get("grown", 1.0)) >= 1.0:
		return INF
	var d := p.data
	var wet := base.is_wet(p.pos + Garden.WET_OFFSET)
	var dark := not wet and base.is_dark(p.pos)
	if p.kind == GrowShelf.KIND:
		dark = false
	if crop.get("wet", false) != wet or not wet and crop.get("dark", false) != dark:
		return INF
	var open := not wet and not dark and base.under_sky(p.pos)
	var outside := open and not Seasons.roofed(base, p.pos)
	var speed := 1.0
	if not Garden.simple(crop):
		var span := Garden.liking(crop)
		var moisture: float = d.moisture
		var damp := smoothstep(span.x - 0.12, span.x, moisture) * (1.0 - 0.66 * smoothstep(span.y, span.y + 0.15, moisture))
		var weeds := 0
		for other: Dictionary in d.plots:
			weeds += int(other.get("weed", false))
		var glow := GrowShelf.light(base, p)
		var light := lerpf((0.72 + 0.28 * SUN) if open else (0.58 + 0.22 * SUN), GrowShelf.LAMP_LIGHT, glow.x) + glow.y
		speed = damp * maxf(0.44, 1.0 - weeds * 0.10) * light * (1.14 if d.rich > 0 else 1.0) * (0.8 if plot.get("weed", false) else 1.0)
	elif SeaCrops.is_sea(crop):
		speed = SeaCrops.growth(d, plot, SeaPlaces.sunny(base, p)).x
	speed *= Seasons.crop_pace(id, outside) * Greenhouse.pace(id, open and not outside) * Rules.much("growth")
	if speed < 0.03:
		return INF
	var duration: float = crop.days * Clock.DAY if crop.has("days") else float(crop.seconds)
	if int(plot.get("picked", 0)) > 0:
		duration *= 0.65
	return (1.0 - float(plot.grown)) * duration / speed


## How many pieces of these kinds stand within reach. Looked up again only now and then,
## since it walks the whole base.
static func near(base: Base, p: Base.Piece, kinds: Array, reach: float) -> int:
	var key := "grow_near_" + "_".join(PackedStringArray(kinds))
	var seen: Array = p.parts.get(key, [-10000, 0])
	var now := Time.get_ticks_msec()
	if now - int(seen[0]) < 1000:
		return seen[1]
	var n := 0
	for other: Base.Piece in base.pieces.values():
		if other.kind in kinds and other.pos.distance_squared_to(p.pos) <= reach * reach:
			n += 1
	p.parts[key] = [now, n]
	return n


## The one line about a place: what it is, and the one thing about it that matters now. All the
## rest can be seen: dry earth is pale, rich earth is dark, and the best ones have a star.
static func line(base: Base, p: Base.Piece, i: int) -> String:
	var plot: Dictionary = p.data.plots[i]
	var id: String = plot.get("crop", "")
	if id.is_empty():
		return _earth(base, p, plot)
	var crop: Dictionary = Items.CROPS.get(id, {})
	if crop.is_empty():
		return "Sleeping seed. Its mod is away"
	if plot.has("giant"):
		return "Giant pumpkin"
	var fresh := OwnGarden.wants_name(id)
	if fresh and OwnGarden.ripe(plot):
		return OwnPlants.auto_name(id)
	var now := state(base, p, plot)
	if fresh:
		return "Something new" + (", " + now if not now.begins_with("ripe") else "")
	return "%s, %s" % [crop.name, now]


static func _earth(base: Base, p: Base.Piece, plot: Dictionary) -> String:
	if plot.get("weed", false):
		return "A weed"
	if plot.get("firm", false):
		return "Firm earth, it needs a hoe"
	if plot.get("pecked", false):
		return "A gull took it. A scarecrow keeps them off"
	if base.is_wet(p.pos + Garden.WET_OFFSET):
		return SeaPlaces.words(SeaPlaces.sunny(base, p))
	return "Loose earth"


## In a few words, the most pressing first: a weed, water, the wrong place, or when it's ripe.
static func state(base: Base, p: Base.Piece, plot: Dictionary) -> String:
	var id: String = plot.crop
	var crop: Dictionary = Items.CROPS[id]
	if plot.get("weed", false):
		return "a weed is in the way"
	if float(plot.get("grown", 0.0)) >= 1.0:
		return "ripe"
	if SeaCrops.is_sea(crop):
		if not SeaCrops.happy(id, SeaPlaces.sunny(base, p)):
			return SeaCrops.word(id, SeaPlaces.sunny(base, p))
	elif not Garden.simple(crop):
		var span := Garden.liking(crop)
		var out := Garden.outdoors(base, p)
		if p.data.moisture < span.x and not (out and Weather.rain_at(p.pos + Garden.WET_OFFSET, base.world, Clock.now) > 0.0):
			return "thirsty"
		if p.data.moisture > span.y:
			return "too wet, so it's slow"
		if not Greenhouse.note(base, p, id).is_empty():
			return "it wants a greenhouse"
		if Seasons.crop_pace(id, out) < 0.99:
			return "it's too cold out here"
	var lamps := GrowShelf.lamp_words(base, p)
	if lamps:
		return lamps
	var left := left_seconds(base, p, plot)
	if left == INF:
		return "it won't grow here"
	return "ripe " + GrowWords.when(left) + (", with water" if runs_dry(base, p, crop, left) else "")


## The bed will be too dry before it's ripe, unless somebody or something waters it.
static func runs_dry(base: Base, p: Base.Piece, crop: Dictionary, left: float) -> bool:
	if Garden.simple(crop) or p.kind == GrowShelf.KIND or near(base, p, ["sprinkler", TidyData.SNAIL], 9.0) > 0:
		return false
	var a_day := DRIES * (1.0 if Garden.outdoors(base, p) else 0.54)
	return p.data.moisture - a_day * left / Clock.DAY < Garden.liking(crop).x - 0.06


## Would another can of water do this bed good? Not when it's only getting too wet from it.
static func drinks(p: Base.Piece) -> bool:
	var high := 0.70
	for plot: Dictionary in p.data.plots:
		var crop: Dictionary = Items.CROPS.get(plot.get("crop", ""), {})
		if not crop.is_empty() and not Garden.simple(crop) and float(plot.get("grown", 1.0)) < 1.0:
			if p.data.moisture < Garden.liking(crop).x:
				return true
			high = minf(high, Garden.liking(crop).y)
	return p.data.moisture < high - 0.12


## As wet as a can may make it: up to where the first of its plants would have enough.
static func enough(p: Base.Piece) -> float:
	var high := 1.0
	for plot: Dictionary in p.data.plots:
		var crop: Dictionary = Items.CROPS.get(plot.get("crop", ""), {})
		if not crop.is_empty() and not Garden.simple(crop) and float(plot.get("grown", 1.0)) < 1.0:
			high = minf(high, Garden.liking(crop).y - 0.02)
	return high


## The scarecrow says how many beds it keeps the gulls off.
static func scarecrow(base: Base, p: Base.Piece) -> String:
	var beds := near(base, p, ["planter"], Garden.GULL_REACH)
	if beds == 0:
		return "Scarecrow. No beds within %d m to guard" % int(Garden.GULL_REACH)
	return "Scarecrow, keeping gulls off %d %s" % [beds, "bed" if beds == 1 else "beds"]
