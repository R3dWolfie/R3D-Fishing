extends "res://tests/base.gd"
## Planting and chopping trees: tools/test.sh trees

const PALM := "sapling_palm"
const PINE := "sapling_pine"

var _message := ""


func _ready() -> void:
	await start()
	b = world.base
	Net.play_solo()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	me().angler.message.connect(func(s: String) -> void: _message = s)
	Save.tools = ["rod", "axe", "hammer"]
	var wild := await _wild()
	if Save.count(PALM) > 0 and Save.count(PINE) > 0:
		await _garden(wild)
	Net.leave()
	await wait(0.2)
	finish()


func _wild() -> int:
	var h := world.harvest
	var palm := nearest("palm", Vector3(10, 0, 10))
	for i: int in [palm, nearest("pine", h.spots[palm])]:
		var kind: String = h.kinds[i]
		var wood := Save.count("wood")
		var coconuts := Save.count("coconut")
		var hang := h.nuts(i)
		await look_at_node(i)
		me().hold("axe")
		press("reel")
		var fell := await until(func() -> bool: return not h.is_there(i), 7.0)
		press("reel", false)
		var saplings := Save.count("sapling_" + kind)
		check(fell and Save.count("wood") - wood == Harvest.KINDS[kind].gives.wood and saplings in [1, 2],
			"chopped a wild %s and got wood and %d sapling(s)" % [kind, saplings])
		if kind == "palm":
			check(Save.count("coconut") - coconuts == hang, "%d coconuts hung there, %d in the pack" % [hang, Save.count("coconut") - coconuts])
		await wait(0.6)
	h.skip(1000.0)
	check(h.is_there(palm), "the wild palm grows back")
	check(h.felled.get(palm) == 1 and (h._nodes[palm].get_child(0) as MeshInstance3D).mesh == Harvest.tree_mesh("palm", h.nuts(palm)), "with a number of its own, %d" % h.nuts(palm))
	var counts := {}
	for i in h.kinds.size():
		if h.kinds[i] == "palm":
			counts[h.nuts(i)] = counts.get(h.nuts(i), 0) + 1
	check(counts.size() == 5, "palms have from none to four: %s" % counts)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(h.save_state()))
	var had := h.nuts(palm)
	h.reset()
	h.load_state(kept)
	check(h.nuts(palm) == had and h.felled.size() == 1, "and it's the same after loading")
	return palm


func _soil(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


func _look(at: Vector3, from: Vector3) -> void:
	me().teleport(from + Vector3.UP * 0.12)
	await wait(0.22)
	face(at)
	await wait(0.12)


func _select(item: String) -> void:
	var panels: Panels = main.hud.panels
	await tap("log")
	await wait(0.1)
	var icon := panels.icons.texture(item)
	for button: Button in panels.find_children("*", "Button", true, false):
		if button.get_child_count() and button.get_child(0) is TextureRect and button.get_child(0).texture == icon:
			button.pressed.emit()
			await wait(0.1)
			check(me().hands.builder.kind == Items.LIST[item].place and me().held_item == item,
				"clicked %s in the pack" % Items.name_of(item).to_lower())
			return
	check(false, "found %s in the pack" % Items.name_of(item).to_lower())
	panels.close()


func _refused(at: Vector3, from: Vector3, why: String, where: String) -> void:
	me().hold_item(PALM)
	await _look(at, from)
	var n := b.pieces.size()
	var saplings := Save.count(PALM)
	_message = ""
	await tap("reel")
	check(_message == why and b.pieces.size() == n and Save.count(PALM) == saplings,
		"%s refuses planting without using a sapling: '%s'" % [where, _message])


func _plant(item: String, at: Vector3, from: Vector3) -> Base.Piece:
	me().hold_item(item)
	await _look(at, from)
	var n := b.pieces.size()
	var saplings := Save.count(item)
	await tap("reel")
	var fitted := b.pieces.size() == n + 1 and Save.count(item) == saplings - 1
	check(fitted, "planted %s as a sprout%s" % [Items.name_of(item).to_lower(), "" if fitted else ": " + me().hands.builder.why])
	return b.pieces.values()[-1] if fitted else null


func _garden(wild: int) -> void:
	Save.give({PALM: 2})
	await _select(PALM)
	await _refused(_soil(-6, -32), _soil(-6, -28), "Too wet for a tree", "Water")
	await _refused(Vector3(0, Scenery.DECK, -42), Vector3(0, Scenery.DECK, -44), "Trees need soil", "A floor")
	var at := world.harvest.spots[wild]
	await _refused(world.harvest.middle(wild), _soil(at.x - 2.0, at.z), "Too close to another tree", "A standing wild tree")
	var beside := Vector3i(-3, 0, -9)
	Save.give({"plank": 3})
	if await put("floor", beside) == "":
		await _refused(_soil(-7, -27), _soil(-7, -29), "Too close to a wall or floor", "A floor half a metre away")
		b.take_down(b.slots[Base.key(beside, 0)])
	else:
		check(false, "built a floor to test planting beside")
	at = _soil(-6, -27)
	var cell := Vector3i(-2, 0, -9)
	var could_build := b.why_not("floor", cell, 0).is_empty()
	var palm := await _plant(PALM, at, _soil(-6, -29))
	if palm == null:
		return
	check(Trees.stage(palm) == 0 and palm.parts.body.get_child_count() == 0 and palm.parts.has("pick"),
		"a sprout can be aimed at and has no solid trunk")
	check(could_build and b.why_not("floor", cell, 0) == "A tree is in the way", "the sprout keeps a floor from cutting through it")
	await _refused(_soil(-5, -27), _soil(-5, -29), "Too close to another tree", "A planted sprout")
	var saplings := Save.count(PALM)
	var wood := Save.count("wood")
	await _look(palm.pos + Vector3.UP * 0.26, _soil(-6, -29))
	await tap("take_down")
	check(not b.pieces.has(palm.id) and Save.count(PALM) == saplings + 1 and Save.count("wood") == wood,
		"X takes out a sprout and gives its sapling back")
	palm = await _plant(PALM, at, _soil(-6, -29))
	if palm == null:
		return
	saplings = Save.count(PALM)
	me().hold("axe")
	await _look(palm.pos + Vector3.UP * 0.26, _soil(-6, -29))
	await tap("reel")
	await wait(0.3)
	check(not b.pieces.has(palm.id) and Save.count(PALM) == saplings + 1 and Save.count("wood") == wood,
		"one axe swing takes out a sprout and gives its sapling back")
	me().hold("hammer")
	palm = await _plant(PALM, at, _soil(-6, -29))
	if palm == null:
		return
	await _select(PINE)
	var pine := await _plant(PINE, _soil(-10, -25), _soil(-10, -27))
	if pine == null:
		return
	await _grow(palm, pine)
	await _chop(palm)
	await _reopen(pine)


func _grow(palm: Base.Piece, pine: Base.Piece) -> void:
	var stages: Array[int] = []
	var changed := func(id: int) -> void:
		if id == palm.id:
			stages.append(Trees.stage(palm))
	b.piece_changed.connect(changed)
	Rules.now.growth = 2.0
	b._run(30.0, true)
	check(stages.is_empty() and float(palm.data.grown) > 0.1, "growth uses the world rule and sends no update within a stage")
	b._run(60.0, false)
	await _look(palm.pos + Vector3.UP * 0.6, _soil(-6, -29))
	check(stages == [1] and palm.parts.body.get_child_count() == 0 and me().hands.prompt.contains("half grown"),
		"stage one is a small tree without a solid trunk")
	b._run(80.0, false)
	await get_tree().physics_frame
	check(stages == [1, 2] and palm.parts.body.get_child_count() == 1 and palm.parts.body.get_child(0).shape is CylinderShape3D,
		"stage two adds a solid trunk")
	b._run(70.0, false)
	Rules.now.growth = 1.0
	check(stages == [1, 2, 3] and palm.parts.tree.mesh == Harvest.tree_mesh("palm") and Trees.stage(pine) == 2,
		"the palm is full size after 480 seconds and the pine still has time to grow")
	b.piece_changed.disconnect(changed)


func _chop(palm: Base.Piece) -> void:
	me().hold("hammer")
	await _look(palm.pos + Vector3.UP * 1.2, _soil(-6, -29))
	_message = ""
	await tap("take_down")
	check(_message == "Use an axe" and b.pieces.has(palm.id), "X tells you to use an axe on a grown tree")
	me().teleport(Vector3(0, Scenery.DECK, -55))
	b.ask(palm.id, "chop_tree", {"hits": 3})
	check(not palm.parts.has("hp"), "the host ignores axe hits from too far away")
	me().hold("axe")
	await _look(palm.pos + Vector3.UP * 1.2, _soil(-6, -29))
	check(me().hands.prompt == "HIT  Chop", "a grown tree gives the wild tree prompt")
	var wood := Save.count("wood")
	var saplings := Save.count(PALM)
	var rewards: Array[Dictionary] = []
	var got := func(items: Dictionary) -> void: rewards.append(items)
	b.gave.connect(got)
	await tap("reel")
	await wait(0.55)
	check(b.pieces.has(palm.id) and int(palm.parts.get("hp", -1)) == Harvest.KINDS.palm.hp - Items.TOOLS.axe.hits,
		"an axe swing takes hit points from a full-grown palm")
	press("reel")
	var fell := await until(func() -> bool: return not b.pieces.has(palm.id), 6.0)
	press("reel", false)
	b.ask(palm.id, "chop_tree", {"hits": 3})
	await wait(0.3)
	var gained := Save.count(PALM) - saplings
	check(fell and Save.count("wood") - wood == 4 and gained in [1, 2] and rewards.size() == 1,
		"the grown palm fell and paid 4 wood and %d sapling(s) exactly once" % gained)
	b.gave.disconnect(got)


func _reopen(pine: Base.Piece) -> void:
	var id := pine.id
	var pos := pine.pos
	var grown: float = pine.data.grown
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await wait(0.5)
	var loaded: Base.Piece = b.pieces.get(id)
	check(loaded != null and loaded.pos == pos and loaded.kind == "tree_pine" and absf(loaded.data.grown - grown) < 0.005 and Trees.stage(loaded) == 2,
		"the pine and its growth survive leaving and reopening")
	if loaded != null:
		b._run(120.0, false)
		check(Trees.stage(loaded) == 3 and loaded.parts.tree.mesh == Harvest.tree_mesh("pine"),
			"the pine finishes growing after 600 seconds")
