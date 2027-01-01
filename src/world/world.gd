class_name World
extends Node3D
## The sea, everyone in it, what they've built, and the messages and save files
## that keep it all in step.

signal blacked_out(reason: String)
signal back_up()
signal zone_entered(zone: String)
signal ideas_changed
signal idea_message(text: String)

const SEND_EVERY := 0.05
const SAVE_EVERY := 20.0
const SAVE_VERSION := 1
const ROCK := 8                   # physics layer of the ground and the caves
const SOLID := 1 | ROCK
const SHOP_REACH := 3.2
const OLD_GEAR := ["copper_axe", "copper_pick", "flippers", "rebreather", "big_pack"]

var terrain := Terrain.new()
var isles := Isles.new()
var finds := SeaFinds.new()
var pets := Pets.new()
var neighbours := Neighbours.new()
var caves := Caves.new()
var ocean := Ocean.new()
var wind := Wind.new()
var weather := Weather.new()
var scenery := Scenery.new()
var reef := Reef.new()
var mood := Mood.new()
var clock := Clock.new()
var harvest := Harvest.new()
var base := Base.new()
var shipyard := Shipyard.new()
var contest := FishingContest.new()
var racing := RaceMeet.new()
var diving := DiveWorld.new()
var deep := DeepSea.new()
var springs := WarmSprings.new()
var air := SeaAir.new()                # where bubbles rise, you can breathe
var nights := Nights.new()             # six places where something wakes at night
var beds := BaitBeds.new()
var shoal := Shoal.new()
var lurker := Lurker.new()
var goal := Goal.new()
var deeds := Deeds.new()               # little achievements, and what they lead to: src/deeds
var post := Post.new()                 # letters between players: src/book
var wildlife := Wildlife.new()
var sealife := Sealife.new()
var seasons := SeasonSky.new()
var festivals := Festivals.new()
var toasting := Toasting.new()
var together := Together.new()
var cafe := Cafe.new()
var hired := Hired.new()
var delivery := Delivery.new()          # the boat that sells what's in the crate: src/delivery
var print_shop := PrintShop.new()      # who orders printed things, and what they pay: src/printing
var island_cable := IslandCable.new()  # sparks left over, sold to the islands: src/island_cable
var blueprint := Blueprint.new()
var scoop := Scoop.new()          # the ice cream and juice counter
var fair := Fair.new()            # a ferris wheel and two arcade cabinets: src/fair
var trade := Trade.new()          # goods, a label of your own, and who orders them
var printers := Printers.new()    # the print shop's printer: src/printing
var ground_cover := GroundCover.new()      # no grass through what stands on the ground
var fields := Fields.new()        # the tractor and the farm boxes: src/field
var benches := Benches.new()      # made by hand on the lathe and the router: src/brass
var claw := ClawMachine.new()     # src/claw
var play := Play.new()                 # music, kites and skipping stones
var crumpet := Crumpet.new()           # the old turtle with a meadow on its back
var bay := Bay.new()                   # what stays at the pier because of what everybody does
var outings := Outings.new()           # snow, the barrel sauna and zip lines
var whereabouts := Whereabouts.new()   # who left where
var aloft := Aloft.new()               # what comes down from a balloon, and who floats down
var stars := StarSky.new()             # star pictures, and stars with a name
var little := Little.new()             # three small orange fish
var great := Great.new()
var calm := CalmPatch.new()            # where the sea lies still
var dawn := Dawn.new()                 # how a new world begins
var surprises := Surprises.new()       # some mornings there's something at the pier: src/surprises
var players := {}               # peer id -> Player
var me: Player
var menu_camera := Camera3D.new()
var hosting := false
var zone := ""
var _send_left := 0.0
var save_every := SAVE_EVERY
var _save_left := SAVE_EVERY
var _zone_left := 0.0
var _pack_left := 15.0
var _menu_t := 0.0
var _cover := 0.0
var _drip_left := 3.0
var _old_ideas := false           # old packs can arrive after the first save
var _idea_payments: Dictionary = {}
var _shop_near := false
var _shop_voice: Speech
var _shop_greet_after := 0
var _fish_gift_after: Dictionary = {}


func _ready() -> void:
	for pair: Array in [["Terrain", terrain], ["Caves", caves], ["Ocean", ocean], ["Scenery", scenery], ["Mood", mood], ["Clock", clock], ["Base", base], ["Harvest", harvest], ["BaitBeds", beds], ["Shoal", shoal], ["Lurker", lurker], ["Goal", goal], ["Wildlife", wildlife], ["Sealife", sealife]]:
		pair[1].name = pair[0]
	scenery.terrain = terrain
	if not Net.dedicated:
		add_child(SeaGate.new())
	scenery.wind = wind
	caves.terrain = terrain
	for n: Node in [harvest, base, beds, shoal, lurker, goal, wildlife, sealife]:
		n.set("world", self)
	for n: Node in [terrain, caves, ocean, scenery, mood, clock, base, harvest, beds, shoal, lurker, goal, wildlife]:
		add_child(n)
	shipyard.name = "Shipyard"
	shipyard.world = self
	add_child(shipyard)
	shipyard.said.connect(base.said.emit)
	crumpet.name = "Crumpet"
	crumpet.world = self
	add_child(crumpet)
	reef.name = "Reef"
	reef.world = self
	add_child(reef)
	add_child(sealife)
	add_child(wind)
	weather.world = self
	add_child(weather)
	isles.name = "Isles"
	isles.world = self
	add_child(isles)
	finds.name = "SeaFinds"
	finds.world = self
	add_child(finds)
	pets.name = "Pets"
	pets.world = self
	add_child(pets)
	neighbours.name = "Neighbours"
	neighbours.world = self
	add_child(neighbours)
	contest.name = "FishingContest"
	contest.world = self
	add_child(contest)
	diving.name = "Diving"
	diving.world = self
	add_child(diving)
	deep.name = "Deep"
	deep.world = self
	add_child(deep)
	springs.name = "WarmSprings"
	springs.world = self
	add_child(springs)
	air.name = "SeaAir"
	air.world = self
	add_child(air)
	nights.name = "Nights"
	nights.world = self
	add_child(nights)
	racing.name = "RaceMeet"
	racing.world = self
	add_child(racing)
	# Seasons and festivals.
	seasons.name = "Seasons"
	seasons.world = self
	add_child(seasons)
	festivals.name = "Festivals"
	festivals.world = self
	add_child(festivals)
	toasting.name = "Toasting"
	toasting.world = self
	add_child(toasting)
	together.world = self
	add_child(together)
	cafe.name = "Cafe"
	cafe.world = self
	add_child(cafe)
	hired.name = "Hired"
	hired.world = self
	hired.ways.world = self
	hired.ways.walk = neighbours.walk
	add_child(hired)
	delivery.name = "Delivery"
	delivery.world = self
	delivery.ways.world = self
	delivery.ways.walk = neighbours.walk
	add_child(delivery)
	print_shop.world = self
	add_child(print_shop)
	island_cable.world = self
	add_child(island_cable)
	blueprint.name = "Blueprint"
	blueprint.world = self
	add_child(blueprint)
	scoop.world = self
	add_child(scoop)
	fair.world = self
	add_child(fair)
	trade.world = self
	add_child(trade)
	printers.world = self
	add_child(printers)
	fields.world = self
	add_child(fields)
	ground_cover.world = self
	add_child(ground_cover)
	benches.world = self
	add_child(benches)
	claw.world = self
	add_child(claw)
	play.world = self
	add_child(play)
	bay.name = "Bay"
	bay.world = self
	add_child(bay)
	deeds.world = self
	add_child(deeds)
	post.world = self
	add_child(post)
	var bushes := Bushes.new()
	bushes.world = self
	add_child(bushes)
	outings.world = self
	add_child(outings)
	aloft.world = self
	add_child(aloft)
	whereabouts.world = self
	whereabouts.name = "Whereabouts"
	add_child(whereabouts)
	stars.world = self
	add_child(stars)
	little.world = self
	add_child(little)
	great.name = "Great"
	great.world = self
	add_child(great)
	great.grown = little.grown
	calm.world = self
	add_child(calm)
	dawn.world = self
	add_child(dawn)
	surprises.world = self
	add_child(surprises)
	menu_camera.fov = 60.0
	menu_camera.far = 1600.0
	add_child(menu_camera)
	menu_camera.make_current()
	shoal.fish_hooked.connect(lurker.on_fish_hooked)
	lurker.bit_me.connect(func() -> void:
		if me != null:
			me.shake = 1.6
			me.black_out("Something bit you"))
	lurker.roared.connect(func() -> void:
		if me != null and me.depth > 6.0:
			me.shake = maxf(me.shake, 0.7))
	base.woke_up.connect(func() -> void:
		if me != null:
			Cosy.woke(me)
			me.asleep = false
			together.snug.stood()
			Bedding.step_out(me))
	Net.started.connect(_on_started)
	Net.ended.connect(_on_ended)
	Net.roster_changed.connect(_sync_players)


func _on_started() -> void:
	hosting = multiplayer.is_server()
	Clock.DAY = Rules.much("day_minutes") * 60.0
	zone = ""
	finds.reset()
	pets.reset()
	neighbours.reset()
	isles.reset()
	shipyard.reset()
	base.reset()
	base.animals.new_world()
	base.own_plants.reset()
	harvest.reset()
	beds.reset()
	goal.reset()
	blueprint.load_state({})
	Ideas.bought.clear()
	_old_ideas = false
	sealife.set_gone([])
	sealife.clear_reactions()
	_fish_gift_after.clear()
	diving.reset()
	together.reset()
	deep.reset()
	springs.reset()
	air.reset()
	nights.reset()
	cafe.reset()
	hired.reset()
	delivery.reset()
	print_shop.reset()
	island_cable.reset()
	scoop.reset()
	fair.reset()
	trade.reset()
	printers.reset()
	fields.reset()
	benches.reset()
	claw.reset()
	play.reset()
	crumpet.reset()
	bay.reset()
	outings.reset()
	aloft.reset()
	whereabouts.reset()
	stars.reset()
	little.reset()
	calm.reset()
	dawn.reset()
	surprises.reset()
	great.reset()
	deeds.reset()
	post.reset()
	if hosting:
		lurker.reset()
		Clock.now = Clock.DAY * 0.08
		load_world()
		shoal.start()
	clock.begin(hosting)
	_sync_players()
	if hosting:
		finds.new_world()
	contest.begin()
	racing.begin()
	festivals.begin()
	surprises.begin()
	if hosting and me != null:
		contest.deliver(me.id)
	if hosting and me != null:
		isles.quests.start_local()
		base.animals.send_baskets(1)
		base.kitchen.send_to(Net.my_id())
		base.tidy.greet(1)
		pets.payments.send_to(Net.my_id())
		neighbours.talk.join(1, Save.neighbour_book)
		together.send_to(1)
		cafe.pay_out(1)
		trade.send_to(1)
		crumpet.put_back(1)
		aloft.put_back(1)
		whereabouts.put_back(1)
		stars.send_to(1)
	if hosting:
		dawn.begin()
	_load_companion.call_deferred()
	if not hosting:
		lurker._dress()
		_ask_for_world.rpc_id(1, _owned_old_gear(), Save.islander_book, Save.neighbour_book,
			float(Save.dive_gear.spring) if Save.tools.has("sea_scooter") else -1.0)
		dawn.hello()
	if not clock.new_day.is_connected(_tell_day):
		clock.new_day.connect(_tell_day)


## The host changed how things work, now or when we joined.
func on_rules() -> void:
	if dawn.running():                    # that evening has a clock of its own
		lurker.on_rules()
		ideas_changed.emit()
		return
	var part := Clock.now / Clock.DAY
	Clock.DAY = Rules.much("day_minutes") * 60.0
	var before := Clock.now
	Clock.now = part * Clock.DAY
	base.kitchen.shift_times(base.save_state() + CocoThings.rows_of(shipyard.save_state()), Clock.now - before)
	base.tidy.shift_times(Clock.now - before)
	great.shift(Clock.now - before)
	if hosting:
		pets.retime(Clock.now - before)
	lurker.on_rules()
	ideas_changed.emit()


## Host: put a player somewhere else.
func send_to(peer: int, at: Vector3) -> void:
	_move.rpc_id(peer, at)


@rpc("authority", "reliable", "call_local")
func _move(at: Vector3) -> void:
	if me != null and at.is_finite():
		me.sitting = false
		me.asleep = false
		me.teleport(at)


func _on_ended(_reason: String) -> void:
	neighbours.talk.close()
	pets.close()
	diving.return_bottle()
	_return_payments()
	_shop_near = false
	if _shop_voice != null:
		_shop_voice.stop()
	_return_gift()
	sealife.set_gone([])
	sealife.clear_reactions()
	_fish_gift_after.clear()
	Save.store(false)
	if hosting:
		save_world()
	outings.reset()
	bay.reset()
	aloft.reset()
	whereabouts.reset()
	stars.reset()
	deeds.reset()
	post.reset()
	crumpet.reset()
	scoop.reset()
	fair.reset()
	trade.reset()
	printers.reset()
	fields.reset()
	benches.reset()
	claw.reset()
	little.reset()
	cafe.reset()
	hired.reset()
	delivery.reset()
	print_shop.reset()
	island_cable.reset()
	play.reset()
	calm.reset()
	dawn.reset()
	surprises.reset()
	great.reset()
	neighbours.reset()
	hosting = false
	finds.reset()
	for p: Player in players.values():
		p.queue_free()
	players.clear()
	me = null
	contest.reset()
	racing.reset()
	festivals.reset()
	isles.reset()
	shoal.clear()
	shipyard.reset()
	base.reset()
	base.own_plants.reset()
	harvest.reset()
	beds.reset()
	goal.reset()
	blueprint.load_state({})
	Ideas.bought.clear()
	Clock.now = Clock.DAY * 0.08
	menu_camera.make_current()


func _exit_tree() -> void:
	_return_payments()
	if hosting:
		save_world()


func _return_payments() -> void:
	var prices := _idea_payments.values()
	_idea_payments.clear()
	if not prices.is_empty():
		for price: int in prices:
			Save.money += price
		Save.touch()
	base.return_pending_uses()
	crumpet.return_pending()
	little.return_pending()
	shipyard.return_pending_payments()


# Saving: the host keeps the world, every player keeps their own pack.

static var custom_path := ""      # a server says where its world lives


static func world_path(slot: int) -> String:
	if custom_path:
		return custom_path
	return "%s_world%d.sav" % [Save.path.get_basename(), slot]


## {day} of a saved world, or {} if the slot is empty.
static func peek(slot: int) -> Dictionary:
	var f := FileAccess.open(world_path(slot), FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = f.get_var()
	return {"day": int(data.now / data.get("day_length", 840.0)) + 1, "lens": data.goal.have.count(true), "pieces": data.pieces.size()} if data is Dictionary else {}


## Puts a world aside, with its rules. It can be brought back until another one has
## taken its place.
static func throw_away(slot: int) -> void:
	var at := world_path(slot)
	for end: String in ["", ".bak"]:
		if FileAccess.file_exists(at + end):
			DirAccess.rename_absolute(at + end, at + ".deleted" + end)
		elif FileAccess.file_exists(at + ".deleted" + end):
			DirAccess.remove_absolute(at + ".deleted" + end)      # from one before this
	var f := FileAccess.open(at + ".deleted.rules", FileAccess.WRITE)
	if f != null:
		f.store_var(Save.world_rules[slot - 1])
	Save.world_rules[slot - 1] = {}
	Save.store()


static func thrown_away(slot: int) -> bool:
	var at := world_path(slot)
	return FileAccess.file_exists(at + ".deleted") and not FileAccess.file_exists(at) and not FileAccess.file_exists(at + ".bak")


static func bring_back(slot: int) -> void:
	if not thrown_away(slot):
		return
	var at := world_path(slot)
	for end: String in ["", ".bak"]:
		if FileAccess.file_exists(at + ".deleted" + end):
			DirAccess.rename_absolute(at + ".deleted" + end, at + end)
	var f := FileAccess.open(at + ".deleted.rules", FileAccess.READ)
	var rules: Variant = f.get_var() if f != null else null
	f = null
	if rules is Dictionary:
		Save.world_rules[slot - 1] = rules
	Save.store()
	_forget_thrown(at)


static func _forget_thrown(at: String) -> void:
	for end: String in ["", ".bak", ".rules"]:
		if FileAccess.file_exists(at + ".deleted" + end):
			DirAccess.remove_absolute(at + ".deleted" + end)


func save_world() -> bool:
	var path := world_path(Save.world_slot)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the world: %s" % error_string(FileAccess.get_open_error()))
		return false
	var state := {"version": SAVE_VERSION, "garden_recipes": true, "fish_ids": FishDB.ids(), "now": Clock.now, "day_length": Clock.DAY, "pieces": base.save_state(), "gone": harvest.save_state(), "goal": goal.save_state(), "ideas": Ideas.bought.keys(), "old_ideas": _old_ideas, "walnuts": shipyard.save_state(), "isles": isles.save()}
	state["animals"] = base.animals.save()
	state["blueprint"] = blueprint.save_state()
	state["pets"] = pets.save()
	state["kitchen_receipts"] = base.kitchen.journal
	state["own_dishes"] = base.kitchen.own.save_state()
	state["own_plants"] = base.own_plants.save_state()
	state["tidy"] = base.tidy.save()
	state["finds"] = finds.save()
	state["neighbours"] = neighbours.save_state()
	state["contest"] = contest.save_state()
	state["festivals"] = festivals.save_state()
	state["race_times"] = racing.records
	state["together"] = together.save_state()
	state["cafe"] = cafe.save_state()
	state["play"] = play.save_state()
	state["crumpet"] = crumpet.save_state()
	state["bay"] = bay.save_state()
	state["outings"] = outings.save_state()
	state["stars"] = stars.save_state()
	state["little"] = little.save_state()
	state["dawn"] = dawn.save_state()
	state["great"] = great.save_state()
	state["deeds"] = deeds.save_state()
	state["post"] = post.save_state()
	state["trade"] = trade.save_state()
	state["legends"] = shoal.legends.save_state()
	state["surprises"] = surprises.save_state()
	state["whereabouts"] = whereabouts.save_state()
	state["island_cable"] = island_cable.save_state()
	f.store_var(state)
	var wrote := f.get_error() == OK
	f.close()
	if not wrote:
		return false
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	if DirAccess.rename_absolute(path + ".tmp", path) == OK:
		_forget_thrown(path)       # the slot is taken now
		return true
	return false


func load_world() -> void:
	var path := world_path(Save.world_slot)
	for p: String in [path, path + ".bak"]:
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var data: Variant = f.get_var()
		if data is Dictionary and data.get("version", 0) == SAVE_VERSION:
			# The length of a day may have been changed while the world was closed.
			Clock.now = data.now / data.get("day_length", Clock.DAY) * Clock.DAY
			_renumber(data.pieces, data.get("fish_ids", FishDB.ids().slice(0, 7)))
			if not data.get("garden_recipes", false):
				Garden.shift_old_recipes(data.pieces)
			isles.configure(data.get("isles", data))
			base.animals.load_saved(data.get("animals", {}))
			base.kitchen.shift_times(data.pieces + CocoThings.rows_of(data.get("walnuts", [])), Clock.now - float(data.now))
			contest.load_state(data.get("contest", {}))
			festivals.load_state(data.get("festivals", {}))
			racing.records = data.get("race_times", {})
			base.load_state(data.pieces)
			_renumber(data.get("tidy", {}), data.get("fish_ids", FishDB.ids()))
			base.tidy.load_saved(data.get("tidy", {}))
			pets.restore(data.get("pets", {}), Clock.now - float(data.now))
			pets.shift_homes(Clock.now - float(data.now))
			base.kitchen.journal = data.get("kitchen_receipts", {})
			base.kitchen.own.load_state(data.get("own_dishes"))
			base.own_plants.load_state(data.get("own_plants"))
			neighbours.load_state(data.get("neighbours", {}))
			GreatHome.before_the_boats(data.get("great"))
			shipyard.load_state(data.get("walnuts", []))
			harvest.load_state(data.gone)
			goal.load_state(data.goal)
			blueprint.load_state(data.get("blueprint"))
			together.load_state(data.get("together", {}))
			cafe.load_state(data.get("cafe", {}))
			play.load_state(data.get("play", {}))
			crumpet.load_state(data.get("crumpet", {}))
			bay.load_state(data.get("bay"))
			outings.load_state(data.get("outings"))
			stars.load_state(data.get("stars"))
			little.load_state(data.get("little", {}))
			dawn.load_state(data.get("dawn"))
			great.load_state(data.get("great", {}))
			deeds.load_state(data.get("deeds"))
			post.load_state(data.get("post"))
			trade.load_state(data.get("trade"))
			shoal.legends.load_state(data.get("legends"))
			surprises.load_state(data.get("surprises"))
			whereabouts.load_state(data.get("whereabouts"))
			island_cable.load_state(data.get("island_cable"))
			finds.restore(data.get("finds", {}), Clock.DAY / float(data.get("day_length", Clock.DAY)))
			_set_ideas(data.get("ideas", []))
			Ideas.settle()
			_old_ideas = data.get("old_ideas", false) or not data.has("ideas")
			if _old_ideas:
				for e: Array in data.pieces:
					Ideas.grant(Ideas.for_piece(e[1]))
				if not Net.dedicated:
					_grant_old_gear(_owned_old_gear())
			return
		push_warning("%s can't be read" % p)
	isles.configure({})


# The ground, with caves and dug rooms taken into account

## Solid ground here? (Says nothing about buildings.)
func is_rock(p: Vector3) -> bool:
	var c := Pieces.cell_of(p)
	return p.y < terrain.height(p.x, p.z) and not caves.is_open(p) and not base.is_dug(c) and not base.cleared.has(c)


## Height of the ground right under a point: the sea floor, or the cave floor if
## the point is in a cave. For a point inside rock it's the top of that rock.
func ground_at(p: Vector3) -> float:
	var top := terrain.height(p.x, p.z)
	if p.y < top:
		return caves.floor_under(p) if caves.is_open(p) else top
	if terrain.is_cut(p.x, p.z):
		var lip := Vector3(p.x, top - 0.1, p.z)
		if caves.is_open(lip):
			return caves.floor_under(lip)
	return top


## How much rock is overhead: 0 outside, 1 well underground.
func cover_at(p: Vector3) -> float:
	if base.is_dug(Pieces.cell_of(p)):
		return clampf((terrain.height(p.x, p.z) - p.y + 0.6) / 3.0, 0.0, 1.0)
	if GreatNest.open and p.y < GreatNest.LEVEL and p.y < Ocean.height(p.x, p.z) and GreatNest.within(p.x, p.z) > 0.0:
		return GreatNest.within(p.x, p.z)               # dark water under the rock
	return caves.cover(p)


## Somewhere the thing in the trench can't follow.
func sheltered(p: Vector3) -> bool:
	return caves.is_inside(p) or GreatNest.roofed(p) or base.in_air(Pieces.cell_of(p), p) or not CocoHull.afloat.is_empty() and CocoHull.dry(p)


func wind_sheltered(at: Vector3) -> bool:
	return GreatNest.roofed(at) or base.wind_room(at) or caves.is_inside(at) or Houseboat.roofed(self, at)


func wind_at(at: Vector3) -> Vector2:
	return Wind.sample(at, wind.air, wind_sheltered(at), base.is_wet(at))


func _drip(delta: float, at: Vector3) -> void:
	_drip_left -= delta
	if _drip_left <= 0.0:
		_drip_left = randf_range(1.2, 5.0)
		if _cover > 0.6 and not base.is_wet(at):
			Sfx.play_at("drip", at + Vector3(randf_range(-7, 7), 1.0, randf_range(-7, 7)), -2.0, randf_range(0.8, 1.2), 30.0)


## Fish in tanks and traps, when mods have changed the numbers.
func _renumber(what: Variant, was: Array) -> void:
	if was == FishDB.ids():
		return
	if what is Array:
		for v: Variant in what:
			_renumber(v, was)
	elif what is Dictionary:
		for key: Variant in what:
			if key is String and key == "species":
				var n := FishDB.renumber(was, int(what[key]))
				what[key] = n if n >= 0 else (-1 if int(what[key]) < 0 else 0)
			else:
				_renumber(what[key], was)


func _sync_players() -> void:
	for id: int in players.keys():
		if not Net.roster.has(id):
			players[id].queue_free()
			players.erase(id)
	for id: int in Net.roster:
		if players.has(id):
			continue
		var p := Player.new()
		p.setup(id, id == Net.my_id(), self)
		p.position = _spawn_point(id)
		p.net_position = p.position
		add_child(p)
		players[id] = p
		if p.local:
			me = p
			p.camera.make_current()
			p.blacked_out.connect(_on_black_out)
			Houseboat.wake_aboard(self, p)
	if Net.active and multiplayer.is_server() and not base.sleepers.is_empty():
		base._check_sleep()


func _tell_day(day: int) -> void:
	if me != null:
		Save.tally_up("days")
	if multiplayer.is_server():
		base.wake_sleepers()
		Net.ask_mods("on_day", [day])


func _spawn_point(id: int) -> Vector3:
	for p: Base.Piece in base.pieces.values():
		if Bedding.is_bed(p.kind) and Bedding.owned(p.data, Net.name_of(id)):
			return Bedding.wake_at(p, Net.name_of(id))
	var afloat := Houseboat.bed_spot(self, Net.name_of(id))
	if afloat.is_finite():
		return afloat
	var slot := Net.roster.keys().find(id)
	return Scenery.SPAWN + Vector3(-0.8 + 1.6 * (slot % 2), 0, slot * 1.2)


func _on_black_out(reason: String) -> void:
	blacked_out.emit(reason)
	var who := me
	await get_tree().create_timer(2.2, false).timeout
	if not is_instance_valid(who) or who != me:
		return
	who.teleport(_spawn_point(who.id))
	Bedding.step_out(who)
	who.swimming = false
	who.oxygen = Save.tank_seconds()
	who.lamp = false
	who.frozen = false
	Houseboat.wake_aboard(self, who)
	back_up.emit()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == menu_camera:
		_menu_t += delta * 0.06
		menu_camera.position = Vector3(24.0 + sin(_menu_t) * 4.0, 6.5, -62.0 + cos(_menu_t) * 4.0)
		menu_camera.look_at(Vector3(-4, 2.5, -30))
	mood.mask_clarity = me != null and me.dive.worn & DiveGear.MASK != 0
	mood.night_eyes = 0.35 if me != null and Save.buffs.has("eyes") else 0.0
	if cam != null:
		var at := cam.global_position
		var dry := not base.is_wet(at)
		var aloft := dry and at.y > -1.5          # no wind or rain in a room down on the sea floor
		if not Net.dedicated:
			wind.advance(delta, at, players)
			Sfx.wind_ambience(Wind.sample(at, wind.air).length(), wind_sheltered(at), not aloft, delta)
		_cover = lerpf(_cover, cover_at(at), 1.0 - exp(-3.0 * delta))
		CocoHull.tell(at)
		if dry and not CocoHull.afloat.is_empty() and CocoHull.dry(at):
			mood.aboard(at, _cover, weather.amount)       # in the Coconut: clear air in here, water behind the windows
		else:
			mood.apply(at, dry, _cover, base.reef.behind_glass(at), weather.amount if Great.wet <= 0.0 and not GreatSea.on else 0.0)
		cafe.show.hush(mood)                      # a little darker while somebody plays on a stage
		if not Net.dedicated:
			weather.advance(delta, at, aloft)
		_drip(delta, at)
		Sfx.music("" if MovingDrawing.on or great.showing() or great.outside.near_us() or great.den.near() > 0.0 or dawn.bare or CalmPatch.near > 0.3 or nights.sings() or together.gifts.record_near or play.band.near else "calm_deep" if mood.depth > 4.0 or _cover > 0.5 else ("calm_night" if Clock.sun() < 0.0 else "calm_day"), delta)
	if not Net.active:
		return
	if hosting:
		_save_left -= delta
		if _save_left <= 0.0:
			_save_left = save_every if Net.dedicated else float(Settings.now.autosave)
			save_world()
	if me == null:
		return
	_pack_left -= delta
	if _pack_left <= 0.0:
		_pack_left = 15.0
		Save.store(false)
	_zone_left -= delta
	if _zone_left <= 0.0:
		_zone_left = 1.0
		var now := caves.hall_at(me.eye())
		if now.is_empty():
			var at := me.global_position
			var island := isles.zone_at(at)
			now = zone if cover_at(me.eye()) > 0.3 else (island if island else SeaMap.zone_at(at.x, at.z))
		elif not Save.halls.has(now):
			Save.halls.append(now)
			Save.touch()
		if now != zone:
			zone = now
			zone_entered.emit(zone)
	_send_left -= delta
	if _send_left <= 0.0:
		_send_left = SEND_EVERY
		_visit_shop()
		if multiplayer.get_peers().size() > 0:
			var flags := int(me.swimming) | int(me.lamp) << 1 | int(me.glow_bait) << 2 | int(me.swinging) << 3 | int(me.asleep) << 4 | int(me.sitting) << 5 | int(me.lure) << 6 | int(me.in_hammock()) << 7 | me.held_code() << 8
			if me.riding != null:
				flags |= (me.riding.id + 1) << 16
			flags |= me.dive.flags() << 24 | me.deck.pack()
			if hosting:
				_player_state.rpc(me.global_position, me.yaw, me.pitch, flags, me.line, me.bobber, me.hook, me.tension, me.fishing_bait)
			else:
				_player_state.rpc_id(1, me.global_position, me.yaw, me.pitch, flags, me.line, me.bobber, me.hook, me.tension, me.fishing_bait)
			var friend := me.companion
			if friend != null and not friend.on_trip_route():
				_companion_motion.rpc(friend.global_position, friend.heading, friend.visual_bank(), friend.mounted)


@rpc("any_peer", "unreliable_ordered")
func _player_state(at: Vector3, yaw: float, pitch: float, flags: int, line: int, bobber: Vector3, hook: Vector3, tension: float, fishing_bait: int) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not hosting and peer != 1:
		return
	var p: Player = players.get(peer)
	if p == null or p.local or not at.is_finite() or not hook.is_finite() or not bobber.is_finite():
		return
	if not is_finite(yaw) or not is_finite(pitch) or not is_finite(tension):
		return
	var held := (flags >> 8) & 255
	var dive_bits := diving.limit_bits(p, flags >> 24, at, held)
	if not diving.accept_motion(p, at, dive_bits):
		return
	diving.observe_motion(p, at, dive_bits)
	flags = flags & ~(0xfffff << 24) | dive_bits << 24
	_see_player(p, at, yaw, pitch, flags, line, bobber, hook, tension, fishing_bait)
	CocoWalk.tie_down(p)
	crumpet.tie_down(p)
	great.ride.tie_down(p)
	little.tie_down(p)
	if hosting and multiplayer.get_peers().size() > 1:
		_other_player_state.rpc(peer, at, yaw, pitch, flags, line, bobber, hook, tension, fishing_bait)


@rpc("authority", "unreliable_ordered")
func _other_player_state(peer: int, at: Vector3, yaw: float, pitch: float, flags: int, line: int, bobber: Vector3, hook: Vector3, tension: float, fishing_bait: int) -> void:
	var p: Player = players.get(peer)
	if p != null and not p.local:
		_see_player(p, at, yaw, pitch, flags, line, bobber, hook, tension, fishing_bait)


func _see_player(p: Player, at: Vector3, yaw: float, pitch: float, flags: int, line: int, bobber: Vector3, hook: Vector3, tension: float, fishing_bait: int) -> void:
	p.see_held((flags >> 8) & 255)
	p.dive.read_bits(flags >> 24)
	p.hear(at)
	p.yaw = wrapf(yaw, -PI, PI)
	p.pitch = clampf(pitch, -1.5, 1.5)
	p.swimming = flags & 1
	p.lamp = flags & 2
	p.glow_bait = flags & 4
	p.swinging = flags & 8
	p.asleep = flags & 16
	p.sitting = flags & 32
	p.lure = flags & 64
	p.net_hammock = flags & 128
	p.net_race_ray = (flags >> 16) & 255
	p.deck.read(flags)
	p.line = clampi(line, 0, 3) as Player.Line
	p.bobber = bobber
	p.hook = hook
	p.tension = clampf(tension, 0.0, 1.25)
	p.fishing_bait = fishing_bait if not Baits.item(fishing_bait).is_empty() else 0
	p.last_heard = Time.get_ticks_msec()


@rpc("any_peer", "reliable")
func _ask_for_world(gear: Array, islander_book: Dictionary, neighbour_book := {}, spring := -1.0) -> void:
	if multiplayer.is_server() and Net.active:
		var peer := multiplayer.get_remote_sender_id()
		if not Net.roster.has(peer):
			return
		diving.admit(peer, spring)
		if _old_ideas and _grant_old_gear(gear):
			_set_ideas.rpc(Ideas.bought.keys())
		else:
			_set_ideas.rpc_id(peer, Ideas.bought.keys())
		clock.send_to(peer)
		isles.send_to(peer)
		isles.quests.join(peer, islander_book)
		base.send_to(peer)
		base.animals.send_baskets(peer)
		base.kitchen.send_to(peer)
		base.tidy.greet(peer)
		finds.send_to(peer)
		neighbours.send_to(peer, neighbour_book)
		shipyard.send_to(peer)
		contest.send_to(peer)
		racing.send_to(peer)
		festivals.send_to(peer)
		harvest.send_to(peer)
		goal.send_to(peer)
		blueprint.send_to(peer)
		shoal.send_all_to(peer)
		beds.send_all_to(peer)
		_gone_animals.rpc_id(peer, sealife.gone_today())
		sealife.sync_stings(peer)
		for p: Player in players.values():
			var friend := p.companion
			if friend != null:
				_companion_card.rpc_id(peer, p.id, friend.data, friend.global_position, friend.heading)
		pets.send_to(peer)
		together.send_to(peer)
		cafe.send_to(peer)
		delivery.send_to(peer)
		print_shop.send_to(peer)
		island_cable.send_to(peer)
		scoop.send_to(peer)
		fair.send_to(peer)
		trade.send_to(peer)
		play.send_to(peer)
		crumpet.send_to(peer)
		bay.send_to(peer)
		outings.send_to(peer)
		aloft.send_to(peer)
		whereabouts.send_to(peer)
		stars.send_to(peer)
		little.send_to(peer)
		calm.send_to(peer)
		great.send_to(peer)
		deeds.send_to(peer)
		surprises.send_to(peer)


# Companions belong to their players. Only the host can remove a wild animal.

func _load_companion() -> void:
	if me == null or Save.companion.is_empty() or me.companion != null:
		return
	# Finding an open patch of water uses the physics space.
	await get_tree().physics_frame
	if me == null or Save.companion.is_empty() or me.companion != null:
		return
	me.set_companion(Save.companion, me.global_position, Vector3.FORWARD)
	me.companion.follow_start()
	share_companion()


func feed_wild(beast: Sealife.Beast) -> void:
	if me.companion != null or not Save.companion.is_empty():
		me.angler.message.emit("Yours would be jealous")
		return
	if Save.bag.is_empty() or not Save.fish_on_offer.is_empty() or sealife.gone.has(beast.id):
		return
	var lightest := 0
	for i in range(1, Save.bag.size()):
		if float(Save.bag[i].weight) < float(Save.bag[lightest].weight):
			lightest = i
	Save.fish_on_offer = Save.bag.pop_at(lightest)
	if rpc_id(1, &"_make_friend", beast.id, Save.fish_gifts >= 2,
			int(Save.fish_on_offer.species), float(Save.fish_on_offer.weight)) != OK:
		_return_gift()

func _return_gift() -> void:
	if not Save.fish_on_offer.is_empty():
		Save.bag.append(Save.fish_on_offer)
		Save.fish_on_offer = {}
		Save.touch()


@rpc("any_peer", "reliable", "call_local")
func _make_friend(id: int, adopt: bool, species: int, weight: float) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = players.get(peer)
	if p == null:
		return
	var stamp := Engine.get_physics_frames()
	var last := int(_fish_gift_after.get(peer, -1000))
	if stamp - last < ceili(Engine.physics_ticks_per_second * 0.22) or id < 0 or id >= sealife.beasts.size() or species < 0 or species >= FishDB.LIST.size() \
			or not is_finite(weight) or weight <= 0.0 or weight > FishDB.get_species(species).weight.y + 0.025 \
			or sealife.gone.has(id) or p.companion != null or p.frozen or not p.swimming:
		_gift_back.rpc_id(peer)
		return
	_fish_gift_after[peer] = stamp
	var beast := sealife.beasts[id]
	var pose := sealife.pose(beast, Clock.now)
	var seen := p.eye() if p.local else p.net_position + Vector3.UP * Player.EYE
	if beast.kind == "whale" or not beast.installed() or seen.distance_to(pose.origin) > Sealife.REACH + Sealife.reach_of(beast) + (0.4 if p.local else 0.95):
		_gift_back.rpc_id(peer)
		return
	var food_at := pose.origin + Vector3.UP * (0.10 + (0.08 * beast.span() if beast.sting != null else 0.0))
	var ray := PhysicsRayQueryParameters3D.create(seen, food_at, SOLID)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_gift_back.rpc_id(peer)
		return
	if not adopt:
		sealife.feed_sting(beast, p, seen)
		_gift_taken.rpc_id(peer, id)
		return
	var card := {"kind": beast.kind, "pet_id": Crypto.new().generate_random_bytes(12).hex_encode()}
	if beast.look != null:
		var look := RayLook.wild(id, Clock.day(), beast.sting != null)
		card.merge({"look_seed": look.seed, "span": look.span})
	_friend_made.rpc(id, peer, pose.origin, -pose.basis.z, Companion.tidy(card), Clock.day())


@rpc("authority", "reliable", "call_local")
func _gift_taken(id: int) -> void:
	if Save.fish_on_offer.is_empty():
		return
	Save.fish_on_offer = {}
	Save.fish_gifts += 1
	Save.touch()
	if sealife.beasts[id].sting == null:
		Sfx.play_at("eat", sealife.beasts[id].node.position, -12.0)


@rpc("authority", "reliable", "call_local")
func _gift_back() -> void:
	_return_gift()


@rpc("authority", "reliable", "call_local")
func _friend_made(id: int, peer: int, at: Vector3, forward: Vector3, details: Dictionary, day: int) -> void:
	sealife.adopted(id, day)
	var p: Player = players.get(peer)
	if p == null:
		return
	p.set_companion(details, at, forward)
	p.companion.celebrate()
	Sfx.play_at("jingle", at, -6.0)
	if p.local:
		Save.fish_on_offer = {}
		Save.fish_gifts = 0
		Save.pet_care = {}
		Save.companion = details
		Save.tally_most("friend", 1)
		Save.store()
		share_companion()
		p.angler.message.emit("It wants to come along")


@rpc("authority", "reliable")
func _gone_animals(ids: Array) -> void:
	sealife.set_gone(ids)


## The owner applies their card immediately, then gives the host a copy.
func share_companion() -> void:
	if me == null or not Net.active:
		return
	var details := Companion.tidy(Save.companion)
	if details.is_empty():
		me.set_companion({}, Vector3.ZERO, Vector3.FORWARD)
	elif me.companion != null:
		me.companion.dress(details)
	else:
		return
	var friend := me.companion
	_offer_companion.rpc_id(1, details, friend.global_position if friend != null else Vector3.ZERO,
		friend.heading if friend != null else Vector3.FORWARD, Save.pet_care)


@rpc("any_peer", "reliable", "call_local")
func _offer_companion(details: Dictionary, at: Vector3, forward: Vector3, care := {}) -> void:
	var peer := Net.sender()
	if not multiplayer.is_server() or not players.has(peer) or not _sane_companion(at, forward):
		return
	var clean := Companion.tidy(details)
	if not pets.allows_card(peer, clean):
		return
	pets.offer(peer, clean, care)
	_companion_card.rpc(peer, clean, at, forward.normalized())
	pets.share(peer)


@rpc("authority", "reliable", "call_local")
func _companion_card(peer: int, details: Dictionary, at: Vector3, forward: Vector3) -> void:
	var p: Player = players.get(peer)
	if p != null and not p.local:
		p.set_companion(details, at, forward)


@rpc("any_peer", "unreliable_ordered")
func _companion_motion(at: Vector3, forward: Vector3, lean: float, mounted: bool) -> void:
	var p: Player = players.get(multiplayer.get_remote_sender_id())
	if p == null or p.local or p.companion == null or not _sane_companion(at, forward) or not is_finite(lean):
		return
	var friend := p.companion
	friend.net_at = at
	friend.net_heading = forward.normalized()
	friend.net_bank = clampf(lean, -TAU, TAU)
	friend.mounted = mounted and friend.can_ride() and at.distance_to(p.net_position) < 5.0


static func _sane_companion(at: Vector3, forward: Vector3) -> bool:
	return at.is_finite() and SeaMap.inside(Vector2(at.x, at.z), -65.0) and absf(at.y) < 500.0 and forward.is_finite() and forward.length_squared() > 0.5 and forward.length_squared() < 1.5


func at_shop(p: Player) -> bool:
	return p != null and not p.swimming and p.global_position.distance_squared_to(scenery.shop_spot) < SHOP_REACH * SHOP_REACH


func _visit_shop() -> void:
	var near := at_shop(me)
	if near == _shop_near:
		return
	_shop_near = near
	var now := Time.get_ticks_msec()
	if not near or now < _shop_greet_after or not Talk.enabled():
		return
	_shop_greet_after = now + 45000
	var keeper := scenery.shopkeeper
	if _shop_voice == null:
		_shop_voice = Speech.new()
		_shop_voice.head = keeper.head
		_shop_voice.critter = keeper
		keeper.add_child(_shop_voice)
	_shop_voice.say("Hello there", keeper.look, -19.0)
	keeper.greet()


func buy_idea(id: String) -> String:
	if Ideas.LIST.get(id, {}).get("branch") == "Power" and not Power.available():
		return "This world has no spark grid"
	var why := _why_no_idea(id)
	if not Shipyard.supported() and id in ["walnut", "walnut_pool", "hazelnut", "sub_fittings", "coconut", "balloon"]:
		return "Ships need a newer host"
	if why:
		return why
	if not Net.active or not at_shop(me):
		return "Buy these at the shop"
	if _idea_payments.has(id):
		return "Waiting for the host"
	var price: int = Ideas.LIST[id].price
	if Save.money < price:
		return "Not enough money"
	Save.money -= price
	_idea_payments[id] = price
	Save.touch()
	if rpc_id(1, &"_request_idea", id) != OK:
		why = "Could not reach the host"
		_refund_idea(id, why)
	return why


func _why_no_idea(id: String) -> String:
	if not Ideas.LIST.has(id):
		return "That idea is gone"
	if Ideas.has(id):
		return "That idea is already open"
	var need := Ideas.needs(id)
	if not Ideas.has(need):
		return "Buy %s first" % Ideas.LIST[need].name
	return ""


@rpc("any_peer", "reliable", "call_local")
func _request_idea(id: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	if not Net.roster.has(peer):
		return
	var why := _why_no_idea(id)
	if why.is_empty() and not at_shop(players.get(peer)):
		why = "Buy these at the shop"
	if why:
		_refund_idea.rpc_id(peer, id, why)
		return
	Ideas.bought[id] = true
	var known := Ideas.bought.keys()
	var sparks: bool = Ideas.LIST[id].branch == "Power"
	var sails := id in ["walnut", "walnut_pool", "hazelnut", "sub_fittings", "coconut", "balloon"]
	if not sparks and not sails:
		_set_ideas.rpc(known, id, peer)
		return
	# Older games don't know these ideas, so they only hear the list.
	for other: int in multiplayer.get_peers():
		if Net.people.get(other, {}).get("power", false) if sparks else Shipyard.peer_supports(other):
			_set_ideas.rpc_id(other, known, id, peer)
		else:
			_set_ideas.rpc_id(other, known)
	_set_ideas(known, id, peer)


@rpc("authority", "reliable", "call_local")
func _set_ideas(known: Array, bought := "", buyer := 0) -> void:
	Ideas.bought.clear()
	for id: String in known:
		Ideas.bought[id] = true
	if not Net.dedicated:
		GearSteps.settle_ideas(Save, known)
	ideas_changed.emit()
	if buyer == 0:
		return
	if buyer == Net.my_id():
		_idea_payments.erase(bought)
	var line := "%s had an idea: %s" % [Net.name_of(buyer), Ideas.LIST[bought].name]
	if not Net.dedicated:
		Sfx.play("jingle", -6.0)
		Chat.heard.emit(0, "", line)
		idea_message.emit(line)
		# Whoever bought it has the first one right away, and hears what to do with it.
		if buyer == Net.my_id():
			var along := Ideas.comes_along(bought)
			Save.give(along)
			var tip: String = Ideas.LIST[bought].get("tip", "")
			var got := "In your pack: %s" % Items.list_text(along)
			Chat.heard.emit(0, "", got + (". " + tip if tip else ""))
			idea_message.emit(got + (". " + tip if tip else ""))


@rpc("authority", "reliable", "call_local")
func _refund_idea(id: String, why: String) -> void:
	if not _idea_payments.has(id):
		return
	Save.money += int(_idea_payments[id])
	_idea_payments.erase(id)
	Save.touch()
	base.said.emit(why)
	idea_message.emit(why)


static func _owned_old_gear() -> Array:
	return OLD_GEAR.filter(func(item: String) -> bool: return item in Save.tools or Save.count(item) > 0)


static func _grant_old_gear(gear: Array) -> bool:
	var before := Ideas.bought.size()
	for item: String in OLD_GEAR:
		if item in gear:
			Ideas.grant(Ideas.for_recipe(item))
	return Ideas.bought.size() != before
