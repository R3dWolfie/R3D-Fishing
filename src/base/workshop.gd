class_name Workshop
## Models for the workshop, and for the things it makes.

const METAL := Color("8d98a8")
const CASE := Color("3a4152")
const PINK := Color("f58fb0")
const CREAM := Color("f3ead8")


## The wind turbine's three blades, about `o`.
static func _blades(k: MeshKit, o: Vector3) -> void:
	k.blob(o, Vector3(0.14, 0.14, 0.16), Color("e2604f"), 4, 7)
	for i in 3:
		var a := TAU * i / 3.0
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0)
		k.fin(o + out * 0.1 - side * 0.05, o + out * 1.35 + Vector3(0, 0, 0.03), o + out * 0.35 + side * 0.2, CREAM)
		k.fin(o + out * 0.35 + side * 0.2, o + out * 1.35, o + out * 1.2 + side * 0.1, CREAM.darkened(0.06))


## Returns false if it doesn't know this piece.
static func build(k: MeshKit, kind: String) -> bool:
	var wood := Pieces.WOOD
	var pale := Pieces.PALE
	var dark := Pieces.DARK
	var copper := Pieces.COPPER
	match kind:
		"turbine":
			k.rod(Vector3.ZERO, Vector3(0, 0.14, 0), 0.5, 0.42, 8, Pieces.STONE)
			k.rod(Vector3(0, 0.1, 0), Vector3(0, 4.2, 0), 0.12, 0.07, 7, CREAM)
			k.rod(Vector3(0, 4.25, 0.32), Vector3(0, 4.25, -0.3), 0.15, 0.11, 8, copper)
			k.fin(Vector3(0, 4.3, 0.3), Vector3(0, 4.72, 0.75), Vector3(0, 4.2, 0.75), Color("e2604f"))
		"sunfurnace":
			k.rod(Vector3.ZERO, Vector3(0, 0.6, 0), 0.5, 0.42, 9, Pieces.STONE)
			k.rod(Vector3(0, 0.6, 0), Vector3(0, 0.78, 0), 0.3, 0.36, 9, Color("a9806a"))
			k.rod(Vector3(0, 0.74, 0), Vector3(0, 0.79, 0), 0.29, 0.29, 9, Color("5a3a30"))
			for s: float in [-1.0, 1.0]:
				k.rod(Vector3(0.72 * s, 0, 0.1), Vector3(0.78 * s, 2.0, -0.1), 0.06, 0.05, 6, copper)
		"sun_lens":
			for i in 16:
				var a := TAU * i / 16.0
				var b := TAU * (i + 1) / 16.0
				k.rod(Vector3(cos(a) * 0.74, sin(a) * 0.74, 0), Vector3(cos(b) * 0.74, sin(b) * 0.74, 0), 0.055, 0.055, 5, copper)
		"sun_glass":
			k.blob(Vector3.ZERO, Vector3(0.72, 0.72, 0.12), Color("dff6ff"), 7, 14)
		"sun_beam":
			k.rod(Vector3(0, 0, 0), Vector3(0, -1, 0), 0.5, 0.04, 10, Color(1.0, 0.93, 0.6, 0.5), false)
		"turbine_icon":                # the top of it, turned to whoever looks at the picture
			k.rod(Vector3.ZERO, Vector3(0, 0.12, 0), 0.4, 0.34, 10, Pieces.STONE)
			k.rod(Vector3(0, 0.1, 0), Vector3(0, 1.75, 0), 0.12, 0.09, 8, CREAM)
			k.rod(Vector3(0, 1.8, -0.3), Vector3(0, 1.8, 0.3), 0.15, 0.13, 10, copper)
			_blades(k, Vector3(0, 1.8, 0.42))
		"turbine_blades":
			_blades(k, Vector3.ZERO)
		"solder_bench":
			_table(k, 1.7, 0.75, 0.86)
			_soft(k, Vector3(0, 1.28, -0.32), Vector3(1.62, 0.07, 0.24), 0.03, wood)
			for x: float in [-0.75, 0.75]:
				k.rod(Vector3(x, 0.9, -0.34), Vector3(x, 1.27, -0.34), 0.04, 0.036, 9, dark)
			# Little jars of parts with round lids, a mat with a board on it, an iron in its stand.
			for i in 6:
				var c: Color = [Color("e2604f"), Color("4fa3a5"), Color("f7c23a"), PINK, Color("7fb34f"), Color("5f8fe0")][i]
				var at := Vector3(-0.62 + i * 0.25, 1.31, -0.32)
				k.rod(at, at + Vector3.UP * 0.115, 0.082, 0.088, 12, c)
				k.blob(at + Vector3.UP * 0.12, Vector3(0.096, 0.038, 0.096), CREAM, 5, 12)
				k.blob(at + Vector3.UP * 0.16, Vector3.ONE * 0.019, c.darkened(0.15), 4, 8)
			_slab(k, Vector3(0.05, 0.922, 0.08), 0.54, 0.4, 0.034, 0.07, Color("4fa3a5"))
			_slab(k, Vector3(0.05, 0.951, 0.08), 0.27, 0.2, 0.03, 0.04, Color("2f8f6a"))
			for p: Vector2 in [Vector2(-0.07, -0.03), Vector2(0.02, 0.04), Vector2(0.08, -0.04)]:
				k.blob(Vector3(0.05 + p.x, 0.968, 0.08 + p.y), Vector3(0.024, 0.018, 0.024), Color("f7c23a"), 4, 9)
			_soft(k, Vector3(-0.55, 1.0, 0.0), Vector3(0.28, 0.2, 0.26), 0.075, CASE)
			k.blob(Vector3(-0.55, 1.02, 0.128), Vector3(0.072, 0.042, 0.014), MeshKit.glow(Color("7dffcf"), 0.8), 5, 12)
			k.blob(Vector3(-0.55, 0.945, 0.13), Vector3.ONE * 0.017, PINK, 4, 8)
			k.blob(Vector3(0.55, 0.915, -0.1), Vector3(0.1, 0.03, 0.1), CASE, 5, 12)
			Homely._path(k, [Vector3(0.55, 0.92, -0.1), Vector3(0.63, 1.24, -0.1), Vector3(0.6, 1.5, -0.08), Vector3(0.46, 1.63, -0.02), Vector3(0.32, 1.61, 0.04)], 0.022, METAL)
			k.rod(Vector3(0.31, 1.62, 0.05), Vector3(0.26, 1.5, 0.07), 0.05, 0.125, 12, Color("e2604f"))
			k.blob(Vector3(0.262, 1.505, 0.069), Vector3(0.1, 0.045, 0.1), MeshKit.glow(Color("fff0b8"), 0.6), 5, 12)
		"winder":
			_table(k, 1.3, 0.7, 0.5)
			# A round pot to melt in, with a wide funnel and a stubby spout.
			k.blob(Vector3(-0.42, 0.56, 0), Vector3(0.235, 0.045, 0.235), dark, 5, 14)
			k.rod(Vector3(-0.42, 0.57, 0), Vector3(-0.42, 0.86, 0), 0.2, 0.215, 14, copper)
			k.blob(Vector3(-0.42, 0.87, 0), Vector3(0.217, 0.24, 0.217), copper, 8, 14)
			k.rod(Vector3(-0.42, 1.08, 0), Vector3(-0.42, 1.2, 0), 0.085, 0.11, 12, METAL)
			k.rod(Vector3(-0.42, 1.19, 0), Vector3(-0.42, 1.36, 0), 0.11, 0.285, 14, METAL)
			Homely._hoop(k, Vector3(-0.42, 1.36, 0), 0.28, 0.024, METAL.lightened(0.12), Basis.IDENTITY, 18)
			RoundLooks._rosette(k, Vector3(-0.42, 0.84, 0.212), 0.042, CREAM, Color("f7c23a"))
			k.rod(Vector3(-0.24, 0.72, 0), Vector3(0.02, 0.72, 0), 0.062, 0.036, 12, METAL)
			k.blob(Vector3(0.02, 0.72, 0), Vector3.ONE * 0.038, METAL, 5, 10)
			k.rod(Vector3(0.05, 0.72, 0), Vector3(0.4, 0.98, 0), 0.012, 0.012, 5, PINK)
			for z: float in [-0.2, 0.2]:
				k.rod(Vector3(0.42, 0.5, z), Vector3(0.42, 0.97, z), 0.05, 0.04, 10, dark)
				k.blob(Vector3(0.42, 0.99, z), Vector3.ONE * 0.05, dark.lightened(0.12), 5, 10)
		"spool":
			for z: float in [-0.13, 0.13]:
				k.rod(Vector3(0, 0, z - 0.015), Vector3(0, 0, z + 0.015), 0.3, 0.3, 12, CASE)
				for i in 4:
					k.box(Vector3(cos(i * PI / 2) * 0.18, sin(i * PI / 2) * 0.18, z * 1.15), Vector3(0.07, 0.07, 0.02), CREAM)
			k.rod(Vector3(0, 0, -0.12), Vector3(0, 0, 0.12), 0.23, 0.23, 12, PINK)
		"printer":
			_table(k, 1.1, 0.8, 0.5)
			_slab(k, Vector3(0, 0.62, 0), 0.86, 0.7, 0.2, 0.14, CASE)
			# A little screen, pleased with what it's making.
			k.blob(Vector3(-0.16, 0.625, 0.345), Vector3(0.145, 0.062, 0.018), MeshKit.glow(Color("7dd8ff"), 0.6), 6, 14)
			for x: float in [-0.21, -0.11]:
				k.blob(Vector3(x, 0.635, 0.361), Vector3(0.012, 0.018, 0.006), CASE.darkened(0.3), 4, 8)
			k.blob(Vector3(0.36, 0.62, 0.33), Vector3(0.04, 0.04, 0.022), PINK, 5, 12)
			for x: float in [-0.4, 0.4]:
				k.rod(Vector3(x, 0.69, -0.1), Vector3(x, 1.57, -0.1), 0.042, 0.038, 8, CASE.lightened(0.12))
				k.blob(Vector3(x, 1.57, -0.1), Vector3.ONE * 0.05, CASE.lightened(0.12), 4, 8)
			k.rod(Vector3(-0.4, 1.57, -0.1), Vector3(0.4, 1.57, -0.1), 0.04, 0.04, 8, CASE.lightened(0.12))
			k.rod(Vector3(0.0, 1.72, -0.16), Vector3(0.0, 1.72, -0.04), 0.2, 0.2, 18, PINK)
			for z: float in [-0.17, -0.03]:
				k.rod(Vector3(0, 1.72, z - 0.01), Vector3(0, 1.72, z + 0.01), 0.222, 0.222, 18, CREAM)
				Homely._hoop(k, Vector3(0, 1.72, z), 0.222, 0.018, CREAM, Basis(Vector3.RIGHT, PI * 0.5), 20)
			k.blob(Vector3(0, 1.72, -0.015), Vector3(0.05, 0.05, 0.02), CASE, 5, 12)
		"printer_bed":
			k.box(Vector3(0, 0, 0), Vector3(0.6, 0.03, 0.56), Color("2a2f3c"))
			k.box(Vector3(0, 0.02, 0), Vector3(0.54, 0.012, 0.5), Color("d9a441"))
		"printer_arm":
			k.box(Vector3(0, 0, -0.1), Vector3(0.82, 0.05, 0.05), METAL)
		"printer_head":
			_soft(k, Vector3(0, 0.02, -0.02), Vector3(0.17, 0.17, 0.15), 0.05, CASE)
			k.rod(Vector3(0, -0.05, 0), Vector3(0, -0.14, 0), 0.04, 0.009, 10, copper)
			k.blob(Vector3(0, 0.025, 0.054), Vector3(0.05, 0.05, 0.012), MeshKit.glow(Color("ff8ab0"), 0.6), 5, 12)
		"lathe":
			_table(k, 1.9, 0.7, 0.72)
			var green := Color("4fa3a5")
			_soft(k, Vector3(-0.68, 1.0, 0), Vector3(0.42, 0.46, 0.44), 0.13, green)
			_soft(k, Vector3(0.72, 0.95, 0), Vector3(0.28, 0.34, 0.31), 0.095, green)
			_soft(k, Vector3(0.05, 0.815, 0), Vector3(1.42, 0.075, 0.25), 0.032, METAL)
			k.rod(Vector3(-0.48, 1.02, 0), Vector3(-0.44, 1.02, 0), 0.1, 0.085, 14, METAL.lightened(0.1))
			k.rod(Vector3(0.44, 1.02, 0), Vector3(0.6, 1.02, 0), 0.02, 0.05, 10, METAL)
			# The rest for the chisel, and a wheel to wind the end in with.
			k.rod(Vector3(0.0, 0.84, 0.2), Vector3(0.0, 0.93, 0.21), 0.034, 0.03, 9, METAL)
			_soft(k, Vector3(0.0, 0.945, 0.21), Vector3(0.42, 0.05, 0.085), 0.023, METAL.lightened(0.08))
			Homely._hoop(k, Vector3(0.885, 0.98, 0), 0.085, 0.017, copper, Basis(Vector3.BACK, PI * 0.5), 16)
			k.rod(Vector3(0.85, 0.98, 0), Vector3(0.89, 0.98, 0), 0.034, 0.03, 9, copper)
			k.blob(Vector3(-0.68, 1.06, 0.215), Vector3(0.082, 0.05, 0.016), MeshKit.glow(Color("ffcf5c"), 0.7), 5, 12)
			for x: float in [-0.76, -0.6]:
				k.blob(Vector3(x, 0.93, 0.215), Vector3.ONE * 0.024, [CREAM, PINK][int(x > -0.7)], 4, 9)
		"lathe_work":
			k.rod(Vector3(-0.46, 0, 0), Vector3(-0.3, 0, 0), 0.12, 0.12, 8, METAL)
			for i in 5:
				var r: float = [0.09, 0.13, 0.08, 0.12, 0.06][i]
				k.rod(Vector3(-0.3 + i * 0.15, 0, 0), Vector3(-0.15 + i * 0.15, 0, 0), r, [0.13, 0.08, 0.12, 0.06, 0.05][i], 8, pale if i % 2 else wood)
		"sewing":
			_table(k, 1.4, 0.7, 0.76)
			_slab(k, Vector3(0.05, 0.86, 0), 0.62, 0.24, 0.08, 0.08, CREAM)
			_slab(k, Vector3(0.28, 1.03, 0), 0.14, 0.18, 0.3, 0.06, CREAM)
			k.rod(Vector3(-0.24, 1.16, 0), Vector3(0.33, 1.16, 0), 0.075, 0.075, 12, CREAM)
			k.blob(Vector3(-0.24, 1.16, 0), Vector3(0.05, 0.075, 0.075), CREAM, 4, 10)
			k.rod(Vector3(-0.2, 0.96, 0), Vector3(-0.2, 1.12, 0), 0.045, 0.05, 8, CREAM)
			k.rod(Vector3(0.38, 1.12, 0), Vector3(0.43, 1.12, 0), 0.11, 0.11, 10, copper)
			k.rod(Vector3(0.1, 1.22, 0), Vector3(0.1, 1.34, 0), 0.05, 0.05, 7, PINK)
			k.box(Vector3(-0.42, 0.84, 0.1), Vector3(0.42, 0.05, 0.4), Color("a07fd8"), Basis(Vector3.UP, 0.2))
			k.box(Vector3(-0.42, 0.89, 0.1), Vector3(0.36, 0.04, 0.34), Color("f7c23a"), Basis(Vector3.UP, 0.1))
		# ------- made things
		"pot":
			k.rod(Vector3.ZERO, Vector3(0, 0.22, 0), 0.12, 0.17, 9, Color("d98850"))
			k.rod(Vector3(0, 0.2, 0), Vector3(0, 0.27, 0), 0.19, 0.19, 9, Color("e39a63"))
			k.rod(Vector3(0, 0.25, 0), Vector3(0, 0.272, 0), 0.16, 0.16, 9, Color("5e4230"))
		"vase":
			k.rod(Vector3.ZERO, Vector3(0, 0.14, 0), 0.08, 0.14, 9, Color("4fa3a5"))
			k.rod(Vector3(0, 0.14, 0), Vector3(0, 0.26, 0), 0.14, 0.06, 9, Color("5cb3b5"))
			k.rod(Vector3(0, 0.26, 0), Vector3(0, 0.34, 0), 0.06, 0.09, 9, CREAM)
		"moon_lamp":
			k.rod(Vector3.ZERO, Vector3(0, 0.1, 0), 0.16, 0.1, 8, wood)
			k.blob(Vector3(0, 0.36, 0), Vector3.ONE * 0.28, MeshKit.glow(Color("fff0c8"), 0.75), 7, 11)
			for p: Vector3 in [Vector3(0.14, 0.46, 0.2), Vector3(-0.12, 0.3, 0.24), Vector3(0.22, 0.28, -0.1), Vector3(-0.2, 0.46, -0.1)]:
				k.blob(p, Vector3.ONE * 0.06, MeshKit.glow(Color("e3cf9c"), 0.5), 4, 6)
		"figurine":
			k.rod(Vector3.ZERO, Vector3(0, 0.06, 0), 0.2, 0.18, 10, dark)
			k.rod(Vector3(0, 0.06, 0), Vector3(0, 0.2, 0), 0.015, 0.015, 4, METAL)
		"fence":
			# Round-headed slats, a touch higher in turns, and two soft rails behind them.
			for i in 8:
				var x := -1.31 + i * 0.375
				var tall := 0.86 - 0.05 * (i % 2)
				_soft(k, Vector3(x, tall * 0.5, 0), Vector3(0.23, tall, 0.075), 0.03, CREAM)
				k.blob(Vector3(x, tall - 0.012, 0), Vector3(0.113, 0.125, 0.037), CREAM, 7, 14)
			for y: float in [0.28, 0.64]:
				_soft(k, Vector3(0, y, -0.055), Vector3(3.0, 0.1, 0.06), 0.027, CREAM.darkened(0.06))
		"candle":
			k.rod(Vector3.ZERO, Vector3(0, 0.04, 0), 0.13, 0.11, 9, wood)
			k.rod(Vector3(0, 0.04, 0), Vector3(0, 0.12, 0), 0.04, 0.06, 7, wood)
			k.rod(Vector3(0, 0.12, 0), Vector3(0, 0.18, 0), 0.07, 0.05, 7, pale)
			k.rod(Vector3(0, 0.18, 0), Vector3(0, 0.36, 0), 0.04, 0.035, 7, CREAM)
			k.rod(Vector3(0, 0.37, 0), Vector3(0, 0.49, 0), 0.03, 0.0, 5, MeshKit.glow(Color("ffd25e"), 1.0))
		"rug":
			_rug(k)
		"bunting":
			k.parts = true
			for x: float in [-1.4, 1.4]:
				k.rod(Vector3(x, 0, 0), Vector3(x, 2.2, 0), 0.045, 0.035, 6, dark)
				k.blob(Vector3(x, 2.25, 0), Vector3.ONE * 0.07, Color("f7c23a"), 4, 6)
			var last := Vector3(-1.4, 2.15, 0)
			for i in range(1, 10):
				var t := i / 9.0
				var p := Vector3(-1.4 + 2.8 * t, 2.15 - sin(PI * t) * 0.4, 0)
				k.rod(last, p, 0.012, 0.012, 4, CREAM)
				var mid := (last + p) * 0.5
				k.cloth(last + Vector3(0.03, 0, 0), mid - Vector3(0, 0.3, 0), p - Vector3(0.03, 0, 0), Vector3(0, 0.10, 0.32), i, [Color("e2604f"), Color("f7c23a"), Color("4fa3a5"), PINK, CREAM][i % 5])
				last = p
		"plush":
			var fur := Color("c98a55")
			k.blob(Vector3(0, 0.16, 0), Vector3(0.15, 0.16, 0.14), fur, 5, 8)
			k.blob(Vector3(0, 0.15, -0.06), Vector3(0.1, 0.11, 0.1), CREAM, 4, 7)
			k.blob(Vector3(0, 0.38, -0.01), Vector3(0.16, 0.14, 0.14), fur, 5, 8)
			k.blob(Vector3(0, 0.34, -0.12), Vector3(0.08, 0.055, 0.06), CREAM, 4, 6)
			k.box(Vector3(0, 0.365, -0.185), Vector3(0.04, 0.03, 0.02), Color("2a2233"))
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(0.12 * s, 0.49, 0), Vector3(0.05, 0.05, 0.03), fur, 4, 6)
				k.box(Vector3(0.065 * s, 0.41, -0.135), Vector3(0.03, 0.04, 0.02), Color("2a2233"))
				k.blob(Vector3(0.13 * s, 0.04, -0.12), Vector3(0.06, 0.05, 0.08), fur, 4, 6)
				k.blob(Vector3(0.16 * s, 0.2, -0.05), Vector3(0.045, 0.09, 0.05), fur, 4, 6)
			k.fin(Vector3(-0.07, 0.28, -0.11), Vector3(0.0, 0.25, -0.14), Vector3(-0.07, 0.22, -0.11), Color("e2604f"))
			k.fin(Vector3(0.07, 0.28, -0.11), Vector3(0.0, 0.25, -0.14), Vector3(0.07, 0.22, -0.11), Color("e2604f"))
		"sprinkler", "sprinkler_post", "sprinkler_head":
			if kind != "sprinkler_head":
				k.rod(Vector3(0, 0.03, 0), Vector3(0, 0.59, 0), 0.045, 0.038, 7, copper)
				for i in 3:
					var a := i * TAU / 3.0
					var foot := Vector3(cos(a) * 0.16, 0.03, sin(a) * 0.16)
					k.rod(Vector3(0, 0.18, 0), foot, 0.035, 0.025, 6, copper)
					k.blob(foot, Vector3(0.038, 0.026, 0.038), CASE, 3, 5)
			if kind != "sprinkler_post":
				k.rod(Vector3(0, 0.55, 0), Vector3(0, 0.69, 0), 0.065, 0.06, 8, copper)
				for side: float in [-1.0, 1.0]:
					var end := Vector3(0.16 * side, 0.64, 0)
					k.rod(Vector3(0, 0.61, 0), end, 0.028, 0.025, 6, copper)
					k.blob(end, Vector3.ONE * 0.03, CASE, 3, 5)
		"sprinkler_drop":
			k.blob(Vector3.ZERO, Vector3(0.018, 0.025, 0.018), Color("a1def0"), 3, 5)
		"flower_bed":
			k.box(Vector3(0, 0.08, 0), Vector3(2.6, 0.16, 1.2), Color("6b4a35"))
			for i in 9:
				var x := -1.3 + i * 0.325
				for z: float in [-0.62, 0.62]:
					k.blob(Vector3(x, 0.1, z), Vector3(0.19, 0.14, 0.12), Pieces.STONE.lightened(0.08 * (i % 3)), 4, 5)
			for i in 22:
				var at := Vector3(-1.12 + (i % 8) * 0.32, 0.14, -0.38 + (i / 8) * 0.36 + 0.08 * (i % 2))
				Plants.flower(k, Items.FLOWERS[(i * 5 + i / 8) % 6], at, 1.1, i * 1.7)
		"arch":
			for x: float in [-1.2, 1.2]:
				for z: float in [-0.22, 0.22]:
					k.box(Vector3(x, 1.1, z), Vector3(0.09, 2.2, 0.09), CREAM)
				for i in 5:
					k.box(Vector3(x, 0.3 + i * 0.42, 0), Vector3(0.05, 0.05, 0.44), CREAM)
			for i in 8:
				var a := PI * i / 8.0
				var b := PI * (i + 1) / 8.0
				for z: float in [-0.22, 0.22]:
					k.rod(Vector3(-cos(a) * 1.2, 2.2 + sin(a) * 0.65, z), Vector3(-cos(b) * 1.2, 2.2 + sin(b) * 0.65, z), 0.05, 0.05, 5, CREAM)
			for i in 34:
				var t := i / 33.0
				var at := Vector3.ZERO
				if t < 0.3:
					at = Vector3(-1.2, t / 0.3 * 2.2, 0)
				elif t > 0.7:
					at = Vector3(1.2, (1.0 - t) / 0.3 * 2.2, 0)
				else:
					var a := PI * (t - 0.3) / 0.4
					at = Vector3(-cos(a) * 1.2, 2.2 + sin(a) * 0.65, 0)
				at += Vector3(sin(i * 2.3) * 0.12, cos(i * 1.7) * 0.06, sin(i * 4.1) * 0.24)
				k.blob(at, Vector3(0.15, 0.12, 0.14), Color("6ba843").darkened(0.08 * (i % 3)), 3, 5)
				k.blob(at + Vector3(sin(i * 1.9) * 0.1, 0.05, cos(i * 2.9) * 0.13), Vector3.ONE * 0.07, [PINK, CREAM, Color("e2604f"), Color("a07fd8")][i % 4], 3, 6)
		_:
			return false
	return true


## A rug plaited from old clothes: thick round rows, one inside the other, with a flower in the
## middle and tassels at both ends. As big as it always was, and flat enough to stand things on.
static func _rug(k: MeshKit) -> void:
	var s := Soft.new()
	var coral := Color("e2604f")
	var teal := Color("4fa3a5")
	var honey := Color("f7c23a")
	var bands := [coral, CREAM, CREAM, teal, CREAM, coral.lightened(0.18), CREAM, honey]
	var half := Vector2(1.13, 0.8)
	var row := 0.8 / (bands.size() + 0.35)
	var rows: Array = [_rug_ring(half, 0.0, 0.002)]
	var paints: Array[Color] = []
	for i in bands.size():
		# Up onto the row, over it, and down into the dip before the next.
		for step: Array in [[0.16, 0.030], [0.5, 0.043], [0.84, 0.034]]:
			rows.append(_rug_ring(half, (i + step[0]) * row, step[1]))
			paints.append(bands[i])
	rows.append(_rug_ring(half, 0.8 - 0.02, 0.040))
	paints.append(honey)
	var seam: Array[Vector3] = []                      # the last row closes on a line
	for p: Vector3 in rows[-1]:
		seam.append(Vector3(p.x, 0.042, 0))
	rows.append(seam)
	paints.append(honey)
	s.sheet(rows, func(i: int, j: int) -> Color:
		# Two shades taking turns make it a plait.
		var c := paints[mini(i, paints.size() - 1)]
		return c.darkened(0.09) if (j + i / 3) % 2 else c, Vector3(0, -3.0, 0), true, false)
	for side: float in [-1.0, 1.0]:
		for i in 11:
			var z := (i - 5) * 0.118
			var root := Vector3(side * 1.10, 0.022, z)
			s.limb(root, root + Vector3(side * 0.078, -0.002, sin(i * 2.3) * 0.014), 0.013, 0.021, CREAM.darkened(0.05 * (i % 2)), true, 8)
	k.verts.append_array(s.verts)
	k.norms.append_array(s.norms)
	k.cols.append_array(s.cols)


## Once round a rug, `inside` in from its edge.
static func _rug_ring(half: Vector2, inside: float, high: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var corner := maxf(0.42 - inside * 0.45, 0.012)
	var mid := (half - Vector2.ONE * (inside + corner)).max(Vector2(0.0, 0.0))
	for i in 64:
		var a := TAU * i / 64.0
		var d := Vector2(cos(a), sin(a))
		# Along the straight bits the steps are as long as round the corners.
		var along := Vector2(clampf(d.x * 1.75, -1.0, 1.0), clampf(d.y * 1.75, -1.0, 1.0))
		out.append(Vector3(along.x * mid.x + d.x * corner, high, along.y * mid.y + d.y * corner))
	return out


## A chubby work table: a rounded top with a soft step, round legs on little feet.
## The top stays at h + 0.045, where the things being made sit.
static func _table(k: MeshKit, w: float, d: float, h: float) -> void:
	_slab(k, Vector3(0, h - 0.012, 0), w, d, 0.066, 0.1, Pieces.PALE.darkened(0.07))
	_slab(k, Vector3(0, h + 0.022, 0), w - 0.035, d - 0.035, 0.046, 0.085, Pieces.PALE)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			var at := Vector3(x * (w - 0.2), 0, z * (d - 0.19))
			k.rod(at + Vector3.UP * 0.03, at + Vector3.UP * (h - 0.04), 0.044, 0.056, 8, Pieces.DARK)
			k.blob(at + Vector3.UP * 0.035, Vector3(0.07, 0.042, 0.07), Pieces.DARK.darkened(0.12), 3, 8)
	_slab(k, Vector3(0, h * 0.3, 0), w - 0.24, d - 0.22, 0.05, 0.07, Pieces.WOOD)


## A board with round corners and a soft edge all round.
static func _slab(k: MeshKit, center: Vector3, w: float, d: float, h: float, r: float, color: Color) -> void:
	RoundLooks._board(k, center, Vector3(w, h, d), r, minf(h * 0.42, 0.055), color)


static func _soft(k: MeshKit, at: Vector3, size: Vector3, bevel: float, color: Color) -> void:
	Homely._soft(k, at, size, bevel, color)
