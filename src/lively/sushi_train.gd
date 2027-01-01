class_name SushiTrain
extends Node3D
## A small electric train with three open wagons. It runs round a loop of rails, or there and back on a
## line, stops at the pass and takes plates along. Whoever sits beside the rails takes what they
## asked for, by the rules of the nutshell belt: it carries, it doesn't smile.
##   data.ride   one row for every wagon: {item, by, name, trim, at} or {at}, like the belt's shells
##   data.run    {t, at, on}: how long it has been going, up to when. With `on` it goes on from there
##   data.off    somebody switched it off
## Where it is comes from the shared clock and the rails alone, so nothing is sent while it runs.

const WAGONS := 3
const NOSE := 0.19                  # from the front to the middle of the engine
const PITCH := 0.37                 # from one middle to the next
const LONG := NOSE * 2.0 + PITCH * WAGONS - 0.02
const PACE := 0.32                  # metres a second
const EASE := 0.8                   # seconds to get going, and to stop
const STOP := 4.6                   # seconds at the pass
const TURN := 1.4                   # and at the end of a line
const FIRST := 1.0                  # it stands this long before the first plate comes
const NEXT := 1.0
const PASS_NEAR := 4.0              # a pass this close to the rails is a stop
const BESIDE := 1.25                # a plate this close to the rails is one it passes
const GRAB := 0.20
const LOOKS := 1.6
const DRAWS := 0.9                  # how much a guest likes to sit there
const FLY := 0.55
const BY := "staff:train"
const NEAR := 26.0

var lively: Lively
var cafe: Cafe
var _ways := {}                     # station id -> what _way found, and for which layout


func reset() -> void:
	_ways.clear()


# ------------------------------------------------------------------ the rails, and the times

static func is_one(p: Base.Piece) -> bool:
	return p != null and p.kind == LivelyData.STATION


func stations() -> Array:
	cafe.world.neighbours.rooms.index()
	return cafe.world.neighbours.rooms.kinds.get(LivelyData.STATION, [])


## The rails of a station, where it stops, and which seats it passes. Looked at again after something was built.
func way(p: Base.Piece) -> Dictionary:
	var row: Dictionary = _ways.get(p.id, {})
	var layout: int = cafe.world.neighbours._layout
	if not row.is_empty() and row.layout == layout and row.piece == p:
		return row
	cafe.world.neighbours.rooms.index()
	var track := RailTrack.trace(cafe.world.base, p)
	row = {"layout": layout, "piece": p, "track": track, "lead": true, "stop": INF, "legs": [], "all": 0.0, "seats": {}}
	for seg: Dictionary in track.segs:
		if seg.p.kind == LivelyData.STATION and seg.p.id < p.id:
			row.lead = false                 # one train is enough on these rails
	_ways[p.id] = row
	var s := cafe.site(cafe.place_of(p))
	if s != null and s.counter != null:
		var near := track.nearest(Vector3(s.counter.pos.x, p.pos.y + LivelyData.TOP, s.counter.pos.z))
		if near[1] < PASS_NEAR:
			row.stop = float(near[0]) + LONG * 0.5
	_time(row)
	if s != null:
		for seat: Dictionary in s.places:
			var table: Base.Piece = s.piece(seat.table)
			if CafeBelt.is_one(table) or RailTrack.is_rail(table.kind) and not track.segs.any(func(seg: Dictionary) -> bool: return seg.p == table):
				continue
			var near := track.nearest(seat.plate)
			if near[1] < BESIDE:
				row.seats[seat.key] = near[0]
	return row


## One round as legs: [from, to, seconds], standing or going.
func _time(row: Dictionary) -> void:
	var track: RailTrack = row.track
	var stops: bool = row.stop < INF
	var legs: Array = []
	if track.loop:
		var from := track.along(row.stop) if stops else 0.0
		if stops:
			legs.append([from, from, STOP])
		legs.append([from, from + track.length, _seconds(track.length, stops)])
	else:
		var lo := minf(LONG + 0.05, track.length - 0.03)
		var hi := track.length - 0.03
		var from := clampf(row.stop, lo, hi) if stops else lo
		if stops:
			legs.append([from, from, STOP])
		for leg: Array in [[from, hi], [hi, lo], [lo, from]]:
			if absf(leg[1] - leg[0]) > 0.02:
				legs.append([leg[0], leg[1], _seconds(absf(leg[1] - leg[0]), true)])
				if leg[1] != from:
					legs.append([leg[1], leg[1], TURN])
	row.legs = legs
	row.all = 0.0
	for leg: Array in legs:
		row.all += float(leg[2])


static func _seconds(far: float, stops: bool) -> float:
	return far / PACE + (EASE if stops else 0.0)


## Where the front is after `t` seconds: {s, stands, at_pass, since}.
func place(row: Dictionary, t: float) -> Dictionary:
	if row.legs.is_empty() or row.all <= 0.0:
		return {"s": row.track.length - 0.03, "stands": true, "at_pass": row.stop < INF, "since": fposmod(t, STOP), "leg": 0}
	t = fposmod(t, row.all)
	for i in row.legs.size():
		var leg: Array = row.legs[i]
		var long: float = leg[2]
		if t >= long and i < row.legs.size() - 1:
			t -= long
			continue
		if leg[0] == leg[1]:
			return {"s": leg[0], "stands": true, "at_pass": i == 0 and row.stop < INF, "since": t, "leg": i}
		var far := absf(leg[1] - leg[0])
		var gone := PACE * t
		if not row.track.loop or row.stop < INF:
			if t < EASE:
				gone = PACE * t * t / (2.0 * EASE)
			elif t > long - EASE:
				gone = far - PACE * (long - t) * (long - t) / (2.0 * EASE)
			else:
				gone = PACE * (t - EASE * 0.5)
		return {"s": leg[0] + clampf(gone, 0.0, far) * signf(leg[1] - leg[0]), "stands": false, "at_pass": false, "since": t, "leg": i}
	return {}


static func run_time(p: Base.Piece) -> float:
	var run: Dictionary = p.data.get("run", {})
	return float(run.get("t", 0.0)) + (maxf(0.0, Clock.now - float(run.get("at", Clock.now))) if run.get("on", false) else 0.0)


static func runs(p: Base.Piece) -> bool:
	return p.data.get("run", {}).get("on", false)


func now(p: Base.Piece) -> Dictionary:
	return place(way(p), run_time(p))


## The middle of a wagon on the rails: n from 0, right behind the engine.
static func wagon_s(front: float, n: int) -> float:
	return front - NOSE - PITCH * (n + 1)


func wagon_at(p: Base.Piece, n: int) -> Transform3D:
	return way(p).track.at(wagon_s(now(p).s, n))


# ------------------------------------------------------------------ what rides along

static func ride(p: Base.Piece) -> Array:
	var list: Array = p.data.get("ride", [])
	while list.size() < WAGONS:
		list.append({})
	return list


static func loaded(p: Base.Piece) -> bool:
	return is_one(p) and p.data.get("ride", []).any(CafeBelt.full)


static func riding(p: Base.Piece, dish: String) -> int:
	return p.data.get("ride", []).filter(func(row: Dictionary) -> bool: return CafeBelt.full(row) and CafeMenu.key_of(row.item) == dish).size()


## The train that passes a guest's plate, or null.
func of_guest(v: Dictionary) -> Base.Piece:
	return of_seat(v.key, v.place)


func of_seat(key: String, place_: int) -> Base.Piece:
	if key.is_empty() or place_ <= 0:
		return null
	for p: Base.Piece in stations():
		var row := way(p)
		if row.lead and row.seats.has(key) and cafe.place_of(p) == place_:
			return p
	return null


## The station whose rails this piece belongs to.
func of_rail(q: Base.Piece) -> Base.Piece:
	if q == null or not RailTrack.is_rail(q.kind):
		return null
	for p: Base.Piece in stations():
		var row := way(p)
		if row.lead and row.track.segs.any(func(seg: Dictionary) -> bool: return seg.p == q):
			return p
	return null


# ------------------------------------------------------------------ what the restaurant asks, as with a belt

## A seat where the train comes by is a nice one.
func draws(row: Dictionary) -> float:
	return DRAWS if stations().any(func(p: Base.Piece) -> bool: return runs(p) and way(p).lead and way(p).seats.has(row.key)) else 0.0


## Can the place feed people with nobody there to carry?
func serves(s: CafeSite) -> bool:
	return s != null and s.counter != null and s.sign_piece.id > 0 and stations().any(func(p: Base.Piece) -> bool:
		return runs(p) and way(p).lead and way(p).stop < INF and not way(p).seats.is_empty() and cafe.place_of(p) == s.sign_piece.id)


func lines(v: Dictionary, menu: Array) -> Array:
	var p := of_guest(v)
	if p == null:
		return menu
	var out := menu.duplicate()
	for row: Dictionary in p.data.get("ride", []):
		if CafeBelt.full(row):
			var dish := CafeMenu.key_of(row.item)
			if CafeMenu.exists(dish) and not out.any(func(line: Dictionary) -> bool: return line.dish == dish):
				out.append({"dish": dish, "name": "", "price": 1})
	return out


func tempts(v: Dictionary, dish: String) -> float:
	var p := of_guest(v)
	return 4.0 if p != null and riding(p, dish) > 0 else 1.0


# ------------------------------------------------------------------ on the host

## Twice a second: sparks, and going or standing. True when the others need to hear of it.
func advance(p: Base.Piece) -> bool:
	var row := way(p)
	var on := lively.sparks(p, row.lead and not p.data.get("off", false) and row.track.segs.size() > 1 and _needed(p))
	if on == runs(p):
		return lively.changed(p)
	p.data["run"] = {"t": fposmod(run_time(p), maxf(1.0, row.all)), "at": Clock.now, "on": on}
	return true


## It rests while the place is closed and nothing rides along.
func _needed(p: Base.Piece) -> bool:
	if loaded(p):
		return true
	var id := cafe.place_of(p)
	if id > 0 and cafe.places.has(id):
		return cafe.places[id].open and Clock.part() < CafeData.lights_out(cafe.world)
	return cafe.rider_near(p.pos, 20.0)


## Four times a second, with the restaurant.
func tick() -> void:
	for p: Base.Piece in stations():
		var row := way(p)
		if not row.lead:
			continue
		var id := cafe.place_of(p)
		if not cafe.places.has(id):
			continue
		var here := now(p)
		_hand_out(p, row, id, here)
		if not here.at_pass or not runs(p):
			p.parts["fed"] = 0
		elif here.since > FIRST + NEXT * int(p.parts.get("fed", 0)) and here.since < STOP - FLY:
			p.parts["fed"] = int(p.parts.get("fed", 0)) + 1
			if not _back(p, id):
				_fetch(p, id)


func _hand_out(p: Base.Piece, row: Dictionary, id: int, here: Dictionary) -> void:
	if not loaded(p):
		return
	var list := ride(p)
	for v: Dictionary in cafe.of_place(id):
		if v.phase != "waiting" or float(v.wait) < LOOKS or not row.seats.has(v.key):
			continue
		for n in list.size():
			var it: Dictionary = list[n]
			if not CafeBelt.full(it) or Clock.now < float(it.at) + 0.4 or CafeMenu.key_of(it.item) != v.dish:
				continue
			var gap: float = absf(float(row.seats[v.key]) - row.track.along(wagon_s(here.s, n)))
			if minf(gap, row.track.length - gap if row.track.loop else INF) > GRAB:
				continue
			list[n] = {"at": Clock.now}
			p.data["ride"] = list
			cafe.world.base._tell(p)
			cafe.guests.serve(v, it.item, it.by, BY, it.get("trim", ""))
			_took.rpc(p.id, n, v.id)
			break


## What people want who don't sit beside these rails: their plates stay on the pass.
func _elsewhere(p: Base.Piece, id: int) -> Dictionary:
	var out := {}
	for v: Dictionary in cafe.of_place(id):
		if v.phase == "waiting" and not way(p).seats.has(v.key):
			out[v.dish] = int(out.get(v.dish, 0)) + 1
	return out


## What somebody beside the rails waits for comes first. One wagon more may carry something to look at.
func _fetch(p: Base.Piece, id: int) -> void:
	var s := cafe.site(id)
	if s == null or s.counter == null:
		return
	var others := _elsewhere(p, id)
	var wanted := {}
	for v: Dictionary in cafe.of_place(id):
		if v.phase == "waiting" and way(p).seats.has(v.key):
			wanted[v.dish] = int(wanted.get(v.dish, 0)) + 1
	var list := ride(p)
	var free := list.find_custom(func(it: Dictionary) -> bool: return not CafeBelt.full(it))
	if free < 0:
		return
	var best := -1
	var most := 0
	var hot := CafePass.hot(s.counter)
	for i in hot.size():
		if int(hot[i].get("n", 0)) <= 0:
			continue
		var dish := CafeMenu.key_of(hot[i].item)
		var here := riding(p, dish)
		if CafePass.count(s.counter, dish) <= int(others.get(dish, 0)):
			continue
		var n := 3 if here < int(wanted.get(dish, 0)) else (1 if here == 0 and list.filter(CafeBelt.full).size() < WAGONS - 1 else 0)
		if n > most:
			most = n
			best = i
	if best < 0:
		return
	var label: String = hot[best].get("name", "")
	var row := CafePass.take(s.counter, hot[best].item, best)
	if row.is_empty():
		return
	list[free] = {"item": row.item, "by": row.by, "name": label, "trim": row.trim, "at": Clock.now + FLY}
	p.data["ride"] = list
	cafe.world.base._tell(s.counter)
	cafe.world.base._tell(p)
	_flew.rpc(p.id, free, s.counter.id, row.item, true)


## Somebody at another table asked for what rides here, and the pass has none: it hops back.
func _back(p: Base.Piece, id: int) -> bool:
	var s := cafe.site(id)
	if s == null or s.counter == null:
		return false
	var list := ride(p)
	var others := _elsewhere(p, id)
	for n in list.size():
		if not CafeBelt.full(list[n]):
			continue
		var it: Dictionary = list[n]
		var dish := CafeMenu.key_of(it.item)
		if CafePass.count(s.counter, dish) >= int(others.get(dish, 0)):
			continue
		var hot := CafePass.hot(s.counter)
		var spot := hot.find_custom(func(row: Dictionary) -> bool: return int(row.get("n", 0)) <= 0)
		if spot < 0 or not CafePass.put(s.counter, it.item, spot, it.by, it.get("name", "")).is_empty():
			return false
		CafePass.hot(s.counter)[spot].trim = it.get("trim", "")
		list[n] = {"at": Clock.now}
		p.data["ride"] = list
		cafe.world.base._tell(s.counter)
		cafe.world.base._tell(p)
		_flew.rpc(p.id, n, s.counter.id, it.item, false)
		return true
	return false


## A plate on a wagon or off it, by hand: the kitchen's exchange, lane "wagon".
func apply(peer: int, p: Base.Piece, action: String, item: String, spot: int, reply: Dictionary, tray: bool) -> String:
	if not is_one(p) or spot < 0 or spot >= WAGONS:
		return "Look at a wagon"
	var list := ride(p)
	if action == "serve":
		if CafeMenu.key_of(item).is_empty():
			return "Only finished dishes ride along"
		if Baking.whole(item):
			return "Put it on the pass first. It's cut there"
		if CafeBelt.full(list[spot]):
			spot = list.find_custom(func(row: Dictionary) -> bool: return not CafeBelt.full(row))
		if spot < 0:
			return "Every wagon has a plate"
		list[spot] = {"item": item, "by": Cafe.key_of(peer), "name": Net.name_of(peer).left(16), "trim": "", "at": Clock.now}
		p.data["ride"] = list
		return ""
	if action != "take" or not CafeBelt.full(list[spot]) or list[spot].item != item:
		return "Someone took that one"
	cafe.guests.carried(Cafe.key_of(peer), {"item": item, "by": list[spot].by, "trim": list[spot].get("trim", "")})
	list[spot] = {"at": Clock.now}
	p.data["ride"] = list
	reply.give = item
	reply.hold = not tray
	if tray:
		reply.tray = true
	return ""


## Is somebody close enough to reach it?
func near(who: Player, p: Base.Piece, spot: int) -> bool:
	return is_one(p) and spot >= 0 and spot < WAGONS and cafe._by(who, wagon_at(p, spot).origin, 3.4)


# ------------------------------------------------------------------ in a player's paws

func under_look(h: Hands) -> bool:
	var on: Object = h._piece_hit.get("collider")
	var q: Base.Piece = cafe.world.base.pieces.get(on.get_meta("piece", 0)) if on != null else null
	return q != null and RailTrack.is_rail(q.kind)


func hands(h: Hands, q: Base.Piece) -> void:
	var p := of_rail(q)
	if p == null:
		h.prompt = "One train is enough on these rails" if is_one(q) else "Rails for the sushi train. They want a train of their own"
		return
	var row := way(p)
	var front: float = now(p).s
	var hit: Vector3 = h._piece_hit.get("position", q.pos)
	var on := -1
	var free := -1
	var least := 0.34
	var least_free := 3.0
	var list := ride(p)
	for n in WAGONS:
		var gap: float = (row.track.at(wagon_s(front, n)).origin - hit).slide(Vector3.UP).length()
		if CafeBelt.full(list[n]):
			if gap < least:
				least = gap
				on = n
		elif gap < least_free:
			least_free = gap
			free = n
	var item := h.player.held_item
	var tray := cafe.hands.on_tray() if item == CafeData.TRAY else []
	var put: String = tray.back() if not tray.is_empty() else item
	var dish := CafeMenu.key_of(put)
	if on >= 0:
		h.prompt = "E  Take %s  %s" % [Cookbook.name_of(list[on].item).to_lower(), CafeHands.STARS.repeat(CafeMenu.stars(list[on].item))]
		var for_who := cafe.hands._waiting_for(cafe.place_of(p), CafeMenu.key_of(list[on].item))
		if not for_who.is_empty():
			h.prompt += "\n%s is waiting for this" % for_who
	else:
		h.prompt = _words(p, row)
	if not dish.is_empty():
		h.keys = "LMB  Put %s on a wagon" % Cookbook.name_of(put).to_lower() if free >= 0 else ("Every wagon has a plate" if list.all(CafeBelt.full) else "Wait for the train")
		if free >= 0 and Controls.tapped("reel"):
			cafe.world.base.kitchen.exchange(p, "serve", LivelyData.WAGON, put, free)
			if not tray.is_empty():
				cafe.hands._off_tray(put)
			h.player.swing()
			return
	elif q == p and on < 0:
		h.keys = "LMB  %s" % ("Let it go" if p.data.get("off", false) else "Stop it")
		if Controls.tapped("reel"):
			lively.ask(p.id, "switch")
	if on >= 0 and Controls.tapped("interact"):
		if item == CafeData.TRAY and tray.size() >= cafe.hands.tray_room():
			h._say("The tray is full")
		else:
			cafe.world.base.kitchen.exchange(p, "take", LivelyData.WAGON, list[on].item, on)


## One line: what's missing, or what it does.
func _words(p: Base.Piece, row: Dictionary) -> String:
	if row.track.segs.size() < 2:
		return "Lay rails from both ends. A ring, or a line it goes up and down"
	var no := Lively.why(cafe.world.base.power, p)
	if not no.is_empty() and not runs(p):
		return "The train stands still. " + no
	if p.data.get("off", false):
		return "The train is switched off"
	if row.stop < INF:
		return "It takes plates from the pass" if not row.seats.is_empty() else "Put stools beside the rails"
	return "Put a plate on a wagon. Within %d m of a pass it takes some by itself" % int(PASS_NEAR)


# ------------------------------------------------------------------ how it looks

## A new model: the engine and the wagons are drawn by themselves.
func furnish(p: Base.Piece, root: Node3D) -> void:
	var cars: Array = []
	for i in WAGONS + 1:
		var car := MeshInstance3D.new()
		car.mesh = TrainLooks.engine() if i == 0 else TrainLooks.wagon(i - 1)
		car.material_override = Scenery.material()
		Settings.draw_until(car, 60.0)
		car.top_level = true
		root.add_child(car)
		var load := Node3D.new()
		car.add_child(load)
		cars.append({"car": car, "load": load, "item": ""})
	p.parts["cars"] = cars
	var lamp := MeshInstance3D.new()
	lamp.mesh = TrainLooks.lamp()
	lamp.material_override = LivelyLooks.lamps()
	cars[0].car.add_child(lamp)
	p.parts["lamp"] = lamp


## What the wagons carry.
func dress(p: Base.Piece) -> void:
	if not p.parts.has("cars"):
		return
	var list := ride(p)
	for n in WAGONS:
		var row: Dictionary = p.parts.cars[n + 1]
		var item: String = list[n].get("item", "")
		if row.item == item:
			continue
		row.item = item
		for old: Node in row.load.get_children():
			old.queue_free()
		if not item.is_empty() and Present.known(item):
			var m := MeshInstance3D.new()
			m.mesh = CafeBeltLooks.dish(item)
			m.material_override = Scenery.material()
			m.position.y = TrainLooks.BED - 0.032
			Settings.draw_until(m, 40.0)
			row.load.add_child(m)


func view(eye: Vector3, delta: float) -> void:
	for p: Base.Piece in stations():
		if p.node == null or not p.parts.has("cars"):
			continue
		var row := way(p)
		var here := now(p)
		for i in WAGONS + 1:
			var car: MeshInstance3D = p.parts.cars[i].car
			car.visible = row.lead
			if row.lead:
				var spot: Transform3D = row.track.at(here.s - NOSE - PITCH * i)
				# It rocks a little over the joints.
				if not here.stands and runs(p):
					spot = spot * Transform3D(Basis(Vector3.BACK, 0.014 * sin(run_time(p) * 9.0 + i * 1.3)), Vector3.UP * 0.003 * absf(sin(run_time(p) * 7.0 + i)))
				car.global_transform = spot
				var load: Node3D = p.parts.cars[i].load
				load.visible = i == 0 or not CafeBelt.full(ride(p)[i - 1]) or Clock.now >= float(ride(p)[i - 1].at)
		var lit: float = move_toward(float(p.parts.get("glow", 0.0)), 1.0 if runs(p) else 0.0, delta * 2.0)
		p.parts["glow"] = lit
		(p.parts.lamp as MeshInstance3D).set_instance_shader_parameter("lit", lit)
		if row.lead and runs(p):
			_hear(p, row, here, eye)


## A soft toot as it comes to the pass and to the end of the line, and the joints under the wheels.
func _hear(p: Base.Piece, row: Dictionary, here: Dictionary, eye: Vector3) -> void:
	var at: Vector3 = row.track.at(here.s).origin
	if at.distance_squared_to(eye) > NEAR * NEAR:
		return
	var was: int = p.parts.get("leg", here.leg)
	p.parts["leg"] = here.leg
	if was != here.leg and here.stands and here.at_pass:
		Sfx.play_at("old_whistle", at, -21.0, 2.1, 14.0)
	var joint := floori(here.s / RailTrack.HALF)
	if joint != int(p.parts.get("joint", joint)) and not here.stands:
		Sfx.play_at("tick", at, -20.0, 0.8 + 0.1 * (joint % 2), 8.0)
	p.parts["joint"] = joint


## Somebody took a plate: it hops from the wagon to their place.
@rpc("authority", "reliable", "call_local")
func _took(id: int, n: int, visit: int) -> void:
	var p: Base.Piece = cafe.world.base.pieces.get(id)
	var row: Dictionary = cafe.view._table.get(visit, {})
	if Net.dedicated or not is_one(p) or row.is_empty() or n < 0 or n >= WAGONS:
		return
	var from := wagon_at(p, n).origin + Vector3.UP * 0.08
	cafe.belt._hop(row.root, (row.root.get_parent() as Node3D).to_local(from), row.root.position, func() -> void: pass)
	Sfx.play_at("nut_knock", from, -12.0, 1.3, 14.0)


## A plate on its way between the pass and a wagon.
@rpc("authority", "reliable", "call_local")
func _flew(id: int, n: int, counter: int, item: String, onto: bool) -> void:
	var p: Base.Piece = cafe.world.base.pieces.get(id)
	var from: Base.Piece = cafe.world.base.pieces.get(counter)
	if Net.dedicated or not is_one(p) or from == null or n < 0 or n >= WAGONS or not Present.known(item) or cafe.world.me == null or cafe.world.me.global_position.distance_squared_to(p.pos) > 30.0 ** 2:
		return
	var m := MeshInstance3D.new()
	m.mesh = CafeBeltLooks.dish(item)
	m.material_override = Scenery.material()
	add_child(m)
	var pass_at := CafeBelt._over(from)
	var wagon := wagon_at(p, n).origin + Vector3.UP * (TrainLooks.BED - 0.032)
	cafe.belt._hop(m, pass_at if onto else wagon, wagon if onto else pass_at, m.queue_free)
	Sfx.play_at("clink", pass_at if onto else wagon, -15.0, 1.4, 14.0)
