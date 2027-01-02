class_name ElectricStaff
extends RefCounted
## Neighbours at the electric kitchen. A cook fills the fryer and the waffle iron for orders, whoever
## serves makes the coffee when there's no barista (barista.gd). They take care that nothing gets dark,
## so it's two stars. Yours can be three.

const LIFTS := 5.4                 # seconds in the oil
const TURNS := 3.4                 # seconds a side
const BREWS := 1.2                 # seconds for the cup and the lever
const GIVES_UP := 14.0


static func is_ours(lane: String) -> bool:
	return lane in ["fry", "iron"]


## Electric ones first: they're faster.
static func stoves(cafe: Cafe, s: CafeSite) -> Array[Base.Piece]:
	var out: Array[Base.Piece] = []
	for first: bool in [true, false]:
		for p: Base.Piece in s.stoves:
			if (p.kind == ElectricData.STOVE and heats(cafe, p)) == first:
				out.append(p)
	return out


static func heats(cafe: Cafe, p: Base.Piece) -> bool:
	return not p.data.get("off", false) and Electric.ready(cafe.world.base.power, p)


# ------------------------------------------------------------------ the cook

static func _free(staff: CafeStaff, c: Dictionary, p: Base.Piece) -> bool:
	if p.kind == ElectricData.FRYER and not Electric.fry(p).food.is_empty() or p.kind == ElectricData.IRON and Electric.iron(p).get("food", false):
		return false
	return heats(staff.cafe, p) and not staff.crew.values().any(func(o: Dictionary) -> bool: return o.home != c.home and int(o.task.get("stove", 0)) == p.id)


## A task for this order, {} when it can't be done now.
static func order(staff: CafeStaff, c: Dictionary, s: CafeSite, dish: String) -> Dictionary:
	var kind: String = ElectricData.FRYER if CafeMenu.vessel(dish) == ElectricFood.FRY else ElectricData.IRON
	for p: Base.Piece in s.gear:
		if p.kind != kind or not _free(staff, c, p):
			continue
		if kind == ElectricData.IRON and int(Electric.iron(p).get("batter", 0)) > 0:
			return {"dish": dish, "stove": p.id, "lane": "iron", "food": [], "had": false, "batter": true}
		var stock := staff.cafe.world.base.stock_near(p.pos)
		var food: Array = []
		for need: String in CafeMenu.needs(dish):
			var item := _any_fish(stock) if need == Baking.ANY_FISH else CafeStaff.from_stock(stock, need)
			if item.is_empty():
				break
			stock[item] = int(stock[item]) - 1
			food.append({"item": item, "id": Items.LIST[item].get("ingredient", item), "cut": Items.LIST[item].has("ingredient") or not Items.LIST.has(Cookbook.chopped(item))})
		if food.size() == CafeMenu.needs(dish).size():
			return {"dish": dish, "stove": p.id, "lane": "fry" if kind == ElectricData.FRYER else "iron", "food": food, "had": false}
	return {}


static func _any_fish(stock: Dictionary) -> String:
	for item: String in stock:
		if int(stock[item]) > 0 and String(Items.LIST.get(item, {}).get("ingredient", "")).begins_with("catch:") and not Items.LIST[item].has("pan_load"):
			return item
	return ""


## Batter left in the jug: straight to the iron, no chest first. True when that was it.
static func starts(staff: CafeStaff, c: Dictionary, s: CafeSite) -> bool:
	if not c.task.get("batter", false):
		return false
	walk(staff, c, s, staff.cafe.world.base.pieces[c.task.stove])
	return true


static func walk(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece) -> void:
	staff._set_act(c, "carry", c.task.food.map(func(r: Dictionary) -> String: return Cookbook.chopped(r.id) if r.cut and Items.LIST.has(Cookbook.chopped(r.id)) else r.item))
	if _reach(staff, c, s, p):
		staff._next(c, "to_stove")
	else:
		staff._drop_task(c)


static func _reach(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece) -> bool:
	if Pieces.LIST[p.kind].get("small", false):
		var table := staff.cafe.world.base.table_at(p.pos)
		if table != null and table != p:
			# In front of it, on the side it looks to.
			var front := s.before(p, 0.86)
			return front.is_finite() and staff._walk(c, front, p.pos - front) or staff._go_to(c, s, table, p.pos)
	var to := s.before(p, 0.98)
	return to.is_finite() and staff._walk(c, to, p.pos - to) or staff._go_to(c, s, p, p.pos)


## Host, four times a second, while a cook stands at one of these. True when it was ours.
static func cook(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece) -> bool:
	if not is_ours(c.task.get("lane", "")) or not c.step in ["to_stove", "heat"]:
		return false
	var base := staff.cafe.world.base
	var fries: bool = p.kind == ElectricData.FRYER
	if c.step == "to_stove":
		if not staff._there(c) or c.t < 0.3:
			return true
		if not _free(staff, c, p):
			staff._drop_task(c)                 # somebody else was quicker, or the sparks went
			return true
		if fries:
			p.data.fry = {"food": c.task.food.map(func(r: Dictionary) -> Dictionary: return {"id": r.id, "cut": r.cut}), "down": false}
			Electric.put_down(p, true)
		else:
			var w: Dictionary = p.data.get_or_add("iron", {})
			if not c.task.get("batter", false):
				w.batter = mini(ElectricData.JUG, int(w.get("batter", 0)) + ElectricData.POURS)
				w.mix_at = Clock.now
			Electric.pour_batter(p)
		c.task.in_pan = true
		base._tell(p)
		staff._set_act(c, "fry" if fries else "stir", [])
		staff._next(c, "heat")
		return true
	if fries:
		_mind_fryer(staff, c, s, p)
	else:
		_mind_iron(staff, c, s, p)
	return true


static func _lost(staff: CafeStaff, c: Dictionary) -> void:
	c.task = {}
	staff._set_act(c, "", [])
	staff._next(c, "")


static func _mind_fryer(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece) -> void:
	var f := Electric.fry(p)
	if f.food.is_empty():
		_lost(staff, c)                          # a player took it
		return
	if Electric.fry_age(p) < LIFTS:
		if not KitchenRules.lit(p) and c.t > GIVES_UP:
			_lost(staff, c)
		elif not f.down:
			Electric.put_down(p, true)
			staff.cafe.world.base._tell(p)
		elif KitchenRules.lit(p):
			c.t = 0.0
		return
	if f.down:
		Electric.put_down(p, false)
		staff.cafe.world.base._tell(p)
		c.t = 0.0
		return
	if c.t > 0.7:
		_bring(staff, c, s, p, Cookbook.meal(c.task.dish, 2), "fry")


static func _mind_iron(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece) -> void:
	var w := Electric.iron(p)
	if not w.get("food", false):
		_lost(staff, c)
		return
	var base := staff.cafe.world.base
	if Electric.iron_age(p) >= TURNS and not w.has("flip"):
		w.flip = Electric.iron_age(p)
		w.flip_at = Clock.now
		base._tell(p)
	elif w.has("flip") and Electric.side_age(p) >= TURNS:
		if w.get("shut", false):
			Electric.set_lid(p, false)
			base._tell(p)
			c.t = 0.0
		elif c.t > 0.7:
			_bring(staff, c, s, p, ElectricFood.waffle([], 2), "iron")
	elif not w.get("shut", false):
		if Clock.now - float(w.get("pour_at", 0.0)) > 1.2:
			Electric.set_lid(p, true)
			base._tell(p)
	elif KitchenRules.lit(p):
		c.t = 0.0
	elif c.t > GIVES_UP:
		_lost(staff, c)


static func _bring(staff: CafeStaff, c: Dictionary, s: CafeSite, p: Base.Piece, item: String, part: String) -> void:
	var cafe := staff.cafe
	if CafePass.spot_for(s.counter, item, cafe.places[c.place].owner) < 0:
		return                                   # full: it waits, and out of the oil nothing gets dark
	if part == "fry":
		p.data.erase("fry")
	else:
		Electric.clear_iron(p.data.iron)
	cafe.world.base._tell(p)
	c.plate = {"item": item, "by": cafe.places[c.place].owner, "trim": ""}
	staff._set_act(c, "carry", [item])
	var to := s.before(s.counter, 1.08)
	if not to.is_finite():
		to = s.beside(s.counter, staff._at(c))
	staff._walk(c, to, s.counter.pos - to)
	staff._next(c, "to_pass")


# ------------------------------------------------------------------ whoever serves makes the coffee

## Nobody waits for a plate: is there somebody who'd like a drink? True when they set off for it.
static func brews(staff: CafeStaff, c: Dictionary, s: CafeSite) -> bool:
	var cafe := staff.cafe
	if not staff._duty(c.place, Barista.JOB).is_empty():
		return false                             # that's what they're here for
	var spoken := {}
	for o: Dictionary in staff.crew.values():
		if o.home != c.home and o.task.has("drinks"):
			spoken[int(o.task.drinks)] = true
	for v: Dictionary in cafe.of_place(c.place):
		if not ElectricCafe.wants(v) or spoken.has(v.id) or c.get("no_way", {}).has(v.id) or Clock.now - float(v.get("asked", 0.0)) < 6.0:
			continue
		var p := _machine(cafe, s)
		if p == null or not _reach(staff, c, s, p):
			return false
		c.task = {"drinks": v.id, "stove": p.id, "food": []}
		staff._next(c, "cup_go")
		return true
	return false


static func _machine(cafe: Cafe, s: CafeSite) -> Base.Piece:
	var p := ElectricCafe.machine(cafe, s)
	return p if p != null and Electric.cup(p).is_empty() else null


## The steps of a cup, on the host. True while somebody is busy with one.
static func pours(staff: CafeStaff, c: Dictionary, s: CafeSite) -> bool:
	if not String(c.step).begins_with("cup_"):
		return false
	var cafe := staff.cafe
	var base := cafe.world.base
	var p: Base.Piece = base.pieces.get(c.task.get("stove", 0))
	var v: Dictionary = cafe.visits.get(int(c.task.get("drinks", 0)), {})
	match String(c.step):
		"cup_go":
			if not staff._there(c) or c.t < 0.4:
				return true
			if p == null or v.is_empty() or not ElectricCafe.wants(v) or not Electric.cup(p).is_empty() or not heats(cafe, p) or not _fill_up(base, p, v.drink):
				staff._drop_task(c)
				return true
			var m: Dictionary = p.data.coffee
			m.beans = int(m.beans) - 1
			if v.drink == "milk":
				m.milk = int(m.milk) - 1
			m.cup = {"kind": v.drink, "fill": 0.0, "from": 0.0, "at": Clock.now, "by": c.home, "ground": true}
			base._tell(p)
			staff._set_act(c, "stir", [])
			staff._next(c, "cup_pour")
		"cup_pour":
			var cup := Electric.cup(p) if p != null else {}
			if cup.is_empty() or int(cup.get("by", 0)) != int(c.home):
				staff._drop_task(c)
				staff._set_act(c, "", [])
				return true
			if float(cup.from) <= 0.0 and float(cup.fill) <= 0.0:
				if KitchenRules.lit(p) and c.t > BREWS:
					cup.from = Clock.now
					base._tell(p)
				elif c.t > GIVES_UP:
					p.data.coffee.erase("cup")
					p.data.coffee.beans = int(p.data.coffee.beans) + 1
					base._tell(p)
					staff._drop_task(c)
					staff._set_act(c, "", [])
				return true
			if Electric.fill(cup) < 0.72:            # not to the rim, they carry it through the room
				return true
			p.data.coffee.erase("cup")
			base._tell(p)
			var row := s.place(v.key) if not v.is_empty() else {}
			c.plate = {"item": Drinks.plain(cup.kind, 2), "by": "", "trim": ""}
			staff._set_act(c, "carry", [c.plate.item])
			if row.is_empty() or not staff._go_beside(c, s, row):
				if not v.is_empty():
					c.get_or_add("no_way", {})[v.id] = true
				_spill(staff, c)
				return true
			staff._next(c, "cup_bring")
		"cup_bring":
			if not staff._there(c) or c.t < 0.4:
				return true
			if not v.is_empty() and ElectricCafe.wants(v):
				ElectricCafe.serve(cafe, v, c.plate.item, false, "staff:%d" % c.home)
				staff._practice(cafe.places[c.place].staff[c.home])
			_spill(staff, c)
	return true


## They drink it themselves when nobody wants it any more.
static func _spill(staff: CafeStaff, c: Dictionary) -> void:
	c.erase("plate")
	c.task = {}
	staff._set_act(c, "", [])
	staff._next(c, "")


## Beans and coconut out of the chests close by, when the machine has none.
static func _fill_up(base: Base, p: Base.Piece, kind: String) -> bool:
	var m: Dictionary = p.data.get_or_add("coffee", {})
	if int(m.get("beans", 0)) <= 0:
		var n := mini(ElectricData.HOPPER, int(base.stock_near(p.pos).get(ElectricData.BEANS, 0)))
		if n <= 0 or not base._pull({ElectricData.BEANS: n}, p.pos):
			return false
		m.beans = n
	if kind == "milk" and int(m.get("milk", 0)) <= 0:
		if not base._pull({ElectricData.MILK: 1}, p.pos):
			return false
		m.milk = ElectricData.MILK_EACH
	return true
