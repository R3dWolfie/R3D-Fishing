class_name FurtherSteps
## After the first steps: the bigger things of the first weeks, from a longer line to
## the lamp burning again. Like the first steps, every one is read from what the save
## and the world already show, so nothing new is stored. They can be done in any
## order; the first one still open is the one the tips talk about.

const STEPS := [
	{"id": "line", "name": "Reach deeper fish", "tip": "At the shop, Ideas then Gear: a longer line reaches Grumpfish and Noodle Eels, and they sell for more"},
	{"id": "helper", "name": "Let a crab dig for you", "tip": "Buy Little helpers in the Workshop row of Ideas. Set a wind-up crab beside a rock and it digs by itself"},
	{"id": "hazelnut", "name": "Dive in the Hazelnut", "tip": "Buy Hazelnut in the Sea row of Ideas and build a Hazel branch on the water beside the pier. It keeps you dry down to 40 m"},
	{"id": "lens", "name": "Find a lens piece", "tip": "The lighthouse in the west is out. Light in your pack ({log}) says where its lens went, and the map ({map}) rings the first piece"},
	{"id": "boat", "name": "Sail a boat", "tip": "Buy Sailing boat in the Sea row of Ideas. Then build a Boat dock on the water beside the pier"},
	{"id": "islander", "name": "Meet an islander", "tip": "Five little islands lie past the bay, each with someone living there. Go and say hello with {interact}"},
	{"id": "present", "name": "Wrap a present", "tip": "Make a gift box by hand and put something in. Then look at a friend or an islander and give it with {interact}"},
	{"id": "sparks", "name": "Run a machine on sparks", "tip": "Buy First sparks in the Power row of Ideas and build a hand crank or a jar beside your kiln or saw. Machines on sparks work faster"},
	{"id": "reef", "name": "Swim into a room of your own", "tip": "Buy Windows and then Rooms under water in Ideas. Aim your hammer at the water, place a pod and swim in"},
	{"id": "night", "name": "Watch a night under the sea", "tip": "West of the pier, a ring of pale pebbles lies on the sea floor. Swim over after sunset and turn your lamp off"},
	{"id": "friend", "name": "Make a friend in the sea", "tip": "Swim close to a manta, turtle or ray with fish in your box and press {bait}. The third fish makes a friend"},
	{"id": "kinds", "name": "Catch 8 kinds of fish", "tip": "The fish log in your pack says where and when each kind bites"},
	{"id": "cafe", "name": "Open a restaurant", "tip": "Buy A restaurant in the Home row of Ideas and put its sign by a table. The sign tells you the rest"},
	{"id": "ribbon", "name": "Win a ribbon", "tip": "The round board by the shop has a new fishing contest every sunset. The best three win ribbons"},
	{"id": "lens2", "name": "Bring back two lens pieces", "tip": "The lighthouse window says where the pieces went. The ring on the map shows the next one"},
	{"id": "walnut", "name": "Build the Walnut", "tip": "The Submarine idea opens a dock for the Walnut. It dives where your air runs out"},
	{"id": "coconut", "name": "Move into the Coconut", "tip": "The Coconut idea is in the Under water row. It's a submarine with a room you furnish, and it takes your home along"},
	{"id": "lamp", "name": "Light the lamp", "tip": "With all four lens pieces back, open the lighthouse door with {interact} and light the lamp"},
]
const KINDS := 8


static func done(world: World, id: String) -> bool:
	match id:
		"line": return Save.gear_level("line") > 0
		"helper": return not world.base.tidy.gatherers.is_empty()
		"hazelnut": return world.shipyard.ships.values().any(func(s: Ship) -> bool: return s.dives())
		"boat": return world.shipyard.ships.values().any(func(s: Ship) -> bool: return not s.dives())
		"islander": return _met_islander(world)
		"sparks": return machine_on_sparks(world)
		"reef": return world.base.pieces.values().any(func(p: Base.Piece) -> bool: return ReefHome.is_room(p.kind) and world.base.reef.can_get_in(p.cell))
		"night": return not Save.nights.seen.is_empty()
		"friend": return float(Save.tally.get("friend", 0)) > 0.0
		"kinds": return Save.log_book.size() >= KINDS
		"cafe": return Save.cafe_served > 0 or world.cafe.places.values().any(func(r: Dictionary) -> bool: return int(r.served) > 0)
		"ribbon": return _has_ribbon()
		"lens": return world.goal.count() > 0 or world.goal.burning
		"lens2": return world.goal.count() >= 2 or world.goal.burning
		"walnut": return _has_ship(world, Ship.WALNUT)
		"present": return float(Save.tally.get("wrapped", 0)) > 0.0
		"coconut": return _has_ship(world, Ship.COCONUT)
		"lamp": return world.goal.burning
	return false


## The first one still open, or STEPS.size() when all are done.
static func current(world: World) -> int:
	for i in STEPS.size():
		if not done(world, STEPS[i].id):
			return i
	return STEPS.size()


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
		if p != null and (Power.KINDS[p.kind].has("speed") or p.kind in [SparkMill.KIND, "water_filter"]) and PowerWords.supplied(power._grid_of[id]):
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
	return String(STEPS[i].tip).format(keys)


## The list for the Lighthouse window, after the first steps are done.
static func fill(col: Control, world: World) -> void:
	var now := current(world)
	if now >= STEPS.size():
		_still_out_there(col)
		return
	var marks := ticks(world)
	col.add_child(UiKit.label("Further out  %d/%d" % [marks.count(true), STEPS.size()], 25, UiKit.INK, false))
	var grid := GridContainer.new()
	grid.columns = 3                                             # it has to fit 900 x 600
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 1)
	col.add_child(grid)
	for i in STEPS.size():
		var row := UiKit.row(grid, 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(FirstSteps.tick_mark(marks[i]))
		row.add_child(UiKit.label(STEPS[i].name, 20, UiKit.INK if i == now else Color(UiKit.INK, 0.55), false))
	if Settings.now.tips:
		var hint := UiKit.label(tip(now), 20, UiKit.SEA.darkened(0.4), false)
		hint.name = "Tip"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(hint)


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
