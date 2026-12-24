class_name Goal
extends Node3D
## What it's all for: find the four lens pieces and light the lighthouse again.

signal found(piece: int, who: String)
signal lit(who: String)

const REACH := 3.2 + 1.6          # lens_near's reach, and room for the eye and a slow update
const LIGHT_REACH := 40.0         # anywhere around the lighthouse, the window stays open a while

var world: World
var have: Array = [false, false, false, false]
var burning := false
var _nodes: Array[Node3D] = []


## A piece of the lens, in the sea and as a little picture.
static func lens_mesh() -> Mesh:
	var kit := MeshKit.new()
	kit.blob(Vector3.ZERO, Vector3(0.5, 0.75, 0.22), MeshKit.glow(Color("fff0b8"), 0.8), 4, 6)
	kit.blob(Vector3(0.1, 0.1, 0.1), Vector3(0.3, 0.45, 0.2), MeshKit.glow(Color("ffffff"), 1.0), 4, 5)
	return kit.commit()


func _ready() -> void:
	var mesh := lens_mesh()
	for l: Dictionary in SeaMap.LENS:
		var at: Vector2 = l.at
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = Scenery.material()
		node.position = Vector3(at.x, world.terrain.height(at.x, at.y) + 1.6, at.y)
		add_child(node)
		var light := OmniLight3D.new()
		light.light_color = Color("fff0b8")
		light.omni_range = 14.0
		light.light_energy = 2.5
		node.add_child(light)
		_nodes.append(node)


func _process(delta: float) -> void:
	for n in _nodes:
		n.rotate_y(delta * 0.8)


func count() -> int:
	return have.count(true)


func lens_near(at: Vector3) -> int:
	for i in _nodes.size():
		if not have[i] and _nodes[i].position.distance_to(at) < REACH - 1.6:
			return i
	return -1


## The next piece nobody has found yet, or -1.
func next_piece() -> int:
	return have.find(false) if not burning else -1


## A ring on the map round the next piece, so the hint has somewhere to start.
func draw_on(chart: Control) -> void:
	var i := next_piece()
	if i < 0 or i >= SeaMap.LENS.size():
		return
	var at: Vector2 = (SeaMap.LENS[i].at + Vector2.ONE * 500.0) / 1000.0 * chart.size
	var ring := 40.0 / 1000.0 * chart.size.x          # about 40 m round the spot
	var turn := fposmod(Clock.now * 0.2, TAU / 12.0)
	for k in 12:
		var a := TAU * k / 12.0 + turn
		chart.draw_arc(at, ring, a, a + TAU / 24.0, 4, UiKit.INK, 5.0, true)
		chart.draw_arc(at, ring, a, a + TAU / 24.0, 4, Color("fff0b8"), 2.5, true)
	chart.draw_circle(at, 3.5, UiKit.INK)
	chart.draw_circle(at, 2.0, Color("fff0b8"))
	var words := "Lens piece %d" % (i + 1)
	var font := UiKit.FONT
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var end := Vector2(clampf(at.x - width * 0.5, 2.0, chart.size.x - width - 2.0), at.y + ring + 15.0)
	chart.draw_string_outline(font, end, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, UiKit.INK)
	chart.draw_string(font, end, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("fff0b8"))


## Beside the map: how many pieces are back and where the next one went.
func map_note(side: Control) -> void:
	side.add_child(UiKit.label("Lens pieces %d/4" % count(), 22, UiKit.INK, false))
	var i := next_piece()
	if i < 0 or i >= SeaMap.LENS.size():
		return
	var at: Vector2 = SeaMap.LENS[i].at
	var hint := UiKit.label("Next: %s, about %d m down" % [String(SeaMap.LENS[i].hint).to_lower(), roundi(-world.terrain.height(at.x, at.y) / 10.0) * 10], 18, UiKit.INK.lightened(0.15), false)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 250
	side.add_child(hint)
	var way := UiKit.label(DepthWords.way_there(world, i), 18, UiKit.SEA.darkened(0.4), false)
	way.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	way.custom_minimum_size.x = 250
	side.add_child(way)


func reset() -> void:
	_apply([false, false, false, false], false)


func load_state(state: Dictionary) -> void:
	_apply(state.get("have", have), state.get("burning", false))


func save_state() -> Dictionary:
	return {"have": have.duplicate(), "burning": burning}


func send_to(peer: int) -> void:
	_set_state.rpc_id(peer, have, burning)


func _apply(pieces: Array, on: bool) -> void:
	have = pieces.duplicate()
	if on != burning:
		Save.changed.emit.call_deferred()        # fish are worth more while it burns, see ShopDay
	burning = on
	for i in _nodes.size():
		_nodes[i].visible = not have[i]
	world.scenery.beam.visible = on


@rpc("authority", "reliable", "call_local")
func _set_state(pieces: Array, on: bool) -> void:
	_apply(pieces, on)


@rpc("authority", "reliable", "call_local")
func _tell_found(i: int, peer: int) -> void:
	if world.me != null:
		Save.tally_most("lens", count())
	found.emit(i, Net.name_of(peer))


@rpc("authority", "reliable", "call_local")
func _tell_lit(peer: int) -> void:
	lit.emit(Net.name_of(peer))


## Where the host last knew that player to be, or INF.
func _sender_eye() -> Vector3:
	var p: Player = world.players.get(Net.sender())
	if p == null:
		return Vector3.INF
	return (p.global_position if p.local else p.net_position) + Vector3.UP * Player.EYE


@rpc("any_peer", "reliable", "call_local")
func request_lens(i: int) -> void:
	if not multiplayer.is_server() or i < 0 or i >= have.size() or i >= _nodes.size() or have[i]:
		return
	if _sender_eye().distance_to(_nodes[i].position) > REACH:
		return
	have[i] = true
	world.deeds.acted(Net.sender())
	_set_state.rpc(have, burning)
	_tell_found.rpc(i, Net.sender())


@rpc("any_peer", "reliable", "call_local")
func request_light() -> void:
	var door := world.scenery.light_door
	if multiplayer.is_server() and count() == 4 and not burning and _sender_eye().distance_to(door) < LIGHT_REACH:
		_set_state.rpc(have, true)
		_tell_lit.rpc(Net.sender())
