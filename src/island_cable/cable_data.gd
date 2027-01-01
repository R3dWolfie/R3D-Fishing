class_name CableData
extends RefCounted
## The island cable: a house by your sparks, a drum you sail to an island, and what the islands use and pay.
## Everything is kept in the house's own data:
##
##   owner, owner_name   whose house it is: FarmStand.key_of, the name only to read
##   lines   isle -> {way, jar, used, night, on, by}
##             way     where the cable lies, seen from above, from the house to the post on the jetty
##             jar     sparks in the island's own jar, for the coming night
##             used    what its lamps have used since it paid last
##             on      its lamps are lit now      night   the last day they were lit
##             by      who brought the cable there
##   order   the islands as they were connected: the first one is served first
##   lay     {way, who, at, home}   the drum is out. who: the peer who has it, 0 when it waits at `at`
##   tin     key -> dollars      unpaid   days since the owner looked in it
##   last    {sum, isles}        what the islands paid this morning      day   when that was

const IDEA := "island_cable"
const HOUSE := "cable_house"

const PIECES := {
	HOUSE: {"name": "Cable house", "tab": "Power", "slot": "free", "cost": {"plank": 10, "copper": 8, "glass": 4, "rope": 4, "gear": 2}, "size": Vector3(2.00, 2.05, 1.40), "dry": true,
		"about": "Sends the sparks you have left over to the islands. Put it by your sparks"},
}
const IDEAS := {
	IDEA: {"name": "Island cable", "about": "Sell the sparks you have left over. The islands light up at night", "price": 4000, "needs": "first_sparks", "branch": "Power", "card": Vector2i(2, 1), "pieces": [HOUSE],
		"tip": "Put the cable house by your sparks, take the drum on a boat and sail to an island"},
}
## Takes nothing by itself: Power asks IslandCable.sell for it, once everybody else has had theirs.
const POWER := {"draw": 60.0, "external": true, "rank": 3, "port": 1.72}

## Sparks an island uses in a night, in the order of IsleStories.PEOPLE.
const WANTS: Array[float] = [3200.0, 3600.0, 4400.0, 5200.0, 2600.0]
const PRICE := 2.0                 # dollars for a hundred sparks close by
const FURTHER := 250.0             # and a dollar more for every so many metres
const PIER := Vector2(0, -34)      # measured from here, wherever the house stands
const FINDER := 0.2                # of it is for whoever brought the cable there
const NIGHT := 0.3243              # the share of a day its lamps are lit: from dusk to sunrise
const ENOUGH := 0.15               # of a night's sparks before they go on at dusk
const DARK := 0.02                 # the sun this low is dusk, as for a dusk sensor
const KEEPS := 5                   # days of money the tin holds. Then the cable rests

const STEP := 4.0                  # metres from one point of a way to the next
const LOOP := 5.5                  # coming back this close to it winds the cable in again
const MOST := 220                  # points of a way


static func fresh(key: String, name_: String) -> Dictionary:
	return {"owner": key, "owner_name": name_.left(16), "lines": {}, "order": [], "tin": {}, "unpaid": 0, "day": Clock.day()}


static func line(way: PackedVector2Array, by: String) -> Dictionary:
	return {"way": way, "jar": 0.0, "used": 0.0, "night": 0, "on": false, "by": by}


static func lines(p: Base.Piece) -> Dictionary:
	return p.data.get("lines", {}) if p != null else {}


static func lay(p: Base.Piece) -> Dictionary:
	return p.data.get("lay", {}) if p != null else {}


## Dollars for a hundred sparks on an island with its middle there.
static func rate(center: Vector2) -> float:
	return PRICE + center.distance_to(PIER) / FURTHER


## What a whole night on that island brings.
static func full_night(isle: int, center: Vector2) -> int:
	return roundi(WANTS[isle] * 0.01 * rate(center))


static func in_tin(p: Base.Piece, key := "") -> int:
	var tin: Dictionary = p.data.get("tin", {})
	if not key.is_empty():
		return int(tin.get(key, 0))
	var sum := 0
	for who: String in tin:
		sum += int(tin[who])
	return sum


static func rests(p: Base.Piece) -> bool:
	return int(p.data.get("unpaid", 0)) >= KEEPS and in_tin(p) > 0


## The islands as they're served, without those this world doesn't have.
static func served(p: Base.Piece, sites: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var all := lines(p)
	for isle: int in p.data.get("order", []):
		if all.has(isle) and sites.has(isle):
			out.append(isle)
	return out


## Goes on with a way: one more point, or back along it when somebody turns round.
## Returns how many of the old points stay. -1: nothing changes.
static func go_on(way: PackedVector2Array, at: Vector2) -> int:
	if way.is_empty():
		return 0
	if way[-1].distance_to(at) < STEP:
		return -1
	for i in way.size() - 2:
		if way[i].distance_to(at) < LOOP:
			return i + 1
	return way.size()


## Fewer points for the same way.
static func thinned(way: PackedVector2Array, off := 0.6) -> PackedVector2Array:
	if way.size() < 3:
		return way
	var keep := {0: true, way.size() - 1: true}
	var todo: Array[Vector2i] = [Vector2i(0, way.size() - 1)]
	while not todo.is_empty():
		var span: Vector2i = todo.pop_back()
		var worst := off
		var at := -1
		for i in range(span.x + 1, span.y):
			var far := way[i].distance_to(Geometry2D.get_closest_point_to_segment(way[i], way[span.x], way[span.y]))
			if far > worst:
				worst = far
				at = i
		if at > 0:
			keep[at] = true
			todo.append(Vector2i(span.x, at))
			todo.append(Vector2i(at, span.y))
	var out := PackedVector2Array()
	for i in way.size():
		if keep.has(i):
			out.append(way[i])
	return out


static func length(way: PackedVector2Array) -> float:
	var sum := 0.0
	for i in way.size() - 1:
		sum += way[i].distance_to(way[i + 1])
	return sum


## The same way from a house that stands somewhere else now: straight to the nearest bit of it.
static func from_new(way: PackedVector2Array, house: Vector2) -> PackedVector2Array:
	var best := 0
	for i in way.size():
		if way[i].distance_to(house) <= way[best].distance_to(house):
			best = i
	var out := PackedVector2Array([house])
	for i in range(best, way.size()):
		if i == way.size() - 1 or way[i].distance_to(house) > 1.0:
			out.append(way[i])
	return out


# ------------------------------------------------------------------ what comes out of a save

static func _way(raw: Variant) -> PackedVector2Array:
	var out := PackedVector2Array()
	if raw is PackedVector2Array or raw is Array:
		for at: Variant in raw:
			if at is Vector2 and at.is_finite() and absf(at.x) < 2000.0 and absf(at.y) < 2000.0 and out.size() < MOST:
				out.append(at)
	return out


static func _number(raw: Variant, most: float) -> float:
	return clampf(float(raw), 0.0, most) if (raw is float or raw is int) and is_finite(float(raw)) else 0.0


static func tidy_lines(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for isle: Variant in raw:
			var row: Variant = raw[isle]
			if isle is int and isle >= 0 and isle < WANTS.size() and row is Dictionary and _way(row.get("way")).size() >= 2:
				var one := line(_way(row.way), str(row.get("by", "")).left(80))
				one.jar = _number(row.get("jar"), WANTS[isle])
				one.used = _number(row.get("used"), WANTS[isle] * 2.0)
				one.night = int(_number(row.get("night"), 1e9))
				one.on = row.get("on") is bool and row.on
				out[isle] = one
	return out


## Old, cut off or made up: what's left of it is always a house that works.
static func tidy(d: Dictionary) -> void:
	d["owner"] = str(d.get("owner", "")).left(80)
	d["owner_name"] = str(d.get("owner_name", "")).left(16)
	d["lines"] = tidy_lines(d.get("lines"))
	var order: Array = []
	if d.get("order") is Array:
		for isle: Variant in d.order:
			if isle is int and d.lines.has(isle) and not isle in order:
				order.append(isle)
	for isle: int in d.lines:
		if not isle in order:
			order.append(isle)
	d["order"] = order
	var tin := {}
	if d.get("tin") is Dictionary:
		for key: Variant in d.tin:
			if key is String and _number(d.tin[key], 1e6) >= 1.0:
				tin[key] = int(_number(d.tin[key], 1e6))
	d["tin"] = tin
	d["unpaid"] = int(_number(d.get("unpaid"), 1000.0))
	d["day"] = int(_number(d.get("day", Clock.day()), 1e9))
	var last: Variant = d.get("last")
	if last is Dictionary:
		d["last"] = {"sum": int(_number(last.get("sum"), 1e6)), "isles": int(_number(last.get("isles"), 5.0))}
	else:
		d.erase("last")
	var out: Variant = d.get("lay")
	if out is Dictionary and not out.is_empty() and out.get("at") is Vector3 and out.at.is_finite() and _way(out.get("way")).size() > 0:
		d["lay"] = {"way": _way(out.way), "at": out.at, "who": int(_number(out.get("who"), 2147483647.0))}
	else:
		d.erase("lay")
