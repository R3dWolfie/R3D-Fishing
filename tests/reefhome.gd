extends "res://tests/base.gd"
## The home on the sea floor: rooms that join, ways in and out, depth, the bell, the feeder.

const C := Vector3i(2, -4, 30)            # Kelp Shelf: sand at 11 m
var said: Array[String] = []


func _ready() -> void:
	await start()
	b = world.base
	if "--big" in OS.get_cmdline_user_args():
		await _big()
		finish()
		return
	for role in ["host", "guest"]:
		if "--role=" + role in OS.get_cmdline_user_args():
			await call("_" + role)
			finish()
			return
	Net.play_solo()
	open_test_ideas()
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	await wait(0.4)
	world.lurker.set_physics_process(false)
	me().angler.message.connect(func(line: String) -> void: said.append(line))
	await _nothing_inside()
	await _joins()
	await _all_round()
	await _refusals()
	await _doors()
	await _chutes()
	await _new_player()
	await _towers()
	await _doors_by_themselves()
	await _sand()
	await _lids()
	await _seats()
	await _depth()
	await _bell()
	await _feeder()
	await _way_home()
	await _sparks()
	await _corners()
	await _old_world()
	finish()


func rows(list: Array) -> void:
	var out: Array = []
	for i in list.size():
		var row: Array = list[i]
		var free: bool = Pieces.LIST[row[0]].slot == "free"
		out.append([i + 1, row[0], Vector3i.ZERO if free else row[1], row[2] if row.size() > 2 else 0, row[1] if free else Vector3.ZERO, 0.0, row[3] if row.size() > 3 else {}])
	b.load_state(out)
	await get_tree().physics_frame
	await get_tree().physics_frame


func at(kind: String) -> Base.Piece:
	for p: Base.Piece in b.pieces.values():
		if p.kind == kind:
			return p
	return null


func rich() -> void:
	stock({"copper": 90, "glass": 90, "rope": 40, "plank": 90, "fibre": 40, "scrap": 60, "warm_stone": 40, "gear": 20, "sand": 20, "stone": 40})


## Kelp, rocks, ore, glow bait and fish keep out of rooms and doorways, and come back.
func _nothing_inside() -> void:
	await rows([])
	var sea := b.reef.sea
	await wait(0.2)
	var things := 0
	for f in sea.fields:
		things += f.home.size()
	check(things > 2500 and sea.fields.all(func(f: ReefClear.Field) -> bool: return f.share.count(1.0) == f.share.size()), "%d plants and rocks stand as they were with no rooms about" % things)
	var plan: Array = []
	# A dense part of the kelp: a dome, a hall, a corridor at two heights, doors of every kind.
	for spot: Vector3i in [Vector3i(2, -4, 30), Vector3i(-6, -4, 33), Vector3i(14, -4, 40), Vector3i(4, -3, 48)]:
		plan.append_array([["big_dome", spot], ["pod", spot + Vector3i(2, 0, 0)], ["pod", spot + Vector3i(3, 0, 0)], ["pod", spot + Vector3i(4, 0, 0)], ["pod", spot + Vector3i(4, 1, 0)], ["pod", spot + Vector3i(5, 1, 0)], ["sea_door", spot + Vector3i(0, 0, 1), 1], ["splash_chute", spot + Vector3i(4, 0, 0), 1], ["bubble_window", spot + Vector3i(0, 0, -1), 3]])
	await rows(plan)
	var most := 0
	for i in 40:
		await wait(0.5)
		var found := sea.trespassers()
		if found.size() > most:
			most = found.size()
			print("  inside: ", found.slice(0, 6))
	check(most == 0, "nothing grows or swims in the rooms, looked at for 20 seconds")
	var hid := 0
	var cut := 0
	for f in sea.fields:
		for s in f.share:
			hid += int(s <= 0.0)
			cut += int(s > 0.0 and s < 1.0)
	check(hid + cut > 25, "%d plants and rocks made room, %d more were cut to fit under a floor" % [hid, cut])
	# A fish set down in the middle of a room finds its way out at once.
	var fish: Shoal.Fish = world.shoal.fish.values().filter(func(f: Shoal.Fish) -> bool: return f.mode == Shoal.Mode.SWIM and f.isle < 0 and not FishDB.get_species(f.species).get("cave", false))[0]
	fish.pos = Pieces.center(Vector3i(2, -4, 30)) + Vector3(0.5, 1.0, 0.5)
	await wait(0.1)
	check(not b.is_pod(Pieces.cell_of(fish.pos)) and not b.reef.lofts.has(Pieces.cell_of(fish.pos)), "a fish that finds itself in a room is out again")
	# Ore, scrap and kelp to gather: hidden inside, but they keep their numbers.
	var kelp := -1
	for i in world.harvest.spots.size():
		var to := world.harvest.spots[i] - Pieces.center(Pieces.cell_of(world.harvest.spots[i] + Vector3.UP * 0.6))
		if world.harvest.kinds[i] == "kelp" and Vector2(to.x, to.z).length() > 1.7:          # clear of the column
			kelp = i
			break
	var at_kelp := world.harvest.spots[kelp]
	var c := Pieces.cell_of(at_kelp + Vector3.UP * 0.6)
	var saved := world.harvest.save_state().size()
	b.load_state([[1, "pod", c, 0, Vector3.ZERO, 0.0, {}]])
	await wait(0.1)
	check(not world.harvest.is_there(kelp) and world.harvest.save_state().size() == saved and not world.harvest.away.has(kelp), "kelp to gather isn't in the room, and isn't written down as gone")
	b.load_state([[1, "pod", c + Vector3i(0, 2, 0), 0, Vector3.ZERO, 0.0, {}]])
	await wait(0.1)
	check(world.harvest.is_there(kelp) and world.harvest.room_for[kelp] < 1.0, "under a raised room it's cut short and you can still gather it")
	b.load_state([])
	await wait(0.1)
	check(world.harvest.is_there(kelp) and world.harvest.room_for[kelp] == 1.0 and sea.fields.all(func(f: ReefClear.Field) -> bool: return f.share.count(1.0) == f.share.size()), "without rooms everything stands again")


func _joins() -> void:
	var o := C
	await rows([["big_dome", o], ["pod", o + Vector3i(2, 0, 0)], ["pod", o + Vector3i(3, 0, 0)], ["pod", o + Vector3i(3, 0, 1)], ["pod", o + Vector3i(3, 0, 2)], ["pod", o + Vector3i(4, 0, 2)]])
	var all := true
	for x in range(-1, 2):
		for z in range(-1, 2):
			all = all and b.is_room(o + Vector3i(x, 0, z)) and not b.is_wet(Pieces.center(o + Vector3i(x, 0, z)) + Vector3(0, 1.3, 0) - Vector3(x, 0, z) * 0.6)
	check(all, "all nine cells of a dome are dry rooms")
	var middle := Pieces.center(o)
	check(not b.is_wet(middle + Vector3(0, 4.6, 0)) and b.is_wet(middle + Vector3(4.2, 4.2, 4.2)) and b.is_wet(middle + Vector3(4.3, 1.0, 4.3)), "it's full of air up to its round roof, and the sea begins at the glass")
	check(ReefRooms.join(b, o + Vector3i(1, 0, 0), 0) == ReefRooms.Join.PORT and ReefRooms.join(b, o + Vector3i(2, 0, 0), 0) == ReefRooms.Join.WIDE and ReefRooms.join(b, o + Vector3i(3, 0, 2), 0) == ReefRooms.Join.WIDE and ReefRooms.join(b, o + Vector3i(3, 0, 2), 1) == ReefRooms.Join.WALL, "rooms know what stands beside them")
	me().teleport(middle + Vector3(3.2, 0.1, 0))
	await wait(0.2)
	var goal := Pieces.center(o + Vector3i(4, 0, 2)) + Vector3(0.5, 0, 0)
	var ok := await walk_to(Pieces.center(o + Vector3i(3, 0, 0)), 6.0)
	ok = ok and await walk_to(Pieces.center(o + Vector3i(3, 0, 1)) + Vector3(0, 0, 0.6), 4.0)
	ok = ok and await walk_to(Pieces.center(o + Vector3i(3, 0, 2)), 4.0)
	ok = ok and await walk_to(goal, 4.0)
	check(ok and not me().swimming and not me().under, "walked from the dome round a bend in the corridor into the last pod (%v)" % me().global_position)
	check(b.strength.size() == b.slots.size(), "every part of it is held up")
	var dome := at("big_dome")
	check(b.slot_keys(dome.kind, dome.cell, 0).all(func(k: Vector4i) -> bool: return b.slots.get(k) == dome.id), "a dome holds eighteen places")
	b._remove(dome.id)
	check(not b.is_room(o) and not b.reef.lofts.has(o + Vector3i.UP) and not b.slots.values().has(dome.id), "and gives them all back")


## A dome that stands already opens to every room put beside it, also twice at one corner.
func _all_round() -> void:
	await rows([["big_dome", C]])
	var sides: Array = []
	for d in 4:
		for t in [-1, 0, 1]:
			sides.append([d, Vector3(Pieces.DIRS[(d + 1) % 4]) * t])
	for i in sides.size():
		b._add(20 + i, "pod", C + Pieces.DIRS[sides[i][0]] * 2 + Vector3i(sides[i][1]), 0, Vector3.ZERO, 0.0, {}, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var shut: Array = []
	for side: Array in sides:
		var way := Vector3(Pieces.DIRS[side[0]])
		var from: Vector3 = Pieces.center(C) + side[1] * 3.0 + way * 1.7
		me().teleport(from + Vector3.UP * 0.1)
		await wait(0.1)
		if not await walk_to(from + way * 4.3, 2.5) or me().swimming:
			shut.append([side[0], side[1]])
	check(shut.is_empty(), "every one of the twelve ways out of a dome can be walked through, shut: %s" % [shut])
	# Standing still in any of them, also where two domes meet, there's floor and air.
	b._remove(20)
	for i in range(1, sides.size()):
		b._remove(20 + i)
	b._add(40, "big_dome", C + Vector3i(3, 0, 0), 0, Vector3.ZERO, 0.0, {}, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var low: Array = []
	for z: float in [-3.0, 0.0, 3.0]:
		for x: float in [3.6, 4.0, 4.5, 5.0, 5.4]:
			me().teleport(Pieces.center(C) + Vector3(x, 0.05, z))
			await wait(0.35)
			if me().swimming or me().global_position.y < Pieces.center(C).y - 0.04 or b.is_wet(me().eye()):
				low.append(Vector2(x, z))
	check(low.is_empty(), "the ways between two domes have floor and air all along, wet: %s" % [low])


func _refusals() -> void:
	await rows([["pod", C], ["bubble_window", C, 0], ["splash_chute", C, 2], ["sea_door", C, 1]])
	check(b.why_not("pod", C + Vector3i(0, 0, 1), 0) == "", "but a sea door makes way")
	check(b.why_not("pod", C + Vector3i(1, 0, 0), 0) == "Take the bubble window off that side first", "a room doesn't swallow a window: %s" % b.why_not("pod", C + Vector3i(1, 0, 0), 0))
	check(b.why_not("pod", C + Vector3i(-2, 0, 0), 0) == "A splash chute comes out here", "nor the mouth of a chute: %s" % b.why_not("pod", C + Vector3i(-2, 0, 0), 0))
	check(b.why_not("big_dome", C + Vector3i(1, 0, 1), 0) == "A dome needs three by three free cells", "a dome wants its own cells: %s" % b.why_not("big_dome", C + Vector3i(1, 0, 1), 0))
	check(b.why_not("sea_door", C + Vector3i(4, 0, 4), 1) == "Goes in the side of a room under water", "a sea door wants a room")
	check(b.why_not("pod", Vector3i(0, 0, -23), 0) == "Pods go under water", "rooms of glass stay under water")
	check(b.why_not("glass_floor", C, 0) == "" and b.why_not("floor", C, 0) == "This room has its own floor", "a glass floor goes in a pod, boards don't")
	var steep := ""
	for x in range(-60, 60, 2):
		for z in range(20, 60, 2):
			var c := Vector3i(x, 0, z)
			c.y = ceili((world.terrain.height(x * 3.0, z * 3.0) - Pieces.DATUM - 0.3) / Pieces.LEVEL)
			if c.y > -3 or world.terrain.height(x * 3.0 + 5.5, z * 3.0) < Pieces.level_y(c.y) + 0.8 or world.terrain.height(x * 3.0 + 3.6, z * 3.0) > Pieces.level_y(c.y) + 0.3:
				continue
			b._add(90, "pod", c, 0, Vector3.ZERO, 0.0, {}, false)
			steep = b.why_not("splash_chute", c, 0)
			b._remove(90)
			break
		if steep:
			break
	check(steep == "" or steep.begins_with("Needs open sea") or steep.begins_with("The sea floor"), "no chute into a hillside: %s" % steep)
	stock({"glass": 4})
	me().teleport(Pieces.center(C) + Vector3(0, 0.1, 0))
	await wait(0.1)
	check(b.take_down(at("pod").id) != "", "a room with a window in it stays: %s" % b.why_keep(at("pod").id))
	var before := Save.count("glass")
	var no := b.take_down(at("bubble_window").id)
	check(no == "", "the window comes out %s" % no)
	await wait(0.1)
	check(at("bubble_window") == null and Save.count("glass") == before + 3, "and its glass comes back")


## Turns to a side of the room and walks until something happens.
func _walk_out(room: Vector3i, d: int, start: Vector3, seconds := 5.0) -> bool:
	me().teleport(Pieces.center(room) + start)
	await wait(0.15)
	face(me().eye() + Vector3(Pieces.DIRS[d]) * 10.0)
	press("forward")
	var out := await until(func() -> bool: return me().swimming and me().under, seconds)
	press("forward", false)
	return out


func _doors() -> void:
	for plan: Array in [["pod", C, 1, C], ["big_dome", C, 1, C + Vector3i(0, 0, 1)]]:
		for d in [plan[2], (int(plan[2]) + 2) % 4] if plan[0] == "pod" else [plan[2]]:
			await rows([[plan[0], plan[1]], ["sea_door", plan[3], d]])
			var way := Vector3(Pieces.DIRS[d])
			stock({"plank": 60, "stone": 60})
			me().hold("hammer" if d == plan[2] else "rod")
			me().oxygen = Save.tank_seconds()
			var out: bool = await _walk_out(plan[3], d, Vector3(0, 0.1, 0) - way * 0.4)
			check(out and not b.is_room(Pieces.cell_of(me().global_position)), "walked out through the side of a %s and swims (%v)" % [Pieces.LIST[plan[0]].name.to_lower(), me().global_position - Pieces.center(plan[3])])
			await wait(0.3)
			var air := me().oxygen
			await wait(0.6)
			check(me().oxygen < air, "using air out there")
			# Turn round, from further off and lower, and swim back at it.
			me().teleport(Pieces.center(plan[3]) + way * 5.0 + Vector3(0.4, -0.7, 0))
			await wait(0.1)
			face(Pieces.center(plan[3]) + way * 1.4 + Vector3(0, 1.1, 0))
			press("forward")
			var back := await until(func() -> bool: return me().is_on_floor() and not me().swimming and b.is_room(Pieces.cell_of(me().global_position + Vector3.UP * 0.2)), 7.0)
			press("forward", false)
			await wait(0.2)
			check(back and not me().under and me().oxygen >= air, "and back in, standing on its floor (%v)" % (me().global_position - Pieces.center(plan[3])))
			check(b.is_room(plan[3]) and not b.is_room(plan[3] + Pieces.DIRS[d]), "the room stays a room and the sea stays the sea")
	# From below the step too, and without swimming up by hand.
	me().teleport(Pieces.center(C + Vector3i(0, 0, 1)) + Vector3(0.0, -0.9, 3.4))
	await wait(0.1)
	me().yaw = 0.0
	me().pitch = 0.0
	press("forward")
	var lifted := await until(func() -> bool: return not me().swimming and me().is_on_floor(), 7.0)
	press("forward", false)
	check(lifted, "swimming at it too low gets you a hand up over the step (%v)" % me().global_position)


func _chutes() -> void:
	for plan: Array in [["pod", C, 1, C], ["big_dome", C, 0, C + Vector3i(1, 0, 1)]]:
		await rows([[plan[0], plan[1]], ["splash_chute", plan[3], plan[2]]])
		var way := Vector3(Pieces.DIRS[plan[2]])
		var middle := Pieces.center(plan[3])
		me().oxygen = Save.tank_seconds()
		me().teleport(middle + Vector3(0, 0.1, 0) + way * 0.2)
		await wait(0.15)
		face(me().eye() + way * 10.0)
		press("forward")
		var inside := await until(func() -> bool: return b.reef.ways.chute != null, 3.0)
		press("forward", false)
		var shot := await until(func() -> bool: return b.reef.ways.chute == null, 2.0)
		await wait(0.9)
		var far := (me().global_position - middle).dot(way)
		check(inside and shot and far > 7.5 and me().swimming, "the chute of a %s shoots you %.1f m out" % [Pieces.LIST[plan[0]].name.to_lower(), far])
		check(absf((me().global_position - middle).dot(way.cross(Vector3.UP))) < 1.0, "straight ahead")
		await wait(1.0)
		var mouth := middle + way * (1.5 + ReefWays.LONG) + Vector3.UP * (ReefShape.TUBE_Y - ReefWays.DIP)
		me().teleport(mouth + way * 4.0 + Vector3(0, -0.4, 0))
		await wait(0.1)
		face(mouth)
		press("forward")
		var drawn := await until(func() -> bool: return b.reef.ways.chute != null, 5.0)
		press("forward", false)
		await until(func() -> bool: return b.reef.ways.chute == null, 2.0)
		await wait(0.3)
		check(drawn and not me().swimming and not me().under and me().is_on_floor() and b.is_room(Pieces.cell_of(me().global_position + Vector3.UP * 0.2)), "and draws you back in on your feet (%v)" % (me().global_position - middle))
		await wait(1.3)
		check(b.reef.ways.chute == null and not me().swimming, "and leaves you standing there")
	# Something in front of the mouth, or in front of the opening inside.
	await rows([["pod", C], ["splash_chute", C, 1], ["big_dome", C + Vector3i(0, 0, 5)]])
	said.clear()
	me().teleport(Pieces.center(C) + Vector3(0, 0.1, 0.1))
	await wait(0.1)
	face(me().eye() + Vector3(0, 0, 10))
	press("forward")
	await wait(1.6)
	press("forward", false)
	check(me().swimming and not me().test_move(me().global_transform, Vector3(0, 0, -0.3)), "with a dome further out you glide up to it and swim on (%v)" % (me().global_position - Pieces.center(C)))
	var solid := StaticBody3D.new()
	b._block(solid, Pieces.center(C) + Vector3(0, 0.8, 6.4), Vector3(3, 3, 1.5))
	world.add_child(solid)
	await rows([["pod", C], ["splash_chute", C, 1]])
	said.clear()
	await _walk_out(C, 1, Vector3(0, 0.1, -0.4), 1.5)
	check(said.has("Something is in the way out there") and b.is_room(Pieces.cell_of(me().global_position + Vector3.UP * 0.2)) and not me().under, "a parked ship in front keeps it shut, and it says so")
	solid.queue_free()
	await wait(0.6)
	var out: bool = await _walk_out(C, 1, Vector3(0, 0.1, -0.4), 3.0)
	check(out, "and it works again when that's gone")


var presses := 0


func _key(action: String) -> void:
	presses += 1
	await tap(action)
	await wait(0.35)


## A real click of the mouse on a button with these words on it.
func _click(words: String) -> bool:
	presses += 1
	for b2: Button in main.hud.panels.find_children("*", "Button", true, false):
		var said_ := b2.text
		for l: Label in b2.find_children("*", "Label", true, false):
			said_ += "|" + l.text
		if b2.is_visible_in_tree() and words in said_.split("|"):
			for down: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = down
				click.position = b2.get_global_rect().get_center()
				click.global_position = click.position
				get_viewport().push_input(click, true)
				await get_tree().process_frame
			await wait(0.35)
			return true
	return false


## Somebody who has never built a room: two copper, three glass, the idea, and the wish.
## Everything goes through keys and clicks, and the seconds are the game's own.
func _new_player() -> void:
	for start: Array in [["from the pier", Vector3(1.3, 1.4, -44), Vector3(6.0, -1.2, -44.0)], ["from the beach", Vector3(-28.5, 0.7, -12.0), Vector3(-36.0, -1.0, -12.0)], ["swimming over 6 m", Vector3(6.0, -1.0, 60.0), Vector3(6.0, -6.0, 65.0)], ["at the bottom at 11 m", Vector3(6.0, -10.4, 86.0), Vector3(6.0, -10.4, 92.0), 1]]:
		await rows([])
		Save.tools = ["rod", "hammer"]
		stock({"copper": 2, "glass": 3})
		if start.size() > 3:
			Save.pack["scrap"] = start[3]          # this deep it takes that too
		var to: Vector3 = start[2]
		me().teleport(start[1])
		if not Save.hotbar.has("hammer"):
			Hotbar.add("hammer")
		me().hold("rod")
		me().oxygen = Save.tank_seconds()
		await wait(0.3)
		presses = 0
		var began := Engine.get_physics_frames()
		await _key("slot%d" % (Save.hotbar.find("hammer") + 1))
		await _key("pick_piece")
		var found := await _click("Under water")
		found = await _click("Pod") and found
		check(found and me().hands.builder.kind == "pod" and not Controls.menu_open, "%s: the pod is in the second place you look" % start[0])
		face(to)
		presses += 1
		await wait(0.6)
		var words := me().hands.prompt
		await tap("reel")
		await wait(0.4)
		var pod := at("pod")
		var door := at("sea_door")
		var clicked := (Engine.get_physics_frames() - began) / float(Engine.physics_ticks_per_second)
		check(pod != null and door != null and Save.pack.is_empty(), "%s: one click and it stands, door and all (\"%s\"%s)" % [start[0], words, "" if pod != null else ", " + me().hands.builder.why])
		if pod == null or door == null:
			continue
		# Round it to the door when that's on the other side, then in.
		var middle := Pieces.center(pod.cell) + Vector3.UP * 1.0
		var way := Vector3(Pieces.DIRS[door.dir])
		var side := way.cross(Vector3.UP)
		if (me().global_position - middle).dot(side) < 0.0:
			side = -side
		var path: Array[Vector3] = [middle + way * 4.2]
		if (me().global_position - middle).dot(way) < 1.5:
			path.push_front(middle + side * 3.6 + way * 2.4)
			path.push_front(middle + side * 3.6 - way * 1.0)
		me().hold("hammer")
		press("forward")
		for goal in path:
			await until(func() -> bool:
				face(goal)
				press("down", me().swimming and me().eye().y > goal.y + 0.4)
				return Vector2(me().global_position.x - goal.x, me().global_position.z - goal.z).length() < 1.0, 9.0)
		press("down", false)
		var home := await until(func() -> bool:
			face(middle + Vector3.UP * 0.1)
			return b.is_room(Pieces.cell_of(me().global_position + Vector3.UP * 0.2)) and not me().swimming and me().is_on_floor(), 9.0)
		press("forward", false)
		var took := (Engine.get_physics_frames() - began) / float(Engine.physics_ticks_per_second)
		check(home and not me().under and took < 60.0, "%s: standing in a room of your own after %d presses and %.0f seconds (%.0f to build it)" % [start[0], presses, took, clicked])
		print("NOTE  %s: %d presses, %.1f s, pod at %s, door %d, %.1f m under" % [start[0], presses, took, pod.cell, door.dir, -Pieces.level_y(pod.cell.y)])
		press("forward")
		var out := await until(func() -> bool:
			face(middle + way * 6.0)
			return me().swimming, 5.0)
		press("forward", false)
		check(out, "%s: and out again" % start[0])


## A pod on top of a pod brings its own ladder. Beside others it's floor.
func _towers() -> void:
	var o := C
	await rows([["pod", o], ["pod", o + Vector3i(1, 0, 0)], ["sea_door", o + Vector3i(1, 0, 0), 0]])
	rich()
	me().teleport(Pieces.center(o) + Vector3(0, 0.1, 0.9))
	await wait(0.1)
	check(await put("pod", o + Vector3i(0, 1, 0)) == "" and await put("pod", o + Vector3i(0, 2, 0)) == "", "two pods go on top")
	check(await put("pod", o + Vector3i(1, 1, 0)) == "", "and one beside the first of them")
	await wait(0.1)
	check(ReefRooms.laddered(b, o + Vector3i(0, 1, 0)) and ReefRooms.laddered(b, o + Vector3i(0, 2, 0)) and ReefRooms.way_up(b, o) and not ReefRooms.laddered(b, o + Vector3i(1, 1, 0)), "the tower has ladders all the way, the room beside it a floor")
	check(_count("sea_door") == 1, "and no more doors, you can walk in from below")
	var run := ReefRooms.ladder_run(b, o)
	check(run[0] == o and run[1] == o + Vector3i(0, 2, 0) and range(3).all(func(l: int) -> bool: return ReefRooms.join(b, o + Vector3i(0, l, 0), run[2]) == ReefRooms.Join.WALL), "one long ladder, against a side with nothing behind it")
	me().teleport(Pieces.center(o) + Vector3(-1.1, 0.1, 0))
	await wait(0.2)
	check(await walk_to(Pieces.center(o + Vector3i(1, 0, 0)), 4.0) and absf(me().global_position.y - Pieces.level_y(o.y)) < 0.1, "walking by at its foot you stay down (%v)" % (me().global_position - Pieces.center(o)))
	me().teleport(Pieces.center(o) - Vector3(Pieces.DIRS[run[2]]) * 1.25 + Vector3.UP * 0.1)
	await wait(0.2)
	face(Pieces.center(o) + Vector3(Pieces.DIRS[run[2]]) * 2.0 + Vector3(0, 1.4, 0))
	press("forward")
	var up := await until(func() -> bool: return me().global_position.y > Pieces.level_y(o.y + 2) - 0.05 and me().is_on_floor() and not me().climbing, 9.0)
	press("forward", false)
	check(up, "climbed two storeys and stepped off (%v)" % (me().global_position - Pieces.center(o)))
	me().teleport(Pieces.center(o + Vector3i(0, 2, 0)) + Vector3(0, 0.3, 0))
	var fastest := 0.0
	for i in 200:
		await get_tree().physics_frame
		fastest = minf(fastest, me().velocity.y)
		if me().is_on_floor():
			break
	check(fastest > -4.7 and me().is_on_floor() and absf(me().global_position.y - Pieces.level_y(o.y)) < 0.2, "sliding down is gentle: %.1f m/s" % fastest)
	# Built from the top down it's the same.
	await rows([["pod", o + Vector3i(0, 1, 0)], ["sea_door", o + Vector3i(0, 1, 0), 1]])
	me().teleport(Pieces.center(o + Vector3i(0, 1, 0)) + Vector3(0, 0.1, 0.9))
	check(await put("pod", o) == "", "a pod goes in under one")
	await wait(0.1)
	check(ReefRooms.laddered(b, o + Vector3i(0, 1, 0)) and _count("sea_door") == 1 and b.reef.can_get_in(o), "with a ladder down to it")


## Every home has a way in, and nobody has to think of it.
func _doors_by_themselves() -> void:
	await rows([])
	stock({"copper": 20, "glass": 26, "rope": 6})
	me().teleport(Pieces.center(C) + Vector3(0, 0.6, 4.5))
	me().oxygen = Save.tank_seconds()
	await wait(0.1)
	var had := Save.pack.duplicate()
	check(await put("pod", C, 1) == "", "a first pod")
	await wait(0.1)
	var door := at("sea_door")
	check(door != null and door.cell == C and door.dir == 1 and b.reef.can_get_in(C), "came with a sea door on the side we asked for")
	check(Save.count("copper") == int(had.copper) - 2 and Save.count("rope") == int(had.rope), "which cost nothing")
	check(await put("pod", C + Vector3i(0, 0, 1), 1) == "", "a second one right where the door is")
	await wait(0.1)
	check(_count("sea_door") == 1 and at("sea_door").cell == C + Vector3i(0, 0, 1) and at("sea_door").dir == 1 and ReefRooms.join(b, C, 1) == ReefRooms.Join.WIDE, "the door moved to the outside of it")
	check(await put("pod", C + Vector3i(1, 0, 0), 0) == "" and _count("sea_door") == 1, "a third beside them needs none")
	check(b.why_keep(b.slots[Base.key(C + Vector3i(0, 0, 1), 1)]) == "", "the room with the door can go")
	me().teleport(Pieces.center(C) + Vector3(0, 0.1, 0.2))
	await wait(0.1)
	var no := b.take_down(b.slots[Base.key(C + Vector3i(0, 0, 1), 1)])
	check(no == "", "and goes %s" % no)
	await wait(0.2)
	check(_count("sea_door") == 1 and at("sea_door").cell == C and b.reef.can_get_in(C + Vector3i(1, 0, 0)), "its door went back to the rooms that are left")
	# The one we stand in stays, or the sea would come in over us.
	var mine := at("pod") if at("pod").cell == C else b.piece_of(b.slots[Base.key(C, 1)])
	check(Pieces.cell_of(me().global_position) == C and b.take_down(mine.id) == "You're standing in it" and b.pieces.has(mine.id), "the room around you stays (%s)" % b.why_keep(mine.id))
	for keys: String in ["classic", "block"]:          # the way it happened: a pickaxe swung inside
		var used: String = Settings.now.key_set
		Settings.put("key_set", keys)
		if not Save.tools.has("pick"):
			Save.tools.append("pick")
		me().hold("pick")
		for side in 4:
			me().yaw = side * PI / 2 + 0.3
			me().pitch = -0.1
			await wait(0.1)
			_real("hit" if keys == "block" else "reel", true)
			await wait(2.0)
			_real("hit" if keys == "block" else "reel", false)
			await wait(0.1)
		check(b.pieces.has(mine.id) and not me().under, "%s keys: swinging a pickaxe in it leaves it standing" % keys)
		Settings.put("key_set", used)
	me().teleport(Pieces.center(C) + Vector3(0, 0.6, 4.5))
	await wait(0.1)
	for i in 2:
		if at("pod") != null:
			b.take_down(at("pod").id)
		await wait(0.2)
	check(b.pieces.is_empty() and Save.pack == had, "all taken down, the pack is as it was: %s" % [b.pieces.size()])
	# A door that was paid for comes back when the last room goes.
	await rows([["pod", C]])
	me().oxygen = Save.tank_seconds()
	no = await put("sea_door", C, 2) + b.take_down(at("pod").id)
	check(no == "", "a bought door on an old pod %s" % no)
	await wait(0.2)
	check(b.pieces.is_empty() and Save.count("copper") == int(had.copper) + 2 and Save.count("rope") == int(had.rope), "gives back what it cost")
	# The door turns away from rock, and a dome brings one too.
	no = await put("big_dome", C, 3)
	check(no == "" and at("sea_door") != null and at("sea_door").cell == C + Vector3i(0, 0, -1), "a dome brings its door as well %s" % no)
	check(await _walk_out(C + Vector3i(0, 0, -1), 3, Vector3(0, 0.1, 0.4)), "and it works")


## No sand comes up through a floor, wherever a pod may stand.
func _sand() -> void:
	await rows([])
	var places := 0
	var worst := 0.0
	var cut := 0
	var where := Vector3i.ZERO
	var caved := 0
	var steepest: Array = []
	for x in range(-110, 110, 3):
		for z in range(-110, 110, 3):
			var ground := world.terrain.height(x * 3.0, z * 3.0)
			if ground > -1.5:
				continue
			for l in range(-1, -30, -1):
				if Pieces.level_y(l) < ground - 2.2:
					break
				if Pieces.level_y(l) > ground + 2.6:
					continue
				var c := Vector3i(x, l, z)
				if b.why_not("pod", c, 0) != "":
					continue
				places += 1
				var p := Base.Piece.new()
				p.kind = "pod"
				p.cell = c
				var floors := Image.create(337, 337, false, Image.FORMAT_RF)
				floors.fill(Color(-999, 0, 0))
				b.cleared.clear()
				var columns := {}
				b.reef.sink(p, columns, floors)
				var high := -9.0
				for i in 7:
					for j in 7:
						high = maxf(high, world.terrain.height(x * 3.0 - 1.45 + i * 0.483, z * 3.0 - 1.45 + j * 0.483) - Pieces.level_y(l))
				if world.caves.is_inside(Pieces.center(c) + Vector3.UP):
					caved += 1
					for x2: float in [-1.4, 0.0, 1.4]:
						for z2: float in [-1.4, 0.0, 1.4]:
							worst = maxf(worst, world.ground_at(Pieces.center(c) + Vector3(x2, 1.0, z2)) - Pieces.level_y(l) - 0.05)
				elif high > 0.02:
					cut += 1
					steepest.append([high, c])
					# What's solid goes by the one list, what's drawn by the other.
					if (not b.cleared.has(c) or not columns.has(Vector2i(x + 168, z + 168))) and high > worst:
						worst = high
						where = c
	b._update_holes()
	print("  %d of them in caves" % caved)
	# The worst of them for real: a ray down each corner lands on the boards.
	steepest.sort_custom(func(a: Array, d: Array) -> bool: return a[0] > d[0])
	var bare := 0
	for i in 24:
		var c: Vector3i = steepest[i * 3][1]
		await rows([["pod", c]])
		var ok := true
		for x: float in [-1.0, 0.0, 1.0]:
			for z: float in [-1.0, 0.0, 1.0]:
				var from := Pieces.center(c) + Vector3(x, 1.9, z)
				var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1 if b.in_dug(from - Vector3.UP) else World.SOLID))
				var good := not hit.is_empty() and absf(hit.position.y - Pieces.level_y(c.y)) < 0.06
				if not good and ok:
					print("  %s at %v: %s" % [c, Vector2(x, z), "%.2f %s" % [hit.position.y - Pieces.level_y(c.y), hit.collider] if not hit.is_empty() else "nothing"])
				ok = ok and good
		bare += int(ok)
	check(bare == 24, "standing in %d of the 24 steepest you feel boards everywhere, with %.2f m of sand before" % [bare, steepest[0][0]])
	# And on foot: from end to end of the worst of them without going up or down.
	var worst_c: Vector3i = steepest[0][1]
	await rows([["pod", worst_c]])
	me().teleport(Pieces.center(worst_c) + Vector3(-0.9, 0.1, -0.9))
	await wait(0.2)
	var top := -9.0
	press("forward")
	for goal: Vector3 in [Vector3(0.9, 0, -0.9), Vector3(0.9, 0, 0.9), Vector3(-0.9, 0, 0.9), Vector3(0, 0, 0)]:
		for i in 60:
			var d := Pieces.center(worst_c) + goal - me().global_position
			me().yaw = atan2(-d.x, -d.z)
			top = maxf(top, me().global_position.y - Pieces.level_y(worst_c.y))
			await get_tree().physics_frame
			if Vector2(d.x, d.z).length() < 0.35:
				break
	press("forward", false)
	check(top < 0.12 and me().is_on_floor(), "and walk round in the worst one on level boards (%.2f m)" % top)
	check(places > 1200 and worst < 0.03, "of %d places on the sea floor %d would have sand above the boards, and it gives way in all of them (%.2f m left at %s)" % [places, cut, worst, where])


func _lids() -> void:
	# A pod that breaks the surface.
	var o := Vector3i(C.x, -1, C.z)
	await rows([["pod", o]])
	check(at("pod").parts.has("lid") and b.reef.can_get_in(o), "a pod in the surface has a lid on top")
	me().teleport(Pieces.center(o) + Vector3(0, 0.1, 0))
	await wait(0.2)
	me().hold("rod")
	me().pitch = 1.4
	await wait(0.1)
	check(me().hands.prompt == "E  Climb out on top", "looking up at it says so: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	check(me().global_position.y > 1.2 and me().is_on_floor() and not me().swimming, "stands on its roof (%v)" % me().global_position)
	me().pitch = -1.3
	await wait(0.1)
	check(me().hands.prompt == "E  Climb in", "and looking down: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(b.is_room(Pieces.cell_of(me().global_position + Vector3.UP * 0.2)), "and is back inside")


func _seats() -> void:
	await rows([["pod", C], ["bubble_window", C, 0], ["door", C, 3], ["pod", C + Vector3i(0, 0, -1)]])
	me().hold("rod")
	me().teleport(Pieces.center(C) + Vector3(0.1, 0.1, 0))
	await wait(0.2)
	face(Pieces.center(C) + Vector3(2.2, 0.3, 0))
	await wait(0.1)
	check(me().hands.prompt == "E  Sit among the fish", "the window seat offers itself: %s" % me().hands.prompt)
	check(not me().hands._held_keys().contains("Cast"), "no word of casting in a room without a pool: %s" % me().hands._held_keys())
	await tap("interact")
	await wait(0.2)
	check(me().sitting and not me().under and me().global_position.x > Pieces.center(C).x + 1.6, "sits out in the bubble, dry")
	await tap("interact")
	await wait(0.3)
	check(not me().sitting and b.is_room(Pieces.cell_of(me().global_position + Vector3.UP * 0.2)) and me().is_on_floor(), "and stands up in the room again (%v)" % (me().global_position - Pieces.center(C)))
	var door := at("door")
	face(Pieces.center(C) + Vector3(0, 0.6, -1.5))
	await wait(0.15)
	await tap("interact")
	await wait(0.4)
	check(door.data.get("open", false) and door.parts.has("round"), "a plain door between two pods is a round one, and opens")
	var through := await walk_to(Pieces.center(C + Vector3i(0, 0, -1)), 4.0)
	check(through, "and lets us by")


func _depth() -> void:
	check(ReefHome.extra("pod", -4).is_empty() and ReefHome.extra("pod", -8) == {"scrap": 1} and not ReefHome.extra("pod", -18).has("warm_stone"), "old depths cost what they did")
	check(ReefHome.extra("pod", -40) == {"warm_stone": 2} and ReefHome.extra("big_dome", -40) == {"warm_stone": 8}, "100 m takes warm stones and nothing else: %s" % ReefHome.extra("big_dome", -40))
	var deep := Vector3i(69, -40, -98)
	await rows([])
	check(b.why_not("pod", deep, 0) == "", "a pod may stand in the Smoker Field: %s" % b.why_not("pod", deep, 0))
	check(b.why_not("big_dome", deep, 0) == "", "and a dome: %s" % b.why_not("big_dome", deep, 0))
	stock({"copper": 2, "glass": 3})
	me().teleport(Pieces.center(deep) + Vector3(3, 1, 3))
	me().oxygen = Save.tank_seconds()
	check(await put("pod", deep) == "Not enough materials", "but not without the stones")
	var words := ReefHome.site_words("pod", deep.y, "")
	check(words == "This deep it takes 2 warm stones more", "and the hammer says so in one line: %s" % words)
	Save.pack["warm_stone"] = 2
	check(await put("pod", deep) == "" and Save.count("warm_stone") == 0, "with them it stands")
	check(b.is_room(deep) and not b.is_wet(Pieces.center(deep) + Vector3.UP), "dry at 100 m")
	# A deep home costs nothing on land: the rain looks at the storeys over the water only.
	var t := Time.get_ticks_usec()
	for x in range(-30, 30):
		for z in range(-30, 30):
			world.weather._roof(Vector2i(x, z))
	print("NOTE  roofs of 3600 columns for the rain: %.1f ms" % ((Time.get_ticks_usec() - t) * 0.001))


func _bell() -> void:
	await rows([])
	rich()
	var spot := Vector3(16.5, 0, 88.5)
	spot.y = world.terrain.height(spot.x, spot.z)
	me().teleport(spot + Vector3(0, 0.6, 3.2))
	me().oxygen = 40.0
	await wait(0.1)
	var bell := await stand("bell_line", spot)
	check(bell != null, "a bell line stands on the sand at %.0f m" % -spot.y)
	if bell == null:
		return
	me().hold("rod")
	face(ReefFittings.bell_at(bell) + Vector3.UP)
	await wait(0.15)
	check(me().hands.prompt == "E  Climb in. It goes up", "it says where it goes: %s" % me().hands.prompt)
	me().oxygen = 20.0
	await tap("interact")
	await wait(0.5)
	check(b.reef.ride == bell.id and not me().under and me().oxygen > 25.0, "sitting in its air")
	var up := await until(func() -> bool: return ReefFittings.ride_share(bell) >= 1.0, 9.0)
	await wait(0.6)
	check(up and me().global_position.y > -1.6 and me().hands.prompt.begins_with("E  Step out"), "rode to the surface (%v) %s" % [me().global_position, me().hands.prompt])
	await tap("interact")
	await wait(1.2)
	check(b.reef.ride == 0 and me().global_position.y > -1.6 and not me().under, "and floats beside it with a head above water (%.2f)" % me().global_position.y)
	b.reef.host_ride(1, bell, me(), {"up": false})
	await wait(0.1)
	check(not bell.data.up, "it goes down again when somebody calls from below or sends it")
	check(b.why_not("bell_line", Vector3i.ZERO, 0, Vector3(20, world.terrain.height(20, 10), 10)) != "", "no bell line on land or in the shallows")


func _feeder() -> void:
	await rows([])
	rich()
	Save.pack["weed"] = 3
	var spot := Vector3(9.0, 0, 92.0)
	spot.y = world.terrain.height(spot.x, spot.z)
	me().teleport(spot + Vector3(0, 0.4, 2.2))
	me().oxygen = 60.0
	await wait(0.1)
	var feeder := await stand("fish_feeder", spot)
	check(feeder != null, "a feeder stands in the sand")
	if feeder == null:
		return
	me().hold("rod")
	face(spot + Vector3.UP * 1.3)
	await wait(0.15)
	check(me().hands.prompt.begins_with("LMB  Put in"), "it asks for food: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	check(me().angler.state == Angler.State.IDLE, "the click doesn't cast the rod as well")
	await wait(0.3)
	check(Save.count("weed") == 2 and absf(float(feeder.data.get("food", 0.0)) - 0.25) < 0.01, "a handful of weeds feeds them for a quarter of a day")
	check(b.reef.fed_near(spot + Vector3(8, 0, 0)) and not b.reef.fed_near(spot + Vector3(20, 0, 0)), "traps close by notice")
	var why := ReefHands.host_feed(b, feeder, {"item": "plank"}, 5)
	check(why == "They don't eat that" and feeder.data.food < 0.26, "planks aren't food")
	for i in 9:
		ReefHands.host_feed(b, feeder, {"item": "weed"}, 5)
	check(feeder.data.food > ReefFittings.FULL - 0.01 and ReefHands.host_feed(b, feeder, {"item": "weed"}, 5) == "It's full", "two days fit in")
	b._run(Clock.DAY * 2.5, true)
	check(feeder.data.food == 0.0, "and they eat it up")


func _way_home() -> void:
	await rows([["pod", C], ["sea_door", C, 1]])
	me().teleport(Pieces.center(C) + Vector3(0, 0.5, 25))
	me().oxygen = Save.tank_seconds()
	await wait(0.3)
	var mark := b.reef.mark(me())
	check(mark.is_finite() and mark.distance_to(Pieces.center(C)) < 3.0, "the compass knows the way home")
	var back := DepthWords.way_back(me())
	check(not back.is_empty() and (back.to == "to your sea door" or back.to == "up"), "and the air gauge how long it takes: %d s %s" % [back.seconds, back.to])
	me().teleport(Vector3(0, 1.5, -50))
	await wait(0.2)
	check(not b.reef.mark(me()).is_finite(), "on land the mark is gone")
	await rows([["pod", C]])
	check(not b.reef.can_get_in(C), "a pod without a door has no way in")
	me().teleport(Pieces.center(C) + Vector3(0, 0.4, 4.0))
	me().hold("rod")
	await wait(0.1)
	face(Pieces.center(C) + Vector3(0, 1.0, 0))
	await wait(0.15)
	check(me().hands.prompt.begins_with("No way in yet"), "and says so: %s" % me().hands.prompt)


## Sparks bring light, warmth and quick air. Without them a room is dimmer, nothing worse.
func _sparks() -> void:
	await rows([["pod", C], ["pod", C + Vector3i(8, 0, 0)], ["bed", Pieces.center(C) + Vector3(-0.7, 0, 0)], ["spark_jar", Pieces.center(C) + Vector3(0.9, 0, 0.8), 0, {"sparks": 120.0}]])
	me().teleport(Pieces.center(C) + Vector3(0.4, 0.1, -0.6))
	me().oxygen = 5.0
	await wait(3.0)
	var near_ := b.piece_in(Base.key(C, 1))
	var far := b.piece_in(Base.key(C + Vector3i(8, 0, 0), 1))
	check(b.reef.on_sparks(near_.id) and not b.reef.on_sparks(far.id), "a jar with sparks serves the room it stands in, not one 24 m off")
	check(near_.parts.reef_lights[0].light_energy > far.parts.reef_lights[0].light_energy * 1.5, "its lamps burn brighter")
	check(b.reef.air_pace(me()) == 2.0 and me().oxygen > 25.0, "air comes back twice as fast")
	Cosy.forget()
	check(Cosy.of_bed(b, at("bed")).have.has("fire") and Cosy.of_bed(b, at("bed")).have.has("walls"), "and a bed in there is warm, with the sea on its walls")


func _corners() -> void:
	await rows([["pod", C]])
	var round_ := b.reef.corners(C)
	var spot := Pieces.center(C) + Vector3(0.95, 0, 1.1)
	b._add(50, "chest", Vector3i.ZERO, 0, spot, 0.0, {"items": {}}, false)
	check(round_ == 0 and b.reef.corners(C) == 1 and int(at("pod").parts.tight) == 1, "the glass makes room for a chest in the corner")
	b._remove(50)
	check(int(at("pod").parts.tight) == 0, "and goes round again without it")
	check(b.why_not("chest", Vector3i.ZERO, 0, spot) == "", "nothing that fitted before is refused in a pod")
	var snap := WallSnap.site(b, "sofa", Pieces.center(C) + Vector3(0, 0, -1.0), Pieces.level_y(C.y), 0)
	check(not snap.is_empty() and b.why_not("sofa", Vector3i.ZERO, 0, snap[0], snap[1]) == "", "a sofa snaps with its back to the glass")
	await rows([["big_dome", C]])
	snap = WallSnap.site(b, "bookshelf", Pieces.center(C) + Vector3(3.2, 0, 3.0), Pieces.level_y(C.y), 0)
	check(not snap.is_empty() and b.why_not("bookshelf", Vector3i.ZERO, 0, snap[0], snap[1]) == "", "and in a dome it follows the curve: %s" % [snap])
	check(b.why_not("bookshelf", Vector3i.ZERO, 0, Pieces.center(C) + Vector3(4.2, 0, 4.0)) != "", "but nothing sticks through the glass")


func _old_world() -> void:
	# Rows as an older version wrote them, with no notes about age, and pods at every old depth.
	var old: Array = []
	var id := 1
	for x in 3:
		old.append([id, "pod", C + Vector3i(x, 0, 0), 0, Vector3.ZERO, 0.0, {}]); id += 1
	old.append([id, "pod", C + Vector3i(0, 1, 0), 0, Vector3.ZERO, 0.0, {"paint": 3}]); id += 1
	old.append([id, "hatch", C + Vector3i(0, 1, 0), 2, Vector3.ZERO, 0.0, {}]); id += 1
	old.append([id, "hatch", C + Vector3i(2, 0, 0), 0, Vector3.ZERO, 0.0, {}]); id += 1
	old.append([id, "wall", C + Vector3i(0, 0, 0), 0, Vector3.ZERO, 0.0, {"paper0": Vector2i(RoomFinishes.pack(3, Vector3i(1, 2, 3)), -1)}]); id += 1
	for spot: Vector3 in [Vector3(-0.85, 0, -1.05), Vector3(0.95, 0, 1.1)]:
		old.append([id, "chest", Vector3i.ZERO, 0, Pieces.center(C + Vector3i(1, 0, 0)) + spot, 0.0, {"items": {"plank": 7}}]); id += 1
	old.append([id, "bed", Vector3i.ZERO, 0, Pieces.center(C) + Vector3(-0.85, 0, 0.1), 0.0, {"who": "Hazel"}]); id += 1
	for l in range(-18, -14):
		old.append([id, "pod", Vector3i(-37, l, -40), 0, Vector3.ZERO, 0.0, {"build_cost": {"copper": 2, "glass": 3, "scrap": 4}}]); id += 1
	var copy := old.duplicate(true)
	b.load_state(old)
	await wait(0.2)
	var after := b.save_state()
	var same := after.size() == copy.size() and b.strangers.is_empty()
	for i in mini(after.size(), copy.size()):
		for part in [0, 1, 2, 3, 4, 5]:
			same = same and after[i][part] == copy[i][part]
		for key: String in copy[i][6]:
			same = same and after[i][6].get(key) == copy[i][6][key]
	check(same, "an old world with pods keeps all %d pieces where they were" % after.size())
	check(b.pieces.values().all(func(p: Base.Piece) -> bool: return p.kind != "pod" or p.parts.has("room_shell")), "every old pod got its new skin")
	check(ReefGarden.age(at("pod")) == 1.0, "and has had its time for corals")
	check(b._refund_cost(b.pieces[id - 1]) == {"copper": 2, "glass": 3, "scrap": 4}, "taking an old deep pod down gives back what it cost")
	var room := NeighbourRoom.new()
	room.base = b
	room.index()
	var found := room._inside(C)
	check(found.bed > 0 and found.pod and found.cells.size() == 1, "a neighbour still finds the bed in there")


## How long the huge home takes, and how much it is.
func _big() -> void:
	Net.play_solo()
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	await wait(0.3)
	for rooms in [false, true]:
		var plan: Array = load("res://tests/reef_plan.gd").new().design(rooms)
		var t := Time.get_ticks_usec()
		b.load_state(plan)
		var load_ms := (Time.get_ticks_usec() - t) * 0.001
		var nodes := 0
		var lights := 0
		var meshes := 0
		for p: Base.Piece in b.pieces.values():
			if ReefHome.is_room(p.kind):
				nodes += p.node.find_children("*", "", true, false).size()
				lights += p.node.find_children("*", "OmniLight3D", true, false).size()
				meshes += p.node.find_children("*", "MeshInstance3D", true, false).size()
		var count: int = b.pieces.values().filter(func(p: Base.Piece) -> bool: return ReefHome.is_room(p.kind)).size()
		print("NOTE  %s: %d pieces, %d rooms, loaded in %d ms, shapes %d, batches %d, room nodes %d, meshes %d, lights %d, standing %s" % ["with domes and doors" if rooms else "pods alone", b.pieces.size(), count, load_ms, ReefLooks._made.size(), b.reef._blocks.size(), nodes, meshes, lights, b.strength.size() == b.slots.size()])
		for i in 2:
			for block: ReefLife.Block in b.reef._blocks.values():
				block.dirty = true
			t = Time.get_ticks_usec()
			b.reef.draw_now()
			var corners := 0
			for block: ReefLife.Block in b.reef._blocks.values():
				for node: MeshInstance3D in [block.solid, block.glass]:
					corners += node.mesh.surface_get_array_len(0) if node.mesh != null else 0
			print("NOTE  drawing them all again: %d ms, %d triangles, %d a room" % [(Time.get_ticks_usec() - t) * 0.001, corners / 3, corners / 3 / count])
		var kinds := {}
		for k: Vector4i in b.slots:
			if not b.strength.has(k):
				kinds[b.kind_in(k)] = kinds.get(b.kind_in(k), 0) + 1
		print("NOTE  not held up: %s" % kinds)
		t = Time.get_ticks_usec()
		b._update_holes()
		print("NOTE  holes: %.1f ms" % ((Time.get_ticks_usec() - t) * 0.001))
		t = Time.get_ticks_usec()
		b.reef._look_round()
		print("NOTE  ways in and lamps: %.1f ms" % ((Time.get_ticks_usec() - t) * 0.001))
		b.reef.sea.touch()
		t = Time.get_ticks_usec()
		b.reef.sea.refresh()
		print("NOTE  making room among the plants: %.1f ms" % ((Time.get_ticks_usec() - t) * 0.001))
		check(b.reef.sea.trespassers().is_empty(), "nothing grows or swims in it")
		t = Time.get_ticks_usec()
		var corals := 0
		for p: Base.Piece in b.pieces.values():
			if ReefHome.is_room(p.kind) and p.at().distance_to(Vector3(-88 * 3.0 + 6, -14, 32 * 3.0 + 6)) < ReefLife.SEE * 0.75:
				corals += ReefGarden.grown(b, p).size()
		print("NOTE  %d corals round the rooms close by: %.1f ms, once every 14 m" % [corals, (Time.get_ticks_usec() - t) * 0.001])
		t = Time.get_ticks_usec()
		for i in 1000:
			b.water_level(Vector3(-264 + (i % 20), -14.0, 96 + (i / 20) % 20))
		print("NOTE  a thousand questions how high the water stands: %.1f ms" % ((Time.get_ticks_usec() - t) * 0.001))
		var unheld := b.slots.keys().filter(func(k: Vector4i) -> bool: return not b.strength.has(k) and b.kind_in(k) not in ["floor", "rail"])
		check(unheld.is_empty(), "every room in it is held up")
		await wait(0.5)
		t = Time.get_ticks_usec()
		b._add(99001, "pod", Vector3i(-88 + 5, -7, 32 + 3), 0, Vector3.ZERO, 0.0, {}, false)
		print("NOTE  one more pod: %.1f ms" % ((Time.get_ticks_usec() - t) * 0.001))
		t = Time.get_ticks_usec()
		b._remove(99001)
		print("NOTE  taking it away: %.1f ms" % ((Time.get_ticks_usec() - t) * 0.001))
		t = Time.get_ticks_usec()
		b._measure()
		print("NOTE  working out what holds it up: %.1f ms" % ((Time.get_ticks_usec() - t) * 0.001))
		await wait(0.2)


# ------------------------------------------------------------------ a host and a guest

const PORT := 24731


func _count(kind: String) -> int:
	return b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == kind).size()


func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens the port")
	open_test_ideas()
	world.lurker.set_physics_process(false)
	b.load_state([[1, "big_dome", C, 0, Vector3.ZERO, 0.0, {}], [2, "sea_door", C + Vector3i(0, 0, 1), 1, Vector3.ZERO, 0.0, {}]])
	show_home()
	me().teleport(Pieces.center(C) + Vector3(0, 0.1, -1))
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "guest joins")
	var guest: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	check(await until(func() -> bool: return _count("pod") == 1 and _count("splash_chute") == 1, 30.0), "the guest builds a pod and a chute")
	check(await until(func() -> bool: return guest.swimming and guest.net_position.z > Pieces.center(C).z + 5.0, 30.0), "the guest goes out through the sea door")
	check(await until(func() -> bool: return b.is_room(Pieces.cell_of(guest.net_position + Vector3.UP * 0.3)) and not guest.swimming, 30.0), "and comes back in")
	check(await until(func() -> bool: return guest.net_position.x > Pieces.center(C).x + 14.0, 30.0), "the guest is shot out of the chute (%v)" % (guest.net_position - Pieces.center(C)))
	check(await until(func() -> bool: return _count("fish_feeder") == 1 and float(at("fish_feeder").data.get("food", 0.0)) > 0.2, 30.0), "the guest's feeder has food in it")
	check(await until(func() -> bool: return _count("bell_line") == 1 and at("bell_line").data.get("up", false), 30.0), "the guest rides the bell")
	check(await until(func() -> bool: return guest.net_position.y > -2.0, 20.0), "up to the surface (%v)" % guest.net_position)
	await until(func() -> bool: return world.players.size() == 1, 30.0)
	check(b.strength.size() == b.slots.size(), "all of it stands")


func _guest() -> void:
	await wait(3.0)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return world.me != null and _count("big_dome") == 1, 40.0), "the dome is there for a guest")
	open_test_ideas()
	check(b.is_room(C + Vector3i(1, 0, 1)) and b.reef.lofts.size() == 9 and not b.is_wet(Pieces.center(C) + Vector3.UP * 4.0), "with its air")
	rich()
	me().teleport(Pieces.center(C) + Vector3(2.5, 0.1, 0))
	await wait(0.6)
	var heard: Array[String] = []
	b.said.connect(func(t: String) -> void: heard.append(t))
	check(b.why_keep(at("big_dome").id).ends_with("standing in it"), "the dome stays while somebody is in it (%s)" % b.why_keep(at("big_dome").id))
	b._request_remove.rpc_id(1, at("big_dome").id)
	await wait(0.6)
	check(_count("big_dome") == 1 and not heard.is_empty() and heard[-1].ends_with("standing in it"), "and the host says the same %s" % [heard])
	check(await put("pod", C + Vector3i(2, 0, 0)) == "", "asks for a pod")
	check(await until(func() -> bool: return _count("pod") == 1, 5.0), "and gets it")
	await wait(0.3)
	var glass := Save.count("glass")
	b._request_build.rpc_id(1, "big_dome", C + Vector3i(0, 0, -20), 0, Vector3.ZERO, 0.0, {}, {})
	b._request_build.rpc_id(1, "pod", C + Vector3i(40, 0, 0), 0, Vector3.ZERO, 0.0, {"copper": 2}, {})
	await wait(0.5)
	check(_count("big_dome") == 1 and _count("pod") == 1 and Save.count("glass") == glass, "nothing for nothing, and nothing far away")
	check(await put("splash_chute", C + Vector3i(2, 0, 0), 0) == "", "asks for a chute")
	check(await until(func() -> bool: return _count("splash_chute") == 1, 5.0), "and gets it")
	me().teleport(Pieces.center(C + Vector3i(0, 0, 1)) + Vector3(0, 0.1, -0.5))
	me().oxygen = Save.tank_seconds()
	await wait(0.2)
	face(me().eye() + Vector3(0, 0, 10))
	press("forward")
	check(await until(func() -> bool: return me().swimming and me().global_position.z > Pieces.center(C).z + 6.0, 6.0), "out through the door")
	press("forward", false)
	await wait(1.0)
	face(Pieces.center(C) + Vector3(0, 1.0, 4.4))
	press("forward")
	check(await until(func() -> bool: return not me().swimming and me().is_on_floor(), 7.0), "and in again")
	press("forward", false)
	await wait(1.0)
	me().teleport(Pieces.center(C + Vector3i(2, 0, 0)) + Vector3(-0.3, 0.1, 0))
	await wait(0.4)
	face(me().eye() + Vector3(10, 0, 0))
	press("forward")
	check(await until(func() -> bool: return b.reef.ways.chute != null, 3.0), "into the chute")
	press("forward", false)
	await wait(2.0)
	check(me().global_position.x > Pieces.center(C).x + 14.0, "and out (%v)" % (me().global_position - Pieces.center(C)))
	Save.pack["weed"] = 2
	var spot := Vector3(16.5, 0, 98.5)
	spot.y = world.terrain.height(spot.x, spot.z)
	me().teleport(spot + Vector3(0, 0.5, 2.4))
	me().oxygen = Save.tank_seconds()
	await wait(0.5)
	check(b.build("fish_feeder", Vector3i.ZERO, 0, spot, 0.0) == "", "asks for a feeder")
	check(await until(func() -> bool: return _count("fish_feeder") == 1, 5.0), "and gets it")
	me().hold("rod")
	face(spot + Vector3.UP * 1.3)
	await wait(0.3)
	await tap("interact")
	check(await until(func() -> bool: return float(at("fish_feeder").data.get("food", 0.0)) > 0.2, 4.0) and Save.count("weed") == 1, "one handful in, one left")
	spot = Vector3(24.0, 0, 100.0)
	spot.y = world.terrain.height(spot.x, spot.z)
	me().teleport(spot + Vector3(0, 0.6, 2.6))
	me().oxygen = Save.tank_seconds()
	await wait(0.5)
	var why := b.build("bell_line", Vector3i.ZERO, 0, spot, 0.0)
	check(why == "" and await until(func() -> bool: return _count("bell_line") == 1, 5.0), "asks for a bell line %s" % why)
	face(ReefFittings.bell_at(at("bell_line")) + Vector3.UP)
	await wait(0.3)
	await tap("interact")
	check(await until(func() -> bool: return b.reef.ride != 0 and me().global_position.y > -1.8, 14.0), "rides it up (%v)" % me().global_position)
	await wait(2.0)
	Net.leave()
	await wait(0.3)
