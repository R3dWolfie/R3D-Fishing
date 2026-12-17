class_name PetHats

const CREAM := Color("fff0ca")
const GOLD := Color("f2b655")
const RED := Color("cc5f5a")
const INK := Color("443953")
const MINT := Color("88b62c")
const TEAL := Color("409a9a")
const LILAC := Color("8c73b3")

static var _meshes: Dictionary = {}
static var _material: ShaderMaterial


static func mesh(item: String) -> ArrayMesh:
	if not _meshes.has(item):
		var k := MeshKit.new()
		k.parts = true
		_build(k, item)
		_meshes[item] = k.commit()
	return _meshes[item]


static func put(parent: Node3D, item: String, place: Vector3, size: float, turn := 0.0) -> MeshInstance3D:
	var cap: MeshInstance3D = parent.get_node_or_null("PetHat")
	if item not in PetCatalogue.HATS:
		if cap != null:
			parent.remove_child(cap)
			cap.queue_free()
		return null
	if cap == null:
		cap = MeshInstance3D.new()
		cap.name = "PetHat"
		if _material == null:
			_material = ShaderMaterial.new()
			_material.shader = preload("res://shaders/pet_hat.gdshader")
		cap.material_override = _material
		cap.extra_cull_margin = 0.15
		Settings.draw_until(cap, 43.0)
		parent.add_child(cap)
	if cap.get_meta("hat", "") != item:
		cap.mesh = mesh(item)
		cap.set_meta("hat", item)
	cap.position = place
	cap.scale = Vector3.ONE * size
	cap.rotation.y = turn
	return cap


static func _brim(k: MeshKit, width: float, col: Color, y := 0.0, long := 0.85) -> void:
	k.blob(Vector3.UP * y, Vector3(width, 0.14, width * long), col, 5, 12, 0.0, null, col.darkened(0.12))


static func _seam(k: MeshKit, radius: float, y: float, col: Color) -> void:
	for i in 14:
		var a := i * TAU / 14.0
		var at := Vector3(cos(a) * radius, y, sin(a) * radius)
		k.blob(at, Vector3(0.070, 0.030, 0.070), col, 3, 5)


static func _star(k: MeshKit, radius: float, col: Color, at := Vector3.ZERO) -> void:
	k.blob(at, Vector3(radius * 0.44, 0.17, radius * 0.44), col, 5, 9)
	for i in 5:
		var arm := Vector3(sin(i * TAU / 5.0), 0.0, -cos(i * TAU / 5.0))
		k.rod(at + arm * radius * 0.23, at + arm * radius * 0.85 + Vector3.DOWN * 0.035, radius * 0.23, radius * 0.10, 7, col)
		k.blob(at + arm * radius * 0.85 + Vector3.DOWN * 0.035, Vector3.ONE * radius * 0.10, col, 4, 7)
		k.blob(at + arm * radius * 0.55 + Vector3.UP * 0.12, Vector3.ONE * radius * 0.053, col.lightened(0.37), 3, 6)


static func _medal(k: MeshKit, at: Vector3, tint: Color, inside: Color) -> void:
	k.blob(at, Vector3(0.22, 0.24, 0.055), tint, 5, 10)
	k.blob(at + Vector3.FORWARD * 0.048, Vector3(0.12, 0.13, 0.026), inside, 4, 8)


static func _build(k: MeshKit, item: String) -> void:
	match item:
		PetCatalogue.TREAT:
			for i in 3:
				var at := Vector3((i - 1) * 0.23, -0.04 + 0.08 * (i % 2), (i % 2) * 0.18)
				k.blob(at, Vector3(0.19, 0.10, 0.15), Color("be7449"), 6, 10, 0.0, null, GOLD)
				k.blob(at + Vector3.UP * 0.095, Vector3(0.063, 0.028, 0.047), MINT, 4, 6)
		"pet_party":
			_brim(k, 0.72, RED)
			k.rod(Vector3.ZERO, Vector3(0.12, 1.48, 0.045), 0.67, 0.085, 12, Color("f09976"))
			for i in 9:
				var a := i * 2.399
				var y := 0.19 + i * 0.118
				var r := 0.67 - y * 0.395
				k.blob(Vector3(cos(a) * r + y * 0.08, y, sin(a) * r + y * 0.03), Vector3.ONE * 0.082, [CREAM, TEAL, RED][i % 3], 4, 7)
			k.blob(Vector3(0.12, 1.51, 0.045), Vector3.ONE * 0.17, GOLD, 6, 9)
		"pet_top":
			_brim(k, 1.02, INK)
			k.rod(Vector3(0, 0.07, 0), Vector3(0, 0.91, 0), 0.63, 0.70, 12, INK.lightened(0.13))
			k.blob(Vector3.UP * 0.9, Vector3(0.70, 0.15, 0.70), INK.lightened(0.13), 6, 12)
			k.rod(Vector3.UP * 0.13, Vector3.UP * 0.30, 0.66, 0.66, 12, RED)
			_medal(k, Vector3(0, 0.25, -0.665), GOLD, RED)
		"pet_crown":
			_brim(k, 0.69, GOLD.darkened(0.13), 0.03, 1.0)
			for i in 6:
				var a := i * TAU / 6.0 + PI / 6.0
				var b := Vector3(sin(a), 0, cos(a))
				var peak := b * 0.61 + Vector3.UP * (0.60 + 0.12 * (i % 2))
				k.rod(b * 0.49, peak, 0.27, 0.07, 8, GOLD)
				k.blob(peak, Vector3.ONE * 0.12, CREAM, 5, 8)
			_medal(k, Vector3(0, 0.21, -0.60), GOLD.lightened(0.19), TEAL)
		"pet_propeller":
			_brim(k, 0.76, RED, 0.04)
			k.blob(Vector3.UP * 0.23, Vector3(0.72, 0.43, 0.68), TEAL, 7, 12, 0.0, null, TEAL.darkened(0.18))
			k.blob(Vector3(0, 0.11, -0.61), Vector3(0.55, 0.09, 0.43), GOLD, 5, 10)
			_seam(k, 0.65, 0.21, CREAM)
			k.rod(Vector3.UP * 0.60, Vector3.UP * 0.83, 0.09, 0.075, 8, INK)
			k.part = 0.5
			k.blob(Vector3.UP * 0.85, Vector3.ONE * 0.13, GOLD, 5, 8)
			for i in 3:
				var dir := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 3.0)
				k.rod(Vector3.UP * 0.85, dir * 0.51 + Vector3.UP * 0.85, 0.09, 0.09, 6, RED)
				k.blob(dir * 0.57 + Vector3.UP * 0.85, Vector3(0.20, 0.06, 0.21), RED, 5, 8)
		"pet_frog":
			_brim(k, 0.77, MINT.darkened(0.18), 0.04)
			k.blob(Vector3.UP * 0.21, Vector3(0.77, 0.47, 0.69), MINT, 7, 12, 0.0, null, MINT.darkened(0.15))
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * 0.49, 0.61, -0.28), Vector3(0.26, 0.29, 0.27), MINT, 6, 10)
				k.blob(Vector3(s * 0.48, 0.65, -0.48), Vector3(0.16, 0.165, 0.10), CREAM, 6, 8)
				k.blob(Vector3(s * 0.47, 0.65, -0.556), Vector3(0.081, 0.104, 0.045), INK, 5, 8)
				k.blob(Vector3(s * 0.47 + 0.028, 0.688, -0.59), Vector3.ONE * 0.029, Color.WHITE, 4, 6)
				k.blob(Vector3(s * 0.44, 0.26, -0.60), Vector3(0.12, 0.075, 0.044), RED.lightened(0.20), 4, 8)
		"pet_pirate":
			_brim(k, 0.81, INK)
			k.blob(Vector3.UP * 0.21, Vector3(0.69, 0.44, 0.52), INK, 6, 10)
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * 0.49, 0.22, 0.03), Vector3(0.54, 0.31, 0.38), RED.darkened(0.2), 6, 10)
			k.blob(Vector3(0, 0.32, -0.27), Vector3(0.89, 0.40, 0.33), INK, 6, 12)
			k.blob(Vector3(0, 0.63, -0.25), Vector3(0.49, 0.14, 0.25), RED, 5, 10)
			_medal(k, Vector3(0, 0.41, -0.586), CREAM, INK)
		"pet_teapot":
			_brim(k, 0.64, TEAL.darkened(0.15))
			k.blob(Vector3.UP * 0.42, Vector3(0.60, 0.44, 0.57), TEAL, 7, 12, 0.0, null, TEAL.darkened(0.17))
			k.blob(Vector3.UP * 0.81, Vector3(0.43, 0.12, 0.39), CREAM, 5, 12)
			k.blob(Vector3.UP * 0.98, Vector3.ONE * 0.12, GOLD, 5, 8)
			k.rod(Vector3(0.38, 0.35, 0), Vector3(0.77, 0.47, 0), 0.23, 0.16, 10, TEAL)
			k.rod(Vector3(0.75, 0.45, 0), Vector3(0.98, 0.77, 0), 0.16, 0.115, 10, TEAL)
			k.blob(Vector3(0.98, 0.77, 0), Vector3(0.12, 0.039, 0.12), INK, 4, 8)
			for i in 7:
				var a := -PI * 0.5 + i * PI / 6.0
				k.blob(Vector3(-0.47 - 0.39 * cos(a), 0.45 + 0.29 * sin(a), 0), Vector3.ONE * 0.114, GOLD, 5, 8)
			_medal(k, Vector3(0, 0.43, -0.57), CREAM, RED)
		"pet_flowers":
			_brim(k, 0.79, Color("677d44"), -0.025)
			for i in 8:
				var a := TAU * i / 8.0
				var at := Vector3(cos(a) * 0.56, 0.15, sin(a) * 0.49)
				for j in 5:
					var b := TAU * j / 5.0
					k.blob(at + Vector3(cos(b) * 0.15, 0.04, sin(b) * 0.15), Vector3(0.14, 0.075, 0.13), [CREAM, RED.lightened(0.15), LILAC][i % 3], 4, 7)
				k.blob(at + Vector3.UP * 0.094, Vector3(0.10, 0.06, 0.10), GOLD, 4, 7)
		"pet_chef":
			_brim(k, 0.63, CREAM)
			k.rod(Vector3.DOWN * 0.01, Vector3.UP * 0.57, 0.54, 0.57, 12, CREAM)
			k.rod(Vector3.UP * 0.05, Vector3.UP * 0.19, 0.56, 0.56, 12, RED)
			for i in 6:
				var a := i * TAU / 6.0
				k.blob(Vector3(cos(a) * 0.34, 0.68 + 0.045 * (i % 2), sin(a) * 0.34), Vector3(0.36, 0.44, 0.36), CREAM.lightened(0.19), 7, 10)
		"pet_wizard":
			_brim(k, 1.06, LILAC.darkened(0.26))
			k.rod(Vector3.ZERO, Vector3(-0.14, 0.93, 0), 0.68, 0.35, 12, LILAC)
			k.rod(Vector3(-0.14, 0.93, 0), Vector3(0.29, 1.50, 0.11), 0.35, 0.035, 10, LILAC)
			k.blob(Vector3(0.30, 1.50, 0.11), Vector3.ONE * 0.11, GOLD, 5, 8)
			_seam(k, 0.64, 0.13, GOLD)
			_medal(k, Vector3(0, 0.4, -0.54), GOLD, LILAC)
		"pet_starfish":
			_star(k, 1.02, Color("db8264"), Vector3.UP * 0.035)
		"pet_bow":
			_brim(k, 0.40, RED.darkened(0.20), -0.01)
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0, 0.24, 0), Vector3(s * 0.52, 0.35, 0), 0.13, 0.31, 9, RED)
				k.blob(Vector3(s * 0.54, 0.35, 0), Vector3(0.31, 0.34, 0.22), RED, 6, 9, 0.0, null, RED.darkened(0.2))
				k.blob(Vector3(s * 0.58, 0.35, -0.19), Vector3(0.14, 0.078, 0.045), RED.lightened(0.3), 5, 8)
			k.blob(Vector3(0, 0.26, -0.035), Vector3(0.24, 0.26, 0.25), GOLD, 6, 10)
		"pet_snorkel":
			_brim(k, 0.69, TEAL)
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * 0.29, 0.22, -0.41), Vector3(0.33, 0.26, 0.17), GOLD, 6, 10)
				k.blob(Vector3(s * 0.29, 0.22, -0.53), Vector3(0.258, 0.19, 0.08), TEAL.lightened(0.34), 6, 10)
				k.blob(Vector3(s * 0.29 - 0.08, 0.29, -0.6), Vector3(0.064, 0.036, 0.017), CREAM, 4, 6)
			k.rod(Vector3(0.59, 0.11, 0.03), Vector3(0.79, 0.37, 0.04), 0.095, 0.095, 8, TEAL)
			k.rod(Vector3(0.79, 0.35, 0.04), Vector3(0.84, 0.96, 0.13), 0.096, 0.105, 9, TEAL)
			k.blob(Vector3(0.84, 0.96, 0.13), Vector3(0.125, 0.095, 0.125), RED, 5, 8)
		"pet_sleep":
			_brim(k, 0.73, CREAM)
			k.rod(Vector3.ZERO, Vector3(-0.24, 0.71, 0.09), 0.68, 0.35, 12, LILAC)
			k.part = 0.8
			k.rod(Vector3(-0.24, 0.71, 0.09), Vector3(-0.69, 0.61, 0.29), 0.35, 0.22, 10, LILAC)
			k.rod(Vector3(-0.69, 0.61, 0.29), Vector3(-0.94, 0.27, 0.26), 0.22, 0.09, 10, LILAC)
			k.blob(Vector3(-0.94, 0.24, 0.26), Vector3.ONE * 0.19, CREAM, 6, 10)
			k.part = 0.0
			_seam(k, 0.64, 0.13, CREAM)
