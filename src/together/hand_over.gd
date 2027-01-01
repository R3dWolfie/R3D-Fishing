class_name HandOver
extends Node3D
## Handing something to a friend. You hold it out, they take it. The host keeps the book: every
## handover has a ticket, the giver writes down what they paid until the host has settled it, and
## the taker writes down which tickets they've had. So it's there exactly once, whoever leaves
## when, and however often a message comes twice.

const FIELDS := ["hand_over"]
const REACH := 3.4                 # between the two of you, on the host
const LASTS := 30.0                # seconds something stays held out
const STRAY := 4.5                 # walk this far from where you held it out and it goes back
const ANSWER := 6.0                # seconds the giver has to pay
const TICKETS := 60                # how many of the last tickets a taker remembers
const COINS := "coins"             # money, held out like anything else
const COINS_MOST := 1000000
const FLIGHT := 0.34               # from one paw to the other

var together: Together
var offers := {}                   # peer -> {item, n, weight}, the same for everyone
var _mine := {}                    # what we hold out ourselves, before the host says so
var _step := 1                     # how much one more press adds: for money, as much as the first time
var _left := 0.0
var _from := Vector3.ZERO
var _held := ""
var _wait := 0.0                   # until we may ask again
var _shown := {}                   # peer -> [Node3D, what it shows]
var _flights: Array = []           # [node, giver, taker, seconds]
var _pace := {}                    # host: peer -> [tokens, when]
var _taking := {}                  # host: giver -> {ticket, to, item, n, until}
var _clock := 0.0
var journal := {}                  # host: ticket -> {from, to, item, n, fish, state: sent, done or back}


func _ready() -> void:
	Net.ended.connect(_on_ended)
	Net.left.connect(_on_left)
	Net.roster_changed.connect(_forget_gone)


# ------------------------------------------------------------------ what can be given

## Prizes with your name on them and tools stay yours. Baskets with an animal in them have papers.
static func givable(item: String) -> bool:
	if item.is_empty() or item.length() > 64 or item in RacePieces.RIBBONS or item == AnimalHome.BASKET or item == NightGlobe.KIND:
		return false
	if item == COINS:
		return true
	if item.begins_with("catch:"):
		return Cookbook.fresh(item)
	return item == "glow_bait" or Present.known(item) and not Items.is_gear(item)


static func has(item: String) -> int:
	return Save.money if item == COINS else Save.count(Cookbook.pack_id(item))


## How many of one thing can be on their way at once.
static func limit(item: String) -> int:
	return COINS_MOST if item == COINS else Items.STACK


static func _take(item: String, n: int, caught: Array) -> bool:
	if item != COINS:
		return Save.take({Cookbook.pack_id(item): n}, caught)
	if Save.money < n:
		return false
	Save.money -= n
	Save.touch()
	return true


static func _give(item: String, n: int) -> void:
	if item == COINS:
		Save.money += n
		Save.touch()
	else:
		Save.give({item: n})


## Fish go one at a time: each has its own weight.
static func most(item: String) -> int:
	return mini(has(item), 1 if item.begins_with("catch:") else limit(item))


static func words(item: String, n: int) -> String:
	if item == COINS:
		return "$%d" % n
	if Present.is_one(item):
		return "a present"
	return Items.name_of(item) + (" x%d" % n if n > 1 else "")


static func _weight(item: String) -> float:
	if not item.begins_with("catch:"):
		return 0.0
	var at := Save._cheapest_fish(Save.bag, str(Cookbook.fish_index(item)))
	return float(Save.bag[at].weight) if at >= 0 else 0.0


static func _room(item: String) -> int:
	if item == COINS:
		return COINS_MOST
	if item.begins_with("catch:"):
		return mini(1, Save.fish_room())
	var n := 0
	while n < Items.STACK and Save.room_for({item: n + 1}):
		n += 1
	return n


# ------------------------------------------------------------------ holding it out

func offer(p: Player, item: String, n: int) -> void:
	n = mini(n, most(item))
	if n < 1 or not givable(item):
		return
	if _mine.is_empty():
		_from = p.global_position
		_held = p.held + p.held_item
		Sfx.play("click", -10.0, 1.2)
		_step = n if item == COINS else 1
	_left = LASTS
	_mine = {"item": item, "n": n, "weight": _weight(item)}
	_hold_out.rpc_id(1, item, n, _mine.weight)


func put_away() -> void:
	if not _mine.is_empty():
		_mine = {}
		_hold_out.rpc_id(1, "", 0, 0.0)


## Our keys while we hold something out.
func holding(h: Hands, delta: float) -> bool:
	if _mine.is_empty():
		return false
	var p := h.player
	var ship := p.boat()
	if _left <= 0.0 or p.held + p.held_item != _held or ship == null and p.global_position.distance_to(_from) > STRAY:
		put_away()
		return false
	var item: String = _mine.item
	if has(item) < int(_mine.n):
		offer(p, item, has(item))
		if has(item) < 1:
			put_away()
			return false
	var all := most(item)
	h.prompt = "Holding out %s" % words(item, _mine.n)
	h.keys = (("E  $%d more    " % mini(_step, all - int(_mine.n)) if item == COINS else "E  One more, hold for all    ") if int(_mine.n) < all else "") + "X  Put it away"
	if Controls.tapped("take_down"):
		put_away()
		Sfx.play("click", -10.0, 0.9)
		return true
	var more := together._press(-1, delta)           # held down, it's all of it
	if more > 0 and int(_mine.n) < all:
		offer(p, item, all if more == 2 and item != COINS else mini(all, int(_mine.n) + _step))
		Sfx.play("click", -12.0, 1.2 + 0.02 * mini(int(_mine.n) / _step, 40))
	return true


## Taking what a friend holds out.
func take(giver: int) -> void:
	var it: Dictionary = offers.get(giver, {})
	if it.is_empty() or _wait > 0.0:
		return
	var room := _room(it.item)
	if room < 1:
		together.noted.emit("Your tackle box is full" if it.item.begins_with("catch:") else "Your pack is full")
		return
	_wait = 0.15
	_ask_take.rpc_id(1, giver, room)


func _physics_process(delta: float) -> void:
	_clock += delta
	_wait -= delta
	_left -= delta
	if _taking.is_empty() or not multiplayer.is_server():
		return
	for giver: int in _taking.keys():
		if _clock > float(_taking[giver].until):
			_taking.erase(giver)


# ------------------------------------------------------------------ on the host

@rpc("any_peer", "reliable", "call_local")
func _hold_out(item: String, n: int, weight: float) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = together.world.players.get(peer)
	if p == null or not _may(peer):
		_offer.rpc_id(peer, peer, offers.get(peer, {}).get("item", ""), offers.get(peer, {}).get("n", 0), 0.0)
		return
	if item.is_empty() or n < 1:
		if offers.has(peer):
			_offer.rpc(peer, "", 0, 0.0)
		return
	var fish := item.begins_with("catch:")
	if not givable(item) or n > (1 if fish else limit(item)) or not is_finite(weight) or weight < 0.0 or weight > 5001.0 or p.frozen or p.asleep:
		_offer.rpc(peer, "", 0, 0.0)
		return
	_offer.rpc(peer, item, n, weight if fish else 0.0)


## A dozen changes in a row, then four a second.
func _may(peer: int) -> bool:
	var was: Array = _pace.get(peer, [12.0, _clock])
	var left := minf(12.0, float(was[0]) + (_clock - float(was[1])) * 4.0)
	_pace[peer] = [maxf(0.0, left - 1.0), _clock]
	return left >= 1.0


@rpc("authority", "reliable", "call_local")
func _offer(peer: int, item: String, n: int, weight: float) -> void:
	var before := offers.has(peer)
	if item.is_empty() or n < 1:
		offers.erase(peer)
		if peer == Net.my_id():
			_mine = {}
		return
	offers[peer] = {"item": item, "n": n, "weight": weight}
	var me := together.world.me
	var p: Player = together.world.players.get(peer)
	if before or me == null or p == null or p == me or me.global_position.distance_to(p.global_position) > 7.0:
		return
	together.told.emit("%s holds out %s" % [Net.name_of(peer), words(item, n)])
	Sfx.play_at("click", p.global_position + Vector3.UP, -6.0, 1.3, 12.0)


@rpc("any_peer", "reliable", "call_local")
func _ask_take(giver: int, room: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var world := together.world
	var it: Dictionary = offers.get(giver, {})
	if it.is_empty() or room < 1 or _taking.has(giver) or not world.players.has(peer) or Pets.owner_token(peer).is_empty() or Pets.owner_token(giver).is_empty():
		return
	if not together.close(world.players.get(peer), world.players.get(giver), REACH) and not world.aloft.lowers(giver, peer):
		_say.rpc_id(peer, "Come a little closer")
		return
	var ticket := Crypto.new().generate_random_bytes(12).hex_encode()
	var n := mini(int(it.n), room)
	_taking[giver] = {"ticket": ticket, "to": peer, "item": it.item, "n": n, "until": _clock + ANSWER}
	_pay.rpc_id(giver, world.isles.world_id, ticket, it.item, n)


## The giver has written it down and let go of it. From here the host has it.
@rpc("any_peer", "reliable", "call_local")
func _paid(ticket: String, fish: Dictionary) -> void:
	if not multiplayer.is_server() or not Net.active or not _is_ticket(ticket):
		return
	var giver := Net.sender()
	var token := Pets.owner_token(giver)
	if token.is_empty():
		return
	if journal.has(ticket):
		# The same message again: say again how it went, nothing more.
		if journal[ticket].from == token and journal[ticket].state != "sent":
			_settled.rpc_id(giver, together.world.isles.world_id, ticket, journal[ticket].state == "done")
		return
	var deal: Dictionary = _taking.get(giver, {})
	if deal.is_empty() or deal.ticket != ticket:
		_settled.rpc_id(giver, together.world.isles.world_id, ticket, false)
		return
	_taking.erase(giver)
	var caught := {}
	if deal.item.begins_with("catch:"):
		caught = together.world.base.kitchen._checked_fish(deal.item, fish) if fish.size() <= 3 else {}
		if caught.is_empty():
			_settled.rpc_id(giver, together.world.isles.world_id, ticket, false)
			return
	var to := Pets.owner_token(deal.to) if Net.roster.has(deal.to) else ""
	var entry := {"from": token, "to": to, "item": deal.item, "n": deal.n, "fish": caught, "state": "sent"}
	journal[ticket] = entry
	_less(giver, deal.item, deal.n)
	if to.is_empty():
		# They left just now, and it was never sent: it goes back.
		entry.state = "back"
		_settled.rpc_id(giver, together.world.isles.world_id, ticket, false)
		return
	if together.world.aloft.lower(giver, deal.to, ticket, deal.item):
		return                           # it comes down from a balloon: land() once it's there
	_receive.rpc_id(deal.to, together.world.isles.world_id, ticket, deal.item, deal.n, caught, Net.name_of(giver))


## Host: what was let down from a balloon has arrived.
func land(ticket: String, from: String) -> void:
	var entry: Dictionary = journal.get(ticket, {})
	if entry.get("state", "") != "sent":
		return
	for peer: int in Net.roster:
		if Pets.owner_token(peer) == entry.to:
			_receive.rpc_id(peer, together.world.isles.world_id, ticket, entry.item, entry.n, entry.fish, from)
			return


@rpc("any_peer", "reliable", "call_local")
func _cannot(ticket: String) -> void:
	if multiplayer.is_server() and _taking.get(Net.sender(), {}).get("ticket", "") == ticket:
		_taking.erase(Net.sender())
		_offer.rpc(Net.sender(), "", 0, 0.0)


func _less(giver: int, item: String, n: int) -> void:
	var it: Dictionary = offers.get(giver, {})
	if it.get("item", "") == item:
		var rest := int(it.n) - n
		_offer.rpc(giver, item if rest > 0 else "", maxi(0, rest), 0.0)


## The taker has it in their pack.
@rpc("any_peer", "reliable", "call_local")
func _got(ticket: String) -> void:
	if not multiplayer.is_server() or not journal.has(ticket):
		return
	var entry: Dictionary = journal[ticket]
	var taker := Net.sender()
	if entry.state != "sent" or entry.to != Pets.owner_token(taker):
		return
	entry.state = "done"
	for giver: int in Net.roster:
		if Pets.owner_token(giver) == entry.from:
			_settled.rpc_id(giver, together.world.isles.world_id, ticket, true)
			_handed.rpc(giver, taker, entry.item, entry.n)
			return


## The giver has crossed it off. Nobody will ask about this ticket again.
@rpc("any_peer", "reliable", "call_local")
func _closed(ticket: String) -> void:
	if multiplayer.is_server() and journal.has(ticket) and journal[ticket].state != "sent" and journal[ticket].from == Pets.owner_token(Net.sender()):
		journal.erase(ticket)


func send_to(peer: int) -> void:
	for other: int in offers:
		_offer.rpc_id(peer, other, offers[other].item, offers[other].n, offers[other].weight)
	resume(peer)


## Settles what was under way when they left, on both sides.
func resume(peer: int) -> void:
	var token := Pets.owner_token(peer)
	if token.is_empty():
		return
	var key := together.world.isles.world_id
	var states := {}
	for ticket: String in journal:
		var entry: Dictionary = journal[ticket]
		if entry.from == token:
			states[ticket] = entry.state
		if entry.to == token and entry.state == "sent":
			_receive.rpc_id(peer, key, ticket, entry.item, entry.n, entry.fish, "")
	_resume.rpc_id(peer, key, states)


func _on_left(peer: int, _who: String) -> void:
	_pace.erase(peer)
	_taking.erase(peer)              # they never paid
	if offers.has(peer) and multiplayer.is_server():
		_offer.rpc(peer, "", 0, 0.0)


# ------------------------------------------------------------------ the giver and the taker

static func _is_ticket(ticket: String) -> bool:
	return ticket.length() == 24 and ticket.is_valid_hex_number()


static func _book(key: String) -> Dictionary:
	return Save.hand_over.get_or_add(key, {"out": {}, "had": []})


@rpc("authority", "reliable", "call_local")
func _pay(key: String, ticket: String, item: String, n: int) -> void:
	var caught: Array = []
	if _mine.get("item", "") != item or n < 1 or n > int(_mine.n) or not _take(item, n, caught):
		_cannot.rpc_id(1, ticket)
		return
	var fish := {}
	if not caught.is_empty():
		fish = {"fish_id": item.trim_prefix("catch:"), "weight": caught[0].weight, "value": caught[0].value}
	_book(key).out[ticket] = {"item": item, "n": n, "fish": fish}
	PetPayments._save_pack()           # what we paid and the note of it, in one go
	_mine.n = int(_mine.n) - n
	if int(_mine.n) < 1:
		_mine = {}
	_paid.rpc_id(1, ticket, fish)


@rpc("authority", "reliable", "call_local")
func _receive(key: String, ticket: String, item: String, n: int, fish: Dictionary, from: String) -> void:
	var book := _book(key)
	if not book.had.has(ticket):
		if item.begins_with("catch:"):
			together.world.base.kitchen._return_fish(fish)
		else:
			_give(item, n)
		book.had.append(ticket)
		while book.had.size() > TICKETS:
			book.had.pop_front()
		PetPayments._save_pack()
		together.noted.emit("%s from %s" % [words(item, n), from] if from else "%s was waiting for you" % words(item, n))
		Sfx.play("coin" if item == COINS else "pickup", -6.0, 1.1)
	_got.rpc_id(1, ticket)


@rpc("authority", "reliable", "call_local")
func _settled(key: String, ticket: String, taken: bool) -> void:
	var book := _book(key)
	var paid: Dictionary = book.out.get(ticket, {})
	if not paid.is_empty():
		book.out.erase(ticket)
		if not taken:
			_give_back(paid)
		PetPayments._save_pack()
	_closed.rpc_id(1, ticket)


@rpc("authority", "reliable", "call_local")
func _resume(key: String, states: Dictionary) -> void:
	var book := _book(key)
	for ticket: String in book.out.keys():
		if states.get(ticket, "") != "sent":           # a ticket the host never saw was never taken
			_settled(key, ticket, states.get(ticket, "") == "done")
	for ticket: String in states:
		if states[ticket] != "sent" and not book.out.has(ticket):
			_closed.rpc_id(1, ticket)


func _give_back(paid: Dictionary) -> void:
	if not paid.fish.is_empty():
		together.world.base.kitchen._return_fish(paid.fish)
	else:
		_give(paid.item, int(paid.n))
	together.noted.emit(("%s is back" if paid.item == COINS else "%s is back in your pack") % words(paid.item, int(paid.n)))


@rpc("authority", "reliable", "call_local")
func _say(line: String) -> void:
	together.noted.emit(line)


static func tidy(raw: Variant) -> Dictionary:
	var clean := {}
	if raw is not Dictionary:
		return clean
	for key: Variant in raw.keys().slice(-80):
		var book: Variant = raw[key]
		if key is not String or key.length() != 24 or book is not Dictionary:
			continue
		var out := {}
		var paid: Variant = book.get("out")
		if paid is Dictionary:
			for ticket: Variant in paid:
				var row: Variant = paid[ticket]
				if ticket is String and _is_ticket(ticket) and row is Dictionary and row.get("item") is String and row.item.length() <= 64 \
						and (row.get("n") is int or row.get("n") is float) and row.n >= 1 and row.n <= limit(row.item) and row.get("fish") is Dictionary:
					out[ticket] = {"item": row.item, "n": int(row.n), "fish": row.fish}
		var had: Variant = book.get("had")
		var seen: Array = had.filter(func(t: Variant) -> bool: return t is String and _is_ticket(t)).slice(-TICKETS) if had is Array else []
		if not out.is_empty() or not seen.is_empty():
			clean[key] = {"out": out, "had": seen}
	return clean


func save_state() -> Dictionary:
	return journal.duplicate(true)


func load_state(data: Variant) -> void:
	journal = {}
	if data is Dictionary:
		for ticket: Variant in data:
			var row: Variant = data[ticket]
			if ticket is String and _is_ticket(ticket) and row is Dictionary and row.has_all(["from", "to", "item", "n", "fish", "state"]):
				journal[ticket] = row


## The book stays until the next world opens: this is heard before the world saves itself.
func _on_ended(_why: String) -> void:
	offers.clear()
	_mine = {}
	_taking.clear()
	_pace.clear()
	for peer: int in _shown:
		if is_instance_valid(_shown[peer][0]):
			_shown[peer][0].queue_free()
	_shown.clear()
	for flight: Array in _flights:
		flight[0].queue_free()
	_flights.clear()


func _forget_gone() -> void:
	for peer: int in _shown.keys():
		if not Net.roster.has(peer):
			_shown.erase(peer)           # it hung on their paw and went with them
	for peer: int in offers.keys():
		if not Net.roster.has(peer):
			offers.erase(peer)


# ------------------------------------------------------------------ what everyone sees

## One to three of it, close together, about as big as a paw can hold.
static func pile(item: String, n: int, size: float) -> Node3D:
	var root := Node3D.new()
	var mesh := GiveCoins.pouch() if item == COINS else Items.mesh_of(item)
	var box := mesh.get_aabb()
	var fit := size / maxf(box.get_longest_axis_size(), 0.01)
	var many := 1 if n < 2 or item == COINS else (2 if n < 5 else 3)
	for i in many:
		var one := MeshInstance3D.new()
		one.mesh = mesh
		one.material_override = Scenery.material()
		var turn := Basis(Vector3.UP, 0.5 + i * 1.9).scaled(Vector3.ONE * fit * (1.0 - 0.12 * i))
		var by: Vector3 = [Vector3.ZERO, Vector3(-0.52, 0.10, 0.12), Vector3(0.10, 0.5, 0.05)][i] * size
		one.transform = Transform3D(turn, by - turn * box.get_center())
		root.add_child(one)
	return root


## Each frame for every player. True while they hold something out.
func draw(p: Player, critter: Critter, delta: float) -> bool:
	var it: Dictionary = _mine if p.local else offers.get(p.id, {})
	var shown: Array = _shown.get(p.id, [])
	if it.is_empty():
		if not shown.is_empty():
			if is_instance_valid(shown[0]):
				shown[0].queue_free()
			_shown.erase(p.id)
		return false
	var what := [it.item, 1 if int(it.n) < 2 else (2 if int(it.n) < 5 else 3)]
	if shown.is_empty() or not is_instance_valid(shown[0]) or shown[1] != what:
		if not shown.is_empty() and is_instance_valid(shown[0]):
			shown[0].queue_free()
		var node := pile(it.item, it.n, (0.20 if p.local else 0.29) * (1.5 if it.item.begins_with("catch:") else 1.0))
		(p.camera as Node3D if p.local else critter.hand).add_child(node)
		if p.local:
			for one: MeshInstance3D in node.get_children():
				one.layers = RodModel.HELD_LAYER
				one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown = [node, what]
		_shown[p.id] = shown
	var bob := sin(Clock.now * 2.6 + p.id) * 0.012
	if p.local:
		shown[0].position = shown[0].position.lerp(Vector3(0.23, -0.10 + bob, -0.62), 1.0 - exp(-9.0 * delta)) if shown[0].position != Vector3.ZERO else Vector3(0.3, -0.45, -0.5)
		shown[0].visible = not Controls.clean
	else:
		shown[0].position = Vector3(0, 0.06 + bob, -0.09)
	return true


## A paw under it, while it's ours.
func paws(want: Array[Vector3]) -> void:
	if not _mine.is_empty():
		want[1] = Vector3(0.24, -0.225, -0.60)


func arm(peer: int) -> bool:
	return offers.has(peer) or peer == Net.my_id() and not _mine.is_empty()


static func _paw(p: Player) -> Vector3:
	if p.local:
		return p.camera.global_transform * Vector3(0.2, -0.2, -0.5)
	return p._critter.hand.global_position


@rpc("authority", "reliable", "call_local")
func _handed(giver: int, taker: int, item: String, n: int) -> void:
	var from: Player = together.world.players.get(giver)
	var to: Player = together.world.players.get(taker)
	if from == null or to == null:
		return
	if item.begins_with(CoupleThings.BOUQUET) and DisplayServer.get_name() != "headless":
		together.gestures.burst((from.global_position + to.global_position) * 0.5 + Vector3.UP * 1.6, true)
	if from.local:
		# The first time, how you'd make more of it.
		var plain: bool = item != COINS and not Present.is_one(item) and Save.tally.get("handed", 0) == 0 and Save.tally.get("wrapped", 0) == 0
		together.noted.emit("%s took %s%s" % [Net.name_of(taker), words(item, n), ". In a gift box it's a surprise" if plain else ""])
		Sfx.play("pickup", -10.0, 0.92)
		Save.tally_up("handed")
	if Net.dedicated or DisplayServer.get_name() == "headless" or from.global_position.distance_squared_to(to.global_position) > 100.0:
		return                           # from up in a balloon it came down by itself
	var node := pile(item, n, 0.28)
	add_child(node)
	node.global_position = _paw(from)
	_flights.append([node, from, to, 0.0])
	if not from.local and not to.local:
		Sfx.play_at("pickup", from.global_position + Vector3.UP, -8.0, 1.0, 14.0)


func _process(delta: float) -> void:
	for flight: Array in _flights.duplicate():
		flight[3] += delta
		var t := float(flight[3]) / FLIGHT
		if t >= 1.0 or not is_instance_valid(flight[1]) or not is_instance_valid(flight[2]):
			flight[0].queue_free()
			_flights.erase(flight)
			continue
		var soft := smoothstep(0.0, 1.0, t)
		flight[0].global_position = _paw(flight[1]).lerp(_paw(flight[2]), soft) + Vector3.UP * sin(t * PI) * 0.16
		flight[0].rotation.y = t * 2.5
		flight[0].scale = Vector3.ONE * (1.0 - 0.35 * soft)
