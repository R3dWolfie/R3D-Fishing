class_name ToyWork
extends RefCounted
## The host's side of a toy beside a garden bed. It says first where a toy is going and when it
## gets there, so everybody sees it walk, dig or stretch, and does the thing at that moment: a
## place nobody goes to never changes by itself.

enum Act { GO, DID, SAD }

const OOPS := {TidyData.CRAB: 0.16, TidyData.SNAIL: 0.4, TidyData.MOLE: 0.3}      # how often it goes a little wrong

var tidy: Tidy
var jobs := {}                     # toy -> {"bed", "slot", "due", ...}: what it's on its way to
var _stands := {}                  # toy -> where it stands now
var _free := {}                    # toy -> when it may do something again
var _last := {}                    # toy -> when it did something last
var _place := {}                   # crab -> the place it picked last
var _dry := {}                     # snail -> when it last looked for water in vain


func clear() -> void:
	for map: Dictionary in [jobs, _stands, _free, _last, _place, _dry]:
		map.clear()


func forget(id: int) -> void:
	for map: Dictionary in [jobs, _stands, _free, _last, _place, _dry]:
		map.erase(id)


## It fell asleep, or its bed is gone.
func drop(p: Base.Piece) -> void:
	jobs.erase(p.id)
	_stands.erase(p.id)


## The clock was set to other day lengths.
func shift(by: float) -> void:
	for job: Dictionary in jobs.values():
		job.due = float(job.due) + by
	_free.clear()
	_last.clear()
	_dry.clear()


## Once a second for each toy that's awake and stands at a garden bed.
func step(p: Base.Piece) -> void:
	var job: Dictionary = jobs.get(p.id, {})
	if not job.is_empty():
		if Clock.now < float(job.due):
			return
		jobs.erase(p.id)
		_do(p, job)
	var next := _next(p)
	if next.is_empty():
		return
	jobs[p.id] = next
	tidy.tell_toy(p.id, Act.GO, next)


## What it would do now, with the time it needs to get there, or {}.
func _next(p: Base.Piece) -> Dictionary:
	var beds := tidy.beds_of(p)
	var now := Clock.now
	var free: float = _free.get(p.id, 0.0)
	match p.kind:
		TidyData.CRAB:
			if Tidy.held(p.data.get("out", {})) >= int(TidyData.BASKET[p.kind]):
				return {}
			var place := Toys.ripe(beds, int(_place.get(p.id, -1)), now < free)
			if place.is_empty():
				return {}
			var to := ToyWays.stand(p, place[0], place[1])
			var walk := to.distance_to(_stands.get(p.id, p.pos)) / ToyWays.CRAB_SPEED
			_stands[p.id] = to
			return {"bed": place[0].id, "slot": place[1], "due": maxf(now + walk + 1.1, float(_last.get(p.id, 0.0)) + Toys.WEED), "oops": int(randf() < OOPS[p.kind])}
		TidyData.MOLE:
			var place := Toys.empty(tidy.base, beds, p.data.get("seeds", {}))
			if place.is_empty() or not place[3]:
				return {}
			var plot: Dictionary = place[0].data.plots[place[1]]
			if plot.get("weed", false) and Tidy.held(p.data.get("out", {})) >= int(TidyData.BASKET[p.kind]):
				return {}
			var wrong := int(randf() < OOPS[p.kind])
			return {"bed": place[0].id, "slot": place[1], "seed": place[2], "due": maxf(now + (ToyWays.DIG_WRONG if wrong else ToyWays.DIG), free), "oops": wrong, "turn": randi() % 6, "to": _friend(p)}
		TidyData.SNAIL:
			if now < free:
				return {}
			var bed := Toys.thirsty(tidy.base, beds)
			if bed == null or not _water(p):
				return {}
			var wet := _feet_near(p) if randf() < OOPS[p.kind] else 0
			return {"bed": bed.id, "slot": randi() % Garden.PLACES, "due": now + (ToyWays.SPRAY_FEET if wet else ToyWays.SPRAY), "oops": wet}
	return {}


## Water in its can, or a drink from the nearest barrel.
func _water(p: Base.Piece) -> bool:
	if int(p.data.get("drops", 0)) > 0:
		return true
	if Clock.now < float(_dry.get(p.id, -100.0)) + 5.0:
		return false
	var from: Base.Piece = Toys.drink(tidy.base, p.pos)[0]
	if from == null:
		_dry[p.id] = Clock.now
		return false
	from.data["water"] = Waterworks.fills(from) - 1
	p.data["drops"] = Toys.SPRAYS
	tidy.base._tell(from)
	return true


## Where whoever is closest stands: the mole looks that way.
func _friend(p: Base.Piece) -> Vector3:
	var best := p.pos
	var near := 8.0
	for who: Player in tidy.base.world.players.values():
		var far := who.global_position.distance_to(p.pos)
		if far < near:
			near = far
			best = who.global_position
	return best


## Whose feet are close enough to get wet by mistake.
func _feet_near(p: Base.Piece) -> int:
	for who: Player in tidy.base.world.players.values():
		if not who.asleep and who.global_position.distance_to(p.pos) < 2.3 and absf(who.global_position.y - p.pos.y) < 0.8:
			return who.id
	return 0


## It's there: now the thing happens, if it still can.
func _do(p: Base.Piece, job: Dictionary) -> void:
	var bed: Base.Piece = tidy.base.pieces.get(job.bed)
	var slot := int(job.slot)
	var went := ""
	if bed != null and bed in tidy.beds_of(p) and slot < bed.data.get("plots", []).size():
		match p.kind:
			TidyData.CRAB:
				went = _pick(p, bed, slot)
			TidyData.MOLE:
				went = _plant(p, bed, slot)
			TidyData.SNAIL:
				went = _spray(p, bed)
	_last[p.id] = Clock.now
	if went != "weed":
		_place[p.id] = slot
		_free[p.id] = Clock.now + {TidyData.CRAB: Toys.PICK if went else Toys.WEED, TidyData.MOLE: Toys.PLANT, TidyData.SNAIL: Toys.SPRAY}[p.kind]
	tidy.tell_toy(p.id, Act.DID if went else Act.SAD, job.merged({"item": went}))


## Takes one ripe thing or a weed out of a bed. What it was, or "" when somebody was quicker.
func _pick(p: Base.Piece, bed: Base.Piece, slot: int) -> String:
	var base := tidy.base
	var out: Dictionary = p.data.get_or_add("out", {})
	var plot: Dictionary = bed.data.plots[slot]
	var crop: String = plot.get("crop", "")
	var got := {}
	var shown := ""
	if plot.get("weed", false):
		plot.weed = false
		got = {"weed": 1}
		shown = "weed"
		base._garden_pop.rpc(bed.id, slot, 0)
		tidy.came(got)
	elif Toys.may_pick(plot):
		got = Garden.loot(plot)
		base.animals.improve(Garden.at(bed, slot), got)
		base._garden_pop.rpc(bed.id, slot, Garden.stars(plot))
		Garden.harvest(bed, slot)
		tidy.came(got)
		var seed := Toys.seed_of(crop)
		for item: String in got:
			if shown.is_empty() or item != seed:
				shown = item
		if p.data.get("plants", false):
			_again(bed, slot, crop, seed, got)
		_hand_over(p, bed, seed, got)
	if shown.is_empty():
		return ""
	for item: String in got:
		if int(got[item]) > 0:
			out[item] = int(out.get(item, 0)) + int(got[item])
	base._tell(bed)
	base._tell(p)
	return shown


## A crab from before there were moles still plants the same again by itself.
func _again(bed: Base.Piece, slot: int, crop: String, seed: String, got: Dictionary) -> void:
	var after: Dictionary = bed.data.plots[slot]
	if after.has("crop") or int(got.get(seed, 0)) <= 0:
		return
	got[seed] = int(got[seed]) - 1
	tidy.went({seed: 1})
	bed.data.plots[slot] = Garden.plant(crop, int(after.rev) + 1)
	bed.data.plots[slot]["sown_at"] = Clock.now
	Toys.helped(bed.data.plots[slot])
	if after.get("weed", false):
		bed.data.plots[slot]["weed"] = true


## The mole at the same bed gets the seeds, as far as it can use them.
func _hand_over(p: Base.Piece, bed: Base.Piece, seed: String, got: Dictionary) -> void:
	if int(got.get(seed, 0)) <= 0:
		return
	for other: Base.Piece in tidy.gatherers.values():
		if other.kind != TidyData.MOLE or not bed in tidy.beds_of(other):
			continue
		var n := mini(int(got[seed]), tidy.needs(other, seed))
		if n <= 0:
			continue
		var seeds: Dictionary = other.data.get_or_add("seeds", {})
		seeds[seed] = int(seeds.get(seed, 0)) + n
		got[seed] = int(got[seed]) - n
		tidy._flew.rpc(p.pos + Vector3.UP * 0.6, [[other.id, seed, n]])
		tidy.base._tell(other)
		return


func _plant(p: Base.Piece, bed: Base.Piece, slot: int) -> String:
	var plot: Dictionary = bed.data.plots[slot]
	var crop := Toys.again(plot)
	var seed := Toys.seed_of(crop) if crop else ""
	var seeds: Dictionary = p.data.get_or_add("seeds", {})
	if crop.is_empty() or int(seeds.get(seed, 0)) <= 0:
		return ""
	if plot.get("weed", false):
		var out: Dictionary = p.data.get_or_add("out", {})
		out["weed"] = int(out.get("weed", 0)) + 1
		tidy.came({"weed": 1})
	seeds[seed] = int(seeds[seed]) - 1
	if seeds[seed] <= 0:
		seeds.erase(seed)
	tidy.went({seed: 1})
	bed.data.plots[slot] = Garden.plant(crop, int(plot.rev) + 1)
	bed.data.plots[slot]["sown_at"] = Clock.now
	Toys.helped(bed.data.plots[slot])
	tidy.base._tell(bed)
	tidy.base._tell(p)
	return seed


func _spray(p: Base.Piece, bed: Base.Piece) -> String:
	if int(p.data.get("drops", 0)) <= 0:
		return ""
	p.data["drops"] = int(p.data.drops) - 1
	bed.data["moisture"] = minf(1.0, float(bed.data.get("moisture", 0.0)) + Toys.DAMP)
	Toys.watered(bed)
	tidy.base._tell(bed)
	return "water"
