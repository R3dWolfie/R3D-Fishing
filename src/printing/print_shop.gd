class_name PrintShop
extends Node3D
## The print shop, on the host: who comes, what they'd like, what they pay. The wishes, the shelf and the money
## of the day are in the counter's own data, so they're saved with the world and a late joiner has them. Only the
## people on their way are here, one message for each step, with times on the shared clock like restaurant guests.
##
##   visits   id -> {id, shop, who, home, phase, plan, slip, asked, got, at, kind}
##            kind: order (a new wish, or back for an old one), look (passing by), big (fetches a box), claw (came to
##            play: then `shop` is the claw machine, see src/claw)
##            phase: rowing, walking (to the front or to where they wait), waiting, asking, looking, taking, playing, holding, going, out

const STEP := 0.25
const ASK_FRAMES := 8
const CARRY_KEPT := 8

var world: World
var ways := CafeWays.new()
var visits := {}
var view := PrintShopView.new()
var hands := PrintShopHands.new()
var helper := PrintHelper.new()

var _shops := {}                    # counter id -> what the host knows of it: {wait, recent, layout, front, spots, site}
var _carried := {}                  # player key -> [{item, by, name}] off the shelf, so whose print it is isn't lost
var _asked := {}                    # peer -> physics frame of their last request
var _tick := 0.0
var _serial := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "PrintShop"
	hands.shop = self
	helper.shop = self
	view.shop = self
	view.name = "View"
	add_child(view)
	ways.world = world
	ways.walk = world.neighbours.walk
	Net.left.connect(func(peer: int, _who: String) -> void: _asked.erase(peer))


func reset() -> void:
	visits.clear()
	_shops.clear()
	_carried.clear()
	_asked.clear()
	ways.forget()
	_rng.randomize()
	view.reset()


func send_to(peer: int) -> void:
	for id: int in visits:
		_visit.rpc_id(peer, id, public(visits[id]))


func counter() -> Base.Piece:
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == PrintData.COUNTER:
			return p
	return null


## Why the hammer can't put one more of these up, or "".
func why_not(kind: String) -> String:
	if kind == PrintData.COUNTER and counter() != null:
		return "You have one already. One counter is enough for all printers"
	if kind == PrintData.PRINTER:
		var n := world.base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == PrintData.PRINTER).size()
		if n >= PrintShopData.PRINTERS_WALL:
			return "Six printers are all that fit in one world"
		if n >= PrintShopData.PRINTERS and not Ideas.has(PrintShopData.WALL):
			return "Two printers for now. Six with " + Ideas.price_text(PrintShopData.WALL)
	return ""


## Everybody who is at the shop or on the way: they can't be somewhere else as well.
func out() -> Array:
	return visits.values().map(func(v: Dictionary) -> String: return v.who)


## A neighbour who lives here and is shopping.
func holds(home: int) -> bool:
	return visits.values().any(func(v: Dictionary) -> bool: return int(v.home) == home)


func lies_at(dock: Vector3, gap: float) -> bool:
	return visits.values().any(func(v: Dictionary) -> bool: return v.get("way", {}).get("kind", "foot") != "foot" and dock.distance_squared_to(v.way.dock) < gap * gap)


# ------------------------------------------------------------------ the host's slow tick

func _physics_process(delta: float) -> void:
	if not Net.active or not world.hosting:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = STEP
		tick(STEP)


func tick(delta: float) -> void:
	world.neighbours.rooms.index()
	var up := {}
	for p: Base.Piece in world.neighbours.rooms.kinds.get(PrintData.COUNTER, []):
		up[p.id] = p
		_mind_day(p)
		_letters(p)
		_invite(p, delta)
	for p: Base.Piece in world.neighbours.rooms.kinds.get(ClawData.KIND, []):
		up[p.id] = p
	for id: int in _shops.keys():
		if not up.has(id):
			_shops.erase(id)
	for v: Dictionary in visits.values():
		_step(v, up.get(v.shop), delta)


func _shop(p: Base.Piece) -> Dictionary:
	var s: Dictionary = _shops.get_or_add(p.id, {"wait": 4.0, "recent": [], "layout": -1, "front": Vector3.INF, "spots": [], "site": null, "why": ""})
	if s.layout != world.neighbours._layout:
		s.layout = world.neighbours._layout
		_look(p, s)
	return s


## Where the one whose turn it is stands, and where the others wait. Only after something was built.
func _look(p: Base.Piece, s: Dictionary) -> void:
	var site := CafeSite.new()
	site.setup(world.base, world.neighbours.rooms, world.neighbours.walk, p)
	site.under = world.base.is_room(NeighbourRoom.cell_at(p.pos)) and p.pos.y < 0.0
	site.upstairs = true                       # more places to tie up than one restaurant needs, see CafeWays
	s.site = site
	s.front = Vector3.INF
	s.spots = []
	var way := 1.0 if p.kind == PrintData.COUNTER else -1.0      # a claw machine has its front where you stand to put it down
	for spot: Vector2 in [Vector2(-0.42, -0.86), Vector2(-0.15, -0.92), Vector2(-0.72, -0.92), Vector2(0.4, -0.92)]:
		s.front = site.before(p, spot.y * way + (0.10 if way < 0.0 else 0.0), spot.x * way)
		if s.front.is_finite():
			break
	if not s.front.is_finite():
		return
	s["back"] = Vector3.INF                    # two steps back, where everybody sees what they got
	for spot: Vector2 in [Vector2(-0.6, -1.75), Vector2(-0.2, -1.75), Vector2(-1.0, -1.6), Vector2(0.3, -1.6)]:
		s.back = site.before(p, spot.y * way, spot.x * way)
		if s.back.is_finite():
			break
	# Not in front of the next counter, and not in a queue for something else.
	var theirs: Array[Vector3] = []
	for other: int in _shops:
		if other != p.id and world.base.pieces.has(other):
			theirs.append(_shops[other].front)
			theirs.append_array(_shops[other].spots)
	for w: ScoopWay in world.scoop._ways.values() + world.fair.crowd._ways.values():
		for spot in w.spots:
			theirs.append(spot)
	var tight: Array = []
	for spot: Vector2 in [Vector2(-1.75, -1.9), Vector2(1.3, -1.9), Vector2(0.35, -2.7), Vector2(-1.1, -3.1), Vector2(2.3, -2.7), Vector2(-2.6, -2.8), Vector2(2.4, -1.2), Vector2(-2.6, -1.0), Vector2(0.8, -4.0), Vector2(-2.0, 1.2), Vector2(2.2, 1.4)]:
		var at := site.before(p, spot.y * way, spot.x * way)
		if at.is_finite() and s.spots.size() < PrintShopData.AT_ONCE_WALL and not world.neighbours.walk.route(s.front, at).is_empty():
			(tight if theirs.any(func(o: Vector3) -> bool: return o.distance_to(at) < ScoopWay.APART) else s.spots).append(at)
	if s.spots.size() < 2:
		s.spots.append_array(tight.slice(0, 2))      # better a bit close than nowhere to wait


## How people get here, only the ways that end in front of the counter.
func _ways(p: Base.Piece) -> Array:
	var s := _shop(p)
	if not s.front.is_finite():
		return []
	if s.get("ways_layout", -1) != s.layout:
		s["ways_layout"] = s.layout
		s["ways"] = ways.of(s.site, p, s.layout).filter(func(w: Dictionary) -> bool: return not world.neighbours.walk.route(w.land, s.front).is_empty())
	return s.ways


static func open_now() -> bool:
	return Clock.part() > PrintShopData.FROM and Clock.part() < PrintShopData.UNTIL


func somebody_there(p: Base.Piece) -> bool:
	return world.cafe.rider_near(p.pos, PrintShopData.NEAR) or helper.on_duty(p)


## Why nobody comes, for whoever looks at the counter. Everybody's copy can tell. "" when it's fine.
func quiet(p: Base.Piece) -> String:
	if not PrintLink.makes(world) and PrintShopData.filled(p) == 0:
		return "Put a printer up, then people know what to ask for"
	if p.data.get("no_way", false):
		return "Nobody gets to the front of it. Leave them a way"
	if not open_now():
		return "People come again in the morning"
	return ""


func most_here() -> int:
	return PrintShopData.AT_ONCE_WALL if Ideas.has(PrintShopData.WALL) else PrintShopData.AT_ONCE


func gap() -> float:
	return float(PrintShopData.GAP[clampi(PrintLink.best(world), 1, 3)]) * (PrintShopData.GAP_WALL if Ideas.has(PrintShopData.WALL) else 1.0) * (1.25 if world.weather.is_raining() else 1.0) * (1.0 if BrassData.able(world).is_empty() else PrintShopData.MADE_GAP)


## How many are here for the counter. Who plays at the claw machine isn't in anybody's way.
func _here_for(p: Base.Piece) -> int:
	return visits.values().filter(func(v: Dictionary) -> bool: return v.shop == p.id).size()


func _mind_day(p: Base.Piece) -> void:
	if int(p.data.get("today", {}).get("day", 0)) == Clock.day():
		return
	p.data["today"] = {"day": Clock.day(), "n": 0, "sum": 0}
	p.data["slips"] = PrintShopData.slips(p).filter(func(s: Dictionary) -> bool: return Clock.day() - int(s.day) <= PrintShopData.DAYS or _here(s.id))
	world.base._tell(p)


func _here(slip: int) -> bool:
	return visits.values().any(func(v: Dictionary) -> bool: return int(v.slip) == slip)


# ------------------------------------------------------------------ who comes next

func _invite(p: Base.Piece, delta: float) -> void:
	var s := _shop(p)
	s.wait = float(s.wait) - delta
	if s.wait > 0.0:
		return
	s.wait = 1.5
	var makes := PrintLink.makes(world)
	if not open_now() or not makes and PrintShopData.filled(p) == 0 or not somebody_there(p):
		return
	var none := _ways(p).is_empty()
	if none != bool(p.data.get("no_way", false)):
		p.data["no_way"] = none
		world.base._tell(p)
	if none or _here_for(p) > most_here():      # one more than usual when something is ready for them
		return
	# A box that is full, and wishes from before that lie on the shelf now, come first.
	if PrintShopData.big_full(p) and not visits.values().any(func(v: Dictionary) -> bool: return v.kind == "big"):
		if _set_out(p, "big", PrintShopData.big(p).who, 0):
			s.wait = 4.0
			return
	var full := _here_for(p) >= most_here()
	for slip: Dictionary in PrintShopData.slips(p):
		if not _here(slip.id) and (PrintShopData.find(p, slip) >= 0 or not full and Clock.now > float(slip.back) or not full and Clock.now < float(slip.back) - PrintShopData.BACK.y * 2.0):
			if _set_out(p, "order", slip.who, slip.id):
				s.wait = 4.0
				return
	if full or s.get("next", 0.0) > Clock.now and s.next < Clock.now + 200.0:
		return
	var wishes: bool = makes and PrintShopData.slips(p).size() + visits.values().filter(func(v: Dictionary) -> bool: return v.kind == "order" and int(v.slip) == 0).size() < PrintShopData.most_slips()
	var spare := not _spare(p).is_empty()
	var kind := "order" if _rng.randf() < PrintShopData.ORDERS else "look"
	if kind == "look" and not spare:
		kind = "order"
	if kind == "order" and not wishes:             # no slip is free: this one doesn't come
		s["next"] = Clock.now + gap() * 0.5
		return
	var home := _resident(p) if _rng.randf() < 0.35 else 0
	var who: String = world.neighbours.homes[home].who if home > 0 else _somebody(p, s)
	if not who.is_empty() and _set_out(p, kind, who, 0, home):
		s["next"] = Clock.now + gap() * _rng.randf_range(0.75, 1.25)


## Prints on the shelf nobody asked for: places on it.
func _spare(p: Base.Piece) -> Array:
	var out: Array = []
	var list := PrintShopData.shelf(p)
	for i in list.size():
		if not list[i].is_empty() and not PrintShopData.slips(p).any(func(s: Dictionary) -> bool: return PrintShopData.fits(list[i].item, s)):
			out.append(i)
	return out


func _somebody(p: Base.Piece, s: Dictionary) -> String:
	var here := _taken()
	for slip: Dictionary in PrintShopData.slips(p) + [PrintShopData.big(p)]:
		here[slip.get("who", "")] = true
	for who: String in s.recent:
		here[who] = true
	var isles := world.isles.met()
	var able: Array = CafePeople.everyone().filter(func(who: String) -> bool:
		return not here.has(who) and not CafeRegulars.one_of(who) and (not CafePeople.ISLANDERS.has(who) or who in isles and world.isles.may_go(who)))      # the restaurant's regulars stay its own
	if able.is_empty():
		return ""
	var who: String = able[_rng.randi() % able.size()]
	s.recent.append(who)
	while s.recent.size() > 6:
		s.recent.pop_front()
	return who


## Everybody who is somewhere in this world right now.
func _taken() -> Dictionary:
	var here := {}
	for v: Dictionary in world.cafe.visits.values() + visits.values():
		here[v.who] = true
	for home: Dictionary in world.neighbours.homes.values():
		here[home.who] = true
	for who: String in world.bay.folk.out():
		here[who] = true
	if not world.neighbours.visits.visit.is_empty():
		here[world.neighbours.visits.visit.who] = true
	return here


## A neighbour with nothing better to do, once a day.
func _resident(p: Base.Piece) -> int:
	var n := world.neighbours
	var able: Array = n.homes.keys().filter(func(home: int) -> bool:
		var row: Dictionary = n.homes[home]
		return not row.leaving and not n.company.busy(home) and int(row.get("shopped", 0)) != Clock.day() and world.hired.chest_of(home) == 0 and world.cafe.staff.place_of(home) == 0 \
			and not row.phase in ["rowing", "arriving", "sleep", "waiting", "", "to_boat", "rowing_home"] and not row.get("out", false) and row.at.distance_to(p.pos) < 60.0 \
			and not PrintShopData.slips(p).any(func(s: Dictionary) -> bool: return s.who == row.who))
	if able.is_empty():
		return 0
	var home: int = able[_rng.randi() % able.size()]
	n.homes[home]["shopped"] = Clock.day()
	return home


## Where somebody lives who is a neighbour here, 0 for people from outside.
func _home_of(who: String) -> int:
	for home: int in world.neighbours.homes:
		if world.neighbours.homes[home].who == who:
			return home
	return 0


func _set_out(p: Base.Piece, kind: String, who: String, slip: int, home := 0) -> bool:
	if home == 0:
		home = _home_of(who)
		if home > 0 and (world.neighbours.homes[home].leaving or world.neighbours.company.busy(home) or world.neighbours.homes[home].phase in ["rowing", "arriving", "sleep", "", "to_boat", "rowing_home"]):
			return false
		if home == 0 and _taken().has(who):
			return false
	_serial += 1
	var v := {"id": _serial, "shop": p.id, "who": who, "home": home, "phase": "", "plan": {}, "way": {}, "slip": slip, "asked": slip > 0, "back": slip > 0, "got": "", "at": 0.0, "kind": kind,
		"t": 0.0, "wait": 0.0, "front": false, "spot": -1, "layout": world.neighbours._layout, "boat": 0}
	if home > 0:
		v.plan = world.neighbours.homes[home].plan
		visits[v.id] = v
		if not _walk_up(v, p, NeighbourPose.read(v.plan).at):
			visits.erase(v.id)
			return false
		return true
	var way := _pick_way(p)
	if way.is_empty():
		return false
	v.way = way
	visits[v.id] = v
	if way.kind == "foot":
		if not _walk_up(v, p, way.land):
			visits.erase(v.id)
			return false
		return true
	_go(v, "rowing", CafeGuests._row(way.sea, way.dock))
	return true


## Somebody who is already ashore, a guest on the way out of the restaurant: from here on they're one of ours.
func take_over(who: String, way: Dictionary, at: Vector3, p: Base.Piece, kind: String) -> bool:
	_serial += 1
	var v := {"id": _serial, "shop": p.id, "who": who, "home": 0, "phase": "", "plan": NeighbourPose.still(at, NeighbourPose.WAIT), "way": way, "slip": 0, "asked": false, "back": false, "got": "", "at": 0.0, "kind": kind,
		"t": 0.0, "wait": 0.0, "front": false, "spot": -1, "layout": world.neighbours._layout, "boat": 0}
	visits[v.id] = v
	if not _walk_up(v, p, at):
		visits.erase(v.id)
		return false
	return true


## A free place to tie up, best one that no guest of an open restaurant near by would use. Of those the restaurant
## keeps two, as long as it has seats for more guests.
func _pick_way(p: Base.Piece) -> Dictionary:
	var cafe := world.cafe
	var able := _ways(p).filter(func(w: Dictionary) -> bool: return w.kind == "foot" or cafe.guests._berth_free(w.dock) and not world.crumpet.blocks(w.dock, w.sea))
	if able.is_empty():
		return {}
	var theirs: Array = []
	var keep := 0
	for id: int in cafe.places:
		var site := cafe.site(id) if id > 0 and cafe.places[id].open else null
		if site == null or site.places.is_empty() or site.sign_piece.pos.distance_to(p.pos) > 90.0:
			continue
		keep = maxi(keep, mini(2, cafe.at_once(id, site) - cafe.guests._here(id)))
		theirs.append_array(cafe.ways.of(site, world.base.pieces[site.places[0].seat], site.layout))
	var ours := able.filter(func(w: Dictionary) -> bool: return w.kind == "foot" or not theirs.any(func(o: Dictionary) -> bool: return o.dock.distance_squared_to(w.dock) < 3.7 ** 2))
	if not ours.is_empty():
		return ours[_rng.randi() % mini(ours.size(), 4)]
	return able[_rng.randi() % able.size()] if able.size() > keep else {}


# ------------------------------------------------------------------ one of them, step by step

static func public(v: Dictionary) -> Dictionary:
	var row := {}
	for key: String in ["id", "shop", "who", "home", "phase", "plan", "slip", "asked", "got", "at", "kind"]:
		row[key] = v[key]
	return row


func _go(v: Dictionary, phase: String, plan := {}) -> void:
	v.phase = phase
	v.t = 0.0
	if not plan.is_empty():
		if v.way.get("kind", "foot") != "foot" and phase != "rowing" and phase != "out":
			plan["moored"] = v.way.dock
		v.plan = plan
		if int(v.home) > 0:
			world.neighbours._set_plan(v.home, plan)
	_visit.rpc(v.id, public(v))


func _drop(v: Dictionary) -> void:
	visits.erase(v.id)
	_visit.rpc(v.id, {})
	if int(v.home) > 0:
		world.neighbours.company.send_home(v.home)


func at_of(v: Dictionary) -> Vector3:
	return NeighbourPose.read(v.plan).at


func head_of(v: Dictionary) -> Vector3:
	return at_of(v) + Vector3.UP * 0.95


func slip_of(v: Dictionary) -> Dictionary:
	var p: Base.Piece = world.base.pieces.get(v.shop)
	for s: Dictionary in PrintShopData.slips(p) if p != null and int(v.slip) > 0 else []:
		if int(s.id) == int(v.slip):
			return s
	return {}


func _front_free(p: Base.Piece) -> bool:
	return world.claw.front_free(p) and not visits.values().any(func(v: Dictionary) -> bool: return v.shop == p.id and v.front)


## Do they have something to do at the counter right now?
func _has_turn(v: Dictionary, p: Base.Piece) -> bool:
	match String(v.kind):
		"big": return PrintShopData.big_full(p)
		"order": return not v.asked or PrintShopData.find(p, slip_of(v)) >= 0
	return true


## To the front when it's free and there's something to do there, else somewhere near by.
func _walk_up(v: Dictionary, p: Base.Piece, from: Vector3) -> bool:
	var s := _shop(p)
	var swim: bool = v.phase == "rowing" and v.way.get("kind", "") == "swim"
	if _has_turn(v, p) and _front_free(p):
		var trail := world.neighbours.walk.route(from, s.front)
		if not trail.is_empty():
			v.front = true
			v.spot = -1
			_go(v, "walking", _trail(v, trail, p.pos - s.front, swim))
			return true
	var spot := _free_spot(v, s)
	if spot < 0:
		return false
	var trail := world.neighbours.walk.route(from, s.spots[spot])
	if trail.is_empty():
		return false
	v.front = false
	v.spot = spot
	_go(v, "walking", _trail(v, trail, p.pos - s.spots[spot], swim))
	return true


func _trail(v: Dictionary, trail: Dictionary, face: Vector3, swim: bool) -> Dictionary:
	if not swim:
		return NeighbourPose.make(trail, NeighbourPose.WAIT, 0, face)
	return world.cafe.guests._with_way(v, trail, NeighbourPose.WAIT, 0, face)


func _free_spot(v: Dictionary, s: Dictionary) -> int:
	for i in s.spots.size():
		var at: Vector3 = s.spots[i]
		if not visits.values().any(func(o: Dictionary) -> bool: return o.id != v.id and int(o.spot) == i) \
			and not world.players.values().any(func(who: Player) -> bool: return world.isles.player_pos(who).distance_squared_to(at) < 0.5) \
			and not world.neighbours.homes.keys().any(func(home: int) -> bool: return home != int(v.home) and NeighbourPose.read(world.neighbours.homes[home].plan).at.distance_squared_to(at) < 0.8):
			return i
	return -1


func _step(v: Dictionary, p: Base.Piece, delta: float) -> void:
	v.t = float(v.t) + delta
	var at := at_of(v)
	var done := NeighbourPose.finished(v.plan)
	if int(v.home) == 0 and not v.plan.doors.is_empty():
		world.neighbours._plan_doors(v.plan, at)
	if int(v.home) > 0 and not world.neighbours.homes.has(v.home):
		_drop(v)
		return
	if v.phase == "out":
		if done:
			_drop(v)
		return
	if v.phase == "going":
		_walk_off(v, at, done, delta)
		return
	if p == null:
		if v.phase != "rowing" and String(v.got).is_empty():
			_says.rpc(v.id, PrintShopData.pick(PrintWords.GONE, v.id))
		_leave(v, at)
		return
	if v.layout != world.neighbours._layout and v.phase != "rowing":      # somebody built near by: look for the way again
		v.layout = world.neighbours._layout
		if v.phase == "walking" and not done and v.way.get("kind", "") != "swim":
			v.front = false
			if not _walk_up(v, p, at):
				_leave(v, at)
			return
	if Clock.part() > PrintShopData.SHUT and v.phase in ["walking", "waiting", "asking", "looking"]:
		_says.rpc(v.id, PrintShopData.pick(PrintWords.EVENING, v.id))
		_later(v, p, at)
		return
	match String(v.phase):
		"rowing":
			if done and not _walk_up(v, p, v.way.land):
				_leave(v, at)
		"walking":
			if done:
				_arrived(v, p)
		"waiting":
			_wait_a_bit(v, p, at, delta)
		"asking":
			if v.t > 2.4:
				_step_back(v, p, at)
		"looking":
			if v.t > 2.6:
				_buy(v, p, at)
		"taking":
			if v.t > 1.1:
				_take(v, p, at)
		"playing":
			world.claw.step(v, p, at)
		"holding":
			if v.t > 5.2:
				_leave(v, at)


func _arrived(v: Dictionary, p: Base.Piece) -> void:
	if not v.front:
		if v.back:
			v.back = false
			_says.rpc(v.id, PrintShopData.pick(PrintWords.BACK, v.id))
		_go(v, "waiting")
		return
	match String(v.kind):
		"big":
			_says.rpc(v.id, PrintShopData.pick(PrintWords.FETCH, v.id))
			_go(v, "taking")
		"look":
			_says.rpc(v.id, PrintShopData.pick(PrintWords.LOOKING, v.id))
			_go(v, "looking")
		"claw":
			world.claw.arrived(v, p)
		_:
			if v.asked:
				_says.rpc(v.id, PrintShopData.pick(PrintWords.THERE, v.id))
				_go(v, "taking")
			else:
				_ask_for(v, p)


## They say what they'd like, and it's written down.
func _ask_for(v: Dictionary, p: Base.Piece) -> void:
	var slip := wish(p, v.who)
	if slip.is_empty() or PrintShopData.slips(p).size() >= PrintShopData.most_slips():
		_leave(v, at_of(v))
		return
	p.data["slips"] = PrintShopData.slips(p) + [slip]
	v.slip = slip.id
	v.asked = true
	world.base._tell(p)
	_says.rpc(v.id, PrintWords.ask(slip))
	_go(v, "asking")


## What they'd like: only what a printer in this world can make, in colours of flowers that can be had.
func wish(p: Base.Piece, who: String) -> Dictionary:
	var best := PrintLink.best(world)
	var made := BrassData.able(world)
	if best == 0 and made.is_empty():
		return {}
	var n := int(p.data.get("asked", 0)) + 1
	p.data["asked"] = n
	var weights: Array[float] = []
	var able: Array = PrintData.MODELS.keys().filter(func(m: String) -> bool: return best > 0 and int(PrintData.MODELS[m].big) <= int(PrintData.LEVELS[best].most))
	var sum := 0.0
	for m: String in able:
		var w: float = PrintShopData.LIKES[int(PrintData.MODELS[m].big)]
		for s: Dictionary in PrintShopData.slips(p):
			w *= 0.25 if s.model == m else 1.0
		weights.append(w)
		sum += w
	var each := PrintShopData.MADE_LIKES * sum if sum > 0.0 else 1.0
	for m: String in made:                       # things of wood and brass are a part of what people think of
		var w := each
		for s: Dictionary in PrintShopData.slips(p):
			w *= 0.25 if s.model == m else 1.0
		weights.append(w)
		sum += w
	able.append_array(made)
	var model: String = able[-1]
	var roll := _rng.randf() * sum
	for i in able.size():
		roll -= weights[i]
		if roll <= 0.0:
			model = able[i]
			break
	return {"id": n, "who": who, "model": model, "colors": _made_colors(model, n) if BrassData.THINGS.has(model) else _colors(best, n), "day": Clock.day(), "back": 0.0}


## Brass stays brass, wood is often as it is.
func _made_colors(model: String, n: int) -> Array:
	var able := flowers(n)
	return [PrintData.PLAIN] if BrassData.metal(model) or _rng.randf() < 0.4 else [able[_rng.randi() % able.size()]]


func _colors(best: int, n: int) -> Array:
	var able := flowers(n)
	if n <= PrintShopData.EASY and n % 2 == 1 or _rng.randf() < 0.3:
		return [PrintData.PLAIN]
	var one: String = able[_rng.randi() % able.size()]
	if int(PrintData.LEVELS[best].colors) > 1 and _rng.randf() < 0.45:
		var two: String = ([PrintData.PLAIN] + able)[_rng.randi() % (able.size() + 1)]
		return [one, two] if one != two else [one]
	return [one]


## Flowers anybody can pick on the islands, and later the ones somebody here has grown.
func flowers(n := 99) -> Array:
	var out: Array = PrintShopData.WILD.duplicate()
	if n <= PrintShopData.EASY:
		return out
	for flower: String in PrintData.COLORS:
		if flower != PrintData.PLAIN and not flower in out and _met(flower):
			out.append(flower)
	return out


func _met(flower: String) -> bool:
	for p: Base.Piece in world.base.pieces.values():
		if p.data.get("items") is Dictionary and p.data.items.has(flower):
			return true
		for plot: Variant in p.data.get("plots", []) if p.data.get("plots") is Array else []:
			if plot is Dictionary and plot.get("crop", "") == flower:
				return true
	return world.players.values().any(func(who: Player) -> bool: return who.held_item == flower)


## From the counter to somewhere near by, so the next one has a turn. What lies there already they take at once.
func _step_back(v: Dictionary, p: Base.Piece, at: Vector3) -> void:
	if _has_turn(v, p):
		_go(v, "taking")
		return
	v.front = false
	var s := _shop(p)
	var spot := _free_spot(v, s)
	var trail := world.neighbours.walk.route(at, s.spots[spot]) if spot >= 0 else {}
	if trail.is_empty():
		_says.rpc(v.id, PrintShopData.pick(PrintWords.LATER, v.id))
		_later(v, p, at)
		return
	v.spot = spot
	_go(v, "walking", NeighbourPose.make(trail, NeighbourPose.WAIT, 0, p.pos - s.spots[spot]))


func _wait_a_bit(v: Dictionary, p: Base.Piece, at: Vector3, delta: float) -> void:
	if v.kind == "order" and v.asked and slip_of(v).is_empty():
		_leave(v, at)                          # somebody took their slip down
		return
	if _has_turn(v, p) and _front_free(p) and v.t > 0.6:
		if _walk_up(v, p, at) and v.front:
			return
	v.wait = float(v.wait) + delta
	if v.wait > PrintShopData.PATIENT:
		_says.rpc(v.id, PrintShopData.pick(PrintWords.LATER, v.id))
		_later(v, p, at)


## They go, and come by again. Nobody is cross.
func _later(v: Dictionary, p: Base.Piece, at: Vector3) -> void:
	var slip := slip_of(v)
	if not slip.is_empty():
		slip.back = Clock.now + _rng.randf_range(PrintShopData.BACK.x, PrintShopData.BACK.y)
		world.base._tell(p)
	_leave(v, at)


func _leave(v: Dictionary, at: Vector3) -> void:
	v.front = false
	v.spot = -1
	if int(v.home) > 0:
		if not String(v.got).is_empty() and v.phase == "holding":
			_go(v, "going", NeighbourPose.still(at, NeighbourPose.WAIT, 0, NeighbourPose.read(v.plan).face))      # one more look at it
			return
		_drop(v)
		return
	if v.phase == "rowing":
		_go(v, "out", CafeGuests._row(at, v.way.sea))
		return
	_go(v, "going", _way_out(v, at))


func _way_out(v: Dictionary, at: Vector3) -> Dictionary:
	var trail := world.neighbours.walk.route(at, v.way.land)
	v["stuck"] = trail.is_empty() and at.distance_to(v.way.land) > 0.5
	if v.stuck:
		return NeighbourPose.still(at, NeighbourPose.WAIT, 0, NeighbourPose.read(v.plan).face)
	if trail.is_empty():
		trail = {"points": PackedVector3Array([at, v.way.land]), "doors": {}}
	if v.way.kind == "swim":
		return world.cafe.guests._with_way(v, trail, NeighbourPose.WAIT, 0, Vector3.BACK, true)
	return NeighbourPose.make(trail, NeighbourPose.WAIT, 0, Vector3.BACK)


func _walk_off(v: Dictionary, at: Vector3, done: bool, delta: float) -> void:
	if int(v.home) > 0:
		if v.t > 2.0:
			_drop(v)
		return
	if v.get("stuck", false):                  # walled in: they look again now and then
		v["shut_in"] = float(v.get("shut_in", 0.0)) + delta
		if v.t > 3.0:
			_go(v, "going", _way_out(v, at))
		if float(v.get("shut_in", 0.0)) > 90.0:
			_drop(v)
	elif v.layout != world.neighbours._layout and not done:
		v.layout = world.neighbours._layout
		if v.way.kind != "swim":
			_go(v, "going", _way_out(v, at))
	elif done and v.way.kind == "foot":
		_drop(v)
	elif done:
		_go(v, "out", CafeGuests._row(v.way.dock, v.way.sea))


# ------------------------------------------------------------------ taking and paying

func _take(v: Dictionary, p: Base.Piece, at: Vector3) -> void:
	if v.kind == "big":
		_fetch(v, p, at)
		return
	var slip := slip_of(v)
	var i := PrintShopData.find(p, slip)
	if i < 0:                                   # somebody took it out again
		v.front = false
		_step_back(v, p, at)
		return
	var row: Dictionary = PrintShopData.shelf(p)[i]
	p.data.shelf[i] = {}
	_sell(v, p, row, PrintShopData.price(row.item), 0, "")


func _buy(v: Dictionary, p: Base.Piece, at: Vector3) -> void:
	var able := _spare(p)
	if able.is_empty():
		_says.rpc(v.id, PrintShopData.pick(PrintWords.NOTHING, v.id))
		_leave(v, at)
		return
	var i: int = able[_rng.randi() % able.size()]
	var row: Dictionary = p.data.shelf[i]
	p.data.shelf[i] = {}
	_sell(v, p, row, maxi(1, roundi(PrintShopData.price(row.item) * PrintShopData.PASSER)), 0, "")


## It's theirs: the money goes to whoever's print it is, a tip to whoever put it in their paws.
func _sell(v: Dictionary, p: Base.Piece, row: Dictionary, price: int, tip: int, server: String) -> void:
	p.data["slips"] = PrintShopData.slips(p).filter(func(s: Dictionary) -> bool: return int(s.id) != int(v.slip))
	v.got = row.item
	v.at = Clock.now
	v.asked = true
	_owe(p, row.get("by", ""), price)
	_owe(p, server, tip)
	_count(p, 1, price + tip)
	world.base._tell(p)
	_says.rpc(v.id, PrintWords.happy(row.item, v.id) if v.kind != "look" or int(v.id) % 2 else PrintShopData.pick(PrintWords.BUYS, v.id))
	_go(v, "holding", _to_show(v, p))
	_sold.rpc(v.id, row.item)
	_pay_out()


## From the front two steps back with it, so it can be seen, and the next one has a turn.
func _to_show(v: Dictionary, p: Base.Piece) -> Dictionary:
	var to: Vector3 = _shop(p).back
	if not v.front or not to.is_finite():
		return {}
	var trail := world.neighbours.walk.route(at_of(v), to)
	if trail.is_empty():
		return {}
	v.front = false
	return NeighbourPose.make(trail, NeighbourPose.WAIT, 0, p.pos - to)


func _fetch(v: Dictionary, p: Base.Piece, at: Vector3) -> void:
	var b := PrintShopData.big(p)
	if not PrintShopData.big_full(p):
		_leave(v, at)
		return
	var sum := 0
	for row: Dictionary in b.got:
		var price := roundi(PrintShopData.price(row.item) * PrintShopData.BIG_MORE)
		sum += price
		_owe(p, row.by, price)
	_count(p, b.got.size(), sum)
	v.got = b.got[0].item
	v.at = Clock.now
	p.data.erase("big")
	p.data["big_at"] = Clock.now / Clock.DAY + _rng.randf_range(PrintShopData.BIG_GAP.x, PrintShopData.BIG_GAP.y)
	world.base._tell(p)
	_says.rpc(v.id, PrintShopData.pick(PrintWords.FETCHED, v.id))
	_go(v, "holding", _to_show(v, p))
	_sold.rpc(v.id, v.got)
	_news.rpc("The big order is on its way: $%d" % sum, p.pos)
	_pay_out()


func _owe(p: Base.Piece, key: String, sum: int) -> void:
	if key.is_empty():
		key = p.data.get("owner", "")
	if sum > 0 and not key.is_empty():
		world.cafe.earned[key] = int(world.cafe.earned.get(key, 0)) + sum


func _count(p: Base.Piece, n: int, sum: int) -> void:
	_mind_day(p)
	p.data["sold"] = int(p.data.get("sold", 0)) + n
	p.data.today.n = int(p.data.today.n) + n
	p.data.today.sum = int(p.data.today.sum) + sum


## Totals the players' packs know too, so nothing is paid twice. Who is away has it when they come back.
func _pay_out() -> void:
	for peer: int in world.players:
		if world.cafe.earned.has(Cafe.key_of(peer)):
			world.cafe.pay_out(peer, "from the print shop")


# ------------------------------------------------------------------ big orders

func _letters(p: Base.Piece) -> void:
	var best := PrintLink.best(world)
	var made := BrassData.able(world)
	if best < 2 and made.is_empty() or not PrintShopData.big(p).is_empty() or not open_now() or not world.cafe.rider_near(p.pos, PrintShopData.NEAR):
		return
	var today := Clock.now / Clock.DAY
	if not p.data.has("big_at") or float(p.data.big_at) > today + PrintShopData.BIG_GAP.y + 0.5:
		p.data["big_at"] = today + 0.2
		return
	if today < float(p.data.big_at):
		return
	var able: Array = range(PrintWords.letters().size()).filter(func(i: int) -> bool: return (int(PrintWords.letters()[i].from) <= best if not PrintWords.letters()[i].has("at") else PrintWords.letters()[i].model in made) and i != int(p.data.get("big_last", -1)))
	write_big(p, able[_rng.randi() % able.size()])


func write_big(p: Base.Piece, i: int) -> void:
	var row: Dictionary = PrintWords.letters()[i]
	p.data["big_last"] = i
	p.data["big"] = {"id": i + 1, "line": i, "who": _somebody(p, _shop(p)), "model": row.model, "colors": row.colors.duplicate(), "n": row.n, "got": [], "day": Clock.day()}
	if String(p.data.big.who).is_empty():
		p.data.big.who = "pip"
	world.base._tell(p)
	_news.rpc("A letter at the print shop: %s" % PrintShopData.big_words(p.data.big), p.pos)


# ------------------------------------------------------------------ things that change hands

func _by(who: Player, at: Vector3, reach := PrintShopData.REACH) -> bool:
	return (world.isles.player_pos(who) + Vector3.UP * Player.EYE).distance_to(at) < reach + (0.0 if who.local else 0.4)


## The kitchen's receipts ask here for our lanes: is the player close enough?
func near(peer: int, p: Base.Piece, lane: String, spot: int) -> bool:
	if lane == ClawData.LANE:
		return world.claw.near(peer, p)
	var who: Player = world.players.get(peer)
	if who == null or p == null or p.kind != PrintData.COUNTER or who.sitting or who.frozen or who.asleep or who.swimming:
		return false
	if lane == "pr_give":
		return visits.has(spot) and int(visits[spot].shop) == p.id and _by(who, head_of(visits[spot]), 5.0)
	return _by(who, p.pos + Vector3.UP)


func apply(peer: int, p: Base.Piece, action: String, lane: String, item: String, spot: int, reply: Dictionary) -> String:
	var key := Cafe.key_of(peer)
	if key.is_empty() or not PrintData.is_one(item):
		return "Only prints and things made by hand go here"
	PrintLooks.learn(item)
	if action == "serve" and world.players[peer].held_item != item:
		return "Hold it in your paws"
	if lane == ClawData.LANE:
		return world.claw.put(peer, p, action, item, reply)
	if action != "serve" and (action != "take" or lane != "pr_shelf"):
		return "Try the shelf"
	if not p.data.has("owner"):
		p.data["owner"] = key
	if action == "take":
		if spot < 0 or spot >= PrintShopData.SHELF or PrintShopData.shelf(p)[spot].get("item", "") != item:
			return "Somebody took that one"
		var row: Dictionary = p.data.shelf[spot]
		p.data.shelf[spot] = {}
		_carry(key, row)
		reply.give = item
		reply.hold = true
		return ""
	match lane:
		"pr_shelf":
			var why := put(p, item, "", spot)
			if why.is_empty():
				var row := _was_carrying(key, item)
				var at := PrintShopData.shelf(p).find_custom(func(r: Dictionary) -> bool: return r.get("item", "") == item and r.by == "")
				p.data.shelf[at].by = row.get("by", key)
				p.data.shelf[at]["name"] = row.get("name", Net.name_of(peer).left(16))
				reply.served = true
			return why
		"pr_box":
			var why := into_box(p, item, "")
			if why.is_empty():
				p.data.big.got[-1].by = _was_carrying(key, item).get("by", key)
				reply.served = true
			return why
		"pr_give":
			return _give(p, key, item, visits[spot], reply)
	return "Try the shelf"


## Host: a finished print on the shelf. by: whose it is.
func put(p: Base.Piece, item: String, by: String, spot := -1) -> String:
	if not PrintData.is_one(item):
		return "Only prints and things made by hand go on the shelf"
	var list := PrintShopData.shelf(p)
	var at := spot if spot >= 0 and spot < list.size() and list[spot].is_empty() else PrintShopData.free_place(p)
	if at < 0:
		return "The shelf is full"
	PrintLooks.learn(item)
	list[at] = {"item": item, "by": by, "name": ""}
	p.data["shelf"] = list
	return ""


## Host: a print in the box of the big order.
func into_box(p: Base.Piece, item: String, by: String) -> String:
	var b := PrintShopData.big(p)
	if b.is_empty():
		return "There's no big order now"
	if b.got.size() >= int(b.n):
		return "The box is full"
	if not PrintShopData.fits(item, b):
		return "The box is for %s" % PrintShopData.big_words(b)
	b.got.append({"item": item, "by": by, "name": ""})
	if b.got.size() >= int(b.n):
		_news.rpc("The box is full. Somebody comes for it", p.pos)
	return ""


func _give(p: Base.Piece, key: String, item: String, v: Dictionary, reply: Dictionary) -> String:
	var slip := slip_of(v)
	if slip.is_empty() or not String(v.got).is_empty() or v.phase in ["rowing", "going", "out", "holding"]:
		return "They have what they came for"
	if not PrintShopData.fits(item, slip):
		_says.rpc(v.id, PrintWords.not_that(item, slip, v.id))
		return "%s asked for %s" % [CafePeople.name_of(v.who), PrintData.words(slip.model, slip.colors)]
	var row := _was_carrying(key, item)
	reply.served = true
	var price := PrintShopData.price(item)
	var tip := ceili(price * float(PrintShopData.TIPS[int(PrintData.read(item).stars)]))
	if v.phase == "walking" and not NeighbourPose.finished(v.plan):
		var pose := NeighbourPose.read(v.plan)
		v.plan = NeighbourPose.still(pose.at, NeighbourPose.WAIT, 0, pose.face)
		if v.way.get("kind", "foot") != "foot":
			v.plan["moored"] = v.way.dock
		if int(v.home) > 0:
			world.neighbours._set_plan(v.home, v.plan)
	_sell(v, p, {"item": item, "by": row.get("by", key)}, price, tip, key)
	return ""


func _carry(key: String, row: Dictionary) -> void:
	var list: Array = _carried.get_or_add(key, [])
	list.append(row)
	while list.size() > CARRY_KEPT:
		list.pop_front()


func _was_carrying(key: String, item: String) -> Dictionary:
	var list: Array = _carried.get(key, [])
	for i in list.size():
		if list[i].item == item:
			return list.pop_at(i)
	return {}


# ------------------------------------------------------------------ asking the host

func ask(what: String, id: int) -> void:
	_ask.rpc_id(1, what, id)


@rpc("any_peer", "reliable", "call_local")
func _ask(what: String, id: int) -> void:
	if not multiplayer.is_server() or not Net.active or what.length() > 8:
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	var frame := Engine.get_physics_frames()
	if who == null or who.frozen or who.asleep or Cafe.key_of(peer).is_empty() or frame < int(_asked.get(peer, -100)) + ASK_FRAMES:
		return
	_asked[peer] = frame
	var why := _answer(who, what, id)
	if not why.is_empty():
		world.base._refund.rpc_id(peer, {}, why)


func _answer(who: Player, what: String, id: int) -> String:
	if what == "hello":
		if visits.has(id) and _by(who, head_of(visits[id]), 5.4) and visits[id].phase in ["waiting", "walking", "asking", "looking"]:
			var slip := slip_of(visits[id])
			var n := int(id) + int(Clock.now / 5.0)
			_says.rpc(id, PrintWords.ask(slip) if not slip.is_empty() and n % 2 == 0 else PrintShopData.pick(PrintWords.HELLO, n))
		return ""
	var p := counter()
	if p == null or not _by(who, p.pos + Vector3.UP):
		return "Come closer to the counter"
	match what:
		"drop":
			p.data["slips"] = PrintShopData.slips(p).filter(func(s: Dictionary) -> bool: return int(s.id) != id)
		"no_big":
			var b := PrintShopData.big(p)
			if b.is_empty() or int(b.id) != id:
				return ""
			for row: Dictionary in b.got:           # what's in the box already goes back on the shelf, or to whoever says so
				if not put(p, row.item, row.by).is_empty():
					world.base._give.rpc_id(who.id, {row.item: 1})
			p.data.erase("big")
			p.data["big_at"] = Clock.now / Clock.DAY + _rng.randf_range(PrintShopData.BIG_GAP.x, PrintShopData.BIG_GAP.y)
			for v: Dictionary in visits.values():
				if v.kind == "big" and v.phase != "out":
					_leave(v, at_of(v))
		_:
			return ""
	world.base._tell(p)
	return ""


# ------------------------------------------------------------------ what everybody hears

@rpc("authority", "reliable", "call_local")
func _visit(id: int, row: Dictionary) -> void:
	if not world.hosting:
		if row.is_empty():
			visits.erase(id)
		else:
			visits[id] = row
	view.changed(id, row)


@rpc("authority", "reliable", "call_local")
func _says(id: int, words: String) -> void:
	view.says(id, words)


@rpc("authority", "unreliable", "call_local")
func _sold(id: int, item: String) -> void:
	view.sold(id, item)


@rpc("authority", "reliable", "call_local")
func _news(words: String, at: Vector3) -> void:
	view.news(words, at)
