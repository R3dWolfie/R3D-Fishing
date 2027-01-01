class_name ArcadeLooks
extends RefCounted
## Two chubby cabinets with round shoulders: one in the colours of deep water with a fish on top, a
## wider one the colour of sand with a crab. The screen is a real picture, see Arcade.paint.

const HIGH := 0.50                  # of the screen
const LONG := HIGH * 96.0 / 72.0
const LEAN := 0.16                  # the screen looks up a little
const SCREEN := Vector3(0, 1.185, 0.095)
const PANEL := Vector3(0, 0.80, 0.27)
const SHELL := {FairData.HOOK: Color("3f8f9c"), FairData.CRABS: Color("e6b56c")}
const TRIM := {FairData.HOOK: Color("f6cf7a"), FairData.CRABS: Color("e8705c")}
const PALE := Color("fff0d2")
const INK := Color("352b40")
const STICKS := {FairData.HOOK: [Vector3(-0.17, 0, 0)], FairData.CRABS: [Vector3(-0.52, 0, 0), Vector3(0.20, 0, 0)]}
const BUTTONS := {FairData.HOOK: [Vector3(0.17, 0, 0.0)], FairData.CRABS: [Vector3(-0.22, 0, 0.0), Vector3(0.50, 0, 0.0)]}

static var _mesh := {}


static func _once(key: String, build_it: Callable, soft := true) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		if soft:
			k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


static func build(k: MeshKit, kind: String) -> bool:
	if not kind in FairData.CABINETS:
		return false
	body(k, kind)
	marquee(k, kind)
	for i in Arcade.STANDS[kind].size():
		WheelLooks._join(k, _stick, _on_panel(STICKS[kind][i]))
		WheelLooks._join(k, _button, _on_panel(BUTTONS[kind][i]))
	return true


static func half(kind: String) -> float:
	return 0.48 if kind == FairData.HOOK else 0.68


static func screen_at(_kind: String) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -LEAN), SCREEN)


static func _on_panel(at: Vector3) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, 0.30)
	return Transform3D(turn, PANEL + turn * (at + Vector3.UP * 0.048))


# ------------------------------------------------------------------ shapes

## The side of a cabinet from behind round to the front, as [z, y]: a belly, a shelf, a brow.
const SIDE := [[-0.38, 0.06], [-0.40, 0.30], [-0.40, 1.30], [-0.36, 1.58], [-0.24, 1.70], [0.00, 1.73], [0.20, 1.70], [0.27, 1.62], [0.25, 1.53], [0.12, 1.49], [0.045, 1.44], [0.09, 0.90], [0.20, 0.84], [0.40, 0.77], [0.43, 0.70], [0.38, 0.61], [0.29, 0.50], [0.28, 0.20], [0.31, 0.06]]


## The same line with its corners cut round.
static func _rounder(line: Array, closed: bool, times := 2) -> Array:
	for n in times:
		var out: Array = [] if closed else [line[0]]
		for i in line.size() - (0 if closed else 1):
			var a: Variant = line[i]
			var b: Variant = line[(i + 1) % line.size()]
			out.append(a * 0.78 + b * 0.22)
			out.append(a * 0.22 + b * 0.78)
		if not closed:
			out.append(line[-1])
		line = out
	return line


static func body(k: MeshKit, kind: String) -> void:
	var w := half(kind)
	var col: Color = SHELL[kind]
	var trim: Color = TRIM[kind]
	# Slices from left to right, the outer ones a bit smaller, so every edge is round.
	var rows := [[-w, 0.93], [-w + 0.02, 0.97], [-w + 0.06, 1.0], [w - 0.06, 1.0], [w - 0.02, 0.97], [w, 0.93]]
	var heart := Vector2(-0.06, 0.88)
	var side := _rounder(SIDE.map(func(v: Array) -> Vector2: return Vector2(v[0], v[1])), true)
	var rings: Array = rows.map(func(row: Array) -> Array: return side.map(func(v: Vector2) -> Vector3:
		var at := heart + (v - heart) * float(row[1])
		return Vector3(row[0], at.y, at.x)))
	for j in rings.size() - 1:
		for i in side.size():
			var n := (i + 1) % side.size()
			var mid: Vector2 = (side[i] + side[n]) * 0.5
			var paint := INK if mid.y > 0.915 and mid.y < 1.49 and mid.x > -0.1 else (col.darkened(0.12) if mid.y > 0.08 and mid.y < 0.74 and mid.x > 0.2 else col)
			k.tri(rings[j][i], rings[j][n], rings[j + 1][i], paint)
			k.tri(rings[j][n], rings[j + 1][n], rings[j + 1][i], paint)
	for end: int in [0, rings.size() - 1]:
		var mid := Vector3(rows[end][0], heart.y, heart.x)
		for i in side.size():
			var n := (i + 1) % side.size()
			if end == 0:
				k.tri(mid, rings[end][n], rings[end][i], col)
			else:
				k.tri(mid, rings[end][i], rings[end][n], col)
	# Round cheeks left and right of the screen, and feet.
	for s: float in [-1.0, 1.0]:
		var edge: Array[Vector3] = []
		for v: Vector2 in _rounder(SIDE.slice(6, 15).map(func(v: Array) -> Vector2: return Vector2(v[0], v[1])), false):
			edge.append(Vector3(s * (w - 0.005), v.y, v.x + 0.005))
		_tube(k, edge, 0.036, trim)
		k.rod(Vector3(s * (w - 0.12), 0.045, -0.33), Vector3(s * (w - 0.12), 0.045, 0.25), 0.055, 0.055, 11, INK)
		for i in 3:                          # bubbles or shells on the side
			k.blob(Vector3(s * (w + 0.002), 0.50 + i * 0.30, -0.12 + 0.07 * (i % 2)), Vector3(0.012, 0.085 - 0.018 * i, 0.085 - 0.018 * i), trim if i % 2 else PALE, 5, 14)
	# A frame round the screen.
	var at := screen_at(kind)
	var corners: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -0.86), Vector2(-0.93, -1), Vector2(0.93, -1), Vector2(1, -0.86), Vector2(1, 0.86), Vector2(0.93, 1), Vector2(-0.93, 1), Vector2(-1, 0.86), Vector2(-1, -0.86)]:
		corners.append(at * Vector3(c.x * (LONG * 0.5 + 0.018), c.y * (HIGH * 0.5 + 0.018), 0.004))
	Homely._path(k, corners, 0.022, PALE)
	# The shelf for the paws.
	RoundLooks._board(k, PANEL, Vector3(w * 2.0 - 0.06, 0.075, 0.30), 0.10, 0.032, PALE, Basis(Vector3.RIGHT, 0.30))
	# A slot for coins and the little door they come out of.
	for i in Arcade.STANDS[kind].size():
		var x: float = (Arcade.STANDS[kind][i] as Vector3).x
		k.blob(Vector3(x, 0.60, 0.345), Vector3(0.055, 0.045, 0.030), WheelLooks.BRASS, 6, 13)
		k.box(Vector3(x, 0.60, 0.374), Vector3(0.010, 0.046, 0.010), INK)
	Homely._soft(k, Vector3(0, 0.33, 0.285), Vector3(0.34, 0.24, 0.05), 0.022, trim)
	k.blob(Vector3(0.11, 0.33, 0.320), Vector3.ONE * 0.022, WheelLooks.BRASS, 5, 11)


## A smooth bend round the side of a cabinet. All of it lies in one plane.
static func _tube(k: MeshKit, line: Array[Vector3], r: float, col: Color, sides := 10) -> void:
	var rings: Array = []
	for i in line.size():
		var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var up := way.cross(Vector3.RIGHT)
		rings.append(range(sides).map(func(j: int) -> Vector3: return line[i] + (Vector3.RIGHT * cos(TAU * j / sides) + up * sin(TAU * j / sides)) * r))
	for i in line.size() - 1:
		for j in sides:
			var n := (j + 1) % sides
			k.quad_out(rings[i][j], rings[i][n], rings[i + 1][n], rings[i + 1][j], col, (line[i] + line[i + 1]) * 0.5)
	for end: Vector3 in [line[0], line[-1]]:
		k.blob(end, Vector3.ONE * r * 1.15, col, 6, 12)


static func marquee(k: MeshKit, kind: String) -> void:
	var at := Vector3(0, 1.76, 0.02)
	if kind == FairData.HOOK:
		# A round fish, glad to be up here.
		k.blob(at + Vector3(0, 0.06, 0), Vector3(0.19, 0.135, 0.115), Color("f39a4a"), 10, 20)
		for s: float in [-1.0, 1.0]:
			k.blob(at + Vector3(0.11, 0.095, s * 0.088), Vector3(0.034, 0.038, 0.022), Color.WHITE, 6, 12)
			k.blob(at + Vector3(0.122, 0.095, s * 0.104), Vector3(0.018, 0.022, 0.012), INK, 5, 10)
			k.blob(at + Vector3(-0.02, 0.03, s * 0.112), Vector3(0.065, 0.040, 0.020), Color("f8d25c"), 5, 11)
			k.blob(at + Vector3(-0.235, 0.06 + s * 0.055, 0), Vector3(0.062, 0.062, 0.028), Color("f8d25c"), 6, 12)
		k.blob(at + Vector3(0, 0.185, 0), Vector3(0.085, 0.050, 0.022), Color("f8d25c"), 5, 12)
	else:
		k.blob(at + Vector3(0, 0.045, 0), Vector3(0.21, 0.115, 0.135), Color("e8604f"), 10, 20)
		for s: float in [-1.0, 1.0]:
			k.rod(at + Vector3(s * 0.065, 0.13, 0.05), at + Vector3(s * 0.075, 0.20, 0.06), 0.014, 0.014, 7, Color("e8604f"))
			k.blob(at + Vector3(s * 0.076, 0.222, 0.064), Vector3.ONE * 0.036, Color.WHITE, 7, 13)
			k.blob(at + Vector3(s * 0.074, 0.224, 0.094), Vector3(0.017, 0.020, 0.010), INK, 5, 10)
			k.rod(at + Vector3(s * 0.19, 0.04, 0.03), at + Vector3(s * 0.29, 0.10, 0.06), 0.026, 0.022, 9, Color("d9534a"))
			k.blob(at + Vector3(s * 0.33, 0.145, 0.07), Vector3(0.072, 0.066, 0.050), Color("e8604f"), 7, 14)
			for i in 3:
				k.blob(at + Vector3(s * (0.10 + i * 0.05), -0.055, 0.115 - i * 0.03), Vector3(0.022, 0.030, 0.022), Color("d9534a"), 5, 9)


static func _stick(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.062, 0.022, 0.062), INK, 5, 14)
	k.rod(Vector3.ZERO, Vector3(0, 0.080, 0), 0.015, 0.013, 9, WheelLooks.BRASS)
	k.blob(Vector3(0, 0.100, 0), Vector3.ONE * 0.039, WheelLooks.CORAL, 8, 15)


static func _button(k: MeshKit) -> void:
	k.blob(Vector3(0, -0.006, 0), Vector3(0.080, 0.020, 0.080), INK, 5, 16)
	k.blob(Vector3(0, 0.014, 0), Vector3(0.060, 0.030, 0.060), Color("f8d25c"), 6, 16)


static func stick() -> ArrayMesh:
	return _once("stick", _stick)


static func lamps(k: MeshKit, kind: String) -> void:
	var w := half(kind)
	var n := 7 if kind == FairData.HOOK else 10
	for i in n:
		k.blob(Vector3(lerpf(-w + 0.10, w - 0.10, i / (n - 1.0)), 1.625, 0.268), Vector3.ONE * 0.024, MeshKit.glow([Color("ffc25e"), Color("ff8a68"), Color("86e6cc")][i % 3], 0.92), 6, 11)


## The picture on a pane that bulges a little.
static func pane() -> ArrayMesh:
	if _mesh.has("pane"):
		return _mesh["pane"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	var at := func(i: int, j: int) -> Vector3:
		var u := i * 2.0 / n - 1.0
		var v := j * 2.0 / n - 1.0
		return Vector3(u * LONG * 0.5, v * HIGH * 0.5, 0.016 * (1.0 - u * u) * (1.0 - v * v) + 0.002)
	for i in n:
		for j in n:
			for c: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]]:
				st.set_uv(Vector2(float(c[0]) / n, 1.0 - float(c[1]) / n))
				st.set_normal(Vector3.BACK)
				st.add_vertex(at.call(c[0], c[1]))
	_mesh["pane"] = st.commit()
	return _mesh["pane"]


# ------------------------------------------------------------------ in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body_: StaticBody3D) -> void:
	var w := half(p.kind)
	base._block(body_, Vector3(0, 0.46, -0.03), Vector3(w * 2.0, 0.92, 0.72))
	base._block(body_, Vector3(0, 1.30, -0.16), Vector3(w * 2.0, 0.86, 0.48))
	if Net.dedicated:
		return
	base._mesh(root, _once("body " + p.kind, func(k: MeshKit) -> void:
		body(k, p.kind)
		marquee(k, p.kind)))
	var sticks: Array = []
	for i in Arcade.STANDS[p.kind].size():
		var s := base._mesh(root, stick())
		s.transform = _on_panel(STICKS[p.kind][i])
		var b := base._mesh(root, _once("button", _button))
		b.transform = _on_panel(BUTTONS[p.kind][i])
		sticks.append([s, b])
	var lights := base._mesh(root, _once("lamps " + p.kind, lamps.bind(p.kind)), LivelyLooks.lamps())
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color(0.25, 0.25, 0.25)
	mat.emission_enabled = true
	mat.emission_energy_multiplier = 0.95
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	var glass := MeshInstance3D.new()
	glass.mesh = pane()
	glass.material_override = mat
	glass.transform = screen_at(p.kind)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.set_meta("keep_color", true)
	Settings.draw_until(glass, 60.0)
	root.add_child(glass)
	var light := base._glow(root, SCREEN + Vector3(0, 0.05, 0.55), Color("9fd8e0") if p.kind == FairData.HOOK else Color("ffe0b0"), 2.6, 0.0)
	light.distance_fade_begin = 16.0
	light.distance_fade_length = 6.0
	p.parts.merge({"screen": mat, "sticks": sticks, "lamps": lights, "light": light}, true)


## Sticks lean the way somebody pushes them, buttons go down, and lights say that it works.
static func move(arcade: Arcade, p: Base.Piece, s: Dictionary, run: ArcadeRun) -> void:
	var on := arcade.on(p)
	for i in p.parts.sticks.size():
		var what := pushed(s, run, i)
		var lean := Basis(Vector3.BACK, -0.38 * (int(what & ArcadeGame.RIGHT != 0) - int(what & ArcadeGame.LEFT != 0))) * Basis(Vector3.RIGHT, 0.38 * (int(what & ArcadeGame.DOWN != 0) - int(what & ArcadeGame.UP != 0)))
		var home := _on_panel(STICKS[p.kind][i])
		var node: Node3D = p.parts.sticks[i][0]
		node.basis = node.basis.orthonormalized().slerp((home.basis * lean).orthonormalized(), 0.35)
		(p.parts.sticks[i][1] as Node3D).position = _on_panel(BUTTONS[p.kind][i]).origin - Vector3.UP * (0.016 if what & ArcadeGame.BUTTON else 0.0)
	var bright := 0.0
	if on:
		bright = 0.9 if not Settings.now.flashes else 0.75 + 0.25 * sin(Clock.now * (3.4 if not s.is_empty() else 1.2) + p.id)
	(p.parts.lamps as MeshInstance3D).set_instance_shader_parameter("lit", bright)
	(p.parts.light as OmniLight3D).light_energy = 0.55 if on else 0.0
	(p.parts.light as OmniLight3D).visible = on


static func pushed(s: Dictionary, run: ArcadeRun, slot: int) -> int:
	if run == null or s.get("state", "") != "on" or run.game.tick < ArcadeGame.INTRO:
		return 0
	var what := run.down(slot, run.game.tick)
	return run.game.thought[slot] if what == ArcadeGame.BRAIN else what


## Somebody stands there with a paw on the stick and one on the button.
static func paws_on(arcade: Arcade, c: Critter, p: Base.Piece, slot: int) -> void:
	if p.node == null or not p.parts.has("sticks") or slot < 0 or slot >= p.parts.sticks.size():
		return
	var s: Dictionary = arcade.sessions.get(p.id, {})
	var what := pushed(s, arcade._runs.get(p.id), slot)
	var row: Array = p.parts.sticks[slot]
	ClosePose.arm_to(c, 0, (row[0] as Node3D).global_transform * Vector3(0, 0.12, 0), 1.0)
	ClosePose.arm_to(c, 1, (row[1] as Node3D).global_transform * Vector3(0, 0.06 if what & ArcadeGame.BUTTON else 0.13, 0), 1.0)
