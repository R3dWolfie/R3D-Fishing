class_name StockView
extends Node3D
## Draws it all on this computer: rods, lines, floats, buckets and naps, the market boat with
## Basil, and the notes on the board. The host sent times, not movements, so everybody sees the
## same bite at the same moment and nothing is sent in between.

const LOOK_EVERY := 0.25
const NEAR := 58.0
const LINE_COLOR := Color("f7f3e8")
const EDGE_LEGS := 1.14             # how far their legs hang down over the edge
const FEET := 0.20                  # and how far they stick out from under the coat
const SUNK := 0.11                  # sitting on planks instead of on a chair


## A rod made of five parts that bends towards its tip.
class Rod:
	extends Node3D
	var tip := Node3D.new()
	var _parts: Array[Node3D] = []
	var _long := false

	func shape(long: bool) -> void:
		if not _parts.is_empty() and long == _long:
			return
		for n: Node in get_children():
			n.queue_free()
		_parts.clear()
		_long = long
		tip = Node3D.new()
		var length := 0.34 if long else 0.265
		var on: Node3D = self
		for i in 5:
			var part := Node3D.new()
			part.position.z = 0.0 if i == 0 else -length
			on.add_child(part)
			var m := MeshInstance3D.new()
			m.mesh = StockLooks.rod_part(long, i, length)
			m.material_override = Scenery.material()
			part.add_child(m)
			_parts.append(part)
			on = part
		tip.position.z = -length
		on.add_child(tip)

	func bend(much: float) -> void:
		for i in range(1, _parts.size()):
			_parts[i].rotation.x = -much * 0.10 * (0.6 + 0.35 * i)


## Runs after the bodies have moved, for what hangs on their paws, and for closed eyes.
class Late:
	extends Node
	var view: StockView

	func _init() -> void:
		process_priority = 30

	func _process(delta: float) -> void:
		view._after(delta)


var stock: CafeStock
var _gear := {}                    # home id: everything one fisher has
var _notes := {}                   # board id: {node, state, root, cards}
var _boat: Node3D
var _seller: Critter
var _speech: Speech
var _goods: Array[Node3D] = []
var _oars: Array[MeshInstance3D] = []
var _bell_node: Node3D
var _rang := -100.0
var _munching: MeshInstance3D
var _eating := false
var _hanging: Array[Node3D] = []
var _goods_state := ""
var _pointed := {}                 # "good" or board id: [which, until]
var _slow := 0.0


func _ready() -> void:
	process_priority = 11              # after the restaurant's own view, before the bodies move
	var late := Late.new()
	late.view = self
	add_child(late)


func reset() -> void:
	for home: int in _gear.keys():
		_drop_gear(home)
	for row: Dictionary in _notes.values():
		if is_instance_valid(row.root):
			row.root.queue_free()
	_notes.clear()
	_sink_boat()
	_pointed.clear()


func _drawn(parent: Node3D, mesh: Mesh, shadow := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Scenery.material()
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(m, 70.0)
	parent.add_child(m)
	return m


func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or stock.cafe.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = LOOK_EVERY
		_look_around(cam.global_position)
	for home: int in _gear:
		_pose(home, delta)
	if _boat != null:
		_float_boat(delta, cam)


func _look_around(eye: Vector3) -> void:
	var crew: Dictionary = stock.cafe.staff.crew
	for home: int in crew:
		var c: Dictionary = crew[home]
		var actor: NeighbourActor = stock.cafe.world.neighbours.actors.get(home)
		if c.job == StockData.JOB and actor != null and actor.critter != null and not _gear.has(home):
			_gear[home] = _make_gear(actor)
	for home: int in _gear.keys():
		var c: Dictionary = crew.get(home, {})
		if c.get("job", "") != StockData.JOB or not is_instance_valid(_gear[home].actor):
			_drop_gear(home)
	_dress_boards(eye)


# ------------------------------------------------------------------ somebody who fishes

func _make_gear(actor: NeighbourActor) -> Dictionary:
	var out := {"actor": actor, "root": Node3D.new(), "yaw": actor.rotation.y, "fish": -2, "bucket_state": "-", "heard": {}}
	add_child(out.root)
	var root: Node3D = out.root
	out["rod"] = Rod.new()
	root.add_child(out.rod)
	out["bucket"] = Node3D.new()
	root.add_child(out.bucket)
	_drawn(out.bucket, StockLooks.bucket())
	out["handle"] = _drawn(out.bucket, StockLooks.bucket_handle())
	out.handle.position.y = 0.245
	out["fishes"] = Node3D.new()
	out.bucket.add_child(out.fishes)
	out["float"] = _drawn(root, StockLooks.float_mesh())
	out["line"] = MeshInstance3D.new()
	out.line.mesh = ImmediateMesh.new()
	out.line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var thread := StandardMaterial3D.new()
	thread.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	thread.albedo_color = LINE_COLOR
	out.line.material_override = thread
	root.add_child(out.line)
	out["catch"] = _drawn(root, null)
	out["leaf"] = _drawn(actor.critter, StockLooks.leaf())
	out.leaf.hide()
	out["lantern"] = _drawn(root, StockLooks.lantern())
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffc27a")
	glow.omni_range = 3.4
	glow.light_energy = 0.8
	glow.position.y = 0.2
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 20.0
	glow.distance_fade_length = 6.0
	out.lantern.add_child(glow)
	out["dreams"] = Node3D.new()
	root.add_child(out.dreams)
	for i in 3:
		var z := Label3D.new()
		z.text = "z"
		z.font = UiKit.FONT
		z.font_size = 54
		z.pixel_size = 0.0034
		z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		z.modulate = Color("fff4d6")
		z.outline_modulate = Color("5b4a63")
		z.outline_size = 12
		out.dreams.add_child(z)
	return out


func _drop_gear(home: int) -> void:
	var g: Dictionary = _gear[home]
	if is_instance_valid(g.root):
		g.root.queue_free()
	if is_instance_valid(g.leaf):
		g.leaf.queue_free()
	if is_instance_valid(g.actor) and g.actor.critter != null:
		g.actor.critter.head.rotation = Vector3.ZERO
		g.actor.critter._arms[1].rotation.y = 0.0
		for leg: Node3D in g.actor.critter._legs:
			leg.position.z = 0.0
	_gear.erase(home)


## Seconds into one cast, and which part of it that is.
static func moment(line: Dictionary) -> String:
	if not line.has("cast"):
		return ""
	var now := Clock.now
	if now < float(line.cast) + StockFisher.CAST:
		return "cast"
	if now < float(line.bite):
		return "wait"
	if now < float(line.up):
		return "pull"
	return "proud" if now < float(line.done) else "wait"


## They nod off once in every wait, and not before the float has settled.
static func dozing(line: Dictionary) -> float:
	if moment(line) != "wait" or Clock.now > float(line.done):
		return 0.0
	var from := lerpf(float(line.cast), float(line.bite), 0.34)
	var to := lerpf(float(line.cast), float(line.bite), 0.90)
	return smoothstep(from, from + 3.0, Clock.now) * (1.0 - smoothstep(to - 0.5, to, Clock.now))


## Before the bodies move: arms, head, which way they look.
func _pose(home: int, delta: float) -> void:
	var g: Dictionary = _gear[home]
	var crew: Dictionary = stock.cafe.staff.crew.get(home, {})
	if crew.is_empty() or not is_instance_valid(g.actor):
		return
	var actor: NeighbourActor = g.actor
	var c := actor.critter
	g.root.visible = actor.visible
	if not actor.visible:
		return
	var line: Dictionary = crew.get("line", {})
	var now := moment(line)
	var t := Clock.now
	actor._gear.rod.hide()                 # ours has a line on it
	c.head.rotation.x = lerpf(c.head.rotation.x, 0.0, 0.2)
	if now.is_empty():
		g.yaw = actor.rotation.y
		if String(crew.act).is_empty() and line.has("rod"):
			c.working = -0.30 + 0.04 * sin(t * 2.0)
			c.wave = Vector2(-0.10, 0.0)
		elif crew.act in ["carry", "pour"]:
			c.working = -0.42 + (0.10 * sin(t * 6.0) if crew.act == "pour" else 0.0)
			c.wave = Vector2(-0.80, 0.95)
		return
	var way: Vector3 = (line.float - actor.position).slide(Vector3.UP)
	var yaw := atan2(-way.x, -way.z)
	if now == "proud" and int(line.fish) >= 0 and actor._eye_on.is_finite():
		var to := actor._eye_on - actor.position
		yaw += clampf(angle_difference(yaw, atan2(-to.x, -to.z)), -2.5, 2.5)        # round to you, wherever you stand
	g.yaw = lerp_angle(g.yaw, yaw, 1.0 - exp(-5.0 * delta))
	actor.rotation.y = g.yaw
	if int(line.seat) == 0:
		c.sitting = true
		c.position.y = -SUNK
	match now:
		"cast":
			var k := (t - float(line.cast)) / StockFisher.CAST
			c.working = lerpf(-0.35, -1.65, smoothstep(0.0, 0.36, k)) if k < 0.42 else lerpf(-1.65, -0.35, smoothstep(0.42, 0.60, k))
			c.wave = Vector2(-0.30, 0.25 * sin(k * PI))
		"wait":
			var nap := dozing(line)
			c.working = lerpf(-0.34 + 0.03 * sin(t * 1.3), -0.06, nap)
			c.wave = Vector2(lerpf(-0.42, -0.10, nap), 0.35)
			# The head goes down slowly and comes up with a start.
			var nod := fposmod(t * 0.19 + home * 0.37, 1.0)
			c.head.rotation.x = -nap * (0.30 + 0.20 * smoothstep(0.0, 0.82, nod) * (1.0 - smoothstep(0.90, 0.97, nod)))
			c.head.rotation.z = nap * 0.09
		"pull":
			c.working = -0.55 - 0.08 * sin(t * 21.0) - 0.45 * smoothstep(float(line.bite) + 0.4, float(line.up), t)
			c.wave = Vector2(-0.70, 0.45)
			c.head.rotation.x = 0.05
		"proud":
			if int(line.fish) >= 0:
				var up := smoothstep(0.0, 0.4, t - float(line.up)) * (1.0 - smoothstep(float(line.done) - 0.8, float(line.done) - 0.3, t))
				c.wave = Vector2(-1.30 * up, 0.10)
				c.working = -0.10
				c.head.rotation.x = 0.16 * up
				c.talking = 0.0
			else:
				c.wave = Vector2(-0.25, 0.0)
				c.working = -0.2
				c.head.rotation.x = -0.15
	if now != "wait":
		c.head.rotation.z = 0.0


## After the bodies have moved: the rod in the paw, the line, the float, the fish, the bucket.
func _after(delta: float) -> void:
	if Net.dedicated or not Net.active or stock == null or stock.cafe.world.me == null:
		return
	if _seller != null:
		_seller._arms[1].rotation.z = -0.75 if _eating else 0.0        # to the mouth
	for home: int in _gear:
		var g: Dictionary = _gear[home]
		var crew: Dictionary = stock.cafe.staff.crew.get(home, {})
		if not crew.is_empty() and is_instance_valid(g.actor) and g.actor.visible:
			_hang(g, crew, delta)


func _hang(g: Dictionary, crew: Dictionary, _delta: float) -> void:
	var actor: NeighbourActor = g.actor
	var c := actor.critter
	var line: Dictionary = crew.get("line", {})
	var now := moment(line)
	var t := Clock.now
	var rod: Rod = g.rod
	rod.shape(line.get("rod", StockData.ROD) == StockData.LONG_ROD)
	var hand := c.hand.global_position
	var ahead := -actor.global_basis.z
	var carrying: bool = crew.act in ["carry", "pour"]
	c._arms[1].rotation.y = 0.62 if carrying else 0.0        # round the bucket
	_fill_bucket(g, line)
	g.leaf.visible = now != "" and _rained_on(line, actor.position)
	if g.leaf.visible:
		g.leaf.scale = Vector3(1.0, 1.24 if CafePeople.look(crew.who).get("animal", "") == "rabbit" else 1.0, 1.0)
		g.leaf.position = Vector3(0, 0.68, 0.34)
		g.leaf.rotation = Vector3(0.03 * sin(t * 2.3), 0.03 * sin(t * 1.1), 0.035 * sin(t * 1.7))
	g.lantern.visible = now != "" and Clock.sun() < 0.06
	g.float.visible = false
	g.catch.visible = false
	g.dreams.visible = false
	(g.line.mesh as ImmediateMesh).clear_surfaces()
	if now.is_empty():
		for leg: Node3D in c._legs:
			leg.position.z = 0.0
		# On the way: the rod over the shoulder, the bucket in the other paw or in front in both.
		rod.visible = not carrying
		rod.bend(0.1)
		rod.global_transform = Transform3D(Basis.looking_at((ahead * 0.35 + Vector3.UP).normalized(), Vector3.UP), hand)
		var bucket: Node3D = g.bucket
		bucket.visible = true
		if carrying:
			var tip := 0.0 if crew.act == "carry" else 0.9 * (0.5 - 0.5 * cos(t * 3.4))
			bucket.global_transform = actor.global_transform * Transform3D(Basis(Vector3.RIGHT, -tip), Vector3(-0.06, 0.38 + 0.012 * sin(t * 8.0), -0.43))
			g.handle.rotation.x = 0.0
		else:
			var left := c._arms[0].global_transform * (c.fig.hands[0] * 1.02)
			bucket.global_transform = Transform3D(actor.global_basis * Basis(Vector3.BACK, 0.10 * sin(t * 6.0)), left - Vector3.UP * 0.40 - actor.global_basis.x * 0.12)
			g.handle.rotation.x = 0.0
		return
	# Feet over the edge, or up on the planks when they've turned round.
	var round_ := 1.0 if line.get("back", false) else smoothstep(0.5, 1.2, absf(angle_difference(actor.rotation.y, atan2(-line.face.x, -line.face.z))))
	for i in 2:
		if int(line.seat) == 0:
			c._legs[i].position.z = -FEET
			c._legs[i].rotation.x = lerpf(EDGE_LEGS + 0.16 * sin(t * 1.6 + i * 1.9), 1.55, round_)
	# Sitting: the bucket stands beside them, on the planks.
	var spot: Vector3 = line.spot
	var face: Vector3 = line.face
	var right := face.cross(Vector3.UP).normalized()
	g.bucket.visible = true
	g.bucket.global_transform = Transform3D(Basis(Vector3.UP, 0.4), spot + right * 0.50 - face * 0.16)
	g.handle.rotation.x = 1.42
	g.lantern.global_position = spot + right * 0.52 - face * 0.52
	rod.visible = true
	var water := _water(line)
	var to: Vector3 = Vector3(line.float.x, water, line.float.z)
	var aim := (to - hand).slide(Vector3.UP).normalized()
	var up := 0.62
	var bend := 0.14 + 0.03 * sin(t * 1.4)
	var float_at := to
	match now:
		"cast":
			var k := (t - float(line.cast)) / StockFisher.CAST
			up = lerpf(0.7, 2.25, smoothstep(0.0, 0.36, k)) if k < 0.42 else lerpf(2.25, 0.50, smoothstep(0.42, 0.56, k))
			bend = 0.9 * sin(clampf((k - 0.40) / 0.2, 0.0, 1.0) * PI)
		"wait":
			up = lerpf(0.60 + 0.025 * sin(t * 0.9), 0.30, dozing(line))
		"pull":
			var k := clampf((t - float(line.bite)) / StockFisher.PULL, 0.0, 1.0)
			up = lerpf(0.55, 1.18, smoothstep(0.10, 0.8, k)) + 0.03 * sin(t * 23.0)
			bend = lerpf(0.2, 1.9, smoothstep(0.02, 0.3, k)) * (1.0 - smoothstep(0.86, 1.0, k)) + 0.14
		"proud":
			# Upright beside them, out of the way of the fish.
			up = 1.22
			aim = (ahead * 0.35 + actor.global_basis.x).slide(Vector3.UP).normalized()
	if line.get("back", false):
		up = maxf(up, 0.94)                    # over the rail, also in their sleep
	rod.global_transform = Transform3D(Basis.looking_at((aim * cos(up) + Vector3.UP * sin(up)).normalized(), Vector3.UP if up < 1.4 else -aim), hand)
	rod.bend(bend)
	var tip := rod.tip.global_position
	var held := c._arms[0].global_transform * (c.fig.hands[0] * 1.05)
	match now:
		"cast":
			var k := (t - float(line.cast)) / StockFisher.CAST
			var fly := smoothstep(0.44, 1.0, k)
			float_at = (tip - Vector3.UP * 0.42).lerp(to, fly) + Vector3.UP * sin(PI * fly) * 1.1
			_once(g, "cast", line, k > 0.42, "cast", hand, -17.0, 1.25)
			g.heard["plop"] = 0.0
		"wait":
			_once(g, "plop", line, true, "plop", to, -15.0, 1.3)
			float_at = to + Vector3(0.05 * sin(t * 0.6), 0.015 * sin(t * 2.2), 0.04 * cos(t * 0.5))
			g.dreams.visible = dozing(line) > 0.6
			if g.dreams.visible:
				_dream(g, c)
		"pull":
			_once(g, "bite", line, true, "splash", to, -17.0, 1.5)
			var k := clampf((t - float(line.bite)) / StockFisher.PULL, 0.0, 1.0)
			float_at = to + Vector3(0.22 * sin(t * 7.0), -0.26 * (1.0 - k), 0.18 * cos(t * 5.0)) * (1.0 - 0.5 * k)
		"proud":
			_once(g, "up", line, true, "splash", to, -13.0, 1.2)
			float_at = tip.lerp(to, maxf(0.0, 1.0 - (t - float(line.up)) * 2.6)) - Vector3.UP * 0.34
	g.float.visible = true
	g.float.global_position = float_at
	g.float.rotation = Vector3(0.12 * sin(t * 1.9), 0.0, 0.12 * cos(t * 1.6)) if now == "wait" else Vector3(0.0, 0.0, 0.35 * sin(t * 5.0))
	if now in ["pull", "proud"] and int(line.fish) >= 0:
		_show_catch(g, line, now, to, held, actor)
	_draw_line(g.line, tip, float_at + Vector3.UP * 0.19, 0.085 if now == "wait" else 0.02)
	# Eyes closed for a nap.
	var nap := dozing(line)
	if nap > 0.5:
		var open := 0.08 + 0.35 * maxf(0.0, 1.0 - absf(fposmod(t * 0.19 + int(crew.home) * 0.37, 1.0) - 0.97) * 30.0)
		c._eyes.scale.y = open
		c._eyes.position.y = c._eye_line * (1.0 - open)


func _once(g: Dictionary, what: String, line: Dictionary, when: bool, sound: String, at: Vector3, db: float, pitch: float) -> void:
	if not when or g.heard.get(what, 0.0) == float(line.cast):
		return
	g.heard[what] = float(line.cast)
	# Whoever comes by in the middle of a wait doesn't hear the plop of a minute ago.
	var since: float = Clock.now - {"cast": float(line.cast) + 0.6, "plop": float(line.cast) + StockFisher.CAST, "bite": float(line.bite), "up": float(line.up)}[what]
	if since < 0.7:
		Sfx.play_at(sound, at, db, pitch, 20.0)


func _water(line: Dictionary) -> float:
	return float(line.float.y) if line.get("pool", false) else Ocean.height(line.float.x, line.float.z)


func _rained_on(line: Dictionary, at: Vector3) -> bool:
	var weather := stock.cafe.world.weather
	return not line.get("pool", false) and weather.is_raining() and weather.exposed(at + Vector3.UP * 1.3)


func _draw_line(node: MeshInstance3D, from: Vector3, to: Vector3, slack: float) -> void:
	var mesh: ImmediateMesh = node.mesh
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var sag := from.distance_to(to) * slack
	for i in 11:
		var k := i / 10.0
		mesh.surface_add_vertex(from.lerp(to, k) - Vector3.UP * sin(PI * k) * sag)
	mesh.surface_end()


## Three small letters rising from a sleepy head.
func _dream(g: Dictionary, c: Critter) -> void:
	var from := c.head.global_position + Vector3.UP * 0.62
	var side := c.global_basis.x.normalized()
	for i in 3:
		var k := fposmod(Clock.now * 0.30 + i / 3.0, 1.0)
		var z: Label3D = g.dreams.get_child(i)
		z.global_position = from + side * (0.24 + 0.22 * k + 0.05 * sin(k * 9.0)) + Vector3.UP * (0.62 * k)
		z.scale = Vector3.ONE * lerpf(0.55, 1.25, k)
		z.modulate.a = sin(PI * k)
		z.outline_modulate.a = z.modulate.a


## Out of the water, into the paw, and then into the bucket.
func _show_catch(g: Dictionary, line: Dictionary, now: String, water: Vector3, held: Vector3, actor: NeighbourActor) -> void:
	var m: MeshInstance3D = g.catch
	if g.fish != int(line.fish):
		g.fish = int(line.fish)
		m.mesh = FishMesh.get_mesh(int(line.fish))
	var t := Clock.now
	var since := t - float(line.up)
	if now == "pull":
		m.visible = false
		return
	m.visible = true
	var box := m.mesh.get_aabb()
	var size := clampf(0.44 * FishDB.scale_of(int(line.fish), float(line.kilos)) + 0.05 * float(FishDB.get_species(int(line.fish)).length), 0.40, 0.66)
	var k := size / maxf(box.get_longest_axis_size(), 0.01)
	var out := float(line.done) - t
	var at: Vector3
	var turn := Basis(Vector3.UP, actor.rotation.y) * Basis(Vector3.BACK, 0.16 * sin(t * 13.0) * maxf(0.25, 1.0 - since * 0.5))
	if since < 0.45:
		var fly := smoothstep(0.0, 0.45, since)
		at = water.lerp(held + Vector3.UP * 0.10, fly) + Vector3.UP * sin(PI * fly) * 0.8
		turn = turn * Basis(Vector3.RIGHT, 0.9 * (1.0 - fly))
	elif out < 0.45:
		var fall := smoothstep(0.45, 0.05, out)
		at = (held + Vector3.UP * 0.10).lerp(g.bucket.global_position + Vector3.UP * 0.30, fall) + Vector3.UP * sin(PI * fall) * 0.35
		turn = turn * Basis(Vector3.RIGHT, -1.3 * fall)
		k *= lerpf(1.0, 0.7, fall)
		_once_drop(g, line, at)
	else:
		at = held + Vector3.UP * (0.10 + size * 0.22) - actor.global_basis.x.normalized() * 0.13 - actor.global_basis.z.normalized() * 0.12
	# Side on, so it's easy to see who it is.
	turn = turn * Basis(Vector3.UP, PI * 0.5)
	m.global_transform = Transform3D(turn.scaled(Vector3.ONE * k), at - turn * box.get_center() * k)


func _once_drop(g: Dictionary, line: Dictionary, at: Vector3) -> void:
	if g.heard.get("drop", 0.0) != float(line.cast):
		g.heard["drop"] = float(line.cast)
		Sfx.play_at("plop", at, -15.0, 1.0, 16.0)


func _fill_bucket(g: Dictionary, line: Dictionary) -> void:
	var list: Array = line.get("bucket", [])
	var state := str(list)
	if g.bucket_state == state:
		return
	g.bucket_state = state
	for n: Node in g.fishes.get_children():
		n.queue_free()
	for i in list.size():
		var kind := FishDB.ids().find(list[i])
		if kind < 0:
			continue
		var m := _drawn(g.fishes, FishMesh.get_mesh(kind))
		var box := m.mesh.get_aabb()
		var k := 0.34 / maxf(box.get_longest_axis_size(), 0.01)
		var to := StockLooks.in_bucket(i)
		m.transform = Transform3D(to.basis.scaled(Vector3.ONE * k), to.origin - to.basis * box.get_center() * k)


func plop(home: int) -> void:
	var actor: NeighbourActor = stock.cafe.world.neighbours.actors.get(home)
	if actor != null and not Net.dedicated:
		Sfx.play_at("plop", actor.position + Vector3.UP * 0.6, -9.0, 1.1, 20.0)


# ------------------------------------------------------------------ the market boat

func boat_changed(_was: Dictionary, row: Dictionary) -> void:
	if Net.dedicated:
		return
	if row.is_empty():
		_sink_boat()
		return
	if _boat == null:
		_launch()
	_lay_out(row)


func _sink_boat() -> void:
	if _boat != null:
		_boat.queue_free()
	_boat = null
	_seller = null
	_speech = null
	_goods.clear()
	_oars.clear()
	_hanging.clear()
	_munching = null
	_goods_state = ""


func _launch() -> void:
	_boat = Node3D.new()
	add_child(_boat)
	_drawn(_boat, StockLooks.market_boat())
	_bell_node = Node3D.new()
	_bell_node.position = StockLooks.BELL + Vector3.UP * 0.20
	_boat.add_child(_bell_node)
	_drawn(_bell_node, StockLooks.boat_bell()).position.y = -0.24
	var lamp := _drawn(_boat, StockLooks.boat_lamp())
	lamp.position = StockLooks.LAMP
	for i in 2:
		var oar := NeighbourLooks.prop("oar")
		oar.scale = Vector3.ONE * 1.25
		_boat.add_child(oar)
		_oars.append(oar)
	# Two fish drying under the beam. These aren't for sale.
	for i in 2:
		var hook := Node3D.new()
		hook.position = Vector3(0.10, 2.30, -0.98 + 1.96 * i)
		_boat.add_child(hook)
		var m := _drawn(hook, FishMesh.get_mesh(i))
		var box := m.mesh.get_aabb()
		var k := 0.40 / maxf(box.get_longest_axis_size(), 0.01)
		var turn := Basis(Vector3.RIGHT, PI * 0.5)
		m.transform = Transform3D(turn.scaled(Vector3.ONE * k), Vector3(0, -0.30, 0) - turn * box.get_center() * k)
		var cord := MeshKit.new()
		cord.rod(Vector3.ZERO, Vector3(0, -0.13, 0), 0.006, 0.006, 5, StockLooks.TWINE)
		_drawn(hook, cord.commit(), false)
		_hanging.append(hook)
	_seller = Critter.new()
	_seller.look = StockBasil.look()
	_seller.scale = Vector3.ONE * 0.90
	_seller.world_animation = true
	_seller.animation_offset = 3.7
	_seller.process_priority = 20
	_seller.sitting = true
	_seller.position = StockLooks.SEAT - Vector3.UP * 0.20
	_seller.rotation.y = -PI * 0.5
	_boat.add_child(_seller)
	StockBasil.dress(_seller)
	_munching = _drawn(_seller.hand, null)
	_munching.hide()
	_speech = Speech.new()
	_speech.compact = true
	_speech.head = _seller.head
	_speech.critter = _seller
	_boat.add_child(_speech)
	for i in StockData.GOODS:
		var place := Node3D.new()
		place.position = StockLooks.GOODS[i] - Vector3.UP * 0.018
		_boat.add_child(place)
		_goods.append(place)


## Every crate holds as many as are left, so a look tells what's nearly gone.
func _lay_out(row: Dictionary) -> void:
	var state := str(row.goods)
	if state == _goods_state:
		return
	_goods_state = state
	for i in _goods.size():
		var place := _goods[i]
		for n: Node in place.get_children():
			place.remove_child(n)
			n.queue_free()
		if i >= row.goods.size():
			continue
		var good: Dictionary = row.goods[i]
		var fish: bool = String(good.id).begins_with("catch:")
		var kind := 2 if fish else i % 2
		_drawn(place, StockLooks.holder(kind))
		var pile := Node3D.new()
		place.add_child(pile)
		var mesh := Items.mesh_of(good.id)
		var box := mesh.get_aabb()
		var size := 0.30 if fish else 0.155
		if good.id == StockData.SPICE:
			size = 0.21
		var k := size / maxf(box.get_longest_axis_size(), 0.01)
		for n in mini(int(good.n), 5):
			var m := _drawn(pile, mesh)
			var to := StockLooks.lies(kind, n, int(good.n), size)
			if good.id == StockData.SPICE:
				to = Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.3 * (n - 1)), Vector3([0.07, -0.06, -0.05][n % 3], 0.165, [0.0, 0.10, -0.10][n % 3]))
			m.transform = Transform3D(to.basis.scaled(Vector3.ONE * k), to.origin - to.basis * box.get_center() * k)
		var tag := Node3D.new()
		tag.position = Vector3(0.235, 0.075, 0.0)
		tag.rotation = Vector3(0.0, PI * 0.5, 0.0)
		place.add_child(tag)
		var turned := Node3D.new()
		turned.rotation.x = -0.55                 # tipped up to whoever stands on the pier
		tag.add_child(turned)
		_drawn(turned, StockLooks.price_tag())
		var l := Label3D.new()
		l.text = "$%d" % good.price if int(good.n) > 0 else "sold"
		l.font = UiKit.FONT
		l.font_size = 44
		l.pixel_size = 0.0018
		l.modulate = CafeView.INK
		l.outline_size = 0
		l.position = Vector3(0, -0.006, 0.0105)
		l.visibility_range_end = 14.0
		turned.add_child(l)


func _float_boat(delta: float, cam: Camera3D) -> void:
	var row := stock.boat
	if row.is_empty():
		return
	var pose := NeighbourPose.read(row.plan)
	var times: PackedFloat32Array = row.plan.times
	var gone := NeighbourPose.elapsed(row.plan)
	var t := Clock.now
	var at: Vector3 = pose.at
	var out: Vector3 = row.out
	var along: Vector3 = row.along
	var travel := out if row.phase == "out" else -out
	var yaw_dock := atan2(along.x, along.z)
	var yaw_go := atan2(-travel.x, -travel.z)
	var turned := smoothstep(6.5, 0.6, times[-1] - gone) if row.phase == "in" else (1.0 if row.phase == "moored" else 1.0 - smoothstep(0.6, 6.0, gone))
	_boat.visible = cam.global_position.distance_squared_to(at) < 90.0 ** 2
	_boat.position = Vector3(at.x, Ocean.rides(at.x, at.z) * (0.8 if Ocean.level.x > -0.5 else 1.0) + StockLooks.DRAFT, at.z)
	_boat.rotation = Vector3(sin(t * 1.1) * 0.016, lerp_angle(yaw_go, yaw_dock, turned), sin(t * 1.37) * 0.026)
	if not _boat.visible:
		return
	var moving: bool = pose.moving
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		if moving:
			var cycle := sin(t * 2.7)
			_oars[i].position = Vector3(side * 1.12, 0.98, 0.35)
			_oars[i].rotation = Vector3(0.30 + cos(t * 2.7) * 0.26, side * (1.35 + cycle * 0.42), 0)
		else:
			_oars[i].position = Vector3(-1.02 + 0.10 * i, 0.93 + 0.03 * i, -1.05 + 0.16 * i)
			_oars[i].rotation = Vector3(0.03, 0.02 - 0.05 * i, 0)
	_bell_node.rotation.x = sin(t * 9.0) * 0.6 * maxf(0.0, 1.0 - (t - _rang) / 2.6) if t >= _rang else 0.0
	for i in _hanging.size():
		_hanging[i].rotation = Vector3(0.10 * sin(t * 1.2 + i), 0.5 * sin(t * 0.5 + i * 2.0), 0.08 * sin(t * 1.5 + i))
	# Basil rows, waves on the way in, and eats from the crates now and then.
	var munch: Array = row.get("munch", [])
	var eats: bool = not munch.is_empty() and t - float(munch[1]) < 6.0 and t >= float(munch[1])
	_seller.wave = Vector2.ZERO
	_seller.working = 0.0
	_seller.head.rotation.x = 0.0
	_seller.talking = 0.0
	if moving:
		_seller.working = -0.45 + 0.30 * sin(t * 2.7)
		_seller.wave = Vector2(-0.45 + 0.22 * sin(t * 2.7), 0.0)
	elif eats:
		_seller.working = -0.95 + 0.10 * sin(t * 7.0)
		_seller.talking = 0.5 * maxf(0.0, sin(t * 9.0))
		_seller.head.rotation.x = 0.04 * sin(t * 7.0)
		if _munching.mesh != Items.mesh_of(munch[0]):
			_munching.mesh = Items.mesh_of(munch[0])
		var k := 0.17 * (1.0 - 0.75 * clampf((t - float(munch[1])) / 6.0, 0.0, 1.0)) / maxf(_munching.mesh.get_aabb().get_longest_axis_size(), 0.01)
		_munching.scale = Vector3.ONE * k
		_munching.position = Vector3(0, -0.02, -0.06)
	elif t - _rang < 5.0 and t >= _rang:
		_seller.wave = Vector2(-1.55, -0.35 + 0.34 * sin(t * 12.0))
	else:
		_seller.working = -0.20 + 0.03 * sin(t * 1.3)
		_seller.wave = Vector2(-0.45, 0.25)          # paws on the counter
	_munching.visible = eats
	_eating = eats
	_seller.rotation.y = lerp_angle(_seller.rotation.y, 0.0 if moving and turned < 0.5 else -PI * 0.5, 1.0 - exp(-2.5 * delta))      # rows looking ahead
	# Basil looks at whoever stands at the edge.
	var me := stock.cafe.world.me
	var to := _boat.global_transform.affine_inverse() * (me.eye()) - _seller.position
	var look := clampf(wrapf(atan2(-to.x, -to.z) - _seller.rotation.y, -PI, PI), -0.9, 0.9) if to.length_squared() < 7.0 ** 2 else 0.25 * sin(t * 0.4)
	_seller.head.rotation.y = lerp_angle(_seller.head.rotation.y, look, 1.0 - exp(-4.0 * delta))
	var pointed: Array = _pointed.get("good", [-1, 0])
	for i in _goods.size():
		if _goods[i].get_child_count() > 1:
			var big := 1.10 if i == int(pointed[0]) and Time.get_ticks_msec() < int(pointed[1]) and not Controls.clean else 1.0
			var pile: Node3D = _goods[i].get_child(1)
			pile.scale = pile.scale.lerp(Vector3.ONE * big, 1.0 - exp(-14.0 * delta))


func point_good(at: int) -> void:
	_pointed["good"] = [at, Time.get_ticks_msec() + 130]


func bell() -> void:
	if Net.dedicated or stock.boat.is_empty() or stock.cafe.world.me == null:
		return
	_rang = Clock.now
	var at: Vector3 = stock.boat.dock
	Sfx.play_at("market_bell", at + Vector3.UP * 2.0, -4.0, 1.0, 46.0)
	if stock.cafe.world.me.global_position.distance_to(at) < 60.0:
		stock.side.emit("The market boat is in. It stays until noon" if not stock.boat.get("fetches", false) else "The market boat is here for a crate")


func seller_says(words: String) -> void:
	if _speech != null and stock.cafe.world.me != null and stock.cafe.world.me.global_position.distance_squared_to(_boat.position) < 13.0 ** 2:
		_speech.say(words, _seller.look, -14.0)


# ------------------------------------------------------------------ the wanted board

func point_note(id: int, at: int) -> void:
	_pointed[id] = [at, Time.get_ticks_msec() + 130]


func pinned(id: int) -> void:
	var p: Base.Piece = stock.cafe.world.base.pieces.get(id)
	if p != null and not Net.dedicated:
		Sfx.play_at("pin", p.pos + Vector3.UP * 1.1, -9.0, 1.0, 16.0)


func _dress_boards(eye: Vector3) -> void:
	if stock.cafe.places.is_empty() and _notes.is_empty():
		return
	stock.cafe.signs()
	var seen := {}
	for p: Base.Piece in stock.cafe.world.neighbours.rooms.kinds.get(StockData.BOARD, []):
		seen[p.id] = true
		if p.pos.distance_squared_to(eye) < 40.0 ** 2:
			_dress_board(p)
	for id: int in _notes.keys():
		if not seen.has(id):
			_notes.erase(id)


func _dress_board(p: Base.Piece) -> void:
	var row: Dictionary = _notes.get(p.id, {})
	if row.is_empty() or row.node != p.node:
		row = {"node": p.node, "state": "-", "root": Node3D.new(), "cards": []}
		p.node.add_child(row.root)
		_notes[p.id] = row
	var rec: Dictionary = stock.cafe.places.get(stock.cafe.place_of(p), {})
	var list: Array = rec.get("wanted", [])
	var state := str(list)
	if row.state != state:
		row.state = state
		for n: Node in row.root.get_children():
			row.root.remove_child(n)
			n.queue_free()
		row.cards = []
		var head := stock.cafe.view._label(row.root, "Wanted", 62, 0.002, CafeView.INK)
		head.position = Vector3(0, 1.735, 0.078)
		for i in mini(list.size(), StockLooks.NOTES.size()):
			row.cards.append(_note(row.root, list[i], i))
		if list.is_empty():
			var none := stock.cafe.view._label(row.root, "all we need" if not rec.get("menu", []).is_empty() else "nothing yet", 40, 0.002, Color("6d463b"))
			none.position = Vector3(0, 1.08, 0.070)
	var pointed: Array = _pointed.get(p.id, [-1, 0])
	for i in row.cards.size():
		var up: bool = i == int(pointed[0]) and Time.get_ticks_msec() < int(pointed[1]) + 250 and not Controls.clean
		(row.cards[i] as Node3D).scale = Vector3.ONE * (1.06 if up else 1.0)


## A drawn picture, how many, and what the till gives for one.
func _note(root: Node3D, want: Dictionary, i: int) -> Node3D:
	var card := Node3D.new()
	card.position = StockLooks.NOTES[i]
	card.rotation.z = StockLooks.NOTE_TURN[i]
	root.add_child(card)
	_drawn(card, StockLooks.note(not String(want.by).is_empty(), i))
	var mesh: Mesh = Items.mesh_of("fish:any") if want.id == Baking.ANY_FISH else (KitchenLooks.ingredient_mesh(want.id) if String(want.id).begins_with("catch:") else Items.mesh_of(want.id))
	if want.id == Baking.ANY_FISH or String(want.id).begins_with("catch:"):
		_side_on(card, mesh, 0.27, Vector3(0, 0.045, 0.035))
	else:
		stock.cafe.view._flat_picture(card, mesh, 0.225, Vector3(0, 0.050, 0.050))
	var many := stock.cafe.view._label(card, "%d" % want.n, 58, 0.002, CafeView.INK)
	many.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	many.position = Vector3(-0.185, -0.145, 0.012)
	var coins := stock.cafe.view._label(card, "$%d" % StockData.pay(want.id), 46, 0.002, Color("3f7a5b"))
	coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	coins.position = Vector3(0.185, -0.145, 0.012)
	return card


## A fish drawn from the side, nearly flat on the paper.
func _side_on(parent: Node3D, mesh: Mesh, size: float, at: Vector3) -> void:
	var m := _drawn(parent, mesh, false)
	var box := mesh.get_aabb()
	var k := size / maxf(box.get_longest_axis_size(), 0.01)
	var turn := Basis.from_scale(Vector3(k, k, k * 0.35)) * Basis(Vector3.BACK, 0.12) * Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.UP, PI * 0.5)
	m.transform = Transform3D(turn, at - turn * box.get_center())
