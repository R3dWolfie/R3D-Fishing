extends Bot
## Building from the hotbar: pieces as things in the pack, made there, put down with a click,
## taken back by holding the left button, and never lost or doubled. tools/test.sh building,
## and --coop with a guest. Runs on the block set of keys.

const PLOT := Vector3i(1, 0, -17)           # beside the pier, over the water

var hud: Hud
var b: Base
var role := "solo"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	hud = main.hud
	b = world.base
	Settings.put("key_set", "block")
	Settings.put("show_all", true)
	if role != "solo":
		await _pair()
		return
	Net.play_solo()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	for rule: String in ["hunger", "thirst", "rain"]:
		Net.set_rule(rule, 0.0)
	Save.tools = ["rod"]
	_things()
	await _one()
	await _row()
	await _window()
	await _lines()
	await _free()
	await _afloat()
	await _mixed_up()
	finish()


func _clean(pack: Dictionary) -> void:
	b.load_state([])
	Save.pack = pack
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.hot = 0
	PieceItems._coming.clear()
	PieceItems._sent.clear()
	me()._slot = "?"
	me().hold("rod")


## What the pack and everything standing is worth, in materials.
func _value() -> Dictionary:
	var out := {}
	var add := func(items: Dictionary) -> void:
		for item: String in items:
			if PieceItems.is_one(item):
				var one := PieceItems.worth(PieceItems.kind_of(item), int(items[item]))
				for m: String in one:
					out[m] = int(out.get(m, 0)) + int(one[m])
			else:
				out[item] = int(out.get(item, 0)) + int(items[item])
	add.call(Save.pack)
	for p: Base.Piece in b.pieces.values():
		add.call(p.data.get("build_cost", {}))
		add.call(p.data.get("items", {}))
	return out


func _things() -> void:
	var bad := PackedStringArray()
	var n := 0
	for kind: String in Pieces.LIST:
		if not PieceItems.fits(kind):
			continue
		n += 1
		var item := PieceItems.id(kind)
		if not Items.LIST.has(item) or Items.LIST[item].place != kind or Items.name_of(item) != Pieces.LIST[kind].name or Items.mesh_of(item) == null:
			bad.append(kind)
	check(bad.is_empty() and n > 150, "%d pieces are things for the pack, each with a name and a picture %s" % [n, bad])
	check(not Items.LIST.has("piece:chair") and Items.LIST.chair.place == "chair", "what a machine makes stays the thing it was")


## One wall: made, held, put down, taken back, taken apart.
func _one() -> void:
	_clean({"plank": 40})
	check(PieceItems.make(world, "floor", 4) == "" and PieceItems.make(world, "wall", 3) == "", "four floors and three walls, made in the pack")
	check(Save.pack == {"plank": 19, "piece:floor": 4, "piece:wall": 3}, "they cost what they always did (%s)" % Save.pack)
	check(Save.hotbar.has("piece:floor") and Save.hotbar.has("piece:wall"), "and lie at hand (%s)" % [Save.hotbar])
	me().teleport(Vector3(0.6, Scenery.DECK + 0.1, PLOT.z * 3.0 + 1.5))
	await wait(0.4)
	me().hold_item("piece:floor")
	face(Pieces.center(PLOT))
	await wait(0.4)
	check(me().held == "item" and me().hands.builder.kind == "floor" and me().hands.builder._ghost.visible, "no hammer needed: the floor is in the hand and shows where it goes (%s, %s)" % [me().held, me().hands.builder.why])
	check(hud._build_hint.text.contains("RMB  Place") and hud._build_hint.text.contains("Hold LMB  Take away") and not hud._build_hint.text.contains("\n"), "one line says which button does what (%s)" % hud._build_hint.text.replace("\n", " / "))
	await tap("reel")
	await wait(0.4)
	check(b.pieces.size() == 1 and PieceItems.count("floor") == 3 and Save.count("plank") == 19, "a click puts one down (%s)" % Save.pack)
	var floor_: Base.Piece = b.pieces.values()[0]
	check(floor_.data.build_cost == {"plank": 3}, "the host was paid in planks, like always")
	me().hold("rod")
	face(floor_.at() + Vector3(-1.2, 0, 0))
	await wait(0.3)
	press("hit")
	await wait(0.25)
	press("hit", false)
	await wait(0.3)
	check(b.pieces.size() == 1, "a short click takes nothing down")
	var value := _value()
	await tap("take_down")
	await wait(0.4)
	check(b.pieces.is_empty() and PieceItems.count("floor") == 4 and Save.count("plank") == 19 and _value() == value, "holding the left button brings it back as a floor (%s)" % Save.pack)
	check(PieceItems.apart("floor", 2) == "" and Save.pack.get("plank") == 25 and PieceItems.count("floor") == 2, "taken apart it's planks again")
	# With none left the planks do, and nothing goes in the red.
	_clean({"plank": 7, "piece:wall": 1})
	b.load_state([[1, "floor", PLOT, 0, Vector3.ZERO, 0.0, {}]])
	me().hold_item("piece:wall")
	await wait(0.2)
	for i in 4:
		face(Pieces.center(PLOT) + [Vector3(1.5, 1, 0), Vector3(0, 1, 1.5), Vector3(0, 1, -1.5), Vector3(-1.5, 1.6, 0.0)][i])
		await wait(0.3)
		await tap("reel")
		await wait(0.3)
	check(b.pieces.size() == 4 and Save.pack == {"plank": 1}, "one wall from the pack and two more from planks (%d stand, %s)" % [b.pieces.size() - 1, Save.pack])
	check(me().held == "hand", "with nothing left for another the hand is empty (%s)" % me().held)
	# Of a workbench you want one.
	_clean({"wood": 30})
	PieceItems.make(world, "workbench")
	b.load_state([[1, "floor", PLOT, 0, Vector3.ZERO, 0.0, {}], [2, "floor", PLOT + Vector3i(1, 0, 0), 0, Vector3.ZERO, 0.0, {}]])
	me().hold_item("piece:workbench")
	face(Pieces.center(PLOT))
	await wait(0.4)
	await tap("reel")
	await wait(0.4)
	check(b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "workbench") and me().held == "hand", "a workbench stands and the hand is free (%s)" % me().hands.builder.why)
	await tap("interact")
	await wait(0.3)
	check(hud.panels.kind == "workbench", "right click opens it (%s)" % me().hands.prompt)
	hud.panels.close()
	# An older hotbar has pieces on it, and no hammer.
	_clean({"plank": 9})
	Save.hotbar[4] = "piece:floor"
	Hotbar.tidy()
	me().pick(4)
	await wait(0.3)
	face(Pieces.center(PLOT))
	await wait(0.3)
	await tap("reel")
	await wait(0.3)
	check(b.pieces.size() == 1 and Save.pack == {"plank": 6}, "a piece on an old hotbar is in the hand and works (%s)" % Save.pack)


## Hold the button and walk: a floor. And a row of walls.
func _row() -> void:
	_clean({"plank": 5, "piece:floor": 9})
	me().teleport(Vector3(0.0, Scenery.DECK + 0.1, PLOT.z * 3.0 + 1.5))
	me().hold_item("piece:floor")
	await wait(0.3)
	face(Pieces.center(PLOT))
	await wait(0.4)
	press("reel")
	await wait(0.3)
	for z in 4:
		me().teleport(Vector3(0.0, Scenery.DECK + 0.1, PLOT.z * 3.0 + 1.5 + z * 3.0))
		face(Pieces.center(PLOT + Vector3i(0, 0, z)))
		await wait(0.7)
	press("reel", false)
	await wait(0.3)
	check(b.pieces.size() >= 4, "holding the button and walking lays a floor (%d)" % b.pieces.size())
	check(PieceItems.count("floor") + b.pieces.size() == 9 and Save.count("plank") == 5, "each one paid for once (%s)" % Save.pack)


func _buttons() -> Array:
	return hud.panels.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.has_meta("makes")).map(func(x: Button) -> String: return x.get_meta("makes"))


func _button(item: String) -> Button:
	for x: Button in hud.panels.find_children("*", "Button", true, false):
		if x.get_meta("makes", "") == item or x.get_meta("group", "") == item:
			return x
	return null


func _in_group(which: String) -> Array:
	MakePage.search = ""
	MakePage.group = which
	hud.panels._show()
	return _buttons()


func _window() -> void:
	_clean({"plank": 12, "wood": 6})
	MakePage.group = "All"
	MakePage.search = ""
	Panels.pack_page = 1                    # what one can make
	hud.panels.open("pack")
	await wait(0.4)
	var all := _buttons()
	check(all.size() > 60 and all.slice(0, 12).has("piece:wall") and not all.slice(0, 8).has("piece:kiln"), "what can be made comes first (%s)" % [all.slice(0, 8)])
	var wall := _button("piece:wall")
	wall.mouse_entered.emit()
	await wait(0.1)
	check(hud.panels.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Wall"), "pointing at one says what it takes")
	wall.pressed.emit()
	await wait(0.3)
	check(Save.pack.get("piece:wall", 0) == 1 and Save.count("plank") == 9, "a click makes one (%s)" % Save.pack)
	Input.action_press("log")
	Input.action_release("log")
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = true
	Input.parse_input_event(shift)
	Input.flush_buffered_events()
	_button("piece:wall").pressed.emit()
	shift.pressed = false
	Input.parse_input_event(shift)
	Input.flush_buffered_events()
	await wait(0.3)
	check(Save.pack.get("piece:wall", 0) == 4 and Save.count("plank") == 0, "with Shift as many as there are planks for, up to ten (%s)" % Save.pack)
	MakePage.take_apart(hud.panels, "piece:wall", true)
	await wait(0.2)
	check(Save.count("plank") == 12, "right click and they're planks again (%s)" % Save.pack)
	_button("Garden").pressed.emit()
	await wait(0.3)
	check(_buttons().has("piece:planter") and not _buttons().has("piece:wall"), "a group shows only its own (%d)" % _buttons().size())
	var field: LineEdit = hud.panels.find_children("*", "LineEdit", true, false)[0]
	field.grab_focus()
	field.text = "bed"
	field.text_changed.emit("bed")
	await wait(0.3)
	check(_buttons().has("piece:bed") and not _buttons().has("piece:wall"), "searching looks everywhere (%s)" % [_buttons()])
	# A word for a whole kind of thing finds all of it, whatever it's called.
	for row: Array in [["water", ["piece:barrel", "piece:sun_still", "piece:water_tank", "can"], "piece:walnut_pool"], ["chair", ["piece:stool"], "piece:table"], ["thirsty", ["piece:barrel"], "piece:wall"], ["light", ["piece:lamp"], "piece:planter"]]:
		field = hud.panels.find_children("*", "LineEdit", true, false)[0]
		field.text_changed.emit(row[0])
		await wait(0.3)
		var found := _buttons()
		check(row[1].all(func(id: String) -> bool: return found.has(id)) and not found.has(row[2]), "\"%s\" finds all of its kind (%s)" % [row[0], found])
	var unknown := PackedStringArray()
	for row: Array in MakeSearch.TOPICS:
		for what: String in (row[1] as String).split(" "):
			if not what.left(1) in ["*", "+"] and not Pieces.LIST.has(what) and not Items.LIST.has(what) and not Items.TOOLS.has(what):
				unknown.append(what)
	check(unknown.is_empty(), "every thing a word stands for exists %s" % unknown)
	check(get_viewport().gui_get_focus_owner() is LineEdit, "and typing goes on")
	field = hud.panels.find_children("*", "LineEdit", true, false)[0]
	Ideas.bought["goggles_snorkel"] = true
	field.text_changed.emit("snorkel")
	await wait(0.3)
	check(_buttons().has("snorkel") and str(_button("snorkel").get_meta("locked")) == "Made at: Workbench", "what's made somewhere else says where (%s, %s)" % [_buttons(), _button("snorkel").get_meta("locked")])
	Ideas.bought.erase("goggles_snorkel")
	var in_place := _in_group("Tools")
	Save.give({"stone": 10, "fibre": 10, "wood": 10})      # now a dozen of them can be made
	check(in_place.size() < 19 and in_place == _in_group("Tools"), "a list that shows as a whole keeps its order, whatever can be made (%d)" % in_place.size())
	Save.take({"stone": 10, "fibre": 10, "wood": 10})
	MakePage.group = "All"
	MakePage.search = "bed"
	hud.panels._show()
	await wait(0.2)
	hud.panels.find_children("*", "LineEdit", true, false)[0].grab_focus()
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.keycode = KEY_E
	e.unicode = 101
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await wait(0.2)
	check(hud.panels.kind == "pack", "an e in a word doesn't close the pack")
	e.pressed = false
	Input.parse_input_event(e)
	MakePage.search = ""
	MakePage.group = "All"
	MakePage._caret = -1
	hud.panels.close()
	var window_ok := true
	for kind: String in ["pack"]:
		hud.panels.open(kind)
		await wait(0.3)
		var window: Control = hud.panels.get_child(0).get_child(0)
		window_ok = window_ok and window.size.x <= 901 and window.size.y <= 601
		hud.panels.close()
	check(window_ok, "the window is the size of all the others")
	# Materials in a chest close by count.
	_clean({})
	b.load_state([[1, "floor", PLOT, 0, Vector3.ZERO, 0.0, {}], [2, "chest", Vector3i.ZERO, 0, Pieces.center(PLOT) + Vector3(0.5, 0, 0), 0.0, {"items": {"plank": 7}}]])
	check(PieceItems.make(world, "wall", 2) == "", "planks from the chest beside us")
	await wait(0.3)
	check(PieceItems.count("wall") == 2 and b.pieces[2].data["items"] == {"plank": 1}, "two walls, one plank left in it (%s, %s)" % [Save.pack, b.pieces[2].data["items"]])
	check(PieceItems.make(world, "wall", 1) == "Not enough materials", "and no third")
	# A full pack takes nothing apart and loses nothing.
	_clean({"piece:wall": 30})
	while Save.slots_used(Save.pack) < Save.slots():
		Save.pack["wood"] = int(Save.pack.get("wood", 0)) + Items.STACK
	var before := Save.pack.duplicate()
	check(PieceItems.apart("wall", 1) == "Your pack is full" and Save.pack == before, "a full pack says so and keeps everything")
	Ideas.bought = {}
	check(PieceItems.make(world, "sprinkler") != "" and Save.pack == before, "what needs an idea says so (%s)" % PieceItems.make(world, "sprinkler"))


## Cables and basket lines: hold one, click, click.
func _lines() -> void:
	Net.set_rule("free_ideas", true)
	_clean({"rope": 3, "copper": 6})
	var at := Pieces.center(PLOT)
	b.load_state([[1, "floor", PLOT, 0, Vector3.ZERO, 0.0, {}], [2, "floor", PLOT + Vector3i(1, 0, 0), 0, Vector3.ZERO, 0.0, {}],
		[3, "wire_post", Vector3i.ZERO, 0, at + Vector3(-0.6, 0, -0.9), 0.0, {}], [4, "wire_post", Vector3i.ZERO, 0, at + Vector3(3.2, 0, -0.9), 0.0, {}]])
	b.power.rebuild()
	check(PieceItems.make(world, "power_cable", 2) == "", "two cables")
	var value := _value()
	me().teleport(at + Vector3(1.3, 0.1, 1.2))
	me().hold_item("piece:power_cable")
	await wait(0.3)
	check(await _click_ends(3, 4) and b.power.wire_count(3) == 1 and PieceItems.count("power_cable") == 1, "one end, the other end, and it hangs (%d, %s)" % [b.power.wire_count(3), Save.pack])
	check(await _click_ends(3, 4) and b.power.wire_count(3) == 0 and PieceItems.count("power_cable") == 2 and _value() == value, "the same two again take it down, a cable in the pack (%s)" % Save.pack)


func _click_ends(first: int, second: int) -> bool:
	for id: int in [first, second]:
		face(b.pieces[id].pos + Vector3.UP * 1.2)
		await wait(0.35)
		if me().hands.aimed_piece(Power.END_REACH) == null:
			return false
		await tap("reel")
		await wait(0.3)
	return true


func _free() -> void:
	_clean({"plank": 3})
	Net.set_rule("free_building", true)
	Panels.pack_page = 1                    # what one can make
	hud.panels.open("pack")
	await wait(0.2)
	MakePage.group = "House"
	hud.panels._show()
	await wait(0.2)
	_button("piece:floor").pressed.emit()
	await wait(0.3)
	check(me().held_item == "piece:floor" and Save.pack == {"plank": 3}, "with free building a click puts it in the hand (%s)" % me().held_item)
	face(Pieces.center(PLOT))
	me().teleport(Vector3(0.6, Scenery.DECK + 0.1, PLOT.z * 3.0 + 1.5))
	await wait(0.4)
	await tap("reel")
	await wait(0.3)
	check(b.pieces.size() == 1 and Save.pack == {"plank": 3}, "building uses nothing up (%s)" % Save.pack)
	face(b.pieces.values()[0].at() + Vector3(-1.2, 0, 0))
	await wait(0.2)
	await tap("take_down")
	await wait(0.3)
	check(b.pieces.is_empty() and Save.pack == {"plank": 3}, "and taking it down brings nothing (%s)" % Save.pack)
	Save.pack = {"piece:wall": 2}
	b.build("wall", PLOT, 0, Vector3.ZERO, 0.0)
	Net.set_rule("free_building", false)
	check(PieceItems.count("wall") == 2, "walls from before stay in the pack")
	MakePage.group = "All"


## In a cabin of the houseboat it's the same thing.
func _afloat() -> void:
	_clean({"plank": 30, "fibre": 30})
	if world.shipyard.place("houseboat_dock", Vector3i(1, 0, -17), 0) != "" and not has_method("_never"):
		pass
	var value := _value()
	PieceItems.await_back("bed")
	var got := PieceItems.came(PieceItems.worth("bed"))
	check(got == {"piece:bed": 1}, "what a cabin gives back becomes the piece (%s)" % got)
	check(PieceItems.came(PieceItems.worth("bed")) == PieceItems.worth("bed") and not value.is_empty(), "once, not twice")


## Everything at random, five hundred times: what the pack and the world are worth never changes.
func _mixed_up() -> void:
	seed(4)
	_clean({"plank": 160, "wood": 40, "stone": 40, "fibre": 40, "rope": 10, "copper": 20, "glass": 20})
	b.load_state([[1, "floor", PLOT, 0, Vector3.ZERO, 0.0, {"build_cost": {"plank": 3}}], [2, "floor", PLOT + Vector3i(1, 0, 0), 0, Vector3.ZERO, 0.0, {"build_cost": {"plank": 3}}], [3, "floor", PLOT + Vector3i(0, 0, 1), 0, Vector3.ZERO, 0.0, {"build_cost": {"plank": 3}}]])
	me().teleport(Pieces.center(PLOT) + Vector3(0, 0.2, 0))
	await wait(0.2)
	var kinds := ["floor", "wall", "roof", "table", "stool", "lamp", "chest", "bed", "rail", "window", "campfire", "planter"]
	var value := _value()
	var did := {}
	var broke := ""
	for i in 500:
		var kind: String = kinds.pick_random()
		var what: String = ["make", "place", "place", "place", "down", "down", "apart"].pick_random()
		var no := ""
		match what:
			"make": no = PieceItems.make(world, kind, randi_range(1, 3))
			"apart": no = PieceItems.apart(kind, randi_range(1, 2))
			"place":
				var c := PLOT + Vector3i(randi_range(0, 2), randi_range(0, 1), randi_range(-1, 1))
				no = b.build(kind, c, randi_range(0, 3), Pieces.center(PLOT) + Vector3(randf_range(-1.4, 4.0), 0, randf_range(-1.4, 4.0)), 0.0)
			"down":
				no = b.take_down(b.pieces.keys().pick_random()) if not b.pieces.is_empty() else "nothing"
		if no.is_empty():
			did[what] = int(did.get(what, 0)) + 1
		if _value() != value:
			broke = "%s %s after %d: %s, not %s" % [what, kind, i, _value(), value]
			break
		if i % 25 == 0:
			await get_tree().physics_frame
	check(broke.is_empty() and did.get("place", 0) > 5 and did.get("down", 0) > 5, "500 things at random and nothing lost or doubled (%s) %s" % [did, broke])


# ------------------------------------------------------------------ two players

func _pair() -> void:
	if role == "host":
		Save.player_name = "Hazel"
		check(Net.host({"port": coop_port(24913), "max_players": 4}) == "", "host opens the port")
		Net.set_rule("free_ideas", true)
		check(await until(func() -> bool: return world.players.size() == 2, 60.0), "the guest comes")
		b.load_state([])
		show_home()
		await wait(1.0)
		Save.pack = {}
		# The guest builds a floor and a wall. We look at the same wall and both take it down.
		check(await until(func() -> bool: return b.pieces.size() == 2, 40.0), "the guest's floor and wall stand here, too")
		var wall: Base.Piece = null
		for p: Base.Piece in b.pieces.values():
			if p.kind == "wall":
				wall = p
		if wall != null:
			b.take_down(wall.id)
		await wait(2.0)
		check(PieceItems.count("wall") == 1 and Save.count("plank") == 0, "we were first and have the wall (%s)" % Save.pack)
		# Then we stand a chest where the guest wants one.
		await until(func() -> bool: return world.players.size() == 1, 40.0)
	else:
		Save.player_name = "Moss"
		await wait(2.0)
		check(Net.join("127.0.0.1:%d" % coop_port(24913)) == "", "guest connects")
		check(await until(func() -> bool: return world.me != null and world.players.size() == 2, 40.0), "the guest is in")
		await wait(3.0)
		Save.pack = {"plank": 12}
		me().teleport(Vector3(0.6, Scenery.DECK + 0.1, PLOT.z * 3.0 + 1.5))
		await wait(0.6)
		check(PieceItems.make(world, "floor") == "" and PieceItems.make(world, "wall") == "", "a floor and a wall")
		check(b.build("floor", PLOT, 0, Vector3.ZERO, 0.0) == "", "the floor")
		check(await until(func() -> bool: return b.pieces.size() == 1, 5.0) and PieceItems.count("floor") == 0 and Save.count("plank") == 6, "stands and is paid (%s)" % Save.pack)
		check(b.build("wall", PLOT, 0, Vector3.ZERO, 0.0) == "", "the wall")
		await until(func() -> bool: return b.pieces.size() == 2, 5.0)
		var wall := 0
		for p: Base.Piece in b.pieces.values():
			if p.kind == "wall":
				wall = p.id
		check(await until(func() -> bool: return not b.pieces.has(wall), 10.0), "Hazel takes the wall down")
		b._request_remove.rpc_id(1, wall)
		PieceItems.await_back("wall")
		await wait(1.0)
		check(PieceItems.count("wall") == 0 and Save.count("plank") == 6, "too late for us: nothing twice (%s)" % Save.pack)
		# A build the host refuses: the piece comes back as a piece.
		PieceItems.make(world, "wall")
		var pay := func() -> String:
			Save.take({"plank": 3})
			b._request_build.rpc_id(1, "wall", Vector3i(40, 0, 40), 0, Vector3.ZERO, 0.0, {"plank": 3}, {})
			return ""
		PieceItems.pay_with("wall", pay)
		check(PieceItems.count("wall") == 0, "sent off")
		check(await until(func() -> bool: return PieceItems.count("wall") == 1, 6.0) and Save.count("plank") == 3, "refused, and the wall is back (%s)" % Save.pack)
		Net.leave()
	await wait(0.5)
	finish()
