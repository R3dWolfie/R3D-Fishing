class_name BayFolk
extends Node3D
## Who is at the pier because of how far the bay has come: somebody fishing off the end, people on
## the edge in the evening, whoever pours the tea, and for a minute the one who rows a boat in or
## hangs up lanterns. The host decides and sends plans, like everybody's errands. Neighbours come
## first, then guests who have eaten here, then others who pass through.
##
##   crew   slot -> {who, home, plan, phase, ...}      home: a neighbour's number, 0 for somebody else

const TICK := 0.4
const SEATS := {                                      # step, side, z along the pier
	"sit0": [4, 1.0, -44.2], "sit1": [4, 1.0, -45.2], "sit2": [4, -1.0, -38.6],
	"sit3": [5, -1.0, -39.6], "sit4": [6, -1.0, -50.4], "sit5": [6, 1.0, -32.6],
}
## And where they sit when a deck, a dock or a boat is there: side, z. Clear of the lamp posts and the ladders.
const ELSEWHERE := [[-1.0, -50.4], [1.0, -50.6], [-1.0, -32.6], [1.0, -51.6], [-1.0, -49.4], [1.0, -32.6], [-1.0, -45.4], [1.0, -49.6], [-1.0, -44.4], [-1.0, -57.6], [1.0, -33.6]]
const EDGE := 0.17                                    # from the edge of the planks: feet over the water
const FISHING := Vector3(-1.02, Scenery.DECK, Scenery.PIER_END + EDGE)
const FISH_HOURS := Vector2(0.09, 0.60)
const DUSK := 0.615                                   # people come down to sit from here on
const TEA_FROM := 0.56
const FROM := [Vector2(-14.5, -16.0), Vector2(10.5, -18.0), Vector2(-17.0, -20.0), Vector2(14.0, -20.5)]      # where they walk in from
const LOOKS_AWAY := 62.0                              # nobody appears where somebody within this could see it
const HOMES_MOST := 2                                 # neighbours at the pier at a time; the rest sit by their fire
const LIKED := {"lamps": "wisp", "tea": "sol", "angler": "pike"}      # who's known for it
const REACH := 4.4
const PAIR_GAP := Vector2(34.0, 70.0)
const LAMP_TIMES := [0.0, 0.9, 2.2, 4.4, 5.6]         # ladder down, up, hang, down again
const HUNG := 3.3                                     # seconds in when the lantern is on its hook
const LADDER := 0.10                                  # it stands this much nearer the edge than their feet
const PATIENCE := 100.0                               # a job that gets nowhere is done without being seen

var bay: Bay
var crew := {}
var actors := {}                                      # slot -> NeighbourActor, for those who don't live here
var _tick := 0.0
var _turn := 0
var _again := {}                                      # slot -> when to look for somebody again
var _pair := 40.0
var _reply := []
var _stall_by := INF                                  # the tea stall stands by then, whoever is late
var _job := {}                                        # the lanterns to hang: {next, lamp, began}
var _last := ""                                       # who was here last, so it's not always the same


func reset() -> void:
	for slot: String in crew.keys():
		_seen(slot, {})
	crew.clear()
	_again.clear()
	_reply = []
	_job = {}
	_stall_by = INF


func send_to(peer: int) -> void:
	for slot: String in crew:
		_seen.rpc_id(peer, slot, _view(crew[slot]))


func _view(row: Dictionary) -> Dictionary:
	return {"who": row.who, "home": row.home, "plan": row.plan if int(row.home) == 0 else {}, "phase": row.phase, "lamp": row.get("lamp", -1), "boat": row.get("boat", -1)}


func _tell(slot: String) -> void:
	_seen.rpc(slot, _view(crew[slot]) if crew.has(slot) else {})


@rpc("authority", "reliable", "call_local")
func _seen(slot: String, row: Dictionary) -> void:
	if not bay.world.hosting:
		if row.is_empty():
			crew.erase(slot)
		else:
			crew[slot] = row
	if Net.dedicated:
		return
	var actor: NeighbourActor = actors.get(slot)
	if actor != null and (row.is_empty() or int(row.home) > 0 or actor.who != row.who):
		actor.queue_free()
		actors.erase(slot)
		actor = null
	if row.is_empty() or int(row.home) > 0:
		return
	if actor == null:
		actor = NeighbourActor.new()
		actor.who = row.who
		actor.look = CafePeople.look(row.who)
		actor.world = bay.world
		actor.plan = row.plan
		actor.luggage = false
		actor.position = NeighbourPose.read(row.plan).at
		add_child(actor)
		actors[slot] = actor
	actor.plan = row.plan


# ------------------------------------------------------------------ who's asked about

## A neighbour who is down at the pier, or on the way there: nobody else plans for them.
func holds(home: int) -> bool:
	for row: Dictionary in crew.values():
		if int(row.home) == home and home > 0:
			return true
	return false


## Somebody asked them along on a walk: then that's what they do.
func let_go(home: int) -> void:
	for slot: String in crew.keys():
		if int(crew[slot].home) == home and home > 0:
			if slot == "lamps":
				bay.hung = Bay.lamps_at(bay.step)
				bay.strung = Bay.ROWS.size() if bay.step >= BayDeeds.LAST else 0
				bay.publish()
			crew.erase(slot)
			_tell(slot)
			_again[slot] = Clock.now + 60.0


## Everybody here who isn't a neighbour, so they don't turn up at a table at the same time.
func out() -> Array[String]:
	var list: Array[String] = []
	for row: Dictionary in crew.values():
		if int(row.home) == 0:
			list.append(row.who)
	return list + bay.world.surprises.out()


func sits_at(at: Vector3, gap := 0.95) -> bool:
	for row: Dictionary in crew.values():
		if row.has("spot") and (row.spot as Vector3).distance_squared_to(at) < gap * gap:
			return true
	return false


func pours() -> bool:
	return crew.has("tea") and crew.tea.phase == "there"


func at_work() -> bool:
	return crew.has("rower") or crew.has("lamps") or bay.step >= 5 and not bay.stall_up


func say(slot: String, words: String) -> void:
	if not crew.has(slot):
		return
	if int(crew[slot].home) > 0:
		bay.world.neighbours._greet.rpc(crew[slot].home, words)
	else:
		_say.rpc(slot, words)


@rpc("authority", "reliable", "call_local")
func _say(slot: String, words: String) -> void:
	var me := bay.world.me
	if actors.has(slot) and me != null and me.global_position.distance_squared_to(actors[slot].position) < 13.0 ** 2:
		actors[slot].speak(words)


# ------------------------------------------------------------------ the host

func tick(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	for slot: String in crew.keys():
		_carry_on(slot)
	_chat(TICK)
	if bay.step >= 5 and not bay.stall_up and (Clock.now > _stall_by or Clock.now < _stall_by - PATIENCE - 1.0):
		bay.stall_stands()                             # nobody could get there: then it just stands
	_turn += 1
	var slots: Array = ["angler", "tea"] + SEATS.keys()
	var slot: String = slots[_turn % slots.size()]
	var wanted := _wanted(slot)
	if crew.has(slot):
		if crew[slot].phase in ["coming", "there"] and (not wanted or _moved_in(crew[slot])) or crew[slot].phase == "there" and not _still_good(crew[slot]):
			_send_off(slot)
	elif wanted and Clock.now >= float(_again.get(slot, 0.0)) and bay.somebody_near(110.0):
		_again[slot] = Clock.now + 9.0 if _call(slot) else Clock.now + 14.0


func _evening() -> bool:
	return Clock.part() > DUSK and Clock.part() < bay.evening_ends()


func _wanted(slot: String) -> bool:
	if bay.world.weather.is_raining():
		return false
	match slot:
		"angler":
			return bay.step >= 2 and Clock.part() > FISH_HOURS.x and (Clock.part() < FISH_HOURS.y or bay.step >= 4 and Clock.part() < bay.evening_ends())
		"tea":
			return bay.step >= 5 and bay.stall >= 0 and (Clock.part() > TEA_FROM or not bay.stall_up) and Clock.part() < bay.evening_ends()
	return bay.step >= int(SEATS[slot][0]) and _evening()


func _spot(slot: String) -> Dictionary:
	match slot:
		"angler":
			return {"at": FISHING, "face": Vector3.FORWARD, "job": NeighbourPose.FISH, "over": Vector3(FISHING.x, 0, FISHING.z - 2.6)}
		"tea":
			var stall := bay.stall_spot()
			if not stall.origin.is_finite():
				return {}
			var at := stall * BayLooks.STALL_BACK
			at.y = bay.world.terrain.height(at.x, at.z)
			return {"at": at, "face": stall.basis.z, "job": NeighbourPose.WAIT}
	var own := _on_edge(SEATS[slot][1], SEATS[slot][2])
	if crew.has(slot) or _free(own):
		return own
	for row: Array in ELSEWHERE:
		var other := _on_edge(row[0], row[1])
		if _free(other):
			return other
	return own


func _on_edge(side: float, z: float) -> Dictionary:
	return {"at": Vector3(side * (Scenery.PIER_HALF - EDGE), Scenery.DECK, z), "face": Vector3(side, 0, 0), "job": NeighbourPose.SIT, "over": Vector3(side * 2.4, 0, z)}


## Bare planks with water in front, and nobody on them.
func _free(spot: Dictionary) -> bool:
	var world := bay.world
	var at: Vector3 = spot.at
	if not spot.has("over"):
		return true
	var c := NeighbourRoom.cell_at(at + Vector3.UP * 0.1)
	var floor_at := world.neighbours.walk.surface(c, StockSpots._offset(at))
	if not floor_at.is_finite() or absf(floor_at.y - at.y) > 0.2 or not world.neighbours.walk.clear_at(at):
		return false
	var beside := c + Vector3i(roundi(spot.face.x), 0, roundi(spot.face.z))
	if world.base.slots.has(Base.key(beside, 0)) or world.base.slots.has(Base.key(beside, 1)) or world.neighbours.rooms.edge(c, Pieces.DIRS.find(beside - c)) != null:
		return false
	# Nor where people queue for ice cream and somebody works.
	if bay._near_pier().any(func(p: Base.Piece) -> bool: return p.kind == ScoopData.BAR and p.pos.distance_to(at) < 2.4):
		return false
	# Not in front of a boat that guests are about to climb out of.
	if (world.cafe.boats.values().map(func(b: Dictionary) -> Dictionary: return b.way) + (world.cafe.visits.values() + world.print_shop.visits.values()).map(func(v: Dictionary) -> Dictionary: return v.way)).any(func(way: Dictionary) -> bool:
			return way.get("kind", "") == "pier" and StockSpots._flat(way.dock, spot.over) < 1.9):
		return false
	var others: Array = world.cafe.staff.crew.values().filter(func(o: Dictionary) -> bool: return o.has("spot")).map(func(o: Dictionary) -> Dictionary: return o.spot)
	return world.cafe.stock.fisher.spots.vacant({"at": at, "float": spot.over, "kind": "pier", "seat": 0}, others)


## Somebody still sits where a ship has come in, or where a deck is being built: up, then.
func _still_good(row: Dictionary) -> bool:
	if not row.has("over"):
		return bay.stall >= 0 and (row.spot as Vector3).distance_to((bay.stall_spot() * BayLooks.STALL_BACK)) < 1.0
	var c := NeighbourRoom.cell_at(row.spot + Vector3.UP * 0.1)
	var beside := c + Vector3i(roundi(row.face.x), 0, roundi(row.face.z))
	if bay.world.base.slots.has(Base.key(beside, 0)) or bay.world.base.slots.has(Base.key(beside, 1)) or not bay.world.neighbours.walk.clear_at(row.spot):
		return false
	for ship: Ship in bay.world.shipyard.ships.values():
		if StockSpots._flat(ship.global_position, row.over) < 2.6:
			return false
	return true


## They've come to live here meanwhile: then it's the neighbour who comes, not a second one.
func _moved_in(row: Dictionary) -> bool:
	return int(row.home) == 0 and bay.world.neighbours.homes.values().any(func(record: Dictionary) -> bool: return record.who == row.who)


func _call(slot: String) -> bool:
	var spot := _spot(slot)
	if spot.is_empty() or not _free(spot):
		return false
	var home := _neighbour(slot)
	if home == 0 and _nearly_ready(slot):
		return false
	var who: String = bay.world.neighbours.homes[home].who if home > 0 else _somebody(slot)
	if who.is_empty():
		return false
	var from: Vector3 = NeighbourPose.read(bay.world.neighbours.homes[home].plan).at if home > 0 else Vector3.INF
	var plan := {}
	if home == 0 and unseen(spot.at):
		plan = NeighbourPose.still(spot.at, spot.job, 0, spot.face)         # they've been here a while
	else:
		if home == 0:
			from = _way_in()
		if not from.is_finite():
			return false
		var trail := bay.world.neighbours.walk.route(from, spot.at)
		if trail.is_empty():
			return false
		plan = NeighbourPose.make(trail, spot.job, 0, spot.face)
	crew[slot] = {"who": who, "home": home, "plan": plan, "phase": "coming", "spot": spot.at, "face": spot.face, "job": spot.job, "said": 0}
	if spot.has("over"):
		crew[slot]["over"] = spot.over
	_last = who
	_go(slot, plan, "coming")
	return true


func _go(slot: String, plan: Dictionary, phase: String) -> void:
	var row: Dictionary = crew[slot]
	row.plan = plan
	row.phase = phase
	if int(row.home) > 0:
		bay.world.neighbours._set_plan(row.home, plan)
	_tell(slot)


## A neighbour who'd like to come down: not the ones at work, walking with you or already in bed.
func _neighbour(slot: String) -> int:
	var n := bay.world.neighbours
	var here := crew.values().filter(func(row: Dictionary) -> bool: return int(row.home) > 0).size()
	var liked := LIKED
	var ids := n.homes.keys()
	ids.sort()
	for i in ids.size():
		var id: int = ids[(i + Clock.day()) % ids.size()]
		var record: Dictionary = n.homes[id]
		if record.leaving or n.company.busy(id) or record.at.distance_to(Bay.PIER) > 90.0 or record.phase in ["", "rowing", "arriving", "sleep", "waiting", "to_boat", "rowing_home", "home"]:
			continue
		if liked.has(slot):
			if record.who == liked[slot]:
				return id
		elif here < HOMES_MOST and record.phase == "fire" and not record.who in LIKED.values() and _turn % 3 != 0:
			return id
	return 0


## The one who's known for it lives here and is only just between two things, or saying hello to
## somebody: worth a moment.
func _nearly_ready(slot: String) -> bool:
	var n := bay.world.neighbours
	for id: int in n.homes:
		var record: Dictionary = n.homes[id]
		if record.who == LIKED.get(slot, "") and not record.leaving and not n.company.walking.has(id) and not bay.world.cafe.staff.busy(id):
			return record.phase in ["", "rowing", "arriving"] or n.company.greeting.has(id)
	return false


func _taken() -> Dictionary:
	var world := bay.world
	var here := {}
	for v: Dictionary in world.cafe.visits.values() + world.print_shop.visits.values():
		here[v.who] = true
	for home: Dictionary in world.neighbours.homes.values():
		here[home.who] = true
	if not world.neighbours.visits.visit.is_empty():
		here[world.neighbours.visits.visit.who] = true
	for row: Dictionary in crew.values():
		here[row.who] = true
	for who: String in bay.world.surprises.out():
		here[who] = true
	return here


## Somebody from outside: whoever is known for it, else a guest who has eaten here, else anybody.
func _somebody(slot: String) -> String:
	var here := _taken()
	var liked: String = LIKED.get(slot, "")
	if not liked.is_empty() and not here.has(liked):
		return liked
	var known: Array = []
	for rec: Dictionary in bay.world.cafe.places.values() + bay.world.cafe.away:
		for who: String in rec.book:
			if CafePeople.TRAVELLERS.has(who) and not here.has(who) and not who in known:
				known.append(who)
	var others: Array = CafePeople.TRAVELLERS.keys().filter(func(who: String) -> bool: return not here.has(who))
	var pool: Array = known if known.size() >= 2 or others.is_empty() else others
	var more: Array = pool.filter(func(who: String) -> bool: return who != _last)
	pool = more if not more.is_empty() else pool
	return pool[posmod(Clock.day() * 5 + _turn, pool.size())] if not pool.is_empty() else ""


## Nobody who could see it is looking here.
func unseen(at: Vector3) -> bool:
	for p: Player in bay.world.players.values():
		var eye := bay.world.isles.player_pos(p) + Vector3.UP * Player.EYE
		var to := at + Vector3.UP * 0.6 - eye
		if to.length() < 5.0 or to.length() < LOOKS_AWAY and (-p.look_basis().z).dot(to.normalized()) > 0.42 and bay.world.isles.open_view(eye, at + Vector3.UP * 0.7):
			return false
	return true


func _way_in() -> Vector3:
	for i in FROM.size():
		var by: Vector2 = FROM[(i + _turn) % FROM.size()]
		var at := bay.world.neighbours.walk.stand(NeighbourRoom.cell_at(Vector3(by.x, bay.world.terrain.height(by.x, by.y) + 0.1, by.y)))
		if at.is_finite() and unseen(at):
			return at
	return Vector3.INF


func _carry_on(slot: String) -> void:
	var row: Dictionary = crew[slot]
	if int(row.home) > 0 and (not bay.world.neighbours.homes.has(row.home) or bay.world.neighbours.homes[row.home].leaving):
		crew.erase(slot)
		_tell(slot)
		return
	if int(row.home) > 0:
		row.plan = bay.world.neighbours.homes[row.home].plan
	var done := NeighbourPose.finished(row.plan)
	bay.world.neighbours._plan_doors(row.plan, NeighbourPose.read(row.plan).at)
	match String(row.phase):
		"coming":
			if done:
				row.phase = "there"
				_tell(slot)
				if slot == "tea" and not bay.stall_up:
					bay.stall_stands()
		"strings":
			# Down the pier with the ladder, and behind them the lights go up from post to post.
			var z: float = NeighbourPose.read(row.plan).at.z
			bay.strung_to(Bay.ROWS.filter(func(post: float) -> bool: return z < post + 0.4).size())
			if done:
				bay.strung_to(Bay.ROWS.size())
				bay.say_news(row.who)
				_send_off(slot)
		"going":
			if int(row.home) > 0:
				crew.erase(slot)
				_tell(slot)
				bay.world.neighbours.company.send_home(row.home)
			elif done or unseen(NeighbourPose.read(row.plan).at) and NeighbourPose.elapsed(row.plan) > 4.0:
				crew.erase(slot)
				_tell(slot)
		"rowing":
			if done:
				_landed(slot, row)
		"shop":
			if done and NeighbourPose.elapsed(row.plan) > float(row.plan.times[-1]) + 9.0:
				_send_off(slot)
		"lamps":
			_hang(slot, row, done)


func _send_off(slot: String) -> void:
	var row: Dictionary = crew[slot]
	var at: Vector3 = NeighbourPose.read(row.plan).at
	if int(row.home) > 0:
		row.phase = "going"
		_tell(slot)
		return
	var best := {}
	for by: Vector2 in FROM:
		var to := bay.world.neighbours.walk.stand(NeighbourRoom.cell_at(Vector3(by.x, bay.world.terrain.height(by.x, by.y) + 0.1, by.y)))
		var trail := bay.world.neighbours.walk.route(at, to) if to.is_finite() else {}
		if not trail.is_empty():
			best = trail
			break
	if best.is_empty():
		best = {"points": PackedVector3Array([at]), "doors": {}}
	_go(slot, NeighbourPose.make(best, NeighbourPose.WAIT, 0, Vector3.BACK), "going")


## Two who sit side by side have a word, not often.
func _chat(delta: float) -> void:
	if not _reply.is_empty():
		_reply[0] -= delta
		if _reply[0] <= 0.0:
			say(_reply[1], _reply[2])
			_reply = []
		return
	_pair -= delta
	if _pair > 0.0:
		return
	_pair = randf_range(PAIR_GAP.x, PAIR_GAP.y)
	for two: Array in [["sit0", "sit1"], ["sit2", "sit3"]]:
		if crew.has(two[0]) and crew.has(two[1]) and crew[two[0]].phase == "there" and crew[two[1]].phase == "there" and randf() < 0.6:
			var lines: Array = BayWords.PAIRS[randi() % BayWords.PAIRS.size()]
			say(two[0], lines[0])
			_reply = [3.3, two[1], lines[1]]
			return


# ------------------------------------------------------------------ a boat that comes to stay

## Somebody rows it in, ties it up, and goes to the shop. The boat stays.
func row_in(which: int) -> void:
	var who := _somebody("rower")
	var moor: Array = Bay.MOORINGS[maxi(bay.moor, 0)]
	var to: Vector3 = bay.beach_at().origin if which > 0 else (moor[0] if bay.moor >= 0 else Vector3.INF)
	to.y = 0.0
	var way := Vector3(signf(to.x) * (0.45 if which == 0 else 0.62), 0, -1.0).normalized()
	# Open water all the way in, except where a boat runs up on the sand.
	var sea := bay.world.cafe.ways._from_sea(to, way, 2.0 if which == 0 else 9.0) if to.is_finite() else Vector3.INF
	if who.is_empty() or not sea.is_finite():
		bay.boat_stays()
		return
	way = (sea - to).normalized()
	var turn: float = moor[1] if which == 0 else float(Bay.BEACH[bay.beach].z)
	var face := Vector3(-sin(turn), 0, -cos(turn))
	var points := PackedVector3Array([sea, to + way * 9.0 - face * 2.0, to - face * 4.0, to])
	crew["rower"] = {"who": who, "home": 0, "plan": {}, "phase": "rowing", "boat": which}
	_go("rower", NeighbourPose.make({"points": points, "doors": {}}, NeighbourPose.BOAT, 0, face, 3.4), "rowing")


func _landed(slot: String, row: Dictionary) -> void:
	bay.boat_stays()
	var from := Vector3.INF
	if int(row.boat) == 0 and bay.moor >= 0:
		var tie: Vector3 = Bay.MOORINGS[bay.moor][2]
		from = Vector3(signf(tie.x) * 0.9, Scenery.DECK, tie.z + 0.9)
	if not from.is_finite():
		var at := bay.beach_at()
		from = at * Vector3(1.4, 0, -1.6)
		from.y = bay.world.terrain.height(from.x, from.z)
	row.boat = -1
	var trail := bay.world.neighbours.walk.route(from, bay.world.scenery.shop_spot)
	if trail.is_empty():
		_go(slot, NeighbourPose.still(from, NeighbourPose.WAIT), "going")
		return
	say(slot, BayWords.ROWER[posmod(Clock.day(), BayWords.ROWER.size())])
	_go(slot, NeighbourPose.make(trail, NeighbourPose.WAIT, 0, bay.world.scenery.shopkeeper.global_position - bay.world.scenery.shop_spot), "shop")


# ------------------------------------------------------------------ lanterns

## Whoever lights the lamps comes down the pier with a ladder and hangs up what this step has.
func hang_lamps() -> void:
	var home := _neighbour("lamps")
	var who: String = bay.world.neighbours.homes[home].who if home > 0 else _somebody("lamps")
	_job = {"began": Clock.now}
	crew["lamps"] = {"who": who, "home": home, "plan": {}, "phase": "lamps", "lamp": -1, "stage": "walk"}
	if not _next_lamp(NeighbourPose.read(bay.world.neighbours.homes[home].plan).at if home > 0 else _way_in_far()):
		_all_up()


## Out of sight if there is such a place, else from behind the shop all the same.
func _way_in_far() -> Vector3:
	var at := _way_in()
	return at if at.is_finite() else bay.world.scenery.shop_spot


## In front of the post, on the planks, looking out.
func _lamp_foot(n: int) -> Vector3:
	var top := bay.lamp_top(n)
	return Vector3(signf(top.x) * 0.66, Scenery.DECK, top.z)


func _next_lamp(from: Vector3) -> bool:
	while bay.hung < Bay.lamps_at(bay.step) and not bay.lamp_fits(bay.hung):
		bay.lamp_up()                                  # somebody has built there: nothing to hang
	if bay.hung >= Bay.lamps_at(bay.step):
		return false
	var foot := _lamp_foot(bay.hung)
	var trail := bay.world.neighbours.walk.route(from, foot)
	if trail.is_empty():
		return false
	var row: Dictionary = crew.lamps
	row.lamp = -1
	row.stage = "walk"
	_go("lamps", NeighbourPose.make(trail, NeighbourPose.WAIT, 0, Vector3(signf(foot.x), 0, 0), NeighbourLead.BRISK), "lamps")
	return true


func _hang(slot: String, row: Dictionary, done: bool) -> void:
	if Clock.now > float(_job.began) + PATIENCE + 12.0 * Bay.LAMPS.size() or Clock.now < float(_job.began):
		_all_up()
		return
	if row.stage == "walk" and done:
		# Up the ladder, hang it, and down again.
		var foot := _lamp_foot(bay.hung)
		var up := foot + Vector3(signf(foot.x) * 0.34, 0.94, 0)
		var plan := NeighbourPose.still(foot, NeighbourPose.WAIT, 0, Vector3(signf(foot.x), 0, 0))
		plan.points = PackedVector3Array([foot, foot, up, up, foot])
		plan.times = PackedFloat32Array(LAMP_TIMES)
		row.stage = "hang"
		row.lamp = bay.hung
		_go(slot, plan, "lamps")
	elif row.stage == "hang" and row.lamp == bay.hung and NeighbourPose.elapsed(row.plan) > HUNG:
		bay.lamp_up()
	elif row.stage == "hang" and done:
		if not _next_lamp(NeighbourPose.read(row.plan).at):
			_all_up()


func _all_up() -> void:
	bay.hung = Bay.lamps_at(bay.step)
	bay.publish()
	bay.say_news(crew.lamps.who)
	crew.lamps.lamp = -1
	_send_off("lamps")


## The last step: once more down the pier, with everything that was still in the box.
func string_lights() -> void:
	var home := _neighbour("lamps")
	var who: String = bay.world.neighbours.homes[home].who if home > 0 else _somebody("lamps")
	var from: Vector3 = NeighbourPose.read(bay.world.neighbours.homes[home].plan).at if home > 0 else _way_in_far()
	var trail := bay.world.neighbours.walk.route(from, Vector3(0.0, Scenery.DECK, Bay.ROWS[-1]))
	if trail.is_empty() or who.is_empty():
		bay.strung_to(Bay.ROWS.size())
		bay.say_news(who)
		return
	crew["lamps"] = {"who": who, "home": home, "plan": {}, "phase": "strings", "lamp": -1}
	_go("lamps", NeighbourPose.make(trail, NeighbourPose.WAIT, 0, Vector3.FORWARD), "strings")


## Whoever pours the tea comes over the beach and puts up the stall. It may take a moment.
func open_stall() -> void:
	_again.erase("tea")
	_stall_by = Clock.now + PATIENCE


# ------------------------------------------------------------------ paws

func _actor(slot: String) -> NeighbourActor:
	return actors.get(slot)


## The prompt for somebody here who isn't a neighbour; those have their own.
func hands(p: Player) -> String:
	for slot: String in actors:
		var actor: NeighbourActor = actors[slot]
		if actor.critter == null or not crew.has(slot) or actor.position.distance_squared_to(p.global_position) > (REACH + 1.0) ** 2 or crew[slot].phase == "rowing" or slot == "tea":
			continue
		if not bay.world.isles.looks_at(p, actor.position, 0.9 if actor.critter.sitting else NeighbourTalk.TALL, REACH, NeighbourLead.ABOUT, false):
			continue
		if Controls.tapped("interact"):
			_hello.rpc_id(1, slot)
		return BayWords.TALK % CafePeople.name_of(actor.who)
	return ""


@rpc("any_peer", "reliable", "call_local")
func _hello(slot: String) -> void:
	if not multiplayer.is_server() or not Net.active or not crew.has(slot):
		return
	var peer := Net.sender()
	var p: Player = bay.world.players.get(peer)
	var row: Dictionary = crew[slot]
	if p == null or p.frozen or p.asleep or int(row.home) > 0 or bay.limited(peer) or bay.world.isles.player_pos(p).distance_to(NeighbourPose.read(row.plan).at) > REACH + 1.5:
		return
	var turn := int(row.get("said", 0))
	row["said"] = turn + 1
	if slot == "rower":
		say(slot, BayWords.ROWER[turn % BayWords.ROWER.size()])
	elif slot == "lamps":
		say(slot, BayWords.LAMPS[turn % BayWords.LAMPS.size()])
	elif slot != "angler" and NeighbourPeople.PEOPLE.has(row.who):
		say(slot, NeighbourWords.line(row.who, ["evening", "idle", "work"][turn % 3], "", Clock.day() + turn))
	else:
		say(slot, BayWords.of(row.who, slot, turn + Clock.day()))
