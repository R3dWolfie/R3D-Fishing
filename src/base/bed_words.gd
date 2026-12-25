class_name BedWords
## What a bed and its places say beyond the crop's name: when it will be ripe, the stars it
## is heading for, rich earth, a gull's visit, flowers that may cross and pumpkins that may
## grow giant. Only words: the rules stay in Garden.

## How high the sun is over a whole day, on average, for guessing how fast a crop grows.
const SUN := 0.43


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


## "Ripe this evening, two stars so far. Compost for three"
static func outlook(base: Base, p: Base.Piece, plot: Dictionary) -> String:
	var crop: Dictionary = Items.CROPS.get(plot.get("crop", ""), {})
	if crop.is_empty() or plot.has("giant") or float(plot.get("grown", 1.0)) >= 1.0:
		return ""
	var left := left_seconds(base, p, plot)
	var text := "Ripe " + GrowWords.when(left) if left < INF else ("Waiting for water" if Garden.moisture_word(crop, p.data.moisture) == "thirsty" else "Not growing")
	if Garden.simple(crop) and not SeaCrops.is_sea(crop) or float(plot.grown) < 0.12:
		return text
	var stars := Garden.stars(plot)
	text += ", %s so far" % Garden.STARS[stars]
	if plot.get("toy", false):
		text += ". Water it yourself for more" if plot.has("snail") else ". Two at best, a toy planted it"
	elif stars < 3 and p.data.rich <= 0:
		text += ". Compost for three"
	return text


## Rich earth, for the bed's last line.
static func soil(p: Base.Piece) -> String:
	var rich: int = p.data.get("rich", 0)
	if rich <= 0:
		return ""
	return "rich earth for %d more %s" % [rich, "harvest" if rich == 1 else "harvests"]


## The bed's last line with rich earth after what it needs, and the next step up from the
## watering can when it's thirsty and nothing waters it yet.
static func bed_line(summary: String, p: Base.Piece, base: Base = null) -> String:
	var rich := soil(p)
	var line := summary if rich.is_empty() else (rich if summary.is_empty() else summary + ", " + rich)
	if base == null or not summary.contains("needs water"):
		return line
	if p.kind != Greenhouse.KIND and Garden.outdoors(base, p) and Weather.rain_at(p.pos + Garden.WET_OFFSET, base.world, Clock.now) > 0.0:
		return line.replace("needs water", "the rain is watering it")
	if p.id > 0 and p.kind != GrowShelf.KIND and near(base, p, ["sprinkler", "garden_pump"], Base.SPRINKLER_REACH) == 0:
		line += "\nA sprinkler by a rain barrel would water it for you" if near(base, p, ["sprinkler"], Base.SPRINKLER_FAR) == 0 else "\nThe sprinkler reaches this far with sparks beside it"
	return line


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


## What compost would do here, for the key line.
static func compost_keys(p: Base.Piece) -> String:
	if p.data.rich >= Garden.RICH_HARVESTS:
		return "\nThe earth is rich for %d more harvests" % p.data.rich
	return "    LMB  Add compost, rich for %d harvests" % Garden.RICH_HARVESTS


## One note about this place: a gull's visit, a flower that may cross, a pumpkin that may grow giant.
static func note(p: Base.Piece, i: int) -> String:
	var plots: Array = p.data.plots
	var plot: Dictionary = plots[i]
	var id: String = plot.get("crop", "")
	if id.is_empty():
		return "A gull took the seedling here. A scarecrow keeps them off" if plot.get("pecked", false) else ""
	if plot.has("giant"):
		return ""
	for j: int in Garden.NEIGHBORS[i]:
		var other: Dictionary = plots[j]
		var mate: String = other.get("crop", "")
		if mate.is_empty() or other.has("giant"):
			continue
		if id == "pumpkin" and mate == "pumpkin":
			if float(plot.grown) >= 1.0 and float(other.grown) >= 1.0 and Garden.stars(plot) == 3 and Garden.stars(other) == 3:
				return "Leave these two be and they may grow into one giant"
			return "Two three star pumpkins side by side may grow giant"
		var pair := "%s/%s" % [id, mate] if id < mate else "%s/%s" % [mate, id]
		if Garden.CROSSES.has(pair):
			var words := "May cross with the %s beside it" % Items.name_of(mate).to_lower()
			return words if _free_patch(plots, i, j) else words + ", given a free patch"
	return ""


static func _free_patch(plots: Array, i: int, j: int) -> bool:
	for near: int in Garden.NEIGHBORS[i] + Garden.NEIGHBORS[j]:
		var target: Dictionary = plots[near]
		if not target.has("crop") and not target.get("firm", false) and not target.get("weed", false):
			return true
	return false


## The scarecrow says how many beds it keeps the gulls off.
static func scarecrow(base: Base, p: Base.Piece) -> String:
	var beds := near(base, p, ["planter"], Garden.GULL_REACH)
	if beds == 0:
		return "Scarecrow. No beds within %d m to guard" % int(Garden.GULL_REACH)
	return "Scarecrow, keeping gulls off %d %s" % [beds, "bed" if beds == 1 else "beds"]
