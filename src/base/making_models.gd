class_name MakingModels
## The little workpieces and the places that hold them.

const CLAY := Color("b46649")
const CREAM := Color("f4d2a2")
const IRON := Color("4f3941")
const BRASS := Color("dca568")
const SOUP := {
	"fish_stew": Color("bd814f"), "eel_noodles": Color("9caf6a"),
	"grump_chili": Color("a73932"), "lantern_soup": Color("57bdac"),
	"pumpkin_pie": Color("ce7c33"),
}
const WAIT_STONE := Vector3(-0.75, 0.16, -0.14)
const FIRE_PLATES := [
	Vector3(-0.71, 0.15, 0.36), Vector3(-0.43, 0.15, 0.66),
	Vector3(-0.06, 0.15, 0.76), Vector3(0.32, 0.15, 0.71),
	Vector3(0.66, 0.15, 0.46), Vector3(0.78, 0.15, 0.12),
]
const KILN_CUP := Vector3(0, 0.47, 0.50)
const SUN_CUP := Vector3(0, 0.79, 0)
const SIDES := 14

static var _meshes := {}
static var _beam: ShaderMaterial


static func cached(key: String, build: Callable) -> Mesh:
	if not _meshes.has(key):
		var k := MeshKit.new()
		build.call(k)
		if key == "empty_spool":
			k.soften()
		_meshes[key] = k.commit()
	return _meshes[key]



static func beam_material() -> ShaderMaterial:
	if _beam == null:
		_beam = ShaderMaterial.new()
		_beam.shader = preload("res://shaders/making_beam.gdshader")
	return _beam


static func shell(k: MeshKit, kind: String) -> bool:
	match kind:
		"campfire":
			_camp(k)
		"kiln":
			_kiln(k)
		"sunfurnace":
			Workshop.build(k, kind)
			_ring(k, Vector3(0, 0.588, 0), 0.40, 0.40, 0.024, BRASS.darkened(0.12))
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * 0.72, 0.075, 0.10), Vector3(0.14, 0.10, 0.16), CLAY, 6, 10, 0, null, IRON)
				k.blob(Vector3(s * 0.78, 1.96, -0.10), Vector3(0.09, 0.083, 0.095), BRASS, 5, 9)
			shelf(k, Vector3(0.76, 0.57, 0.44), Vector2(0.36, 0.29), CLAY)
		"printer":
			Workshop.build(k, kind)
			shelf(k, Vector3(0.25, 0.66, 0.46), Vector2(0.30, 0.20), Color("526175"))
		"lathe":
			Workshop.build(k, kind)
			shelf(k, Vector3(0.62, 0.805, 0.36), Vector2(0.33, 0.18), Color("659d94"))
		_:
			return false
	return true


static func _camp(k: MeshKit) -> void:
	var gravel := Color("817575")
	var slate := Color("ad9282")
	k.blob(Vector3(0, 0.01, 0), Vector3(0.52, 0.065, 0.48), IRON, 4, 12)
	for i in 9:
		var a := i * TAU / 9.0 + 0.14
		var at := Vector3(cos(a) * 0.43, 0.075, sin(a) * 0.42)
		k.blob(at, Vector3(0.16, 0.109 + 0.015 * (i % 3), 0.139), gravel.lightened(0.05 * (i % 3)), 5, 7, 0, null, gravel.darkened(0.24))
	for i in 5:
		var a := i * TAU / 5.0
		var heel := Vector3(cos(a), 0, sin(a)) * 0.33 + Vector3.UP * 0.10
		log_piece(k, heel, Vector3(0.04, 0.23, 0.02), 0.063, Color("624133"))
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * 0.47, 0.09, -0.015)
		var top := Vector3(s * 0.48, 0.83, 0)
		k.rod(foot, top + Vector3(0, 0.06, -0.025), 0.045, 0.025, 7, Pieces.DARK)
		k.rod(top - Vector3.UP * 0.10, top + Vector3(0, 0.035, 0.063), 0.025, 0.015, 6, Pieces.WOOD)
		for i in 3:
			k.rod(top - Vector3.UP * (0.045 + i * 0.013), top - Vector3.UP * (0.036 + i * 0.013), 0.044, 0.044, 7, BRASS)
	k.rod(Vector3(-0.57, 0.83, 0), Vector3(0.65, 0.83, 0), 0.024, 0.021, 7, Pieces.DARK)
	k.rod(Vector3(0.55, 0.83, 0), Vector3(0.67, 0.83, 0), 0.038, 0.033, 8, Pieces.PALE)
	k.blob(WAIT_STONE - Vector3.UP * 0.07, Vector3(0.26, 0.083, 0.27), slate, 5, 9, 0, null, gravel)
	for i in FIRE_PLATES.size():
		var at: Vector3 = FIRE_PLATES[i]
		k.blob(at - Vector3.UP * 0.078, Vector3(0.190 + 0.017 * (i % 2), 0.086, 0.191 + 0.015 * (i % 3)), slate.lightened(0.03 * (i % 3)), 5, 9, 0, null, gravel)


static func _radial(radius: float, y: float, angle: float) -> Vector3:
	return Vector3(sin(angle) * radius, y, cos(angle) * radius)


static func _kiln(k: MeshKit) -> void:
	# The front angles close over the mouth. The inner wall leaves a real hollow.
	var rows := [
		Vector3(0.16, 0.71, 0.55), Vector3(0.30, 0.76, 0.60),
		Vector3(0.52, 0.74, 0.63), Vector3(0.72, 0.71, 0.58),
		Vector3(0.89, 0.67, 0.46), Vector3(1.00, 0.63, 0.29),
		Vector3(1.06, 0.60, 0.0), Vector3(1.27, 0.48, 0.0),
		Vector3(1.42, 0.30, 0.0), Vector3(1.53, 0.20, 0.0),
	]
	var ash := Color("39262b")
	k.rod(Vector3.UP * 0.015, Vector3.UP * 0.18, 0.62, 0.72, SIDES, Color("78686b"))
	k.rod(Vector3.UP * 0.18, Vector3.UP * 0.285, 0.70, 0.64, SIDES, ash)
	for row in rows.size() - 1:
		var lo: Vector3 = rows[row]
		var hi: Vector3 = rows[row + 1]
		for j in SIDES:
			var a := lerpf(lo.z, TAU - lo.z, float(j) / SIDES)
			var b := lerpf(lo.z, TAU - lo.z, float(j + 1) / SIDES)
			var c := lerpf(hi.z, TAU - hi.z, float(j + 1) / SIDES)
			var d := lerpf(hi.z, TAU - hi.z, float(j) / SIDES)
			var color := CLAY.lightened(0.05 * ((j * 7 + row * 3) % 5)).darkened(0.05 * (j % 2))
			var center := Vector3.UP * (lo.x + hi.x) * 0.5
			var p := _radial(lo.y, lo.x, a)
			var q := _radial(lo.y, lo.x, b)
			var r := _radial(hi.y, hi.x, c)
			var s := _radial(hi.y, hi.x, d)
			k.quad_out(p, q, r, s, color, center)
			if row <= 6:
				var inner := (p + q + r + s) * 0.36
				k.quad_out(p * Vector3(0.82, 1, 0.82), q * Vector3(0.82, 1, 0.82), r * Vector3(0.82, 1, 0.82), s * Vector3(0.82, 1, 0.82), ash.lightened(0.045 * (j % 4)), Vector3(inner.x, center.y, inner.z))
		if lo.z > 0:
			for sign_: float in [-1.0, 1.0]:
				var a := _radial(lo.y, lo.x, sign_ * lo.z)
				var b := _radial(hi.y, hi.x, sign_ * hi.z)
				k.quad_out(a, b, b * Vector3(0.82, 1, 0.82), a * Vector3(0.82, 1, 0.82), CLAY.darkened(0.3), (a + b) * 0.5 + Vector3.RIGHT * sign_ * 0.12)
				k.rod(a, b, 0.055, 0.052, 8, BRASS.darkened(0.045 * (row % 2)))
				k.blob(a, Vector3.ONE * 0.056, BRASS, 4, 7)
	k.rod(Vector3.UP * 1.43, Vector3.UP * 1.76, 0.20, 0.17, 11, CLAY.darkened(0.20))
	k.rod(Vector3.UP * 1.76, Vector3.UP * 1.82, 0.22, 0.22, 11, BRASS)
	k.rod(Vector3.UP * 1.82, Vector3.UP * 1.85, 0.22, 0.19, 11, CLAY)
	k.rod(Vector3.UP * 1.849, Vector3.UP * 1.853, 0.155, 0.154, 11, ash)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.64, 0.19, 0.35), Vector3(0.13, 0.13, 0.22), Color("918184"), 5, 8)
	for i in 7:
		var angle := (i - 3) * 0.31
		var at := _radial(0.55, 1.17, angle)
		k.blob(at, Vector3(0.047, 0.041, 0.025), Color("dca874") if i % 2 else Color("8cafa0"), 4, 7)
	crucible(k, KILN_CUP)
	shelf(k, Vector3(0.73, 0.71, 0.28), Vector2(0.34, 0.27), CLAY.darkened(0.10))


static func shelf(k: MeshKit, at: Vector3, size: Vector2, color: Color) -> void:
	var foot := at - Vector3(0, 0.25, 0.07)
	k.rod(foot, at - Vector3.UP * 0.04, 0.073, 0.09, 7, color.darkened(0.2))
	var by := Vector3(size.x, 0.062, size.y)
	k.blob(at - Vector3.UP * 0.055, by, color, 6, 12, 0, null, color.darkened(0.23))
	_ring(k, at - Vector3.UP * 0.022, size.x * 0.87, size.y * 0.87, 0.020, color.lightened(0.25))


static func _ring(k: MeshKit, at: Vector3, x: float, z: float, thick: float, color: Color) -> void:
	# One closed tube. Rods end to end left a notch at every corner.
	for i in 20:
		var ends: Array[Vector3] = []
		for step in 2:
			var a := TAU * (i + step) / 20.0
			var mid := at + Vector3(cos(a) * x, 0, sin(a) * z)
			var out := Vector3(cos(a) * z, 0, sin(a) * x).normalized()
			for j in 7:
				var u := TAU * j / 6.0
				ends.append(mid + (out * cos(u) + Vector3.UP * sin(u)) * thick)
		var inside := (ends[0] + ends[3] + ends[7] + ends[10]) * 0.25
		for j in 6:
			k.quad_out(ends[j], ends[j + 1], ends[j + 8], ends[j + 7], color, inside)


static func bowl(k: MeshKit, at: Vector3, radius: float, height: float, color: Color, inside: Color) -> void:
	k.rod(at, at + Vector3.UP * height * 0.34, radius * 0.58, radius * 0.90, SIDES, color.darkened(0.15), false)
	k.rod(at + Vector3.UP * height * 0.34, at + Vector3.UP * height, radius * 0.90, radius, SIDES, color, false)
	_ring(k, at + Vector3.UP * height, radius, radius, radius * 0.085, inside)
	# Inward wall and floor, so the surface reads as the bottom of a vessel.
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		var low := at + Vector3.UP * (height * 0.34)
		var hi := at + Vector3.UP * height
		var p := low + _radial(radius * 0.69, 0, a)
		var q := low + _radial(radius * 0.69, 0, b)
		var r := hi + _radial(radius * 0.93, 0, b)
		var s := hi + _radial(radius * 0.93, 0, a)
		k.quad_out(p, q, r, s, color.darkened(0.38), at + _radial(radius * 1.08, height * 0.65, (a + b) * 0.5))
	k.rod(at, at + Vector3.UP * (height * 0.35), radius * 0.59, radius * 0.71, SIDES, color.darkened(0.44))


static func crucible(k: MeshKit, at: Vector3) -> void:
	bowl(k, at + Vector3.DOWN * 0.14, 0.223, 0.152, IRON, BRASS.darkened(0.20))
	for s: float in [-1.0, 1.0]:
		k.blob(at + Vector3(s * 0.219, -0.032, 0), Vector3(0.055, 0.029, 0.056), IRON.lightened(0.18), 4, 8)


static func hanging_pot(k: MeshKit) -> void:
	var blue := Color("496e73")
	bowl(k, Vector3(0, 0.35, 0.02), 0.286, 0.213, blue, BRASS.lightened(0.16))
	_ring(k, Vector3(0, 0.496, 0.02), 0.277, 0.277, 0.012, blue.lightened(0.24))
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.286, 0.54, 0.02), Vector3(0.048, 0.035, 0.046), BRASS, 4, 7)
	for i in 12:
		var a := PI * i / 12.0
		var b := PI * (i + 1) / 12.0
		k.rod(Vector3(cos(a) * 0.307, 0.54 + sin(a) * 0.292, 0.02), Vector3(cos(b) * 0.307, 0.54 + sin(b) * 0.292, 0.02), 0.016, 0.016, 7, IRON)
	k.rod(Vector3(-0.052, 0.834, 0.02), Vector3(0.052, 0.834, 0.02), 0.027, 0.027, 8, Pieces.PALE)


static func soup(k: MeshKit, dish: String) -> void:
	var color: Color = SOUP[dish]
	k.blob(Vector3(0, 0.527, 0.02), Vector3(0.254, 0.026, 0.254), color, 6, SIDES, 0, null, color.darkened(0.2))
	if dish == "pumpkin_pie":
		_ring(k, Vector3(0, 0.55, 0.02), 0.236, 0.236, 0.017, Color("e6ac64"))
		for i in range(-2, 3):
			var spread := sqrt(0.215 * 0.215 - pow(i * 0.074, 2))
			for turn: float in [0.50, 2.07]:
				var from := Vector3(i * 0.074, 0, -spread).rotated(Vector3.UP, turn)
				var to := Vector3(i * 0.074, 0, spread).rotated(Vector3.UP, turn)
				var at := Vector3(0, 0.552 + 0.008 * (i % 2), 0.02)
				k.rod(at + from, at + to, 0.013, 0.013, 6, Color("dfac6e"))


static func log_piece(k: MeshKit, from: Vector3, to: Vector3, radius: float, bark: Color) -> void:
	var f := (to - from).normalized()
	k.rod(from, to, radius * 0.96, radius, 9, bark)
	for end: Vector3 in [from - f * 0.002, to + f * 0.002]:
		var way := f if end.distance_to(to) < end.distance_to(from) else -f
		k.rod(end, end + way * 0.002, radius * 0.79, radius * 0.79, 9, Pieces.PALE)
		k.rod(end + way * 0.002, end + way * 0.003, radius * 0.52, radius * 0.52, 9, BRASS)
		k.rod(end + way * 0.003, end + way * 0.004, radius * 0.35, radius * 0.35, 8, Pieces.PALE)


static func woodpile(k: MeshKit, count: int) -> void:
	for i in count:
		var layer := i / 3
		var at := Vector3((i % 3 - 1) * 0.115 * (1.0 - 0.20 * layer), 0.073 + layer * 0.108, 0.026 * (i % 2))
		log_piece(k, at + Vector3(0, 0, -0.18), at + Vector3(0.026 * (i % 3), 0.007, 0.18), 0.067, Pieces.WOOD.darkened(0.22 + 0.07 * (i % 3)))


static func leaf_wrap(k: MeshKit) -> void:
	var green := Color("85964e")
	k.blob(Vector3.ZERO, Vector3(0.146, 0.086, 0.095), Color("b78c5e"), 5, 9)
	for i in 5:
		var a := i * TAU / 5.0 + 0.28
		var side := Vector3(0, cos(a), sin(a))
		var lip := Vector3(0, -sin(a), cos(a))
		var tip := Vector3(0.166, 0, 0) + side * 0.065
		var stem := Vector3(-0.149, 0, 0) + side * 0.042
		var ridge := side * 0.094
		var col := green.darkened(0.08 * (i % 3))
		k.fin(stem, ridge + lip * 0.081, ridge, col.darkened(0.07))
		k.fin(stem, ridge, ridge - lip * 0.077, col)
		k.fin(ridge, ridge + lip * 0.081, tip, col.lightened(0.08))
		k.fin(ridge, tip, ridge - lip * 0.077, col)
	for s: float in [-0.037, 0.032]:
		k.rod(Vector3(s, 0, 0), Vector3(s + 0.009, 0, 0), 0.101, 0.101, 9, CREAM, false)
	k.blob(Vector3(0.008, 0.094, 0), Vector3(0.039, 0.016, 0.02), CREAM, 4, 7)


static func mushrooms(k: MeshKit) -> void:
	k.rod(Vector3(-0.34, 0, 0), Vector3(0.34, 0, 0), 0.014, 0.007, 7, Pieces.PALE)
	for i in 3:
		var at := Vector3((i - 1) * 0.177, 0, 0)
		var up := Vector3(0, cos(i * 1.8), sin(i * 1.8))
		k.rod(at - up * 0.053, at + up * 0.025, 0.025, 0.04, 7, CREAM)
		k.blob(at + up * 0.055, Vector3(0.079, 0.060, 0.073), Color("ad71cb").lightened(0.065 * i), 5, 9)
		for j in 3:
			var off := Vector3(0.034 * (j - 1), 0, 0)
			k.blob(at + up * (0.103 - 0.011 * (j % 2)) + off, Vector3.ONE * 0.012, MeshKit.glow(Color("ffe2af"), 0.55), 3, 6)


static func sand(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.152, 0.082, 0.135), Color("edc88e"), 5, 10, 0, null, Color("ac7959"))
	for i in 8:
		var a := i * 2.4
		k.blob(_radial(0.092 + (i % 2) * 0.025, 0.048 - 0.024 * (i % 2), a), Vector3.ONE * (0.014 + 0.003 * (i % 3)), CREAM.lightened(0.18), 3, 5)


static func melt(k: MeshKit, glass: bool) -> void:
	var tint := Color("b1eee0") if glass else Color("ef9258")
	k.blob(Vector3.ZERO, Vector3(0.183, 0.09, 0.152), tint, 6, 12, 0, null, tint.darkened(0.22))
	k.blob(Vector3(-0.065, 0.039, 0.048), Vector3(0.073, 0.046, 0.052), tint.lightened(0.29), 5, 9)
	k.blob(Vector3(0.095, 0.027, -0.047), Vector3(0.069, 0.056, 0.067), tint.lightened(0.13), 5, 9)


static func kiln_glow(k: MeshKit) -> void:
	for row in 6:
		for s: float in [-1.0, 1.0]:
			var y := 0.30 + row * 0.112
			var a: float = [0.60, 0.63, 0.61, 0.58, 0.49, 0.34][row]
			var at := _radial(0.646 - row * 0.010, y, a * s)
			k.blob(at, Vector3(0.042, 0.081, 0.042), Color("ad5136"), 4, 7, 0, null, Color("613332"))
	for i in 6:
		var at := Vector3((i - 2.5) * 0.07, 0.32 + 0.015 * (i % 3), 0.42 + 0.04 * (i % 2))
		k.blob(at, Vector3(0.082, 0.059, 0.112), MeshKit.glow(Color("f48352"), 0.25), 4, 7)


static func spool_core(k: MeshKit) -> void:
	for z: float in [-0.132, 0.132]:
		Homely._hoop(k, Vector3(0, 0, z), 0.25, 0.035, Color("504962"), Basis(Vector3.RIGHT, PI * 0.5), 24)
		for j in 5:
			var a := j * TAU / 5.0
			var out := Vector3(cos(a), sin(a), 0)
			k.rod(z * Vector3.BACK + out * 0.06, z * Vector3.BACK + out * 0.25, 0.036, 0.027, 7, Color("62536c"))
		_ring_on_spool(k, z * 1.15)
	k.rod(Vector3(0, 0, -0.16), Vector3(0, 0, 0.16), 0.095, 0.095, 10, CREAM)


static func _ring_on_spool(k: MeshKit, z: float) -> void:
	for i in 5:
		var a := i * TAU / 5.0
		k.blob(Vector3(cos(a) * 0.179, sin(a) * 0.179, z), Vector3(0.026, 0.026, 0.019), BRASS, 4, 7)


static func thread(k: MeshKit) -> void:
	for i in 12:
		var z := (i - 5.5) * 0.018
		var r := 0.236 + (i % 2) * 0.006
		k.rod(Vector3(0, 0, z - 0.009), Vector3(0, 0, z + 0.009), r, r, 14, Color("e67d9d").lightened(0.05 * (i % 3)), false)


static func cloth(k: MeshKit) -> void:
	var c := Color("cb779f")
	for z in 7:
		var front := (z - 3) * 0.057
		for x in 9:
			var side := (x - 4) * 0.057
			var a := _cloth_point(side, front)
			var b := _cloth_point(side + 0.057, front)
			var d := _cloth_point(side, front + 0.057)
			var e := _cloth_point(side + 0.057, front + 0.057)
			k.fin(a, b, e, c.lightened(0.09 * ((x + z) % 3)))
			k.fin(a, e, d, c.lightened(0.09 * ((x + z + 1) % 3)))
			if x in [0, 8] and z % 2 == 0:
				k.rod(a + Vector3.UP * 0.004, d + Vector3.UP * 0.004, 0.005, 0.005, 4, CREAM)


static func _cloth_point(x: float, z: float) -> Vector3:
	return Vector3(x, cos(x * 18) * maxf(0.0, z + 0.08) * 0.11 - maxf(0.0, z - 0.105) * 0.73, z)


static func needle(k: MeshKit) -> void:
	k.rod(Vector3.UP * 0.16, Vector3.UP * 0.05, 0.020, 0.018, 8, BRASS)
	k.rod(Vector3.UP * 0.06, Vector3.ZERO, 0.009, 0.002, 6, Color("d7d6df"))


static func plank(k: MeshKit) -> void:
	k.box(Vector3.ZERO, Vector3(0.88, 0.068, 0.24), Pieces.PALE)
	k.rod(Vector3(-0.37, 0.036, -0.07), Vector3(0.35, 0.036, -0.056), 0.007, 0.007, 5, Pieces.WOOD)
	k.rod(Vector3(-0.33, 0.036, 0.02), Vector3(0.29, 0.036, 0.04), 0.005, 0.005, 5, Pieces.WOOD)


static func cast_bar(k: MeshKit) -> void:
	# The sloping edges catch the light even after the copper cools.
	var color := Color("d78a58")
	var lower := [Vector3(-0.29, 0, -0.43), Vector3(0.29, 0, -0.43), Vector3(0.33, 0, -0.34), Vector3(0.33, 0, 0.34), Vector3(0.29, 0, 0.43), Vector3(-0.29, 0, 0.43), Vector3(-0.33, 0, 0.34), Vector3(-0.33, 0, -0.34)]
	for i in lower.size():
		var a: Vector3 = lower[i]
		var b: Vector3 = lower[(i + 1) % lower.size()]
		var c := b * 0.85 + Vector3.UP * 0.20
		var d := a * 0.85 + Vector3.UP * 0.20
		k.quad_out(a, b, c, d, color.darkened(0.07 * (i % 3)), Vector3.UP * 0.1)
		k.tri_out(c, d, Vector3.UP * 0.20, color.lightened(0.13), Vector3.ZERO)
		k.tri_out(a, b, Vector3.ZERO, color.darkened(0.25), Vector3.UP)


static func plate(k: MeshKit, at: Vector3, radius: float, color: Color) -> void:
	k.rod(at - Vector3.UP * 0.023, at, radius * 0.83, radius, 12, color)
	_ring(k, at, radius * 0.93, radius * 0.93, 0.012, color.lightened(0.16))


static func fit(mesh: Mesh, at: Vector3, size: float, turn := Basis.IDENTITY, centered := false, height := INF) -> Transform3D:
	var bound := Transform3D(turn, Vector3.ZERO) * mesh.get_aabb()
	var ratio := minf(size / maxf(0.001, maxf(bound.size.x, bound.size.z)), height / maxf(0.001, bound.size.y))
	var off := bound.get_center()
	if not centered:
		off.y = bound.position.y
	return Transform3D(turn.scaled(Vector3.ONE * ratio), at - off * ratio)


static func append(k: MeshKit, mesh: Mesh, pose: Transform3D, heat := 0.0) -> void:
	k.part = heat
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := vertices.size() if indices.is_empty() else indices.size()
		for i in range(0, count - 2, 3):
			var a := i if indices.is_empty() else indices[i]
			var b := i + 1 if indices.is_empty() else indices[i + 1]
			var c := i + 2 if indices.is_empty() else indices[i + 2]
			k.tri(pose * vertices[a], pose * vertices[b], pose * vertices[c], colors[a] if a < colors.size() else CREAM)
	k.part = 0.0


static func simmer(k: MeshKit, dish: String) -> void:
	var color: Color = SOUP[dish]
	k.parts = true
	for i in 9:
		var at := _radial(0.055 + 0.032 * (i % 5), 0.561, i * 2.39) + Vector3(0, 0, 0.02)
		k.away = at
		k.part = 3.0 + i * 0.083
		var piece := CREAM if i % 3 == 0 else color.lightened(0.32) if i % 3 == 1 else Color("709a54")
		if dish == "eel_noodles":
			var from := at - Vector3(0.037, 0, 0.016)
			var mid := at + Vector3(0, 0.003, 0.016)
			k.rod(from, mid, 0.010, 0.011, 5, CREAM)
			k.rod(mid, at + Vector3(0.040, 0, -0.005), 0.011, 0.009, 5, CREAM)
		else:
			k.blob(at, Vector3(0.029, 0.015, 0.023) * (1.0 + 0.22 * (i % 3)), piece, 4, 7)
	for i in 8:
		var at := _radial(0.072 + (i % 4) * 0.044, 0.554, 0.7 + i * 2.09) + Vector3(0, 0, 0.02)
		k.away = at
		k.part = 2.0 + i * 0.113
		k.blob(at, Vector3(0.024, 0.026, 0.024) * (1.0 + (i % 3) * 0.21), color.lightened(0.53), 4, 7)
	for i in 7:
		var at := _radial(0.045 + (i % 3) * 0.049, 0.58, 0.44 + i * 2.3) + Vector3(0, 0, 0.02)
		k.away = at
		k.part = 1.0 + i * 0.139
		k.blob(at, Vector3(0.051, 0.085, 0.051) * (1.0 + (i % 3) * 0.12), Color("fbebd3"), 5, 8)


static func flames(k: MeshKit) -> void:
	for i in 6:
		var a := i * 2.39
		var drift := Vector3(cos(a), 0, sin(a))
		var heel := drift * (0.108 if i > 0 else 0.011)
		var height := 0.32 + 0.10 * (i % 3)
		var points := [
			heel, heel + Vector3.UP * 0.074,
			heel * 0.71 + Vector3.UP * (height * 0.48),
			heel * 0.52 + drift * 0.031 + Vector3.UP * (height * 0.77),
			heel * 0.38 + drift * 0.062 + Vector3.UP * height,
		]
		var widths := [0.053, 0.087, 0.062, 0.033, 0.005]
		var colors := [Color("e86137"), Color("ff9849"), Color("ffbd65"), Color("ffd98c")]
		for j in points.size() - 1:
			var color: Color = colors[j].lightened(0.07 * (i % 2))
			color = MeshKit.glow(color, 0.27 + j * 0.073)
			for side in 8:
				var f := TAU * side / 8.0 + j * 0.19
				var g := f + TAU / 8.0
				var lo: Vector3 = points[j]
				var hi: Vector3 = points[j + 1]
				var r: float = widths[j]
				var q: float = widths[j + 1]
				k.quad_out(lo + _radial(r, 0, f), lo + _radial(r, 0, g), hi + _radial(q, 0, g + 0.19), hi + _radial(q, 0, f + 0.19), color, (lo + hi) * 0.5)
	for i in 7:
		var a := i * 2.4
		k.blob(_radial(0.23 + 0.017 * (i % 3), 0.024, a), Vector3(0.043, 0.021, 0.037), MeshKit.glow(Color("db5937"), 0.52), 4, 6)


static func served(k: MeshKit, item: String) -> void:
	plate(k, Vector3.ZERO, 0.46, Color("d2aa80"))
	match item:
		"grilled_fish":
			var golden := Color("c17c45")
			k.blob(Vector3(-0.062, 0.102, -0.027), Vector3(0.304, 0.092, 0.162), golden, 6, 10, 0, null, Color("9e542f"))
			var tail := Vector3(0.147, 0.074, -0.027)
			for side: float in [-1.0, 1.0]:
				var tip := Vector3(0.381, 0.087, -0.027 + side * 0.113)
				k.fin(tail, tip, Vector3(0.279, 0.078, -0.022), Color("9b5633"))
				k.rod(Vector3(0.16, 0.077, -0.027), tip, 0.021, 0.008, 6, golden)
			k.blob(Vector3(-0.282, 0.148, -0.054), Vector3.ONE * 0.017, Color("70432d"), 4, 7)
			for i in 3:
				var at := Vector3(-0.186 + i * 0.122, 0.177, -0.018)
				k.rod(at - Vector3(0.029, 0.018, 0.104), at + Vector3(0.030, 0.009, 0.09), 0.015, 0.012, 6, Color("754129"))
		"baked_potato":
			k.blob(Vector3(-0.035, 0.143, 0.0), Vector3(0.30, 0.147, 0.225), Color("a56837"), 6, 10, 0, null, Color("75462d"))
			k.blob(Vector3(0, 0.246, 0.019), Vector3(0.22, 0.058, 0.13), Color("f0cc85"), 5, 9)
			for i in 3:
				var a := i * 2.4
				k.blob(Vector3(sin(a) * 0.13, 0.294, cos(a) * 0.064), Vector3(0.052, 0.026, 0.037), CREAM.lightened(0.22), 4, 7)
		"glowcap_skewer":
			var skewer := cached("mushrooms", mushrooms)
			append(k, skewer, fit(skewer, Vector3(0, 0.015, 0), 0.75, Basis(Vector3.UP, -0.38), false, 0.25))
	for i in 3:
		var off := Vector3(0.27 + i * 0.029, 0.023, 0.14 + i * 0.027)
		k.blob(off, Vector3(0.053, 0.017, 0.028), Color("829557").lightened(i * 0.055), 4, 7)


static func lathe_stock(k: MeshKit) -> void:
	for i in 12:
		var a := (i - 6) * 0.079
		var b := a + 0.079
		k.rod(Vector3(a, 0, 0), Vector3(b, 0, 0), 0.126, 0.126, 12, Pieces.WOOD.lightened(0.12 + 0.04 * (i % 3)), false)
		k.rod(Vector3(a, 0, 0), Vector3(a + 0.002, 0, 0), 0.126, 0.126, 12, Pieces.PALE)
	k.rod(Vector3.RIGHT * 0.474, Vector3.RIGHT * 0.479, 0.125, 0.122, 12, Pieces.PALE)
	k.rod(Vector3.RIGHT * 0.479, Vector3.RIGHT * 0.482, 0.077, 0.077, 12, BRASS)


static func shavings(k: MeshKit) -> void:
	for i in 12:
		var a := i * 2.4
		var at := Vector3(0.27 + sin(a) * 0.19, 0.862, 0.22 + cos(a) * 0.12)
		var tip := at + Vector3(cos(a) * 0.07, 0.020 + 0.006 * (i % 3), sin(a) * 0.07)
		k.rod(at, tip, 0.009, 0.005, 5, Pieces.PALE.darkened(0.08 * (i % 3)))
