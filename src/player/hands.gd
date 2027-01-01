class_name Hands
extends Node
## What you're looking at, and what your hands do with it. Owner only.

signal wants_panel(kind: String, id: int)

const ARM := 3.8

var _dry_cell := Vector3i.MAX       # see _no_water_here
var _dry_until := 0
var _dry := false
var player: Player
var prompt := ""
var power_hint := ""
var keys := ""                   # what the keys do for the thing you hold or ride
var _crank_wait := 0.0
var builder := Builder.new()
var garden := GardenHands.new()
var room := RoomHands.new()
var _piece_hit := {}
var cooking := KitchenHands.new()
var pets := PetHands.new()
var finds := FindHands.new()
var paint := "daisy"              # flower on the brush, "" washes paint off
var sand := 0                    # which shape the bucket makes
var _sand_turn := 0
var _sand_flip := false
var _sand_at := Vector3i.ZERO
var _sand_on := 0                # castle we're adding to, 0 for a new one
var _sand_pos := Vector3.ZERO
var _sand_ghost := MeshInstance3D.new()
var _sand_shown: Array = []
var _cooldown := 0.0
var _pending := -1               # node waiting for the swing to land
var _pending_tree := false
var _pending_left := 0.0
var _race_peek := 0.0
var _buoy_bell := 0
var putting := false              # a click puts something into what we look at, see put_line
var apart := TakeApart.new()     # holding the left button takes down what we look at, in the block set
var own_keys := ""              # the line about what we hold, before anything was looked at
var opens := false              # we look at something that has a window
var gives_way := false          # we look at something a rod casts past: a moored boat, the lanterns on the pier
var held_line := ""             # the keys of what we hold. The screen leaves them out when a thing has two lines of its own
var _said := ""                 # the line on the screen when this step began
var _folk := ""                 # and the part of it that was somebody to talk to
var _named := ["", ""]          # what a piece said with the hammer in the paw, and its name


func _ready() -> void:
	Controls.hands = self
	builder.player = player
	add_child(builder)
	garden.hands = self
	add_child(garden)
	room.hands = self
	add_child(room)
	pets.hands = self
	cooking.hands = self
	add_child(cooking)
	finds.hands = self
	add_child(finds)
	apart.hands = self
	add_child(apart)
	var front := ShaderMaterial.new()
	front.shader = preload("res://shaders/ghost_depth.gdshader")
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/ghost.gdshader")
	skin.set_shader_parameter("tone", Color(1.0, 0.95, 0.75))
	skin.render_priority = 1
	front.next_pass = skin
	_sand_ghost.material_override = front
	_sand_ghost.top_level = true
	_sand_ghost.visible = false
	add_child(_sand_ghost)


func _say(text: String) -> void:
	player.angler.message.emit(text)


## Everywhere a click puts something in and E takes it out. This is the line for putting in, and
## puts_in() says when. With the hammer or something to set down in your paws the click is for
## that, so then it's E, unless what you hold is what goes in. E also does it where there is
## nothing to take out: it did until 0.14.0, and paws remember.
func put_line(words: String, held_goes := false) -> String:
	putting = not player.building() or held_goes and player.held == "item"
	if putting:
		cooking.using_kitchen = true             # the same click doesn't cast the rod
		var ours := keys == held_line
		keys = "    ".join(Array(keys.split("    ", false)).filter(func(k: String) -> bool: return not k.begins_with("LMB")))
		if ours:
			held_line = keys
	return ("LMB  " if putting else "E  ") + words


func puts_in(go: bool) -> bool:
	return go or putting and Controls.tapped("reel")


func aimed_piece(reach := ARM) -> Base.Piece:
	var eye := player.eye()
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + player.look_basis() * Vector3.FORWARD * reach, player.collision_mask | Trees.PICK_LAYER)
	ray.collide_with_areas = true
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	_piece_hit = hit
	if hit.is_empty() or not hit.collider.has_meta("piece"):
		return null
	var p: Base.Piece = player.world.base.pieces.get(hit.collider.get_meta("piece"))
	if p != null:
		cooking.aim(hit)
	if p != null and Garden.bed(p.kind):
		garden.aim(p, hit)
	return p


func _physics_process(delta: float) -> void:
	pets.begin()
	apart.begin()
	own_keys = ""
	opens = false
	gives_way = false
	held_line = ""
	_named = ["", ""]
	_said = prompt
	prompt = ""
	power_hint = ""
	keys = ""
	cooking.using_kitchen = false
	putting = false
	finds.begin(delta)
	_crank_wait -= delta
	_sand_ghost.visible = false
	garden.unpoint()
	room.tick(delta)
	_cooldown -= delta
	if _pending >= 0:
		_pending_left -= delta
		if _pending_left <= 0.0:
			if _pending_tree:
				player.world.base.ask(_pending, "chop_tree", {"hits": Items.TOOLS[Save.tool_for("axe")].hits})
			else:
				var tool: String = Harvest.KINDS[player.world.harvest.kinds[_pending]].tool
				player.world.harvest.request_hit.rpc_id(1, _pending, Items.TOOLS[Save.tool_for(tool)].hits)
			player.shake = maxf(player.shake, 0.35)
			_pending = -1
	if player.frozen or Controls.menu_open:
		cooking.pause()
		player.world.trade.hands.pause()
		return
	if _race_hands(delta):
		return
	if player.world.dawn.hands(self):                 # in the small boat, on the beach afterwards
		return
	if player.world.outings.first(self, delta):       # both paws on a snowball, a tray or a rope
		return
	if player.world.fair.first(self):                 # every key goes into an arcade game
		return
	if player.world.stars.hands(self, delta):         # looking through a telescope
		return
	if player.world.great.from_a_back(self) or player.world.little.riding(self):               # before friends: one of them is always right in front of us
		return
	# Friends first: whoever you look at, close enough to touch.
	if player.world.together.hands(self, delta):
		return
	if WillowHands.resting(self, delta):
		return
	if CrumpetHands.resting(self, delta):
		return
	if ReefHands.aboard(self):
		return
	if player.world.toasting.hands(self, delta):
		return
	if player.world.play.hands(self, delta):          # an instrument, a kite, a stone for the water
		return
	if player.world.outings.hands(self, delta):       # snow in the paw, somebody made of snow
		return
	if player.sitting and player.world.great.on_her(player) and player.world.great.hands(self):
		return
	if player.sitting and player.world.fair.riding(self):       # in an acorn of the ferris wheel
		return
	if player.sitting:
		prompt = "E  Stand up"
		if DeckHands.seated(self):
			return
		if Controls.tapped("interact") or Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO:
			player.stand_up()
		return
	if player.riding != null:
		if prompt.is_empty():
			prompt = "E  Let go"
		if Controls.tapped("interact") or Controls.tapped("up"):
			player.let_go()
		return
	if player.companion != null and player.companion.mounted:
		if prompt.is_empty():
			prompt = "E  Get off"
		keys = "Space  Up    Ctrl  Down    Shift  Faster    F  Lamp"
		if Controls.tapped("interact"):
			player.dismount()
		return
	if player.asleep:
		prompt = "E  Get up"
		if Controls.tapped("interact"):
			get_up()
		return
	keys = TidyHands.tick(self, _held_keys())       # P puts things away
	own_keys = keys
	held_line = keys
	if player.angler.state == Angler.State.FIGHT:
		keys = ""                    # they stand under the line's own bar then
		return
	var scoop := player.world.shoal.net_target(player)
	if scoop >= 0:
		prompt = "E  Scoop the fish"
		if Controls.tapped("interact"):
			player.world.shoal.request_land.rpc_id(1, scoop, Save.gear_level("net"))
		return
	var aboard := player.world.shipyard.aboard(player.id) != null
	var aimed := aimed_piece()
	opens = aimed != null and (Base.is_store(aimed.kind) or Base.is_machine(aimed.kind) or aimed.kind in ["workbench", "aquarium"])
	apart.piece(aimed, delta)
	if DiveHands.use(self, aimed, _piece_hit, aboard):
		return
	if finds.run():
		return
	if (player.world.great.showing() or Great.guest != null or GreatNest.open) and player.world.great.hands(self):
		return
	if CrumpetHands.hands(self):
		return
	if player.world.surprises.hands(self, delta):     # what's different today
		return
	if aboard and player.world.little.on_deck(self):
		return
	if WillowHands.aboard(self) or aboard and player.world.together.gifts.aboard(self, delta):
		return
	if player.world.island_cable.hands.world_hands(self):      # a post on an island, or the drum
		return
	if _ship():
		return
	var piece := aimed
	if player.world.little.hands(self, piece) or pets.aimed(piece) or _sea_animals():
		return
	if player.world.together.gifts.to_them(self):
		return
	var festive := player.world.festivals.hands(player)
	if festive:
		prompt = festive
		gives_way = true
		if Controls.tapped("interact") or festive.begins_with("LMB") and Controls.tapped("reel"):
			return
	# A press does what the screen said: with "Take 2 eggs" on it, whoever stands beside the nest waits.
	var theirs := not Controls.tapped("interact") or _said.is_empty() or not _folk.is_empty() and _said.begins_with(_folk)
	_folk = ""
	var island := player.world.isles.hands(player) if theirs else ""
	if island:
		_folk = island
		prompt = island
		if Controls.tapped("interact"):
			return
	var cafe := player.world.cafe.hands
	if cafe.people(self):
		return
	var neighbours := player.world.neighbours.talk
	var hello := neighbours.hands(player) if theirs else ""
	if hello.is_empty() and theirs:
		hello = player.world.neighbours.visits.hands(player)
	if hello.is_empty() and theirs:
		hello = player.world.neighbours.houses.hands(player)
	if hello.is_empty() and theirs:
		hello = player.world.bay.hands(player)        # who sits on the pier, and the tea stall
	if not hello.is_empty():
		prompt = hello + cafe.tail
		_folk = hello
		if Controls.tapped("interact"):
			return
	if piece != null and piece.kind == NeighbourPeople.MAT:
		prompt = neighbours.mat_hint(piece)
		if Controls.tapped("pick_piece"):
			neighbours.choices(piece.id)
			return
		if Controls.tapped("interact"):
			neighbours.collect(piece.id)
			return
	if cafe.piece(self, piece) or player.world.fair.hands(self, piece):
		return
	if cooking.use(piece, delta):
		return
	if player.world.trade.hands.piece(self, piece, delta):          # making and selling: src/trade
		return
	if player.world.printers.hands.piece(self, piece):              # the shop's printer: src/printing
		return
	if player.held == "rod" and player.can_fish_in_water() and player.angler.state == Angler.State.IDLE and Controls.tapped("pick_piece") and (piece == null or piece.kind != Keepsakes.KIND):
		wants_panel.emit("rod", 0)
		return
	if player.building() and builder.kind == "power_cable":
		builder.run(aimed_piece(Power.END_REACH))
		return
	if player.building() and builder.kind == FairyLights.KIND:
		FairyLights.hands(self)
		return
	if player.building() and builder.kind == TidyData.LINE:
		TidyHands.line(self)
		return
	if player.held == "bucket" and not player.swimming and prompt.is_empty():       # somebody to talk to or a chest comes before more sand
		_sand()
		return
	if player.held == "paper_roller":
		if piece != null and Controls.tapped("interact") and _use_piece(piece):
			return
		room.roller(piece, _piece_hit)
		return
	if player.held == "brush":
		_brush(piece)
		return
	var tree := piece != null and Trees.SECONDS.has(piece.kind)
	if player.held == "can" and (piece == null or not Garden.bed(piece.kind) and not Waterworks.CAPACITY.has(piece.kind)):
		# Sets the hints too, but whatever can be used here still gets its turn.
		WaterHands.in_world(self)
		held_line = keys
		if Controls.tapped("reel") or Controls.tapped("take_down"):
			return
	var used: bool = piece != null and (_use_tree(piece) if tree else _use_piece(piece))
	if piece != null:
		_say_wrong(piece)
	if used:
		if piece.kind in ["campfire", "fireplace"] and player.held == "item" and Controls.tapped("reel"):
			player.eat_held()              # what you just made there, without turning away from the fire
		return
	if player.building():
		if builder.kind != ZipLines.KIND or not player.world.outings.zips.build(self, piece):
			builder.run(piece)
		if builder.kind or tree or player.world.blueprint.busy:
			if piece == null:
				_beside_building()
			return
	if piece == null and player.world.springs.hands(self):
		return
	if piece == null and player.world.nights.hands(self):
		return
	if player.world.great.hands(self):
		return
	if BeeWear.use_held(self) or cafe.ring_held(self) or player.world.together.gifts.held(self, delta) or player.world.cafe.lively.held(self):
		return
	if player.held == "item" and player.world.base.kitchen.own.held(self):
		return
	if player.held == "item" and Controls.tapped("reel"):
		player.eat_held()
	if _harvest():
		return
	if piece == null:
		_place_things()
	if piece == null and prompt.is_empty() and not player.swimming and player.angler.state == Angler.State.IDLE:
		ShipDock.empty_before(self)
	if prompt.is_empty() and player.near_ladder() and not player.climbing:
		prompt = "Space  Climb"
	if prompt.is_empty() and player.world.outings.ground(self):      # snow at your feet
		return
	if prompt.is_empty() and player.world.together.snug.edge_hands(self):
		return
	if (player.held in ["axe", "pick"] or Controls.block()) and Controls.held("hit") and _cooldown <= 0.0 and not player.swimming:
		_cooldown = 0.5
		player.swing()
		Sfx.play("cast", -14.0, 1.3)


## In a room under water the only place to fish is a pool in its floor.
func _no_water_here() -> bool:
	var base := player.world.base
	var cell := Pieces.cell_of(player.global_position + Vector3.UP * 0.2)
	if not base.is_room(cell) or player.eye().y > Ocean.height(player.global_position.x, player.global_position.z):
		return false
	if cell == _dry_cell and Time.get_ticks_msec() < _dry_until:
		return _dry
	_dry_cell = cell
	_dry_until = Time.get_ticks_msec() + 1000
	_dry = true
	for x in range(-3, 4):
		for z in range(-3, 4):
			var c := cell + Vector3i(x, 0, z)
			if base.is_room(c) and base.has_hatch(c):
				_dry = false
	return _dry


## What's wrong with a lamp or a pump goes over its key.
func _say_wrong(piece: Base.Piece) -> void:
	var wrong := player.world.base.power.trouble(piece) if Power.available() else ""
	if wrong:
		prompt = wrong + ("\n" + prompt if prompt else "")
	if player.held == "hammer":
		_named = [prompt, str(Pieces.LIST.get(piece.kind, {}).get("name", ""))]


## What the screen shows of the prompt. With the hammer in the paw a piece only says its name:
## the keys on the screen are the hammer's then, though E still does what it does.
func shown() -> String:
	return _named[1] if prompt and prompt == _named[0] else prompt


## The line of keys on the screen. A thing with two lines of its own has said its keys.
func shown_keys() -> String:
	var lines := shown().count("\n") + (2 if power_hint else 1)
	if prompt.is_empty() or lines < 2:
		return keys
	var held := held_line.split("    ", false)
	return "" if Array(keys.split("    ", false)).all(func(k: String) -> bool: return k in held) else keys


## The line above the hotbar. Left mouse uses what you hold, right mouse has choices for it.
## What only works on something you look at says where it goes, without a key: a line with a key
## invites a click, and on the meadow nothing would come of it.
func _held_keys() -> String:
	var ours := player.world.together.keys(player)
	if ours:
		return ours
	ours = player.world.play.keys(player)
	if ours:
		return ours
	ours = player.world.outings.keys(player)
	if ours:
		return ours
	match player.held:
		"rod":
			if not player.can_fish_in_water() or not player.can_fish_aboard():
				return ""
			match player.angler.state:
				Angler.State.IDLE:
					# Until you've looked, and again when there's a new one. Not before the first fish is sold: until then the rod is for casting.
					if Controls.block() and Save.rods.size() < 2 and float(Save.tally.get("caught", 0)) < 6.0:
						return "" if _no_water_here() else "LMB  Cast"          # one rod and nothing to choose yet
					var rods := "RMB  Look at your new rod" if Save.rods.size() > Save.tally.get("rods_seen", 0) and float(Save.tally.get("sold", 0)) > 0.0 else "RMB  Rods"
					return (rods if _no_water_here() else "LMB  Cast    " + rods) + ("    B  Glow bait" if Save.glow_bait > 0 else "")
				Angler.State.WAIT:
					return "LMB  Reel in    Wheel  Hook up and down"
				Angler.State.FIGHT:
					return "LMB  Hold to reel"
		"hammer":
			if DeckHands.keys(builder.kind):
				return DeckHands.keys(builder.kind)
			return "RMB  Pieces    R  Blueprint    X  %s" % ("Leave it out" if player.world.blueprint.busy else "Take away") if builder.kind.is_empty() else ("LMB  Both ends    RMB  Pieces    X  Let go" if builder.kind in ["power_cable", TidyData.LINE] else "LMB  Place    R  Turn    RMB  Pieces    X  Take away")
		"bucket":
			if Controls.block():
				return "" if player.swimming else "LMB  Add    RMB  Shapes    R  Turn    X  Scoop"          # turning it four times flips it
			return "" if player.swimming else "LMB  Add    RMB  Shapes    R  Turn    G  Flip    X  Scoop"
		"paper_roller":
			return "LMB  Hang paper    RMB  Patterns    X  Peel off"
		"brush":
			return "LMB  Paint    RMB  Colours    X  Wash off"
		"item":
			if player.world.toasting.by_fire:
				return "LMB  Hold over the fire"
			if player.held_item in PetCatalogue.HATS or player.held_item == PetCatalogue.TREAT:
				return "For your pet"
			var animal_keys := AnimalHands.keys(player.held_item)
			if animal_keys:
				return animal_keys
			if OwnBook.keys_for(player.held_item):
				return OwnBook.keys_for(player.held_item)
			if player.held_item == LivelyData.BAG:
				return "LMB  Eat    RMB  Throw one up, and again to catch it"
			if Drinks.is_cup(player.held_item):
				return "LMB  Drink it or give it to a guest"
			if Cookbook.serving(player.held_item):
				return "Goes on a table" if Baking.whole(player.held_item) else "LMB  Eat or serve at a table"
			if SubFittings.of_item(player.held_item):
				return "Goes on a submarine at its dock"
			if PieceItems.is_one(player.held_item):
				return _piece_keys(builder.kind)
			var info: Dictionary = Items.LIST.get(player.held_item, {})
			if player.held_item == SeaPower.POCKET:
				return PocketJars.hold_words()
			if info.has("place"):
				return "LMB  Place    R  Turn    X  Take away"
			if info.has("treat"):
				return ScoopHands.keys(player.held_item)
			if info.has("food"):
				return "LMB  Eat"
			if info.has("crop") or player.held_item == "glow_bait":
				return "Goes in the earth of a planter"
			if player.held_item == "compost":
				return "Food for a planter"
			if player.held_item in ["weed", "spoiled_fish"]:
				return "For a compost bin or a scrap pot"
		"hoe":
			return "For firm earth in a planter"
	return ""


func _piece_keys(kind: String) -> String:
	if kind in ["power_cable", TidyData.LINE]:
		return "LMB  Both ends    X  Let go"
	if DeckHands.keys(kind):
		return DeckHands.keys(kind)
	return "LMB  Place, hold for a row    X  Take away" if DeckHands.in_rows(kind) else "LMB  Place    R  Turn    X  Take away"


func _ship_keys(ship: Ship) -> String:
	var seat := ship.rider(player.id)
	var out := PackedStringArray()
	if player.held == "rod" and ship.can_fish(seat) and player.angler.state in [Angler.State.WAIT, Angler.State.FIGHT]:
		return "LMB  Reel in    Wheel  Hook" if player.angler.state == Angler.State.WAIT else "LMB  Hold to reel"          # the rest can wait
	if player.deck.up:
		out.append("Space  Hop")
	elif seat == 0:
		if ship.berth == Ship.Berth.HELD:
			out.append("W  Set off    Ctrl  Dive" if ship.dives() else "W  Set off")
		elif ship.berth == Ship.Berth.HUNG:
			out.append("W  Let go")
		elif ship.berth == Ship.Berth.FREE:
			var plays: bool = ship.spec.get("leaps", false)
			if ship.dives():
				out.append("Space  Up    Ctrl  Down")
			out.append("Shift  Burst" if plays else "Shift  Faster")
		out.append("F  Lantern")
	elif ship.crew[0] == 0:
		out.append("W  Take the helm")
	elif ship.berth == Ship.Berth.FREE:
		out.append("W  Help pedal" if ship.dives() else "W  Help row")
	if ship.has_deck() and not player.deck.up:
		out.append("Space  Stand up")
	out.append("RMB  Basket")
	if player.held == "rod" and ship.can_fish(seat):
		out.insert(0, "LMB  Cast")
	elif _snack():
		out.insert(0, "LMB  Eat")
	return "    ".join(out)


## How far away the spot on that piece is, measured along the ground.
func aimed_at() -> float:
	if _piece_hit.is_empty():
		return INF
	var to: Vector3 = _piece_hit.position - player.eye()
	return Vector2(to.x, to.z).length()


## Something to eat in our paw.
func _snack() -> bool:
	return player.held == "item" and Items.LIST.get(player.held_item, {}).has("food")


## The bench we're looking at while we're up, if nobody sits on it.
func _bench(ship: Ship) -> int:
	if not player.deck.up:
		return -1
	var best := -1
	var most := 0.86
	for n in ship.crew.size():
		var who: Player = player.world.players.get(ship.crew[n])
		if who != null and who != player and not who.deck.up:
			continue
		var to := ship.deck_pose(ship.spec.seats[n] + Vector3.UP * 0.36).origin - player.eye()
		var straight := to.normalized().dot(player.look_basis() * Vector3.FORWARD)
		if straight > most:
			best = n
			most = straight
	return best


func _ship() -> bool:
	var yard: Shipyard = player.world.shipyard
	var ship: Ship = yard.aboard(player.id)
	if ship != null:
		if ship.has_room():
			return CocoHands.ride(self, ship)
		if ship is Balloon:
			return BalloonHands.ride(self, ship)
		if ship is Tractor:
			return FieldHands.ride(self, ship)
		var caller := player.world.neighbours.visits.hands(player) if prompt.is_empty() else ""
		if caller:
			prompt = caller
			if Controls.tapped("interact"):
				return true
		if player.held != "item" or not (FindData.is_chart(player.held_item) or player.held_item in FindData.KITS):
			keys = _ship_keys(ship)
			yard.tools.hands(self, ship)
		var bench := _bench(ship)
		var helm: bool = ship.crew[0] == player.id and not player.deck.up
		var near: Base.Piece = yard.dock_for(ship) if helm else null
		if bench >= 0 and prompt.is_empty():
			prompt = "E  Steer" if bench == 0 else "E  Sit down"
		if prompt.is_empty() and near == null:
			prompt = CocoCradle.words(ship, helm)            # hung up under a Coconut, or about to be
		if prompt.is_empty():
			if ship.berth in [Ship.Berth.RISING, Ship.Berth.LOWERING]:
				prompt = "Coming in" if ship.berth == Ship.Berth.RISING else "Going down"
			else:
				prompt = "E  Dock" if near != null else ("E  Step out" if ship.berth == Ship.Berth.HELD else "E  Get out")
		prompt += player.world.island_cable.aboard_words(ship)
		if helm:
			prompt += player.world.little.tow.words(ship).replace("\n", "    ")
			if Controls.tapped("lamp"):
				yard.order(ship.id, "lamp")
			elif ship.berth in [Ship.Berth.HELD, Ship.Berth.HUNG] and (Controls.move_vector().y != 0.0 or Controls.tapped("down")) and _cooldown <= 0.0:
				_cooldown = 0.5
				yard.order(ship.id, "launch")
		elif not player.deck.up and ship.crew[0] == 0 and Controls.held("forward") and _cooldown <= 0.0:
			_cooldown = 0.5
			yard.order(ship.id, "helm")
		if Controls.tapped("interact"):
			if bench >= 0:
				player.take_bench(ship, bench)
			elif near != null or not CocoCradle.press(self, ship, helm):
				yard.order(ship.id, "dock" if near != null else "leave")
		elif Controls.tapped("pick_piece"):
			wants_panel.emit("basket", ship.id)
		elif _snack() and Controls.tapped("reel"):
			player.eat_held()
		return true
	# A swimmer with a lantern or a picture in the paw still wants to get in.
	if player.building() and not (player.swimming and player.held == "item"):
		return false
	ship = yard.aimed(player)
	if ship == null or ship.berth == Ship.Berth.BUILDING or ship.has_room() and not CocoHands.in_reach(player, ship):
		yard.company.hint(self)
		return false
	if ship is Tractor:
		return FieldHands.beside(self, ship)
	if ship.berth == Ship.Berth.HELD and Controls.tapped("pick_piece"):
		wants_panel.emit("dock", ship.dock)
		return true
	gives_way = true
	prompt = "E  Board %s" % ship.title if ship.crew.has(0) else "%s is full" % ship.title
	if ship.has_room() and ship.crew.has(0):
		prompt = CocoHands.way_in(player, ship)
	elif ship is Balloon:
		prompt = BalloonHands.way_in(ship)
	if ship.berth == Ship.Berth.HELD:
		prompt += "    RMB  Dock"
		if yard.fittings.hands(self, ship):
			return true
	if Controls.tapped("interact"):
		if ship.has_room():
			CocoHands.board(player, ship)
			return true
		yard.order(ship.id, "board")
	return true


func _sea_animals() -> bool:
	if not player.swimming:
		return false
	var beast := player.world.sealife.near(player.eye())
	if beast == null:
		return false
	var gift := not Save.bag.is_empty()
	if beast.can_ride():
		prompt = "E  Hold on    B  Give it a fish" if gift else "E  Hold on to the %s" % Sealife.name_of(beast)
		if Controls.tapped("interact"):
			player.hold_on(beast)
			return true
	elif gift:
		prompt = "B  Give the stingray a fish"
	if Controls.tapped("bait") and gift:
		player.world.feed_wild(beast)
		return true
	return beast.can_ride() or gift



## Sand castles: click to add a shape, right mouse to pick another, X to scoop.
func _sand() -> void:
	var base := player.world.base
	if Controls.tapped("pick_piece"):
		wants_panel.emit("sand", 0)
		return
	if Controls.tapped("turn"):
		_sand_turn += 1
		if Controls.block() and _sand_turn % 4 == 0:
			_sand_flip = not _sand_flip
	elif Controls.tapped("flip"):
		_sand_flip = not _sand_flip
	var eye := player.eye()
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + player.look_basis() * Vector3.FORWARD * 5.0, player.collision_mask))
	prompt = str(Cute.BITS[sand])
	if hit.is_empty():
		return
	var near: Base.Piece = null
	if hit.collider.has_meta("piece"):
		var p: Base.Piece = base.pieces.get(hit.collider.get_meta("piece"))
		if p != null and p.kind == "castle":
			near = p
	var inside := near != null
	if near == null and hit.normal.y > 0.6:
		# Ground right beside a castle belongs to it, so things line up.
		for p: Base.Piece in base.pieces.values():
			if p.kind == "castle" and absf(p.pos.y - hit.position.y) < 0.35 and p.pos.distance_to(hit.position) < Cute.WIDE * Cute.BIT:
				near = p
	var what := Cute.bit(sand, _facing(), _sand_flip)
	if near != null:
		var local: Vector3 = (hit.position - near.pos).rotated(Vector3.UP, -near.yaw)
		var normal: Vector3 = hit.normal.rotated(Vector3.UP, -near.yaw)
		var own := _cell_hit(hit, _sand_cell(local - normal * 0.08))
		_sand_at = _sand_cell(local + normal * 0.08) if inside else Vector3i(roundi(local.x / Cute.BIT), 0, roundi(local.z / Cute.BIT))
		_sand_on = near.id
		if inside and Controls.tapped("take_down"):
			base.ask(near.id, "scoop", {"at": own})
			Sfx.play("brush", -6.0, 0.7)
			return
		if sand in Cute.LOOSE:
			what = Cute.bit(sand, _facing(), false, _stick_to(normal) if inside else 0)
		_sand_ghost.global_transform = Transform3D(Basis(Vector3.UP, near.yaw), near.pos + (Vector3(_sand_at) * Cute.BIT).rotated(Vector3.UP, near.yaw))
		_show_sand(what, near.data.bits, _sand_at, base.sand_ground(near.pos, near.yaw))
	else:
		if hit.normal.y < 0.6:
			return
		_sand_on = 0
		_sand_pos = hit.position
		_sand_ghost.global_transform = Transform3D(Basis(Vector3.UP, snappedf(player.yaw, PI / 4)), _sand_pos)
		_show_sand(what, {}, Vector3i.ZERO, Callable())
	_sand_ghost.visible = true
	if not Controls.held("reel") or _cooldown > 0.0:
		return
	_cooldown = 0.28
	if _sand_on == 0:
		var why := base.build("castle", Vector3i.ZERO, what, _sand_pos, snappedf(player.yaw, PI / 4))
		if why:
			_say(why)
			return
	else:
		base.ask(_sand_on, "mold", {"at": _sand_at, "shape": what})
	player.swing()
	Sfx.play("brush", -4.0, randf_range(0.75, 0.95))


func _facing() -> int:
	return posmod(_sand_turn, 4)


## Only builds the preview again when it would look different.
func _show_sand(what: int, bits: Dictionary, at: Vector3i, ground: Callable) -> void:
	var now := [what, at, _sand_on, bits.size()]
	if now != _sand_shown:
		_sand_shown = now
		_sand_ghost.mesh = Cute.bit_preview(what, bits, at, ground)


## The side of its cell a shell sticks to, from the surface we're pointing at.
static func _stick_to(normal: Vector3) -> int:
	var best := 0
	for i in Cute.SIDES.size():
		if normal.dot(-Vector3(Cute.SIDES[i])) > normal.dot(-Vector3(Cute.SIDES[best])) + 0.01:
			best = i
	return best


## Shells are thinner than their cell, so ask what was hit instead of working it out.
static func _cell_hit(hit: Dictionary, otherwise: Vector3i) -> Vector3i:
	var body: Object = hit.collider
	if body is not CollisionObject3D or int(hit.shape) < 0:
		return otherwise
	var part: Object = body.shape_owner_get_owner(body.shape_find_owner(hit.shape))
	return part.get_meta("cell", otherwise) if part != null else otherwise


func _sand_cell(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x / Cute.BIT), floori(p.y / Cute.BIT), roundi(p.z / Cute.BIT))


func _brush(piece: Base.Piece) -> void:
	if Controls.tapped("pick_piece"):
		wants_panel.emit("paint", 0)
		return
	prompt = "%s, %d left" % [Items.name_of(paint), Save.count(paint)] if paint else "Plain water"
	if room.brush_trim:
		prompt = "Trim    " + prompt
	if DeckHands.brush(self, piece, Items.FLOWERS.find(paint)):
		return
	var wash := Controls.held("take_down")
	if piece == null or Trees.SECONDS.has(piece.kind) or ShipDock.is_dock(piece.kind) or not (Controls.held("reel") or wash) or _cooldown > 0.0:
		return
	var color := -1 if wash else Items.FLOWERS.find(paint)
	if room.brush(piece, _piece_hit, color):
		_cooldown = 0.35


func get_up() -> void:
	player.asleep = false
	player.world.together.snug.stood()
	if player.bed_id == GreatHome.BED:
		player.world.great.den.rise()
		return
	player.world.base.ask(player.bed_id, "get_up")
	Bedding.step_out(player)


func _harvest() -> bool:
	var h := player.world.harvest
	var look := player.look_basis() * Vector3.FORWARD
	var i := h.aimed(player.eye(), look)
	if i < 0 or _on_somebody():
		return false
	var kind: Dictionary = Harvest.KINDS[h.kinds[i]]
	if kind.tool == "":
		prompt = "E  %s" % kind.name
		if h.kinds[i] == DeepData.PEARL_NODE and not DeepSea.shell_ready(self, h.spots[i]):
			return true
		if Controls.tapped("interact") or Controls.block() and Controls.tapped("hit"):       # a flower comes off with either button
			if Save.room_for(kind.gives):
				h.request_hit.rpc_id(1, i, 1)
			else:
				_say("Your pack is full")
		return true
	return _use_harvest(i, kind, false)


## Do we point at somebody? Then not at the grass behind them.
func _on_somebody() -> bool:
	var eye := player.eye()
	var look := player.look_basis() * Vector3.FORWARD
	var flat := Vector2(look.x, look.z)
	if flat.length() < 0.05:
		return false
	for who in CritterLife.everybody:
		if who.seen != CritterLife.Seen.WHOLE or not who.is_visible_in_tree() or who.global_position.distance_squared_to(eye) > 4.6 ** 2 or who.get_world_3d() != player.get_world_3d():
			continue
		var to := Vector2(who.global_position.x - eye.x, who.global_position.z - eye.z)
		var ahead := to.dot(flat.normalized())
		var high := eye.y + look.y / flat.length() * ahead - who.global_position.y
		if ahead > 0.0 and absf(to.cross(flat.normalized())) < 0.4 and high > 0.05 and high < (who as Critter).top():
			return true
	return false


func _use_tree(p: Base.Piece) -> bool:
	if Orchard.is_tree(p.kind):
		return FarmHands.tree(self, p)
	var stage := Trees.stage(p)
	if stage == 3:
		if player.building() and Controls.tapped("take_down"):
			return false
		return _use_harvest(p.id, Harvest.KINDS[Trees.species(p.kind)], true)
	prompt = "%s, %s" % [Pieces.LIST[p.kind].name, Trees.YOUNG[stage]]
	if player.held == "axe":
		prompt += "    HIT  Take out"
		_swing_at(p.id, Pieces.LIST[p.kind].cost, true)
	elif player.building():
		prompt += "    X  Take out"
		return false
	return true


func _use_harvest(id: int, kind: Dictionary, planted: bool) -> bool:
	var mine := Save.tool_for(kind.tool)
	if mine.is_empty():
		prompt = "%s: needs %s%s" % [kind.name, "an axe" if kind.tool == "axe" else "a pickaxe", ". Make one with %s" % Controls.key("log") if Controls.block() else ""]
		return not planted or not player.building()
	if player.held != kind.tool:
		prompt = "E  Take out the %s" % ("axe" if kind.tool == "axe" else "pickaxe")
		if Controls.tapped("interact"):
			player.hold(kind.tool)
		return not planted or not player.building()
	prompt = "HIT  %s" % ("Chop" if kind.tool == "axe" else "Dig")
	_swing_at(id, kind.gives, planted)
	return true


func _swing_at(id: int, gives: Dictionary, planted: bool) -> void:
	if Controls.held("hit") and _cooldown <= 0.0:
		if not Save.room_for(gives):
			_say("Your pack is full")
			_cooldown = 1.0
			return
		_cooldown = 0.55
		player.swing()
		_pending = id
		_pending_tree = planted
		_pending_left = 0.17


func _use_piece(p: Base.Piece) -> bool:
	var base := player.world.base
	var d := p.data
	var go := Controls.tapped("interact")
	if p.kind in ["aquarium", "tank"] and player.world.shipyard.tools.aquarium_hands(self, p, go):
		return true
	if AnimalHome.managed(p.kind):
		return AnimalHands.home(self, p, go)
	if GiftThings.has(p.kind):                 # presents, the winter tree, cosy things: src/gifts
		return GiftThings.use(self, p, go)
	if p.kind == Bundles.KIND:
		return Bundles.hands(self, p, go)
	if DeckData.PIECES.has(p.kind) or p.kind == "parasol":
		return DeckHands.use(self, p, go)
	if p.kind in RacePieces.RIBBONS:
		prompt = str(d.get("inscription", Pieces.LIST[p.kind].name)).replace("\n", "  ")
		return not player.building()
	if p.kind in SeaAnimals.KINDS:
		return SeaHands.use(self, p, go)
	if p.kind == GreatThings.BUOY:
		return player.world.great.outside.presents.ring(self, p, go)
	if NightCards.ours(p.kind):
		return NightCards.hands(self, p, go)
	if p.kind == StarScope.KIND:
		return StarScope.use(self, p, go)
	if Waterworks.CAPACITY.has(p.kind):
		return WaterHands.on_piece(self, p, go)
	if TidyHands.use(self, p, go) or (Base.is_store(p.kind) or Base.is_machine(p.kind)) and TidyHands.sign(self, p):
		return not player.building() or go or Controls.tapped("reel")
	if player.held_item == SeaPower.POCKET and PocketJars.at_grid(base.sea, self, p, go):
		return true
	if SeaPower.PIECES.has(p.kind):
		return base.sea.hands(self, p, go)
	if ReefHome.PIECES.has(p.kind) or p.kind == ReefHome.POD:
		return ReefHands.use(self, p, go)
	if p.kind == CableData.HOUSE:
		return player.world.island_cable.hands.piece(self, p, go)
	match p.kind:
		"picture_small", "picture_medium", "picture_large":
			PictureBox.frame_hands(self, p, go)
		PictureBox.KIND:
			PictureBox.hands(self, p, go)
		"coat_rack":
			prompt = "E  Show your clothes"
			if go:
				room.use(p, _piece_hit, "room_clothes")
		"paper_lamp":
			prompt = "E  Put out" if d.get("on", true) else "E  Light"
			if go:
				room.use(p, _piece_hit, "room_lamp")
		"isle_mailbox":
			prompt = "E  Check the mail"
			if go:
				wants_panel.emit("letters", p.id)
		"hand_crank":
			var beside := player.world.together.signs.at_crank(p.pos)
			prompt = "E  Hold to crank" + (" with %s" % beside if beside else "")
			if Controls.held("interact"):
				player.world.together.signs.turned = Clock.now
			if Controls.held("interact") and _crank_wait <= 0.0:
				_crank_wait = 0.34
				base.power.crank(p.id)
			return not player.building() or Controls.held("interact")
		"power_switch":
			prompt = "E  Turn grid off" if d.get("power_on", true) else "E  Turn grid on"
			if go:
				base.ask(p.id, "power_toggle")
		"dusk_sensor":
			prompt = "E  Let lights stay on by day" if d.get("power_on", true) else "E  Switch lights at dusk"
			if go:
				base.ask(p.id, "power_toggle")
		"shell_lamp", "petal_lamp", "string_lights", "garden_pump", "music_box":
			var on: bool = d.get("power_on", p.kind != "music_box")
			if p.kind == "music_box":
				prompt = "E  Stop music" if on else "E  Play music"
			else:
				prompt = "E  Turn off" if on else "E  Turn on"
			if go:
				base.ask(p.id, "power_toggle")
		"sprinkler":
			prompt = PowerWords.sprinkler(base, p)
		"turbine":
			prompt = "%s\nE  %s" % [base.power.title(p) if Power.available() else Pieces.LIST[p.kind].name, "Change to blades" if d.get("sails", false) else "Change to cloth sails"]
			if go:
				base.ask(p.id, "sails")
				Sfx.play("brush", -8.0, 0.8)
		"sunflower_panel", "sail_wheel", "tide_wheel", "spark_jar", "spark_bank", "wire_post", DeepData.KETTLE:
			prompt = base.power.title(p) if Power.available() else Pieces.LIST[p.kind].name
		"boat_dock", "boathouse", "walnut_pool", "houseboat_dock", "hazel_branch", "coconut_dock", "balloon_stage":
			ShipDock.use(self, p, go)
		"door", "gate":
			prompt = "E  Close" if d.get("open", false) else "E  Open"
			if go:
				base.ask(p.id, "toggle")
		"lamp", "fireplace", "wall_lantern", GrandData.CHANDELIER:
			prompt = "E  Put out" if d.get("on", p.kind != "fireplace") else "E  Light"
			if go:
				base.ask(p.id, "toggle")
		DeliveryData.CRATE when DeliveryData.till(p) > 0:
			prompt = "E  Take $%d from the tin" % DeliveryData.till(p) + TidyHands.store_words(self, p)
			if go:
				base.world.delivery.take()
		"chest", "parts_shelf", "workbench", DeliveryData.CRATE:
			var waits := TidyHands.waiting(self, p) if p.kind != "workbench" else ""
			prompt = "E  %s%s" % [TidyWords.store_name(p), waits if waits else PackOrder.chest_words(p)]       # what for, and how full
			if p.kind != "workbench":
				prompt += TidyHands.store_words(self, p)
			if go:
				wants_panel.emit("workbench" if p.kind == "workbench" else "chest", p.id)
		"moon_lamp", "candle", "work_light":
			prompt = "E  Put out" if d.get("on", true) else "E  Light"
			if go:
				base.ask(p.id, "toggle")
		"pot", "vase":
			prompt = "E  Flowers"
			if go:
				wants_panel.emit("vase", p.id)
		"sign":
			prompt = "E  Write"
			if go:
				wants_panel.emit("sign", p.id)
		"figurine":
			prompt = "E  %s" % FishDB.LIST[int(d.get("species", 0))].name
			if go:
				_next_fish(p)
		"plush":
			prompt = "E  Hug"
			if go:
				Sfx.play("squeak", -4.0, randf_range(0.95, 1.1))
				_say("Soft")
		Keepsakes.KIND:
			Keepsakes.use(self, p, go)
		OwnSeat.KIND:
			prompt = OwnSeat.words(p)
			if go:
				player.sit(p)
		CoupleThings.HEARTS:
			player.world.together.pairs.jar_hands(self, p, go)
		GrandData.PIANO:
			prompt = "E  Sit down to play"
			if go:
				player.sit(p)
		"tall_clock", GrandData.CLOCK:
			prompt = Cosy.clock_words(Clock.part())
		"chair", "rocking_chair", "bench", "stool", "tide_stool":
			prompt = "E  Sit"
			if go:
				player.sit(p)
		"campfire", "kiln", "sunfurnace", "sawbench", "solder_bench", "winder", "printer", "cnc", "lathe", "sewing":
			prompt = "E  %s" % Making.prompt(p, base) + TidyHands.maker_key(self, p)
			if go:
				wants_panel.emit("station", p.id)
		"planter", "greenhouse", SeaCrops.BED, GrowShelf.KIND, FieldData.ROW:
			_use_planter(p, go)
		"compost_bin":
			garden.use(p, go)
		"scarecrow":
			prompt = BedWords.scarecrow(base, p)
		FarmStand.KIND:
			FarmHands.stand(self, p, go)
		FieldData.TABLE:
			player.world.fields.boxes.hands.use(self, p, go)
		FieldData.SHED:
			FieldHands.shed(self, p, go)
		"trap":
			var n: int = d.get("fish", []).size()
			var room := mini(n, Save.fish_room())
			prompt = "E  Take %d fish" % room if room else ("Your tackle box is full" if n else FishTraps.empty_line(player.world, p.pos))
			if go and room:
				base.ask(p.id, "empty", {"n": room})
		"bed", Bedding.TWO:
			prompt = "E  Sleep" if Clock.is_night() else "E  Wake up here from now on"
			prompt += "\n" + Cosy.line(Cosy.of_bed(base, p))
			if go:
				var nap := Clock.is_night()
				if nap and not player.world.together.snug.take(player, p):
					return true
				if nap:
					player.asleep = true
					player.bed_id = p.id
					player.teleport(p.pos + Vector3(0, 0.5, 0))
				base.ask(p.id, "sleep", {"nap": nap})
		"aquarium":
			prompt = "E  Aquarium, %d of %d fish" % [d.get("fish", []).size(), Cute.room_for_fish(d)]
			if go:
				wants_panel.emit("aquarium", p.id)
		"tank", "trophy":
			var kind: int = d.get("species", -1)
			if kind >= 0:
				prompt = "E  Take %s, %s" % [FishDB.LIST[kind].name, Hud.kilos(d.weight)]
				if go:
					base.ask(p.id, "show", {"species": -1, "weight": 0.0})
			elif Save.bag.is_empty():
				prompt = "%s: catch a fish first" % Pieces.LIST[p.kind].name
			else:
				prompt = put_line("Show your best fish")
				if puts_in(go):
					var best := 0
					for i in Save.bag.size():
						if Save.bag[i].value > Save.bag[best].value:
							best = i
					base.display_fish(p.id, "show", Save.bag[best])
		_:
			# Pieces from mods say what they are instead of being known by name.
			var info: Dictionary = Pieces.LIST[p.kind]
			if not (Base.is_machine(p.kind) or Base.is_store(p.kind) or info.has("seat")):
				return false
			prompt = "E  %s" % ("Lie down" if p.kind == "hammock" else ("Sit" if info.has("seat") else Making.prompt(p, base) if Base.is_machine(p.kind) else info.name))
			if go and info.has("seat"):
				player.sit(p)
			elif go:
				wants_panel.emit("chest" if Base.is_store(p.kind) else "station", p.id)
	return not player.building() or go or putting


## Figurines can be of any fish you've caught.
func _next_fish(p: Base.Piece) -> void:
	var now := int(p.data.get("species", 0))
	for step in range(1, FishDB.LIST.size() + 1):
		var kind := (now + step) % FishDB.LIST.size()
		if Save.log_book.has(str(kind)):
			player.world.base.ask(p.id, "fish", {"species": kind})
			return
	_say("Catch a fish first")


func _use_planter(p: Base.Piece, go: bool) -> void:
	garden.use(p, go)


## With a piece on the hammer E still opens the shop and the lighthouse and picks up what lies
## about, on land and on the sea floor. Right after the workbench the tip says to go to the shop,
## and E did nothing there.
func _beside_building() -> void:
	var w := player.world
	if not player.swimming and (w.at_shop(player) or player.global_position.distance_to(w.scenery.light_door) < 3.6):
		_place_things()
		return
	var i := w.harvest.aimed(player.eye(), player.look_basis() * Vector3.FORWARD)
	if i < 0 or Harvest.KINDS[w.harvest.kinds[i]].tool != "":
		return
	var site := prompt                 # what a room says about its place stays above it
	_harvest()
	if Controls.block():
		prompt = prompt.replace("E  ", "HIT  ")      # the right button puts down what we hold, not a tulip in the pack
	if site:
		prompt = site + ("\n" if site.contains("\n") else "    ") + prompt


## Is that place in front of us, or are we standing right on it? With our back to the shop there's no shop.
func _towards(place: Vector3, on_it: float) -> bool:
	var to := place - player.global_position
	to.y = 0.0
	return to.length() < on_it or to.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP, player.yaw)) > 0.0


func _place_things() -> void:
	var w := player.world
	var plant := w.beds.nearest_ready(player.eye())
	if plant >= 0:
		var level := Save.gear_level("dive_bag")
		var room := player.haul < GearSteps.value("dive_bag", level)
		prompt = "E  Glow bait" if room else "Your foraging net is full"
		if room and Controls.tapped("interact"):
			w.beds.request_take.rpc_id(1, plant, level)
		return
	var lens := w.goal.lens_near(player.eye())
	if lens >= 0:
		prompt = "E  Lens piece"
		if Controls.tapped("interact"):
			w.goal.request_lens.rpc_id(1, lens)
		return
	if player.swimming:
		return
	if w.at_shop(player) and _towards(Scenery.SHOP, 0.5):
		prompt = "E  Shop"
		if Controls.tapped("interact"):
			wants_panel.emit("shop", 0)
	elif player.global_position.distance_to(w.scenery.light_door) < 3.6:
		prompt = "E  Lighthouse"
		if Controls.tapped("interact"):
			wants_panel.emit("goal", 0)
	elif Vector2(player.global_position.x - Scenery.ROWBOAT.x, player.global_position.z - Scenery.ROWBOAT.z).length() < 3.6 and prompt.is_empty():
		prompt = "A little rowing boat, too small for the open sea" + ("" if Ideas.has("acorn") else "\nThe shop knows how to build a bigger one")


func _race_hands(delta: float) -> bool:
	var meet := player.world.racing
	var bell := meet.aim(player, delta)
	_race_peek -= delta
	if _race_peek <= 0.0:
		_race_peek = 0.10
		var piece := aimed_piece()
		_buoy_bell = int(piece.data.get("race_bell", 0)) if piece != null and piece.kind == "race_buoy" else 0
	meet.preview(bell if bell != 0 else _buoy_bell)
	if player.angler.state == Angler.State.FIGHT or player.sitting or player.asleep:
		return false
	if bell != 0:
		prompt = "E  Ring the start bell"
		if Controls.tapped("interact"):
			meet.ring.rpc_id(1, bell)
			return true
	var aboard := player.world.shipyard.aboard(player.id) != null
	if player.building() and builder.kind in RacePieces.FLOATS and aboard:
		builder.run(aimed_piece())
		return true
	var on_ray := player.riding != null or player.companion != null and player.companion.mounted
	return bell != 0 and not player.building() and not aboard and not on_ray
