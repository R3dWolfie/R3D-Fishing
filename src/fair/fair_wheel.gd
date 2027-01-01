class_name FairWheel
extends Node3D
## The ferris wheel: where it may stand, how it turns, who sits in it, and what the lever does.
##
## Where the wheel is comes from five numbers in its piece and the shared clock, so nothing is sent
## while it turns, and it stands still at the same spot for everybody.
##   data.spin   {a, at, v0, v1, t1, r}: the angle at a time, how fast it went then, and that from t1 on
##               it takes r seconds to get to v1
##   data.on     the lever
##   data.jar    coins on the ticket stand nobody has taken yet
##
## Players have a row in Snug, like on any seat. People who pay have theirs in FairCrowd.

const WHEEL := FairData.WHEEL
const MANY := 8
const R := 4.3
const HUB := Vector3(0, 7.20, -0.75)
const DROP := 2.48                  # from the pin down to the floor of an acorn
const DECK := 0.42                  # the platform
const SEAT := 0.40                  # over the floor of an acorn
const SIDE := 0.58                  # from the middle to each place
const STEP := TAU / MANY
const FAST := TAU / 46.0
const BY_HAND := TAU / 84.0         # without sparks, with somebody at the crank
const SLOW := TAU / 150.0           # and with nobody
const RAMP := 2.4                   # seconds to get going, and to stop
const PEAK := HUB.y + R + 0.6

const LEVER := Vector3(2.35, 0, 1.95)
const STAND := Vector3(-2.45, 0, 1.95)
const GATE := Vector3(0, DECK, 1.30)
const WAIT_AT := Vector3(-1.35, 0, 3.75)        # the first in the queue

const MINDED := 35.0                # seconds a paw on the lever counts as somebody working it
const DWELL := 5.0                  # how long it stands by itself
const CRANKED := 1.3
const REACH := 5.2
const TOPS := [3, 4, 5]             # of the acorn at the platform, these are at the top

var fair: Fair
var _mind := {}                     # host: piece id -> what nobody else needs to know
var _paws_free := false              # ours are empty while we ride
var _asked_off := 0                 # ours: the wheel we want to get off


func reset() -> void:
	_mind.clear()
	_asked_off = 0


# ------------------------------------------------------------------ where it is

static func spin(p: Base.Piece) -> Dictionary:
	var s: Variant = p.data.get("spin")
	if s is Dictionary and s.size() == 6 and ["a", "at", "v0", "v1", "t1", "r"].all(func(key: String) -> bool: return s.get(key) is float):
		return s
	return {"a": 0.0, "at": 0.0, "v0": 0.0, "v1": 0.0, "t1": 0.0, "r": 1.0}


## The whole way it has turned since it was built.
static func total(p: Base.Piece, t: float) -> float:
	var s := spin(p)
	if t <= s.at:
		return s.a
	var out: float = s.a + s.v0 * (minf(t, s.t1) - s.at)
	if t > s.t1:
		var x := clampf((t - s.t1) / s.r, 0.0, 1.0)
		out += s.r * (s.v0 * x + (s.v1 - s.v0) * (x * x * x - x * x * x * x * 0.5)) + s.v1 * maxf(0.0, t - s.t1 - s.r)
	return out


static func speed(p: Base.Piece, t: float) -> float:
	var s := spin(p)
	return lerpf(s.v0, s.v1, smoothstep(0.0, 1.0, (t - s.t1) / s.r)) if t > s.t1 else float(s.v0)


static func still(p: Base.Piece) -> bool:
	var s := spin(p)
	return s.v1 == 0.0 and Clock.now >= s.t1 + s.r


## The acorn at the platform, -1 while none is.
static func at_deck(p: Base.Piece) -> int:
	if not still(p):
		return -1
	var n := -total(p, Clock.now) / STEP
	return posmod(roundi(n), MANY) if absf(n - roundf(n)) < 0.02 else -1


## How far the wheel has to go until this acorn is at the platform, at least `least`.
static func way_to(p: Base.Piece, g: int, least: float, from: float) -> float:
	return least + fposmod(-g * STEP - from - least, TAU)


## What's drawn: the same, without the small hops of a clock that is set right now and then.
static func shown(p: Base.Piece) -> float:
	return p.parts.get("turned", total(p, Clock.now))


## The pin an acorn hangs from, in the wheel's own space.
static func pin(g: int, turned: float) -> Vector3:
	var a := g * STEP + turned
	return HUB + Vector3(sin(a), -cos(a), 0) * R


static func seat(p: Base.Piece, side: int) -> Vector3:
	side = clampi(side, 0, MANY * 2 - 1)
	var at := pin(side / 2, shown(p)) + Vector3((side % 2 * 2 - 1) * SIDE, SEAT - 0.34 - DROP, -0.14)
	return p.pos + at.rotated(Vector3.UP, p.yaw)


static func out(p: Base.Piece, at: Vector3) -> Vector3:
	return p.pos + at.rotated(Vector3.UP, p.yaw)


# ------------------------------------------------------------------ where it may stand

## "" when it fits, else why not. null for every other kind of thing.
static func why_not(base: Base, kind: String, pos: Vector3, yaw: float, me_id := 0) -> Variant:
	if kind != WHEEL:
		return in_the_way(base, pos, Pieces.LIST[kind].get("size", Vector3.ONE) if Pieces.LIST.has(kind) else Vector3.ONE)
	for p: Base.Piece in base.pieces.values():
		if p.kind == WHEEL and p.id != me_id:
			return "One ferris wheel is enough for this beach"
	if Vector2(pos.x - Scenery.SHOP.x, pos.z - Scenery.SHOP.z).length() < 9.0:
		return "Too close to the shop"
	if Vector2(pos.x - Scenery.LIGHTHOUSE.x, pos.z - Scenery.LIGHTHOUSE.z).length() < 14.0:
		return "The lighthouse is in the way"
	var turn := Basis(Vector3.UP, yaw)
	# The feet and the platform want firm ground, all of it about as high. Legs reach down a bit.
	for x: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		for z: float in [-2.6, -0.9, 0.9, 2.7]:
			var at := pos + turn * Vector3(x, 0, z)
			var y := base._surface_under(Vector3(at.x, pos.y, at.z))
			if y - pos.y > 0.30 or y - pos.y < -0.95:
				return "Needs level ground, or a deck of three by two floors"
			if base.is_wet(Vector3(at.x, y + 0.15, at.z)):
				return "Has to stay dry"
	# The acorns swing out to both sides, a bit over your head.
	for x: float in [-5.2, -4.3, 4.3, 5.2]:
		var at := pos + turn * Vector3(x, 0, HUB.z)
		if base.world.terrain.height(at.x, at.z) > pos.y + 1.1 or base.world.is_rock(at + Vector3.UP * 1.9):
			return "The hill is in the way"
	for n: Vector3 in [Vector3.ZERO, Vector3(4.3, 0, HUB.z), Vector3(-4.3, 0, HUB.z)]:
		if base.world.harvest.covers(pos + turn * n, 2.4 if n == Vector3.ZERO else 1.3):
			return "Something is growing here"
	for k: Vector4i in base.slots:
		var at := Base._edge_mid(k) if k.w > 1 else Pieces.center(Vector3i(k.x, k.y, k.z))
		if at.y > pos.y + 0.36 and at.y < pos.y + PEAK + 1.0 and _in_its_way(at, pos, yaw, 1.5 if k.w < 2 else 0.9):
			return "Needs open sky above it" if at.y > pos.y + 2.0 else "Leave room round it"
	if base.world.isles.blocks(pos, Pieces.LIST[WHEEL].size):
		return "Leave room for the islander"
	if base.world.reef.blocks_build(pos, Pieces.LIST[WHEEL].size, yaw):
		return "The rock is in the way"
	var half: Vector3 = Pieces.LIST[WHEEL].size * 0.5
	for p: Base.Piece in base.pieces.values():
		var info: Dictionary = Pieces.LIST[p.kind]
		if p.id == me_id or info.slot != "free" or info.get("flat", false) or absf(p.pos.y - pos.y) > 8.0:
			continue
		var size := Base.size_of(p.kind, p.data)
		if Base._overlap(pos, yaw, half, p.pos, p.yaw, size * 0.5) or p.pos.y + size.y > pos.y + 1.5 and _in_its_way(p.pos, pos, yaw, maxf(size.x, size.z) * 0.5):
			return "The %s is in the way" % str(info.name).to_lower()
	return ""


## Is this spot where the acorns go round? Seen from above.
static func _in_its_way(at: Vector3, pos: Vector3, yaw: float, wide: float) -> bool:
	var l := (at - pos).rotated(Vector3.UP, -yaw)
	return absf(l.x) < R + 1.2 + wide and absf(l.z - HUB.z) < 1.3 + wide or absf(l.x) < 3.2 + wide and absf(l.z) < 2.8 + wide


## Nothing tall is put where the acorns come by. null when it's fine.
static func in_the_way(base: Base, at: Vector3, size: Vector3) -> Variant:
	for p: Base.Piece in _all(base):
		if at.y + size.y > p.pos.y + 1.5 and at.y < p.pos.y + PEAK and _in_its_way(at, p.pos, p.yaw, maxf(size.x, size.z) * 0.5):
			return "The ferris wheel turns here"
	return null


## The same for floors, walls and roofs, as Base asks it.
static func over_it(base: Base, at: Vector3) -> String:
	for p: Base.Piece in _all(base):
		if at.y > p.pos.y + 0.36 and at.y < p.pos.y + PEAK + 1.0 and _in_its_way(at, p.pos, p.yaw, 1.2):
			return "The ferris wheel turns here"
	return ""


static func _all(base: Base) -> Array:
	if base == null or base.world == null or base.world.neighbours.rooms.base == null:
		return []
	base.world.neighbours.rooms.index()
	return base.world.neighbours.rooms.kinds.get(WHEEL, [])


## A floor under it stays as long as it does.
static func stands_on(base: Base, p: Base.Piece) -> String:
	if Pieces.LIST[p.kind].slot != "plane":
		return ""
	for w: Base.Piece in _all(base):
		var l := (p.at() - w.pos).rotated(Vector3.UP, -w.yaw)
		if absf(Pieces.level_y(p.cell.y) - w.pos.y) < 0.4 and absf(l.x) < 4.6 and absf(l.z) < 4.2:
			return "The ferris wheel is standing on it"
	return ""


# ------------------------------------------------------------------ on the host

func mind(id: int) -> Dictionary:
	return _mind.get_or_add(id, {"hand": -999.0, "crank": -999.0, "stood": Clock.now, "let_in": false, "seen": false, "calls": {}, "stop": false, "wait": 3.0})


## From Base, twice a second: sparks. True when the others need to hear about it.
func advance(p: Base.Piece) -> bool:
	var wants: bool = float(spin(p).v1) > 0.0 or speed(p, Clock.now) > 0.0 or not _aboard(p).is_empty() or NeonSign.evening()
	fair.sparks(p, wants, FairData.draw_of(p))
	return fair.changed(p)


func lit(p: Base.Piece) -> bool:
	return NeonSign.evening() and not p.data.get("low", false) and Lively.why(fair.world.base.power, p).is_empty()


## Places taken by players: [[side, peer], ...].
func riders(p: Base.Piece) -> Array:
	var out_: Array = []
	var row: Array = fair.world.together.snug.rows.get(p.id, [])
	for side in row.size():
		if row[side] != 0:
			out_.append([side, row[side]])
	return out_


func _aboard(p: Base.Piece) -> Array:
	return riders(p) + fair.crowd.aboard(p.id)


func _alone_in(p: Base.Piece, g: int) -> bool:
	return riders(p).all(func(row: Array) -> bool: return row[0] / 2 != g) and fair.crowd.in_acorn(p.id, g).is_empty()


## Is there somebody on the ground who works it?
func minded(p: Base.Piece) -> bool:
	if Clock.now - float(mind(p.id).hand) > MINDED or Clock.now < float(mind(p.id).hand):
		return false
	var up: Array = riders(p).map(func(row: Array) -> int: return row[1])
	return fair.world.players.values().any(func(who: Player) -> bool: return not who.id in up and not who.asleep and Together.where(who).distance_to(p.pos) < 16.0)


func _turn(p: Base.Piece, to: float, ramp := RAMP) -> void:
	p.data["spin"] = {"a": total(p, Clock.now), "at": Clock.now, "v0": speed(p, Clock.now), "v1": to, "t1": Clock.now, "r": ramp}
	fair.world.base._tell(p)


## Coasts on and then stops with this acorn at the platform.
func _stop_at(p: Base.Piece, g: int) -> void:
	var v := speed(p, Clock.now)
	var from := total(p, Clock.now)
	var go := way_to(p, g, v * RAMP * 0.5 + 0.004, from)
	p.data["spin"] = {"a": from, "at": Clock.now, "v0": v, "v1": 0.0, "t1": Clock.now + (go - v * RAMP * 0.5) / v, "r": RAMP}
	p.data["on"] = false
	mind(p.id).stop = false
	fair.world.base._tell(p)


## When would it get there, at the pace it has now?
func _total_at(p: Base.Piece, g: int) -> float:
	var v := speed(p, Clock.now)
	var from := total(p, Clock.now)
	return from + way_to(p, g, v * RAMP * 0.5 + 0.004, from)


## Is it worth stopping for this one?
func _matters(p: Base.Piece, g: int, low: bool) -> bool:
	if mind(p.id).calls.has(g):
		return true
	var here := fair.crowd.in_acorn(p.id, g)
	if not here.is_empty():
		return low or here.all(func(v: Dictionary) -> bool: return _total_at(p, g) - float(v.from) > TAU * float(v.rounds) - 0.05)
	if low:
		return riders(p).any(func(row: Array) -> bool: return row[0] / 2 == g)
	return _alone_in(p, g) and not fair.crowd.ready(p.id).is_empty()


## The next acorn worth a stop among the next `far` ones, -1 for none.
func _next(p: Base.Piece, far: int, low: bool) -> int:
	var list := range(MANY)
	list.sort_custom(func(a: int, b: int) -> bool: return _total_at(p, a) < _total_at(p, b))
	for g: int in list.slice(0, far):
		if _matters(p, g, low):
			return g
	return -1


func _nearest(p: Base.Piece) -> int:
	var best := 0
	for g in MANY:
		if _total_at(p, g) < _total_at(p, best):
			best = g
	return best


func tick(p: Base.Piece) -> void:
	var m := mind(p.id)
	var now := Clock.now
	var s := spin(p)
	# A clock that was put back, or a save that says strange things.
	if not s.values().all(is_finite) or s.r < 0.1 or s.at > now + 2.0 or s.t1 > now + 200.0 or absf(s.v0) > 1.0 or s.v1 < 0.0 or s.v1 > 1.0:
		p.data["spin"] = {"a": 0.0, "at": now, "v0": 0.0, "v1": 0.0, "t1": now - 10.0, "r": 1.0}
		fair.world.base._tell(p)
		return
	var low: bool = p.data.get("low", false)
	var dark := not Lively.why(fair.world.base.power, p).is_empty()
	if still(p):
		_standing(p, m, low or dark)
	else:
		_rolling(p, m, low or dark and s.v1 < FAST * 0.9)


func _standing(p: Base.Piece, m: Dictionary, low: bool) -> void:
	var g := at_deck(p)
	if g < 0:                               # only after something odd: to the next one, by hand
		_turn(p, SLOW)
		return
	if m.get("at_deck", -1) != g:
		m["at_deck"] = g
		m.stood = Clock.now
		m.let_in = false
		m.seen = false
		m.calls.erase(g)
		_stands.rpc(p.id)
	if Clock.now - float(m.stood) > 1.6 and not m.seen:
		m.seen = true
		for n: int in TOPS:
			for v: Dictionary in fair.crowd.in_acorn(p.id, posmod(g + n, MANY)):
				v.views = int(v.views) + 1
				if int(v.views) == 1:
					fair.crowd.says(v.id, FairPeople.pick(FairPeople.TOP, v.id))
	for v: Dictionary in fair.crowd.in_acorn(p.id, g):
		if v.phase == "riding" and (low or total(p, Clock.now) - float(v.from) > TAU * float(v.rounds) - 0.05):
			fair.crowd.get_off(v, p, minded(p))
	if fair.crowd.moving_at(p.id):           # somebody climbs in or out
		m["since"] = Clock.now
		return
	if Clock.now < float(m.get("since", -9.0)) + 0.6 and Clock.now > float(m.get("since", -9.0)):
		return
	var someone := not _aboard(p).is_empty()
	if low:
		if someone and not _only_here(p, g) or _cranked(m):
			_turn(p, BY_HAND if _cranked(m) else SLOW)
		return
	if p.data.get("on", false):
		m.erase("at_deck")
		_turn(p, FAST)
		return
	if minded(p):
		return
	# By itself: it stands a moment, lets the next ones in, and goes on.
	var stood := Clock.now - float(m.stood)
	if not m.let_in and stood > 1.5 and let_in(p, 0).is_empty():
		return
	if stood > DWELL and someone:
		p.data["on"] = true
		m.erase("at_deck")
		_turn(p, FAST)


## Everybody who is in it sits at the platform already.
func _only_here(p: Base.Piece, g: int) -> bool:
	return riders(p).all(func(row: Array) -> bool: return row[0] / 2 == g) and fair.crowd.aboard(p.id).all(func(v: Dictionary) -> bool: return int(v.seat) / 2 == g)


func _cranked(m: Dictionary) -> bool:
	return Clock.now - float(m.crank) < CRANKED and Clock.now >= float(m.crank)


func _rolling(p: Base.Piece, m: Dictionary, low: bool) -> void:
	var s := spin(p)
	m.erase("at_deck")
	if s.v1 == 0.0:
		if p.data.get("on", false):          # the lever again before it stood
			_turn(p, FAST)
		return
	if Clock.now < s.t1 + s.r:
		return
	var want := FAST if not low else (BY_HAND if _cranked(m) else SLOW)
	if absf(s.v1 - want) > 0.0001:
		_turn(p, want, RAMP if want < s.v1 else 1.2)
		return
	var g := -1
	if m.stop:
		g = _next(p, 3, low)
		g = g if g >= 0 else _nearest(p)
	elif low or not minded(p):
		g = _next(p, MANY, low)
		if g < 0 and _aboard(p).is_empty() and not (low and _cranked(m)):
			g = _nearest(p)
	elif not m.calls.is_empty():
		g = _called(p, m)
	if g >= 0:
		_stop_at(p, g)


func _called(p: Base.Piece, m: Dictionary) -> int:
	var best := -1
	for g: int in m.calls:
		if best < 0 or _total_at(p, g) < _total_at(p, best):
			best = g
	return best


## The next ones in the queue climb in. "" when somebody does, else why not.
func let_in(p: Base.Piece, peer: int) -> String:
	var g := at_deck(p)
	if g < 0:
		return "Stop the wheel first"
	if p.data.get("low", false):
		return "It needs sparks for that"
	if not _alone_in(p, g):
		return "That acorn is taken"
	var who := fair.crowd.ready(p.id)
	if who.is_empty():
		return "Nobody is waiting"
	mind(p.id).let_in = true
	fair.crowd.climb_in(who, p, g, peer)
	return ""


# ------------------------------------------------------------------ what players ask for

const WHATS := ["lever", "crank", "let_in", "off", "stay", "call", "jar"]


## "" when something changed, "-" when nothing did, else why not.
func ask(peer: int, p: Base.Piece, what: String) -> String:
	var m := mind(p.id)
	var who: Player = fair.world.players[peer]
	var mine := riders(p).filter(func(row: Array) -> bool: return row[1] == peer)
	match what:
		"off", "stay":
			if mine.is_empty():
				return "-"
			if what == "off":
				m.calls[mine[0][0] / 2] = true
			else:
				m.calls.erase(mine[0][0] / 2)
			return "-"
	if not mine.is_empty() or who.sitting:
		return "-"
	match what:
		"lever":
			if not fair.by(who, out(p, LEVER) + Vector3.UP, REACH):
				return "Come closer"
			_touched(peer, p, m)
			if p.data.get("low", false) or not Lively.why(fair.world.base.power, p).is_empty():
				return "It needs sparks"
			if fair.crowd.moving_at(p.id):
				return "They're still climbing in"
			if still(p) or float(spin(p).v1) == 0.0:
				p.data["on"] = true
			elif m.stop:
				m.stop = false
			else:
				m.stop = true
			tick(p)
			return ""
		"crank":
			if not fair.by(who, out(p, LEVER) + Vector3.UP, REACH):
				return "Come closer"
			if p.data.get("low", false) or not p.parts.get("fed_sparks", false):
				var fresh := not _cranked(m)
				m.crank = Clock.now
				return "" if fresh else "-"
			return "-"
		"let_in":
			if not fair.by(who, out(p, GATE) + Vector3.UP, REACH):
				return "Come closer"
			_touched(peer, p, m)
			return let_in(p, peer)
		"call":
			if not fair.by(who, out(p, GATE) + Vector3.UP, REACH):
				return "Come closer"
			if still(p):
				return "-"
			var free := range(MANY).filter(func(g: int) -> bool: return _alone_in(p, g))
			if free.is_empty():
				return "Every acorn is taken"
			if float(spin(p).v1) > 0.0 and not free.any(func(g: int) -> bool: return m.calls.has(g)):
				free.sort_custom(func(a: int, b: int) -> bool: return _total_at(p, a) < _total_at(p, b))
				m.calls[free[0]] = true
			return "-"
		"jar":
			if not fair.by(who, out(p, STAND) + Vector3.UP, REACH):
				return "Come closer"
			var n := jar(p)
			if not fair.pay(peer, n, "from the ferris wheel"):
				return "-"
			p.data.erase("jar")
			return ""
	return "-"


static func jar(p: Base.Piece) -> int:
	var n: Variant = p.data.get("jar", 0)
	return clampi(int(n), 0, 99999) if n is int or n is float else 0


func _touched(peer: int, p: Base.Piece, m: Dictionary) -> void:
	m.hand = Clock.now
	fair.crowd.helped(peer, p.id)


## May this player sit down there? Only in the acorn at the platform, and not on somebody's lap.
func may_sit(p: Base.Piece, side: int) -> bool:
	var g := at_deck(p)
	if g < 0 or side / 2 != g or not fair.crowd.in_acorn(p.id, g).is_empty():
		return false
	mind(p.id).stood = maxf(float(mind(p.id).stood), Clock.now - DWELL + 2.6)        # time for a friend to climb in too
	return true


# ------------------------------------------------------------------ getting off

## True when we can't just stand up here: then it will stop for us at the bottom.
func keeps(who: Player) -> bool:
	var p := ridden(who)
	if p == null or at_deck(p) == fair.world.together.snug.side_of(who.id) / 2:
		return false
	if _asked_off != p.id:
		_asked_off = p.id
		fair.ask(p.id, "off")
		Sfx.play("click", -10.0, 1.2)
	return true


## The wheel this player rides in, or null.
func ridden(who: Player) -> Base.Piece:
	if who == null or not who.sitting:
		return null
	var p: Base.Piece = fair.world.base.pieces.get(fair.world.together.snug.row_of(who.id))
	return p if p != null and p.kind == WHEEL else null


## Where to put your feet: the platform, or what's there when the wheel isn't any more.
static func way_out(who: Player, p: Base.Piece) -> Vector3:
	var base := who.world.base
	var gone: bool = base.pieces.get(p.id) != p
	var space := who.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.45
	var fits := PhysicsShapeQueryParameters3D.new()
	fits.shape = body
	fits.collision_mask = who.collision_mask
	fits.exclude = [who.get_rid()]
	var spots: Array[Vector3] = []
	var x := clampf((who.global_position - p.pos).rotated(Vector3.UP, -p.yaw).x, -0.6, 0.6)
	if not gone:
		spots.append_array([Vector3(x, 0, 1.25), Vector3(0, 0, 1.3), Vector3(-x, 0, 1.25), Vector3(0.9, 0, 1.3), Vector3(-0.9, 0, 1.3)])
	for r: float in [3.6, 4.4, 5.4, 6.6, 8.0]:
		for a: float in [0.0, 0.3, -0.3, 0.6, -0.6, 1.1, -1.1, 1.7, -1.7, 2.4, -2.4, PI]:
			spots.append(Vector3(sin(a) * r, 0, cos(a) * r))
	if gone:
		spots.append_array([Vector3(0, 0, 1.2), Vector3.ZERO])
	for spot: Vector3 in spots:
		var at := out(p, spot)
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at - Vector3.UP * 2.2, World.SOLID)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.68 or gone and hit.collider.has_meta("piece") and hit.collider.get_meta("piece") == p.id:
			continue
		var foot: Vector3 = hit.position + Vector3.UP * 0.05
		if base.is_wet(foot + Vector3.UP * 0.5):
			continue
		fits.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 0.76)
		if space.intersect_shape(fits, 8).all(func(one: Dictionary) -> bool: return gone and one.collider.has_meta("piece") and one.collider.get_meta("piece") == p.id):
			return foot
	return who.world._spawn_point(who.id)


## Where somebody who leaves the game up there comes back to.
func put_down(who: Player) -> Vector3:
	var p := ridden(who)
	return out(p, GATE + Vector3.UP * 0.05) if p != null else Vector3.INF


# ------------------------------------------------------------------ paws

## Nothing in our paws while we ride, so we can hold on, wave and look.
func mind_paws(p: Player) -> void:
	var rides := ridden(p) != null
	if rides != _paws_free:
		_paws_free = rides
		if rides:
			p.rest_paws()
		else:
			p.take_up_again()


## While we ride. True when the keys are ours.
func riding_hands(h: Hands) -> bool:
	var p := ridden(h.player)
	if p == null:
		_asked_off = 0
		return false
	h.cooking.using_kitchen = true
	h.keys = ""
	var here := at_deck(p) == fair.world.together.snug.side_of(h.player.id) / 2
	if here and _asked_off == p.id:
		_asked_off = 0
		h.player.stand_up()
		return true
	var no := "No sparks. It turns down slowly, by hand\n" if p.data.get("low", false) else ""
	if _asked_off == p.id:
		h.prompt = no + "It stops for you at the bottom"
		h.keys = "E  Stay on"
		if Controls.tapped("interact"):
			_asked_off = 0
			fair.ask(p.id, "stay")
		return true
	h.prompt = no + ("E  Get off" if here else "E  Get off at the bottom")
	if Controls.tapped("interact") or Controls.tapped("up"):
		h.player.stand_up()
	return true


func hands(h: Hands, p: Base.Piece) -> void:
	h.cooking.using_kitchen = true
	h.keys = ""
	var at := (h._piece_hit.position as Vector3 - p.pos).rotated(Vector3.UP, -p.yaw) if not h._piece_hit.is_empty() else Vector3.ZERO
	var left := Controls.tapped("reel")
	var go := Controls.tapped("interact")
	var why := Lively.why(fair.world.base.power, p)
	if at.x > 1.85 and at.z > 1.2:
		_lever(h, p, left, why)
	elif at.x < -1.75 and at.z > 1.2:
		_stand(h, p, left or go)
	else:
		_gate(h, p, left, go, why)


## Looking at somebody in the queue.
func people(h: Hands) -> bool:
	if h.player.swimming or h.player.building():
		return false
	var eye := h.player.eye()
	var look := h.player.look_basis() * Vector3.FORWARD
	for v: Dictionary in fair.crowd.swimmers.values():
		var to := fair.crowd.head_of(v) - Vector3.UP * 0.2 - eye
		if v.phase != "queue" or to.length() > 3.6 or look.angle_to(to) > 0.24:
			continue
		var p: Base.Piece = fair.world.base.pieces.get(v.bar)
		if p == null:
			continue
		h.cooking.using_kitchen = true
		h.keys = ""
		var name_ := ScoopPeople.name_of(v.who)
		if p.kind != WHEEL:
			h.prompt = "%s would like to play" % name_
			return true
		var who := fair.crowd.ready(p.id)
		var g := at_deck(p)
		if g >= 0 and _alone_in(p, g) and who.any(func(o: Dictionary) -> bool: return o.id == v.id) and Lively.why(fair.world.base.power, p).is_empty():
			h.prompt = "%s want%s a ride" % [FairPeople.names(who), "s" if who.size() == 1 else ""]
			h.keys = "LMB  Let them in"
			if Controls.tapped("reel"):
				fair.ask(p.id, "let_in")
				h.player.swing()
		else:
			h.prompt = "%s waits for an acorn" % name_
		return true
	return false


func _lever(h: Hands, p: Base.Piece, left: bool, why: String) -> void:
	var up := _aboard(p).size()
	if not why.is_empty():
		h.prompt = why
		h.keys = "LMB  Hold to turn it by hand"
		if Controls.held("reel"):
			fair.ask_again(p.id, "crank", 0.5)
		return
	var s := spin(p)
	var stops: bool = s.v1 == 0.0
	h.prompt = ("Ferris wheel, %s" % ("nobody in it" if up == 0 else ("one in it" if up == 1 else "%d in it" % up)))
	h.keys = "LMB  Let it turn" if stops else "LMB  Stop at the next acorn"
	if left:
		fair.ask(p.id, "lever")
		h.player.swing()


func _stand(h: Hands, p: Base.Piece, take: bool) -> void:
	var n := jar(p)
	if n > 0:
		h.prompt = "$%d in the jar" % n
		h.keys = "LMB  Take the coins"
		if take:
			fair.ask(p.id, "jar")
			h.player.swing()
		return
	h.prompt = fair.crowd.trouble(p)
	if h.prompt.is_empty():
		h.prompt = "Tickets, $%d for a round" % FairData.TICKET


func _gate(h: Hands, p: Base.Piece, left: bool, go: bool, why: String) -> void:
	var g := at_deck(p)
	var keys := PackedStringArray()
	if g < 0:
		h.prompt = why if not why.is_empty() else "The next free acorn can stop for you"
		if why.is_empty():
			h.keys = "E  Stop it here"
			if go:
				fair.ask(p.id, "call")
				h.player.swing()
		return
	var people := fair.crowd.in_acorn(p.id, g)
	var mates := riders(p).filter(func(row: Array) -> bool: return row[0] / 2 == g)
	var queue := fair.crowd.ready(p.id)
	h.prompt = "An acorn for two"
	if not people.is_empty():
		h.prompt = "%s sit%s in this one" % [FairPeople.names(people), "s" if people.size() == 1 else ""]
	elif mates.size() == 1:
		h.prompt = "%s sits in this one" % Net.name_of(mates[0][1])
	elif mates.size() > 1:
		h.prompt = "Both places are taken"
	elif not queue.is_empty():
		h.prompt = "%s want%s a ride" % [FairPeople.names(queue), "s" if queue.size() == 1 else ""]
		if why.is_empty():
			keys.append("LMB  Let them in")
			if left:
				fair.ask(p.id, "let_in")
				h.player.swing()
	if not why.is_empty():
		h.prompt = why
	elif people.is_empty() and mates.size() < 2:
		keys.append("E  Get in")
		if go:
			h.player.sit(p)
	h.keys = "    ".join(keys)


# ------------------------------------------------------------------ how it looks

@rpc("authority", "unreliable", "call_local")
func _stands(id: int) -> void:
	var p: Base.Piece = fair.world.base.pieces.get(id)
	if p != null and not Net.dedicated:
		Sfx.play_at("fair_stop", out(p, GATE), -12.0, 1.0, 26.0)


## Before anything else is drawn in this frame: how far it has turned, and every acorn with it.
func view(p: Base.Piece, eye: Vector3, delta: float) -> void:
	var true_ := total(p, Clock.now)
	var was: float = p.parts.get("turned", true_)
	var next := was + speed(p, Clock.now) * delta
	var off := true_ - next
	p.parts["turned"] = true_ if absf(off) > 0.12 else next + off * (1.0 - exp(-4.0 * delta))
	if p.node == null or not p.parts.has("wheel"):
		return
	WheelLooks.move(self, p, eye, delta)
