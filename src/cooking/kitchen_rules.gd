class_name KitchenRules
## Heat is measured in seconds over a lit fire. A cold stove keeps its place.

const MIX_LIMIT := 4
const CUTS := 3
const GOLD := 3.3
const PAN_DARK := 9.0
const PAN_DONE := 12.5
const POT_DONE := 13.0
const FLIGHT := 0.68
const FIRE := Vector3(0.0, 0.49, 0.56)
const PAN := Vector3(-0.45, 0.98, 0.14)
const POT := Vector3(0.44, 1.04, 0.08)
const CARD := Vector3(0, 1.13, -0.38)
const BOARD := Vector3(0, 0.10, 0)
## The long stove: two pans and two pots over one fire. Its lanes are told apart by their number.
const LONG := "long_stove"
const LONG_X := {"pan": -0.98, "pan2": -0.28, "pot": 0.42, "pot2": 1.06}


static func is_stove(kind: String) -> bool:
	return kind == "stove" or kind == LONG or kind == ElectricData.STOVE


static func lanes(kind: String) -> Array:
	return ["pan", "pan2", "pot", "pot2"] if kind == LONG else (["pan", "pot"] if kind in ["stove", ElectricData.STOVE] else [])


static func is_pan(lane: String) -> bool:
	return lane.begins_with("pan")


static func is_pot(lane: String) -> bool:
	return lane.begins_with("pot")


## Where to aim for one of a stove's places.
static func lane_at(kind: String, lane: String) -> Vector3:
	if kind == ElectricData.STOVE:
		return ElectricData.LANES[kind].get(lane, Vector3.INF)
	if lane == "fire":
		return FIRE
	if lane == "card":
		return CARD
	if not lane in lanes(kind):
		return Vector3.INF
	var at := PAN if is_pan(lane) else POT
	return at if kind != LONG else Vector3(LONG_X[lane], at.y, at.z)


static func get_vessel(p: Base.Piece, lane: String) -> Dictionary:
	return p.data.get(lane, {})


static func heat(d: Dictionary) -> float:
	var until: float = d.get("fire_until", 0.0)
	var start: float = d.get("fire_start", until)
	return float(d.get("fire_heat", 0.0)) + maxf(0.0, minf(until, Clock.now) - start) * float(d.get("fire_rate", 1.0))


static func age(p: Base.Piece, v: Dictionary) -> float:
	return maxf(0.0, heat(p.data) - float(v.get("heat", heat(p.data))))


static func lit(p: Base.Piece) -> bool:
	return Clock.now < float(p.data.get("fire_until", 0.0))


static func done(lane: String, v: Dictionary, a: float) -> bool:
	if is_pot(lane):
		return a >= POT_DONE
	if v.has("flip_heat"):
		return a >= float(v.flip_heat) + 3.1 and Clock.now >= float(v.flip_at) + FLIGHT
	return a >= PAN_DONE


static func caught(v: Dictionary, a: float) -> float:
	return float(v.get("caught", 0.0)) + maxf(0.0, minf(a, POT_DONE) - float(v.get("stir_heat", 0.0)) - 4.2)


static func dark(lane: String, v: Dictionary, a: float) -> bool:
	if is_pot(lane):
		return caught(v, a) > 4.0
	return float(v.get("flip_heat", a)) > PAN_DARK


static func output(p: Base.Piece, lane: String) -> String:
	var v := get_vessel(p, lane)
	if v.is_empty():
		return ""
	var a := age(p, v)
	if not done(lane, v, a):
		return ""
	var stars := 1
	var contents: Array = v.food
	var chopped := contents.any(func(f: Dictionary) -> bool: return f.cut and f.id != "sea_salt") or not contents.any(func(f: Dictionary) -> bool: return Items.LIST.has(Cookbook.chopped(f.id)))
	if is_pan(lane):
		if v.has("flip_heat") and not dark(lane, v, a):
			stars = 3 if v.flip_heat >= GOLD and (chopped or contents.size() == 1) else 2
	elif not dark(lane, v, a):
		if v.get("turns", 0) >= 1:
			stars = 3 if v.turns >= 2 and (chopped or contents.size() == 1) else 2
	return Cookbook.meal(Cookbook.pick("pan" if is_pan(lane) else "pot", contents), stars)


static func can_add(p: Base.Piece, lane: String) -> bool:
	var v := get_vessel(p, lane)
	if v.is_empty():
		return true
	return v.food.size() < MIX_LIMIT and not v.has("flip_heat") and age(p, v) < GOLD * float(p.data.get("fire_rate", 1.0))


static func add(p: Base.Piece, lane: String, id: String, cut: bool) -> void:
	var v: Dictionary = p.data.get_or_add(lane, {"food": [], "heat": heat(p.data)})
	v.food.append({"id": id, "cut": cut})
	v.heat = heat(p.data)
	if v.has("stir_heat"):
		v.stir_heat = 0.0


static func board_output(p: Base.Piece) -> String:
	var b: Dictionary = p.data.get("board", {})
	if b.is_empty():
		return ""
	return Cookbook.chopped(b.id) if int(b.cuts) == CUTS else b.id


static func refuel(p: Base.Piece, id: String) -> void:
	var left := maxf(0.0, float(p.data.get("fire_until", 0.0)) - Clock.now)
	p.data.fire_heat = heat(p.data)
	p.data.fire_start = Clock.now
	p.data.fire_until = Clock.now + left + Cookbook.FUEL[id]


static func guarded(p: Base.Piece) -> String:
	if not p.data.get("plates", {}).is_empty():
		return "Clear the plates first"
	if p.kind in ElectricData.KINDS and Electric.guarded(p):
		return Electric.guarded(p)
	if p.kind in Baking.PIECES:
		return BakeRules.guarded(p)
	if p.kind == "chopping_board" and p.data.has("board"):
		return "Clear the board first"
	if lanes(p.kind).any(func(lane: String) -> bool: return p.data.has(lane)):
		return "Serve the food first"
	return ""


static func spots(p: Base.Piece) -> Array[Vector3]:
	var y := Base.top_of(p) - p.pos.y + 0.019
	match p.kind:
		"dinner_table":
			return [Vector3(-0.61, y, 0), Vector3(0.61, y, 0), Vector3(0, y, -0.61), Vector3(0, y, 0.61)]
		"table":
			return [Vector3(-0.43, y, 0), Vector3(0.43, y, 0)]
		"kitchen":
			return [Vector3(0.78, y, 0.18)]
		Picnic.KIND:
			return Picnic.spots(p)
		"workbench":
			return [Vector3(-0.03, 0.959, 0.15)]
		"sewing":
			return [Vector3(-0.43, 0.922, 0.10)]
		"solder_bench":
			return [Vector3(0.54, 0.941, 0.14)]
		_:
			return []


static func spot_near(p: Base.Piece, hit: Vector3, empty := false) -> int:
	var local := p.node.to_local(hit)
	var spots_here := spots(p)
	var best := INF if empty else 0.25
	var index := -1
	var plates: Dictionary = p.data.get("plates", {})
	for i in spots_here.size():
		if empty and plates.has(i):
			continue
		var distance := Vector2(local.x - spots_here[i].x, local.z - spots_here[i].z).length_squared()
		if distance < best * best:
			best = sqrt(distance)
			index = i
	return index


static func spot_clear(base: Base, p: Base.Piece, n: int) -> bool:
	var at := p.node.to_global(spots(p)[n])
	for other: Base.Piece in base.pieces.values():
		if other == p or not Pieces.LIST[other.kind].get("small", false):
			continue
		var half := Base.size_of(other.kind, other.data) * 0.5
		if absf(at.y - other.pos.y) < 0.2 and Base._overlap(at, p.yaw, Vector3(0.22, 0, 0.22), other.pos, other.yaw, half):
			return false
	return true


static func surface_fits(base: Base, table: Base.Piece, pos: Vector3, yaw: float) -> bool:
	if table.kind == ElectricData.BAR:
		return CoffeeBar.fits(table, pos, yaw)
	if not table.kind in Cookbook.SURFACES:
		return false
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.19, 0.19]:
			var at := pos + Vector3(x, 0, z).rotated(Vector3.UP, yaw)
			if table.kind == "kitchen":
				var local := table.node.to_local(at)
				if local.x < 0.12 or local.x > 1.04 or local.z < -0.058 or local.z > 0.42:
					return false
			elif not base._holds(table, at):
				return false
	return true


static func clashes(base: Base, table: Base.Piece, kind: String, pos: Vector3, yaw: float) -> bool:
	var half: Vector3 = Pieces.LIST[kind].size * 0.5
	for n: int in table.data.get("plates", {}):
		var at := table.node.to_global(spots(table)[n])
		if Base._overlap(at, table.yaw, Vector3(0.22, 0, 0.22), pos, yaw, half):
			return true
	var nearby := base.pieces.values() if kind == "chopping_board" or kind in Baking.ON_TABLE else base.kitchen.boards.values()
	for p: Base.Piece in nearby:
		if Pieces.LIST[p.kind].get("small", false) and absf(p.pos.y - pos.y) < 0.18:
			if Base._overlap(pos, yaw, half, p.pos, p.yaw, Base.size_of(p.kind, p.data) * 0.5):
				return true
	return false
