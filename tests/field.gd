extends Bot
## Fields, the little tractor and the farm boxes. Alone, then a host and a guest:
## tools/test.sh field [--solo|--coop]. PART=drive for one of them, PART=econ measures what they bring in a day.

const Fixture := preload("res://tests/field_fixture.gd")
const PARTS := ["meadow", "money", "rows", "by_paw", "drive", "tools", "people", "stuck", "sparks", "load", "parked", "cards", "pack", "worth", "fetch", "saved", "bad"]

var _role := "solo"
var _sync := ""
var b: Base
var t: Tractor
var yard: Shipyard
var boxes: FarmBoxes
var said: Array[String] = []
var at := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	Engine.max_fps = 0 if _role == "solo" else 90
	await start()
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	b = world.base
	yard = world.shipyard
	boxes = world.fields.boxes
	b.said.connect(func(words: String) -> void: said.append(words))
	match _role:
		"solo": await _solo()
		"host": await _host()
		"guest": await _guest()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _write(what: String, words := "x") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	return FileAccess.get_file_as_string(_sync.path_join(what))


func _solo() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Controls.set_menu_open(false)
	var only := OS.get_environment("PART")
	for part: String in PARTS + ["econ"]:
		if part in only.split(",") or only.is_empty() and part != "econ":
			print("NOTE  -- ", part)
			await call("_" + part)


# ------------------------------------------------------------------ helpers

func _farm(part := 0.3, plots := [], moist := 0.5, strips := 3, long := 3) -> void:
	Save.pack.clear()
	let_go()
	for peer: int in yard.riders.keys():
		yard._clear_seat(yard.riders[peer], peer)
	yard.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * (8.0 + part)
	var f := Fixture.new(world.terrain)
	at = f.farm(strips, long, plots, moist)
	b.load_state(f.rows)
	Fixture.clear(world.harvest)
	me().teleport(f.ground(Vector3(-20.5, 0, 0.5)) + Vector3.UP * 0.1)
	await until(func() -> bool: return world.fields.tractor() != null, 3.0)
	await wait(0.4)
	t = world.fields.tractor()


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


func _put_out(where: Vector3, yaw: float) -> void:
	if t.berth != Ship.Berth.FREE:
		yard._release(t)
	where.y = world.terrain.height(where.x, where.z)
	yard._snap(t, where, yaw)
	t._axle = Vector3.INF
	await get_tree().physics_frame


func _get_in() -> bool:
	me().teleport(t.global_position + t.global_basis * Vector3(-1.9, 0.2, 0.0))
	await wait(0.2)
	yard.order(t.id, "board")
	await wait(0.3)
	return t.crew[0] == me().id


func _get_out() -> void:
	let_go()
	yard.order(t.id, "leave")
	await wait(0.3)


func _prompt() -> String:
	return (me().hands.prompt + " / " + me().hands.keys).replace("\n", " / ")


func _f(i: int) -> Base.Piece:
	return b.pieces[at.fields[i]]


func _table() -> Base.Piece:
	return b.pieces[at.table]


func _paws(item := "") -> void:
	if not item.is_empty():
		if Save.count(item) <= 0:
			Save.give({item: 1})
		me().hold_item(item)
		return
	me().hold("hand")


func _plots(kind: String, grown := 1.0) -> Array:
	return [Garden.plant(kind, 3, grown, grown * 0.95)]


func _all(test: Callable) -> int:
	var n := 0
	for id: int in at.fields:
		for plot: Dictionary in b.pieces[id].data.plots:
			n += int(test.call(plot))
	return n


## Down one strip to its far end and back out of it, like a person with a field in front of them.
func _down(x: float, from := 0.6, to := 12.2, seconds := 14.0) -> void:
	await _put_out(Vector3(x, 0, from), PI)
	press("forward")
	await until(func() -> bool:
		var off := angle_difference(t.rotation.y, PI + clampf((t.global_position.x - x) * -0.5, -0.4, 0.4))
		press("left", off > 0.03)
		press("right", off < -0.03)
		return t.global_position.z > to, seconds)
	let_go()


# ------------------------------------------------------------------ the parts

## Grass, pebbles and driftwood make room for what stands on the ground, and come back when it's gone.
func _meadow() -> void:
	var h := world.harvest
	var g := world.ground_cover
	b.load_state([])
	await wait(0.5)
	for kind: String in [FairData.WHEEL, FieldData.SHED, CableData.HOUSE, FieldData.TABLE, ClawData.KIND, FairData.HOOK, FairData.CRABS, FieldData.ROW]:
		var small := -1
		for i in h.spots.size():
			if h.kinds[i] == ["tuft", "pebble", "driftwood"][kind.length() % 3] and h.is_there(i) and h.spots[i].y > 0.6 and h.spots[i].length() < 90.0:
				small = i
				break
		var spot := h.spots[small]
		me().teleport(spot + Vector3(4, 1, 0))
		b.load_state([[7000, kind, Vector3i.ZERO, 0, spot, 0.7, {}]])        # as a world from before brings it
		await wait(0.6)
		var half: Vector3 = Pieces.LIST[kind].size * 0.5
		var in_it := spot + Vector3(half.x - 0.1, 0, half.z - 0.1).rotated(Vector3.UP, 0.7)
		var out := spot + Vector3(half.x + 0.6, 0, 0).rotated(Vector3.UP, 0.7)
		check(not h.is_there(small) and not h._nodes[small].visible and g.hides(spot) and g.hides(in_it) and not g.hides(out), "%s: no grass and no %s under it, and grass beside it" % [Pieces.LIST[kind].name, h.kinds[small]])
		b._remove(7000)
		await wait(0.6)
		check(h.is_there(small) and not g.hides(spot), "%s gone: all of it is back" % Pieces.LIST[kind].name)


func _money() -> void:
	for row: Array in [[FieldData.TRACTOR, 2800, Vector2i(0, 3)], [FieldData.BOXES, 1500, Vector2i(1, 3)]]:
		var idea: Dictionary = Ideas.LIST[row[0]]
		check(idea.branch == "Big plans" and idea.price == row[1] and idea.card == row[2] and Ideas.comes_along(row[0]).size() > 0 and Topics.IDEAS.has(row[0]), "%s is a big plan for $%d" % [idea.name, idea.price])
	for kind: String in FieldData.KINDS:
		var info: Dictionary = Pieces.LIST[kind]
		var box := Pieces.sample(kind).get_aabb()
		check(info.cost.keys().all(func(id: String) -> bool: return Items.LIST.has(id)) and not Cabin.allowed(kind).is_empty(), "%s is made of things there are and stays ashore" % info.name)
		check(box.size.x < info.size.x + 1.0 and box.size.z < info.size.z + 0.5 and box.end.y < info.size.y + 0.75, "%s is about as big as it looks (%.2v in %.2v)" % [info.name, box.size, info.size])
	check(float(Pieces.LIST[FieldData.ROW].cost.plank) < float(Pieces.LIST.planter.cost.plank), "a field costs less than a planter with as many places")
	Ideas.bought.clear()
	await _farm()
	check(b.why_not(FieldData.ROW, Vector3i.ZERO, 0, _ground(-18, 6)).contains("Little tractor") and b.why_not(FieldData.TABLE, Vector3i.ZERO, 0, _ground(-18, 6)).contains("Farm boxes"), "without the ideas none can be built")
	for id: String in [FieldData.TRACTOR, FieldData.BOXES]:
		Ideas.grant(id)
	check(Ideas.has("first_sparks"), "the tractor comes after the first sparks")
	check(b.why_not(FieldData.SHED, Vector3i.ZERO, 0, _ground(-17, 8)).contains("one tractor") and b.why_not(FieldData.TABLE, Vector3i.ZERO, 0, _ground(-17, 8)).contains("one already"), "there's one shed and one table in a world")


func _rows() -> void:
	Ideas.grant(FieldData.TRACTOR)
	await _farm(0.3, [], 0.5, 1, 1)
	var p := _f(0)
	var gap := 0.0
	for i in Garden.PLACES:
		var spot := Garden.at(p, i)
		gap = maxf(gap, absf(spot.y - FieldRow.TOP - world.terrain.height(spot.x, spot.z)))
		check(Garden.nearest(p, spot) == i, "place %d is where it is" % i)
	check(gap < 0.12, "it lies on the slope (%.2f m off at most)" % gap)
	Save.give({"plank": 9, "fibre": 18})
	var strip := FieldRow.lay(b, p.pos + Vector3(0, 0, 3.3), 0.3, 0)
	check(absf(strip[1] - p.yaw) < 0.001 and absf(Vector2(strip[0].x - p.pos.x, strip[0].z - p.pos.z).length() - FieldRow.SIZE.x) < 0.01, "the next one lies down at its end (%.2v)" % (strip[0] - p.pos))
	me().teleport(_ground(-21.5, 7.6) + Vector3.UP * 0.1)
	await wait(0.2)
	var why := b.build(FieldData.ROW, Vector3i.ZERO, 0, strip[0], strip[1])
	await wait(0.4)
	check(why.is_empty() and world.fields.rows().size() == 2 and Save.count("plank") == 8 and Save.count("fibre") == 16, "and is built for a plank and two fibre (%s %s)" % [why, said.slice(-1)])
	check(b.why_not(FieldData.ROW, Vector3i.ZERO, 0, strip[0], strip[1]).contains("in the way"), "not twice in one place")
	check(not b.why_not(FieldData.ROW, Vector3i.ZERO, 0, Vector3(0, 1.3, -40)).is_empty() and not b.why_not(FieldData.ROW, Vector3i.ZERO, 0, _ground(-32.5, 6)).is_empty(), "no field on the pier or in the surf")
	var made: Base.Piece = world.fields.rows()[1]
	made.data.plots[2] = Garden.plant("carrot", 1, 1.0, 1.0)
	b.take_down(made.id)
	await wait(0.3)
	check((Save.count("plank") == 9 or Controls.block() and Save.count("piece:field_row") == 1) and Save.count("carrot") > 0, "taken down it gives back what went in, and what grew there")


## Everything paws do in a planter.
func _by_paw() -> void:
	await _farm(0.3, [], 0.3, 1, 1)
	var p := _f(0)
	var spot := Garden.at(p, 4)
	me().teleport(spot + Vector3(1.5, 0.3, 0))
	await wait(0.3)
	_paws("seed_carrot")
	face(spot)
	await wait(0.3)
	check(_prompt().contains("Plant carrot"), "with seeds in the paw a field is a bed (%s)" % _prompt())
	await tap("reel")
	await wait(0.4)
	check(p.data.plots.any(func(q: Dictionary) -> bool: return q.get("crop", "") == "carrot"), "a seed goes in")
	for plot: Dictionary in p.data.plots:
		if plot.has("crop"):
			plot.grown = 1.0
			plot.care = 1.0
	b._tell(p)
	await wait(0.5)
	_paws()
	face(spot)
	await wait(0.3)
	await tap("interact")
	await wait(0.4)
	check(Save.count("carrot") > 0 and int(_table().data.get("picked", {}).get("carrot", [0, 0])[1]) == Save.count("carrot"), "and a carrot comes out, picked today (%s)" % _prompt())


func _drive() -> void:
	await _farm(0.3)
	check(t != null and t.berth == Ship.Berth.HELD and t.dock == at.shed and world.fields.tractors().size() == 1, "the tractor stands in its new shed")
	check(await _get_in(), "somebody sits at the wheel")
	check(_prompt().contains("Get out") and _prompt().contains("Set off"), "and the screen says how to go (%s)" % _prompt())
	var from := t.global_position
	press("forward")
	await wait(2.2)
	var went := t.global_position - from
	check(t.berth == Ship.Berth.FREE and Vector2(went.x, went.z).length() > 4.0, "W sets off and drives (%.1f m)" % went.length())
	check(absf(t.global_position.y - t.ground(t.global_position)) < 0.02 and me().global_position.distance_to(t.global_position) < 1.5, "on the ground, and we're on it")
	await get_tree().process_frame
	var hitch := t.drawn() * TractorModel.HITCH
	check(hitch.distance_to(t.cart * Vector3(0, 0.455, -TractorModel.AXLE)) < 0.12, "the trailer hangs on its hook (%.2f m)" % hitch.distance_to(t.cart * Vector3(0, 0.455, -TractorModel.AXLE)))
	var yaw := t.rotation.y
	press("left")
	await wait(1.2)
	check(angle_difference(yaw, t.rotation.y) > 0.7 and absf(t.seat_turn(1)) > 0.05, "it turns, and the trailer comes after it (%.2f, %.2f)" % [angle_difference(yaw, t.rotation.y), t.seat_turn(1)])
	let_go()
	await wait(0.9)
	check(t.motion.length() < 0.05, "without a foot on it, it stops")
	from = t.global_position
	press("back")
	await wait(2.5)
	check(t.motion.dot(t.basis * Vector3.BACK) > 0.5 and absf(t.seat_turn(1)) < Tractor.BENT + 0.01, "backwards too, and the trailer doesn't fold up")
	let_go()
	await _get_out()
	check(yard.aboard(me().id) == null and me().global_position.distance_to(t.global_position) < 5.0 and not me().test_move(me().global_transform, Vector3.UP * 0.05), "and we stand beside it")
	yard.order(at.shed, "bell")
	me().teleport(b.pieces[at.shed].pos + Vector3(2.3, 0.2, 1.3))
	await wait(0.4)
	yard.order(at.shed, "bell")
	await wait(0.4)
	check(t.berth == Ship.Berth.HELD and t.global_position.distance_to(TractorShed.held_at(b.pieces[at.shed])) < 0.1, "rung for, it's back in the shed (%s)" % [said.slice(-1)])


func _tools() -> void:
	var firm := [Garden.empty(1, true), Garden.empty(1, true), Garden.empty(1, true)]
	firm[1]["weed"] = true
	await _farm(0.3, firm, 0.25, 1, 3)
	check(await _get_in(), "at the wheel")
	t.items = {"seed_carrot": 30, "seed_kale": 4, "compost": 5}
	t.tool = Tractor.PLOUGH
	t.jar = 1.0
	await _down(-24.0)
	check(_all(func(q: Dictionary) -> bool: return q.get("firm", false) or q.get("weed", false)) == 0, "one drive and the whole strip is loose and clean")
	check(t.items.get("weed", 0) == 6, "the weeds lie on the trailer (%s)" % [t.items])
	await tap("turn")
	await wait(0.3)
	check(t.tool == Tractor.SOW and _prompt().contains("carrot seeds, 30"), "R hooks on the seeder (%s)" % _prompt())
	await _down(-24.0)
	check(_all(func(q: Dictionary) -> bool: return q.get("crop", "") == "carrot") == 18 and t.items.seed_carrot == 12, "eighteen carrots are sown out of the trailer (%s)" % [t.items])
	check(_f(0).data.rich == Garden.RICH_HARVESTS and int(t.items.get("compost", 0)) == 2, "with compost under them")
	t.tool = Tractor.WATER
	t.water = 1.0
	var wet: float = _f(1).data.moisture
	await _down(-24.0)
	check(_f(1).data.moisture > wet + 0.2 and absf(t.water - (1.0 - 3.0 / FieldWork.SPRAYS)) < 0.01, "the barrel waters each field once (%.2f to %.2f, %.3f left)" % [wet, _f(1).data.moisture, t.water])
	for id: int in at.fields:
		for plot: Dictionary in b.pieces[id].data.plots:
			plot.grown = 0.7
	t.tool = Tractor.PICK
	await _down(-24.0)
	check(_all(func(q: Dictionary) -> bool: return q.has("crop")) == 18 and not t.items.has("carrot"), "what isn't ripe stays")
	for id: int in at.fields:
		for plot: Dictionary in b.pieces[id].data.plots:
			plot.grown = 1.0
			plot.care = 1.0
			plot["care_time"] = 1.0
	await _down(-24.0)
	check(_all(func(q: Dictionary) -> bool: return q.has("crop")) == 0 and int(t.items.get("carrot", 0)) >= 18 * 5, "what is ripe is on the trailer (%s)" % [t.items])
	check(int(t.items.seed_carrot) == 12 + 18, "with a seed for each")
	# Nothing by itself.
	t.tool = Tractor.PLOUGH
	await _put_out(Vector3(-24.0, 0, 4.0), PI)
	await wait(1.0)
	check(_all(func(q: Dictionary) -> bool: return q.get("firm", false)) == 18, "standing on a field it does nothing")
	await _get_out()
	t.motion = t.basis * Vector3.FORWARD * 2.0
	check(FieldWork.work(t).is_empty(), "nor with nobody at the wheel")


## Is the trailer in something solid, give or take a hand?
func _cart_in() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Tractor.BOX - Vector3(0.16, 0.1, 0.16)
	q.shape = box
	q.transform = t.cart * Transform3D(Basis.IDENTITY, Tractor.BOX_AT)
	q.collision_mask = 1
	return not t.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## How far somebody is from its side, below 0 in it.
static func _gap_to(box: Transform3D, back: float, front: float, who: Vector3) -> float:
	var here := box.affine_inverse() * who
	return maxf(absf(here.x) - Tractor.WIDE, maxf(here.z - back, front - here.z))


func _people() -> void:
	await _farm(0.3)
	await _put_out(Vector3(-18.5, 0, 4.0), PI)
	check(await _get_in(), "at the wheel")
	var ghost := Player.new()
	ghost.setup(77, false, world)
	world.add_child(ghost)
	world.players[77] = ghost
	var spot := _ground(-18.5, 9.5)
	ghost.net_position = spot
	ghost.global_position = spot
	press("forward")
	await wait(4.5)
	let_go()
	var gap := spot.z - t.global_position.z
	check(gap > Tractor.NOSE and gap < Tractor.NOSE + 1.2 and ghost.net_position == spot, "it stops in front of somebody (%.2f m)" % gap)
	press("back")
	await wait(1.2)
	let_go()
	check(spot.z - t.global_position.z > gap + 0.5, "and backs away from them")
	world.players.erase(77)
	ghost.queue_free()
	await _get_out()
	# An islander who stands in its way steps aside, and it never has to stop for good.
	var spot2 := _ground(-18.5, 9.0)
	world.neighbours.set_process(false)
	world.neighbours._receive(7300, {"who": "reed", "mat": 0, "at": spot2, "plan": NeighbourPose.still(spot2, NeighbourPose.VISIT), "leaving": false})
	await _put_out(Vector3(-18.5, 0, 2.0), PI)
	await _get_in()
	var actor: NeighbourActor = world.neighbours.actors[7300]
	actor.show_near(true)
	var least := INF
	press("forward")
	for k in 90:
		await wait(0.05)
		least = minf(least, _gap_to(t.global_transform, 1.5, -1.9, actor.global_position))
		least = minf(least, _gap_to(t.cart, 1.5, -1.3, actor.global_position))
	let_go()
	check(t.global_position.z > 10.5, "it gets past an islander (z %.1f)" % t.global_position.z)
	check(least > 0.0, "who stepped aside, nobody walks through it or stands in it (%.2f m)" % least)
	# One who walks right across it while it stands there.
	await _put_out(Vector3(-18.5, 0, 4.0), PI)
	await wait(0.3)
	var across := PackedVector3Array([_ground(-22.5, 4.3), _ground(-14.5, 4.3)])
	world.neighbours._receive(7300, {"who": "reed", "mat": 0, "at": spot2, "plan": NeighbourPose.make({"points": across, "doors": {}}, NeighbourPose.VISIT, 0, Vector3.BACK), "leaving": false})
	await wait(5.6)
	check(actor.global_position.distance_to(across[1]) < 0.3, "one who walks across the yard gets where they were going")
	world.neighbours._receive(7300, {})
	world.neighbours.set_process(true)
	await _get_out()
	# Somebody stands where it is: they're eased out, not through a wall.
	me().teleport(t.global_position + Vector3.UP * 0.05)
	await wait(1.6)
	var here := t.to_local(me().global_position)
	check(absf(here.x) > 0.8 or absf(here.z) > 1.2, "who stands in it is eased out beside it (%.2v)" % here)


func _stuck() -> void:
	await _farm(0.3)
	check(await _get_in(), "at the wheel")
	# Into the sea.
	await _put_out(Vector3(-27.0, 0, 9.0), PI / 2)
	press("forward")
	await wait(5.0)
	check(t.global_position.y > Tractor.DEEP - 0.1 and t.global_position.x < -28.0, "it stops in the shallows (%.2f m at x %.1f)" % [t.global_position.y, t.global_position.x])
	press("forward", false)
	var from := t.global_position
	press("back")
	await wait(2.5)
	let_go()
	check(t.global_position.distance_to(from) > 1.0, "and comes out again")
	# Against the shed, every which way, for half a minute.
	seed(11)
	var worst := 0
	var far := 0.0
	var swings := [0, 0]
	await _put_out(Vector3(-24.0, 0, 1.2), 0.5)
	for i in 30:
		press("forward", randf() < 0.65)
		press("back", not Input.is_action_pressed("forward"))
		press("left", randf() < 0.4)
		press("right", not Input.is_action_pressed("left") and randf() < 0.6)
		for k in 9:
			await wait(0.1)
			if t.berth == Ship.Berth.FREE:
				swings[int(_cart_in())] += 1
		if t.berth == Ship.Berth.FREE and t.touches(t.global_position) > worst:
			worst = t.touches(t.global_position)
			for hit: Dictionary in t.get_world_3d().direct_space_state.intersect_shape(t.hull_at(t.global_position), 8):
				print("NOTE  in ", hit.collider, " ", b.pieces.get(hit.collider.get_meta("piece", 0), b.pieces[at.shed]).kind, " at ", t.global_position)
		far = maxf(far, absf(t.global_position.y - t.ground(t.global_position)))
	let_go()
	check(worst == 0 and far < 0.05, "driven about like mad it's never in a wall or off the ground (%d, %.2f)" % [worst, far])
	check(swings[1] <= swings[0] / 20, "and its trailer is hardly ever in one (%d of %d looks)" % [swings[1], swings[0] + swings[1]])
	# Round a corner as tight as it goes, with the trailer on the inside.
	for side: int in [1, -1]:
		var lane := -21.0 if side > 0 else -18.0
		await _farm(0.3, [], 0.5, 1, 1)
		b._remove(at.table)
		await _get_in()
		for i in 3:
			b._add.rpc(7100 + i, "bookshelf", Vector3i.ZERO, 0, _ground(lane + side * 1.75, 3.0 + i * 1.3), PI / 2, {}, false)
		await _put_out(Vector3(lane, 0, 1.0), PI)
		press("forward")
		await until(func() -> bool: return t.global_position.z > 7.0, 6.0)
		press("left" if side > 0 else "right")
		var inside := 0
		for k in 50:
			await wait(0.05)
			inside += int(_cart_in())
		var was := t.global_position
		press("left" if side > 0 else "right", false)
		await wait(2.5)
		let_go()
		check(inside == 0, "round the end of a row of shelves the trailer swings past them (%d of 50 looks)" % inside)
		check(t.global_position.distance_to(was) > 1.5, "and the tractor gets on (%.1f m)" % t.global_position.distance_to(was))
	# In a place too narrow for the trailer it stops, and whoever insists gets out again.
	await _farm(0.3, [], 0.5, 1, 1)
	await _get_in()
	for i in 2:
		b._add.rpc(7200 + i, "bookshelf", Vector3i.ZERO, 0, _ground(-18.0 + (i * 2 - 1) * 1.32, 4.0), PI / 2, {}, false)
	await _put_out(Vector3(-18.0, 0, 0.0), PI)
	press("forward")
	await wait(7.0)
	let_go()
	check(t.global_position.z > 9.0, "between two shelves it comes through in the end (z %.1f)" % t.global_position.z)
	await _farm(0.3)
	await _get_in()
	# Somebody builds right on top of it.
	await _put_out(Vector3(-18.0, 0, 5.0), PI)
	b._add.rpc(b._next_id, "bookshelf", Vector3i.ZERO, 0, _ground(-18.0, 5.2), 0.0, {}, false)
	await wait(0.2)
	check(t.touches(t.global_position) > 0, "a shelf stands in it")
	from = t.global_position
	press("back")
	await wait(3.0)
	let_go()
	check(t.touches(t.global_position) == 0 or t.global_position.distance_to(from) > 1.5, "it still gets away (%.1f m)" % t.global_position.distance_to(from))
	await _get_out()
	check(yard.aboard(me().id) == null, "and nobody has to stay on it")


func _sparks() -> void:
	await _farm(0.3)
	t.jar = 0.3
	t.water = 0.2
	await wait(4.0)
	check(t.jar > 0.38 and t.water > 0.4, "in the shed it charges and its barrel fills (%.2f, %.2f)" % [t.jar, t.water])
	b.pieces[at.jar].data.sparks = 0.0
	await wait(2.5)
	var was := t.jar
	await wait(1.5)
	check(absf(t.jar - was) < 0.02, "without sparks it only stands there")
	me().teleport(b.pieces[at.shed].pos + Vector3(2.3, 0.2, 1.3))
	face(b.pieces[at.shed].pos + TractorShed.CONSOLE)
	await wait(0.4)
	check(_prompt().contains("spark"), "and says so (%s)" % _prompt())
	await _put_out(Vector3(-18.5, 0, 4.0), PI)
	t.jar = 0.003
	check(await _get_in(), "at the wheel")
	press("forward")
	await wait(3.0)
	check(t.empty() and t.motion.length() > 0.6 and t.motion.length() < Tractor.CRAWL + 0.1, "empty it crawls (%.2f m/s)" % t.motion.length())
	check(_prompt().contains("empty") and said.any(func(w: String) -> bool: return w.contains("crawls home")), "and says why (%s)" % _prompt())
	let_go()
	t.jar = 1.0
	var used := t.jar
	press("forward")
	await wait(2.0)
	let_go()
	used -= t.jar
	check(used > 0.001 and used < 0.03, "a minute of driving takes %d of its %d sparks" % [roundi(used * 30.0 * Tractor.FULL), roundi(Tractor.FULL)])


func _load() -> void:
	await _farm(0.3)
	t.items = {"carrot": 60, "kale": 10, "seed_carrot": 5, "honey": 2, "weed": 3}
	var shed: Base.Piece = b.pieces[at.shed]
	me().teleport(shed.pos + Vector3(2.3, 0.2, 1.3))
	_paws()
	face(shed.pos + TractorShed.CONSOLE)
	await wait(0.4)
	check(_prompt().contains("Sell 40 off the trailer"), "the shed offers what the market boat takes today (%s)" % _prompt())
	var money := Save.money
	await tap("interact")
	await wait(0.4)
	var got := Save.money - money
	check(got == 30 * TractorShed.price("carrot") + 10 * TractorShed.price("kale") and t.items.carrot == 30 and t.items.honey == 2 and t.items.seed_carrot == 5, "$%d for thirty carrots and ten kale, the rest stays (%s)" % [got, t.items])
	await wait(0.3)
	check(_prompt().contains("enough of that for today"), "of each they want thirty a day (%s)" % _prompt())
	Clock.now += Clock.DAY
	await wait(0.4)
	check(TractorShed.count(TractorShed.load_of(shed, t.items)) == 30, "and tomorrow again")
	var cheap: Array = []
	for item: String in Items.LIST:
		if TractorShed.takes(item) and (Items.SEED_PRICES.has(item) or TractorShed.price(item) >= FarmStand.price_of(item)):
			cheap.append(item)
	check(cheap.is_empty(), "nothing bought can be sold there, and a stand always pays better %s" % [cheap])
	# The trailer as a basket.
	await _put_out(Vector3(-18.5, 0, 4.0), PI)
	me().teleport(t.cart * Vector3(1.7, 0.2, 0))
	face(t.cart * Vector3(0, 0.6, 0.2))
	await wait(0.4)
	check(_prompt().contains("RMB  Trailer") and _prompt().contains("Drive"), "beside it one looks into the trailer (%s)" % _prompt())
	Save.give({"seed_pea": 3})
	yard.basket_put(t.id, {"seed_pea": 3})
	await wait(0.4)
	check(t.items.get("seed_pea", 0) == 3 and Save.count("seed_pea") == 0, "seeds go in from the side")
	yard.order(t.id, "get", {"items": {"carrot": 6}})
	await wait(0.3)
	check(Save.count("carrot") == 6, "and carrots come out")
	me().teleport(t.cart * Vector3(0, 0.2, 2.6))
	await wait(0.3)
	yard.order(t.id, "board")
	await wait(0.3)
	check(t.crew[0] == me().id, "one can get on from behind the trailer too")
	await _get_out()


## Taking the shed down and putting it up again.
func _parked() -> void:
	Ideas.grant(FieldData.TRACTOR)
	await _farm(0.3)
	t.items = {"carrot": 7}
	me().teleport(b.pieces[at.shed].pos + Vector3(2.3, 0.2, 1.3))
	await wait(0.2)
	check(b.take_down(at.shed).is_empty(), "the shed comes down")
	await wait(1.2)
	check((Save.count("gear") == 3 or Controls.block() and Save.count("piece:tractor_shed") == 1) and world.fields.tractor() == t and t.berth == Ship.Berth.FREE and t.home == 0 and t.items.carrot == 7, "its parts come back, and the tractor stands there with its load")
	var spot := _ground(-18.0, 1.0)
	me().teleport(spot + Vector3(2.6, 0.3, 0))
	await wait(0.2)
	var why := b.build(FieldData.SHED, Vector3i.ZERO, 0, spot, 0.0)
	await wait(1.2)
	check(why.is_empty() and world.fields.sheds().size() == 1 and world.fields.tractors().size() == 1 and t.home == world.fields.sheds()[0].id, "a new shed gets the same tractor, not a second one (%s %s)" % [why, said.slice(-1)])
	yard.order(world.fields.sheds()[0].id, "bell")
	await wait(0.5)
	check(t.berth == Ship.Berth.HELD, "and rings for it")
	# Driving in by oneself.
	check(await _get_in(), "at the wheel")
	press("forward")
	await wait(2.6)
	press("forward", false)
	await wait(4.2)
	var shed: Base.Piece = world.fields.sheds()[0]
	await _put_out(shed.pos + Vector3(0, 0, -3.0), PI)
	yard._time += 5.0
	press("forward")
	await until(func() -> bool: return t.global_position.z > shed.pos.z - 0.35, 5.0)
	let_go()
	check(await until(func() -> bool: return t.berth == Ship.Berth.HELD, 5.0), "stopped in the shed, it's parked")


# ------------------------------------------------------------------ farm boxes

func _cards() -> void:
	await _farm(0.3)
	check(await until(func() -> bool: return _table().data.get("cards", []).size() == 1, 14.0), "the first card comes soon")
	var card: Dictionary = _table().data.cards[0]
	check(card.asks.size() == 2 and card.asks.all(func(a: Array) -> bool: return BoxData.EVER.has(a[0])), "and asks for two things anybody can grow: %s" % BoxData.list_words(card.asks))
	var seen := {}
	var longest := ""
	for i in 400:
		Ideas.bought["ducks"] = true
		Ideas.bought["bees"] = true
		var asks := boxes.wishes(_table().data, 5)
		var words := "For %s: %s" % ["Barnaby", BoxData.list_words(asks)]
		longest = words if words.length() > longest.length() else longest
		for a: Array in asks:
			seen[a[0]] = true
	check(longest.length() <= 76 and seen.has("egg") and seen.has("honey") and not seen.has("cherry"), "what they ask for fits on a line and can be had here (%d: %s)" % [longest.length(), longest])
	var cards := 1
	for i in 60:
		Clock.now += Clock.DAY * 0.05
		await wait(0.55)
		cards = maxi(cards, _table().data.cards.size())
	check(cards == BoxData.CARDS, "no more than three hang there")
	check(_table().data.cards.all(func(c: Dictionary) -> bool: return Clock.day() - int(c.day) <= BoxData.DAYS) and not said.any(func(w: String) -> bool: return w.contains("cross")), "old ones come down by themselves")


func _pack() -> void:
	await _farm(0.3)
	var p := _table()
	p.data.cards = [{"id": 1, "who": "pip", "asks": [["carrot", 2], ["egg", 1]], "day": 9, "reg": false}]
	p.data["next"] = 99.0
	b._tell(p)
	p = _table()
	boxes.picked({"carrot": 1})
	me().teleport(p.node.to_global(Vector3(-0.45, 0.15, 1.2)))
	await wait(0.3)
	var spots := [Vector2(-0.2, 0.05), Vector2(0.15, 0.05), Vector2(-0.02, -0.12)]
	var items := ["carrot", "carrot", "egg"]
	for i in 3:
		_paws(items[i])
		face(p.node.to_global(BoxLooks.BOX + Vector3(spots[i].x, BoxLooks.FLOOR + 0.05, spots[i].y)))
		await wait(0.35)
		if i == 0:
			check(_prompt().contains("Put it in") and _prompt().contains("2 carrots and an egg"), "the box says what it's for (%s)" % _prompt())
		await tap("reel")
		await wait(0.35)
	p = _table()
	var box: Array = p.data.box
	check(box.size() == 3 and Save.count("carrot") == 0 and Save.count("egg") == 0, "three things are in the box (%s)" % [said.slice(-2)])
	if box.size() == 3:
		check(Vector2(box[0].x, box[0].z).distance_to(spots[0]) < 0.06 and Vector2(box[2].x, box[2].z).distance_to(spots[2]) < 0.06, "where I looked")
		check(box[0].f and not box[1].f, "one carrot was picked today, the other wasn't")
	check(BoxData.missing(p.data.cards[0], box).is_empty(), "and it's all they asked for")
	_paws()
	face(p.node.to_global(BoxLooks.BOX + Vector3(box[2].x, BoxLooks.FLOOR + 0.05, box[2].z)))
	await wait(0.35)
	check(_prompt().contains("egg out"), "with free paws it comes out again (%s)" % _prompt())
	await tap("interact")
	await wait(0.35)
	check(_table().data.box.size() == 2 and Save.count("egg") == 1, "the egg is back")
	face(p.node.to_global(BoxLooks.LID_AT))
	await wait(0.35)
	check(_prompt().contains("at least 5"), "two things aren't a box yet (%s)" % _prompt())
	_paws("plank")
	check(not BoxData.takes("plank") and not BoxData.takes("seed_carrot") and not BoxData.takes(CafeMenu.sample("crab_cakes", 3)) and BoxData.takes(Goods.id("jam", "cherry", 2)) and BoxData.takes("honey"), "planks, seeds and dinners stay out, jam and honey go in")
	# Things lie on each other, up to the rim.
	var pile: Array = []
	for i in 12:
		var y := BoxData.lie(pile, "tomato", 0.0, 0.0)
		if not is_finite(y):
			break
		pile.append({"i": "tomato", "x": 0.0, "z": 0.0, "y": y})
	check(pile.size() in [2, 3] and is_finite(BoxData.lie(pile, "tomato", 0.25, 0.1)), "a pile goes up to the rim, beside it is still room (%d high)" % pile.size())


func _box(items: Array, by := "a", fresh := true) -> Array:
	var out: Array = []
	for i in items.size():
		out.append({"i": items[i], "x": -0.27 + 0.18 * (i % 4), "z": -0.13 + 0.13 * (i / 4), "y": 0.0, "r": 0.0, "by": by, "f": fresh})
	return out


func _worth() -> void:
	var card := {"id": 1, "who": "pip", "asks": [["carrot", 2], ["tomato", 1], ["fruit", 1]], "day": 1, "reg": false}
	var poor := BoxData.worth(card, _box(["potato", "potato", "potato", "potato", "potato"], "a", false))
	var some := BoxData.worth(card, _box(["carrot", "carrot", "tomato", "potato", "potato", "apple"], "a", false))
	var good := BoxData.worth(card, _box(["carrot", "carrot", "tomato", "apple", "kale", "pea", "radish", "sweetcorn", "egg", "potato", "pumpkin", "melon"]))
	check(poor.sum < some.sum and some.sum < good.sum and some.met == 3 and poor.met == 0, "a full, fresh box with all they asked for pays best ($%d, $%d, $%d)" % [poor.sum, some.sum, good.sum])
	print("NOTE  a box: %s, %s, %s" % [poor, some, good])
	var own := Goods.id("jam", "cherry", 3)
	check(BoxData.value(own) <= BoxData.DEAREST, "nothing in it counts for more than $%d" % BoxData.DEAREST)
	var shares := BoxData.shares(_box(["carrot", "carrot", "carrot"], "a") + _box(["pea"], "b"), 101)
	check(shares.a + shares.b == 101 and shares.a == 75 or shares.a == 76, "two who packed share it by what they put in (%s)" % [shares])
	check(BoxData.missing({"asks": [["fruit", 1], ["apple", 1]]}, _box(["apple"])).size() == 1, "one apple isn't two wishes")
	# No money out of the shop.
	var bought: Array = []
	for item: String in Items.SEED_PRICES:
		if BoxData.takes(item) and BoxData.value(item) > int(Items.SEED_PRICES[item]):
			bought.append(item)
	check(bought.is_empty(), "what the shop sells is worth no more in a box %s" % [bought])


func _fetch() -> void:
	for way: String in ["walk", "post"]:
		await _farm(0.3)
		var p := _table()
		p.data.merge({"cards": [{"id": 1, "who": "pip", "asks": [["carrot", 2]], "day": 9, "reg": false}], "next": 99.0, "box": _box(["carrot", "carrot", "pea", "kale", "radish", "tomato"], FarmStand.my_key())}, true)
		b._tell(p)
		p = _table()
		me().teleport(p.node.to_global(Vector3(-0.2, 0.15, 1.25)))
		_paws()
		await wait(0.2)
		face(p.node.to_global(BoxLooks.LID_AT))
		await wait(0.35)
		var pay: Dictionary = BoxData.worth(p.data.cards[0], p.data.box)
		check(_prompt().contains("Close the lid, $%d" % pay.sum), "the lid says what it brings (%s)" % _prompt())
		await tap("interact")
		await wait(0.4)
		p = _table()
		check(p.data.shut.size() == 1 and p.data.box.is_empty() and p.data.cards.is_empty(), "the lid is on, and there's a new box")
		check(not b.take_down(p.id).is_empty(), "the table stays until somebody came")
		p.data.shut[0].way = way
		p.data.shut[0].goes = Clock.now + 1.0
		await wait(2.0)
		p = _table()
		check(p.data.shut.is_empty() and int(p.data.tin.get(FarmStand.my_key(), 0)) == pay.sum and p.data.folk.has("pip") and p.data.has("note"), "%s: it's gone, $%d is in the tin and Pip orders again" % [way, pay.sum])
		await wait(5.0)
		var money := Save.money
		face(p.node.to_global(BoxLooks.TIN + Vector3.UP * 0.1))
		await wait(0.35)
		await tap("interact")
		await wait(0.35)
		check(Save.money == money + pay.sum and _table().data.tin.is_empty(), "and then in my pocket (%s)" % _prompt())
	var p := _table()
	p.data["next"] = 0.0
	Clock.now += Clock.DAY * (BoxData.AGAIN + 0.1)
	await wait(0.8)
	check(_table().data.cards.size() == 1 and _table().data.cards[0].who == "pip" and _table().data.cards[0].reg, "two days later Pip's card hangs there again")


func _saved() -> void:
	await _farm(0.3, _plots("kale"))
	await _put_out(Vector3(-18.5, 0, 4.0), 1.0)
	t.items = {"kale": 12}
	t.jar = 0.4
	t.water = 0.6
	t.tool = Tractor.PICK
	_table().data.merge({"cards": [{"id": 4, "who": "gus", "asks": [["pea", 2]], "day": 9, "reg": true}], "box": _box(["pea", "kale"], "k"), "tin": {"k": 20}, "folk": {"gus": {"n": 3, "next": 11.0}}, "next": 99.0}, true)
	var rows: Array = bytes_to_var(var_to_bytes(b.save_state()))
	var ships: Array = bytes_to_var(var_to_bytes(yard.save_state()))
	b.load_state(rows)
	yard.load_state(ships)
	await wait(1.2)
	t = world.fields.tractor()
	check(world.fields.tractors().size() == 1 and t.global_position.distance_to(_ground(-18.5, 4.0)) < 0.3 and t.items.kale == 12 and absf(t.jar - 0.4) < 0.01 and absf(t.water - 0.6) < 0.01 and t.tool == Tractor.PICK, "after loading the tractor stands where it stood, with its load, its sparks and its tool")
	check(yard.home_ship(at.shed) == t, "and knows its shed")
	var d := _table().data
	check(d.cards.size() == 1 and d.box.size() == 2 and d.tin.k == 20 and d.folk.gus.n == 3, "the box, the card, the tin and the regulars too")
	# A save somebody played about with.
	for bad: Variant in [{"cards": 5, "box": "x", "shut": [1, {}], "folk": [], "tin": {"a": NAN, 3: 2}}, {"cards": [{"who": "nobody", "asks": [["carrot", 2]]}, {"who": "gus", "asks": [["lava", 1], ["pea", 900]]}], "box": [{"i": "plank"}, {"i": "pea", "x": INF, "z": 90.0}], "sent": 4, "note": {"who": 3}, "today": 7, "next": "soon", "picked": 3}]:
		rows = b.save_state().duplicate(true)
		for row: Array in rows:
			if row[1] == FieldData.TABLE:
				row[6] = bad.duplicate(true)
			elif row[1] == FieldData.SHED:
				row[6] = {"sold": "much"}
			elif row[1] == FieldData.ROW and row[0] == at.fields[0]:
				row[6] = {}
		b.load_state(rows)
		await wait(0.7)
		d = _table().data
		check(d.box.all(func(x: Dictionary) -> bool: return BoxData.takes(x.i) and absf(x.x) < 0.5) and d.cards.all(func(c: Dictionary) -> bool: return int(c.asks[0][1]) <= 3) and TractorShed.sold_today(b.pieces[at.shed]).size() == 1, "a strange save loads, only what belongs there stays")
	ships[0].merge({"tool": 99, "wet": NAN, "jar": 7.0, "items": {"kale": -3}}, true)
	yard.load_state(ships)
	await wait(0.5)
	t = world.fields.tractor()
	check(t.tool == 3 and t.water == 1.0 and t.jar <= 1.0 and t.items.is_empty(), "and a strange tractor too")
	# A night slept through.
	yard.order(at.shed, "bell")
	me().teleport(b.pieces[at.shed].pos + Vector3(2.3, 0.2, 1.3))
	await wait(0.3)
	yard.order(at.shed, "bell")
	await wait(0.5)
	t.jar = 0.1
	t.water = 0.0
	world.fields.fast_forward(300.0)
	check(t.jar > 0.95 and t.water == 1.0, "slept through, it's charged and full in the morning (%.2f)" % t.jar)


## Words no honest game sends.
func _bad() -> void:
	await _farm(0.3)
	var p := _table()
	p.data.merge({"cards": [{"id": 1, "who": "pip", "asks": [["carrot", 2]], "day": 9, "reg": false}], "next": 99.0}, true)
	me().teleport(p.node.to_global(Vector3(-0.2, 0.15, 1.25)))
	await wait(0.3)
	for with: Dictionary in [{}, {"item": 5}, {"item": "plank", "x": 0.0, "z": 0.0, "r": 0.0}, {"item": "carrot", "x": INF, "z": 0.0, "r": 0.0}, {"item": "carrot", "x": "a", "z": 0.0, "r": 0.0}, {"item": "goods:jam:9:0:lava", "x": 0.0, "z": 0.0, "r": 0.0}]:
		b.ask(p.id, "box_put", with)
		await wait(0.2)
	check(_table().data.box.is_empty(), "nothing odd gets into the box")
	b.ask(p.id, "box_put", {"item": "carrot", "x": 99.0, "z": -99.0, "r": 1.0})
	await wait(0.25)
	check(_table().data.box.size() == 1 and absf(_table().data.box[0].x) < BoxData.SIZE.x, "a place outside is the nearest one inside")
	var money := Save.money
	for what: String in ["box_shut", "box_tin", "box_gold"]:
		b.ask(p.id, what, {})
		await wait(0.25)
	b.ask(p.id, "box_out", {"n": 7, "item": "crystal"})
	b.ask(at.shed, "box_shut", {})
	await wait(0.3)
	check(_table().data.shut.is_empty() and Save.money == money and Save.count("crystal") == 0, "no box out of one carrot, no coins out of an empty tin")
	me().teleport(_ground(-24, 15) + Vector3.UP * 0.1)
	await wait(0.3)
	b.ask(p.id, "box_out", {"n": 0, "item": "carrot"})
	world.fields.ask("sell", at.shed)
	t.items = {"carrot": 20}
	await wait(0.3)
	world.fields.ask("sell", at.shed)
	world.fields.ask("tool", t.id, 1)
	await wait(0.3)
	check(_table().data.box.size() == 1 and t.items.carrot == 20 and t.tool == 0 and Save.money == money, "and nothing from far away, or from somebody who isn't driving")
	t.items = {}
	# A guest who says they're somewhere else.
	yard._release(t)
	t.crew[0] = 1
	var from := t.global_position
	check(not Shipyard._honest(t, 30.0, 0.0, 0.0, 0.1), "nobody drives thirty metres in a moment")
	check(t.sweep(from, Vector3(-40, 0, 0)).x > -34.0 and t.sweep(from, Vector3(0, 0, 0.3)) != from, "and not through the sea")
	t.crew[0] = 0


# ------------------------------------------------------------------ what it brings in

## One day on a farm of nine fields with the tractor, a person's way: pick, plough, sow, water, and sell. The same
## on foot. And a day of packing boxes with what the fields gave.
func _econ() -> void:
	print("NOTE  prices: ", Items.CROPS.keys().map(func(c: String) -> Array: return [c, Items.CROPS[c].gives.keys().filter(TractorShed.takes).map(TractorShed.price), Items.CROPS[c].gives.keys().map(FarmStand.price_of)]))
	var kinds := ["carrot", "kale", "potato", "sweetcorn", "tomato", "pumpkin", "radish", "pea", "melon"]
	await _farm(0.05, [], 0.5, 3, 3)
	for i in 9:
		for n in 6:
			_f(i).data.plots[n] = Garden.plant(kinds[i], 1, 1.0, 0.9)
			_f(i).data.plots[n]["care_time"] = 1.0
		_f(i).data.rich = 4
		_f(i).data.moisture = 0.5
	var start_ := Clock.now
	var busy := 0.0
	var sold := 0
	var money := Save.money
	t.items = {"compost": 20}
	check(await _get_in(), "at the wheel")
	while Clock.now < start_ + Clock.DAY * 0.93:
		var ripe := _all(func(q: Dictionary) -> bool: return float(q.get("grown", 0.0)) >= 1.0 and q.has("crop"))
		var thirsty: bool = at.fields.any(func(id: int) -> bool: return BedWords.drinks(b.pieces[id]) and b.pieces[id].data.moisture < 0.36)
		var from := Clock.now
		if ripe >= 12 and sold < TractorShed.IN_ALL:
			for tool: int in [Tractor.PICK, Tractor.PLOUGH, Tractor.SOW]:
				t.tool = tool
				for s in 3:
					await _down(-24.0 + (s - 1) * FieldRow.SIZE.z)
			t.jar = 1.0
			yard._snap(t, TractorShed.held_at(b.pieces[at.shed]), PI)
			yard._hold(t, b.pieces[at.shed])
			await wait(0.3)
			var list := TractorShed.load_of(b.pieces[at.shed], t.items)
			sold += TractorShed.count(list)
			me().world.fields._sell(1, me(), at.shed)
			await wait(0.3)
		elif thirsty:
			t.tool = Tractor.WATER
			t.water = 1.0
			for s in 3:
				await _down(-24.0 + (s - 1) * FieldRow.SIZE.z)
		else:
			await wait(3.0)
			continue
		busy += Clock.now - from + 15.0           # and getting on and off, and turning round
	print("NOTE  a day with the tractor: $%d for %d things, busy %.1f of 14 minutes, left on the trailer: %s" % [Save.money - money, sold, busy / 60.0, t.items])
	await _get_out()
	# Boxes: twenty days of cards, packed as somebody packs who has most of it.
	seed(5)
	for care: String in ["quick", "careful"]:
		await _farm(0.1)
		var d := _table().data
		d.merge(BoxData.fresh_table(), true)
		var days := 20
		var sum := 0
		var goods := 0
		var n := 0
		var first := Clock.now
		while Clock.now < first + days * Clock.DAY:
			Clock.now += Clock.DAY * 0.02
			boxes.tick(0.5)
			d = _table().data
			if not d.cards.is_empty() and d.shut.size() < BoxData.SHUT and Clock.part() < 0.7:
				var card: Dictionary = d.cards[0]
				var items: Array = []
				for a: Array in card.asks:
					var what: String = {"fruit": "melon", "green": "kale", "flower": "daisy", "jar": Goods.id("jam", "tomato", 2)}.get(a[0], a[0])
					if care == "careful" or randf() < 0.7:
						for i in int(a[1]):
							items.append(what)
				var more := kinds.duplicate()
				more.shuffle()
				while items.size() < (11 if care == "careful" else 6):
					items.append(more.pop_back() if care == "careful" else "carrot")
				d.box = _box(items, "a", care == "careful")
				var pay := BoxData.worth(card, d.box)
				sum += pay.sum
				goods += pay.goods
				n += 1
				boxes._shut(_table())
				_table().data.shut[-1].goes = Clock.now
		print("NOTE  boxes, %s: %.1f a day, $%d a day, of that $%d for what's in them, $%d each, regulars %s" % [care, float(n) / days, sum / days, goods / days, sum / maxi(1, n), _table().data.folk.keys()])


# ------------------------------------------------------------------ two of us

func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	check(Net.host({"port": coop_port(24597), "keep_packs": "server"}).is_empty(), "host opened")
	Controls.set_menu_open(false)
	await wait(0.4)
	await _farm(0.3, _plots("carrot"), 0.5, 1, 3)
	t.items = {"seed_kale": 8}
	t.tool = Tractor.PICK
	t.jar = 1.0
	var p := _table()
	p.data.merge({"cards": [{"id": 1, "who": "pip", "asks": [["carrot", 1]], "day": 9, "reg": false}], "next": 99.0, "box": _box(["pea", "kale", "radish"], FarmStand.my_key())}, true)
	b._tell(p)
	yard._publish(t)
	_write("ready", JSON.stringify(at))
	check(await until(func() -> bool: return multiplayer.get_peers().size() == 1, 60.0), "a friend comes")
	show_home()
	var friend: int = multiplayer.get_peers()[0]
	check(await until(func() -> bool: return t.crew[0] == friend, 40.0), "they sit down at the wheel")
	me().teleport(t.cart * Vector3(1.6, 0.3, -0.2))
	await wait(0.4)
	yard.order(t.id, "board")
	check(await until(func() -> bool: return t.rider(1) == 1, 5.0), "and I sit on the trailer")
	_write("aboard")
	await wait(0.3)
	var worst := 0.0
	var jump := 0.0
	var last := t.cart.origin
	var till := Time.get_ticks_msec() + 40000
	while not FileAccess.file_exists(_sync.path_join("drove")) and Time.get_ticks_msec() < till:
		await get_tree().process_frame
		jump = maxf(jump, t.cart.origin.distance_to(last))
		last = t.cart.origin
		worst = maxf(worst, me().global_position.distance_to(t.seat_pose(1).origin))
	check(worst < 0.6 and jump < 0.6, "I ride along on my seat, without a jolt (%.2f m, %.2f m)" % [worst, jump])
	var words := FileAccess.get_file_as_string(_sync.path_join("drove")).split(" ")
	await wait(0.6)
	check(t.global_position.distance_to(Vector3(words[0].to_float(), words[1].to_float(), words[2].to_float())) < 0.25, "it stands at the same place on both screens (%s, %s)" % [t.global_position, words])
	check(_all(func(q: Dictionary) -> bool: return q.has("crop")) <= 2 and int(t.items.get("carrot", 0)) >= 60, "their drive brought in the carrots (%s)" % [t.items])
	await _get_out()
	# I stand in their way.
	me().teleport(t.global_position + t.global_basis * Vector3(0, 0.3, -5.5))
	await wait(0.3)
	var stood := me().global_position
	_write("inway")
	await _read("honked", 30.0)
	check(Vector2(me().global_position.x - stood.x, me().global_position.z - stood.z).length() < 0.3 and absf(t.to_local(stood).z) > Tractor.NOSE - 0.1, "they stop in front of me and don't push (%.2v)" % t.to_local(stood))
	me().teleport(_ground(-18, 2) + Vector3.UP * 0.1)
	_write("gone")
	check(await until(func() -> bool: return _table().data.box.size() == 5, 40.0), "the friend puts two things in my box")
	check(await until(func() -> bool: return _table().data.shut.size() == 1, 20.0), "and closes it")
	var pays: Dictionary = _table().data.shut[0].pays
	check(pays.size() == 2 and int(pays[FarmStand.my_key()]) > 0, "both of us are paid for it (%s)" % [pays.values()])
	_table().data.shut[0].goes = Clock.now
	check(await until(func() -> bool: return _table().data.tin.size() == 1, 20.0), "the friend took their share and left mine")
	var tool := t.tool
	_write("cheat")
	await _read("cheated", 40.0)
	check(t.tool == tool and _table().data.box.is_empty() and t.global_position.distance_to(Vector3(words[0].to_float(), words[1].to_float(), words[2].to_float())) < 12.0, "nothing came of the words a cheater sends")
	_write("end")
	await until(func() -> bool: return multiplayer.get_peers().is_empty(), 30.0)


func _guest() -> void:
	at = JSON.parse_string(await _read("ready", 60.0))
	for key: String in ["shed", "jar", "table"]:
		at[key] = int(at[key])
	at.fields = at.fields.map(func(n: float) -> int: return int(n))
	Net.join("127.0.0.1:%d" % coop_port(24597))
	check(await until(func() -> bool: return Net.active and me() != null and b.pieces.has(at.table) and world.fields.tractor() != null, 60.0), "on their farm")
	Controls.set_menu_open(false)
	await wait(1.5)
	t = world.fields.tractor()
	check(t.tool == Tractor.PICK and t.items.get("seed_kale", 0) == 8 and t.berth == Ship.Berth.HELD and _f(0).data.plots[0].crop == "carrot", "late, and I see the tractor, its load and the field")
	check(await _get_in(), "I may drive it")
	await _read("aboard", 40.0)
	check(await until(func() -> bool: return t.rider(1) == 1, 5.0), "the host sits behind me")
	press("forward")
	await until(func() -> bool:
		var off := angle_difference(t.rotation.y, PI + clampf((t.global_position.x + 24.0) * -0.5, -0.4, 0.4))
		press("left", off > 0.03)
		press("right", off < -0.03)
		return t.global_position.z > 11.6, 20.0)
	let_go()
	await wait(0.8)
	_write("drove", "%f %f %f" % [t.global_position.x, t.global_position.y, t.global_position.z])
	check(t.global_position.z > 11.0, "down the whole strip (%.1f)" % t.global_position.z)
	await wait(0.4)
	check(int(t.items.get("carrot", 0)) >= 60, "and I see the carrots on the trailer (%s)" % [t.items])
	await tap("turn")
	check(await until(func() -> bool: return t.tool == Tractor.PLOUGH, 3.0), "R changes the tool for everybody")
	await _read("inway", 30.0)
	await wait(0.4)
	press("forward")
	await wait(3.0)
	let_go()
	await wait(0.3)
	_write("honked")
	await _read("gone", 30.0)
	await _get_out()
	check(await until(func() -> bool: return yard.aboard(me().id) == null, 3.0), "I get off")
	var p := _table()
	check(p.data.box.size() == 3 and p.data.cards[0].who == "pip", "I see what's in the box")
	me().teleport(p.node.to_global(Vector3(-0.45, 0.15, 1.2)))
	await wait(0.6)
	for i in 2:
		_paws(["carrot", "tomato"][i])
		face(p.node.to_global(BoxLooks.BOX + Vector3([-0.1, 0.2][i], BoxLooks.FLOOR + 0.05, 0.10)))
		await wait(0.4)
		await tap("reel")
		await until(func() -> bool: return _table().data.box.size() == 4 + i, 4.0)
	check(_table().data.box.size() == 5 and Save.count("tomato") == 0, "my two things lie in it (%s)" % _prompt())
	_paws()
	p = _table()
	face(p.node.to_global(BoxLooks.LID_AT))
	await wait(0.5)
	await tap("interact")
	check(await until(func() -> bool: return _table().data.shut.size() == 1, 5.0), "the lid is on (%s)" % _prompt())
	check(await until(func() -> bool: return _table().data.tin.size() == 2, 40.0), "somebody fetched it")
	var money := Save.money
	face(p.node.to_global(BoxLooks.TIN + Vector3.UP * 0.1))
	await wait(0.5)
	await tap("interact")
	check(await until(func() -> bool: return Save.money > money, 5.0), "and my coins are mine (%s)" % _prompt())
	await _read("cheat", 40.0)
	for row: Array in [["tool", t.id, 1], ["sell", at.shed, 0], ["gold", 1, 1], ["sell", -7, 9]]:
		world.fields.ask(row[0], row[1], row[2])
		await wait(0.2)
	yard._sail.rpc_id(1, t.id, t.lease, 900, Vector3(0, 2, 0), 0.0, false)
	for with: Dictionary in [{"item": "crystal", "x": 0.0, "z": 0.0, "r": 0.0}, {"item": "carrot", "x": NAN, "z": 0.0, "r": 0.0}]:
		b._request_use.rpc_id(1, at.table, "box_put", with)
		await wait(0.2)
	b._request_use.rpc_id(1, at.table, "box_shut", {})
	await wait(0.5)
	_write("cheated")
	await _read("end", 30.0)
