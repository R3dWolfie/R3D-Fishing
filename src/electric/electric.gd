class_name Electric
extends RefCounted
## The electric kitchen's rules, on the host. Every machine keeps all of its state in its piece's
## data and counts heat with the clay stove's own clock (KitchenRules.heat): fire_start, fire_until
## and fire_heat, only that here sparks keep the fire. When they run out the clock stops, so food
## waits where it is and goes on later.
##   stove   {pan, pot, tin, off}                             like the clay stove and the oven
##   fryer   {fry: {food: [{id, cut, fish}], heat, down, at}}
##   coffee  {coffee: {beans, milk, cup: {kind, fill, from, art, spilt, by}}}
##   iron    {iron: {flour, egg, batter, food, heat, shut, flip, flip_at, at, tops, set}}

const TICK := 0.5                  # Base looks at every piece this often
const FOR_EVER := 1.0e6
const JUMP := 2.6                  # more than this between two looks was a night slept away
const PATIENT := 3                 # looks without sparks before it goes cold
const SAVES_UP := 8.0              # looks' worth of sparks before it starts again, so it doesn't flicker
const LEFT := 40.0                 # a cup from somebody on the staff that nobody came back for
const HOLD := 0.17                 # the paw on the coffee machine's lever, between two words from it


# ------------------------------------------------------------------ heat

static func heat(p: Base.Piece) -> float:
	return KitchenRules.heat(p.data)


## Turns the plates off now, keeping what they gave so far.
static func cool(p: Base.Piece, at := Clock.now) -> void:
	var d := p.data
	if float(d.get("fire_until", 0.0)) <= 0.0:
		return
	var start := float(d.get("fire_start", at))
	d.fire_heat = float(d.get("fire_heat", 0.0)) + maxf(0.0, minf(float(d.fire_until), at) - start) * float(d.get("fire_rate", 1.0))
	d.fire_start = Clock.now
	d.fire_until = Clock.now


static func _light(p: Base.Piece) -> void:
	var d := p.data
	d.fire_heat = heat(p)
	d.fire_rate = ElectricData.RATE[p.kind]
	d.fire_start = Clock.now
	d.fire_until = Clock.now + FOR_EVER


## Is there anything in it that wants heat?
static func wants(p: Base.Piece) -> bool:
	var d := p.data
	match p.kind:
		ElectricData.STOVE:
			if d.get("off", false):
				return false
			if d.has("tin") and BakeRules.baked(p) < BakeRules.DARK + 8.0:
				return true
			return KitchenRules.lanes(p.kind).any(func(lane: String) -> bool:
				var v := KitchenRules.get_vessel(p, lane)
				return not v.is_empty() and not KitchenRules.done(lane, v, KitchenRules.age(p, v)))
		ElectricData.FRYER:
			var f := fry(p)
			return f.get("down", false) and not f.food.is_empty() and fry_age(p) < ElectricData.FRY_STOP
		ElectricData.IRON:
			var w := iron(p)
			return w.get("shut", false) and w.get("food", false) and iron_age(p) < ElectricData.FRY_STOP + ElectricData.SIDE_DARK
		ElectricData.COFFEE:
			var c := cup(p)
			return not c.is_empty() and float(c.fill) < ElectricData.FULL and not c.get("done", false)
	return false


## Twice a second from Base._advance. True when the others need to hear about it.
static func advance(p: Base.Piece) -> bool:
	var d := p.data
	var now := Clock.now
	var last := float(p.parts.get("electric_at", now))
	p.parts.electric_at = now
	var was := KitchenRules.lit(p)
	var changed := false
	if was and (now - last > JUMP or now < last):
		cool(p, minf(last, now))              # slept through: it waited for you
		was = false
		changed = true
	if not d.has("fire_rate"):
		d.fire_rate = ElectricData.RATE[p.kind]
	var wants_it := wants(p)
	var low: bool = d.get("low", false)
	var on := false
	if wants_it:
		var need: float = ElectricData.DRAW[p.kind] * TICK
		var bank := float(p.parts.get("bank", 0.0)) + Power.take(p.id, need)
		var dry := int(p.parts.get("dry", 0))
		if bank >= need * (SAVES_UP if low else 0.98):
			on = true
			low = false
			dry = 0
			bank -= need
		elif not low:
			dry += 1
			on = was and dry < PATIENT        # the grid adds up once a second, that's no reason to go cold
			low = dry >= PATIENT
		p.parts.bank = bank
		p.parts.dry = dry
	else:
		low = false
		p.parts.dry = 0
		p.parts.bank = minf(float(p.parts.get("bank", 0.0)), ElectricData.DRAW[p.kind] * TICK)
	if low != bool(d.get("low", false)):
		d.low = low
		changed = true
	if on != was:
		if on:
			_light(p)
		else:
			cool(p)
		changed = true
	if p.kind == ElectricData.COFFEE:
		changed = _let_go(p) or changed
		var c := cup(p)
		if c.has("by") and absf(now - float(c.at)) > LEFT:       # whoever made it for a guest went home
			p.data.coffee.erase("cup")
			changed = true
	return changed


## A new hand on it is worth a look right away, or nothing happens for half a second.
static func _now(p: Base.Piece) -> void:
	advance(p)


## Why it can't heat, in one line, or "". The same on every computer.
static func why(power: Power, p: Base.Piece) -> String:
	if KitchenRules.lit(p):
		return ""
	var grid: Power.Grid = power._grid_of.get(p.id) if Power.available() else null
	if grid == null or not PowerWords.supplied(grid):
		if not Ideas.has("first_sparks"):
			return "It needs sparks. See First sparks in Ideas"
		return "It needs sparks close by"
	if PowerWords._switched_off(power, grid):
		return "The switch has this grid off"
	if PowerWords._why_dark(power, grid):
		return "The grid is out of sparks"
	return "There are too few sparks for it right now" if p.data.get("low", false) else ""


## Could somebody start cooking on it?
static func ready(power: Power, p: Base.Piece) -> bool:
	return why(power, p).is_empty()


# ------------------------------------------------------------------ the fryer

static func fry(p: Base.Piece) -> Dictionary:
	return p.data.get("fry", {"food": [], "down": false})


static func fry_age(p: Base.Piece) -> float:
	var f := fry(p)
	return maxf(0.0, heat(p) - float(f.heat)) if f.has("heat") else 0.0


static func fry_stars(age: float) -> int:
	if age < ElectricData.FRY_RAW:
		return 0
	if age < ElectricData.FRY_GOLD:
		return 2
	return 3 if age < ElectricData.FRY_DARK else 1


## 0 raw, 1 golden, 2 dark. What the eye sees.
static func fry_brown(age: float) -> float:
	if age < ElectricData.FRY_GOLD:
		return 0.85 * smoothstep(ElectricData.FRY_RAW * 0.6, ElectricData.FRY_GOLD, age)
	if age < ElectricData.FRY_DARK:
		return 0.85 + 0.25 * (age - ElectricData.FRY_GOLD) / (ElectricData.FRY_DARK - ElectricData.FRY_GOLD)
	return 1.1 + 0.9 * smoothstep(ElectricData.FRY_DARK, ElectricData.FRY_DARK + 5.0, age)


## The dish in the basket, "" while it's raw or still in the oil.
static func fry_output(p: Base.Piece) -> String:
	var f := fry(p)
	var stars := fry_stars(fry_age(p))
	if f.food.is_empty() or f.down or stars == 0:
		return ""
	return Cookbook.meal(ElectricFood.pick(f.food.map(func(row: Dictionary) -> String: return row.id)), stars)


## Raw things come out again the last one first.
static func fry_back(p: Base.Piece) -> String:
	var f := fry(p)
	if f.food.is_empty() or f.down or fry_stars(fry_age(p)) > 0:
		return ""
	var row: Dictionary = f.food[-1]
	return Cookbook.chopped(row.id) if row.cut else str(row.id)


static func put_down(p: Base.Piece, down: bool) -> void:
	var f: Dictionary = p.data.fry
	if down and not f.has("heat"):
		f.heat = heat(p)
	f.down = down
	f.at = Clock.now
	if not down:
		cool(p)


# ------------------------------------------------------------------ the waffle iron

static func iron(p: Base.Piece) -> Dictionary:
	return p.data.get("iron", {})


static func iron_age(p: Base.Piece) -> float:
	var w := iron(p)
	return maxf(0.0, heat(p) - float(w.heat)) if w.get("food", false) and w.has("heat") else 0.0


## Seconds each side had: the one that lay below first, then the other.
static func sides(p: Base.Piece) -> Vector2:
	var age := iron_age(p)
	var flip := float(iron(p).get("flip", -1.0))
	return Vector2(age, 0.0) if flip < 0.0 else Vector2(flip, maxf(0.0, age - flip))


## How long the side that's below now has been there.
static func side_age(p: Base.Piece) -> float:
	var both := sides(p)
	return both.x if float(iron(p).get("flip", -1.0)) < 0.0 else both.y


static func iron_stars(p: Base.Piece) -> int:
	var both := sides(p)
	if both.x + both.y < ElectricData.WAFFLE_SET:
		return 0
	if maxf(both.x, both.y) > ElectricData.SIDE_DARK:
		return 1
	return 3 if minf(both.x, both.y) >= ElectricData.STEAM - 0.5 else 2


static func iron_brown(p: Base.Piece) -> float:
	var both := sides(p)
	var most := maxf(both.x, both.y)
	if most > ElectricData.SIDE_DARK:
		return 1.1 + 0.9 * smoothstep(ElectricData.SIDE_DARK, ElectricData.SIDE_DARK + 6.0, most)
	return clampf((both.x + both.y) / (ElectricData.STEAM * 2.0), 0.0, 1.0)


static func iron_output(p: Base.Piece) -> String:
	var w := iron(p)
	if not w.get("food", false) or w.get("shut", false):
		return ""
	var stars := iron_stars(p)
	return ElectricFood.waffle(w.get("tops", []), stars) if stars > 0 else ""


# ------------------------------------------------------------------ the coffee machine

static func coffee(p: Base.Piece) -> Dictionary:
	return p.data.get("coffee", {})


static func cup(p: Base.Piece) -> Dictionary:
	return coffee(p).get("cup", {})


## How full it is right now, also while it runs.
static func fill(c: Dictionary) -> float:
	var from := float(c.get("from", 0.0))
	return minf(ElectricData.BRIM, float(c.get("fill", 0.0)) + (maxf(0.0, Clock.now - from) / ElectricData.POUR if from > 0.0 else 0.0))


static func stop_pour(c: Dictionary, at := Clock.now) -> void:
	var from := float(c.get("from", 0.0))
	if from <= 0.0:
		return
	c.fill = minf(ElectricData.BRIM, float(c.fill) + maxf(0.0, at - from) / ElectricData.POUR)
	c.from = 0.0
	if c.fill > ElectricData.OVER:
		c.spilt = true


## Nobody held the lever any more, or the sparks went.
static func _let_go(p: Base.Piece) -> bool:
	var c := cup(p)
	if float(c.get("from", 0.0)) <= 0.0 or c.has("by"):
		return false
	var seen := float(p.parts.get("pour_seen", c.from))
	if Clock.now - seen < 0.5 and Clock.now >= seen and KitchenRules.lit(p):
		return false
	stop_pour(c, clampf(seen + HOLD, c.from, Clock.now))
	return true


## Ice comes from an icebox, a pass or an ice cream counter that stands close by.
static func ice_near(base: Base, p: Base.Piece) -> bool:
	return base.pieces.values().any(func(q: Base.Piece) -> bool: return q.kind in ElectricData.ICE_FROM and q.pos.distance_squared_to(p.pos) < ElectricData.ICE_NEAR ** 2)


# ------------------------------------------------------------------ things that change hands

## The host's half of a kitchen exchange. null when it's the pan's, the pot's or the card's.
static func apply(kitchen: Kitchen, p: Base.Piece, action: String, lane: String, item: String, reply: Dictionary, fish: Dictionary) -> Variant:
	match p.kind:
		ElectricData.STOVE:
			return _stove(p, action, lane, item, reply)
		ElectricData.FRYER:
			return _fryer(kitchen, p, action, lane, item, reply, fish) if lane == "fry" else "Look at the basket"
		ElectricData.IRON:
			return _iron(p, action, lane, item, reply) if lane == "iron" else "Look at the waffle iron"
		ElectricData.COFFEE:
			return _coffee(p, action, lane, item, reply) if lane == "cup" else "Look at the coffee machine"
	return "Try the kitchen"


static func _stove(p: Base.Piece, action: String, lane: String, item: String, reply: Dictionary) -> Variant:
	if action == "fuel":
		return "It runs on sparks"
	if lane != "bake":
		return null if lane in ["pan", "pot"] and action in ["load", "take"] else "Look at the pan, the pot or the oven"
	match action:
		"load":
			var bake: String = Items.LIST.get(item, {}).get("tin", "")
			if bake.is_empty():
				return "Fill a tin at a mixing bowl first"
			if p.data.has("tin"):
				return "There's something baking already"
			p.data.tin = {"bake": bake, "heat": heat(p)}
			p.data.door_at = Clock.now
			_now(p)
			return ""
		"take":
			if item.is_empty() or item != BakeRules.output(p):
				return "Look again before taking it out"
			p.data.erase("tin")
			p.data.door_at = Clock.now
			reply.give = item
			reply.count = BakeRules.count_of(item)
			reply.learn = Baking.learned_key(Baking.family(item)) if OwnDish.key_in(item).is_empty() else OwnDish.key_in(item)
			reply.hold = true
			return ""
	return "Try the oven"


static func _fryer(kitchen: Kitchen, p: Base.Piece, action: String, _lane: String, item: String, reply: Dictionary, fish: Dictionary) -> String:
	var f: Dictionary = p.data.get_or_add("fry", {"food": [], "down": false})
	match action:
		"load":
			var info: Dictionary = Items.LIST.get(item, {})
			var raw: String = info.get("ingredient", item)
			if not ElectricFood.fries(raw):
				return "Potatoes, fish, shrimps, crab and vegetables go in here"
			if f.down:
				return "Pull the basket up first"
			if fry_stars(fry_age(p)) > 0:
				return "Take out what's in there first"
			if f.food.size() >= ElectricData.BASKET:
				return "The basket is full"
			var row := {"id": raw, "cut": raw != item}
			if item.begins_with("catch:"):
				row.fish = kitchen._checked_fish(item, fish)
				if row.fish.is_empty():
					return "Choose a fish from your pack"
			f.food.append(row)
			f.erase("heat")
			if info.has("pan_load"):
				reply.give = Cookbook.PREP_PAN
				reply.hold = true
			return ""
		"take":
			if item.is_empty():
				return "The basket is empty"
			if item == fry_back(p):
				var row: Dictionary = f.food.pop_back()
				if item.begins_with("catch:"):
					reply.fish = row.get("fish", {})
				f.erase("heat")
				reply.give = item
				reply.hold = true
				return ""
			if item != fry_output(p):
				return "Look again before taking it out"
			p.data.erase("fry")
			reply.give = item
			reply.learn = Items.LIST[item].dish
			reply.hold = true
			return ""
	return "Try the basket"


static func _iron(p: Base.Piece, action: String, _lane: String, item: String, reply: Dictionary) -> String:
	var w: Dictionary = p.data.get_or_add("iron", {})
	match action:
		"load":
			if item in ["flour", "egg"] and not (w.get("food", false) and not w.get("shut", false) and iron_stars(p) > 0):
				if int(w.get("batter", 0)) + ElectricData.POURS > ElectricData.JUG:
					return "The jug is full of batter"
				if w.get(item, false):
					return "Now it needs %s" % ("an egg" if item == "flour" else "flour")
				w[item] = true
				if w.get("flour", false) and w.get("egg", false):
					w.flour = false
					w.egg = false
					w.batter = int(w.get("batter", 0)) + ElectricData.POURS
					w.mix_at = Clock.now
				return ""
			if iron_output(p).is_empty():
				return "Flour and an egg make the batter"
			var top := ElectricFood.topping(item)
			if top.is_empty():
				return "Fruit, honey, chocolate or a scoop of ice cream goes on a waffle"
			var tops: Array = w.get("tops", [])
			if tops.size() >= ElectricData.TOP_MOST:
				return "Two things on a waffle are enough"
			if top.begins_with(ElectricFood.ICE) and tops.any(func(id: String) -> bool: return id.begins_with(ElectricFood.ICE)):
				return "One scoop on a waffle is enough"
			w.tops = tops + [top]
			w.top_at = Clock.now
			if Items.LIST.get(item, {}).has("pan_load"):
				reply.give = Cookbook.PREP_PAN
				reply.hold = true
			return ""
		"take":
			if item.is_empty() or item != iron_output(p):
				return "Look again before taking it"
			clear_iron(w)
			reply.give = item
			reply.learn = ElectricFood.WAFFLE
			reply.hold = true
			return ""
	return "Try the waffle iron"


static func clear_iron(w: Dictionary) -> void:
	for key: String in ["food", "heat", "flip", "tops", "top_at"]:
		w.erase(key)


static func _coffee(p: Base.Piece, action: String, _lane: String, item: String, reply: Dictionary) -> String:
	var m: Dictionary = p.data.get_or_add("coffee", {})
	match action:
		"load":
			if item == ElectricData.BEANS:
				if int(m.get("beans", 0)) >= ElectricData.HOPPER:
					return "It's full of beans"
				m.beans = int(m.get("beans", 0)) + 1
				m.bean_at = Clock.now
				return ""
			if item == ElectricData.MILK:
				if int(m.get("milk", 0)) + ElectricData.MILK_EACH > ElectricData.MILK_MOST:
					return "The jug is full"
				m.milk = int(m.get("milk", 0)) + ElectricData.MILK_EACH
				return ""
			return "It takes coffee beans, and coconut for the foam"
		"take":
			var c := cup(p)
			if c.has("by"):
				return "That one is for a guest"
			if item.is_empty() or item != Drinks.out_of(c):
				return "Look again before taking it"
			m.erase("cup")
			reply.give = item
			reply.hold = true
			return ""
	return "Try the coffee machine"


# ------------------------------------------------------------------ paws at work

## False when nothing changes that the others should hear.
static func work(kitchen: Kitchen, _peer: int, p: Base.Piece, action: String, card: String) -> bool:
	match [p.kind, action]:
		[ElectricData.STOVE, "knob"]:
			p.data.off = not p.data.get("off", false)
			if p.data.off:
				cool(p)
			_now(p)
			return true
		[ElectricData.FRYER, "dip"], [ElectricData.FRYER, "lift"]:
			var f := fry(p)
			var down := action == "dip"
			if f.food.is_empty() or f.down == down or Clock.now - float(f.get("at", -9.0)) < 0.35 and Clock.now >= float(f.get("at", -9.0)):
				return false
			put_down(p, down)
			_now(p)
			return true
		[ElectricData.IRON, "pour"]:
			var w := iron(p)
			if int(w.get("batter", 0)) <= 0 or w.get("food", false) or w.get("shut", false):
				return false
			pour_batter(p)
			return true
		[ElectricData.IRON, "shut"], [ElectricData.IRON, "open"]:
			var w := iron(p)
			var shut := action == "shut"
			if bool(w.get("shut", false)) == shut or shut and (not w.get("food", false) or not w.get("tops", []).is_empty()):
				return false
			set_lid(p, shut)
			_now(p)
			return true
		[ElectricData.IRON, "turn"]:
			var w := iron(p)
			if not w.get("shut", false) or not w.get("food", false) or w.has("flip") or iron_age(p) < ElectricData.WAFFLE_SET:
				return false
			w.flip = iron_age(p)
			w.flip_at = Clock.now
			return true
		[ElectricData.COFFEE, "cup"]:
			var m := coffee(p)
			if int(m.get("beans", 0)) <= 0 or m.has("cup"):
				return false
			m.cup = {"kind": "coffee", "fill": 0.0, "from": 0.0, "at": Clock.now}
			_now(p)
			return true
		[ElectricData.COFFEE, "ice"]:
			var c := cup(p)
			if c.is_empty() or c.has("by") or float(c.fill) > 0.0 or float(c.from) > 0.0 or c.kind == "coffee" and not ice_near(kitchen.base, p):
				return false
			c.kind = "coffee" if c.kind == "iced" else "iced"
			return true
		[ElectricData.COFFEE, "pour"]:
			return _pour(p)
		[ElectricData.COFFEE, "stop"]:
			var c := cup(p)
			if float(c.get("from", 0.0)) <= 0.0 or c.has("by"):
				return false
			stop_pour(c)
			return true
		[ElectricData.COFFEE, "foam"]:
			var m := coffee(p)
			var c := cup(p)
			if not can_foam(m, c):
				return false
			m.milk = int(m.milk) - 1
			c.kind = "milk"
			c.done = true
			c.foam_at = Clock.now
			return true
		[ElectricData.COFFEE, "art"]:
			var c := cup(p)
			var art := Drinks.clean_art(card)
			if art.is_empty() or not can_draw(c):
				return false
			c.art = art
			c.done = true
			return true
	return false


static func can_foam(m: Dictionary, c: Dictionary) -> bool:
	return int(m.get("milk", 0)) > 0 and c.get("kind", "") == "coffee" and not c.has("by") and float(c.from) <= 0.0 and float(c.fill) >= ElectricData.HALF and String(c.get("art", "")).is_empty()


static func can_draw(c: Dictionary) -> bool:
	return c.get("kind", "iced") != "iced" and not c.has("by") and float(c.from) <= 0.0 and float(c.fill) >= ElectricData.FULL and String(c.get("art", "")).is_empty()


## Every word from a paw on the lever keeps it running a moment longer.
static func _pour(p: Base.Piece) -> bool:
	var m := coffee(p)
	var c := cup(p)
	if c.is_empty() or c.has("by") or c.get("done", false) or not KitchenRules.lit(p) or fill(c) >= ElectricData.BRIM:
		return false
	p.parts.pour_seen = Clock.now
	if float(c.from) > 0.0:
		return false
	if not c.get("ground", false):
		if int(m.get("beans", 0)) <= 0:
			return false
		m.beans = int(m.beans) - 1
		c.ground = true
		c.grind_at = Clock.now
	c.from = Clock.now
	return true


static func pour_batter(p: Base.Piece) -> void:
	var w: Dictionary = p.data.iron
	w.batter = int(w.get("batter", 0)) - 1
	clear_iron(w)
	w.food = true
	w.heat = heat(p)
	w.pour_at = Clock.now


static func set_lid(p: Base.Piece, shut: bool) -> void:
	var w: Dictionary = p.data.iron
	w.shut = shut
	w.at = Clock.now
	if not shut:
		cool(p)


# ------------------------------------------------------------------ taking it down, saving

static func guarded(p: Base.Piece) -> String:
	match p.kind:
		ElectricData.STOVE:
			return "Take the bake out first" if p.data.has("tin") else ""
		ElectricData.FRYER:
			return "Empty the basket first" if not fry(p).food.is_empty() else ""
		ElectricData.IRON:
			return "Take the waffle out first" if iron(p).get("food", false) else ""
		ElectricData.COFFEE:
			return "Take the cup first" if not cup(p).is_empty() and float(cup(p).fill) > 0.0 else ""
	return ""


static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	var back := {}
	if p.kind == ElectricData.COFFEE:
		back = {ElectricData.BEANS: int(coffee(p).get("beans", 0)), ElectricData.MILK: int(coffee(p).get("milk", 0)) / ElectricData.MILK_EACH}
	elif p.kind == ElectricData.IRON:
		var w := iron(p)
		var made := int(w.get("batter", 0)) / ElectricData.POURS
		back = {"flour": made + int(w.get("flour", false)), "egg": made + int(w.get("egg", false))}
	for id: String in back:
		if int(back[id]) > 0:
			cost[id] = int(cost.get(id, 0)) + int(back[id])


## The length of a day changed: every time in it moves along.
static func shift(d: Dictionary, by: float) -> void:
	for key: String in ["fire_start", "fire_until", "door_at"]:
		if d.has(key):
			d[key] = float(d[key]) + by
	for part: String in ["fry", "iron", "coffee"]:
		var row: Dictionary = d.get(part, {})
		for key: String in ["at", "flip_at", "pour_at", "mix_at", "top_at", "bean_at"]:
			if row.has(key):
				row[key] = float(row[key]) + by
	var c: Dictionary = d.get("coffee", {}).get("cup", {})
	for key: String in ["at", "from", "foam_at", "grind_at", "draw_at"]:
		if float(c.get(key, 0.0)) > 0.0:
			c[key] = float(c[key]) + by
