class_name TackleLooks
## Rounded tackle models used by the hands and the shop.

const WOOD := Color("a76945")
const LINEN := Color("ffdfab")
const BRASS := Color("dc9862")
const TEAL := Color("438e91")
const DEEP := Color("385565")
static var _nets := {}
static var _lamps := {}
static var _reels := {}
static var _guides := {}
static var _hooks := {}


## The hook with nothing special on it: a worm, or a berry of glow bait from the sea floor.
## Seen up close in the hook glass, so it has a barb and a bead.
static func plain_hook(glowing := false) -> Mesh:
	if _hooks.has(glowing):
		return _hooks[glowing]
	var k := MeshKit.new()
	var steel := Color("c3ced8")
	k.rod(Vector3(0, 0.15, 0), Vector3(0, -0.07, 0), 0.012, 0.014, 6, steel)
	_loop(k, Vector3(0.055, -0.07, 0), Vector2(0.055, 0.062), 0.014, steel, PI, TAU)
	k.rod(Vector3(0.11, -0.07, 0), Vector3(0.112, 0.015, 0), 0.014, 0.003, 6, steel)
	k.rod(Vector3(0.108, -0.01, 0), Vector3(0.08, -0.034, 0), 0.008, 0.002, 5, steel)
	_loop(k, Vector3(0, 0.17, 0), Vector2.ONE * 0.021, 0.008, steel)
	k.blob(Vector3(0, 0.125, 0), Vector3.ONE * 0.031, Color("ff6b57"), 5, 8)
	k.blob(Vector3(0, 0.083, 0), Vector3.ONE * 0.023, Color("fff0ca"), 5, 8)
	if glowing:
		var gold := Color("ffc34d")
		k.blob(Vector3(0.012, -0.055, 0), Vector3(0.074, 0.07, 0.074), MeshKit.glow(gold, 0.75), 6, 9)
		k.blob(Vector3(0.066, 0.006, 0.03), Vector3.ONE * 0.036, MeshKit.glow(gold.lightened(0.3), 0.8), 5, 7)
		k.blob(Vector3(-0.045, 0.012, -0.03), Vector3.ONE * 0.03, MeshKit.glow(gold.lightened(0.2), 0.7), 5, 7)
		for x: float in [-1.0, 1.0]:
			k.fin(Vector3(0.0, 0.01, 0), Vector3(x * 0.075, 0.07, 0.02), Vector3(x * 0.02, 0.045, 0), Color("7fb873"))
	else:
		var worm := Color("ee8d86")
		for i in 9:
			var t := i / 8.0
			var at := Vector3(sin(t * 7.2) * 0.042 + t * 0.06, 0.045 - t * 0.2, cos(t * 7.2) * 0.03)
			k.blob(at, Vector3.ONE * lerpf(0.032, 0.02, t), worm.lerp(Color("ffd0bd"), 0.5 * float(i % 2)), 5, 7)
	_hooks[glowing] = k.commit()
	return _hooks[glowing]


static func gear_mesh(id: String) -> Mesh:
	var k := MeshKit.new()
	match id:
		"line", "strength", "reel", "drag":
			if id in ["reel", "drag"]:
				return reel_mesh(2 if id == "reel" else 3)
			_spool(k, Vector3.ZERO, 0.41, LINEN if id == "line" else TEAL)
		"hook":
			k.rod(Vector3(0, 0.39, 0), Vector3(0, -0.12, 0), 0.043, 0.043, 6, BRASS)
			_loop(k, Vector3(0.19, -0.04, 0), Vector2(0.19, 0.26), 0.042, BRASS, PI, TAU + 0.2)
			_loop(k, Vector3(0, 0.42, 0), Vector2.ONE * 0.087, 0.031, LINEN)
		"sinker":
			k.blob(Vector3(0, -0.08, 0), Vector3(0.25, 0.38, 0.25), DEEP, 5, 8)
			k.blob(Vector3(0.03, -0.14, 0.19), Vector3(0.13, 0.18, 0.07), TEAL, 4, 6)
			_loop(k, Vector3(0, 0.34, 0), Vector2(0.105, 0.13), 0.029, BRASS)
		"net", "dive_bag":
			return net_mesh(2, id == "dive_bag")
		"box", "pack":
			k.blob(Vector3(0, -0.07, 0), Vector3(0.49, 0.33, 0.30), TEAL if id == "box" else WOOD, 5, 9)
			k.blob(Vector3(0, 0.16, 0.05), Vector3(0.46, 0.23, 0.31), DEEP if id == "box" else BRASS, 5, 9)
			_loop(k, Vector3(0, 0.32, 0), Vector2(0.18, 0.12), 0.037, LINEN, 0, PI)
			for x: float in [-0.24, 0.24]:
				k.blob(Vector3(x, 0.03, 0.29), Vector3(0.06, 0.12, 0.05), LINEN, 4, 6)
		"tank":
			for x: float in [-0.19, 0.19]:
				k.blob(Vector3(x, -0.06, 0), Vector3(0.22, 0.42, 0.22), TEAL, 5, 8)
				k.rod(Vector3(x, -0.26, 0), Vector3(x, -0.16, 0), 0.207, 0.218, 8, DEEP)
				k.blob(Vector3(x, 0.35, 0), Vector3(0.102, 0.12, 0.10), BRASS, 4, 7)
			k.rod(Vector3(-0.19, 0.35, 0), Vector3(0.19, 0.35, 0), 0.035, 0.035, 6, LINEN)
		"fins":
			return Items.mesh_of("flippers")
		"suit":
			k.blob(Vector3.ZERO, Vector3(0.31, 0.39, 0.14), DEEP, 5, 8)
			k.blob(Vector3(0.0, 0.14, 0.06), Vector3(0.24, 0.23, 0.15), TEAL, 4, 7)
			for x: float in [-1.0, 1.0]:
				k.rod(Vector3(0.21 * x, 0.21, 0), Vector3(0.39 * x, -0.08, 0), 0.115, 0.076, 6, TEAL)
				k.rod(Vector3(0.13 * x, 0, 0), Vector3(0.19 * x, -0.46, 0), 0.14, 0.081, 6, DEEP)
			k.rod(Vector3(0, 0.27, 0.205), Vector3(0, -0.27, 0.16), 0.019, 0.019, 5, LINEN)
		"lamp":
			return lamp_mesh(2)
		"can", "axe", "pick":
			return Items.mesh_of("crystal_" + id if id != "can" else id)
		"boots":
			for x: float in [-0.22, 0.22]:
				k.blob(Vector3(x, -0.13, 0.09), Vector3(0.18, 0.17, 0.29), BRASS, 5, 8)
				k.blob(Vector3(x, 0.12, -0.055), Vector3(0.17, 0.25, 0.16), WOOD, 5, 8)
				k.rod(Vector3(x, 0.20, -0.06), Vector3(x, 0.29, -0.06), 0.165, 0.14, 8, LINEN)
	return k.commit()


static func _loop(k: MeshKit, center: Vector3, radius: Vector2, wire: float, ink: Color, from := 0.0, to := TAU) -> void:
	for i in 16:
		var a := Vector2.from_angle(lerpf(from, to, i / 16.0)) * radius
		var b := Vector2.from_angle(lerpf(from, to, (i + 1) / 16.0)) * radius
		k.rod(center + Vector3(a.x, a.y, 0), center + Vector3(b.x, b.y, 0), wire, wire, 6, ink, false)


static func _spool(k: MeshKit, at: Vector3, size: float, color: Color) -> void:
	k.blob(at, Vector3(size * 0.93, size * 0.93, size * 0.47), color, 5, 10)
	for side: float in [-1.0, 1.0]:
		k.blob(at + Vector3.BACK * side * size * 0.38, Vector3(size, size, size * 0.23), BRASS, 4, 10)
		k.blob(at + Vector3.BACK * side * size * 0.56, Vector3(size * 0.32, size * 0.32, size * 0.15), DEEP, 4, 8)
	for i in 3:
		_loop(k, at + Vector3.BACK * (i - 1) * size * 0.18, Vector2.ONE * size * 0.91, size * 0.035, color.lightened(0.13))


static func reel_mesh(tier: int) -> Mesh:
	if not _reels.has(tier):
		var k := MeshKit.new()
		var size := 0.28 + tier * 0.037
		_spool(k, Vector3.ZERO, size, [LINEN, LINEN, TEAL, Color("99c7db"), LINEN][tier])
		k.rod(Vector3(0, 0, size * 0.58), Vector3(size * 0.83, 0.08, size * 0.81), size * 0.15, size * 0.12, 6, BRASS)
		k.blob(Vector3(size * 0.83, 0.08, size * 0.88), Vector3(0.07, 0.08, 0.09), DEEP, 4, 8)
		_reels[tier] = k.commit()
	return _reels[tier]


static func guide_mesh(tier: int) -> Mesh:
	if not _guides.has(tier):
		var k := MeshKit.new()
		var ink: Color = [BRASS, BRASS, TEAL, Color("8cc8d0"), LINEN][tier]
		var span := Vector2(0.072 + 0.006 * tier, 0.052 + 0.006 * tier)
		_loop(k, Vector3(0, -0.04, 0), span, 0.011 + 0.001 * tier, ink)
		k.rod(Vector3.ZERO, Vector3(0, -0.04, 0), 0.017, 0.016, 6, BRASS)
		_guides[tier] = k.commit()
	return _guides[tier]


static func net_mesh(tier: int, bag := false) -> Mesh:
	var key := tier * 2 + int(bag)
	if not _nets.has(key):
		var k := MeshKit.new()
		var rim := Vector2(0.33 + 0.07 * tier, 0.36 + 0.05 * tier)
		var ink: Color = [BRASS, TEAL, Color("7ccbd5"), LINEN][tier]
		_loop(k, Vector3.UP * 0.23, rim, 0.038 if not bag else 0.028, ink)
		var tip := Vector3(0, -0.24, -0.40)
		for i in 12:
			var a := Vector2.from_angle(i * TAU / 12.0) * rim
			var b := Vector2.from_angle((i + 1) * TAU / 12.0) * rim
			var top := Vector3(a.x, a.y + 0.23, 0)
			var other := Vector3(b.x, b.y + 0.23, 0)
			for step in 3:
				var t := step / 3.0
				var p := top.lerp(tip, t) - Vector3.BACK * sin(t * PI) * 0.13
				var q := top.lerp(tip, t + 1.0 / 3.0) - Vector3.BACK * sin((t + 1.0 / 3.0) * PI) * 0.13
				var across := other.lerp(tip, t) - Vector3.BACK * sin(t * PI) * 0.13
				# Thin knots leave the fish visible through the net.
				k.rod(p, q, 0.012, 0.01, 4, LINEN, false)
				k.rod(p, across, 0.011, 0.01, 4, LINEN, false)
		if not bag:
			var join := Vector3(0, 0.23 - rim.y, 0)
			k.rod(join, join + Vector3(0, -0.72, 0.20), 0.054, 0.061, 7, WOOD)
			k.blob(join + Vector3(0, -0.71, 0.2), Vector3(0.065, 0.16, 0.066), ink, 4, 7)
		_nets[key] = k.commit()
	return _nets[key]


static func lamp_mesh(tier: int) -> Mesh:
	if not _lamps.has(tier):
		var k := MeshKit.new()
		var radius := 0.24 + tier * 0.049
		k.blob(Vector3.ZERO, Vector3(radius * 0.86, radius * 0.86, 0.37), TEAL, 5, 9)
		k.blob(Vector3(0, 0, -0.27), Vector3(radius, radius, 0.16), BRASS, 5, 9)
		k.blob(Vector3(0, 0, -0.38), Vector3(radius * 0.78, radius * 0.78, 0.085), MeshKit.glow(LINEN, 0.9), 5, 9)
		_loop(k, Vector3(0, 0.15, 0.04), Vector2(0.13, 0.19), 0.045, DEEP, 0, PI)
		for i in tier:
			k.blob(Vector3(0, radius * 0.72, 0.19 - i * 0.11), Vector3(0.106, 0.07, 0.045), LINEN, 3, 6)
		_lamps[tier] = k.commit()
	return _lamps[tier]


static func crystal_tool(axe: bool) -> ArrayMesh:
	var k := MeshKit.new()
	var crystal := Color("77c5cb")
	var shine := Color("bff7e7")
	k.rod(Vector3.DOWN * 0.51, Vector3.UP * 0.32, 0.064, 0.048, 8, WOOD)
	k.blob(Vector3(0, -0.41, 0), Vector3(0.077, 0.18, 0.071), DEEP, 5, 8)
	k.blob(Vector3(0, 0.29, 0), Vector3(0.14, 0.14, 0.097), BRASS, 5, 8)
	if axe:
		k.blob(Vector3(0.16, 0.31, 0), Vector3(0.24, 0.18, 0.094), crystal, 5, 7, 0.0, null, shine)
		k.blob(Vector3(0.30, 0.30, 0.03), Vector3(0.09, 0.16, 0.055), shine, 4, 7)
		k.blob(Vector3(-0.10, 0.29, 0), Vector3(0.14, 0.10, 0.081), TEAL, 4, 7)
	else:
		for side: float in [-1.0, 1.0]:
			var joint := Vector3(side * 0.20, 0.33, 0)
			var tip := Vector3(side * 0.48, 0.17 + 0.035 * side, 0)
			k.rod(Vector3(0, 0.33, 0), joint, 0.094, 0.082, 7, crystal)
			k.rod(joint, tip, 0.082, 0.012, 6, shine if side > 0.0 else crystal)
			k.blob(joint, Vector3(0.13, 0.083, 0.083), crystal, 5, 7)
	return k.commit()
