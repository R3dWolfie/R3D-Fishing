class_name CafeStaff
extends RefCounted
## Neighbours who work with you. Hand one a tray, a prep pan, a cloth, a bell or a foam jug and that's
## their job: they put on an apron, walk, carry, cook on the real stove and wipe real tables. The host
## gives each one the next thing to do; the walking is the neighbours' own.

const JOBS := {CafeData.TRAY: "serve", Cookbook.PREP_PAN: "cook", CafeData.CLOTH: "clear", CafeData.BELL: "greet", StockData.ROD: StockData.JOB, StockData.LONG_ROD: StockData.JOB, ElectricData.FOAM_JUG: Barista.JOB}
const MOST := 5
const LEVELS := [0, 8, 26, 70]
const LEVEL_WORDS := ["learning", "handy", "good at it", "a natural"]
const WAGE := 12
const WAGE_STEP := 4
const COMMUTE := 70.0               # they live close by
const MANNERS := 9.0                # seconds a player near the pass gets to serve first

var cafe: Cafe
var crew := {}                      # home id: who is on duty right now and what they're doing
var _rested := {}                   # home id: Clock.now they may start again


func reset() -> void:
	crew.clear()
	_rested.clear()


func woke() -> void:
	crew.clear()


func busy(home: int) -> bool:
	if crew.has(home):
		return true
	for v: Dictionary in cafe.visits.values():
		if int(v.home) == home:
			return true
	return false


## The restaurant this neighbour works at, 0 for none. Everybody's copy knows, from the crew.
func place_of(home: int) -> int:
	for id: int in cafe.places:
		if cafe.places[id].get("staff", {}).has(home):
			return id
	return int(crew.get(home, {}).get("place", 0))


func row_of(home: int) -> Dictionary:
	var id := place_of(home)
	return cafe.places[id].get("staff", {}).get(home, {}) if cafe.places.has(id) else {}


static func level(row: Dictionary) -> int:
	var xp := int(row.get("xp", {}).get(row.get("job", ""), 0))
	var n := 0
	for i in LEVELS.size():
		if xp >= int(LEVELS[i]):
			n = i
	if CafePeople.TALENTS.get(row.get("who", ""), "") == row.get("job", "") or row.get("job", "") == StockData.JOB and StockFisher.talent(row.get("who", "")) or row.get("job", "") == Barista.JOB and Barista.talent(row.get("who", "")):
		n += 1
	return mini(n, LEVELS.size() - 1)


static func wage(row: Dictionary) -> int:
	return WAGE + WAGE_STEP * level(row)


func _duty(id: int, job: String) -> Array:
	return crew.values().filter(func(c: Dictionary) -> bool: return c.place == id and c.job == job)


## Can the place look after guests with nobody around?
func can_run(id: int, s: CafeSite) -> bool:
	if _duty(id, "serve").is_empty() and not cafe.belt.serves(s) and not cafe.lively.train.serves(s):
		return false
	if not _duty(id, "cook").is_empty():
		return true
	for line: Dictionary in cafe.places[id].menu:
		if CafePass.count(s.counter, line.dish) > 0:
			return true
	return false


## Somebody with a bell at the door brings guests sooner.
func call_in(id: int) -> float:
	var best := 1.0
	for c: Dictionary in _duty(id, "greet"):
		best = minf(best, 0.82 - 0.05 * level(cafe.places[id].staff[c.home]))
	return best


# ------------------------------------------------------------------ asking somebody

func hire(peer: int, id: int, home: int, item: String, reply: Dictionary) -> String:
	var n := cafe.world.neighbours
	var record: Dictionary = n.homes.get(home, {})
	var rec: Dictionary = cafe.places.get(id, {})
	var job: String = JOBS.get(item, "")
	if record.is_empty() or record.leaving or rec.is_empty() or job.is_empty():
		return "They can't right now"
	var who: String = record.who
	var name_: String = CafePeople.name_of(who)
	if cafe.world.hired.chest_of(home) > 0:
		return ("%s helps in the print shop" if cafe.world.base.piece_of(cafe.world.hired.chest_of(home)).kind == PrintData.COUNTER else "%s gathers for one of your chests") % name_
	if n._stage(n.home_room(record)) == "sleep" and not crew.has(home):
		return "%s is off to bed. Ask in the morning" % name_
	if record.at.distance_to(cafe.world.base.pieces[id].pos) > COMMUTE:
		return "That's too far for %s to walk every day" % name_
	if job == StockData.JOB and CafeStock.aboard(id):
		return CafeStock.NOT_ABOARD
	var s := cafe.site(id)
	if s == null or s.counter == null:
		return "Build a pass first. That's where helpers bring and fetch plates" if job != StockData.JOB else "Build a pass first. Helpers are paid from its till"
	if job == Barista.JOB and not Barista.no(s).is_empty():
		return Barista.no(s)
	var works := place_of(home)
	if works > 0 and works != id:
		return "%s works at %s" % [name_, Cafe.called(cafe.places[works])]
	var row: Dictionary = rec.staff.get(home, {})
	if row.is_empty() and rec.staff.size() >= cafe.staff_most(s):
		return "The kitchen's full of paws already"
	if row.get("tool", "") == item:          # a better rod is still the same job
		return "%s has one of those already" % name_
	if not row.is_empty():
		reply.give = row.tool                 # the old thing comes back
		if job != StockData.JOB:
			cafe.stock.fisher.leaves(id, row)
	else:
		row = {"who": who, "xp": {}, "owed": 0, "thanked": 0, "since": Clock.day(), "worked": 0}
	row.job = job
	row.tool = item
	rec.staff[home] = row
	if String(rec.owner).is_empty():
		rec.owner = Cafe.key_of(peer)
		rec.owner_name = Net.name_of(peer).left(16)
	crew.erase(home)
	_rested.erase(home)
	var gifted: bool = CafePeople.TALENTS.get(who, "") == job or job == StockData.JOB and StockFisher.talent(who) or job == Barista.JOB and Barista.talent(who)
	cafe._says.rpc(0, home, StockData.YES_LONG if item == StockData.LONG_ROD else (CafeWords.TALENT[job] if gifted else CafeWords.YES[job]))
	cafe.tell(id)
	return ""


func let_go(peer: int, home: int) -> void:
	var id := place_of(home)
	if not cafe.places.has(id) or not cafe.places[id].staff.has(home):
		return
	var rec: Dictionary = cafe.places[id]
	var row: Dictionary = rec.staff[home]
	_pay_one(rec, row, true)
	cafe.stock.fisher.leaves(id, row)
	rec.staff.erase(home)
	_end_shift(home)
	cafe.world.base._give.rpc_id(peer, {row.tool: 1})
	cafe._says.rpc(0, home, CafeWords.LET_GO % Items.name_of(row.tool).to_lower())
	cafe.tell(id)


func thank(peer: int, home: int) -> bool:
	var row := row_of(home)
	if row.is_empty() or int(row.thanked) == Clock.day():
		return false
	row.thanked = Clock.day()
	_practice(row, 2)
	cafe.world.neighbours.talk.friend(peer, row.who)
	cafe._says.rpc(0, home, CafeWords.pick(CafeWords.THANKS, home + Clock.day()))
	return true


## The cards when you talk to somebody about their job.
func talk_about(talk: NeighbourTalk, peer: int, home: int, action: String, session: Dictionary) -> void:
	var row := row_of(home)
	if row.is_empty():
		talk._show.rpc_id(peer, {})
		return
	var name_ := CafePeople.name_of(row.who)
	match action:
		"cafe_work":
			var lvl := level(row)
			var words := "I'm %s, I'd say. It's $%d a day from the till." % [LEVEL_WORDS[lvl], wage(row)]
			if int(row.owed) > 0:
				words = "The till still owes me $%d. No hurry." % row.owed
			elif lvl < LEVELS.size() - 1:
				words += " I get a little quicker every day."
			var picks := []
			if int(row.thanked) != Clock.day():
				picks.append(talk._reply("Thank you for your work", "cafe_thank"))
			picks.append(talk._reply("You can stop working here", "cafe_letgo"))
			picks.append(talk._reply("Carry on", "close"))
			talk._card(peer, home, row.who, name_, words, picks, false, session.stock, session.fish)
		"cafe_thank":
			thank(peer, home)
			talk._show.rpc_id(peer, {})
		"cafe_letgo":
			talk._card(peer, home, row.who, name_, "Oh. Should I hand back the %s?" % Items.name_of(row.tool).to_lower(),
				[talk._reply("Yes. Thank you for everything", "cafe_sure"), talk._reply("No, stay", "close")], false, session.stock, session.fish)
		"cafe_sure":
			let_go(peer, home)
			talk._show.rpc_id(peer, {})


## They moved away: what they were given waits by the till.
func _gone(id: int, home: int) -> void:
	var rec: Dictionary = cafe.places[id]
	var tool: String = rec.staff[home].tool
	cafe.stock.fisher.leaves(id, rec.staff[home])
	rec.returns[tool] = int(rec.returns.get(tool, 0)) + 1
	rec.staff.erase(home)
	crew.erase(home)
	cafe._crew.rpc(home, {})
	cafe.tell(id)


func _practice(row: Dictionary, n := 1) -> void:
	row.xp[row.job] = int(row.xp.get(row.job, 0)) + n


# ------------------------------------------------------------------ wages

func _pay_one(rec: Dictionary, row: Dictionary, going := false) -> int:
	var due := int(row.owed)
	if int(row.worked) == int(rec.today.day) and int(row.get("paid", 0)) != int(rec.today.day):
		due += wage(row)
		row["paid"] = int(rec.today.day)          # one day, one wage, however often the sign turns
	row.worked = 0
	if due <= 0:
		return 0
	var paid := 0
	var keys: Array = rec.share.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return a == rec.owner and b != rec.owner)
	for key: String in keys:
		var part := mini(int(rec.share[key]), due - paid)
		rec.share[key] = int(rec.share[key]) - part
		paid += part
		if int(rec.share[key]) <= 0:
			rec.share.erase(key)
	row.owed = 0 if going else due - paid
	rec.today.wages = int(rec.today.wages) + paid
	return due - paid


## Everybody who worked today gets paid from the till. What's missing is owed, without a fuss.
func pay_day(id: int) -> String:
	var rec: Dictionary = cafe.places[id]
	var short := 0
	for home: int in rec.staff:
		short += _pay_one(rec, rec.staff[home])
	return CafeWords.UNPAID if short > 0 else ""


# ------------------------------------------------------------------ the shift

func _hours() -> bool:
	return Clock.part() > CafeData.OPENS and Clock.part() < CafeData.lights_out(cafe.world)


func tick(delta: float) -> void:
	var n := cafe.world.neighbours
	for id: int in cafe.places:
		var rec: Dictionary = cafe.places[id]
		for home: int in rec.staff.keys():
			var record: Dictionary = n.homes.get(home, {})
			if record.is_empty() or record.leaving:
				_gone(id, home)
				continue
			var should: bool = rec.open and id > 0 and _hours() and int(rec.staff[home].owed) < 40
			if should and not crew.has(home) and _may_start(home, record):
				crew[home] = {"home": home, "place": id, "who": record.who, "job": rec.staff[home].job, "step": "", "t": 0.0, "carry": [], "visit": 0, "task": {}, "act": ""}
				rec.staff[home].worked = Clock.day()
				record.phase = ""
				_tell(crew[home])
			elif not should and crew.has(home) and crew[home].step == "":
				_end_shift(home)
				if Clock.part() >= CafeData.lights_out(cafe.world):
					cafe._says.rpc(0, home, CafeWords.pick(CafeWords.DONE, home + Clock.day()))
	for c: Dictionary in crew.values():
		_work(c, delta)


## Not from their own doorstep over the water, or out of a boat: first they have to be here.
func _may_start(home: int, record: Dictionary) -> bool:
	return not record.get("out", false) and not cafe.world.neighbours.company.busy(home) and record.phase not in ["rowing", "arriving", "to_boat", "rowing_home"] and Clock.now > float(_rested.get(home, -1.0))


func _end_shift(home: int) -> void:
	if not crew.has(home):
		return
	_drop_task(crew[home])
	crew.erase(home)
	cafe._crew.rpc(home, {})
	cafe.world.neighbours.company.send_home(home)


func off_duty(id: int) -> void:
	for home: int in crew.keys():
		if crew[home].place == id:
			_end_shift(home)


func send_to(peer: int) -> void:
	for home: int in crew:
		cafe._crew.rpc_id(peer, home, view_of(crew[home]))


func view_of(c: Dictionary) -> Dictionary:
	var row: Dictionary = cafe.places[c.place].staff.get(c.home, {}) if cafe.places.has(c.place) else {}
	return {"home": c.home, "place": c.place, "who": c.who, "job": c.job, "carry": c.carry, "act": c.act, "level": level(row), "wage": wage(row), "line": c.get("line", {})}


func _tell(c: Dictionary) -> void:
	cafe._crew.rpc(c.home, view_of(c))


func _set_act(c: Dictionary, act: String, carry: Array) -> void:
	if c.act != act or c.carry != carry:
		c.act = act
		c.carry = carry
		_tell(c)


func _at(c: Dictionary) -> Vector3:
	return NeighbourPose.read(cafe.world.neighbours.homes[c.home].plan).at


func _there(c: Dictionary) -> bool:
	return NeighbourPose.finished(cafe.world.neighbours.homes[c.home].plan)


func _walk(c: Dictionary, to: Vector3, face: Vector3) -> bool:
	if not to.is_finite():
		return false
	var n := cafe.world.neighbours
	var from := _at(c)
	if from.distance_to(to) < 0.3:
		n._set_plan(c.home, NeighbourPose.still(from, NeighbourPose.WAIT, 0, face))
		return true
	var trail := n.walk.route(from, to)
	if trail.is_empty() and c.has("stood"):
		# Out of a tight corner the way they came in.
		var s := cafe.site(c.place)
		var p: Base.Piece = cafe.world.base.pieces.get(c.stood)
		if s != null and p != null:
			trail = s.way_from(p, to, from)
	return _set_off(c, trail, face)


func _set_off(c: Dictionary, trail: Dictionary, face: Vector3) -> bool:
	if trail.is_empty():
		return false
	c.erase("stood")
	var row: Dictionary = cafe.places[c.place].staff[c.home]
	var pace := 1.75 + 0.22 * level(row) + (0.25 if c.who == "brisk" else 0.0)
	cafe.world.neighbours._set_plan(c.home, NeighbourPose.make(trail, NeighbourPose.WAIT, 0, face, pace))
	return true


## Next to a guest's chair, or at the table when there's a free side.
func _go_beside(c: Dictionary, s: CafeSite, row: Dictionary) -> bool:
	if row.is_empty():
		return false
	var pieces := cafe.world.base.pieces
	return _go_to(c, s, pieces.get(row.seat), row.plate) or _go_to(c, s, pieces.get(row.table), row.plate)


## To a table, a chest or the sink, from whichever side there's room.
func _go_to(c: Dictionary, s: CafeSite, p: Base.Piece, eyes: Vector3) -> bool:
	if p == null:
		return false
	var trail := s.way_to(p, _at(c))
	if trail.is_empty():
		return false
	var points: PackedVector3Array = trail.points
	var off := _set_off(c, trail, (eyes - points[-1]).slide(Vector3.UP))
	c["stood"] = p.id
	return off


func _next(c: Dictionary, step: String) -> void:
	c.step = step
	c.t = 0.0


func _drop_task(c: Dictionary) -> void:
	# A plate in their paws goes back on the pass, food goes back where it came from.
	var s := cafe.site(c.place)
	if c.has("plate") and s != null and s.counter != null:
		var row: Dictionary = c.plate
		CafePass.put(s.counter, row.item, -1, row.by, CafePeople.name_of(c.who))
		if c.has("more"):
			CafePass.put(s.counter, c.more.plate.item, -1, c.more.plate.by, CafePeople.name_of(c.who))
		cafe.world.base._tell(s.counter)
	c.erase("plate")
	c.erase("more")
	c.erase("pile")
	if not c.task.is_empty():
		_food_back(c)
	c.task = {}
	c.visit = 0
	c["rest"] = Clock.now + 2.5               # a breath before trying again
	_next(c, "")


## Somebody talks to them: stop and turn round, then go on with what they were doing.
func pause(home: int, to: Vector3) -> void:
	var c: Dictionary = crew.get(home, {})
	if c.is_empty() or cafe.stock.fisher.stays(c):
		return
	var plan: Dictionary = cafe.world.neighbours.homes[home].plan
	if not c.has("resume"):
		var points: PackedVector3Array = plan.points
		c["resume"] = [points[-1], plan.face]
	c["quiet"] = Clock.now + 7.0
	var at := _at(c)
	cafe.world.neighbours._set_plan(home, NeighbourPose.still(at, NeighbourPose.WAIT, 0, to - at))


func _work(c: Dictionary, delta: float) -> void:
	if c.has("resume"):
		if Clock.now < float(c.quiet) and Clock.now > float(c.quiet) - 8.0:
			return
		var back: Array = c.resume
		c.erase("resume")
		if not _walk(c, back[0], back[1]):
			_drop_task(c)
		return
	c.t = float(c.t) + delta
	if not cafe.places.has(c.place) or not cafe.places[c.place].staff.has(c.home):
		_end_shift(c.home)
		return
	var s := cafe.site(c.place)
	var rest := float(c.get("rest", 0.0)) - Clock.now
	if s == null or s.counter == null or c.step == "" and rest > 0.0 and rest < 3.0:
		return
	if cafe.stock.room.work(c, s):          # on their way between the storage chest and the kitchen
		return
	match String(c.job):
		"serve": _serve(c, s)
		"clear": _clear(c, s)
		"greet": _greet(c, s)
		"cook": _cook(c, s)
		Barista.JOB: Barista.work(self, c, s)
		StockData.JOB: cafe.stock.fisher.work(c, s, delta)


## Waiting for something to do: at their post, looking at the room.
func _idle(c: Dictionary, post: Vector3, face: Vector3) -> void:
	_set_act(c, "", [])
	if c.step == "" and c.t >= 0.6 and cafe.stock.room.start(c):
		return
	if c.t < 0.6 or not post.is_finite():
		return
	if _there(c) and _at(c).distance_to(post) > 0.7 and not c.get("lost", false):
		c["lost"] = not _walk(c, post, face)
		c.t = 0.0
		if c.lost and _at_sea(_at(c)):          # in the boat when the shift began: home, and over again
			var home: int = c.home
			_end_shift(home)
			cafe.world.neighbours._is_home(home)


func _at_sea(at: Vector3) -> bool:
	var under := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.9, World.SOLID)
	return cafe.world.get_world_3d().direct_space_state.intersect_ray(under).is_empty()


# ------------------------------------------------------------------ with a tray

func _wanted_plate(id: int, s: CafeSite, c: Dictionary) -> Dictionary:
	var spoken := {}
	for other: Dictionary in crew.values():
		if other.home != c.home and int(other.visit) > 0 and other.job == "serve":
			spoken[other.visit] = true
			spoken[other.get("more", {}).get("visit", 0)] = true
	if c.has("plate"):
		spoken[c.visit] = true               # they carry that one already
	var best := {}
	var rung := Clock.now - float(cafe.places[id].get("rung", -100.0))
	var polite := cafe.rider_near(s.counter.pos, 5.0) and not (rung >= 0.0 and rung < 15.0)
	for v: Dictionary in cafe.of_place(id):
		if v.phase == "waiting" and not spoken.has(v.id) and not c.get("no_way", {}).has(v.id) and (not polite or float(v.wait) > MANNERS) \
			and CafePass.find(s.counter, v.dish) >= 0 and (best.is_empty() or v.wait > best.wait):
			best = v
	return best


func _serve(c: Dictionary, s: CafeSite) -> void:
	if ElectricStaff.pours(self, c, s):
		return
	if String(c.step) in Washer.STEPS:
		_clear(c, s)
		return
	var guest_side := s.before(s.counter, -1.12)
	if not guest_side.is_finite():
		guest_side = s.beside(s.counter, _at(c))
	match String(c.step):
		"":
			var v := _wanted_plate(c.place, s, c)
			if v.is_empty():
				if cafe.lively.washer.helps(c):
					_clear(c, s)
				elif not ElectricStaff.brews(self, c, s):
					_idle(c, guest_side, guest_side - s.counter.pos)
			elif _walk(c, guest_side, s.counter.pos - guest_side):
				c.visit = v.id
				_next(c, "fetch")
		"fetch":
			if not _there(c) or c.t < 0.4:
				return
			var v: Dictionary = cafe.visits.get(c.visit, {})
			var at := CafePass.find(s.counter, v.dish) if not v.is_empty() and v.phase == "waiting" else -1
			var row := s.place(v.key) if at >= 0 else {}
			if row.is_empty():
				_drop_task(c)
				return
			c.plate = CafePass.take(s.counter, CafePass.hot(s.counter)[at].item, at)
			cafe.world.base._tell(s.counter)
			_one_more(c, s)
			_set_act(c, "carry", [c.plate.item] + ([c.more.plate.item] if c.has("more") else []))
			if not _go_beside(c, s, row):
				c.get_or_add("no_way", {})[c.visit] = true      # that one is for you
				_drop_task(c)
				_set_act(c, "", [])
				return
			_next(c, "bring")
		"bring":
			if not _there(c) or c.t < 0.4:
				return
			var v: Dictionary = cafe.visits.get(c.visit, {})
			if v.is_empty() or v.phase != "waiting" or CafeMenu.key_of(c.plate.item) != v.dish:
				_walk(c, guest_side, s.counter.pos - guest_side)
				_next(c, "return")
				return
			var plate: Dictionary = c.plate
			c.erase("plate")
			cafe.guests.serve(v, plate.item, plate.by, "staff:%d" % c.home, plate.trim)
			_practice(cafe.places[c.place].staff[c.home])
			if c.has("more"):                 # and on to the next with the second plate
				c.plate = c.more.plate
				c.visit = c.more.visit
				c.erase("more")
				var next: Dictionary = cafe.visits.get(c.visit, {})
				_set_act(c, "carry", [c.plate.item])
				if next.is_empty() or not _go_beside(c, s, s.place(next.key)):
					_walk(c, guest_side, s.counter.pos - guest_side)
					_next(c, "return")
				else:
					_next(c, "bring")
				return
			_set_act(c, "", [])
			c.visit = 0
			_next(c, "")
		"return":
			if _there(c):
				_drop_task(c)
				_set_act(c, "", [])


## With a clean plate out of a dishwasher they take a second dish along, for somebody else who waits.
func _one_more(c: Dictionary, s: CafeSite) -> void:
	if cafe.lively.washer.spare(c.place) <= 0:
		return
	var v := _wanted_plate(c.place, s, c)
	if v.is_empty() or s.place(v.key).is_empty():
		return
	var at := CafePass.find(s.counter, v.dish)
	if at < 0 or not cafe.lively.washer.spend(c.place):
		return
	c["more"] = {"visit": v.id, "plate": CafePass.take(s.counter, CafePass.hot(s.counter)[at].item, at)}
	cafe.world.base._tell(s.counter)


# ------------------------------------------------------------------ with a cloth

func _clear(c: Dictionary, s: CafeSite) -> void:
	var sink := s.before(s.counter, 1.08)
	if not sink.is_finite():
		sink = s.beside(s.counter, _at(c))
	match String(c.step):
		"":
			var best := {}
			for row: Dictionary in cafe.left.values():
				if row.place == c.place and float(row.t) > 2.5 and (best.is_empty() or row.t > best.t) and not _spoken_table(c, row.table):
					best = row
			if best.is_empty():
				_idle(c, sink, s.counter.pos - sink)
				return
			if _go_beside(c, s, s.place(best.key)):
				c.task = {"table": best.table, "at": best.at}
				_next(c, "to_table")
		"to_table":
			if _there(c):
				_set_act(c, "wipe", [])
				_next(c, "wipe")
		"wipe":
			if c.t < 1.7 - 0.2 * level(cafe.places[c.place].staff[c.home]):
				return
			var plates: Array = []
			for id: int in cafe.left.keys():
				var row: Dictionary = cafe.left[id]
				if row.place == c.place and row.table == c.task.table:
					plates.append("empty")
					cafe.settle(id)
			if not plates.is_empty():
				_practice(cafe.places[c.place].staff[c.home])
				cafe._wipe.rpc(c.task.at)
			if cafe.lively.washer.after_table(c, s, plates.size()):
				return
			c.task = {}
			if c.job != "clear":              # whoever serves only had to bring them to the dishwasher
				_set_act(c, "", [])
				_next(c, "")
				return
			_set_act(c, "carry", plates)
			_walk(c, sink, s.counter.pos - sink)
			_next(c, "wash")
		"to_washer":
			cafe.lively.washer.arrives(c)
		"wash":
			if not _there(c):
				c.t = 0.0
				return
			_set_act(c, "wash", c.carry)
			if c.t > 1.8:
				_set_act(c, "", [])
				_next(c, "")


func _spoken_table(c: Dictionary, table: int) -> bool:
	return crew.values().any(func(o: Dictionary) -> bool: return o.home != c.home and o.job == "clear" and int(o.task.get("table", 0)) == table)


# ------------------------------------------------------------------ with a bell

func _greet(c: Dictionary, s: CafeSite) -> void:
	var post := s.before(s.sign_piece, 1.05)
	if not post.is_finite():
		post = s.beside(s.sign_piece, _at(c))
	match String(c.step):
		"":
			for v: Dictionary in cafe.of_place(c.place):
				if v.greeted or not v.phase in ["walking", "reading"]:
					continue
				var at: Vector3 = NeighbourPose.read(v.plan).at
				if at.distance_to(_at(c)) > 6.0:
					continue
				v.greeted = true
				cafe.world.neighbours._set_plan(c.home, NeighbourPose.still(_at(c), NeighbourPose.WAIT, 0, at - _at(c)))
				cafe._says.rpc(0, c.home, CafeWords.pick(CafeWords.HELLO, v.id))
				_practice(cafe.places[c.place].staff[c.home])
				_set_act(c, "ring", [])
				c.visit = v.id
				_next(c, "ring")
				return
			_idle(c, post, post - s.sign_piece.pos)
		"ring":
			var v: Dictionary = cafe.visits.get(c.visit, {})
			if c.t > 1.4:
				_set_act(c, "", [])
			if v.is_empty() or c.t > 14.0:
				c.visit = 0
				_next(c, "")
			elif v.phase == "seating" and c.t > 1.4:
				# Shows them to their table, a few steps ahead.
				var row := s.place(v.key)
				if _go_beside(c, s, row):
					_next(c, "lead")
				else:
					c.visit = 0
					_next(c, "")
		"lead":
			if _there(c) and c.t > 1.2:
				c.visit = 0
				_next(c, "")


# ------------------------------------------------------------------ with a pan

## The item in the chests that pays for an ingredient, "" for none. Cut food first: it's quicker.
static func from_stock(stock: Dictionary, need: String) -> String:
	var ids: Array = [need]
	if need == Honey.PLAIN:
		ids = Honey.kinds()
	for id: String in ids:
		for item: String in [Cookbook.chopped(id), id]:
			if int(stock.get(item, 0)) > 0:
				return item
	return ""


func _lane_free(stove: Base.Piece, lane: String, c: Dictionary) -> bool:
	if not KitchenRules.get_vessel(stove, lane).is_empty():
		return false
	return not crew.values().any(func(o: Dictionary) -> bool: return o.home != c.home and o.job == "cook" and int(o.task.get("stove", 0)) == stove.id and o.task.get("lane", "") == lane)


func _next_order(c: Dictionary, s: CafeSite) -> Dictionary:
	var ready := {}
	var waiting: Array = cafe.of_place(c.place).filter(func(v: Dictionary) -> bool: return v.phase == "waiting")
	waiting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.wait > b.wait)
	var why := ""
	for v: Dictionary in waiting:
		if not ready.has(v.dish):
			ready[v.dish] = CafePass.count(s.counter, v.dish)
			for o: Dictionary in crew.values():
				if o.place == c.place and (o.task.get("dish", "") == v.dish and o.home != c.home or o.has("plate") and CafeMenu.key_of(o.plate.item) == v.dish and int(o.visit) != int(v.id)):
					ready[v.dish] += 1
		if ready[v.dish] > 0:
			ready[v.dish] -= 1
			continue
		if not String(v.get("cook", "")).is_empty() or v.wait < 1.5:
			continue
		var lane := CafeMenu.vessel(v.dish)
		if lane == "slab":
			var cold := _cold_order(v.dish, s)
			if not cold.is_empty():
				return cold
			continue
		if lane in ElectricFood.VESSELS:
			var job := ElectricStaff.order(self, c, s, v.dish)
			if not job.is_empty():
				return job
		if not lane in ["pan", "pot"]:
			continue                         # the oven and the campfire are yours
		for stove: Base.Piece in ElectricStaff.stoves(cafe, s):
			var free_lane := ""
			for one: String in KitchenRules.lanes(stove.kind):
				if one.begins_with(lane) and free_lane.is_empty() and _lane_free(stove, one, c):
					free_lane = one
			if free_lane.is_empty():
				continue
			var stock := cafe.world.base.stock_near(stove.pos)
			var lit := ElectricStaff.heats(cafe, stove) if stove.kind == ElectricData.STOVE else KitchenRules.lit(stove) or int(stock.get("wood", 0)) + int(stock.get("charcoal", 0)) > 0
			if not lit:
				why = CafeWords.NO_WOOD if stove.kind != ElectricData.STOVE else ""
				continue
			var food: Array = []
			for need: String in CafeMenu.needs(v.dish):
				var item := from_stock(stock, need)
				if item.is_empty():
					why = CafeWords.NO_FOOD % Cookbook.name_of(need).to_lower()
					break
				stock[item] = int(stock[item]) - 1
				food.append({"item": item, "id": Items.LIST[item].get("ingredient", item), "cut": Items.LIST[item].has("ingredient") or item == "sea_salt"})
			if food.size() == CafeMenu.needs(v.dish).size():
				return {"dish": v.dish, "stove": stove.id, "lane": free_lane, "food": food, "had": false}
	if not why.is_empty() and Clock.now > float(c.get("moaned", -100.0)) + 40.0:
		c["moaned"] = Clock.now
		cafe._says.rpc(0, c.home, why)
	return {}


## A cold plate needs no fire, only what goes on it.
func _cold_order(dish: String, s: CafeSite) -> Dictionary:
	var stock := cafe.world.base.stock_near(s.counter.pos)
	var food: Array = []
	for need: String in CafeMenu.needs(dish):
		var item := from_stock(stock, need) if not need in ["soup", "bake:bread_loaf"] else ""
		if item.is_empty():
			return {}
		stock[item] = int(stock[item]) - 1
		food.append({"item": item, "id": Items.LIST[item].get("ingredient", item), "cut": Items.LIST[item].has("ingredient") or item == "sea_salt"})
	return {"dish": dish, "stove": s.counter.id, "lane": "slab", "food": food, "had": false}


func _food_back(c: Dictionary) -> void:
	if not c.task.get("had", false) or c.task.get("in_pan", false):
		return
	var stove: Base.Piece = cafe.world.base.pieces.get(c.task.get("stove", 0))
	if stove == null:
		return
	for row: Dictionary in c.task.food:
		for chest: Base.Piece in cafe.world.base.chests_near(stove.pos):
			var after := Base.store_put(chest.data.get("items", {}), {row.item: 1}, Base.room_in(chest))
			if not after.is_empty():
				chest.data["items"] = after
				cafe.world.base._tell(chest)
				break


func _cook(c: Dictionary, s: CafeSite) -> void:
	var base := cafe.world.base
	var skill := level(cafe.places[c.place].staff[c.home])
	var stove: Base.Piece = base.pieces.get(c.task.get("stove", 0))
	if c.step != "" and c.step != "to_pass" and stove == null:
		_drop_task(c)
		return
	if ElectricStaff.cook(self, c, s, stove):
		return
	match String(c.step):
		"":
			if c.t < 0.5:
				return
			if s.stoves.is_empty() and s.gear.is_empty():
				_idle(c, s.before(s.counter, 1.08), Vector3.FORWARD)
				return
			var task := _next_order(c, s)
			if task.is_empty():
				var first: Base.Piece = s.stoves[0] if not s.stoves.is_empty() else s.gear[0]
				var post := s.before(first, 1.2)
				if not post.is_finite():
					post = s.beside(first, _at(c))
				_idle(c, post, first.pos - post)
				return
			c.task = task
			if ElectricStaff.starts(self, c, s):
				return
			var chest := _chest_with(base.pieces[task.stove].pos, task.food[0].item)
			if chest != null and _go_to(c, s, chest, chest.pos):
				_next(c, "fetch")
			else:
				_drop_task(c)
		"fetch":
			if not _there(c) or c.t < 0.5:
				return
			var want := {}
			for row: Dictionary in c.task.food:
				want[row.item] = int(want.get(row.item, 0)) + 1
			if not base._pull(want, stove.pos):
				_drop_task(c)
				return
			c.task.had = true
			for row: Dictionary in c.task.food:
				cafe.places[c.place].today.food = int(cafe.places[c.place].today.food) + CafeMenu.value_of(row.id)
			_set_act(c, "carry", c.task.food.map(func(r: Dictionary) -> String: return r.item))
			var board := _board_near(stove.pos)
			var raw: int = c.task.food.find_custom(func(r: Dictionary) -> bool: return not r.cut and Items.LIST.has(Cookbook.chopped(r.id)))
			if skill > 0 and board != null and raw >= 0:
				if _go_to(c, s, base.table_at(board.pos), board.pos):
					c.task.board = board.id
					c.task.raw = raw
					_next(c, "to_board")
					return
			_to_stove(c, s, stove)
		"to_board":
			var board: Base.Piece = base.pieces.get(c.task.board)
			if board == null or board.data.has("board"):
				_to_stove(c, s, stove)
			elif _there(c):
				board.data.board = {"id": c.task.food[c.task.raw].id, "cuts": 0, "fish": {}}
				base._tell(board)
				_set_act(c, "chop", [])
				_next(c, "chop")
		"chop":
			var board: Base.Piece = base.pieces.get(c.task.board)
			if board == null or not board.data.has("board"):
				_to_stove(c, s, stove)
			elif int(board.data.board.cuts) >= KitchenRules.CUTS:
				if c.t < 0.45:
					return
				board.data.erase("board")
				base._tell(board)
				c.task.food[c.task.raw].cut = true
				_to_stove(c, s, stove)
			elif c.t > 0.42:
				board.data.board.cuts = int(board.data.board.cuts) + 1
				board.data.board.cut_at = Clock.now
				base._tell(board)
				c.t = 0.0
		"to_stove":
			if not _there(c) or c.t < 0.3:
				return
			if not KitchenRules.get_vessel(stove, c.task.lane).is_empty():
				_drop_task(c)                # somebody else was quicker
				return
			if not _keep_warm(stove):
				_drop_task(c)
				return
			for row: Dictionary in c.task.food:
				KitchenRules.add(stove, c.task.lane, row.id, row.cut)
			c.task.in_pan = true
			base._tell(stove)
			_set_act(c, "stir" if KitchenRules.is_pot(c.task.lane) else "fry", [])
			_next(c, "heat")
		"heat":
			_heat(c, s, stove, skill)
		"lay":
			if not _there(c):
				c.t = 0.0
				return
			_set_act(c, "chop", [])
			if c.t < 4.6 - 0.7 * skill:
				return
			var stars := 3 if skill > 0 or c.task.food.all(func(r: Dictionary) -> bool: return r.cut) else 2
			if CafePass.put(s.counter, Cookbook.meal(c.task.dish, stars), -1, cafe.places[c.place].owner, CafePeople.name_of(c.who)).is_empty():
				c.task.in_pan = true
				base._tell(s.counter)
				cafe._ring.rpc(c.place, s.counter.id)
				_practice(cafe.places[c.place].staff[c.home])
				_set_act(c, "", [])
				c.task = {}
				_next(c, "")
		"to_pass":
			if not _there(c) or c.t < 0.3:
				return
			var why := CafePass.put(s.counter, c.plate.item, -1, c.plate.by, CafePeople.name_of(c.who))
			if not why.is_empty():
				return                       # full: they wait with the plate in their paws
			c.erase("plate")
			base._tell(s.counter)
			cafe._ring.rpc(c.place, s.counter.id)
			_practice(cafe.places[c.place].staff[c.home])
			_set_act(c, "", [])
			c.task = {}
			_next(c, "")


func _to_stove(c: Dictionary, s: CafeSite, stove: Base.Piece) -> void:
	if ElectricStaff.is_ours(c.task.lane):
		ElectricStaff.walk(self, c, s, stove)
		return
	var to := s.before(stove, 1.12, KitchenRules.LONG_X.get(c.task.lane, 0.0) if stove.kind == KitchenRules.LONG else 0.0)
	if c.task.lane == "slab":
		_set_act(c, "carry", c.task.food.map(func(r: Dictionary) -> String: return r.item))
		if to.is_finite() and _walk(c, to, stove.pos - to) or _go_to(c, s, stove, stove.pos):
			_next(c, "lay")
		else:
			_drop_task(c)
		return
	if not to.is_finite():
		to = s.beside(stove, _at(c))
	_set_act(c, "carry", c.task.food.map(func(r: Dictionary) -> String: return Cookbook.chopped(r.id) if r.cut and Items.LIST.has(Cookbook.chopped(r.id)) else r.item))
	if _walk(c, to, stove.pos - to):
		_next(c, "to_stove")
	else:
		_drop_task(c)


func _keep_warm(stove: Base.Piece) -> bool:
	if stove.kind == ElectricData.STOVE:
		return ElectricStaff.heats(cafe, stove)
	if float(stove.data.get("fire_until", 0.0)) - Clock.now > 16.0:
		return true
	for fuel: String in ["wood", "charcoal"]:
		if cafe.world.base._pull({fuel: 1}, stove.pos):
			KitchenRules.refuel(stove, fuel)
			return true
	return KitchenRules.lit(stove)


## The same fire, the same golden edges and the same stars as when you cook.
func _heat(c: Dictionary, s: CafeSite, stove: Base.Piece, skill: int) -> void:
	var lane: String = c.task.lane
	var v := KitchenRules.get_vessel(stove, lane)
	if v.is_empty():
		c.task = {}                          # a player took it off the heat
		_set_act(c, "", [])
		_next(c, "")
		return
	if not KitchenRules.lit(stove) and not _keep_warm(stove):
		if c.t > 6.0:
			c.task = {}
			_set_act(c, "", [])
			_next(c, "")
		return
	var age := KitchenRules.age(stove, v)
	var done := KitchenRules.output(stove, lane)
	if not done.is_empty():
		if CafePass.spot_for(s.counter, done, cafe.places[c.place].owner) < 0:
			return
		stove.data.erase(lane)
		stove.data["card"] = Items.LIST[done].dish
		cafe.world.base._tell(stove)
		c.plate = {"item": done, "by": cafe.places[c.place].owner, "trim": ""}
		_set_act(c, "carry", [done])
		var to := s.before(s.counter, 1.08)
		if not to.is_finite():
			to = s.beside(s.counter, _at(c))
		_walk(c, to, s.counter.pos - to)
		_next(c, "to_pass")
		return
	if KitchenRules.is_pan(lane):
		# Somebody new is a little early with the flip now and then.
		var when := KitchenRules.GOLD + 0.4 if skill > 0 or int(c.home + Clock.now) % 3 == 0 else 1.8
		if not v.has("flip_heat") and age > when:
			v.flip_heat = age
			v.flip_at = Clock.now
			cafe.world.base._tell(stove)
	elif c.t > 1.1:
		c.t = 0.0
		if skill == 0 and int(v.get("turns", 0)) >= 1:
			return
		v.turns = int(v.get("turns", 0)) + 1
		v.caught = KitchenRules.caught(v, age)
		v.stir_heat = age
		v.stir_at = Clock.now
		v.spoon_was = v.get("spoon", 0.0)
		v.spoon = wrapf(float(v.spoon_was) + 1.9, -PI, PI)
		cafe.world.base._tell(stove)


func _chest_with(near: Vector3, item: String) -> Base.Piece:
	var best: Base.Piece
	for p: Base.Piece in cafe.world.base.chests_near(near):
		if int(p.data.get("items", {}).get(item, 0)) > 0 and (best == null or p.pos.distance_squared_to(near) < best.pos.distance_squared_to(near)):
			best = p
	return best


func _board_near(at: Vector3) -> Base.Piece:
	for p: Base.Piece in cafe.world.base.kitchen.boards.values():
		if p.pos.distance_to(at) < 6.0 and not p.data.has("board"):
			return p
	return null
