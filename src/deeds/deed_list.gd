class_name DeedList
## Every little achievement, in one table. The first block is the way to the lighthouse, from the
## first fish to the lamp: the book's bar and its first line follow that one (BookPage.TRUNK).
##
## up: the one it needs. It's in sight, and may be suggested, once that one is done.
## own: read from this player's save, so everybody has their own. The rest belong to the world.
## trophy: an achievement of the save that also brings something to wear, see Wardrobe.TROPHIES.
## next: one short sentence, what to do for it, two lines in the book at most. idea: what has to
## be bought first, says itself. count and goal: how far it is, for one without a trophy.
##
## A new one is a line here, its place in BookPage.KINDS and, when it isn't a trophy, a line in `done`.

const LIST := [
	# The way to the lighthouse
	{"id": "fish", "up": "", "own": true, "pic": "@sprat", "name": "First fish", "next": "Hold {use} to cast. Press it again when the float goes under"},
	{"id": "sell", "up": "fish", "own": true, "pic": "piece:farm_stand", "name": "First sale", "next": "The shop on the beach buys fish"},
	{"id": "idea", "up": "sell", "pic": "piece:window", "name": "First idea", "next": "Buy one at the shop. It lets you make new things"},
	{"id": "tank", "up": "idea", "own": true, "pic": "air_bottle", "name": "A longer breath", "next": "Walk into the sea. The shop has bigger air tanks, under Gear"},
	{"id": "lens", "up": "tank", "pic": "lens", "name": "First lens piece", "next": "It shines out of the sea at night, in the east"},
	{"id": "lens2", "up": "lens", "pic": "lens", "name": "Second lens piece", "next": "It shines at night, far out in the north west"},
	{"id": "walnut", "up": "lens2", "idea": "walnut", "pic": "ship:walnut", "name": "The Walnut", "next": "Build its dock by the pier. It goes far down"},
	{"id": "lens4", "up": "lens2", "trophy": "lens", "pic": "lens", "next": "Two more shine out of the deep, one after the other"},
	{"id": "lamp", "up": "lens4", "pic": "piece:wall_lantern", "name": "The light is back", "next": "Go up to the lighthouse and light the lamp"},
	# Fishing
	{"id": "ten", "up": "fish", "trophy": "first_ten", "pic": "@butterbelly", "next": "Catch 10 fish"},
	{"id": "line", "up": "ten", "own": true, "pic": "rod", "name": "A longer line", "next": "The shop has longer lines, under Gear"},
	{"id": "kinds", "up": "line", "own": true, "pic": "@noodle_eel", "name": "Eight kinds of fish", "next": "Fish at other depths and other hours"},
	{"id": "ribbon", "up": "sell", "own": true, "pic": "piece:gold_ribbon", "name": "First ribbon", "next": "There's a contest by the shop every evening"},
	{"id": "hundred", "up": "ribbon", "trophy": "hundred", "pic": "@lampion", "next": "Catch 100 fish"},
	{"id": "big_one", "up": "hundred", "trophy": "big_one", "pic": "@moonjaw", "next": "Catch a fish of 40 kg"},
	# The old ones: somebody on an island always knows a bit about each
	{"id": "old_mayor", "up": "line", "trophy": "old_mayor", "pic": "@old_mayor", "next": "Marm on Kettle Bank is missing a cake. Go and ask"},
	{"id": "old_mother", "up": "old_mayor", "trophy": "old_mother", "pic": "@old_mother", "next": "Tuck on Bobbin Hill has measured something. Go and ask"},
	{"id": "old_thief", "up": "islander", "trophy": "old_thief", "pic": "@old_thief", "next": "Purl on Threadwind keeps losing hats. Go and ask"},
	{"id": "old_sunday", "up": "old_thief", "trophy": "old_sunday", "pic": "@old_sunday", "next": "Wicket on Wickwater rowed into something soft. Go and ask"},
	{"id": "old_kettle", "up": "old_sunday", "trophy": "old_kettle", "pic": "@old_kettle", "next": "Marm on Kettle Bank wants her kettle back. Go and ask"},
	{"id": "old_nobody", "up": "old_kettle", "trophy": "old_nobody", "pic": "@old_nobody", "next": "Moth on Velvet Brim has seen nobody. Go and ask"},
	# Boats and submarines
	{"id": "boat", "up": "idea", "idea": "acorn", "pic": "ship:acorn", "name": "First boat", "next": "Put a boat dock at the pier and build the boat there"},
	{"id": "islander", "up": "boat", "own": true, "pic": "charm_heart", "name": "An islander", "next": "Sail to one of the islands and say hello"},
	{"id": "crumpet", "up": "islander", "own": true, "pic": "honey_apple", "name": "The old turtle", "next": "That green hill in the water is a turtle"},
	{"id": "hazelnut", "up": "boat", "idea": "hazelnut", "pic": "ship:hazelnut", "name": "First submarine", "next": "Build a Hazel branch on the water by the pier"},
	{"id": "deep", "up": "hazelnut", "trophy": "deep", "pic": "dive_watch", "next": "Go down to 100 m"},
	{"id": "coconut", "up": "deep", "idea": "coconut", "pic": "ship:coconut", "name": "The Coconut", "next": "Build its dock on the water. You can live in it"},
	{"id": "balloon", "up": "islander", "idea": "balloon", "pic": "ship:balloon", "name": "The Dandelion", "next": "Put a balloon stage on the beach, under open sky"},
	# Under water
	{"id": "reef", "up": "tank", "idea": "pods", "pic": "piece:pod", "name": "A room under water", "next": "Put a pod on the sea floor and swim in"},
	{"id": "night", "up": "reef", "own": true, "pic": "charm_moon", "name": "A night below", "next": "After sunset, swim to the pale pebbles west of the pier"},
	{"id": "nightblooms", "up": "night", "trophy": "nightblooms", "pic": "@nightbloom", "next": "Catch 5 Nightblooms"},
	{"id": "friend", "up": "tank", "trophy": "friend", "pic": "charm_fish", "next": "Give a manta or a turtle three fish"},
	{"id": "treasure", "up": "friend", "trophy": "sea_pilot", "pic": "charm_compass", "next": "Bottles at sea hold charts. Dig where they say"},
	{"id": "tide_cap", "up": "treasure", "trophy": "sea_tailor", "pic": "driftwood", "next": "Another chest has a cap in it"},
	# More fish
	{"id": "echo", "up": "lens", "trophy": "echo", "pic": "@echo", "next": "Catch an Echo, far down"},
	{"id": "all_kinds", "up": "echo", "trophy": "all_kinds", "pic": "@prismit", "next": "Catch every kind of fish"},
	{"id": "twains", "up": "kinds", "trophy": "twains", "pic": "@twain", "next": "Catch 12 Twains"},
	{"id": "grumpy", "up": "twains", "trophy": "grumpy", "pic": "@grumpfish", "next": "Catch 10 Grumpfish"},
	{"id": "gobs", "up": "grumpy", "trophy": "gobs", "pic": "@lantern_gob", "next": "Catch 5 Lantern Gobs"},
	{"id": "seller", "up": "line", "trophy": "seller", "pic": "$", "next": "Sell fish for $1000"},
	{"id": "rich", "up": "seller", "trophy": "rich", "pic": "$", "next": "Have $2000 at once"},
	# A place of your own
	{"id": "wood", "up": "fish", "own": true, "pic": "wood", "name": "First wood", "next": "Pick up driftwood and stones on the beach"},
	{"id": "tool", "up": "wood", "own": true, "pic": "axe", "name": "First tool", "next": "Open your pack with {log} and make an axe"},
	{"id": "bench", "up": "tool", "pic": "piece:workbench", "name": "A workbench", "next": "Make one in your pack and put it down"},
	{"id": "roof", "up": "bench", "pic": "piece:roof", "name": "A roof overhead", "next": "Build a small house: floors, walls and a roof"},
	{"id": "bed", "up": "roof", "pic": "piece:bed", "name": "A bed", "next": "Make a bed and sleep through the night"},
	{"id": "neighbour", "up": "bed", "pic": "piece:welcome_mat", "name": "A neighbour", "next": "Put a welcome mat by your door and somebody comes by"},
	{"id": "ten_days", "up": "bed", "trophy": "ten_days", "pic": "piece:lamp", "next": "Stay for ten mornings"},
	# Growing
	{"id": "farm", "up": "sell", "own": true, "pic": "seed_tomato", "name": "First seeds", "next": "Build a planter. The shop has seeds"},
	{"id": "harvest", "up": "farm", "own": true, "pic": "tomato", "name": "First harvest", "next": "Water them and pick what's ripe"},
	{"id": "cans", "up": "harvest", "own": true, "pic": "can", "count": "watered", "goal": Toys.CANS, "name": "Good with a can", "next": "Water your beds yourself, %d times" % Toys.CANS},
	{"id": "gardener", "up": "harvest", "trophy": "gardener", "pic": "sapling_pine", "next": "Plant 15 trees or crops"},
	{"id": "flower_cross", "up": "gardener", "trophy": "flower_cross", "pic": "tulip", "next": "Grow two kinds of flowers side by side"},
	{"id": "own_plant", "up": "harvest", "pic": "melon", "name": "A plant of your own", "next": "Let two different crops ripen beside a free place"},
	{"id": "giant", "up": "flower_cross", "trophy": "giant_grower", "pic": "pumpkin", "next": "Pumpkins in rich earth can grow very big"},
	# Cooking and guests
	{"id": "cook", "up": "idea", "pic": "piece:campfire", "name": "A campfire", "next": "Build a campfire. It grills fish"},
	{"id": "cafe", "up": "cook", "idea": "cafe", "pic": "piece:cafe_sign", "name": "First guest", "next": "Put the restaurant sign by a table. It says what to do"},
	{"id": "shells", "up": "cafe", "pic": "piece:cafe_pass", "name": "Three shells", "next": "Happy guests bring shells to your sign"},
	# Making and selling
	{"id": "company", "up": "harvest", "idea": "company", "pic": "piece:company_sign", "name": "A label of your own", "next": "Put the company sign down and draw your label"},
	{"id": "crate", "up": "company", "pic": "goods:jam:3:0:cherry", "name": "First crate", "next": "Letters order things. Fill the crate on the pier"},
	{"id": "gate", "up": "crate", "pic": "piece:company_warehouse", "name": "From table to harbour", "next": "The company sign says what you can build next"},
	# Things that work by themselves
	{"id": "helper", "up": "roof", "idea": "little_helpers", "pic": "piece:windup_crab", "name": "A digging crab", "next": "Put a wind-up crab beside a rock"},
	{"id": "lines", "up": "helper", "pic": "piece:chest", "name": "A basket line", "next": "Hang a line from the crab to a chest"},
	{"id": "snail", "up": "cans", "idea": "tin_snail", "pic": "piece:windup_snail", "name": "A snail that waters", "next": "Put a wind-up snail beside a garden bed"},
	{"id": "mole", "up": "gardener", "idea": "tin_mole", "pic": "piece:windup_mole", "name": "A mole that plants", "next": "Put a wind-up mole beside a garden bed"},
	{"id": "castles", "up": "bench", "trophy": "castles", "pic": "sand", "next": "Build with 150 pieces of sand"},
	{"id": "sparks", "up": "helper", "idea": "first_sparks", "pic": "piece:hand_crank", "name": "First sparks", "next": "Put a hand crank beside your kiln or saw"},
	# Company
	{"id": "animal", "up": "harvest", "pic": "piece:duck_house", "name": "First animal", "next": "Ducks and bees move in where there's a house for them"},
	{"id": "bees", "up": "animal", "trophy": "bee_keeper", "pic": "bee_suit_folded", "next": "Sew a bee suit at the sewing table"},
	{"id": "present", "up": "bed", "own": true, "pic": "gift_box", "name": "First present", "next": "Make a gift box, fill it and give it away"},
	{"id": "odd_day", "up": "sell", "own": true, "pic": "odd_penguin", "name": "An odd morning", "next": "Some mornings there's something new at the pier"},
	{"id": "music", "up": "present", "own": true, "pic": "reed_flute", "name": "A little music", "next": "Make a flute or a drum and play"},
]
const KINDS := 8
const SHELLS := 3

static var _by := {}


static func row(id: String) -> Dictionary:
	if _by.is_empty():
		for one: Dictionary in LIST:
			_by[one.id] = one
	return _by.get(id, {})


static func is_own(one: Dictionary) -> bool:
	return one.get("own", false) or one.has("trophy")


static func title(one: Dictionary) -> String:
	return one.get("name", Wardrobe.TROPHIES.get(one.get("trophy", ""), {}).get("name", ""))


## Whether it's done, read from what the save and the world already show. Nothing here is new
## in a save, so whoever played before has all they've reached.
static func done(world: World, id: String) -> bool:
	var one := row(id)
	if one.has("trophy") and Save.trophies.has(one.trophy):
		return true
	match id:
		"fish": return not Save.log_book.is_empty()
		"sell": return float(Save.tally.get("sold", 0)) > 0.0
		"odd_day": return float(Save.tally.get("odd_things", 0)) > 0.0
		"idea": return not Ideas.bought.is_empty() or world.goal.count() > 0 or world.goal.burning
		"tank": return Save.gear_level("tank") > 0
		"lens": return world.goal.count() > 0 or world.goal.burning
		"lens2": return world.goal.count() >= 2 or world.goal.burning
		"walnut": return _ship(world, Ship.WALNUT)
		"lamp": return world.goal.burning
		"line": return Save.gear_level("line") > 0
		"kinds": return Save.log_book.size() >= KINDS
		"ribbon": return _ribbon()
		"boat": return world.shipyard.ships.values().any(func(s: Ship) -> bool: return not s.dives() and s is not Tractor)
		"islander": return _islander(world)
		"balloon": return _ship(world, Ship.BALLOON)
		"crumpet": return bool(Save.crumpet.get("met", false))
		"hazelnut": return world.shipyard.ships.values().any(func(s: Ship) -> bool: return s.dives())
		"coconut": return _ship(world, Ship.COCONUT)
		"reef": return world.base.pieces.values().any(func(p: Base.Piece) -> bool: return ReefHome.is_room(p.kind) and world.base.reef.can_get_in(p.cell))
		"night": return not Save.nights.seen.is_empty()
		"wood": return Save.count("wood") > 0 or Save.tools.size() > 1
		"tool": return Save.tools.size() > 1
		"bench": return _built(world, ["workbench"])
		"roof": return _built(world, ["roof", "skylight"])
		"bed": return _built(world, ["bed", Bedding.TWO, "deck_bed"])
		"farm": return float(Save.tally.get("planted", 0)) > 0.0
		"harvest": return float(Save.tally.get("harvested", 0)) > 0.0 or Save.trophies.has("gardener") or Save.trophies.has("giant_grower") or Save.trophies.has("flower_cross")
		"cook": return _built(world, ["campfire", "stove", "fireplace", "long_stove"]) or not Save.kitchen_learned.is_empty()
		"cafe": return Save.cafe_served > 0 or world.cafe.places.values().any(func(r: Dictionary) -> bool: return int(r.served) > 0)
		"shells": return world.cafe.best_shells() >= SHELLS
		"company": return not Companies.mine().is_empty()
		"crate": return int(Companies.row(Companies.mine()).get("orders", 0)) > 0
		"gate": return Goods.GROWS.keys().all(func(kind: String) -> bool: return world.trade.stands(Companies.mine(), kind))
		"helper": return not world.base.tidy.gatherers.is_empty()
		"lines": return not world.base.tidy.lines.is_empty()
		"cans": return int(Save.tally.get("watered", 0)) >= Toys.CANS
		"snail": return _built(world, [TidyData.SNAIL])
		"mole": return _built(world, [TidyData.MOLE])
		"sparks": return _on_sparks(world)
		"own_plant": return not OwnPlants.known.is_empty()
		"animal": return world.base.animals._sites.values().any(func(p: Base.Piece) -> bool: return not p.data.get("pets", []).is_empty() or not p.data.get("combs", []).is_empty())
		"neighbour": return not world.neighbours.homes.is_empty()
		"present": return float(Save.tally.get("wrapped", 0)) > 0.0
		"music": return float(Save.tally.get("played_music", 0)) > 0.0
	return false


static func _built(world: World, kinds: Array) -> bool:
	for p: Base.Piece in world.base.pieces.values():
		if p.kind in kinds:
			return true
	return false


static func _ship(world: World, kind: String) -> bool:
	return world.shipyard.ships.values().any(func(s: Ship) -> bool: return s.kind == kind)


static func _islander(world: World) -> bool:
	var book := world.isles.quests.local_book()
	return not book.talked.is_empty() or not book.hearts.is_empty() or not book.progress.is_empty()


static func _ribbon() -> bool:
	return float(Save.tally.get("ribbons", 0)) > 0.0 or Save.contest_ribbons.values().any(func(tags: Variant) -> bool: return tags is Array and not tags.is_empty())


## A machine on a grid that has a crank, wheel, flower or jar to give it sparks. Read from the
## grids every player keeps, like the lines on the pieces themselves.
static func _on_sparks(world: World) -> bool:
	var power := world.base.power
	for id: int in power._grid_of:
		var p: Base.Piece = power.devices.get(id)
		if p != null and (Power.KINDS.get(p.kind, {}).has("speed") or p.kind in [SparkMill.KIND, "water_filter"]) and PowerWords.supplied(power._grid_of[id]):
			return true
	return false


## What to do for it, with the player's own keys in it, and how far it is.
static func words(one: Dictionary) -> String:
	var idea: String = one.get("idea", "")
	if not Ideas.has(idea):
		return "%s at the shop" % Ideas.price_text(idea)          # "Idea: Windows, $15", like everywhere else
	var keys := {}
	for action: String in ["use", "reel", "interact", "log", "map"]:
		keys[action] = Controls.key("reel" if action == "use" else action)
	var out := String(one.next).format(keys)
	var trophy: Dictionary = Wardrobe.TROPHIES.get(one.get("trophy", ""), {})
	if one.has("count"):
		out += ". %d so far" % mini(int(Save.tally.get(one.count, 0)), int(one.goal))
	if not trophy.is_empty() and int(trophy.goal) > 1:
		out += ". %d so far" % mini(int(Save.tally.get(trophy.count, 0)), int(trophy.goal))
	return out
