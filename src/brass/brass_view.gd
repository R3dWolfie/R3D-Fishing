class_name BrassView
extends Node3D
## Draws what goes on at the lathe and the router on this computer, worked out from the machine's own data: the piece
## that spins, the chisel, shavings, two clamps with a dial, the router on its way over the board, and the dust.

const NEAR := 30.0
const LIVE := 14.0
const LOOK_EVERY := 0.4
const TILT := 0.62                    # the board stands up a little when there's something to see on it
const CLAMPS := [Vector3(-0.345, 0, 0), Vector3(0.345, 0, 0)]      # seen from the middle of the board
const HANDLE := Vector3(0, 0.050, 0.25)

var benches: Benches
var _rows := {}                      # piece id -> what's drawn for it
var _slow := 0.0
var _held := {}                      # peer -> until when they hold a tool
static var _dots: StandardMaterial3D


func _ready() -> void:
	process_priority = 64             # after bodies, paws come last


func reset() -> void:
	_rows.clear()                      # the nodes go with their pieces
	_held.clear()


func busy(peer: int) -> bool:
	return Clock.now < float(_held.get(peer, -1.0)) and Clock.now > float(_held.get(peer, -1.0)) - 1.0


## Where a paw goes on the tool, in the world.
func grip_at(p: Base.Piece) -> Vector3:
	var row: Dictionary = _rows.get(p.id, {}) if p != null else {}
	if row.is_empty() or not is_instance_valid(row.root):
		return Vector3.INF
	match BrassWork.step(p):
		"turn": return row.chisel.global_transform * HANDLE
		"clamp": return row.screws[mini(BrassWork.job(p).grips.size(), 1)].global_transform * Vector3(0.03, 0.17, 0.02)
		"dust": return row.brush.global_transform * Vector3(0, 0.11, 0.14)
	return Vector3.INF


## How far the chisel is from the curve there, as it looks here: above 0 is too thick.
func off(p: Base.Piece) -> float:
	return float(_rows.get(p.id, {}).get("off", 0.0))


# ------------------------------------------------------------------ all of them

func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or benches.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = LOOK_EVERY
		_look_around(cam.global_position)
	for id: int in _rows:
		var p: Base.Piece = benches.base.pieces.get(id)
		if p != null and is_instance_valid(_rows[id].root):
			_live(p, _rows[id], delta, cam)


## Something changed: no need to wait for the next look round.
func stir() -> void:
	_slow = 0.0


func _look_around(eye: Vector3) -> void:
	benches.world.neighbours.rooms.index()
	var seen := {}
	for kind: String in BrassData.BENCHES:
		for p: Base.Piece in benches.world.neighbours.rooms.kinds.get(kind, []):
			var far := p.pos.distance_to(eye)
			if p.node == null or far > NEAR or BrassWork.job(p).is_empty():
				continue
			seen[p.id] = true
			_row(p).near = far < LIVE
	for id: int in _rows.keys():
		if not seen.has(id):
			if is_instance_valid(_rows[id].root):
				_rows[id].root.queue_free()
			_rows.erase(id)
			var p: Base.Piece = benches.base.pieces.get(id)
			if p != null and p.kind == BrassData.ROUTER and p.parts.has("gantry") and p.data.get("queue", []).is_empty():
				p.parts.gantry.position.x = -0.82


func _row(p: Base.Piece) -> Dictionary:
	var row: Dictionary = _rows.get(p.id, {})
	if not row.is_empty() and is_instance_valid(row.root) and row.root.get_parent() == p.node:
		return row
	var root := Node3D.new()
	root.name = "ByHand"
	p.node.add_child(root)
	# What belongs to the board tips up with it.
	var deck := Node3D.new()
	root.add_child(deck)
	deck.position = BrassLooks.BED if p.kind == BrassData.ROUTER else Vector3.ZERO
	row = {"root": root, "deck": deck, "near": true, "key": "", "step": "", "sound": 0.0, "value": 1.0, "off": 0.0, "spin": 0.0, "since": -9.0, "brush_at": Vector2.ZERO}
	row["item"] = _drawn(deck)
	row["bits"] = _bits(deck)
	if p.kind == BrassData.LATHE:
		row["work"] = _drawn(root)
		row["chisel"] = _drawn(root, BrassLooks.chisel())
		row["dots"] = _many(root, BrassLooks.dot(), BrassLooks.DOTS, _dot_skin())
		row["quill"] = _drawn(root, BrassLooks.quill())
		row["pile"] = []
		for i in 14:
			row.pile.append(_drawn(root))
	else:
		row["board"] = _drawn(deck)
		row["screws"] = []
		for i in 2:
			var body := _drawn(deck, BrassLooks.clamp_body())
			body.position = CLAMPS[i]
			body.rotation.y = PI if i == 0 else 0.0
			row.screws.append(_drawn(deck, BrassLooks.clamp_screw()))
		row["dial"] = _drawn(deck, BrassLooks.dial())
		row["needle"] = _drawn(row.dial, BrassLooks.needle())
		row["lumps"] = _many(deck, BrassLooks.lump(Color.WHITE), BrassWork.ACROSS * BrassWork.DEEP, Scenery.material())
		row["sizes"] = PackedFloat32Array()
		row.sizes.resize(BrassWork.ACROSS * BrassWork.DEEP)
		row["brush"] = _drawn(deck, BrassLooks.brush())
		row["legs"] = _drawn(root, BrassLooks.legs())
	_rows[p.id] = row
	return row


static func _dot_skin() -> StandardMaterial3D:
	if _dots == null:
		_dots = StandardMaterial3D.new()
		_dots.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dots.vertex_color_use_as_albedo = true
		_dots.vertex_color_is_srgb = true
		_dots.no_depth_test = true               # they're drawn on the wood, whatever turns in front of them
		_dots.render_priority = 2
	return _dots


func _drawn(parent: Node3D, mesh: Mesh = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Scenery.material()
	Settings.draw_until(m, NEAR + 6.0)
	parent.add_child(m)
	return m


func _many(parent: Node3D, mesh: Mesh, n: int, skin: Material) -> MultiMeshInstance3D:
	var m := MultiMeshInstance3D.new()
	m.multimesh = MultiMesh.new()
	m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	m.multimesh.mesh = mesh
	m.multimesh.instance_count = n
	for i in n:
		m.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
	m.material_override = skin
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	parent.add_child(m)
	return m


## Shavings and dust that fly.
func _bits(parent: Node3D) -> CPUParticles3D:
	var b := CPUParticles3D.new()
	b.emitting = false
	b.amount = 22
	b.lifetime = 0.75
	b.direction = Vector3(0, 1, 0.8)
	b.spread = 34.0
	b.initial_velocity_min = 0.7
	b.initial_velocity_max = 1.7
	b.angular_velocity_min = -500.0
	b.angular_velocity_max = 500.0
	b.gravity = Vector3(0, -4.6, 0)
	b.scale_amount_min = 0.5
	b.scale_amount_max = 1.1
	b.material_override = Scenery.material()
	b.local_coords = false
	b.visibility_range_end = 20.0
	parent.add_child(b)
	return b


# ------------------------------------------------------------------ one of them

func _live(p: Base.Piece, row: Dictionary, delta: float, cam: Camera3D) -> void:
	var j := BrassWork.job(p)
	if j.is_empty():
		row.root.visible = false
		_slow = 0.0
		return
	row.root.visible = true
	_dress(p, row, j)
	var paw: Array = j.get("paw", [])
	var mine := benches.hands.using(p.id)
	var age := Clock.now - float(paw[1]) if paw.size() == 4 else 99.0
	var busy_ := mine or age < 0.4 and age > -1.0
	if busy_ and not mine:
		_held[int(paw[0])] = Clock.now + 0.35
		var who: Player = benches.world.players.get(int(paw[0]))
		var at := grip_at(p)
		if who != null and not who.local and who._critter != null and at.is_finite():
			ClosePose.arm_to(who._critter, 1, at, 1.0)
	if p.kind == BrassData.LATHE:
		_lathe(p, row, j, mine, busy_, paw, delta, cam)
	else:
		_router(p, row, j, mine, busy_, paw, delta, cam)
	_finished(p, row, j)


## What only changes now and then.
func _dress(p: Base.Piece, row: Dictionary, j: Dictionary) -> void:
	var key := "%s %s %s" % [j.step, j.model, j.colors[0]]
	if row.key == key:
		return
	var fresh: bool = row.key == ""
	row.key = key
	var col := BrassData.color(j.model, j.colors[0])
	if row.step != j.step:
		row.since = Clock.now if not fresh else -9.0
		if not fresh and row.near:
			if j.step == "done":
				Sfx.play_at("fit_click", p.pos + Vector3.UP, -5.0, 1.0, 20.0)
				Sfx.play_at("deed", p.pos + Vector3.UP, -12.0, [0.9, 0.9, 1.05, 1.25][int(j.stars)], 14.0)
			elif j.step == "carve":
				Sfx.play_at("fit_click", p.pos + Vector3.UP, -7.0, 0.8, 16.0)
		row.step = j.step
	row.item.visible = j.step in ["dust", "done"]
	if row.item.visible:
		row.item.mesh = PrintLooks.mesh(PrintData.id(j.model, 3, j.colors))
	for old: Node in row.item.get_children():
		old.queue_free()
	if j.step == "done":
		var box: AABB = row.item.mesh.get_aabb()
		PrintCounter.stars(row.item, Vector3(0, box.end.y + 0.07, 0), int(j.stars))
	if p.kind == BrassData.LATHE:
		row.bits.mesh = BrassLooks.curl(col.lightened(0.12))
		for m: MeshInstance3D in row.pile:
			m.mesh = BrassLooks.curl(col.lightened(0.12))
		row["line_key"] = -1
	else:
		var dust := BrassLooks.dust_color(j.model)
		row.board.mesh = BrassLooks.board(BrassData.metal(j.model))
		row.lumps.multimesh.mesh = BrassLooks.lump(dust)
		row.bits.mesh = BrassLooks.cached("crumb " + dust.to_html(false), func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3.ONE * 0.008, dust, 4, 6))


## It stands up where it was made, with a small hop.
func _finished(p: Base.Piece, row: Dictionary, j: Dictionary) -> void:
	if j.step != "done":
		return
	var t := clampf((Clock.now - float(row.since)) / 0.55, 0.0, 1.0)
	var to := Vector3(0.36, 0.855, 0.02) if p.kind == BrassData.LATHE else Vector3(0, BrassLooks.THICK, 0.02)
	var up := smoothstep(0.0, 0.7, t)
	var squash := 0.14 * sin(t * PI * 2.0) * (1.0 - t)
	row.item.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 * (1.0 - up)) * Basis.from_scale(Vector3(1.0 - squash, 1.0 + squash, 1.0 - squash)), to + Vector3.UP * 0.16 * sin(PI * t))


# ------------------------------------------------------------------ the lathe

func _lathe(p: Base.Piece, row: Dictionary, j: Dictionary, mine: bool, busy_: bool, paw: Array, delta: float, cam: Camera3D) -> void:
	var on: bool = j.step == "turn"
	row.work.visible = on
	row.quill.visible = on
	row.dots.visible = on
	row.chisel.visible = on
	row.spin = lerpf(row.spin, 15.0 if on and busy_ else 0.0, 1.0 - exp(-4.0 * delta))
	var size := (j.line as Array).size() if on else BrassWork.BITS
	for i: int in row.pile.size():                     # what fell lies round its foot
		var m: MeshInstance3D = row.pile[i]
		m.visible = size > (i + 1) * 2
		m.position = Vector3(-0.42 + 0.062 * i + 0.01 * sin(i * 3.1), 0.868, (0.10 if i % 2 else -0.10) + 0.015 * sin(i * 2.3))
		m.rotation = Vector3(0.6 * sin(i * 1.7), i * 1.9, 0.5 * cos(i * 2.9))
	if not on:
		row.bits.emitting = false
		return
	var info: Dictionary = BrassData.THINGS[j.model]
	var foot := BrassLooks.SPIN + Vector3(BrassLooks.FOOT, 0, 0)
	if row.get("line_key") != size:
		row["line_key"] = size
		row.work.mesh = BrassLooks.turned(j.model, j.line, BrassData.color(j.model, j.colors[0]))
	row.work.position = foot
	var end := foot.x + float(info.long)
	row.quill.transform = Transform3D(Basis.from_scale(Vector3(maxf(0.50 - end, 0.01), 1, 1)), Vector3(end, foot.y, 0))
	row.work.rotation.x = fposmod(row.work.rotation.x + row.spin * delta, TAU)
	var value: float = benches.hands.value if mine else (float(paw[2]) if paw.size() == 4 else 1.12)
	row.value = lerpf(row.value, value, 1.0 - exp(-(40.0 if mine else 12.0) * delta))
	# On from what the host said last, for as long as somebody cuts.
	var t := float(j.t)
	if busy_:
		row["run"] = maxf(float(row.get("run", t)), t) if absf(float(row.get("run", t)) - t) < 0.5 else t
		row.run = minf(minf(float(row.run) + delta, t + 0.35), BrassWork.TURN)
	else:
		row["run"] = t
	var along := float(row.run) / BrassWork.TURN
	row.off = float(row.value) - BrassWork.want(j.model, along)
	# The dots lie on the edge of it as you see it, from whichever side you stand.
	var w: Vector3 = (row.root as Node3D).to_local(cam.global_position) - foot
	w = Vector3(0, w.y, w.z).normalized()
	var n := Vector3(0, absf(w.z), -w.y * signf(w.z) if w.z != 0.0 else 0.0).normalized()
	var long: float = info.long
	var thick: float = info.thick
	for i in BrassLooks.DOTS:
		var u := i / float(BrassLooks.DOTS - 1)
		var big := 0.0001 if u < along - 0.012 else (1.35 if u < along + 0.14 else 0.85)
		row.dots.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, n, Vector3.RIGHT.cross(n)).scaled(Vector3.ONE * big), foot + Vector3(u * long, 0, 0) + n * BrassWork.want(j.model, u) * thick))
	var tip := foot + Vector3(along * long, 0, 0) + n * float(row.value) * thick
	if busy_:
		var cuts: bool = row.value < 1.0
		var way := (w + n * 0.10 + Vector3(0.42, 0.05, 0)).normalized()
		var shiver := Vector3(0, 0.0016 * sin(Clock.now * 90.0), 0) * (3.0 if row.off < -BrassWork.RIGHT else 1.0) * float(cuts)
		row.chisel.transform = row.chisel.transform.interpolate_with(Transform3D(Basis.looking_at(-way, n), tip + shiver), 1.0 - exp(-30.0 * delta))
		row.bits.position = tip
		row.bits.direction = (n + w * 0.9).normalized()
		row.bits.emitting = cuts and row.near
	else:
		row.chisel.transform = row.chisel.transform.interpolate_with(Transform3D(Basis(Vector3.UP, 1.35), Vector3(-0.15, 0.992, 0.235)), 1.0 - exp(-8.0 * delta))
		row.bits.emitting = false
	row.sound -= delta
	if row.sound <= 0.0 and busy_ and row.near:
		row.sound = 0.34
		var at := p.pos + Vector3.UP
		if row.off < -BrassWork.RIGHT:
			Sfx.play_at("brass_chatter", at, -8.0, randf_range(0.94, 1.08), 14.0)
		elif row.value < 1.0:
			Sfx.play_at("brass_chisel", at, -10.0 if not BrassData.metal(j.model) else -12.0, randf_range(0.94, 1.06) * (1.35 if BrassData.metal(j.model) else 1.0), 14.0)


# ------------------------------------------------------------------ the router

func _router(p: Base.Piece, row: Dictionary, j: Dictionary, mine: bool, busy_: bool, paw: Array, delta: float, cam: Camera3D) -> void:
	var top := Vector3.UP * BrassLooks.THICK
	# It's tipped towards whoever looks, and lies flat for the router.
	if row.step != row.get("tips_for", ""):
		row["tips_for"] = row.step
		row["side"] = 1.0 if (row.root as Node3D).to_local(cam.global_position).z >= 0.0 else -1.0
	var tip: float = lerpf(float(row.get("tip", 0.0)), TILT * float(row.side) if j.step == "dust" else 0.0, 1.0 - exp(-6.0 * delta))
	row["tip"] = tip
	var edge := Vector3(0, 0, 0.22 * signf(tip))
	row.deck.transform = Transform3D(Basis(Vector3.RIGHT, tip), BrassLooks.BED + edge - Basis(Vector3.RIGHT, tip) * edge)
	row.legs.visible = absf(tip) > 0.03
	row.legs.transform = Transform3D(Basis(Vector3.UP, 0.0 if tip >= 0.0 else PI) * Basis.from_scale(Vector3(1, maxf(0.42 * sin(absf(tip)), 0.01), 1)), BrassLooks.BED)
	var grips: Array = j.get("grips", [])
	var step: String = j.step
	# The clamps: open, on their way down, or tight.
	var now_ := grips.size() if step == "clamp" else 2
	var v: float = (benches.hands.value if mine else (float(paw[2]) if busy_ and paw.size() == 4 else 0.0)) if step == "clamp" else 0.0
	row.value = v if mine else lerpf(row.value if row.value <= 1.0 else 0.0, v, 1.0 - exp(-14.0 * delta))
	for i in 2:
		var tight: float = float(grips[i][1]) if i < grips.size() else (float(row.value) if i == now_ and busy_ else 0.0)
		if step == "done":
			tight = 0.0
		var screw: MeshInstance3D = row.screws[i]
		var high := lerpf(0.055, 0.0, clampf(tight / BrassWork.SNUG, 0.0, 1.0)) - 0.014 * clampf((tight - BrassWork.SNUG) / (1.0 - BrassWork.SNUG), 0.0, 1.0)
		screw.position = screw.position.lerp(Vector3(CLAMPS[i].x, top.y + high, CLAMPS[i].z), 1.0 - exp(-20.0 * delta)) if screw.position != Vector3.ZERO else Vector3(CLAMPS[i].x, top.y + high, 0)
		screw.rotation.y = -tight * 9.0
	# A plank that isn't held well trembles while it's carved.
	var loose := 0.0
	for g: Array in grips:
		loose += float(2 - int(g[0])) * 0.5
	var goes: bool = step == "carve" and float(j.get("rate", 0.0)) > 0.0
	row.board.position = (Vector3(0.0015 * sin(Clock.now * 71.0), 0.0012 * absf(sin(Clock.now * 53.0)), 0.0012 * sin(Clock.now * 63.0)) * loose if goes else Vector3.ZERO)
	row.board.rotation.z = (0.020 if step == "clamp" and now_ == 0 else 0.0) * (1.0 - clampf(float(row.value) * 1.5, 0.0, 1.0) if step == "clamp" else 0.0)
	# The dial over the clamp whose turn it is, its face to you.
	row.dial.visible = step == "clamp"
	if row.dial.visible:
		var i := mini(now_, 1)
		var at: Vector3 = CLAMPS[i] + Vector3(0.0, 0.33, 0)
		var to: Vector3 = (row.deck as Node3D).to_local(cam.global_position) - at
		row.dial.transform = Transform3D(Basis.looking_at(-to.normalized(), Vector3.UP), at)
		row.needle.rotation.z = -BrassLooks.dial_turn(float(row.value))
	_dusty(row, j, mine, busy_, paw, top, delta)
	# The router goes to and fro over it.
	var gantry: Node3D = p.parts.get("gantry")
	if gantry != null:
		var far := BrassWork.done_now(j)
		var to := Vector2(-0.82, 0.0)
		if step == "carve":
			to = Vector2(lerpf(-0.26, 0.26, far) + 0.03 * sin(far * 190.0), 0.16 * sin(far * 64.0))
		gantry.position.x = lerpf(gantry.position.x, to.x, 1.0 - exp(-(9.0 if step == "carve" and far > 0.01 else 2.2) * delta))
		p.parts.spindle.position.z = lerpf(p.parts.spindle.position.z, to.y, 1.0 - exp(-9.0 * delta))
		if goes:
			row.bits.position = Vector3(gantry.position.x, top.y + 0.02, p.parts.spindle.position.z)
			row.bits.direction = Vector3(0, 1, 0.2)
	row.bits.emitting = row.near and (goes or step == "dust" and busy_ and float(row.get("moves", 0.0)) > 0.12)
	if row.item.visible and step == "dust":
		# It lies in the board on its back, half sunk in.
		var box: AABB = row.item.mesh.get_aabb()
		var size := minf(1.25, minf(BrassWork.PLANK.y * 0.94 / box.size.y, BrassWork.PLANK.x * 0.8 / box.size.x))
		var flat := Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(size, size, 0.42))
		row.item.transform = Transform3D(flat, top + Vector3(0, 0.020 - box.end.z * 0.42, box.size.y * size * 0.5))
	row.sound -= delta
	if row.sound <= 0.0 and row.near:
		var at := p.pos + Vector3.UP
		if goes:
			row.sound = 1.7
			Sfx.play_at("router", at, -12.0, 1.1, 18.0)
		elif step == "clamp" and busy_ and row.value > 0.1 and row.value < 0.995:
			row.sound = 0.07 + 0.10 * float(row.value)
			Sfx.play_at("brass_ratchet", at, -14.0, 0.9 + 0.5 * float(row.value), 12.0)
		elif step == "dust" and busy_ and float(row.get("moves", 0.0)) > 0.12:
			row.sound = 0.26
			Sfx.play_at("brass_sweep", at, -10.0, randf_range(0.9, 1.15), 12.0)


func _dusty(row: Dictionary, j: Dictionary, mine: bool, busy_: bool, paw: Array, top: Vector3, delta: float) -> void:
	var step: String = j.step
	row.brush.visible = step == "dust"
	var far := BrassWork.done_now(j)
	var left := int(j.get("dust", 0))
	var was: Vector2 = row.brush_at
	if step == "dust":
		var to: Vector2 = benches.hands.brush if mine else (Vector2(paw[2], paw[3]) if paw.size() == 4 else Vector2(0.0, 0.16))
		row.brush_at = was.lerp(to, 1.0 - exp(-(34.0 if mine else 10.0) * delta))
		var moved: Vector2 = row.brush_at - was
		row["moves"] = lerpf(float(row.get("moves", 0.0)), moved.length() / maxf(delta, 0.001), 0.2)
		if mine:                                  # what the host will say in a moment
			if absf(Clock.now - float(row.get("heard", -9.0))) > 0.7:      # now and then the host is right
				row["heard"] = Clock.now
				row["ahead"] = left
			row["ahead"] = BrassWork.swept(int(row.get("ahead", BrassWork.ALL)) & left, was, row.brush_at)
			left = row.ahead
		else:
			row["ahead"] = left
		var lift := 0.0 if busy_ else 0.05
		row.brush.position = row.brush.position.lerp(top + Vector3(row.brush_at.x, 0.006 + lift, row.brush_at.y), 1.0 - exp(-30.0 * delta))
		row.brush.rotation = Vector3(0.10, 0.25, clampf(moved.x / maxf(delta, 0.001) * 0.35, -0.5, 0.5))
		row.bits.position = top + Vector3(row.brush_at.x, 0.02, row.brush_at.y)
		row.bits.direction = Vector3(moved.x, 0.02, moved.y).normalized()
	else:
		row["ahead"] = BrassWork.ALL
	row.lumps.visible = step in ["carve", "dust", "done"]
	for i: int in row.sizes.size():
		var at := BrassWork.patch(i)
		var want := 0.0
		if step == "carve":                           # it piles up where the router has been
			want = clampf((far * 1.15 - (at.x / BrassWork.PLANK.x + 0.5)) * 5.0, 0.0, 1.0)
		elif step == "dust":
			want = float(left & (1 << i) != 0)
		var size: float = lerpf(row.sizes[i], want, 1.0 - exp(-12.0 * delta))
		row.sizes[i] = size
		row.lumps.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3(1.0, 0.8 + 0.2 * sin(i * 2.9), 1.0) * maxf(size, 0.0001)), top + Vector3(at.x, 0.004, at.y)))
