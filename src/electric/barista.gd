class_name Barista
extends RefCounted
## Somebody who makes the coffee. Hand a neighbour the foam jug and they stand at the machine, grind,
## pour, foam, draw a small picture and bring the cup. With one on duty whoever serves only carries
## plates. Every step is the host's, and all a cup goes through is in the machine's data, so everybody
## sees it happen. The walking is the neighbours' own, like for the rest of the staff.

const JOB := "brew"
const TALENTS := ["sol", "nell"]    # one blends tea, one paints signs
const GRINDS := 1.5
const FOAMS := 1.5
const DRAWS := 2.4
const PACE := [1.25, 1.0, 0.9, 0.8]   # of those, by how good they are
const FILLS := [0.74, 0.90, 0.90, 0.90]
const MANNERS := 8.0                # seconds a player at the machine gets to do it first
const SOON := 2.5
const LOW := 4                      # beans left when they fetch more
const MOANS := 75.0

const YES := "A jug. How much foam do you want?"
const TALENT := "Oh good. I can draw a fish on it."
const NO_MACHINE := "Put a coffee machine here first. That's what they work at"
const NO_SPARKS := "No sparks. I can't make coffee."
const NO_BEANS := "We're out of coffee beans."
const IN_THE_WAY := "There's a cup in the machine. Whose is it?"
const NO_WAY := "I can't get to the coffee machine."

static var _pictures: Array[String] = []


static func talent(who: String) -> bool:
	return who in TALENTS


## Why nobody can do this here, or "".
static func no(s: CafeSite) -> String:
	return "" if s != null and s.gear.any(func(p: Base.Piece) -> bool: return p.kind == ElectricData.COFFEE) else NO_MACHINE


# ------------------------------------------------------------------ pictures

## Each one line, so it could be drawn without lifting the jug. The first two are for beginners.
static func pictures() -> Array[String]:
	if _pictures.is_empty():
		var heart := PackedVector2Array()
		for i in 15:
			var a := TAU * i / 14.0
			heart.append(Vector2(0.60 * sin(a) ** 3, -0.50 * cos(a) + 0.19 * cos(2.0 * a) + 0.08 * cos(3.0 * a) - 0.04))
		var swirl := PackedVector2Array()
		for i in 16:
			swirl.append(Vector2.from_angle(i * 0.86) * (0.08 + 0.040 * i))
		var fish := PackedVector2Array([Vector2(0.72, -0.34), Vector2(0.40, 0.0), Vector2(0.12, 0.27), Vector2(-0.24, 0.34), Vector2(-0.56, 0.18), Vector2(-0.70, 0.0),
			Vector2(-0.56, -0.18), Vector2(-0.24, -0.34), Vector2(0.12, -0.27), Vector2(0.40, 0.0), Vector2(0.72, 0.34), Vector2(0.64, 0.0), Vector2(0.72, -0.34)])
		var leaf := PackedVector2Array([Vector2(0.0, 0.76), Vector2(0.0, 0.42), Vector2(-0.42, 0.22), Vector2(-0.48, -0.20), Vector2(-0.22, -0.56), Vector2(0.0, -0.74),
			Vector2(0.22, -0.56), Vector2(0.48, -0.20), Vector2(0.42, 0.22), Vector2(0.0, 0.42), Vector2(0.0, 0.05), Vector2(0.0, -0.42)])
		var star := PackedVector2Array()
		for i in 11:
			star.append(Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (0.74 if i % 2 == 0 else 0.32))
		var boat := PackedVector2Array([Vector2(0.0, 0.14), Vector2(0.0, -0.70), Vector2(0.48, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.18), Vector2(-0.64, 0.18), Vector2(-0.40, 0.52),
			Vector2(0.40, 0.52), Vector2(0.64, 0.18), Vector2(0.0, 0.18)])
		for line: PackedVector2Array in [heart, swirl, fish, leaf, star, boat]:
			_pictures.append(Drinks.write(line))
	return _pictures


static func picture(level: int, n: int) -> String:
	if level == 0 or level == 1 and n % 2 == 1:
		return ""
	return pictures()[posmod(n * 5 + 1, 2 if level == 1 else pictures().size())]


# ------------------------------------------------------------------ one of them at work

static func _level(staff: CafeStaff, c: Dictionary) -> int:
	return CafeStaff.level(staff.cafe.places[c.place].staff[c.home])


## The host, four times a second.
static func work(staff: CafeStaff, c: Dictionary, s: CafeSite) -> void:
	if String(c.step) in Washer.STEPS:
		staff._clear(c, s)                       # a cup left on the bar
		return
	var base := staff.cafe.world.base
	var p: Base.Piece = base.pieces.get(c.task.get("stove", 0))
	if c.step != "" and p == null:
		_stop(staff, c, null)
		return
	match String(c.step):
		"":
			_next(staff, c, s)
		"brew_fetch":
			if staff._there(c) and c.t > 0.6:
				_take_out(staff, c, s, p)
		"brew_fill":
			if staff._there(c) and c.t > 0.5:
				_put_in(staff, c, p)
		"brew_go":
			if staff._there(c) and c.t > 0.3:
				_start(staff, c, p)
		"brew_bring":
			_bring(staff, c)
		_:
			_cup(staff, c, s, p)


## Whatever it was, leave it. A bean that's ground and not used goes back in.
static func _stop(staff: CafeStaff, c: Dictionary, p: Base.Piece) -> void:
	var cup := Electric.cup(p) if p != null else {}
	if int(cup.get("by", 0)) == int(c.home):
		if float(cup.fill) <= 0.0:
			p.data.coffee.beans = int(p.data.coffee.get("beans", 0)) + 1
		p.data.coffee.erase("cup")
		staff.cafe.world.base._tell(p)
	c.erase("plate")
	staff._drop_task(c)
	staff._set_act(c, "", [])


## A machine nobody else of the staff is at, one on a bar first.
static func _pick(staff: CafeStaff, c: Dictionary, s: CafeSite) -> Base.Piece:
	var best: Base.Piece = null
	for p: Base.Piece in s.gear:
		if p.kind == ElectricData.COFFEE and not staff.crew.values().any(func(o: Dictionary) -> bool: return o.home != c.home and int(o.task.get("stove", 0)) == p.id):
			if best == null or CoffeeBar.under(s.base, best) == null and CoffeeBar.under(s.base, p) != null:
				best = p
	return best


static func _why(staff: CafeStaff, p: Base.Piece) -> String:
	if not Electric.ready(staff.cafe.world.base.power, p):
		return NO_SPARKS
	return NO_BEANS if not ElectricCafe._beans(staff.cafe, p) else ""


static func _moan(staff: CafeStaff, c: Dictionary, words: String) -> void:
	if words.is_empty() or Clock.now < float(c.get("moaned", -100.0)) + MOANS and Clock.now >= float(c.get("moaned", -100.0)):
		return
	c["moaned"] = Clock.now
	staff.cafe._says.rpc(0, c.home, words)


static func _next(staff: CafeStaff, c: Dictionary, s: CafeSite) -> void:
	if c.t < 0.5:
		return
	var p := _pick(staff, c, s)
	if p == null:
		staff._idle(c, s.before(s.counter, 1.08), Vector3.FORWARD)
		return
	var why := _why(staff, p)
	var taken := not Electric.cup(p).is_empty()
	if why.is_empty() and not taken:
		var v := _asks(staff, c, s, p)
		if not v.is_empty():
			if _fetch(staff, c, s, p, 1, 1 if v.drink == "milk" else 0):
				return
			if _walk_to(staff, c, s, p):
				c.task = {"drinks": v.id, "stove": p.id, "food": []}
				staff._next(c, "brew_go")
				return
			why = NO_WAY
		elif _fetch(staff, c, s, p, LOW, 1) or _tidy(staff, c, s):
			return
	elif taken and c.t > 20.0:
		why = IN_THE_WAY
	if c.t > 2.0:
		_moan(staff, c, why)
	var bar := CoffeeBar.under(s.base, p)
	var post := _post(s, p, bar)
	# Behind a bar they look at the people, elsewhere at the machine.
	staff._idle(c, post, (Vector3.BACK if bar != null else Vector3.FORWARD).rotated(Vector3.UP, bar.yaw if bar != null else p.yaw))


## Who waits longest for a drink. Whoever came just for one goes first.
static func _asks(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece) -> Dictionary:
	var spoken := {}
	for o: Dictionary in staff.crew.values():
		if o.home != c.home and o.task.has("drinks"):
			spoken[int(o.task.drinks)] = true
	var polite := MANNERS if staff.cafe.rider_near(p.pos, 2.6) else SOON
	var best := {}
	var most := 0.0
	for v: Dictionary in staff.cafe.of_place(c.place):
		var waits := Clock.now - float(v.get("asked", 0.0))
		if not ElectricCafe.wants(v) or spoken.has(v.id) or c.get("no_way", {}).has(v.id) or waits < polite:
			continue
		waits += 10.0 * float(v.has("bar"))
		if waits > most and not s.place(v.key).is_empty():
			most = waits
			best = v
	return best


# ------------------------------------------------------------------ where they stand

static func _post(s: CafeSite, p: Base.Piece, bar: Base.Piece) -> Vector3:
	if bar == null:
		var front := s.before(p, 0.86)
		return front if front.is_finite() else s.beside(s.base.table_at(p.pos), p.pos)
	return _behind(s, bar, p.pos)


## Behind the bar, across from that place on it.
static func _behind(s: CafeSite, bar: Base.Piece, at: Vector3) -> Vector3:
	return s.before(bar, -CoffeeBar.BEHIND, clampf(CoffeeBar.local(bar, at).x, -CoffeeBar.HALF.x + 0.2, CoffeeBar.HALF.x - 0.2))


static func _walk_to(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece) -> bool:
	var bar := CoffeeBar.under(s.base, p)
	if bar != null and _across(staff, c, s, bar, p.pos):
		return true
	return ElectricStaff._reach(staff, c, s, p)


static func _across(staff: CafeStaff, c: Dictionary, s: CafeSite, bar: Base.Piece, at: Vector3) -> bool:
	var to := _behind(s, bar, at)
	return to.is_finite() and staff._walk(c, to, (at - to).slide(Vector3.UP))


## To a guest: over the bar when they sit at it and it's on the way, else to their table.
static func _to_guest(staff: CafeStaff, c: Dictionary, s: CafeSite, row: Dictionary) -> bool:
	if row.is_empty():
		return false
	var bar: Base.Piece = s.base.pieces.get(row.table)
	if bar != null and bar.kind == ElectricData.BAR and _across(staff, c, s, bar, row.plate):
		return true
	return staff._go_beside(c, s, row)


# ------------------------------------------------------------------ beans and coconuts

## Off to a chest or the fridge when the machine has fewer than that. True when they set off.
static func _fetch(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece, beans: int, milk: int) -> bool:
	var m := Electric.coffee(p)
	var low := ""
	if int(m.get("beans", 0)) < beans:
		low = ElectricData.BEANS
	elif int(m.get("milk", 0)) < milk:
		low = ElectricData.MILK
	if low.is_empty():
		return false
	var chest := staff._chest_with(p.pos, low)
	if chest == null:
		return false
	if not staff._go_to(c, s, chest, chest.pos):
		ElectricStaff._fill_up(s.base, p, "milk" if low == ElectricData.MILK else "coffee")       # no way to it: as whoever serves does
		return false
	c.task = {"stove": p.id, "food": [], "had": false}
	staff._next(c, "brew_fetch")
	return true


static func _take_out(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece) -> void:
	var base := staff.cafe.world.base
	var m := Electric.coffee(p)
	var stock := base.stock_near(p.pos)
	var want := {}
	var n := mini(ElectricData.HOPPER - int(m.get("beans", 0)), int(stock.get(ElectricData.BEANS, 0)))
	if n > 0:
		want[ElectricData.BEANS] = n
	if int(m.get("milk", 0)) + ElectricData.MILK_EACH <= ElectricData.MILK_MOST and int(stock.get(ElectricData.MILK, 0)) > 0:
		want[ElectricData.MILK] = 1
	if want.is_empty() or not base._pull(want, p.pos):
		_stop(staff, c, null)
		return
	for id: String in want:
		for i in int(want[id]):
			c.task.food.append({"item": id})
	c.task.had = true
	staff._set_act(c, "carry", want.keys())
	if _walk_to(staff, c, s, p):
		staff._next(c, "brew_fill")
	else:
		_stop(staff, c, null)                    # everything goes back in the chest


static func _put_in(staff: CafeStaff, c: Dictionary, p: Base.Piece) -> void:
	var m: Dictionary = p.data.get_or_add("coffee", {})
	var left: Array = []
	for row: Dictionary in c.task.food:
		if row.item == ElectricData.BEANS and int(m.get("beans", 0)) < ElectricData.HOPPER:
			m.beans = int(m.get("beans", 0)) + 1
			m.bean_at = Clock.now
		elif row.item == ElectricData.MILK and int(m.get("milk", 0)) + ElectricData.MILK_EACH <= ElectricData.MILK_MOST:
			m.milk = int(m.get("milk", 0)) + ElectricData.MILK_EACH
		else:
			left.append(row)
	c.task.food = left                           # what doesn't fit any more goes back
	staff.cafe.world.base._tell(p)
	staff._drop_task(c)
	staff._set_act(c, "", [])
	c["rest"] = 0.0


# ------------------------------------------------------------------ one cup

static func _start(staff: CafeStaff, c: Dictionary, p: Base.Piece) -> void:
	var v: Dictionary = staff.cafe.visits.get(int(c.task.drinks), {})
	var m := Electric.coffee(p)
	if v.is_empty() or not ElectricCafe.wants(v) or not Electric.cup(p).is_empty() or not _why(staff, p).is_empty() or int(m.get("beans", 0)) <= 0:
		_stop(staff, c, p)
		return
	m.beans = int(m.beans) - 1
	m.cup = {"kind": "iced" if v.drink == "iced" else "coffee", "fill": 0.0, "from": 0.0, "at": Clock.now, "by": c.home, "ground": true, "grind_at": Clock.now}
	staff.cafe.world.base._tell(p)
	staff._set_act(c, "grind", [])
	staff._next(c, "brew_grind")


static func _cup(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece) -> void:
	var base := staff.cafe.world.base
	var cup := Electric.cup(p)
	if int(cup.get("by", 0)) != int(c.home):
		_stop(staff, c, null)
		return
	var level := _level(staff, c)
	var v: Dictionary = staff.cafe.visits.get(int(c.task.drinks), {})
	match String(c.step):
		"brew_grind":
			if c.t < GRINDS * PACE[level]:
				return
			if KitchenRules.lit(p):
				cup.from = Clock.now
				base._tell(p)
				staff._set_act(c, "pour", [])
				staff._next(c, "brew_pour")
			elif c.t > ElectricStaff.GIVES_UP:
				_moan(staff, c, NO_SPARKS)
				_stop(staff, c, p)
		"brew_pour":
			if Electric.fill(cup) < FILLS[level]:
				return
			Electric.stop_pour(cup)
			cup.done = true
			if v.get("drink", "") == "milk" and int(p.data.coffee.get("milk", 0)) > 0:
				p.data.coffee.milk = int(p.data.coffee.milk) - 1
				cup.kind = "milk"
				cup.foam_at = Clock.now
				staff._set_act(c, "foam", [])
				staff._next(c, "brew_foam")
			else:
				_draw(staff, c, s, p, cup, level)
			base._tell(p)
		"brew_foam":
			if c.t >= FOAMS:
				_draw(staff, c, s, p, cup, level)
				base._tell(p)
		"brew_draw":
			if c.t >= DRAWS:
				_lift(staff, c, s, p, cup)


static func _draw(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece, cup: Dictionary, level: int) -> void:
	var art := picture(level, int(c.task.drinks)) if cup.kind != "iced" else ""
	if art.is_empty():
		_lift(staff, c, s, p, cup)
		return
	cup.art = art
	cup.draw_at = Clock.now
	staff._set_act(c, "draw", [])
	staff._next(c, "brew_draw")


static func _lift(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece, cup: Dictionary) -> void:
	var v: Dictionary = staff.cafe.visits.get(int(c.task.drinks), {})
	p.data.coffee.erase("cup")
	staff.cafe.world.base._tell(p)
	c.plate = {"item": Drinks.plain(cup.kind, Drinks.stars(cup), cup.get("art", "")), "by": "", "trim": ""}
	Drinks.is_cup(c.plate.item)                  # so the host knows a drawn one too
	staff._set_act(c, "carry", [c.plate.item])
	if not v.is_empty() and ElectricCafe.wants(v) and _to_guest(staff, c, s, s.place(v.key)):
		staff._next(c, "brew_bring")
		return
	if not v.is_empty():
		c.get_or_add("no_way", {})[v.id] = true
	ElectricStaff._spill(staff, c)


static func _bring(staff: CafeStaff, c: Dictionary) -> void:
	if not staff._there(c) or c.t < 0.4:
		return
	var v: Dictionary = staff.cafe.visits.get(int(c.task.drinks), {})
	if not v.is_empty() and ElectricCafe.wants(v):
		ElectricCafe.serve(staff.cafe, v, c.plate.item, false, "staff:%d" % c.home)
		staff._practice(staff.cafe.places[c.place].staff[c.home])
	ElectricStaff._spill(staff, c)


# ------------------------------------------------------------------ and between two cups

## An empty cup and some coins on the bar: a wipe, and the till has them.
static func _tidy(staff: CafeStaff, c: Dictionary, s: CafeSite) -> bool:
	for row: Dictionary in staff.cafe.left.values():
		if row.place != c.place or float(row.t) < 3.0 or not s.stools.any(func(o: Dictionary) -> bool: return o.key == row.key) or staff._spoken_table(c, row.table):
			continue
		if _to_guest(staff, c, s, s.place(row.key)):
			c.task = {"table": row.table, "at": row.at}
			staff._next(c, "to_table")
			return true
	return false
