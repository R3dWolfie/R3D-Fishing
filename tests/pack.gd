extends Bot
## The pack, chests and the hotbar: your own order, tidying by kind, dragging, quick moves,
## the hotbar refilling itself, and a guest's chest moves checked on the host.
##   tools/test.sh pack            alone, then a host and a guest
##   tools/test.sh pack --solo     alone only

const PORT := 24727
const SPOT := Vector3(0.6, 1.34, -48.0)
const CHEST_AT := Vector3(1.8, 1.3, -49.4)
const FAR := Vector3(30.0, 1.4, -40.0)

var role := "solo"
var sync := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	Save.player_name = role.capitalize()
	match role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			await _solo()
	finish()


func _panels() -> Panels:
	return main.hud.panels


func _chest() -> Base.Piece:
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == "chest":
			return p
	return null


static func _total(items: Dictionary) -> int:
	var n := 0
	for item: String in items:
		n += int(items[item])
	return n


# Alone

func _solo() -> void:
	Net.play_solo()
	Net.set_rule("free_building", true)
	await wait(0.2)
	world.lurker.set_physics_process(false)
	me().teleport(SPOT)
	_order()
	_layout_follows()
	await _saved()
	await _refill()
	world.base.load_state([[1, "chest", Vector3i.ZERO, 0, CHEST_AT, 0.0, {"items": {"plank": 25, "seed_pea": 4, "pumpkin": 2}}]])
	await wait(0.1)
	await _drags()
	await _quick_moves()
	await _host_checks()
	await _leaves_behind()
	await _words()


func _order() -> void:
	Save.pack = {"wood": 3, "seed_carrot": 2, "charm_star": 1, "tomato": 1, "grilled_fish": 1, "sea_glass_rose": 1, "chair": 1, "weed": 1, "copper": 2}
	Save.pack_slots = []
	var ids := PackOrder.pack()
	check(PackOrder.trimmed(ids) == ["charm_star", "weed", "seed_carrot", "tomato", "grilled_fish", "copper", "wood", "chair", "sea_glass_rose"], "an old save comes out tidied by kind, then name (%s)" % [PackOrder.trimmed(ids)])
	check(ids.size() == Save.slots(), "every place of the pack is there (%d)" % ids.size())
	Save.pack_slots = ["wood", "", "chair", "tomato", "copper", "", "charm_star", "grilled_fish", "seed_carrot", "sea_glass_rose", "weed"]
	PackOrder.tidy_pack()
	check(Save.pack_slots == ["charm_star", "weed", "seed_carrot", "tomato", "grilled_fish", "copper", "wood", "chair", "sea_glass_rose"], "Tidy sorts a messy pack and closes the gaps (%s)" % [Save.pack_slots])
	var kinds := ["rod", "glow_bait", "seed_pea", "pumpkin", "fish_stew", "plank", "pot", "driftwood"]
	var words: Array = kinds.map(func(item: String) -> String: return PackOrder.kind_words(item))
	check(words == ["tools", "bait", "seeds", "crops", "food", "materials", "home things", "finds"], "each kind has its place (%s)" % [words])


func _layout_follows() -> void:
	Save.pack = {"wood": 45, "rope": 2}
	Save.pack_slots = ["rope", "", "wood", "", "wood", "wood"]
	var ids := PackOrder.pack()
	var n := PackOrder.counts(Save.pack, ids)
	check(ids.slice(0, 6) == ["rope", "", "wood", "", "wood", "wood"] and n.slice(0, 6) == [2, 0, 20, 0, 20, 5], "things stay where they were put, gaps and all (%s %s)" % [ids.slice(0, 6), n.slice(0, 6)])
	Save.give({"stone": 3})
	ids = PackOrder.pack()
	check(ids[1] == "stone", "something new takes the first free place (%s)" % [ids.slice(0, 6)])
	Save.take({"rope": 2})
	ids = PackOrder.pack()
	check(ids[0] == "" and ids[1] == "stone" and ids[2] == "wood", "a used-up thing leaves its place, the rest stay (%s)" % [ids.slice(0, 6)])
	Save.give({"wood": 20})
	ids = PackOrder.pack()
	check(ids[3] == "wood" and ids[0] == "", "another stack of wood goes in among the wood (%s)" % [ids.slice(0, 7)])
	ids = PackOrder.swapped(PackOrder.pack(), 1, 8)
	PackOrder.arrange_pack(ids)
	check(PackOrder.pack()[8] == "stone" and PackOrder.pack()[1] == "", "a swap moves the stone to an empty place")


func _saved() -> void:
	Save.pack = {"wood": 30, "rope": 2, "daisy": 3}
	Save.pack_slots = ["daisy", "", "wood", "wood", "", "rope"]
	var before := PackOrder.pack()
	Save.store(false)
	Save.pack_slots = []
	Save.pack = {}
	Save.load_file()
	check(PackOrder.pack() == before, "the order comes back after saving (%s)" % [PackOrder.trimmed(PackOrder.pack())])
	check(Save.profile().get("pack_slots") == Save.pack_slots, "and travels with a pack a server keeps")


## When the last of something in hand is used, the place takes the next of its sort.
func _refill() -> void:
	Save.pack = {"seed_carrot": 1, "seed_pea": 3, "seed_tomato": 2, "plank": 4}
	Save.hotbar = ["rod", "seed_carrot", "", "", "", "", "", "", ""]
	await tap("slot2")
	await wait(0.1)
	check(me().held_item == "seed_carrot", "holds the carrot seeds")
	Save.take({"seed_carrot": 1})
	await wait(0.15)
	check(Save.hotbar[1] in ["seed_pea", "seed_tomato"] and me().held_item == Save.hotbar[1], "the place takes other seeds when the carrots run out (%s)" % [Save.hotbar])
	check(main.hud._hot_name.text.begins_with("Out of carrot seeds"), "and says so over the hotbar: %s" % main.hud._hot_name.text)
	Save.pack = {"grilled_fish": 1, "salted_fish": 2, "carrot": 5, "pot": 1}
	Save.hotbar = ["rod", "grilled_fish", "pot", "", "", "", "", "", ""]
	await tap("slot2")
	await wait(0.1)
	Save.food = 30.0
	await tap("reel")
	await wait(0.15)
	check(Save.hotbar[1] == "salted_fish", "a cooked fish gives way to the nearest other dish, not a raw carrot (%s)" % [Save.hotbar])
	await tap("slot3")
	await wait(0.1)
	Save.take({"pot": 1})
	await wait(0.15)
	check(Save.hotbar[2] == "", "furniture doesn't refill with something else (%s)" % [Save.hotbar])
	Save.pack = {"weed": 1, "spoiled_fish": 2, "seed_pea": 3}
	Save.hotbar = ["rod", "weed", "", "", "", "", "", "", ""]
	await tap("slot2")
	await wait(0.1)
	_panels().open("pack")
	await wait(0.1)
	Save.take({"weed": 1})
	await wait(0.15)
	check(Save.hotbar[1] == "", "moved away in a window is not used up: no refill (%s)" % [Save.hotbar])
	_panels().close()
	check(HotbarRefill.closest("sapling_palm") == "" and HotbarRefill.closest("daisy") == "", "nothing of the same sort left: the place stays empty")
	await tap("slot1")


# Dragging with the mouse

var _down := false


func _mouse(at: Vector2, button := 0, down := false, shift := false, ctrl := false) -> void:
	var event: InputEventMouse
	if button:
		var click := InputEventMouseButton.new()
		click.button_index = button as MouseButton
		click.pressed = down
		_down = down and button == MOUSE_BUTTON_LEFT
		event = click
	else:
		var move := InputEventMouseMotion.new()
		move.relative = Vector2(20, 0)
		event = move
	if _down:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	event.position = at
	event.global_position = at
	get_window().push_input(event, true)
	await get_tree().process_frame


func _drag(from: Control, to: Control) -> void:
	var a := from.get_global_rect().get_center()
	var b := to.get_global_rect().get_center()
	await _mouse(a)
	await _mouse(a, MOUSE_BUTTON_LEFT, true)
	for i in 8:
		await _mouse(a.lerp(b, (i + 1) / 8.0))
	await _mouse(b, MOUSE_BUTTON_LEFT, false)
	await wait(0.15)


func _click(on: Control, shift := false, ctrl := false, button := MOUSE_BUTTON_LEFT) -> void:
	var at := on.get_global_rect().get_center()
	await _mouse(at)
	await _mouse(at, button, true, shift, ctrl)
	await _mouse(at, button, false, shift, ctrl)
	await wait(0.15)


func _place(where: String, item: String, nth := 0) -> Button:
	for b: Button in _panels().find_children("*", "Button", true, false):
		if b.has_meta(where) and b.get_meta("item") == item:
			if nth == 0:
				return b
			nth -= 1
	return null


func _place_at(where: String, i: int) -> Button:
	for b: Button in _panels().find_children("*", "Button", true, false):
		if b.has_meta(where) and b.get_meta(where) == i:
			return b
	return null


func _hot(i: int) -> Control:
	for n: Node in _panels().find_children("*", "PanelContainer", true, false):
		if n.has_meta("hot") and n.get_meta("hot") == i:
			return n
	return null


func _drags() -> void:
	Save.pack = {"wood": 30, "seed_tomato": 3, "rope": 2}
	Save.pack_slots = ["wood", "wood", "seed_tomato", "rope"]
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.hot = 0
	_panels().open("pack")
	await wait(0.2)
	await _drag(_place("pack", "rope"), _place_at("pack", 7))
	check(PackOrder.pack()[7] == "rope" and PackOrder.pack()[3] == "", "dragged the rope to another place in the pack (%s)" % [PackOrder.trimmed(PackOrder.pack())])
	await _drag(_place("pack", "seed_tomato"), _place("pack", "wood"))
	check(PackOrder.pack()[0] == "seed_tomato" and PackOrder.pack()[2] == "wood", "dropping on a full place swaps the two (%s)" % [PackOrder.trimmed(PackOrder.pack())])
	await _drag(_place("pack", "seed_tomato"), _hot(4))
	check(Save.hotbar[4] == "seed_tomato", "dragged onto the hotbar (%s)" % [Save.hotbar])
	await _drag(_hot(4), _hot(6))
	check(Save.hotbar[6] == "seed_tomato" and Save.hotbar[4] == "", "and along it (%s)" % [Save.hotbar])
	await _drag(_hot(6), _place_at("pack", 10))
	check(Save.hotbar[6] == "" and Save.count("seed_tomato") == 3, "dragged off the hotbar back into the pack, nothing lost (%s)" % [Save.hotbar])
	await _click(_place("pack", "rope"), true)
	check(Save.hotbar.has("rope") == Hotbar.fits("rope"), "shift+click puts a thing on the hotbar if it can be held")
	_panels().close()
	# Into a chest and out, onto the very place it was dropped.
	var chest := _chest()
	_panels().open("chest", chest.id)
	await wait(0.2)
	var free := _place_at("chest", 6)
	await _drag(_place("pack", "wood", 0), free)
	check(int(chest.data.items.get("wood", 0)) == 20 and Save.count("wood") == 10, "dragged a stack into the chest (%s)" % [chest.data.items])
	check(PackOrder.pack()[1] == "" and PackOrder.pack()[2] == "wood", "the place it left is the one that empties (%s)" % [PackOrder.trimmed(PackOrder.pack())])
	check(PackOrder.lay_out(chest.data.items, chest.data.get("slots", []), Base.CHEST_SLOTS)[6] == "wood", "it sits where it was dropped (%s)" % [chest.data.get("slots")])
	await wait(0.1)
	await _drag(_place("chest", "pumpkin"), _place_at("pack", 9))
	check(Save.count("pumpkin") == 2 and not chest.data.items.has("pumpkin"), "dragged out of the chest")
	check(PackOrder.pack()[9] == "pumpkin", "into the place it was dropped on (%s)" % [PackOrder.trimmed(PackOrder.pack())])
	await wait(0.1)
	await _drag(_place("chest", "wood"), _place_at("chest", 15))
	var chest_ids := PackOrder.lay_out(chest.data.items, chest.data.get("slots", []), Base.CHEST_SLOTS)
	check(chest_ids[15] == "wood" and chest_ids[6] == "", "a chest keeps its own order too (%s)" % [chest.data.get("slots")])
	_panels()._pw.tidy("chest")
	await wait(0.1)
	check(PackOrder.trimmed(PackOrder.lay_out(chest.data.items, chest.data.get("slots", []), Base.CHEST_SLOTS)) == PackOrder.tidied(chest.data.items, 0), "Tidy sorts the chest (%s)" % [chest.data.get("slots")])
	var kept := chest.data.duplicate(true)
	world.save_world()
	world.load_world()
	await wait(0.1)
	check(_chest() != null and _chest().data.get("slots") == kept.get("slots"), "the chest's order stays after a save")
	_panels().close()


func _quick_moves() -> void:
	var chest := _chest()
	chest.data["items"] = {"plank": 25, "seed_pea": 4}
	chest.data.erase("slots")
	Save.pack = {"wood": 45, "seed_tomato": 3, "seed_carrot": 2, "rope": 2}
	Save.pack_slots = []
	var all := _total(Save.pack) + _total(chest.data.items)
	_panels().open("chest", chest.id)
	await wait(0.2)
	await _click(_place("pack", "wood"))
	check(int(chest.data.items.get("wood", 0)) == 20 and Save.count("wood") == 25, "a click moves one stack (%s)" % [chest.data.items])
	await _click(_place("pack", "wood"), true)
	check(int(chest.data.items.get("wood", 0)) == 45 and Save.count("wood") == 0, "shift+click moves all of it (%s)" % [chest.data.items])
	await _click(_place("pack", "seed_tomato"), false, true)
	check(int(chest.data.items.get("seed_tomato", 0)) == 3 and int(chest.data.items.get("seed_carrot", 0)) == 2 and Save.count("seed_carrot") == 0 and Save.count("rope") == 2, "ctrl+click moves every kind of seed, and only seeds (%s)" % [chest.data.items])
	await _click(_place("chest", "plank"), true)
	check(Save.count("plank") == 25 and not chest.data.items.has("plank"), "shift+click takes all the planks back")
	await _click(_place("chest", "seed_pea"), false, true)
	check(Save.count("seed_pea") == 4 and Save.count("seed_tomato") == 3 and not chest.data.items.has("seed_pea"), "ctrl+click takes every seed")
	check(_total(Save.pack) + _total(chest.data.items) == all, "nothing made or lost on the way (%d of %d)" % [_total(Save.pack) + _total(chest.data.items), all])
	# A full chest takes what fits and gives the rest back.
	chest.data["items"] = {"stone": 20 * Base.CHEST_SLOTS - 5}
	chest.data.erase("slots")
	Save.pack = {"stone": 30}
	_panels().open("chest", chest.id)
	await wait(0.2)
	await _click(_place("pack", "stone"), true)
	check(int(chest.data.items.stone) == 20 * Base.CHEST_SLOTS and Save.count("stone") == 25, "a nearly full chest takes what fits (%s, %d left)" % [chest.data.items.stone, Save.count("stone")])
	await _click(_place("pack", "stone"))
	check(Save.count("stone") == 25, "and a full one takes nothing, nothing lost")
	# Middle click tidies the pack.
	Save.pack = {"wood": 5, "seed_pea": 2, "tomato": 1}
	Save.pack_slots = ["wood", "", "tomato", "", "seed_pea"]
	_panels().open("pack")
	await wait(0.2)
	await _click(_place("pack", "tomato"), false, false, MOUSE_BUTTON_MIDDLE)
	check(Save.pack_slots == ["seed_pea", "tomato", "wood"], "the middle mouse button tidies (%s)" % [Save.pack_slots])
	_panels().close()


## What doesn't fit stays behind, and the line about it is still there after the window was drawn again.
func _leaves_behind() -> void:
	var b := world.base
	Net.set_rule("free_building", false)
	Save.pack = {}
	for item: String in Items.LIST:
		if Save.slots_used(Save.pack) < Save.slots() - 1 and not FindData.is_chart(item) and not Items.LIST[item].has("piece") and not item in ["grilled_fish", "baked_potato"]:
			Save.pack[item] = 1
	Save.pack["grilled_fish"] = Items.STACK - 1
	b.load_state([[1, "chest", Vector3i.ZERO, 0, CHEST_AT, 0.0, {"items": {"grilled_fish": 9}}], [2, "campfire", Vector3i.ZERO, 0, CHEST_AT + Vector3(-1.4, 0, 0), 0.0, {"out": {"grilled_fish": 5, "baked_potato": 2}}]])
	await wait(0.1)
	var rest := "Your pack is full. The rest stays here"
	_panels().open("station", 2)
	await wait(0.2)
	for one: Button in _panels().find_children("*", "Button", true, false):
		if one.text == "Take all":
			one.pressed.emit()
			break
	await wait(0.3)
	check(Save.count("grilled_fish") == Items.STACK and int(b.pieces[2].data.out.grilled_fish) == 4 and _panels()._info.text == rest, "the fire keeps what doesn't fit, and the window says so (%s, %s, \"%s\")" % [Save.count("grilled_fish"), b.pieces[2].data.get("out"), _panels()._info.text])
	_panels().close()
	Save.pack["grilled_fish"] = Items.STACK - 1
	_panels().open("chest", 1)
	await wait(0.2)
	await _click(_place("chest", "grilled_fish"))
	await wait(0.3)
	check(Save.count("grilled_fish") == Items.STACK and int(b.pieces[1].data["items"].grilled_fish) == 8 and _panels()._info.text == rest, "the chest too (\"%s\")" % _panels()._info.text)
	_panels()._noted -= 2600
	_panels()._stale = true
	await wait(0.2)
	check(_panels()._info.text != rest, "and after a moment it's the usual line again")
	_panels().close()
	# A wall that has no place as a wall turns into its planks, and says that.
	var was: String = Settings.now.key_set
	Settings.put("key_set", "block")
	var said: Array[String] = []
	var hear := func(t: String) -> void: said.append(t)
	b.said.connect(hear)
	b.load_state([[1, "wire_post", Vector3i.ZERO, 0, CHEST_AT, 0.0, {}]])
	await wait(0.1)
	var cost := Pieces.cost_of("wire_post", 0)
	for item: String in cost:
		Save.pack.erase(Save.pack.keys()[0])
		Save.pack[item] = 1
	while Save.slots_used(Save.pack) < Save.slots():
		for item: String in Items.LIST:
			if not Save.pack.has(item) and not FindData.is_chart(item) and not Items.LIST[item].has("piece"):
				Save.pack[item] = 1
				break
	check(b.take_down(1).is_empty(), "a post comes down with a full pack")
	await wait(0.2)
	check(Save.count("piece:wire_post") == 0 and cost.keys().all(func(item: String) -> bool: return Save.count(item) == 1 + int(cost[item])) and said == ["No room for it in your pack, so you get what it's made of"], "as its materials, with a word about it %s" % [said])
	said.clear()
	b.load_state([[1, "wire_post", Vector3i.ZERO, 0, CHEST_AT, 0.0, {}]])
	Save.pack = {}
	check(b.take_down(1).is_empty(), "with room for it")
	await wait(0.2)
	check(Save.count("piece:wire_post") == 1 and said.is_empty(), "it's a post again, and nothing to say %s" % [said])
	b.said.disconnect(hear)
	b.load_state([[1, "chest", Vector3i.ZERO, 0, CHEST_AT, 0.0, {"items": {"plank": 10}}]])
	await wait(0.1)
	Settings.put("key_set", was)
	Net.set_rule("free_building", true)


## Odd requests to the host change nothing and lose nothing.
func _host_checks() -> void:
	var chest := _chest()
	var b := world.base
	chest.data["items"] = {"plank": 10}
	b.ask(chest.id, "put", {"paid": {"plank": -10}})
	await wait(0.1)
	check(chest.data.items == {"plank": 10}, "a put of less than nothing is refused (%s)" % [chest.data.items])
	b.ask(chest.id, "get", {"items": "plank"})
	b.ask(chest.id, "get", {"items": {"plank": -3}})
	b.ask(chest.id, "arrange", {"slots": "plank"})
	b.ask(chest.id, "arrange", {"slots": [3, 4]})
	await wait(0.1)
	check(chest.data.items == {"plank": 10}, "nonsense asks are ignored (%s)" % [chest.data.items])
	Save.pack = {}
	b.ask(chest.id, "get", {"items": {"plank": 6}})
	b.ask(chest.id, "get", {"items": {"plank": 6}})
	await wait(0.1)
	check(Save.count("plank") == 10 and chest.data.items.is_empty(), "asking twice gives what's there and no more")
	b.ask(chest.id, "arrange", {"slots": ["made_up", "", "plank"]})
	await wait(0.1)
	check(chest.data.get("slots") == [], "an order is checked against what's really inside (%s)" % [chest.data.get("slots")])
	check(PackOrder.chest_words(chest) == "  ·  empty", "an empty chest says so")
	chest.data["items"] = {"plank": 30, "rope": 2}
	check(PackOrder.chest_words(chest) == "  ·  3/%d: plank, rope" % Base.CHEST_SLOTS, "a chest says how full it is and what's mostly in it: " + PackOrder.chest_words(chest))


# Two players: the guest's moves are checked on the host

func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens the port")
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	me().teleport(SPOT + Vector3(-2, 0, 0))
	world.base.load_state([[1, "chest", Vector3i.ZERO, 0, CHEST_AT, 0.0, {"items": {"plank": 30, "seed_pea": 5}}]])
	show_home()
	await wait(0.2)
	var chest := _chest()
	check(chest != null, "a chest stands by the pier")
	if chest == null:
		return
	check(await until(func() -> bool: return world.players.size() == 2, 25.0), "guest joins")
	check(await until(func() -> bool: return int(chest.data.items.get("wood", 0)) == 40, 30.0), "the guest's shift+click put all the wood in (%s)" % [chest.data.items])
	check(await until(func() -> bool: return chest.data.get("slots", []).size() > 0 and chest.data.slots[0] == "seed_tomato", 30.0), "the guest tidied the chest (%s)" % [chest.data.get("slots")])
	check(await until(func() -> bool: return world.players.size() == 1, 60.0), "guest leaves")
	var items: Dictionary = chest.data.items
	check(not items.has("stone") and int(items.get("plank", 0)) == 30, "what the guest tried from far away never went in (%s)" % [items])


func _guest() -> void:
	await wait(3.0)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and world.players.size() == 2 and _chest() != null, 20.0), "guest is in and sees the chest")
	if _chest() == null:
		return
	world.lurker.set_physics_process(false)
	var chest := _chest()
	me().teleport(SPOT)
	await wait(0.6)
	Save.pack = {"wood": 40, "seed_tomato": 3, "stone": 6}
	_panels().open("chest", chest.id)
	await wait(0.3)
	await _click(_place("pack", "wood"), true)
	check(await until(func() -> bool: return int(chest.data.items.get("wood", 0)) == 40, 5.0) and Save.count("wood") == 0, "shift+click puts all the wood in the host's chest")
	await wait(0.2)
	await _click(_place("pack", "seed_tomato"), false, true)
	check(await until(func() -> bool: return int(chest.data.items.get("seed_tomato", 0)) == 3, 5.0), "ctrl+click puts every seed in")
	await wait(0.2)
	await _click(_place("chest", "seed_pea"), true)
	check(await until(func() -> bool: return Save.count("seed_pea") == 5, 5.0), "shift+click takes the pea seeds out")
	await wait(0.2)
	_panels()._pw.tidy("chest")
	check(await until(func() -> bool: return chest.data.get("slots", []).size() > 0 and chest.data.slots[0] == "seed_tomato", 5.0), "Tidy sorts the host's chest (%s)" % [chest.data.get("slots")])
	_panels().close()
	# From far away the host refuses, and what was sent comes back.
	me().teleport(FAR)
	await wait(0.6)
	var before := _total(Save.pack)
	if Save.take({"stone": 6}):
		world.base.ask(chest.id, "put", {"paid": {"stone": 6}})
	check(await until(func() -> bool: return Save.count("stone") == 6, 5.0), "a put from far away comes back whole")
	world.base.ask(chest.id, "get", {"items": {"plank": 30}})
	await wait(0.6)
	check(Save.count("plank") == 0 and _total(Save.pack) == before, "and nothing comes out from far away")
	# Many quick puts: some may be refused, none are lost.
	me().teleport(SPOT)
	await wait(0.6)
	Save.give({"rope": 10})
	var rope_before := Save.count("rope") + int(chest.data.items.get("rope", 0))
	for i in 5:
		if Save.take({"rope": 2}):
			world.base.ask(chest.id, "put", {"paid": {"rope": 2}})
	await wait(1.2)
	check(Save.count("rope") + int(chest.data.items.get("rope", 0)) == rope_before, "five puts at once: every rope is either in the chest or back in the pack (%d + %d)" % [Save.count("rope"), int(chest.data.items.get("rope", 0))])
	world.base.ask(chest.id, "get", {"items": {"rope": 10}})
	await wait(0.6)
	Save.take({"stone": 6})
	Net.leave()
	await wait(0.3)


## Every line the pack and chest windows say fits on the line under the window.
func _words() -> void:
	var chest := _chest()
	chest.data["items"] = {}
	_panels().open("chest", chest.id)
	await wait(0.2)
	var pw := _panels()._pw
	var longest := ""
	for item: String in Items.LIST:
		for where: String in ["pack", "chest"]:
			var line := pw._about(where, item)
			if UiKit.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x > UiKit.FONT.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x:
				longest = line
	for line: String in [pw._hint(), "Sorts by kind: tools, bait, seeds, crops, food, materials, home, finds", "Out of %s, %s next" % ["prep pan of sunflower honey", "prep pan of glowcap honey"]]:
		if UiKit.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x > UiKit.FONT.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x:
			longest = line
	check(UiKit.FONT.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x <= 856.0, "the longest line fits: " + longest)
	var card: Control = _panels().get_child(0).get_child(0)
	check(card.size.x <= 901.0 and card.size.y <= 601.0, "the chest window fits in 900x600 (%v)" % card.size)
	_panels().close()
