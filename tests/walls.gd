extends "res://tests/base.gd"
## Finishes through the real input, host requests, snapshots and piece models.

const PORT := 24871
const SITE := Vector3i(1, 0, -17)
const COOP_WALL := 2
const COOP_SEAT := 7
const PAL := Vector3i(0, 2, 6)


func _ready() -> void:
	await start()
	b = world.base
	var args := OS.get_cmdline_user_args()
	if "--role=host" in args:
		await _host()
	elif "--role=guest" in args:
		await _guest()
	else:
		Net.play_solo()
		open_test_ideas()
		await wait(0.35)
		world.lurker.set_physics_process(false)
		await _solo()
	Net.leave()
	await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	finish()


func _put_piece(kind: String, c: Vector3i, dir := 0, data := {}, pos := Vector3.ZERO, yaw := 0.0) -> Base.Piece:
	var id := b._next_id
	b._put(id, kind, c, dir, pos, yaw, data.duplicate(true))
	var p: Base.Piece = b.pieces[id]
	b._model(p)
	return p


func _grade(_p: Base.Piece, style: int) -> int:
	return RoomFinishes.pack(style, PAL if style < 16 else Vector3i(0, 6, 7))


func _coat(p: Base.Piece, side: int, style: int) -> void:
	var data := p.data.duplicate(true)
	data[RoomFinishes.key(side)] = Vector2i(_grade(p, style), -1)
	b._set_data(p.id, data)


func _matrix() -> void:
	var wall_count := 0
	var other_count := 0
	var good := true
	var cell := Vector3i(20, 1, -20)
	for kind: String in RoomFinishes.WALLS + RoomFinishes.DECKS + RoomFinishes.ROOFS:
		cell.x += 2
		var p := _put_piece(kind, cell, 0)
		var wall := kind in RoomFinishes.WALLS
		for side in 2:
			if not RoomFinishes.supported(p, side):
				continue
			var floor_pattern := RoomFinishes.floor_face(p, side)
			for style in (range(16, 31) if floor_pattern else range(16)):
				_coat(p, side, style)
				var finish := RoomFinishes.on_face(p, side).x
				var face := Vector2i(p.id, side)
				var group: String = b.room_surfaces._places.get(face, "")
				var model := RoomSurfaces.mesh(kind, side, p.parts.get("paper_shape", 0))
				good = good and not group.is_empty() and model.get_surface_count() == 1 					and RoomFinishes.pattern(finish) == style and RoomFinishes.colors(finish) == RoomFinishes.colors(_grade(p, style))
				if wall:
					wall_count += 1
				else:
					other_count += 1
		if wall:
			good = good and RoomFinishes.pattern(RoomFinishes.on_face(p, 0).x) == 15 and RoomFinishes.pattern(RoomFinishes.on_face(p, 1).x) == 15
	check(good and wall_count == 192, "16 patterns on both faces of each of six wall types (%d coats)" % wall_count)
	check(good and other_count == 264, "all floor and ceiling patterns on decks, glass, hatches, stairs, ramps, rooms and roofs (%d coats)" % other_count)
	var count := 0
	for group: Variant in b.room_surfaces._batches.values():
		count += group.drawing.multimesh.visible_instance_count
	check(count == 29 and count == b.room_surfaces._places.size(), "pattern changes keep one batched copy per face")
	var floor_a := _put_piece("floor", cell + Vector3i(3, 0, 0))
	var floor_b := _put_piece("floor", floor_a.cell + Vector3i.RIGHT)
	_coat(floor_a, 0, RoomFinishes.CARPET)
	_coat(floor_b, 0, RoomFinishes.CARPET)
	var finish := _grade(floor_a, RoomFinishes.CARPET)
	check(RoomSurfaces.edges(b, floor_a, 0, finish) == 14 and RoomSurfaces.edges(b, floor_b, 0, finish) == 11,
		"identical carpets omit the border at the shared edge")
	_coat(floor_b, 0, 22)
	check(RoomSurfaces.edges(b, floor_a, 0, finish) == 15, "the carpet border returns when its neighbour changes")
	var stranger := floor_a.data.duplicate(true)
	stranger["paper0"] = Vector2i(RoomFinishes.pack(31, PAL), -1)
	b._set_data(floor_a.id, stranger)
	check(floor_a.data.paper0 == stranger.paper0 and not b.room_surfaces._places.has(Vector2i(floor_a.id, 0)),
		"an unknown pattern leaves the old surface visible and stays in the save")


func _fixture() -> Array[Base.Piece]:
	var list: Array[Base.Piece] = []
	list.append(_put_piece("floor", SITE))
	list.append(_put_piece("wall", SITE, 3, {"paint": 4}))
	list.append(_put_piece("floor", SITE + Vector3i.UP))
	list.append(_put_piece("floor", SITE + Vector3i(-1, 0, 0)))
	list.append(_put_piece("floor", SITE + Vector3i(0, 0, -1)))
	return list


func _solo() -> void:
	_matrix()
	b.reset()
	await get_tree().physics_frame
	var fixtures := _fixture()
	var floor := fixtures[0]
	var wall := fixtures[1]
	var ceiling := fixtures[2]
	var at := Pieces.center(SITE)
	var wall_at := wall.node.global_position
	var bench := _put_piece("workbench", Vector3i.ZERO, 0, {}, at + Vector3(0.77, 0, 0.87))
	stock({"plank": 2, "fibre": 4, "daisy": 1})
	me().teleport(at + Vector3(-0.47, 0.05, 0.3))
	await wait(0.35)
	var recipes := Items.RECIPES
	var tool := recipes.find(RoomFinishes.RECIPES[0])
	var material := recipes.find(RoomFinishes.RECIPES[1])
	check(b.craft(tool, 1, bench.id).is_empty() and Save.tools.has("paper_roller"), "made the roller at a workbench")
	await wait(0.22)
	check(b.craft(material, 1, bench.id).is_empty() and Save.count("paper_roll") == 6, "made six rolls from fibre and a daisy")
	var sewing := _put_piece("sewing", Vector3i.ZERO, 0, {}, at + Vector3(-2.10, 0, 0.55))
	Save.give({"fibre": 2, "daisy": 1})
	await wait(0.2)
	var sewing_recipe := recipes.find(RoomFinishes.RECIPES[2])
	check(b.queue_up(sewing.id, sewing_recipe, 1).is_empty(), "queued paper rolls at the sewing machine")
	var worked := await until(func() -> bool: return sewing.data.get("out", {}).get("paper_roll", 0) == 9, 9.0)
	check(worked, "the sewing machine produced nine rolls")
	me().hold("paper_roller")
	RoomHands.choose(0, _grade(wall, 1))
	await _aim(at + Vector3(-0.48, 0.04, 0.68), wall_at + Vector3(-0.42, 1.12, 0.08))
	check(me().hands.room._ghost.visible, "looking at a wall shows its pattern preview")
	await tap("reel")
	check(RoomFinishes.on_face(wall, 1).x == _grade(wall, 1) and Save.count("paper_roll") == 5 		and RoomFinishes.on_face(wall, 0).x == 0, "rolled the inside for one roll")
	await wait(0.27)
	await tap("pick_piece")
	check(main.hud.panels.kind == "paper", "right mouse opens paper choices")
	main.hud.panels.close()
	RoomHands.choose(0, _grade(wall, 11))
	await _aim(at + Vector3(-0.45, 0.05, -2.66), wall_at + Vector3(-0.32, 1.12, -0.08))
	await tap("reel")
	check(RoomFinishes.on_face(wall, 0).x == _grade(wall, 11) and Save.count("paper_roll") == 4 		and RoomFinishes.on_face(wall, 1).x == _grade(wall, 1), "the outside has independent paper")
	await wait(0.28)
	await tap("take_down")
	await tap("take_down")
	check(RoomFinishes.on_face(wall, 0).x == 0 and Save.count("paper_roll") == 5, "peeling twice returns the roll once")

	await _aim(at + Vector3(-0.72, 0.05, 0.33), at + Vector3(-0.58, 0, -0.45))
	await tap("reel")
	check(RoomFinishes.on_face(floor, 0).x == RoomHands.chosen(1), "the roller uses the floor choice on top")
	await wait(0.28)
	await _aim(at + Vector3(-0.72, 0.05, 0.33), at + Vector3(-0.54, Pieces.LEVEL - 0.16, -0.31))
	await tap("reel")
	check(RoomFinishes.on_face(ceiling, 1).x == RoomHands.chosen(2) and RoomFinishes.on_face(ceiling, 0).x == 0,
		"the roller uses its ceiling choice underneath an upper floor")

	var wall_id := wall.id
	var floor_id := floor.id
	var ceiling_id := ceiling.id
	world.save_world()
	world.load_world()
	await wait(0.2)
	wall = b.pieces[wall_id]
	floor = b.pieces[floor_id]
	ceiling = b.pieces[ceiling_id]
	check(wall.data.get("paint") == 4 and not wall.data.has("paint_trim") and RoomFinishes.on_face(wall, 1).x == _grade(wall, 1)
		and RoomFinishes.on_face(floor, 0).x > 0 and RoomFinishes.on_face(ceiling, 1).x > 0,
		"world save keeps paper and old whole-piece paint")
	var pick := RoomHands.chosen(0)
	Save.store(false)
	Save.room_finishes.clear()
	Save.load_file()
	check(RoomHands.chosen(0) == pick and Save.profile().room_finishes.has("0"), "roller choices reload from the player save and profile")
	await _furniture()


func _aim(from: Vector3, to: Vector3) -> void:
	me().teleport(from)
	face(to)
	await wait(0.31)


func _furniture() -> void:
	me().hold("rod")
	var cells: Array[Vector3i] = []
	for i in 5:
		cells.append(Vector3i(1, 0, -16 + i))
	for c in cells:
		_put_piece("floor", c)
		_put_piece("floor", c + Vector3i.RIGHT)
		_put_piece("wall", c, 2)
	var normal := _put_piece("window", cells[0], 3)
	var round_window := _put_piece("round_window", cells[1], 0)
	var glass := _put_piece("glass_wall", cells[2], 0)
	var roof := _put_piece("roof", cells[4] + Vector3i.UP)
	stock({"plank": 92, "fibre": 45, "rope": 5, "glass": 7, "copper": 6, "gear": 1, "wood": 1, "paper_roll": 8, "daisy": 4, "bluebell": 4})
	var built := 0
	var seat: Base.Piece
	var cushion: Base.Piece
	var frame: Base.Piece
	var lamp: Base.Piece
	var rack: Base.Piece
	var shelf: Base.Piece
	for kind: String in RoomFurniture.PIECES:
		var at := Pieces.center(cells[3] + Vector3i.RIGHT)
		var yaw := 0.0
		if kind == "cushion_table":
			at = Pieces.center(cells[4] + Vector3i.RIGHT)
		if kind == Keepsakes.KIND:
			at = Pieces.center(cells[1] + Vector3i.RIGHT)
		if RoomFurniture.mounted(kind):
			var mount := b.piece_in(Base.edge_key(cells[0], 2))
			var local := Vector3(-0.8, 1.6, 0.085)
			match kind:
				"picture_medium": local.x = 0.33
				"picture_large":
					mount = b.piece_in(Base.edge_key(cells[2], 2))
					local.x = 0.0
				"round_mirror":
					mount = b.piece_in(Base.edge_key(cells[3], 2))
					local.x = -0.65
				"coat_rack":
					mount = b.piece_in(Base.edge_key(cells[3], 2))
					local.x = 0.59
				"wall_plant":
					mount = b.piece_in(Base.edge_key(cells[4], 2))
					local.x = -0.84
				"book_ledge":
					mount = b.piece_in(Base.edge_key(cells[4], 2))
					local.x = 1.0
				CosyCorner.CLOCK:
					mount = b.piece_in(Base.edge_key(cells[4], 2))
					local.x = 0.0
				CosyCorner.WREATH:
					mount = b.piece_in(Base.edge_key(cells[1], 2))
					local.x = 0.0
				"long_curtains": mount = glass
				"window_seat": mount = round_window
				"paper_lamp":
					mount = roof
					local = Vector3(0, 0.98, 0)
			var target := mount.node.to_global(local)
			var direction := mount.node.basis.z * (-1.0 if mount in [round_window, glass] else 1.0)
			var eye := target + (Vector3.DOWN if kind == "paper_lamp" else direction)
			var hit := {"position": target, "normal": Vector3.DOWN if kind == "paper_lamp" else direction, "collider": mount.node.get_child(0)}
			var fit := RoomFurniture.aim(b, kind, hit, eye)
			if fit.is_empty():
				check(false, "%s has a mounting spot" % kind)
				continue
			at = fit[0]
			yaw = fit[1]
			if kind == "window_seat":
				var alternate := RoomFurniture.aim(b, kind, {"position": normal.node.global_position + Vector3.UP,
					"normal": Vector3.BACK, "collider": normal.node.get_child(0)}, normal.node.global_position + Vector3.BACK)
				check(not alternate.is_empty() and b.why_not(kind, Vector3i.ZERO, 0, alternate[0], alternate[1]).is_empty(), "window seat also fits below a rectangular window")
		me().teleport(Vector3(at.x, Pieces.DATUM + 0.05, at.z) + Vector3(0.27, 0, 1.08))
		var p := await stand(kind, at, yaw)
		await wait(0.17)
		if p == null or p.kind != kind:
			check(false, "built %s" % kind)
			continue
		built += int(p.node.find_children("*", "CollisionShape3D", true, false).size() > 0 and Pieces.sample(kind).get_surface_count() == 1)
		match kind:
			"window_seat": seat = p
			"cushion_table": cushion = p
			"picture_large": frame = p
			"paper_lamp": lamp = p
			"coat_rack": rack = p
			Keepsakes.KIND: shelf = p
	check(built == RoomFurniture.PIECES.size(), "built all %d furnishings with meshes and colliders" % built)
	if seat != null:
		var front := Basis(Vector3.UP, seat.yaw).z
		await _aim(seat.pos + front * 1.35 + Vector3.UP * 0.05, seat.pos + Vector3.UP * 0.33)
		await tap("interact")
		check(me().sitting, "sat on the window seat with E")
		await tap("interact")
		check(not me().sitting and me().global_position.distance_to(seat.pos) > 0.65, "stood up into the room")
		check(b.why_keep(round_window.id).contains("seat"), "the seat keeps its window in place")
	if cushion != null:
		await _aim(cushion.pos + Vector3(0, 0.05, 1.38), cushion.pos + Vector3(0, 0.16, 0.63))
		await tap("interact")
		check(me().sitting, "sat on a table cushion with E")
		await tap("interact")
	if frame != null:
		await _aim(Vector3(frame.pos.x + 1.55, Pieces.DATUM + 0.05, frame.pos.z), frame.pos + Vector3.UP * 0.46)
		await tap("interact")
		check(frame.data.get("picture", 0) == 1, "E changes the picture")
	if rack != null:
		await _aim(Vector3(rack.pos.x + 1.55, Pieces.DATUM + 0.05, rack.pos.z), rack.pos + Vector3.UP * 0.63)
		await tap("interact")
		check(not rack.data.get("rack_clothes", []).is_empty() and rack.parts.clothes.mesh != null, "the coat rack copies the player's clothes")
	if lamp != null:
		await _aim(Vector3(lamp.pos.x, Pieces.DATUM + 0.05, lamp.pos.z + 1.03), lamp.pos + Vector3.UP * 0.24)
		await tap("interact")
		check(not lamp.data.get("on", true) and not lamp.parts.light.visible, "E puts out the paper lamp")
	var door := _put_piece("door", cells[4], 1, {"paint": 4})
	Save.give({"brush": 1})
	me().hold("brush")
	me().hands.paint = "daisy"
	me().hands.room.brush_trim = true
	var daisies := Save.count("daisy")
	await _aim(door.node.global_position + Vector3(-0.86, 0.05, -1.10), door.node.global_position + Vector3(-0.86, 1.26, -0.075))
	await tap("reel")
	check(door.data.get("paint") == 4 and door.data.get("paint_trim") == 0 and Save.count("daisy") == daisies - 1,
		"a second colour paints just the door trim and preserves its old main colour")
	if shelf != null:
		await _keepsakes(shelf)
	await _cosy()


func _keepsakes(shelf: Base.Piece) -> void:
	stock({"tomato": 2, "sea_glass_rose": 1, "plank": 4})
	me().hold("rod")
	var front := Basis(Vector3.UP, shelf.yaw).z
	var stand_at := Vector3(shelf.pos.x, Pieces.DATUM + 0.05, shelf.pos.z) + front * 1.45
	var plate := shelf.node.to_global(Keepsakes.SPOTS[2] + Vector3.UP * 0.12)
	await _aim(stand_at, plate)
	check(me().hands.prompt == "LMB  Show your rose sea glass    RMB  Something else",
		"an empty plate offers a find from the pack, not planks (%s)" % me().hands.prompt.replace("\n", " / "))
	me().hold_item("tomato")
	await _aim(stand_at, plate)
	check(me().hands.prompt.begins_with("LMB  Show your tomato"), "what's in your paw comes first")
	await tap("pick_piece")
	await wait(0.1)
	check(me().hands.prompt.begins_with("LMB  Show your rose sea glass"), "right click offers something else")
	await tap("pick_piece")
	await wait(0.1)
	await tap("reel")
	check(await until(func() -> bool: return Keepsakes.items(shelf.data)[2] == "tomato", 3.0) and Save.count("tomato") == 1,
		"a click puts the tomato on the plate you look at, and nobody eats it")
	check(shelf.parts.keepsakes[2].mesh != null and shelf.parts.keepsakes[3].mesh == null, "the tomato stands on its plate")
	check(Cosy.given(Keepsakes.KIND, shelf.data) == ["keepsake"], "a shelf with something on it is a keepsake")
	check(b.why_keep(shelf.id) == "Take the keepsakes off first", "the shelf stays up while something stands on it")
	await wait(0.2)
	b.room_requests.send(b, shelf.id, "room_keep", {"point": me().hands._piece_hit.position, "side": 2, "item": "sea_glass_rose"}, {"sea_glass_rose": 1})
	await wait(0.4)
	check(Save.count("sea_glass_rose") == 1 and Keepsakes.items(shelf.data)[2] == "tomato", "a taken plate gives the sea glass back")
	await _aim(stand_at, plate)
	check(me().hands.prompt == "E  Take the tomato", "a full plate offers to take it back")
	await tap("interact")
	check(await until(func() -> bool: return Keepsakes.count(shelf.data) == 0, 3.0) and Save.count("tomato") == 2, "E takes it back into the pack")
	await wait(0.2)
	b.room_requests.send(b, shelf.id, "room_unkeep", {"point": me().hands._piece_hit.position, "side": 2, "item": "tomato"}, {})
	await wait(0.4)
	check(Save.count("tomato") == 2, "taking from an empty plate gives nothing")
	check(Pieces.LIST[Keepsakes.KIND].has("about") and Pieces.LIST["sofa"].about != "" and Pieces.LIST["bed"].about.contains("cosy"),
		"home pieces say what they are for")
	check(not Cabin.allowed(Keepsakes.KIND).is_empty(), "the keepsake shelf stays ashore")
	check(Cosy.clock_words(0.0) == "Six o'clock in the morning" and Cosy.clock_words(0.25) == "Noon"
		and Cosy.clock_words(13.25 / 24.0) == "Quarter past seven in the evening", "the tall clock says the time in words")


## A little room grows cosier with each comfort, and a night in it brings a dream.
func _cosy() -> void:
	var c := Vector3i(7, 0, -16)
	_put_piece("floor", c)
	var walls: Array[Base.Piece] = []
	for d in 3:
		walls.append(_put_piece("wall", c, d))
	_put_piece("door", c, 3)
	var mid := Pieces.center(c)
	var bed := _put_piece("bed", Vector3i.ZERO, 0, {}, mid + Vector3(-0.6, 0, -0.3), 0.0)
	var open := Cosy.of_bed(b, bed)
	check(not open.room and Cosy.line(open) == "Walls and a roof around the bed make it cosy", "a bed under the sky isn't cosy yet")
	_put_piece("roof", c + Vector3i.UP)
	Cosy.forget()
	var bare := Cosy.of_bed(b, bed)
	check(bare.room and Cosy.count(bare) == 0 and Cosy.line(bare) == "Cosy 0 of 8. It wants a lamp", "a bare room asks for a lamp first")
	stock({"plank": 20, "stone": 8, "copper": 4})
	Save.give({"hammer": 1})
	me().hold("hammer")
	me().hands.builder.choose("kitchen")
	await _aim(mid + Vector3(-0.2, 0.05, 0.4), mid + Vector3(1.05, -0.02, 0.55))
	var snapped: float = Pieces.CELL * 0.5 - WallSnap.GAP - Pieces.LIST["kitchen"].size.z * 0.5
	check(is_equal_approx(me().hands.builder._pos.x, mid.x + snapped) and is_equal_approx(me().hands.builder._yaw, -PI * 0.5) and me().hands.builder.why.is_empty(),
		"aiming near a wall stands the counter with its back flush to it (%v, %.2f, %s)" % [me().hands.builder._pos - mid, me().hands.builder._yaw, me().hands.builder.why])
	await tap("reel")
	await wait(0.2)
	var counter: Base.Piece = b.pieces.values()[-1]
	check(counter.kind == "kitchen" and is_equal_approx(counter.pos.x, mid.x + snapped), "the counter went where the ghost showed")
	var back := WallSnap.site(b, "sofa", mid + Vector3(0.2, 0, 1.2), mid.y, 0)
	var turned := WallSnap.site(b, "sofa", mid + Vector3(0.2, 0, 1.2), mid.y, 1)
	check(absf(angle_difference(back[1], PI)) < 0.001 and is_equal_approx(back[0].z, mid.z + Pieces.CELL * 0.5 - WallSnap.GAP - 0.5)
		and absf(angle_difference(turned[1], PI * 1.5)) < 0.001 and is_equal_approx(turned[0].z, mid.z + Pieces.CELL * 0.5 - WallSnap.GAP - 1.04),
		"a sofa turns its back to the nearest wall, and R stands it along the wall")
	var chair := WallSnap.site(b, "rocking_chair", mid + Vector3(0.2, 0, 1.2), mid.y, 0)
	check(absf(angle_difference(chair[1], 0.0)) < 0.001, "a carved chair, which faces its -Z, also ends up with its back to the wall")
	check(WallSnap.site(b, "sofa", mid + Vector3(0.1, 0, 0.1), mid.y, 0).is_empty() and not WallSnap.fits("stool") and not WallSnap.fits("pot"),
		"the middle of the room, stools and small things keep free placement")
	me().hands.builder.choose("")
	me().hold("rod")
	var things := {"lamp": Vector3(1.0, 0, -1.0), "chair": Vector3(0.9, 0, 0.6), "table": Vector3(0.2, 0, 0.9),
		"fireplace": Vector3(-1.0, 0, 0.9), "rug": Vector3(0.2, 0, -0.2), "pot": Vector3(1.1, 0, 1.1), "plush": Vector3(0.6, 0, -1.1)}
	for kind: String in things:
		_put_piece(kind, Vector3i.ZERO, 0, {}, mid + things[kind], 0.0)
	_coat(walls[1], 0, 3)
	_coat(walls[1], 1, 3)
	Cosy.forget()
	var full := Cosy.of_bed(b, bed)
	check(Cosy.count(full) == 8 and Cosy.line(full) == "Cosy 8 of 8. Good for the best dreams", "eight comforts make it fully cosy: %s" % [full.have.keys()])
	me().hold("rod")
	await _aim(mid + Vector3(0.9, 0.05, -0.5), bed.pos + Vector3.UP * 0.4)
	check(me().hands.prompt.contains("\nCosy 8 of 8"), "looking at the bed says how cosy the room is")
	Save.buffs.erase(Cosy.BUFF)
	me().asleep = true
	me().bed_id = bed.id
	me().teleport(bed.pos + Vector3.UP * 0.5)
	b.woke_up.emit()
	check(not me().asleep and is_equal_approx(float(Save.buffs.get(Cosy.BUFF, 0.0)), Cosy.lasts(8.0)) and Cosy.pace() < 1.0,
		"a night in a cosy room keeps you cosy the next day")
	var food := Save.food
	await wait(1.0)
	check(food - Save.food < 100.0 / 1500.0 * Rules.much("hunger") * 0.75, "you get hungry slower while cosy")
	var hud: Hud = main.hud
	check(hud._note.text.contains("\nCosy 8 of 8, what you eat lasts half again as long") and hud._note.text.contains("You dreamed"), "and the morning says what you dreamed and what it's good for: %s" % hud._note.text)
	var seen := {}
	var twice := false
	var before := ""
	for i in 300:
		var dream := Dreams.pick({"have": {"green": true, "light": true}, "pod": i >= 150})
		twice = twice or dream == before
		before = dream
		seen[dream] = true
	check(seen.size() == 9 and not twice and not seen.has(Dreams.OF.fire[0]), "dreams are about what stands in the room, and never the same twice running (%d)" % seen.size())
	var stew := Panels.describe("fish_stew")
	check(stew.contains("for 6 min (cosy)"), "food says how long it lasts now: %s" % stew)
	Save.buffs.erase("full")
	Save.feed("fish_stew")
	var longer: float = Save.buffs.full
	Save.buffs.erase("full")
	var kept: float = Save.buffs[Cosy.BUFF]
	Save.buffs.erase(Cosy.BUFF)
	Save.feed("fish_stew")
	check(is_equal_approx(longer, Save.buffs.full * 1.5) and Panels.describe("fish_stew").contains("for 4 min:"), "a stew lasts half again as long when you're cosy (%.0f against %.0f s)" % [longer, Save.buffs.full])
	Save.buffs[Cosy.BUFF] = kept
	Save.buffs.erase("full")
	Save.buffs.erase(Cosy.BUFF)
	b.woke_up.emit()
	check(not Save.buffs.has(Cosy.BUFF), "waking up without having slept gives nothing")


func _host() -> void:
	var error := Net.host({"port": coop_port(PORT)})
	check(error.is_empty(), "opened the co-op room")
	if not error.is_empty():
		return
	open_test_ideas()
	world.lurker.set_physics_process(false)
	await wait(0.35)
	var fixtures := _fixture()
	_coat(fixtures[0], 0, 17)
	var window := _put_piece("window", SITE, 2)
	var seat_at := window.node.global_position + Vector3.RIGHT * RoomFurniture._wall_offset("window_seat", "window")
	_put_piece("window_seat", Vector3i.ZERO, 0, {"mounted_on": window.id}, seat_at, PI * 0.5)
	var shelf := _put_piece(Keepsakes.KIND, Vector3i.ZERO, 0, {}, Pieces.center(SITE + Vector3i(-1, 0, 0)), 0.0)
	b._measure()
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "guest joined")
	var wall := fixtures[1]
	await until(func() -> bool:
		return RoomFinishes.on_face(wall, 1).x > 0 and RoomFinishes.on_face(wall, 0).x > 0, 15.0)
	check(RoomFinishes.pattern(RoomFinishes.on_face(wall, 1).x) == 11 and RoomFinishes.pattern(RoomFinishes.on_face(wall, 0).x) == 5,
		"the host sees both patterns put up by the guest")
	world.save_world()
	await until(func() -> bool: return RoomFinishes.on_face(wall, 0).x == 0, 10.0)
	check(RoomFinishes.on_face(wall, 0).x == 0 and RoomFinishes.on_face(wall, 1).x > 0, "the host sees only the outside peeled")
	var seated := await until(func() -> bool:
		for guest: Player in world.players.values():
			if not guest.local and guest.sitting and guest.global_position.distance_to(seat_at) < 1.0:
				return true
		return false, 8.0)
	check(seated, "the host sees the guest seated at the window")
	check(await until(func() -> bool: return Keepsakes.items(shelf.data)[0] == "sea_glass_rose", 12.0), "the host sees the guest's sea glass on the keepsake shelf")
	check(await until(func() -> bool: return Keepsakes.count(shelf.data) == 0, 8.0), "and sees it taken back")
	await until(func() -> bool: return world.players.size() == 1, 12.0)


func _guest() -> void:
	# On a busy computer the host may open later than we knock: knock again, as a player would.
	var error := ""
	for tries in 6:
		await wait(1.6)
		error = Net.join("127.0.0.1:%d" % coop_port(PORT))
		if await until(func() -> bool: return Net.active, 7.0):
			break
	check(error.is_empty() and Net.active, "connected to the co-op room")
	if not error.is_empty() or not Net.active:
		return
	var ready := await until(func() -> bool: return Net.active and me() != null and b.pieces.has(COOP_WALL), 15.0)
	check(ready, "received the room and its old paint")
	if not ready:
		return
	var wall: Base.Piece = b.pieces[COOP_WALL]
	var floor: Base.Piece = b.pieces[1]
	check(RoomFinishes.pattern(RoomFinishes.on_face(floor, 0).x) == 17 and b.room_surfaces._places.has(Vector2i(floor.id, 0)),
		"a joining guest sees the installed floor finish")
	var at := Pieces.center(SITE)
	var wall_at := wall.node.global_position
	stock({"paper_roll": 4})
	Save.give({"paper_roller": 1})
	me().hold("paper_roller")
	RoomHands.choose(0, _grade(wall, 11))
	await _aim(at + Vector3(-0.45, 0.05, 0.52), wall_at + Vector3(-0.38, 1.12, 0.08))
	var point: Vector3 = me().hands._piece_hit.get("position", wall_at)
	var data := {"point": point, "side": 1, "finish": _grade(wall, 11), "before": Vector2i.ZERO}
	await tap("reel")
	check(await until(func() -> bool: return RoomFinishes.on_face(wall, 1).x == data.finish, 3.0) and Save.count("paper_roll") == 3,
		"left click puts paper up on the host and uses one roll")
	await wait(0.25)
	var replay := data.duplicate()
	replay["finish"] = _grade(wall, 12)
	replay["before"] = RoomFinishes.on_face(wall, 1)
	b.room_requests.send(b, wall.id, "paper_finish", replay, RoomFinishes.ROLL)
	var changed := await until(func() -> bool: return RoomFinishes.on_face(wall, 1).x == replay.finish and Save.count("paper_roll") == 3, 3.0)
	b._request_use.rpc_id(1, wall.id, "paper_finish", replay)
	await wait(0.30)
	check(changed and Save.count("paper_roll") == 3, "redecorating returns the old roll and a replay adds nothing")
	replay = data.duplicate()
	replay["finish"] = _grade(wall, 11)
	replay["before"] = RoomFinishes.on_face(wall, 1)
	b.room_requests.send(b, wall.id, "paper_finish", replay, RoomFinishes.ROLL)
	await until(func() -> bool: return RoomFinishes.on_face(wall, 1).x == data.finish, 3.0)
	await wait(0.25)
	b.room_requests.send(b, wall.id, "paper_finish", data.duplicate(), RoomFinishes.ROLL)
	await wait(0.45)
	check(Save.count("paper_roll") == 3 and RoomFinishes.on_face(wall, 1).x == data.finish, "a repeated change returns the held roll")
	data["before"] = RoomFinishes.on_face(wall, 1)
	data["finish"] = 2147483647
	b.room_requests.send(b, wall.id, "paper_finish", data.duplicate(), RoomFinishes.ROLL)
	await wait(0.40)
	check(Save.count("paper_roll") == 3, "an invalid pattern returns the held roll")
	data["finish"] = _grade(wall, 6)
	data["side"] = 0
	b.room_requests.send(b, wall.id, "paper_finish", data.duplicate(), RoomFinishes.ROLL)
	await wait(0.40)
	check(Save.count("paper_roll") == 3 and RoomFinishes.on_face(wall, 0).x == 0, "cannot apply from the other side of the wall")
	data["side"] = 1
	me().teleport(at + Vector3(0, 0.05, 11.0))
	await wait(0.50)
	b.room_requests.send(b, wall.id, "paper_finish", data.duplicate(), RoomFinishes.ROLL)
	await wait(0.40)
	check(Save.count("paper_roll") == 3 and RoomFinishes.on_face(wall, 1).x != data.finish, "an out-of-reach request returns the held roll")

	RoomHands.choose(0, _grade(wall, 5))
	await _aim(at + Vector3(-0.38, 0.05, -2.53), wall_at + Vector3(-0.32, 1.12, -0.08))
	await tap("reel")
	check(await until(func() -> bool: return RoomFinishes.on_face(wall, 0).x == _grade(wall, 5), 3.0), "the other side can be papered from outside")
	await wait(1.2)
	await tap("take_down")
	await tap("take_down")
	check(await until(func() -> bool: return RoomFinishes.on_face(wall, 0).x == 0 and Save.count("paper_roll") == 3, 3.0),
		"the guest gets one roll back when peeling")

	var seat: Base.Piece = b.pieces.get(COOP_SEAT)
	if seat == null:
		check(false, "the guest has the window seat")
		return
	var front := Basis(Vector3.UP, seat.yaw).z
	await _aim(seat.pos + front * 1.37 + Vector3.UP * 0.05, seat.pos + Vector3.UP * 0.34)
	await tap("interact")
	check(me().sitting, "the guest can sit on the shared window seat")
	await wait(0.9)
	await tap("interact")
	await _guest_keepsakes()


func _guest_keepsakes() -> void:
	var shelf: Base.Piece = null
	for p: Base.Piece in b.pieces.values():
		if p.kind == Keepsakes.KIND:
			shelf = p
	if shelf == null:
		check(false, "the guest has the keepsake shelf")
		return
	stock({"sea_glass_rose": 1})
	me().hold("rod")
	var plate := shelf.node.to_global(Keepsakes.SPOTS[0] + Vector3.UP * 0.12)
	var stand_at := shelf.pos + Basis(Vector3.UP, shelf.yaw).z * 1.45 + Vector3.UP * 0.05
	await _aim(stand_at, plate)
	await tap("interact")
	check(await until(func() -> bool: return Keepsakes.items(shelf.data)[0] == "sea_glass_rose", 4.0) and Save.count("sea_glass_rose") == 0,
		"the guest puts sea glass on the host's shelf")
	await wait(0.4)
	await _aim(stand_at, plate)
	await tap("interact")
	check(await until(func() -> bool: return Keepsakes.count(shelf.data) == 0 and Save.count("sea_glass_rose") == 1, 4.0), "and takes it back")
	await wait(0.4)
	b.room_requests.send(b, shelf.id, "room_unkeep", {"point": plate, "side": 0, "item": "sea_glass_rose"}, {})
	await wait(0.5)
	check(Save.count("sea_glass_rose") == 1, "asking for it again gives nothing more")
	b.room_requests.send(b, shelf.id, "room_keep", {"point": plate, "side": 5, "item": "sea_glass_rose"}, {"sea_glass_rose": 1})
	await wait(0.5)
	check(Save.count("sea_glass_rose") == 1 and Keepsakes.count(shelf.data) == 0, "a plate you aren't looking at hands the sea glass back")
