class_name ReefHands
## What you do with the parts of a home under water, and what they say when you look.

const FEEDS := ["weed", "spoiled_fish", "fibre", "glow_bait"]        # after these, any crop
const MEAL := 0.25                 # days of food in one handful


## True when this piece has had its say.
static func use(hands: Hands, p: Base.Piece, go: bool) -> bool:
	var player := hands.player
	var base := player.world.base
	match p.kind:
		ReefHome.DOOR:
			if player.building():
				return false
			hands.prompt = "Sea door. Swim right through"
			return true
		ReefHome.CHUTE:
			if player.building():
				return false
			hands.prompt = "Splash chute. Step in and it slides you out" if base.is_room(Pieces.cell_of(player.global_position + Vector3.UP * 0.3)) else "Splash chute. Swim to its mouth and it takes you in"
			return true
		ReefHome.WINDOW:
			if not base.rooms.has(Pieces.cell_of(player.global_position + Vector3.UP * 0.3)):
				return false
			hands.prompt = "E  Sit among the fish"
			if go:
				_sit(player, p)
			return not player.building() or go
		ReefHome.LANTERN:
			hands.prompt = base.reef.lantern_words(p)
			return not player.building()
		ReefHome.FEEDER:
			_feed(hands, p, go)
			return not player.building() or go
		ReefHome.LIFT:
			_bell(hands, p, go)
			return not player.building() or go
	if ReefHome.is_room(p.kind) and not player.building():
		var c := _cell_seen(hands, p)
		var lid := ReefWays.lid_words(base, p, player)
		if lid and not hands._piece_hit.is_empty() and absf(hands._piece_hit.normal.y) > 0.6 and hands._piece_hit.position.y > p.at().y + 2.0:
			hands.prompt = lid
			if go:
				ReefWays.through_lid(base, p, player)
			return true
		if player.swimming and not base.reef.can_get_in(c):
			hands.prompt = "No way in yet. Put a sea door in its side"
			return true
	return false


static func _cell_seen(hands: Hands, p: Base.Piece) -> Vector3i:
	if p.kind != ReefHome.DOME or hands._piece_hit.is_empty():
		return p.cell
	var c := Pieces.cell_of((hands._piece_hit.position as Vector3).lerp(p.at() + Vector3.UP, 0.1))
	return c if hands.player.world.base.is_room(c) else p.cell


static func _sit(player: Player, p: Base.Piece) -> void:
	var base := player.world.base
	if not player.world.together.snug.take(player, p):
		return
	var seat := ReefFittings.seat_frame(base, p)
	var to := -seat.basis.z
	player._homely_seat = null
	player.sitting = true
	player.angler.cancel()
	player.teleport(seat.origin)
	player._exit = seat.origin - to * 1.19 - Vector3.UP * 0.12
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = 0.0
	base.reef.sat_down(p)
	Save.tally_up("sea_seats")


## What we'd put in: scraps first, then the crop we have most of.
static func meal() -> String:
	for item: String in FEEDS:
		if Save.count(item) > 0:
			return item
	var best := ""
	for item: String in Save.pack:
		var info: Dictionary = Items.LIST.get(item, {})
		if info.has("food") and info.has("crop") and Save.count(item) > Save.count(best):
			best = item
	return best


static func good_food(item: String) -> bool:
	return item in FEEDS or Items.LIST.get(item, {}).has("crop") and Items.LIST[item].has("food")


static func food_words(p: Base.Piece) -> String:
	var left := float(p.data.get("food", 0.0))
	if left <= 0.0:
		return "Empty"
	return "Food for %s" % ("less than half a day" if left < 0.5 else ("a day" if left < 1.25 else ("a day and a half" if left < 1.75 else "two days")))


static func _feed(hands: Hands, p: Base.Piece, go: bool) -> void:
	var left := float(p.data.get("food", 0.0))
	var item := meal()
	var words := "Fish feeder. " + food_words(p)
	if left > ReefFittings.FULL - MEAL:
		hands.prompt = words
	elif item.is_empty():
		hands.prompt = words + ". They like weeds, crops and small scraps"
	else:
		hands.prompt = "%s\n%s" % [hands.put_line("Put in %s" % Items.name_of(item).to_lower(), hands.player.held_item == item), words]
		if hands.puts_in(go) and Save.count(item) > 0:
			var base := hands.player.world.base
			var receipt := base._hold_payment({item: 1}, [])
			if Save.take({item: 1}):
				hands.player.swing()
				base._send_paid_use(p.id, "reef_feed", {"item": item}, receipt)
			else:
				base._use_pending.erase(receipt)


## The host's side: one handful, if there's room for it.
static func host_feed(base: Base, p: Base.Piece, data: Dictionary, receipt: int) -> String:
	var item: Variant = data.get("item")
	if p.kind != ReefHome.FEEDER or item is not String or not good_food(item) or receipt <= 0:
		return "They don't eat that"
	var left := float(p.data.get("food", 0.0))
	if left > ReefFittings.FULL - MEAL:
		return "It's full"
	p.data["food"] = minf(ReefFittings.FULL, left + MEAL)
	return ""


static func _bell(hands: Hands, p: Base.Piece, go: bool) -> void:
	var player := hands.player
	var base := player.world.base
	var share := ReefFittings.ride_share(p)
	var up: bool = p.data.get("up", false)
	var here := ReefFittings.bell_at(p)
	if share > 0.0 and share < 1.0 and Clock.now > float(p.data.get("at", 0.0)):
		hands.prompt = "The bell is on its way"
		return
	if player.eye().distance_to(here + Vector3.UP * 1.1) < Hands.ARM:
		hands.prompt = "E  Climb in. It goes %s" % ("down" if up else "up")
		if go:
			base.reef.climb_in(p)
			base.ask(p.id, "bell_line", {"up": not up, "aboard": true})
	else:
		hands.prompt = "E  Call the bell %s" % ("down" if up else "up")
		if go:
			base.ask(p.id, "bell_line", {"up": not up})


## While we ride. True keeps every other hand still.
static func aboard(hands: Hands) -> bool:
	var base := hands.player.world.base
	if base.reef.ride == 0:
		return false
	var p: Base.Piece = base.pieces.get(base.reef.ride)
	if p == null:
		return false
	var share := ReefFittings.ride_share(p)
	var still := share <= 0.0 or share >= 1.0
	var up: bool = p.data.get("up", false)
	if still and Clock.now > float(p.data.get("at", 0.0)) + 0.5:
		hands.prompt = "E  Step out    Space  %s" % ("Down again" if up else "Up again")
		if Controls.tapped("interact"):
			base.reef.climb_out()
		elif Controls.tapped("up"):
			base.ask(p.id, "bell_line", {"up": not up, "aboard": true})
	else:
		hands.prompt = "%d m" % maxi(0, roundi(-ReefFittings.bell_at(p).y - 1.0))
		if Controls.tapped("interact"):
			base.reef.climb_out()
	return true
