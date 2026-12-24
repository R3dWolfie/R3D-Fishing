class_name Little
extends Node3D
## Three small orange fish that turn up one after the other and are raised by whoever is there.
## They belong to the world: anybody may feed, name and dress them. Petting, hats, names and
## what's paid out of a pack go the way of every other pet (Pets, PetTarget.LITTLE).

const TICK := 0.1
const TELL := 0.13
const NEAR := 150.0
const REACH := 3.4
const ASKS := ["on", "unstick", "pull", "drop", "lie", "roam"]        # what Pets passes on besides its own
const HULLS := {Ship.ACORN: 1.9, Ship.WILLOW: 4.1}      # half as long as the ship, where that isn't half as wide

var world: World
var ones: Array[LittleOne] = []
var stage := 0                       # how far the raft has come (LittleCare.STAGES)
var kinds := {}                      # the sorts of fish somebody landed in this world
var waiting := {}                    # one that turned up and wasn't found yet: {n, how, at, yaw, piece}
var sea_home := Vector3.INF          # where the raft is, or was
var way := LittleWay.new()
var turnup := LittleTurnup.new()
var tow := LittleTow.new()
var rides: Array[LittleRide] = []    # their backs, for whoever sits on them
var now_unix := func() -> float: return Time.get_unix_time_from_system()        # tests have their own

var _tick := 0.0
var _tell := 0.0
var _day := 0
var _look_left := 1.0
var _basket := 0
var _raft := 0
var _marks := {}                     # peer -> the mark a friend is known by
var _stones: Array = []              # stones that just skipped here: [where, until, who]
var _pending := {}                   # what we paid for the raft, until the host has it
var _receipt := 0
var _asked := {}
var _dress_left := 0.0


func _ready() -> void:
	name = "Little"
	way.little = self
	turnup.little = self
	add_child(turnup)
	tow.little = self
	add_child(tow)
	for i in LittleCare.ORDER.size():
		rides.append(LittleRide.new(self, i))
		add_child(rides[i])
	Net.left.connect(func(peer: int, _who: String) -> void:
		if Net.active and multiplayer.is_server():
			for ride in rides:
				ride.take_off(peer)
		_marks.erase(peer)
		_asked.erase(peer))


func reset() -> void:
	for one in ones:
		one.drop_body()
	ones.clear()
	for ride in rides:
		ride.empty()
	tow.hide_all()
	stage = 0
	kinds = {}
	waiting = {}
	sea_home = Vector3.INF
	way.reset()
	turnup.show_it({})
	_day = 0
	_basket = 0
	_raft = 0
	_marks.clear()
	_stones.clear()
	_asked.clear()


func return_pending() -> void:
	for paid: Array in _pending.values():
		Save.money += int(paid[0])
		Save.give(paid[1])
	_pending.clear()


# ------------------------------------------------------------------ keeping

func save_state() -> Dictionary:
	var rows := []
	for one in ones:
		rows.append({"record": one.record.duplicate(true), "at": one.home_spot() if one.doing == LittleOne.Do.OUT else one.at, "yaw": one.yaw, "home": one.home})
	return {"ones": rows, "stage": stage, "kinds": kinds.keys(), "waiting": waiting, "sea": sea_home}


func load_state(data: Variant) -> void:
	reset()
	if data is not Dictionary:
		return
	var rows: Variant = data.get("ones")
	if rows is Array:
		for row: Variant in rows.slice(0, 3):
			if row is not Dictionary:
				continue
			var one := LittleOne.new(self, ones.size(), LittleOne.tidy(row.get("record")))
			one.at = _place(row.get("at"), Vector3(0, Scenery.DECK, -45))
			one.home = _place(row.get("home"), one.at)
			var turn: Variant = row.get("yaw")
			one.yaw = turn if turn is float and is_finite(turn) else 0.0
			one.wet = not one.small()
			one.record.pulls = 0                     # nobody holds the other end any more
			ones.append(one)
	var far: Variant = data.get("stage")
	stage = clampi(far, 0, LittleCare.STAGES.size() - 1) if far is int else 0
	sea_home = _place(data.get("sea"), Vector3.INF)
	var sorts: Variant = data.get("kinds")
	if sorts is Array:
		for id: Variant in sorts.slice(0, 200):
			kinds[str(id)] = true
	waiting = LittleTurnup.tidy(data.get("waiting"), ones.size())
	turnup.show_it(waiting)
	_day = Clock.day()
	dress_nests()


static func _place(v: Variant, other: Vector3) -> Vector3:
	return v if v is Vector3 and v.is_finite() and v.length() < 900.0 else other


func send_to(peer: int) -> void:
	var rows := []
	for one in ones:
		rows.append(_public(one))
	_all.rpc_id(peer, {"ones": rows, "at": _where_all(), "stage": stage, "waiting": waiting, "sea": sea_home})
	for ride in rides:
		ride.send_to(peer)


static func _public(one: LittleOne) -> Dictionary:
	var row := one.record.duplicate(true)
	row.erase("stamps")
	return row


@rpc("authority", "reliable")
func _all(data: Dictionary) -> void:
	reset()
	for row: Variant in data.ones:
		ones.append(LittleOne.new(self, ones.size(), LittleOne.tidy(row)))
	_hear(data.at)
	stage = data.stage
	sea_home = data.sea
	waiting = LittleTurnup.tidy(data.waiting, ones.size())
	turnup.show_it(waiting)
	dress_nests()


## Host: something about one of them has changed.
func share(n: int) -> void:
	if Net.active and multiplayer.is_server():
		_card.rpc(n, _public(ones[n]))


@rpc("authority", "reliable", "call_local")
func _card(n: int, row: Dictionary) -> void:
	if not multiplayer.is_server():
		if n == ones.size():
			ones.append(LittleOne.new(self, n, LittleOne.tidy(row)))
		elif n < ones.size():
			ones[n].record = LittleOne.tidy(row)
	if n < ones.size():
		ones[n].resize()
	dress_nests()


@rpc("authority", "reliable", "call_local")
func _state(how_far: int, wait: Dictionary, sea: Vector3) -> void:
	stage = how_far
	sea_home = sea
	if not multiplayer.is_server():
		waiting = LittleTurnup.tidy(wait, ones.size())
	turnup.show_it(waiting)
	dress_nests()


func _share_state() -> void:
	_state.rpc(stage, waiting, sea_home)


func _where_all() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for one in ones:
		one.pack(out)
	return out


@rpc("authority", "unreliable_ordered")
func _where(where: PackedFloat32Array) -> void:
	_hear(where)


func _hear(where: PackedFloat32Array) -> void:
	for i in mini(ones.size(), where.size() / LittleOne.WORDS):
		ones[i].hear(where, i * LittleOne.WORDS)


# ------------------------------------------------------------------ the host

func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server() or world.players.is_empty():
		return
	_tick -= delta
	_tell -= delta
	if _tick <= 0.0:
		_tick += TICK
		_host(TICK)
	if _tell <= 0.0 and not ones.is_empty():
		_tell = TELL
		var where := _where_all()
		for peer: int in multiplayer.get_peers():
			var p: Player = world.players.get(peer)
			if p != null and ones.any(func(one: LittleOne) -> bool: return one.at.distance_squared_to(p.net_position) < NEAR * NEAR):
				_where.rpc_id(peer, where)


func _host(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 1.0
		_look_round()
	for one in ones:
		one.think(delta)
	if Clock.day() != _day:
		if _day > 0:
			_morning()
		_day = Clock.day()


## Once a second: where the nests are, and whether somebody new has turned up.
func _look_round() -> void:
	_stones = _stones.filter(func(row: Array) -> bool: return Clock.now < float(row[1]))
	find_nests()
	var r := raft()
	if r != null and not sea_home.is_equal_approx(Vector3(r.pos.x, 0, r.pos.z)):
		sea_home = Vector3(r.pos.x, 0, r.pos.z)
		_share_state()
	# Whoever was out with a friend had its bowl on the way.
	if Clock.part() > 0.16 and not Clock.is_night():
		for one in ones:
			if not one.record.meals.is_empty() and int(one.record.ate) < Clock.day() and one.doing != LittleOne.Do.EAT and (friend_of(one) != null and one.small() or nest_of(one) == null):
				ate_from_bowl(one)
	if waiting.is_empty() and ones.size() < LittleCare.ORDER.size() and Clock.part() > 0.02 and Clock.part() < 0.55 and _time_for_one():
		waiting = turnup.choose(ones.size())
		if not waiting.is_empty():
			_share_state()
	elif not waiting.is_empty() and not turnup.still_there(waiting):
		waiting = {}
		_share_state()


## A new one comes when there's a reason to be curious about this place, and never two at once.
func _time_for_one() -> bool:
	var n := ones.size()
	var row: Array = LittleCare.COMES[n]
	var day := Clock.day()
	if n == 0:
		return day >= LittleCare.ANYWAY or day >= int(row[0]) and (kinds.size() >= LittleCare.KINDS_LANDED or world.cafe.places.values().any(func(rec: Dictionary) -> bool: return int(rec.served) > 0))
	var good := 0.0
	for one in ones:
		good += float(one.record.good)
	return day >= int(row[0]) and day - int(ones[-1].record.found) >= int(row[1]) and good >= float(row[2])


## Host: somebody landed a fish of that sort.
func landed(species: int) -> void:
	if ones.is_empty() and species >= 0 and species < FishDB.LIST.size():
		kinds[FishDB.LIST[species].id] = true


## Overnight they grow, as far as their good days and their bed allow.
func _morning() -> void:
	for one in ones:
		LittleHabits.morning(one)
		var before := one.small()
		var steps := 0
		while steps < LittleCare.STEPS and may_grow(one):
			one.record.days += 1
			one.record.stamps.append(now_unix.call())
			steps += 1
		if steps == 0:
			share(one.n)
			continue
		one.resize()
		if one.carries() and int(one.record.days) - steps < LittleCare.CARRIES:
			_news.rpc("%s is long enough for four on its back now. H calls it" % LittleHands._called(one))
		elif one.big() and int(one.record.days) - steps < LittleCare.GROWN:
			_news.rpc("%s is as long as a jetty now. Ask it to lie down somewhere" % LittleHands._called(one))
		if before and not one.small():
			one.record.lead = ""
			_news.rpc("%s is too big for the land now. Look by the raft" % (one.title() if one.title() else "The small one"))
		share(one.n)


func may_grow(one: LittleOne) -> bool:
	var days: int = one.record.days
	return days < LittleCare.GROWN and days < floori(float(one.record.good) + 0.01) and days < LittleCare.room(stage, raft() != null) and _rested(one)


## At most so many times in a real day, or a server that never sleeps would raise them in one.
func _rested(one: LittleOne) -> bool:
	var now: float = now_unix.call()
	one.record.stamps = one.record.stamps.filter(func(s: float) -> bool: return s <= now and now - s < LittleCare.REAL_DAY)
	return one.record.stamps.size() < LittleCare.A_DAY


## Would like to grow, and has nowhere to put itself.
func cramped(one: LittleOne) -> bool:
	return int(one.record.days) < LittleCare.GROWN and float(one.record.good) >= one.record.days + 0.99 and int(one.record.days) >= LittleCare.room(stage, raft() != null)


## How much of a good day that was. Only the best of a day counts, and only once for everybody.
func good(one: LittleOne, worth: float) -> void:
	var r := one.record
	if int(r.day) != Clock.day():
		r.day = Clock.day()
		r.score = 0.0
	if worth > float(r.score):
		r.good = minf(float(r.good) + worth - float(r.score), LittleCare.GROWN + 5.0)
		r.score = worth
	share(one.n)


func ate_from_bowl(one: LittleOne) -> void:
	var meal: Array = one.record.meals.pop_front()
	one.record.ate = Clock.day()
	good(one, meal[1])
	_yum.rpc(one.n, meal[0])


func played(one: LittleOne, _peer: int) -> void:
	good(one, 1.0)
	_glad.rpc(one.n)


# ------------------------------------------------------------------ what happens round them

func find_nests() -> void:
	if not world.base.pieces.has(_basket) or world.base.pieces[_basket].kind != LittleCare.BASKET:
		_basket = 0
	if not world.base.pieces.has(_raft) or world.base.pieces[_raft].kind != LittleCare.RAFT:
		_raft = 0
	if _basket > 0 and _raft > 0:
		return
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == LittleCare.BASKET and _basket == 0:
			_basket = p.id
		elif p.kind == LittleCare.RAFT and _raft == 0:
			_raft = p.id


func basket() -> Base.Piece:
	return world.base.pieces.get(_basket)


func raft() -> Base.Piece:
	return world.base.pieces.get(_raft)


func nest_of(one: LittleOne) -> Base.Piece:
	return basket() if one.small() else raft()


func nest_wide() -> float:
	return LittleNest.WIDE[stage]


func friend_of(one: LittleOne) -> Player:
	if String(one.record.lead).is_empty():
		return null
	for peer: int in world.players:
		if mark_of(peer) == one.record.lead:
			return world.players[peer]
	return null


func mark_of(peer: int) -> String:
	if not multiplayer.is_server():
		return PetTarget._mark(Save.token.left(64).sha256_text()) if peer == Net.my_id() else ""
	if not _marks.has(peer):
		var token := Pets.owner_token(peer)
		if token.is_empty():
			return ""
		_marks[peer] = PetTarget._mark(token)
	return _marks[peer]


func place_in_line(one: LittleOne) -> int:
	var before := 0
	for other in ones:
		before += int(other.n < one.n and other.small() and other.record.lead == one.record.lead)
	return before


## Somebody awake, the nearest within that many metres.
func nearest(to: Vector3, reach: float) -> Player:
	var best: Player = null
	var least := reach * reach
	for p: Player in world.players.values():
		var far := Together.where(p).distance_squared_to(to)
		if far < least and not p.frozen:
			least = far
			best = p
	return best


static func _floats(p: Player) -> bool:
	return p.line in [Player.Line.OUT, Player.Line.BITE] and p.bobber.is_finite() and p.bobber.y < 0.8


func float_near(to: Vector3, reach: float) -> Vector3:
	var best := Vector3.INF
	for p: Player in world.players.values():
		if _floats(p) and p.bobber.distance_to(to) < minf(reach, best.distance_to(to) if best.is_finite() else reach):
			best = p.bobber
	return best


func lure_for(one: LittleOne) -> Dictionary:
	var reach := 11.0 if one.small() else 18.0 + 2.0 * one.shape.grown
	for row: Array in _stones:
		if (row[0] as Vector3).distance_to(one.at) < reach + 6.0:
			return {"peer": row[2], "at": row[0], "stone": true}
	for p: Player in world.players.values():
		if _floats(p) and p.bobber.distance_to(one.at) < reach and _deep_enough(p.bobber, one):
			return {"peer": p.id, "at": p.bobber}
		var light := light_on_water(p)
		if light.is_finite() and light.distance_to(one.at) < reach and _deep_enough(light, one):
			return {"peer": p.id, "at": light, "light": true}
	return {}


## Where the light of somebody's lamp falls on the water, while it's dark enough to see it there.
func light_on_water(p: Player) -> Vector3:
	if not p.lamp or p.swimming or p.asleep or not (Clock.is_night() or Clock.part() > 0.62) or not world.shipyard.aboard(p.id) == null and rides.has(world.shipyard.aboard(p.id)):
		return Vector3.INF
	var eye := PetTarget.eye(p)
	var way := p.look_basis() * Vector3.FORWARD
	if way.y > -0.10 or eye.y < 0.3:
		return Vector3.INF
	var far := eye.y / -way.y
	var at := eye + way * far
	return Vector3(at.x, 0.0, at.z) if far < 17.0 and world.base.is_wet(Vector3(at.x, -0.4, at.z)) else Vector3.INF


func _deep_enough(there: Vector3, one: LittleOne) -> bool:
	return world.terrain.height(there.x, there.z) < -0.4 - one.shape.h * 1.6 and world.base.is_wet(Vector3(there.x, -0.4, there.z))


func lure_now(chase: Dictionary) -> Vector3:
	if chase.stone:
		return chase.at
	var p: Player = world.players.get(chase.peer)
	if p != null and chase.light:
		return light_on_water(p)
	return p.bobber if p != null and _floats(p) else Vector3.INF


## Host: a stone skipped over the water. That's as good as a float.
func skipped(points: PackedVector3Array, peer: int) -> void:
	if points.size() > 2 and not ones.is_empty():
		_stones.append([points[-1], Clock.now + 9.0, peer])


func tempts(p: Player, one: LittleOne) -> bool:
	return p.held == "item" and not p.held_item.is_empty() and int(one.record.ate) < Clock.day() and LittleCare.taste(world, one.who, p.held_item) > 0.0


## Whom it swims over to: somebody with something nice first, else whoever's there now and then.
func somebody_for(one: LittleOne) -> Player:
	var best: Player = null
	var caller: Player = world.players.get(int(one.called.get("peer", 0)))
	if caller != null and not caller.frozen and not caller.asleep and at_an_edge(caller):
		return caller
	var least := 24.0
	for p: Player in world.players.values():
		if p.frozen or p.asleep or not at_an_edge(p) or Together.where(p).distance_to(sea_home) > 34.0 + 4.0 * one.shape.grown:
			continue
		var nice := tempts(p, one)
		if not nice and one.shy > 0.0 and one.record.brings == "":
			continue
		var far := Together.where(p).distance_to(one.at) - (12.0 if nice else 0.0)
		if far < least:
			least = far
			best = p
	return best


## On something it can come up beside: not behind glass, and not on a ship that's going somewhere.
func at_an_edge(p: Player) -> bool:
	var ship := world.shipyard.aboard(p.id)
	if ship != null and ship.has_room():
		return p.deck.up and CocoWalk.on_top(p.deck.at) and ship.at_surface() and ship.motion.length() < 0.4
	return ship == null or not ship.dives() and ship is not LittleRide and ship.motion.length() < 0.4


## Is there a ship lying where a head that big would come up?
func _under_a_ship(at: Vector3, h: float) -> bool:
	for ship: Ship in world.shipyard.ships.values():
		var wide: float = CocoAside.HALF.get(ship.kind, 1.5)
		var here := ship.to_local(at)
		if absf(here.y) < 2.5 + h and Vector2(here.x / (wide + h + 0.1), here.z / (float(HULLS.get(ship.kind, wide)) + h + 0.1)).length() < 1.0:
			return true
	return false


## A place in the water where its head is within reach of somebody at the edge, or INF.
func edge_by(p: Player, shape: LittleShape) -> Vector3:
	var feet := Together.where(p)
	var eye := PetTarget.eye(p)
	var h := shape.h
	if feet.y > 2.4 or feet.y < -0.7:
		return Vector3.INF
	for far: float in [1.3 + h, 1.9 + h, 2.5 + h, 3.1 + h]:
		for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.3, -1.3, 2.0, -2.0, 3.0]:
			var at := feet + Basis(Vector3.UP, p.yaw + turn) * Vector3.FORWARD * far
			at.y = h * 0.42
			if at.distance_to(eye) - h > Hands.ARM - 0.25 or world.terrain.height(at.x, at.z) > -0.4 - h * 1.4 or not world.base.is_wet(Vector3(at.x, -0.4, at.z)):
				continue
			if world.base.slots.has(Base.key(Pieces.cell_of(Vector3(at.x, Scenery.DECK + 0.2, at.z)), 0)):
				continue
			if ones.any(func(other: LittleOne) -> bool: return other.shape != shape and not other.peek.is_empty() and other.peek.has("at") and other.peek.at.distance_to(at) < 0.9 + other.shape.h + h):
				continue
			if not LittleOne._sees(self, eye, at + Vector3.UP * (h * 0.6)) or _under_a_ship(at, h):
				continue
			return at
	return Vector3.INF


func crowded(p: Vector3, _h: float) -> bool:
	return not world.base.is_wet(p)


## Where its head lies at night. All of them lie in one ring round the raft, each one's nose
## behind the tail of the one before it.
func ring_spot(one: LittleOne) -> Vector3:
	var lying := ones.filter(func(other: LittleOne) -> bool: return not other.small())
	var all := 0.0
	var fat := 0.0
	for other: LittleOne in lying:
		all += _room_for(other)
		fat = maxf(fat, other.shape.h)
	var wide := maxf(nest_wide() + 0.3 + fat * 1.25, all / TAU)
	var gap := (TAU - all / wide) / maxi(lying.size(), 1)
	var a := 0.6
	for other: LittleOne in lying:
		a += _room_for(other) / wide + gap
		if other == one:
			break
	return sea_home + Vector3(sin(a), 0, cos(a)) * wide + Vector3.UP * one.shape.h * 0.42


static func _room_for(one: LittleOne) -> float:
	return one.shape.long * 1.08 + 0.3


func sea_bowl(one: LittleOne) -> Vector3:
	var p := raft()
	var at := LittleNest.bowl_at(p, one.n)
	var out := Vector3(at.x - p.pos.x, 0, at.z - p.pos.z).normalized()
	return Vector3(p.pos.x, one.shape.h * 0.40, p.pos.z) + out * (nest_wide() + one.shape.h * 1.0 + 0.15)


func bed_near(to: Vector3) -> Base.Piece:
	var best: Base.Piece = null
	var least := 2.6 * 2.6
	for p: Base.Piece in world.base.pieces.values():
		if Bedding.is_bed(p.kind) and p.pos.distance_squared_to(to) < least:
			least = p.pos.distance_squared_to(to)
			best = p
	return best


# ------------------------------------------------------------------ sounds and little things everybody sees

func chirp(n: int) -> void:
	_chirp.rpc(n)


func plop(n: int, at: Vector3) -> void:
	_plop.rpc(n, at)


func boop(n: int, at: Vector3) -> void:
	_boop.rpc(n, at)


func voice(n: int, sound: String, db := -8.0) -> void:
	if Net.dedicated or n < 0 or n >= ones.size():
		return
	var one := ones[n]
	# The bigger, the deeper.
	Sfx.play_at(sound, one.head(), db + 2.0 * one.shape.grown, lerpf(1.12, 0.62, one.shape.grown / 3.0) * (1.0 + 0.05 * (n - 1)), 26.0 + 10.0 * one.shape.grown)


@rpc("authority", "unreliable", "call_local")
func _chirp(n: int) -> void:
	voice(n, "little_chirp")


@rpc("authority", "unreliable", "call_local")
func _plop(_n: int, at: Vector3) -> void:
	if not Net.dedicated:
		Sfx.play_at("plop", at, -8.0, 1.15, 26.0)


@rpc("authority", "unreliable", "call_local")
func _boop(n: int, at: Vector3) -> void:
	if Net.dedicated or n >= ones.size():
		return
	Sfx.play_at("splash", at, -11.0 + 2.0 * ones[n].shape.grown, 1.3 - 0.15 * ones[n].shape.grown, 34.0)
	voice(n, "little_chirp", -10.0)
	world.play.stones._ripple(at, 1.0 + 0.4 * ones[n].shape.grown)


@rpc("authority", "reliable", "call_local")
func _yum(n: int, item: String) -> void:
	if n >= ones.size():
		return
	ones[n].touched = Clock.now
	voice(n, "little_yum")
	if not Net.dedicated:
		PetLooks.hearts(world, ones[n].head() + Vector3.UP * (ones[n].shape.h + 0.15), 1)


@rpc("authority", "reliable", "call_local")
func _glad(n: int) -> void:
	if n < ones.size():
		ones[n].touched = Clock.now
		voice(n, "little_purr", -7.0)
		if not Net.dedicated:
			PetLooks.hearts(world, ones[n].head() + Vector3.UP * (ones[n].shape.h + 0.15), 0)


@rpc("authority", "reliable", "call_local")
func _news(words: String) -> void:
	world.together.told.emit(words)


## From Pets: somebody's paw on its head.
func petted(n: int, reaction: int) -> void:
	if n >= ones.size():
		return
	ones[n].touched = Clock.now
	voice(n, "little_purr" if reaction != 1 else "little_chirp")
	if not Net.dedicated:
		PetLooks.hearts(world, ones[n].head() + Vector3.UP * (ones[n].shape.h + 0.15), reaction)


# ------------------------------------------------------------------ as Pets sees them

func target(key: Vector3i) -> Dictionary:
	if key.y < 0 or key.y >= ones.size() or key.z not in [0, 1]:
		return {}
	var one := ones[key.y]
	return {"little": one, "bowl": key.z == 1, "record": one.record, "name": one.title(), "kind": "little", "job": {}}


func origin(pet: Dictionary) -> Vector3:
	var one: LittleOne = pet.little
	if pet.bowl:
		var nest := nest_of(one)
		return LittleNest.bowl_at(nest, one.n) + Vector3.UP * 0.1 if nest != null else Vector3(0, -900, 0)
	return one.head()


## Close enough, with nothing in between? A big head is nearer than its middle.
func reachable(who: Player, pet: Dictionary) -> bool:
	var one: LittleOne = pet.little
	if one.doing == LittleOne.Do.OUT:
		return false
	if world.shipyard.aboard(who.id) == rides[one.n]:
		return not pet.bowl
	var eye := PetTarget.eye(who)
	if not one.small() and not pet.bowl and _along(one, eye) < Hands.ARM + one.shape.h + 0.6:
		return true                        # beside its back is as good as in front of its nose
	var at := origin(pet)
	var spare := 1.6 if pet.bowl else one.shape.h + 0.6 + (0.0 if one.small() else 0.8)
	return eye.distance_to(at) < Hands.ARM + spare and (pet.bowl or LittleOne._sees(self, eye, at + (eye - at).normalized() * one.shape.h * 0.8))


## How far somebody's eyes are from the line down its middle.
func _along(one: LittleOne, eye: Vector3) -> float:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, one.yaw)
	return eye.distance_to(Geometry3D.get_closest_point_to_segment(eye, one.at, one.at - ahead * one.shape.back))


## The one we look at: [which, where, how far, how many metres behind its head], or [].
func aimed(eye: Vector3, look: Vector3) -> Array:
	var best := []
	for one in ones:
		if one.body == null or not one.body.visible or one.doing == LittleOne.Do.OUT or eye.distance_to(one.seen) > Hands.ARM + one.shape.long:
			continue
		var h := one.shape.h
		var balls := [[one.body.global_position, maxf(h * 1.12, 0.23), 0.0]]
		var long := 4 if one.small() else 11
		for i in long:
			var t := i * (0.22 if one.small() else 0.082)
			var behind := lerpf(one.body._from(), one.body._to(), t)
			balls.append([one.body.spot(t), maxf(one.shape.thick(clampf(behind / one.shape.back, 0.0, 1.0)) * h * 1.05, 0.13), behind])
		for ball: Array in balls:
			var hit := PetTarget._ellipsoid(eye, look, ball[0], Vector3.ONE * float(ball[1]))
			if hit < Hands.ARM and (best.is_empty() or hit < float(best[2])):
				best = [one.n, eye + look * hit, hit, ball[2]]
	return best


## What Pets doesn't know how to do for them. Null leaves it to Pets.
func asked(who: Player, key: Vector3i, action: String, item: String, pay: Dictionary, fish: Array) -> Variant:
	var one := ones[key.y]
	match action:
		"feed":
			return _feed(who, one, key.z == 1, item, pay, fish)
		"follow", "stay":
			if not one.small():
				return "It stays by the raft"
			one.record.lead = mark_of(who.id) if action == "follow" else ""
			one.home = one.at
			one.doing = LittleOne.Do.SIT if not one.wet else LittleOne.Do.SWIM
			share(one.n)
			return ""
		"unstick", "take":
			return LittleHabits.help(who, one, action)
		"pull", "drop", "lie", "roam":
			return _told(who, one, action)
		"on":
			return _get_on(who.id, who, rides[one.n])
		"finger", "hunt", "recall":
			return "That choice is gone"
	return "Pet it, not its bowl" if key.z == 1 else null


## Host: a big one is asked to pull, to lie down somewhere or to go its own way.
func _told(who: Player, one: LittleOne, action: String) -> String:
	if one.small() or action == "lie" and not one.big():
		return "It's too small for that"
	if action == "drop":
		if int(one.record.pulls) == 0:
			return "It has no rope"
		one.drop_rope()
		return ""
	if action == "roam":
		one.record.lies = []
		one.rest = 0.0
		share(one.n)
		return ""
	if rides[one.n].occupied() and action == "pull":
		return "Not with somebody on its back"
	if action == "pull":
		var ship := tow.ship_for(who)
		if ship == null:
			return "There's no Willow or Coconut on the water here"
		if ones.any(func(other: LittleOne) -> bool: return int(other.record.pulls) == ship.id):
			return "%s has a rope already" % ship.title
		one.record.pulls = ship.id
		one.record.lies = []
		one.left_alone = 0.0
		one.peek = {}
		share(one.n)
		return ""
	var place := [Vector3(one.at.x, one.shape.h * LittleOne.LYING, one.at.z), one.yaw] if rides[one.n].occupied() else LittleSpots.beside(self, one, who)
	if place.is_empty():
		return "There isn't room for all of it here"
	one.record.lies = place
	one.peek = {}
	one.called = {}
	share(one.n)
	return ""


## What the right mouse button offers for one of them, before its hat and its name: [what, words].
func choices(one: LittleOne) -> Array:
	var out := []
	if one.small():
		return out
	if int(one.record.pulls) > 0:
		return [["drop", "Let go of the rope"]]
	if one.carries() and rides[one.n].seat_free() >= 0 and world.shipyard.aboard(world.me.id) != rides[one.n]:
		out.append(["on", "Climb on"])
	var ship := tow.ship_for(world.me)
	if ship != null and world.shipyard.aboard(world.me.id) != rides[one.n]:
		out.append(["pull", "Pull the %s" % ship.title])
	if one.big():
		out.append(["roam", "Swim about"] if not one.record.lies.is_empty() else ["lie", "Lie here"])
	return out


func _feed(who: Player, one: LittleOne, bowl: bool, item: String, pay: Dictionary, fish: Array) -> String:
	if item != who.held_item or not LittleCare.food(item):
		return "Hold something to eat"
	if LittleCare.is_fish(item):
		var species := Cookbook.fish_index(item)
		if fish.size() != 2 or fish[0] is not int or fish[0] != species or fish[1] is not float or not is_finite(fish[1]) or fish[1] <= 0.0 or fish[1] > FishDB.get_species(species).weight.y + 0.025 or not Power.paid_for({"fish:%d" % species: 1}, pay, {}):
			return "Check what you are holding"
	elif not fish.is_empty() or not Power.paid_for({item: 1}, pay, {}):
		return "Check what you are holding"
	var worth := LittleCare.taste(world, one.who, item)
	if worth <= 0.0:
		return "It only sniffs at that. It likes %s" % LittleCare.LIKES[one.who]
	if bowl:
		if one.record.meals.size() >= LittleCare.BOWL:
			return "Its bowl is full"
		one.record.meals.append([item, worth])
		share(one.n)
		return ""
	if one.doing in [LittleOne.Do.SLEEP, LittleOne.Do.BED]:
		return "It's asleep"
	if int(one.record.ate) == Clock.day() and (int(one.record.day) != Clock.day() or float(one.record.score) >= worth):
		return "It has eaten today. Its bowl keeps the rest"
	one.record.ate = Clock.day()
	good(one, worth)
	_yum.rpc(one.n, item)
	return ""


# ------------------------------------------------------------------ the raft

## Has anybody a use for one yet? Until then the hammer doesn't show it.
func knows(kind: String) -> bool:
	return kind not in LittleCare.KINDS or not ones.is_empty() or Rules.on("free_ideas") or Rules.on("free_building")


func why_not(kind: String, at: Vector3, yaw: float) -> String:
	if not knows(kind):
		return "Nobody here needs one yet"
	find_nests()
	if (basket() if kind == LittleCare.BASKET else raft()) != null:
		return "One is enough for all of them. X takes it up"
	if kind == LittleCare.BASKET:
		return world.base._why_not_free(kind, at, yaw)
	return why_no_raft(at, stage)


## A raft of that size needs so much water, and nobody else's things in it.
func why_no_raft(at: Vector3, how_far: int, own := 0) -> String:
	var row: Dictionary = LittleCare.STAGES[how_far]
	if absf(at.y) > 0.06 or Vector2(at.x, at.z).length() > SeaMap.EDGE - 14.0:
		return "Set it on open water"
	if Reef.pier_distance(Vector2(at.x, at.z)) < 3.0 + LittleNest.WIDE[how_far]:
		return "Leave more room beside the pier"
	if world.terrain.height(at.x, at.z) > -float(row.deep):
		return "Needs deeper water"
	for i in 8:
		var p := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * float(row.wide)
		if world.terrain.height(p.x, p.z) > -float(row.deep) * 0.8:
			return "Needs deeper water all round it"
	if world.reef.blocks_build(at - Vector3.UP, Vector3(3.4, 3.0, 3.4), 0.0) or world.isles.blocks(at, Vector3(3.4, 1.0, 3.4)):
		return "The rock is in the way"
	var lying := world.crumpet.why_not_build(at)
	if not lying.is_empty():
		return lying
	var reach: float = LittleNest.WIDE[how_far] + 0.6
	for x: float in [-reach, 0.0, reach]:
		for z: float in [-reach, 0.0, reach]:
			var c := Pieces.cell_of(at + Vector3(x, Scenery.DECK + 0.2, z))
			for y in [-1, 0]:
				if world.base.slots.has(Base.key(Vector3i(c.x, y, c.z), 0)) or world.base.slots.has(Base.key(Vector3i(c.x, y, c.z), 1)):
					return "Something is in the way"
	for p: Base.Piece in world.base.pieces.values():
		if p.id != own and Pieces.LIST[p.kind].slot == "free" and absf(p.pos.y) < 1.2 and Vector2(p.pos.x - at.x, p.pos.z - at.z).length() < reach + 0.8:
			return "The %s is in the way" % Pieces.LIST[p.kind].name.to_lower()
	return ""


## Our own purse and pack pay for the next thing the raft gets.
func buy() -> String:
	var next := stage + 1
	if next >= LittleCare.STAGES.size():
		return ""
	var row: Dictionary = LittleCare.STAGES[next]
	if not _pending.is_empty():
		return "Give it a moment"
	if Save.money < int(row.money) or not Save.has_all(row.cost):
		return "It takes %s" % LittleCare.bill(next)
	if not Save.take(row.cost):
		return "It is no longer in your pack"
	Save.money -= int(row.money)
	Save.touch()
	_receipt += 1
	_pending[_receipt] = [row.money, row.cost]
	if rpc_id(1, &"_buy", _receipt, next) != OK:
		_bought(_receipt, "Could not reach the host")
	return ""


@rpc("any_peer", "reliable", "call_local")
func _buy(receipt: int, next: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	var why := ""
	var p := raft()
	if who == null or who.frozen or who.asleep or p == null or PetTarget.eye(who).distance_to(p.pos) > Hands.ARM + LittleNest.WIDE[stage] + 1.0:
		why = "Come closer to the raft"
	elif next != stage + 1:
		why = "Somebody was quicker"
	else:
		why = why_no_raft(p.pos, next, p.id)
		if not why.is_empty():
			why += ". X takes the raft up, and it stays as it is"
	if why.is_empty():
		stage = next
		_share_state()
		_news.rpc("%s: %s" % [Net.name_of(peer), LittleCare.STAGES[next].name.to_lower()])
		world.save_world()
	_bought.rpc_id(peer, receipt, why)


@rpc("authority", "reliable", "call_local")
func _bought(receipt: int, why: String) -> void:
	var paid: Array = _pending.get(receipt, [])
	_pending.erase(receipt)
	if why.is_empty():
		Sfx.play("build", -4.0)
		return
	if not paid.is_empty():
		Save.money += int(paid[0])
		Save.give(paid[1])
	world.base.said.emit(why)


func dress_nests() -> void:
	find_nests()
	for p: Base.Piece in [basket(), raft()]:
		if p != null and p.node != null:
			LittleNest.dress(p, self)


# ------------------------------------------------------------------ found

func look() -> void:
	_look.rpc_id(1)


@rpc("any_peer", "reliable", "call_local")
func _look() -> void:
	if not multiplayer.is_server() or not Net.active or waiting.is_empty():
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	if who == null or who.frozen or who.asleep or PetTarget.eye(who).distance_to(waiting.at) > REACH + 1.6:
		return
	var one := LittleOne.new(self, ones.size(), LittleOne.fresh(Clock.day()))
	# Out it comes, right in front of whoever looked.
	var feet := Together.where(who)
	var out: Vector3 = waiting.at - feet
	out.y = 0.0
	one.at = feet
	for near: float in [0.95, 0.6]:
		var there := one.tread(feet + out.normalized() * near)
		if absf(there[0].y - feet.y) < 0.6 and LittleOne._sees(self, feet + Vector3.UP * 0.5, there[0] + Vector3.UP * 0.25):
			one.at = there[0]
			break
	one.wet = one.tread(one.at)[1]
	one.home = one.at
	one.yaw = who.yaw + PI
	one.record.lead = mark_of(peer)
	var how: String = waiting.how
	ones.append(one)
	waiting = {}
	share(one.n)
	_share_state()
	_found.rpc(one.n, peer, how, one.at, one.yaw)
	world.save_world()


@rpc("authority", "reliable", "call_local")
func _found(n: int, peer: int, how: String, at: Vector3, yaw: float) -> void:
	if n >= ones.size():
		return
	if not multiplayer.is_server():
		ones[n].at = at
		ones[n].yaw = yaw
	ones[n].touched = Clock.now + 0.6
	voice(n, "little_chirp", -4.0)
	if peer == Net.my_id():
		if basket() == null:
			world.base.said.emit("The hammer can make a basket for it, under Garden")
	else:
		_news(LittleTurnup.HEARD[how] % Net.name_of(peer))


# ------------------------------------------------------------------ on its back

## Get on ("on"), off ("off"), let go wherever we are ("detach"), or move up to the front ("front").
func ride(n: int, action: String) -> void:
	if Net.active:
		_ride.rpc_id(1, n, action, world.me.yaw if world.me != null else 0.0)


@rpc("any_peer", "reliable", "call_local")
func _ride(n: int, action: String, look: float) -> void:
	if not multiplayer.is_server() or not Net.active or n < 0 or n >= ones.size() or not is_finite(look):
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	var back := rides[n]
	if who == null:
		return
	var seat := back.rider(peer)
	if action == "detach":
		back.take_off(peer)
		return
	var now := world.shipyard._time
	if now < float(_asked.get(peer, -1.0)):
		return
	_asked[peer] = now + 0.15
	if action == "on" and seat < 0:
		var why := _get_on(peer, who, back)
		if not why.is_empty():
			_say_to.rpc_id(peer, why)
	elif action == "off" and seat >= 0:
		var at := back.way_off(seat, look)
		who.net_position = at
		back.take_off(peer)
		world.shipyard._step_off.rpc_id(peer, at)
	elif action == "front" and seat > 0 and back.crew[0] == 0:
		back.crew[seat] = 0
		back.crew[0] = peer
		back.new_helm()
		back.share()


func _get_on(peer: int, who: Player, back: LittleRide) -> String:
	var why := back.why_not_on(who) if not who.frozen and not who.asleep else "Get up first"
	var other := world.shipyard.aboard(peer)
	if not why.is_empty() or other == back:
		return why
	if other is LittleRide:
		(other as LittleRide).take_off(peer)
	elif other == world.crumpet:
		world.crumpet.clear_rider(peer)
	elif other != null:
		world.shipyard._clear_seat(other, peer)
	back.take_on(peer)
	return ""


@rpc("authority", "reliable", "call_local")
func _say_to(words: String) -> void:
	if world.me != null and words:
		world.me.angler.message.emit(words)


## Host: whoever sits on one of them is where it is, whatever their message says.
func tie_down(who: Player) -> void:
	var on := world.shipyard.aboard(who.id)
	if on is LittleRide:
		who.net_position = on.seat_pose(on.rider(who.id)).origin


## With one of the big ones close by you can breathe: whoever sits on it, and divers beside it.
func gives_air(who: Player) -> bool:
	if world.shipyard.aboard(who.id) is LittleRide:
		return true
	return ones.any(func(one: LittleOne) -> bool: return one.carries() and _along(one, who.eye()) < LittleRide.AIR)


## H: the nearest of the big ones comes over to where we stand or swim.
func whistle(who: Player) -> void:
	if ones.any(func(one: LittleOne) -> bool: return not one.small()) and world.shipyard.aboard(who.id) is not LittleRide:
		Sfx.play("squeak", -13.0, 1.25)
		_come.rpc_id(1)


@rpc("any_peer", "reliable", "call_local")
func _come() -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	if who == null or world.shipyard._time < float(_asked.get(peer, -1.0)):
		return
	_asked[peer] = world.shipyard._time + 0.4
	var on := world.shipyard.aboard(peer)
	if on != null and on.kind in LittleTow.KINDS and on.crew[0] == peer and not who.deck.up and on.berth == Ship.Berth.FREE:
		_say_to.rpc_id(peer, tow.whistled(who, on))
		return
	if who.frozen or who.asleep or who.companion != null and who.companion.mounted or Together.where(who).y > 3.2:
		return
	var best: LittleOne = null
	var least := 420.0
	for one in ones:
		if one.small() or rides[one.n].occupied() or int(one.record.pulls) > 0 or not one.record.lies.is_empty() or one.doing in [LittleOne.Do.OUT, LittleOne.Do.EAT]:
			continue
		# One that can carry us comes before one that's nearer.
		var far := one.at.distance_to(Together.where(who)) - (150.0 if one.carries() else 0.0)
		if far < least:
			least = far
			best = one
	var place := LittleSpots.beside(self, best, who) if best != null and best.carries() and not who.swimming else []
	if best != null and place.is_empty() and not who.swimming and not edge_by(who, best.shape).is_finite():
		_say_to.rpc_id(peer, "The water is too shallow for it here")
	elif best != null:
		best.called = {"peer": peer, "left": 75.0}
		if not place.is_empty():
			best.called["place"] = place
		best.peek = {}
		best.chase = {}
		best.shy = 0.0
		if best.doing == LittleOne.Do.SLEEP:
			best.doing = LittleOne.Do.SWIM


## Out of sight under water it takes the short way, and comes up from there.
func come_near(one: LittleOne, who: Player) -> void:
	if who == null:
		return
	var at := LittleSpots.near(self, one, who)
	if at.is_finite():
		one.at = at
		one.speed = 0.0


# ------------------------------------------------------------------ our own hands

func hands(h: Hands, piece: Base.Piece) -> bool:
	return LittleHands.found(h, self) or LittleHands.nest(h, self, piece)


## Aboard a ship the keys are the ship's, but not while we look at one that came along.
func on_deck(h: Hands) -> bool:
	if not ones.any(func(one: LittleOne) -> bool: return one.deck > 0):
		return false
	var eye := h.player.eye()
	var hit := aimed(eye, h.player.look_basis() * Vector3.FORWARD)
	return not hit.is_empty() and ones[hit[0]].deck > 0 and LittleHands.one(h.pets, hit[0], hit[1])


## Everything there is to do for somebody who sits on one of them.
func riding(h: Hands) -> bool:
	var on := world.shipyard.aboard(h.player.id)
	return on is LittleRide and LittleHands.riding(h, on)


# ------------------------------------------------------------------ all of them grown

## How many of the three are as big as they get.
func grown() -> int:
	return ones.filter(func(one: LittleOne) -> bool: return int(one.record.days) >= LittleCare.GROWN).size()


# ------------------------------------------------------------------ on screen

func _process(delta: float) -> void:
	way.step()
	if Net.dedicated or not Net.active:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	turnup.step(delta)
	tow.hide_all()
	_dress_left -= delta
	for one in ones:
		if one.body == null or _dress_left <= 0.0:
			if one.dress():
				_dress_left = 0.6             # building one takes a moment, so never two at once
		one.show(delta, cam.global_position)
