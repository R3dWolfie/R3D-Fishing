class_name StockRoom
extends RefCounted
## Storage chests further away than a cook can reach. A chest that says "the restaurant takes from
## here" is emptied by whoever has nothing to do: they walk over, take what the kitchen is short of
## and put it in the icebox. So miners and fishers fill the chest, and the kitchen fills from it.
##
## Nothing is ever only in somebody's paws: it leaves the chest in the moment it's in the icebox.

const REACH := 70.0                # from the stove to the chest
const MOST := 14                   # things on one walk
const SPARE := 2                   # of each more than the menu is short of
const FUEL := ["wood", "charcoal"]
const FUEL_LOW := 5
const FUEL_BRINGS := 10
const EVERY := 2.5
const TAKE := 0.9

var stock: CafeStock
var _look := {}                    # sign id: Clock.now of the next look
var _no_way := {}                  # chest id: the layout it couldn't be reached in


func reset() -> void:
	_look.clear()
	_no_way.clear()


# ------------------------------------------------------------------ which chests

## The restaurant this chest could serve: the nearest whose kitchen isn't within reach of it anyway. 0 for none.
func place_near(p: Base.Piece) -> int:
	var best := 0
	var gap := REACH
	for id: int in stock.cafe.places:
		var s := stock.cafe.site(id) if id > 0 else null
		if s == null:
			continue
		var d := StockNeeds.kitchen(s).distance_to(p.pos)
		if d < gap:
			gap = d
			best = id
	return best


## Close enough for the cook to take from it without a walk.
func by_kitchen(p: Base.Piece) -> bool:
	var id := place_near(p)
	return id != 0 and StockNeeds.kitchen(stock.cafe.site(id)).distance_to(p.pos) < Base.NEARBY


## Asked at the chest, on the host.
func ask(p: Base.Piece, on: bool) -> String:
	if on == bool(p.data.get("kitchen", false)):
		return ""
	if on and place_near(p) == 0:
		return "There's no restaurant near enough"
	if on:
		p.data["kitchen"] = true
	else:
		p.data.erase("kitchen")
	stock.cafe.world.base._tell(p)
	return ""


## The line in the chest's window. null where no restaurant is near, or one so near that its cook reaches in anyway.
func button(panels: Panels, p: Base.Piece) -> Control:
	if p == null or not p.kind in HiredData.CHESTS or not Ideas.has("cafe_help") or place_near(p) == 0 or by_kitchen(p):
		return null
	var on: bool = p.data.get("kitchen", false)
	var b := UiKit.button("Kitchen takes: %s" % ("yes" if on else "no"), UiKit.SEA if on else Color("8a6a5c"))
	b.mouse_entered.connect(panels._tell.bind("Whoever works in the restaurant fetches from this chest what the kitchen needs"))
	b.pressed.connect(func() -> void:
		stock.cafe.world.hired.ask(p.id, "kitchen", {"on": not on})
		Sfx.play("click", -6.0))
	return b


func chests(s: CafeSite) -> Array:
	var at := StockNeeds.kitchen(s)
	var out := s.base.pieces.values().filter(func(p: Base.Piece) -> bool:
		return p.data.get("kitchen", false) and p.pos.distance_to(at) < REACH and p.pos.distance_to(at) >= Base.NEARBY)
	out.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool: return a.pos.distance_squared_to(at) < b.pos.distance_squared_to(at))
	return out


# ------------------------------------------------------------------ what to bring

## id -> how many. The menu first, then something for the fire.
func missing(s: CafeSite) -> Dictionary:
	var have := StockNeeds.stock(s)
	var out := {}
	for row: Dictionary in StockNeeds.booked(stock.cafe.party, s.sign_piece.id) + StockNeeds.short(stock.cafe.places[s.sign_piece.id].menu, have):
		out[row.id] = maxi(int(out.get(row.id, 0)), int(row.n) + SPARE)
	if int(have.get("wood", 0)) + int(have.get("charcoal", 0)) < FUEL_LOW:
		for fuel: String in FUEL:
			out[fuel] = FUEL_BRINGS
	out.merge(ElectricCafe.short(s, have))
	return out


## The things in this chest that answer it: item -> n.
func from(p: Base.Piece, want: Dictionary) -> Dictionary:
	var out := {}
	var left := MOST
	var need := want.duplicate()
	for item: String in p.data.get("items", {}):
		var id := StockNeeds.plain(item)
		if not need.has(id):
			id = Baking.ANY_FISH if id.begins_with("catch:") and need.has(Baking.ANY_FISH) else ""
		if id.is_empty():
			continue
		var n := mini(left, mini(int(need[id]), int(p.data.items[item])))
		if n > 0:
			out[item] = n
			left -= n
			need[id] = int(need[id]) - n
	return out


# ------------------------------------------------------------------ the walk

## Somebody has nothing to do. True when they set off.
func start(c: Dictionary) -> bool:
	var id: int = c.place
	if id <= 0 or c.job == StockData.JOB or Clock.now < float(_look.get(id, -1.0)) and float(_look[id]) - Clock.now < EVERY * 2.0:
		return false
	_look[id] = Clock.now + EVERY
	var s := stock.cafe.site(id)
	var staff := stock.cafe.staff
	if s == null or staff.crew.values().any(func(o: Dictionary) -> bool: return o.place == id and String(o.step).begins_with("room_")):
		return false
	var list := chests(s)
	if list.is_empty():
		return false
	var want := missing(s)
	for p: Base.Piece in list:
		if int(_no_way.get(p.id, -1)) == s.layout:
			continue
		var got := from(p, want)
		if got.is_empty() or StockNeeds.larder(s, got.keys()[0]) == null:
			continue
		if not staff._go_to(c, s, p, p.pos):
			_no_way[p.id] = s.layout
			continue
		c.task = {"room": p.id, "things": got}
		staff._next(c, "room_to")
		return true
	return false


## The host, four times a second. True while they're on such a walk.
func work(c: Dictionary, s: CafeSite) -> bool:
	if not String(c.step).begins_with("room_"):
		return false
	var staff := stock.cafe.staff
	var p: Base.Piece = stock.cafe.world.base.pieces.get(c.task.get("room", 0))
	if p == null:
		staff._drop_task(c)
		return true
	if not staff._there(c) or c.t < TAKE:
		return true
	var things := from(p, missing(s))
	if things.is_empty():                    # somebody took it, or brought it
		staff._set_act(c, "", [])
		staff._drop_task(c)
	elif c.step == "room_to":
		c.task.things = things
		var to := StockNeeds.larder(s, things.keys()[0])
		if to == null or not staff._go_to(c, s, to, to.pos):
			staff._drop_task(c)
			return true
		c.task["to"] = to.id
		staff._set_act(c, "carry", things.keys().slice(0, 3))
		staff._next(c, "room_back")
	else:
		_move(s, p, c.task.things, things)
		staff._set_act(c, "", [])
		c.task = {}
		staff._next(c, "")
	return true


## Out of one chest and into the others, as much of what they set off with as is still there.
func _move(s: CafeSite, p: Base.Piece, carried: Dictionary, still: Dictionary) -> void:
	var base := stock.cafe.world.base
	for item: String in carried:
		var n := mini(int(carried[item]), int(still.get(item, 0)))
		while n > 0:
			var to := StockNeeds.larder(s, item)
			if to == null:
				break
			var put := n
			var after := Base.store_put(to.data.get("items", {}), {item: put}, Base.room_in(to))
			while after.is_empty() and put > 1:
				put -= 1
				after = Base.store_put(to.data.get("items", {}), {item: put}, Base.room_in(to))
			if after.is_empty():
				break
			to.data["items"] = after
			PackOrder.settle_chest(to)
			var rest: Dictionary = p.data.items.duplicate()
			rest[item] = int(rest[item]) - put
			if rest[item] <= 0:
				rest.erase(item)
			p.data["items"] = rest
			PackOrder.settle_chest(p)
			n -= put
			base._tell(to)
			base._tell(p)
