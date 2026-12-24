class_name FurtherSteps
## After the first steps: the bigger things of the first weeks, from a longer line to
## the lamp burning again. Like the first steps, every one is read from what the save
## and the world already show, so nothing new is stored. Three are shown at a time: one
## about the restaurant, one about the lens and one about gear or home. When one is done
## the next of its lane comes up, and a lane that has run out makes room for the others.

const LANES := ["table", "light", "home"]
const STEPS := [
	{"id": "cafe", "lane": "table", "idea": "cafe", "pic": "piece:cafe_sign", "name": "Open a restaurant", "buy": "Buy A restaurant in the Home row of Ideas", "tip": "Put the restaurant sign by a table. The sign tells you the rest"},
	{"id": "lens", "lane": "light", "pic": "lens", "name": "Find a lens piece", "gear": "tank", "buy": "Buy a bigger air tank in Gear", "tip": "The map ({map}) rings the first lens piece, about 30 m down"},
	{"id": "line", "lane": "home", "pic": "rod", "name": "Reach deeper fish", "tip": "At the shop, Ideas then Gear: a longer line reaches Grumpfish and Noodle Eels, and they sell for more"},
	{"id": "helper", "lane": "home", "idea": "little_helpers", "pic": "piece:windup_crab", "name": "Let a crab dig for you", "buy": "Buy Little helpers in the Workshop row of Ideas", "tip": "Set a wind-up crab beside a rock and it digs by itself"},
	{"id": "hazelnut", "lane": "home", "idea": "hazelnut", "pic": "ship:hazelnut", "name": "Dive in the Hazelnut", "buy": "Buy Hazelnut in the Sea row of Ideas", "tip": "Build a Hazel branch on the water beside the pier. Its little submarine keeps you dry down to 40 m"},
	{"id": "kinds", "lane": "table", "pic": "fish:2", "name": "Catch 8 kinds of fish", "tip": "Every kind of fish makes another dish. The fish log in your pack says where and when each one bites"},
	{"id": "boat", "lane": "home", "idea": "acorn", "pic": "ship:acorn", "name": "Sail a boat", "buy": "Buy Acorn in the Sea row of Ideas", "tip": "Build a Boat dock on the water beside the pier. Then look at the dock and press {interact}"},
	{"id": "shells", "lane": "table", "pic": "piece:cafe_pass", "name": "Get three shells for the restaurant", "tip": "Happy guests bring shells to your sign. Good dishes, a cosy room and a longer menu all help"},
	{"id": "reef", "lane": "home", "idea": "pods", "pic": "piece:pod", "name": "Swim into a room of your own", "buy": "Buy Windows and then Rooms under water in Ideas", "tip": "Aim your hammer at the water, place a pod and swim in"},
	{"id": "sparks", "lane": "home", "idea": "first_sparks", "pic": "piece:hand_crank", "name": "Run a machine on sparks", "buy": "Buy First sparks in the Power row of Ideas", "tip": "Build a hand crank or a jar beside your kiln or saw. Machines on sparks work faster"},
	{"id": "islander", "lane": "around", "pic": "charm_heart", "name": "Meet an islander", "tip": "Five little islands lie past the bay, each with someone living there. Say hello with {interact}, and one day they come to eat at your restaurant"},
	{"id": "crumpet", "lane": "around", "pic": "honey_apple", "name": "Climb on the old turtle", "tip": "The green hill with a tree on it, out in the water, is a turtle. Go right up to it and press {interact}"},
	{"id": "friend", "lane": "around", "pic": "charm_fish", "name": "Make a friend in the sea", "tip": "Swim close to a manta, turtle or ray with fish in your box and press {bait}. The third fish makes a friend"},
	{"id": "night", "lane": "around", "pic": "charm_moon", "name": "Watch a night under the sea", "tip": "West of the pier, a ring of pale pebbles lies on the sea floor. Swim over after sunset and turn your lamp off"},
	{"id": "present", "lane": "around", "pic": "gift_box", "name": "Wrap a present", "tip": "Make a gift box by hand and put something in. Then look at a friend or an islander and give it with {interact}"},
	{"id": "ribbon", "lane": "around", "pic": "piece:gold_ribbon", "name": "Win a ribbon", "tip": "The round board by the shop has a new fishing contest every sunset. The best three win ribbons"},
	{"id": "lens2", "lane": "light", "pic": "lens", "name": "Bring back two lens pieces", "tip": "The map ({map}) rings the next lens piece. The Lighthouse window in your pack says how to get down there"},
	{"id": "walnut", "lane": "light", "idea": "walnut", "pic": "ship:walnut", "name": "Build the Walnut", "buy": "Buy Walnut in the Sea row of Ideas", "tip": "Build its dock beside the pier. The Walnut dives where your air runs out"},
	{"id": "balloon", "lane": "home", "idea": "balloon", "pic": "ship:balloon", "name": "Float over the islands", "buy": "Buy Dandelion in the Sea row of Ideas", "tip": "Put a balloon stage on the beach. Every height has its own wind, the dial says which"},
	{"id": "coconut", "lane": "home", "idea": "coconut", "pic": "ship:coconut", "name": "Move into the Coconut", "buy": "Buy Coconut in the Under water row of Ideas", "tip": "Build its dock on the water. It's a submarine with a room you furnish, and it takes your home along"},
	{"id": "lamp", "lane": "light", "pic": "piece:wall_lantern", "name": "Light the lamp", "tip": "With all four lens pieces back, open the lighthouse door with {interact} and light the lamp"},
]
const KINDS := 8
const SHELLS := 3


static func done(world: World, id: String) -> bool:
	match id:
		"line": return Save.gear_level("line") > 0
		"helper": return not world.base.tidy.gatherers.is_empty()
		"hazelnut": return world.shipyard.ships.values().any(func(s: Ship) -> bool: return s.dives())
		"boat": return world.shipyard.ships.values().any(func(s: Ship) -> bool: return not s.dives())
		"islander": return _met_islander(world)
		"crumpet": return bool(Save.crumpet.get("met", false))
		"sparks": return machine_on_sparks(world)
		"reef": return world.base.pieces.values().any(func(p: Base.Piece) -> bool: return ReefHome.is_room(p.kind) and world.base.reef.can_get_in(p.cell))
		"night": return not Save.nights.seen.is_empty()
		"friend": return float(Save.tally.get("friend", 0)) > 0.0
		"kinds": return Save.log_book.size() >= KINDS
		"shells": return world.cafe.best_shells() >= SHELLS
		"cafe": return Save.cafe_served > 0 or world.cafe.places.values().any(func(r: Dictionary) -> bool: return int(r.served) > 0)
		"ribbon": return _has_ribbon()
		"lens": return world.goal.count() > 0 or world.goal.burning
		"lens2": return world.goal.count() >= 2 or world.goal.burning
		"walnut": return _has_ship(world, Ship.WALNUT)
		"present": return float(Save.tally.get("wrapped", 0)) > 0.0
		"coconut": return _has_ship(world, Ship.COCONUT)
		"balloon": return _has_ship(world, Ship.BALLOON)
		"lamp": return world.goal.burning
	return false


## The three things to do next: the first open step of each lane, then whatever else is open.
static func next(world: World) -> Array[int]:
	var open: Array[int] = []
	for i in STEPS.size():
		if not done(world, STEPS[i].id):
			open.append(i)
	var out: Array[int] = []
	for lane: String in LANES:
		for i in open:
			if STEPS[i].lane == lane:
				out.append(i)
				break
	for around: bool in [true, false]:            # the ones without a lane wait for a free place
		for i in open:
			if out.size() < LANES.size() and i not in out and (STEPS[i].lane == "around") == around:
				out.append(i)
	return out


## The first of them, or STEPS.size() when all are done.
static func current(world: World) -> int:
	var now := next(world)
	return now[0] if not now.is_empty() else STEPS.size()


## The ideas the steps are talking about: their cards show even in a row nobody has opened.
static func ideas(world: World) -> Array:
	return next(world).map(func(i: int) -> String: return STEPS[i].get("idea", ""))


static func ticks(world: World) -> Array:
	return STEPS.map(func(s: Dictionary) -> bool: return done(world, s.id))


static func _met_islander(world: World) -> bool:
	var book := world.isles.quests.local_book()
	return not book.talked.is_empty() or not book.hearts.is_empty() or not book.progress.is_empty()


## A machine standing on a grid that has a crank, wheel, flower or jar to give it sparks.
## Read from the grids every player keeps, like the lines on the pieces themselves.
static func machine_on_sparks(world: World) -> bool:
	var power := world.base.power
	for id: int in power._grid_of:
		var p: Base.Piece = power.devices.get(id)
		if p != null and (Power.KINDS.get(p.kind, {}).has("speed") or p.kind in [SparkMill.KIND, "water_filter"]) and PowerWords.supplied(power._grid_of[id]):
			return true
	return false


static func _has_ribbon() -> bool:
	if float(Save.tally.get("ribbons", 0)) > 0.0:
		return true
	for tags: Variant in Save.contest_ribbons.values():
		if tags is Array and not tags.is_empty():
			return true
	return false


static func _has_ship(world: World, kind: String) -> bool:
	for ship: Ship in world.shipyard.ships.values():
		if ship.kind == kind:
			return true
	return false


## A step's tip with the player's own keys in it.
static func tip(i: int) -> String:
	var keys := {}
	for action: String in ["interact", "bait", "log", "map"]:
		keys[action] = Controls.key(action)
	# Once the idea is bought only the rest of it is left to say.
	var has_it := Save.gear_level(STEPS[i].gear) > 0 if STEPS[i].has("gear") else Ideas.has(STEPS[i].get("idea", ""))
	var buy: String = STEPS[i].get("buy", "") if not has_it else ""
	return (buy + ". " if buy else "") + String(STEPS[i].tip).format(keys)


static func tip_of(id: String) -> String:
	for i in STEPS.size():
		if STEPS[i].id == id:
			return tip(i)
	return ""


## What to do next, for the Lighthouse window, after the first steps are done.
static func fill(col: Control, world: World, icons: Icons = null) -> void:
	var now := next(world)
	if now.is_empty():
		_still_out_there(col)
		return
	col.add_child(UiKit.label("What's next", 25, UiKit.INK, false))
	for i in now:
		var row := UiKit.row(col, 12)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if icons != null:
			row.add_child(icons.rect(STEPS[i].pic, 46))
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_theme_constant_override("separation", -2)
		row.add_child(words)
		words.add_child(UiKit.label(STEPS[i].name, 21, UiKit.INK, false))
		if Settings.now.tips:
			var hint := UiKit.label(tip(i), 18, UiKit.SEA.darkened(0.4), false)
			hint.name = "Tip"
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.add_child(hint)


## Everything on the list done: the achievements nearest to done, so there's always a next thing.
static func _still_out_there(col: Control) -> void:
	var open: Array = []
	for id: String in Wardrobe.TROPHIES:
		var trophy: Dictionary = Wardrobe.TROPHIES[id]
		if Save.trophies.has(id):
			continue
		var have := float(Save.tally.get(trophy.count, 0))
		open.append([have / maxf(1.0, float(trophy.goal)), id, have])
	if open.is_empty():
		return
	open.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	col.add_child(UiKit.label("Still out there", 25, UiKit.INK, false))
	for row: Array in open.slice(0, 4):
		var trophy: Dictionary = Wardrobe.TROPHIES[row[1]]
		var wear := Wardrobe.rewards(row[1])
		var prize := ", wins the %s" % Wardrobe.CLOTHES[wear[0]].name.to_lower() if not wear.is_empty() else ""
		col.add_child(UiKit.label("%s  %d/%d%s" % [trophy.about, mini(int(row[2]), int(trophy.goal)), int(trophy.goal), prize], 20, UiKit.INK.lightened(0.1), false))
	if Settings.now.tips:
		col.add_child(UiKit.label("Character, Achievements has the rest", 18, UiKit.SEA.darkened(0.4), false))
