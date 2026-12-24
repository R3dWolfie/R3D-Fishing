extends "res://tests/base.gd"
## Decks and piers through the normal build, use and save paths: tools/test.sh deck [--coop]

const PORT := 24871
const FLOOR := Pieces.DATUM
var _said := ""


func _ready() -> void:
	await start()
	b = world.base
	b.said.connect(func(text: String) -> void: _said = text)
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
	Settings.put("show_all", true)
	await wait(0.5)
	world.lurker.set_physics_process(false)
	Save.tools = ["rod", "hammer", "brush", "big_pack"]
	if "--weigh" in args:
		_weigh()
		finish()
		return
	_words()
	_flicker()
	await _deck()
	await _new_player()
	await _every_piece()
	await _sets()
	await _walkways()
	await _water_side()
	await _posts()
	await _looks()
	await _rugs()
	await _seats()
	await _switches()
	await _rack_and_hut()
	await _rod_holder()
	await _colours()
	await _surfaces()
	await _again()
	Net.leave()
	await get_tree().process_frame
	finish()


## Triangles in every model: tools/test.sh deck --weigh
func _weigh() -> void:
	var rows := []
	for kind: String in DeckData.PIECES:
		var most := 0
		for look in DeckModels.looks(kind):
			most = maxi(most, DeckModels.mesh(kind, look).surface_get_array_len(0) / 3)
		rows.append([most, kind])
	for one: Array in [["floor, all sides open", DeckSkin.floor_mesh(15)], ["floor inside", DeckSkin.floor_mesh(0)], ["rail", DeckSkin.rail()], ["wall", DeckSkin.wall("wall")],
			["window", DeckSkin.wall("window")], ["door", DeckSkin.wall("door")], ["roof alone", DeckSkin.roof(0)], ["roof inside", DeckSkin.roof(255)], ["leg", DeckSkin.leg()],
			["12 flags", DeckModels.mesh("line_flags", 12)], ["6 lanterns", DeckModels.mesh("line_lanterns", 6)], ["14 leaves", DeckModels.mesh("line_leaves", 14)], ["rope", DeckModels.mesh("line_rope")],
			["floor before", Pieces.plain("floor")], ["rail before", Pieces.plain("rail")], ["roof before", Pieces.roof(0)], ["wall before", Pieces.plain("wall")],
			["old parasol", Homely.sample("parasol")], ["old deck chair", Homely.sample("deck_chair")], ["old sofa", Homely.sample("sofa")]]:
		rows.append([one[1].surface_get_array_len(0) / 3, one[0]])
	rows.sort_custom(func(a: Array, c: Array) -> bool: return a[0] > c[0])
	for r: Array in rows:
		print("%6d  %s" % r)


func _words() -> void:
	var font := UiKit.FONT
	var long := ""
	var bare := ""
	var shown := Pieces.LIST.keys().filter(func(k: String) -> bool: return Pieces.LIST[k].get("tab", "") == DeckData.TAB)
	for kind: String in shown + ["floor", "rail", "roof"]:
		var info: Dictionary = Pieces.LIST[kind]
		if not info.has("about"):
			bare = kind
		elif font.get_string_size(info.about, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > 840.0:
			long = kind
	check(bare.is_empty() and long.is_empty(), "everything in the tab says what it's for in one line of a small window %s%s" % [bare, long])
	check(shown.size() <= 20, "the tab is short: %d entries" % shown.size())
	var names := {}
	for kind: String in shown:
		names[Pieces.LIST[kind].name] = true
	check(names.size() == shown.size(), "no two of them share a name")
	var clash := ""
	for first: String in DeckData.FAMILIES:
		for kind: String in DeckData.FAMILIES[first]:
			if DeckData.PIECES[kind].cost != DeckData.PIECES[first].cost or DeckData.PIECES[kind].name != DeckData.PIECES[first].name or kind != first and DeckData.PIECES[kind].has("tab"):
				clash += " " + kind
	check(clash.is_empty(), "looks that share an entry share its name and its price%s" % clash)
	clash = ""
	var cards := {}
	for id: String in Ideas.LIST:
		var spot := "%s %v" % [Ideas.LIST[id].branch, Ideas.LIST[id].card]
		if cards.has(spot) and (id in DeckData.IDEAS or cards[spot] in DeckData.IDEAS):
			clash = spot
		cards[spot] = id
	check(clash.is_empty(), "the ideas have cards of their own %s" % clash)
	var free := shown.filter(func(k: String) -> bool: return Ideas.for_piece(k).is_empty())
	var cheap := free.all(func(k: String) -> bool: return Pieces.LIST[k].cost.keys().all(func(i: String) -> bool: return i in ["wood", "plank", "fibre", "rope", "stone"]))
	check(free.size() >= 11 and cheap, "%d of them need no idea, and only wood, planks, fibre, rope and stone" % free.size())


## Faces of one model that lie in the same plane, overlap and have different colours would flicker.
func _flicker() -> void:
	var bad := ""
	var all := {}
	for kind: String in DeckData.PIECES:
		if kind not in ["walkway", "landing", "deck_rug"]:
			for look in DeckModels.looks(kind) if kind != "flag_post" else 1:
				all["%s %d" % [kind, look]] = DeckModels.mesh(kind, look)
	all.merge({"walkway": DeckSkin.walkway_mesh(5), "walkway corner": DeckSkin.walkway_mesh(3), "walkway crossing": DeckSkin.walkway_mesh(15 | 240), "landing": DeckModels.mesh("landing"),
		"floor": DeckSkin.floor_mesh(15), "rail": DeckSkin.rail(), "wall": DeckSkin.wall("wall"), "window": DeckSkin.wall("window"), "door": DeckSkin.wall("door"), "roof": DeckSkin.roof(0), "stairs": DeckSkin.stairs(false)})
	for title: String in all:
		var n := _shared_planes(all[title])
		if n > 0:
			bad += " %s:%d" % [title, n]
	check(bad.is_empty(), "no faces of different colour share a plane in %d models%s" % [all.size(), bad])


func _shared_planes(mesh: ArrayMesh) -> int:
	var a := mesh.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var color: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var planes := {}
	for i in range(0, at.size(), 3):
		var n := normal[i]
		if n.y < -0.99:
			continue                  # undersides are never seen
		var key := Vector4i(roundi(n.x * 60.0), roundi(n.y * 60.0), roundi(n.z * 60.0), roundi(n.dot(at[i]) * 12000.0))      # MeshKit keeps boxes a hair apart, and that's enough
		if not planes.has(key):
			planes[key] = []
		planes[key].append(i)
	var found := 0
	for key: Vector4i in planes:
		var list: Array = planes[key]
		for x in list.size():
			for y in range(x + 1, list.size()):
				var i: int = list[x]
				var j: int = list[y]
				if not color[i].is_equal_approx(color[j]) and _cross(at, i, j, normal[i]):
					found += 1
					if found == 1:
						print("  shared plane, facing %v: %v %s and %v %s" % [normal[i], (at[i] + at[i + 1] + at[i + 2]) / 3.0, color[i].to_html(false), (at[j] + at[j + 1] + at[j + 2]) / 3.0, color[j].to_html(false)])
	return found


## Do two flat triangles cover some of the same ground? A little shrunk, so neighbours don't count.
func _cross(at: PackedVector3Array, i: int, j: int, n: Vector3) -> bool:
	for pair: Array in [[i, j], [j, i]]:
		var p: int = pair[0]
		var q: int = pair[1]
		var mid := (at[p] + at[p + 1] + at[p + 2]) / 3.0
		for e in 3:
			var a := at[p + e]
			var out := (at[p + (e + 1) % 3] - a).cross(n).normalized()
			if out.dot(mid - a) > 0.0:
				out = -out
			var near := INF
			for v in 3:
				near = minf(near, out.dot(at[q + v] - a))
			if near > -0.004:
				return false
	return true


func _deck() -> void:
	stock({"plank": 200})
	var good := true
	for x in [1, 2, 3, 4]:
		for z in range(-19, -13):
			me().teleport(Pieces.center(Vector3i(x, 0, z)) + Vector3(0, 0.2, 0))
			good = await put("floor", Vector3i(x, 0, z)) == "" and good
	check(good, "a deck beside the pier")


## Builds it, checks what it costs, that it can be seen and bumped into, and takes it down again.
func _every_piece() -> void:
	var bad := ""
	var heavy := ""
	var done := 0
	for kind: String in DeckData.PIECES:
		var cost: Dictionary = b.deck.cost_of(kind, b.deck.rug)
		stock(cost)
		var slot: String = Pieces.LIST[kind].slot
		var p: Base.Piece
		if slot == "free":
			me().teleport(Vector3(6.0, FLOOR + 0.1, -47.6))
			p = await stand(kind, Vector3(6.0, FLOOR, -50.0))
		else:
			var plan: Array = {"walkway": [Vector3i(5, 0, -16), 0], "landing": [Vector3i(5, 0, -16), 2]}.get(kind, [Vector3i(4, 0, -16), 0])
			me().teleport(Vector3(12.0, FLOOR + 0.1, -48.0))
			var why := await put(kind, plan[0], plan[1])
			p = b.piece_in(Base.slot_key(kind, plan[0], plan[1]))
			if why:
				print("  %s: %s" % [kind, why])
		if p == null or p.kind != kind or not Save.pack.is_empty():
			bad += " build:%s %s" % [kind, Save.pack]
			continue
		var solid := not p.node.find_children("*", "CollisionShape3D", true, false).is_empty()
		for look in DeckModels.looks(kind):
			var mesh := DeckModels.mesh(kind, look)
			if mesh.get_surface_count() != 1 or mesh.surface_get_array_len(0) / 3 > 3400:
				heavy += " %s:%d has %d" % [kind, look, mesh.surface_get_array_len(0) / 3]
		if not solid:
			bad += " solid:" + kind
		me().teleport(p.at() + Vector3(-1.4, 0.2, 0))
		var why_down := b.take_down(p.id)
		await get_tree().physics_frame
		if b.pieces.has(p.id) or _worth(Save.pack) != cost:
			bad += " refund:%s %s %s" % [kind, why_down, Save.pack]
			continue
		done += 1
	check(bad.is_empty() and done == DeckData.PIECES.size(), "all %d pieces built, solid, and gave everything back%s" % [done, bad])
	var loose := 0
	for look in 4:
		var rail := DeckModels.mesh("flower_rail", look).surface_get_arrays(0)
		var at: PackedVector3Array = rail[Mesh.ARRAY_VERTEX]
		var how: PackedFloat32Array = rail[Mesh.ARRAY_CUSTOM0]
		for i in at.size():
			loose += int(at[i].y < 0.8 and at[i].y > 0.6 and absf(at[i].z) < 0.185 and absf(how[i * 4 + 3]) >= 1.0)
	check(loose == 0, "flower boxes stay on their rail in a storm (%d corners loose)" % loose)
	check(heavy.is_empty(), "no model has more than 3400 triangles%s" % heavy)
	stock({"plank": 5})
	me().teleport(Vector3(6.0, FLOOR + 0.1, -47.6))
	b._send_paid_use(0, "deck_build", {"kind": "cove_table", "cell": Vector3i.ZERO, "dir": 0, "pos": Vector3(60, 0, 60), "yaw": 0.0, "size": Vector2.ONE, "from": {}, "paid": {"plank": 2}}, b._hold_payment({"plank": 2}, []))
	Save.take({"plank": 2})
	await wait(0.1)
	check(Save.count("plank") == 7 or Save.count("plank") == 5, "a piece asked for from far away is refused and paid back (%d planks)" % Save.count("plank"))
	var before := b.pieces.size()
	b._request_build("cove_table", Vector3i.ZERO, 0, Vector3(6, FLOOR, -50), 0.0, {"plank": 2}, {})
	b._request_build("set_shade", Vector3i.ZERO, 0, Vector3(6, FLOOR, -50), 0.0, DeckSets.LIST.set_shade.cost, {})
	await get_tree().physics_frame
	check(b.pieces.size() == before, "the old way of building doesn't take these for nothing")


## What the pack holds, with pieces counted as what they're made of.
func _worth(pack: Dictionary) -> Dictionary:
	var out := {}
	for item: String in pack:
		var parts: Dictionary = PieceItems.worth(PieceItems.kind_of(item), int(pack[item])) if PieceItems.is_one(item) else {item: int(pack[item])}
		for one: String in parts:
			out[one] = int(out.get(one, 0)) + int(parts[one])
	return out


func _sets() -> void:
	var bad := ""
	for kind: String in DeckSets.LIST:
		for arranged in DeckSets.WAYS:
			var whole := DeckSets.cost(kind, arranged, DeckSets.all_of(kind))
			if whole != DeckSets.LIST[kind].cost:
				bad += " cost:%s %s" % [kind, whole]
			b.deck.way = arranged
			for yaw: float in [0.0, PI * 0.5]:
				var why := b.deck.why_set(kind, Vector3(6.0, FLOOR, -48.5), yaw, arranged)
				if why or b.deck.chosen != DeckSets.all_of(kind):
					bad += " fit:%s %d %d %s" % [kind, arranged, b.deck.chosen, why]
			# Nothing in a set stands in anything else of it.
			var all := DeckSets.parts(kind, arranged)
			for i in all.size():
				for j in range(i + 1, all.size()):
					var one: Array = all[i]
					var two: Array = all[j]
					if "deck_rug" in [one[0], two[0]] or "sun_sail" in [one[0], two[0]]:
						continue
					if Base._overlap(one[1], one[2], Pieces.LIST[one[0]].size * 0.5, two[1], two[2], Pieces.LIST[two[0]].size * 0.5):
						bad += " crowd:%s %d %s and %s" % [kind, arranged, one[0], two[0]]
	check(bad.is_empty(), "all five sets fit together, in six arrangements each, for what the menu says%s" % bad)
	bad = ""
	for kind: String in DeckSets.LIST:
		stock(DeckSets.LIST[kind].cost)
		var before := b.pieces.keys()
		me().teleport(Vector3(6.0, FLOOR + 0.1, -45.6))
		var why := b.build(kind, Vector3i.ZERO, 0, Vector3(6.0, FLOOR, -48.5), 0.0)
		await get_tree().physics_frame
		var made := b.pieces.keys().filter(func(id: int) -> bool: return id not in before)
		if why or made.size() < 4 or not Save.pack.is_empty():
			bad += " %s: %s, %d pieces, %s left" % [kind, why, made.size(), Save.pack]
		for id: int in made:
			me().teleport(b.pieces[id].at() + Vector3(0.0, 0.3, 1.6))
			b.take_down(id)
			await get_tree().physics_frame
		if _worth(Save.pack) != DeckSets.LIST[kind].cost or b.pieces.size() != before.size():
			bad += " %s gave back %s" % [kind, Save.pack]
	check(bad.is_empty(), "each goes down in one go, comes apart piece by piece and gives everything back%s" % bad)
	# At the edge of the deck some of it has no room: that is left out, and not paid for.
	stock(DeckSets.LIST.set_harbour.cost)
	b.deck.way = 1
	var had := b.pieces.size()
	var cramped := b.build("set_harbour", Vector3i.ZERO, 0, Vector3(12.5, FLOOR, -48.5), 0.0)
	await get_tree().physics_frame
	var put_down := b.pieces.size() - had
	var saved := Save.pack.duplicate()
	for id: int in b.pieces.keys().slice(-put_down) if put_down > 0 else []:
		b._remove(id)
	check(cramped == "" and put_down >= 1 and put_down < 4 and not saved.is_empty(), "where it's tight only what fits goes down: %d of 4, %s kept" % [put_down, saved])
	stock({"plank": 3})
	check(b.build("set_shade", Vector3i.ZERO, 0, Vector3(6.0, FLOOR, -48.5), 0.0) == "Not enough materials" and Save.count("plank") == 3, "half the materials put down nothing")


func _walkways() -> void:
	stock({"plank": 60, "wood": 4, "rope": 4})
	var good := true
	for x in range(5, 9):
		me().teleport(Pieces.center(Vector3i(x - 1, 0, -16)) + Vector3(0, 0.1, 0))
		good = await put("walkway", Vector3i(x, 0, -16)) == "" and good
	me().teleport(Pieces.center(Vector3i(7, 0, -16)) + Vector3(0, 0.1, 0))
	good = await put("walkway", Vector3i(7, 0, -17)) == "" and good
	check(good, "a walkway of five")
	var bend: int = b.piece_in(Base.key(Vector3i(7, 0, -16), 0)).parts.walk
	var tip: int = b.piece_in(Base.key(Vector3i(7, 0, -17), 0)).parts.walk
	var last: int = b.piece_in(Base.key(Vector3i(8, 0, -16), 0)).parts.walk
	check(bend & 15 == 1 | 4 | 8 and tip & 15 == 2 | 8 and last & 15 == 1 | 4, "it finds its own corners, and its ends run all the way out (%d %d %d)" % [bend & 15, tip & 15, last & 15])
	me().teleport(Vector3(13.0, FLOOR + 0.1, -48.0))
	await wait(0.2)
	check(await walk_to(Vector3(24.8, FLOOR, -48.0), 5.0), "walked out to its end")
	check(b.why_not("cove_stool", Vector3i.ZERO, 0, Vector3(18.0, FLOOR, -46.9), 0.0) != "" and b.why_not("cove_stool", Vector3i.ZERO, 0, Vector3(18.0, FLOOR, -48.2), 0.0) == "", "things stand on its planks, not on the air beside them")
	check(b.why_not("rail", Vector3i(6, 0, -16), 1).contains("rope"), "no second rail where its rope hangs")
	check(b.why_not("rope_rail", Vector3i(8, 0, -16), 0) == "", "but its open end takes one")
	stock({"plank": 9})
	me().teleport(Pieces.center(Vector3i(5, 0, -16)) + Vector3(0, 0.1, 0))
	await put("door", Vector3i(5, 0, -16), 2)
	var gone_through: int = b.piece_in(Base.key(Vector3i(5, 0, -16), 0)).parts.walk
	b._remove(b.pieces.keys()[-1])
	await put("wall", Vector3i(5, 0, -16), 2)
	var closed: int = b.piece_in(Base.key(Vector3i(5, 0, -16), 0)).parts.walk
	b._remove(b.pieces.keys()[-1])
	check(gone_through >> 2 & 1 == 1 and closed & 15 == 1 | 4 and closed >> 6 & 1 == 0, "a door leads onto it, a wall just stands beside it (%d %d)" % [gone_through, closed])


func _water_side() -> void:
	stock({"plank": 20, "wood": 6, "rope": 6})
	me().teleport(Vector3(12.0, FLOOR + 0.1, -42.4))
	check(b.why_not("landing", Vector3i(6, 0, -14), 2).contains("beside a floor"), "a landing needs a floor behind it")
	var why := await put("landing", Vector3i(5, 0, -14), 2)
	var landing: Base.Piece = b.pieces.values()[-1]
	check(why == "" and landing.kind == "landing", "a landing beside the deck %s" % why)
	check(b.why_not("floor", Vector3i(5, 0, -14), 0) != "", "no floor over its steps")
	await wait(0.3)
	check(await walk_to(Vector3(15.6, 0.4, -42.0), 4.0) and me().global_position.y < 0.7, "walked down its steps to the water at %v" % me().global_position)
	check(await walk_to(Vector3(12.0, FLOOR, -42.0), 4.0) and me().global_position.y > 1.2, "and up again at %v" % me().global_position)
	me().teleport(Vector3(17.2, -1.4, -42.0))
	await wait(0.2)
	face(Vector3(12.0, 0.8, -42.0))
	check(me().near_ladder(), "swimming by its ladder says so")
	press("up")
	press("forward")
	var up := await until(func() -> bool: return me().is_on_floor() and me().global_position.y > 0.3, 6.0)
	let_go()
	check(up and me().global_position.x < 16.6, "climbed out of the water at %v" % me().global_position)
	check(b.why_keep(b.piece_in(Base.key(Vector3i(4, 0, -14), 0)).id).contains("holds"), "the floor behind it holds it up")


func _posts() -> void:
	stock({"wood": 20, "fibre": 20})
	me().teleport(Vector3(8.5, FLOOR + 0.05, -48.0))
	var tall: Array = [await stand("flag_post", Vector3(8.5, FLOOR, -46.5))]
	await wait(0.1)
	var cloth := Vector2i(tall[0].id, 1)
	check(b.deck.batches._places.has(cloth) and b.deck.batches.links.is_empty(), "a post on its own flies a flag")
	await wait(0.2)
	face(Vector3(8.5, FLOOR + 1.2, -46.5))
	await wait(0.05)
	var words := me().hands.prompt
	var look := DeckData.look_of("flag_post", tall[0].id, tall[0].data)
	await tap("interact")
	await wait(0.1)
	check(words == "E  Another flag" and DeckData.look_of("flag_post", tall[0].id, tall[0].data) == (look + 1) % 5, "E hangs up another one")
	for at: Vector3 in [Vector3(3.5, FLOOR, -46.5), Vector3(12.5, FLOOR, -46.5), Vector3(12.5, FLOOR, -51.5)]:
		tall.append(await stand("flag_post", at))
	await wait(0.1)
	check(b.deck.batches.links.size() == 3 and not b.deck.batches._places.has(cloth), "more of them string flags from one to the next, round the corner too (%d lines)" % b.deck.batches.links.size())
	check(me().hands.prompt == "E  Hang up lanterns", "it says what E does: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.15)
	check(tall.all(func(p: Base.Piece) -> bool: return p.data.line == "lanterns"), "E changes the whole row")
	b._remove(tall[0].id)
	await wait(0.1)
	check(b.deck.batches.links.size() == 1, "take one out and only its lines go (%d left)" % b.deck.batches.links.size())
	for p: Base.Piece in tall.slice(1):
		b._remove(p.id)


## R goes through the looks of a rail and an umbrella, and the hammer remembers.
func _looks() -> void:
	stock({"plank": 20, "fibre": 20, "rope": 9})
	me().hold("hammer")
	var builder := me().hands.builder
	builder.choose("umbrella_shell")
	me().teleport(Vector3(6.0, FLOOR + 0.05, -46.5))
	await wait(0.2)
	face(Vector3(6.0, FLOOR, -49.5))
	await wait(0.1)
	check(me().hands.keys.contains("R  Another look"), "the key line says so: %s" % me().hands.keys)
	await tap("turn")
	await tap("turn")
	check(builder.kind == "umbrella_petal", "R twice makes it a flower")
	await tap("reel")
	await wait(0.1)
	var p: Base.Piece = b.pieces.values()[-1]
	check(p.kind == "umbrella_petal", "and that's what goes down")
	builder.choose("rope_rail")
	await wait(0.1)
	builder.choose("umbrella_shell")
	check(builder.kind == "umbrella_petal", "next time the hammer still has the flower")
	builder.choose("")
	b._remove(p.id)


## Presses until a bare deck looks lived in, for somebody who has bought nothing.
func _new_player() -> void:
	for x in [5, 6]:
		for z in range(-19, -13):
			b._add(b._next_id, "floor", Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}, false)
	var had := b.pieces.keys()
	var player: RefCounted = preload("res://tests/deck_player.gd").new(self)
	var things: int = await player.dress(-58.5)
	for line: String in player.log:
		print("  ", line)
	check(things >= 24 and player.presses <= 30, "a new player put %d things on a bare deck with %d presses" % [things, player.presses])
	var inside := 0
	for p: Base.Piece in b.pieces.values():
		if p.kind in DeckData.RAILS and p.id not in had:
			var k := Base.slot_key(p.kind, p.cell, p.dir)
			var here := Vector3i(k.x, k.y, k.z)
			inside += int(b.deck._planks(here) and b.deck._planks(here + (Vector3i(1, 0, 0) if k.w == 2 else Vector3i(0, 0, 1))))
	check(inside == 0, "and no rail runs across the middle of it (%d)" % inside)
	for id: int in b.pieces.keys():
		if id not in had:
			b._remove(id)
	for id: int in had:
		if b.pieces.has(id) and b.pieces[id].kind == "floor" and b.pieces[id].cell.x >= 5:
			b._remove(id)
	me().hands.builder.choose("")
	Save.tools = ["rod", "hammer", "brush", "big_pack"]


func _rugs() -> void:
	stock({"fibre": 60})
	me().hold("hammer")
	me().hands.builder.choose("deck_rug")
	me().teleport(Vector3(6.0, FLOOR + 0.05, -46.0))
	await wait(0.2)
	face(Vector3(4.0, FLOOR, -48.0))
	await wait(0.15)
	press("reel")
	await wait(0.1)
	face(Vector3(8.0, FLOOR, -50.5))
	await wait(0.2)
	var words := me().hands.prompt
	press("reel", false)
	await wait(0.15)
	var p: Base.Piece = b.pieces.values()[-1]
	check(p.kind == "deck_rug" and p.data.w >= 3.5 and p.data.d >= 2.0, "dragged out a rug, %s" % words)
	if p.kind != "deck_rug":
		return
	var cost := DeckData.rug_cost(Vector2(p.data.w, p.data.d))
	check(Save.count("fibre") == 60 - int(cost.fibre), "it costs what its cloth weighs, %d fibre" % cost.fibre)
	check(Base.size_of("deck_rug", p.data).x == p.data.w and b.why_not("cove_table", Vector3i.ZERO, 0, p.pos, 0.0) == "", "tables stand on it")
	var held := 0
	for f: Base.Piece in b.pieces.values():
		if f.kind == "floor" and b.why_keep(f.id).contains("rug"):
			held += 1
	check(held >= 4, "it keeps all %d floors it lies on" % held)
	check(b.deck.why_rug(Vector3(12.5, FLOOR, -47.0), Vector2(5, 2)).contains("edge") and b.deck.why_rug(p.pos + Vector3(0.5, 0, 0), Vector2(2, 2)).contains("in the way"), "a rug can't hang over the edge or lie on another")
	check(b.deck.why_rug(p.pos, Vector2(9, 9)) != "" and b.deck.why_rug(p.pos, Vector2(0.1, 3)) != "", "silly sizes are refused")
	var fibre := Save.count("fibre")
	b.take_down(p.id)
	await get_tree().physics_frame
	check(_worth(Save.pack).get("fibre", 0) == fibre + int(cost.fibre), "taken up again for all of it")
	# Put away halfway through a drag, it isn't laid when it comes out again.
	var were := b.pieces.size()
	me().teleport(Vector3(6.0, FLOOR + 0.05, -46.0))
	await wait(0.2)
	face(Vector3(4.0, FLOOR, -48.0))
	await wait(0.15)
	press("reel")
	await wait(0.1)
	me().hold("rod")
	await wait(0.1)
	press("reel", false)
	await wait(0.1)
	me().angler.cancel()
	me().hold("hammer")
	me().hands.builder.choose("deck_rug")
	await wait(0.2)
	check(b.pieces.size() == were, "a drag you broke off lays nothing")
	# Laying a row with the button held.
	stock({"plank": 12, "rope": 12})
	me().hands.builder.choose("rope_rail")
	me().teleport(Vector3(5.0, FLOOR + 0.05, -55.4))
	await wait(0.2)
	face(Vector3(3.2, FLOOR + 0.7, -58.5))
	await wait(0.2)
	press("reel")
	for i in 40:
		face(Vector3(3.2 + i * 0.16, FLOOR + 0.7, -58.5))
		await wait(0.05)
	press("reel", false)
	await wait(0.1)
	var rails := b.pieces.values().filter(func(r: Base.Piece) -> bool: return r.kind in DeckData.RAILS)
	check(rails.size() >= 3 and rails.size() <= 5, "held the button and swept along: %d rails" % rails.size())
	for r: Base.Piece in rails:
		b._remove(r.id)
	me().hands.builder.choose("")


func _look(at: Vector3, from: Vector3) -> void:
	me().teleport(from)
	await wait(0.25)
	face(at)
	await wait(0.06)


func _seats() -> void:
	stock({"plank": 20, "fibre": 20})
	me().teleport(Vector3(6.0, FLOOR + 0.1, -47.5))
	var table := await stand("cove_picnic", Vector3(6.0, FLOOR, -50.0))
	await _look(Vector3(6.45, FLOOR + 0.42, -49.34), Vector3(6.45, FLOOR + 0.05, -47.9))
	await tap("interact")
	var at := me().global_position
	check(me().sitting and absf(at.x - 6.45) < 0.1 and absf(at.z + 49.34) < 0.1, "E sits on the bench at the place you look at")
	check(absf(wrapf(me().yaw, -PI, PI)) < 0.1, "facing the table")
	await tap("interact")
	await wait(0.4)
	check(not me().sitting and me().is_on_floor(), "and gets up beside it")
	b._remove(table.id)
	me().teleport(Vector3(6.0, FLOOR + 0.1, -47.0))
	var bed := await stand("deck_bed", Vector3(6.0, FLOOR, -50.0))
	await _look(Vector3(6.4, FLOOR + 0.4, -49.4), Vector3(7.6, FLOOR + 0.05, -48.4))
	check(me().hands.prompt == "E  Lie down", "the bed offers to lie down")
	await tap("interact")
	check(me().in_hammock() and absf(me().global_position.x - 6.4) < 0.1, "lying on the near side of the bed")
	await wait(0.2)
	b._remove(bed.id)
	await wait(0.4)
	check(not me().sitting and not me().in_hammock(), "you stand up when the bed is taken away")
	var chair := await stand("cove_chair", Vector3(6.0, FLOOR, -50.0))
	await _look(Vector3(6.0, FLOOR + 0.5, -50.0), Vector3(6.0, FLOOR + 0.05, -51.5))
	await tap("interact")
	me().hold("rod")
	await wait(0.1)
	check(me().sitting and me().hands.keys.contains("Cast"), "from a chair you can still cast: %s" % me().hands.keys)
	await tap("interact")
	await wait(0.3)
	b._remove(chair.id)


func _switches() -> void:
	stock({"plank": 20, "fibre": 40, "wood": 20, "copper": 4, "rope": 4})
	me().teleport(Vector3(6.0, FLOOR + 0.1, -48.0))
	var shade := await stand("umbrella_shell", Vector3(6.0, FLOOR, -50.0))
	await _look(Vector3(6.0, FLOOR + 1.1, -50.0), Vector3(6.0, FLOOR + 0.05, -48.2))
	check(me().hands.prompt == "E  Close", "an umbrella says what E does")
	await tap("interact")
	await wait(0.1)
	check(shade.data.get("shut", false) and shade.parts.canopy.disabled and me().hands.prompt == "E  Open", "and closes")
	b._remove(shade.id)
	stock({"plank": 23, "fibre": 48, "wood": 20, "copper": 4, "rope": 5})
	shade = await stand("parasol", Vector3(6.0, FLOOR, -50.0))
	await _look(Vector3(6.0, FLOOR + 1.1, -50.0), Vector3(6.0, FLOOR + 0.05, -48.2))
	await tap("interact")
	await wait(0.7)
	check(shade.data.get("shut", false) and shade.parts.cloth.scale.x < 0.3 and me().hands.prompt == "E  Open", "the old parasol folds up as well")
	b._remove(shade.id)
	var clutter := await stand("crate_stack", Vector3(6.0, FLOOR, -50.0))
	var look := DeckData.look_of("crate_stack", clutter.id, clutter.data)
	await _look(Vector3(6.0, FLOOR + 0.4, -50.0), Vector3(6.0, FLOOR + 0.05, -48.0))
	await tap("interact")
	await wait(0.1)
	check(DeckData.look_of("crate_stack", clutter.id, clutter.data) == (look + 1) % 8, "E packs the clutter another way")
	b._remove(clutter.id)
	var bell := await stand("pier_bell", Vector3(6.0, FLOOR, -50.0))
	await _look(bell.node.to_global(Vector3(0.1, 1.2, 0)), Vector3(6.0, FLOOR + 0.05, -48.2))
	await tap("interact")
	await wait(0.1)
	check(absf(float(bell.data.get("rung", -9.0)) - Clock.now) < 1.0, "E rings the bell")
	b._remove(bell.id)
	var lamp := await stand("pier_lamp", Vector3(6.0, FLOOR, -50.0))
	Clock.now = Clock.DAY * 0.3
	await wait(0.6)
	var day: bool = lamp.parts.light.visible
	Clock.now = Clock.DAY * 0.85
	await wait(0.6)
	check(not day and lamp.parts.light.visible, "the pier lamp lights itself at night")
	check(is_equal_approx(b.deck.bite_rate(lamp.pos + Vector3(6, -4, 0)), DeckData.LAMP_BITE) and is_equal_approx(b.deck.bite_rate(lamp.pos + Vector3(30, -4, 0)), 1.0), "fish near its light bite sooner")
	b.deck._use(lamp, me())
	await wait(0.6)
	check(not lamp.parts.light.visible and is_equal_approx(b.deck.bite_rate(lamp.pos), 1.0), "put out it does neither")
	b._remove(lamp.id)
	Clock.now = Clock.DAY * 1.3


func _fish(species: int, weight: float, value: int) -> Dictionary:
	return {"species": species, "weight": weight, "value": value}


func _rack_and_hut() -> void:
	Net.set_rule("rain", 0)
	stock({"wood": 6, "rope": 6, "plank": 10, "fibre": 10})
	Save.bag = [_fish(1, 6.2, 30), _fish(0, 0.3, 4)]
	me().teleport(Vector3(6.0, FLOOR + 0.1, -48.0))
	var rack := await stand("drying_rack", Vector3(6.0, FLOOR, -50.0))
	await _look(Vector3(6.0, FLOOR + 1.35, -50.0), Vector3(6.0, FLOOR + 0.05, -48.2))
	check(me().hands.prompt.begins_with("LMB  Hang up a Puddle Sprat"), "the rack asks for the smallest fish: %s" % me().hands.prompt)
	await tap("reel")
	await wait(0.1)
	await tap("interact")
	await wait(0.1)
	check(Save.bag.is_empty() and rack.data.fish.size() == 2, "both fish hang on it, one with a click and one with E")
	b._run(Clock.DAY * 0.2, false)
	var damp: float = rack.data.fish[0][2]
	check(damp > 0.1 and damp < 1.0 and DeckLife.ready_fish(rack) == 0, "part of a day dries them part of the way, %d%%" % roundi(damp * 100.0))
	b._run(Clock.DAY * 1.2, false)
	check(DeckLife.ready_fish(rack) == 4, "a fine day finishes them: a big one makes three")
	await wait(0.05)
	await tap("interact")
	await wait(0.1)
	check(Save.count(DeckData.DRIED) == 4 and rack.data.fish.is_empty(), "took %d dried fish" % Save.count(DeckData.DRIED))
	b.ask(rack.id, "deck_take", {"n": 4})
	await wait(0.05)
	check(Save.count(DeckData.DRIED) == 4, "asking again gives nothing more")
	b._remove(rack.id)
	Save.bag = [_fish(1, 6.2, 30)]
	var hut := await stand("bait_hut", Vector3(6.0, FLOOR, -50.0))
	await _look(Vector3(6.0, FLOOR + 0.6, -50.0), Vector3(6.0, FLOOR + 0.05, -48.0))
	check(me().hands.prompt.begins_with("It wants fish under"), "no big fish for bait: %s" % me().hands.prompt.replace("\n", " / "))
	Save.bag.append(_fish(0, 0.3, 4))
	await wait(0.05)
	await tap("interact")
	await wait(0.1)
	check(Save.bag.size() == 1 and float(hut.data.get("bait", 0.0)) > 90.0, "a sprat goes in the tub")
	var left := float(hut.data.bait)
	check(is_equal_approx(b.deck.bite_rate(hut.pos + Vector3(10, -3, 0)), DeckData.HUT_BITE) and float(hut.data.bait) == left - 0.5, "fish near it bite sooner, and it uses bait only then")
	b._send_paid_use(hut.id, "deck_bait", {"species": 1, "weight": 900.0, "paid": {}}, b._hold_payment({}, [_fish(1, 900.0, 5)]))
	await wait(0.05)
	check(Save.bag.size() == 2, "a refused fish comes back to the tackle box")
	Save.bag.clear()
	b._remove(hut.id)


func _rod_holder() -> void:
	stock({"wood": 6, "fibre": 6, "copper": 3, "rope": 3, "plank": 4})
	me().teleport(Vector3(24.0, FLOOR + 0.1, -48.0))
	var holder := await stand("rod_holder", Vector3(24.6, FLOOR, -48.4), PI / 2)
	var bell := await stand("pier_bell", Vector3(22.6, FLOOR, -48.4))
	var chair := await stand("cove_stool", Vector3(23.4, FLOOR, -48.3), -PI / 2)
	check(holder != null and bell != null and chair != null, "a rod holder, a bell and a stool at the end of the pier")
	if holder == null:
		return
	me().hold("rod")
	var a := me().angler
	await _look(holder.pos + Vector3.UP * 0.5, Vector3(23.0, FLOOR + 0.05, -47.7))
	check(me().hands.prompt.begins_with("Cast out first"), "an empty holder says how: %s" % me().hands.prompt)
	face(Vector3(40, 1.0, -48.0))
	check(await cast_to(0.5, 4.0), "cast from the end of the walkway")
	face(holder.pos + Vector3.UP * 0.5)
	await wait(0.06)
	check(me().hands.prompt == "E  Rest your rod in it", "with a line out it takes your rod")
	await tap("interact")
	await wait(0.15)
	check(a.parked == holder.id and int(holder.data.who) == me().id and holder.parts.has("rod") and not me().view_rod.visible, "the rod stands in the holder")
	me().hold("hammer")
	await wait(0.1)
	check(a.state == Angler.State.WAIT and me().line == Player.Line.OUT, "another tool in hand leaves the line out")
	var stool: Base.Piece = chair
	me().sit(stool)
	await wait(0.2)
	check(me().sitting and a.state == Angler.State.WAIT and me().rod_tip().distance_to(holder.pos) < 3.2, "sitting down leaves it out too, from the tip of the standing rod (sitting %s, state %d, tip %.1f m off)" % [me().sitting, a.state, me().rod_tip().distance_to(holder.pos)])
	# Bring a fish to the hook, the way the shoal does it.
	var fish: Shoal.Fish = world.shoal.fish.values().filter(func(f: Shoal.Fish) -> bool: return f.species == 0)[0]
	fish.mode = Shoal.Mode.NIBBLE
	fish.peer = me().id
	fish.nibbles = 0
	fish.timer = 0.05
	fish.pos = me().hook
	check(await until(func() -> bool: return me().line == Player.Line.BITE, 3.0), "a fish bites")
	await wait(0.2)
	check(absf(float(holder.data.get("rung", -9)) - Clock.now) < 1.0 and absf(float(bell.data.get("rung", -9)) - Clock.now) < 1.0, "the holder jingles and the pier bell rings")
	await wait(4.5)
	check(me().line == Player.Line.BITE and me().hands.prompt == "E  Grab your rod", "it waits for you longer than a rod in the hand: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(a.state == Angler.State.FIGHT and a.parked == 0 and me().held == "rod" and not holder.data.has("who"), "E from the stool takes the rod and the fish is on")
	a.cancel()
	me().stand_up()
	await wait(0.3)
	face(Vector3(40, 1.0, -48.0))
	me().hold("rod")
	await cast_to(0.5, 4.0)
	DeckHands.park(me(), holder)
	await wait(0.1)
	me().teleport(Vector3(0, 1.5, -30))
	await wait(0.2)
	me().teleport(Vector3(-9, 2.5, -22))
	await wait(0.3)
	check(a.parked == 0 and a.state == Angler.State.IDLE and not holder.data.has("who"), "wander off too far and you have it with you")
	me().teleport(Vector3(23.0, FLOOR + 0.1, -48.0))
	face(Vector3(40, 1.0, -48.0))
	await cast_to(0.5, 4.0)
	DeckHands.park(me(), holder)
	await wait(0.1)
	b._remove(holder.id)
	await wait(0.2)
	check(a.parked == 0 and a.state == Angler.State.IDLE, "take the holder away and the rod is back in your paws")
	b._remove(bell.id)
	b._remove(chair.id)
	me().hold("hammer")


func _colours() -> void:
	stock({"plank": 20, "fibre": 30, "poppy": 9, "bluebell": 1})
	Save.tools.append("brush")
	me().teleport(Vector3(6.0, FLOOR + 0.1, -47.0))
	var first := await stand("cove_chair", Vector3(6.0, FLOOR, -50.0))
	var others: Array = []
	for x: float in [4.5, 7.5]:
		others.append(await stand("cove_stool", Vector3(x, FLOOR, -50.0)))
	me().hands.room.brush_trim = true
	me().hands.paint = "poppy"
	me().hold("brush")
	await _look(Vector3(6.0, FLOOR + 0.5, -50.0), Vector3(6.0, FLOOR + 0.05, -48.2))
	check(me().hands.prompt.contains("Hold to paint all 3"), "the brush knows the set: %s" % me().hands.prompt.replace("\n", " / "))
	press("reel")
	await wait(0.9)
	press("reel", false)
	await wait(0.1)
	var red := Items.FLOWERS.find("poppy")
	check(([first] + others).all(func(p: Base.Piece) -> bool: return p.data.get("paint_trim", -1) == red) and Save.count("poppy") == 6, "held it: three cushions, three poppies (%d left)" % Save.count("poppy"))
	me().teleport(Vector3(6.0, FLOOR + 0.1, -47.0))
	var late := await stand("umbrella_petal", Vector3(8.8, FLOOR, -50.2))
	check(late != null and late.data.get("paint_trim", -1) == red, "a new umbrella beside them comes in the same colour")
	b._send_paid_use(first.id, "deck_set", {"ids": [first.id, late.id], "color": Items.FLOWERS.find("bluebell"), "side": 1, "paid": {"bluebell": 1}}, b._hold_payment({"bluebell": 1}, []))
	await wait(0.05)
	check(first.data.paint_trim == red, "one flower doesn't paint two")
	for p: Base.Piece in [first, late] + others:
		b._remove(p.id)
	me().hands.room.brush_trim = false
	stock({"plank": 5, "fibre": 17, "wood": 3, "rope": 2})
	me().teleport(Vector3(6.0, FLOOR + 0.1, -46.6))
	var sail := await stand("sun_sail", Vector3(6.0, FLOOR, -50.0))
	var bed := await stand("deck_bed", Vector3(6.0, FLOOR, -50.2))
	check(sail != null and bed != null, "a deck bed goes under a sun sail")
	check(b.why_not("cove_stool", Vector3i.ZERO, 0, Vector3(6.0, FLOOR, -48.55), 0.0) != "", "but not on top of its posts")
	for p: Base.Piece in [sail, bed]:
		if p != null:
			b._remove(p.id)


func _surfaces() -> void:
	var middle := b.piece_in(Base.key(Vector3i(2, 0, -16), 0))
	var corner := b.piece_in(Base.key(Vector3i(4, 0, -19), 0))
	check(DeckSkin.open_sides(b, middle.cell) == 0 and DeckSkin.open_sides(b, corner.cell) == 1 | 8, "a floor knows which of its sides are the edge of the deck")
	check(DeckSkin.over_water(b, corner.cell) and not DeckSkin.covered(b, corner.cell), "and what's under and over it")
	var boxes := middle.node.find_children("*", "CollisionShape3D", true, false)
	check(boxes.size() == 1 and boxes[0].shape.size == Vector3(3, 0.16, 3), "you walk on the same floor as before")
	var old := Pieces.roof(0).get_aabb()
	check(old.grow(0.13).encloses(DeckSkin.roof(0).get_aabb().grow(-0.24)) and DeckSkin.roof(0).get_aabb().size.x < old.size.x + 0.25, "a roof keeps its shape, with round eaves")
	# How high the tiles are over the outside of the thickest wall, where it used to stick out.
	var over := Pieces.ROOF_RISE + DeckSkin.LIFT - (Pieces.ROOF_RISE + 0.12) * 1.605 / 1.72
	check(over > 0.0 and DeckSkin.wall("wall").get_aabb().end.y <= 2.5 + over, "walls end under the tiles (%.0f mm to spare)" % (over * 1000.0))
	stock({"poppy": 1})
	middle.data["paint"] = 1
	b._dress(middle)
	var skin: MeshInstance3D = middle.parts.skins[0]
	check(skin.get_instance_shader_parameter("paint").a > 0.5, "painted floors stay painted")
	middle.data.erase("paint")


func _again() -> void:
	stock({"plank": 30, "fibre": 40, "wood": 20, "rope": 10})
	me().teleport(Vector3(6.0, FLOOR + 0.1, -47.0))
	b.deck.rug = Vector2(3.0, 2.0)
	var rug := await stand("deck_rug", Vector3(6.0, FLOOR, -50.0))
	var post := await stand("flag_post", Vector3(3.5, FLOOR, -50.0))
	var shade := await stand("umbrella_straw", Vector3(8.5, FLOOR, -50.0))
	b.deck._use(shade, me())
	var ids := [rug.id, post.id, shade.id]
	var many := b.pieces.size()
	world.save_world()
	b.reset()
	check(b.deck.batches._places.is_empty() and b.deck.all_of("deck_rug").is_empty(), "leaving a world puts everything away")
	world.load_world()
	await wait(0.2)
	rug = b.pieces.get(ids[0])
	shade = b.pieces.get(ids[2])
	check(b.pieces.size() == many and rug != null and rug.data.w == 3.0 and shade != null and shade.data.shut, "it's all there when the world opens again, the rug as big and the umbrella as shut")
	check(b.deck.batches._places.has(ids[1]), "and drawn again")
	# The same world on a server that shows nothing.
	b.reset()
	Net.dedicated = true
	world.load_world()
	stock({"wood": 9, "fibre": 9, "rope": 3, "plank": 9})
	me().teleport(Vector3(6.0, FLOOR + 0.1, -47.0))
	var kinds := 0
	for kind: String in ["drying_rack", "rod_holder", "pier_lamp"]:
		var p := await stand(kind, Vector3(4.0 + kinds * 2.2, FLOOR, -46.5))
		kinds += int(p != null)
	b._run(20.0, true)
	await wait(0.5)
	check(kinds == 3 and b.deck.batches._places.is_empty() and is_equal_approx(b.deck.bite_rate(Vector3(6, -3, -50)), 1.0), "a server without a screen keeps the rules and draws nothing")
	Net.dedicated = false


# ------------------------------------------------------------------ two players

const SHARED := Vector3i(3, 0, -17)


func _host() -> void:
	var opened := Net.host({"port": coop_port(PORT)})
	check(opened.is_empty(), "opened the co-op world")
	open_test_ideas()
	world.lurker.set_physics_process(false)
	for x in [1, 2, 3]:
		for z in [-18, -17, -16]:
			b._add(b._next_id, "floor", Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}, false)
	var joined := await until(func() -> bool: return world.players.size() == 2, 14.0)
	check(joined, "a friend joined")
	if not joined:
		return
	stock({"wood": 9, "fibre": 19, "plank": 9, "copper": 3, "rope": 3})
	me().teleport(Vector3(6.0, FLOOR + 0.1, -50.0))
	await wait(0.3)
	var holder := await stand("rod_holder", Vector3(9.9, FLOOR, -52.0), PI / 2)
	var bed := await stand("deck_bed", Vector3(4.5, FLOOR, -48.5))
	check(holder != null and bed != null, "built a holder and a bed")
	var shade: Base.Piece
	check(await until(func() -> bool:
		for p: Base.Piece in b.deck.all_of("umbrella_petal"):
			shade = p
		return shade != null, 20.0), "the friend's umbrella stands here too")
	if shade != null:
		check(int(shade.data.build_cost.get("fibre", 0)) == 6, "and it was paid for")
	var guest: int = multiplayer.get_peers()[0]
	check(await until(func() -> bool: return b.deck.parked.has(guest), 25.0), "the friend's rod stands in the holder")
	check(holder.parts.has("rod"), "and can be seen there")
	var friend: Player = world.players.get(guest)
	check(await until(func() -> bool: return friend != null and friend.line == Player.Line.OUT, 5.0) and b.deck.holds_line(friend), "with the line still out")
	check(await until(func() -> bool: return friend.in_hammock(), 15.0), "while the friend lies on the bed")
	me().teleport(Vector3(9.0, FLOOR + 0.1, -50.6))
	await wait(0.4)
	face(holder.pos + Vector3.UP * 0.5)
	await wait(0.1)
	check(me().hands.prompt.ends_with("'s rod"), "somebody else's rod stays theirs: %s" % me().hands.prompt)
	await until(func() -> bool: return world.players.size() == 1, 25.0)
	await wait(0.3)
	check(not b.deck.parked.has(guest) and not holder.data.has("who"), "when they leave the holder is free again")


func _guest() -> void:
	await wait(1.0)
	Save.tools = ["rod", "hammer", "big_pack"]
	Save.player_name = "Moss"
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)).is_empty(), "connected")
	var ready := await until(func() -> bool: return Net.active and me() != null and not b.deck.all_of("deck_bed").is_empty(), 20.0)
	check(ready, "the guest sees the deck")
	if not ready:
		return
	stock({"plank": 2, "fibre": 6})
	me().teleport(Vector3(7.0, FLOOR + 0.1, -48.6))
	await wait(0.6)
	var why := b.build("umbrella_petal", Vector3i.ZERO, 0, Vector3(7.0, FLOOR, -50.0), 0.0)
	check(why == "" and await until(func() -> bool: return not b.deck.all_of("umbrella_petal").is_empty(), 4.0), "built an umbrella %s" % why)
	check(Save.pack.is_empty(), "for its price")
	stock({"plank": 2, "fibre": 6})
	var pay := {"plank": 2, "fibre": 6}
	Save.take(pay)
	b._send_paid_use(0, "deck_build", {"kind": "umbrella_petal", "cell": Vector3i.ZERO, "dir": 0, "pos": Vector3(7.0, FLOOR, -50.0), "yaw": 0.0, "size": Vector2.ONE, "from": {}, "paid": pay}, b._hold_payment(pay, []))
	check(await until(func() -> bool: return Save.count("fibre") == 6, 4.0) and b.deck.all_of("umbrella_petal").size() == 1, "a second one in the same place is refused and paid back")
	stock(DeckSets.LIST.set_harbour.cost)
	me().teleport(Vector3(3.6, FLOOR + 0.1, -51.6))
	await wait(0.5)
	why = b.build("set_harbour", Vector3i.ZERO, 0, Vector3(3.6, FLOOR, -53.6), PI)
	check(why == "" and await until(func() -> bool: return b.deck.all_of("crate_stack").size() == 2 and b.deck.all_of("net_rack").size() == 1, 4.0) and Save.pack.is_empty(), "a whole harbour corner goes down for a guest too %s" % why)
	var holder: Base.Piece = b.deck.all_of("rod_holder")[0]
	me().hold("rod")
	me().teleport(Vector3(9.4, FLOOR + 0.1, -52.0))
	await wait(0.5)
	face(Vector3(30, 1.2, -52.0))
	check(await cast_to(0.45, 3.0), "cast out")
	await _look(holder.pos + Vector3.UP * 0.5, Vector3(8.6, FLOOR + 0.05, -51.2))
	await tap("interact")
	check(await until(func() -> bool: return b.deck.parked.get(me().id, 0) == holder.id, 4.0), "rested the rod in the holder")
	var bed: Base.Piece = b.deck.all_of("deck_bed")[0]
	await _look(bed.pos + Vector3(0.4, 0.4, 0.4), Vector3(6.3, FLOOR + 0.05, -47.6))
	await tap("interact")
	check(me().in_hammock() and me().angler.state == Angler.State.WAIT, "lies on the bed with the line out")
	await wait(4.0)


func walk_to(to: Vector3, seconds: float) -> bool:
	press("forward")
	var ok := await until(func() -> bool:
		face(Vector3(to.x, me().eye().y, to.z))
		return Vector2(me().global_position.x - to.x, me().global_position.z - to.z).length() < 0.4, seconds)
	press("forward", false)
	await wait(0.15)
	return ok
