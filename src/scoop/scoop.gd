class_name Scoop
extends Node3D
## The ice cream and juice counter. What's in one is written in its piece, so it's saved and sent
## with the base. The host decides everything: who squeezes, who gets the last scoop, who comes out
## of the sea and what they pay. Guests see plans with times on the shared clock, as with the
## restaurant's, so nothing is sent while a swimmer walks.
##
##   swimmers  id -> {id, bar, who, phase, plan, want, got, at, spot}     phase: coming, queue, going
##
## No sign, no seats, no opening hours to set: they come as long as somebody looks after the counter.

const STEP := 0.25
const REACH := 4.3
const ASK_FRAMES := 6
const HELPED := 90.0                # seconds a paw at the counter counts for the coins

var world: World
var hands := ScoopHands.new()
var view := ScoopView.new()
var swimmers := {}

var _ways := {}                     # piece id -> ScoopWay
var _bars := {}                     # piece id -> what the host knows of it: {touched, wait, helped, recent}
var _tick := 0.0
var _serial := 0
var _asked := {}                    # peer -> physics frame of their last request
var _treated := {}                  # "who key" -> day a neighbour or islander had one from this player
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Scoop"


func _ready() -> void:
	hands.scoop = self
	view.scoop = self
	view.name = "View"
	add_child(view)
	Net.left.connect(func(peer: int, _who: String) -> void: _asked.erase(peer))


func reset() -> void:
	swimmers.clear()
	_ways.clear()
	_bars.clear()
	_asked.clear()
	_treated.clear()
	_rng.randomize()
	view.reset()


func send_to(peer: int) -> void:
	for id: int in swimmers:
		_swimmer.rpc_id(peer, id, public(swimmers[id]))


# ------------------------------------------------------------------ counters

func bars() -> Array:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(ScoopData.BAR, [])


## Where swimmers get out and queue for this counter, looked at again after something was built.
func way(p: Base.Piece) -> ScoopWay:
	var w: ScoopWay = _ways.get(p.id)
	if w == null:
		w = ScoopWay.new()
		w.world = world
		_ways[p.id] = w
	# A look round takes some milliseconds. With somebody building away nearby, twice a second will do.
	if Time.get_ticks_msec() > w.looked + 500 and (w.layout != world.neighbours._layout or w.lies != w.what_lies_near(p.pos)) or w.layout < 0:
		w.look(p)
		w.layout = world.neighbours._layout
		w.lies = w.what_lies_near(p.pos)
		w.looked = Time.get_ticks_msec()
	return w


## Where swimmers pop up over the edge no boat ties up.
func pops_up_at(dock: Vector3) -> bool:
	for w: ScoopWay in _ways.values():
		if w.hop.is_finite() and Vector2(dock.x - w.hop.x, dock.z - w.hop.z).length() < 3.2:
			return true
	return false


func _bar(id: int) -> Dictionary:
	return _bars.get_or_add(id, {"touched": -9999.0, "wait": 2.0, "helped": {}, "recent": [], "group": 0})


## In winter they'd like it warm.
static func cold_out() -> bool:
	return Seasons.now() == Seasons.WINTER


static func open_now() -> bool:
	return Clock.part() > ScoopData.FIRST and Clock.part() < ScoopData.LAST


## Seconds between two swimmers right now.
func gap() -> float:
	var g := ScoopData.GAP * float(ScoopData.SEASON[Seasons.now()])
	if world.weather.is_raining():
		g *= ScoopData.RAIN
	if Clock.part() > 0.22 and Clock.part() < 0.48:
		g *= ScoopData.NOON
	if Seasons.festival_now() == Seasons.SUMMER:
		g *= ScoopData.FEAST
	return g


func queue_of(id: int) -> Array:
	var list: Array = swimmers.values().filter(func(v: Dictionary) -> bool: return v.bar == id and v.phase in ["coming", "queue"])
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
	return list


# ------------------------------------------------------------------ the host's slow tick

func _physics_process(delta: float) -> void:
	if not Net.active or not world.hosting:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = STEP
	var up := {}
	for p: Base.Piece in bars():
		up[p.id] = true
		_invite(p)
	for id: int in _bars.keys():
		if not up.has(id):
			_bars.erase(id)
			_ways.erase(id)
	for v: Dictionary in swimmers.values():
		_step(v, up.has(v.bar))


func _somebody_near(at: Vector3) -> bool:
	return world.players.values().any(func(p: Player) -> bool: return not p.asleep and world.isles.player_pos(p).distance_to(at) < ScoopData.NEAR)


func _invite(p: Base.Piece) -> void:
	var bar := _bar(p.id)
	bar.wait = float(bar.wait) - STEP
	if bar.wait > 0.0:
		return
	bar.wait = 1.0
	if not open_now() or ScoopData.empty(p) or Clock.now - float(bar.touched) > ScoopData.TENDED or Clock.now < float(bar.touched) or not _somebody_near(p.pos):
		return
	var w := way(p)
	if not w.why.is_empty():
		return
	var line := queue_of(p.id).size()
	if line >= w.spots.size() or swimmers.size() >= ScoopData.WORLD_MOST:
		return
	if _set_out(p, w, line):
		# Often somebody has a friend or two along, right behind.
		if int(bar.group) > 0:
			bar.group = int(bar.group) - 1
		elif not bar.get("grouped", false) and _rng.randf() < ScoopData.FRIENDS:
			bar.group = 1 if _rng.randf() < 0.65 else 2
			bar["grouped"] = true
		if int(bar.group) > 0:
			bar.wait = 1.7
		else:
			bar.wait = gap() * _rng.randf_range(0.7, 1.3) * (1.45 if bar.get("grouped", false) else 1.0)
			bar["grouped"] = false


func _set_out(p: Base.Piece, w: ScoopWay, i: int) -> bool:
	var bar := _bar(p.id)
	var who := _somebody(bar)
	if who.is_empty():
		return false
	var wide := _rng.randf_range(-1.1, 1.1)
	var trail := w.way_in(i, wide)
	if trail.is_empty():
		return false
	_serial += 1
	var v := {"id": _serial, "bar": p.id, "who": who, "phase": "coming", "plan": {}, "want": "", "got": "", "at": 0.0, "spot": i, "wide": wide, "t": 0.0, "wait": 0.0, "said": 0.0}
	swimmers[v.id] = v
	v["came"] = _plan(trail, w.heads[i])
	_go(v, "coming", v.came)
	return true


func _somebody(bar: Dictionary) -> String:
	var here := {}
	for v: Dictionary in swimmers.values():
		here[v.who] = true
	for v: Dictionary in world.fair.crowd.swimmers.values():      # at the ferris wheel
		here[v.who] = true
	var able: Array = ScoopPeople.SWIMMERS.keys().filter(func(who: String) -> bool: return not here.has(who) and not who in bar.recent)
	if able.is_empty():
		return ""
	var who: String = able[_rng.randi() % able.size()]
	bar.recent.append(who)
	while bar.recent.size() > 4:
		bar.recent.pop_front()
	return who


static func _plan(trail: Dictionary, face: Vector3) -> Dictionary:
	return {"points": trail.points, "times": trail.times, "start": Clock.now / Clock.DAY, "day_seconds": Clock.DAY, "doors": {}, "job": NeighbourPose.WAIT, "target": 0,
		"face": face, "pace": ScoopWay.WALK, "wet": trail.get("wet", Vector2(-2, -1)), "hop": trail.get("hop", Vector2(-2, -1))}


func _go(v: Dictionary, phase: String, plan := {}) -> void:
	v.phase = phase
	v.t = 0.0
	if not plan.is_empty():
		v.plan = plan
	_publish(v)


static func public(v: Dictionary) -> Dictionary:
	var row := {}
	for key: String in ["id", "bar", "who", "phase", "plan", "want", "got", "at"]:
		row[key] = v[key]
	if v.has("corn"):
		row["corn"] = v.corn                     # a bag of popcorn: src/lively
	return row


func _publish(v: Dictionary) -> void:
	_swimmer.rpc(v.id, public(v))


func _drop(v: Dictionary) -> void:
	swimmers.erase(v.id)
	_swimmer.rpc(v.id, {})


func _step(v: Dictionary, there: bool) -> void:
	v.t = float(v.t) + STEP
	var done := NeighbourPose.finished(v.plan)
	if v.phase == "going":
		if done:
			_drop(v)
		return
	if not there:
		# Somebody took the counter away.
		if v.phase == "queue" or not in_water(v):
			_says.rpc(v.id, ScoopPeople.pick(ScoopPeople.GONE, v.id))
		_leave(v, null)
		return
	var p: Base.Piece = world.base.pieces[v.bar]
	var w := way(p)
	if w.spots.is_empty():
		_leave(v, w)
		return
	var place := queue_of(v.bar).find(v)
	if place >= w.spots.size():
		_leave(v, w)
		return
	match String(v.phase):
		"coming":
			if done:
				_go(v, "queue")
				v.wait = 0.0
				_choose(v, p)
		"queue":
			var at: Vector3 = NeighbourPose.read(v.plan).at
			if done and at.distance_to(w.spots[place]) > 0.12:
				# The one in front has gone, or the queue goes round something new now.
				var steps := w._walk(at, w.spots[place])
				v.spot = place
				if steps.is_empty():
					steps = PackedVector3Array([at, w.spots[place]])
				v.plan = _plan(w._timed(PackedVector3Array(), steps, false), w.heads[place])
				v.plan.wet = Vector2(-2, -1)
				_publish(v)
			v.wait = float(v.wait) + STEP
			_mind_order(v, p, w)


## They look at what's in the jar and the tubs and take the first thing they fancy.
func _choose(v: Dictionary, p: Base.Piece) -> void:
	var menu := ScoopData.menu(p, cold_out())
	if menu.is_empty():
		return
	var likes: String = ScoopPeople.SWIMMERS[v.who].likes
	var weights: Array[float] = []
	var sum := 0.0
	var asked := {}
	for o: Dictionary in queue_of(v.bar):
		asked[o.want] = int(asked.get(o.want, 0)) + 1
	for item: String in menu:
		var kind := ScoopData.kind_of(item)
		var parts := ScoopData.parts(item)
		var weight := 2.2 if kind != "cone" else (1.0 if parts.size() == 1 else 0.8)
		if kind == "cone" and parts.size() == 2 and parts[0] == parts[1]:
			weight = 0.4
		if likes in parts:
			weight *= 2.4
		if cold_out():
			weight *= 3.0 if kind == "warm" else 0.6
		weight /= 1.0 + 0.7 * int(asked.get(item, 0))
		weights.append(weight)
		sum += weight
	var pick := _rng.randf() * sum
	for i in menu.size():
		pick -= weights[i]
		if pick <= 0.0 or i == menu.size() - 1:
			v.want = menu[i]
			break
	v.at = Clock.now
	_publish(v)
	_says.rpc(v.id, ScoopPeople.order(v.want, v.id))


## Can the counter still make this, with what's in it and in somebody's paws?
func _can(p: Base.Piece, item: String) -> bool:
	if world.players.values().any(func(who: Player) -> bool: return ScoopData.same(who.held_item, item)):
		return true
	var parts := ScoopData.parts(item)
	if ScoopData.kind_of(item) != "cone":
		var pr := ScoopData.press(p)
		return pr.fruit == parts[0] and int(pr.whole) + int(pr.glasses) > 0
	return Array(parts).all(func(id: String) -> bool: return ScoopData.tubs(p).any(func(t: Dictionary) -> bool: return t.id == id and int(t.n) > 0))


func _mind_order(v: Dictionary, p: Base.Piece, w: ScoopWay) -> void:
	if String(v.want).is_empty():
		_choose(v, p)
		v["none"] = float(v.get("none", 0.0)) + STEP if String(v.want).is_empty() else 0.0
		if float(v.none) > 20.0:                 # somebody may be fetching more fruit
			_says.rpc(v.id, ScoopPeople.pick(ScoopPeople.NOTHING, v.id))
			_leave(v, w)
		return
	if not _can(p, v.want):
		# Somebody else had the last of it. They'd rather have something else than nothing.
		v["short"] = float(v.get("short", 0.0)) + STEP
		if float(v.short) > 6.0:
			v.short = 0.0
			v.want = ""
			_publish(v)
			return
	else:
		v["short"] = 0.0
	v.said = float(v.said) + STEP
	if float(v.wait) > ScoopData.PATIENT * Popcorn.patience(v) or not open_now() and float(v.wait) > 20.0:
		_says.rpc(v.id, ScoopPeople.pick(ScoopPeople.LATER, v.id))
		_leave(v, w)
	elif float(v.said) > 26.0 + float(int(v.id) % 5) * 3.0 and queue_of(v.bar).find(v) > 0:
		v.said = 0.0
		_says.rpc(v.id, ScoopPeople.pick(ScoopPeople.WAIT, v.id + int(v.wait)))


static func in_water(v: Dictionary) -> bool:
	var t := NeighbourPose.elapsed(v.plan)
	var wet: Vector2 = v.plan.get("wet", Vector2(-2, -1))
	return t >= wet.x and t <= wet.y


func _leave(v: Dictionary, w: ScoopWay) -> void:
	var at: Vector3 = NeighbourPose.read(v.plan).at
	v.want = ""
	if in_water(v) or w == null and v.phase == "coming" or w != null and not w.land.is_finite():
		# Still swimming: they turn round. With nothing left to find a way by, back as they came.
		_go(v, "going", _back(v))
		return
	if w == null:
		_go(v, "going", _back(v))
		return
	_go(v, "going", _plan(w.way_out(at, int(v.spot) if v.phase == "queue" else -1, float(v.wide) + 1.6 * w.side), Vector3.FORWARD))


## The way they came, the other way round.
func _back(v: Dictionary) -> Dictionary:
	var trail: Dictionary = v.get("came", v.plan)
	var points: PackedVector3Array = trail.points
	var times: PackedFloat32Array = trail.times
	var t := clampf(NeighbourPose.elapsed(v.plan), 0.0, times[-1]) if trail == v.plan else times[-1]
	var out := PackedVector3Array([NeighbourPose.read(v.plan).at])
	var when := PackedFloat32Array([0.0])
	for i in range(points.size() - 1, -1, -1):
		if times[i] < t - 0.01:
			out.append(points[i])
			when.append(t - times[i])
	var wet: Vector2 = trail.get("wet", Vector2(-2, -1))
	var hop: Vector2 = trail.get("hop", Vector2(-2, -1))
	return _plan({"points": out, "times": when, "wet": Vector2(maxf(0.0, t - wet.y), when[-1] + 1.0), "hop": Vector2(t - hop.y, t - hop.x) if hop.x >= 0.0 and t >= hop.y else Vector2(-2, -1)}, Vector3.FORWARD)


## Where a swimmer's head is, for looking at them.
func head_of(v: Dictionary) -> Vector3:
	return (NeighbourPose.read(v.plan).at as Vector3) + Vector3.UP * 0.95


# ------------------------------------------------------------------ things that change hands

func _by(who: Player, at: Vector3, reach := REACH) -> bool:
	return (world.isles.player_pos(who) + Vector3.UP * Player.EYE).distance_to(at) < reach + (0.0 if who.local else 0.4)


## The kitchen's receipts ask here for our lanes: is the player close enough?
func near(peer: int, p: Base.Piece, lane: String, spot: int) -> bool:
	var who: Player = world.players.get(peer)
	if who == null or p == null or who.sitting or who.frozen or who.asleep or who.swimming:
		return false
	match lane:
		"scoop":
			return p.kind == ScoopData.BAR and _by(who, p.pos + Vector3.UP)
		"swim":
			return swimmers.has(spot) and _by(who, head_of(swimmers[spot]), 5.0)
		"treat":
			var at := taker_at(spot)
			return at.is_finite() and _by(who, at + Vector3.UP * 0.8, 5.0)
	return false


## Where a neighbour (their home) or an islander (-1 and down) stands, INF when they can't be given anything.
func taker_at(spot: int) -> Vector3:
	if spot > 0:
		var home: Dictionary = world.neighbours.homes.get(spot, {})
		if home.is_empty() or home.leaving:
			return Vector3.INF
		var pose := NeighbourPose.read(home.plan)
		return NeighbourPose.rest_at(pose, world) if not pose.job in [NeighbourPose.SLEEP, NeighbourPose.BOAT, NeighbourPose.ARRIVE, NeighbourPose.LEAVE] else Vector3.INF
	var site: IsleSite = world.isles.sites.get(-1 - spot)
	if spot == 0 or site == null or site.actor == null or site.actor.dining:
		return Vector3.INF
	var day: Dictionary = site.actor.schedule(Clock.now)
	return day.at if day.job != 4 else Vector3.INF


func touched(peer: int, p: Base.Piece) -> void:
	var bar := _bar(p.id)
	var key := Cafe.key_of(peer)
	if Clock.now - float(bar.touched) > ScoopData.TENDED:
		bar.wait = 1.5                   # the first ones have seen you already
	bar.touched = Clock.now
	if not key.is_empty():
		bar.helped[key] = Clock.now


func apply(peer: int, p: Base.Piece, action: String, lane: String, item: String, spot: int, reply: Dictionary) -> String:
	match lane:
		"scoop":
			var why := _at_counter(p, action, item, spot, reply)
			if why.is_empty():
				touched(peer, p)
			return why
		"swim":
			return _serve(peer, p, action, item, spot, reply)
		"treat":
			return _treat(peer, action, item, spot, reply)
	return "Try the counter"


func _at_counter(p: Base.Piece, action: String, item: String, spot: int, reply: Dictionary) -> String:
	var pr := ScoopData.press(p).duplicate()
	var tubs := ScoopData.tubs(p).duplicate(true)
	if action == "serve" and spot == 0:
		var id := ScoopData.flavour(item)
		if not ScoopData.juicy(id):
			return "The press wants fruit"
		if pr.fruit != id and int(pr.whole) + int(pr.glasses) > 0:
			return "There's still %s in it" % ScoopData.word(pr.fruit)
		if int(pr.whole) >= ScoopData.WHOLE_MOST:
			return "The press is full"
		p.data["press"] = {"fruit": id, "whole": int(pr.whole) + 1, "glasses": int(pr.glasses)}
		return ""
	if action == "take" and spot == 0:
		if int(pr.glasses) <= 0 or item != "juice_" + str(pr.fruit):
			return "Somebody took the last glass"
		pr.glasses = int(pr.glasses) - 1
		_keep(p, pr)
		p.data["poured"] = Clock.now
		_give(reply, item)
		return ""
	if action == "serve" and spot == 3:
		if ScoopData.kind_of(item) != "juice":
			return "That's for juice"
		if not cold_out():
			return "Nobody wants it warm today"
		_give(reply, "warm_" + ScoopData.parts(item)[0])
		return ""
	if spot < 1 or spot > ScoopData.TUBS:
		return "Look at the press or at a tub"
	var t: Dictionary = tubs[spot - 1]
	if action == "serve" and ScoopData.kind_of(item) != "cone":
		var id := ScoopData.flavour(item)
		if not ScoopData.creamy(id):
			return "Ice cream wants fruit, honey or chocolate"
		if int(t.n) > 0 and t.id != id:
			return "There's still %s in it" % ScoopData.word(t.id)
		if int(t.n) + ScoopData.EACH > ScoopData.TUB:
			return "The tub is full"
		tubs[spot - 1] = {"id": id, "n": int(t.n) + ScoopData.EACH, "at": Clock.now}
		p.data["tubs"] = tubs
		return ""
	if int(t.n) <= 0:
		return "Somebody had the last scoop"
	var cone := "cone_" + str(t.id)
	if action == "serve":
		if ScoopData.parts(item).size() != 1:
			return "Two scoops, and no more"
		cone = "%s.%s" % [item, t.id]
	elif item != cone:
		return "Somebody had the last scoop"
	tubs[spot - 1] = {"id": t.id if int(t.n) > 1 else "", "n": int(t.n) - 1, "scooped": Clock.now}
	p.data["tubs"] = tubs
	_give(reply, cone)
	return ""


static func _give(reply: Dictionary, item: String) -> void:
	reply.give = item
	reply.hold = true


static func _keep(p: Base.Piece, pr: Dictionary) -> void:
	if int(pr.whole) + int(pr.glasses) <= 0:
		pr.fruit = ""
	p.data["press"] = pr


## One pull at the handle: a whole fruit becomes two glasses of juice. No thing changes hands, so
## this is a plain question to the host.
func squeeze(p: Base.Piece) -> void:
	_squeeze.rpc_id(1, p.id)


@rpc("any_peer", "reliable", "call_local")
func _squeeze(id: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var frame := Engine.get_physics_frames()
	var p := world.base.pieces.get(id) as Base.Piece
	if frame < int(_asked.get(peer, -100)) + ASK_FRAMES or p == null or p.kind != ScoopData.BAR or not near(peer, p, "scoop", 0) or Cafe.key_of(peer).is_empty():
		return
	_asked[peer] = frame
	var pr := ScoopData.press(p).duplicate()
	if int(pr.whole) <= 0 or int(pr.glasses) + ScoopData.EACH > ScoopData.JAR:
		return
	pr.whole = int(pr.whole) - 1
	pr.glasses = int(pr.glasses) + ScoopData.EACH
	pr["at"] = Clock.now
	p.data["press"] = pr
	touched(peer, p)
	world.base._tell(p)
	_squished.rpc(id)


## A treat into a swimmer's paw. They pay at once, and everybody who had a paw in it lately gets a part.
func _serve(peer: int, p: Base.Piece, action: String, item: String, spot: int, reply: Dictionary) -> String:
	var v: Dictionary = swimmers.get(spot, {})
	if action != "serve" or v.is_empty() or v.phase != "queue" or v.bar != p.id:
		return "They've gone for a swim"
	if String(v.want).is_empty():
		return "They haven't made up their mind yet"
	if not ScoopData.same(item, v.want):
		_says.rpc(v.id, ScoopPeople.not_that(v.want, v.id))
		return "%s asked for %s" % [ScoopPeople.name_of(v.who), ScoopData.one(v.want)]
	reply.served = true
	touched(peer, p)
	v.got = item
	v.at = Clock.now
	p.data["served"] = int(p.data.get("served", 0)) + 1
	_pay(peer, p.id, ScoopData.price(item))
	_served.rpc(v.id, item, ScoopData.price(item))
	_says.rpc(v.id, ScoopPeople.thanks(v.who, item, v.id))
	_leave(v, way(p))
	return ""


func _pay(peer: int, bar_id: int, price: int) -> void:
	var bar := _bar(bar_id)
	var owed := {}
	for other: int in world.players:
		var key := Cafe.key_of(other)
		if not key.is_empty() and (other == peer or Clock.now - float(bar.helped.get(key, -9999.0)) < HELPED):
			owed[key] = other
	var each := ceili(float(price) / maxi(1, owed.size()))
	for key: String in owed:
		world.cafe.earned[key] = int(world.cafe.earned.get(key, 0)) + each
		world.cafe.pay_out(owed[key], "from a swimmer" if owed.size() == 1 else "from a swimmer, your share")


## One for a neighbour or an islander. It's a present like any other, once a day.
func _treat(peer: int, action: String, item: String, spot: int, reply: Dictionary) -> String:
	if action != "serve" or not ScoopData.treat(item):
		return "Hold a cone or a glass"
	var who := taker(spot)
	if who.is_empty() or not taker_at(spot).is_finite():
		return "They're busy"
	var key := "%s %s" % [who, Cafe.key_of(peer)]
	if int(_treated.get(key, 0)) == Clock.day():
		_took.rpc(spot, "", ScoopPeople.pick(ScoopPeople.TOLD, Clock.day()))
		return "%s had one from you today" % taker_name(spot)
	_treated[key] = Clock.day()
	reply.served = true
	if spot > 0:
		world.neighbours.talk.friend(peer, who)
	else:
		world.isles.quests.treated(peer, -1 - spot)
	_took.rpc(spot, item, ScoopPeople.pick(ScoopPeople.GIVEN, Clock.day() + absi(spot)))
	return ""


func taker(spot: int) -> String:
	if spot > 0:
		return str(world.neighbours.homes.get(spot, {}).get("who", ""))
	return str(IsleStories.PEOPLE[-1 - spot].id) if spot < 0 and -1 - spot < IsleStories.PEOPLE.size() else ""


func taker_name(spot: int) -> String:
	if spot > 0:
		return NeighbourPeople.PEOPLE.get(taker(spot), {}).get("name", "Somebody")
	return IsleStories.PEOPLE[-1 - spot].name if spot < 0 and -1 - spot < IsleStories.PEOPLE.size() else "Somebody"


func greet(id: int) -> void:
	_greet.rpc_id(1, id)


@rpc("any_peer", "reliable", "call_local")
func _greet(id: int) -> void:
	if not multiplayer.is_server() or not Net.active or not swimmers.has(id):
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	var frame := Engine.get_physics_frames()
	if who == null or frame < int(_asked.get(peer, -100)) + ASK_FRAMES * 4 or not _by(who, head_of(swimmers[id]), 5.0):
		return
	_asked[peer] = frame
	_says.rpc(id, ScoopPeople.pick(ScoopPeople.WAIT, id + frame / 40))


# ------------------------------------------------------------------ what everybody hears

@rpc("authority", "reliable", "call_local")
func _swimmer(id: int, row: Dictionary) -> void:
	if not world.hosting:
		if row.is_empty():
			swimmers.erase(id)
		else:
			swimmers[id] = row
	view.changed(id, row)


@rpc("authority", "reliable", "call_local")
func _says(id: int, words: String) -> void:
	view.says(id, words)


@rpc("authority", "reliable", "call_local")
func _served(id: int, item: String, price: int) -> void:
	view.served(id, item, price)


@rpc("authority", "reliable", "call_local")
func _took(spot: int, item: String, words: String) -> void:
	view.took(spot, item, words)


@rpc("authority", "unreliable", "call_local")
func _squished(id: int) -> void:
	view.squished(id)
