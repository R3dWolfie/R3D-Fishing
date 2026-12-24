class_name Kites
extends Node3D
## Paper kites. Each flies by itself on every computer, from the shared world time, the wind and
## a few numbers: who holds it, how much string is out, and which way it was tugged last. So
## thirty-two of them cost next to nothing. One that's tied up belongs to whoever tied it, and only
## they can take it back; if the post it hangs on goes, it comes home by itself.

const SHORT := 4.0
const LONG := 26.0
const FIRST := 11.0
const STEP := 1.6                     # metres of string for one step of the wheel
const REACH := 3.9
const MOST := 48                      # tied up in one world
const EACH := 6                       # and of one player
const AIR := 7.0                      # metres a second for a wind of 1
const PAIR := 5.5                     # closer than this two of them play
const DOWN := 1.0                     # seconds to come down
const SIZE := 1.30
const KNOTS := ["fence", "rail"]
const POSTS := ["post", "lamp_post", "wire_post", "flag_post", "sign", "scarecrow", "lamp", "little_tree", "umbrella", "parasol", "deck_post"]
const BITS := 48


class Flight:
	var key := 0                       # a player, somebody who lives here (below zero), or 0 when it's tied up
	var id := 0
	var shape := 0
	var colour := 0
	var line := FIRST
	var since := 0.0
	var away := -1.0                   # since when it comes down
	var token := ""
	var by := ""
	var piece := 0
	var ship := 0
	var spot := Vector3.ZERO           # where it's tied: in the world, or in the ship's space
	# Worked out here.
	var from := Vector3.INF
	var at := Vector3.ZERO
	var free := Vector3.ZERO           # without the other one it plays with
	var air := Vector2.ZERO
	var out := 0.0
	var tug := Vector2.ZERO            # what the mouse did
	var tug_to := Vector2.ZERO
	var steep := 0.0                   # a roof in the way: straight up
	var limp := 0.0                    # and no sky at all
	var look := 0.0
	var stream := Vector3.DOWN
	var node: MeshInstance3D
	var knot: MeshInstance3D
	var last := Vector3.ZERO
	var with := 0.0
	var ready := false


var play: Play
var up := {}                          # key -> Flight, held by somebody
var tied := {}                        # id -> Flight
var fading: Array[Flight] = []
var _next_id := 1
var _owed := {}                       # host: token -> how many come home to them
var _want := FIRST
var _look_was := Vector2.INF
var _sent := Vector2.ZERO
var _send := 0.0
var _wait := 0.0
var _tick := 0.0
var _when := {}
var _waits := false                   # our kite is with the host, to be tied
var _pull := false
var _strings := MeshInstance3D.new()
var _string := ImmediateMesh.new()
var _spools := {}                     # critter or our own grip -> node
var _bits := MultiMeshInstance3D.new()
var _falling: Array = []              # [from, when, heart, colour]
var _bit_wait := 0.0
var _near_id := 0                     # the tied one we look at


func _ready() -> void:
	name = "Kites"
	Net.ended.connect(func(_why: String) -> void:
		if _waits:
			_waits = false
			Save.give({PlayThings.KITE: 1})
		# What's tied up stays until the world is written down. World calls reset() after that.
		for f: Flight in up.values() + fading:
			_free(f)
		up.clear()
		fading.clear())
	Net.roster_changed.connect(_people_changed)
	if Net.dedicated:
		return
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	_strings.mesh = _string
	_strings.material_override = paint
	_strings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strings.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 600, 8000))
	add_child(_strings)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = KiteLooks.bit(true)
	many.instance_count = BITS
	many.visible_instance_count = 0
	_bits.multimesh = many
	_bits.material_override = Critter.felt()
	_bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bits.custom_aabb = _strings.custom_aabb
	add_child(_bits)


func _clear() -> void:
	for f: Flight in up.values() + tied.values() + fading:
		_free(f)
	up.clear()
	tied.clear()
	fading.clear()
	_falling.clear()
	_near_id = 0


func _free(f: Flight) -> void:
	if is_instance_valid(f.node):
		f.node.queue_free()
	if is_instance_valid(f.knot):
		f.knot.queue_free()
	f.node = null
	f.knot = null


func reset() -> void:
	_clear()
	_owed = {}
	_next_id = 1


func save_state() -> Dictionary:
	var rows: Array = []
	for f: Flight in tied.values():
		rows.append(_pack(f))
	return {"tied": rows, "owed": _owed.duplicate()}


func load_state(data: Variant) -> void:
	if data is not Dictionary:
		return
	var rows: Variant = data.get("tied")
	if rows is Array:
		for row: Variant in rows:
			if row is Array and row.size() == 9 and row[1] is int and row[2] is int and row[3] is float and row[4] is String and row[5] is String and row[6] is int and row[7] is int and row[8] is Vector3 and tied.size() < MOST:
				_hang(row)
				_next_id = maxi(_next_id, int(row[0]) + 1)
	var owed: Variant = data.get("owed")
	if owed is Dictionary:
		for token: Variant in owed:
			if token is String and owed[token] is int:
				_owed[token] = owed[token]


static func _pack(f: Flight) -> Array:
	return [f.id, f.shape, f.colour, f.line, f.token, f.by, f.piece, f.ship, f.spot]


func send_to(peer: int) -> void:
	for f: Flight in up.values():
		if f.key > 0:
			_flies.rpc_id(peer, f.key, f.shape, f.colour, f.line, f.since)
	for f: Flight in tied.values():
		_tied_up.rpc_id(peer, _pack(f))


func _people_changed() -> void:
	for key: int in up.keys():
		if key > 0 and not Net.roster.has(key):
			_down(up[key])


# ------------------------------------------------------------------ our own paws

static func holds(p: Player) -> bool:
	return p.held == "item" and p.held_item == PlayThings.KITE


## Ours is in the air.
func flying() -> bool:
	return play.world.me != null and up.has(play.world.me.id)


func draws(p: Player) -> bool:
	return up.has(p.id) and holds(p)


func why_not(p: Player) -> String:
	if p.swimming or p.asleep or p.frozen or p.riding != null or p.companion != null and p.companion.mounted:
		return "Not in here"
	var ship := p.boat()
	if ship != null and (not ship.has_deck() or ship.crew[0] == p.id and not p.deck.up and ship.berth == Ship.Berth.FREE):
		return "Not from in here" if not ship.has_deck() else "Both paws are at the helm"
	if ship is Balloon:
		return "The balloon is in the way of the string"
	if p.eye().y < 0.0 or play.world.base.is_wet(p.eye()):
		return "Kites need the sky"
	return "" if _open_sky(p.eye(), p) else "Kites need the sky. There's a roof here"


## Room straight up, or over one of the shoulders.
func _open_sky(from: Vector3, p: Player) -> bool:
	var ship := p.boat()
	if ship != null and ship.has_room() and not CocoWalk.on_top(p.deck.at):
		return false
	if play.world.wind_sheltered(from):
		return false
	return not _blocked(from + Vector3.UP * 0.3, from + Vector3.UP * 9.0)


func _blocked(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, World.SOLID)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func keys(p: Player) -> String:
	if not holds(p):
		return ""
	if up.has(p.id):
		return "Mouse  Swoop    Wheel  String    X  Bring it down"
	return "Hold LMB  Let it fly    RMB  Shape and colours"


## True when the click or the key was ours.
func hands(h: Hands, delta: float) -> bool:
	var p := h.player
	_wait -= delta
	_send -= delta
	var mine: Flight = up.get(p.id)
	if not holds(p) or play.busy(p):
		if mine != null:
			_come_down()
		return _take_back(h)
	if mine == null:
		_look_was = Vector2.INF
		if Controls.tapped("pick_piece"):
			h.wants_panel.emit("kite", 0)
			return true
		if Controls.tapped("reel") and _wait <= 0.0:
			var why := why_not(p)
			_wait = 0.4
			if why:
				p.angler.message.emit(why)
				return true
			_want = FIRST
			var book: Dictionary = Save.play_book
			_ask_fly.rpc_id(1, int(book.get("shape", 0)), int(book.get("colour", 0)), _want)
			p.swing()
			Sfx.play("kite_up", -8.0)
			return true
		return _take_back(h)
	# The mouse turns our eyes, and the kite feels it as a tug.
	var now := Vector2(p.yaw, p.pitch)
	if _look_was.is_finite():
		var by := Vector2(angle_difference(_look_was.x, now.x), now.y - _look_was.y)
		mine.tug_to = (mine.tug_to + by * Vector2(1.5, 1.9)).limit_length(1.0)
	_look_was = now
	_pull = Controls.held("reel")
	mine.tug_to = mine.tug_to.lerp(Vector2(0, 0.55 if _pull else 0.0), 1.0 - exp(-1.5 * delta))
	if _send <= 0.0 and mine.tug_to.distance_to(_sent) > 0.05:
		_send = 0.1
		_sent = mine.tug_to
		if not multiplayer.is_server():
			_tug.rpc_id(1, _sent)
		elif multiplayer.get_peers().size() > 0:
			_tugged.rpc(p.id, _sent)
	var turn := Controls.scrolled()
	if turn != 0:
		_want = clampf(_want - turn * STEP, SHORT - 0.1, LONG)
		if _want < SHORT:
			_come_down()
			return true
		Sfx.play("reel", -20.0, 0.8 + 0.4 * _want / LONG)
		mine.line = _want
		_ask_line.rpc_id(1, _want)
	if Controls.tapped("take_down"):
		_come_down()
		return true
	if why_not(p) and p.boat() == null and (p.swimming or p.asleep):
		_come_down()
		return true
	return _tie_hands(h)


func _come_down() -> void:
	if _wait > 0.0:
		return
	_wait = 0.4
	_ask_fly.rpc_id(1, -1, 0, 0.0)


## A fence, a rail, a post, the winter tree or the stern of a ship in front of us.
func _tie_hands(h: Hands) -> bool:
	var p := h.player
	var ship := p.boat()
	if ship != null:
		if not p.deck.up or h._bench(ship) >= 0:
			return false
		h.prompt = "E  Tie the kite to %s" % ship.title
		if Controls.tapped("interact"):
			_tie(0, ship.id, Vector3.ZERO)
		return true
	if p.sitting:
		return false
	var piece := h.aimed_piece()
	if piece == null or not takes(piece.kind):
		return false
	h.prompt = "E  Tie the kite to the %s" % str(Pieces.LIST[piece.kind].name).to_lower()
	if Controls.tapped("interact"):
		_tie(piece.id, 0, _knot_at(piece, h._piece_hit.get("position", piece.at())))
	return true


static func takes(kind: String) -> bool:
	return Pieces.role(kind) in KNOTS or kind in POSTS or kind == WinterTree.KIND


## On top of what we look at.
static func _knot_at(p: Base.Piece, hit: Vector3) -> Vector3:
	if p.kind == WinterTree.KIND:
		return p.pos + Vector3.UP * (float(Pieces.LIST[p.kind].size.y) - 0.06)
	return hit


func _tie(piece: int, ship: int, spot: Vector3) -> void:
	if _wait > 0.0 or _waits or not Save.take({PlayThings.KITE: 1}):
		return
	_wait = 0.5
	_waits = true
	_ask_tie.rpc_id(1, piece, ship, spot)


## X at one that's tied up and ours.
func _take_back(h: Hands) -> bool:
	_near_id = 0
	var p := h.player
	if p.swimming or p.sitting or p.building():
		return false
	var eye := p.eye()
	var look := p.look_basis() * Vector3.FORWARD
	var least := 0.26
	for f: Flight in tied.values():
		var at := anchor(f)
		if not at.is_finite() or at.distance_to(eye) > REACH:
			continue
		var gap := (at - eye - look * maxf(0.0, (at - eye).dot(look))).length()
		if gap < least:
			least = gap
			_near_id = f.id
	if _near_id == 0:
		return false
	var f: Flight = tied[_near_id]
	var ours := f.token == Present.my_token()
	h.prompt = "X  Take your kite back" if ours else "%s's kite" % f.by
	if ours and Controls.tapped("take_down") and _wait <= 0.0:
		_wait = 0.4
		_ask_untie.rpc_id(1, f.id)
	return ours                                # right at the knot the post under it waits


# ------------------------------------------------------------------ the host

func _soon(peer: int, what: String, seconds: float) -> bool:
	var key := [peer, what]
	var last := float(_when.get(key, -99.0))
	if Clock.now < last + seconds and Clock.now >= last:
		return true
	_when[key] = Clock.now
	return false


@rpc("any_peer", "reliable", "call_local")
func _ask_fly(shape: int, colour: int, line: float) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	if shape < 0:
		if up.has(peer):
			_lands.rpc(peer)
		return
	var p: Player = play.world.players.get(peer)
	if p == null or p.swimming or p.asleep or p.frozen or not is_finite(line) or shape >= KiteLooks.NAMES.size() or colour < 0 or colour >= KiteLooks.COLOURS.size() or _soon(peer, "fly", 0.3):
		return
	_flies.rpc(peer, shape, colour, clampf(line, SHORT, LONG), Clock.now)


@rpc("any_peer", "reliable", "call_local")
func _ask_line(line: float) -> void:
	if multiplayer.is_server() and Net.active and up.has(Net.sender()) and is_finite(line):
		_lined.rpc(Net.sender(), clampf(line, SHORT, LONG))


@rpc("any_peer", "unreliable_ordered")
func _tug(how: Vector2) -> void:
	if multiplayer.is_server() and Net.active and up.has(Net.sender()) and how.is_finite():
		_tugged(Net.sender(), how)
		_tugged.rpc(Net.sender(), how)


@rpc("any_peer", "reliable", "call_local")
func _ask_tie(piece: int, ship: int, spot: Vector3) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var why := _why_not_tie(peer, piece, ship, spot)
	if why:
		_tie_answer.rpc_id(peer, false, why)
		return
	var f: Flight = up[peer]
	var row := [_next_id, f.shape, f.colour, f.line, Pets.owner_token(peer), Net.name_of(peer).left(16), piece, ship, stern(play.world.shipyard.ships[ship]) if ship != 0 else spot]
	_next_id += 1
	_tied_up.rpc(row, peer)
	_lands.rpc(peer)
	_tie_answer.rpc_id(peer, true, "")


func _why_not_tie(peer: int, piece: int, ship: int, spot: Vector3) -> String:
	var who: Player = play.world.players.get(peer)
	if who == null or not up.has(peer) or who.frozen or who.asleep or not spot.is_finite():
		return "Let it fly first"
	if tied.size() >= MOST:
		return "There are enough kites in this sky"
	var token := Pets.owner_token(peer)
	if tied.values().filter(func(f: Flight) -> bool: return f.token == token).size() >= EACH:
		return "%d of yours are up already" % EACH
	if ship != 0:
		var boat: Ship = play.world.shipyard.ships.get(ship)
		if boat == null or play.world.shipyard.aboard(peer) != boat or not boat.has_deck():
			return "Climb aboard first"
		return "There's a kite at the stern already" if tied.values().any(func(f: Flight) -> bool: return f.ship == ship) else ""
	var p: Base.Piece = play.world.base.pieces.get(piece)
	if p == null or not takes(p.kind):
		return "It won't hold there"
	if Together.where(who).distance_to(spot) > REACH + 2.0 or p.at().distance_to(spot) > 3.4:
		return "Come a little closer"
	return "There's one here already" if tied.values().any(func(f: Flight) -> bool: return f.ship == 0 and f.spot.distance_to(spot) < 0.5) else ""


@rpc("any_peer", "reliable", "call_local")
func _ask_untie(id: int) -> void:
	if not multiplayer.is_server() or not Net.active or not tied.has(id):
		return
	var peer := Net.sender()
	var f: Flight = tied[id]
	var who: Player = play.world.players.get(peer)
	if who == null or f.token != Pets.owner_token(peer) or Together.where(who).distance_to(anchor(f)) > REACH + 2.5:
		return
	_untied.rpc(id)
	_home.rpc_id(peer, 1)


## A post that's gone, a player who left: every second.
func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	for f: Flight in tied.values():
		if f.piece != 0 and not play.world.base.pieces.has(f.piece) or f.ship != 0 and not play.world.shipyard.ships.has(f.ship):
			_untied.rpc(f.id)
			_owed[f.token] = int(_owed.get(f.token, 0)) + 1
	if not _owed.is_empty():
		for peer: int in Net.roster:
			if play.world.players.has(peer):
				_pay_back(peer)
	for key: int in up.keys():
		if key <= 0:
			continue
		var p: Player = play.world.players.get(key)
		var f: Flight = up[key]
		if p == null or p.swimming or p.asleep or p.frozen or Clock.now - f.since > 2.0 and not holds(p):
			_lands.rpc(key)


func _pay_back(peer: int) -> void:
	var token := Pets.owner_token(peer)
	if token.is_empty() or int(_owed.get(token, 0)) <= 0:
		return
	_home.rpc_id(peer, int(_owed[token]))
	_owed.erase(token)


# ------------------------------------------------------------------ everybody hears

@rpc("authority", "reliable", "call_local")
func _flies(key: int, shape: int, colour: int, line: float, since: float) -> void:
	var f: Flight = up.get(key)
	if f != null:
		_down(f)
	f = Flight.new()
	f.key = key
	f.shape = shape
	f.colour = colour
	f.line = line
	f.since = since
	up[key] = f
	if key == Net.my_id():
		_want = line
		Save.tally_up("kites")


@rpc("authority", "reliable", "call_local")
func _lands(key: int) -> void:
	if up.has(key):
		_down(up[key])


@rpc("authority", "reliable", "call_local")
func _lined(key: int, line: float) -> void:
	if up.has(key) and key != Net.my_id():
		up[key].line = line


@rpc("authority", "unreliable_ordered")
func _tugged(key: int, how: Vector2) -> void:
	if up.has(key) and key != Net.my_id():
		up[key].tug_to = how.limit_length(1.0)


@rpc("authority", "reliable", "call_local")
func _tied_up(row: Array, was := 0) -> void:
	var f := _hang(row)
	var old: Flight = up.get(was)
	if old == null:
		return
	# The one that was in the paw is the one that hangs here now.
	for key: String in ["at", "free", "air", "out", "ready", "last", "stream", "tug", "steep", "limp"]:
		f.set(key, old.get(key))
	_free(old)


func _hang(row: Array) -> Flight:
	var f := Flight.new()
	f.id = row[0]
	f.shape = clampi(row[1], 0, KiteLooks.NAMES.size() - 1)
	f.colour = clampi(row[2], 0, KiteLooks.COLOURS.size() - 1)
	f.line = clampf(row[3], SHORT, LONG)
	f.token = row[4]
	f.by = str(row[5]).left(16)
	f.piece = row[6]
	f.ship = row[7]
	f.spot = row[8]
	f.since = Clock.now - 60.0
	f.out = f.line
	if tied.has(f.id):
		_free(tied[f.id])
	tied[f.id] = f
	return f


@rpc("authority", "reliable", "call_local")
func _untied(id: int) -> void:
	if tied.has(id):
		var f: Flight = tied[id]
		tied.erase(id)
		f.away = Clock.now
		f.from = anchor(f) if anchor(f).is_finite() else f.from
		if is_instance_valid(f.knot):
			f.knot.queue_free()
		fading.append(f)


@rpc("authority", "reliable", "call_local")
func _tie_answer(yes: bool, why: String) -> void:
	if not _waits:
		return
	_waits = false
	if yes:
		Sfx.play("wrap", -12.0, 1.3)
		play.world.together.noted.emit("It keeps flying. %s takes it back" % Controls.key("take_down"))
	else:
		Save.give({PlayThings.KITE: 1})
		play.world.me.hold_item(PlayThings.KITE)
		play.world.me.angler.message.emit(why)


@rpc("authority", "reliable", "call_local")
func _home(n: int) -> void:
	Save.give({PlayThings.KITE: clampi(n, 0, MOST)})
	Sfx.play("pickup", -8.0, 1.15)


func _down(f: Flight) -> void:
	up.erase(f.key)
	if f.node == null:
		return
	f.away = Clock.now
	fading.append(f)


## One that somebody who lives here flies. The same on every computer, from the world's time.
func neighbour(key: int, shape: int, colour: int, since: float) -> void:
	if not up.has(key):
		_flies(key, shape, colour, 12.0, since)


func neighbour_stops(key: int) -> void:
	if up.has(key):
		_down(up[key])


# ------------------------------------------------------------------ in the air

## Where it's tied on a ship, in the ship's own space: the bent stem of the Acorn, the rail behind
## the Willow's captain, the palm on the Coconut.
static func stern(ship: Ship) -> Vector3:
	match ship.kind:
		Ship.ACORN: return Vector3(0.0, 1.10, 1.86)
		Ship.WILLOW: return Vector3(0.62, WillowModel.HIGH + 0.80, WillowModel.LONG - 0.14)
		Ship.COCONUT:                                       # on the bent trunk, under the leaves
			return Vector3(CocoHull.PALM.x, CocoModel.DECK - 0.03, CocoHull.PALM.y).lerp(CocoModel.PALM_TOP, 0.80) + Vector3(-0.094, 0.0, -0.059)
	return Vector3(0.0, 1.0, ship.deck_ends().y)


## Where the string begins.
func anchor(f: Flight) -> Vector3:
	if f.key != 0:
		return f.from
	if f.ship != 0:
		var ship: Ship = play.world.shipyard.ships.get(f.ship)
		return ship.drawn() * f.spot if ship != null else Vector3.INF
	return f.spot


## How high it stands over the horizon for a wind this strong. On a calm day it hangs low.
static func height_for(wind: float) -> float:
	return 0.16 + 1.0 * (1.0 - exp(-maxf(0.0, wind - 0.04) / 0.24))


## One step of one kite. `from` is the paw or the knot.
func _fly(f: Flight, from: Vector3, moving: Vector3, delta: float) -> void:
	var now := Clock.now
	f.from = from
	var high := from + Vector3.UP * minf(9.0, f.line * 0.7)
	var blow := Wind.sample(high, play.world.wind.air) * AIR - Vector2(moving.x, moving.z)
	if not f.ready:
		f.air = blow
		f.out = f.out if f.away >= 0.0 or f.key == 0 else 0.5
	f.air = f.air.lerp(blow, 1.0 - exp(-0.9 * delta))
	var s := f.air.length() / AIR
	var seed_ := fposmod((f.key if f.key != 0 else f.id * 7) * 0.618, 1.0) * TAU
	# String runs out over a few seconds, and in when it's called home.
	var long := f.line if f.away < 0.0 else 0.4
	f.out = move_toward(f.out, long, delta * (3.6 + 0.30 * absf(long - f.out)) * (1.0 if f.away < 0.0 else 2.6))
	f.tug = f.tug.lerp(f.tug_to, 1.0 - exp(-5.0 * delta))
	var lively := clampf(s, 0.15, 1.3)
	var side := (0.20 * sin(now * 0.61 + seed_) + 0.10 * sin(now * 1.37 + seed_ * 2.0)) * (0.45 + 0.55 * lively) + f.tug.x * 1.0
	var rise := height_for(s) + 0.07 * sin(now * 0.83 + seed_ * 3.0) + f.tug.y * 0.5 - absf(f.tug.x) * 0.18
	if s > 0.95:                                            # a storm tugs at it
		var hard := minf(1.0, (s - 0.95) * 2.5)
		side += 0.055 * hard * sin(now * 7.3 + seed_)
		rise += 0.045 * hard * sin(now * 9.1 + seed_ * 2.0)
	rise = lerpf(clampf(rise, 0.10, 1.38), 1.44, f.steep)
	var way := Vector3(f.air.x, 0, f.air.y).normalized() if s > 0.001 else Vector3(Wind.FRONT.x, 0, Wind.FRONT.y)
	way = way.rotated(Vector3.UP, side)
	var dir := way * cos(rise) + Vector3.UP * sin(rise)
	var to := from + dir * maxf(0.4, f.out * 0.965)
	to.y = maxf(to.y, maxf(0.0, play.world.terrain.height(to.x, to.z)) + minf(1.3, f.out * 0.4))
	if from.y < -0.35 and f.ship != 0:                      # gone under with the Coconut: it comes up with it again
		f.out = 0.5
		to = from
	if f.limp > 0.0:                                        # no sky here: it hangs by its string
		to = to.lerp(from + Vector3(0.12, -0.55, 0.12), f.limp)
	f.free = to if not f.ready else f.free.lerp(to, 1.0 - exp(-4.5 * delta))
	if not f.ready:
		f.at = f.free
		f.last = f.at
	f.ready = true


## A roof between the paw and the kite: look for a way straighter up. Each kite now and then.
func _mind_roofs(f: Flight, delta: float) -> void:
	f.look -= delta
	if f.look > 0.0:
		return
	f.look = 0.45
	var from := f.from + Vector3.UP * 0.25
	if f.away >= 0.0 or f.out < 2.0:
		return
	if _blocked(from, f.at):
		if f.steep >= 1.0 and f.key > 0:
			if f.key == Net.my_id():                          # we walked in under a roof with it
				play.world.me.angler.message.emit("Kites need the sky")
				_come_down()
			return
		if f.steep >= 1.0:
			f.limp = minf(1.0, f.limp + 0.5)
		f.steep = minf(1.0, f.steep + 0.34)
	elif f.limp > 0.0:
		if not _blocked(from, from + Vector3.UP * 8.0):
			f.limp = 0.0
	elif f.steep > 0.0:
		var flat := (f.at - from) * Vector3(1, 0, 1)
		var test := from + flat.normalized() * f.out * 0.75 + Vector3.UP * f.out * 0.6
		if flat.length() < 0.5 or not _blocked(from, test):
			f.steep = maxf(0.0, f.steep - 0.12)


## Called each frame after the bodies have moved.
func pose(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var all: Array[Flight] = []
	for key: int in up.keys():
		var f: Flight = up[key]
		var from := _paw(key)
		if not from.is_finite():
			continue
		var moving := (from - f.from) / maxf(delta, 0.001) if f.from.is_finite() and f.from.distance_to(from) < 3.0 else Vector3.ZERO
		_fly(f, from, moving.limit_length(12.0) if key > 0 else Vector3.ZERO, delta)
		all.append(f)
	for f: Flight in tied.values():
		var from := anchor(f)
		if not from.is_finite():
			continue
		var ship: Ship = play.world.shipyard.ships.get(f.ship) if f.ship != 0 else null
		_fly(f, from, ship.motion if ship != null else Vector3.ZERO, delta)
		all.append(f)
	for f: Flight in fading.duplicate():
		if Clock.now - f.away > DOWN or Clock.now < f.away - 1.0:
			_free(f)
			fading.erase(f)
			continue
		var from := _paw(f.key) if f.key != 0 else f.from
		_fly(f, from if from.is_finite() else f.from, Vector3.ZERO, delta)
		all.append(f)
	_play_together(all, delta)
	KiteLooks.skin().set_shader_parameter("dusk", 1.0 - smoothstep(-0.10, 0.14, Clock.sun()))
	_string.clear_surfaces()
	for f: Flight in all:
		if f.from.distance_squared_to(eye) < 6400.0:
			_mind_roofs(f, delta)
		_show(f, delta, eye)
	_fall(delta)
	_hold(delta)


## Two that fly close to each other curl round a middle they share, and paper hearts fall.
func _play_together(all: Array[Flight], delta: float) -> void:
	_bit_wait -= delta
	var partner := {}
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a := all[i]
			var b := all[j]
			if partner.has(i) or partner.has(j) or a.away >= 0.0 or b.away >= 0.0 or a.limp > 0.0 or b.limp > 0.0 or a.out < SHORT * 0.8 or b.out < SHORT * 0.8:
				continue
			if a.free.distance_to(b.free) < PAIR:
				partner[i] = j
				partner[j] = i
	for i in all.size():
		var f := all[i]
		var other: Flight = all[partner[i]] if partner.has(i) else null
		f.with = move_toward(f.with, 1.0 if other != null else 0.0, delta * 0.6)
		var to := f.free
		if other != null:
			var middle := (f.free + other.free) * 0.5
			var line := (middle - (f.from + other.from) * 0.5).normalized()
			var right := line.cross(Vector3.UP).normalized()
			var over := right.cross(line)
			var a := Clock.now * 1.5 + (0.0 if i < int(partner[i]) else PI)
			var wide := 1.30 + 0.25 * sin(Clock.now * 0.7)
			to = f.free.lerp(middle + (right * cos(a) + over * sin(a)) * wide, smoothstep(0.0, 1.0, f.with))
			if f.with > 0.9 and i < int(partner[i]) and _bit_wait <= 0.0:
				_bit_wait = 0.42
				var hearts := f.key > 0 and other.key > 0 and play.world.together.pairs.are(f.key, other.key)
				_falling.append([middle + Vector3(randf_range(-0.5, 0.5), -0.3, randf_range(-0.5, 0.5)), Clock.now, hearts, randi() % 4])
				if _falling.size() > BITS:
					_falling.pop_front()
		f.at = f.at.lerp(to, 1.0 - exp(-9.0 * delta)) if f.at.distance_to(to) < 12.0 else to


func _show(f: Flight, delta: float, eye: Vector3) -> void:
	if f.node == null:
		f.node = MeshInstance3D.new()
		f.node.mesh = KiteLooks.kite(f.shape, f.colour)
		f.node.material_override = KiteLooks.skin()
		f.node.set_instance_shader_parameter("seed", fposmod((f.key if f.key != 0 else f.id * 7) * 0.618, 1.0))
		f.node.extra_cull_margin = 4.0
		Settings.draw_until(f.node, 220.0)
		add_child(f.node)
	if f.key == 0 and f.knot == null and f.away < 0.0:
		f.knot = MeshInstance3D.new()
		f.knot.mesh = KiteLooks.knot()
		f.knot.material_override = Critter.felt()
		Settings.draw_until(f.knot, 40.0)
		add_child(f.knot)
	if is_instance_valid(f.knot):
		f.knot.global_position = f.from
	f.node.visible = f.from.y > -0.35 or f.ship == 0
	if not f.node.visible:
		return
	var speed := (f.at - f.last) / maxf(delta, 0.001)
	f.last = f.at
	var s := f.air.length() / AIR
	# Its face looks down the string, a little more upright than that, its nose where it's going.
	var down := (f.from - f.at).normalized()
	var level := Vector3(down.x, 0, down.z)
	var face := (down + level * 0.55).normalized() if level.length() > 0.05 else down
	var across := speed - face * speed.dot(face)
	var nose := Vector3.UP + across.limit_length(7.0) * 0.16
	if absf(face.dot(nose.normalized())) > 0.985:
		nose += Vector3(-face.z, 0.2, face.x)
	var turn := Basis.looking_at(face, nose).orthonormalized()
	if f.limp > 0.0:
		turn = turn.slerp(Basis.looking_at(Vector3(down.x, 0, 1.0).normalized(), Vector3.UP), f.limp)
	var big := smoothstep(0.0, 1.0, clampf(f.out / 3.2, 0.0, 1.0)) * (1.0 if f.away < 0.0 else 1.0 - smoothstep(0.55, 1.0, (Clock.now - f.away) / DOWN))
	big = maxf(0.02, big * (1.0 - 0.35 * f.limp))
	var was := f.node.global_basis.orthonormalized() if f.node.has_meta("turned") else turn
	f.node.set_meta("turned", true)
	turn = was.slerp(turn, 1.0 - exp(-6.0 * delta))
	f.node.global_transform = Transform3D(turn.scaled(Vector3.ONE * big * SIZE), f.at)
	var stream := Vector3(f.air.x, 0, f.air.y) * 0.34 + Vector3.DOWN * 1.25 - speed * 0.42
	f.stream = f.stream.lerp(stream.normalized(), 1.0 - exp(-5.0 * delta))
	f.node.set_instance_shader_parameter("stream", f.stream)
	f.node.set_instance_shader_parameter("lively", clampf(s, 0.1, 1.2) * (1.0 - f.limp))
	f.node.set_instance_shader_parameter("big", big * SIZE)
	if f.at.distance_squared_to(eye) > 140.0 * 140.0 or big < 0.05:
		return
	# The string sags less the harder the wind blows.
	var end := f.at + turn * Vector3(0, 0.05, -0.03)
	var sag := f.out * lerpf(0.15, 0.035, clampf(s / 0.8, 0.0, 1.0))
	var pale := Color("fbf3df").lerp(Color("8b8a97"), 1.0 - smoothstep(-0.12, 0.10, Clock.sun()))
	_string.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 15:
		var t := i / 14.0
		var at := f.from.lerp(end, t) + Vector3(f.air.x * 0.012, -1.0, f.air.y * 0.012) * (sag * 4.0 * t * (1.0 - t)) + Vector3(0.0, 0.03 * s * sin(Clock.now * 6.0 - t * 9.0) * t * (1.0 - t) * 4.0, 0.0)
		_string.surface_set_color(pale)
		_string.surface_add_vertex(at)
	_string.surface_end()


func _fall(_delta: float) -> void:
	_falling = _falling.filter(func(row: Array) -> bool: return Clock.now - float(row[1]) < 6.0 and Clock.now >= float(row[1]) - 1.0)
	var many := _bits.multimesh
	var n := 0
	for row: Array in _falling:
		var t := Clock.now - float(row[1])
		var at: Vector3 = row[0] + Vector3(0.45 * sin(t * 2.1 + row[3]) + play.world.wind.air.x * t * 0.5, -0.95 * t, 0.35 * cos(t * 1.7 + row[3]) + play.world.wind.air.y * t * 0.5)
		var ground := maxf(play.world.terrain.height(at.x, at.z), 0.0)
		var big := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(4.8, 6.0, t)) * (1.0 if at.y > ground else 0.001)
		if n < BITS:
			if n == 0 and many.mesh != KiteLooks.bit(row[2]):
				many.mesh = KiteLooks.bit(row[2])
			many.set_instance_transform(n, Transform3D(Basis.from_euler(Vector3(sin(t * 2.3) * 0.8, t * 2.2 + row[3], sin(t * 1.9) * 0.6)).scaled(Vector3.ONE * maxf(big, 0.001)), at))
			many.set_instance_color(n, [Color("ff8fa3"), Color("ffd25e"), Color("fff1d8"), Color("8fd9c8")][row[3]])
			n += 1
	many.visible_instance_count = n


# ------------------------------------------------------------------ who holds one

## The paw the string runs from.
func _paw(key: int) -> Vector3:
	if key < 0:
		var c := play.pastimes.body(key)
		return _spool_at(c) if c != null and c.is_visible_in_tree() else play.pastimes.where(key) + Vector3.UP * 0.8
	var p: Player = play.world.players.get(key)
	if p == null:
		return Vector3.INF
	if p.local:
		return p.camera.global_transform * (own_spool().origin + Vector3(0, 0.03, -0.03))
	return _spool_at(p._critter)


func _spool_at(c: Critter) -> Vector3:
	return _spools[c].global_position if is_instance_valid(_spools.get(c)) else c.hand.global_position + Vector3.UP * 0.05


## Our own spool, in our view.
func own_spool() -> Transform3D:
	var bob := 0.010 * sin(Clock.now * 2.3)
	return Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, Clock.now * (6.0 if absf(_want - _shown_line()) > 0.4 else 0.0)) * Basis.from_scale(Vector3.ONE * 0.62), Vector3(0.115, -0.205 + bob, -0.52))


func _shown_line() -> float:
	var me := play.world.me
	return up[me.id].out if me != null and up.has(me.id) else _want


func _hold(_delta: float) -> void:
	var used := {}
	var me := play.world.me
	if me != null and holds(me) and not up.has(me.id) and me._view_tool.mesh != null:
		# In our own paw it's the one we chose.
		var ours := KiteLooks.small(int(Save.play_book.get("shape", 0)), int(Save.play_book.get("colour", 0)))
		if me._view_tool.mesh != ours:
			me._view_tool.mesh = ours
	for key: int in up:
		var f: Flight = up[key]
		if key < 0:
			var c := play.pastimes.body(key)
			if c != null and c.is_visible_in_tree():
				_with_spool(c, used)
			continue
		var p: Player = play.world.players.get(key)
		if p == null or play.busy(p):
			continue
		if p.local:
			var own: MeshInstance3D = _spool_on(p._grip, used)
			own.layers = RodModel.HELD_LAYER
			own.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			own.transform = own_spool()
			own.visible = not Controls.clean
			_with_spool(p._shadow, used, true)
		elif p._critter.visible:
			_with_spool(p._critter, used)
	for on: Variant in _spools.keys():
		if not is_instance_valid(on):
			_spools.erase(on)
		elif not used.has(on):
			if is_instance_valid(_spools[on]):
				_spools[on].queue_free()
			_spools.erase(on)
			if on is Critter:
				PlayPose.let_go(on)


func _spool_on(on: Node3D, used: Dictionary) -> MeshInstance3D:
	used[on] = true
	if not is_instance_valid(_spools.get(on)):
		var node := MeshInstance3D.new()
		node.mesh = KiteLooks.spool()
		node.material_override = Critter.felt()
		on.add_child(node)
		_spools[on] = node
	return _spools[on]


## Both paws at the spool in front of the chest, the eyes up at the kite.
func _with_spool(c: Critter, used: Dictionary, shadow := false) -> void:
	var node := _spool_on(c, used)
	if shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var body := c._body.global_transform
	var front := PlayPose.belly(c)
	var sway := 0.02 * sin(Clock.now * 2.1)
	var at := Vector3(0.0, 0.50 + sway, -(front + 0.15))
	node.global_transform = body * Transform3D(Basis(Vector3.RIGHT, Clock.now * 0.8), at)
	for i in 2:
		ClosePose.arm_to(c, i, body * (at + Vector3(0.135 * (-1.0 if i == 0 else 1.0), -0.005, 0.015)), 1.0)


func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	if not up.has(who.id) or not who.local:
		return
	var at := own_spool()
	for i in 2:
		want[i] = at.origin + Basis(Vector3.UP, 0.22) * Vector3((0.090 if i == 1 else -0.090), -0.012, 0.012)
		sure[i] = true
