extends Bot
## The small accidents two players had while they were filmed, one after the other:
## R3D_KEYS=block tools/test.sh filmed

func _ready() -> void:
	await start()
	Net.play_solo()
	await wait(0.8)
	world.lurker.set_physics_process(false)
	Net.set_rule("free_building", true)
	await _snack_in_a_boat()
	await _no_bite_from_the_pack()
	await _old_bench()
	await _slope()
	await _wet()
	_hoe()
	finish()


func _keys(action: String, seconds: float) -> void:
	_real(action, true)
	await wait(seconds)
	_real(action, false)
	await wait(0.1)


func _snack_in_a_boat() -> void:
	var yard := world.shipyard
	var boat: Ship = yard._new_ship(yard._next_id, Vector3(12, 0, -75), 0.4, Ship.ACORN)
	yard._next_id += 1
	yard._publish(boat)
	boat.crew[0] = me().id
	yard.riders[me().id] = boat
	yard._new_helm(boat)
	yard._publish(boat)
	Save.give({"coconut": 3})
	Save.food = 30.0
	await wait(1.0)
	me().hold_item("coconut")
	await wait(0.4)
	check(me().hands.keys.contains("Eat") and me().hands.prompt.contains("Get out"), "a boat says both: %s | %s" % [me().hands.prompt, me().hands.keys])
	await tap("reel")
	await wait(0.4)
	check(me().boat() == boat and Save.count("coconut") == 2 and Save.food > 31.0, "a snack in a boat is eaten, and we stay in (%s, %d, %.0f)" % [me().boat(), Save.count("coconut"), Save.food])
	await tap("interact")
	await wait(0.6)
	check(me().boat() == null, "and we can still get out")
	me().teleport(Vector3(-9.0, world.terrain.height(-9.0, -14.0) + 0.1, -14.0))
	await wait(0.6)


func _no_bite_from_the_pack() -> void:
	if not Controls.block():
		return
	Save.give({"potato": 8})
	Save.food = 40.0
	main.hud.panels.open("pack")
	await wait(0.4)
	main.hud.panels._on_pack_click("potato", 8)
	await wait(0.5)
	check(Save.count("potato") == 8 and me().held_item == "potato" and not Controls.menu_open, "a click takes the potato in the paw (%d, %s)" % [Save.count("potato"), me().held_item])
	check(Panels.describe("potato").contains("take it in hand"), "and the window says so: %s" % Panels.describe("potato"))
	await tap("reel")
	await wait(0.3)
	check(Save.count("potato") == 7, "a press outside is a bite (%d)" % Save.count("potato"))


func _old_bench() -> void:
	var at := Vector3(-14.0, 2.416, -6.5)
	check(world.base.build("workbench", Vector3i.ZERO, 0, at, 0.0) == "", "a bench up on the meadow")
	await wait(0.3)
	if not Save.tools.has("hammer"):
		Save.tools.append("hammer")
	me().hold("hammer")
	me().teleport(at + Vector3(0, 0.1, 2.4))
	await wait(0.4)
	face(at + Vector3.UP * 0.75)
	await wait(0.4)
	var bench: Base.Piece = me().hands.aimed_piece()
	print("NOTE looking at %s, prompt %s, keys %s, left button %s, piece %s, sitting %s, line %d" % [bench.kind if bench != null else "nothing", me().hands.prompt, me().hands.keys, Controls.plan.hit, Controls.plan.piece, me().sitting, me().angler.state])
	if Controls.block():
		await _keys("hit", 1.6)
	else:
		await tap("take_down")
	await wait(0.4)
	check(world.base.pieces.values().all(func(p: Base.Piece) -> bool: return p.kind != "workbench"), "the hammer takes it apart")


func _slope() -> void:
	var c := Vector3i(-6, 0, -3)
	check(world.base.sinks(c) > 0.7, "that floor goes into the slope (%.2f)" % world.base.sinks(c))
	check(world.base.sinks(Vector3i(3, 0, -10)) < 0.4, "the one on the beach doesn't (%.2f)" % world.base.sinks(Vector3i(3, 0, -10)))
	Save.give({"piece:floor": 2})
	me().hold_item("piece:floor")
	me().teleport(Vector3(-18.0, world.terrain.height(-18.0, -5.4) + 0.1, -5.4))
	await wait(0.4)
	face(Pieces.center(c) + Vector3.UP * 0.6)
	await wait(0.4)
	check(me().hands.prompt.contains("deep into the ground"), "and says so before it's there: %s" % me().hands.prompt)
	var bushes: Bushes = world.find_children("*", "Bushes", true, false)[0]
	# The first shrub with room for a floor.
	var was := bushes._aside.size()
	for row: Array in bushes._spots.values().reduce(func(all: Array, some: Array) -> Array: return all + some, []):
		var by: Vector3 = row[2].origin
		var spot := Vector3i(roundi(by.x / 3.0), 0, roundi(by.z / 3.0))
		if world.base.why_not("floor", spot, 0).is_empty():
			world.base.build("floor", spot, 0, Vector3.ZERO, 0.0)
			await wait(0.5)
			check(bushes._aside.size() > was, "a shrub makes room for a floor (%d, %d)" % [was, bushes._aside.size()])
			return
	check(false, "no shrub to try")


func _wet() -> void:
	var at := Vector3(7.0, world.terrain.height(7.0, -19.0), -19.0)
	me().teleport(at + Vector3(0, 0.1, 2.4))
	await wait(0.4)
	var no := world.base.build("planter", Vector3i.ZERO, 0, at, 0.0)
	check(no == "", "a planter %s" % no)
	await wait(0.3)
	var p: Base.Piece = null
	for q: Base.Piece in world.base.pieces.values():
		if q.kind == "planter":
			p = q
	p.data.plots[0] = Garden.plant("potato", 1, 0.2, 0.0)
	p.data.moisture = 0.45
	for i in 4:
		p.data.moisture = clampf(p.data.moisture + Garden.CAN_WATER, p.data.moisture, maxf(p.data.moisture, BedWords.enough(p)))
	check(p.data.moisture < Garden.RANGES.middle.y and p.data.moisture > 0.65, "four cans in a row don't make it too wet (%.2f)" % p.data.moisture)


func _hoe() -> void:
	var page := MakePage.new()
	page.world = world
	page.panels = main.hud.panels
	page.station = "hand"
	check(not page._too_early("hoe"), "with a planter there the hoe has its place")
	for q: Base.Piece in world.base.pieces.values():
		if Garden.bed(q.kind):
			world.base.pieces.erase(q.id)
	check(page._too_early("hoe") and not page._too_early("axe"), "without one it stands behind the axe")
	page.free()
