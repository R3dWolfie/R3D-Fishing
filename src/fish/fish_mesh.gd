class_name FishMesh
## Builds each species once. Fish are 1 unit long, nose toward -Z.

static var _cache := {}


static func get_mesh(species: int) -> ArrayMesh:
	if not _cache.has(species):
		_cache[species] = _build(species)
	return _cache[species]


static func _eyes(kit: MeshKit, at: Vector3, size: float, white := Color.WHITE) -> void:
	for s: float in [-1.0, 1.0]:
		var p := Vector3(at.x * s, at.y, at.z)
		kit.box(p, Vector3(size * 0.6, size, size), white)
		kit.box(p + Vector3(size * 0.26 * s, 0, -size * 0.12), Vector3(size * 0.25, size * 0.55, size * 0.5), Color("17121f"))


static func _tail(kit: MeshKit, z: float, spread: float, reach: float, c: Color) -> void:
	kit.fin(Vector3(0, 0, z), Vector3(0, spread, z + reach), Vector3(0, 0, z + reach * 0.55), c)
	kit.fin(Vector3(0, 0, z), Vector3(0, 0, z + reach * 0.55), Vector3(0, -spread, z + reach), c)


static func _side_fins(kit: MeshKit, at: Vector3, size: float, c: Color) -> void:
	for s: float in [-1.0, 1.0]:
		var p := Vector3(at.x * s, at.y, at.z)
		kit.fin(p, p + Vector3(size * s, -size * 0.35, size * 0.9), p + Vector3(size * 0.1 * s, -size * 0.1, size * 0.8), c)


static func _build(species: int) -> ArrayMesh:
	var s := FishDB.get_species(species)
	var top: Color = s.top
	var belly: Color = s.belly
	var fin: Color = s.fin
	var kit := MeshKit.new()
	if s.has("model"):
		return ModModel.build(s.model)
	match int(s.get("body", species)):
		0:  # Puddle Sprat: plain, slim, silver
			kit.loft([[-0.5, 0.02, 0.02, 0], [-0.36, 0.1, 0.06, 0], [-0.1, 0.14, 0.08, 0], [0.18, 0.09, 0.05, 0], [0.36, 0.035, 0.02, 0]], 6, top, belly)
			_tail(kit, 0.33, 0.14, 0.17, fin)
			kit.fin(Vector3(0, 0.12, -0.08), Vector3(0, 0.24, 0.1), Vector3(0, 0.1, 0.14), fin)
			_eyes(kit, Vector3(0.055, 0.03, -0.36), 0.065)
		1:  # Butterbelly: a swimming dinner plate
			kit.loft([[-0.5, 0.05, 0.04, -0.02], [-0.38, 0.2, 0.12, 0], [-0.12, 0.36, 0.17, 0], [0.12, 0.3, 0.13, 0], [0.3, 0.08, 0.05, 0]], 8, top, belly, Color("ffd764"), 2)
			_tail(kit, 0.27, 0.2, 0.23, fin)
			kit.fin(Vector3(0, 0.33, -0.18), Vector3(0, 0.55, 0.14), Vector3(0, 0.2, 0.2), fin)
			kit.fin(Vector3(0, -0.33, -0.1), Vector3(0, -0.5, 0.16), Vector3(0, -0.2, 0.2), fin)
			_side_fins(kit, Vector3(0.15, -0.06, -0.1), 0.2, fin)
			_eyes(kit, Vector3(0.12, 0.1, -0.33), 0.12)
		2:  # Grumpfish: big underbite, bigger eyebrows
			kit.loft([[-0.46, 0.16, 0.16, -0.06], [-0.3, 0.3, 0.25, 0], [0.0, 0.32, 0.26, 0.02], [0.2, 0.17, 0.13, 0.02], [0.34, 0.07, 0.05, 0.02]], 7, top, belly)
			kit.box(Vector3(0, -0.2, -0.42), Vector3(0.36, 0.12, 0.2), belly)
			kit.box(Vector3(0, -0.11, -0.47), Vector3(0.3, 0.05, 0.1), Color("3a1620"))
			for x: float in [-0.1, 0.1]:
				kit.box(Vector3(x, -0.09, -0.5), Vector3(0.05, 0.09, 0.04), Color("fff6e0"))
			_tail(kit, 0.31, 0.2, 0.2, fin)
			for i in 4:
				kit.fin(Vector3(0, 0.28, -0.22 + i * 0.12), Vector3(0, 0.5 - i * 0.04, -0.1 + i * 0.12), Vector3(0, 0.26, -0.1 + i * 0.12), fin)
			_side_fins(kit, Vector3(0.24, -0.06, -0.05), 0.24, fin)
			_eyes(kit, Vector3(0.2, 0.12, -0.34), 0.13, Color("ffe9a8"))
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0.2 * side, 0.22, -0.37), Vector3(0.14, 0.05, 0.2), fin, Basis(Vector3.RIGHT, -0.45))
		3:  # Noodle Eel
			var rings := [[-0.5, 0.015, 0.015, 0]]
			for i in 11:
				var t := i / 10.0
				rings.append([-0.46 + t * 0.94, lerpf(0.055, 0.012, t * t), lerpf(0.045, 0.01, t * t), 0.0])
			kit.loft(rings, 6, top, belly, Color("7fbf5f"), 2)
			for i in 8:
				var z := -0.28 + i * 0.09
				kit.fin(Vector3(0, 0.04, z), Vector3(0, 0.1, z + 0.05), Vector3(0, 0.035, z + 0.09), fin)
			_eyes(kit, Vector3(0.04, 0.02, -0.44), 0.035)
		4:  # Lantern Gob: all mouth, with a lamp
			kit.loft([[-0.44, 0.22, 0.24, 0], [-0.28, 0.32, 0.3, 0], [0.02, 0.28, 0.24, 0], [0.22, 0.12, 0.1, 0], [0.36, 0.05, 0.04, 0]], 7, top, belly)
			kit.box(Vector3(0, -0.04, -0.45), Vector3(0.42, 0.2, 0.06), Color("1a0f24"))
			for i in 5:
				var x := -0.17 + i * 0.085
				kit.rod(Vector3(x, -0.15, -0.49), Vector3(x, -0.02, -0.5), 0.018, 0.003, 4, Color("f3f0dc"))
				kit.rod(Vector3(x + 0.04, 0.08, -0.49), Vector3(x + 0.04, -0.03, -0.5), 0.018, 0.003, 4, Color("f3f0dc"))
			kit.rod(Vector3(0, 0.28, -0.2), Vector3(0, 0.52, -0.42), 0.015, 0.012, 4, top)
			kit.rod(Vector3(0, 0.52, -0.42), Vector3(0, 0.44, -0.62), 0.012, 0.01, 4, top)
			kit.blob(Vector3(0, 0.41, -0.63), Vector3.ONE * 0.065, MeshKit.glow(Color("7dffcf"), 1.0), 4, 6)
			_tail(kit, 0.32, 0.18, 0.2, fin)
			_side_fins(kit, Vector3(0.26, -0.08, 0.0), 0.2, fin)
			_eyes(kit, Vector3(0.2, 0.17, -0.34), 0.08, Color("d9fff0"))
		5:  # Moonjaw: long, pale, lit spots down its side
			kit.loft([[-0.5, 0.03, 0.03, -0.01], [-0.4, 0.085, 0.06, 0], [-0.18, 0.12, 0.08, 0], [0.12, 0.1, 0.06, 0], [0.34, 0.045, 0.03, 0], [0.44, 0.02, 0.012, 0]], 7, top, belly)
			kit.box(Vector3(0, -0.07, -0.49), Vector3(0.07, 0.025, 0.16), belly, Basis(Vector3.RIGHT, 0.25))
			_tail(kit, 0.41, 0.17, 0.15, fin)
			for i in 6:
				kit.fin(Vector3(0, 0.1, -0.2 + i * 0.07), Vector3(0, 0.2 - i * 0.012, -0.12 + i * 0.07), Vector3(0, 0.09, -0.13 + i * 0.07), fin)
			for i in 6:
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(0.072 * side, 0.0, -0.28 + i * 0.09), Vector3(0.025, 0.028, 0.028), MeshKit.glow(Color("bfe6ff"), 1.0))
			_side_fins(kit, Vector3(0.07, -0.04, -0.2), 0.11, fin)
			_eyes(kit, Vector3(0.055, 0.03, -0.39), 0.045, Color("fff3b0"))
		6:  # Blind Loach: pale, no eyes, long whiskers
			kit.loft([[-0.5, 0.05, 0.07, -0.02], [-0.38, 0.1, 0.11, 0], [-0.1, 0.11, 0.09, 0], [0.18, 0.08, 0.05, 0], [0.36, 0.04, 0.025, 0]], 7, top, belly)
			_tail(kit, 0.33, 0.13, 0.17, fin)
			for side: float in [-1.0, 1.0]:
				for i in 2:
					kit.fin(Vector3(0.05 * side, -0.03, -0.47), Vector3(0.22 * side, -0.1 - 0.06 * i, -0.62 + 0.14 * i), Vector3(0.06 * side, -0.05, -0.45), fin)
				kit.box(Vector3(0.1 * side, 0.03, -0.36), Vector3(0.02, 0.03, 0.04), top.darkened(0.12))
			kit.fin(Vector3(0, 0.1, -0.1), Vector3(0, 0.19, 0.1), Vector3(0, 0.08, 0.22), fin)
			_side_fins(kit, Vector3(0.09, -0.03, -0.22), 0.16, fin)
	return kit.commit()
