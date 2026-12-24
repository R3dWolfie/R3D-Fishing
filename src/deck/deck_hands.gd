class_name DeckHands
extends RefCounted
## What your paws do on decks and piers: the words under what you look at, and E for each piece.
## Also rods left in their holders, dragging out a rug, laying a row, and painting a whole set.

const HOLD_SET := 0.55             # seconds on the brush before the whole set is painted
const LAY_AFTER := 0.32            # the same for the hammer and the next piece in a row
const LAY_EVERY := 0.14

static var _rug_from := Vector3.INF
static var _rug_to := Vector3.INF
static var _rug_put := Vector3.INF
static var _rug_seen := 0
static var _held := 0.0
static var _laid := Vector4i(0, 999, 0, 0)
static var _set_done := false
static var _seat := 0              # the deck piece we sit on
static var _seat_at := Vector3.INF # and where that is


static func _life(player: Player) -> DeckLife:
	return player.world.base.deck


# ------------------------------------------------------------------ looking at a piece

## Returns true when E or a look belongs to this piece, like Hands._use_piece.
static func use(hands: Hands, p: Base.Piece, go: bool) -> bool:
	var player := hands.player
	var life := _life(player)
	var d := p.data
	match p.kind:
		"rod_holder":
			return _holder(hands, p, go)
		"cove_chair", "cove_stool", "floor_cushions":
			hands.prompt = "E  Sit"
			if go:
				player.sit(p)
				_seat = p.id
				_seat_at = player.global_position
		"cove_picnic", "deck_bed":
			var n := _place_on(hands, p)
			hands.prompt = "All the places are taken" if n < 0 else ("E  Lie down" if p.kind == "deck_bed" else "E  Sit")
			if go and n >= 0:
				_sit_at(player, p, n)
		"umbrella_shell", "umbrella_straw", "umbrella_petal", "parasol":
			hands.prompt = "E  Open" if d.get("shut", false) else "E  Close"
			if go:
				_ask(player, p, "deck_use")
		"pier_lamp", "deck_lanterns":
			hands.prompt = "E  Put out" if d.get("on", true) else "E  Light"
			if p.kind == "pier_lamp" and d.get("on", true):
				hands.prompt += "\nFish come to its light" if Clock.sun() < 0.02 else "\nLights itself at dusk"
			if go:
				_ask(player, p, "deck_use")
		"pier_bell":
			hands.prompt = "E  Ring"
			if go:
				_ask(player, p, "deck_ring")
		"flag_post":
			var line: String = d.get("line", "flags")
			var alone := life.batches.links.all(func(l: Array) -> bool: return l[0] != p.id and l[1] != p.id)
			hands.prompt = "E  Another flag" if alone else "E  Hang up %s" % DeckData.LINE_WORDS.get(line, "flags")
			if go:
				_ask(player, p, "deck_use")
		"crate_stack", "pot_group", "surfboard", "deck_rug":
			hands.prompt = "E  " + DeckData.LOOK_WORDS[p.kind]
			if go:
				_ask(player, p, "deck_use")
				if p.kind in ["crate_stack", "pot_group", "surfboard"]:
					Sfx.play_at("build", p.pos, -9.0, 1.25, 20.0)
		"drying_rack":
			_rack(hands, p, go)
		"bait_hut":
			_hut(hands, p, go)
		_:
			return false
	return not player.building() or go


static func _ask(player: Player, p: Base.Piece, what: String, data := {}) -> void:
	player.world.base._request_use.rpc_id(1, p.id, what, data)


static func _rack(hands: Hands, p: Base.Piece, go: bool) -> void:
	var life := _life(hands.player)
	var fish: Array = p.data.get("fish", [])
	var ready := DeckLife.ready_fish(p)
	if ready > 0:
		hands.prompt = "E  Take %d dried fish" % ready
		if go:
			var room := 0
			for n in range(ready, 0, -1):
				if Save.room_for({DeckData.DRIED: n}):
					room = n
					break
			if room == 0:
				hands._say("Your pack is full")
			else:
				_ask(hands.player, p, "deck_take", {"n": room})
				Sfx.play("pickup", -5.0)
		return
	var n := DeckLife.smallest()
	if fish.size() < DeckData.RACK_ROOM and n >= 0:
		hands.prompt = hands.put_line("Hang up a %s" % FishDB.get_species(int(Save.bag[n].species)).name)
		if hands.puts_in(go):
			var why := life.give_fish(p, "deck_hang")
			if why:
				hands._say(why)
			else:
				Sfx.play("pickup", -6.0, 0.85)
	elif fish.is_empty():
		hands.prompt = "Catch a fish to hang up"
	if not fish.is_empty():
		var least := 1.0
		for one: Array in fish:
			least = minf(least, float(one[2]))
		var pace := life.drying(p)
		var words := "Waiting for the rain to stop"
		if pace > 0.0:
			var share := 0.0
			for one: Array in fish:
				share = maxf(share, float(one[2]))
			words = "%d drying, the first %s" % [fish.size(), "nearly done" if share > 0.75 else ("half dry" if share > 0.4 else "still damp")]
		hands.prompt += ("\n" if hands.prompt else "") + words


static func _hut(hands: Hands, p: Base.Piece, go: bool) -> void:
	var left := float(p.data.get("bait", 0.0))
	var words := "Bait for %d more min of fishing here" % maxi(1, ceili(left / 60.0)) if left > 0.0 else "Empty. With bait in it fish bite sooner round here"
	var n := DeckLife.smallest(true)
	if left > DeckData.BAIT_MOST - 20.0:
		hands.prompt = "The bait tub is full\n" + words
	elif n < 0:
		hands.prompt = "It wants fish under %.1f kg\n%s" % [DeckData.BAIT_KILOS, words]
	else:
		hands.prompt = "%s\n%s" % [hands.put_line("Put in a %s" % FishDB.get_species(int(Save.bag[n].species)).name), words]
		if hands.puts_in(go):
			var why := _life(hands.player).give_fish(p, "deck_bait")
			if why:
				hands._say(why)
			else:
				Sfx.play("plop", -8.0, 1.1)


# ------------------------------------------------------------------ rods in holders

static func _holder(hands: Hands, p: Base.Piece, go: bool) -> bool:
	var player := hands.player
	var a := player.angler
	var who := int(p.data.get("who", 0))
	if who == player.id and a.parked == p.id:
		var bite := player.line == Player.Line.BITE
		hands.prompt = "E  Grab it, there's a bite" if bite else "E  Take your rod back"
		if go:
			lift(player)
		return true
	if who != 0 and who != player.id and player.world.players.has(who):
		hands.prompt = "%s's rod" % str(p.data.get("name", "Somebody"))
		return not player.building()
	if a.state == Angler.State.WAIT and a.parked == 0:
		hands.prompt = "E  Rest your rod in it"
		if go:
			park(player, p)
		return true
	hands.prompt = "Cast out first, then rest your rod in it"
	return not player.building()


static func park(player: Player, p: Base.Piece) -> void:
	var a := player.angler
	if a.pool != null or Vector2(player.bobber.x - p.pos.x, player.bobber.z - p.pos.z).length() > 44.0:
		a.message.emit("Your line is too far out for it" if a.pool == null else "It only holds a line in open water")
		return
	a.parked = p.id
	_ask(player, p, "deck_park", {"rod": a.cast_rod})
	Sfx.play("click", -6.0, 0.8)
	if player.line == Player.Line.BITE:
		_ask(player, p, "deck_bite")


## Back in your paws. With a bite on, that sets the hook.
static func lift(player: Player) -> void:
	var a := player.angler
	var bite := player.line == Player.Line.BITE and a.fish >= 0 and a._bite_left > 0.0
	_ask(player, player.world.base.pieces.get(a.parked), "deck_unpark") if player.world.base.pieces.has(a.parked) else null
	player.hold("rod")
	a.parked = 0
	if bite:
		a.player.world.shoal.request_hook.rpc_id(1, a.fish)
		a._begin_fight()
	else:
		Sfx.play("click", -6.0, 1.1)


## Every tick while the rod stands in a holder: the float still rides the waves and the hook hangs
## where it was, whatever you do.
static func watch(a: Angler, delta: float) -> void:
	var player := a.player
	var p: Base.Piece = player.world.base.pieces.get(a.parked)
	var why := ""
	if p == null:
		why = "The rod holder is gone. You have your rod back"
	elif player.global_position.distance_to(p.pos) > DeckData.LINE_REACH:
		why = "You went too far from your rod, so you took it along"
	if why:
		a._reset()
		a.message.emit(why)
		return
	a._wait(delta)


## For the words under the crosshair while a fish bites.
static func bite_words(a: Angler) -> String:
	if a.parked == 0:
		return "LMB  Hook"
	return "E  Grab your rod" if near_rod(a.player) else "A bite on your rod"


## Can we reach our rod from here, also from a seat beside it?
static func near_rod(player: Player) -> bool:
	var p: Base.Piece = player.world.base.pieces.get(player.angler.parked)
	return p != null and player.eye().distance_to(p.pos + Vector3.UP * 0.8) < (5.0 if player.sitting else Hands.ARM)


## While sitting. True when E went to the rod instead of standing up.
static func seated(hands: Hands) -> bool:
	var player := hands.player
	if _seat != 0 and player.global_position.distance_squared_to(_seat_at) > 0.5:
		_seat = 0                      # that was some other time
	if _seat != 0 and not player.world.base.pieces.has(_seat):
		_seat = 0
		player.stand_up()
		return true
	if player.angler.parked != 0 and near_rod(player):
		var bite := player.line == Player.Line.BITE
		if bite:
			hands.prompt = "E  Grab your rod"
			if Controls.tapped("interact"):
				lift(player)
				return true
			return false
		hands.prompt = "E  Stand up\nYour line is out"
	elif player.held == "rod" and hands.prompt.begins_with("E") and player.angler.state == Angler.State.IDLE:
		hands.keys = hands._held_keys()
	return false


# ------------------------------------------------------------------ places to sit

static func _spots(p: Base.Piece) -> Array:
	return DeckModels.PICNIC_SEATS if p.kind == "cove_picnic" else DeckModels.BED_SPOTS


## The free place nearest to where you look, or -1.
static func _place_on(hands: Hands, p: Base.Piece) -> int:
	var at: Vector3 = p.node.to_local(hands._piece_hit.get("position", hands.player.eye()))
	var best := -1
	var near := INF
	var spots := _spots(p)
	for i in spots.size():
		var far := Vector2(at.x - spots[i].x, at.z - spots[i].z).length()
		if far < near and _free(hands.player, p, i):
			near = far
			best = i
	return best


static func _free(player: Player, p: Base.Piece, i: int) -> bool:
	var spot: Vector3 = p.node.to_global(_spots(p)[i])
	for who: Player in player.world.players.values():
		if who != player and who.sitting and Vector2(who.global_position.x - spot.x, who.global_position.z - spot.z).length() < 0.6:
			return false
	return true


static func _sit_at(player: Player, p: Base.Piece, i: int) -> void:
	var spot: Vector3 = _spots(p)[i]
	_seat = p.id
	if p.kind == "deck_bed":
		_seat_at = p.node.to_global(Vector3(spot.x, 0.1, -0.42))
		player.sit_at(_seat_at, p.yaw + PI * 0.5, p.node.to_global(Vector3(signf(spot.x) * 1.25, 0.06, 0.0)))
		player.net_hammock = true
		return
	var side := signf(spot.z)
	_seat_at = p.node.to_global(Vector3(spot.x, 0.12, spot.z))
	player.sit_at(_seat_at, p.yaw + (PI if side < 0.0 else 0.0), p.node.to_global(Vector3(spot.x, 0.06, spot.z + side * 0.62)))


# ------------------------------------------------------------------ building

const EDGE_LOVERS := ["set_fishing", "rod_holder", "pier_lamp", "flag_post", "pier_bell"]
const AT_EDGE := 0.85


## Things for the edge stand right at it and look out over the water. False leaves the spot alone.
static func at_edge(builder: Builder, kind: String, at: Vector3) -> bool:
	if kind not in EDGE_LOVERS:
		return false
	var base := builder.player.world.base
	var c := Pieces.cell_of(Vector3(at.x, builder._pos.y + 0.2, at.z))
	var under := base.piece_in(Base.key(c, 0))
	if under == null or absf(builder._pos.y - Pieces.level_y(c.y)) > 0.1:
		return false
	var mid := Pieces.center(c)
	var half := 1.5
	var open: int = DeckSkin.open_sides(base, c)
	if under.kind == "walkway":
		half = DeckSkin.PLANK
		open = 15 & ~int(under.parts.get("walk", 0))
	var best := -1
	var near := AT_EDGE
	for d in 4:
		var gap := half - (at - mid).dot(Vector3(Pieces.DIRS[d]))
		if open >> d & 1 and gap < near and gap > -0.4:
			near = gap
			best = d
	if best < 0:
		return false
	var out := Vector3(Pieces.DIRS[best])
	var along := Vector3(-out.z, 0, out.x)
	var room := 1.5 - 0.2 if half > 1.0 else 1.5
	var shift := clampf(snappedf((at - mid).dot(along), 0.25), -room, room)
	var pos := mid + out * (half - 0.24) + along * shift
	var yaw := atan2(out.x, out.z) + builder._turns * PI * 0.5
	pos.y = builder._pos.y
	if not base.why_not(kind, Vector3i.ZERO, 0, pos, yaw).is_empty():
		return false
	builder._pos = pos
	builder._yaw = yaw
	builder.why = ""
	return true


## The menu has one entry for things that only look different. R goes to the next look, and the
## hammer remembers the last one.
static var _last_look := {}


static func family(kind: String) -> String:
	for first: String in DeckData.FAMILIES:
		if kind in DeckData.FAMILIES[first]:
			return first
	return ""


static func as_last(piece: String) -> String:
	return _last_look.get(piece, piece)


static func next_look(builder: Builder) -> void:
	var first := family(builder.kind)
	if first.is_empty():
		return
	var all: Array = DeckData.FAMILIES[first]
	builder.kind = all[(all.find(builder.kind) + 1) % all.size()]
	_last_look[first] = builder.kind
	Sfx.play("click", -10.0, 1.1)


## The ghost of a walkway already has the bends it will have, and a set shows only what fits.
static func ghost(builder: Builder) -> void:
	var base := builder.player.world.base
	match builder.kind:
		"walkway":
			builder._ghost_mesh.mesh = DeckSkin.walkway_mesh(DeckSkin.walk_mask(base, builder._cell))
			builder._ghost_kind = ""
		"landing":
			builder._ghost_mesh.basis = Pieces.dir_basis(builder._dir)
		"set_fishing", "set_harbour", "set_shade", "set_lazy", "set_green":
			var life := _life(builder.player)
			var all := DeckSets.all_of(builder.kind)
			var some := life.chosen if builder.why.is_empty() else all
			builder._ghost_mesh.mesh = DeckSets.ghost(builder.kind, life.way, some)
			builder._ghost_kind = ""
			if some != all:
				var fits := 0
				for i in 8:
					fits += some >> i & 1
				builder.player.hands.prompt = "%d of %d things fit here" % [fits, DeckSets.parts(builder.kind, 0).size()]


## Are we looking right at where the hammer would build? It also offers places further off.
static func _looking_at_it(builder: Builder) -> bool:
	var player := builder.player
	var at := Pieces.center(builder._cell)
	if Pieces.LIST[builder.kind].slot == "edge":
		at = Base._edge_mid(Base.slot_key(builder.kind, builder._cell, builder._dir)) + Vector3.UP * 0.6
	var to := at - player.eye()
	return (player.look_basis() * Vector3.FORWARD).angle_to(to) < clampf(1.1 / maxf(to.length(), 0.5), 0.14, 0.5)


## Does this place carry on from the last one? Floors go side by side. Rails stay on their line, or
## follow the outer edge round a corner: never across the middle of a deck.
static func _carries_on(base: Base, last: Vector4i, next: Vector4i) -> bool:
	if last.y != next.y:
		return false
	if next.w == 1:
		return last.w == 1 and absi(next.x - last.x) + absi(next.z - last.z) == 1            # a roof goes on like a floor
	var off := Vector2i(absi(next.x - last.x), absi(next.z - last.z))
	if next.w == 0:
		return last.w == 0 and off.x + off.y == 1
	if last.w == next.w and (off.x == 0 and off.y <= 2 if next.w == 2 else off.y == 0 and off.x <= 2):
		return true
	var here := Vector3i(next.x, next.y, next.z)
	var beside := here + (Vector3i(1, 0, 0) if next.w == 2 else Vector3i(0, 0, 1))
	return base.deck._planks(here) != base.deck._planks(beside) and Base._edge_mid(last).distance_to(Base._edge_mid(next)) < 3.2


## What a held button lays one after another. In the block set that's everything a house is made of.
static func in_rows(kind: String) -> bool:
	return kind in DeckData.SWEEP or Controls.block() and Pieces.role(kind) in ["floor", "wall", "window", "roof"] and not ShipDock.is_dock(kind)


## Holding the button with a floor, walkway or rail in hand lays the next one as soon as you look
## at a new free place.
static func laying(builder: Builder) -> bool:
	if not Controls.held("reel"):
		_held = 0.0
		return false
	var spot := Base.slot_key(builder.kind, builder._cell, builder._dir) if Pieces.LIST[builder.kind].slot != "free" else Vector4i.ZERO
	if Controls.tapped("reel"):
		_held = 0.0
		_laid = spot
		return false
	_held += builder.get_physics_process_delta_time()
	if not in_rows(builder.kind) or _held < LAY_AFTER or not builder.why.is_empty() or spot == _laid or not _looking_at_it(builder) \
			or not _carries_on(builder.player.world.base, _laid, spot):
		return false
	_held = LAY_AFTER - LAY_EVERY
	_laid = spot
	return true


## Hold and drag a rug from corner to corner. True while it is the rug's turn.
static func rug(builder: Builder) -> bool:
	if builder.kind != "deck_rug":
		_rug_from = Vector3.INF
		return false
	if Engine.get_physics_frames() - _rug_seen > 2:
		_rug_from = Vector3.INF        # something else was in hand meanwhile
	_rug_seen = Engine.get_physics_frames()
	var base := builder.player.world.base
	var life := base.deck
	# The hammer looks a few times a second. In between the spot is still the one we set.
	if builder._pos != _rug_put:
		_rug_to = Vector3(snappedf(builder._pos.x, 0.25), builder._pos.y, snappedf(builder._pos.z, 0.25))
	var to := _rug_to
	var across := absf(sin(builder.player.yaw)) > 0.7
	var plain := Vector2(1.5, 2.0) if across != (builder._turns % 2 == 1) else Vector2(2.0, 1.5)
	var size := plain
	var at := to
	if Controls.tapped("reel"):
		_rug_from = to
	var dragging := _rug_from.is_finite()
	if dragging and absf(_rug_from.y - to.y) < 0.3:
		var span := Vector2(absf(to.x - _rug_from.x), absf(to.z - _rug_from.z))
		if maxf(span.x, span.y) > 0.6:
			size = DeckData.rug_size(span)
			at = _rug_from + Vector3(signf(to.x - _rug_from.x) * size.x, 0, signf(to.z - _rug_from.z) * size.y) * 0.5
			at.y = _rug_from.y
		else:
			at = _rug_from
	life.rug = size
	_rug_put = at
	builder._pos = at
	builder._yaw = 0.0
	builder.why = life.why_not("deck_rug", Vector3i.ZERO, 0, at, 0.0, size)
	builder._draw()
	builder._ghost_mesh.mesh = DeckBatches.rug_mesh()
	builder._ghost_mesh.scale = Vector3(size.x, 1.6, size.y)
	var cost: Dictionary = life.cost_of("deck_rug", size)
	builder.player.hands.prompt = "%s by %s m%s" % [_metres(size.x), _metres(size.y), "    %d fibre" % cost.fibre if cost.has("fibre") else ""]
	if dragging and not Controls.held("reel"):
		_rug_from = Vector3.INF
		builder.player.swing()
		var why := builder.why
		if why.is_empty():
			why = base.build("deck_rug", Vector3i.ZERO, 0, at, 0.0)
		if why:
			builder.player.hands._say(why)
			Sfx.play("tick", -4.0, 0.6)
	return true


static func _metres(n: float) -> String:
	return "%d" % roundi(n) if is_equal_approx(n, roundf(n)) else "%.1f" % n


static func keys(kind: String) -> String:
	if kind == "deck_rug":
		return "LMB  Hold and drag    R  Turn    RMB  Pieces    X  Take away"
	var turn := "R  Turn" if family(kind).is_empty() else "R  Another look"
	if kind in DeckData.SWEEP:
		return "LMB  Place, hold for a row    %sRMB  Pieces    X  Take away" % ("" if turn == "R  Turn" else turn + "    ")
	return "LMB  Place    %s    RMB  Pieces    X  Take away" % turn if not family(kind).is_empty() else ""


# ------------------------------------------------------------------ the brush

## Keep holding the brush on cloth and everything round it takes the same colour. True when that
## is what the button is doing now.
static func brush(hands: Hands, p: Base.Piece, dye: int) -> bool:
	if not Controls.held("reel"):
		_held = 0.0
		_set_done = false
	if p == null or dye < 0 or p.kind not in DeckData.CLOTH:
		return false
	var life := _life(hands.player)
	var trim := hands.room.brush_trim
	var key := "paint_trim" if trim else "paint"
	var left := life.set_of(p).filter(func(o: Base.Piece) -> bool: return int(o.data.get(key, -1)) != dye)
	if left.size() > 1 or not left.is_empty() and left[0] != p:
		hands.prompt += "\nHold to paint all %d %s" % [life.set_of(p).size(), "cloths and cushions" if trim else "that go together"]
	if not Controls.held("reel") or _set_done:
		return _set_done
	_held += hands.get_physics_process_delta_time()
	if _held < HOLD_SET or left.is_empty():
		return _held > 0.05 and not left.has(p)
	_set_done = true
	left = left.slice(0, mini(Save.count(Items.FLOWERS[dye]), DeckData.SET_MOST))
	if left.is_empty():
		hands._say("Out of %s" % Items.name_of(Items.FLOWERS[dye]).to_lower())
		return true
	var why := life._paid("deck_set", p.id, {"ids": left.map(func(o: Base.Piece) -> int: return o.id), "color": dye, "side": int(trim)}, {Items.FLOWERS[dye]: left.size()})
	if why:
		hands._say(why)
	else:
		hands.player.swing()
		Sfx.play("brush", -6.0, 0.9)
	return true
