class_name Garden
## Bed state belongs to the host. Each place keeps its crop even when its mod is away.

const PIECES := ["planter", "compost_bin", "scarecrow", "greenhouse", SeaCrops.BED, GrowShelf.KIND]
## Pieces with six places to grow things. A greenhouse is a planter with walls.
const BEDS := ["planter", "greenhouse", SeaCrops.BED, GrowShelf.KIND]
## Sand and moss stay loose after a harvest. Earth wants a hoe.
const LOOSE := [SeaCrops.BED, GrowShelf.KIND]
const PLACES := 6
const SOIL := 0.415
const CAN_WATER := 0.30
const AUTO_LOW := 0.37
const AUTO_WATER := 0.56
## A shower soaks an open bed this much a day at full rain, up to AUTO_WATER, where
## every crop is happy. A short light shower still does most of a can's work.
const RAIN_SOAK := 12.0
const RICH_HARVESTS := 4
const COMPOST_ROOM := 8
const COMPOST_DAYS := 0.24
const GULL_REACH := 12.0
const GULL_DINE := 7.0
const GULL_LEAVE := 3.5
const WET_OFFSET := Vector3(0, 0.6, 0)
const RANGES := {"dry": Vector2(0.23, 0.57), "middle": Vector2(0.36, 0.73), "thirsty": Vector2(0.53, 0.91)}
const STAGES := ["just planted", "sprouting", "leafy", "in flower", "ripe"]
const STARS := ["", "one star", "two stars", "three stars"]
const CROSSES := {
	"daisy/poppy": "peachbloom",
	"bluebell/tulip": "plum_bell",
	"lavender/sunflower": "honey_spire",
}
const NEIGHBORS := [[1, 3], [0, 2, 4], [1, 5], [0, 4], [1, 3, 5], [2, 4]]
const ACTIONS := ["plant", "hoe", "water", "feed", "weed", "pick", "chop", "scrap", "compost", "door"]


static func center(slot: int, kind := "planter") -> Vector3:
	if kind == Greenhouse.KIND:
		return Greenhouse.center(slot)
	if kind == SeaCrops.BED:
		return ReefPlanter.center(slot)
	if kind == GrowShelf.KIND:
		return GrowShelf.center(slot)
	return Vector3((slot % 3 - 1) * 0.53, SOIL, -0.22 if slot < 3 else 0.22)


static func at(p: Base.Piece, slot: int) -> Vector3:
	return p.pos + center(slot, p.kind).rotated(Vector3.UP, p.yaw)


static func bed(kind: String) -> bool:
	return kind in BEDS


static func nearest(p: Base.Piece, spot: Vector3) -> int:
	var here := (spot - p.pos).rotated(Vector3.UP, -p.yaw)
	if p.kind == Greenhouse.KIND:
		return Greenhouse.nearest(here)
	if p.kind == GrowShelf.KIND:
		return GrowShelf.nearest(here)
	if p.kind == SeaCrops.BED:
		return ReefPlanter.nearest(here)
	var x := clampi(roundi(here.x / 0.53), -1, 1)
	return x + (1 if here.z < 0.0 else 4)


static func empty(rev := 0, firm := false) -> Dictionary:
	return {"rev": rev, "firm": firm}


static func plant(crop: String, rev := 0, grown := 0.0, care := 0.0) -> Dictionary:
	return {"crop": crop, "rev": rev, "grown": grown, "care": care, "picked": 0}


static func prepare(d: Dictionary) -> void:
	if d.has("plots"):
		return
	var plots: Array[Dictionary] = []
	var crop: String = d.get("crop", "")
	var grown := clampf(d.get("grown", 0.0), 0.0, 1.0)
	var old_wet := float(d.get("water", 0.0))
	var fed: bool = d.get("fed", false)
	for i in PLACES:
		plots.append(empty() if crop.is_empty() else plant(crop, 0, grown, grown * (0.95 if fed else 0.72)))
	d["plots"] = plots
	d["moisture"] = 0.46 if crop.is_empty() else (0.67 if old_wet > 0.0 else 0.18)
	d["rich"] = PLACES if fed else 0
	for key: String in ["crop", "grown", "water", "fed"]:
		d.erase(key)


## Old queues stored recipe indices. New recipes sit before those of mods.
static func shift_old_recipes(rows: Array) -> void:
	for row: Array in rows:
		var queue: Array = row[6].get("queue", [])
		for i in queue.size():
			if queue[i] is int and queue[i] >= Items.first_new_recipe:
				queue[i] += Items.new_recipes


static func crop_of(id: String) -> String:
	return "glow" if id == "glow_bait" else Items.LIST.get(id, {}).get("crop", "")


static func liking(crop: Dictionary) -> Vector2:
	return RANGES.get(crop.get("liking", "middle"), RANGES.middle)


static func stage(grown: float) -> int:
	return 4 if grown >= 1.0 else clampi(int(grown * 4.0), 0, 3)


static func simple(crop: Dictionary) -> bool:
	return crop.get("wet", false) or crop.get("dark", false)


static func wilt(plot: Dictionary, moisture: float) -> bool:
	var crop: Dictionary = Items.CROPS.get(plot.get("crop", ""), {})
	return not crop.is_empty() and not simple(crop) and moisture < liking(crop).x - 0.12


static func stars(plot: Dictionary) -> int:
	var care := float(plot.get("care", 0.0)) / maxf(0.001, plot.get("care_time", plot.get("grown", 0.0)))
	return (3 if not plot.get("toy", false) else Toys.STARS) if care >= 0.86 else (2 if care >= 0.56 else 1)


static func loot(plot: Dictionary) -> Dictionary:
	var id: String = plot.get("crop", "")
	var crop: Dictionary = Items.CROPS.get(id, {})
	if crop.is_empty():
		return {}
	var seed := Items.seed_of(id)
	var result := {}
	var factor: float = [0.36, 0.68, 1.15][stars(plot) - 1]
	for item: String in crop.gives:
		result[item] = int(crop.gives[item]) if simple(crop) and not SeaCrops.is_sea(crop) else maxi(1, roundi(crop.gives[item] * factor))
	if not seed.is_empty() and not result.has(seed):
		result[seed] = 1
	return result


static func compostable(id: String) -> bool:
	if id in ["weed", "fibre", "spoiled_fish"]:
		return true
	if id.begins_with("fish:"):
		var index := id.trim_prefix("fish:")
		return index.is_valid_int() and fish_scrap(index.to_int()) and id == "fish:%d" % index.to_int()
	if id in ["potato", "tomato", "pumpkin", "carrot", "pea", "coconut"] or id in Items.FLOWERS:
		return true
	if id in FieldCrops.PRODUCE or Orchard.FRUIT.values().has(id) or SeaCrops.CROPS.has(id) or id == "kelp":
		return true
	return Items.LIST.get(id, {}).has("food") and not crop_of(id).is_empty()


static func fish_scrap(species: int) -> bool:
	return species >= 0 and species < FishDB.LIST.size() and FishDB.LIST[species].weight.y <= 5.0


static func can_plant(base: Base, p: Base.Piece, crop: Dictionary) -> String:
	if crop.is_empty() or crop.get("wet", false) != base.is_wet(p.pos + WET_OFFSET):
		return "That won't grow here"
	if p.kind == GrowShelf.KIND:
		return "Too bright for glowcaps" if crop.get("dark", false) else ""
	if not crop.get("wet", false) and crop.get("dark", false) != base.is_dark(p.pos):
		return "Too bright for glowcaps" if crop.get("dark", false) else "Too dark. Put a crystal lamp close by"
	return ""


static func moisture_word(crop: Dictionary, moisture: float) -> String:
	if simple(crop):
		return ""
	var range_ := liking(crop)
	if moisture < range_.x:
		return "thirsty"
	if moisture > range_.y:
		return "too wet"
	return "soil feels right"


static func hint(plot: Dictionary, moisture: float, season := "") -> String:
	var id: String = plot.get("crop", "")
	if id.is_empty():
		return "Firm earth. Loosen it with a hoe" if plot.get("firm", false) else "Loose earth"
	var crop: Dictionary = Items.CROPS.get(id, {})
	if crop.is_empty():
		return "Sleeping seed. Its mod is away"
	if plot.has("giant"):
		return "Giant pumpkin    HIT  Chop with an axe"
	if plot.grown >= 1.0:
		var cuts := int(crop.get("cuts", 0)) - int(plot.get("picked", 0)) - 1
		return "%s, ripe, %s    E  %s" % [crop.name, STARS[stars(plot)], "Pick" if cuts <= 0 else "Cut, it grows back"]
	var word := moisture_word(crop, moisture)
	return "%s, %s%s%s" % [crop.name, STAGES[stage(plot.grown)], ", " + word if word else "", ", " + season if season else ""]


## Whether the open air helps or holds back what grows here today.
static func season_word(base: Base, p: Base.Piece, plot: Dictionary) -> String:
	var id: String = plot.get("crop", "")
	if not Items.CROPS.has(id) or float(plot.get("grown", 1.0)) >= 1.0:
		return ""
	if SeaCrops.is_sea(Items.CROPS[id]):
		return SeaCrops.word(id, SeaPlaces.sunny(base, p))
	if simple(Items.CROPS[id]):
		return ""
	return FieldCrops.season_word(id, Seasons.crop_pace(id, outdoors(base, p)))


static func outdoors(base: Base, p: Base.Piece) -> bool:
	if base.is_wet(p.pos + WET_OFFSET) or base.is_dark(p.pos):
		return false
	return base.under_sky(p.pos) and not Seasons.roofed(base, p.pos)


## What the whole bed needs right now, in a few words, shortest first.
static func summary(base: Base, p: Base.Piece) -> String:
	var ripe := 0
	var weeds := 0
	var thirsty := false
	var soggy := false
	var cold := false
	var out := outdoors(base, p)
	var wet := base.is_wet(p.pos + WET_OFFSET)
	for plot: Dictionary in p.data.plots:
		weeds += int(plot.get("weed", false))
		var id: String = plot.get("crop", "")
		var crop: Dictionary = Items.CROPS.get(id, {})
		if crop.is_empty() or plot.has("giant"):
			continue
		if float(plot.grown) >= 1.0:
			ripe += 1
			continue
		if simple(crop):
			continue
		var span := liking(crop)
		thirsty = thirsty or not wet and p.data.moisture < span.x
		soggy = soggy or p.data.moisture > span.y
		cold = cold or Seasons.crop_pace(id, out) < 0.99
	var words := PackedStringArray()
	if ripe > 0:
		words.append("%d ripe" % ripe)
	if weeds > 0:
		words.append("a weed" if weeds == 1 else "%d weeds" % weeds)
	if thirsty:
		words.append("needs water")
	elif soggy:
		words.append("too wet")
	if cold:
		words.append("waiting for warmer days")
	var list := Array(words)
	list.sort_custom(func(a: String, b: String) -> bool: return a.length() < b.length())
	return ", ".join(PackedStringArray(list))


static func wants_water(p: Base.Piece) -> bool:
	if not bed(p.kind) or p.data.moisture >= AUTO_LOW:
		return false
	for plot: Dictionary in p.data.plots:
		var crop: Dictionary = Items.CROPS.get(plot.get("crop", ""), {})
		if not crop.is_empty() and not simple(crop) and plot.grown < 1.0:
			return true
	return false


static func sprinkle(p: Base.Piece) -> void:
	p.data.moisture = maxf(p.data.moisture, AUTO_WATER)


static func roll(id: int, place: int, turn: int, salt: int) -> float:
	return float(hash(Vector4i(id, place, turn, salt)) % 10000) / 10000.0


static func advance(base: Base, p: Base.Piece, seconds: float, growth: float) -> bool:
	if p.kind == "compost_bin":
		var d := p.data
		if not d.has("compost_left"):
			return false
		d.compost_left -= seconds * growth / Clock.DAY
		if d.compost_left > 0.0:
			return false
		d.erase("compost_left")
		d.erase("compost_due")
		d["compost_ready"] = ceili(float(d.get("scraps", 0)) / 2.0)
		d.erase("scraps")
		return true

	var elapsed: float = p.parts.get("garden_elapsed", 0.0) + seconds
	if elapsed < float(p.parts.get("garden_every", 0.5 + (p.id % 4) * 0.5)):
		p.parts["garden_elapsed"] = elapsed
		return false
	p.parts["garden_elapsed"] = 0.0
	p.parts["garden_every"] = 2.0
	var d := p.data
	var wet := base.is_wet(p.pos + WET_OFFSET)
	var dark := not wet and p.kind != GrowShelf.KIND and base.is_dark(p.pos)
	var open := not wet and not dark and base.under_sky(p.pos)
	var sea := wet and SeaCrops.in_bed(p.data)
	var sunny := sea and SeaPlaces.sunny(base, p)
	var glow := GrowShelf.light(base, p)
	var indoors := base.is_room(Pieces.cell_of(p.pos + Vector3.UP * 0.2))     # no wind, no gulls
	var sheltered := indoors or not open and base.world.wind_sheltered(p.pos + WET_OFFSET)
	var outside := open and not Seasons.roofed(base, p.pos)     # for the seasons
	var glass := open and not outside                           # cocoa wants it
	var from := Clock.now - elapsed
	var before: PackedInt64Array = p.parts.get("garden_skin", PackedInt64Array())
	if before.is_empty():
		before = skin(d)
	var old_turn: int = d.get("garden_turn", -1)
	# Sleeping crosses the same moisture and light changes as staying up.
	var left := elapsed
	while left > 0.0001:
		var step := minf(left, Clock.DAY / 32.0)
		var middle := from + step * 0.5
		var sun := maxf(0.0, Clock.sun(middle))
		var air := Wind.sample(p.pos, Wind.weather(middle, Clock.DAY), sheltered, wet).length()
		var drying := (0.11 + 0.46 * sun + air * (0.22 + 0.24 * sun)) * (1.0 if open and not indoors else 0.54)
		var moisture: float = d.moisture
		var rain := Weather.rain_at(p.pos + WET_OFFSET, base.world, middle) if open else 0.0
		if rain > 0.0:
			d.moisture = maxf(moisture, minf(AUTO_WATER, moisture + rain * RAIN_SOAK * step / Clock.DAY))
		elif not wet:
			d.moisture = clampf(moisture - drying * step / Clock.DAY, 0.0, 1.0)
		_grow(d, step * growth, (moisture + d.moisture) * 0.5, sun, wet, dark, open, outside, middle, glass, sunny, glow)
		if not dark and (not wet or sea):
			_events(p, floori(from / (Clock.DAY / 8.0)), floori((from + step) / (Clock.DAY / 8.0)))
		from += step
		left -= step
	var gull_changed := _gulls(base, p, open and p.kind != Greenhouse.KIND and not indoors, old_turn != int(d.get("garden_turn", -1)))
	var after := skin(d)
	p.parts["garden_skin"] = after
	return gull_changed or before != after


static func _grow(d: Dictionary, seconds: float, moisture: float, sun: float, wet: bool, dark: bool, open: bool, outside := false, at := Clock.now, glass := true, sunny := true, glow := Vector2.ZERO) -> void:
	var weeds := 0
	for plot: Dictionary in d.plots:
		weeds += int(plot.get("weed", false))
	var speed_weeds := maxf(0.44, 1.0 - weeds * 0.10)
	var light := (0.72 + 0.28 * sun) if open else (0.58 + 0.22 * sun)
	light = lerpf(light, GrowShelf.LAMP_LIGHT, glow.x) + glow.y
	for plot: Dictionary in d.plots:
		var crop: Dictionary = Items.CROPS.get(plot.get("crop", ""), {})
		if crop.is_empty() or plot.grown >= 1.0 or crop.get("wet", false) != wet:
			continue
		if crop.get("dark", false) != dark:
			continue
		var speed := 1.0
		var care := 0.72
		if SeaCrops.is_sea(crop):
			var grows := SeaCrops.growth(d, plot, sunny)
			speed = grows.x
			care = grows.y
		elif not simple(crop):
			var range_ := liking(crop)
			var damp := smoothstep(range_.x - 0.12, range_.x, moisture) * (1.0 - 0.66 * smoothstep(range_.y, range_.y + 0.15, moisture))
			speed = damp * speed_weeds * light * (1.14 if d.rich > 0 else 1.0) * (0.8 if plot.get("weed", false) else 1.0)
			care = 0.43 * damp + (0.28 if d.rich > 0 else 0.0) + 0.15 * (speed_weeds if not plot.get("weed", false) else 0.0) + 0.14 * (1.0 if open else 0.48)
		var duration: float = crop.days * Clock.DAY if crop.has("days") else crop.seconds
		speed *= Seasons.crop_pace(plot.crop, outside, at) * Greenhouse.pace(plot.crop, glass)
		if plot.get("picked", 0) > 0:
			duration *= 0.65
		var change := minf(1.0 - plot.grown, seconds * speed / duration)
		var effort := maxf(change, minf(1.0 - plot.grown, seconds / duration * 0.35))
		plot["care_time"] = plot.get("care_time", plot.grown) + effort
		plot.grown += change
		plot.care = plot.get("care", 0.0) + effort * care


## Only send changes players can see. Saves keep the exact progress and moisture.
static func skin(d: Dictionary) -> PackedInt64Array:
	var moisture: float = d.moisture
	var result := PackedInt64Array([int(moisture * 5.0), int(d.rich > 0)])
	for plot: Dictionary in d.plots:
		var crop: Dictionary = Items.CROPS.get(plot.get("crop", ""), {})
		var bits := stage(plot.get("grown", 0.0))
		bits |= int(plot.get("weed", false)) << 3
		bits |= int(plot.get("firm", false)) << 4
		bits |= (int(plot.get("giant", -1)) + 1) << 5
		if not crop.is_empty() and not simple(crop):
			var span := liking(crop)
			bits |= int(moisture < span.x - 0.12) << 8
			bits |= int(moisture < span.x) << 9
			bits |= int(moisture > span.y) << 10
		result.append(bits | int(not crop.is_empty()) << 11 | int(plot.rev) << 12)
	return result


static func _events(p: Base.Piece, before: int, turn: int) -> void:
	if before == turn or turn <= p.data.get("garden_turn", -1):
		return
	p.data["garden_turn"] = turn
	# A bed saved with fewer plots than usual only grows what it has.
	var plots: Array = p.data.get("plots", [])
	for i in mini(PLACES, plots.size()):
		var plot: Dictionary = plots[i]
		var chance := (0.036 if plot.has("crop") else 0.085) + (0.055 if p.data.get("rich", 0) > 0 else 0.0)
		if not plot.get("weed", false) and not plot.has("giant") and roll(p.id, i, turn, 7) < chance:
			plot["weed"] = true
		for j: int in NEIGHBORS[i]:
			if j > i and j < plots.size():
				_pair(p, i, j, turn)


static func _pair(p: Base.Piece, i: int, j: int, turn: int) -> void:
	var a: Dictionary = p.data.plots[i]
	var b: Dictionary = p.data.plots[j]
	var one: String = a.get("crop", "")
	var two: String = b.get("crop", "")
	if one.is_empty() or two.is_empty() or a.has("giant") or b.has("giant") or a.get("weed", false) or b.get("weed", false):
		return
	if a.get("toy", false) or b.get("toy", false):
		return                          # new plants only come where paws do the work
	if one == "pumpkin" and two == "pumpkin" and a.grown >= 1.0 and b.grown >= 1.0 and stars(a) == 3 and stars(b) == 3:
		if roll(p.id, i * PLACES + j, turn, 17) < 0.25:
			a["giant"] = j
			b["giant"] = i
		return
	if a.grown < 0.75 or b.grown < 0.75 or p.data.moisture < 0.24:
		return
	var name := "%s/%s" % [one, two] if one < two else "%s/%s" % [two, one]
	var flower: String = CROSSES.get(name, "")
	if flower.is_empty() or roll(p.id, i * PLACES + j, turn, 29) >= 0.32:
		return
	for near: int in NEIGHBORS[i] + NEIGHBORS[j]:
		var target: Dictionary = p.data.plots[near]
		if not target.has("crop") and not target.get("firm", false) and not target.get("weed", false):
			p.data.plots[near] = plant(flower, target.rev + 1)
			p.data.plots[near]["crossed"] = true
			return


static func _gulls(base: Base, p: Base.Piece, open: bool, new_turn: bool) -> bool:
	var d := p.data
	var gull: Dictionary = d.get("gull", {})
	if not gull.is_empty():
		if gull.has("off"):
			if Clock.now - gull.off >= GULL_LEAVE:
				d.erase("gull")
				return true
			return false
		if int(gull.slot) >= d.plots.size():
			d.erase("gull")
			return true
		var plot: Dictionary = d.plots[gull.slot]
		var here := Items.CROPS.has(plot.get("crop", "")) and open and not Clock.is_night() and not _watched(base, p) and not _scared(base, p)
		if not here or plot.rev != gull.rev or Clock.now - gull.at >= GULL_DINE:
			gull["off"] = Clock.now
			if here and plot.rev == gull.rev and plot.grown < 0.25:
				var next := empty(plot.rev + 1)
				next["weed"] = plot.get("weed", false)
				next["was"] = plot.crop
				next["pecked"] = true                # a feather stays until something new is planted
				d.plots[gull.slot] = next
			return true
		return false
	if not new_turn or not open or Clock.is_night():
		return false
	var turn: int = d.get("garden_turn", 0)
	for i in mini(PLACES, d.get("plots", []).size()):
		var plot: Dictionary = d.plots[i]
		if not Items.CROPS.has(plot.get("crop", "")) or Clock.now - float(plot.get("sown_at", -1e9)) > Clock.DAY * 0.14 or plot.get("grown", 1.0) >= 0.25:
			continue
		if roll(p.id, i, turn, 41) < 0.12 and not _watched(base, p) and not _scared(base, p):
			d["gull"] = {"slot": i, "rev": plot.rev, "at": Clock.now}
			return true
	return false


static func _watched(base: Base, p: Base.Piece) -> bool:
	for who: Player in base.world.players.values():
		if not who.asleep and who.global_position.distance_squared_to(p.pos) < 36.0:
			return true
	return false


static func _scared(base: Base, p: Base.Piece) -> bool:
	for piece: Base.Piece in base.pieces.values():
		if piece.kind == "scarecrow" and piece.pos.distance_squared_to(p.pos) <= GULL_REACH * GULL_REACH:
			return true
	return false


## `loose` is for sand and sea water, where nothing gets trodden firm.
static func harvest(p: Base.Piece, slot: int, loose := false) -> void:
	var plot: Dictionary = p.data.plots[slot]
	var next := empty(plot.rev + 1, p.kind not in LOOSE and not loose)
	var cuts := int(Items.CROPS[plot.crop].get("cuts", 0))
	if int(plot.picked) + 1 < cuts:
		next = plant(plot.crop, plot.rev + 1, 0.45, 0.0)      # cut like hair, it grows back
		next.picked = int(plot.picked) + 1
		next["care"] = 0.45 * float(plot.care) / maxf(1.0, plot.get("care_time", 1.0))
	if plot.crop == "tomato" and plot.picked < 2:
		next = plant("tomato", plot.rev + 1, 0.53, 0.0)
		next.picked = plot.picked + 1
		next["care"] = 0.53 * float(plot.care) / maxf(1.0, plot.get("care_time", 1.0))
	next["weed"] = plot.get("weed", false)
	if next.has("crop"):
		for mark: String in ["toy", "snail"]:
			if plot.has(mark):
				next[mark] = plot[mark]
	else:
		next["was"] = plot.crop          # a wind-up mole plants the same again
	p.data.plots[slot] = next
	p.data.rich = maxi(0, p.data.rich - 1)


static func request(base: Base, p: Base.Piece, who: Player, with: Dictionary) -> String:
	var action: Variant = with.get("action")
	var slot: Variant = with.get("slot")
	var rev: Variant = with.get("rev")
	var item: Variant = with.get("item")
	if action is not String or action not in ACTIONS or slot is not int or slot < 0 or slot >= PLACES or rev is not int or item is not String or item.length() > 80:
		return "That won't work"
	if p == null or who == null or not (bed(p.kind) or p.kind == "compost_bin"):
		return "It's gone"
	if action == "door":
		if p.kind != Greenhouse.KIND or who.asleep or who.frozen or not who.eye().is_finite():
			return "That won't work"
		if Engine.get_physics_frames() < int(base.garden_last.get(who.id, -100)) + 10:
			return "One thing at a time"
		base.garden_last[who.id] = Engine.get_physics_frames()
		return Greenhouse.toggle_door(base, p, who)
	var point := at(p, slot) if bed(p.kind) else p.pos + Vector3.UP * 0.65
	var reach := Hands.ARM + (0.25 if not who.local else 0.0)
	if who.asleep or who.frozen or not who.eye().is_finite() or who.eye().distance_squared_to(point) > reach * reach:
		return "Move closer"
	var peer := who.id
	var frame := Engine.get_physics_frames()
	if frame < int(base.garden_last.get(peer, -100)) + 10:
		return "One thing at a time"
	base.garden_last[peer] = frame
	if p.kind == "compost_bin":
		return _bin(base, p, peer, action, item)
	var tool: String = {"hoe": "hoe", "water": "can", "chop": "axe"}.get(action, "")
	if not tool.is_empty() and (who.held != tool or who.local and Save.tool_for(tool).is_empty()):
		return "Hold the right tool"
	var d := p.data
	var plot: Dictionary = d.plots[slot]
	if plot.rev != rev and action not in ["water", "feed"]:
		return "That spot just changed"
	match action:
		"plant":
			if plot.has("crop") or plot.get("firm", false) or plot.get("weed", false):
				return "This place needs clearing"
			var id := crop_of(item)
			var why := can_plant(base, p, Items.CROPS.get(id, {}))
			if why:
				return why
			d.plots[slot] = plant(id, rev + 1)
			d.plots[slot]["sown_at"] = Clock.now
			base._count_placement(peer, "planted")
		"hoe":
			if plot.has("crop") or not plot.get("firm", false):
				return "The earth is loose enough"
			plot.firm = false
		"water":
			if base.is_wet(p.pos + WET_OFFSET) or d.moisture >= 0.99:
				return "The bed is wet enough"
			if who.can_salt:
				return "Plants need fresh water"
			if who.can_water <= 0 or who.can_water > who.can_room():
				return "Your can is empty"
			who.can_water -= 1
			base.water._can.rpc_id(peer, who.can_water, false)
			d.moisture = minf(1.0, d.moisture + CAN_WATER)
			Toys.by_paw(p)
			base._count_placement(peer, "watered")
		"feed":
			if item != "compost" or d.rich >= RICH_HARVESTS or base.is_wet(p.pos + WET_OFFSET) and not SeaCrops.tended(p):
				return "The bed has enough"
			d.rich = RICH_HARVESTS
		"weed":
			if not plot.get("weed", false):
				return "The weed is gone"
			if who.local and not Save.room_for({"weed": 1}):
				return "Your pack is full"
			plot.weed = false
			base._give.rpc_id(peer, {"weed": 1})
			base._garden_pop.rpc(p.id, slot, 0)
		"pick", "chop":
			var giant := plot.has("giant")
			if not Items.CROPS.has(plot.get("crop", "")) or plot.grown < 1.0 or giant != (action == "chop"):
				return "There's nothing to pick here"
			var got := {"pumpkin": 14, "seed_pumpkin": 3} if giant else loot(plot)
			base.animals.improve(at(p, slot), got)
			SeaGuests.improve(base, p, got)
			if who.local and not Save.room_for(got):
				return "Your pack is full"
			if giant:
				harvest(p, plot.giant)
				base._count_placement(peer, "giant_pumpkin")
			elif plot.get("crossed", false):
				base._count_placement(peer, "garden_cross")
			harvest(p, slot, base.is_wet(p.pos + WET_OFFSET))
			base._count_placement(peer, "harvested")
			base._give.rpc_id(peer, got)
			base._garden_pop.rpc(p.id, slot, stars(plot))
		_:
			return "That belongs in the compost bin"
	base._tell(p)
	return ""


static func _bin(base: Base, p: Base.Piece, peer: int, action: String, item: String) -> String:
	var d := p.data
	var ready: int = d.get("compost_ready", 0)
	var scraps: int = d.get("scraps", 0)
	if action == "compost":
		if ready <= 0:
			return "The compost needs time"
		if peer == 1 and not Save.room_for({"compost": ready}):
			return "Your pack is full"
		d.erase("compost_ready")
		base._give.rpc_id(peer, {"compost": ready})
	elif action == "scrap" and compostable(item):
		if ready > 0 or scraps >= COMPOST_ROOM:
			return "The bin is full"
		d["scraps"] = scraps + 1
		if scraps == 1:
			d["compost_left"] = COMPOST_DAYS
			Compost.started(d)
	else:
		return "Use weeds, spare crops, fibre or small fish"
	d["lid_at"] = Clock.now
	base._tell(p)
	return ""
