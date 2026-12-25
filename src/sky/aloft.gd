class_name Aloft
extends Node3D
## What happens up in the air and on the way down: sandbags, things let down to a friend on a
## handkerchief, notes, whoever hops over the rim and floats down under a dandelion, the net on
## its long rope, and the fluff that shows how the wind blows at each height.

const FALL := 7.0                      # metres a second for a sandbag
const DRIFT := 3.4                     # for a handkerchief
const LONGEST := 9.0                   # seconds anything is under way at most
const FLOAT := 3.3                     # and somebody under a dandelion
const FLOAT_FAST := 7.5
const HIGH := 3.0                      # hopping off from lower than this needs no dandelion
const LETTER_SHOWN := 16.0
const GRIP := Vector3(-0.66, 1.36, -0.02)   # where a raised paw holds its dandelion
const TILT := 0.40
const FLUFF := 100
const FAR := 2.3                       # how much further we see from up there
const PADS := Vector3(64, 46, 64)      # how much air round the eyes is filled with it

var world: World
var _seeds := {}                       # peer -> [node, seconds under way, seconds lower down]
var _was := {}                         # peer -> the balloon they were in a moment ago
var _falls: Array[Dictionary] = []     # what's in the air right now
var _nets := {}                        # peer -> [node, how far down it is]
var _lowering := {}                    # host: giver -> who it's for, while the friend makes room
var _landing: Array[Dictionary] = []   # host: things on their way to somebody
var _back: Array = []                  # the host put us back in this basket, here
var _fluff: MultiMeshInstance3D
var _fluff_mat: ShaderMaterial
var _card: CanvasLayer
var _sheet: PanelContainer
var _card_left := 0.0
var _time := 0.0
var _to_reach: Array[Node] = []        # what still has to hear how far it's seen now

static var _made := {}


func _init() -> void:
	name = "Aloft"
	process_priority = 58                  # once the critters stand where they stand
	process_physics_priority = 6           # after Hands: on the way down the keys have a line of their own


func _ready() -> void:
	if Net.dedicated or DisplayServer.get_name() == "headless":
		return
	_fluff = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = FLUFF
	for i in FLUFF:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	_fluff.multimesh = mm
	_fluff_mat = ShaderMaterial.new()
	_fluff_mat.shader = preload("res://shaders/sky_fluff.gdshader")
	_fluff_mat.set_shader_parameter("pads", PADS)
	_fluff_mat.set_shader_parameter("low", Winds.LOW)
	_fluff_mat.set_shader_parameter("top", Winds.TOP)
	_fluff_mat.set_shader_parameter("pace", Winds.PACE)
	_fluff.material_override = _fluff_mat
	_fluff.custom_aabb = AABB(-PADS, PADS * 2.0)
	_fluff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fluff.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_fluff.hide()
	add_child(_fluff)


func reset() -> void:
	for peer: int in _seeds.keys():
		_drop_seed(peer)
	for f in _falls:
		if is_instance_valid(f.node):
			f.node.queue_free()
	_falls.clear()
	for peer: int in _nets.keys():
		_nets[peer][0].queue_free()
	_nets.clear()
	_was.clear()
	_lowering.clear()
	_landing.clear()
	_back = []
	_card_left = 0.0
	if Settings.farther > 1.0:
		Settings.farther = 1.0
		_to_reach = get_tree().get_nodes_in_group("far_off")


# ------------------------------------------------------------------ coming back into the basket

## Host: somebody who left while they were in a balloon is back.
func put_back(peer: int) -> void:
	var yard := world.shipyard
	var who := Net.name_of(peer)
	if yard.aboard(peer) != null:
		return
	for ship: Ship in yard.ships.values():
		if ship is not Balloon or not (ship as Balloon).kept.has(who):
			continue
		var place: Vector3 = (ship as Balloon).kept[who]
		var seat := 0 if place.y > 0.5 and ship.crew[0] == 0 else ship.crew.find(0, 1)
		if seat < 0:
			seat = ship.crew.find(0)
		(ship as Balloon).kept.erase(who)
		if seat < 0:
			return
		_wake_here.rpc_id(peer, ship.id, place)
		ship.crew[seat] = peer
		ship.last_rider = peer
		yard.riders[peer] = ship
		(ship as Balloon).boarded(peer)
		if seat == 0:
			yard._new_helm(ship)
		yard._publish(ship)
		return


@rpc("authority", "reliable", "call_local")
func _wake_here(ship: int, at: Vector3) -> void:
	if at.is_finite():
		_back = [ship, at, Time.get_ticks_msec()]


## Where the host says we stood, or INF.
func came_back(ship: Ship) -> Vector3:
	if _back.is_empty() or _back[0] != ship.id or Time.get_ticks_msec() - int(_back[2]) > 20000:
		return Vector3.INF
	var at: Vector3 = _back[1]
	_back = []
	return at


func send_to(peer: int) -> void:
	put_back(peer)


# ------------------------------------------------------------------ over the rim

static func where(who: Player) -> Vector3:
	return who.global_position if who.local else who.net_position


## Just outside the rim, in the direction they lean.
func out_from(who: Player) -> Vector3:
	var ship := world.shipyard.aboard(who.id)
	var ahead := Basis(Vector3.UP, who.yaw) * Vector3.FORWARD
	return ship.global_position + ahead * (BalloonModel.RIM_R + 0.30) + Vector3.UP * 0.75


## Where something dropped from there comes down.
func lands(ship: Ship, from: Vector3) -> Vector3:
	var to := from + Vector3(ship.motion.x, 0, ship.motion.z) * 0.6
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(to, to - Vector3.UP * 95.0, World.SOLID))
	to.y = maxf(Ocean.height(to.x, to.z), hit.position.y if not hit.is_empty() else -INF)
	return to


## The friend closest to there, if one is close.
func below(ship: Ship, spot: Vector3) -> Player:
	var best: Player = null
	var least := BalloonHands.UNDER
	for p: Player in world.players.values():
		var at := where(p)
		if world.shipyard.aboard(p.id) == ship or p.frozen or at.y > ship.global_position.y - 2.5 or p.swimming and at.y < -3.0:
			continue
		var off := Vector2(at.x - spot.x, at.z - spot.z).length()
		if off < least:
			least = off
			best = p
	return best


## Host: this player's balloon, if they're in one that's up, and the message is no flood.
func _up_in(peer: int, action: String, every := 0.5) -> Balloon:
	if not multiplayer.is_server() or not Net.active or world.base.power.limited(peer, action, every):
		return null
	var ship := world.shipyard.aboard(peer) as Balloon
	var p: Player = world.players.get(peer)
	if ship == null or p == null or p.frozen or ship.berth != Ship.Berth.FREE or ship.gap < 2.0 or ship.crew[0] == peer and not p.deck.up:
		return null
	return ship


func drop_bag(ship: Balloon, _from: Vector3) -> void:
	_ask_bag.rpc_id(1, ship.id)


@rpc("any_peer", "reliable", "call_local")
func _ask_bag(_ship: int) -> void:
	var peer := Net.sender()
	var ship := _up_in(peer, "sandbag", 0.35)
	if ship == null or ship.bags < 1:
		return
	ship.bags -= 1
	world.shipyard._publish(ship)
	var from := out_from(world.players[peer])
	var to := lands(ship, from)
	var friend := below(ship, to)
	_bag.rpc(ship.id, peer, from, to, clampf((from.y - to.y) / FALL, 0.3, LONGEST), friend.id if friend != null else 0)


@rpc("authority", "reliable", "call_local")
func _bag(ship_id: int, by: int, from: Vector3, to: Vector3, seconds: float, on: int) -> void:
	var ship := world.shipyard.ships.get(ship_id) as Balloon
	if ship != null:
		ship.lighter()
	if by == Net.my_id():
		Save.tally_up("sandbags")
		Sfx.play("balloon_creak", -8.0, 1.25)
	_send_off("bag", from, to, seconds, on, by)


## Starts something on its way down, for everybody to see.
func _send_off(what: String, from: Vector3, to: Vector3, seconds: float, on: int, by: int, item := "") -> void:
	if not from.is_finite() or not to.is_finite() or not is_finite(seconds):
		return
	var node := Node3D.new()
	if DisplayServer.get_name() != "headless":
		if what == "bag":
			WalnutModel.mesh(node, BalloonModel.bag_mesh())
		else:
			var cloth := WalnutModel.mesh(node, _hanky())
			cloth.position.y = 0.42
			var load_ := HandOver.pile(item, 1, 0.34) if item else _letter_model()
			node.add_child(load_)
	add_child(node)
	node.global_position = from
	_falls.append({"what": what, "node": node, "from": from, "to": to, "t": 0.0, "for": clampf(seconds, 0.2, LONGEST), "on": on, "by": by})


func _fall(delta: float) -> void:
	for f in _falls.duplicate():
		f.t += delta
		var t := clampf(float(f.t) / float(f.for), 0.0, 1.0)
		var to: Vector3 = f.to
		var friend: Player = world.players.get(f.on) if int(f.on) != 0 else null
		var hits := false
		if friend != null:
			# It finds them, as long as they don't run.
			var head := (friend.global_position if not Net.dedicated else where(friend)) + Vector3.UP * (1.75 if f.what == "bag" else 1.0)
			hits = Vector2(head.x - to.x, head.z - to.z).length() < BalloonHands.UNDER + 1.5
			if hits:
				to = head
		var from: Vector3 = f.from
		var node: Node3D = f.node
		var ease_ := t * t * 0.35 + t * 0.65 if f.what == "bag" else t
		var sway := Vector3.ZERO if f.what == "bag" else Vector3(sin(f.t * 1.9), 0, cos(f.t * 1.5)) * 0.35 * sin(t * PI)
		node.global_position = Vector3(lerpf(from.x, to.x, smoothstep(0.0, 1.0, t)), lerpf(from.y, to.y, ease_), lerpf(from.z, to.z, smoothstep(0.0, 1.0, t))) + sway
		if f.what == "bag":
			node.rotation = Vector3(f.t * 1.3, 0, sin(f.t * 5.0) * 0.4)
		else:
			node.rotation = Vector3(cos(f.t * 1.5) * 0.16, f.t * 0.5, sin(f.t * 1.9) * 0.16)
		if t < 1.0:
			continue
		_falls.erase(f)
		node.queue_free()
		_arrived(f, to, friend if hits else null)


func _arrived(f: Dictionary, at: Vector3, friend: Player) -> void:
	if f.what != "bag":
		Sfx.play_at("pickup", at, -10.0, 0.9, 20.0)
		return
	var wet := at.y < Ocean.height(at.x, at.z) + 0.1 and friend == null
	if wet:
		WaterLooks.splash(self, at, 1.6)
		Sfx.play_at("splash", at, -8.0, 1.15, 40.0)
	else:
		puff(at)
		Sfx.play_at("balloon_poof", at, -5.0, randf_range(0.92, 1.08), 34.0)
	if friend == null:
		return
	if friend.local:
		friend.shake = maxf(friend.shake, 0.55)
		friend.kick.x += 0.12
		world.together.noted.emit("%s dropped a sandbag on you" % Net.name_of(f.by))
		Save.tally_up("bagged")
	elif int(f.by) == Net.my_id():
		world.together.noted.emit("Right on %s's head" % Net.name_of(friend.id))


## A soft cloud of sand.
func puff(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cloud := CPUParticles3D.new()
	cloud.one_shot = true
	cloud.explosiveness = 1.0
	cloud.amount = 20
	cloud.lifetime = 0.85
	cloud.direction = Vector3.UP
	cloud.spread = 88.0
	cloud.gravity = Vector3(0, -1.6, 0)
	cloud.initial_velocity_min = 0.5
	cloud.initial_velocity_max = 1.7
	cloud.damping_min = 1.2
	cloud.damping_max = 2.2
	cloud.scale_amount_min = 0.6
	cloud.scale_amount_max = 1.5
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.45))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.0))
	cloud.scale_amount_curve = shrink
	if not _made.has("grain"):
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3(0.10, 0.09, 0.10), Color("eddcb4"), 5, 8)
		k.soften()
		_made["grain"] = k.commit()
	cloud.mesh = _made["grain"]
	cloud.material_override = Scenery.material()
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloud)
	cloud.global_position = at
	cloud.finished.connect(cloud.queue_free)
	cloud.restart()


# ------------------------------------------------------------------ let down to a friend

## What we hold goes down on a handkerchief. HandOver keeps the book, so it's there exactly
## once: we hold it out, the friend's game takes it, and it's theirs when it has come down.
func let_down(friend: int, item: String) -> void:
	world.together.hand_over.offer(world.me, item, 1)
	_ask_lower.rpc_id(1, friend)


@rpc("any_peer", "reliable", "call_local")
func _ask_lower(friend: int) -> void:
	var giver := Net.sender()
	var ship := _up_in(giver, "lower", 0.5)
	if ship == null or not world.players.has(friend) or not world.together.hand_over.offers.has(giver):
		return
	if below(ship, lands(ship, out_from(world.players[giver]))) != world.players[friend]:
		_not_down.rpc_id(giver, "Nobody is right below any more")
		return
	_lowering[giver] = {"to": friend, "until": _time + 5.0}
	_catch.rpc_id(friend, giver)


## The friend's game takes it for them, if there's room.
@rpc("authority", "reliable", "call_local")
func _catch(giver: int) -> void:
	var hands := world.together.hand_over
	var it: Dictionary = hands.offers.get(giver, {})
	if it.is_empty() or HandOver._room(it.item) < 1:
		_no_room.rpc_id(1, giver)
		return
	hands._wait = 0.0
	hands.take(giver)


@rpc("any_peer", "reliable", "call_local")
func _no_room(giver: int) -> void:
	if multiplayer.is_server() and _lowering.get(giver, {}).get("to", 0) == Net.sender():
		_lowering.erase(giver)
		_not_down.rpc_id(giver, "%s's pack is full" % Net.name_of(Net.sender()))


@rpc("authority", "reliable", "call_local")
func _not_down(why: String) -> void:
	world.together.hand_over.put_away()
	world.together.noted.emit(why)


## Host: HandOver asks whether these two may, from so far apart.
func lowers(giver: int, to: int) -> bool:
	var deal: Dictionary = _lowering.get(giver, {})
	return not deal.is_empty() and deal.to == to and _time < float(deal.until)


## Host: it's paid for. True when it goes down the slow way and is handed over at the bottom.
func lower(giver: int, to: int, ticket: String, item: String) -> bool:
	if not lowers(giver, to):
		return false
	_lowering.erase(giver)
	var ship := world.shipyard.aboard(giver)
	if ship == null or not world.players.has(to):
		return false
	var from := out_from(world.players[giver])
	var there := where(world.players[to])
	var seconds := clampf((from.y - there.y) / DRIFT, 0.8, LONGEST)
	_landing.append({"ticket": ticket, "left": seconds, "from": Net.name_of(giver)})
	_parcel.rpc(giver, to, from, there, seconds, item)
	return true


@rpc("authority", "reliable", "call_local")
func _parcel(giver: int, to: int, from: Vector3, there: Vector3, seconds: float, item: String) -> void:
	_send_off("thing", from, there, seconds, to, giver, item if item.length() <= 64 else "")
	if to == Net.my_id():
		world.together.noted.emit("Look up. %s lets something down to you" % Net.name_of(giver))
		Sfx.play("ask", -12.0, 1.2)


# ------------------------------------------------------------------ notes

## The little window to write in, the same as for a note on a door.
static func page(panel: Panels) -> void:
	var up: Aloft = panel.world.aloft
	var to := panel.id
	var col := UiKit.card(panel, 660)
	col.add_child(UiKit.label("A note for %s, down there" % Net.name_of(to), 28, UiKit.INK, false))
	var write := func(words: String) -> void:
		up.send_note(to, words)
		panel.close()
	panel._write_field(col, "", "Write something", LoveNotes.LONG, "Let it go", write).grab_focus.call_deferred()
	PairPage._words(col, "It comes down on a handkerchief. Esc puts it away", 18)


func send_note(to: int, words: String) -> void:
	words = LoveNotes.clean(words)
	if words.is_empty() or not Save.take({CoupleThings.NOTE: 1}):
		return
	_ask_note.rpc_id(1, to, words)


@rpc("any_peer", "reliable", "call_local")
func _ask_note(to: int, words: String) -> void:
	if not multiplayer.is_server():
		return
	var by := Net.sender()
	var ship := _up_in(by, "sky note", 0.8)
	var text := LoveNotes.clean(words)
	var friend: Player = world.players.get(to)
	if ship == null or text.is_empty() or friend == null or below(ship, lands(ship, out_from(world.players[by]))) != friend:
		_note_back.rpc_id(by)
		return
	var from := out_from(world.players[by])
	var there := where(friend)
	var seconds := clampf((from.y - there.y) / DRIFT, 0.8, LONGEST)
	_note.rpc(by, to, from, there, seconds)
	_landing.append({"note": text, "to": to, "left": seconds, "from": Net.name_of(by)})


@rpc("authority", "reliable", "call_local")
func _note(by: int, to: int, from: Vector3, there: Vector3, seconds: float) -> void:
	_send_off("note", from, there, seconds, to, by)
	if to == Net.my_id():
		world.together.noted.emit("Look up. A note from %s" % Net.name_of(by))
		Sfx.play("ask", -12.0, 1.2)


@rpc("authority", "reliable", "call_local")
func _note_back() -> void:
	Save.give({CoupleThings.NOTE: 1})
	world.together.noted.emit("Nobody is right below any more")


@rpc("authority", "reliable", "call_local")
func _read(from: String, text: String) -> void:
	text = LoveNotes.clean(text)
	world.together.notes._kept(from.left(24), text, Pairs.now())
	_show_letter(from.left(24), text)


## On a slip of paper at the side, like a note on a door.
func _show_letter(from: String, text: String) -> void:
	_card_left = LETTER_SHOWN
	if DisplayServer.get_name() == "headless":
		return
	if _card == null:
		_card = CanvasLayer.new()
		_card.layer = 8
		add_child(_card)
		_sheet = PanelContainer.new()
		_sheet.add_theme_stylebox_override("panel", UiKit.box(CoupleLooks.PAPER, UiKit.INK, 12))
		_sheet.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_sheet.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_sheet.offset_right = -24
		_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_child(_sheet)
		var col := VBoxContainer.new()
		_sheet.add_child(col)
		for size: int in [16, 20]:
			var l := UiKit.label("", size, UiKit.INK, false)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(l)
	var view := _sheet.get_viewport_rect().size
	var wide := clampf(view.x - 556.0, 210.0, 300.0)
	var lines: Array = _sheet.get_child(0).get_children()
	lines[0].text = "%s wrote" % from
	lines[1].text = text
	for l: Label in lines:
		l.custom_minimum_size = Vector2(wide - 32.0, 0)
		l.size = Vector2(wide - 32.0, 0)
	_sheet.offset_top = roundf(view.y * 0.30)
	_sheet.custom_minimum_size.x = wide
	_sheet.reset_size()
	_card.show()


# ------------------------------------------------------------------ hopping off

## Our own way down, called while we fall. Slowly, and you steer a little.
func float_down(who: Player, delta: float) -> void:
	if not _seeds.has(who.id):
		return
	var most := FLOAT_FAST if Controls.held("down") and not Controls.menu_open else FLOAT
	who.velocity.y = maxf(who.velocity.y, move_toward(who.velocity.y, -most, delta * 40.0)) if who.velocity.y < -most else who.velocity.y
	var flat := Vector2(who.velocity.x, who.velocity.z).limit_length(3.2)
	who.velocity.x = flat.x
	who.velocity.z = flat.y


## Everybody else sees it by themselves: somebody was in a balloon, isn't any more, and it's a long way down.
func _watch_hops(delta: float) -> void:
	for p: Player in world.players.values():
		var ship := p.boat() if p.local else world.shipyard.aboard(p.id)
		var before: Balloon = _was.get(p.id) if is_instance_valid(_was.get(p.id)) else null
		if ship is Balloon:
			_was[p.id] = ship
			if _seeds.has(p.id):
				_drop_seed(p.id)
			continue
		if before != null:
			_was.erase(p.id)
			if ship == null and not p.frozen and _over_ground(where(p)) > HIGH and where(p).distance_to(before.global_position) < 12.0:
				_take_seed(p)
		if not _seeds.has(p.id):
			continue
		_seeds[p.id][1] += delta
		if p.local:
			if _seeds[p.id][1] < 0.25:
				continue                         # our feet still think they're on something
			if p.swimming or p.is_on_floor() or p.climbing or p.frozen or p.riding != null or ship != null:
				_drop_seed(p.id)
			else:
				p.hands.keys = "WASD  Drift    Ctrl  Faster down"
			continue
		var seed_: Array = _seeds[p.id]
		seed_[2] = seed_[2] + delta if _over_ground(where(p)) < 0.45 or p.swimming else 0.0
		if seed_[2] > 0.15 or seed_[1] > 40.0 or ship != null:
			_drop_seed(p.id)


func _over_ground(at: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at - Vector3.UP * 90.0, World.SOLID))
	return at.y - maxf(Ocean.height(at.x, at.z), hit.position.y if not hit.is_empty() else -INF)


func _take_seed(p: Player) -> void:
	var node := Node3D.new()
	if DisplayServer.get_name() != "headless":
		var puff_ := WalnutModel.mesh(node, dandelion())
		puff_.name = "Puff"
	add_child(node)
	node.scale = Vector3.ONE * 0.2
	_seeds[p.id] = [node, 0.0, 0.0]
	if p.local:
		Save.tally_up("dandelions")
		Sfx.play("kite_up", -9.0, 1.2)
	else:
		Sfx.play_at("kite_up", p.global_position, -10.0, 1.2, 30.0)


## It lets go of the paw and drifts off.
func _drop_seed(peer: int) -> void:
	var node: Node3D = _seeds[peer][0]
	_seeds.erase(peer)
	var p: Player = world.players.get(peer)
	if p != null and is_instance_valid(p) and p._critter != null:
		Gestures.apply(p._critter, Gestures.REST)
		if p._shadow != null:
			Gestures.apply(p._shadow, Gestures.REST)
	if not is_instance_valid(node):
		return
	if DisplayServer.get_name() == "headless":
		node.queue_free()
		return
	var off := create_tween()
	off.set_parallel()
	off.tween_property(node, "global_position", node.global_position + Vector3(1.6, 2.6, -1.1), 1.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	off.tween_property(node, "rotation:y", node.rotation.y + 2.0, 1.8)
	off.tween_property(node, "scale", Vector3.ONE * 0.05, 1.8).set_ease(Tween.EASE_IN)
	off.chain().tween_callback(node.queue_free)


func _pose_seeds(delta: float) -> void:
	for peer: int in _seeds:
		var p: Player = world.players.get(peer)
		var node: Node3D = _seeds[peer][0]
		if p == null or not is_instance_valid(node):
			continue
		var at := p.get_global_transform_interpolated().origin if p.local else p.global_position
		var ahead := Basis(Vector3.UP, p.yaw)
		var t: float = _seeds[peer][1]
		# In front of our own eyes, or in the paw somebody holds up beside their head.
		var swing := Basis.from_euler(Vector3(sin(t * 1.4) * 0.07, sin(t * 0.7) * 0.2, cos(t * 1.1) * 0.07))
		node.global_basis = ahead * swing * (Basis.IDENTITY if p.local else Basis(Vector3.BACK, -TILT)) * Basis.from_scale(node.scale)
		node.global_position = at + ahead * (Vector3(0.16, 1.42, -0.36) if p.local else GRIP)
		node.scale = Vector3.ONE * lerpf(node.scale.x, 1.0, 1.0 - exp(-7.0 * delta))
		hold_up(p._critter)
		if p._shadow != null:
			hold_up(p._shadow)


## One paw up beside the head, round the stem.
static func hold_up(c: Critter) -> void:
	c.sure_paws()
	c.be_still(0.5)
	Gestures.apply(c, [Vector3(-0.10, -2.55, 1.05), Vector3(0.0, 0.0, 0.0), 0.0, 0.0, -0.06])


## Our own paws: one on the handle of the burner, both on the stem of a dandelion.
func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	if _seeds.has(who.id):
		for i in 2:
			want[i] = Vector3(-0.02 if i == 0 else 0.20, -0.05 - 0.12 * i, -0.55)
			sure[i] = true
		return
	var ship := who.boat() as Balloon
	if ship == null or who.deck.up or ship.berth == Ship.Berth.BUILDING or ship.crew[0] != who.id:
		return
	var grip := who.camera.global_transform.affine_inverse() * (ship.drawn() * BalloonModel.HANDLE)
	if grip.z < -0.12 and grip.length() < 1.0:
		want[1] = grip
		sure[1] = true


# ------------------------------------------------------------------ the net on its rope

## With a fish on, a net hangs from the rim down to the water, so it's plain how it comes up.
func _let_nets_down(delta: float) -> void:
	for p: Player in world.players.values():
		var ship := world.shipyard.aboard(p.id) as Balloon
		var out := ship != null and p.line == Player.Line.FIGHT
		if not out and not _nets.has(p.id):
			continue
		if not _nets.has(p.id):
			var node := Node3D.new()
			WalnutModel.mesh(node, _net_model())
			var rope := WalnutModel.mesh(node, _net_rope())
			rope.name = "Rope"
			add_child(node)
			_nets[p.id] = [node, 0.0]
		var it: Array = _nets[p.id]
		it[1] = move_toward(it[1], 1.0 if out else 0.0, delta * (0.55 if out else 0.9))
		if ship == null or it[1] <= 0.0 and not out:
			it[0].queue_free()
			_nets.erase(p.id)
			continue
		var ahead := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
		var top := ship.drawn() * (ship.global_basis.inverse() * ahead * (BalloonModel.RIM_R + 0.10) + Vector3.UP * BalloonModel.RIM_Y)
		var low := Ocean.height(top.x, top.z) - 0.10
		var long := maxf(0.4, (top.y - low) * smoothstep(0.0, 1.0, it[1]))
		it[0].global_position = top - Vector3.UP * long
		it[0].rotation.y = sin(Clock.now * 0.6) * 0.5
		(it[0].get_node("Rope") as Node3D).scale.y = long


static func _net_model() -> ArrayMesh:
	return WalnutModel._make("sky_net", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.ring(Vector3.ZERO, Vector2(0.52, 0.52), 0.032, BalloonModel.REED)
		for i in 3:
			var a := TAU * i / 3.0
			s.limb(Vector3(cos(a) * 0.52, 0, sin(a) * 0.52), Vector3(0, 0.62, 0), 0.012, 0.012, BalloonModel.ROPE, false, 6)
		s.ball(Vector3(0, 0.62, 0), Vector3.ONE * 0.04, BalloonModel.ROPE, Basis.IDENTITY, 6)
		for r in 4:
			var t := (r + 1) / 5.0
			s.ring(Vector3(0, -0.46 * sin(t * PI / 2), 0), Vector2.ONE * 0.52 * cos(t * PI / 2), 0.008, BalloonModel.ROPE)
		for i in 10:
			var a := TAU * i / 10.0
			var last := Vector3(cos(a) * 0.52, 0, sin(a) * 0.52)
			for r in 5:
				var t := (r + 1) / 5.0
				var next := Vector3(cos(a) * 0.52 * cos(t * PI / 2), -0.46 * sin(t * PI / 2), sin(a) * 0.52 * cos(t * PI / 2))
				s.limb(last, next, 0.007, 0.007, BalloonModel.ROPE, false, 4)
				last = next
		DeepLooks.join(k, s))


## One metre of rope over the knot, stretched to where it hangs from.
static func _net_rope() -> ArrayMesh:
	return WalnutModel._make("sky_net_rope", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0.0, 0), Vector3(0, 1, 0), 0.014, 0.014, 6, BalloonModel.ROPE, false))


# ------------------------------------------------------------------ shapes

## A dandelion seed as big as an umbrella. The paws hold it at the origin.
static func dandelion() -> ArrayMesh:
	return WalnutModel._make("dandelion", func(k: MeshKit) -> void:
		var s := Soft.new()
		var top := Vector3(0, 1.10, 0)
		s.chain([Vector3(0, -0.40, 0), Vector3(0.012, 0.2, 0), Vector3(-0.008, 0.7, 0), top], [0.016, 0.016, 0.014, 0.020], func(_i: int) -> Color: return Color("c9b48a"))
		s.drop(Vector3(0, -0.30, 0), Vector3(0, -0.66, 0), 0.058, 0.058, Color("a5794b"), true)
		s.ball(top, Vector3(0.05, 0.04, 0.05), Color("e6d6ae"), Basis.IDENTITY, 7)
		for ring in 4:
			var many: int = [5, 11, 16, 20][ring]
			var up: float = [1.28, 0.88, 0.48, 0.12][ring]
			for i in many:
				var a := TAU * (i + 0.5 * ring) / many
				var d := Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up))
				var tip := top + d * (0.80 + 0.03 * (i % 2))
				s.limb(top, tip, 0.008, 0.006, Color("f4ead0"), false, 5)
				s.ball(tip, Vector3(0.115, 0.050, 0.115), Color("fffcf3") if (i + ring) % 2 else Color("faf0d8"), Basis(Quaternion(Vector3.UP, d)), 6)
				for j in 5:
					var b := TAU * j / 5.0 + i
					var side := (d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)).normalized().rotated(d, b)
					s.drop(tip, tip + side * 0.165 + d * 0.045, 0.034, 0.016, Color("fffaf0"), false, d)
		DeepLooks.join(k, s))


## A small square of cloth that has caught the air, on four strings.
static func _hanky() -> ArrayMesh:
	return WalnutModel._make("sky_hanky", func(k: MeshKit) -> void:
		var s := Soft.new()
		var rows: Array = []
		for i in 9:
			var row: Array[Vector3] = []
			for j in 9:
				var x := i / 4.0 - 1.0
				var z := j / 4.0 - 1.0
				row.append(Vector3(x * 0.36, 0.19 * (1.0 - 0.5 * (x * x + z * z)) - 0.05 * absf(x * z), z * 0.36))
			rows.append(row)
		s.sheet(rows, func(i: int, j: int) -> Color: return Color("e8806e") if i in [0, 7] or j in [0, 7] else (Color("fbf3df") if (i + j) % 2 else Color("f4d27a")), Vector3(0, -0.6, 0), false, true)
		for x: float in [-1, 1]:
			for z: float in [-1, 1]:
				s.limb(Vector3(x * 0.355, -0.045, z * 0.355), Vector3(0, -0.40, 0), 0.006, 0.006, BalloonModel.ROPE, false, 5)
		DeepLooks.join(k, s))


## A note rolled up, with a ribbon round it.
static func _letter_model() -> Node3D:
	var root := Node3D.new()
	WalnutModel.mesh(root, WalnutModel._make("sky_letter", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.limb(Vector3(-0.17, 0, 0), Vector3(0.17, 0, 0), 0.062, 0.062, Color("fbf3df"), false, 14)
		for x: float in [-0.17, 0.17]:
			s.ring(Vector3(x, 0, 0), Vector2(0.050, 0.050), 0.013, Color("efe0bd"), Basis(Vector3.BACK, PI / 2))
			s.ring(Vector3(x, 0, 0), Vector2(0.024, 0.024), 0.011, Color("e2cf9f"), Basis(Vector3.BACK, PI / 2))
			s.ball(Vector3(x * 0.97, 0, 0), Vector3(0.006, 0.055, 0.055), Color("f3e6c6"), Basis.IDENTITY, 7)
		s.ring(Vector3.ZERO, Vector2(0.066, 0.066), 0.016, Color("d9705f"), Basis(Vector3.BACK, PI / 2))
		s.bow(Vector3(0, 0.055, -0.055), 0.055, Color("d9705f"))
		DeepLooks.join(k, s)))
	return root


# ------------------------------------------------------------------ the compass

## At the burner the compass says how high to go for each way, and which way it takes us now.
func compass(g: Gauges, at: Vector2, half: float, me: Player) -> void:
	var ship := me.boat() as Balloon
	if ship == null or ship.berth != Ship.Berth.FREE:
		return
	if not me.deck.up:
		for i in 6:
			var high := Winds.LOW + Winds.STEP * i
			var off := wrapf(me.yaw + Winds.way(high), -PI, PI)
			if absf(off) < 1.1:
				g._text(at + Vector2(off / 1.1 * half - 40, 44), "%d m" % high, 17, Color(Color("bfe6ff"), 1.0 - absf(off) / 1.35), HORIZONTAL_ALIGNMENT_CENTER, 80)
		if ship.windy() > 0.15 and not Balloon.wet():
			var now := wrapf(me.yaw + Winds.way(ship.global_position.y), -PI, PI)
			var x := clampf(now / 1.1, -1.08, 1.08) * half
			var tip := at + Vector2(x, 50)
			g.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -3), tip + Vector2(11, 15), tip + Vector2(-11, 15)]), UiKit.INK)
			g.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 2), tip + Vector2(7, 13), tip + Vector2(-7, 13)]), UiKit.CORAL)
	g._text(at + Vector2(-100, 82), "%d m up" % roundi(ship.gap), 20, UiKit.FOAM, HORIZONTAL_ALIGNMENT_CENTER, 200)


# ------------------------------------------------------------------ every step

func _physics_process(delta: float) -> void:
	if not Net.active:
		return
	_time += delta
	_watch_hops(delta)
	if _falls:
		_fall(delta)
	if _landing.is_empty() or not multiplayer.is_server():
		return
	for it in _landing.duplicate():
		it.left -= delta
		if it.left > 0.0:
			continue
		_landing.erase(it)
		if it.has("note"):
			if Net.roster.has(it.to):
				_read.rpc_id(it.to, it.from, it.note)
		else:
			world.together.hand_over.land(it.ticket, it.from)


func _process(delta: float) -> void:
	if _card != null and _card.visible:
		_card_left -= delta
		if _card_left <= 0.0 or not Net.active or Controls.clean:
			_card.hide()
	if not Net.active or Net.dedicated:
		if _fluff != null:
			_fluff.visible = false
		return
	_pose_seeds(delta)
	if DisplayServer.get_name() == "headless":
		return
	_let_nets_down(delta)
	_blow_fluff()
	_look_far()


## Up there trees and houses far off come into view, a few hundred a frame so nothing stutters.
func _look_far() -> void:
	var me := world.me
	var ship := me.boat() as Balloon if me != null else null
	var high := ship != null and ship.berth == Ship.Berth.FREE and (ship.gap > 12.0 or Settings.farther > 1.0 and ship.gap > 7.0) \
			or me != null and (_seeds.has(me.id) and Settings.farther > 1.0 or world.stars.looking())
	var want := FAR if high else 1.0
	if want != Settings.farther:
		Settings.farther = want
		me.camera.far = Ocean.FAR if high else 900.0
		_to_reach = get_tree().get_nodes_in_group("far_off")
	for i in mini(300, _to_reach.size()):
		var node: Variant = _to_reach.pop_back()
		if is_instance_valid(node):
			Settings._reach(node)


## Dandelion seeds all round us, each riding the wind of its own height.
func _blow_fluff() -> void:
	var cam := get_viewport().get_camera_3d()
	var me := world.me
	var ship := me.boat() as Balloon if me != null else null
	var part := fposmod(Clock.now / Clock.DAY, 1.0)
	# The winds turn at sunrise. Until they have, there's no fluff to turn with them.
	var much := smoothstep(0.03, 0.05, part) * (1.0 - smoothstep(0.985, 1.0, part))
	_fluff.visible = cam != null and ship != null and ship.berth == Ship.Berth.FREE and ship.gap > 1.0 and much > 0.01 and Settings.now.wildlife
	if not _fluff.visible:
		return
	_fluff.global_position = cam.global_position
	_fluff_mat.set_shader_parameter("eyes", cam.global_position)
	_fluff_mat.set_shader_parameter("since", fposmod(Clock.now, Clock.DAY))
	_fluff_mat.set_shader_parameter("start", Winds.start())
	_fluff_mat.set_shader_parameter("much", much * (1.0 - 0.8 * float(Balloon.wet())))
