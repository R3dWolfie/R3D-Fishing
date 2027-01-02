class_name CafeRegulars
extends Node3D
## Guests who come back every few days. Each of the six has a chair they go to first, a dish they
## come for and a habit you can see, tells a bit more after the 2nd, 4th, 6th and 9th good evening,
## and leaves a present after the last one. The world remembers them, not a player: whoever looks
## after them moves it on, and what they told can be heard again on another day.
##
##   book   who -> {good, told, next, place, seat, box}: good evenings, bits told, the day they come
##          again, their restaurant, where their plate stands, and whether the present was given

const ORDER := ["minnow", "oskar", "gus", "rolo", "juno", "barnaby"]
## `after`: guests this world has served before they turn up. `comes`: their time of the day.
## `taste`: of a dish of your own, what makes it as good as their favourite.
const LIST := {
	"minnow": {"after": 3, "comes": 0.04, "taste": "salty"},
	"oskar": {"after": 7, "comes": 0.40, "taste": "salty"},
	"gus": {"after": 14, "comes": 0.30, "taste": "warm"},
	"rolo": {"after": 22, "comes": 0.46, "taste": "sweet"},
	"juno": {"after": 32, "comes": 0.20, "taste": "sour"},
	"barnaby": {"after": 44, "comes": 0.34, "taste": "fresh"},
}
const BITS := [2, 4, 6, 9]              # good evenings before each bit
const GOOD := 3                         # hearts that make a good evening
const HEARS := 9.0                      # metres: somebody is there to tell it to
const LINE := 3.7                       # seconds a line takes, with a breath after it
const SAME := 0.45                      # another chair at the same spot is still their seat
const NAP := Vector2(3.0, 11.0)         # when Rolo sleeps, after his last bite
const OVER := 0.019                     # on top of their mat
const SAT := ["choosing", "waiting", "eating", "enjoying", "thirsty", "sipping"]

var cafe: Cafe
var book := {}
var _stale := false
var _tried := {}                        # who -> Clock.now of the last try to set out
var _lines: Array = []                  # [when, visit id, words]
var _asked := {}                        # who -> how often somebody said hello, to go round
var _mats := {}                         # who -> {node, at}
var _props := {}                        # visit id -> {who, table, hand, seat, food}
var _slow := 0.0


func reset() -> void:
	book.clear()
	_tried.clear()
	_lines.clear()
	_asked.clear()
	_stale = false
	for row: Dictionary in _mats.values():
		if is_instance_valid(row.node):
			row.node.queue_free()
	_mats.clear()
	for id: int in _props.keys():
		forget(id)


static func one_of(who: String) -> bool:
	return LIST.has(who)


func _row(who: String) -> Dictionary:
	return book.get_or_add(who, {"good": 0, "told": 0, "next": 0, "place": 0, "seat": Vector3.INF, "box": false})


# ------------------------------------------------------------------ the host: who comes today

## A regular whose day it is, or "". Asked whenever a restaurant has room for one more.
func due(id: int) -> String:
	var served := 0
	for rec: Dictionary in cafe.places.values() + cafe.away:
		served += int(rec.served)
	for who: String in ORDER:
		var row: Dictionary = book.get(who, {})
		if served < int(LIST[who].after) or Clock.part() < float(LIST[who].comes) or Clock.day() < int(row.get("next", 0)):
			continue
		if Clock.now < float(_tried.get(who, -1000.0)) + 40.0 and Clock.now >= float(_tried.get(who, -1000.0)):
			continue
		if cafe.visits.values().any(func(v: Dictionary) -> bool: return v.who == who):
			continue
		var home := int(row.get("place", 0))
		if home != 0 and home != id and cafe.places.get(home, {}).get("open", false):
			continue                        # they have a restaurant of their own already
		_tried[who] = Clock.now
		return who
	return ""


## Their own chair when it's free, else {}.
func seat(who: String, free: Array, s: CafeSite) -> Dictionary:
	var at: Vector3 = book.get(who, {}).get("seat", Vector3.INF) if one_of(who) else Vector3.INF
	if at.is_finite() and int(book[who].place) == s.sign_piece.id:
		for row: Dictionary in free:
			if _same(row.plate, at) and cafe.guests._reachable(row, s):
				return row
	return {}


static func _same(a: Vector3, b: Vector3) -> bool:
	return a.distance_squared_to(b) < SAME * SAME


## Whose seat is this? "" for nobody's.
func whose(place: int, plate: Vector3) -> String:
	for who: String in book:
		if int(book[who].place) == place and (book[who].seat as Vector3).is_finite() and _same(book[who].seat, plate):
			return who
	return ""


## Everybody else would rather sit somewhere else, if there is somewhere else.
func kept(row: Dictionary, who: String, place: int) -> float:
	var owner_ := whose(place, row.plate)
	return 1.8 if not owner_.is_empty() and owner_ != who else 0.0


func favourite(who: String, dish: String) -> bool:
	return one_of(who) and (dish == CafePeople.taste(who).best or OwnDish.is_key(dish) and OwnDish.like(dish) > 0 and OwnDish.tastes_of(dish).to_lower().contains(LIST[who].taste))


## How much sooner they order it, and what it does for the evening.
func pull(v: Dictionary, dish: String) -> float:
	return 3.0 if favourite(v.who, dish) else 1.0


func hearts(v: Dictionary) -> float:
	return 0.7 if favourite(v.who, v.dish) else 0.0


# ------------------------------------------------------------------ the host: what they say

func _say(v: Dictionary, words: String, after := 0.0) -> void:
	if after <= 0.0:
		cafe._says.rpc(v.id, v.home, words)
	else:
		_lines.append([Clock.now + after, v.id, words])


## Down in their chair. True when they had something of their own to say about it.
func sat(v: Dictionary, s: CafeSite) -> bool:
	if not one_of(v.who):
		return false
	var row: Dictionary = book.get(v.who, {})
	var tale: Dictionary = CafeTales.REGULARS[v.who]
	if int(row.get("good", 0)) == 0 or int(row.get("place", 0)) != v.place:
		_say(v, tale.likes if int(v.id) % 2 else tale.sits)
		return true
	_say(v, tale.sits if not (row.seat as Vector3).is_finite() or _same(s.place(v.key).plate, row.seat) else tale.other)
	return true


## A bit is due and somebody is near enough to hear it.
func _due_bit(v: Dictionary) -> int:
	var row := _row(v.who)
	var n := int(row.told)
	return n if n < BITS.size() and int(row.good) >= BITS[n] and not v.get("told", false) else -1


func _heard(v: Dictionary) -> bool:
	return cafe.rider_near(CafeBelt.out(cafe.site(v.place), cafe.guests.head_of(v)), HEARS)


func _tell_bit(v: Dictionary, n: int, after: float) -> void:
	var bit: Array = CafeTales.REGULARS[v.who].bits[n]
	_say(v, bit[0], after)
	_say(v, bit[1], after + LINE)


## Their plate is empty. The evening counts, and whoever is around hears what's new.
func ate(v: Dictionary) -> bool:
	if not one_of(v.who):
		return false
	var row := _row(v.who)
	var tale: Dictionary = CafeTales.REGULARS[v.who]
	row.next = Clock.day() + 2 + (int(row.good) + ORDER.find(v.who)) % 2
	if int(v.hearts) >= GOOD:
		row.good = int(row.good) + 1
		_settle_down(v, row)
	_stale = true
	# Somebody's own mix gets the usual hint, unless it's just their thing.
	if favourite(v.who, v.dish):
		_say(v, tale.loved)
	elif OwnDish.is_key(v.dish):
		_say(v, OwnDish.remark(v.dish, v.id))
	else:
		_say(v, tale.fine if int(v.hearts) >= GOOD else tale.poor)
	var nap: bool = v.who == "rolo"
	v["stay"] = NAP.y - CafeGuests.ENJOY + 0.6 if nap else 0.0
	var n := _due_bit(v)
	if n >= 0 and _heard(v):
		v["told"] = true
		row.told = n + 1
		var from := NAP.y + 0.3 if nap else LINE
		_tell_bit(v, n, from)
		v.stay = from + LINE * 2.0 - CafeGuests.ENJOY
	return true


## How much longer they stay in their chair after the last bite.
func stays(v: Dictionary) -> float:
	return float(v.get("stay", 0.0))


## The chair of a first good evening is theirs from now on. If it's gone, this one is.
func _settle_down(v: Dictionary, row: Dictionary) -> void:
	var s := cafe.site(v.place)
	var here := s.place(v.key) if s != null else {}
	if here.is_empty():
		return
	var gone: bool = int(row.place) != v.place or not (row.seat as Vector3).is_finite() \
		or not s.places.any(func(p: Dictionary) -> bool: return _same(p.plate, row.seat))
	if gone and whose(v.place, here.plate).is_empty():
		row.place = v.place
		row.seat = here.plate


## E on one of them: what's new, or what they come for and what they told before, in turn.
func hello(v: Dictionary) -> bool:
	if not one_of(v.who) or not v.phase in SAT:
		return false
	if _lines.any(func(l: Array) -> bool: return l[1] == v.id):
		return true                         # let them finish
	v.hello = true
	var row := _row(v.who)
	var n := _due_bit(v)
	if n >= 0:
		v["told"] = true
		row.told = n + 1
		_stale = true
		_tell_bit(v, n, 0.0)
		if v.phase == "enjoying":
			v["stay"] = maxf(stays(v), float(v.t) + LINE * 2.0 - CafeGuests.ENJOY)
		return true
	var round_ := int(_asked.get(v.who, 0))
	_asked[v.who] = round_ + 1
	var old := round_ % (int(row.told) + 1)
	if old == 0:
		_say(v, CafeTales.REGULARS[v.who].likes)
	else:
		_tell_bit(v, old - 1, 0.0)
	return true


## What's in the parcel beside the plate: once, after the last bit, the thing they talked about.
func gift(v: Dictionary, other: String) -> String:
	if not one_of(v.who):
		return other
	var row := _row(v.who)
	if row.box or int(row.told) < BITS.size():
		return other
	row.box = true
	_stale = true
	var at := ORDER.find(v.who)
	return Present.pack(CafeTokens.START + v.who, 1, {}, 1 + at * 3 % Items.FLOWERS.size(), at % Present.PATTERNS.size(), "regular:" + v.who, CafePeople.name_of(v.who))


func tick() -> void:
	for v: Dictionary in cafe.visits.values():
		if one_of(v.who) and v.phase in SAT + ["walking", "reading", "seating", "rowing"]:
			var row := _row(v.who)
			row.next = maxi(int(row.next), Clock.day() + 1)      # not served today: tomorrow, then
	for i in range(_lines.size() - 1, -1, -1):
		var line: Array = _lines[i]
		if Clock.now >= float(line[0]):
			_lines.remove_at(i)
			var v: Dictionary = cafe.visits.get(line[1], {})
			if not v.is_empty() and v.phase in SAT:
				cafe._says.rpc(v.id, v.home, line[2])
	if _stale:
		_stale = false
		_all.rpc(public())


# ------------------------------------------------------------------ remembering

func public() -> Dictionary:
	var out := {}
	for who: String in book:
		if int(book[who].good) > 0:
			out[who] = {"good": book[who].good, "told": book[who].told, "place": book[who].place, "seat": book[who].seat}
	return out


func save_state() -> Dictionary:
	return book


func load_state(data: Variant) -> void:
	reset()
	if data is Dictionary:
		for who: Variant in data:
			if who is String and one_of(who) and data[who] is Dictionary:
				_row(who).merge(data[who], true)
		_stale = true


func send_to(peer: int) -> void:
	_all.rpc_id(peer, public())


@rpc("authority", "reliable", "call_local")
func _all(rows: Dictionary) -> void:
	if not multiplayer.is_server():
		book = rows
	_slow = 0.0


# ------------------------------------------------------------------ the things they brought

func poke(p: Base.Piece, part: int) -> void:
	_poke.rpc_id(1, p.id, part)


@rpc("any_peer", "reliable", "call_local")
func _poke(id: int, part: int) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Base.Piece = cafe.world.base.pieces.get(id)
	if p == null or not CafeTokens.has(p.kind) or not CafeTokens.POKES.has(CafeTokens.who_of(p.kind)) or not Homely.near(cafe.world.players.get(peer), p, Hands.ARM + 1.0) \
			or cafe.world.base.power.limited(peer, "token", 1.2 if CafeTokens.who_of(p.kind) == "gus" else 0.12):
		return
	_poked.rpc(id, clampi(part, 0, 4))


@rpc("authority", "unreliable", "call_local")
func _poked(id: int, part: int) -> void:
	var p: Base.Piece = cafe.world.base.pieces.get(id)
	if p != null and CafeTokens.has(p.kind):
		CafeTokens.poked(p, part)


## The box on the table: a wrapped present looks like one.
static func parcel(item: String) -> ArrayMesh:
	if Present.is_one(item) and Present.learn(item):
		return Items.mesh_of(item)
	return CafeLooks.parcel()


static func left_words(row: Dictionary) -> String:
	return (CafeTales.LEFT if Present.is_one(row.gift) else "%s left you a parcel") % CafePeople.name_of(row.who)


# ------------------------------------------------------------------ on every computer: mats

func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or cafe.world.me == null:
		return
	_slow -= delta
	if _slow > 0.0:
		return
	_slow = 1.0
	for who: String in ORDER:
		_mat(who)


## The mat where their plate goes. It's there as long as the seat is.
func _mat(who: String) -> void:
	var row: Dictionary = book.get(who, {})
	var spot := {}
	if int(row.get("good", 0)) > 0 and (row.seat as Vector3).is_finite():
		var s := cafe.site(row.place)
		if s != null:
			for p: Dictionary in s.places:
				if _same(p.plate, row.seat):
					spot = p
	var had: Dictionary = _mats.get(who, {})
	if not had.is_empty() and (spot.is_empty() or had.at != spot.plate or had.face != spot.face):
		if is_instance_valid(had.node):
			had.node.queue_free()
		_mats.erase(who)
		had = {}
	if spot.is_empty() or not had.is_empty():
		return
	var m := cafe.view._drawn(self, RegularLooks.mat(who))
	Settings.draw_until(m, 26.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.global_position = CafeBelt.out(cafe.site(row.place), spot.plate) - Vector3.UP * 0.0185
	m.rotation.y = atan2(spot.face.x, spot.face.z)
	_mats[who] = {"node": m, "at": spot.plate, "face": spot.face, "table": spot.table}


## Looking at a mat nobody sits at says whose it is, and what to have ready.
func look(h: Hands) -> bool:
	var on: Object = h._piece_hit.get("collider")
	if on == null or h._piece_hit.position.distance_squared_to(h.player.eye()) > 3.0 ** 2:
		return false
	var best := ""
	for who: String in _mats:
		# Right on the mat, and on the table it lies on: not on something that stands beside it.
		if book.has(who) and int(on.get_meta("piece", 0)) == int(_mats[who].table) and h._piece_hit.position.distance_squared_to(CafeBelt.out(cafe.site(book[who].place), _mats[who].at)) < (RegularLooks.MAT + 0.03) ** 2:
			best = who
	if best.is_empty() or _taken(int(book[best].place), book[best].seat):
		return false
	h.prompt = CafeTales.PLACE % [CafePeople.name_of(best), CafeMenu.title(CafePeople.taste(best).best).to_lower()]
	return true


## Somebody eats there right now, or left their plate.
func _taken(place: int, seat_: Vector3) -> bool:
	for v: Dictionary in cafe.visits.values() + cafe.left.values():
		var at: Vector3 = v.at if v.has("at") else (cafe.site(place).place(v.key).get("plate", Vector3.INF) if v.phase in SAT + ["party"] else Vector3.INF)
		if v.place == place and _same(at, seat_):
			return true
	return false


# ------------------------------------------------------------------ habits

## A visit changed: put out what they brought, or pack it away.
func dress(v: Dictionary) -> void:
	if Net.dedicated or not one_of(v.who) or v.has("party"):
		return
	if not v.phase in SAT:
		forget(v.id)
		return
	var food: bool = v.phase in ["eating", "enjoying"]
	var had: Dictionary = _props.get(v.id, {})
	if not had.is_empty() and had.key == v.key and had.food == food:
		return
	forget(v.id)
	var s := cafe.site(v.place)
	var spot := s.place(v.key) if s != null else {}
	var actor := cafe.view._body(v)
	if spot.is_empty() or actor == null or actor.critter == null:
		return
	var table := Node3D.new()
	add_child(table)
	table.global_position = CafeBelt.out(s, spot.plate) - Vector3.UP * 0.018
	table.rotation.y = atan2(spot.face.x, spot.face.z)
	var row := {"who": v.who, "key": v.key, "food": food, "table": table}
	_props[v.id] = row
	match String(v.who):
		"oskar":
			var glass := Node3D.new()
			glass.position = Vector3(0.215, -0.028, 0.115)
			table.add_child(glass)
			_put(glass, "glass_water", RegularLooks.glass_water)
			var bob := cafe.view._drawn(glass, TokenLooks.made("float", TokenLooks.float_), TokenLooks.skin())
			bob.set_instance_shader_parameter("keep", Vector4(1, -100.0, 0.3, TokenLooks.WATER))
			Homely._pane(cafe.world.base, glass, TokenLooks.made("glass", TokenLooks.glass))
		"minnow":
			var stack := Node3D.new()
			add_child(stack)
			stack.global_position = CafeBelt.out(s, spot.rest) + Vector3.UP * 0.325
			stack.rotation.y = table.rotation.y + 0.2
			_put(stack, "books", RegularLooks.books)
			row["seat"] = stack
		"gus":
			var spoon := Node3D.new()
			actor.critter.hand.add_child(spoon)
			_put(spoon, "spoon", RegularLooks.spoon)
			row["hand"] = spoon
		"rolo":
			_put(table, "notebook", RegularLooks.notebook).transform = Transform3D(Basis(Vector3.UP, 0.16), Vector3(0.345, 0, 0.03))
			var nap := Node3D.new()
			actor.critter.head.add_child(nap)
			Homely._pane(cafe.world.base, nap, RegularLooks.made("snooze", RegularLooks.snooze))
			_put(nap, "snooze_shine", RegularLooks.snooze_shine)
			nap.hide()
			row["hand"] = nap
		"juno":
			_put(table, "sheet", RegularLooks.sheet).transform = Transform3D(Basis(Vector3.UP, 0.10), Vector3(0.43, 0, 0.05)) if food else Transform3D(Basis(Vector3.UP, -0.06), Vector3(0.0, OVER, 0.01))
			if not food:
				var pen := Node3D.new()
				actor.critter.hand.add_child(pen)
				_put(pen, "pencil", RegularLooks.pencil)
				row["hand"] = pen
		"barnaby":
			if food:
				_put(table, "rolled", RegularLooks.rolled).transform = Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.265, 0, 0.02))
			else:
				_put(table, "keyboard", RegularLooks.keyboard).position = Vector3(0, OVER, -0.045)


func _put(on: Node3D, key: String, fill: Callable) -> MeshInstance3D:
	return cafe.view._drawn(on, RegularLooks.made(key, fill))


func forget(id: int) -> void:
	var row: Dictionary = _props.get(id, {})
	for part: String in ["table", "hand", "seat"]:
		if is_instance_valid(row.get(part)):
			row[part].queue_free()
	_props.erase(id)


## Every frame, after the usual poses: what only this one does.
func perform(actor: NeighbourActor, v: Dictionary) -> void:
	if not one_of(v.who) or v.has("party"):
		return
	var c := actor.critter
	c.dozing = false
	if not v.phase in SAT:
		return
	var t := Clock.now + float(int(v.id) % 17) * 1.31
	var idle: bool = v.phase in ["choosing", "waiting"]
	if v.who == "minnow":
		c.position.y += 0.34                   # up on the books
	var row: Dictionary = _props.get(v.id, {})
	var on := _reach(c, row.table.global_position.y if is_instance_valid(row.get("table")) else INF)
	match String(v.who):
		"minnow":
			if idle:
				# One, two, on the table.
				var beat := fposmod(t, 5.2)
				var tap := absf(sin(t * 8.5)) if beat < 2.4 else 0.0
				_paws(c, on.x + 0.45 * tap * float(int(t * 8.5 / PI) % 2), on.y + 0.45 * tap * float(1 - int(t * 8.5 / PI) % 2), 0.20)
		"gus":
			if idle:
				# The spoon stands on the table and knocks now and then.
				_paws(c, on.x, on.y + 0.26 + 0.24 * maxf(0.0, sin(t * 6.5)) * float(fposmod(t, 6.0) < 1.9), 0.20)
		"rolo":
			var since := Clock.now - float(v.plate_at) - CafeGuests.EAT
			var asleep: bool = v.phase == "enjoying" and since > NAP.x and since < NAP.y
			c.dozing = asleep
			var nap: Node3D = row.get("hand")
			if is_instance_valid(nap):
				nap.visible = asleep and since > NAP.x + 1.0
				if nap.visible:
					nap.transform = Transform3D(Basis.from_scale(Vector3.ONE * (0.55 + 0.75 * (0.5 + 0.5 * sin(t * 1.3)))), c.fig.on_head(0.10, -0.30, 0.0).origin)
			if asleep:
				var down := smoothstep(0.0, 1.4, since - NAP.x) * (1.0 - smoothstep(-0.35, 0.0, since - NAP.y))
				c.rotation.z = 0.05 * sin(t * 0.8) * down
				c.head.rotation = Vector3(0.13 * down + 0.04 * sin(t * 1.3), 0.0, 0.30 * down)      # back and to one side: forward is the plate
				c.talking = 0.0
				_paws(c, on.x, on.y, 0.30)
			elif idle:
				# A line in the notebook.
				_paws(c, on.x + 0.06 * sin(t * 11.0) * float(fposmod(t, 7.0) < 3.0), on.y, -0.10)
				c.head.rotation.x = -0.12
		"juno":
			if idle:
				var busy := float(fposmod(t, 8.0) < 5.6)
				_paws(c, on.x, on.y + 0.05 + 0.07 * sin(t * 9.0) * busy, 0.20)
				c.head.rotation.x = -0.20 * busy
				c.head.rotation.y *= 1.0 - 0.8 * busy
		"barnaby":
			if idle:
				# Slow chords, left and right, and his head goes with them.
				var bar := t * 3.1
				_paws(c, on.x + 0.30 * maxf(0.0, sin(bar)), on.y + 0.30 * maxf(0.0, sin(bar + PI * 0.7)), 0.20 + 0.18 * sin(bar * 0.31))
				c.head.rotation.x = -0.10 + 0.06 * sin(bar)
				c.head.rotation.y *= 0.4
	if v.who != "rolo" and is_instance_valid(row.get("hand")):
		# The pencil stays upright, and the spoon leans away from his nose.
		row.hand.rotation = Vector3(c.working - 0.95, 0.0, -0.30) if v.who == "gus" else Vector3(c.working, 0.0, 0.0)


## How far up both paws have to go to lie on something that's `top` high: a low stool at a high
## table, or two books on a chair. Not so high that they end up in their own face.
static func _reach(c: Critter, top: float) -> Vector2:
	if not is_finite(top) or c.fig == null:
		return Vector2(1.9, 1.9)
	var size := c.global_basis.get_scale().y * Critter.SCALE
	var out := Vector2.ZERO
	for i in 2:
		var high := top + 0.045 - (c.global_position.y + c.fig.shoulders[i].y * size)
		out[i] = clampf(PI * 0.5 + asin(clampf(high / (c.fig.hands[i].length() * size), -0.8, 0.9)), 1.1, [1.85, 1.68][i])
	return out


## Both paws: how far the left and the right go up, and the left one inward. 0 hangs down, 1.57 is
## straight ahead and just over the edge of a table, 3.1 is up in the air. At rest the left one
## hangs and the right one is out in front already, see Figure.hands.
static func _paws(c: Critter, left: float, right: float, side: float) -> void:
	c.wave = Vector2((0.28 - left) / 1.68, side)
	c.working = 1.25 - right
