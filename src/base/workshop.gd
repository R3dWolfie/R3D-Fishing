class_name Workshop
## Models for the workshop, and for the things it makes.

const METAL := Color("8d98a8")
const CASE := Color("3a4152")
const PINK := Color("f58fb0")
const CREAM := Color("f3ead8")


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
		"trophy":
			k.box(Vector3(0, 1.62, -0.02), Vector3(1.24, 0.82, 0.07), dark)
			k.box(Vector3(0, 1.62, 0.02), Vector3(1.08, 0.66, 0.05), pale)
			k.box(Vector3(0, 1.36, 0.05), Vector3(0.82, 0.14, 0.03), Color("e2b84a"))
			for x: float in [-0.5, 0.5]:
				k.blob(Vector3(x, 1.92, 0.05), Vector3.ONE * 0.035, Color("e2b84a"), 3, 6)
		"turbine_blades":
			k.blob(Vector3.ZERO, Vector3(0.14, 0.14, 0.16), Color("e2604f"), 4, 7)
			for i in 3:
				var a := TAU * i / 3.0
				var out := Vector3(cos(a), sin(a), 0)
				var side := Vector3(-sin(a), cos(a), 0)
				k.fin(out * 0.1 - side * 0.05, out * 1.35 + Vector3(0, 0, 0.03), out * 0.35 + side * 0.2, CREAM)
				k.fin(out * 0.35 + side * 0.2, out * 1.35, out * 1.2 + side * 0.1, CREAM.darkened(0.06))
		"solder_bench":
			_table(k, 1.7, 0.75, 0.86)
			k.box(Vector3(0, 1.28, -0.32), Vector3(1.6, 0.06, 0.2), wood)
			for x: float in [-0.75, 0.75]:
				k.box(Vector3(x, 1.08, -0.34), Vector3(0.06, 0.4, 0.06), dark)
			for i in 6:
				k.box(Vector3(-0.62 + i * 0.25, 1.39, -0.32), Vector3(0.2, 0.16, 0.16), [Color("e2604f"), Color("4fa3a5"), Color("f7c23a"), PINK, Color("7fb34f"), Color("5f8fe0")][i])
			k.box(Vector3(0.05, 0.94, 0.08), Vector3(0.5, 0.03, 0.36), Color("4fa3a5"))
			k.box(Vector3(0.05, 0.98, 0.08), Vector3(0.24, 0.03, 0.18), Color("2f8f6a"))
			_slab(k, Vector3(-0.55, 1.0, 0.0), 0.26, 0.26, 0.18, 0.07, CASE)
			k.box(Vector3(-0.55, 1.02, 0.135), Vector3(0.12, 0.06, 0.02), MeshKit.glow(Color("7dffcf"), 0.8))
			k.rod(Vector3(0.55, 0.92, -0.1), Vector3(0.62, 1.55, -0.1), 0.02, 0.02, 4, METAL)
			k.rod(Vector3(0.62, 1.55, -0.1), Vector3(0.3, 1.62, 0.05), 0.02, 0.02, 4, METAL)
			k.rod(Vector3(0.3, 1.62, 0.05), Vector3(0.26, 1.5, 0.07), 0.05, 0.12, 7, MeshKit.glow(Color("fff0b8"), 0.6))
		"winder":
			_table(k, 1.3, 0.7, 0.5)
			k.rod(Vector3(-0.42, 0.56, 0), Vector3(-0.42, 1.15, 0), 0.2, 0.13, 8, copper)
			k.rod(Vector3(-0.42, 1.15, 0), Vector3(-0.42, 1.38, 0), 0.13, 0.3, 8, METAL)
			k.rod(Vector3(-0.22, 0.72, 0), Vector3(0.05, 0.72, 0), 0.05, 0.03, 6, METAL)
			k.rod(Vector3(0.05, 0.72, 0), Vector3(0.4, 0.98, 0), 0.012, 0.012, 4, PINK)
			for z: float in [-0.2, 0.2]:
				k.box(Vector3(0.42, 0.75, z), Vector3(0.08, 0.5, 0.06), dark)
		"spool":
			for z: float in [-0.13, 0.13]:
				k.rod(Vector3(0, 0, z - 0.015), Vector3(0, 0, z + 0.015), 0.3, 0.3, 12, CASE)
				for i in 4:
					k.box(Vector3(cos(i * PI / 2) * 0.18, sin(i * PI / 2) * 0.18, z * 1.15), Vector3(0.07, 0.07, 0.02), CREAM)
			k.rod(Vector3(0, 0, -0.12), Vector3(0, 0, 0.12), 0.23, 0.23, 12, PINK)
		"printer":
			_table(k, 1.1, 0.8, 0.5)
			_slab(k, Vector3(0, 0.62, 0), 0.86, 0.7, 0.2, 0.1, CASE)
			k.box(Vector3(0.22, 0.62, 0.355), Vector3(0.26, 0.1, 0.02), MeshKit.glow(Color("7dd8ff"), 0.7))
			for x: float in [-0.4, 0.4]:
				k.rod(Vector3(x, 0.69, -0.1), Vector3(x, 1.57, -0.1), 0.042, 0.038, 8, CASE.lightened(0.12))
				k.blob(Vector3(x, 1.57, -0.1), Vector3.ONE * 0.05, CASE.lightened(0.12), 4, 8)
			k.rod(Vector3(-0.4, 1.57, -0.1), Vector3(0.4, 1.57, -0.1), 0.04, 0.04, 8, CASE.lightened(0.12))
			k.rod(Vector3(0.0, 1.72, -0.16), Vector3(0.0, 1.72, -0.04), 0.2, 0.2, 10, PINK)
			for z: float in [-0.17, -0.03]:
				k.rod(Vector3(0, 1.72, z - 0.01), Vector3(0, 1.72, z + 0.01), 0.24, 0.24, 10, CREAM)
		"printer_bed":
			k.box(Vector3(0, 0, 0), Vector3(0.6, 0.03, 0.56), Color("2a2f3c"))
			k.box(Vector3(0, 0.02, 0), Vector3(0.54, 0.012, 0.5), Color("d9a441"))
		"printer_arm":
			k.box(Vector3(0, 0, -0.1), Vector3(0.82, 0.05, 0.05), METAL)
		"printer_head":
			k.box(Vector3(0, 0.02, -0.02), Vector3(0.16, 0.16, 0.14), CASE)
			k.rod(Vector3(0, -0.06, 0), Vector3(0, -0.14, 0), 0.035, 0.008, 5, copper)
			k.box(Vector3(0, 0.02, 0.055), Vector3(0.1, 0.1, 0.01), MeshKit.glow(Color("ff8ab0"), 0.6))
		"cnc":
			for x: float in [-0.95, 0.95]:
				for z: float in [-0.6, 0.6]:
					k.box(Vector3(x, 0.35, z), Vector3(0.12, 0.7, 0.12), CASE)
			k.box(Vector3(0, 0.74, 0), Vector3(2.1, 0.1, 1.4), METAL)
			k.box(Vector3(0, 0.81, 0), Vector3(1.7, 0.05, 1.2), pale)
			for z: float in [-0.66, 0.66]:
				k.box(Vector3(0, 0.86, z), Vector3(2.1, 0.08, 0.08), CASE)
			k.box(Vector3(0.0, 0.42, 0.62), Vector3(0.6, 0.36, 0.14), CASE)
			k.box(Vector3(0.0, 0.46, 0.7), Vector3(0.3, 0.14, 0.02), MeshKit.glow(Color("7dffcf"), 0.7))
			k.blob(Vector3(0.2, 0.4, 0.71), Vector3(0.05, 0.05, 0.03), Color("e2483a"), 4, 6)
		"cnc_gantry":
			for z: float in [-0.66, 0.66]:
				k.box(Vector3(0, 0.28, z), Vector3(0.16, 0.6, 0.08), CASE)
			k.box(Vector3(0, 0.5, 0), Vector3(0.12, 0.16, 1.4), METAL)
		"cnc_spindle":
			k.box(Vector3(0.1, 0.02, 0), Vector3(0.12, 0.3, 0.2), CASE)
			k.rod(Vector3(0.18, 0.2, 0), Vector3(0.18, -0.16, 0), 0.08, 0.08, 8, copper)
			k.rod(Vector3(0.18, -0.16, 0), Vector3(0.18, -0.3, 0), 0.025, 0.01, 5, METAL.lightened(0.3))
		"cnc_work":
			k.box(Vector3(0, 0.86, 0), Vector3(1.1, 0.06, 0.7), wood)
			k.rod(Vector3(0, 0.885, 0), Vector3(0, 0.895, 0), 0.24, 0.24, 10, dark)
			k.rod(Vector3(0, 0.89, 0), Vector3(0, 0.9, 0), 0.18, 0.18, 10, pale)
		"lathe":
			_table(k, 1.9, 0.7, 0.72)
			_slab(k, Vector3(-0.68, 1.0, 0), 0.4, 0.42, 0.46, 0.1, Color("4fa3a5"))
			_slab(k, Vector3(0.72, 0.95, 0), 0.26, 0.3, 0.34, 0.07, Color("4fa3a5"))
			k.box(Vector3(0.05, 0.82, 0), Vector3(1.4, 0.06, 0.24), METAL)
			k.rod(Vector3(0.44, 1.02, 0), Vector3(0.6, 1.02, 0), 0.02, 0.05, 6, METAL)
			k.box(Vector3(0.0, 0.94, 0.22), Vector3(0.4, 0.05, 0.08), METAL)
			k.box(Vector3(-0.68, 1.06, 0.22), Vector3(0.14, 0.08, 0.02), MeshKit.glow(Color("ffcf5c"), 0.7))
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
		"parts_shelf":
			for x: float in [-0.75, 0.75]:
				k.box(Vector3(x, 0.95, 0), Vector3(0.07, 1.9, 0.44), dark)
			for i in 5:
				k.box(Vector3(0, 0.06 + i * 0.45, 0), Vector3(1.5, 0.05, 0.44), wood)
			for row in 4:
				for col in 5:
					var c: Color = [Color("e2604f"), Color("4fa3a5"), Color("f7c23a"), Color("5f8fe0"), PINK, Color("7fb34f")][(row * 2 + col) % 6]
					k.box(Vector3(-0.58 + col * 0.29, 0.2 + row * 0.45, 0.03), Vector3(0.25, 0.2, 0.36), c)
					k.box(Vector3(-0.58 + col * 0.29, 0.19 + row * 0.45, 0.215), Vector3(0.12, 0.06, 0.01), CREAM)
		"tool_wall":
			k.box(Vector3(0, 1.45, -0.04), Vector3(1.9, 1.1, 0.06), pale)
			k.box(Vector3(0, 2.02, -0.02), Vector3(1.98, 0.06, 0.1), dark)
			k.box(Vector3(0, 0.9, -0.02), Vector3(1.98, 0.06, 0.1), dark)
			for i in 4:                        # screwdrivers
				k.rod(Vector3(-0.8 + i * 0.13, 1.85, 0.03), Vector3(-0.8 + i * 0.13, 1.68, 0.03), 0.035, 0.03, 6, [Color("e2604f"), Color("f7c23a"), Color("4fa3a5"), PINK][i])
				k.rod(Vector3(-0.8 + i * 0.13, 1.68, 0.03), Vector3(-0.8 + i * 0.13, 1.45 + 0.03 * i, 0.03), 0.012, 0.012, 4, METAL)
			k.box(Vector3(0.0, 1.86, 0.03), Vector3(0.26, 0.1, 0.08), METAL)
			k.rod(Vector3(0.0, 1.82, 0.03), Vector3(0.0, 1.42, 0.03), 0.025, 0.03, 5, wood)
			k.box(Vector3(0.5, 1.72, 0.02), Vector3(0.6, 0.16, 0.02), METAL.lightened(0.2))
			k.box(Vector3(0.82, 1.72, 0.03), Vector3(0.14, 0.22, 0.05), Color("e2604f"))
			for i in 3:
				k.rod(Vector3(-0.65 + i * 0.22, 1.28, 0.03), Vector3(-0.65 + i * 0.22, 1.02, 0.03), 0.02, 0.02, 4, METAL)
				k.box(Vector3(-0.65 + i * 0.22, 1.3, 0.03), Vector3(0.09, 0.07, 0.04), METAL)
			k.rod(Vector3(0.4, 1.22, 0.0), Vector3(0.4, 1.22, 0.06), 0.13, 0.13, 10, Color("f7c23a"))
		"work_light":
			for i in 3:
				var a := TAU * i / 3.0
				k.rod(Vector3(0, 0.9, 0), Vector3(cos(a) * 0.4, 0, sin(a) * 0.4), 0.03, 0.03, 4, CASE)
			k.rod(Vector3(0, 0.8, 0), Vector3(0, 1.9, 0), 0.035, 0.03, 5, METAL)
			k.box(Vector3(0, 2.0, 0), Vector3(0.6, 0.3, 0.12), Color("f7c23a"))
			k.box(Vector3(0, 2.0, 0.07), Vector3(0.5, 0.22, 0.02), MeshKit.glow(Color("fff6dc"), 1.0))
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
		"tugboat":
			k.loft([[-0.3, 0.1, 0.02, 0.14], [-0.18, 0.1, 0.11, 0.12], [0.1, 0.09, 0.13, 0.1], [0.24, 0.09, 0.11, 0.11]], 8, PINK, PINK.darkened(0.1))
			k.box(Vector3(0, 0.28, 0.02), Vector3(0.15, 0.16, 0.16), PINK.lightened(0.12))
			k.box(Vector3(0, 0.38, 0.02), Vector3(0.21, 0.03, 0.24), PINK)
			k.rod(Vector3(0, 0.18, 0.16), Vector3(0, 0.36, 0.16), 0.04, 0.035, 8, PINK.lightened(0.05))
			k.box(Vector3(0, 0.3, -0.065), Vector3(0.1, 0.07, 0.01), Color("7a3d58"))
		"figurine":
			k.rod(Vector3.ZERO, Vector3(0, 0.06, 0), 0.2, 0.18, 10, dark)
			k.rod(Vector3(0, 0.06, 0), Vector3(0, 0.2, 0), 0.015, 0.015, 4, METAL)
		"chair":
			_chair(k, 0.0)
		"rocking_chair":
			_chair(k, 0.1)
			for x: float in [-0.26, 0.26]:
				for i in 6:
					var a := -0.75 + i * 0.3
					k.rod(Vector3(x, 0.1 - cos(a) * 0.1 + 0.05, sin(a) * 0.62), Vector3(x, 0.1 - cos(a + 0.3) * 0.1 + 0.05, sin(a + 0.3) * 0.62), 0.03, 0.03, 5, dark)
			k.box(Vector3(0, 0.58, 0.02), Vector3(0.5, 0.08, 0.46), Color("e2604f"))
		"bench":
			for i in 3:
				k.box(Vector3(0, 0.46, -0.18 + i * 0.18), Vector3(1.7, 0.06, 0.15), pale)
			for i in 2:
				k.box(Vector3(0, 0.72 + i * 0.2, 0.3), Vector3(1.7, 0.13, 0.05), pale.darkened(0.05 * i))
			for x: float in [-0.75, 0.75]:
				k.box(Vector3(x, 0.22, 0), Vector3(0.1, 0.44, 0.5), dark)
				k.box(Vector3(x, 0.72, 0.32), Vector3(0.1, 0.6, 0.07), dark)
				k.box(Vector3(x, 0.66, 0.02), Vector3(0.1, 0.06, 0.6), dark)
			k.blob(Vector3(0, 0.94, 0.32), Vector3(0.1, 0.09, 0.04), Color("e2604f"), 4, 6)
		"bookshelf":
			for x: float in [-0.6, 0.6]:
				k.box(Vector3(x, 0.95, 0), Vector3(0.07, 1.9, 0.36), dark)
			k.box(Vector3(0, 0.95, -0.16), Vector3(1.2, 1.9, 0.04), wood.darkened(0.15))
			var rng := RandomNumberGenerator.new()
			rng.seed = 4
			for i in 5:
				k.box(Vector3(0, 0.05 + i * 0.45, 0), Vector3(1.2, 0.06, 0.36), wood)
				if i == 4:
					break
				var x := -0.52
				while x < 0.42:
					var w := rng.randf_range(0.05, 0.1)
					var h := rng.randf_range(0.24, 0.35)
					k.box(Vector3(x + w * 0.5, 0.08 + i * 0.45 + h * 0.5, 0.02), Vector3(w * 0.92, h, 0.24), [Color("e2604f"), Color("4fa3a5"), Color("f7c23a"), Color("a07fd8"), PINK, Color("7fb34f"), CREAM][rng.randi() % 7])
					x += w
					if rng.randf() < 0.12:
						x += 0.1
		"sign", "sign_post", "sign_board":
			if kind != "sign_board":
				for x: float in [-0.68, 0.68]:
					k.rod(Vector3(x, 0, -0.035), Vector3(x, 1.54, -0.035), 0.063, 0.05, 6, dark)
				k.box(Vector3(0, 1.52, -0.035), Vector3(1.55, 0.10, 0.13), dark)
			if kind != "sign_post":
				k.box(Vector3(0, 1.06, 0.035), Vector3(1.5, 0.54, 0.08), pale)
				for y: float in [0.78, 1.34]:
					k.box(Vector3(0, y, 0.035), Vector3(1.54, 0.06, 0.11), dark)
				for x: float in [-0.44, 0.44]:
					k.rod(Vector3(x, 1.48, 0), Vector3(x, 1.35, 0.035), 0.018, 0.018, 5, CREAM)
		"fence":
			for i in 8:
				var x := -1.31 + i * 0.375
				k.box(Vector3(x, 0.42, 0), Vector3(0.22, 0.84, 0.06), CREAM)
				k.fin(Vector3(x - 0.11, 0.84, 0), Vector3(x, 0.98, 0), Vector3(x + 0.11, 0.84, 0), CREAM)
			for y: float in [0.28, 0.64]:
				k.box(Vector3(0, y, -0.05), Vector3(3.0, 0.1, 0.05), CREAM.darkened(0.06))
		"candle":
			k.rod(Vector3.ZERO, Vector3(0, 0.04, 0), 0.13, 0.11, 9, wood)
			k.rod(Vector3(0, 0.04, 0), Vector3(0, 0.12, 0), 0.04, 0.06, 7, wood)
			k.rod(Vector3(0, 0.12, 0), Vector3(0, 0.18, 0), 0.07, 0.05, 7, pale)
			k.rod(Vector3(0, 0.18, 0), Vector3(0, 0.36, 0), 0.04, 0.035, 7, CREAM)
			k.rod(Vector3(0, 0.37, 0), Vector3(0, 0.49, 0), 0.03, 0.0, 5, MeshKit.glow(Color("ffd25e"), 1.0))
		"rug":
			k.box(Vector3(0, 0.02, 0), Vector3(2.4, 0.03, 1.6), CREAM)
			k.box(Vector3(0, 0.026, 0), Vector3(2.16, 0.03, 1.36), Color("e2604f"))
			k.box(Vector3(0, 0.032, 0), Vector3(1.86, 0.03, 1.06), CREAM)
			for i in 3:
				var x := -0.6 + i * 0.6
				k.box(Vector3(x, 0.038, 0), Vector3(0.4, 0.03, 0.4), Color("4fa3a5"), Basis(Vector3.UP, PI / 4))
				k.box(Vector3(x, 0.044, 0), Vector3(0.2, 0.03, 0.2), Color("f7c23a"), Basis(Vector3.UP, PI / 4))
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


## A board with rounded corners.
static func _slab(k: MeshKit, center: Vector3, w: float, d: float, h: float, r: float, color: Color) -> void:
	k.box(center, Vector3(w - 2.0 * r, h, d), color)
	k.box(center, Vector3(w, h, d - 2.0 * r), color)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := center + Vector3(sx * (w * 0.5 - r), 0, sz * (d * 0.5 - r))
			k.rod(c - Vector3.UP * h * 0.5, c + Vector3.UP * h * 0.5, r, r, 10, color)


static func _chair(k: MeshKit, up: float) -> void:
	k.box(Vector3(0, 0.45 + up, 0), Vector3(0.56, 0.07, 0.52), Pieces.PALE)
	for x: float in [-0.23, 0.23]:
		for z: float in [-0.2, 0.2]:
			k.rod(Vector3(x, 0, z), Vector3(x, 0.45 + up, z), 0.03, 0.04, 6, Pieces.DARK)
		k.rod(Vector3(x, 0.45 + up, 0.22), Vector3(x, 1.12 + up, 0.3), 0.035, 0.03, 6, Pieces.DARK)
	for i in 3:
		k.rod(Vector3(-0.12 + i * 0.12, 0.48 + up, 0.23), Vector3(-0.12 + i * 0.12, 1.0 + up, 0.29), 0.02, 0.02, 5, Pieces.WOOD)
	k.box(Vector3(0, 1.08 + up, 0.295), Vector3(0.56, 0.16, 0.05), Pieces.PALE)
