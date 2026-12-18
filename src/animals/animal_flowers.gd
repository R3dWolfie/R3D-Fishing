class_name AnimalFlowers
## Uses the actual planted and wild flowers, with the same reach for flight and harvest.

const SOURCES := ["planter", "greenhouse", "flower_bed", "pot", "vase", "rose_trellis", "arch", "frog_pond"] + Orchard.KINDS
const REACH := AnimalHome.FLOWER_REACH
const MAX_TARGETS := 8


static func wild_reeds(i: int, at: Vector3, kind: String) -> String:
	if kind == "tuft" and at.y > 0.42 and at.y < 2.7 and posmod(i, 5) == 0:
		return AnimalHome.REED
	return kind


static func _add(out: Array, kinds: Dictionary, id: String, at: Vector3, home: Vector3) -> void:
	var dist := at.distance_squared_to(home)
	if dist <= REACH * REACH:
		out.append([at, id, dist])
		kinds[id] = int(kinds.get(id, 0)) + 1


static func _piece(out: Array, kinds: Dictionary, p: Base.Piece, origin: Vector3) -> void:
	var pose: Transform3D = p.node.transform
	match p.kind:
		"planter", "greenhouse":
			var plots: Array = p.data.plots
			for i in plots.size():
				var plot: Dictionary = plots[i]
				var flower: String = plot.get("crop", "")
				if plot.get("grown", 0.0) >= 0.68 and Items.LIST.get(flower, {}).has("flower"):
					_add(out, kinds, flower, Garden.at(p, i) + Vector3.UP * 0.32, origin)
		"pot", "vase":
			var flower: String = p.data.get("flower", "")
			if Items.LIST.get(flower, {}).has("flower"):
				_add(out, kinds, flower, pose * Vector3(0, 0.55, 0), origin)
		"flower_bed":
			for i in 22:
				var at := Vector3(-1.12 + (i % 8) * 0.32, 0.51, -0.38 + (i / 8) * 0.36 + 0.08 * (i % 2))
				_add(out, kinds, Items.FLOWERS[(i * 5 + i / 8) % 6], pose * at, origin)
		"rose_trellis":
			for i in 4:
				_add(out, kinds, "rose", pose * Vector3(-0.43 + 0.26 * i, 0.48 + 0.38 * i, 0.15), origin)
		"arch":
			for i in 3:
				_add(out, kinds, "tulip" if i % 2 == 0 else "daisy", pose * Vector3(-1.0 + i, 2.0 + 0.3 * (i % 2), 0), origin)
		"frog_pond":
			for i: int in [1, 3]:
				var a := i * TAU / 5.0 + 0.28
				_add(out, kinds, "water_lily", pose * Vector3(cos(a) * 0.55, 0.33, sin(a) * 0.47), origin)
		_:
			_blossom(out, kinds, p, origin)


## Fruit trees in spring blossom count as flowers, a few spots round each crown.
static func _blossom(out: Array, kinds: Dictionary, p: Base.Piece, origin: Vector3) -> void:
	if Orchard.is_tree(p.kind):
		for at: Vector3 in Orchard.blossom_spots(p):
			_add(out, kinds, Orchard.BLOSSOM[p.kind], at, origin)


static func forage(harvest: Harvest, pieces: Array[Base.Piece], origin: Vector3) -> Dictionary:
	var found: Array = []
	var kinds := {}
	for p: Base.Piece in pieces:
		_piece(found, kinds, p, origin)
	var cell := Vector2i(floori(origin.x / 8.0), floori(origin.z / 8.0))
	for x in range(-2, 3):
		for z in range(-2, 3):
			for i: int in harvest._near.get(cell + Vector2i(x, z), []):
				var id := harvest.kinds[i]
				if id in Items.FLOWERS and harvest.is_there(i):
					_add(found, kinds, id, harvest.spots[i] + Vector3.UP * 0.4, origin)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	var paths := PackedVector3Array()
	var chosen := {}
	# Give each kind a first flight before sending more bees to the same flowers.
	for row: Array in found:
		if not chosen.has(row[1]):
			chosen[row[1]] = row[0]
			paths.append(row[0])
			if paths.size() == MAX_TARGETS:
				break
	for row: Array in found:
		if paths.size() >= MAX_TARGETS:
			break
		if not paths.has(row[0]):
			paths.append(row[0])
	return {"paths": paths, "kinds": kinds.size(), "count": found.size()}


static func fill(p: Base.Piece, now: float, count: int, kinds: int) -> bool:
	var data := p.data
	var today := now / Clock.DAY
	var before: float = data.get("last_nectar", today)
	data.last_nectar = today
	var combs: Array = data.combs
	if count == 0 or combs.size() >= 3 or before >= today:
		return false
	# Use weather along the interval, including a night skipped by sleeping.
	var left := maxf(before, today - 3.0)
	var grade := clampi(kinds - 1, 0, 2)
	var rate := 2.1 + minf(count, 16) * 0.24 + grade * 0.65
	var changed := false
	while left < today and combs.size() < 3:
		var right := minf(today, left + 0.025)
		if AnimalHome.can_fly((left + right) * 0.5 * Clock.DAY):
			var step := (right - left) * rate
			if data.nectar + step < 1.0:
				data.nectar += step
				data.blend += step * grade
			else:
				var used: float = 1.0 - data.nectar
				combs.append(clampi(roundi(data.blend + used * grade), 0, 2))
				data.nectar = step - used if combs.size() < 3 else 0.0
				data.blend = data.nectar * grade
				changed = true
		left = right
	return changed
