class_name GreatRide
extends Ship
## The top of her head, between the brow and the mane: a deck for everybody. To seats, eyes and
## paws it's a ship, like Crumpet's back, but it's in no list of ships and nobody steers it. Where
## it is follows from the act (Great.head_now); the host only says who's on it.

const ID := Crumpet.ID + 4                  # after the backs of the three little ones
const ROOM_FOR := 64
const WIDE := 15.5                          # half of what one can stand on, to the sides and along
const LONG_ := 19.0
const X := 17.5                             # half of what the flags hold
const Z := 21.5
const CELL := 2.0
const ACROSS := 19                          # cells of the ground
const ALONG := 23
const BRISK := 1.6
const SIT := 0.32
const LIFT := 1.7                           # seconds she takes to lift somebody up

static var _ground := PackedFloat32Array()

var great: Great
var _names := {}
var _asked := {}
var _lift: Array = []                       # [from, to, seconds]: we're on our way up
var _sat := false


func _init(of: Great) -> void:
	great = of
	name = "Ride"
	id = ID
	kind = "great"
	title = ""
	var seats: Array[Vector3] = []
	for i in ROOM_FOR:
		seats.append(spot(i))
	spec = {"name": "", "about": "", "speed": 0.0, "turn": 0.0, "helm": 1.0, "dives": false, "seats": seats, "berth": [], "dry": 0, "seconds": 1.0, "cost": {}, "upgrades": []}
	crew.resize(ROOM_FOR)
	crew.fill(0)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = -5
	process_physics_priority = -2
	yard = great.world.shipyard
	_body = Node3D.new()
	add_child(_body)
	Net.left.connect(func(peer: int, _who: String) -> void: clear_rider(peer))


## A place for each, close together but not on each other's feet.
static func spot(n: int) -> Vector3:
	var r := 1.40 * sqrt(n + 0.6)
	var a := n * 2.39996 + 0.6
	return Vector3(cos(a) * r, 0, -7.6 + sin(a) * r)


# ------------------------------------------------------------------ the ground

## How high her skin is, on a net of points. Worked out from the baked head, on a thread.
static func survey() -> void:
	if not _ground.is_empty():
		return
	var raw := FileAccess.get_file_as_bytes(GreatMeshes.HEAD).decompress_dynamic(4000000, FileAccess.COMPRESSION_GZIP)
	var bytes := raw.decode_s32(0) * 12
	var from := 12 + bytes * 2 + bytes / 3 * 2 + raw.decode_s32(4) * 4
	var at := raw.slice(12, 12 + bytes).to_vector3_array()
	var index := raw.slice(from).to_int32_array()
	var net := PackedFloat32Array()
	net.resize(ACROSS * ALONG)
	net.fill(0.0)
	for f in range(0, index.size(), 3):
		var a := at[index[f]] * 10.5
		var b := at[index[f + 1]] * 10.5
		var c := at[index[f + 2]] * 10.5
		if maxf(a.y, maxf(b.y, c.y)) < 12.0:
			continue
		var low := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z)))
		var high := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z)))
		var area := (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)
		if absf(area) < 0.0001:
			continue
		for j in range(maxi(ceili(low.y / CELL) + ALONG / 2, 0), mini(floori(high.y / CELL) + ALONG / 2, ALONG - 1) + 1):
			for i in range(maxi(ceili(low.x / CELL) + ACROSS / 2, 0), mini(floori(high.x / CELL) + ACROSS / 2, ACROSS - 1) + 1):
				var p := Vector2((i - ACROSS / 2) * CELL, (j - ALONG / 2) * CELL)
				var u := ((b.x - p.x) * (c.z - p.y) - (c.x - p.x) * (b.z - p.y)) / area
				var v := ((c.x - p.x) * (a.z - p.y) - (a.x - p.x) * (c.z - p.y)) / area
				if u > -0.001 and v > -0.001 and u + v < 1.001:
					net[j * ACROSS + i] = maxf(net[j * ACROSS + i], a.y * u + b.y * v + c.y * (1.0 - u - v))
	_ground = net


static func height(x: float, z: float) -> float:
	if _ground.is_empty():
		survey()
	var f := clampf(x / CELL + ACROSS / 2, 0.0, ACROSS - 1.001)
	var g := clampf(z / CELL + ALONG / 2, 0.0, ALONG - 1.001)
	var i := int(f)
	var j := int(g)
	var k := j * ACROSS + i
	return lerpf(lerpf(_ground[k], _ground[k + 1], f - i), lerpf(_ground[k + ACROSS], _ground[k + ACROSS + 1], f - i), g - j)


## Where one can stand: not down the sides, not into the mane.
static func hold(at: Vector3, keep := 0.0) -> Vector3:
	var p := Vector2(at.x / (WIDE - keep), at.z / (LONG_ - keep))
	if p.length() > 1.0:
		p = p.normalized()
	return Vector3(p.x * (WIDE - keep), at.y, p.y * (LONG_ - keep))


# ------------------------------------------------------------------ what a deck has to say

func dives() -> bool:
	return false


func has_deck() -> bool:
	return true


func can_fish(_seat: int) -> bool:
	return false


func sits(_seat: int) -> bool:
	return true


func at_surface() -> bool:
	return true


func top_speed(_rush := false) -> float:
	return 0.0


func speed_limit() -> float:
	return 0.0


func push() -> float:
	return 0.0


func depth_limit() -> float:
	return 0.0


func deck_height(at: Vector3) -> float:
	return height(at.x, at.z)


func deck_half(z: float, _high: float) -> float:
	return WIDE * sqrt(maxf(0.0, 1.0 - pow(z / LONG_, 2.0)))


func edge_height(_z: float) -> float:
	return 10.0


func deck_ends() -> Vector2:
	return Vector2(-LONG_ + 0.2, LONG_ - 0.2)


func deck_long() -> float:
	return LONG_


func deck_span() -> Vector3:
	return Vector3(X * 2.0, 1.0, Z * 2.0)


func deck_move(_from: Vector3, to: Vector3) -> Vector3:
	return to


func eye_drop(_up: bool, _asleep: bool) -> float:
	return 0.36 if great.world.me != null and great.world.me.deck.resting and _lift.is_empty() else 0.0


## Everything here is where she is this very moment, not where a tick of the physics had her.
func deck_pose(at: Vector3, _render := false) -> Transform3D:
	var h := great.head_now()
	return Transform3D(Basis(Vector3.UP, h.basis.get_euler().y), h * at)


func drawn() -> Transform3D:
	return great.head_now()


func seat_pose(seat: int, render := false) -> Transform3D:
	# Whoever has only just been named is still where they stood until the way up begins. Otherwise
	# they'd see the end of it for one frame, and their friends would see them jump there and back.
	var who: Player = great.world.players.get(crew[seat]) if seat >= 0 and seat < crew.size() else null
	if who != null and who.is_inside_tree() and not who.deck.up:
		return Transform3D(Basis(Vector3.UP, who.yaw), who.global_position)
	var at := spot(maxi(seat, 0))
	at.y = height(at.x, at.z)
	return deck_pose(at, render)


## The eyes lean with her a little.
func view_lean() -> Basis:
	var turn := Basis(Vector3.UP, rotation.y)
	var e := rotation
	return turn * Basis.from_euler(Vector3(e.x * 0.18, 0.0, e.z * 0.40) * float(Settings.now.sway)) * turn.inverse()


## A little wider when it's quick.
func view_push(delta: float) -> float:
	var fast := great.motion.fast(great.t) if great.act == GreatTimes.Act.RIDE and great.motion != null else 0.0
	_push_seen = lerpf(_push_seen, smoothstep(40.0, 115.0, fast), 1.0 - exp(-2.0 * delta))
	return 11.0 * _push_seen


## How somebody on it is drawn: leaning into the wind, not standing off her skin like a pin.
func settle(c: Critter) -> void:
	var up := (c.get_parent() as Node3D).global_basis.inverse() * great.head_now().basis.y
	c.rotation.x = atan2(up.z, up.y) * 0.6
	c.rotation.z = -atan2(up.x, up.y) * 0.6


# ------------------------------------------------------------------ others see it from the flags, like Crumpet's

static func pack(d: DeckWalk) -> int:
	var over := d.at.y - height(d.at.x, d.at.z)
	var high := 0 if d.resting else clampi(roundi(over / 0.14) + 1, 1, 7)
	return 1 << 44 | DeckWalk._bits(d.at.x / X * 0.5 + 0.5, 127) << 45 | DeckWalk._bits(d.at.z / Z * 0.5 + 0.5, 255) << 52 | high << 60


static func unpack(flags: int) -> Vector3:
	var at := Vector3(((flags >> 45 & 127) / 127.0 - 0.5) * X * 2.0, 0, ((flags >> 52 & 255) / 255.0 - 0.5) * Z * 2.0)
	var over := flags >> 60 & 7
	at.y = height(at.x, at.z) + (-SIT if over == 0 else (over - 1) * 0.14)
	return at


# ------------------------------------------------------------------ every tick

func _physics_process(_delta: float) -> void:
	if not great.showing() or great.motion == null:
		return
	global_transform = great.head_now()
	motion = Vector3.ZERO


func _process(delta: float) -> void:
	var me := great.world.me
	if _lift.is_empty() or me == null or yard.aboard(me.id) != self:
		_lift = []
		return
	# Up on her nose, over her brow and down on her crown.
	_lift[2] = float(_lift[2]) + delta / LIFT
	var k := smoothstep(0.0, 1.0, minf(_lift[2], 1.0))
	# Up beside her first, then over her brow: never through her.
	var a: Vector3 = _lift[0]
	var d: Vector3 = _lift[1]
	var b := Vector3(a.x + 9.0 * signf(a.x), 26.0, a.z - 6.0)
	var c := d + Vector3(0.35 * a.x, 15.0, -7.0)
	me.deck.at = a.bezier_interpolate(b, c, d, k)
	if _lift[2] >= 1.0:
		me.deck.at = d
		me.deck.resting = false
		me.deck.landed = true
		_lift = []
		Sfx.play("step", -8.0, 0.7)


## Our first step on it, from Player._ride_ship.
func arrive(who: Player) -> void:
	who.asleep = false
	who.sitting = false
	_sat = false
	var to := spot(maxi(rider(who.id), 0))
	to.y = height(to.x, to.z)
	var from := great.head_now().affine_inverse() * who.global_position
	who.deck.stand(to, self)
	who.deck.at = from
	who.deck.resting = true
	_lift = [from, to, 0.0]
	who.yaw = rotation.y
	who.pitch = 0.05
	Sfx.play("step", -8.0, 0.8)


func sit_down(who: Player) -> void:
	if not _lift.is_empty() or not who.deck.up or not who.deck.landed:
		return
	_sat = not _sat
	who.deck.resting = _sat
	who.sitting = _sat
	Sfx.play("step", -14.0, 0.8)


# ------------------------------------------------------------------ on and off, on the host

func ask(action: String) -> void:
	if Net.active:
		_ask.rpc_id(1, action)


@rpc("any_peer", "reliable", "call_local")
func _ask(action: String) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var who: Player = great.world.players.get(peer)
	if who == null:
		return
	if action == "detach" or action == "leave":
		if rider(peer) >= 0:
			clear_rider(peer)
			great.fell(peer)
		return
	if yard._time < float(_asked.get(peer, -1.0)):
		return
	_asked[peer] = yard._time + 0.15
	match action:
		"board":
			if rider(peer) < 0 and great.can_board() and not who.frozen and not who.asleep and gap(great.world.crumpet._eye_of(who)) < 14.0:
				let_on(peer)
		"off":
			if rider(peer) >= 0 and great.can_leave():
				put_down(peer)


## How far somebody is from her skin, roughly.
func gap(at: Vector3) -> float:
	var p := great.head_now().affine_inverse() * at
	var z := clampf(p.z, -66.0, 30.0)
	return Vector2(p.x, p.y - 2.0).length() - lerpf(9.0, 27.0, smoothstep(-66.0, -8.0, z)) + absf(p.z - z)


## Host: everybody who's near her goes up.
func let_on(peer: int) -> void:
	var ship := yard.aboard(peer)
	if ship == self:
		return
	if ship is LittleRide:
		(ship as LittleRide).take_off(peer)
	elif ship is Crumpet:
		(ship as Crumpet).clear_rider(peer)
	elif ship != null:
		yard._clear_seat(ship, peer)
	for n in crew.size():
		if crew[n] == 0:
			crew[n] = peer
			break
	share()


func clear_rider(peer: int) -> void:
	var seat := rider(peer)
	if seat < 0:
		return
	crew[seat] = 0
	if yard.riders.get(peer) == self:
		yard.riders.erase(peer)
	if Net.active and multiplayer.is_server():
		share()


## Host: softly back onto the pier, each on a place of its own.
func put_down(peer: int) -> void:
	var n := maxi(rider(peer), 0)
	var at := Vector3((-0.8 if n % 2 == 0 else 0.8), Scenery.DECK + 0.05, -58.0 + (n / 2) * 1.1)
	at.z = minf(at.z, -31.0)
	clear_rider(peer)
	var who: Player = great.world.players.get(peer)
	if who != null:
		who.net_position = at
	yard._step_off.rpc_id(peer, at)


func empty() -> void:
	for peer: int in crew:
		if peer > 0 and yard != null and yard.riders.get(peer) == self:
			yard.riders.erase(peer)
	crew.fill(0)
	_lift = []


func many() -> int:
	return crew.count(1) + Array(crew).filter(func(p: int) -> bool: return p > 1).size()


func share() -> void:
	_crew_is(crew)
	if not multiplayer.get_peers().is_empty():
		_crew_is.rpc(crew)


func send_to(peer: int) -> void:
	if many() > 0:
		_crew_is.rpc_id(peer, crew)


@rpc("authority", "reliable")
func _crew_is(who: PackedInt32Array) -> void:
	if who.size() != ROOM_FOR:
		return
	for peer: int in yard.riders.keys():
		if yard.riders[peer] == self and not who.has(peer):
			yard.riders.erase(peer)
	crew = who.duplicate()
	for peer: int in crew:
		if peer > 0:
			yard.riders[peer] = self


## On the host: whoever is on it is where it is, whatever their message says.
func tie_down(who: Player) -> void:
	if yard.aboard(who.id) != self:
		return
	who.deck.fit(self)
	who.net_position = deck_pose(who.deck.at if who.deck.up else spot(maxi(rider(who.id), 0))).origin
