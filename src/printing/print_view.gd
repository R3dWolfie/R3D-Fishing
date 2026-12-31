class_name PrintView
extends Node3D
## Draws what goes on at the shop's printers on this computer. Everything here is worked out from the piece's own
## data, so whoever comes in late sees the same as everybody else.

const NEAR := 32.0
const LIVE := 14.0
const LOOK_EVERY := 0.4
const ROWS := 8                      # the first layer goes to and fro so many times
const LAID := 0.0035                 # how high a good line stands on the bed

var printers: Printers
var _rows := {}                      # piece id -> what's drawn for it
var _slow := 0.0
var _held := {}                      # peer -> until when their paw is on a knob
static var _skin: ShaderMaterial


func _ready() -> void:
	process_priority = 64             # after bodies, paws come last


func reset() -> void:
	_rows.clear()                      # the nodes go with their pieces
	_held.clear()


static func skin() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://shaders/print_grow.gdshader")
	return _skin


## Is somebody else's paw on a knob right now?
func busy(peer: int) -> bool:
	return Clock.now < float(_held.get(peer, -1.0)) and Clock.now > float(_held.get(peer, -1.0)) - 1.0


## Where a paw goes on the knob, in the world.
func knob_at(p: Base.Piece) -> Vector3:
	return p.parts.knob.global_transform * Vector3(0, -0.02, 0.05) if p != null and p.parts.has("knob") else Vector3.INF


## How far the knob is off at that printer, as it looks here: above 0 is too high.
func off(p: Base.Piece) -> float:
	return float(_rows.get(p.id, {}).get("off", 0.0))


# ------------------------------------------------------------------ all of them

func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or printers.world.me == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = LOOK_EVERY
		_look_around(cam.global_position)
	for id: int in _rows:
		var p: Base.Piece = printers.base.pieces.get(id)
		if p != null and is_instance_valid(_rows[id].root) and p.parts.has("shake"):
			_live(p, _rows[id], delta)


func _look_around(eye: Vector3) -> void:
	printers.world.neighbours.rooms.index()
	var seen := {}
	for p: Base.Piece in printers.world.neighbours.rooms.kinds.get(PrintData.PRINTER, []):
		var far := p.pos.distance_to(eye)
		if far > NEAR or p.node == null or not p.parts.has("shake"):
			continue
		seen[p.id] = true
		_row(p).near = far < LIVE
		var grid: Power.Grid = printers.base.power._grid_of.get(p.id)
		PowerLooks.bulb(p, grid != null and PowerWords.supplied(grid), printers.base.power._meters.get(p.id, Vector4i.ZERO))
	for id: int in _rows.keys():
		if not seen.has(id):
			if is_instance_valid(_rows[id].root):
				_rows[id].root.queue_free()
			_rows.erase(id)


func _row(p: Base.Piece) -> Dictionary:
	var row: Dictionary = _rows.get(p.id, {})
	if row.is_empty() or not is_instance_valid(row.root) or row.root.get_parent() != p.parts.shake:
		var root := Node3D.new()
		root.name = "Print"
		p.parts.shake.add_child(root)
		row = {"root": root, "near": true, "poops": [], "key": "", "line_key": "", "nozzle": Vector3(0, 0.24, 0), "sound": 0.0, "value": 0.0, "step": "", "tilt": 0.0, "bits": []}
		row["line"] = _drawn(root)
		row["tip"] = _drawn(root)
		row["model"] = _drawn(root)
		row["noodles"] = _drawn(root)
		row["drop"] = _drawn(root)
		row["feed"] = [_drawn(root), _drawn(root)]
		_rows[p.id] = row
	return row


func _drawn(parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.material_override = skin()
	m.hide()
	Settings.draw_until(m, NEAR + 6.0)
	parent.add_child(m)
	return m


# ------------------------------------------------------------------ one of them

## Half of the ground the first layer covers.
static func ground(model: String) -> Vector2:
	return [Vector2.ZERO, Vector2(0.115, 0.115), Vector2(0.165, 0.155), Vector2(0.255, 0.215)][int(PrintData.MODELS[model].big)]


## Where the nozzle is after that part of the first layer, seen from the middle of the bed. It begins at the
## front, so what's done lies in full view.
static func path(model: String, far: float) -> Vector2:
	var g := ground(model)
	var at := clampf(far, 0.0, 0.99999) * ROWS
	var row := floori(at)
	var along := (at - row) * 2.0 - 1.0
	return Vector2(g.x * along * (1.0 if row % 2 == 0 else -1.0), lerpf(g.y, -g.y, row / float(ROWS - 1)))


func _live(p: Base.Piece, row: Dictionary, delta: float) -> void:
	var lvl: int = p.parts.level
	var j := PrintWork.job(p)
	var step: String = j.get("step", "")
	var on: bool = step != "" and step != "done" and float(j.get("rate", 0.0)) > 0.0
	var c := PrintData.color(j.colors[0]) if step else Color.WHITE
	var t := PrintWork.now(j, "t") if step else 0.0
	_dress(p, row, j, step, c)
	# Where the nozzle wants to be, seen from the middle of the bed.
	var to := Vector3(-0.10, 0.30, 0.0)
	var quick := 9.0
	match step:
		"squirt":
			to = Vector3(PrinterLooks.bucket_at(lvl).x - PrinterLooks.CX, 0.10, 0.0)
			quick = 6.0
		"first":
			to = _first(p, row, j, lvl, c, delta)
			quick = 60.0 if row.busy else 9.0
		"grow", "loose", "noodles":
			to = _up(p, row, j, step, t, on)
			quick = 14.0
		"done":
			_line(row, j.model, j.line, c)
			to = Vector3(-0.10, minf(0.60, PrintLooks.tall(j.model) + 0.12), 0.0)
			quick = 3.0
	if on or step == "done" or step == "":
		row.nozzle = (row.nozzle as Vector3).lerp(to, 1.0 - exp(-quick * delta))
	_place(p, row, lvl, on, step)
	_squirt(p, row, step, t, c, lvl)
	_wobble(p, row, lvl, on, step)
	if row.near:
		_sounds(p, row, step, on, delta)


## What only changes now and then.
func _dress(p: Base.Piece, row: Dictionary, j: Dictionary, step: String, c: Color) -> void:
	var fresh: bool = row.key == ""
	var bucket := PrintWork.bucket(p)
	var key := "%s %s %s %s" % [step, j.get("model", ""), "+".join(PackedStringArray(j.get("colors", []))), "+".join(PackedStringArray(bucket))]
	if row.key == key:
		return
	row.key = key
	if row.step != step:
		if not fresh and row.near:
			match step:
				"done": Sfx.play_at("fit_click", p.pos + Vector3.UP, -3.0, 1.2, 20.0)
				"loose": row.sound = 0.0
				"grow" when row.step == "first" and row.near:
					Sfx.play_at("deed", p.pos + Vector3.UP, -12.0, [0.9, 0.9, 1.05, 1.25][int(j.get("stars", 1))], 14.0)
		row.step = step
		row["since"] = Clock.now
	# The spools, the bucket.
	for i: int in p.parts.spools.size():
		var spool: MeshInstance3D = p.parts.spools[i]
		var colors: Array = j.get("colors", [PrintData.PLAIN])
		spool.mesh = PrinterLooks.spool(PrintData.color(colors[mini(i, colors.size() - 1)]))
	while row.poops.size() < bucket.size():
		row.poops.append(_drawn(row.root))
	for i: int in row.poops.size():
		var m: MeshInstance3D = row.poops[i]
		m.visible = i < bucket.size()
		if m.visible:
			m.mesh = PrintLooks.squirt(PrintData.color(bucket[i]))
			m.scale = Vector3.ONE * 1.6
			m.position = PrinterLooks.bucket_at(p.parts.level) + PrinterLooks.heap(i)
			m.rotation = Vector3(0.25 * sin(i * 2.1), i * 1.3, 0.25 * cos(i * 1.7))
	# What's on the bed.
	var model: MeshInstance3D = row.model
	model.visible = step in ["grow", "loose", "noodles", "done"]
	if model.visible:
		model.mesh = PrintLooks.mesh(PrintData.id(j.model, 3, j.colors))
		model.set_instance_shader_parameter("fresh", c.lightened(0.08))
	row.line.visible = step in ["first", "grow", "loose", "noodles", "done"]
	row.tip.visible = false
	row.noodles.visible = step == "noodles"
	if row.get("lamp") != null:
		row.lamp.queue_free()
		row.lamp = null
	if step == "done":
		row["lamp"] = PrintLooks.light(printers.base, row.model, PrintData.id(j.model, 3, j.colors))


# ------------------------------------------------------------------ the first layer

## Draws the line as it comes out, squished or not. Gives where the nozzle is.
func _first(p: Base.Piece, row: Dictionary, j: Dictionary, lvl: int, c: Color, delta: float) -> Vector3:
	var knob: Array = j.get("knob", [])
	var mine := printers.hands.turning(p.id)
	var age := Clock.now - float(knob[1]) if knob.size() == 3 else 99.0
	row["busy"] = mine or age < 0.4 and age > -1.0
	var value: float = printers.hands.value if mine else (float(knob[2]) if knob.size() == 3 else 0.0)
	row.value = lerpf(row.value, value, 1.0 - exp(-(40.0 if mine else 12.0) * delta))
	if row.busy and knob.size() == 3 and not mine:
		_held[int(knob[0])] = Clock.now + 0.35
		var who: Player = printers.world.players.get(int(knob[0]))
		if who != null and not who.local and who._critter != null:
			ClosePose.arm_to(who._critter, 1, knob_at(p), 1.0)
	# On from what the host said last, for as long as somebody turns.
	var t := float(j.t)
	if row.busy and float(j.get("rate", 0.0)) > 0.0:
		row["run"] = maxf(float(row.get("run", t)), t) if absf(float(row.get("run", t)) - t) < 0.5 else t
		row.run = minf(minf(float(row.run) + delta, t + 0.35), PrintWork.FIRST)
	else:
		row["run"] = t
	t = row.run
	var far := t / PrintWork.FIRST
	var off: float = row.value - PrintWork.want(j, t, lvl)
	var line: Array = j.line
	_line(row, j.model, line, c)
	# The bit that is being laid right now, up to the nozzle.
	var at := path(j.model, far)
	var bit := line.size()
	var tip: MeshInstance3D = row.tip
	tip.visible = bit < PrintWork.BITS and far > bit / float(PrintWork.BITS) and (row.busy or t > 0.0)
	var up := LAID + clampf(off, -0.1, 1.2) * 0.050
	if tip.visible:
		var k := MeshKit.new()
		_bit(k, j.model, bit, PrintWork.lies(off), c, far)
		if off > PrintWork.RIGHT:            # it hangs from the nozzle like string
			var from := Vector3(at.x, LAID, at.y)
			var sway := sin(Clock.now * 9.0) * 0.010
			PrintLooks.thread(k, [Vector3(at.x, up, at.y), from + Vector3(sway, (up - LAID) * 0.5, sway * 0.6), from + Vector3(-sway, 0.0, 0.004)], 0.0046, c)
		tip.visible = not k.verts.is_empty()
		if tip.visible:
			tip.mesh = k.commit()
	row["off"] = off
	return Vector3(at.x, up, at.y)


## All the bits so far.
func _line(row: Dictionary, model: String, line: Array, c: Color) -> void:
	var key := "%s %d %s" % [model, line.size(), c.to_html(false)]
	if row.line_key == key:
		return
	row.line_key = key
	row.line.mesh = null
	if line.is_empty():
		return
	var k := MeshKit.new()
	for i in line.size():
		_bit(k, model, i, int(line[i]), c)
	if not k.verts.is_empty():
		row.line.mesh = k.commit()


## One bit of the first layer. Just right it's a flat ribbon that touches its neighbours. Too high it lies in
## loops, too low it's scraped to a thin smear with crumbs beside it.
static func _bit(k: MeshKit, model: String, i: int, how: int, c: Color, up_to := 1.0) -> void:
	var from_t := i / float(PrintWork.BITS)
	var to_t := minf((i + 1) / float(PrintWork.BITS), up_to)
	if to_t - from_t < 0.0008:
		return
	var each := PrintWork.BITS / ROWS
	var a2 := path(model, from_t + 0.00001)
	var b2 := path(model, to_t - 0.00001)
	var a := Vector3(a2.x, 0, a2.y)
	var b := Vector3(b2.x, 0, b2.y)
	var way := (b - a).normalized()
	var side := Vector3(0, 0, 1)
	var wide := ground(model).y * 2.0 / (ROWS - 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 71 + 5
	if how == 0:
		var col := c.lightened(0.05) if (i / each) % 2 else c.darkened(0.05)
		var half := wide * 0.515
		var top := LAID + 0.0004 * (i % 2)
		var over := way * 0.0015
		a -= over
		b += over
		for s: float in [-1.0, 1.0]:              # a soft ribbon: flat on top, round at the edges
			var e0 := side * half * s
			var e1 := side * half * 0.80 * s
			k.quad_out(a + e0, b + e0, b + e1 + Vector3.UP * top, a + e1 + Vector3.UP * top, col.darkened(0.10), (a + b) * 0.5)
		k.quad_out(a - side * half * 0.80 + Vector3.UP * top, b - side * half * 0.80 + Vector3.UP * top, b + side * half * 0.80 + Vector3.UP * top, a + side * half * 0.80 + Vector3.UP * top, col, (a + b) * 0.5)
		if i % each == each - 1 and up_to >= 1.0 or i % each == 0:      # a round turn at both ends of a row
			var end := (b if i % each == each - 1 else a) - way * 0.001
			k.blob(end + Vector3.UP * 0.0005, Vector3(half * 0.7, top - 0.0008, half * 0.92), col, 4, 9)
	elif how > 0:
		var loops := 1.0 + how
		var r := wide * (0.20 + 0.14 * how)
		var points: Array = []
		var n := 9 + how * 6
		var part := (to_t - from_t) * PrintWork.BITS
		for m in maxi(3, ceili(n * part)) + 1:
			var u := minf(m / float(n), part)
			var turn := u * TAU * loops + i * 0.9
			points.append(a.lerp(b, u / part) + side * (r * sin(turn) + wide * 0.2 * sin(i * 1.7)) + way * r * 0.8 * (cos(turn) - cos(i * 0.9)) + Vector3.UP * (0.0065 + 0.0030 * how * (1.0 + sin(turn * 0.5 + i))))
		PrintLooks.thread(k, points, 0.0050, c.lightened(0.04))
	else:
		var col := c.lerp(PrinterLooks.SLATE, [0.0, 0.22, 0.42, 0.60][-how])
		var half: float = wide * [0.0, 0.34, 0.24, 0.15][-how]
		var ragged := 6
		for m in ragged:
			var u0 := a.lerp(b, m / float(ragged))
			var u1 := a.lerp(b, (m + 0.92 - 0.16 * -how) / float(ragged))
			var h0 := half * rng.randf_range(0.6, 1.15)
			var h1 := half * rng.randf_range(0.6, 1.15)
			var up := Vector3.UP * (0.0012 + 0.0002 * (m % 2))
			k.quad_out(u0 - side * h0 + up, u1 - side * h1 + up, u1 + side * h1 + up, u0 + side * h0 + up, col if m % 2 else col.darkened(0.08), u0 + Vector3.DOWN)
		for m in -how + 1:                         # curled crumbs pushed aside
			var u := a.lerp(b, rng.randf()) + side * wide * rng.randf_range(0.30, 0.46) * (1.0 if m % 2 else -1.0)
			k.blob(u + Vector3.UP * 0.004, Vector3(0.12, 0.10, 0.10) * wide * rng.randf_range(0.8, 1.3), c.darkened(0.06), 4, 6)


# ------------------------------------------------------------------ going up

func _up(_p: Base.Piece, row: Dictionary, j: Dictionary, step: String, t: float, on: bool) -> Vector3:
	var high := PrintLooks.tall(j.model)
	var done := clampf(PrintWork.now(j, "done") if step == "grow" else float(j.done), 0.0, 1.0)
	_line(row, j.model, j.line, PrintData.color(j.colors[0]))
	var layer: float = [0.0, 0.0115, 0.0145, 0.018][int(PrintData.MODELS[j.model].big)] * 0.5
	var cut := maxf(ceilf(done * high / layer) * layer - layer * 0.02, layer * 0.5)
	var model: MeshInstance3D = row.model
	model.set_instance_shader_parameter("cut", cut)
	var g := ground(j.model)
	var now := Clock.now if on else float(row.get("paused", 0.0))
	row["paused"] = now
	var narrow := lerpf(0.62, 0.25, done)
	var to := Vector3(g.x * narrow * sin(now * 5.1), cut + LAID + 0.002, g.y * narrow * sin(now * 3.7 + 0.8))
	if step == "noodles":
		var out := t / PrintWork.PILE
		var c := PrintData.color(j.colors[0])
		row.noodles.mesh = PrintLooks.noodles(PrintWork.takes(j.model), c, clampf(out, 0.08, 1.0))
		to = Vector3(g.x * 0.5 * sin(now * 2.3), cut * 0.6 + 0.14, g.y * 0.4 * sin(now * 1.7))
	return to


## Puts bed, beam and head where the nozzle is.
func _place(p: Base.Piece, row: Dictionary, lvl: int, on: bool, step: String) -> void:
	var n: Vector3 = row.nozzle
	var slides := lvl < 3                       # on the small ones the bed goes to and fro, on the big one the bar
	var bed := Vector3(PrinterLooks.CX, PrinterLooks.BED, -n.z if slides else 0.0)
	var tip := Vector3(PrinterLooks.CX + n.x, PrinterLooks.BED + n.y, 0.0 if slides else n.z)
	p.parts.bed.position = bed
	p.parts.head.position = tip
	p.parts.beam.position = Vector3(PrinterLooks.CX, tip.y + 0.082, tip.z + PrinterLooks.BACK)
	p.parts.knob.basis = PrinterLooks.knob_turn(row.value)
	for i: int in p.parts.spools.size():
		var spool: MeshInstance3D = p.parts.spools[i]
		if on and step != "loose":
			spool.rotation.x += get_process_delta_time() * (0.9 if step == "grow" else 1.6)
		# The filament on its way from the spool to the head.
		var feed: MeshInstance3D = row.feed[i] if i < 2 else null
		feed.visible = step != "" and step != "done" and i < maxi(1, PrintWork.job(p).get("colors", []).size())
		if feed.visible:
			var c := PrintData.color(PrintWork.job(p).colors[i])
			feed.mesh = _cord(c)
			var a: Vector3 = spool.position + Vector3(0, 0, 0.060)
			var b := tip + Vector3(-0.012 + 0.024 * i, 0.128, -0.034)
			feed.position = b
			feed.basis = Basis(Quaternion(Vector3.UP, (a - b).normalized())) * Basis.from_scale(Vector3(1, a.distance_to(b), 1))
	row.line.position = bed
	row.tip.position = bed
	for m: MeshInstance3D in [row.model, row.noodles]:
		m.position = bed + Vector3.UP * LAID
	row.noodles.position += Vector3(-0.02, 0, 0.06)          # in front of what fell over, for all to see
	row.noodles.scale = Vector3.ONE * 1.5


static func _cord(c: Color) -> ArrayMesh:
	return PrinterLooks._part("cord " + c.to_html(false), func(k: MeshKit) -> void: k.rod(Vector3.ZERO, Vector3.UP, 0.005, 0.005, 7, c, false))


# ------------------------------------------------------------------ the little squirt

func _squirt(p: Base.Piece, row: Dictionary, step: String, t: float, c: Color, lvl: int) -> void:
	var drop: MeshInstance3D = row.drop
	drop.visible = step == "squirt" and t > 0.55
	if not drop.visible:
		row["fell"] = step == "squirt" and row.get("fell", false)
		return
	drop.mesh = PrintLooks.squirt(c)
	var into := PrinterLooks.bucket_at(lvl) + PrinterLooks.heap(mini(PrintWork.bucket(p).size(), PrintWork.BUCKET - 1))
	var from: Vector3 = p.parts.head.position + Vector3(0, -0.062, 0)
	var grown := smoothstep(0.55, 1.15, t)
	var fall := clampf((t - 1.2) / 0.34, 0.0, 1.0)
	drop.position = from.lerp(into, fall * fall)
	drop.position.y = lerpf(from.y, into.y, fall * fall)
	var squash := 0.0 if fall < 1.0 else 0.4 * exp(-(t - 1.54) * 12.0)
	drop.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash) * 1.6 * maxf(grown, 0.05)
	drop.rotation.y = t * 3.0 * (1.0 - fall)
	if fall >= 1.0 and not row.get("fell", false):
		row["fell"] = true
		if row.near:
			Sfx.play_at("goods_plop", p.pos + Vector3.UP * 0.4, -7.0, 1.6, 12.0)


# ------------------------------------------------------------------ shaking and squeaking

func _wobble(p: Base.Piece, row: Dictionary, lvl: int, on: bool, step: String) -> void:
	var shake: Node3D = p.parts.shake
	var much: float = [0.0, 1.0, 0.16, 0.05][lvl] * (1.0 if on else 0.0)
	row["much"] = lerpf(float(row.get("much", 0.0)), much, 0.1)
	var now := Clock.now
	var m: float = row.much
	shake.rotation = Vector3(0.006 * sin(now * 13.0), 0.004 * sin(now * 9.0), 0.014 * sin(now * 10.3)) * m
	shake.position = Vector3(0.003 * sin(now * 21.0), 0.003 * absf(sin(now * 17.0)), 0) * m
	var model: MeshInstance3D = row.model
	var tilt := 0.0
	if step == "loose":
		var since := clampf(PrintWork.now(PrintWork.job(p), "t"), 0.0, PrintWork.LOOSE)
		tilt = lerpf(0.10, 0.30, since / PrintWork.LOOSE)
	elif step == "noodles":
		model.basis = Basis(Vector3.BACK, -0.42) * Basis(Vector3.RIGHT, 0.10)
		return
	row.tilt = lerpf(row.tilt, tilt, 0.12)
	# After a pat it gives one more small shake and stands.
	var pat := Clock.now - float(row.get("pat", -9.0))
	var after := 0.10 * exp(-pat * 6.0) * sin(pat * 30.0) if pat >= 0.0 and pat < 1.0 else 0.0
	model.basis = Basis(Vector3.BACK, row.tilt * sin(now * 9.0) + after) * Basis(Vector3.RIGHT, row.tilt * 0.5 * sin(now * 7.1 + 1.0))
	row.line.rotation = Vector3.ZERO


func _sounds(p: Base.Piece, row: Dictionary, step: String, on: bool, delta: float) -> void:
	row.sound -= delta
	if row.sound > 0.0 or not on:
		return
	var at := p.pos + Vector3.UP * 0.8
	match step:
		"squirt":
			row.sound = 9.0
			Sfx.play_at("print_squirt", at, -5.0, randf_range(0.95, 1.08), 16.0)
		"first":
			row.sound = 0.05
			if row.busy:
				row.sound = 0.42
				if float(row.off) < -PrintWork.RIGHT:
					Sfx.play_at("print_scrape", at, -9.0 + 4.0 * minf(1.0, -float(row.off)), randf_range(0.92, 1.1), 14.0)
				elif float(row.off) <= PrintWork.RIGHT:
					Sfx.play_at("tick", at, -20.0, 1.5, 10.0)
		"grow", "noodles":
			row.sound = 1.2
			Sfx.play_at("print", at, [0.0, -10.0, -13.0, -15.0][p.parts.level], [0.0, 0.82, 1.0, 1.12][p.parts.level], 18.0)
		"loose":
			row.sound = 0.9
			Sfx.play_at("print_loose", at, -3.0, randf_range(0.94, 1.10), 26.0)


@rpc("authority", "reliable", "call_local")
func settled(id: int) -> void:
	var p: Base.Piece = printers.base.pieces.get(id)
	if p == null or Net.dedicated or not _rows.has(id):
		return
	_rows[id]["pat"] = Clock.now
	Sfx.play_at("hug", p.pos + Vector3.UP * 0.8, -4.0, 1.2, 16.0)


@rpc("authority", "reliable", "call_local")
func better(id: int) -> void:
	var p: Base.Piece = printers.base.pieces.get(id)
	if p == null or Net.dedicated or p.node == null:
		return
	Sfx.play_at("unwrap", p.pos + Vector3.UP, -2.0, 1.0, 26.0)
	var n := p.node
	n.scale = Vector3(1.08, 0.86, 1.08)
	n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
