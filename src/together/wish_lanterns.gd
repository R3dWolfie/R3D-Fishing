class_name WishLanterns
extends Node3D
## Two paper lanterns, lit at night and let go on the water. They drift out to sea side by side,
## circling each other slowly, where everybody can see them, and go out after a while.

const LASTS := 420.0
const SPEED := 0.17
const REACH := 7.0
const MOST := 24                   # pairs of them on the water

var together: Together
var afloat: Array = []             # [where, which way, when]
var _nodes: Array = []             # [root, entry]
var _at := Vector3.INF
var _wait := 0.0
var _when := {}


func _ready() -> void:
	Net.ended.connect(func(_why: String) -> void:
		afloat.clear()
		_when.clear()
		_dress())


func keys(p: Player) -> String:
	if p.held_item != CoupleThings.LANTERNS or p.held != "item":
		return ""
	if not Clock.is_night():
		return "They wait for the dark"
	return "LMB  Light them and let them go" if _at.is_finite() else "Look at the water in front of you"


func hands(h: Hands, delta: float) -> bool:
	_wait -= delta
	_at = Vector3.INF
	var p := h.player
	if p.held != "item" or p.held_item != CoupleThings.LANTERNS or p.swimming or not Clock.is_night():
		return false
	var at := together.gestures.spot(p, p.eye(), p.look_basis() * Vector3.FORWARD)
	if at.is_finite() and at.distance_to(p.eye()) < REACH and absf(at.y) < 0.4 and together.world.base.is_wet(at - Vector3.UP * 0.4):
		_at = at
	if not _at.is_finite() or not Controls.tapped("reel") or _wait > 0.0 or not Save.take({CoupleThings.LANTERNS: 1}):
		return false
	_wait = 1.0
	p.swing()
	_let_go.rpc_id(1, _at, p.yaw)
	return true


@rpc("any_peer", "reliable", "call_local")
func _let_go(at: Vector3, turn: float) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = together.world.players.get(peer)
	if p == null or not at.is_finite() or not is_finite(turn) or not Clock.is_night() or p.swimming or Together.where(p).distance_to(at) > REACH + 2.0 \
			or not together.world.base.is_wet(Vector3(at.x, -0.4, at.z)) or afloat.size() >= MOST or Clock.now < float(_when.get(peer, -99.0)) + 1.5:
		_back.rpc_id(peer)
		return
	_when[peer] = Clock.now
	_set_off.rpc([Vector3(at.x, 0, at.z), wrapf(turn, -PI, PI), Clock.now], peer)


@rpc("authority", "reliable", "call_local")
func _back() -> void:
	Save.give({CoupleThings.LANTERNS: 1})
	together.noted.emit("Not just now")


func send_to(peer: int) -> void:
	for entry: Array in afloat:
		_set_off.rpc_id(peer, entry, 0)


@rpc("authority", "reliable", "call_local")
func _set_off(entry: Array, by: int) -> void:
	afloat.append(entry)
	_dress()
	var me := together.world.me
	if me == null or by == 0:
		return
	if by == me.id:
		Save.tally_up("lanterns")
	if me.global_position.distance_to(entry[0]) < 9.0:
		together.noted.emit("Make a wish")
		Sfx.play_at("ask", entry[0], -8.0, 0.7, 20.0)


## Where one of the two is: out to sea, close to each other, slowly round.
static func float_at(entry: Array, second: bool, at: float) -> Vector3:
	var age := maxf(0.0, at - float(entry[2]))
	var way := Vector3.FORWARD.rotated(Vector3.UP, float(entry[1]))
	var a := age * 0.11 + (PI if second else 0.0)
	var apart := 0.24 + 0.10 * sin(age * 0.05)
	var p: Vector3 = entry[0] + way * age * SPEED + Vector3(cos(a), 0, sin(a)) * apart
	p.y = Ocean.height(p.x, p.z) + 0.02
	return p


func _dress() -> void:
	if Net.dedicated or DisplayServer.get_name() == "headless":
		return
	for row: Array in _nodes.duplicate():
		if row[1] not in afloat:
			row[0].queue_free()
			_nodes.erase(row)
	for entry: Array in afloat:
		if _nodes.any(func(row: Array) -> bool: return row[1] == entry):
			continue
		var root := Node3D.new()
		add_child(root)
		for i in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = CoupleLooks.lantern(i == 0)
			mi.material_override = Critter.felt()
			mi.visibility_range_end = 260.0
			root.add_child(mi)
		var light := OmniLight3D.new()
		light.light_color = Color("ffc67a")
		light.omni_range = 5.5
		light.light_energy = 1.3
		light.distance_fade_enabled = true
		light.distance_fade_begin = 45.0
		light.distance_fade_length = 20.0
		root.add_child(light)
		_nodes.append([root, entry])


func _process(_delta: float) -> void:
	if afloat.is_empty():
		return
	var before := afloat.size()
	afloat = afloat.filter(func(entry: Array) -> bool: return Clock.now - float(entry[2]) < LASTS and Clock.now >= float(entry[2]) - 5.0)
	if afloat.size() != before:
		_dress()
	for row: Array in _nodes:
		var entry: Array = row[1]
		var age := Clock.now - float(entry[2])
		# Set down softly, and at the end they burn low.
		var glow := smoothstep(0.0, 0.8, age) * (1.0 - smoothstep(LASTS - 25.0, LASTS, age))
		for i in 2:
			var mi: MeshInstance3D = row[0].get_child(i)
			mi.position = float_at(entry, i == 1, Clock.now) + Vector3.UP * 0.9 * pow(1.0 - minf(1.0, age / 0.9), 2.0)
			mi.scale = Vector3.ONE * maxf(0.02, 1.25 * glow)
			mi.rotation = Vector3(0.05 * sin(Clock.now * 1.3 + i), age * 0.2, 0.05 * cos(Clock.now * 1.1 + i))
		var light: OmniLight3D = row[0].get_child(2)
		light.position = (row[0].get_child(0).position + row[0].get_child(1).position) * 0.5 + Vector3.UP * 0.35
		light.light_energy = glow * (1.2 + 0.12 * sin(Clock.now * 7.0) * sin(Clock.now * 3.1))
