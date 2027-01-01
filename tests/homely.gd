extends "res://tests/base.gd"
## House and garden pieces through the normal build, use and save paths.

const BAY := Vector3i(1, 0, -18)
const SEAT_SITE := Vector3(3, Pieces.DATUM, -45)
const COOP_FIRE := Vector3(0, Pieces.DATUM, -47)
const COOP_HAMMOCK := Vector3(0, Pieces.DATUM, -50)
const PORT := 24867
var _checked := {}


func _ready() -> void:
	await start()
	b = world.base
	var args := OS.get_cmdline_user_args()
	if "--role=host" in args or "--role=guest" in args:
		if "--role=host" in args:
			await _host()
		else:
			await _guest()
		Net.leave()
		await get_tree().process_frame
		finish()
		return
	Net.play_solo()
	open_test_ideas()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	Save.tools = ["rod", "hammer", "big_pack"]
	await _deck()
	await _structure()
	await _furniture()
	await _switches()
	check(_checked.size() == Homely.NEW.size(), "all %d pieces built, have a model and a solid shape, and refund their full cost" % _checked.size())
	Net.leave()
	await get_tree().process_frame
	finish()


func _deck() -> void:
	stock({"plank": 190})
	var good := true
	for x in [1, 2, 3]:
		for z in range(-19, -13):
			good = await put("floor", Vector3i(x, 0, z)) == "" and good
	check(good, "built a deck beside the pier for the house and garden")


func _structure() -> void:
	var cantilever := Vector3i(0, 0, -21)
	stock({"plank": 20, "glass": 20, "copper": 8})
	var start_glass := await _grid("glass_floor", cantilever)
	var ordinary := await _grid("floor", cantilever + Vector3i(0, 0, -1))
	var tip := await _grid("glass_floor", cantilever + Vector3i(0, 0, -2))
	if start_glass == null or ordinary == null or tip == null:
		return
	check(b.why_keep(start_glass.id).contains("holds") and b.why_keep(ordinary.id).contains("holds"), "wood and glass floors carry each other")
	check(b.why_not("glass_floor", cantilever + Vector3i(0, 0, -3), 0) == b.why_not("floor", cantilever + Vector3i(0, 0, -3), 0) and b.why_not("glass_floor", cantilever + Vector3i(0, 0, -3), 0) != "", "glass and wood floors have the same reach")
	me().teleport(Pieces.center(tip.cell) + Vector3.UP * 0.24)
	await wait(0.55)
	check(me().is_on_floor() and absf(me().global_position.y - Pieces.DATUM) < 0.09, "stood on the glass floor")
	await _remove_piece(tip)
	await _remove_piece(ordinary)
	await _remove_piece(start_glass)

	stock({"plank": 38, "glass": 19, "copper": 5})
	var round_window := await _grid("round_window", BAY, 3)
	var glass_wall := await _grid("glass_wall", BAY, 0)
	var half_wall := await _grid("half_wall", BAY + Vector3i(0, 0, 1), 0)
	var glass_roof := await _grid("skylight", BAY + Vector3i.UP)
	var plain_roof := await _grid("roof", BAY + Vector3i.UP + Vector3i.RIGHT)
	if glass_roof != null and plain_roof != null:
		var glass_frame: MeshInstance3D = glass_roof.node.get_child(1)
		var wood_skin: MeshInstance3D = plain_roof.node.get_child(1)
		check(absf(glass_frame.mesh.get_aabb().end.x - 1.56) < 0.09 and absf(wood_skin.mesh.get_aabb().position.x + 1.5) < 0.03, "roof frames meet their glass and wood neighbours")
		check(b.under_sky(Pieces.center(BAY)) and not b.under_sky(Pieces.center(BAY + Vector3i.RIGHT)), "skylights let sunlight through")
		check(glass_wall != null and b.strength.has(Base.slot_key("glass_wall", BAY, 0)), "glass wall links deck and roof supports")
	if plain_roof != null:
		await _remove_piece(plain_roof)
	var west := await _grid("wall", BAY, 2)
	var south := await _grid("wall", BAY, 1)
	if glass_roof != null and west != null and south != null:
		check(world.wind_sheltered(Pieces.center(BAY) + Vector3.UP) and b.under_sky(Pieces.center(BAY)), "glass walls and a skylight shelter a room while sunlight gets through")
	for wall: Base.Piece in [west, south]:
		if wall != null:
			await _remove_piece(wall)
	if half_wall != null:
		await _put_on_top(half_wall, half_wall.node.global_position + Vector3.UP * 1.06)
	for p: Base.Piece in [glass_roof, round_window, glass_wall, half_wall]:
		if p != null:
			await _remove_piece(p)

	var cell := cantilever
	stock({"plank": 24, "glass": 16, "copper": 6})
	var approach := await _grid("floor", cell)
	var ramp := await _grid("ramp", cell, 3)
	var upper := await _grid("glass_floor", cell + Vector3i.UP + Vector3i(0, 0, -1))
	if ramp != null and upper != null:
		check(b.why_keep(ramp.id).contains("holds") and not b.why_not("glass_floor", cell + Vector3i.UP, 0).is_empty(), "ramp carries the landing and keeps stair headroom")
		me().teleport(Pieces.center(cell) + Vector3(0, 0.06, 1.19))
		await wait(0.3)
		var climbed := await walk_to(Pieces.center(cell) + Vector3(0, Pieces.LEVEL, -2.19), 4.0)
		check(climbed and me().global_position.y > Pieces.DATUM + 2.3, "walked up the ramp and onto glass")
		await _remove_piece(upper)
		await _remove_piece(ramp)
	if approach != null:
		await _remove_piece(approach)


func _furniture() -> void:
	for kind: String in Homely.NEW:
		if Pieces.LIST[kind].slot != "free" or kind in ["fireplace", "wall_lantern"]:
			continue
		stock(Pieces.cost_of(kind, 0))
		var p := await _free(kind)
		if p == null:
			continue
		if kind in Homely.SEAT_IN:
			await _try_seat(p)
		if kind in ["kitchen", "wall_shelf"]:
			var x := 0.34 if kind == "kitchen" else 0.0
			await _put_on_top(p, Vector3(p.pos.x + x, Base.top_of(p), p.pos.z))
		await _remove_piece(p)


func _switches() -> void:
	stock({"plank": 12, "copper": 5, "stone": 16, "glass": 4, "wood": 3})
	var gate := await _grid("gate", BAY, 2)
	var fire := await _free("fireplace")
	if gate == null or fire == null:
		return
	var gate_at := gate.node.global_position
	me().teleport(gate_at + Vector3(0, 0.06, -12.0))
	b.ask(gate.id, "toggle")
	b.ask(fire.id, "toggle")
	check(not gate.data.get("open", false) and not fire.data.get("on", false), "the host refuses a switch from out of reach")
	me().teleport(gate_at + Vector3(-1.1, 0.04, 0))
	await wait(0.15)
	face(gate_at + Vector3.UP * 0.63)
	await tap("interact")
	await wait(0.46)
	check(gate.data.get("open", false) and absf(gate.parts.leaf.rotation.y) > 1.5, "E opens the gate and swings its solid leaf aside")
	var walked := await walk_to(gate_at + Vector3(1.2, 0, 0), 2.0)
	check(walked, "walked through the open gate")
	me().teleport(fire.pos + Vector3(0, 0.04, 1.78))
	await wait(0.18)
	face(fire.pos + Vector3(0.0, 1.21, 0.39))
	await tap("interact")
	check(fire.data.get("on", false) and fire.parts.fire.visible, "E lights the fireplace")

	var gate_id := gate.id
	var fire_id := fire.id
	world.save_world()
	b.reset()
	world.load_world()
	await wait(0.15)
	gate = b.pieces.get(gate_id)
	fire = b.pieces.get(fire_id)
	check(gate != null and gate.data.get("open", false) and absf(gate.parts.leaf.rotation.y) > 1.5, "open gate survives writing and loading a world")
	check(fire != null and fire.data.get("on", false) and fire.parts.fire.visible, "lit fireplace survives writing and loading a world")
	if gate == null or fire == null:
		return
	face(fire.pos + Vector3(0, 1.21, 0.39))
	await tap("interact")
	check(not fire.data.get("on", false) and not fire.parts.fire.visible, "E puts the restored fireplace out")
	await _remove_piece(fire)
	me().teleport(gate_at + Vector3(-1.2, 0.05, 0))
	await wait(0.2)
	var latch: Vector3 = gate.parts.leaf.to_global(Vector3(1.0, 0.62, 0))
	face(latch)
	await tap("interact")
	await wait(0.46)
	check(not gate.data.get("open", false) and absf(gate.parts.leaf.rotation.y) < 0.05, "E closes the restored gate")
	await _remove_piece(gate)
	var lantern := await _free("wall_lantern")
	if lantern != null:
		await _remove_piece(lantern)


func _try_seat(p: Base.Piece) -> void:
	var front := p.pos + Vector3(0, 0.09, 1.84)
	me().teleport(front)
	await wait(0.19)
	face(p.pos + Vector3(0, float(Pieces.LIST[p.kind].seat) - 0.05, 0.12))
	await tap("interact")
	check(me().sitting, "%s seats with E" % Pieces.LIST[p.kind].name)
	if p.kind == "hammock":
		check(me().in_hammock(), "the rider lies down in the hammock")
	var seated := me().global_position
	await wait(0.47)
	if p.kind == "porch_swing":
		check(seated.distance_to(me().global_position) > 0.015, "the rider moves with the swing")
	if me().sitting:
		await tap("interact")
		await wait(0.35)
	check(not me().sitting and me().is_on_floor() and me().global_position.distance_to(p.pos) > 0.76, "stood clear of the %s" % Pieces.LIST[p.kind].name.to_lower())


func _put_on_top(p: Base.Piece, at: Vector3) -> void:
	Save.give({"candle": 1})
	me().teleport(p.node.global_position + Vector3(0, 0.06, 1.14))
	await wait(0.15)
	var small := await stand("candle", at)
	check(small != null and b.table_at(at) == p and b.why_keep(p.id).contains("standing"), "the %s holds a candlestick" % Pieces.LIST[p.kind].name.to_lower())
	if small != null:
		await _remove_piece(small)


func _grid(kind: String, cell: Vector3i, dir := 0) -> Base.Piece:
	var at := Pieces.center(cell)
	me().teleport(at + Vector3(0, -cell.y * Pieces.LEVEL + 0.12, 0.9))
	var before := b.pieces.size()
	var why := await put(kind, cell, dir)
	var p := b.piece_in(Base.slot_key(kind, cell, dir))
	if why != "" or b.pieces.size() != before + 1 or p == null or p.kind != kind:
		check(false, "built %s at %v, %s" % [kind, cell, why])
		return null
	return p


func _free(kind: String) -> Base.Piece:
	me().teleport(SEAT_SITE + Vector3(0, 0.05, 1.85))
	var before := b.pieces.size()
	var p := await stand(kind, SEAT_SITE)
	if p == null or p.kind != kind or b.pieces.size() != before + 1:
		check(false, "built %s" % kind)
		return null
	return p


func _remove_piece(p: Base.Piece) -> void:
	var has_solid := not p.node.find_children("*", "CollisionShape3D", true, false).is_empty()
	var has_model := Pieces.sample(p.kind).get_surface_count() == 1
	var expected := Save.pack.duplicate()
	if Controls.block() and PieceItems.fits(p.kind):            # there the piece itself comes back
		var whole := PieceItems.id(PieceItems.one_of(p.kind))
		expected[whole] = expected.get(whole, 0) + 1
	else:
		for item in Pieces.LIST[p.kind].cost:
			expected[item] = expected.get(item, 0) + Pieces.LIST[p.kind].cost[item]
	me().teleport(p.node.global_position + Vector3(0, 0.13, 1.8))
	var why := b.take_down(p.id)
	await get_tree().physics_frame
	if why.is_empty() and not b.pieces.has(p.id) and Save.pack == expected and has_solid and has_model:
		if p.kind in Homely.NEW:
			_checked[p.kind] = true
	else:
		check(false, "took down %s and got %s back, %s" % [p.kind, Pieces.LIST[p.kind].cost, why])


func _host() -> void:
	var opened := Net.host({"port": coop_port(PORT)})
	check(opened.is_empty(), "opened the co-op world")
	if not opened.is_empty():
		return
	open_test_ideas()
	world.lurker.set_physics_process(false)
	var joined := await until(func() -> bool: return world.players.size() == 2, 12.0)
	check(joined, "guest joined")
	if not joined:
		return
	stock({"plank": 10, "stone": 16, "copper": 5, "wood": 3, "fibre": 9, "rope": 3})
	var gate := await _grid("gate", BAY, 2)
	me().teleport(COOP_FIRE + Vector3(0, 0.1, 1.3))
	var fire := await stand("fireplace", COOP_FIRE)
	var hammock := await stand("hammock", COOP_HAMMOCK)
	me().teleport(COOP_FIRE + Vector3(2.6, 0.1, 2.6))       # out of the way of the guest, who looks at the fire next
	check(gate != null and fire != null and hammock != null, "the host built a gate, hearth and hammock")
	if gate == null or fire == null or hammock == null:
		return
	var lit := await until(func() -> bool: return fire.data.get("on", false) and gate.data.get("open", false), 14.0)
	check(lit and fire.parts.fire.visible, "the host sees both switches used by the guest")
	var reclining := await until(func() -> bool:
		for player: Player in world.players.values():
			if not player.local and player.in_hammock():
				return true
		return false, 8.0)
	check(reclining, "the host sees the guest lying in the hammock")
	me().teleport(COOP_FIRE + Vector3(0, 0.1, 1.3))
	await wait(0.4)
	b.ask(fire.id, "toggle")
	await until(func() -> bool: return world.players.size() == 1, 10.0)


func _guest() -> void:
	await wait(1.0)
	var joined := Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(joined.is_empty(), "connected to the co-op world")
	var ready := await until(func() -> bool: return Net.active and me() != null and b.pieces.size() == 3, 15.0)
	check(ready, "the guest sees all three pieces")
	if not ready:
		return
	var gate := b.piece_in(Base.edge_key(BAY, 2))
	var fire: Base.Piece
	var hammock: Base.Piece
	for p: Base.Piece in b.pieces.values():
		if p.kind == "fireplace":
			fire = p
		elif p.kind == "hammock":
			hammock = p
	if gate == null or fire == null or hammock == null:
		check(false, "found each of the three pieces")
		return
	var gate_at := gate.node.global_position
	me().teleport(gate_at + Vector3(-1.1, 0.06, 0))
	await wait(0.55)
	face(gate_at + Vector3.UP * 0.63)
	await tap("interact")
	check(await until(func() -> bool: return gate.data.get("open", false), 4.0), "the guest opens the shared gate")
	me().teleport(COOP_FIRE + Vector3(0, 0.06, 1.8))
	await wait(0.55)
	face(COOP_FIRE + Vector3(0, 1.21, 0.39))
	await tap("interact")
	check(await until(func() -> bool: return fire.data.get("on", false), 4.0), "the guest lights the shared fireplace")
	me().teleport(COOP_HAMMOCK + Vector3(0, 0.06, 1.9))
	await wait(0.3)
	face(COOP_HAMMOCK + Vector3(0, 0.64, 0.13))
	await tap("interact")
	check(me().in_hammock(), "the guest can lie down")
	check(await until(func() -> bool: return not fire.data.get("on", false), 10.0), "the guest sees the host put out the fire")
