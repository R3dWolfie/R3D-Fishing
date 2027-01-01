class_name FairCrowd
extends Scoop
## Who comes to the wheel and to the cabinets: the swimmers from the ice cream counter, with other
## things on their mind. They come, queue and go home the way Scoop has it. What they do in between is
## here: climb into an acorn, ride, or stand at a cabinet.
##
##   a swimmer also has  seat: where in the wheel, from: how far it had turned when they got in,
##   rounds: how many they'd like, views: how often it stopped with them at the top, slot: at a cabinet

const OURS := ["boarding", "riding", "playing"]

var fair: Fair


func _init() -> void:
	name = "Crowd"
	view.free()
	view = FairView.new()


func bars() -> Array:
	var out: Array = []
	for kind: String in FairData.KINDS:
		out.append_array(fair.pieces(kind))
	return out


func way(p: Base.Piece) -> ScoopWay:
	var w: FairWay = _ways.get(p.id)
	if w == null:
		w = FairWay.new()
		w.world = world
		w.first = FairWheel.WAIT_AT if p.kind == FairData.WHEEL else Arcade.WATCH
		_ways[p.id] = w
	if Time.get_ticks_msec() > w.looked + 500 and (w.layout != world.neighbours._layout or w.lies != w.what_lies_near(p.pos)) or w.layout < 0:
		w.look(p)
		if p.kind != FairData.WHEEL:
			w.spots = w.spots.slice(0, 2)
			w.heads = w.heads.slice(0, 2)
		w.layout = world.neighbours._layout
		w.lies = w.what_lies_near(p.pos)
		w.looked = Time.get_ticks_msec()
	return w


## Why nobody comes to the wheel, in one line, or "".
func trouble(p: Base.Piece) -> String:
	if not world.hosting:
		return ""
	var why := way(p).why
	if why.contains("queue"):
		return "No room for a queue here"
	return "Swimmers can't get up here. It's too far from the water" if not why.is_empty() else ""


# ------------------------------------------------------------------ who comes, and when

func _somebody(bar: Dictionary) -> String:
	var here := {}
	for v: Dictionary in swimmers.values() + world.scoop.swimmers.values():        # nobody is in two places
		here[v.who] = true
	var able: Array = ScoopPeople.SWIMMERS.keys().filter(func(who: String) -> bool: return not here.has(who) and not who in bar.recent)
	if able.is_empty():
		return ""
	var who: String = able[_rng.randi() % able.size()]
	bar.recent.append(who)
	while bar.recent.size() > 2:
		bar.recent.pop_front()
	return who


func _near(at: Vector3) -> bool:
	return world.players.values().any(func(p: Player) -> bool: return not p.asleep and world.isles.player_pos(p).distance_to(at) < FairData.NEAR)


func _invite(p: Base.Piece) -> void:
	var bar := _bar(p.id)
	bar.wait = float(bar.wait) - STEP
	if bar.wait > 0.0:
		return
	bar.wait = 1.0
	if not FairData.open_now() or not _near(p.pos) or p.data.get("low", false) or not Lively.why(world.base.power, p).is_empty():
		return
	var w := way(p)
	var line := queue_of(p.id).size()
	if not w.why.is_empty() or line >= w.spots.size() or swimmers.size() >= FairData.MOST:
		return
	var ride := p.kind == FairData.WHEEL
	if not ride and (fair.arcade.full(p) or line > 0 and int(bar.group) <= 0):
		return
	if not _set_out(p, w, line):
		return
	var v: Dictionary = swimmers[_serial]
	if int(bar.group) > 0:                   # the second of two friends
		bar.group = 0
		v.mate = bar.first
		swimmers.get(bar.first, {})["mate"] = v.id
	elif (ride or p.kind == FairData.CRABS) and _rng.randf() < FairData.PAIRS:
		bar.group = 1
		bar["first"] = v.id
		bar.wait = 1.6
		return
	var gap_ := (FairData.GAP_HAND if fair.wheel.minded(p) else FairData.GAP_ALONE) if ride else (FairData.GAP_KEEN if fair.arcade.keen(p) else FairData.GAP_GAME)
	bar.wait = gap_ * FairData.rush(world) * _rng.randf_range(0.75, 1.25)


func _set_out(p: Base.Piece, w: ScoopWay, i: int) -> bool:
	if not super(p, w, i):
		return false
	swimmers[_serial].merge({"seat": -1, "slot": -1, "from": 0.0, "rounds": 1, "views": 0, "mate": 0})
	return true


func _publish(v: Dictionary) -> void:
	_swimmer.rpc(v.id, _card(v))


static func _card(v: Dictionary) -> Dictionary:
	var row := Scoop.public(v)
	row["seat"] = v.get("seat", -1)
	row["slot"] = v.get("slot", -1)
	row["mate"] = v.get("mate", 0)
	return row


func send_to(peer: int) -> void:
	for id: int in swimmers:
		_swimmer.rpc_id(peer, id, _card(swimmers[id]))


# ------------------------------------------------------------------ one of them, step by step

func _step(v: Dictionary, there: bool) -> void:
	if not there and v.phase != "going":
		if v.phase == "queue" or v.phase in OURS:
			_says.rpc(v.id, FairPeople.pick(FairPeople.GONE, v.id))
		if v.phase in OURS:
			var at: Vector3 = NeighbourPose.read(v.plan).at
			at.y = world.base._surface_under(Vector3(at.x, v.came.points[-1].y, at.z))
			v.plan = NeighbourPose.still(at, NeighbourPose.WAIT)
		v.want = ""
		_go(v, "going", _back(v))
		return
	match String(v.phase):
		"boarding":
			v.t = float(v.t) + STEP
			if NeighbourPose.finished(v.plan):
				_rides(v, world.base.pieces[v.bar])
		"riding", "playing":
			v.t = float(v.t) + STEP
		_:
			super(v, there)


func _choose(v: Dictionary, p: Base.Piece) -> void:
	v.want = "ride" if p.kind == FairData.WHEEL else "play"
	v.at = Clock.now
	_publish(v)


func _mind_order(v: Dictionary, p: Base.Piece, w: ScoopWay) -> void:
	if String(v.want).is_empty():
		_choose(v, p)
	v.said = float(v.said) + STEP
	if float(v.wait) > FairData.PATIENT * Popcorn.patience(v) or not FairData.open_now() and float(v.wait) > 25.0:
		_says.rpc(v.id, FairPeople.pick(FairPeople.LATER, v.id))
		_leave(v, w)
	elif float(v.said) > 24.0 + float(int(v.id) % 5) * 3.0:
		v.said = 0.0
		_says.rpc(v.id, FairPeople.pick(FairPeople.WAIT if p.kind == FairData.WHEEL else FairPeople.PLAY, v.id + int(v.wait)))


func says(id: int, words: String) -> void:
	_says.rpc(id, words)


# ------------------------------------------------------------------ the wheel

func aboard(id: int) -> Array:
	return swimmers.values().filter(func(v: Dictionary) -> bool: return v.bar == id and int(v.seat) >= 0)


func in_acorn(id: int, g: int) -> Array:
	return swimmers.values().filter(func(v: Dictionary) -> bool: return v.bar == id and int(v.seat) >= 0 and int(v.seat) / 2 == g)


## Is somebody climbing in or out right now?
func moving_at(id: int) -> bool:
	return swimmers.values().any(func(v: Dictionary) -> bool: return v.bar == id and (v.phase == "boarding" or v.phase == "going" and v.has("left") and float(v.t) < 1.7))


## The next one or two in the queue who stand there and wait.
func ready(id: int) -> Array:
	var line := queue_of(id)
	if line.is_empty() or line[0].phase != "queue" or not NeighbourPose.finished(line[0].plan):
		return []
	if line.size() > 1 and line[1].phase == "queue" and NeighbourPose.finished(line[1].plan) and int(line[0].mate) == int(line[1].id):
		return [line[0], line[1]]
	return [line[0]]


func climb_in(who: Array, p: Base.Piece, g: int, peer: int) -> void:
	var w := way(p)
	for i in who.size():
		var v: Dictionary = who[i]
		var side := i if who.size() > 1 else int(v.id) % 2
		var x := (side * 2 - 1) * FairWheel.SIDE
		v.seat = g * 2 + side
		v.views = 0
		v["quick"] = float(v.wait) < 45.0
		v.want = ""
		var steps := PackedVector3Array([NeighbourPose.read(v.plan).at])
		var foot := w._foot(FairWheel.out(p, Vector3(-0.45, 0, 3.15)))
		if foot.is_finite():
			steps.append(foot)
		for at: Vector3 in [Vector3(-0.25, FairWheel.DECK * 0.5, 2.55), Vector3(x * 0.6, FairWheel.DECK, 1.9), Vector3(x, FairWheel.DECK, 0.85)]:
			steps.append(FairWheel.out(p, at))
		steps.append(FairWheel.seat(p, v.seat))
		var plan := _plan(w._timed(PackedVector3Array(), steps, false), Vector3.BACK.rotated(Vector3.UP, p.yaw))
		plan.wet = Vector2(-2, -1)
		plan.start = float(plan.start) + i * 0.45 / Clock.DAY
		_go(v, "boarding", plan)
		_pay(peer, p.id, FairData.TICKET)
	_says.rpc(who[0].id, FairPeople.pick(FairPeople.IN, who[0].id))
	_rung.rpc(p.id)


func _rides(v: Dictionary, p: Base.Piece) -> void:
	v.from = FairWheel.total(p, Clock.now)
	var friend: Array = in_acorn(p.id, int(v.seat) / 2).filter(func(o: Dictionary) -> bool: return o.phase == "riding")
	v.rounds = int(friend[0].rounds) if not friend.is_empty() else (1 if _rng.randf() < 0.6 else 2)      # two friends want the same
	_go(v, "riding", NeighbourPose.still(FairWheel.seat(p, v.seat), NeighbourPose.SIT, 0, Vector3.BACK.rotated(Vector3.UP, p.yaw)))


## At the platform again. What they give besides the ticket depends on how it was.
func get_off(v: Dictionary, p: Base.Piece, by_hand: bool) -> void:
	var rounds := (FairWheel.total(p, Clock.now) - float(v.from)) / TAU + 0.05
	var n := int(rounds >= 2.0) + mini(2, int(v.views)) + int(v.quick)
	if rounds < 0.9:
		n = 0
	var w := way(p)
	var x := clampf((int(v.seat) % 2 * 2 - 1) * FairWheel.SIDE, -0.6, 0.6)
	var steps := PackedVector3Array([FairWheel.seat(p, v.seat)])
	for at: Vector3 in [Vector3(x, FairWheel.DECK, 0.9), Vector3(1.15, FairWheel.DECK, 1.75), Vector3(1.25, FairWheel.DECK * 0.5, 2.55)]:
		steps.append(FairWheel.out(p, at))
	var foot := w._foot(FairWheel.out(p, Vector3(1.35, 0, 3.4)))
	v.seat = -1
	v["left"] = true
	if w.land.is_finite() and foot.is_finite():
		steps.append(foot)
		_go(v, "going", _plan(FairWay.after(steps, w.way_out(foot, -1, float(v.wide) + 1.6 * w.side)), Vector3.FORWARD))
	else:
		_go(v, "going", _back(v))
	var tip: int = FairData.TIPS[n] if by_hand else 0
	if tip > 0:
		_pay(0, p.id, tip)
	_says.rpc(v.id, FairPeople.pick(FairPeople.OFF[n], v.id))
	_liked.rpc(v.id, n if by_hand else mini(n, 1))


func helped(peer: int, id: int) -> void:
	var key := Cafe.key_of(peer)
	if not key.is_empty():
		_bar(id).helped[key] = Clock.now


## For everybody who worked there lately, else into the jar on the stand or the box of the cabinet.
func _pay(peer: int, bar_id: int, price: int) -> void:
	var p: Base.Piece = world.base.pieces.get(bar_id)
	if p == null or price <= 0:
		return
	var bar := _bar(bar_id)
	var owed := {}
	for other: int in world.players:
		var key := Cafe.key_of(other)
		if not key.is_empty() and (other == peer or Clock.now - float(bar.helped.get(key, -9999.0)) < HELPED and fair.wheel.minded(p)):
			owed[key] = other
	if owed.is_empty():
		p.data["jar"] = mini(FairWheel.jar(p) + price, 99999)
		world.base._tell(p)
		return
	var each := ceili(float(price) / owed.size())
	for key: String in owed:
		fair.pay(owed[key], each, "from the ferris wheel" if owed.size() == 1 else "from the ferris wheel, your share")


# ------------------------------------------------------------------ a cabinet

## Somebody from the queue goes up to the screen.
func step_up(v: Dictionary, p: Base.Piece, slot: int) -> void:
	v.slot = slot
	v.want = ""
	var w := way(p)
	var steps := PackedVector3Array([NeighbourPose.read(v.plan).at, Arcade.stand_at(p, slot)])
	var plan := _plan(w._timed(PackedVector3Array(), steps, false), Vector3.FORWARD.rotated(Vector3.UP, p.yaw))
	plan.wet = Vector2(-2, -1)
	_go(v, "playing", plan)


func step_back(v: Dictionary, p: Base.Piece, won: bool) -> void:
	var w := way(p)
	v.slot = -1
	_says.rpc(v.id, FairPeople.pick(FairPeople.WON if won else FairPeople.LOST, v.id))
	var at: Vector3 = NeighbourPose.read(v.plan).at
	var aside := w._foot(at + Vector3(0.9 if w.side > 0.0 else -0.9, 0, 0.5).rotated(Vector3.UP, p.yaw))
	if w.land.is_finite() and aside.is_finite():
		_go(v, "going", _plan(FairWay.after(PackedVector3Array([at, aside]), w.way_out(aside, -1, float(v.wide) + 1.6 * w.side)), Vector3.FORWARD))
	else:
		_go(v, "going", _back(v))
	_liked.rpc(v.id, 2 if won else 0)


# ------------------------------------------------------------------ what everybody hears

@rpc("authority", "reliable", "call_local")
func _liked(id: int, n: int) -> void:
	(view as FairView).liked(id, n)


@rpc("authority", "unreliable", "call_local")
func _rung(id: int) -> void:
	var p: Base.Piece = world.base.pieces.get(id)
	if p != null and not Net.dedicated:
		Sfx.play_at("fair_bell", FairWheel.out(p, FairWheel.STAND + Vector3.UP), -12.0, 1.0, 24.0)
