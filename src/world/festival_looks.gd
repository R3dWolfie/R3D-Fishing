class_name FestivalLooks
## Round, soft decorations for the four festivals, all made here from blobs and rods.

const PETALS := [Color("f7a8c4"), Color("ffe28a"), Color("fff6ee"), Color("c9a8f0"), Color("ffb38a")]
const LEAF := Color("6fae55")
const PAPER := [Color("ffb36b"), Color("ff8f8f"), Color("ffd77a"), Color("f6a0d2")]
const PUMPKIN := Color("ee8a32")
const STAR_FISH_ID := "star_minnow"

static var _models := {}
static var _paint: ShaderMaterial


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = Scenery.material()
	return _paint


static func model(key: String, make: Callable) -> ArrayMesh:
	if not _models.has(key):
		var k := MeshKit.new()
		make.call(k)
		_models[key] = k.commit()
	return _models[key]


static func show(root: Node3D, mesh: Mesh, at: Vector3, yaw := 0.0, mat: Material = null, far := 160.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat if mat != null else paint()
	mi.position = at
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 0.6
	Settings.draw_until(mi, far)
	root.add_child(mi)
	return mi


## The festival fish: small and ice blue, only in the bay on the winter festival night.
static func install() -> void:
	if FishDB.ids().has(STAR_FISH_ID):
		return
	FishDB.LIST.append({
		"id": STAR_FISH_ID, "name": "Star minnow", "depth": Vector2(1, 7), "count": 0, "festival": true, "body": 0,
		"school": false, "glow": false, "act": "night", "stamina": 0.82, "habits": ["rest", "left", "right", "jump", "circle"],
		"weight": Vector2(0.08, 0.32), "value": Vector2(14, 26), "speed": 2.2, "strength": 0.22, "shine": Color("c8f4ff"),
		"length": 0.42, "top": Color("8fd6f0"), "belly": Color("f0fbff"), "fin": Color("bfe9ff"), "sway": 0.04,
	})


# ------------------------------------------------------------------ pieces

static func _flower(k: MeshKit, at: Vector3, size: float, colour: Color) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		k.blob(at + Vector3(cos(a), 0.15, sin(a)) * size * 0.55, Vector3(0.55, 0.32, 0.55) * size, colour, 3, 5)
	k.blob(at + Vector3(0, size * 0.18, 0), Vector3.ONE * size * 0.42, Color("ffd34d") if colour != Color("ffe28a") else Color("f08a4b"), 3, 5)


## A rope of flowers hanging between two points.
static func garland(a: Vector3, b: Vector3, sag: float, seed_: int) -> ArrayMesh:
	return model("garland %s %s %.2f" % [a, b, sag], func(k: MeshKit) -> void:
		var steps := maxi(4, int(a.distance_to(b) / 0.5))
		var last := a
		for i in range(1, steps + 1):
			var t := float(i) / steps
			var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
			k.rod(last, p, 0.025, 0.025, 5, LEAF.darkened(0.15), false)
			last = p
		var count := maxi(5, int(a.distance_to(b) / 0.3))
		for i in count:
			var t := (i + 0.5) / count
			var p := a.lerp(b, t) - Vector3.UP * (sag * 4.0 * t * (1.0 - t) + 0.03)
			_flower(k, p, 0.11, PETALS[(i + seed_) % PETALS.size()])
			if i % 2 == 0:
				k.blob(p + Vector3(0.06, -0.04, 0.05), Vector3(0.07, 0.025, 0.04), LEAF, 3, 5))


## A fat clay pot with a dome of flowers.
static func flower_pot() -> ArrayMesh:
	return model("pot", func(k: MeshKit) -> void:
		k.blob(Vector3(0, 0.22, 0), Vector3(0.3, 0.24, 0.3), Color("c9744f"), 5, 10)
		k.rod(Vector3(0, 0.36, 0), Vector3(0, 0.44, 0), 0.31, 0.3, 10, Color("d98a62"))
		k.blob(Vector3(0, 0.48, 0), Vector3(0.27, 0.12, 0.27), Color("5f9a45"), 4, 8)
		for i in 9:
			var a := i * 2.399
			var r := 0.06 + (i % 3) * 0.075
			_flower(k, Vector3(cos(a) * r, 0.55 + 0.04 * (2 - i % 3), sin(a) * r), 0.075, PETALS[i % PETALS.size()]))


## A ring of flowers for a head.
static func crown() -> ArrayMesh:
	return model("crown", func(k: MeshKit) -> void:
		for i in 10:
			var a := TAU * i / 10.0
			var at := Vector3(sin(a) * 0.3, 0.6, -cos(a) * 0.27)
			if i % 2 == 0:
				_flower(k, at, 0.07, PETALS[(i / 2) % PETALS.size()])
			else:
				k.blob(at, Vector3(0.06, 0.03, 0.05), LEAF, 3, 5))


## A round paper lantern on a string; its top is the hinge it sways from.
static func paper_lantern(colour: int) -> ArrayMesh:
	return model("paper %d" % colour, func(k: MeshKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, -0.42, 0), 0.012, 0.012, 4, Color("6b5040"))
		k.rod(Vector3(0, -0.42, 0), Vector3(0, -0.47, 0), 0.07, 0.08, 8, Color("8a5a3c"))
		k.blob(Vector3(0, -0.66, 0), Vector3(0.21, 0.2, 0.21), MeshKit.glow(PAPER[colour % PAPER.size()], 0.95), 6, 10)
		for i in 4:
			var y := -0.55 - i * 0.075
			k.rod(Vector3(0, y, 0), Vector3(0, y - 0.012, 0), 0.19 - absf(i - 1.5) * 0.03, 0.19 - absf(i - 1.5) * 0.03, 10, MeshKit.glow(PAPER[colour % PAPER.size()].darkened(0.12), 0.85))
		k.rod(Vector3(0, -0.84, 0), Vector3(0, -0.88, 0), 0.08, 0.06, 8, Color("8a5a3c"))
		k.blob(Vector3(0, -0.93, 0), Vector3(0.03, 0.05, 0.03), PAPER[(colour + 1) % PAPER.size()], 3, 5))


## A little paper boat with a light in it, for the sea on Long light.
static func float_lantern(lit: bool) -> ArrayMesh:
	return model("float %s" % lit, func(k: MeshKit) -> void:
		k.blob(Vector3(0, 0.04, 0), Vector3(0.24, 0.07, 0.24), Color("f3e4c6"), 4, 10)
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			k.fin(Vector3(cos(a) * 0.2, 0.06, sin(a) * 0.2), Vector3(cos(a + 0.8) * 0.2, 0.06, sin(a + 0.8) * 0.2), Vector3(cos(a + 0.4) * 0.12, 0.22, sin(a + 0.4) * 0.12), Color("f8d9a0"))
		k.blob(Vector3(0, 0.17, 0), Vector3(0.12, 0.15, 0.12), MeshKit.glow(Color("ffcf7a"), 0.95) if lit else Color("f4ead6"), 4, 8)
		k.blob(Vector3(0, 0.33, 0), Vector3(0.05, 0.03, 0.05), Color("e7b56a"), 3, 6))


## A basket of unlit paper boats at the end of the pier.
static func lantern_basket() -> ArrayMesh:
	return model("basket", func(k: MeshKit) -> void:
		k.blob(Vector3(0, 0.2, 0), Vector3(0.42, 0.2, 0.34), Color("b98b55"), 5, 10)
		k.rod(Vector3(-0.38, 0.32, 0), Vector3(0.38, 0.32, 0), 0.025, 0.025, 5, Color("9c6f42"))
		for i in 5:
			var at := Vector3(-0.22 + i * 0.11, 0.38 + (i % 2) * 0.04, (i % 2) * 0.1 - 0.05)
			k.blob(at, Vector3(0.12, 0.05, 0.12), Color("f3e4c6"), 3, 8)
			k.blob(at + Vector3(0, 0.07, 0), Vector3(0.05, 0.06, 0.05), Color("f8d9a0"), 3, 6))


## A chubby pumpkin. A carved one glows from inside.
static func pumpkin(carved: bool) -> ArrayMesh:
	return model("pumpkin %s" % carved, func(k: MeshKit) -> void:
		for i in 6:
			var a := TAU * i / 6.0
			k.blob(Vector3(cos(a) * 0.12, 0.2, sin(a) * 0.12), Vector3(0.17, 0.19, 0.17), PUMPKIN.lerp(Color("d9702a"), (i % 2) * 0.5), 5, 8)
		k.blob(Vector3(0, 0.21, 0), Vector3(0.24, 0.2, 0.24), PUMPKIN, 5, 9)
		k.rod(Vector3(0, 0.36, 0), Vector3(0.04, 0.5, 0.02), 0.035, 0.025, 5, Color("6b7a3a"))
		k.blob(Vector3(0.1, 0.42, 0.04), Vector3(0.09, 0.02, 0.06), LEAF, 3, 5)
		if carved:
			var light := MeshKit.glow(Color("ffd36a"), 0.3)
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * 0.09, 0.27, -0.27), Vector3(0.045, 0.04, 0.03), light, 3, 5)
			k.blob(Vector3(0, 0.15, -0.27), Vector3(0.1, 0.035, 0.03), light, 3, 6))


## A small fire with a pot of soup, and stones round it.
static func soup_fire() -> ArrayMesh:
	return model("soup", func(k: MeshKit) -> void:
		for i in 8:
			var a := TAU * i / 8.0
			k.blob(Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55), Vector3(0.13, 0.1, 0.12), Color("8f8a8e").lerp(Color("a39c96"), (i % 3) * 0.4), 3, 6)
		for i in 3:
			var a := TAU * i / 3.0 + 0.3
			k.rod(Vector3(cos(a) * 0.4, 0.06, sin(a) * 0.4), Vector3(-cos(a) * 0.1, 0.2, -sin(a) * 0.1), 0.06, 0.05, 6, Color("7a5235"))
		k.blob(Vector3(0, 0.22, 0), Vector3(0.18, 0.2, 0.18), MeshKit.glow(Color("ff9a3c"), 0.2), 4, 7)
		k.blob(Vector3(0.05, 0.32, 0.03), Vector3(0.09, 0.14, 0.09), MeshKit.glow(Color("ffd36a"), 0.15), 4, 6)
		for i in 3:
			var a := TAU * i / 3.0 + 1.0
			k.rod(Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62), Vector3(0, 1.25, 0), 0.03, 0.025, 5, Color("6a4a32"))
		k.rod(Vector3(0, 1.22, 0), Vector3(0, 0.92, 0), 0.012, 0.012, 4, Color("4a4448"))
		k.blob(Vector3(0, 0.72, 0), Vector3(0.34, 0.26, 0.34), Color("4d4a55"), 5, 10)
		k.rod(Vector3(0, 0.86, 0), Vector3(0, 0.9, 0), 0.3, 0.3, 10, Color("5d5966"))
		k.blob(Vector3(0, 0.9, 0), Vector3(0.27, 0.03, 0.27), Color("e7a45a"), 3, 10)
		for i in 4:
			var a := TAU * i / 4.0
			k.blob(Vector3(cos(a) * 0.5 + 0.5, 0.12, sin(a) * 0.25 + 0.6), Vector3(0.11, 0.07, 0.11), Color("e9dcc6"), 3, 7))


## A round little pine with baubles, a star on top and parcels underneath.
static func star_tree() -> ArrayMesh:
	return model("star tree", func(k: MeshKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, 0.5, 0), 0.14, 0.12, 7, Color("7a5638"))
		for i in 4:
			var y := 0.55 + i * 0.5
			var r := 1.0 - i * 0.21
			k.blob(Vector3(0, y + 0.3, 0), Vector3(r, 0.5, r), Color("3f8a5c").lerp(Color("5aa86b"), i / 4.0), 6, 12)
			k.blob(Vector3(0, y + 0.66, 0), Vector3(r * 0.6, 0.12, r * 0.6), Color("eef6f8"), 3, 10)
			for j in 6:
				var a := TAU * j / 6.0 + i * 0.6
				var c: Color = [Color("ff6f6f"), Color("ffd36a"), Color("8fd0ff"), Color("f6a0d2")][(j + i) % 4]
				k.blob(Vector3(cos(a) * r * 0.92, y + 0.1, sin(a) * r * 0.92), Vector3.ONE * 0.075, MeshKit.glow(c, 0.55), 3, 6)
		var top := Vector3(0, 3.0, 0)
		for i in 5:
			var a := TAU * i / 5.0
			k.fin(top, top + Vector3(sin(a), cos(a), 0) * 0.26, top + Vector3(sin(a + 0.63), cos(a + 0.63), 0) * 0.1, MeshKit.glow(Color("ffe08a"), 0.3))
			k.fin(top, top + Vector3(sin(a - 0.63), cos(a - 0.63), 0) * 0.1, top + Vector3(sin(a), cos(a), 0) * 0.26, MeshKit.glow(Color("ffe08a"), 0.3))
		k.blob(top, Vector3(0.09, 0.09, 0.05), MeshKit.glow(Color("fff2b0"), 0.2), 3, 6)
		for i in 5:
			var a := TAU * i / 5.0 + 0.5
			var at := Vector3(cos(a) * 1.1, 0.16, sin(a) * 1.1)
			var c: Color = [Color("e86a6a"), Color("6aa8e8"), Color("f2c84b"), Color("8fc77a"), Color("c98ae0")][i]
			k.blob(at, Vector3(0.2, 0.16, 0.18), c, 4, 8)
			k.rod(at + Vector3(0, 0.17, -0.19), at + Vector3(0, 0.17, 0.19), 0.025, 0.025, 4, Color("fff6e6"))
			k.blob(at + Vector3(0, 0.2, 0), Vector3(0.07, 0.04, 0.05), Color("fff6e6"), 3, 5))


## Small glowing bulbs strung between two points.
static func fairy_lights(a: Vector3, b: Vector3, sag: float) -> ArrayMesh:
	return model("lights %s %s" % [a, b], func(k: MeshKit) -> void:
		var steps := maxi(4, int(a.distance_to(b) / 0.35))
		var last := a
		for i in range(1, steps + 1):
			var t := float(i) / steps
			var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
			k.rod(last, p, 0.012, 0.012, 4, Color("4a5a4a"), false)
			var c: Color = [Color("ffd36a"), Color("8fd0ff"), Color("ff9a9a"), Color("b6f0a0")][i % 4]
			k.blob(p - Vector3(0, 0.04, 0), Vector3(0.035, 0.05, 0.035), MeshKit.glow(c, 0.4), 3, 5)
			last = p)


## A pole for decorations on the islands, with a round cap.
static func pole(height: float) -> ArrayMesh:
	return model("pole %.1f" % height, func(k: MeshKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, height, 0), 0.06, 0.05, 6, Color("8a6446"))
		k.blob(Vector3(0, height + 0.03, 0), Vector3.ONE * 0.08, Color("c99a6a"), 3, 6))


## The little card pinned to the notice board.
static func note_card() -> ArrayMesh:
	return model("note", func(k: MeshKit) -> void:
		RaceLooks.oval(k, Vector2.ZERO, Vector2(0.36, 0.2), -0.012, 0.012, Color("fff3d6"))
		k.blob(Vector3(0, 0.17, 0.02), Vector3.ONE * 0.035, Color("e86a6a"), 3, 6))
