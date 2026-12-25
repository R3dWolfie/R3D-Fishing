class_name LittleOne
extends RefCounted
## One of the three: what the world remembers about it, what it's up to, and how it's drawn.
## The host moves it, everybody else hears where it is a few times a second.
##
## On land `at` is the ground under its belly, in the water it's the middle of its head.

enum Do { SIT, WALK, SWIM, SLEEP, EAT, CHASE, PEEK, BED, OUT, PULL, LIE, CARRY }

const FLOATS := 0.115                # the small ones lie on the water like a duck
const FAR := 24.0                    # left behind this far, it's simply there again
const GAME := 3                      # so often it gets hold of a float, and that was a good game
const BUSY := 28.0
const HANDS_OFF := 50.0              # seconds until it wants to play again
const WORDS := 7                     # numbers in one message about where it is
const STAYS := 240.0                 # and so long it waits where somebody got off its back
const LYING := 0.42                  # how high it lies on the water, in half heads

var little: Little
var n := 0
var who := "bold"
var record := {}

var at := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var wet := false
var doing := Do.SIT

# what the host thinks with
var shape := LittleShape.new(0.0)
var left := 2.0
var goal := Vector3.ZERO
var heading := Vector3.FORWARD
var speed := 0.0
var crumbs := PackedVector3Array()
var chase := {}
var peek := {}
var cool := 6.0
var shy := 4.0                       # until it comes up to somebody again
var home := Vector3.INF              # where it stays when it has no nest
var called := {}                     # somebody whistled: {peer, left}
var rest := 0.0                      # it stays where it is for a while: somebody just got off
var deck := 0                        # the ship it stands on, and where on it (LittleAboard)
var deck_at := Vector3.ZERO
var deck_yaw := 0.0
var deck_seen := Vector3.INF
var left_alone := 0.0                # how long a ship it pulls has had nobody on it
var _stuck := 0.0
var _tired := false                  # it's night, and it's on its way to bed
var _turn := 0.0

# what everybody sees
var body: LittleBody
var seen := Vector3.INF
var seen_yaw := 0.0
var seen_pitch := 0.0
var touched := -100.0
var _pace := 0.0
var _hop := 0.0
var _asked := Vector2(-1.0, 0.0)     # how grown and with which hat it's built


static func fresh(day: int) -> Dictionary:
	return {"name": "", "hat": "", "found": day, "good": 0.0, "day": 0, "score": 0.0, "days": 0, "ate": 0, "meals": [], "lead": "", "stamps": [], "lies": [], "pulls": 0, "stuck": "", "brings": ""}


## What somebody wrote or an older game kept, made safe.
static func tidy(raw: Variant) -> Dictionary:
	var out := fresh(1)
	if raw is not Dictionary:
		return out
	for key: String in ["found", "day", "days", "ate"]:
		var v: Variant = raw.get(key)
		if v is int or v is float and is_finite(v):
			out[key] = clampi(int(v), 0, 10000000)
	for key: String in ["good", "score"]:
		var v: Variant = raw.get(key)
		if (v is int or v is float) and is_finite(v):
			out[key] = clampf(float(v), 0.0, 100000.0)
	out.name = Base.sign_text(str(raw.get("name", "")), 24)
	out.hat = raw.get("hat", "") if raw.get("hat", "") in PetCatalogue.HATS else ""
	out.lead = str(raw.get("lead", "")).left(24)
	var meals: Variant = raw.get("meals")
	if meals is Array:
		for row: Variant in meals.slice(0, LittleCare.BOWL):
			if row is Array and row.size() == 2 and row[0] is String and row[0].length() < 80 and (row[1] is float or row[1] is int):
				out.meals.append([row[0], clampf(float(row[1]), 0.0, 1.0)])
	var spot: Variant = raw.get("lies")
	if spot is Array and spot.size() == 2 and spot[0] is Vector3 and spot[0].is_finite() and spot[0].length() < 900.0 and spot[1] is float and is_finite(spot[1]):
		out.lies = [spot[0], wrapf(spot[1], -PI, PI)]
	out.pulls = maxi(int(raw.get("pulls")), 0) if raw.get("pulls") is int else 0
	out.stuck = raw.get("stuck") if raw.get("stuck") in LittleHabits.THINGS else ""
	out.brings = raw.get("brings") if raw.get("brings") is String and LittleHabits.may_bring(raw.get("brings")) else ""
	var stamps: Variant = raw.get("stamps")
	if stamps is Array:
		for s: Variant in stamps.slice(-LittleCare.A_DAY):
			if (s is float or s is int) and is_finite(s):
				out.stamps.append(float(s))
	return out


func _init(of: Little, which: int, row: Dictionary) -> void:
	little = of
	n = which
	who = LittleCare.ORDER[which]
	record = row
	resize()


func resize() -> void:
	var grown := LittleCare.grown_of(record.days)
	if not is_equal_approx(shape.grown, grown):
		shape = LittleShape.new(grown)


func small() -> bool:
	return int(record.days) < LittleCare.ASHORE


## Long and strong enough for four on its back.
func carries() -> bool:
	return int(record.days) >= LittleCare.CARRIES


## Lies wherever somebody asks it to, like a jetty.
func big() -> bool:
	return int(record.days) >= LittleCare.GROWN


## A good day already, thanks to a meal or a game?
func happy() -> bool:
	return int(record.day) == Clock.day() and float(record.score) >= 1.0


func title() -> String:
	return record.get("name", "")


func hat() -> String:
	return record.get("hat", "")


## The middle of its head, for paws and eyes.
func head() -> Vector3:
	return at if wet else at + Vector3.UP * shape.under(0.0)


func backs_under() -> float:
	return -(0.62 + shape.h * 0.95)


# ------------------------------------------------------------------ the host: every tenth of a second

func think(delta: float) -> void:
	left -= delta
	cool -= delta
	shy -= delta
	if doing == Do.OUT:
		return
	if little.rides[n].occupied():
		doing = Do.CARRY                 # whatever anybody asks of it meanwhile
		return
	if doing == Do.CARRY:
		let_down()
	if small():
		_ashore(delta)
	else:
		_at_sea(delta)


## Somewhere else at once: it was left behind, or its home has moved.
func appear(to: Vector3) -> void:
	at = to
	deck = 0
	crumbs.clear()
	chase = {}
	peek = {}
	speed = 0.0
	_stuck = 0.0
	doing = Do.SIT
	left = 2.0
	_settle_here()


## Where it is when it has been away: under water beside the raft. The same on every computer.
func home_spot() -> Vector3:
	var to := little.sea_home if little.sea_home.is_finite() else Vector3(LittleWay.WAYS[n][0].x, 0.0, LittleWay.WAYS[n][0].z)
	return to + Vector3(little.nest_wide() + 2.5, -3.0, 0).rotated(Vector3.UP, n * 2.1)


func come_home() -> void:
	at = home_spot()
	seen = Vector3.INF
	wet = true
	chase = {}
	peek = {}
	speed = 0.0
	left = 0.0
	shy = 12.0
	doing = Do.SWIM


## Is that ground or water?
func _settle_here() -> void:
	var there := tread(at)
	wet = there[1]
	at = there[0] if small() or not wet else Vector3(at.x, minf(at.y, backs_under()), at.z)


## The ground at that place, and whether it's under water: [where it would be, in the water].
func tread(p: Vector3) -> Array:
	var ground := little.world.base._surface_under(p)
	if ground < -0.12 and little.world.base.is_wet(Vector3(p.x, minf(ground + 0.1, -0.1), p.z)):
		return [Vector3(p.x, FLOATS, p.z), true]
	return [Vector3(p.x, ground, p.z), false]


func _face(to: Vector3, delta: float, quick := 5.0) -> void:
	var way := to - at
	if Vector2(way.x, way.z).length() > 0.05:
		yaw = rotate_toward(yaw, atan2(-way.x, -way.z), quick * delta)


## A step on its fins towards a place, round what's in the way. True when it's there.
func _go(to: Vector3, pace: float, delta: float) -> bool:
	var gap := Vector3(to.x - at.x, 0, to.z - at.z)
	var far := gap.length()
	if far < 0.12:
		_stuck = 0.0
		return true
	var way := gap / far
	var step := minf(pace * delta, far)
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var on := way.rotated(Vector3.UP, turn)
		var ahead := tread(Vector3(at.x, at.y, at.z) + on * maxf(step, minf(0.4, far)))
		var drop: float = at.y - ahead[0].y
		if not ahead[1] and not wet and absf(drop) > 0.45 or ahead[1] and drop > 3.4 or wet and not ahead[1] and drop < -0.6:
			continue
		if _blocked(at + Vector3.UP * 0.2, Vector3(ahead[0].x, at.y, ahead[0].z) + Vector3.UP * 0.2):
			continue
		var next := tread(at + on * step)
		if next[1] and not wet:
			little.plop(n, next[0])
		at = next[0]
		wet = next[1]
		pitch = 0.0
		yaw = rotate_toward(yaw, atan2(-on.x, -on.z), 7.0 * delta)
		doing = Do.WALK
		_stuck = 0.0
		return false
	_stuck += delta
	if _stuck > 1.6:
		_stuck = 0.0
		appear(to)
		return true
	return false


## Nothing in between, apart from the nest it's going to.
static func _sees(of: Little, from: Vector3, to: Vector3) -> bool:
	var hit := of.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, World.SOLID))
	return hit.is_empty() or hit.collider.has_meta("piece") and hit.collider.get_meta("piece") in [of._basket, of._raft]


func _blocked(from: Vector3, to: Vector3) -> bool:
	return not _sees(little, from, to)


## A stroke through the water. `up` lets it come to the surface, else its back stays well under it.
func _swim(to: Vector3, pace: float, delta: float, up := false) -> float:
	var gap := to - at
	var far := gap.length()
	if far > 0.03:
		var way := gap / far
		var quick := 1.0 - exp(-lerpf(6.0, 1.9, shape.grown / 3.0) * delta)
		heading = heading.lerp(way, quick).normalized() if heading.dot(way) > -0.9 else heading.rotated(Vector3.UP, 3.0 * quick).normalized()
	speed = lerpf(speed, minf(pace, far * 1.7 + 0.1), 1.0 - exp(-2.6 * delta))
	at += heading * speed * delta
	at.y = maxf(at.y, little.world.terrain.height(at.x, at.z) + shape.h * 1.2 + 0.1)
	if not up and not small():
		at.y = minf(at.y, move_toward(at.y, backs_under(), 1.6 * delta) if at.y > backs_under() else at.y)
	elif small() and at.y > -0.3:
		at.y = lerpf(at.y, FLOATS, 1.0 - exp(-6.0 * delta)) if to.y > -0.3 else at.y
	at.y = minf(at.y, shape.h * 1.0)
	wet = true
	yaw = atan2(-heading.x, -heading.z)
	pitch = clampf(asin(clampf(heading.y, -1.0, 1.0)), -0.8, 0.8) if at.y < -0.35 or not small() else 0.0
	if doing not in [Do.CHASE, Do.PEEK]:
		doing = Do.SWIM
	return far


# ------------------------------------------------------------------ small: on land, and after a friend

func _ashore(delta: float) -> void:
	if _playing(delta):
		return
	var friend := little.friend_of(self)
	if friend != null:
		_along(friend, delta)
		return
	crumbs.clear()
	var nest := little.basket()
	var base_ := nest.pos if nest != null else home
	if not base_.is_finite():
		home = at
		base_ = at
	if at.distance_to(base_) > FAR:
		appear(base_ + Vector3(1.0, 0.1, 0.4))
		return
	if nest != null and _mealtime(LittleNest.bowl_at(nest, n), delta):
		return
	if Clock.is_night():
		if doing == Do.SLEEP:
			return
		if nest == null:
			doing = Do.SLEEP
		elif _go(LittleNest.nap_at(nest, n), 1.1, delta) or at.distance_to(nest.pos) < 0.85:
			at = LittleNest.nap_at(nest, n)
			yaw = nest.yaw + n * TAU / 3.0 + 1.9
			doing = Do.SLEEP
		return
	match doing:
		Do.WALK:
			if _go(goal, 0.95, delta) or left <= 0.0:
				doing = Do.SIT
				left = randf_range(3.0, 8.0)
		Do.SIT, Do.EAT:
			if wet:
				_go(base_, 1.4, delta)
			elif left <= 0.0:
				goal = _next_spot(base_)
				doing = Do.WALK
				left = 7.0
			elif left < 4.0:
				var near := little.nearest(at, 5.0)
				if near != null:
					_face(Together.where(near), delta, 2.5)
		_:
			doing = Do.SIT
			left = 2.0


## Over to somebody who's standing about, or a few steps for no reason.
func _next_spot(from: Vector3) -> Vector3:
	var near := little.nearest(from, 6.0)
	if near != null and randf() < 0.5:
		var to := Together.where(near)
		var off := at - to
		off.y = 0.0
		return to + off.normalized() * 1.05
	for i in 6:
		var p := from + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.95, 2.4)
		var there := tread(p)
		if not there[1] and absf(there[0].y - from.y) < 0.4 and not _blocked(from + Vector3.UP * 0.5, there[0] + Vector3.UP * 0.3):
			return there[0]
	return at


## It walks where its friend walked, so it finds every door and every stair.
func _along(friend: Player, delta: float) -> void:
	var there := Together.where(friend)
	var ship := little.world.shipyard.aboard(friend.id)
	if friend.asleep and ship == null:
		_to_bed(friend, there, delta)
		return
	if LittleAboard.fits(ship):
		LittleAboard.along(self, friend, ship, delta)
		return
	if deck > 0:
		deck = 0
		crumbs.clear()
	if doing == Do.BED or doing == Do.SLEEP:
		doing = Do.SIT
	if ship != null:
		var wide: float = CocoAside.HALF.get(ship.kind, 7.0 if ship == little.world.crumpet else 1.3) + 0.9
		_beside(ship.global_position + ship.global_basis * Vector3(wide * (1.0 if n % 2 else -1.0), 0.0, 0.8 + n * 0.5), ship.motion.length(), delta)
		return
	if friend.swimming:
		_beside(there + Basis(Vector3.UP, friend.yaw) * Vector3(1.15 * (1.0 if n % 2 else -1.0), 1.0, 0.35 + 0.4 * n), 2.0, delta)
		return
	if crumbs.is_empty() or crumbs[-1].distance_to(there) > 0.35:
		crumbs.append(there)
	while crumbs.size() > 90:
		crumbs.remove_at(0)
	var gap := 1.05 + 0.75 * little.place_in_line(self)
	var far := at.distance_to(crumbs[0])
	for i in range(1, crumbs.size()):
		far += crumbs[i].distance_to(crumbs[i - 1])
	if at.distance_to(there) > FAR or far > FAR * 1.6:
		appear(_behind(gap))
		little.plop(n, at)
		return
	if far <= gap:
		if doing == Do.WALK:
			doing = Do.SIT
			left = randf_range(4.0, 9.0)
		_face(there, delta, 3.5)
		_make_room(there, delta)
		return
	doing = Do.WALK
	var walk := clampf((far - gap) * 2.8, 0.6, 9.0) * delta
	while walk > 0.0 and not crumbs.is_empty():
		var to := crumbs[0]
		var step := at.distance_to(to)
		if step <= walk:
			at = to
			walk -= step
			if crumbs.size() == 1:
				break
			crumbs.remove_at(0)
		else:
			_face(to, delta, 9.0)
			if wet and to.y > at.y + 0.3:
				_ashore_to(to, walk)
			else:
				at = at.move_toward(to, walk)
			break
	var ground := tread(at)
	if not ground[1] and absf(ground[0].y - at.y) < 0.75:
		at.y = ground[0].y
	elif ground[1] and at.y < 0.35:
		at.y = FLOATS
	if ground[1] and at.y < 0.35 and not wet:
		little.plop(n, at)
	wet = ground[1] and at.y < 0.35
	pitch = 0.0


## Not on somebody's feet, and not on one another.
func _make_room(there: Vector3, delta: float) -> void:
	var away := Vector3.ZERO
	var off := Vector3(at.x - there.x, 0, at.z - there.z)
	if off.length() < 0.7:
		away += off.normalized() if off.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, n * 2.1)
	for other in little.ones:
		off = Vector3(at.x - other.at.x, 0, at.z - other.at.z)
		if other != self and other.small() and off.length() < 0.55:
			away += off.normalized() if off.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, n * 2.1)
	if away.length() > 0.1:
		var to := tread(at + away.normalized() * 0.7 * delta)
		if to[1] == wet and absf(to[0].y - at.y) < 0.3 and not _blocked(at + Vector3.UP * 0.2, to[0] + away.normalized() * 0.2 + Vector3.UP * 0.2):
			at = to[0]


## Along the surface, and out of the water in one jump where the edge is.
func _ashore_to(to: Vector3, walk: float) -> void:
	var way := Vector3(to.x - at.x, 0, to.z - at.z)
	at = Vector3(at.x, FLOATS, at.z) + way.limit_length(walk)
	for i in range(1, 6):
		var edge := tread(Vector3(at.x, to.y, at.z) + way.limit_length(0.3 * i))
		if not edge[1] and absf(edge[0].y - to.y) < 0.7:
			at = edge[0]
			little.plop(n, at)
			return


## Where our friend was `gap` metres ago.
func _behind(gap: float) -> Vector3:
	var to := crumbs[-1]
	var from := to
	for i in range(crumbs.size() - 2, -1, -1):
		from = crumbs[i]
		if from.distance_to(to) >= gap:
			break
	crumbs = PackedVector3Array([to])
	if from.distance_to(to) > 0.7 and from.distance_to(to) < 6.0:
		return from
	# Nobody walked here: at their side then, or behind them.
	var friend := little.friend_of(self)
	for turn: float in [2.4, -2.4, 1.5, -1.5, 3.1, 0.6, -0.6]:
		var side := tread(to + Vector3.FORWARD.rotated(Vector3.UP, (friend.yaw if friend != null else 0.0) + turn * (1.0 if n % 2 else -1.0)) * gap)
		if not side[1] and absf(side[0].y - to.y) < 0.5 and not _blocked(to + Vector3.UP * 0.3, side[0] + Vector3.UP * 0.3):
			return side[0]
	return to


func _beside(to: Vector3, going: float, delta: float) -> void:
	crumbs.clear()
	if at.distance_to(to) > 14.0 or not wet and at.distance_to(to) > 5.0:
		at = to
		_settle_here()
		little.plop(n, at)
	if tread(Vector3(to.x, maxf(to.y, -0.4), to.z))[1] == false and to.y > -0.4:
		_go(to, 2.0, delta)                  # they're wading
		return
	if to.y > -0.45:
		to.y = FLOATS
	_swim(to, 2.5 + going * 1.4 + 0.6 * at.distance_to(to), delta, true)


func _to_bed(friend: Player, there: Vector3, delta: float) -> void:
	if doing == Do.BED:
		return
	var bed := little.bed_near(there)
	var spot := there
	if bed != null:
		spot = LittleNest.on_bed(bed, little.place_in_line(self))
	left -= delta * 3.0
	if at.distance_to(spot) < 1.3 or left < -6.0 or bed == null:
		if bed != null:
			at = spot
			yaw = bed.yaw + PI + 1.05
		wet = false
		crumbs.clear()
		doing = Do.BED
	else:
		_go(spot, 1.8, delta)


# ------------------------------------------------------------------ meals and games

## There's something in its bowl and it hasn't eaten today.
func _mealtime(bowl: Vector3, delta: float) -> bool:
	if doing == Do.EAT:
		if left <= 0.0:
			doing = Do.SIT if small() else Do.SWIM
			left = 3.0
		return true
	if record.meals.is_empty() or int(record.ate) >= Clock.day() or Clock.is_night() or Clock.part() < 0.03 + 0.02 * n:
		return false
	var there := false
	if small():
		there = _go(bowl, 1.2, delta) or at.distance_to(bowl) < 0.42
	else:
		there = _swim(bowl, 2.2, delta, true) < 0.6 + shape.h
	if there:
		_face(little.nest_of(self).pos, delta, 50.0)
		doing = Do.EAT
		left = 3.6
		little.ate_from_bowl(self)
	return true


## A float on the water, or a stone that just skipped over it: after it.
func _playing(delta: float) -> bool:
	if chase.is_empty():
		if cool > 0.0 or doing in [Do.SLEEP, Do.BED, Do.EAT] or Clock.is_night() and small() and little.friend_of(self) == null:
			return false
		var lure := little.lure_for(self)
		if lure.is_empty():
			return false
		chase = {"peer": lure.peer, "at": lure.at, "got": 0, "wait": 0.8, "for": 0.0, "stone": lure.get("stone", false), "light": lure.get("light", false)}
		peek = {}
		deck = 0
		little.chirp(n)
	doing = Do.CHASE
	chase.for += delta
	var now := little.lure_now(chase)
	if not now.is_finite() or chase.for > BUSY or at.distance_to(now) > 30.0:
		_game_over()
		return false
	var h := shape.h
	if not wet:
		if _go(now, 3.2, delta):
			wet = true
		doing = Do.CHASE
		return true
	chase.wait -= delta
	if chase.wait > 0.0:
		# Round it once, to see what it does.
		_turn += delta * lerpf(2.6, 1.1, shape.grown / 3.0)
		var ring := now + Vector3(cos(_turn), 0, sin(_turn)) * (0.7 + h * 2.4)
		ring.y = FLOATS if small() else backs_under() * 0.9
		_swim(ring, 2.6 + h, delta, small())
	elif _swim(Vector3(now.x, FLOATS if small() else h * 0.1, now.z), 5.5 + 1.2 * shape.grown, delta, true) < 0.35 + h * 1.25:
		chase.got += 1
		chase.wait = randf_range(1.1, 2.0) + 0.4 * shape.grown
		little.boop(n, now)
		if int(chase.got) >= (1 if chase.stone else GAME):
			_game_over()
	return true


func _game_over() -> void:
	if int(chase.get("got", 0)) > 0:
		little.played(self, int(chase.peer))
	chase = {}
	cool = HANDS_OFF
	doing = Do.SWIM if wet else Do.SIT
	left = 1.0


# ------------------------------------------------------------------ from the second size on: in the water by the raft

func _at_sea(delta: float) -> void:
	var middle := little.sea_home
	if not middle.is_finite():
		middle = at
	if not wet:
		come_home()
	if int(record.pulls) > 0:
		if _pulling(delta):
			return
	if _playing(delta):
		return
	if not record.lies.is_empty():
		_lie_there(record.lies[0], record.lies[1], delta)
		return
	if not called.is_empty():
		called.left -= delta
		if float(called.left) <= 0.0:
			called = {}
		elif called.has("place"):
			# It lies down along the edge, so one step takes us onto its back.
			if at.distance_to(called.place[0]) > 42.0:
				little.come_near(self, little.world.players.get(int(called.peer)))
			_lie_there(called.place[0], called.place[1], delta)
			return
	rest = 0.0 if not called.is_empty() else rest - delta
	if rest > 0.0:
		_lie_there(Vector3(at.x, 0.0, at.z), yaw, delta)
		return
	if doing == Do.LIE:
		doing = Do.SWIM
		left = 0.0
	if called.is_empty() and Vector2(at.x - middle.x, at.z - middle.z).length() > little.nest_wide() + 30.0 + 5.0 * shape.grown:
		_homeward(middle, delta)
		return
	var nest := little.raft()
	if nest != null and called.is_empty() and _mealtime(little.sea_bowl(self), delta):
		return
	if Clock.is_night() and called.is_empty():
		_nap(middle, delta)
		return
	_tired = false
	if doing == Do.SLEEP:
		doing = Do.SWIM
		left = 0.0
		shy = 5.0
	if _peeking(delta):
		return
	if left <= 0.0 or _swim(goal, 1.1 + 0.32 * shape.grown, delta) < 0.8 + shape.h:
		goal = _roam(middle)
		left = randf_range(9.0, 18.0)
	_round_the_raft(middle)


## Down and away towards its raft. Once nobody sees it any more it's simply there.
func _homeward(middle: Vector3, delta: float) -> void:
	left -= delta
	if doing != Do.SWIM or left < -40.0:
		doing = Do.SWIM
		left = 0.0
	if little.nearest(at, 48.0) == null or left < -30.0:
		come_home()
		return
	var way := Vector3(middle.x - at.x, 0, middle.z - at.z).normalized()
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6]:
		var on := way.rotated(Vector3.UP, turn) * (7.0 + 2.0 * shape.grown)
		if little.world.terrain.height(at.x + on.x, at.z + on.z) < backs_under() - shape.h * 1.6:
			way = on
			break
	_swim(Vector3(at.x + way.x, minf(at.y, backs_under() - 2.0), at.z + way.z), 5.5 + 0.5 * shape.grown, delta)


## On the water, its back dry, for as long as it's asked to.
func _lie_there(spot: Vector3, toward: float, delta: float) -> void:
	var to := Vector3(spot.x, shape.h * LYING, spot.z)
	var far := at.distance_to(to)
	if far > 60.0 and little.nearest(at, 48.0) == null:
		at = to
		yaw = toward
		far = 0.0
	if far > 1.0:
		doing = Do.SWIM
		_swim(to, 3.0 + shape.grown, delta, far < 5.0 + shape.h)
		return
	at = at.lerp(to, 1.0 - exp(-2.0 * delta))
	yaw = rotate_toward(yaw, toward, 0.7 * delta)
	heading = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	pitch = move_toward(pitch, 0.0, delta)
	speed = 0.0
	doing = Do.LIE


## In front of a ship with a rope round it. False once there's nothing left to pull.
func _pulling(delta: float) -> bool:
	var ship: Ship = little.world.shipyard.ships.get(int(record.pulls))
	left_alone = 0.0 if ship != null and ship.occupied() else left_alone + delta
	if ship == null or ship.berth != Ship.Berth.FREE or left_alone > 60.0 or not record.lies.is_empty():
		drop_rope()
		return false
	chase = {}
	var to := LittleTow.spot(self, ship, ship.global_transform)
	var far := at.distance_to(to.origin)
	if doing != Do.PULL and far > 3.0:
		if far > 45.0:
			at = to.origin + Vector3(0, -4.0, 0)
		_swim(to.origin, 7.0 + ship.motion.length(), delta, far < 9.0)
		doing = Do.SWIM
		return true
	at = to.origin
	yaw = atan2(to.basis.z.x, to.basis.z.z)
	heading = -to.basis.z
	speed = ship.motion.length()
	pitch = 0.0
	doing = Do.PULL
	return true


func drop_rope() -> void:
	record.pulls = 0
	left_alone = 0.0
	doing = Do.SWIM
	left = 0.0
	rest = 0.0
	little.share(n)


## Somebody gets on: whatever it was doing can wait.
func wake_for_ride() -> void:
	chase = {}
	peek = {}
	called = {}
	rest = 0.0
	_tired = false
	doing = Do.CARRY


## And the last one got off. It stays there for a while, so whoever went to look at something finds it again.
func let_down() -> void:
	heading = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	speed = 0.0
	pitch = 0.0
	left = 0.0
	rest = STAYS
	doing = Do.LIE
	if not record.lies.is_empty() and Vector2(at.x - record.lies[0].x, at.z - record.lies[0].z).length() > 5.0:
		record.lies = []
		little.share(n)


## Over to its place in the ring round the raft, and to sleep.
func _nap(middle: Vector3, delta: float) -> void:
	if doing == Do.SLEEP:
		return
	var spot := little.ring_spot(self)
	if not _tired:
		_tired = true
		peek = {}
		doing = Do.SWIM
		left = 40.0
	var far := at.distance_to(spot)
	if _swim(spot, 2.4 + 0.06 * far, delta, far < 4.0 + shape.h) < 1.0 + shape.h * 0.6 or left <= 0.0:
		at = spot
		heading = (middle - spot).cross(Vector3.UP).normalized()
		yaw = atan2(-heading.x, -heading.z)
		pitch = 0.0
		speed = 0.0
		doing = Do.SLEEP


func _roam(middle: Vector3) -> Vector3:
	var h := shape.h
	var terrain := little.world.terrain
	for i in 14:
		var p := middle + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(little.nest_wide() + h * 2.0, little.nest_wide() + 8.0 + 5.0 * shape.grown)
		var ground := terrain.height(p.x, p.z)
		var top := backs_under()
		if ground + h * 1.4 > top:
			continue
		p.y = randf_range(maxf(ground + h * 1.4, top - 4.0), top)
		if not _blocked(at, p) and not little.crowded(p, h):
			return p
	return Vector3(middle.x, backs_under(), middle.z) + Vector3(little.nest_wide() + h * 2.0, 0, 0).rotated(Vector3.UP, randf() * TAU)


## It doesn't swim through its own bed.
func _round_the_raft(middle: Vector3) -> void:
	var off := Vector3(at.x - middle.x, 0, at.z - middle.z)
	var wide := little.nest_wide() + shape.h * 1.1
	if off.length() < wide and at.y > -1.4 - shape.h:
		at += off.normalized() * minf(wide - off.length(), 0.12) if off.length() > 0.05 else Vector3.RIGHT * 0.1


## Somebody stands at the edge, or swims about: up it comes, and looks at them.
func _peeking(delta: float) -> bool:
	if peek.is_empty():
		var near := little.somebody_for(self)
		if near == null:
			return false
		if near.swimming:
			peek = {"peer": near.id, "for": 14.0, "swims": true}
		else:
			var spot := little.edge_by(near, shape)
			if not spot.is_finite():
				shy = 4.0
				return false
			peek = {"peer": near.id, "at": spot, "for": 16.0, "swims": false}
		if near.id == int(called.get("peer", 0)):
			peek.for = 45.0
			if at.distance_to(Together.where(near)) > 42.0:
				little.come_near(self, near)
	var them: Player = little.world.players.get(peek.peer)
	# It stays a while from when it's there, and longer when somebody strokes it.
	peek.for -= delta * (1.0 if peek.has("here") else 0.35)
	if Clock.now - touched < 1.0 and Clock.now >= touched:
		peek.for = maxf(peek.for, 6.0)
	if them == null or peek.for < 0.0 and not little.tempts(them, self) or bool(peek.swims) != them.swimming or not little.at_an_edge(them):
		peek = {}
		shy = randf_range(18.0, 45.0)
		doing = Do.SWIM
		left = 0.0
		return false
	doing = Do.PEEK
	var eyes := PetTarget.eye(them)
	if peek.swims:
		var side := Basis(Vector3.UP, them.yaw) * Vector3((1.5 + shape.h * 1.5) * (1.0 if n % 2 else -1.0), 0.2, -0.6)
		_swim(eyes + side, 2.0 + 0.5 * shape.grown + 0.2 * at.distance_to(eyes), delta)
		if speed < 0.7:
			_face(eyes, delta, 1.6)
		return true
	if Vector2(eyes.x - peek.at.x, eyes.z - peek.at.z).length() > 4.6 + shape.h:
		peek.at = little.edge_by(them, shape)
		if not peek.at.is_finite():
			peek.for = -1.0
			peek.at = at
			return true
	var gap := at.distance_to(peek.at)
	var far := _swim(peek.at, 3.0 if gap < 8.0 else 7.0, delta, gap < 1.5 + shape.h)
	if far < 0.5 + shape.h * 0.5:
		peek.here = true
		at = at.lerp(peek.at, 1.0 - exp(-3.0 * delta))
		speed = 0.0
		var up := eyes - at
		heading = Vector3(up.x, 0, up.z).normalized()
		_face(eyes, delta, 2.6)
		pitch = move_toward(pitch, clampf(atan2(up.y, Vector2(up.x, up.z).length()) * 0.75, 0.1, 0.72), 1.2 * delta)
	return true


# ------------------------------------------------------------------ told to the others

func pack(into: PackedFloat32Array) -> void:
	var where := deck_at if deck > 0 else at
	into.append_array([where.x, where.y, where.z, deck_yaw if deck > 0 else yaw, pitch, float(int(doing) | int(wet) << 4), float(deck)])


func hear(from: PackedFloat32Array, i: int) -> void:
	at = Vector3(from[i], from[i + 1], from[i + 2])
	yaw = from[i + 3]
	pitch = from[i + 4]
	var bits := int(from[i + 5])
	doing = clampi(bits & 15, 0, Do.CARRY) as Do
	wet = bits & 16 != 0
	deck = int(from[i + 6])
	if deck > 0:
		deck_at = at
		deck_yaw = yaw
		var ship := LittleAboard.ship_of(self)
		if ship != null:
			LittleAboard.place(self, ship)


# ------------------------------------------------------------------ on screen

func drop_body() -> void:
	if body != null:
		body.queue_free()
		body = null
	seen = Vector3.INF
	_asked = Vector2(-1.0, 0.0)


## Has it changed so much that it needs a new skin? One of them each time, that's enough work.
func dress() -> bool:
	var want := Vector2(LittleCare.grown_of(record.days), float(not hat().is_empty()))
	if body == null:
		body = LittleBody.new()
		body.name = "Body%d" % n
		little.add_child(body)
	var fresh_ := want != _asked
	if fresh_:
		_asked = want
		resize()
		body.setup(who, want.x, want.y > 0.0, true)
		for mi: GeometryInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
			Settings.draw_until(mi, 60.0 + 40.0 * want.x)
	var cap := PetHats.put(body, hat(), LittleModel.hat_at(shape), shape.h * 0.50)
	if cap != null:
		cap.rotation.x = -0.10
	return fresh_


func show(delta: float, cam: Vector3) -> void:
	if body == null:
		return
	if doing == Do.OUT:
		little.way.show(self, delta)
		return
	if Great.guest != null and little.world.great.outside.show_rider(self, delta):
		return                       # out at sea, on her head
	if GreatNest.open and little.world.great.den.show_kid(self, delta):
		return                       # asleep behind the rock gate
	LittleHabits.dress(self)
	if doing == Do.CARRY:
		return                       # LittleRide moves it, before anybody's eyes do
	var far := cam.distance_to(at)
	body.visible = far < 170.0
	if not body.visible:
		seen = at
		return
	var before := seen
	if not seen.is_finite() or seen.distance_to(at) > 7.0:
		seen = at
		seen_yaw = yaw
		before = at
		_place(0.0)
		body.straighten()
	if doing == Do.PULL and little.tow.draw(self, delta):
		return
	seen_pitch = lerpf(seen_pitch, pitch, 1.0 - exp(-6.0 * delta))
	if not LittleAboard.see(self, delta):
		seen = seen.lerp(at, 1.0 - exp(-9.0 * delta))
		seen_yaw = lerp_angle(seen_yaw, yaw, 1.0 - exp(-8.0 * delta))
		_pace = lerpf(_pace, (seen - before).length() / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	var asleep := doing in [Do.SLEEP, Do.BED] or doing == Do.LIE and Clock.is_night() and touched < Clock.now - 8.0
	_mood(delta, asleep)
	var glad := _glad()
	_place(delta, glad)
	if wet:
		if doing == Do.SLEEP:
			_lie_round()
		else:
			body.fins = LittleBody.Fins.SWIM
			body.pace = clampf(_pace / (1.6 + 1.1 * shape.grown), 0.12 if doing != Do.LIE else 0.05, 1.0)
			body.follow(delta)
			if doing == Do.LIE:
				body.stretch(delta)
	elif asleep:
		body.fins = LittleBody.Fins.TUCK
		body.rest(-3.1, 0.0, 1.0)
	else:
		body.fins = LittleBody.Fins.STAND
		body.pace = 0.35 + 0.5 * minf(_pace, 1.0)
		body.rest(clampf(angle_difference(seen_yaw, yaw) * 1.4, -1.2, 1.2) + 0.30 * sin(Clock.now * 0.7 + n * 2.0) + 0.25 * sin(_hop), 0.75)


func _glad() -> float:
	return maxf(0.0, 1.0 - (Clock.now - touched) / 2.6) if Clock.now >= touched else 0.0


## Its face, its fins and its glow, whatever it's doing.
func _mood(delta: float, asleep: bool) -> void:
	body.asleep = move_toward(body.asleep, float(asleep), delta * 0.7)
	var glad := _glad()
	body.purring = move_toward(body.purring, 1.0 if glad > 0.0 or doing in [Do.PEEK, Do.LIE] and _pace < 0.3 and not asleep and little.nearest(at, 4.5 + shape.h) != null else 0.0, delta * 1.5)
	body.eager = move_toward(body.eager, 0.85 if doing in [Do.PEEK, Do.CHASE] else 0.0, delta * 2.0)
	body.gape = 0.55 + 0.45 * sin(Clock.now * 11.0) if doing == Do.EAT else move_toward(body.gape, 0.0, delta * 3.0)
	var dark := Clock.is_night() or seen.y < -12.0
	body.awake = move_toward(body.awake, (0.5 if asleep else 0.95) * smoothstep(1.7, 2.0, shape.grown) if dark else 0.0, delta * 0.3)
	body.flare = lerpf(body.flare, (0.2 if wet else 0.35) if asleep else (1.0 if doing == Do.CHASE or glad > 0.0 else LittleModel.COATS[who].flare), 1.0 - exp(-3.0 * delta))
	_look_about(delta)


## With somebody on its back, from LittleRide: where its head is and which way it looks.
func show_carrying(to: Vector3, turn: Basis, going: float, delta: float) -> void:
	var before := seen
	seen = to
	seen_yaw = yaw
	body.visible = true
	body.global_transform = Transform3D(turn, to)
	if not before.is_finite() or before.distance_to(to) > 7.0:
		body.straighten()
	_pace = going
	_mood(delta, false)
	body.flare = lerpf(0.30, 0.12, smoothstep(2.0, 7.0, going))
	body.fins = LittleBody.Fins.SWIM if going < 5.5 else LittleBody.Fins.TUCK
	body.pace = lerpf(0.15, 0.85, clampf(going / 9.0, 0.0, 1.0))
	if going > 1.5:
		body.gaze = Vector2.ZERO
	body.follow(delta, 1.0 if going > 1.0 else 2.5)


func _place(delta: float, glad := 0.0) -> void:
	var up := 0.0
	var roll := 0.0
	var turn := seen_yaw
	if wet:
		var deep := smoothstep(-0.9 - shape.h, 0.0, seen.y)
		up = Ocean.height(seen.x, seen.z) * deep * (0.9 if shape.grown < 1.5 else 0.6) + 0.02 * sin(Clock.now * 1.3 + n) * shape.long * 0.2
		roll = 0.05 * sin(Clock.now * 0.9 + n * 2.0)
	else:
		up = shape.under(0.0)
		if doing not in [Do.SLEEP, Do.BED]:
			var going := minf(_pace, 2.5)
			_hop += delta * (5.0 + 5.0 * going) * float(going > 0.12)
			up += absf(sin(_hop)) * 0.045 * going * (1.0 + shape.grown)
			turn += 0.16 * sin(_hop) * minf(going, 1.0)
			roll = 0.10 * sin(_hop) * minf(going, 1.0)
	up += absf(sin(glad * 9.0)) * 0.06 * glad * float(not wet)
	var tip := seen_pitch
	if not wet and doing == Do.SIT:
		tip += 0.14 + 0.05 * sin(Clock.now * 0.8 + n)
	body.global_transform = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, roll), seen + Vector3.UP * up)


## Asleep on the water it lies along the edge of its bed.
func _lie_round() -> void:
	var middle := little.sea_home
	if not middle.is_finite():
		body.follow(0.016)
		return
	body.fins = LittleBody.Fins.TUCK
	var off := seen - middle
	var wide := maxf(Vector2(off.x, off.z).length(), 1.0)
	var from := atan2(off.x, off.z)
	var y := body.global_position.y
	body.lay(func(s: float) -> Vector3:
		var a := from - s / wide
		return Vector3(middle.x + sin(a) * wide, y - 0.10 * shape.h * smoothstep(0.0, shape.long, s), middle.z + cos(a) * wide))


## Its eyes go to a float, or to whoever's near.
func _look_about(_delta: float) -> void:
	var to := Vector3.INF
	var near := little.nearest(seen, 9.0 + 3.0 * shape.grown)
	if doing == Do.CHASE:
		to = little.float_near(seen, 16.0)
	if not to.is_finite() and near != null:
		to = near.global_position + Vector3.UP * (Player.EYE if not near.asleep else 0.5)
	if not to.is_finite():
		body.gaze = Vector2.ZERO
		return
	var dir := (body.global_transform.affine_inverse() * to).normalized()
	body.gaze = Vector2(dir.x, dir.y) * 1.1 if dir.z < 0.35 else Vector2.ZERO
