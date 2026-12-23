class_name SubFittingModels
extends RefCounted
## What the fittings look like on a hull, and as things in the pack. Every mesh is built
## once and shared. MOUNTS says where each one sits; a new kind of submarine adds its own.

const BRASS := WalnutModel.BRASS
const COPPER := WalnutModel.COPPER
const WOOD := WalnutModel.WALNUT
const RIM := WalnutModel.RIM
const DARK := WalnutModel.DARK_WOOD
const LINEN := WalnutModel.LINEN
const SPARK := Color("9ff0dc")
const WICKER := Color("c79a62")
const WING := Color("d8a05a")
const SUN_GREEN := Color("7fb04c")
const MOSS := Color("7da34a")
const CLAY := Color("cf8a63")
const CONCH := Color("f3dcc0")
const BLUSH := Color("ee9e86")

## Place on the hull, how it's turned, and `hold`: which way its bracket reaches for the
## wood. The bands lie `belt` far down the hull and leave the bow and the stern free.
## Places are chosen so that nothing runs into the glass, a paddle, a rider or another
## fitting; tests/subs.gd measures that.
const MOUNTS := {
	Ship.WALNUT: {
		"shell": {"belt": [0.84, 1.22]}, "hearth": {"belt": [0.43, 0.43]},
		"jar": {"at": Vector3(0, 0.56, 0.89)}, "leaf": {"at": Vector3(0.17, 0.33, 1.03)},
		"whirl": {"at": Vector3(0, -0.36, 1.14), "hold": Vector3(0, 0.12, -1)}, "bright": {"at": Vector3(0.70, 0.42, -0.70), "pair": true, "hold": Vector3(-0.35, -1, 0.1)},
		"roomy": {"at": Vector3(0, 0.17, 1.27), "hold": Vector3(0, 0, -1)}, "echo": {"at": Vector3(0.98, 0.10, -0.20), "hold": Vector3(-1, -0.1, 0)},
		"moss": {}, "bubbles": {"at": Vector3(-0.99, 0.10, -0.12), "hold": Vector3(1, -0.1, 0)},
		"arm": {"hold": Vector3(0, 1, 0)}, "drill": {"hold": Vector3(-1, 0, 0.4)}, "bowl": {"hold": Vector3(1, 0, 0.4)},
	},
	Ship.HAZELNUT: {
		"shell": {"belt": [0.78, 1.16]}, "hearth": {"belt": [0.56, 0.56]},
		"jar": {"at": Vector3(-0.74, 0.30, 0.46), "hold": Vector3(1, 0, -0.1)}, "leaf": {"at": Vector3(-0.14, 1.09, 0.52), "turn": -1.25},
		"whirl": {"at": Vector3(0, -0.52, 0.86), "size": 0.76, "hold": Vector3(0, 0.45, -1)}, "bright": {"at": Vector3(0.63, 0.55, -0.60), "pair": true, "hold": Vector3(-0.5, -1, 0.3)},
		"roomy": {"at": Vector3(0.74, 0.40, 0.47), "size": 0.8, "turn": PI / 2, "hold": Vector3(-1, 0, -0.1)}, "echo": {"at": Vector3(0.42, 1.15, 0.50), "hold": Vector3(-0.2, -1, 0)},
		"moss": {}, "bubbles": {"at": Vector3(-0.47, -0.20, 0.76), "hold": Vector3(1, 0.1, -0.5)},
		"arm": {"hold": Vector3(0, 1, 0)}, "drill": {"hold": Vector3(-1, 0.1, 0.3)}, "bowl": {"hold": Vector3(1, 0.1, 0.3)},
	},
	# Everything is bigger on the Coconut: `size` for what stands on it, `fat` for the bands.
	Ship.COCONUT: {
		"shell": {"belt": [0.50, 0.80], "fat": 2.6}, "hearth": {"belt": [0.30, 0.30], "fat": 2.6},
		"jar": {"at": Vector3(0.0, 1.93, 3.05), "size": 2.0}, "leaf": {"at": Vector3(0.62, 1.86, 2.95), "size": 1.7, "turn": 0.5},
		"whirl": {"at": Vector3(0, -1.55, 3.95), "size": 2.3, "hold": Vector3(0, 0.1, -1)}, "bright": {"at": Vector3(1.98, 0.92, -3.32), "pair": true, "size": 2.0, "hold": Vector3(-0.7, -0.4, 0.8)},
		"roomy": {"at": Vector3(-1.75, 0.95, 3.45), "size": 2.0, "turn": -0.45, "hold": Vector3(0.6, -0.2, -1)}, "echo": {"at": Vector3(2.35, 1.72, -1.30), "size": 2.1, "hold": Vector3(-0.7, -0.7, 0)},
		"moss": {}, "bubbles": {"at": Vector3(-2.38, 1.66, -1.30), "size": 1.9, "hold": Vector3(0.7, -0.7, 0)},
	},
}


static func make(key: String, build: Callable) -> ArrayMesh:
	return WalnutModel._make("fit_" + key, func(k: MeshKit) -> void:
		var s := Soft.new()
		build.call(s)
		DeepLooks.join(k, s))


static func part(parent: Node3D, key: String, build: Callable, material: Material = null) -> MeshInstance3D:
	return WalnutModel.mesh(parent, make(key, build), material)


static func mount(kind: String, id: String) -> Dictionary:
	return MOUNTS.get(kind, MOUNTS[Ship.WALNUT]).get(id, {})


static func hull(kind: String, a: float, t: float, lip: float) -> Vector3:
	if kind == Ship.COCONUT:
		return CocoHull.bowl(a, t, lip)
	return HazelnutModel.bowl(a, t, lip) if kind == Ship.HAZELNUT else WalnutModel._bowl(a, t, lip)


## Is this point in the wood, or under the glass?
static func within(kind: String, p: Vector3) -> bool:
	if kind == Ship.COCONUT:
		return CocoHull.out(p) < 1.0
	if kind == Ship.HAZELNUT:
		p.z -= HazelnutModel.TIP * pow(clampf((p.z - HazelnutModel.MIDDLE.z) / (HazelnutModel.SIZE.z + HazelnutModel.TIP), 0.0, 1.0), 9.0)
		return ((p - HazelnutModel.MIDDLE) / HazelnutModel.SIZE).length_squared() < 1.0
	return p.y < 0.23 and ((p - Vector3(0, 0.23, 0)) / Vector3(0.83, 0.91, 1.13)).length_squared() < 1.0


## The copper arm that holds a fitting: from its middle to the wood, and no further.
static func bracket(s: Soft, kind: String, id: String) -> void:
	var place := mount(kind, id)
	if not place.has("hold"):
		return
	var from: Vector3 = place.at if place.has("at") else SubToolRig.root_of(id, kind)
	for side: float in ([1.0, -1.0] if place.get("pair", false) else [1.0]):
		var start := from * Vector3(side, 1, 1)
		var way: Vector3 = (place.hold as Vector3).normalized() * Vector3(side, 1, 1)
		var at := start
		for i in 90:
			if within(kind, at):
				break
			at += way * 0.006
		var fat := float(place.get("size", 1.0)) if kind == Ship.COCONUT else 1.0
		s.limb(start + way * 0.03, at + way * 0.02, 0.026 * fat, 0.030 * fat, COPPER, true, 8)
		s.ball(at + way * 0.004, Vector3(0.056, 0.056, 0.020) * fat, BRASS, Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT), 6)


# ------------------------------------------------------------------ bands round the hull

## Where along the hull a band runs: both flanks, not the bow and not the stern.
const FROM := 0.62
const TO := 2.30


static func _flank(side: float, t: float) -> float:
	return -PI / 2 + side * lerpf(FROM, TO, t)

## A second skin of staves low on both flanks, with copper straps over it.
static func staves(s: Soft, kind: String) -> void:
	var belt: Array = mount(kind, "shell").belt
	var many := 9
	var fat := float(mount(kind, "shell").get("fat", 1.0))
	for side: float in [-1.0, 1.0]:
		for i in many:
			var a := _flank(side, (i + 0.5) / many)
			var wide := (TO - FROM) / many
			var rows: Array = []
			for r in 5:
				var t := lerpf(belt[0] - 0.02 * (i % 2), belt[1], r / 4.0)
				var line: Array[Vector3] = []
				for j in 3:
					line.append(hull(kind, a + (j - 1) * wide * 0.49, t, fat * (0.048 + (0.018 if j == 1 else 0.0) - (0.03 if r in [0, 4] else 0.0))))
				rows.append(line)
			var tone := (WOOD if kind != Ship.HAZELNUT else HazelnutModel.NUT).lerp(RIM, 0.12 + 0.16 * (i % 3))
			s.sheet(rows, func(_r: int, _j: int) -> Color: return tone, Vector3(0, 0.2, 0), false, false)
		for t: float in [belt[0] + 0.05, belt[1] - 0.06]:
			_band(s, kind, side, t, 0.072 * fat, 0.022 * fat, COPPER)
		for i in 5:
			s.ball(hull(kind, _flank(side, (i + 0.5) / 5.0), belt[0] + 0.05, 0.088 * fat), Vector3.ONE * 0.022 * fat, BRASS, Basis.IDENTITY, 5)


static func _band(s: Soft, kind: String, side: float, t: float, lip: float, thick: float, c: Color) -> void:
	var points: Array = []
	for i in 13:
		points.append(hull(kind, _flank(side, i / 12.0), t, lip if i > 0 and i < 12 else 0.0))
	HazelnutModel.line(s, points, thick, thick, c, 6)


## Warm stones in a copper band along both flanks.
static func stones(s: Soft, kind: String) -> void:
	var t: float = mount(kind, "hearth").belt[0]
	var fat := float(mount(kind, "hearth").get("fat", 1.0))
	for side: float in [-1.0, 1.0]:
		_band(s, kind, side, t, 0.022 * fat, 0.024 * fat, COPPER)
		for i in 5:
			var a := _flank(side, (i + 0.5) / 5.0)
			var at := hull(kind, a, t, 0.03 * fat)
			var out := (at - hull(kind, a, t, -0.2)).normalized()
			var turn := Basis.looking_at(out)
			s.ball(at, Vector3(0.088, 0.075, 0.05) * fat, COPPER.darkened(0.12), turn, 6)
			s.ball(at + out * 0.022 * fat, Vector3(0.067, 0.055, 0.05) * fat, MeshKit.glow(Color("ff9a56").lerp(Color("ffd08a"), 0.35 * (i % 2)), 0.6), turn, 6)


# ------------------------------------------------------------------ one by one

## A stout jar on a brass foot. What's in it is its own mesh, so it can rise and fall.
static func jar(s: Soft) -> void:
	s.limb(Vector3(0, 0.0, 0), Vector3(0, 0.045, 0), 0.118, 0.105, BRASS, false, 14)
	s.ball(Vector3(0, 0.0, 0), Vector3(0.118, 0.03, 0.118), BRASS.darkened(0.1), Basis.IDENTITY, 7)
	s.ball(Vector3(0, 0.045, 0), Vector3(0.105, 0.02, 0.105), BRASS, Basis.IDENTITY, 6)
	s.ring(Vector3(0, 0.285, 0), Vector2(0.075, 0.075), 0.02, BRASS)
	s.ball(Vector3(0, 0.305, 0), Vector3(0.072, 0.036, 0.072), WOOD, Basis.IDENTITY, 7)
	s.ball(Vector3(0, 0.345, 0), Vector3.ONE * 0.024, BRASS, Basis.IDENTITY, 6)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		HazelnutModel.line(s, [Vector3(cos(a) * 0.112, 0.03, sin(a) * 0.112), Vector3(cos(a) * 0.132, 0.16, sin(a) * 0.132), Vector3(cos(a) * 0.082, 0.285, sin(a) * 0.082)], 0.010, 0.010, COPPER, 5)


static func jar_glass(s: Soft) -> void:
	s.ball(Vector3(0, 0.165, 0), Vector3(0.124, 0.130, 0.124), Color(0.85, 1.0, 0.97), Basis.IDENTITY, 10)


## Drawn from its foot up: the rig stretches it to how full the jar is.
static func jar_sparks(s: Soft) -> void:
	s.limb(Vector3.ZERO, Vector3(0, 1, 0), 0.094, 0.090, MeshKit.glow(SPARK, 0.55), false, 12)
	s.ball(Vector3(0, 1, 0), Vector3(0.090, 0.10, 0.090), MeshKit.glow(SPARK.lightened(0.35), 0.75), Basis.IDENTITY, 7)
	s.ball(Vector3.ZERO, Vector3(0.094, 0.10, 0.094), MeshKit.glow(SPARK, 0.5), Basis.IDENTITY, 7)


static func jar_motes(s: Soft) -> void:
	for i in 6:
		var a := i * 2.4
		s.ball(Vector3(cos(a) * 0.058, -0.06 + 0.024 * i, sin(a) * 0.058), Vector3.ONE * (0.012 + 0.004 * (i % 2)), MeshKit.glow(Color("fffbe0"), 1.0), Basis.IDENTITY, 5)


static func stalk(s: Soft) -> void:
	# It bends back over the stern, clear of the glass and of heads.
	s.chain([Vector3.ZERO, Vector3(-0.02, 0.22, 0.08), Vector3(-0.07, 0.44, 0.28), LEAF_HUB], [0.034, 0.028, 0.024, 0.028], func(i: int) -> Color: return SUN_GREEN.darkened(0.22 - 0.05 * i))
	s.ring(Vector3(0, 0.02, 0), Vector2(0.04, 0.04), 0.014, BRASS)
	s.drop(Vector3(-0.02, 0.20, 0.07), Vector3(0.14, 0.27, 0.15), 0.055, 0.014, SUN_GREEN, true, Vector3(0.2, 1, 0))


const LEAF_HUB := Vector3(-0.14, 0.60, 0.58)
const LEAFLETS := 7


## One leaflet, lying along -Z from the hub, with round glass beads that drink the light.
static func leaflet(s: Soft) -> void:
	var rows: Array = []
	for i in 9:
		var t := i / 8.0
		var wide := 0.135 * pow(sin(PI * pow(clampf(0.05 + 0.95 * t, 0.0, 1.0), 0.8)), 0.7) + (0.004 if i < 8 else -0.002)
		var line: Array[Vector3] = []
		for j in 5:
			var across := (j - 2) / 2.0
			line.append(Vector3(across * wide, 0.035 * sin(t * PI) + 0.022 * across * across, -0.03 - 0.44 * t))
		rows.append(line)
	s.sheet(rows, func(i: int, j: int) -> Color: return SUN_GREEN.lightened(0.06 + 0.12 * float((i + j) % 2)), Vector3(0, -1, -0.2), false, true)
	s.limb(Vector3(0, 0.0, 0), Vector3(0, 0.03, -0.40), 0.014, 0.006, Color("d4d67c"), true, 6)
	for i in 3:
		s.ball(Vector3(0, 0.047, -0.12 - 0.115 * i), Vector3(0.036, 0.022, 0.044) * (1.0 - 0.13 * i), Color("cfeee6"), Basis.IDENTITY, 6)


static func leaflet_lit(s: Soft) -> void:
	for i in 3:
		s.ball(Vector3(0, 0.050, -0.12 - 0.115 * i), Vector3(0.038, 0.025, 0.046) * (1.0 - 0.13 * i), MeshKit.glow(Color("fff0a8"), 0.85), Basis.IDENTITY, 6)


static func leaf_hub(s: Soft) -> void:
	s.ball(LEAF_HUB, Vector3(0.075, 0.05, 0.075), Color("e9b64c"), Basis.IDENTITY, 7)
	for i in 6:
		var a := TAU * i / 6.0
		s.ball(LEAF_HUB + Vector3(cos(a) * 0.04, 0.04, sin(a) * 0.04), Vector3.ONE * 0.017, Color("f6dc88"), Basis.IDENTITY, 5)


static func whirl_mount(s: Soft) -> void:
	s.ring(Vector3(0, 0.0, -0.02), Vector2(0.052, 0.052), 0.016, BRASS, Basis(Vector3.RIGHT, PI / 2))


## Two maple keys joined at their seeds, the way they fall in autumn.
static func whirl(s: Soft) -> void:
	for half in 2:
		var turn := Basis(Vector3.BACK, PI * half)
		s.ball(turn * Vector3(0.055, 0, 0), Vector3(0.062, 0.052, 0.040), Color("a9743e"), turn, 7)
		var rows: Array = []
		for i in 9:
			var t := i / 8.0
			var wide := 0.034 + 0.110 * sin(PI * clampf(t, 0.0, 0.97)) * (0.55 + 0.75 * t)
			var line: Array[Vector3] = []
			for j in 5:
				var across := j / 4.0
				line.append(turn * Vector3(0.09 + 0.25 * t, 0.028 - wide * across * 1.35 + 0.02 * sin(t * 3.0), 0.07 * (across - 0.4) * (0.5 + t)))
			rows.append(line)
		s.sheet(rows, func(i: int, j: int) -> Color: return WING.lightened(0.05 + 0.07 * float((i + j) % 2) + 0.05 * j), Vector3(0, 0, -1), false, true)
		s.limb(turn * Vector3(0.05, 0.028, 0), turn * Vector3(0.335, 0.03, -0.02), 0.017, 0.008, WING.darkened(0.25), true, 7)
	s.ball(Vector3(0, 0, 0.01), Vector3(0.036, 0.036, 0.055), BRASS, Basis.IDENTITY, 7)


## A round headlamp in a brass cup.
static func headlamp(s: Soft) -> void:
	s.ball(Vector3(0, 0, 0.035), Vector3(0.092, 0.092, 0.085), BRASS, Basis.IDENTITY, 9)
	s.ring(Vector3(0, 0, -0.012), Vector2(0.088, 0.088), 0.016, COPPER, Basis(Vector3.RIGHT, PI / 2))
	s.ball(Vector3(0, 0, -0.012), Vector3(0.080, 0.080, 0.045), Color("efe2c4"), Basis.IDENTITY, 8)
	s.ball(Vector3(0, 0.095, 0.03), Vector3(0.018, 0.02, 0.018), COPPER, Basis.IDENTITY, 5)


static func headlamp_lit(s: Soft) -> void:
	s.ball(Vector3(0, 0, -0.016), Vector3(0.082, 0.082, 0.05), MeshKit.glow(WalnutModel.GOLD, 0.95), Basis.IDENTITY, 8)


## A wicker creel with a lid, a strap and something green sticking out.
static func creel(s: Soft) -> void:
	for i in 5:
		var y := -0.115 + i * 0.05
		var r := 0.205 + 0.018 * sin(PI * i / 4.0)
		s.ring(Vector3(0, y, 0), Vector2(r, r * 0.50), 0.031, WICKER.darkened(0.09 * (i % 2)), Basis.IDENTITY, 1.0)
	s.ball(Vector3(0, -0.12, 0), Vector3(0.205, 0.05, 0.105), WICKER.darkened(0.15), Basis.IDENTITY, 7)
	s.ball(Vector3(0, 0.105, 0), Vector3(0.232, 0.050, 0.128), WICKER.lightened(0.10), Basis.IDENTITY, 8)
	for side: float in [-1.0, 1.0]:
		s.limb(Vector3(0.10 * side, 0.145, 0.0), Vector3(0.10 * side, 0.09, 0.125), 0.018, 0.018, DARK, true, 6)
		s.limb(Vector3(0.10 * side, 0.09, 0.125), Vector3(0.10 * side, -0.10, 0.135), 0.018, 0.016, DARK, true, 6)
		s.ball(Vector3(0.10 * side, 0.0, 0.140), Vector3(0.026, 0.022, 0.012), BRASS, Basis.IDENTITY, 5)
	s.drop(Vector3(0.12, 0.10, -0.02), Vector3(0.22, 0.24, -0.05), 0.05, 0.014, SUN_GREEN, true, Vector3.BACK)


## A conch with its mouth forward. Hum into the small end and the sea hums back.
static func conch(s: Soft) -> void:
	for i in 9:
		var t := i / 8.0
		var r := lerpf(0.118, 0.018, pow(t, 0.8))
		var at := Vector3(0.012 * sin(i * 1.6), 0.012 * cos(i * 1.6), -0.02 + 0.30 * t)
		s.ball(at, Vector3(r, r, r * 0.55), CONCH.lerp(BLUSH, 0.30 * (i % 2)), Basis(Vector3.RIGHT, 0.2), 6)
		if i < 5:
			for j in 5:
				var a := TAU * j / 5.0 + i * 0.5
				s.ball(at + Vector3(cos(a), sin(a), 0) * r * 0.96, Vector3.ONE * r * 0.17, CONCH.lightened(0.12), Basis.IDENTITY, 4)
	var lip: Array = []
	for i in 13:
		var a := TAU * i / 12.0
		lip.append(Vector3(cos(a) * 0.105, sin(a) * 0.135, -0.075 - 0.035 * cos(a)))
	HazelnutModel.line(s, lip, 0.026, 0.026, CONCH.lightened(0.10), 6)
	s.ball(Vector3(0, 0, -0.055), Vector3(0.092, 0.120, 0.04), BLUSH, Basis.IDENTITY, 8)
	s.ball(Vector3(0, 0, -0.082), Vector3(0.055, 0.075, 0.02), Color("b8605a"), Basis.IDENTITY, 7)
	s.ring(Vector3(0, 0, 0.09), Vector2(0.10, 0.10), 0.014, BRASS, Basis(Vector3.RIGHT, PI / 2))


## Fat cushions of moss with two tiny flowers, lying on a paddle from its root outwards.
static func moss(s: Soft, side: float) -> void:
	for i in 9:
		var t := i / 8.0
		var at := Vector3(side * (0.10 + 0.44 * t), 0.045 - 0.07 * t, -0.06 + 0.10 * sin(i * 2.1))
		s.ball(at, Vector3(0.078, 0.044, 0.085) * (1.0 - 0.25 * t), MOSS.lightened(0.10 * (i % 3)), Basis.IDENTITY, 6)
		s.ball(at - Vector3.UP * 0.055, Vector3(0.066, 0.04, 0.075) * (1.0 - 0.25 * t), MOSS.darkened(0.12), Basis.IDENTITY, 6)
	for i in 3:
		var at := Vector3(side * (0.16 + 0.15 * i), 0.090 - 0.03 * i, -0.05 + 0.08 * (i % 2))
		s.limb(at - Vector3.UP * 0.03, at, 0.005, 0.005, MOSS.lightened(0.3), false, 5)
		s.ball(at, Vector3(0.019, 0.014, 0.019), Color("fdf3dc") if i != 1 else Color("f3b6c4"), Basis.IDENTITY, 5)


## A round clay pot full of holes, with a brass spout on top.
static func pot(s: Soft) -> void:
	s.ball(Vector3.ZERO, Vector3(0.135, 0.125, 0.135), CLAY, Basis.IDENTITY, 10)
	s.ring(Vector3(0, 0.03, 0), Vector2(0.137, 0.137), 0.012, CLAY.lightened(0.25))
	s.ring(Vector3(0, -0.04, 0), Vector2(0.131, 0.131), 0.012, CLAY.lightened(0.25))
	for i in 8:
		var a := TAU * i / 8.0
		s.ball(Vector3(cos(a) * 0.118, 0.066, sin(a) * 0.118), Vector3.ONE * 0.017, DARK, Basis.IDENTITY, 5)
	s.limb(Vector3(0, 0.11, 0), Vector3(0, 0.17, 0), 0.055, 0.046, BRASS, true, 9)
	s.ring(Vector3(0, 0.175, 0), Vector2(0.056, 0.056), 0.014, BRASS)


# ------------------------------------------------------------------ in the pack

static func item_mesh(id: String) -> ArrayMesh:
	var k := MeshKit.new()
	var s := Soft.new()
	var big := 2.6
	match id:
		"shell":
			for i in 3:
				s.limb(Vector3(-0.42, -0.16 + 0.19 * i, 0.10 * absf(i - 1.0)), Vector3(0.42, -0.16 + 0.19 * i, 0.10 * absf(i - 1.0)), 0.10, 0.10, WOOD.lerp(RIM, 0.2 + 0.18 * i), true, 9)
			for x: float in [-0.24, 0.24]:
				s.limb(Vector3(x, -0.26, 0.02), Vector3(x, 0.32, 0.02), 0.075, 0.075, COPPER, true, 8)
				for y: float in [-0.14, 0.05, 0.22]:
					s.ball(Vector3(x, y, -0.075), Vector3.ONE * 0.034, BRASS, Basis.IDENTITY, 5)
		"hearth":
			for i in 5:
				var a := lerpf(-1.1, 1.1, i / 4.0)
				var at := Vector3(sin(a) * 0.46, -cos(a) * 0.30 + 0.12, 0)
				s.ball(at, Vector3(0.155, 0.145, 0.10), COPPER.darkened(0.12), Basis.IDENTITY, 7)
				s.ball(at - Vector3.BACK * 0.05, Vector3(0.115, 0.105, 0.09), MeshKit.glow(Color("ff9a56").lerp(Color("ffd08a"), 0.4 * (i % 2)), 0.6), Basis.IDENTITY, 7)
		"jar":
			jar(s)
			jar_glass(s)
			s.ball(Vector3(0, 0.13, 0), Vector3(0.10, 0.09, 0.10), MeshKit.glow(SPARK, 0.6), Basis.IDENTITY, 8)
			# With the leaf that feeds it, still small.
			HazelnutModel.line(s, [Vector3(0.06, 0.32, 0), Vector3(0.10, 0.40, 0.02), Vector3(0.16, 0.45, 0.02)], 0.014, 0.010, SUN_GREEN.darkened(0.2), 6)
			for i in 5:
				var a := TAU * i / 5.0
				s.drop(Vector3(0.16, 0.45, 0.02), Vector3(0.16 + cos(a) * 0.10, 0.47, 0.02 + sin(a) * 0.10), 0.036, 0.010, SUN_GREEN.lightened(0.08 * (i % 2)), true, Vector3.UP)
			_grow(s, 2.1, Vector3(-0.03, -0.24, 0))
		"whirl":
			whirl(s)
			_grow(s, 1.75, Vector3.ZERO)
			var tip := Transform3D(Basis(Vector3.BACK, 0.7), Vector3.ZERO)
			s.verts = tip * s.verts
			s.norms = tip * s.norms
		"bright":
			headlamp(s)
			s.ball(Vector3(0, 0, -0.016), Vector3(0.080, 0.080, 0.048), MeshKit.glow(WalnutModel.GOLD, 0.55), Basis.IDENTITY, 8)
			_grow(s, 3.6, Vector3(0, 0.02, -0.03))
		"roomy":
			creel(s)
			_grow(s, 2.0, Vector3.ZERO)
		"echo":
			conch(s)
			_grow(s, 2.3, Vector3(0, 0.02, -0.10))
		"moss":
			moss(s, 1.0)
			_grow(s, 1.9, Vector3(-0.32, 0, 0))
		"bubbles":
			pot(s)
			_grow(s, 2.5, Vector3(0, -0.03, 0))
		"arm":
			# The claw by itself, a little open.
			SubToolModels.palm(k)
			for i in 3:
				var finger := MeshKit.new()
				SubToolModels.finger(finger)
				var turn := Transform3D(Basis(Vector3.BACK, TAU * i / 3.0), Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 0.07, -0.1))
				k.verts.append_array(turn * finger.verts)
				k.norms.append_array(Transform3D(turn.basis, Vector3.ZERO) * finger.norms)
				k.cols.append_array(finger.cols)
			k.rod(Vector3(0, 0, 0.0), Vector3(0, 0, 0.24), 0.05, 0.05, 9, COPPER)
			_grow_kit(k, 2.0, Vector3(0, 0, 0.06))
		"drill":
			SubToolModels.drill_body(k)
			var tip := MeshKit.new()
			SubToolModels.bit(tip)
			k.verts.append_array(Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.17)) * tip.verts)
			k.norms.append_array(tip.norms)
			k.cols.append_array(tip.cols)
			_grow_kit(k, 1.25, Vector3(0, 0, 0.13))
		"bowl":
			SubToolModels.bowl_frame(k)
			k.blob(Vector3.ZERO, Vector3(0.19, 0.17, 0.19), Color("a9dfe4"), 7, 14)
			_grow_kit(k, 1.9, Vector3(-0.04, 0, -0.03))
	DeepLooks.join(k, s)
	if id in ["hearth", "bright", "echo", "whirl", "arm", "drill"]:
		# On a ship they look ahead. In the pack they look at us.
		var about := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		k.verts = about * k.verts
		k.norms = about * k.norms
	return k.commit()


static func _grow(s: Soft, size: float, shift: Vector3) -> void:
	s.verts = Transform3D(Basis.from_scale(Vector3.ONE * size), shift * size) * s.verts


static func _grow_kit(k: MeshKit, size: float, shift: Vector3) -> void:
	k.verts = Transform3D(Basis.from_scale(Vector3.ONE * size), shift * size) * k.verts
