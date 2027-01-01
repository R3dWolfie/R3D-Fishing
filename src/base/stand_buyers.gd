class_name StandBuyers
extends RefCounted
## Who comes to the farm stand: somebody who is on the island anyway. A neighbour with nothing better to
## do, the one who rowed over for a visit, a guest on the way home from the restaurant or the print
## counter. They walk up, pay and go on. On the host, one at a time. Without anybody near, FarmStand
## lets a passer-by drop in.

const FAR := 45.0                    # from where they are to the stand
const TRIES := 4                     # ways looked for at once
const PAYS := 0.7                    # seconds in front of it until the coins are in the tin
const STAYS := 1.9
const LONGEST := 75.0                # a walk longer than this is nobody's errand
const IDLE := [NeighbourPose.WAIT, NeighbourPose.VISIT, NeighbourPose.STRETCH, NeighbourPose.WATER, NeighbourPose.SWEEP, NeighbourPose.SIT, NeighbourPose.TANK, NeighbourPose.FIRE]
const AWAY := ["", "stand", "rowing", "arriving", "waiting", "rain", "sleep", "to_boat", "rowing_home", "home"]

var stand: FarmStand
var trip := {}                       # stand, home, row: whose plan it is, start: of that plan, pays and ends: seconds into it
var last := ""


func _init(of: FarmStand) -> void:
	stand = of


func out() -> bool:
	return not trip.is_empty()


## A neighbour who lives here and is on the way to a stand.
func holds(home: int) -> bool:
	return home > 0 and int(trip.get("home", 0)) == home


## Sends somebody to one of these stands. False when nobody can go.
func send(open: Array) -> bool:
	var able: Array = []
	for who: Dictionary in _people():
		for p: Base.Piece in open:
			var gap: float = who.at.distance_to(p.pos)
			if gap < FAR:
				able.append([gap + (15.0 if who.row.who == last else 0.0), who, p])
	able.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in able.slice(0, TRIES):
		if _set_out(row[1], row[2]):
			last = row[1].row.who
			return true
	return false


## Everybody ashore who could come by: where they are, whose plan it is, and where they were going.
func _people() -> Array:
	var world := stand.base.world
	var n := world.neighbours
	var list: Array = []
	for id: int in n.homes:
		var row: Dictionary = n.homes[id]
		if row.leaving or row.get("out", false) or row.phase in AWAY or not row.plan.job in IDLE or n.company.busy(id) or world.outings.keeps(id) or Clock.now / Clock.DAY < float(row.get("chat_until", 0.0)):
			continue
		list.append({"row": row, "home": id, "then": Vector3.INF, "go": func(plan: Dictionary) -> void:
			row.phase = "stand"
			row.erase("visit_to")
			n._set_plan(id, plan)})
	var guest := n.visits.visit
	if guest.get("phase", "") in ["ashore", "back"]:
		list.append({"row": guest, "home": 0, "then": guest.pier if guest.phase == "back" else Vector3.INF, "go": func(plan: Dictionary) -> void:
			guest.plan = plan
			guest["errand"] = Clock.now + float(plan.times[-1])
			n.visits._publish()})
	for v: Dictionary in world.cafe.visits.values():
		if v.phase == "going" and not v.has("on") and not v.way.get("kind", "") in ["swim", "climb"]:
			list.append({"row": v, "home": 0, "then": v.plan.points[-1], "go": func(plan: Dictionary) -> void: world.cafe.guests._go(v, "going", plan)})
	for v: Dictionary in world.print_shop.visits.values():
		if v.phase == "going" and int(v.home) == 0 and v.way.get("kind", "") != "swim" and not v.get("stuck", false):
			list.append({"row": v, "home": 0, "then": v.plan.points[-1], "go": func(plan: Dictionary) -> void: world.print_shop._go(v, "going", plan)})
	for who: Dictionary in list:
		who["at"] = NeighbourPose.read(who.row.plan).at
	return list


func _set_out(who: Dictionary, p: Base.Piece) -> bool:
	var walk := stand.base.world.neighbours.walk
	var front := _front(p)
	var trail := walk.route(who.at, front) if front.is_finite() else {}
	if trail.is_empty():
		return false
	var old: Dictionary = who.row.plan
	var pace := clampf(float(old.get("pace", NeighbourWalk.SPEED)), NeighbourWalk.SPEED, 2.0)
	var face := Vector3.BACK.rotated(Vector3.UP, p.yaw)
	var plan := NeighbourPose.make(trail, NeighbourPose.VISIT if who.home > 0 else str(old.job), 0, face, pace)
	var there: float = plan.times[-1]
	if there > LONGEST:
		return false
	var points: PackedVector3Array = plan.points
	var times: PackedFloat32Array = plan.times
	points.append(front)
	times.append(there + STAYS)
	if (who.then as Vector3).is_finite():
		var on := walk.route(front, who.then)
		if on.is_empty():
			return false
		var rest := NeighbourPose.make(on, old.job, 0, face, pace)
		for i in range(1, rest.points.size()):
			points.append(rest.points[i])
			times.append(there + STAYS + rest.times[i])
		for door: int in rest.doors:
			if not plan.doors.has(door):
				plan.doors[door] = there + STAYS + float(rest.doors[door])
		plan.face = old.face
	plan.points = points
	plan.times = times
	plan["stop"] = [there, there + STAYS, face]
	plan["minds"] = true
	if old.has("moored"):
		plan["moored"] = old.moored
	trip = {"stand": p.id, "home": who.home, "row": who.row, "start": plan.start, "pays": there + PAYS, "ends": there + STAYS, "paid": false}
	(who.go as Callable).call(plan)
	return true


## A free place in front of the baskets, not where a player stands and not in a neighbour.
func _front(p: Base.Piece) -> Vector3:
	var world := stand.base.world
	var walk := world.neighbours.walk
	for x: float in [0.0, 0.6, -0.6]:
		var to := p.pos + Vector3(x, 0.0, FarmStandLooks.STAND_AT.z).rotated(Vector3.UP, p.yaw)
		var c := NeighbourRoom.cell_at(to)
		var middle := Pieces.center(c)
		var at := walk.surface(c, Vector2(to.x - middle.x, to.z - middle.z))
		if at.is_finite() and absf(at.y - p.pos.y) < 0.7 and walk.clear_at(at) \
				and not world.players.values().any(func(q: Player) -> bool: return world.isles.player_pos(q).distance_to(at) < 0.75) \
				and not world.neighbours.homes.values().any(func(row: Dictionary) -> bool: return NeighbourPose.read(row.plan).at.distance_to(at) < 0.7):
			return at
	return Vector3.INF


## Every moment on the host, from the neighbours and from the stands.
func tick() -> void:
	if trip.is_empty():
		return
	var p: Base.Piece = stand.base.pieces.get(trip.stand)
	var plan: Dictionary = trip.row.plan
	if p == null or plan.start != trip.start or not trip.paid and FarmStand.held(p) <= 0:      # it's gone or empty, or somebody talked to them
		var turned: bool = plan.start == trip.start
		_done(turned)
		stand.nobody_came()
		return
	var gone := NeighbourPose.elapsed(plan)
	if not trip.paid and gone >= float(trip.pays):
		trip.paid = true
		stand.bought(p)
	if gone >= float(trip.ends):
		_done(true)


func _done(free: bool) -> void:
	var home: int = trip.home
	trip = {}
	if free and home > 0:
		stand.base.world.neighbours.company.send_home(home)


func forget() -> void:
	trip = {}
	last = ""
