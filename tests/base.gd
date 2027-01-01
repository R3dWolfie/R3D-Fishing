extends Bot
## Gathering, crafting, building, farming and saving:
##   godot --headless --path . --fixed-fps 60 res://tests/base.tscn -- --save=/some/new/file.json

var b: Base


func _ready() -> void:
	await start()
	b = world.base
	Net.play_solo()
	open_test_ideas()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	_ground()
	await _gather()
	_rules()
	await _house()
	await _machines()
	await _farm()
	await _pods()
	await _sleep()
	await _reload()
	finish()


func stock(items: Dictionary) -> void:
	Save.pack = items.duplicate()


func put(kind: String, c: Vector3i, dir := 0) -> String:
	var why := b.build(kind, c, dir, Vector3.ZERO, 0.0)
	await get_tree().physics_frame
	return why


func stand(kind: String, at: Vector3, yaw := 0.0) -> Base.Piece:
	var why := b.build(kind, Vector3i.ZERO, 0, at, yaw)
	await get_tree().physics_frame
	if why:
		print("  %s at %v: %s" % [kind, at, why])
		return null
	return b.pieces.values()[-1]


func look_at_node(i: int) -> void:
	var h := world.harvest
	var m := h.middle(i)
	var out := Vector3(m.x, 0, m.z).normalized() if Vector2(m.x, m.z).length() > 5.0 else Vector3.FORWARD
	me().teleport(h.spots[i] - out * 1.7 + Vector3(0, 0.6, 0))
	await wait(0.35)
	face(m)
	await wait(0.1)


func nearest(kind: String, to: Vector3) -> int:
	var best := -1
	for i in world.harvest.spots.size():
		if world.harvest.kinds[i] == kind and world.harvest.is_there(i) and (best < 0 or world.harvest.spots[i].distance_to(to) < world.harvest.spots[best].distance_to(to)):
			best = i
	return best


func _ground() -> void:
	var space := me().get_world_3d().direct_space_state
	var worst := 0.0
	var missed := 0
	seed(3)
	for i in 400:
		var x := randf_range(-480, 480)
		var z := randf_range(-480, 480)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -260, z), World.SOLID)
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			missed += 1
		elif hit.collider == world.terrain:
			worst = maxf(worst, absf(hit.position.y - world.terrain.height(x, z)))
	check(missed == 0 and worst < 0.06, "you stand on the ground you see (off by %.3f m, %d holes)" % [worst, missed])


func _gather() -> void:
	me().angler.cancel()
	check(Save.tools == ["rod"] and Save.pack.is_empty(), "starts with a rod and an empty pack")
	for plan: Array in [["driftwood", 6], ["pebble", 10], ["tuft", 4]]:
		var got := 0
		for n in plan[1]:
			var i := nearest(plan[0], Vector3(0, 0, -30))
			await look_at_node(i)
			await tap("interact")
			await wait(0.1)
			got += int(not world.harvest.is_there(i))
			if world.harvest.is_there(i):
				print('  missed %s at %v from %v, prompt "%s", swimming %s, size %s' % [plan[0], world.harvest.spots[i], me().global_position, me().hands.prompt, me().swimming, Save.slots_used(Save.pack)])
				world.harvest._show(i, false)
		check(got == plan[1], "picked up %d of %d %s" % [got, plan[1], plan[0]])
	print("  pack: ", Save.pack)
	for i in Items.RECIPES.size():
		if Items.RECIPES[i].at == "hand" and Items.RECIPES[i].gives in ["hammer", "axe", "pick"]:
			var why := b.craft(i)
			check(why == "", "made %s by hand %s" % [Items.RECIPES[i].gives, why])
	var before := Save.count("wood")
	var tree := nearest("palm", Vector3(10, 0, 10))
	await look_at_node(tree)
	await tap("interact")
	check(me().held == "axe", "E on a tree takes out the axe")
	face(world.harvest.middle(tree))
	press("reel")
	var fell := await until(func() -> bool: return not world.harvest.is_there(tree), 12.0)
	press("reel", false)
	check(fell and Save.count("wood") == before + 4, "chopped a palm down for 4 wood")
	me().hold("pick")
	var rock := nearest("boulder", Vector3.ZERO)
	await look_at_node(rock)
	press("reel")
	var broke := await until(func() -> bool: return not world.harvest.is_there(rock), 12.0)
	press("reel", false)
	check(broke, "broke a boulder")
	var ore := nearest("copper", Vector3(0, -8, -50))
	var at := world.harvest.middle(ore)
	me().teleport(at + Vector3(0, 0.6, 1.8))
	me().oxygen = 40.0
	await wait(0.2)
	face(at)
	press("reel")
	broke = await until(func() -> bool:
		face(at)
		return not world.harvest.is_there(ore), 14.0)
	press("reel", false)
	check(broke and Save.count("copper_ore") == 4, "dug copper under water at %.0f m, air left %.0f" % [-at.y, me().oxygen])
	world.harvest.skip(2000.0)
	check(world.harvest.is_there(tree) and world.harvest.is_there(ore), "it all grows back")


func _rules() -> void:
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -45))
	var why := func(kind: String, c: Vector3i, dir := 0) -> String: return b.why_not(kind, c, dir)
	check(why.call("floor", Vector3i(1, 0, -14)) == "", "a floor can start from the pier")
	check(why.call("floor", Vector3i(0, 0, -14)) != "", "but not on top of it")
	check(why.call("floor", Vector3i(0, 0, 0)).contains("ground"), "not inside the hill: %s" % why.call("floor", Vector3i(0, 0, 0)))
	check(why.call("floor", Vector3i(30, 0, -60)) != "", "not in the open sea: %s" % why.call("floor", Vector3i(30, 0, -60)))
	check(why.call("wall", Vector3i(5, 1, -14)) != "", "walls need a floor: %s" % why.call("wall", Vector3i(5, 1, -14)))
	check(why.call("pod", Vector3i(0, 0, -23)) != "", "pods stay under water")


func _house() -> void:
	stock({"plank": 260, "rope": 20, "glass": 20, "copper": 20})
	Save.tools = ["rod", "axe", "pick", "hammer", "can", "big_pack"]
	# Out over deep water from the end of the pier, as far as it goes.
	var far := 0
	for n in 8:
		if await put("floor", Vector3i(0, 0, -21 - n)) != "":
			break
		far += 1
	check(far == 3, "a deck hangs out %d cells past its support" % far)
	check(b.why_keep(b.slots[Vector4i(0, 0, -21, 0)]).contains("holds"), "can't pull out the middle of it")
	check(b.why_keep(b.slots[Vector4i(0, 0, -20 - far, 0)]) == "", "can take the end off")
	# A two-storey house beside the pier: 2 x 2 cells.
	var bad := PackedStringArray()
	for x in [1, 2]:
		for z in [-13, -14]:
			bad.append(await put("floor", Vector3i(x, 0, z)))
	for x in [1, 2]:
		bad.append(await put("wall", Vector3i(x, 0, -14), 3))
		bad.append(await put("window" if x == 1 else "wall", Vector3i(x, 0, -13), 1))
	for z in [-13, -14]:
		bad.append(await put("wall", Vector3i(2, 0, z), 0))
		bad.append(await put("door" if z == -13 else "wall", Vector3i(1, 0, z), 2))
	bad.append(await put("stairs", Vector3i(2, 0, -14), 2))
	bad.append(await put("floor", Vector3i(1, 1, -14)))
	bad.append(await put("floor", Vector3i(1, 1, -13)))
	bad.append(await put("floor", Vector3i(2, 1, -13)))
	check(await put("floor", Vector3i(2, 1, -14)) != "", "stairs keep their headroom")
	for x in [1, 2]:
		bad.append(await put("wall", Vector3i(x, 1, -13), 1))
		bad.append(await put("wall", Vector3i(x, 1, -14), 3))
		for z in [-13, -14]:
			bad.append(await put("roof", Vector3i(x, 2, z)))
	var real := Array(bad).filter(func(s: String) -> bool: return s != "")
	check(real.is_empty(), "built a two-storey house, %d pieces %s" % [bad.size(), real])
	# Walk it: through the door, up the stairs, onto the top floor.
	me().teleport(Vector3(0, 1.4, -39))
	await wait(0.3)
	face(Vector3(1.4, 2.4, -39))
	await wait(0.1)
	check(me().hands.prompt.contains("Open"), "looking at the door: '%s'" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	var inside := await walk_to(Vector3(5.2, 1.4, -39.5), 8.0)
	check(inside, "walked in through the door (%v)" % me().global_position)
	# From in here it swings out, or it would pin us between itself and the wall.
	var door: Base.Piece = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "door")[0]
	var outwards: float = door.parts.leaf.rotation.y
	me().teleport(Vector3(4.6, 1.4, -39))
	for twice in 2:
		await wait(0.3)
		b.ask(door.id, "toggle")
	await wait(0.5)
	check(door.data.open and absf(outwards) > 1.5 and signf(door.parts.leaf.rotation.y) == -signf(outwards), "a door swings away from whoever opens it (%.2f, then %.2f)" % [outwards, door.parts.leaf.rotation.y])
	await walk_to(Vector3(7.1, 1.4, -42.0), 6.0)
	print('  at the foot of the stairs: %v' % me().global_position)
	var up := await walk_to(Vector3(3.0, 3.9, -42.0), 8.0)
	check(up and me().global_position.y > 3.6, "up the stairs to the second floor (y %.2f)" % me().global_position.y)
	# Taking things down gives it all back.
	var planks := Save.count("plank")
	var id: int = b.slots[Vector4i(0, 0, -23, 0)]
	me().teleport(Vector3(0, 1.4, -63))
	var no := b.take_down(id)
	await wait(0.1)
	check(no == "" and Save.count("plank") + 3 * PieceItems.count("floor") == planks + 3, "taking a floor down returns its planks, or the floor")
	# The ghost: aim past the edge, get an offer, click to build it.
	me().teleport(Vector3(0, 1.4, -64.5))
	me().hold("hammer")
	me().hands.builder.choose("floor")
	me().yaw = 0.0
	me().pitch = -0.5
	await wait(0.4)
	var g := me().hands.builder
	check(g.why == "" and g._cell == Vector3i(0, 0, -23), "aiming past the edge offers the next cell %v %s" % [g._cell, g.why])
	var count := b.pieces.size()
	await tap("reel")
	await wait(0.2)
	check(b.pieces.size() == count + 1, "clicking builds it")


func walk_to(to: Vector3, seconds: float) -> bool:
	press("forward")
	var ok := await until(func() -> bool:
		var d := to - me().global_position
		me().yaw = atan2(-d.x, -d.z)
		return Vector2(d.x, d.z).length() < 0.4, seconds)
	press("forward", false)
	return ok


func _machines() -> void:
	me().teleport(Vector3(4, 1.4, -41))
	stock({"plank": 60, "rope": 6, "glass": 6, "copper": 10, "wood": 30, "stone": 60, "fibre": 20, "copper_ore": 8, "potato": 6, "tomato": 4})
	var chest := await stand("chest", Vector3(3.5, 1.3, -43.0))
	var kiln := await stand("kiln", Vector3(6.5, 1.3, -38.5), PI)
	var saw := await stand("sawbench", Vector3(5.5, 3.8, -38.25))
	var fire := await stand("campfire", Vector3(0.5, 1.3, -50.0))
	check(chest != null and kiln != null and saw != null and fire != null, "stations stand in the house")
	check(b.why_not("chest", Vector3i.ZERO, 0, Vector3(3.5, 1.3, -43.0), 0.0) != "", "two things can't share a spot")
	check(b.why_not("table", Vector3i.ZERO, 0, Vector3(1.6, 1.3, -42.0), 0.0) != "", "furniture doesn't go through walls: %s" % b.why_not("table", Vector3i.ZERO, 0, Vector3(1.6, 1.3, -42.0), 0.0))
	b.ask(chest.id, "put", {"paid": {"wood": 20, "plank": 10}})
	Save.take({"wood": 20, "plank": 10})
	await wait(0.1)
	check(chest.data.items.get("wood", 0) == 20, "chest holds 20 wood")
	stock({"copper_ore": 8, "potato": 6, "tomato": 4})
	var copper := recipe("kiln", "copper")
	check(b.queue_up(kiln.id, copper, 4) == "", "kiln takes ore from the pack and wood from the chest")
	await wait(0.1)
	check(chest.data.items.get("wood", 0) == 16 and Save.count("copper_ore") == 0, "and the right amounts: chest has %d wood" % chest.data.items.get("wood", 0))
	check(b.queue_up(saw.id, recipe("sawbench", "plank"), 5) == "", "saw bench runs on chest wood")
	await wait(38.0)
	check(kiln.data.get("out", {}).get("copper", 0) == 4 and kiln.data.queue.is_empty(), "kiln made 4 copper: %s" % kiln.data.get("out", {}))
	check(saw.data.get("out", {}).get("plank", 0) == 15, "saw bench made 15 planks from 5 logs: %s" % saw.data.get("out", {}))
	check(b.why_keep(kiln.id).contains("Empty"), "a full kiln can't be packed up")
	b.ask(kiln.id, "collect", {"items": {"copper": 99}})
	await wait(0.1)
	check(Save.count("copper") == 4, "can't take out more than there is")
	me().teleport(fire.pos + Vector3(0, 0.3, 1.5))
	Save.bag = [{"species": 3, "weight": 5.0, "value": 50}, {"species": 0, "weight": 0.2, "value": 5}]
	check(b.queue_up(fire.id, recipe("campfire", "eel_noodles"), 1) == "" and Save.bag.size() == 1, "noodles use the eel, not the sprat")
	await wait(13.0)
	b.ask(fire.id, "collect", {"items": {"eel_noodles": 1}})
	await wait(0.1)
	Save.food = 20.0
	var air := Save.tank_seconds()
	check(Save.eat("eel_noodles") and Save.food == 65.0 and Save.tank_seconds() > air * 1.3, "noodles fill you up and give more air")
	Save.buffs.clear()


func recipe(at: String, gives: String) -> int:
	for i in Items.RECIPES.size():
		if Items.RECIPES[i].at == at and Items.RECIPES[i].gives == gives:
			return i
	return -1


func _farm() -> void:
	stock({"plank": 40, "rope": 4, "seed_potato": 2})
	me().teleport(Vector3(0, 1.4, -51))
	var bed := await stand("planter", Vector3(0.25, 1.3, -54.0))
	var barrel := await stand("barrel", Vector3(-1.0, 1.3, -52.0))
	# Fill the new barrel during the first afternoon shower.
	b.water.step(66.0, Clock.DAY * 0.41, true)
	if bed == null or barrel == null:
		check(false, "built a bed and barrel")
		return
	me().teleport(Vector3(0.3, 1.35, -52.4))
	me().hold_item("seed_potato")
	await wait(0.2)
	face(Garden.at(bed, 4))
	await tap("reel")
	check(bed.data.plots[4].get("crop", "") == "potato", "planted one place with potato eyes in hand")
	me().hold("can")
	me().teleport(Vector3(-0.6, 1.35, -50.9))
	await wait(0.2)
	face(barrel.pos + Vector3(0, 0.6, 0))
	await tap("interact")
	check(me().can_water > 0, "filled the can: %d" % me().can_water)
	me().teleport(Vector3(0.3, 1.35, -52.4))
	await wait(0.2)
	face(Garden.at(bed, 4))
	await tap("reel")
	check(bed.data.moisture > 0.70, "watered the bed")


func _pods() -> void:
	stock({"plank": 60, "rope": 20, "glass": 60, "copper": 60, "scrap": 20})
	me().teleport(Vector3(0, 1.4, -57))
	# Off the end of the pier, under the deck that hangs there: hatch, then pods down.
	check(b.take_down(b.slots[Vector4i(0, 0, -23, 0)]) == "", "cleared the end of the deck")
	await wait(0.1)
	var why := await put("hatch", Vector3i(0, 0, -23), 2)
	check(why == "", "hatch in the deck over the sea %s" % why)
	var bad := PackedStringArray()
	for l in [-1, -2]:
		bad.append(await put("pod", Vector3i(0, l, -23)))
	bad.append(await put("pod", Vector3i(1, -2, -23)))
	bad.append(await put("pod", Vector3i(2, -2, -23)))
	bad.append(await put("hatch", Vector3i(0, -1, -23), 2))
	var real := Array(bad).filter(func(s: String) -> bool: return s != "")
	check(real.is_empty(), "four pods under it %s" % [real])
	me().teleport(Vector3(0, 1.4, -66.9))
	me().oxygen = 20.0
	await wait(0.3)
	var fell := await walk_to(Vector3(0, 1.4, -69.0), 3.0)
	await wait(1.6)
	check(fell and not me().swimming and me().global_position.y < -3.4, "down two hatches to y %.1f" % me().global_position.y)
	check(not me().under and me().oxygen > 35.0, "dry, with air to breathe, %.1f m down" % me().depth)
	var along := await walk_to(Vector3(5.6, -3.7, -69.0), 6.0)
	check(along and not me().swimming, "pods side by side are one room (%v)" % me().global_position)
	why = await put("hatch", Vector3i(2, -2, -23), 0)
	check(why == "", "moon pool in the last pod %s" % why)
	await wait(1.0)
	check(me().swimming, "fell in the pool")
	await wait(1.0)
	check(not me().under, "and float in it with eyes above water (depth %.1f)" % me().depth)
	me().yaw = -PI / 2
	me().pitch = 0.0
	press("forward")
	var up := await until(func() -> bool: return me().is_on_floor() and not me().swimming and me().global_position.y > -3.8, 8.0)
	press("forward", false)
	check(up, "climbed out of the pool (%v)" % me().global_position)
	# Out through the pool and back in from the sea.
	me().teleport(Vector3(6, -9, -69))
	await wait(0.2)
	check(me().swimming and me().under, "wet again outside")
	press("up")
	up = await until(func() -> bool: return not me().under, 8.0)
	press("up", false)
	check(up, "swam up into the pod")
	# Fish straight down through the floor.
	Save.line_level = 2
	me().hold("rod")
	me().teleport(Vector3(4.0, -3.65, -69))
	await wait(0.4)
	me().yaw = -PI / 2
	me().pitch = -0.95
	var caught := ""
	for i in 4:
		var ok := await cast_to(0.02, 26.0)
		if not ok:
			print("  cast missed the pool")
			continue
		check(me().angler.pool != null and me().hook.y < -3.9, "line goes down the pool")
		await until(func() -> bool: return me().hook.y < -25.0 or me().line == Player.Line.BITE, 6.0)
		caught = await fish_once(90.0)
		if caught == "caught":
			break
	check(caught == "caught", "caught a fish through the floor: %s" % [Save.bag])
	var deep := Pieces.cost_of("pod", -8)
	check(deep.get("scrap", 0) > 0, "deep pods need plating: %s" % deep)
	check(b.why_keep(b.slots[Vector4i(0, -1, -23, 1)]) != "", "a pod that carries others stays: %s" % b.why_keep(b.slots[Vector4i(0, -1, -23, 1)]))
	# A farm on the sea floor.
	Save.glow_bait = 1
	var shelf := Vector3(12.0, 0, -50.0)
	shelf.y = world.terrain.height(shelf.x, shelf.z)
	me().teleport(shelf + Vector3(0, 1, 2))
	stock({"plank": 20, "rope": 6})
	var bed := await stand("planter", shelf)
	if bed != null:
		me().teleport(shelf + Vector3(0, 0.75, 2))
		me().hands.garden.order(bed, 4, "plant", "glow_bait")
		await wait(0.2)
		b._run(Clock.DAY * 0.51, true)
		await wait(0.2)
		me().hands.garden.order(bed, 4, "pick")
		await wait(0.1)
	check(Save.glow_bait == 3, "one glow bait grew into %d on the sea floor" % Save.glow_bait)
	var trap := await stand("trap", shelf + Vector3(3, world.terrain.height(shelf.x + 3, shelf.z) - shelf.y, 0))
	if trap != null:
		b._run(1800.0, true)
		await wait(0.1)
	check(trap != null and trap.data.fish.size() == Base.TRAP_ROOM, "the trap filled up by itself")
	_trap_rules()


## Small fish only, never a festival's own, and an old trap in the deep says why it stays empty.
func _trap_rules() -> void:
	var deep := Vector3(0, -42, -105)
	check(FishTraps.kinds(world, deep).is_empty() and FishTraps.empty_line(world, deep).contains("%d m" % FishTraps.deepest()), "nothing small enough lives at 42 m, and the trap says so: %s" % FishTraps.empty_line(world, deep))
	check(Pieces.LIST.trap.about.contains("down to %d m" % FishTraps.deepest()), "the hammer names the same depth")
	var bad := PackedStringArray()
	var best := 0.0
	for day in range(1, 29):
		for depth in range(1, 60):
			var sum := 0.0
			var kinds := FishTraps.kinds(world, Vector3(20, -depth, -60), day)
			for kind in kinds:
				var s := FishDB.get_species(kind)
				sum += FishDB.value_of(kind, lerpf(s.weight.x, s.weight.y, 0.2))
				if s.weight.y > 5.0 or s.get("festival", false):
					bad.append(s.id)
			if not kinds.is_empty():
				best = maxf(best, sum / kinds.size() * 60.0 / ((FishTraps.EVERY.x + FishTraps.EVERY.y) * 0.5))
	check(bad.is_empty() and best < 10.0, "every day of the year only small fish, no Star minnow, and the best spot brings $%.1f a minute (%s)" % [best, bad])


func _sleep() -> void:
	stock({"plank": 20, "fibre": 20})
	me().teleport(Vector3(4, 3.9, -41))
	await wait(0.3)
	var bed := await stand("bed", Vector3(2.5, 3.8, -38.75))
	b.ask(bed.id, "sleep")
	await wait(0.1)
	check(bed.data.get("who", "") == Save.player_name, "claimed the bed")
	Clock.now = Clock.DAY * 0.8
	me().teleport(bed.pos + Vector3.UP * 0.5)
	me().asleep = true
	me().bed_id = bed.id
	var day := Clock.day()
	b.ask(bed.id, "sleep", {"nap": true})
	await wait(0.2)
	check(Clock.day() == day + 1 and not Clock.is_night() and not me().asleep, "slept till morning, day %d" % Clock.day())
	check(_beside(bed), "and stands beside the bed (%.2v)" % (me().global_position - bed.pos))
	# Whichever way it stands against a wall, and with a low roof over it.
	var home := b.save_state().duplicate(true)
	var mine := bed.id
	for turn in 4:
		b.load_state([[1, "bed", Vector3i.ZERO, 0, Vector3(0, Scenery.DECK, -50), turn * PI / 2, {}]])
		await wait(0.1)
		bed = b.pieces[1]
		var out := Vector3(1, 0, 0).rotated(Vector3.UP, bed.yaw)
		var things := [_block(bed.pos + out * 0.78 + Vector3.UP, Vector3(0.3, 2.0, 3.0).rotated(Vector3.UP, bed.yaw).abs()), _block(bed.pos + Vector3.UP * 2.3, Vector3(3, 0.2, 3))]
		me().teleport(bed.pos + Vector3.UP * 0.5)
		me().yaw = bed.yaw - PI / 2                  # looking at the wall
		me().asleep = true
		me().bed_id = 1
		await wait(0.1)
		await tap("interact")
		await wait(0.1)
		check(not me().asleep and _beside(bed) and (me().global_position - bed.pos).dot(out) < 0.1, "a wall on one side: out on another (%.2v)" % (me().global_position - bed.pos))
		for one: Node in things:
			one.free()
	b.load_state([])
	await _wedged()
	b.load_state(home)
	await wait(0.1)
	bed = b.pieces[mine]
	me().teleport(Vector3(0, -30, -85))
	me().oxygen = 0.1
	await until(func() -> bool: return me().frozen, 5.0)
	await until(func() -> bool: return not me().frozen, 8.0)
	await wait(0.3)
	check(me().global_position.distance_to(bed.pos) < 2.5, "a blackout wakes you up in your own bed")


func _beside(bed: Base.Piece) -> bool:
	var to := me().global_position - bed.pos
	return absf(to.y) < 0.2 and Vector2(to.x, to.z).length() > 0.9 and Vector2(to.x, to.z).length() < 1.8


func _block(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = size
	body.add_child(col)
	body.position = at
	world.add_child(body)
	return body


## Leaning on a wall moves nobody. Stuck between edges under a low roof, we get out after a few seconds.
func _wedged() -> void:
	var at := Vector3(0, Scenery.DECK + 0.02, -50)
	me().teleport(at)
	me().yaw = 0.0
	await wait(0.2)
	var wall := _block(at + Vector3(0, 1, -0.6), Vector3(3, 2, 0.3))
	press("forward")
	await wait(4.0)
	check(me().global_position.distance_to(at) < 0.3, "leaning on a wall for four seconds moves nobody")
	press("forward", false)
	wall.free()
	me().teleport(at)
	await wait(0.2)
	var all := [_block(at + Vector3.UP * 1.75, Vector3(1.4, 0.3, 1.4))]
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		all.append(_block(at + side * 0.52 + Vector3.UP * 0.3, Vector3(0.3 if side.x != 0.0 else 1.3, 0.5, 0.3 if side.z != 0.0 else 1.3)))
	press("forward")
	await wait(0.6)
	var stuck := me().global_position.distance_to(at) < 0.3
	var out := await until(func() -> bool: return me().global_position.distance_to(at) > 0.45, 4.0)
	press("forward", false)
	check(stuck and out and not me().under, "wedged under a low roof you stand beside it after a moment (%.2v)" % (me().global_position - at))
	for one: Node in all:
		one.free()


func _reload() -> void:
	stock({"plank": 33, "pumpkin_pie": 1})
	Save.food = 61.0
	var before := b.save_state().duplicate(true)
	var now := Clock.now
	world.harvest.request_hit.rpc_id(1, nearest("pebble", me().global_position), 1)
	me().teleport(world.harvest.spots[nearest("pebble", Vector3.ZERO)] + Vector3(0, 1, 0))
	await wait(0.1)
	world.harvest.request_hit.rpc_id(1, nearest("pebble", me().global_position), 1)
	await wait(0.1)
	var gone := world.harvest.away.size()
	Net.leave()
	await wait(0.3)
	check(b.pieces.is_empty(), "leaving clears the world")
	Save.pack = {}
	Save.load_file()
	Net.play_solo()
	await wait(0.5)
	var after := b.save_state()
	var same := before.size() == after.size()
	for i in mini(before.size(), after.size()):
		same = same and before[i][1] == after[i][1] and before[i][2] == after[i][2] and before[i][4].is_equal_approx(after[i][4])
	check(same, "all %d pieces came back where they were" % after.size())
	check(b.strength.size() == b.slots.size(), "and it still stands")
	check(absf(Clock.now - now) < 5.0 and world.harvest.away.size() == gone and gone > 0, "same day, same empty spots")
	check(Save.count("plank") == 33 and absf(Save.food - 61.0) < 1.0, "pack and hunger saved")
	var chest: Array = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "chest")
	check(chest.size() == 1 and chest[0].data.items.get("plank", 0) == 10, "chest still has its planks")
	Save.world_slot = 2
	Net.leave()
	await wait(0.2)
	check(World.peek(1).get("day", 0) == Clock.day() or World.peek(1).has("day"), "menu can tell the saved day: %s" % World.peek(1))
