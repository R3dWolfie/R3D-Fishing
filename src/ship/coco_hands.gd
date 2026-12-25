class_name CocoHands
extends RefCounted
## Your hands and feet on the Coconut: in and out by the pool, up to the sand and down
## again, a seat, the wheel. Whoever plays it moves themselves; the host says who may come
## aboard and whether there's room to get out.

const ARM := 2.5
const CLOSE := 3.0                     # to the husk, for the host: a bit more than CocoHull.REACH

# When things happened, on the yard's own clock.
static var _coming := ["", -9.0]       # how we're getting in, and when we asked
static var _asked := -9.0              # when we last asked to get out
static var _why := ["", -9.0]          # why nobody can hop out, looked at again now and then
static var _dock: Array = [null, -9.0]
static var _welcomed := false          # we've been told what the room is for


# ------------------------------------------------------------------ from outside

## Bobbing beside it we climb up, further down we swim in.
static func _under(who: Player, ship: Ship) -> bool:
	return not ship.at_surface() and ship.berth != Ship.Berth.HELD or who.world.base.is_wet(who.eye() + Vector3.UP * 0.55)


## What E does for somebody who looks at it from outside.
static func way_in(who: Player, ship: Ship) -> String:
	if _under(who, ship):
		return "E  Swim into %s" % ship.title
	return "E  Board %s" % ship.title if ship.berth == Ship.Berth.HELD else "E  Climb up on %s" % ship.title


static func board(who: Player, ship: Ship) -> void:
	_come(who, ship, "pool" if _under(who, ship) else ("helm" if ship.berth == Ship.Berth.HELD else "top"))


static func _come(who: Player, ship: Ship, by: String) -> void:
	_coming = [by, ship.yard._time]
	who.world.shipyard.order(ship.id, "board", {"by": by})


## Every step while we're not aboard: we slide off the husk, and coming up in the pool takes us in.
static func outside(who: Player, _delta: float) -> void:
	if not WillowHands.waking.is_empty():
		return                           # we wake up in there
	for ship in CocoHull.afloat:
		if ship.global_position.distance_squared_to(who.global_position) > 42.0 or ship.berth == Ship.Berth.BUILDING:
			continue
		var head := ship.global_transform.affine_inverse() * who.eye()
		if not CocoHull.in_well(head) or head.y < -2.2 or CocoHull.out(head, 0.6) > 1.0:
			continue
		if ship.crew.has(0):
			if absf(ship.yard._time - float(_coming[1])) > 0.7:
				_come(who, ship, "pool")
		else:
			who.velocity.y = minf(who.velocity.y, -0.8)
			who.angler.message.emit("%s is full" % ship.title)
	CocoHull.keep_out(who)


## The first step aboard: by the pool, up on the sand, or in a seat.
static func arrive(who: Player, ship: Ship) -> void:
	var by: String = _coming[0] if absf(ship.yard._time - float(_coming[1])) < 4.0 else ""
	_coming = ["", -9.0]
	var seat := ship.rider(who.id)
	who.deck.why = ""
	who.yaw = wrapf(ship.rotation.y + ship.seat_turn(seat), -PI, PI)
	if by == "pool":
		who.deck.stand(CocoWalk.AT_POOL, ship)
		who.yaw = ship.rotation.y
		who.pitch = -0.04
		Sfx.play("splash", -13.0, 1.3)
	elif by == "top":
		var at := ship.global_transform.affine_inverse() * who.global_position
		var flat := Vector2(at.x, at.z).normalized() * 9.0
		who.deck.stand(CocoWalk.hold(Vector3(flat.x, CocoHull.DECK, flat.y)), ship)
		who.yaw = wrapf(ship.rotation.y + atan2(flat.x, flat.y), -PI, PI)
		Sfx.play("step", -10.0, 0.8)
	elif by == "helm" and seat != 0:
		who.deck.stand(CocoWalk.AT_LADDER, ship)


# ------------------------------------------------------------------ on top, and down again

## When the ship goes under, whoever is on the sand comes in first. Also when it went under
## with us still thinking we're up there.
static func mind_the_top(who: Player, ship: Ship) -> void:
	if not who.deck.up or not CocoWalk.on_top(who.deck.at) or ship.berth != Ship.Berth.FREE:
		return
	if ship.waterline(ship.global_position) - ship.global_position.y < 0.34:
		return
	_down(who, ship)
	if ship.crew[0] != who.id:
		who.angler.message.emit("Going down. Everybody inside")


static func _down(who: Player, ship: Ship) -> void:
	who.angler.cancel()
	who.sitting = false
	var n := ship.rider(who.id)
	who.deck.stand(CocoWalk.AT_LADDER + Vector3(-0.42 * (n % 3), 0, 0.34 * (n / 3)), ship)
	Sfx.play("step", -9.0, 0.75)


static func _up(who: Player, ship: Ship) -> void:
	who.deck.stand(CocoWalk.AT_HATCH, ship)
	Sfx.play("step", -9.0, 1.0)


## Down into the pool: we sink in while the host looks whether there's room below.
static func dive_out(who: Player, ship: Ship, delta: float) -> void:
	var now := ship.yard._time
	if absf(now - _asked) > 1.2:
		_asked = now
		who.world.shipyard.order(ship.id, "leave", {"by": "pool"})
		Sfx.play("splash", -9.0, 1.1)
	who.deck.fell = false
	who.deck.landed = true
	who.deck.at.y = move_toward(who.deck.at.y, CocoHull.FLOOR - 0.2, delta * 1.6)
	if now - _asked > 1.0:
		who.deck.at = CocoWalk.AT_POOL       # no word, or no room


static func _why_not_out(ship: Ship) -> String:
	if absf(ship.yard._time - float(_why[1])) > 0.24:
		_why = [CocoHull.why_in(ship), ship.yard._time]
	return _why[0]


## The ladder, the pool, the hatch and the sand, when we look at them. `closer` is how far
## off the furniture is that we look at. True when that's what E is for now.
static func spots(h: Hands, ship: Ship, from: Vector3, look: Vector3, closer: float) -> bool:
	var who := h.player
	var go := Controls.tapped("interact")
	if CocoWalk.on_top(who.deck.at):
		var t := (CocoHull.DECK + 0.05 - from.y) / look.y if look.y < -0.05 else INF
		if t > ARM:
			return false
		var at := from + look * t
		if Vector2(at.x, at.z).distance_to(CocoHull.LADDER) < 0.48:
			h.prompt = "E  Climb down inside"
			h.keys = _keys(h, ship)
			if go:
				_down(who, ship)
			return true
		if who.building() or (Vector2(at.x, at.z) / (CocoHull.SAND - Vector2.ONE * 0.25)).length() > 1.0 or Vector2(at.x, at.z).distance_to(CocoHull.PALM) < 0.45:
			return false
		h.prompt = "E  Sit in the sand"
		h.keys = _keys(h, ship)
		if go:
			who.set_meta("willow_from", who.deck.at)
			who.deck.at = Vector3(at.x, CocoHull.DECK - 0.32, at.z)
			who.deck.resting = true
			who.deck.landed = true
			who.sitting = true
			who.angler.cancel()
		return true
	var t := (CocoHull.FLOOR + 0.05 - from.y) / look.y if look.y < -0.05 else INF
	var at := from + look * t
	if t < ARM + 0.6 and t < closer and Vector2(at.x, at.z).distance_to(CocoHull.POOL) < CocoHull.POOL_R - 0.06:
		if who.angler.state != Angler.State.IDLE:
			h.keys = _keys(h, ship)          # with a line out E is for the net, not for a dive
			return true
		var no := _why_not_out(ship)
		h.prompt = "E  Dive out" if no.is_empty() else no
		CocoCradle.at_pool(h, ship)
		h.keys = _keys(h, ship)
		if go:
			if no.is_empty():
				who.deck.at = Vector3(CocoHull.POOL.x, CocoHull.FLOOR, CocoHull.POOL.y)
				dive_out(who, ship, 0.0)
			else:
				h._say(no)
		return true
	# The ladder is an upright line: how close do we look past it?
	var flat := Vector2(look.x, look.z)
	if flat.length() < 0.05:
		return false
	var to := CocoHull.LADDER - Vector2(from.x, from.z)
	var off := absf(to.cross(flat.normalized()))
	var far := to.dot(flat.normalized()) / flat.length()
	if off < 0.30 and far > 0.0 and far < ARM and far < closer:
		var open := ship.at_surface()
		h.prompt = "E  Climb up on top" if open else "The hatch opens at the surface"
		h.keys = _keys(h, ship)
		if go and open:
			_up(who, ship)
		return true
	return false


# ------------------------------------------------------------------ seats and the wheel

## The free seat we look at, close by, or -1.
static func bench(who: Player, ship: Ship) -> int:
	if not who.deck.up or CocoWalk.on_top(who.deck.at):
		return -1
	var best := -1
	var most := 0.90
	for n in ship.crew.size():
		var other: Player = who.world.players.get(ship.crew[n])
		if other != null and other != who and not other.deck.up:
			continue
		var to := ship.deck_pose(ship.spec.seats[n] + Vector3.UP * 0.40).origin - who.eye()
		if to.length() > (2.4 if n == 0 else 2.0):
			continue
		var straight := to.normalized().dot(who.look_basis() * Vector3.FORWARD)
		if straight > most:
			best = n
			most = straight
	return best


static func _near_dock(ship: Ship) -> Base.Piece:
	if absf(ship.yard._time - float(_dock[1])) > 0.2:
		_dock = [ship.yard.dock_for(ship), ship.yard._time]
	return _dock[0] if is_instance_valid(_dock[0]) else null


## Everything else E, RMB and the lantern do aboard.
static func ride(h: Hands, ship: Ship) -> bool:
	var who := h.player
	_bare_room(who, ship)
	var yard := ship.yard
	var hello := who.world.neighbours.visits.hands(who) if h.prompt.is_empty() else ""
	if hello:
		h.prompt = hello
		if Controls.tapped("interact"):
			return true
	if who.held != "item" or not (FindData.is_chart(who.held_item) or who.held_item in FindData.KITS):
		h.keys = _keys(h, ship)
	var seated := not who.deck.up
	var steers: bool = ship.crew[0] == who.id and seated
	var dock := _near_dock(ship) if steers and ship.berth == Ship.Berth.FREE else null
	var place := bench(who, ship)
	var held := ship.berth == Ship.Berth.HELD
	var out := held and (seated or CocoWalk.on_top(who.deck.at))
	if h.prompt.is_empty():
		if ship.berth in [Ship.Berth.RISING, Ship.Berth.LOWERING]:
			h.prompt = "Coming in"
		elif place >= 0:
			h.prompt = "E  Steer" if place == 0 else "E  Sit down"
		elif dock != null:
			h.prompt = "E  Dock"
		elif out:
			h.prompt = "E  Step out"
		elif seated:
			h.prompt = "E  Let go of the wheel" if steers else "E  Stand up"
	if who.deck.why:
		h._say(who.deck.why)
		who.deck.why = ""
	if steers:
		h.prompt += who.world.little.tow.words(ship).replace("\n", "    ")
		if Controls.tapped("lamp"):
			yard.order(ship.id, "lamp")
		elif held and (Controls.move_vector().y != 0.0 or Controls.tapped("down")) and h._cooldown <= 0.0:
			h._cooldown = 0.5
			yard.order(ship.id, "launch")
	elif seated and ship.crew[0] == 0 and Controls.held("forward") and h._cooldown <= 0.0:
		h._cooldown = 0.5
		yard.order(ship.id, "helm")
	if Controls.tapped("interact"):
		if place >= 0:
			who.take_bench(ship, place)
		elif dock != null:
			yard.order(ship.id, "dock")
		elif out:
			yard.order(ship.id, "leave", {"by": "dock"})
		elif seated:
			who.deck.stand(ship.spec.seats[ship.rider(who.id)], ship)
			Sfx.play("step", -13.0, 0.8)
	elif Controls.tapped("pick_piece"):
		h.wants_panel.emit("basket", ship.id)
	return true


## Up on our feet in a room with nothing in it yet: what it's for, once.
static func _bare_room(who: Player, ship: Ship) -> void:
	if not _welcomed and who.deck.up and not CocoWalk.on_top(who.deck.at):
		_welcomed = true
		if ship.cabin.rooms.is_empty():
			who.angler.message.emit("A room of your own. Take the hammer and put your things in")


static func _keys(h: Hands, ship: Ship) -> String:
	var who := h.player
	var out := PackedStringArray()
	if who.building():
		return h._held_keys()
	if who.deck.up:
		out.append("Space  Hop")
	elif ship.crew[0] == who.id:
		if ship.berth == Ship.Berth.HELD:
			out.append("W  Set off    Space  Stand up")
		elif ship.berth == Ship.Berth.FREE:
			out.append("%s    Ctrl  Down    Shift  Faster" % ("Space  Stand up" if ship.at_surface() else "Space  Up"))
		out.append("F  Lantern")
	else:
		out.append("W  Take the helm" if ship.crew[0] == 0 else "W  Help pedal")
		out.append("Space  Stand up")
	out.append("RMB  Basket")
	if who.held == "rod" and ship.can_fish(ship.rider(who.id)):
		out.append("LMB  Reel in    Wheel  Hook" if who.angler.state == Angler.State.WAIT else ("LMB  Hold to reel" if who.angler.state == Angler.State.FIGHT else ("LMB  Cast" if CocoWalk.on_top(who.deck.at) and who.deck.up else "LMB  Cast into the pool")))
	return "    ".join(out)


## How far somebody's eyes or middle are from the husk.
static func _far(ship: Ship, eye: Vector3) -> float:
	return minf(CocoHull.gap(ship, eye), CocoHull.gap(ship, eye - Vector3.UP * 0.9))


## The arm is longer than the way in: from further off E would only say "Come closer".
static func in_reach(who: Player, ship: Ship) -> bool:
	return _far(ship, who.eye()) <= CocoHull.REACH + (1.2 if ship.berth == Ship.Berth.HELD else 0.0)


# ------------------------------------------------------------------ on the host

## Why somebody can't come aboard from where they are, or "".
static func why_not_board(yard: Shipyard, ship: Ship, who: Player, data: Dictionary) -> String:
	var by: Variant = data.get("by", "top")
	if by is not String or not by in ["pool", "top", "helm"]:
		return "Come closer"
	var eye := who.eye() if who.local else who.net_position + Vector3.UP * Player.EYE
	var far := _far(ship, eye)
	if not eye.is_finite() or far > (CLOSE + (1.2 if ship.berth == Ship.Berth.HELD else 0.0)):
		return "Come closer"
	if by == "top" and not ship.at_surface():
		return "Swim in by its pool, underneath"
	# Already in there, waking up in a bed.
	if far > 0.0 and not yard._visible_from(eye, CocoHull.near_side(ship, eye), who.collision_mask):
		return "Come around to the ship"
	return ""


## At the dock the first one sits down at the wheel. Out at sea nobody takes it by accident.
static func place_for(ship: Ship, data: Dictionary) -> int:
	if data.get("by") != "helm":
		for n in range(1, ship.crew.size()):
			if ship.crew[n] == 0:
				return n
	return ship.crew.find(0)
