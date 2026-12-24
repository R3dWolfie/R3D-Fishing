class_name Stones
extends Node3D
## Skipping stones. Hold one by the water, draw back with the left mouse and let go when the ring is
## full: the flatter you look over the water and the better the moment, the more hops. The host
## counts them, everybody close by sees and hears them. The best throw of the day is painted on
## the round stone at the edge of the home beach until the next morning.

const MOST := 15
const NEAR := 9.0                     # the first touch is at most this far out
const FULL := 0.95                    # seconds until the ring is full; then it runs back
const EVERY := 0.55                   # seconds between two throws
const RINGS := 60
const SEEN := 60.0
const BACK := 1.5                     # seconds the round friend takes to throw it back
const TELL := 26.0
const BIG := 2.0                      # how much bigger one is drawn in the air
const HOPS := ["", "One hop", "Two hops", "Three hops", "Four hops", "Five hops", "Six hops", "Seven hops", "Eight hops", "Nine hops", "Ten hops",
	"Eleven hops", "Twelve hops", "Thirteen hops", "Fourteen hops", "Fifteen hops"]
const LADDER := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28, 31, 33]       # every hop a step higher
enum End { SINKS, FISH, FRIEND }

var play: Play
var stone := DayStone.new()
var best := {}                        # {day, hops, name} of today
var _draw := -1.0                     # how long we have drawn back, or -1
var _wait := 0.0
var _ring := HoldRing.new()
var _throws: Array = []               # [who, points, times, hops, end, began, node, how many we have heard]
var _rings := MultiMeshInstance3D.new()
var _ring_next := 0
var _when := {}
var _swing := {}                      # peer -> when they threw
var _nodes := {}                      # what jumps or throws back: throw -> node
var _in_paw: MeshInstance3D           # drawn back, in our own view
var _aside := false                # something within reach that a click is for
var _by_water := false                # there is water where we look, so it is a stone to throw


func _ready() -> void:
	name = "Stones"
	stone.stones = self
	add_child(stone)
	Net.ended.connect(func(_why: String) -> void: _clear())
	if Net.dedicated:
		return
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_ring.hide()
	layer.add_child(_ring)
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = RINGS
	for i in RINGS:
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -50, 0)))
		many.set_instance_custom_data(i, Color(-100.0, 0, 0, 0))
	_rings.multimesh = many
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/play_ring.gdshader")
	paint.render_priority = 2                 # after the sea
	_rings.material_override = paint
	_rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rings.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 600, 8000))
	add_child(_rings)


func _clear() -> void:
	_draw = -1.0
	_ring.show_value(-1.0)
	for row: Array in _throws:
		if is_instance_valid(row[6]):
			row[6].queue_free()
	_throws.clear()
	for node: Variant in _nodes.values():
		if is_instance_valid(node):
			node.queue_free()
	_nodes.clear()
	_swing.clear()


func reset() -> void:
	_clear()
	best = {}
	stone.write()


func save_state() -> Dictionary:
	return best.duplicate()


func load_state(data: Variant) -> void:
	best = {}
	if data is Dictionary and data.get("day") is int and data.get("hops") is int and data.get("name") is String:
		best = {"day": data.day, "hops": clampi(data.hops, 1, MOST), "name": str(data.name).left(16)}
	stone.write()


func send_to(peer: int) -> void:
	_best_is.rpc_id(peer, best)


## The best of today, or {}.
func today() -> Dictionary:
	return best if int(best.get("day", 0)) == Clock.day() else {}


# ------------------------------------------------------------------ our own paws

static func holds(p: Player) -> bool:
	return p.held == "item" and p.held_item == PlayThings.PEBBLE


func _can(p: Player) -> bool:
	return holds(p) and not p.swimming and not p.asleep and not p.frozen and p.riding == null and not play.busy(p) and Save.count(PlayThings.PEBBLE) > 0 \
		and (p.boat() == null or p.deck.up or not p.boat().has_room() and p.boat().has_deck() and p.boat().crew[0] != p.id)


## Where a stone thrown along our look first touches the water, or INF.
func _touch(p: Player) -> Vector3:
	var eye := p.eye()
	var look := p.look_basis() * Vector3.FORWARD
	return first_touch(eye, look)


func first_touch(eye: Vector3, look: Vector3) -> Vector3:
	var flat := Vector3(look.x, 0, look.z).normalized()
	if eye.y < 0.15 or eye.y > 12.0 or look.y > 0.12:
		return Vector3.INF
	# However flat you look, it comes down somewhere in front of you.
	var far := minf(NEAR, eye.y / maxf(0.02, -look.y))
	far = clampf(far, 1.6, NEAR)
	var at := eye + flat * far
	at.y = 0.0
	if not play.world.base.is_wet(Vector3(at.x, -0.35, at.z)) or play.world.terrain.height(at.x, at.z) > -0.12:
		# Standing back from the edge: a little further, if there's water.
		for more: float in [NEAR * 0.75, NEAR]:
			var on := eye + flat * more
			if more > far and play.world.terrain.height(on.x, on.z) < -0.12 and play.world.base.is_wet(Vector3(on.x, -0.35, on.z)):
				return Vector3(on.x, 0, on.z)
		return Vector3.INF
	return at


func keys(p: Player) -> String:
	if _draw >= 0.0:
		return "Let go when the ring is full" if not Settings.now.reel_tap else "LMB  Throw when the ring is full"
	_by_water = _can(p) and not _aside and _touch(p).is_finite()
	return "Hold LMB  Skip it over the water" if _by_water else ""


## 0 at the start, 1 when the ring is full, and back again.
static func moment(drawn: float) -> float:
	var t := fposmod(drawn / FULL, 2.0)
	return t if t <= 1.0 else 2.0 - t


func hands(h: Hands, delta: float) -> bool:
	var p := h.player
	_wait -= delta
	if _draw < 0.0 and stone.look(h):
		return true
	if not _can(p):
		_draw = -1.0
		return false
	# A chest on the pier wants its sign. The click is for what's within reach before it's for the water.
	var near: Base.Piece = h.aimed_piece() if _draw < 0.0 else null
	_aside = near != null and Pieces.LIST[near.kind].slot == "free"
	if _aside:
		return false
	var there := _touch(p)
	if _draw < 0.0:
		if there.is_finite() and Controls.tapped("reel") and _wait <= 0.0:
			_draw = 0.0
			return true
		return false
	_draw += delta
	h.keys = keys(p)
	var go := Controls.tapped("reel") if Settings.now.reel_tap else not Controls.held("reel")
	if Controls.tapped("take_down"):
		_draw = -1.0
	elif go:
		var timing := moment(_draw)
		_draw = -1.0
		_wait = EVERY
		if there.is_finite() and Save.take({PlayThings.PEBBLE: 1}):
			p.swing()
			Sfx.play("cast", -12.0, 1.35)
			_ask_throw.rpc_id(1, p.eye(), p.yaw, p.pitch, timing)
	return true


# ------------------------------------------------------------------ the host

## How many hops a throw makes. timing: 1 at the full ring. pitch: how far down you look.
## luck: 0 to 1. A child gets three, and twelve is a day to remember.
static func hops_for(timing: float, pitch: float, high: float, luck: float) -> int:
	var flat := 1.0 - smoothstep(0.16, 0.85, absf(pitch + 0.09))
	var close := 1.0 - 0.16 * smoothstep(1.6, 3.4, high)             # from up on a pier it comes in steeper
	var skill := pow(clampf(timing, 0.0, 1.0), 2.4) * (0.12 + 0.88 * flat) * close
	luck = clampf(luck, 0.0, 1.0)
	return clampi(1 + floori(6.2 * skill + 2.6 * luck * (0.35 + 0.65 * skill) + 3.4 * pow(luck, 5.0) * skill * skill + 0.2), 1, MOST)


@rpc("any_peer", "reliable", "call_local")
func _ask_throw(eye: Vector3, yaw: float, pitch: float, timing: float) -> void:
	if not multiplayer.is_server() or not Net.active:
		return
	var peer := Net.sender()
	var p: Player = play.world.players.get(peer)
	if p == null or not eye.is_finite() or not is_finite(yaw) or not is_finite(pitch) or not is_finite(timing) or p.asleep or p.frozen or p.swimming \
			or eye.distance_to(Together.where(p) + Vector3.UP * Player.EYE) > 2.5 or _late(peer):
		_keep_it.rpc_id(peer)
		return
	_when[peer] = Clock.now
	var points := throw(eye, wrapf(yaw, -PI, PI), clampf(pitch, -1.5, 0.2), clampf(timing, 0.0, 1.0), randf(), Pets.owner_token(peer).hash())
	if points.is_empty():
		_keep_it.rpc_id(peer)
		return
	var n := points.size() - 1
	var end := End.SINKS
	if n >= 3 and play.world.terrain.height(points[-1].x, points[-1].z) < -1.2:
		var chance := randf()
		end = End.FRIEND if chance < 0.045 else (End.FISH if chance < 0.24 else End.SINKS)
	_thrown.rpc(peer, points, end, Clock.now)
	play.world.little.skipped(points, peer)
	if n > int(today().get("hops", 0)):
		_best_is.rpc({"day": Clock.day(), "hops": n, "name": Net.name_of(peer).left(16)})


func _late(peer: int) -> bool:
	var last := float(_when.get(peer, -99.0))
	return Clock.now < last + EVERY * 0.8 and Clock.now >= last


## The places it touches the water, the last one where it goes under. The paw first.
func throw(eye: Vector3, yaw: float, pitch: float, timing: float, luck: float, seed_: int) -> PackedVector3Array:
	var look := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
	var at := first_touch(eye, look)
	var out := PackedVector3Array()
	if not at.is_finite():
		return out
	var n := hops_for(timing, pitch, eye.y - Player.EYE, luck)
	out.append(eye + Basis(Vector3.UP, yaw) * Vector3(0.35, -0.45, -0.4))
	var way := Vector3(look.x, 0, look.z).normalized()
	var bend := (fposmod(seed_ * 0.618 + Clock.now * 0.37, 1.0) - 0.5) * 0.10
	var step := 2.7
	var space := get_world_3d().direct_space_state
	for i in n:
		out.append(at)
		way = way.rotated(Vector3.UP, bend)
		var next := at + way * step
		step = maxf(0.45, step * 0.875)
		# It stops where there's no more water, and in front of a post or a ship.
		if play.world.terrain.height(next.x, next.z) > -0.1 or not play.world.base.is_wet(Vector3(next.x, -0.35, next.z)):
			break
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.25, next + Vector3.UP * 0.25, World.SOLID)).is_empty():
			break
		at = next
	return out


@rpc("authority", "reliable", "call_local")
func _keep_it() -> void:
	Save.give({PlayThings.PEBBLE: 1})


@rpc("authority", "reliable", "call_local")
func _best_is(row: Dictionary) -> void:
	var before: int = today().get("hops", 0)
	best = row
	stone.write()
	if not Net.dedicated and int(row.get("hops", 0)) >= 5 and before > 0 and int(row.get("day", 0)) == Clock.day():
		play.world.together.told.emit("Best stone today: %s, %s" % [row.name, HOPS[clampi(row.hops, 1, MOST)].to_lower()])


# ------------------------------------------------------------------ everybody sees

@rpc("authority", "reliable", "call_local")
func _thrown(peer: int, points: PackedVector3Array, end: int, began: float) -> void:
	if points.size() < 2 or points.size() > MOST + 1:
		return
	_swing[peer] = Clock.now
	if peer == Net.my_id():
		Save.tally_up("skipped")
		Save.tally_most("hops", points.size() - 1)
	show_throw(peer, points, end, began)


## Draws it. For the ones who live here nobody has to be asked.
func show_throw(who: int, points: PackedVector3Array, end: int, began: float) -> void:
	var me := play.world.me
	if Net.dedicated or me == null or me.global_position.distance_to(points[0]) > SEEN:
		return
	# The first flight is quick, then every hop is a little shorter than the one before.
	var times := PackedFloat32Array([0.0])
	for i in range(1, points.size()):
		times.append(times[-1] + (clampf(points[0].distance_to(points[1]) / 13.0, 0.22, 0.7) if i == 1 else maxf(0.13, 0.36 * pow(0.92, i - 2))))
	var node := MeshInstance3D.new()
	node.mesh = StoneLooks.pebble()
	node.material_override = Critter.felt()
	node.scale = Vector3.ONE * BIG           # or nobody would see it from the pier
	add_child(node)
	_throws.append([who, points, times, points.size() - 1, end, began, node, 0])


func pose(_delta: float) -> void:
	stone.pose()
	_ring.show_value(moment(_draw) if _draw >= 0.0 else -1.0)
	if _draw >= 0.0:
		_ring.position = Vector2.ZERO
		_ring.size = _ring.get_viewport_rect().size
	_own_stone()
	for row: Array in _throws.duplicate():
		var points: PackedVector3Array = row[1]
		var times: PackedFloat32Array = row[2]
		var t: float = Clock.now - float(row[5])
		var node: MeshInstance3D = row[6]
		while row[7] < row[3] and t >= times[row[7] + 1]:
			row[7] += 1
			_hop(row, row[7])
		var after := t - times[-1]
		if after >= 0.0:
			node.visible = after < 0.35
			var last := points[-1]
			node.global_position = Vector3(last.x, Ocean.height(last.x, last.z) - after * 1.4, last.z)
			if not _after(row, after):
				node.queue_free()
				_throws.erase(row)
			continue
		var i := 1
		while i < times.size() - 1 and t > times[i]:
			i += 1
		var part := clampf(inverse_lerp(times[i - 1], times[i], t), 0.0, 1.0)
		var a := points[i - 1]
		var b := points[i]
		var at := a.lerp(b, part)
		var low := lerpf(a.y if i == 1 else Ocean.height(a.x, a.z), Ocean.height(b.x, b.z) + 0.03, part * part if i == 1 else part)
		var hop := 0.0 if i == 1 else 0.46 * pow(0.88, i - 2) * sin(PI * part)
		node.global_position = Vector3(at.x, low + hop, at.z)
		node.basis = Basis.from_euler(Vector3(0.10, t * 26.0, 0.12)).scaled(Vector3.ONE * BIG)


func _hop(row: Array, n: int) -> void:
	var at: Vector3 = row[1][n]
	at.y = Ocean.height(at.x, at.z) + 0.02
	var last: bool = n == row[3]
	_ripple(at, 1.15 if last else 0.85)
	Sfx.play_at("skip_sink" if last else "skip", at, -5.0 if last else -7.0, 1.0 if last else pow(2.0, LADDER[mini(n - 1, LADDER.size() - 1)] / 12.0) * 0.84, 46.0)
	if last:
		_tell(row)


func _ripple(at: Vector3, hard: float) -> void:
	_rings.multimesh.set_instance_transform(_ring_next, Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.z)))
	_rings.multimesh.set_instance_custom_data(_ring_next, Color(play.world.wind.air.w, hard, 0, 0))
	_ring_next = (_ring_next + 1) % RINGS


func _tell(row: Array) -> void:
	var me := play.world.me
	var n: int = row[3]
	if me == null or row[0] < 0 or me.global_position.distance_to(row[1][0]) > TELL:
		return
	if row[0] == me.id:
		play.world.together.noted.emit(HOPS[n] + (". That was a good one" if n >= 7 and n < 12 else (". You'll remember this one" if n >= 12 else "")))
	else:
		play.world.together.told.emit("%s: %s" % [Net.name_of(row[0]), HOPS[n].to_lower()])
	if Settings.now.captions:
		Sfx.captioned.emit("a stone skips over the water")


## What happens where it went under. False when that's over.
func _after(row: Array, t: float) -> bool:
	var at: Vector3 = row[1][-1]
	if row[4] == End.SINKS:
		return t < 0.4
	var key: int = row[6].get_instance_id()
	if t < 0.5:
		return true
	t -= 0.5
	if row[4] == End.FISH:
		var node: MeshInstance3D = _nodes.get(key)
		if node == null:
			node = MeshInstance3D.new()
			node.mesh = PlayLooks.little_fish()
			node.material_override = StoneLooks.fish_skin(key)
			add_child(node)
			_nodes[key] = node
			_ripple(Vector3(at.x, Ocean.height(at.x, at.z) + 0.02, at.z), 0.8)
			Sfx.play_at("plop", at, -10.0, 1.3, 30.0)
		var way := ((row[1][-1] - row[1][0]) as Vector3).slide(Vector3.UP).normalized().rotated(Vector3.UP, 1.2)      # across, so it's seen from the side
		var part := t / 0.85
		var place := at + way * (part - 0.2) * 1.3
		node.global_position = Vector3(place.x, Ocean.height(place.x, place.z) - 0.25 + 1.25 * sin(PI * clampf(part, 0.0, 1.0)), place.z)
		node.global_basis = Basis.looking_at((way + Vector3.UP * 1.9 * cos(PI * clampf(part, 0.0, 1.0))).normalized(), Vector3.UP).scaled(Vector3.ONE * 2.1)
		if part >= 1.0:
			_ripple(Vector3(place.x, Ocean.height(place.x, place.z) + 0.02, place.z), 0.9)
			Sfx.play_at("splash", place, -18.0, 1.6, 26.0)
			node.queue_free()
			_nodes.erase(key)
			return false
		return true
	# Somebody very round comes up, has a look at it, and throws it back.
	var friend: Node3D = _nodes.get(key)
	if friend == null:
		friend = StoneLooks.friend()
		add_child(friend)
		_nodes[key] = friend
		_ripple(Vector3(at.x, Ocean.height(at.x, at.z) + 0.02, at.z), 1.1)
		Sfx.play_at("plop", at, -8.0, 0.8, 30.0)
	var to: Vector3 = row[1][0] - at
	var rise := smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(3.0, 3.6, t))
	friend.global_position = Vector3(at.x, Ocean.height(at.x, at.z) - 0.75 + 0.75 * rise, at.z)
	friend.rotation = Vector3(-0.35 * sin(PI * clampf((t - 1.0) / 0.35, 0.0, 1.0)), atan2(-to.x, -to.z), 0.06 * sin(t * 4.0))
	var pebble: MeshInstance3D = row[6]
	var nose := friend.global_transform * StoneLooks.NOSE
	if t < 1.15:
		pebble.visible = t > 0.12
		pebble.global_position = nose + Vector3.UP * (0.05 + 0.10 * absf(sin(t * 7.0)))
		pebble.rotation = Vector3(0, t * 9.0, 0)
	elif t < 1.15 + BACK * 0.6:
		var part := (t - 1.15) / (BACK * 0.6)
		pebble.visible = true
		pebble.global_position = nose.lerp(row[1][0] + Vector3.DOWN * 0.2, part) + Vector3.UP * 1.9 * sin(PI * part)
	elif not row[6].has_meta("back"):
		row[6].set_meta("back", true)
		pebble.visible = false
		if row[0] == Net.my_id():
			Save.give({PlayThings.PEBBLE: 1})
			Sfx.play("pickup", -8.0, 1.2)
			play.world.together.noted.emit("It threw it back")
	if t > 3.7:
		friend.queue_free()
		_nodes.erase(key)
		return false
	return true


# ------------------------------------------------------------------ paws and bodies

## By the water it's one flat pebble in our paw and not the heap that stones are in a pack.
func _own_stone() -> void:
	var me := play.world.me
	if me == null:
		return
	if holds(me) and me._view_tool.mesh != null:
		var shown: Mesh = StoneLooks.pebble() if _by_water else Items.mesh_of(PlayThings.PEBBLE)
		if me._view_tool.mesh != shown:
			me._view_tool.mesh = shown
		if _by_water:
			me._view_tool.scale *= 0.58
	for p: Player in play.world.players.values():
		if not p.local and holds(p) and p._tool.mesh != null:
			p._tool.mesh = StoneLooks.pebble()
			p._tool.scale = Vector3.ONE * 1.35
	var back := _draw >= 0.0 and not Controls.clean
	if back and not is_instance_valid(_in_paw):
		_in_paw = MeshInstance3D.new()
		_in_paw.mesh = StoneLooks.pebble()
		_in_paw.layers = RodModel.HELD_LAYER
		_in_paw.material_override = Critter.felt()
		_in_paw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		me._grip.add_child(_in_paw)
	if is_instance_valid(_in_paw):
		_in_paw.visible = back
		_in_paw.transform = Transform3D(Basis(Vector3.BACK, 0.35) * Basis(Vector3.UP, 0.4 + _draw * 0.6), _own_paw() + Vector3(-0.035, 0.050, -0.045))


## Drawn back to the side, low, and trembling a little when it has been full.
func _own_paw() -> Vector3:
	var back := smoothstep(0.0, FULL, _draw)
	return Vector3(0.24, -0.23, -0.64).lerp(Vector3(0.40, -0.21, -0.50), back) + Vector3(0, 0.004 * sin(_draw * 21.0) * back, 0)

func draws(p: Player) -> bool:
	return p.local and _draw >= 0.0


func paws(who: Player, want: Array[Vector3], sure: Array) -> void:
	if _draw < 0.0 or not who.local:
		return
	want[1] = _own_paw()
	sure[1] = true
	want[0] = Vector3(-0.20, -0.27, -0.70)               # the other one points the way
