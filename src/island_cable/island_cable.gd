class_name IslandCable
extends Node3D
## The sparks you have left over, sent to the islands: the drum on its way over, what each island has in
## its jar, when its lamps are on and what it pays. All of it is worked out on the host. What's in the
## house's data is in CableData.

const TICK := 0.2
const REACH := 5.0
const JUMP := 30.0                 # further than this in one look isn't sailing: the drum stays
const IDLE := 180.0                # seconds without a step, with others about, and it's put down
const WHATS := ["drum", "back", "take", "plug", "tin", "mind"]

var world: World
var hands := CableHands.new()
var view := CableView.new()
var kept := {}                     # lines without a house: {lines, order}. The next one gets them
var sends := 0.0                   # sparks a second, just now
var jars := {}                     # isle -> how full, 0 to 1. Everybody has these two
var _left := TICK
var _id := 0
var _search := 0.0
var _held := {}                    # host: the data of the house that stood a moment ago
var _posts := {}                   # isle -> [the site it was worked out for, where]
var _still := [Vector3.INF, 0.0]   # host: where whoever has the drum was, and for how long
var _sold := 0.0
var _seconds := 0.0
var _told := []
var _tell_left := 0.0


func _ready() -> void:
	name = "IslandCable"
	hands.cable = self
	view.cable = self
	view.name = "View"
	add_child(view)


func reset() -> void:
	kept = {}
	jars = {}
	sends = 0.0
	_id = 0
	_held = {}
	_posts.clear()
	_told = []
	_sold = 0.0
	_seconds = 0.0
	view.reset()


func save_state() -> Dictionary:
	if world.hosting:
		_look_after()
	return kept


func load_state(raw: Variant) -> void:
	kept = {}
	if raw is Dictionary and not raw.is_empty():
		var d: Dictionary = raw.duplicate(true)
		CableData.tidy(d)
		if not d.lines.is_empty():
			kept = {"lines": d.lines, "order": d.order}


func send_to(peer: int) -> void:
	if house() != null:
		_meter.rpc_id(peer, sends, _jar_list())


## The one cable house in this world, or null.
func house() -> Base.Piece:
	var p: Base.Piece = world.base.pieces.get(_id)
	if p != null and p.kind == CableData.HOUSE:
		return p
	_id = 0
	if _search > 0.0:
		return null
	_search = 0.4
	for q: Base.Piece in world.base.pieces.values():
		if q.kind == CableData.HOUSE:
			_id = q.id
			return q
	return null


## A new one is found at once, not with the next search.
func placed(p: Base.Piece) -> void:
	if p.kind == CableData.HOUSE:
		CableData.tidy(p.data)
		_id = p.id


func why_not(kind: String) -> String:
	return "You have one already, and it reaches every island" if kind == CableData.HOUSE and house() != null else ""


## The islands that have no cable yet.
func waiting() -> Array[int]:
	var out: Array[int] = []
	var all := CableData.lines(house())
	for isle: int in world.isles.sites:
		if not all.has(isle):
			out.append(isle)
	return out


func full() -> bool:
	var p := house()
	return p != null and CableData.served(p, world.isles.sites).all(func(isle: int) -> bool: return float(jars.get(isle, 0.0)) > 0.985)


## Where the cable goes in: a post on the jetty, on the side without the lamp.
func post_at(isle: int) -> Vector3:
	var site: IsleSite = world.isles.sites.get(isle)
	if site == null:
		return Vector3.INF
	var known: Array = _posts.get(isle, [null, Vector3.ZERO])
	if known[0] == site:
		return known[1]
	var ends := jetty(site)
	var at := (ends[0] as Vector3).lerp(ends[1], 0.80) + Vector3(-0.80, 0.065, 0)
	_posts[isle] = [site, at]
	return at


## Both ends of an island's jetty, on top of its planks. The same sums as where it's built (IsleModels).
static func jetty(site: IsleSite) -> Array[Vector3]:
	var edge := 18
	while edge < 33 and site.world.terrain.height(site.center.x + 2.0, site.center.y + edge) > 0:
		edge += 1
	var a := site.ground(Vector2(2, edge - 4))
	var b := site.ground(Vector2(2, edge + 2))
	a.y = maxf(a.y, 0.52)
	b.y = 0.52
	return [a, b]


## The peer who has the drum. 0: nobody.
func carrier() -> int:
	var who := int(CableData.lay(house()).get("who", 0))
	return who if world.players.has(who) else 0


## Where the drum is when nobody has it, or INF.
func left_at() -> Vector3:
	var lay := CableData.lay(house())
	return lay.at if not lay.is_empty() and carrier() == 0 else Vector3.INF


## The island it's closest to now, of those without a cable: [isle, metres], or [-1, INF].
func nearest(at: Vector3) -> Array:
	var best := [-1, INF]
	for isle in waiting():
		var far := Vector2(at.x, at.z).distance_to(Vector2(post_at(isle).x, post_at(isle).z))
		if far < float(best[1]):
			best = [isle, far]
	return best


# ------------------------------------------------------------------ sparks, from Power

## What nobody took in the step that just ended. Lamps, machines and jars had theirs before, and whoever
## asks by themselves had a whole step to do it. So it can't be anything somebody needs.
func sell(power: Power, seconds: float) -> void:
	var p := house()
	if p == null:
		return
	_seconds += seconds
	var grid: Power.Grid = power._grid_of.get(p.id)
	if grid == null or not grid.open or grid.spare <= 0.0 or CableData.rests(p):
		return
	var left := grid.spare
	var all := CableData.lines(p)
	for isle in CableData.served(p, world.isles.sites):
		var takes := minf(left, CableData.WANTS[isle] - float(all[isle].jar))
		if takes > 0.0:
			all[isle].jar = float(all[isle].jar) + takes
			left -= takes
	var sold := grid.spare - left
	if sold <= 0.0:
		return
	grid.spare = left
	_sold += sold
	power._balance(p.id, -sold)                # so the copper cables that bring it here glow
	for source: int in grid.sources:
		if grid.made > 0.0 and power.devices.has(source):
			power._balance(source, sold * float(power._last_made.get(source, 0.0)) / grid.made)


## The islands' lamps, for as long as there's something in their jars. `time` is when, while you sleep too.
func burn(seconds: float, time: float) -> void:
	var p := house()
	if p == null:
		return
	var dark := Clock.sun(time) <= CableData.DARK
	var today := int(time / Clock.DAY) + 1
	var all := CableData.lines(p)
	for isle in CableData.served(p, world.isles.sites):
		var row: Dictionary = all[isle]
		if not dark or fposmod(time / Clock.DAY, 1.0) < 0.5:       # the last of the dark belongs to the morning
			row.on = false
			continue
		if not row.on and int(row.night) != today and float(row.jar) >= CableData.WANTS[isle] * CableData.ENOUGH:
			row.on = true
			row.night = today
		if row.on:
			var uses := minf(float(row.jar), CableData.WANTS[isle] * seconds / (Clock.DAY * CableData.NIGHT))
			row.jar = float(row.jar) - uses
			row.used = float(row.used) + uses
			if float(row.jar) <= 0.01:
				row.on = false


# ------------------------------------------------------------------ on the host

func _process(delta: float) -> void:
	_search -= delta
	if not Net.active or not world.hosting:
		return
	_left -= delta
	if _left <= 0.0:
		_left += TICK
		if _left <= 0.0:
			_left = TICK
		tick(TICK)


func tick(delta: float) -> void:
	_look_after()
	var p := house()
	if p == null:
		return
	if p.data.has("lay"):
		_carry(p, delta)
	_payday(p)
	p = house()
	_tell_left -= delta
	var lit := CableData.served(p, world.isles.sites).map(func(isle: int) -> Array: return [isle, CableData.lines(p)[isle].on])
	if _told != lit:
		_told = lit
		world.base._tell(p)
	if _tell_left <= 0.0:
		_tell_left = 2.0
		sends = _sold / _seconds if _seconds > 0.5 else 0.0
		_sold = 0.0
		_seconds = 0.0
		_meter.rpc(sends, _jar_list())


func _jar_list() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var all := CableData.lines(house())
	for isle in CableData.WANTS.size():
		out.append(float(all[isle].jar) / CableData.WANTS[isle] if all.has(isle) else 0.0)
	return out


## The cables stay where they are when the house is taken down, and the money goes to whoever it's for.
func _look_after() -> void:
	var p := house()
	if p == null and not _held.is_empty() and _search <= 0.3 and not world.base.pieces.has(_held.id):
		var d: Dictionary = _held.data
		_held = {}
		_pay_all(d)
		if not d.get("lines", {}).is_empty():
			kept = {"lines": d.lines, "order": d.order}
		return
	if p == null:
		return
	_held = {"id": p.id, "data": p.data}
	if not kept.is_empty():
		var at := Vector2(p.pos.x, p.pos.z)
		for isle: int in kept.lines:
			if not p.data.lines.has(isle):
				p.data.lines[isle] = kept.lines[isle]
				p.data.lines[isle].way = CableData.from_new(kept.lines[isle].way, at)
				p.data.order.append(isle)
		kept = {}
		world.base._tell(p)
		_held.data = p.data


func _carry(p: Base.Piece, delta: float) -> void:
	var lay := CableData.lay(p)
	if int(lay.who) == 0:
		return
	var who: Player = world.players.get(int(lay.who))
	if who == null or who.asleep:
		_down(p)
		return
	var ship := world.shipyard.aboard(who.id)
	var at := Together.where(who) if ship == null else ship.global_transform * Vector3(0, 0, 1.6)
	if ship is Balloon or at.distance_to(lay.at) > JUMP:
		_down(p)
		return
	lay.at = at
	if at.distance_to(_still[0]) > 3.0 or world.players.size() == 1:
		_still = [at, 0.0]
	_still[1] = float(_still[1]) + delta
	if float(_still[1]) > IDLE:
		_down(p)
		return
	var way: PackedVector2Array = lay.way
	var spot := Vector2(at.x, at.z)
	var keeps := CableData.go_on(way, spot)
	if keeps < 0:
		return
	_wound(way, keeps, spot)
	lay.way = way
	_paid_out.rpc(keeps, spot)
	if way.size() >= CableData.MOST - 2:
		var less := CableData.thinned(way, 0.6)
		var off := 1.2
		while less.size() > CableData.MOST / 2:
			less = CableData.thinned(way, off)
			off *= 2.0
		lay.way = less
		world.base._tell(p)


static func _wound(way: PackedVector2Array, keeps: int, at: Vector2) -> void:
	way.resize(mini(keeps, way.size()))
	way.append(at)


## Nobody has it any more. It stands there, or floats, and waits.
func _down(p: Base.Piece) -> void:
	p.data.lay.who = 0
	world.base._tell(p)
	_note.rpc("The cable drum waits %s" % ("on the water" if afloat(p.data.lay.at) else "where it was put down"), p.data.lay.at)


## Is that a place where it floats?
func afloat(at: Vector3) -> bool:
	return world.terrain.height(at.x, at.z) < -0.35 and at.y < 0.75


## In the morning each island pays for what its lamps used.
func _payday(p: Base.Piece) -> void:
	var today := Clock.day()
	if int(p.data.day) == today:
		return
	var back := today < int(p.data.day)         # the clock was put back
	p.data["day"] = today
	if back:
		for isle: int in CableData.lines(p):
			CableData.lines(p)[isle].night = 0
		return
	var sum := 0
	var n := 0
	for isle in CableData.served(p, world.isles.sites):
		var row: Dictionary = CableData.lines(p)[isle]
		var pays := roundi(minf(float(row.used), CableData.WANTS[isle]) * 0.01 * CableData.rate(world.isles.sites[isle].center))
		row.used = 0.0
		if pays <= 0:
			continue
		sum += pays
		n += 1
		var by: String = row.by
		var theirs := 0 if by.is_empty() or by == p.data.owner else roundi(pays * CableData.FINDER)
		_owe(p, by, theirs)
		_owe(p, p.data.owner, pays - theirs)
	p.data["last"] = {"sum": sum, "isles": n}
	if sum > 0:
		p.data["unpaid"] = int(p.data.unpaid) + 1
	world.base._tell(p)
	if sum > 0:
		for peer: int in world.players:
			if CableData.in_tin(p, Cafe.key_of(peer)) > 0:
				_say.rpc_id(peer, "The islands paid $%d. It's in the tin of the cable house" % sum)


static func _owe(p: Base.Piece, key: String, sum: int) -> void:
	if sum > 0 and not key.is_empty():
		p.data.tin[key] = int(p.data.tin.get(key, 0)) + sum


## What's in the tin goes on the totals that players' packs know too, as from a restaurant's till. Who is
## away gets it when they're back.
func _pay_all(d: Dictionary) -> void:
	for key: String in d.get("tin", {}):
		world.cafe.earned[key] = int(world.cafe.earned.get(key, 0)) + int(d.tin[key])
	d["tin"] = {}
	d["unpaid"] = 0
	for peer: int in world.players:
		if world.cafe.earned.has(Cafe.key_of(peer)):
			world.cafe.pay_out(peer, "from the islands")


# ------------------------------------------------------------------ asking

func ask(what: String, isle := -1) -> void:
	_ask.rpc_id(1, what, isle)


@rpc("any_peer", "reliable", "call_local")
func _ask(what: String, isle: int) -> void:
	if not multiplayer.is_server() or not Net.active or not what in WHATS:
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	var p := house()
	if who == null or p == null or who.frozen or who.asleep or world.base.power.limited(peer, "island cable", 0.2):
		return
	var no := _do(peer, who, p, what, isle)
	if no.is_empty():
		world.base._tell(house())
	elif no != "-":
		_say.rpc_id(peer, no)


func _by(who: Player, at: Vector3, more := 0.0) -> bool:
	return (Together.where(who) + Vector3.UP * Player.EYE).distance_to(at) < REACH + more + (0.0 if who.local else 0.6)


## "" when something changed, "-" when nothing did, else why not.
func _do(peer: int, who: Player, p: Base.Piece, what: String, isle: int) -> String:
	var key := Cafe.key_of(peer)
	var lay := CableData.lay(p)
	if what in ["drum", "back", "tin", "mind"] and not _by(who, p.pos + Vector3.UP):
		return "Come closer to the cable house"
	match what:
		"drum":
			if not lay.is_empty():
				return "The drum is already out"
			if waiting().is_empty():
				return "Every island has its cable"
			p.data["lay"] = {"way": PackedVector2Array([Vector2(p.pos.x, p.pos.z)]), "who": peer, "at": Together.where(who)}
			_still = [Together.where(who), 0.0]
			_say.rpc_id(peer, "Take the drum on a boat and sail to an island. The cable runs out behind you")
			return ""
		"back":
			if lay.is_empty():
				return "-"
			if carrier() not in [0, peer]:
				return "%s has the drum" % Net.name_of(carrier())
			p.data.erase("lay")
			_note.rpc("The cable is wound up again", p.pos)
			return ""
		"take":
			if lay.is_empty() or carrier() != 0:
				return "-"
			if not _by(who, lay.at + Vector3.UP * 0.4, 1.0):
				return "Come closer to the drum"
			if world.shipyard.aboard(peer) is Balloon:
				return "It's too heavy for the balloon"
			lay.who = peer
			lay.at = Together.where(who)
			_still = [lay.at, 0.0]
			return ""
		"plug":
			if carrier() != peer or not isle in waiting():
				return "-"
			if not _by(who, post_at(isle) + Vector3.UP, 0.8):
				return "Come closer to the post"
			var way: PackedVector2Array = lay.way
			var end := post_at(isle)
			way.append(Vector2(end.x, end.z))
			p.data.lines[isle] = CableData.line(CableData.thinned(way), key)
			p.data.order.append(isle)
			p.data.erase("lay")
			world.base._tell(p)
			_plugged.rpc(isle)
			return "-"
		"tin":
			var mine := CableData.in_tin(p, key)
			if mine <= 0 or key.is_empty():
				return "The tin is empty" if CableData.in_tin(p) == 0 else ("What's in the tin is for %s" % p.data.owner_name if key != p.data.owner else "What's left is for whoever brought you the cable")
			p.data.tin.erase(key)
			if key == p.data.owner:
				p.data["unpaid"] = 0
			world.cafe.earned[key] = int(world.cafe.earned.get(key, 0)) + mine
			world.cafe.pay_out(peer, "from the islands")
			return ""
		"mind":
			# Nobody has looked in it for days: whoever wants to goes on with it. What was in it stays theirs.
			if not CableData.rests(p) or key.is_empty() or key == p.data.owner or world.players.keys().any(func(other: int) -> bool: return Cafe.key_of(other) == p.data.owner):
				return "-"
			_pay_all(p.data)
			p.data["owner"] = key
			p.data["owner_name"] = Net.name_of(peer).left(16)
			_note.rpc("%s looks after the cable house now" % Net.name_of(peer), p.pos)
			return ""
	return "-"


# ------------------------------------------------------------------ what everybody hears

@rpc("authority", "reliable", "call_local")
func _say(words: String) -> void:
	world.base.said.emit(words)


## For whoever is close enough to care.
@rpc("authority", "reliable", "call_local")
func _note(words: String, at: Vector3) -> void:
	if world.me != null and world.me.global_position.distance_to(at) < 60.0:
		world.base.said.emit(words)


@rpc("authority", "reliable")
func _paid_out(keeps: int, at: Vector2) -> void:
	var lay := CableData.lay(house())
	if lay.is_empty() or keeps < 0 or not at.is_finite():
		return
	var way: PackedVector2Array = lay.way
	_wound(way, keeps, at)
	lay.way = way
	lay.at = Vector3(at.x, 0, at.y)


@rpc("authority", "unreliable_ordered", "call_local")
func _meter(now: float, full_: PackedFloat32Array) -> void:
	if not is_finite(now) or full_.size() != CableData.WANTS.size():
		return
	sends = maxf(now, 0.0)
	for isle in full_.size():
		jars[isle] = clampf(full_[isle], 0.0, 1.0)


@rpc("authority", "reliable", "call_local")
func _plugged(isle: int) -> void:
	if world.isles.sites.has(isle):
		view.plugged(isle)


# ------------------------------------------------------------------ for the others

## Is somebody up later than usual, because there's light? From IsleResident, the same everywhere.
func late(isle: int, time: float) -> bool:
	var p := house()
	return p != null and CableData.lines(p).has(isle) and int(CableData.lines(p)[isle].night) == int(time / Clock.DAY) + 1


## Host: what an islander says about it in passing, or "".
func line(isle: int, seen: Dictionary) -> String:
	if not CableData.lines(house()).has(isle):
		return ""
	var key := "cable_%d" % isle
	var n := int(seen.get(key, 0))
	seen[key] = n + 1
	if n % 5 != 1:
		return ""
	return CableWords.LINES[isle][1 + (n / 5) % (CableWords.LINES[isle].size() - 1)]


## A mark on the compass and the map: the drum that waits, or the next island while it's being laid.
func marks(me: Player) -> Array:
	var p := house()
	if p == null or not p.data.has("lay"):
		return []
	var from := left_at()
	if from.is_finite():
		return [[from, Color("e8705c"), "Cable drum", false]]
	var ship := world.shipyard.aboard(me.id)
	if carrier() != me.id and (ship == null or world.shipyard.aboard(carrier()) != ship):
		return []
	var to := nearest(me.global_position)
	return [] if int(to[0]) < 0 else [[post_at(to[0]), Color("e8705c"), CableWords.isle_name(to[0]), false]]


## Under what E does on a boat with the drum on it.
func aboard_words(ship: Ship) -> String:
	if not CableData.lay(house()).is_empty() and world.shipyard.aboard(carrier()) == ship:
		var to := nearest(ship.global_position)
		if int(to[0]) >= 0:
			return "\nThe post on %s, %d m" % [CableWords.isle_name(to[0]), roundi(to[1])] if float(to[1]) > 14.0 else "\nPlug it in at the post on the jetty"
	return ""
