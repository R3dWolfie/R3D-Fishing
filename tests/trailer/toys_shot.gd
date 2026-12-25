extends "res://tests/trailer/film_shot.gd"
## A small bed with the three wind-up toys round it, for the shots s201 to s206: one day of a very
## small farm. What the toys do is what the host tells them in the game; here it's told when.

const YAW := 0.35

var spot := Vector3(-18.0, 0.0, 8.0)
var bed: Base.Piece
var crab: Base.Piece
var mole: Base.Piece
var snail: Base.Piece
var chest: Base.Piece
var _id := 1
var _plan: Array = []


func on(second: float, what: Callable) -> void:
	_plan.append([second, what])


func ground(x: float, z: float, up := 0.0) -> Vector3:
	var to := spot + Basis(Vector3.UP, YAW) * Vector3(x, 0, z)
	to.y = world.terrain.height(to.x, to.z) + up
	return to


func put(kind: String, x: float, z: float, turned := 0.0, data := {}) -> Base.Piece:
	var why := base.why_not(kind, Vector3i.ZERO, 0, ground(x, z), YAW + turned)
	if why:
		print("FAIL  %s at %.1f, %.1f: %s" % [kind, x, z, why])
	base._add(_id, kind, Vector3i.ZERO, 0, ground(x, z), YAW + turned, data, false)
	_id += 1
	return base.pieces[_id - 1]


## crops and how far they are; `wound` in seconds.
func farm(crops: Array, grown: Array, wound := 500.0, moisture := 0.6, line := false) -> void:
	base.load_state([])
	_id = 1
	Clock.now = Clock.DAY * (day + part)
	var plots: Array[Dictionary] = []
	for i in 6:
		if crops[i].is_empty():
			plots.append(Garden.empty(1))
			plots[i]["was"] = "tomato"
		else:
			plots.append(Garden.plant(crops[i], 1, grown[i], grown[i] * 0.7))
	_flowers()
	bed = put("planter", 0, 0, 0.0, {"plots": plots, "moisture": moisture, "rich": 0})
	crab = put(TidyData.CRAB, 0.35, 0.5 + ToyWays.AWAY, PI, {"out": {}, "wound": wound})
	mole = put(TidyData.MOLE, -1.42, 0.1, PI / 2, {"out": {}, "wound": wound, "seeds": {"seed_tomato": 5}})
	snail = put(TidyData.SNAIL, 0.1, -1.05, PI / 2, {"out": {}, "wound": wound, "drops": 4})
	chest = put("chest", 2.9, 0.5, -0.5, {"items": {"tomato": 7, "seed_tomato": 9}})
	put("barrel", -3.0, -0.9, 0.0, {"water": 14})
	put("lamp", 2.0, -1.5, 0.0, {"on": part > 0.6})
	if line:
		crab.data["line_links"] = PackedInt32Array([chest.id])
		crab.data["line_ways"] = {chest.id: 1}
	for p: Base.Piece in base.pieces.values():
		base._tell(p)
	base.tidy.invalidate()
	base.tidy.fresh()
	_hold()
	for i in 30:
		await s.get_tree().process_frame
	s.get_tree().current_scene.child_entered_tree.connect(_heard)


## What would be heard and when, to mix it under the pictures afterwards.
func _heard(node: Node) -> void:
	if node is AudioStreamPlayer3D:
		(func() -> void:
			if is_instance_valid(node) and node.stream != null and _t > 0.0:
				print("SOUND  %.3f %s %.1f %.2f" % [_t, node.stream.resource_path.get_file(), node.volume_db, node.pitch_scale])).call_deferred()


## Wild flowers that grow through a tub or stand right before the lens are picked, as people do.
func _flowers() -> void:
	var h := world.harvest
	for i in h.spots.size():
		if Harvest.KINDS[h.kinds[i]].tool == "" and Vector2(h.spots[i].x - spot.x, h.spots[i].z - spot.z).length() < 5.0:
			h.away[i] = 99999.0
			h._show(i, false)
	for many: MultiMeshInstance3D in world.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := many.multimesh
		if mm == null or mm.mesh == null or base.is_ancestor_of(many) or h.is_ancestor_of(many) or mm.mesh.get_aabb().size.y > 2.4:
			continue
		for i in mm.instance_count:
			var at_ := many.global_transform * mm.get_instance_transform(i)
			if Vector2(at_.origin.x - spot.x, at_.origin.z - spot.z).length() < 4.4 and mm.mesh.get_aabb().size.y * at_.basis.y.length() > 0.3:
				s.moved.append([mm, i, mm.get_instance_transform(i)])
				mm.set_instance_transform(i, mm.get_instance_transform(i).scaled_local(Vector3.ONE * 0.001))


## They only do what this shot asks for: a job that never comes due keeps them waiting.
func _hold() -> void:
	for p: Base.Piece in [crab, mole, snail]:
		if not base.tidy.work.jobs.has(p.id):
			base.tidy.work.jobs[p.id] = {"bed": bed.id, "slot": 0, "due": INF}


## Tells a toy to do its next job now. `oops`: it goes a little wrong first.
func job(p: Base.Piece, oops := 0, slot := -1) -> void:
	var work := base.tidy.work
	work._free.erase(p.id)
	work._last.erase(p.id)
	var next := work._next(p)
	if next.is_empty():
		print("FAIL  %s has nothing to do" % p.kind)
		return
	next.oops = oops
	if slot >= 0:
		next.slot = slot
	if p.kind == TidyData.MOLE:
		next.due = Clock.now + (ToyWays.DIG_WRONG if oops else ToyWays.DIG)
	elif p.kind == TidyData.SNAIL:
		next.due = Clock.now + (ToyWays.SPRAY_FEET if oops else ToyWays.SPRAY)
	work.jobs[p.id] = next
	base.tidy.tell_toy(p.id, ToyWork.Act.GO, next)


func ripe(slot: int) -> void:
	bed.data.plots[slot].grown = 1.0
	base._tell(bed)


func play(t: float, delta: float) -> void:
	_t = t
	if delta > 0.0:
		for row: Array in _plan.duplicate():
			if t >= float(row[0]):
				_plan.erase(row)
				(row[1] as Callable).call()
		_hold()
	steps(t, delta)
