class_name CocoCradle
extends RefCounted
## The rope cradle under the stern of the Coconut. One Hazelnut hangs in it and goes wherever
## the big one goes. It keeps everything of its own: home, name, paint, basket, whoever sits in
## it. The host decides, and everybody works out where it hangs from where the Coconut is.
##
## `slung` on the Hazelnut: {on: the Coconut's id, from, to: places in its space, turn: how it
## was turned, t: 0 to 1 on the way there, out: true while it's being let go}.

const PLACE := Vector3(0, -2.40, 4.36)
const REACH := 4.2                     # how close to it a Hazelnut has to be
const EASE := 1.3                      # seconds it takes in and out
const FULL_AT := 0.80                  # from here on the ropes hold it
## Where it goes when it's let go: down and back, or whichever way is clear.
const OUT := [Vector3(0, -1.5, 1.5), Vector3(0, -0.5, 2.6), Vector3(2.4, -0.4, 1.4), Vector3(-2.4, -0.4, 1.4), Vector3(0, 0.7, 2.7)]
const BELTS := [-0.34, 0.50]           # along the nut, clear of its leaves
const ROPE := Color("d8b883")

static var _loaded: ConvexPolygonShape3D
static var _nut: CylinderShape3D
static var _told := false              # that there's a place for it
static var _asked := [0, -9.0, ""]     # the Coconut we last looked at, when, and why not


# ------------------------------------------------------------------ who hangs where

static func hangs(ship: Ship) -> bool:
	return ship.berth == Ship.Berth.HUNG


static func carrier(ship: Ship) -> Ship:
	return ship.yard.ships.get(ship.slung.get("on", 0)) if hangs(ship) else null


## The Hazelnut this one carries, or null. One on its way out doesn't count.
static func load_of(coco: Ship) -> Ship:
	for ship: Ship in coco.yard.ships.values():
		if hangs(ship) and ship.slung.get("on", 0) == coco.id and not ship.slung.get("out", false):
			return ship
	return null


## The Coconut a Hazelnut is close enough to, or null.
static func near(ship: Ship) -> Ship:
	if ship.berth != Ship.Berth.FREE or ship.kind != Ship.HAZELNUT:
		return null
	for coco in CocoHull.afloat:
		if coco.berth in [Ship.Berth.FREE, Ship.Berth.HELD] and (coco.global_transform * PLACE).distance_to(ship.global_position) < REACH:
			return coco
	return null


static func why_not(ship: Ship, coco: Ship) -> String:
	if load_of(coco) != null:
		return "One hangs there already"
	if not _fits_under(coco):
		return "No room under it here. Rise a little first"
	return ""


## Is there free water where it would hang?
static func _fits_under(coco: Ship) -> bool:
	if _nut == null:
		var hull: Vector3 = Ship.KINDS[Ship.HAZELNUT].hull
		_nut = CylinderShape3D.new()
		_nut.radius = hull.x - 0.10
		_nut.height = hull.y - 0.22
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _nut
	q.collision_mask = World.SOLID
	q.transform.origin = coco.global_transform * PLACE + Vector3.UP * float(Ship.KINDS[Ship.HAZELNUT].hull.z)
	return not coco.yard.world.is_rock(q.transform.origin) and coco.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# ------------------------------------------------------------------ the hull with somebody under it

## Both of them, for sweeping. Only out at sea: a dock has its own rules, and when there's no
## room for both any more the big one can still get away.
static func shape_for(coco: Ship) -> ConvexPolygonShape3D:
	if coco.tows == null or coco.tight or coco.berth != Ship.Berth.FREE:
		return CocoHull.shape()
	if _loaded == null:
		var points := CocoHull.shape().points.duplicate()
		var hull: Vector3 = Ship.KINDS[Ship.HAZELNUT].hull
		for y: float in [-0.5, 0.5]:
			for i in 10:
				points.append(PLACE + Vector3(cos(TAU * i / 10.0) * hull.x * 0.9, hull.z + y * (hull.y - 0.14), sin(TAU * i / 10.0) * hull.x * 0.9))
		_loaded = ConvexPolygonShape3D.new()
		_loaded.points = points
	return _loaded


## Would it lie well at a dock? There the one below doesn't count.
static func fits_dock(ship: Ship, at: Vector3, heading: float) -> bool:
	var was := ship.tight
	ship.tight = true
	var ok := ship.fits(at, heading)
	ship.tight = was
	return ok


# ------------------------------------------------------------------ every step, on every computer

static func tick(yard: Shipyard, delta: float) -> void:
	var host := yard.multiplayer.is_server()
	for coco in CocoHull.afloat:
		coco.tows = load_of(coco)
		if coco.tows != null and fposmod(yard._time, 0.4) < delta:
			coco.tight = false
			coco.tight = not coco.fits(coco.global_position)
	for ship: Ship in yard.ships.values():
		if not hangs(ship):
			continue
		var coco := carrier(ship)
		if coco == null or not coco.has_room() or coco.berth == Ship.Berth.BUILDING:
			if host:
				_free(ship, Vector3.ZERO)
			continue
		ship.slung.t = minf(1.0, float(ship.slung.t) + delta / EASE)
		var before := ship.global_position
		var at := coco.global_transform * place(ship)
		ship.global_position = at
		ship.rotation.y = wrapf(coco.rotation.y + turned(ship), -PI, PI)
		ship.motion = coco.motion
		ship.spin = coco.spin
		ship.target = at
		ship.target_yaw = ship.rotation.y
		if before.distance_squared_to(at) > 9.0:
			ship.reset_physics_interpolation()       # called home with the big one
		if host and ship.slung.get("out", false) and ship.slung.t >= 1.0:
			_free(ship, coco.motion)


static func place(ship: Ship) -> Vector3:
	return (ship.slung.from as Vector3).lerp(ship.slung.to, smoothstep(0.0, 1.0, float(ship.slung.t)))


static func turned(ship: Ship) -> float:
	var t := smoothstep(0.0, 1.0, float(ship.slung.t))
	return lerp_angle(float(ship.slung.turn), 0.0, t)


## It leans with the hull it hangs from, and swings a little in its ropes.
static func lean(ship: Ship, body: Node3D) -> void:
	var coco := carrier(ship)
	if coco == null:
		return
	var free := float(ship.slung.t) if ship.slung.get("out", false) else 1.0 - float(ship.slung.t)
	var pull := clampf(coco.motion.length() * 0.012, 0.0, 0.035)
	var swing := Basis.from_euler(Vector3(sin(Ocean.clock * 0.9 + ship.id) * 0.016 - pull, turned(ship), sin(Ocean.clock * 0.7 + ship.id * 1.7) * 0.028 + coco.spin * 0.05))
	var top := HazelnutModel.RING
	var here := coco.drawn() * Transform3D(swing, place(ship) + top - swing * top)
	body.transform = (ship.get_global_transform_interpolated().affine_inverse() * here).interpolate_with(Transform3D.IDENTITY, clampf(free - 0.5, 0.0, 0.5))


# ------------------------------------------------------------------ on the host

static func act(yard: Shipyard, peer: int, player: Player, ship: Ship, action: String, data: Dictionary) -> void:
	if ship == null or ship.rider(peer) < 0 or player.frozen or player.asleep:
		return
	if action == "hang":
		var coco: Ship = yard.ships.get(data.get("on")) if data.get("on") is int else null
		if ship.crew[0] != peer or coco == null or near(ship) == null or (coco.global_transform * PLACE).distance_to(ship.global_position) > REACH + 0.6 or not coco.has_room():
			return
		var no := why_not(ship, coco)
		if not no.is_empty():
			yard._result(peer, 0, no)
			return
		var space := coco.global_transform.affine_inverse()
		_hook(ship, coco, space * ship.global_position, angle_difference(coco.rotation.y, ship.rotation.y), 0.0)
		ship.coming_to = 0
		yard._new_helm(ship)
		yard._publish(ship)
		yard._effect_at("cradle", ship.global_position)
	elif action == "hop":
		var other: Ship = yard.ships.get(data.get("to")) if data.get("to") is int else null
		if other == null or other == ship or carrier(ship) != other and carrier(other) != ship:
			return
		if (ship if hangs(ship) else other).slung.get("out", false):
			return
		_hop(yard, peer, player, ship, other)


static func _hook(ship: Ship, coco: Ship, from: Vector3, turn: float, t: float) -> void:
	ship.slung = {"on": coco.id, "from": from, "to": PLACE, "turn": turn, "t": t, "out": false}
	ship.berth = Ship.Berth.HUNG
	coco.tows = ship


## Straight from the pool into its seat, or back up.
static func _hop(yard: Shipyard, peer: int, player: Player, ship: Ship, other: Ship) -> void:
	var to := 0
	if ship.has_room():
		player.deck.fit(ship)
		if not player.deck.up or CocoWalk.on_top(player.deck.at) or Vector2(player.deck.at.x, player.deck.at.z).distance_to(CocoHull.POOL) > CocoHands.ARM + 0.9:
			yard._result(peer, 0, "Come to the pool")
			return
		if other.crew[0] != 0:
			yard._result(peer, 0, "Somebody sits in %s" % other.title)
			return
	else:
		to = CocoHands.place_for(other, {"by": "pool"})
		if to < 0:
			yard._result(peer, 0, "%s is full" % other.title)
			return
	var seat := ship.rider(peer)
	ship.crew[seat] = 0
	ship.pedalling.erase(peer)
	yard._helper_due.erase(peer)
	other.crew[to] = peer
	other.last_rider = peer
	yard.riders[peer] = other
	if seat == 0:
		yard._new_helm(ship)
	if to == 0:
		yard._new_helm(other)
	yard._publish(other)                 # first where they are, then where they aren't any more
	yard._publish(ship)


## Whoever sits in it lets go: a moment later it's clear of the hull. "" when that's under way.
static func let_go(ship: Ship) -> String:
	var coco := carrier(ship)
	if coco == null:
		return ""
	if ship.slung.get("out", false) or float(ship.slung.t) < 1.0:
		return ""
	var deep := ship.waterline(ship.global_position) - ship.global_position.y
	if deep > ship.depth_limit() + 1.0:
		return "Too deep for %s. Rise to %d m first" % [ship.title, floori(ship.depth_limit())]
	for way: Vector3 in OUT:
		var at := coco.global_transform * (PLACE + way)
		if at.y < ship.waterline(at) - 0.4 and ship.fits(at):
			ship.slung = {"on": coco.id, "from": PLACE, "to": PLACE + way, "turn": 0.0, "t": 0.0, "out": true}
			ship.yard._publish(ship)
			ship.yard._effect_at("cradle", ship.global_position)
			return ""
	return "No room to let go here"


static func _free(ship: Ship, going: Vector3) -> void:
	ship.slung = {}
	ship.berth = Ship.Berth.FREE
	ship.yard._new_helm(ship)
	ship.motion = going
	ship.diving = ship.global_position.y < ship.waterline(ship.global_position) - 0.6
	ship.yard._publish(ship)


## Called home by its own bell, straight out of the ropes.
static func unhook(ship: Ship) -> void:
	ship.slung = {}


## Is somebody sitting in the one below? Then nobody calls the ship away.
static func busy(coco: Ship) -> bool:
	return coco.tows != null and coco.tows.occupied()


# ------------------------------------------------------------------ in messages and saves

static func card(ship: Ship) -> Array:
	if not hangs(ship):
		return []
	var s := ship.slung
	return [s.on, s.from, s.to, s.turn, s.t, s.out]


static func apply(ship: Ship, row: Variant) -> void:
	ship.slung = {}
	if row is Array and row.size() == 6 and row[0] is int and row[1] is Vector3 and row[2] is Vector3 and row[3] is float and row[4] is float and row[5] is bool \
			and row[1].is_finite() and row[2].is_finite() and is_finite(row[3]) and is_finite(row[4]):
		ship.slung = {"on": row[0], "from": (row[1] as Vector3).limit_length(14.0), "to": (row[2] as Vector3).limit_length(14.0), "turn": row[3], "t": clampf(row[4], 0.0, 1.0), "out": row[5]}
	if hangs(ship) and ship.slung.is_empty():
		ship.berth = Ship.Berth.FREE
	elif not hangs(ship):
		ship.slung = {}


## After every ship of a world is there again.
static func load_all(yard: Shipyard, hung: Dictionary) -> void:
	for id: int in hung:
		var ship: Ship = yard.ships.get(id)
		var coco: Ship = yard.ships.get(hung[id])
		if ship != null and coco != null and coco.has_room() and ship.kind == Ship.HAZELNUT and ship.berth == Ship.Berth.FREE and load_of(coco) == null:
			_hook(ship, coco, PLACE, 0.0, 1.0)


# ------------------------------------------------------------------ our hands

## At the wheel of a Hazelnut: under a Coconut E hangs it up, and hanging there W lets go and
## E goes up through the pool. The prompt, or "" when it's none of our business.
static func words(ship: Ship, helm: bool) -> String:
	if hangs(ship):
		var up := carrier(ship)
		if up == null:
			return ""
		if ship.slung.get("out", false) or float(ship.slung.t) < 1.0:
			return "Coming in" if not ship.slung.get("out", false) else "Letting go"
		return "E  Up into %s" % up.title if up.crew.slice(1).has(0) else "E  Get out"
	var coco := near(ship) if helm else null
	if coco == null:
		if helm and not _told and ship.kind == Ship.HAZELNUT and ship.berth == Ship.Berth.FREE:
			_tell(ship)
		return ""
	var now := ship.yard._time
	if _asked[0] != coco.id or absf(now - float(_asked[1])) > 0.25:
		_asked = [coco.id, now, why_not(ship, coco)]
	return "E  Hang it under %s" % coco.title if _asked[2].is_empty() else _asked[2]


## Somebody at the wheel of a Hazelnut comes by a Coconut: once, that there's a place for it.
static func _tell(ship: Ship) -> void:
	for coco in CocoHull.afloat:
		if coco.berth in [Ship.Berth.FREE, Ship.Berth.HELD] and coco.global_position.distance_squared_to(ship.global_position) < 324.0 and load_of(coco) == null:
			_told = true
			ship.yard.world.me.angler.message.emit("%s fits in the ropes under the back of %s" % [ship.title, coco.title])
			return


## E for the words above. True when that was for us.
static func press(h: Hands, ship: Ship, helm: bool) -> bool:
	var yard := ship.yard
	if hangs(ship):
		var up := carrier(ship)
		if up != null and up.crew.slice(1).has(0):
			CocoHands._coming = ["pool", yard._time]
			yard.order(ship.id, "hop", {"to": up.id})
			return true
		return false
	var coco := near(ship) if helm else null
	if coco == null:
		return false
	if _asked[2].is_empty():
		yard.order(ship.id, "hang", {"on": coco.id})
	else:
		h._say(_asked[2])
	return true


## At the pool, when one hangs below with nobody at its wheel.
static func at_pool(h: Hands, ship: Ship) -> void:
	if ship.tows == null or ship.tows.crew[0] != 0 or float(ship.tows.slung.get("t", 0.0)) < 1.0:
		return
	h.prompt += ("    " if h.prompt else "") + "Ctrl  Into %s" % ship.tows.title
	if Controls.tapped("down") and h._cooldown <= 0.0:
		h._cooldown = 0.5
		ship.yard.order(ship.id, "hop", {"to": ship.tows.id})
		Sfx.play("splash", -11.0, 1.2)


# ------------------------------------------------------------------ the ropes

## Two belts under the nut, up to the husk. Empty they hang short.
static func dress(parent: Node3D) -> Dictionary:
	var full := WalnutModel.mesh(parent, CocoModel._mesh("cradle_full", _ropes.bind(true)))
	var empty := WalnutModel.mesh(parent, CocoModel._mesh("cradle_empty", _ropes.bind(false)))
	full.visible = false
	return {"cradle_full": full, "cradle_empty": empty}


static func show(ship: Ship, model: Dictionary, shown: bool) -> void:
	var holds := ship.tows != null and float(ship.tows.slung.get("t", 0.0)) > FULL_AT
	model.cradle_full.visible = shown and holds
	model.cradle_empty.visible = shown and not holds
	model.cradle_empty.rotation.z = sin(Ocean.clock * 0.8 + ship.id) * 0.012


## Where a rope meets the husk from below.
static func _under(x: float, z: float) -> Vector3:
	return Vector3(x, -CocoHull.R.y * sqrt(maxf(0.0, 1.0 - pow(x / CocoHull.R.x, 2.0) - pow(z / CocoHull.R.z, 2.0))), z)


static func _ropes(s: Soft, full: bool) -> void:
	for n in 2:
		var along: float = BELTS[n]
		var top := 3.98 + 0.22 * n
		var line: Array = []
		var left := _under(-0.62, top)
		var right := _under(0.62, top)
		line.append(left + Vector3(0, 0.05, 0))
		if full:
			var round_ := sqrt(1.0 - pow((along - 0.04) / HazelnutModel.SIZE.z, 2.0))
			for i in 17:
				var a := lerpf(PI * 0.90, TAU + PI * 0.10, i / 16.0)
				line.append(PLACE + HazelnutModel.MIDDLE + Vector3(cos(a) * (HazelnutModel.SIZE.x * round_ + 0.035), sin(a) * (HazelnutModel.SIZE.y * round_ + 0.035), along - 0.04))
		else:
			var low := -1.72 + 0.16 * n
			for i in 11:
				var a := lerpf(PI, TAU, i / 10.0)
				line.append(Vector3(cos(a) * 0.60, minf(left.y - 0.05, low + 0.34) + sin(a) * 0.40, top))
		line.append(right + Vector3(0, 0.05, 0))
		CocoModel._tube(s, line, 0.034, ROPE.darkened(0.06 * n), 6)
		for at: Vector3 in [left, right]:
			s.ball(at, Vector3(0.085, 0.05, 0.085), CocoModel.BRASS, Basis.IDENTITY, 6)
	if full:
		# Two short ropes keep the belts apart.
		for side: float in [-1.0, 1.0]:
			for a: float in [-0.9, -0.35]:
				var points: Array = []
				for i in 5:
					var z := lerpf(BELTS[0], BELTS[1], i / 4.0) - 0.04
					var round_ := sqrt(1.0 - pow(z / HazelnutModel.SIZE.z, 2.0))
					points.append(PLACE + HazelnutModel.MIDDLE + Vector3(side * cos(a) * (HazelnutModel.SIZE.x * round_ + 0.030), sin(a) * (HazelnutModel.SIZE.y * round_ + 0.030), z))
				CocoModel._tube(s, points, 0.022, ROPE.darkened(0.10), 5)
