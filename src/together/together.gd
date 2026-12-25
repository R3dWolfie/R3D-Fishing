class_name Together
extends Node3D
## What friends do with each other, out in the world: hand things over, wave and point, hold on
## while a big fish is on the line, and see what the others are up to. This part finds out who
## you're looking at and what E does then. The rest is in the files beside it.

signal told(line: String)          # for the lines at the side
signal noted(line: String)         # for the middle of the screen: it's about you

const ARM := 2.7                   # as far as two paws reach
const WIDE := 0.36                 # how close your look has to pass to somebody's middle
const HOLD := 0.38                 # seconds until a press counts as holding the key
const APART := 0.7                 # closer than this you're looking past them
const WIDE_OFFER := 0.8            # with something held out to us it needn't be a good aim
const ARM_OFFER := 3.3
const STRAIGHT := 0.22             # with something to use behind them, look right at them

var world: World
var hand_over := HandOver.new()
var gestures := Gestures.new()
var landing := LandingHelp.new()
var heavy := HeavyPull.new()        # the row that makes, and the line round a post
var signs := BusySigns.new()
var pictures := PictureBox.new()
var sweet := Sweet.new()           # paw in paw, a kiss, a dance: two people who are fond of each other
var snug := Snug.new()             # two on one seat
var pairs := Pairs.new()           # and who belongs together
var notes := LoveNotes.new()
var carvings := Carvings.new()
var lanterns := WishLanterns.new()
var gifts := Gifts.new()           # presents, the winter tree and what goes with them: src/gifts
var plunge := Plunge.new()         # who falls in, and who laughs about it
var _pressed := -1.0               # how long E has been down on a friend, -1 when it isn't
var _press_on := 0
var _done := false                 # this press has had its effect
var _aim := Vector2.ZERO           # how far your look passes from their middle, and how far off they are


func _ready() -> void:
	name = "Together"
	Net.started.connect(_say_where)
	hand_over.name = "HandOver"
	gestures.name = "Gestures"
	landing.name = "Landing"
	heavy.name = "Heavy"
	signs.name = "Signs"
	pictures.name = "Pictures"
	sweet.name = "Sweet"
	snug.name = "Snug"
	pairs.name = "Pairs"
	notes.name = "Notes"
	carvings.name = "Carvings"
	lanterns.name = "Lanterns"
	gifts.name = "Gifts"
	plunge.name = "Plunge"
	for part: Node in [hand_over, gestures, landing, heavy, signs, pictures, sweet, snug, pairs, notes, carvings, lanterns, gifts, plunge]:
		part.set("together", self)
		add_child(part)


func reset() -> void:
	hand_over.journal = {}
	pairs.reset()
	notes.reset()
	carvings.reset()
	gifts.reset()
	plunge.reset()


func save_state() -> Dictionary:
	return {"hands": hand_over.save_state(), "pairs": pairs.save_state(), "notes": notes.save_state(), "carvings": carvings.save_state(), "gifts": gifts.save_state()}


func load_state(data: Variant) -> void:
	var state: Dictionary = data if data is Dictionary else {}
	hand_over.load_state(state.get("hands"))
	pairs.load_state(state.get("pairs"))
	notes.load_state(state.get("notes"))
	carvings.load_state(state.get("carvings"))
	gifts.load_state(state.get("gifts"))


## Everything somebody who just came needs to see what's going on.
func send_to(peer: int) -> void:
	hand_over.send_to(peer)
	gestures.send_to(peer)
	landing.send_to(peer)
	heavy.send_to(peer)
	snug.send_to(peer)
	sweet.send_to(peer)
	pairs.send_to(peer)
	notes.send_to(peer)
	carvings.send_to(peer)
	lanterns.send_to(peer)
	gifts.send_to(peer)


## Whoever comes later wants to know where the others are.
func _say_where() -> void:
	if Net.dedicated or multiplayer.is_server():
		return
	await get_tree().create_timer(3.0, false).timeout
	var others: Array[Player] = []
	if world.me != null:
		others = FriendView.others(world)
	if not others.is_empty():
		var first: Player = others[0]
		told.emit("%s is %s, %s" % [Net.name_of(first.id), FriendView.doing(world, first), FriendView.far(world.me.global_position, first.global_position)])


static func where(p: Player) -> Vector3:
	return p.global_position if p.local else p.net_position


## The middle of somebody's chest.
static func chest(p: Player) -> Vector3:
	var low := p.asleep or p.sitting or p.dive.ring > 0
	return p.global_position + Vector3.UP * (0.55 if low else (0.62 if p.swimming else 0.85))


## Both on their feet and near enough, with nothing solid between them. For the host.
func close(a: Player, b: Player, reach: float) -> bool:
	if a == null or b == null or a == b or a.frozen or b.frozen or a.asleep or b.asleep:
		return false
	var from := where(a) + Vector3.UP * 0.9
	var to := where(b) + Vector3.UP * 0.9
	return from.distance_squared_to(to) <= reach * reach and world.diving.clear_between(from, to)


## Who we look at, close enough to touch.
func friend_at(p: Player, reach := ARM) -> Player:
	var eye := p.camera.global_position if p.local else p.eye()
	var gives: Dictionary = hand_over.offers if p.local and reach == ARM else {}
	var far := eye + p.look_basis() * Vector3.FORWARD * (reach if gives.is_empty() else ARM_OFFER)
	var best: Player = null
	var nearest := reach if gives.is_empty() else ARM_OFFER
	for q: Player in world.players.values():
		if q == p or q.frozen or q.asleep or q.global_position.distance_squared_to(eye) > (reach + 1.6) ** 2:
			continue
		var foot := q.global_position + Vector3.UP * 0.25
		var top := foot + Vector3.UP * (0.8 if q.sitting else 1.15)
		var wide := WIDE_OFFER if gives.has(q.id) else WIDE
		if q.swimming:
			foot = chest(q) - Vector3.UP * 0.12
			top = foot + Vector3.UP * 0.24
			wide = 0.55
		var pair := Geometry3D.get_closest_points_between_segments(eye, far, foot, top)
		var gap := pair[0].distance_to(pair[1])
		var along := pair[0].distance_to(eye)
		if gap < wide and along < (nearest if gives.has(q.id) else minf(nearest, reach)):
			best = q
			nearest = along
			_aim = Vector2(gap, Vector2(eye.x - q.global_position.x, eye.z - q.global_position.z).length())
	return best if best != null and world.diving.clear_between(eye, chest(best)) else null


## Hands asks each tick, before anything else gets the keys. True when they're ours.
func hands(h: Hands, delta: float) -> bool:
	var p := h.player
	if p.frozen or p.asleep:
		_pressed = -1.0
		gestures.let_go()
		return false
	gestures.keys(p, delta)
	if gestures.busy(p):
		h.prompt = ""
		h.keys = "Move to stop" if gestures.kind_of(p.id) == Gestures.DANCE else ""
		return true
	var other := p.angler.state in [Angler.State.FIGHT, Angler.State.CHARGE, Angler.State.FLY]
	if other:
		_pressed = -1.0
		return false
	if world.players.size() < 2:
		_pressed = -1.0
		return _leave_behind(h, delta)
	if sweet.hands(h, delta):
		return true
	if landing.hold(h, delta):
		return true
	if hand_over.holding(h, delta):
		return true
	var friend := friend_at(p)
	if friend == null and h.aimed_piece() == null:
		friend = sweet.still_here(p)
		_aim = Vector2(0, 1.0)
	if friend == null:
		_pressed = -1.0
		return _leave_behind(h, delta)
	return _with(h, friend, delta) or _leave_behind(h, delta)


## Nobody to look at: notes, two names in a tree, lanterns, flowers in a bunch, a picnic.
func _leave_behind(h: Hands, delta: float) -> bool:
	var p := h.player
	if snug.meal(h, delta) or notes.hands(h, delta) or carvings.hands(h, delta) or lanterns.hands(h, delta):
		return true
	if p.held == "item" and p.held_item in Items.FLOWERS and not p.sitting and Controls.tapped("pick_piece") and CoupleThings.flowers_in_pack() >= CoupleThings.BUNCH:
		var made := CoupleThings.tie(p.held_item)
		if made:
			p.hold_item(made)
			noted.emit("Five flowers and a ribbon")
			Sfx.play("pickup", -8.0, 1.25)
		return true
	return false


## The line above the hotbar for what's ours to do with the thing in hand.
func keys(p: Player) -> String:
	for line: String in [sweet.keys(p), notes.keys(p), carvings.keys(p), lanterns.keys(p), gifts.keys(p)]:
		if line:
			return line
	if p.held == "item" and p.held_item in Items.FLOWERS and CoupleThings.flowers_in_pack() >= CoupleThings.BUNCH:
		return "Goes in the earth of a planter    RMB  Tie a bouquet"
	return ""


func _with(h: Hands, friend: Player, delta: float) -> bool:
	var p := h.player
	var who := Net.name_of(friend.id)
	# E and the right mouse are for the friend. The left mouse stays with what's in the
	# paw: a snack, the scooter, or under water a breath for them.
	if Controls.held("reel") or Controls.tapped("reel") or p.held_item == "air_bottle" and p.held == "item" and world.diving.wet(p):
		_pressed = -1.0
		return false
	if hand_over.offers.has(friend.id):
		var offer: Dictionary = hand_over.offers[friend.id]
		h.prompt = "E  Take %s from %s" % [HandOver.words(offer.item, offer.n), who]
		if Controls.tapped("interact"):
			hand_over.take(friend.id)
		return true
	if gestures.kind_of(friend.id) == Gestures.PAW:
		h.prompt = "E  High five %s\nHold it for a hug" % who
		match _press(friend.id, delta):
			1: gestures.ask(Gestures.CLAP, friend.id)
			2: gestures.ask(Gestures.HUG, friend.id)
		return true
	# Standing on somebody's toes at the stove, E is still for the stove.
	if _aim.y < APART or _usable(h.aimed_piece()) and (_aim.x > STRAIGHT or h.aimed_at() < _aim.y - 0.25):
		return false
	# Whoever steers, builds or works with a tool keeps their E for that.
	var ship := p.boat()
	if ship != null and ship.crew[0] == p.id and not p.deck.up or p.held in ["hammer", "brush", "bucket", "paper_roller"]:
		return false
	if world.shoal.net_target(p) >= 0:
		return false
	if friend.line == Player.Line.FIGHT:
		if landing.can_hold(p, friend):
			h.prompt = "E  Hold on to %s" % who
			if Controls.held("interact"):
				landing.start(friend.id)
			return true
		return false
	if p.dive.ring == 0 and friend.dive.ring > 0:
		return false                      # E holds on to their ring
	if pairs.offer_hands(h, friend):
		return true
	var mine := p.held_item if p.held == "item" else ""
	if HandOver.givable(mine) and HandOver.has(mine) > 0:
		var all := HandOver.most(mine)
		h.prompt = "E  Hold out %s to %s" % [HandOver.words(mine, 1), who]
		h.prompt += "\nHold it for all %d" % all if all > 1 else ""
		h.keys = "RMB  Give something else"
		match _press(friend.id, delta):
			1: hand_over.offer(p, mine, 1)
			2: hand_over.offer(p, mine, all)
	elif gestures.kind_of(p.id) == Gestures.PAW and gestures.acts[p.id].other == friend.id:
		h.prompt = "Paw up to %s, for a high five or a hug" % who
		h.keys = "X  Put it down"
		if Controls.tapped("interact") or Controls.tapped("take_down"):
			gestures.ask(Gestures.PAW, friend.id)
		return true
	elif sweet.offer_hands(h, friend):
		return true
	else:
		h.prompt = "E  Hold up a paw to %s" % who
		h.keys = "RMB  Give something"
		if Controls.tapped("interact"):
			gestures.ask(Gestures.PAW, friend.id)
	if Controls.tapped("pick_piece"):
		h.wants_panel.emit("give", friend.id)
	return true


static func _usable(p: Base.Piece) -> bool:
	return p != null and Pieces.LIST[p.kind].slot == "free" or p != null and Pieces.role(p.kind) in ["door", "fence"]


## A short press is 1 when it's let go, a long one 2 as soon as it's long enough.
func _press(on: int, delta: float) -> int:
	if Controls.tapped("interact"):
		_pressed = 0.0
		_press_on = on
		_done = false
	if _pressed < 0.0 or _press_on != on:
		return 0
	if Controls.held("interact"):
		_pressed += delta
		if _pressed >= HOLD and not _done:
			_done = true
			return 2
		return 0
	_pressed = -1.0
	return 0 if _done else 1


## Each frame for every player. True while the paw holds something of ours, so the tool in it is hidden.
func draw(p: Player, critter: Critter, delta: float) -> bool:
	if Net.dedicated:
		return false
	gestures.pose(p, critter, delta)
	plunge.draw(p, critter, delta)
	heavy.pose(p, critter, delta)
	gifts.pose(p)
	var full := hand_over.draw(p, critter, delta) or gestures.full(p.id) or sweet.full(p)
	if full:
		(p.view_rod if p.local else p._rod).visible = false
	return full


## Nothing for this body to do but stand there.
func idle(peer: int) -> bool:
	return not hand_over.arm(peer) and sweet.asking(peer) == Sweet.NONE and landing.helpers.is_empty() and signs.kind_of(peer) != BusySigns.CRANKING \
		and not (peer == Net.my_id() and absf(Clock.now - signs.turned) < 0.5)


## Our own two paws, as we see them.
func paws(view: Paws, who: Player, want: Array[Vector3], sure: Array) -> void:
	hand_over.paws(want)
	landing.paws(view, want, sure)
	plunge.paws(who, want, sure)
	gestures.paws(view, who, want, sure)
	sweet.paws(view, who, want, sure)
	LandedFish.paws(who, want, sure)


## Somebody landed a fish: everyone hears it from the host and sees it held up.
func caught(peer: int, species: int, weight: float) -> void:
	landing.landed(peer, species, weight)
	gestures.show_fish(peer, species, weight)
