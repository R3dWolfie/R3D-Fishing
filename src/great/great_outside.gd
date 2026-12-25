class_name GreatOutside
extends Node
## What happens far out, past where the islands lie.
## Before that one night: once in a while, by night, the sea round somebody out there lies down as smooth as
## glass, the fish go, the wind is gone, and in all the stars in the water there's a place without any. A row of
## small lights in it could be stars, too, until all of them blink. Then the waves come back. Nobody says a word.
## After it: she's out there. On some days she comes up beside whoever goes that far (GreatVisit), and whoever
## keeps pushing against the edge is brought home on the tip of her nose. The host decides and remembers.

const OUT := 395.0                   # metres from home: out there it may happen
const RARELY := 3                    # days from one still sea to the next, at least
const REACH := 185.0
const AWAY := 31.5                   # so far from the boat the middle of the place without stars is
const LASTS := 19.5                  # seconds until the waves come back
const WAITS := 14.0                  # somebody has been out there for so long before she comes
const LEANS := 3.0                   # and has pushed against the edge for so long before she brings them home
const INSIDE := 340.0                # whoever goes home this far is left alone
const PAWS := 9.0                    # from her skin: a paw reaches her

var great: Great
var last_day := -99                  # the last day something happened out here
var many := 0                        # how often she has come
var visit: GreatVisit
var waved: Array = []                # seconds of the visit at which somebody waved
var brought := -99                   # the day on which she had a buoy on her nose (GreatPresents)
var presents := GreatPresents.new()
var _began := 0.0
var _show: GreatCompany
var _look_left := 5.0
var _hum: AudioStreamPlayer
var _over := -1.0                    # host: when the still sea is lifted, in world time
var _waits := 0.0
var _leans := {}                     # host: peer -> how long they've pushed against the edge
var _against := 0.0
var _paws := {}
var _was_waving := {}


func _ready() -> void:
	name = "Outside"
	presents.great = great
	add_child(presents)


func _exit_tree() -> void:
	_gone()


func reset() -> void:
	last_day = -99
	many = 0
	brought = -99
	_look_left = 5.0
	_over = -1.0
	_waits = 0.0
	_leans.clear()
	_gone()
	presents.reset()


func save_state() -> Dictionary:
	return {"day": last_day, "many": many, "brought": brought, "gifts": presents.save_state()}


func load_state(data: Variant) -> void:
	var state: Dictionary = data if data is Dictionary else {}
	last_day = _whole(state.get("day"), -99, Clock.day() + 1, -99)
	many = _whole(state.get("many"), 0, 1000000, 0)
	brought = _whole(state.get("brought"), -99, Clock.day() + 1, -99)
	presents.load_state(state.get("gifts"))


static func _whole(v: Variant, low: int, high: int, other: int) -> int:
	return clampi(int(v), low, high) if v is float and is_finite(v) or v is int else other


func send_to(peer: int) -> void:
	presents.send_to(peer)
	if visit != null:
		_comes.rpc_id(peer, [visit.kind, visit.who, visit.turn, visit.number], _began, visit.ends)


## The host changed how long a day is: whatever was going on is over.
func shift(_by: float) -> void:
	if _over >= 0.0:
		_over = 0.0
	if visit != null and Net.active and multiplayer.is_server():
		_leaves.rpc(-1.0)


func _process(delta: float) -> void:
	var world := great.world
	if not Net.active or world == null:
		return
	if multiplayer.is_server():
		_look_left -= delta
		if _look_left <= 0.0:
			_look_left = 1.0
			_think(1.0)
		if _over >= 0.0 and Clock.now > _over:
			_over = -1.0
			world.calm.lift(5.0)
	_feel(delta)
	if visit != null:
		_go_on(delta)


# ------------------------------------------------------------------ the host: does anything happen?

func _think(passed := 0.0) -> void:
	var world := great.world
	if great.showing() or world.calm.there() or _begins():
		return
	if visit != null:
		_still_wanted(passed)
		return
	var day := Clock.day()
	if not great.done:
		if Clock.is_night() and Clock.sun() < -0.12 and day - last_day >= RARELY and a_night_for_it(day):
			var who := _out_there()
			if who != null:
				still(who)
		return
	if day == last_day:
		_leans.clear()
		return
	for p: Player in world.players.values():
		var out := Vector2(p.global_position.x, p.global_position.z).length()
		_leans[p.id] = _leans.get(p.id, 0.0) + passed if out > SeaMap.EDGE - 2.6 and _afloat(p) and not _on_the_way(p) else 0.0
		if _leans[p.id] >= LEANS:
			come(p, GreatVisit.Kind.HOME)
			return
	if not a_day_for_it(day) or Clock.part() < comes_from(day):
		return
	var one := _out_there()
	_waits = _waits + passed if one != null else 0.0
	if _waits >= WAITS:
		come(one, next_kind())


## The first evening of a new world has its own story (src/dawn).
func _begins() -> bool:
	var dawn: Variant = great.world.get("dawn")
	return dawn != null and dawn.running()


## Not every night, or one could set a clock by it: about two in three. The same after loading.
static func a_night_for_it(day: int) -> bool:
	return posmod(hash("out there %d" % day), 3) != 0


## On about three days in five she's near.
static func a_day_for_it(day: int) -> bool:
	return posmod(hash("near %d" % day), 5) < 3


## From which hour on: on most days not before the sun goes down, when her light shows best.
static func comes_from(day: int) -> float:
	return [0.0, 0.40, 0.58, 0.70][posmod(hash("hour %d" % day), 4)]


## Each kind comes once before any comes again, and never the same twice in a row.
func next_kind() -> int:
	var kind := kind_at(many)
	if kind == GreatVisit.Kind.LITTLE and not _free(posmod(many + 1, 3)):
		return GreatVisit.Kind.ALONG             # it has something else to do
	return kind


## What the visit number `n` is. A round of five begins with one of three and ends with one of the other two, so
## the last of one round is never the first of the next. The very first time she comes close.
static func kind_at(n: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bag %d" % (n / 5))
	var first: Array[int] = [GreatVisit.Kind.ALONG, GreatVisit.Kind.LITTLE, GreatVisit.Kind.LIGHTS]
	var last: Array[int] = [GreatVisit.Kind.ASLEEP, GreatVisit.Kind.BUOY]
	var bag: Array[int] = [first.pop_at(0 if n < 5 else rng.randi() % 3)]
	var end: int = last.pop_at(rng.randi() % 2)
	var rest := first + last
	while not rest.is_empty():
		bag.append(rest.pop_at(rng.randi() % rest.size()))
	bag.append(end)
	return bag[n % 5]


## Has that one of the three nothing else to do just now?
func _free(n: int) -> bool:
	if n >= great.world.little.ones.size():
		return false
	var one := great.world.little.ones[n]
	return one.carries() and one.doing in [LittleOne.Do.SWIM, LittleOne.Do.SLEEP, LittleOne.Do.SIT] and not great.world.little.rides[n].occupied()


## Through the gate to her nest nobody has to be pushed home.
func _on_the_way(p: Player) -> bool:
	var at := Vector2(p.global_position.x, p.global_position.z)
	return GreatNest.open and GreatNest.hold(at) == at


func _afloat(p: Player) -> bool:
	return p.global_position.y > -2.5 and p.global_position.y < 14.0 and not p.asleep


## The one who's farthest out and can see the water: in a boat, swimming at the surface or in the air over it.
func _out_there() -> Player:
	var best: Player = null
	var far := OUT
	for p: Player in great.world.players.values():
		var at := p.global_position
		var out := Vector2(at.x, at.z).length()
		if out > far and out < SeaMap.EDGE + 3.0 and at.y > -9.0 and not p.asleep and great.world.terrain.height(at.x, at.z) < -14.0:
			far = out
			best = p
	return best


## Host: the sea lies down round that player.
func still(who: Player) -> void:
	last_day = Clock.day()
	var at := Vector2(who.global_position.x, who.global_position.z)
	# On the side away from the islands, a little ahead of where they look: nobody has to turn round for it.
	var outward := at.normalized()
	var look := Vector2(-sin(who.yaw), -cos(who.yaw))
	var way := (outward * 1.2 + look).normalized() if outward.dot(look) > -0.6 else outward
	var low := at + way * AWAY + way.orthogonal() * -5.0
	var now := Clock.now
	great.world.calm.lay(at, REACH, 7.0, {"far_out": true, "stars": now + 4.0, "low": Vector4(low.x, low.y, atan2(way.x, -way.y), 0), "low_from": now + 5.5, "glim": now + 9.0, "flick": now + 13.0})
	_over = now + LASTS
	great.world.save_world()


## Host: she comes to that player.
func come(who: Player, kind: int) -> void:
	last_day = Clock.day()
	_waits = 0.0
	_leans.clear()
	_against = 0.0
	# The way round their boat goes already; if it lies still, so that she comes from where they look.
	var spot := Vector2(who.global_position.x, who.global_position.z)
	var ship := great.world.shipyard.aboard(who.id)
	var going := Vector2(ship.motion.x, ship.motion.z) if ship != null else Vector2(who.velocity.x, who.velocity.z)
	var round_ := -spot.normalized().orthogonal()
	var side := going.dot(round_) if going.length() > 1.5 else -Vector2(-sin(who.yaw), -cos(who.yaw)).dot(round_)
	many += 1 if kind != GreatVisit.Kind.HOME else 0
	if kind == GreatVisit.Kind.BUOY:
		brought = Clock.day()
	_comes.rpc([kind, who.id, 1.0 if side >= 0.0 else -1.0, many], Clock.now, -1.0)
	great.world.save_world()


## Host: does the one she came for still want her beside them?
func _still_wanted(passed: float) -> void:
	if visit.t > visit.ends or visit.t < 1.0:
		return
	var p: Player = great.world.players.get(visit.who)
	var away := p == null or p.asleep
	if not away and visit.kind not in [GreatVisit.Kind.HOME, GreatVisit.Kind.ASLEEP]:
		var spot := Vector2(visit.goal_at.x, visit.goal_at.z)
		away = spot.length() < INSIDE
		# She doesn't turn round for anybody: whoever goes back the way they came is left behind.
		var round_ := -spot.normalized().orthogonal() * visit.turn
		_against = _against + passed if Vector2(visit.goal_v.x, visit.goal_v.z).dot(round_) < -2.0 else 0.0
		away = away or _against > 4.0 and visit.t > GreatVisit.UP
	if away:
		_leaves.rpc(visit.t)


# ------------------------------------------------------------------ everybody: she's there

@rpc("authority", "reliable", "call_local")
func _comes(row: Array, since: float, ends: float) -> void:
	_gone()
	if not GreatVisit.row_ok(row) or Clock.now - since > 200.0:
		return
	visit = GreatVisit.new(row)
	if ends > 0.0:
		visit.ends = ends
	_began = since
	waved.clear()
	_was_waving.clear()
	_paws.clear()
	Great.guest = visit


## She leaves at that second of it. Below 0: she's gone.
@rpc("authority", "reliable", "call_local")
func _leaves(at: float) -> void:
	if at < 0.0:
		_gone()
	elif visit != null:
		visit.ends = minf(visit.ends, at)


func _gone() -> void:
	if visit == null:
		return
	visit = null
	Great.guest = null
	Great.fright = Vector4.ZERO
	if _show != null:
		_show.queue_free()
		_show = null
	if GreatSea.on and not great.showing():
		GreatSea.stop()


func _go_on(delta: float) -> void:
	var world := great.world
	var p: Player = world.players.get(visit.who)
	var spot := visit.goal_at
	if p != null:
		var ship := world.shipyard.aboard(p.id)
		spot = ship.global_position if ship != null else p.global_position
		var over := spot.y - 8.0
		visit.high = lerpf(visit.high, smoothstep(0.0, 30.0, over), 1.0 - exp(-delta))
	# Our own clock, pulled gently towards the shared one.
	var should := Clock.now - _began
	var next := visit.t + delta
	next = should if absf(should - next) > 1.5 else next + clampf(should - next, -0.3 * delta, 0.3 * delta)
	visit.go(next, spot, delta)
	if visit.over() or great.showing():
		_gone()
		return
	# The small fish know before anybody else does.
	Great.fright = Vector4(visit.goal_at.x, visit.goal_at.z, 240.0, GreatTimes.between(visit.t, 0.5, 3.0, GreatVisit.UP + 4.0, GreatVisit.UP + 12.0))
	if visit.t > 4.0 and visit.kind != GreatVisit.Kind.LIGHTS:
		GreatSea.step(visit.t, visit)
	if Net.dedicated:
		return
	for who: Player in world.players.values():
		var now := world.together.gestures.kind_of(who.id)
		if now == Gestures.WAVE and _was_waving.get(who.id, 0) != now and visit.gap(who.global_position) < 60.0:
			waved.append(visit.t)
		_was_waving[who.id] = now
	if _show == null:
		_show = GreatCompany.new()
		_show.great = great
		_show.visit = visit
		add_child(_show)


## Is there somebody out here with us? Then the music keeps quiet.
func near_us() -> bool:
	return visit != null and great.world.me != null and visit.goal_at.distance_to(great.world.me.global_position) < 260.0


## Which of the three she has brought along, or -1.
func rider() -> int:
	return posmod(visit.number, 3) if visit != null and visit.kind == GreatVisit.Kind.LITTLE else -1


## The one that lies on her head is shown there and nowhere else.
func show_rider(one: LittleOne, delta: float) -> bool:
	if one.n != rider() or _show == null or one.body == null:
		return false
	var body := one.body
	var there := visit.t > GreatVisit.RISES + 1.0 and visit.t < visit.ends + 6.0
	body.visible = there
	if there:
		body.global_transform = _show.bed()
		one.seen = body.global_position
		one._mood(delta, not (visit.t > 22.0 and visit.t < 40.0))
		body.fins = LittleBody.Fins.TUCK
		body.global_position += body.global_basis.y * body.height()
		body.rest(-2.2, 0.0, 0.8)
	return true


# ------------------------------------------------------------------ a paw

func hands(h: Hands) -> bool:
	var who := h.player
	if visit == null or not visit.here():
		return presents.hands(h)
	var gap := visit.gap(who.eye())
	if gap > PAWS:
		return false
	var look := visit.head().basis.inverse() * (who.look_basis() * Vector3.FORWARD)
	var at := visit.head().affine_inverse() * who.eye()
	if signf(at.x) * look.x > 0.35:
		return false                        # away from her
	h.prompt = "E  Pet"
	if Controls.tapped("interact") and h._cooldown <= 0.0:
		h._cooldown = 0.8
		who.swing()
		_pet.rpc_id(1)
	return true


@rpc("any_peer", "reliable", "call_local")
func _pet() -> void:
	if not multiplayer.is_server() or visit == null or not visit.here():
		return
	var p: Player = great.world.players.get(Net.sender())
	if p == null or absf(visit.t - float(_paws.get(p.id, -9.0))) < 0.5 or visit.gap(great._where(p) + Vector3.UP * Player.EYE) > PAWS + 4.0:
		return
	_paws[p.id] = visit.t
	_petted.rpc(p.id, visit.t)


@rpc("authority", "reliable", "call_local")
func _petted(peer: int, at: float) -> void:
	if visit == null:
		return
	var p: Player = great.world.players.get(peer)
	if p != null and not Net.dedicated:
		great.world.together.gestures.burst(p.eye() + p.look_basis() * Vector3(0.25, 0.1, -1.5), true)
	visit.petted.append(at)
	if visit.petted.size() > 6:
		visit.petted.pop_front()


# ------------------------------------------------------------------ the still sea

## Everybody for themselves: the fish go, and there's something one feels more than hears.
func _feel(_delta: float) -> void:
	var world := great.world
	if great.showing() or not world.calm.now.get("far_out", false) or not is_finite(float(world.calm.now.low_from)):
		if _hum != null and _hum.playing:
			_hum.stop()
		if visit == null:
			Great.fright = Vector4.ZERO
		return
	var since := Clock.now - float(world.calm.now.low_from)
	var much := CalmPatch.near * smoothstep(0.0, 4.0, since) * (0.7 + 0.3 * sin(since * 1.1))
	Great.fright = Vector4(world.calm.now.at.x, world.calm.now.at.y, float(world.calm.now.reach) * 1.2, smoothstep(0.0, 0.5, since) * CalmPatch.place.w)
	if Net.dedicated or world.me == null:
		return
	if _hum == null:
		_hum = AudioStreamPlayer.new()
		_hum.stream = load("res://assets/sounds/great_rumble.wav")
		_hum.bus = "Effects"
		_hum.pitch_scale = 0.62
		add_child(_hum)
	if not _hum.playing and much > 0.05:
		_hum.play()
	_hum.volume_db = linear_to_db(clampf(much * 0.16, 0.0001, 0.3))
	world.me.shake = maxf(world.me.shake, 0.10 * much)
