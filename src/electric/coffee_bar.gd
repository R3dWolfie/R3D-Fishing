class_name CoffeeBar
extends RefCounted
## A bar for the coffee machine, with stools along its front. Guests come here just for a coffee, in
## the morning and in the evening. Their stools are CafeSite.stools, apart from the seats at tables,
## so nobody who wants to eat goes without one. The guests are ordinary guests with a mark, "bar":
## their steps in between are "thirsty" (they'd like a coffee) and "sipping" (they have it).
##   data   {jar: {n, day}}       coins in the glass today, only to look at

const TOP := 0.86
const HALF := Vector2(1.30, 0.43)
const BACK := -0.17                # the middle of a machine, towards whoever works here
const BEHIND := 0.86               # where they stand, from the middle of the bar
const ROOM := 0.93                 # a machine stays this near to the middle, beside the cups and the glass

const MORNING := 0.34              # share of the day: they come before this
const EVENING := 0.48              # and after this
const GAP := 58.0                  # seconds between two of them
const FEWER := 2.0                 # longer when somebody else makes the coffee: they like to see you
const MOST := 4                    # at the same time, if there are stools
const WAFFLES := 0.10              # how many would like a waffle with it, where there are waffles
const SIPS := 20.0
const PATIENT := [60.0, 150.0]     # a yawn, and "another day"
const JUST_COFFEE := 75.0          # they don't wait longer than this for the waffle

const ORDERS := ["%s, please. Only that.", "Just %s. I've eaten.", "%s. I can't stay long."]
const GOOD := ["That was hot. Good.", "I'm awake now.", "Good coffee. I'll row faster."]
const DRAWN := ["There was a picture on it. I drank it.", "I drank the picture last.", "Did you draw that? On a cup?"]
const PLAIN := ["It was coffee.", "Warm and brown. Thanks."]
const SLOW := ["I have to go. Coffee another day.", "I'll have the coffee next time."]
const NO_WAFFLE := ["Just the coffee, then.", "Never mind the waffle."]


# ------------------------------------------------------------------ where things stand

static func local(bar: Base.Piece, at: Vector3) -> Vector3:
	return (at - bar.pos).rotated(Vector3.UP, -bar.yaw)


## The bar under a machine, null when it stands on something else.
static func under(base: Base, p: Base.Piece) -> Base.Piece:
	var table := base.table_at(p.pos)
	return table if table != null and table.kind == ElectricData.BAR else null


## Does a machine fit here? Its corners are 34 by 19 cm from the middle. The front is for cups.
static func fits(bar: Base.Piece, pos: Vector3, yaw: float) -> bool:
	var mid := local(bar, pos)
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.19, 0.19]:
			var at := mid + Vector3(x, 0, z).rotated(Vector3.UP, yaw - bar.yaw)
			if absf(at.x) > ROOM or at.z < -HALF.y + 0.03 or at.z > 0.06:
				return false
	return true


## In the hammer's paw a machine turns to whoever works behind the bar. R turns it round.
static func lay(builder: Builder, bar: Base.Piece) -> bool:
	if not builder.kind in ElectricData.SMALL:
		return false
	var mid := local(bar, builder._pos)
	var at := bar.pos + Vector3(clampf(mid.x, -ROOM + 0.35, ROOM - 0.35), 0, BACK).rotated(Vector3.UP, bar.yaw)
	builder._pos = Vector3(at.x, Base.top_of(bar), at.z)
	builder._yaw = bar.yaw + PI * (1 + builder._turns % 2)
	builder.why = builder.player.world.base.why_not(builder.kind, Vector3i.ZERO, 0, builder._pos, builder._yaw)
	return true


## The machine on a bar of this place that could make a coffee now, null for none.
static func machine(cafe: Cafe, s: CafeSite) -> Base.Piece:
	for p: Base.Piece in s.gear:
		if p.kind == ElectricData.COFFEE and under(s.base, p) != null and Electric.ready(s.base.power, p) and ElectricCafe._beans(cafe, p):
			return p
	return null


static func empty_stools(cafe: Cafe, id: int, s: CafeSite) -> Array:
	return cafe.guests._free_places(id, s, s.stools) if not s.stools.is_empty() else []


# ------------------------------------------------------------------ who comes

static func hours(world: World) -> bool:
	var part := Clock.part()
	return part > CafeData.OPENS and part < MORNING or part > EVENING and part < CafeData.last_boat(world)


## Host, four times a second.
static func tick(cafe: Cafe, delta: float) -> void:
	for id: int in cafe.places:
		var rec: Dictionary = cafe.places[id]
		if id <= 0 or not rec.open or int(rec.served) <= 0 or not hours(cafe.world):
			continue
		rec["bar_wait"] = float(rec.get("bar_wait", 12.0)) - delta
		if rec.bar_wait > 0.0:
			continue
		rec["bar_wait"] = 3.0
		var s := cafe.site(id)
		if s == null or s.stools.is_empty() or cafe.party.holds(id) or machine(cafe, s) == null or not _minded(cafe, id, s):
			continue
		if sitting(cafe, id) < mini(MOST, s.stools.size()) and cafe.visits.size() < CafeData.WORLD_MOST and _set_out(cafe, id, s):
			rec["bar_wait"] = GAP * lerpf(1.25, 0.8, Cafe.shells(rec) / 5.0) * cafe.guests._rng.randf_range(0.75, 1.25) * (1.2 if cafe.world.weather.is_raining() else 1.0) * (1.0 if cafe.staff._duty(id, Barista.JOB).is_empty() else FEWER)
			if not cafe.rider_near(s.sign_piece.pos, 60.0):
				rec["bar_wait"] *= CafeGuests.AWAY


## Somebody has to be there who can make one.
static func _minded(cafe: Cafe, id: int, s: CafeSite) -> bool:
	return cafe.rider_near(s.sign_piece.pos, 60.0) or not cafe.staff._duty(id, Barista.JOB).is_empty()


## On foot along the beach at home, from a side where nobody would see them come out of nowhere.
static func _from_beach(cafe: Cafe, s: CafeSite, seat: Dictionary) -> Dictionary:
	for x: float in [-20.0, 20.0, -13.0, 13.0, 0.0]:
		var at := Neighbours.BEACH + Vector3(x, 0, 0)
		at.y = cafe.world.ground_at(at + Vector3.UP * 3.0)
		at = s.walk.stand(NeighbourRoom.cell_at(at))
		if at.is_finite() and not cafe.rider_near(at, 11.0) and not s.way_to(s.piece(seat.seat), at).is_empty():
			return {"kind": "foot", "dock": at, "land": at, "sea": at}
	return {}


static func sitting(cafe: Cafe, id: int) -> int:
	return cafe.of_place(id).filter(func(v: Dictionary) -> bool: return v.has("bar") and not v.phase in ["going", "out", "homeward"]).size()


## Places for boats on top of the usual ones, so nobody who comes to eat finds them all taken.
static func boats(s: CafeSite) -> int:
	return mini(MOST, s.stools.size()) + 2 if not s.stools.is_empty() else 0


static func _set_out(cafe: Cafe, id: int, s: CafeSite) -> bool:
	var g := cafe.guests
	var able := empty_stools(cafe, id, s).filter(func(row: Dictionary) -> bool: return g._reachable(row, s))
	if able.is_empty():
		return false
	var seat: Dictionary = able[g._rng.randi() % able.size()]
	var ways := cafe.ways.of(s, s.base.pieces[seat.seat], s.layout)
	var way := g._pick_way(s, seat)
	if ways.size() > 1 and ways.filter(func(w: Dictionary) -> bool: return w.kind == "foot" or g._berth_free(w.dock)).size() < 2:
		way = _from_beach(cafe, s, seat)                    # the last place for a boat is for whoever comes to eat
	if way.is_empty():
		return false
	var who := g._somebody(cafe.places[id])
	if who.is_empty():
		return false
	var v := g._new_visit(id, who, seat)
	v["bar"] = true
	v.way = way
	if way.kind != "foot":
		g._go(v, "rowing", CafeGuests._row(way.sea, way.dock))
	elif not g._walk_in(v, s, way.land):
		cafe.visits.erase(v.id)
		return false
	return true


# ------------------------------------------------------------------ at the bar

## The host, four times a second. True when there's nothing else to do for this guest.
static func step(g: CafeGuests, v: Dictionary, s: CafeSite, at: Vector3, delta: float) -> bool:
	if not v.has("bar") or s == null:
		return false
	match String(v.phase):
		"choosing":
			if g._still_there(v, s, at) and v.t > 2.0 + float(int(v.id) % 3) * 0.6:
				_order(g, v, s)
			return true
		"waiting":                                 # for the waffle, like anybody at a table
			if float(v.wait) < JUST_COFFEE:
				return false
			v.dish = ""
			g.cafe._says.rpc(v.id, v.home, CafeWords.pick(NO_WAFFLE, v.id))
			if v.has("cup"):
				_sip(g, v, String(v.get("cup_by", "")))
			else:
				g._go(v, "thirsty")
			return true
		"thirsty":
			if not g._still_there(v, s, at):
				return true
			v.wait = float(v.wait) + delta
			if v.wait > PATIENT[1]:
				g.cafe._says.rpc(v.id, v.home, CafeWords.pick(SLOW, v.id))
				g._leave(v, at)
			elif v.wait > PATIENT[0] and int(v.mood) == 0:
				v.mood = 1
				g.publish(v)
			return true
		"sipping":
			if v.t > SIPS + float(int(v.id) % 4) * 3.0:
				v.hearts = _hearts(v, s)
				g._go(v, "enjoying")               # from here on like everybody: they say something, pay and go
				g._react(v)
			return true
	return false


static func _order(g: CafeGuests, v: Dictionary, s: CafeSite) -> void:
	var cafe := g.cafe
	var rec: Dictionary = cafe.places[v.place]
	var p := machine(cafe, s)
	v.wait = 0.0
	v.asked = Clock.now
	v["drink"] = ElectricCafe.kind_for(cafe, p, g._rng) if p != null else "coffee"
	var likes := WAFFLES if cafe.staff._duty(v.place, Barista.JOB).is_empty() else WAFFLES / FEWER
	if g._rng.randf() < likes and rec.menu.any(func(line: Dictionary) -> bool: return line.dish == ElectricFood.WAFFLE):
		v.dish = ElectricFood.WAFFLE
		g._go(v, "waiting")
		cafe._says.rpc(v.id, v.home, CafeWords.order(Cafe.dish_name(rec, v.dish), v.id))
		return
	v.dish = ""
	g._go(v, "thirsty")
	var words := CafeWords.pick(ORDERS, v.id) % Drinks.one(v.drink)
	cafe._says.rpc(v.id, v.home, words[0].to_upper() + words.substr(1))


## A cup has been set down in front of somebody at the bar. `server` is a player's key or "staff:7".
static func served(cafe: Cafe, v: Dictionary, server: String) -> void:
	v["cup_by"] = server
	if v.phase == "thirsty":
		_sip(cafe.guests, v, server)
	for peer: int in cafe.world.players:
		if not server.is_empty() and server == Cafe.key_of(peer):
			cafe._count_served.rpc_id(peer)


static func _sip(g: CafeGuests, v: Dictionary, server: String) -> void:
	v.server = server
	v.bill = {"place": v.place, "pay": int(v.get("drink_due", 0)), "tip": 0, "by": "" if server.begins_with("staff") else server, "server": server, "gift": ""}
	v.erase("drink_due")
	g._go(v, "sipping")
	_coin(g.cafe, g.cafe.world.base.pieces.get(String(v.key).get_slice(":", 0).to_int()))


static func _hearts(v: Dictionary, s: CafeSite) -> int:
	var n := float(CafeMenu.stars(v.cup)) + float(v.get("cup_hearts", 0.0)) + 0.4 * float(v.hello) + 0.4 * float(ElectricCafe.morning())
	n += clampf(s.comforts.size() / 8.0, 0.0, 1.0) * 0.9 - 0.6 * float(int(v.mood) > 0)
	return clampi(roundi(n), 1, 5)


## What they say when they've had it.
static func verdict(v: Dictionary) -> String:
	if not Drinks.art_of(v.get("cup", "")).is_empty() and int(v.id) % 3 > 0:
		return CafeWords.pick(DRAWN, v.id)
	return CafeWords.pick(GOOD if int(v.hearts) >= 3 else PLAIN, v.id)


static func _coin(cafe: Cafe, bar: Base.Piece) -> void:
	if bar == null or bar.kind != ElectricData.BAR:
		return
	bar.data["jar"] = {"n": coins(bar) + 1, "day": Clock.day()}
	cafe.world.base._tell(bar)


static func coins(bar: Base.Piece) -> int:
	var jar: Dictionary = bar.data.get("jar", {})
	return int(jar.get("n", 0)) if int(jar.get("day", 0)) == Clock.day() else 0


# ------------------------------------------------------------------ what it says

## Looking at the bar: the next thing it needs, or when people come.
static func look(cafe: Cafe, h: Hands, p: Base.Piece) -> bool:
	if h.player.building() or h.player.held in ["brush", "bucket"]:
		return false
	h.prompt = says(cafe, p)
	return true


static func says(cafe: Cafe, p: Base.Piece) -> String:
	var base := cafe.world.base
	var s := cafe.site(cafe.place_of(p))
	if s == null or s is CafeDeck:
		return "Put it near your restaurant sign"
	var on: Base.Piece = null
	for q: Base.Piece in s.gear:
		if q.kind == ElectricData.COFFEE and under(base, q) == p:
			on = q
	if on == null:
		return "Coffee bar\nPut a coffee machine on it"
	var n := s.stools.filter(func(row: Dictionary) -> bool: return row.table == p.id).size()
	if n == 0:
		return "Coffee bar\nPut stools along the front"
	var no := Electric.why(base.power, on)
	if no:
		return "The coffee machine is cold\n" + no
	if not ElectricCafe._beans(cafe, on):
		return "Coffee bar\nThe machine needs coffee beans"
	return "Coffee bar with %d stool%s\nGuests come for a coffee in the morning and the evening" % [n, "" if n == 1 else "s"]
