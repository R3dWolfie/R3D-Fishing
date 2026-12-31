class_name Hired
extends Node
## Neighbours who gather for a chest. The chest keeps who, what and the pay in its own data, so it's
## saved and sent like everything else in it. The host walks them to a tree, a rock or their boat and
## back; the walking and the drawing are the neighbours' own.
##
##   p.data.hired   {home, who, want, pay, worked, why, load, brought, day}

const TICK := 0.25
const SCAN := 1.5

var world: World
var ways := CafeWays.new()
var jobs := {}                     # home id -> chest id
var crew := {}                     # home id -> what they're doing right now
var _left := 0.0
var _scan := 0.0
var _no_way := {}                  # thing in the world -> the layout it couldn't be reached in
var _by_item := {}                 # item -> indices of what gives it


func reset() -> void:
	jobs.clear()
	crew.clear()
	_no_way.clear()
	ways.forget()
	_scan = 0.0


func _process(delta: float) -> void:
	if not Net.active or not world.hosting:
		return
	_left -= delta
	if _left > 0.0:
		return
	var gone := TICK - _left
	_left = TICK
	tick(gone)


func tick(delta: float) -> void:
	_scan -= delta
	if _scan <= 0.0:
		_scan = SCAN
		look()
	for home: int in jobs.keys():
		_shift(home)
	for home: int in crew.keys():
		_work(crew[home], delta)


## Which chests have somebody. Also right after somebody is hired or let go.
func look() -> void:
	jobs.clear()
	for p: Base.Piece in world.base.pieces.values():
		if not p.data.has("hired"):
			continue
		var row: Dictionary = p.data.hired
		if int(row.home) <= 0:
			continue
		var record: Dictionary = world.neighbours.homes.get(int(row.home), {})
		if record.is_empty() or record.leaving or record.who != row.who:
			row.home = 0
			_why(p, "gone")
		else:
			jobs[int(row.home)] = p.id
	for home: int in crew.keys():
		if int(jobs.get(home, 0)) != int(crew[home].chest):
			_end(home)


func chest_of(home: int) -> int:
	return int(jobs.get(home, 0))


func busy(home: int) -> bool:
	return crew.has(home)


func _why(p: Base.Piece, why: String) -> void:
	if p.data.hired.why != why:
		p.data.hired.why = why
		world.base._tell(p)


# ------------------------------------------------------------------ asking

## This player to the host. The money leaves the pocket now and comes back if it's refused.
func ask(chest: int, what: String, with := {}) -> void:
	var paid := int(with.get("pay", 0))
	if paid > 0:
		if Save.money < paid:
			world.neighbours.notice.emit("Not enough money")
			return
		Save.money -= paid
		Save.touch()
	_ask.rpc_id(1, chest, what, with)


@rpc("any_peer", "reliable", "call_local")
func _ask(chest: int, what: String, with: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var raw: Variant = with.get("pay", 0)
	var paid: int = clampi(raw, 0, HiredData.TIN) if raw is int else 0
	var out := {"back": 0}
	var why := _answer_to(peer, chest, what, with, paid, out)
	var back := int(out.back) + (paid if not why.is_empty() else 0)
	if back > 0 or not why.is_empty():
		_answer.rpc_id(peer, why, back)


@rpc("authority", "reliable", "call_local")
func _answer(why: String, back: int) -> void:
	if back > 0:
		Save.money += back
		Save.touch()
	if not why.is_empty():
		world.neighbours.notice.emit(why)


func _answer_to(peer: int, chest: int, what: String, with: Dictionary, paid: int, out: Dictionary) -> String:
	var who: Player = world.players.get(peer)
	var p: Base.Piece = world.base.pieces.get(chest)
	var shop := p != null and p.kind == PrintData.COUNTER       # somebody to help in the print shop: src/printing/print_helper.gd
	if who == null or p == null or not p.kind in HiredData.CHESTS and not shop or who.frozen or who.asleep:
		return "That won't work"
	if not who.local and not PackOrder.near(who, p):
		return "Come closer to the counter" if shop else "Come closer to the chest"
	if what == "kitchen" and not shop:
		return world.cafe.stock.room.ask(p, with.get("on", false) == true)
	var idea := PrintShopData.IDEA if shop else HiredData.IDEA
	if not Ideas.has(idea):
		return Ideas.price_text(idea)
	var row: Dictionary = p.data.get("hired", {})
	match what:
		"hire":
			var want := HiredData.tidy_want(with.get("want")) if not shop else [PrintShopData.JOB]
			var home: Variant = with.get("home")
			if want.is_empty() or home is not int:
				return "Pick something they should bring"
			if int(row.get("home", 0)) > 0:
				return "Somebody helps here already" if shop else "Somebody works for this chest already"
			var no := why_not(home, p)
			if not no.is_empty():
				return no
			var record: Dictionary = world.neighbours.homes[home]
			p.data["hired"] = {"home": home, "who": record.who, "want": want, "pay": int(row.get("pay", 0)) + paid, "worked": 0, "why": "", "load": {}, "brought": {}, "day": 0}
			jobs[home] = p.id
			_says(home, PrintShopData.pick(PrintHelper.YES, home) if shop else HiredData.YES[posmod(home, HiredData.YES.size())] % HiredData.name_of(want[0]).to_lower())
			if shop and not p.data.has("owner"):
				p.data["owner"] = Cafe.key_of(peer)
			if HiredData.FISH in want:
				world.cafe.stock.room.ask(p, true)      # what else would it be for
		"want":
			var want := HiredData.tidy_want(with.get("want"))
			if row.is_empty() or want.is_empty() or shop:
				return "That won't work"
			# Dearer things from now on: the rest of today's wage is due as well.
			var more := HiredData.wage(want) - int(row.get("wage", 0)) if int(row.worked) == Clock.day() else 0
			if more > int(row.pay):
				return "Pay another day first. That's $%d a day" % HiredData.wage(want)
			if more > 0:
				row.pay = int(row.pay) - more
				row["wage"] = HiredData.wage(want)
			row.want = want
			row.why = ""
		"pay":
			if row.is_empty() or paid <= 0:
				return "That won't work"
			if int(row.pay) + paid > HiredData.TIN:
				return "That's enough for now"
			row.pay = int(row.pay) + paid
			row.why = ""
		"let_go":
			if row.is_empty():
				return "That won't work"
			out.back = int(row.pay)
			var home := int(row.home)
			world.print_shop.helper.let_go(p, peer)
			_put_load(p)
			p.data.erase("hired")
			jobs.erase(home)
			if home > 0:
				_says(home, HiredData.LET_GO)
				_end(home)
		_:
			return "That won't work"
	world.base._tell(p)
	return ""


## Who could be asked, for the window: home ids. Everybody's copy knows.
func free_hands(p: Base.Piece) -> Array:
	return world.neighbours.homes.keys().filter(func(home: int) -> bool: return why_not(home, p).is_empty())


func why_not(home: int, p: Base.Piece) -> String:
	var record: Dictionary = world.neighbours.homes.get(home, {})
	if record.is_empty() or record.get("leaving", false):
		return "They can't right now"
	var name_: String = CafePeople.name_of(record.who)
	if world.cafe.staff.place_of(home) > 0:
		return "%s works at the restaurant" % name_
	for other: Base.Piece in world.base.pieces.values():
		if other.data.has("hired") and int(other.data.hired.home) == home and other != p:
			return ("%s helps in the print shop" if other.kind == PrintData.COUNTER else "%s works for another chest") % name_
	if record.at.distance_to(p.pos) > HiredData.COMMUTE:
		return "That's too far for %s to walk every day" % name_
	return ""


## The chest is taken down: the rest of the pay goes to whoever did it.
func chest_gone(peer: int, p: Base.Piece) -> void:
	var row := HiredData.row_of(p)
	if row.is_empty():
		return
	world.print_shop.helper.let_go(p, peer)
	if int(row.pay) > 0:
		_answer.rpc_id(peer, "", int(row.pay))
	jobs.erase(int(row.home))
	_end(int(row.home))


func _says(home: int, words: String) -> void:
	world.neighbours._greet.rpc(home, words)


# ------------------------------------------------------------------ the day

func _shift(home: int) -> void:
	var p: Base.Piece = world.base.pieces.get(jobs[home])
	var record: Dictionary = world.neighbours.homes.get(home, {})
	if p == null or not p.data.has("hired") or record.is_empty():
		return
	if crew.has(home):
		return
	var part := Clock.part()
	if part < HiredData.FROM or part > HiredData.UNTIL or int(p.data.hired.get("done", 0)) == Clock.day() or not _may_start(home, record):
		return
	var row: Dictionary = p.data.hired
	if int(row.worked) != Clock.day():
		var wage := HiredData.wage(row.want)
		if int(row.pay) < wage:
			_why(p, "pay")
			return
		row.pay = int(row.pay) - wage
		row["wage"] = wage
		row.worked = Clock.day()
		row.why = ""
		row.brought = {}
		row.day = Clock.day()
		world.base._tell(p)
	# In the boat when the game was closed: home, and over again.
	var pose := NeighbourPose.read(record.plan)
	if record.plan.get("away", false) or pose.job == NeighbourPose.BOAT:
		world.neighbours._is_home(home)
		return
	record.phase = ""
	crew[home] = {"home": home, "chest": p.id, "who": record.who, "step": "", "t": 0.0, "rest": 0.0}


func _may_start(home: int, record: Dictionary) -> bool:
	var n := world.neighbours
	return not record.get("out", false) and not record.leaving and record.phase not in ["rowing", "arriving", "to_boat", "rowing_home"] \
		and Clock.now / Clock.DAY >= float(record.get("chat_until", 0.0)) \
		and not n.company.busy(home) and not n.world.outings.keeps(home)


func _end(home: int) -> void:
	if not crew.has(home):
		return
	crew.erase(home)
	world.neighbours.company.send_home(home)


## Somebody talks to them: they stop, turn round, and go on afterwards.
func pause(home: int, to: Vector3) -> void:
	var c: Dictionary = crew.get(home, {})
	if c.is_empty() or c.step in ["row", "away", "fish", "back", "swim"]:
		return
	var at := _at(c)
	_plan(c, NeighbourPose.still(at, NeighbourPose.WAIT, 0, to - at))
	c.rest = 7.0
	_next(c, "")


func _at(c: Dictionary) -> Vector3:
	return NeighbourPose.read(world.neighbours.homes[c.home].plan).at


func _there(c: Dictionary) -> bool:
	return NeighbourPose.finished(world.neighbours.homes[c.home].plan)


func _next(c: Dictionary, step: String) -> void:
	c.step = step
	c.t = 0.0


## Every plan carries the tool in their paw and what's in the sack, so all can draw it.
func _plan(c: Dictionary, plan: Dictionary) -> void:
	var row := HiredData.row_of(world.base.pieces.get(c.chest))
	if c.has("tool"):
		plan["gear"] = c.tool
	if not row.get("load", {}).is_empty():
		plan["load"] = row.load.keys()[0]
	if c.has("moored"):
		plan["moored"] = c.moored
	if world.base.pieces.has(c.chest) and world.base.pieces[c.chest].kind == PrintData.COUNTER:
		plan["shop"] = true                        # an apron, and what they carry: src/printing/print_shop_view.gd
	world.neighbours._set_plan(c.home, plan)


func _go(c: Dictionary, trail: Dictionary, job: String, face: Vector3, pace := 1.75) -> void:
	_plan(c, NeighbourPose.make(trail, job, 0, face, pace))


func _site(p: Base.Piece) -> CafeSite:
	var s := CafeSite.new()
	s.setup(world.base, world.neighbours.rooms, world.neighbours.walk, p)
	s.under = world.base.is_room(NeighbourRoom.cell_at(p.pos)) and p.pos.y < 0.0
	return s


func _work(c: Dictionary, delta: float) -> void:
	var p: Base.Piece = world.base.pieces.get(c.chest)
	var record: Dictionary = world.neighbours.homes.get(c.home, {})
	if p == null or not p.data.has("hired") or record.is_empty() or record.leaving:
		_end(c.home)
		return
	if float(c.rest) > 0.0:
		c.rest = float(c.rest) - delta
		return
	c.t = float(c.t) + delta
	var row: Dictionary = p.data.hired
	if p.kind == PrintData.COUNTER:
		world.print_shop.helper.work(c, p, row)
		return
	match String(c.step):
		"":
			_decide(c, p, row)
		"to_node":
			if not world.harvest.is_there(c.node):
				_next(c, "")                       # somebody was quicker
			elif _there(c):
				_next(c, "hit")
		"hit":
			_hit(c, p, row)
		"to_chest":
			if _there(c) and c.t > 0.3:
				_next(c, "pour")
		"pour":
			if c.t > HiredData.POUR:
				if _put_load(p):
					_why(p, "")
				else:
					if row.why != "full":
						_says(c.home, HiredData.FULL)
					_why(p, "full")
					c.rest = 6.0
				_plan(c, NeighbourPose.still(_at(c), NeighbourPose.WAIT, 0, p.pos - _at(c)))
				_next(c, "")
		"to_boat":
			if _there(c):
				_cast_off(c)
		"row":
			if _there(c) and c.item == HiredData.FISH:
				_plan(c, NeighbourPose.still(_at(c), NeighbourPose.AFLOAT, 0, c.way.sea - c.way.dock))
				_next(c, "fish")
			elif _there(c):
				_vanish(c)
		"away", "fish":
			if c.t > float(HiredData.BRINGS[c.item].out):
				if c.item == HiredData.FISH:
					_catch(row, p)
				else:
					_give(row, c.item, int(HiredData.BRINGS[c.item].sea))
				_come_back(c, p)
		"back":
			if _there(c):
				_step_ashore(c, p)


func _late() -> bool:
	return Clock.part() > HiredData.UNTIL or Clock.part() < HiredData.FROM


func _held(load: Dictionary) -> int:
	var n := 0
	for item: String in load:
		n += int(load[item])
	return n


func _decide(c: Dictionary, p: Base.Piece, row: Dictionary) -> void:
	if c.t < 0.4:
		return
	c.erase("node")
	if int(row.worked) != Clock.day():         # a night went by while they were out: a new day, a new wage
		_end(c.home)
		return
	var load: Dictionary = row.load
	var carries := HiredData.sort_of(load.keys()[0]) if not load.is_empty() else ""
	if not carries.is_empty() and (_late() or _held(load) >= int(HiredData.BRINGS[carries].load)):
		_bring(c, p)
		return
	if _late():
		if randf() < 0.7:
			_says(c.home, HiredData.TIRED[posmod(int(c.home) + Clock.day(), HiredData.TIRED.size())])
		_end(c.home)
		return
	# What the chest has least of. With something in the sack already, more of the same.
	var items: Dictionary = p.data.get("items", {})
	var want: Array = row.want.duplicate()
	want.sort_custom(func(a: String, b: String) -> bool: return HiredData.count(items, a) < HiredData.count(items, b))
	if not carries.is_empty():
		want = [carries]
	else:
		var full := not Base.store_put(items, {want[0]: 1}, Base.CHEST_SLOTS).is_empty() if want[0] == HiredData.FISH else false
		want = want.filter(func(one: String) -> bool: return _has_room(items, one))
		if want.is_empty():
			_why(p, "enough" if full else "full")
			_wait(c, p)
			return
	var item: String = want[0]
	if c.get("item", "") != item:
		c.item = item
		c["tried"] = 0
	var node := _nearest(c, p, item) if int(c.get("tried", 0)) < 6 else -1
	if node >= 0:
		if not _set_out(c, node):
			_no_way[node] = world.neighbours._layout
			c.tried = int(c.tried) + 1             # one look each time, so nobody waits for it
		return
	c.tried = 0
	if not carries.is_empty():
		_bring(c, p)
	elif Clock.part() < HiredData.LAST_TRIP:
		_to_boat(c, p)
	else:
		row["done"] = Clock.day()              # nothing more to find before it gets dark
		_end(c.home)


## For a whole load of it. Fish take a slot for every kind, so one free slot is enough to go on.
func _has_room(items: Dictionary, sort: String) -> bool:
	if sort == HiredData.FISH and HiredData.count(items, sort) >= HiredData.FISH_MOST:
		return false
	return not Base.store_put(items, {sort: HiredData.BRINGS[sort].load}, Base.CHEST_SLOTS).is_empty()


## By the chest, looking at it.
func _wait(c: Dictionary, p: Base.Piece) -> void:
	c.rest = 5.0
	c.erase("tool")
	if _at(c).distance_to(p.pos) > 3.0:
		var trail := _site(p).way_to(p, _at(c))
		if not trail.is_empty():
			_go(c, trail, NeighbourPose.WAIT, p.pos - trail.points[-1])
			return
	_plan(c, NeighbourPose.still(_at(c), NeighbourPose.WAIT, 0, p.pos - _at(c)))


# ------------------------------------------------------------------ ashore

func _gives(item: String) -> PackedInt32Array:
	if _by_item.is_empty():
		for i in world.harvest.kinds.size():
			for one: String in HiredData.BRINGS:
				if world.harvest.kinds[i] in HiredData.BRINGS[one].land:
					var all: PackedInt32Array = _by_item.get(one, PackedInt32Array())
					all.append(i)
					_by_item[one] = all
	return _by_item.get(item, PackedInt32Array())


func _nearest(c: Dictionary, p: Base.Piece, item: String) -> int:
	var at := _at(c)
	var taken := crew.values().filter(func(o: Dictionary) -> bool: return o.home != c.home and o.has("node")).map(func(o: Dictionary) -> int: return o.node)
	var best := -1
	var gap := INF
	for i in _gives(item):
		var spot := world.harvest.spots[i]
		if spot.y < 0.2 or not world.harvest.is_there(i) or i in taken or spot.distance_squared_to(p.pos) > HiredData.AROUND ** 2 \
				or int(_no_way.get(i, -1)) == world.neighbours._layout:
			continue
		var d := spot.distance_squared_to(at)
		if d < gap:
			gap = d
			best = i
	return best


func _set_out(c: Dictionary, node: int) -> bool:
	var h := world.harvest
	var spot := h.spots[node]
	var kind: String = h.kinds[node]
	var away := 2.0 * h._nodes[node].scale.x if kind == "boulder" else (1.1 if h.KINDS[kind].tool == "axe" else 0.75)
	var at := _at(c)
	var first := atan2(at.z - spot.z, at.x - spot.x)
	for turn: float in [0.0, 0.8, -0.8, 1.7, -1.7]:
		var to := spot + Vector3(cos(first + turn), 0, sin(first + turn)) * away
		to.y = world.terrain.height(to.x, to.z)
		if to.y < 0.12 or absf(to.y - spot.y) > 0.9 or world.base.covers(to, 0.4):
			continue
		var trail := world.neighbours.walk.route(at, to)
		if trail.is_empty():
			continue
		var tool: String = h.KINDS[kind].tool
		if tool.is_empty():
			c.erase("tool")
		else:
			c["tool"] = tool
		c["node"] = node
		_go(c, trail, NeighbourPose.WORK, spot - to)
		_next(c, "to_node")
		return true
	return false


func _hit(c: Dictionary, p: Base.Piece, row: Dictionary) -> void:
	var h := world.harvest
	if not h.is_there(c.node):
		_next(c, "")
		return
	var tool: bool = not String(h.KINDS[h.kinds[c.node]].tool).is_empty()
	if c.t < (HiredData.HIT if tool else HiredData.PICK_UP):
		return
	c.t = 0.0
	if not h.work_on(c.node):
		return
	_give(row, c.item, int(h.KINDS[h.kinds[c.node]].gives.get(c.item, 1)))
	_why(p, "")
	_plan(c, NeighbourPose.still(_at(c), NeighbourPose.WAIT, 0, h.spots[c.node] - _at(c)))
	c.erase("node")
	_next(c, "")


func _give(row: Dictionary, item: String, n: int) -> void:
	row.load[item] = int(row.load.get(item, 0)) + n


## What was on the line this time, cleaned on the way home. What the nearest restaurant is short of
## bites first, what there's plenty of in this chest hardly ever.
func _catch(row: Dictionary, p: Base.Piece) -> void:
	var stock := world.cafe.stock
	var asked := {}
	var place := stock.room.place_near(p)
	if place != 0:
		for id: String in StockNeeds.likes(world.cafe.places[place].menu):
			asked[id] = true
		asked.merge(stock.asked_for(place, world.cafe.site(place)))
	var able := stock.fisher.kinds(HiredData.FISH_DEEP, 0.0, HiredData.FISH_DEAREST, asked)
	var items: Dictionary = p.data.get("items", {})
	for n in int(HiredData.BRINGS[HiredData.FISH].sea):
		var sum := 0.0
		var share := {}
		for i: int in able:
			var item := Cookbook.chopped("catch:" + str(FishDB.get_species(i).id))
			if Items.LIST.has(item):
				share[item] = float(able[i]) / (1.0 + 0.35 * (int(items.get(item, 0)) + int(row.load.get(item, 0))))
				sum += share[item]
		var pick := randf() * sum
		for item: String in share:
			pick -= share[item]
			if pick <= 0.0:
				_give(row, item, 1)
				break


func _bring(c: Dictionary, p: Base.Piece) -> void:
	var trail := _site(p).way_to(p, _at(c))
	if trail.is_empty():
		_why(p, "way")
		c.rest = 5.0
		return
	c.erase("tool")
	_go(c, trail, NeighbourPose.WAIT, p.pos - trail.points[-1])
	_next(c, "to_chest")


## All of it, or as much as there's room for. True when the sack is empty.
func _put_load(p: Base.Piece) -> bool:
	var row: Dictionary = p.data.hired
	if row.load.is_empty():
		return true
	var items: Dictionary = p.data.get("items", {})
	var moved := false
	for item: String in row.load.keys():
		var n := int(row.load[item])
		var put := n
		var after := Base.store_put(items, {item: put}, Base.CHEST_SLOTS)
		while after.is_empty() and put > 1:
			put -= 1
			after = Base.store_put(items, {item: put}, Base.CHEST_SLOTS)
		if after.is_empty():
			continue
		items = after
		moved = true
		var sort := HiredData.sort_of(item)
		row.brought[sort] = int(row.brought.get(sort, 0)) + put
		if put == n:
			row.load.erase(item)
		else:
			row.load[item] = n - put
	if moved:
		p.data["items"] = items
		PackOrder.settle_chest(p)
		world.base._tell(p)
	return p.data.hired.load.is_empty()


# ------------------------------------------------------------------ out in the boat

func _to_boat(c: Dictionary, p: Base.Piece) -> void:
	var n := world.neighbours
	var record: Dictionary = n.homes[c.home]
	var at := _at(c)
	c.erase("tool")
	if record.has("dock"):                    # their own boat lies here
		var trail := n.walk.route(at, record.landing)
		if not trail.is_empty():
			_walk_off(c, {"kind": "own", "dock": record.dock, "land": record.landing, "sea": record.sea}, trail)
			return
	for way: Dictionary in ways.of(_site(p), p, n._layout):
		if way.kind != "foot" and (not n._boat_fits(way.dock) or not world.cafe.guests._berth_free(way.dock)):
			continue
		var trail := n.walk.route(at, way.land)
		if trail.is_empty():
			continue
		if way.kind not in ["swim", "foot"]:       # from now on it's where their boat lies
			record["dock"] = way.dock
			record["sea"] = way.sea
			record["landing"] = way.land
		_walk_off(c, way, trail)
		return
	_why(p, "way")
	_wait(c, p)


func _walk_off(c: Dictionary, way: Dictionary, trail: Dictionary) -> void:
	c["way"] = way
	var pace := 1.75
	if way.kind == "swim":
		var swim: PackedVector3Array = way.swim.duplicate()
		swim.reverse()
		trail.points.append_array(swim)
		c["moored"] = way.dock
		pace = CafeGuests.SWIM
	elif way.kind != "foot":
		trail.points.append(way.dock)
	_go(c, trail, NeighbourPose.VISIT, way.sea - way.land, pace)
	_next(c, "to_boat")


func _far(way: Dictionary) -> Vector3:
	return way.sea + (way.sea - way.dock).normalized() * 16.0


func _cast_off(c: Dictionary) -> void:
	var way: Dictionary = c.way
	if way.kind == "foot":
		if not world.neighbours._unseen(way.land) and c.t < NeighbourPose.elapsed(world.neighbours.homes[c.home].plan) + 12.0 and c.t < 90.0:
			return
		_vanish(c)
		return
	c.erase("moored")
	_go(c, {"points": PackedVector3Array([way.dock, way.sea, _far(way)]), "doors": {}}, NeighbourPose.BOAT, Vector3.FORWARD, 2.72)
	_next(c, "row")


func _vanish(c: Dictionary) -> void:
	var plan := NeighbourPose.still(_at(c), NeighbourPose.BOAT if c.way.kind != "foot" else NeighbourPose.WAIT)
	plan["away"] = true
	_plan(c, plan)
	_next(c, "away")


func _come_back(c: Dictionary, p: Base.Piece) -> void:
	var way: Dictionary = c.way
	if way.kind == "foot":
		_step_ashore(c, p)
		return
	_go(c, {"points": PackedVector3Array([_far(way), way.sea, way.dock]), "doors": {}}, NeighbourPose.BOAT, way.land - way.dock, 2.72)
	_next(c, "back")


func _step_ashore(c: Dictionary, p: Base.Piece) -> void:
	var way: Dictionary = c.way
	var trail := _site(p).way_to(p, way.land)
	if trail.is_empty():
		trail = {"points": PackedVector3Array([way.land]), "doors": {}}
	var front := PackedVector3Array()
	if way.kind == "swim":
		front = way.swim.duplicate()
		c["moored"] = way.dock
	elif way.kind != "foot":
		front.append(way.dock)
	var points: PackedVector3Array = trail.points
	var doors := {}
	for i: int in trail.doors:
		doors[i + front.size()] = trail.doors[i]
	front.append_array(points)
	_go(c, {"points": front, "doors": doors}, NeighbourPose.WAIT, p.pos - points[-1], CafeGuests.SWIM if way.kind == "swim" else 1.75)
	c.erase("way")
	_next(c, "to_chest" if points.size() > 1 else "")


# ------------------------------------------------------------------ bunk beds

## Host, at bedtime: whoever works for you, here or in the restaurant, takes a free bunk nearby.
func tuck_in(home: int, record: Dictionary, at: Vector3) -> bool:
	if chest_of(home) == 0 and world.cafe.staff.place_of(home) == 0 or record.leaving:
		return false
	var taken := {}
	for other: int in world.neighbours.homes:
		var plan: Dictionary = world.neighbours.homes[other].plan
		if other != home and plan.job == NeighbourPose.SLEEP and plan.has("lie"):
			taken["%d:%d" % [plan.target, plan.lie]] = true
	var beds := world.base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == HiredData.BUNK and p.pos.distance_to(at) < HiredData.BUNK_REACH)
	var mine: int = record.get("bunk", 0)
	beds.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool:
		return a.id == mine if (a.id == mine) != (b.id == mine) else a.pos.distance_squared_to(at) < b.pos.distance_squared_to(at))
	for p: Base.Piece in beds:
		for tier in 2:
			if taken.has("%d:%d" % [p.id, tier]):
				continue
			var trail := _site(p).way_to(p, at)
			if trail.is_empty():
				break
			var plan := NeighbourPose.make(trail, NeighbourPose.SLEEP, p.id, p.pos - trail.points[-1])
			plan["lie"] = tier
			record.phase = "sleep"
			record["bunk"] = p.id
			world.neighbours._set_plan(home, plan)
			return true
	return false
