extends "res://tests/base.gd"
## Caves and building underground:
##   tools/test.sh caves


func _ready() -> void:
	await start()
	b = world.base
	Net.play_solo()
	open_test_ideas()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	await _rock()
	await _hollow()
	_water_adds_up()
	await _build_inside()
	await _dig_from_cave()
	await _dig_from_top()
	await _climb_out()
	await _swim_through()
	await _long_dark()
	await _cave_life()
	await _keep()
	finish()


func hall(title: String) -> Dictionary:
	for h: Dictionary in world.caves.halls:
		if h.name == title:
			return h
	return {}


func _rock() -> void:
	# What the numbers call open has to be open to a body, and the other way round.
	var space := me().get_world_3d().direct_space_state
	seed(5)
	var wrong := 0
	var tried := 0
	for h: Dictionary in world.caves.halls:
		for i in 40:
			var a := randf() * TAU
			var from: Vector3 = h.at + Vector3(0, 0.5, 0)
			var dir := Vector3(cos(a), randf_range(-0.3, 0.6), sin(a)).normalized()
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 60.0, World.ROCK))
			tried += 1
			if hit.is_empty():
				continue
			if absf(world.caves.value(hit.position)) > 0.9 and absf(hit.position.y - world.terrain.height(hit.position.x, hit.position.z)) > 0.6:
				wrong += 1
	check(wrong < tried * 0.02, "cave walls are where the map says, %d of %d off" % [wrong, tried])
	var holes := 0
	for h: Dictionary in world.caves.halls:
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(h.at, h.at + Vector3(0, 250, 0), World.ROCK))
		holes += int(up.is_empty())
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(h.at, h.at - Vector3(0, 30, 0), World.ROCK))
		if floor_hit.is_empty() or absf(floor_hit.position.y - world.ground_at(h.at)) > 0.5:
			print("  %s: floor hit %s, ground_at %.2f" % [h.name, floor_hit.get("position", "none"), world.ground_at(h.at)])
			holes += 1
	check(holes == 0, "every hall has a roof and a floor you can trust")
	var bad := 0
	for i in world.harvest.spots.size():
		if world.harvest.kinds[i] in ["crystal", "glowcap"]:
			var at := world.harvest.spots[i] + Vector3(0, 0.5, 0)
			if not world.caves.is_inside(at) or absf(world.ground_at(at) - world.harvest.spots[i].y) > 0.5:
				bad += 1
	check(bad == 0, "crystals and glowcaps stand on cave floors, %d off" % bad)


func _hollow() -> void:
	# On foot from the beach, through the mouth, into the first hall.
	me().teleport(Vector3(3, world.terrain.height(3, -24) + 0.5, -24))
	await wait(0.6)
	var ok := true
	for p: Vector3 in [Vector3(4, 0, -18.5), Vector3(6, 0, -11), Vector3(8, 0, -3), Vector3(9, 0, 6)]:
		ok = ok and await walk_to(p, 8.0)
	await wait(0.3)
	check(ok and me().is_on_floor() and world.caves.is_inside(me().eye()), "walked into Smuggler's Hollow (%v)" % me().global_position)
	check(not me().under and not me().swimming and world.cover_at(me().eye()) > 0.5, "dry, and under rock (%.2f)" % world.cover_at(me().eye()))
	await wait(1.2)
	check(Save.halls.has("Smuggler's Hollow"), "marked on the map")


func _build_inside() -> void:
	stock({"plank": 120, "wood": 40, "stone": 60, "fibre": 30, "copper": 20, "crystal": 12, "glass": 12, "rope": 8, "glowcap": 3})
	Save.tools = ["rod", "axe", "pick", "hammer", "can", "big_pack"]
	var built := 0
	var why := {}
	for x in range(1, 6):
		for z in range(0, 6):
			var no := await put("floor", Vector3i(x, 0, z))
			built += int(no == "")
			why[no] = why.get(no, 0) + 1
	print("  floors in the hall: ", why)
	check(built >= 8, "laid %d floors in the cave" % built)
	var spot := Vector3i.ZERO
	for c: Vector4i in b.slots:
		if b.slots[c] > 0 and c.w == 0 and b.slots.has(Vector4i(c.x + 1, 0, c.z, 0)) and b.slots.has(Vector4i(c.x, 0, c.z + 1, 0)):
			spot = Vector3i(c.x, 0, c.z)
			break
	check(await put("wall", spot, 0) == "" and await put("door", spot, 1) == "", "walls and doors too")
	var at := Pieces.center(spot)
	me().teleport(at + Vector3(0, 0.2, 0))
	check(await stand("workbench", at + Vector3(0, 0, -0.9)) != null, "a workbench stands on it")
	me().teleport(Vector3(0, 1.4, -45))


func _dig_from_cave() -> void:
	# Find a cell in the rock right beside the hall and cut a row of rooms.
	var first := Vector3i(0, 999, 0)
	var way := 0
	for x in range(-3, 10):
		for z in range(-3, 10):
			for d in 4:
				var c := Vector3i(x, 0, z)
				if first.y == 999 and b.why_not("dug", c, 0) == "" and b.beyond(c, (d + 2) % 4) == "open" and world.caves.is_inside(Pieces.center(c) - Vector3(Pieces.DIRS[d]) * 2.4 + Vector3(0, 1.0, 0)) and b.why_not("dug", c + Pieces.DIRS[d], 0) != "" and world.is_rock(Pieces.center(c + Pieces.DIRS[d] * 2) + Vector3(0, 1.2, 0)):
					first = c
					way = d
	check(first.y != 999, "there's a wall to dig into: cell %v, heading %v" % [first, Pieces.DIRS[way]])
	var stone := Save.count("stone")
	var bad := PackedStringArray()
	for n in 3:
		bad.append(await put("dug", first + Pieces.DIRS[way] * n))
	check("".join(bad) == "", "cut three rooms into the rock %s" % [bad])
	check(Save.count("stone") == stone + 3 * Base.DUG_STONE, "and kept the stone")
	check(b.why_not("dug", first + Pieces.DIRS[way] * 7, 0) != "", "can't start in the middle of solid rock: %s" % b.why_not("dug", first + Pieces.DIRS[way] * 7, 0))
	# Walk in from the cave.
	var inside := Pieces.center(first)
	var outside := inside - Vector3(Pieces.DIRS[way]) * 2.4
	me().teleport(Vector3(outside.x, world.ground_at(outside + Vector3(0, 1.5, 0)) + 0.1, outside.z))
	await wait(0.4)
	var ok := await walk_to(inside, 5.0)
	ok = ok and await walk_to(Pieces.center(first + Pieces.DIRS[way] * 2), 5.0)
	await wait(0.2)
	check(ok and b.is_dug(Pieces.cell_of(me().global_position + Vector3(0, 0.2, 0))) and me().is_on_floor(), "walked from the cave to the far room (%v)" % me().global_position)
	ok = await walk_to(outside, 8.0)
	await wait(0.3)
	check(ok and world.caves.is_inside(me().eye()) and me().is_on_floor(), "and back out (%v)" % me().global_position)
	# A farm in the dark.
	var far := Pieces.center(first + Pieces.DIRS[way] * 2)
	me().teleport(far + Vector3(0, 0.1, 0))
	var bed := await stand("planter", far + Vector3(Pieces.DIRS[(way + 1) % 4]) * 0.75, 0.0 if way % 2 == 1 else PI / 2)
	if bed == null:
		bed = await stand("planter", far + Vector3(Pieces.DIRS[(way + 1) % 4]) * 0.5, PI / 2 if way % 2 == 1 else 0.0)
	check(bed != null and b.is_dark(bed.pos), "a planter in a dark room")
	Save.give({"seed_potato": 1, "glowcap": 1})
	me().hands.garden.order(bed, 4, "plant", "seed_potato")
	await wait(0.3)
	check(not bed.data.plots[4].has("crop") and Save.count("seed_potato") == 1, "potatoes won't grow in the dark")
	me().hands.garden.order(bed, 4, "plant", "glowcap")
	await wait(0.3)
	check(bed.data.plots[4].get("crop", "") == "glowcap", "glowcaps will")
	var lamp := await stand("crystal_lamp", Pieces.center(first + Pieces.DIRS[way]) + Vector3(0.75, 0, 0.75))
	check(lamp != null and not b.is_dark(bed.pos), "with a crystal lamp it's as good as daylight")


func _dig_from_top() -> void:
	# A house floor on the grass, a hatch in it, and rooms straight down.
	stock({"plank": 120, "rope": 10, "stone": 10})
	var spot := Vector3i(0, 999, 0)
	for x in range(-8, 9):
		for z in range(-5, 9):
			for l in [1, 2, 3]:
				var c := Vector3i(x, l, z)
				if spot.y == 999 and b.why_not("hatch", c, 0) == "" and world.is_rock(Pieces.center(c) - Vector3(0, 1.4, 0)) and not world.caves.is_open(Pieces.center(c) - Vector3(0, 3.0, 0)) and not world.caves.is_open(Pieces.center(c) - Vector3(0, 6.0, 0)):
					spot = c
	check(spot.y != 999, "hatch spot on the grass: %v" % spot)
	var up := Vector3i(0, 1, 0)
	var bad := PackedStringArray([await put("hatch", spot, 0), await put("dug", spot - up), await put("hatch", spot - up, 2), await put("dug", spot - up * 2), await put("dug", spot - up * 2 + Pieces.DIRS[0]), await put("dug", spot - up * 2 + Pieces.DIRS[0] * 2)])
	check("".join(bad) == "", "hatch, cellar, deeper cellar %s" % [bad])
	var top := Pieces.center(spot)
	me().teleport(top + Vector3(-1.1, 0.1, 0))
	await wait(0.2)
	await walk_to(top, 2.0)
	await wait(1.6)
	var low := Pieces.level_y(spot.y - 2)
	check(absf(me().global_position.y - low) < 0.4 and not me().swimming and not me().under, "dropped two storeys underground, dry (y %.1f)" % me().global_position.y)
	check(await walk_to(Pieces.center(spot - up * 2 + Pieces.DIRS[0] * 2), 6.0), "along the passage")
	await walk_to(Pieces.center(spot - up * 2), 6.0)
	# And up again by the ladders.
	me().yaw = PI / 2
	me().pitch = 0.0
	press("up")
	press("forward")
	await until(func() -> bool: return me().global_position.y > low + 2.3 and me().is_on_floor(), 8.0)
	press("forward", false)
	press("up", false)
	var one := me().global_position.y
	await walk_to(Pieces.center(spot - up), 3.0)
	me().yaw = -PI / 2
	press("up")
	press("forward")
	var out := await until(func() -> bool: return me().global_position.y > top.y - 0.1 and me().is_on_floor(), 8.0)
	press("forward", false)
	press("up", false)
	check(out, "and climbed back out (%.1f, then %.1f, hatch at %.1f)" % [one, me().global_position.y, top.y])
	check(b.why_keep(b.slots[Base.key(spot - up, 1)]) != "", "can't pull a room out from between two others: %s" % b.why_keep(b.slots[Base.key(spot - up, 1)]))


func reverse(points: PackedVector3Array) -> PackedVector3Array:
	var out := points.duplicate()
	out.reverse()
	return out


func _below(points: PackedVector3Array, bell: Dictionary) -> int:
	for i in points.size():
		if Vector2(points[i].x - bell.at.x, points[i].z - bell.at.z).length() < 0.5:
			return i
	return 0


func until_bell(points: PackedVector3Array, bell: Dictionary) -> PackedVector3Array:
	return points.slice(0, _below(points, bell) + 1)


func after_bell(points: PackedVector3Array, bell: Dictionary) -> PackedVector3Array:
	return points.slice(_below(points, bell) + 1)


func swim_path(points: PackedVector3Array, sprint := false) -> bool:
	press("sprint", sprint)
	for p in points:
		if not await swim_to(p, 2.2, 25.0):
			press("sprint", false)
			print("  stopped near %v at %v, air %.0f, frozen %s" % [p, me().global_position, me().oxygen, me().frozen])
			return false
	press("sprint", false)
	return true


## Comes up in trapped air and fills the lungs.
func breathe_at(room: Dictionary) -> bool:
	var line: float = room.water
	var ok := await until(func() -> bool:
		face(Vector3(room.at.x, line + 0.6, room.at.z))
		press("forward")
		press("up", me().eye().y < line)
		return not me().under, 14.0)
	press("forward", false)
	press("up", false)
	if ok:
		await wait(0.2)
		me().oxygen = Save.tank_seconds()
	return ok


## No dry-looking tunnels: from any room's air, whatever you can see that's open
## and above the water line has to really be dry.
func _water_adds_up() -> void:
	var wrong := 0
	for room: Dictionary in world.caves.halls + world.caves.bells:
		if room.get("land", false):
			continue
		for i in 160:
			var dir := Vector3(randf_range(-1, 1), randf_range(-0.15, 0.5), randf_range(-1, 1)).normalized()
			var at: Vector3 = room.at + Vector3(0, 0.6, 0)
			for step in 40:
				at += dir * 0.5
				if world.caves.value(at) > -0.2 or at.y < room.water + 0.2:
					break
				if b.is_wet(at):
					wrong += 1
					break
	check(wrong == 0, "air and water agree in every cave (%d rays hit hidden water)" % wrong)


## Out of the water at every pool in every cave, by swimming at the edge like anyone would.
func _climb_out() -> void:
	var stuck := PackedStringArray()
	var pools := 0
	for room: Dictionary in world.caves.halls:
		var seen: Array[Vector2] = []
		for run: PackedVector3Array in world.caves.runs:
			for p: Vector3 in [run[0], run[run.size() - 1]]:
				var flat := Vector2(p.x, p.z)
				if absf(p.y - (room.water - 4.4)) > 0.6 or absf(p.x - room.at.x) > room.r.x or absf(p.z - room.at.z) > room.r.z or seen.any(func(q: Vector2) -> bool: return q.distance_to(flat) < 1.0):
					continue
				seen.append(flat)
				pools += 1
				var out := 0
				var ways := ""
				for i in 8:
					press("forward", false)
					me().teleport(Vector3(p.x, room.water - 1.0, p.z))
					me().oxygen = 60.0
					await wait(0.15)
					if not me().swimming:
						ways += " (not in water)"
						break
					me().yaw = i * TAU / 8.0
					me().pitch = 0.0
					press("forward")
					var ok := await until(func() -> bool: return not me().swimming and me().is_on_floor() and me().global_position.y > room.water - 0.3, 2.5)
					press("forward", false)
					out += int(ok)
					ways += "" if ok else " %d" % (i * 45)
				if out < 6:      # one or two ways can be the cave wall
					stuck.append("%s at %v: %d of 8, not%s" % [room.name, p, out, ways])
	check(pools >= 12 and stuck.is_empty(), "climb out of every pool, %d of them %s" % [pools, stuck])


func _swim_through() -> void:
	# Out of the first hall by its pool, up in the Bell Room, out into the trench.
	Save.tank_level = 1
	Save.food = 100.0
	me().oxygen = Save.tank_seconds()
	me().teleport(Vector3(16, 0.0, 14))
	await wait(0.4)
	check(me().swimming, "the hall has a pool")
	var ok := await swim_path(world.caves.runs[1].slice(1))
	check(ok, "swam down from it, %.0f of %.0f air left at %.0f m" % [me().oxygen, Save.tank_seconds(), me().depth])
	ok = await breathe_at(hall("The Bell Room"))
	check(ok and world.cover_at(me().eye()) > 0.5, "up into trapped air in the Bell Room, %.0f m down" % me().depth)
	var room := hall("The Bell Room")
	me().teleport(Vector3(room.at.x - 3.0, room.floor + 0.3, room.at.z + 1.0))
	await wait(0.5)
	check(me().is_on_floor() and not me().swimming and not me().under, "stood on its floor, breathing (%v)" % me().global_position)
	me().oxygen = Save.tank_seconds()
	ok = await swim_path(world.caves.runs[2])
	ok = ok and await swim_to(Vector3(24, -42, -98), 2.5, 12.0)
	check(ok and not world.caves.is_inside(me().eye()), "out into the trench at %.0f m" % me().depth)


func _long_dark() -> void:
	# The whole way to the bottom of the Well on the best gear, stopping for air.
	Save.tank_level = 2
	Save.tools = ["rod", "axe", "pick", "hammer", "can", "big_pack", "flippers", "rebreather"]
	var runs := world.caves.runs
	var bells := world.caves.bells
	var n := runs.size()
	# Runs of the long way down: trench, west, east, boiler, north, down, last.
	var legs: Array = [
		["First Breath", [reverse(runs[n - 7])], hall("First Breath")],
		["the next bell", [until_bell(runs[n - 3], bells[4])], bells[4]],
		["Halfway Down", [after_bell(runs[n - 3], bells[4])], hall("Halfway Down")],
		["the third bell", [until_bell(runs[n - 2], bells[5])], bells[5]],
		["the fourth bell", [until_bell(after_bell(runs[n - 2], bells[5]), bells[6])], bells[6]],
		["the Last Lamp", [after_bell(runs[n - 2], bells[6])], hall("The Last Lamp")],
		["the last bell", [until_bell(runs[n - 1], bells[7])], bells[7]],
	]
	me().teleport(reverse(runs[n - 7])[0])
	me().oxygen = Save.tank_seconds()
	var ok := true
	for leg: Array in legs:
		Save.food = 100.0
		var had := me().oxygen
		# Halls have one pool per tunnel: cross the floor to the next one.
		if me().eye().distance_to(leg[1][0][0]) > 6.0 and leg != legs[0]:
			me().teleport(leg[1][0][0])
		for part: PackedVector3Array in leg[1]:
			ok = ok and await swim_path(part)
		var left := me().oxygen
		ok = ok and await breathe_at(leg[2])
		print("  to %s: used %.0f of %.0f, %.0f m down" % [leg[0], had - left, had, me().depth])
		if not ok:
			break
	check(ok, "air all the way to the bottom")
	if ok:
		ok = await swim_path(after_bell(runs[n - 1], bells[7]))
		ok = ok and await swim_to(world.goal._nodes[3].position, 3.0, 20.0)
		check(ok and world.goal.lens_near(me().eye()) == 3, "and the last lens is in reach, air left %.0f" % me().oxygen)


func _cave_life() -> void:
	var f := world.shoal.fish.values().filter(func(x: Shoal.Fish) -> bool: return x.species == 6)
	var out: Array = f.filter(func(x: Shoal.Fish) -> bool: return not world.caves.is_inside(x.pos)).map(func(x: Shoal.Fish) -> Vector3: return x.pos)
	check(f.size() >= 12 and out.is_empty(), "%d blind loaches, all in caves %s" % [f.size(), out if not out.is_empty() else ""])
	check(not world.shoal.wants(6, 10.0, false, false) and world.shoal.wants(6, 10.0, false, true) and not world.shoal.wants(2, 15.0, false, true), "they only bite in caves, and others don't")
	# Fish the pool in the first hall.
	Save.line_level = 1
	Save.bag = []
	me().hold("rod")
	me().angler.message.connect(func(t: String) -> void: print("  angler: ", t))
	var stand_at := Vector3(11.5, 0, 12.5)
	me().teleport(Vector3(stand_at.x, world.ground_at(stand_at + Vector3(0, 2.5, 0)) + 0.2, stand_at.z))
	await wait(0.5)
	for i in 12:                       # bring the locals round
		world.shoal._follow_players()
	var deepest := Vector3.ZERO
	for x in range(5, 22):
		for z in range(2, 22):
			var p := Vector3(x, 1.6, z)
			if world.caves.is_inside(p) and world.ground_at(p) < world.ground_at(Vector3(deepest.x, 1.6, deepest.z)) - 0.2 or deepest == Vector3.ZERO:
				deepest = Vector3(x, 0, z)
	print("  pool around %v, bottom at %.1f" % [deepest, world.ground_at(deepest + Vector3(0, 1.6, 0))])
	var caught := ""
	var back := (Vector3(9, 0, 9) - deepest).normalized() * 4.6
	var dry := deepest + back
	me().teleport(Vector3(dry.x, world.ground_at(dry + Vector3(0, 1.6, 0)) + 0.2, dry.z))
	await wait(0.5)
	for i in 5:
		face(deepest)
		me().pitch = -0.75
		if not await cast_to(0.12, 9.0):
			print("  cast landed badly from %v" % me().global_position)
			continue
		caught = await fish_once(60.0)
		print("  cave fishing: %s %s" % [caught, Save.bag])
		if caught == "caught":
			break
	check(caught == "caught" and int(Save.bag[0].species) == 6, "caught a blind loach in the hall pool")
	var at := nearest("crystal", Vector3(15, -15, -15))
	me().hold("pick")
	Save.pack = {}
	me().teleport(world.harvest.spots[at] + Vector3(1.2, 0.4, 0.8))
	me().oxygen = 140.0
	await wait(0.2)
	face(world.harvest.middle(at))
	press("reel")
	var got := await until(func() -> bool:
		face(world.harvest.middle(at))
		return not world.harvest.is_there(at), 12.0)
	press("reel", false)
	check(got and Save.count("crystal") == 2, "chipped off a crystal")


func _keep() -> void:
	var before := b.save_state().size()
	var dug := 0
	for p: Base.Piece in b.pieces.values():
		dug += int(p.kind == "dug")
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await wait(0.4)
	var after := 0
	for p: Base.Piece in b.pieces.values():
		after += int(p.kind == "dug")
	check(b.pieces.size() == before and dug == after and dug >= 6, "%d rooms in the rock survive a restart" % after)
	check(b.strength.size() == b.slots.size(), "and everything still holds")
