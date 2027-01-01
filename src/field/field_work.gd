class_name FieldWork
extends RefCounted
## What the tractor's tools do to the fields under them. The host does it, a few times a second, while somebody
## drives: standing still nothing happens, and with an empty jar neither. A bed is changed the way paws change it.

const EVERY := 0.2
const REACH := Vector2(1.0, 0.62)    # how far from the middle of its tool a place may be, across and along
const DRINK := 0.34
const SPRAYS := 40.0                 # fields one barrel is good for
const AGAIN := 4.0                   # seconds before the same field gets more water


static func at_it(t: Tractor) -> bool:
	return Time.get_ticks_msec() * 0.001 < t.busy


## The fields near its tool.
static func under(t: Tractor) -> Array:
	var at := t.global_transform * TractorModel.TOOL_AT
	return t.yard.world.fields.rows().filter(func(p: Base.Piece) -> bool: return p.pos.distance_squared_to(at) < 5.3)


static func over(t: Tractor) -> bool:
	for p: Base.Piece in under(t):
		for i in Garden.PLACES:
			if _reaches(t, FieldRow.at(p, i), 0.5):
				return true
	return false


static func _reaches(t: Tractor, at: Vector3, more := 0.0) -> bool:
	var here := t.global_transform.affine_inverse() * at - TractorModel.TOOL_AT
	return absf(here.x) < REACH.x and absf(here.z) < REACH.y + more and absf(here.y) < 0.8


## Host. [[field, place], ...] of what was done, for everybody to see.
static func work(t: Tractor) -> Array:
	var did: Array = []
	if t.berth != Ship.Berth.FREE or t.crew[0] == 0 or t.empty() or t.motion.length() < 0.2:
		return did
	var base := t.yard.world.base
	var items_were := t.items.hash()
	for p: Base.Piece in under(t):
		var changed := false
		for i in Garden.PLACES:
			if i >= p.data.plots.size() or not _reaches(t, FieldRow.at(p, i)):
				continue
			if t.tool == Tractor.WATER:
				if _water(t, p):
					did.append([p.id, i])
					changed = true
				break
			if _place(t, base, p, i):
				did.append([p.id, i])
				changed = true
		if changed:
			base._tell(p)
	if t.items.hash() != items_were or not did.is_empty() and t.tool == Tractor.WATER:
		t.yard._publish(t)
	return did


static func _place(t: Tractor, base: Base, p: Base.Piece, i: int) -> bool:
	var plot: Dictionary = p.data.plots[i]
	match t.tool:
		Tractor.PLOUGH:
			var weed: bool = plot.get("weed", false)
			if not weed and (plot.has("crop") or not plot.get("firm", false)):
				return false
			if weed:
				plot.weed = false
				_load(t, {"weed": 1})           # no room for it, no weed: it's ploughed in
			if not plot.has("crop"):
				plot.firm = false
			return true
		Tractor.SOW:
			return _sow(t, base, p, i)
		Tractor.PICK:
			return _pick(t, base, p, i)
	return false


static func _sow(t: Tractor, base: Base, p: Base.Piece, i: int) -> bool:
	if p.data.rich <= 0 and t.items.has("compost"):
		_spend(t, "compost")
		p.data.rich = Garden.RICH_HARVESTS
	var plot: Dictionary = p.data.plots[i]
	if plot.has("crop") or plot.get("firm", false) or plot.get("weed", false):
		return false
	var seed := next_seed(t, plot)
	var id := Garden.crop_of(seed)
	if id.is_empty() or not Garden.can_plant(base, p, Items.CROPS.get(id, {})).is_empty():
		return false
	_spend(t, seed)
	p.data.plots[i] = Garden.plant(id, int(plot.rev) + 1)
	p.data.plots[i]["sown_at"] = Clock.now
	base._count_placement(t.crew[0], "planted")
	return true


## What grew here before, if there's seed of it, else what there's most of.
static func next_seed(t: Tractor, plot := {}) -> String:
	var was := Items.seed_of(str(plot.get("was", "")))
	if not was.is_empty() and t.items.has(was):
		return was
	var best := ""
	for item: String in t.items:
		var id := Garden.crop_of(item)
		if id.is_empty() or item == "glow_bait" or Garden.simple(Items.CROPS.get(id, {"wet": true})) or not t.items.has(item):
			continue
		if best.is_empty() or int(t.items[item]) > int(t.items[best]) or t.items[item] == t.items[best] and item < best:
			best = item
	return best


static func _water(t: Tractor, p: Base.Piece) -> bool:
	if t.water <= 0.0 or Clock.now - float(p.parts.get("sprayed", -99.0)) < AGAIN and Clock.now >= float(p.parts.get("sprayed", -99.0)) or not BedWords.drinks(p):
		return false
	p.parts["sprayed"] = Clock.now
	t.water = maxf(0.0, t.water - 1.0 / SPRAYS)
	p.data.moisture = clampf(p.data.moisture + DRINK, p.data.moisture, maxf(p.data.moisture, BedWords.enough(p)))
	t.yard.world.base._count_placement(t.crew[0], "watered")
	return true


static func _pick(t: Tractor, base: Base, p: Base.Piece, i: int) -> bool:
	var plot: Dictionary = p.data.plots[i]
	if not Items.CROPS.has(plot.get("crop", "")) or float(plot.get("grown", 0.0)) < 1.0 or plot.has("giant") or OwnGarden.wants_name(plot.crop):
		return false
	var got := Garden.loot(plot)
	base.animals.improve(FieldRow.at(p, i), got)
	if not _load(t, got):
		return false
	t.yard.world.fields.boxes.picked(got)
	Garden.harvest(p, i)
	base._count_placement(t.crew[0], "harvested")
	return true


static func _load(t: Tractor, got: Dictionary) -> bool:
	var after := Base.store_put(t.items, got, t.slots() - t.cargo_reserved)
	if after.is_empty():
		return false
	t.items = after
	return true


static func _spend(t: Tractor, item: String) -> void:
	t.items[item] = int(t.items[item]) - 1
	if t.items[item] <= 0:
		t.items.erase(item)


# ------------------------------------------------------------------ for whoever drives

## One line: what's hooked on and what matters about it now.
static func words(t: Tractor) -> String:
	if t.empty():
		return "The jar is empty. It crawls home to its shed, the tools rest"
	match t.tool:
		Tractor.PLOUGH:
			return "Plough: pulls weeds and loosens firm earth"
		Tractor.SOW:
			var seed := next_seed(t)
			return "Seeder: %s, %d left" % [Items.name_of(seed).to_lower(), int(t.items[seed])] if not seed.is_empty() else "Seeder: no seeds on the trailer yet"
		Tractor.WATER:
			return "Water barrel: good for %d fields" % roundi(t.water * SPRAYS) if t.water > 0.01 else "Water barrel: empty. It fills in the shed"
	var full := Base.store_put(t.items, {"carrot": 1, "seed_carrot": 1, "pea": 1}, t.slots() - t.cargo_reserved).is_empty()
	return "Picker: the trailer is full" if full else "Picker: takes what's ripe, %d on the trailer" % TractorShed.count(PackOrder.only(t.items, TractorShed.takes))
