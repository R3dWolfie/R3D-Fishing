extends Bot
## tools/test.sh cooking

const WORK_AT := Vector3(0, Scenery.DECK, -47.5)
const TABLE_AT := WORK_AT + Vector3.BACK * 4.0
const COUNTER_AT := WORK_AT + Vector3.FORWARD * 3.5
const CHEST_AT := WORK_AT + Vector3.BACK * 8.0
const PORT := 24876

var base: Base
var board: Base.Piece
var table: Base.Piece
var stove: Base.Piece
var chest: Base.Piece
var sync := ""


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	base = world.base
	match role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Save.food = 32
	Save.drink = 42
	Controls.set_menu_open(false)


func _build(kind: String, at: Vector3) -> Base.Piece:
	var id := base._next_id
	Save.give(Pieces.cost_of(kind, 0))
	me().teleport(Vector3(at.x, Scenery.DECK + 0.05, at.z + 1.8))
	var why := base.build(kind, Vector3i.ZERO, 0, at, 0.0)
	await wait(0.22)
	if not why.is_empty() or not base.pieces.has(id):
		check(false, "could not build %s at %s: %s" % [kind, at, why])
		return null
	return base.pieces[id]


func _place_kitchen() -> bool:
	check(base.why_not("stove", Vector3i.ZERO, 0, WORK_AT).contains("Kitchen craft"), "stove requires the Kitchen craft idea")
	check(base.why_not("chopping_board", Vector3i.ZERO, 0, WORK_AT).contains("table"), "a board needs a table or counter before any idea")
	Ideas.grant("kitchen_craft")
	stove = await _build("stove", WORK_AT)
	table = await _build("dinner_table", TABLE_AT)
	var counter := await _build("kitchen", COUNTER_AT)
	chest = await _build("chest", CHEST_AT)
	if counter == null or table == null:
		return false
	board = await _build("chopping_board", counter.pos + Vector3(0.55, 0.93, 0.21))
	var table_board := await _build("chopping_board", table.pos + Vector3.UP * (Base.top_of(table) - table.pos.y))
	if table_board != null:
		base.take_down(table_board.id)
	await wait(0.20)
	var ok := stove != null and board != null and chest != null and table_board != null and not base.pieces.has(table_board.id)
	check(ok, "built the kitchen and boards on both a counter and a dinner table")
	return ok


func _find_pieces() -> void:
	for p: Base.Piece in base.pieces.values():
		match p.kind:
			"stove": stove = p
			"chopping_board": board = p
			"dinner_table": table = p
			"chest": chest = p


func _stock(item: String, n := 1) -> void:
	if item.begins_with("catch:"):
		var i := Cookbook.fish_index(item)
		var w: Vector2 = FishDB.LIST[i].weight
		for j in n:
			Save._bag_fish(i, w.x + (w.y - w.x) * 0.42, true)
		Save.touch()
	else:
		Save.give({item: n})


func _look(p: Base.Piece, at: Vector3, side := Vector3.BACK, settle := 0.19) -> void:
	var target := p.node.to_global(at)
	var feet := p.pos + side * 1.67
	feet.y = Scenery.DECK + 0.04
	me().teleport(feet)
	face(target)
	await wait(settle)
	face(target)


func _empty_hand() -> void:
	for i in Hotbar.SIZE:
		if Save.hotbar[i] == "":
			me().pick(i)
			return
	Hotbar.put(Save.hot, "")
	me().pick(Save.hot)


func _put_item(p: Base.Piece, at: Vector3, item: String, side := Vector3.BACK) -> void:
	me().hold_item(item)
	await _look(p, at, side)
	await tap("reel")
	await wait(0.17)


func _take(p: Base.Piece, at: Vector3, side := Vector3.BACK) -> void:
	await _look(p, at, side)
	await tap("interact")
	await wait(0.17)


func _prep(raw: String) -> bool:
	_stock(raw)
	await _put_item(board, KitchenRules.BOARD, raw)
	for i in KitchenRules.CUTS:
		await tap("reel")
		await wait(0.32)
	var chopped := KitchenRules.board_output(board) == Cookbook.chopped(raw)
	await _take(board, KitchenRules.BOARD)
	return chopped and Save.count(Cookbook.chopped(raw)) > 0


func _mouse_circle(seconds: float) -> void:
	var prev := Vector2(0.0, -31.0)
	var left := seconds
	press("reel")
	await wait(0.19)
	while left > 0.0:
		var at := Vector2(0.0, -31.0).rotated((seconds - left) * TAU * 1.06)
		var motion := InputEventMouseMotion.new()
		motion.relative = at - prev
		me()._unhandled_input(motion)
		prev = at
		left -= get_physics_process_delta_time()
		await get_tree().physics_frame
	press("reel", false)
	await wait(0.22)


func _fuel(item := "wood") -> void:
	_stock(item)
	await _put_item(stove, Vector3(0, 0.41, 0.675), item)


func _solo() -> void:
	Net.play_solo()
	_calm()
	if not await _place_kitchen():
		return
	await _fuel()
	check(KitchenRules.lit(stove) and Save.count("wood") == 0, "wood lights the stove through its door")
	var good := 0
	for id: String in Cookbook.on_stove():          # cold plates are made at a restaurant's pass: tests/cafe.gd
		if await _dish(id):
			good += 1
			if not id in ["glowcap_omelette", "honey_butterbelly", "mixed_pan"]:
				var meal := Cookbook.meal(id, 3)
				if Save.take({meal: 1}):
					base.ask(chest.id, "put", {"paid": {meal: 1}})
	check(good == Cookbook.on_stove().size(), "made all %d dishes through the inputs, including both fallback dishes" % Cookbook.on_stove().size())
	await _ratings()
	await _packed_pan()
	await _receipts_and_saves()
	await _isle_gift()


func _dish(id: String) -> bool:
	var spec: Array = Cookbook.DISHES[id]
	var lane: String = spec[1]
	var pos := KitchenRules.PAN if lane == "pan" else KitchenRules.POT + Vector3.UP * 0.12
	var need: Array = spec[2] if not spec[2].is_empty() else ["pea"]      # one thing alone: two are a dish of your own, see tests/table.gd
	if float(stove.data.get("fire_until", 0.0)) - Clock.now < 18.0:
		await _fuel("charcoal")
	var chopped := await _prep(need[0])
	for i in need.size():
		var item: String = Cookbook.chopped(need[i]) if i == 0 else need[i]
		if i > 0:
			_stock(item)
		await _put_item(stove, pos, item)
	var filled := KitchenRules.get_vessel(stove, lane)
	if filled.is_empty() or filled.food.size() != need.size():
		check(false, "%s filled vessel, state %s, prompt %s" % [id, str(filled), me().hands.prompt])
		return false
	_empty_hand()
	await _look(stove, pos)
	if lane == "pan":
		Clock.now += 3.6
		await tap("reel")
		await wait(0.14)
		Clock.now += 3.3
	else:
		await _mouse_circle(6.7)
		Clock.now += 6.2
	await wait(0.19)
	var wanted := Cookbook.meal(id, 3)
	var output := KitchenRules.output(stove, lane)
	var before := Save.count(wanted)
	await _take(stove, pos)
	var ok := chopped and output == wanted and Save.count(wanted) == before + 1 and Save.kitchen_learned.has(id)
	check(ok, "%s from %s, %s" % [spec[0], lane, "3 stars" if ok else "wanted %s, got %s; vessel %s" % [wanted, output, str(filled)]])
	return ok


func _ratings() -> void:
	if float(stove.data.get("fire_until", 0.0)) - Clock.now < 32.0:
		await _fuel("charcoal")
	var pos := KitchenRules.PAN
	for rate in [2, 1]:
		_stock("egg")
		await _put_item(stove, pos, "egg")
		_empty_hand()
		if rate == 2:
			Clock.now += 1.0
			await tap("reel")
			await wait(0.18)
			Clock.now += 3.2
		else:
			Clock.now += 13.1
		var expected := Cookbook.meal("mixed_pan", rate)
		check(KitchenRules.output(stove, "pan") == expected, "%d stars for %s pan food" % [rate, "an early flip" if rate == 2 else "a dark side"])
		await _take(stove, pos)
	var three := Cookbook.meal("mixed_pan", 3)
	var one := Cookbook.meal("mixed_pan", 1)
	check(Save.count(three) == 1 and Save.count(one) == 1 and Items.LIST[three].food > Items.LIST[one].food and Items.LIST[three].buff_seconds > Items.LIST[one].buff_seconds,
		"stars are separate stacks and raise food and buff time")
	var old_card: String = stove.data.card
	await _look(stove, KitchenRules.CARD)
	await tap("pick_piece")
	await wait(0.17)
	check(stove.data.card != old_card and Save.kitchen_learned.has(stove.data.card), "right mouse turns the in-world card to a known recipe")
	await wait(0.1)
	var goes_in := CafeMenu.needs_text(stove.data.card)
	check(me().hands.prompt == "%s: %s" % [Cookbook.DISHES[stove.data.card][0], goes_in if goes_in else "whatever you have"], "it says the dish and what goes in (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(main.hud.panels.kind == OwnPage.KIND, "E opens the cookbook, with or without a dish of your own in it")
	main.hud.panels.close()
	await wait(0.1)


func _packed_pan() -> void:
	var recipe := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.gives == Cookbook.PREP_PAN)
	for item: String in Save.pack.keys():
		if PieceItems.is_one(item):
			PieceItems.apart(item.trim_prefix("piece:"), 99)       # a board taken down before; the pack is full of meals
	Save.give(Cookbook.PAN_RECIPE.cost)
	var why := base.craft(recipe)
	check(recipe >= 0 and why.is_empty() and Save.count(Cookbook.PREP_PAN) == 1,
		"the workbench recipe makes a prep pan (%s, %s)" % [why, Save.pack])
	_stock("pumpkin")
	await _put_item(board, KitchenRules.BOARD, "pumpkin")
	for i in KitchenRules.CUTS:
		await tap("reel")
		await wait(0.31)
	me().hold_item("prep_pan")
	await _take(board, KitchenRules.BOARD)
	var packed := Cookbook.loaded_pan(Cookbook.chopped("pumpkin"))
	check(Save.count(packed) == 1 and Save.count("prep_pan") == 0 and not board.data.has("board"),
		"holding a prep pan slides the chopped food into it")
	var at := KitchenRules.PAN
	await _put_item(stove, at, packed)
	var pan: Dictionary = KitchenRules.get_vessel(stove, "pan")
	check(Save.count(packed) == 0 and Save.count("prep_pan") == 1 and not pan.is_empty() and pan.food[0].cut,
		"the prep pan tips into the stove pan and comes back empty")
	Clock.now += 14.0
	var meal := KitchenRules.output(stove, "pan")
	var full := Save.pack.duplicate()
	Save.pack = {"stone": Save.slots() * Items.STACK}
	_empty_hand()
	await _take(stove, at)
	check(not meal.is_empty() and KitchenRules.output(stove, "pan") == meal, "a full pack leaves a finished dish where it is")
	Save.pack = full
	await _take(stove, at)


func _receipts_and_saves() -> void:
	var fish := "catch:sprat"
	_stock(fish)
	var exact: Dictionary = Save.bag.back().duplicate()
	await _put_item(board, KitchenRules.BOARD, fish)
	await _take(board, KitchenRules.BOARD)
	check(not Save.bag.is_empty() and Save.bag.back() == exact and not board.data.has("board"),
		"taking an uncut fish returns its exact species, weight and value")
	var count := Save.count("carrot")
	_stock("carrot", 2)
	me().hold_item("carrot")
	await _look(stove, KitchenRules.FIRE)
	var until_fire: float = stove.data.fire_until
	base.kitchen.exchange(stove, "fuel", "fire", "carrot")
	check(Save.count("carrot") == count + 2 and stove.data.fire_until == until_fire,
		"the host rejects a non-fuel item and returns it")
	me().hold_item("carrot")
	await _look(board, KitchenRules.BOARD)
	me().teleport(board.pos + Vector3.BACK * 11.0)
	base.kitchen.exchange(board, "load", "board", "carrot")
	var last: Dictionary = base.kitchen.journal.values().back()
	check(Save.count("carrot") == count + 2 and not board.data.has("board") and last.why == "Come closer", "host refuses out-of-reach food and returns the exact debit")
	await _put_item(board, KitchenRules.BOARD, "carrot")
	last = base.kitchen.journal.values().back().duplicate()
	base.kitchen._exchange.rpc_id(1, board.id, "load", "board", "carrot", -1, last.seq, last.ticket, {})
	await wait(0.19)
	check(board.data.board.cuts == 0 and Save.count("carrot") == count + 1 and base.kitchen.journal.values().back() == last, "a repeated receipt does not move ingredients or pay twice")
	me().hold_item("carrot")
	base.kitchen.exchange(board, "load", "board", "carrot")
	check(Save.count("carrot") == count + 1 and board.data.board.id == "carrot", "a busy board refuses a second ingredient")
	await tap("reel")
	await wait(0.32)
	var full_pack := Save.pack.duplicate()
	Save.pack = {"stone": Save.slots() * Items.STACK}
	_empty_hand()
	await _take(board, KitchenRules.BOARD)
	check(board.data.has("board") and board.data.board.cuts == 1, "a full pack leaves unfinished food on the board")
	Save.pack = full_pack
	_stock("tomato")
	await _put_item(stove, KitchenRules.POT + Vector3.UP * 0.12, "tomato")
	var plate := Cookbook.meal("glowcap_omelette", 3)
	await _put_item(table, KitchenRules.spots(table)[3], plate)
	check(table.data.get("plates", {}).get(3) == plate and not base.why_keep(table.id).is_empty(), "a dinner plate keeps its rating and protects its table")
	var stored := Cookbook.meal("honey_butterbelly", 3)
	Save.take({stored: 1})
	base.ask(chest.id, "put", {"paid": {stored: 1}})
	var snapshot := base.save_state().duplicate(true)
	var journal := base.kitchen.journal.duplicate(true)
	Save.store(false)
	world.save_world()
	world.load_world()
	base.kitchen.send_to(1)
	await wait(0.21)
	_find_pieces()
	Save.load_file()
	check(base.save_state() == snapshot and base.kitchen.journal == journal, "world save preserves fire, a half-cut carrot, raw pot, plate, chest and receipts")
	check(Save.kitchen_learned.size() == Cookbook.on_stove().size() and Save.count(Cookbook.meal("mixed_pan", 2)) == 1, "player save preserves learned recipes and rated stacks")
	base.ask(chest.id, "get", {"items": {stored: 1}})
	check(Save.count(stored) == 1, "three-star food returns from a chest unchanged")
	await _take(table, KitchenRules.spots(table)[3])
	check(table.data.plates.is_empty() and Save.buffs.has("eyes") and Save.food > 50, "E eats a table dish and applies its buff")


func _isle_gift() -> void:
	var quest := world.isles.quests
	var dish := Cookbook.meal("mixed_pan", 3)
	Clock.now = floorf(Clock.now / Clock.DAY) * Clock.DAY + Clock.DAY * 0.28
	world.clock.set_process(false)
	me().hold_item(dish)
	var site: IsleSite = world.isles.sites[0]
	var at: Vector3 = site.actor.schedule(Clock.now).at + Vector3.UP * 0.9
	for side: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		var p := at + side * 2.1
		p.y = world.terrain.height(p.x, p.z) + 0.08
		if p.y > 0.25 and world.isles.open_view(p + Vector3.UP * Player.EYE, at):
			me().teleport(p)
			break
	face(at)
	await wait(0.3)
	await tap("interact")
	var page := await until(func() -> bool: return not quest.panel.is_empty(), 1.3)
	if not page:
		check(false, "opened Purl's present choices")
		return
	var initial: int = quest.local_book().hearts.get("purl", 0)
	var count := Save.count(dish)
	quest.answer(2)
	var stamp := Time.get_ticks_msec()
	await until(func() -> bool: return Time.get_ticks_msec() - stamp > 130, 2.0)
	if quest.panel.is_empty() or quest.panel.picks.is_empty():
		check(false, "found the dish in Purl's present choices")
		return
	var pick: Dictionary = quest.panel.picks[0]
	quest.answer(0)
	await wait(0.24)
	check(pick.action == "present" and pick.cost == {dish: 1} and Save.count(dish) == count - 1
		and quest.local_book().hearts.get("purl", 0) == initial + 2, "Purl accepts the three-star dish and gives two hearts")
	quest.close()


func _host() -> void:
	Net.profile_folder = sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	var error := Net.host({"port": port, "keep_packs": "server"})
	check(error.is_empty(), "opened a local kitchen server with server-kept packs")
	if not error.is_empty():
		return
	_calm()
	if not await _place_kitchen():
		_signal("failed")
		return
	await _fuel("charcoal")
	_stock("tomato")
	await _put_item(stove, KitchenRules.POT + Vector3.UP * 0.12, "tomato")
	_signal("port", str(port))
	var joined := await _await_signal("stir")
	check(joined, "guest joined and is ready to chop")
	if not joined:
		return
	_empty_hand()
	await _look(stove, KitchenRules.POT + Vector3.UP * 0.12)
	await _mouse_circle(5.1)
	var pot: Dictionary = KitchenRules.get_vessel(stove, "pot")
	check(board.data.get("board", {}).get("cuts", 0) == 1 and float(pot.get("turns", 0)) >= 2, "guest chops while host stirs, both change host state")
	_signal("worked")
	var flipped := await until(func() -> bool: return KitchenRules.get_vessel(stove, "pan").has("flip_at"), 15.0)
	check(flipped, "host sees the guest's flip")
	if not flipped:
		return
	_signal("flipped")
	if not await _await_signal("trade"):
		check(false, "guest did not store the dish")
		return
	var meal := Cookbook.meal("mixed_pan", 3)
	await _look(chest, Vector3.UP * 0.6, Vector3.FORWARD)
	base.ask(chest.id, "get", {"items": {meal: 1}})
	check(Save.count(meal) == 1 and chest.data.items.is_empty(), "guest passed a three-star dish to the host through storage")
	await _put_item(table, KitchenRules.spots(table)[0], meal, Vector3.LEFT)
	_signal("host-plate")
	if not await _await_signal("plates"):
		check(false, "guest did not serve")
		return
	var ate: bool = base.kitchen._meals.get(table.id, {}).size() == 1
	var before := Save.drink
	await _take(table, KitchenRules.spots(table)[0], Vector3.LEFT)
	check(ate and base.kitchen._meals.get(table.id, {}).size() == 2 and Save.drink > before + 6.0, "shared meal gives the host a drink bonus at the same table")
	_signal("ate")
	check(await _await_signal("out") and int(board.data.get("board", {}).get("cuts", 0)) == 1,
		"guest left with food still on the board")
	check(await _await_signal("back") and int(board.data.get("board", {}).get("cuts", 0)) == 1,
		"late guest finds the saved board in the same state")
	_signal("done")
	await _await_signal("guest-done")


func _guest() -> void:
	var ready := await until(func() -> bool: return _seen("port") or _seen("failed"), 14.0)
	if not ready or _seen("failed"):
		check(false, "host did not finish placing the kitchen")
		return
	var address := "127.0.0.1:" + FileAccess.get_file_as_string(sync.path_join("port"))
	check(Net.join(address).is_empty(), "connected to the kitchen host")
	if not await _synced():
		return
	_calm()
	_signal("stir")
	_stock("carrot")
	await _put_item(board, KitchenRules.BOARD, "carrot")
	await tap("reel")
	check(await until(func() -> bool: return int(board.data.get("board", {}).get("cuts", 0)) == 1, 2.0), "guest's cut has a replicated pose")
	if not await _await_signal("worked"):
		return
	_stock("egg")
	await _put_item(stove, KitchenRules.PAN, "egg")
	await _look(stove, KitchenRules.PAN)
	_empty_hand()
	await wait(2.95)
	await tap("reel")
	if not await _await_signal("flipped"):
		return
	var snap := KitchenRules.get_vessel(stove, "pan")
	check(snap.has("flip_at") and snap.food[0].id == "egg", "guest sees the food fly through the same host flip timestamp")
	await wait(3.33)
	await _take(stove, KitchenRules.PAN)
	var meal := Cookbook.meal("mixed_pan", 3)
	check(Save.count(meal) == 1 and Save.kitchen_learned.has("mixed_pan"), "guest takes and learns the three-star pan dish")
	Save.give({meal: 1})
	await _look(chest, Vector3.UP * 0.6)
	if Save.take({meal: 1}):
		base.ask(chest.id, "put", {"paid": {meal: 1}})
	var stored := await until(func() -> bool: return chest.data.items.get(meal, 0) == 1, 2.0)
	check(stored, "the rated dish is visible inside the shared chest")
	_signal("trade")
	if not await _await_signal("host-plate"):
		check(false, "host did not serve the shared dish")
		return
	await _put_item(table, KitchenRules.spots(table)[3], meal)
	await _take(table, KitchenRules.spots(table)[3])
	var before := Save.drink
	_signal("plates")
	check(await _await_signal("ate") and Save.drink > before + 6.0, "first diner receives the company bonus when the host eats")
	# Save a paid order before it is sent, as if the link dropped just then.
	_stock("pea")
	Save.take({"pea": 1})
	var key := world.isles.world_id
	Save.kitchen_payment[key] = {"seq": base.kitchen._next, "ticket": "ab".repeat(12), "paid": "pea", "fish": {}}
	await Net.leave_gracefully()
	_signal("out")
	await wait(0.35)
	check(Net.join(address).is_empty(), "rejoined the same kitchen")
	if not await _synced():
		return
	check(Save.count("pea") == 1 and not Save.kitchen_payment.has(key) and Save.kitchen_learned.has("mixed_pan"), "reconnect returns an unaccepted payment and keeps the recipe")
	check(board.data.board.cuts == 1 and stove.data.has("pot"), "chop and pot are still there after leaving")
	_signal("back")
	await _await_signal("done")
	_signal("guest-done")


func _synced() -> bool:
	var ok := await until(func() -> bool: return base.kitchen._next > 0 and is_instance_valid(me()) and base.pieces.size() >= 4, 13.0)
	check(ok, "received kitchen pieces and exchange state")
	if ok:
		_find_pieces()
	return ok


func _await_signal(name: String) -> bool:
	return await until(func() -> bool: return _seen(name), 18.0)


func _seen(name: String) -> bool:
	return FileAccess.file_exists(sync.path_join(name))


func _signal(name: String, value := "ready") -> void:
	var f := FileAccess.open(sync.path_join(name), FileAccess.WRITE)
	f.store_string(value)
	f.close()
