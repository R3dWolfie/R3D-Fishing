class_name TideLooks
## What's there when the sea has gone out: the buoy Bubba lives in, with its door and its chimney,
## a yellow ruler, and the puddles it leaves.

const RED := Color("d2604f")
const PANE := Color("ffd890")
const BIG := 1.02                          # of the round part
const TOP := Vector3(-0.42, 1.13, 0.46)    # where he sits when it stands up
const KEEL := Vector3(0.10, -1.30, 0.05)   # and when it doesn't


static func shapes() -> Dictionary:
	return {"buoy house": buoy(), "yellow ruler": ruler(), "buoy key": OddThings.shape("odd_key")}


## Its middle at the origin, the door to +Z. A round float with a room in it, a roof and a keel.
static func buoy() -> ArrayMesh:
	return OddLooks.made("buoy house", func(s: Soft) -> void:
		var paint := func(i: int, _j: int) -> Color: return [OddLooks.DARK, RED, RED, RED, RED, OddLooks.CREAM, OddLooks.CREAM, RED, RED, RED][mini(i, 9)]
		TokenLooks.turn(s, Vector3.ZERO, [[-1.02, 0.0], [-1.00, 0.24], [-0.90, 0.50], [-0.68, 0.79], [-0.36, 0.98], [-0.10, BIG], [0.12, 1.01], [0.34, 0.95], [0.62, 0.78], [0.82, 0.58], [0.84, 0.0]], paint, 34)
		# The roof: straw, with a brim, and a chimney that isn't quite straight.
		TokenLooks.turn(s, Vector3(0, 0.80, 0), [[-0.05, 0.0], [-0.07, 0.72], [-0.02, 0.76], [0.16, 0.60], [0.50, 0.30], [0.74, 0.08], [0.78, 0.0]], func(i: int, j: int) -> Color: return OddLooks.MUSTARD.darkened(0.10 * float((i + j) % 2) + (0.10 if i < 2 else 0.0)), 30)
		s.limb(Vector3(0.34, 1.02, -0.12), Vector3(0.40, 1.62, -0.14), 0.085, 0.080, Color("a9a6ae"), false, 11)
		s.ring(Vector3(0.40, 1.62, -0.14), Vector2(0.075, 0.075), 0.028, Color("8f8c97"), Basis(Vector3.BACK, -0.10))
		s.ball(Vector3(0.40, 1.625, -0.14), Vector3(0.058, 0.010, 0.058), OddLooks.INK, Basis.IDENTITY, 7)
		# A round door with a seven on it, and a window on each side.
		s.ball(Vector3(0, -0.02, 0.945), Vector3(0.36, 0.46, 0.080), OddLooks.WOOD, Basis.IDENTITY, 13)
		s.ball(Vector3(0, -0.02, 0.965), Vector3(0.305, 0.405, 0.080), OddLooks.TEAL, Basis.IDENTITY, 13)
		s.ball(Vector3(0.20, -0.06, 1.045), Vector3.ONE * 0.036, OddLooks.BRASS, Basis.IDENTITY, 7)
		s.limb(Vector3(-0.055, 0.17, 1.030), Vector3(0.055, 0.17, 1.030), 0.013, 0.013, OddLooks.BRASS, true, 6)
		s.limb(Vector3(0.055, 0.17, 1.030), Vector3(-0.012, 0.02, 1.040), 0.013, 0.013, OddLooks.BRASS, true, 6)
		for side: float in [-1.0, 1.0]:
			var out := Basis(Vector3.UP, 0.98 * side)
			s.ring(out * Vector3(0, 0.16, 0.985), Vector2(0.185, 0.185), 0.040, OddLooks.BRASS, out * Basis(Vector3.RIGHT, PI * 0.5 + 0.10))
			s.ball(out * Vector3(0, 0.16, 0.950), Vector3(0.175, 0.175, 0.060), MeshKit.glow(PANE, 0.35), out, 10)
			s.limb(out * Vector3(-0.17, 0.16, 1.012), out * Vector3(0.17, 0.16, 1.012), 0.014, 0.014, OddLooks.BRASS, true, 6)
			s.limb(out * Vector3(0, -0.01, 1.012), out * Vector3(0, 0.33, 1.000), 0.014, 0.014, OddLooks.BRASS, true, 6)
		# Below: a keel, a ring for the rope, and barnacles where the paint has gone.
		s.limb(Vector3(0, -0.96, 0), Vector3(0, -1.26, 0), 0.13, 0.10, OddLooks.DARK, true, 11)
		s.ring(Vector3(0, -1.36, 0), Vector2(0.10, 0.10), 0.028, OddLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5))
		for i in 13:
			var a := i * 2.4
			var y := -0.86 + 0.045 * i
			var r := BIG * sqrt(maxf(0.0, 1.0 - pow(absf(y) / 1.04, 2.2)))
			s.ball(Vector3(sin(a) * r, y, cos(a) * r), Vector3.ONE * (0.050 + 0.014 * (i % 3)), OddLooks.CREAM.darkened(0.07 * (i % 3)), Basis.IDENTITY, 6)
		# His washing: a line round the back, one sock, one flannel.
		var line: Array = []
		for i in 9:
			var a := PI * 0.62 + PI * 0.76 * i / 8.0
			line.append(Vector3(sin(a) * 0.98, 0.70 - 0.10 * sin(PI * i / 8.0), cos(a) * 0.98))
		s.chain(line, line.map(func(_one: Vector3) -> float: return 0.010), func(_i: int) -> Color: return OddLooks.ROPE)
		s.drop(line[3] + Vector3(0, 0.01, 0), line[3] + Vector3(0, -0.26, 0), 0.075, 0.030, OddLooks.BLUE, true, line[3])
		s.drop(line[5] + Vector3(0, 0.01, 0), line[5] + Vector3(0, -0.22, 0), 0.115, 0.022, OddLooks.PINK, true, line[5]))


## Thirty centimetres, or thirty-one. Lies on y 0 along X.
static func ruler() -> ArrayMesh:
	return OddLooks.made("yellow ruler", func(s: Soft) -> void:
		DawnBoatModel.slab(s, Vector3(0, 0.016, 0), Vector3(0.62, 0.026, 0.088), Color("f2c230"))
		for i in 13:
			var long := 0.045 if i % 3 == 0 else 0.026
			s.limb(Vector3(-0.27 + 0.045 * i, 0.030, 0.038), Vector3(-0.27 + 0.045 * i, 0.030, 0.038 - long), 0.0035, 0.0035, OddLooks.INK, true, 5)
		s.ball(Vector3(-0.285, 0.028, 0), Vector3(0.012, 0.005, 0.012), OddLooks.INK, Basis.IDENTITY, 6))


## A flat puddle with a soft edge. UV.x is how far out, UV.y which way.
static func pool() -> ArrayMesh:
	if not OddLooks._kept.has("tide pool"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 28:
			for q: Array in [[0.0, i], [1.0, i], [1.0, i + 1]]:
				var a: float = TAU * float(q[1]) / 28.0
				var r: float = float(q[0]) * (0.92 + 0.13 * sin(a * 3.0 + 0.7) + 0.07 * sin(a * 5.0))
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(q[0], a))
				st.add_vertex(Vector3(cos(a) * r, 0, sin(a) * r))
		OddLooks._kept["tide pool"] = st.commit()
	return OddLooks._kept["tide pool"]


## A key as long as a paw, on a hook, with a tag. For a table.
static func key_stand(s: Soft) -> void:
	TokenLooks.turn(s, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.092], [0.014, 0.098], [0.026, 0.086], [0.032, 0.0]], func(_i: int, _j: int) -> Color: return RED, 20)
	s.chain([Vector3(0.062, 0.02, 0), Vector3(0.064, 0.36, 0), Vector3(0.040, 0.405, 0), Vector3(0.004, 0.395, 0)], [0.013, 0.012, 0.011, 0.010], func(_i: int) -> Color: return OddLooks.DARK)
	s.ring(Vector3(0, 0.335, 0), Vector2(0.044, 0.044), 0.012, OddLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5))
	s.limb(Vector3(0, 0.292, 0), Vector3(0, 0.098, 0), 0.014, 0.013, OddLooks.BRASS, true, 9)
	for y: float in [0.115, 0.158]:
		DawnBoatModel.slab(s, Vector3(-0.036, y, 0), Vector3(0.062, 0.026, 0.022), OddLooks.BRASS)
	s.chain([Vector3(0.0, 0.315, 0.012), Vector3(0.018, 0.27, 0.030), Vector3(0.016, 0.235, 0.034)], [0.004, 0.004, 0.004], func(_i: int) -> Color: return OddLooks.RED)
	DawnBoatModel.slab(s, Vector3(0.016, 0.195, 0.036), Vector3(0.062, 0.082, 0.010), OddLooks.CREAM)
	s.limb(Vector3(0.002, 0.215, 0.043), Vector3(0.030, 0.215, 0.043), 0.004, 0.004, OddLooks.INK, true, 5)
	s.limb(Vector3(0.030, 0.215, 0.043), Vector3(0.012, 0.175, 0.043), 0.004, 0.004, OddLooks.INK, true, 5)
