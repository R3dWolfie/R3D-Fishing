class_name BarLooks
extends RefCounted
## The coffee bar: round boards in front like the pass, a honey coloured top, a copper rail for feet,
## shelves with cups behind it, a pile of cups that rattles while the machine grinds, and a glass
## that fills with coins. And the foam jug, and how somebody with one stands and moves.

const WOOD := CafeLooks.WOOD
const HONEY := CafeLooks.HONEY
const MINT := CafeLooks.MINT
const CREAM := CafeLooks.CREAM
const COPPER := CafeLooks.COPPER
const BARK := CafeLooks.BARK
const FOAM := DrinkLooks.FOAM

const PILE := Vector3(-1.10, CoffeeBar.TOP, -0.17)
const GLASS := Vector3(1.10, CoffeeBar.TOP, -0.17)
const TOWEL := Vector3(0.78, 0.60, -0.405)
const COINS := 14
const FALL := 0.45                 # seconds a coin takes


static func build(k: MeshKit, kind: String) -> bool:
	if kind != ElectricData.BAR:
		return false
	_body(k)
	_pile(k, PILE)
	_glass(k, GLASS, Color("dff1f0"))
	return true


## A cup for the shelf: from a few steps away it needs few sides.
static func _small(k: MeshKit, at: Vector3, r: float, col: Color, turn := 0.0) -> void:
	KitchenLooks.profile(k, at, [Vector2(0.0, 0.0), Vector2(0.55 * r, 0.0), Vector2(0.86 * r, 0.42 * r), Vector2(r, 1.20 * r), Vector2(0.88 * r, 1.20 * r), Vector2(0.72 * r, 0.50 * r), Vector2(0.0, 0.30 * r)], col, 1.0, 14)
	Homely._hoop(k, at + Vector3(cos(turn) * 1.12 * r, 0.68 * r, sin(turn) * 1.12 * r), 0.32 * r, 0.10 * r, col, Basis(Vector3.UP, -turn) * Basis(Vector3.RIGHT, PI * 0.5), 9)


static func _body(k: MeshKit) -> void:
	var top := CoffeeBar.TOP
	for x: float in [-1.08, 0.0, 1.08]:
		for z: float in [-0.25, 0.22]:
			k.blob(Vector3(x, 0.055, z), Vector3(0.10, 0.07, 0.10), BARK, 6, 11)
	Homely._soft(k, Vector3(0, 0.445, 0.02), Vector3(2.44, 0.73, 0.60), 0.13, MINT.darkened(0.16))
	# Round boards side by side, the middle one with a cup on it.
	for i in 9:
		var x := (i - 4) * 0.258
		if absi(i - 4) > 1:
			Homely._soft(k, Vector3(x, 0.455, 0.315), Vector3(0.238, 0.58, 0.075), 0.036, MINT if i % 2 else MINT.lightened(0.14))
	Homely._soft(k, Vector3(0, 0.455, 0.315), Vector3(0.762, 0.58, 0.075), 0.036, CREAM)
	_badge(k, Vector3(0, 0.455, 0.352))
	RoundLooks._board(k, Vector3(0, top - 0.040, 0), Vector3(2.60, 0.088, 0.86), 0.19, 0.038, HONEY)
	for i in 4:
		var z := -0.30 + i * 0.19
		k.rod(Vector3(-0.90, top + 0.0035, z), Vector3(0.90, top + 0.0035, z), 0.004, 0.004, 5, WOOD)
	# A rail for the feet of whoever sits there.
	k.rod(Vector3(-1.06, 0.20, 0.415), Vector3(1.06, 0.20, 0.415), 0.024, 0.024, 10, COPPER)
	for x: float in [-1.06, -0.38, 0.38, 1.06]:
		k.rod(Vector3(x, 0.20, 0.30), Vector3(x, 0.20, 0.415), 0.016, 0.016, 7, COPPER.darkened(0.12))
		k.blob(Vector3(x, 0.20, 0.415), Vector3.ONE * (0.036 if absf(x) > 1.0 else 0.030), COPPER.lightened(0.08), 6, 10)
	# Behind: two shelves with cups.
	Homely._soft(k, Vector3(-0.28, 0.47, -0.277), Vector3(1.66, 0.54, 0.05), 0.022, BARK)
	for y: float in [0.235, 0.485]:
		RoundLooks._board(k, Vector3(-0.28, y, -0.350), Vector3(1.60, 0.034, 0.155), 0.05, 0.014, HONEY)
	for i in 9:
		var col: Color = [DrinkLooks.CUP, DrinkLooks.BAND, CREAM, MINT.lightened(0.25)][i % 4]
		if i < 5:
			_small(k, Vector3(-0.94 + i * 0.33, 0.502, -0.366), 0.060, col, 0.6 + 0.5 * sin(i * 2.1))
		else:
			_small(k, Vector3(-0.80 + (i - 5) * 0.36, 0.252, -0.366), 0.060, col, 2.4 + 0.5 * sin(i * 1.3))
	# And a rod for the cloth.
	for x: float in [0.62, 1.08]:
		k.rod(Vector3(x, 0.60, -0.27), Vector3(x, 0.60, TOWEL.z), 0.013, 0.013, 7, COPPER)
		k.blob(Vector3(x, 0.60, TOWEL.z), Vector3.ONE * 0.024, COPPER.lightened(0.08), 6, 9)
	k.rod(Vector3(0.62, 0.60, TOWEL.z), Vector3(1.08, 0.60, TOWEL.z), 0.014, 0.014, 8, COPPER)


## A steaming cup seen from the side, standing a little out of the board.
static func _badge(k: MeshKit, at: Vector3) -> void:
	var brown := Color("7b4a2c")
	k.blob(at + Vector3(0, -0.135, 0.004), Vector3(0.185, 0.020, 0.018), brown, 5, 18)
	for i in 5:
		var t := i / 4.0
		k.blob(at + Vector3(0, 0.030 - 0.145 * t, 0.002), Vector3(lerpf(0.138, 0.072, t * t), 0.036, 0.020), brown, 5, 18)
	Homely._hoop(k, at + Vector3(0.150, -0.020, 0.004), 0.046, 0.014, brown, Basis(Vector3.RIGHT, PI * 0.5), 16)
	for s: float in [-1.0, 0.0, 1.0]:
		Homely._path(k, [at + Vector3(s * 0.062, 0.085, 0.004), at + Vector3(s * 0.062 + 0.020, 0.118, 0.004), at + Vector3(s * 0.062 - 0.012, 0.155, 0.004), at + Vector3(s * 0.062 + 0.008, 0.188, 0.004)], 0.0085, DrinkLooks.BAND)


## Cups one in the other, a bit crooked.
static func _pile(k: MeshKit, at: Vector3) -> void:
	KitchenLooks.profile(k, at, [Vector2(0.0, 0.0), Vector2(0.115, 0.0), Vector2(0.130, 0.012), Vector2(0.122, 0.020), Vector2(0.0, 0.014)], COPPER, 1.0, 18)
	for i in 5:
		_small(k, at + Vector3(0.006 * sin(i * 2.3), 0.014 + 0.050 * i, 0.006 * cos(i * 1.7)), 0.082, [DrinkLooks.CUP, DrinkLooks.BAND, DrinkLooks.CUP, MINT.lightened(0.25), DrinkLooks.CUP][i], i * 1.9)


static func _glass(k: MeshKit, at: Vector3, col: Color) -> void:
	KitchenLooks.profile(k, at, [Vector2(0.0, 0.004), Vector2(0.084, 0.004), Vector2(0.098, 0.020), Vector2(0.104, 0.120), Vector2(0.092, 0.170), Vector2(0.097, 0.190), Vector2(0.089, 0.190), Vector2(0.085, 0.170)], col, 1.0, 20)
	# A ribbon round its neck.
	Homely._hoop(k, at + Vector3.UP * 0.168, 0.096, 0.008, CafeLooks.CORAL, Basis.IDENTITY, 20)
	for s: float in [-1.0, 1.0]:
		k.blob(at + Vector3(s * 0.026, 0.168, 0.104), Vector3(0.024, 0.014, 0.008), CafeLooks.CORAL, 5, 9, 0.0)


# ------------------------------------------------------------------ in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base.kitchen.electric[p.id] = p                 # moved with the machines: ElectricView
	base._mesh(root, ElectricLooks._cached("bar_body", _body))
	base._block(body, Vector3(0, CoffeeBar.TOP * 0.5, 0), Vector3(2.54, CoffeeBar.TOP, 0.80))
	p.parts.pile = ElectricLooks._part(base, root, "bar_pile", _pile.bind(Vector3.ZERO), PILE)
	p.parts.towel = ElectricLooks._part(base, root, "stove_towel", ElectricLooks._towel.bind(Vector3.ZERO), TOWEL)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = CafeLooks.coin()
	many.instance_count = COINS
	many.visible_instance_count = 0
	var coins := MultiMeshInstance3D.new()
	coins.multimesh = many
	coins.material_override = base._wood
	coins.position = GLASS
	coins.custom_aabb = AABB(Vector3(-0.15, 0, -0.15), Vector3(0.3, 0.6, 0.3))
	coins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(coins, 20.0)
	root.add_child(coins)
	p.parts.coins = coins
	var glass := base._mesh(root, ElectricLooks._cached("bar_glass", _glass.bind(GLASS, Color.WHITE)), base._glass)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts.ribbon = ElectricLooks._part(base, root, "bar_ribbon", func(k: MeshKit) -> void:
		Homely._hoop(k, Vector3.ZERO, 0.097, 0.009, CafeLooks.CORAL, Basis.IDENTITY, 20)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * 0.026, 0, 0.106), Vector3(0.026, 0.015, 0.009), CafeLooks.CORAL, 5, 9), GLASS + Vector3.UP * 0.168, false)


## The machine that stands here grinds right now.
static func _shaken(base: Base, p: Base.Piece) -> bool:
	for q: Base.Piece in base.kitchen.electric.values():
		if q.kind == ElectricData.COFFEE and grinds(Electric.cup(q)) and CoffeeBar.local(p, q.pos).length() < 1.4:
			return true
	return false


static func grinds(cup: Dictionary) -> bool:
	var since := Clock.now - float(cup.get("grind_at", -99.0))
	return since >= 0.0 and since < Barista.GRINDS * 0.9


## Every frame, close by.
static func move(base: Base, p: Base.Piece, _delta: float) -> void:
	var t := Clock.now
	p.parts.towel.rotation = Vector3(0.04 + 0.035 * sin(t * 1.1 + p.id), PI, 0.03 * sin(t * 0.73))
	var shakes := _shaken(base, p)
	p.parts.pile.rotation = Vector3(0.016 * sin(t * 37.0), 0, 0.016 * sin(t * 43.0)) if shakes else Vector3.ZERO
	p.parts.pile.position = PILE + Vector3.UP * (0.004 * absf(sin(t * 40.0)) if shakes else 0.0)
	var n := mini(CoffeeBar.coins(p), COINS)
	var many: MultiMesh = p.parts.coins.multimesh
	var was: int = p.parts.get("coin_n", n)
	var all := CoffeeBar.coins(p)
	if all > int(p.parts.get("coin_all", all)):
		p.parts["coin_at"] = t
	p.parts["coin_all"] = all
	var falls := t - float(p.parts.get("coin_at", -9.0))
	if was == n and p.parts.has("coin_n") and (falls < 0.0 or falls > FALL + 0.3):
		return
	p.parts["coin_n"] = n
	many.visible_instance_count = n
	for i in n:
		var a := i * 2.4
		var at := Vector3(cos(a) * 0.038, 0.008 + 0.0088 * i, sin(a) * 0.038)
		if i == n - 1 and falls >= 0.0 and falls < FALL:
			at.y = lerpf(0.44, at.y, (falls / FALL) ** 2)
		many.set_instance_transform(i, Transform3D(Basis(Vector3(cos(a), 0, sin(a)), 0.22 * sin(i * 1.9)).scaled(Vector3(0.78, 1.0, 0.78)), at))
	if falls >= FALL and not p.parts.get("coin_heard", -1.0) == p.parts.get("coin_at", -1.0):
		p.parts["coin_heard"] = p.parts.get("coin_at", -1.0)
		if DisplayServer.get_name() != "headless":
			Sfx.play_at("clink", p.pos + Vector3.UP, -17.0, 1.9, 10.0)


# ------------------------------------------------------------------ the foam jug

## A round copper jug with foam to the brim and a coffee bean on its belly. About 0.8 across.
static func jug(k: MeshKit, at: Vector3, r: float) -> void:
	KitchenLooks.profile(k, at, [Vector2(0.0, -0.95 * r), Vector2(0.72 * r, -0.95 * r), Vector2(0.96 * r, -0.72 * r), Vector2(1.0 * r, -0.28 * r), Vector2(0.84 * r, 0.22 * r), Vector2(0.74 * r, 0.52 * r), Vector2(0.84 * r, 0.80 * r), Vector2(0.77 * r, 0.82 * r), Vector2(0.66 * r, 0.54 * r)], COPPER, 1.0, 26)
	Homely._hoop(k, at + Vector3.UP * 0.80 * r, 0.81 * r, 0.050 * r, COPPER.lightened(0.18), Basis.IDENTITY, 26)
	k.blob(at + Vector3(0, 0.74 * r, 0.80 * r), Vector3(0.24 * r, 0.12 * r, 0.24 * r), COPPER.lightened(0.10), 6, 12)
	Homely._path(k, [at + Vector3(0, 0.56 * r, -0.72 * r), at + Vector3(0, 0.66 * r, -1.18 * r), at + Vector3(0, 0.20 * r, -1.44 * r), at + Vector3(0, -0.34 * r, -1.30 * r), at + Vector3(0, -0.46 * r, -0.94 * r)], 0.105 * r, WOOD)
	for i in 7:
		var a := i * TAU / 6.0
		var out := 0.40 * r if i < 6 else 0.0
		k.blob(at + Vector3(cos(a) * out, (0.84 if i < 6 else 1.02) * r, sin(a) * out), Vector3.ONE * (0.34 if i < 6 else 0.38) * r, FOAM.lightened(0.02 * (i % 3)), 7, 12)
	# The bean, on both sides.
	for s: float in [-1.0, 1.0]:
		var side := Basis(Vector3.UP, s * PI * 0.5)
		var mid := at + side * Vector3(0, -0.34 * r, 0.985 * r)
		k.blob(mid, (Vector3(0.10, 0.40, 0.29) * r), Color("6a3d25"), 7, 14)
		Homely._path(k, [mid + side * Vector3(-0.03 * r, 0.34 * r, 0.06 * r), mid + side * Vector3(0.06 * r, 0.10 * r, 0.105 * r), mid + side * Vector3(-0.06 * r, -0.10 * r, 0.105 * r), mid + side * Vector3(0.03 * r, -0.34 * r, 0.06 * r)], 0.030 * r, Color("3f2417"))


static func item(k: MeshKit, id: String) -> bool:
	if id != ElectricData.FOAM_JUG:
		return false
	jug(k, Vector3(0, -0.04, 0.08), 0.30)
	return true


# ------------------------------------------------------------------ somebody at work with it

## What they have in their paws.
static func hold(view: CafeView, root: Node3D, crew: Dictionary) -> void:
	var carry: Array = crew.carry
	for i in carry.size():
		if Drinks.is_cup(carry[i]):
			view._drawn(root, DrinkLooks.mesh(Items.LIST[carry[i]].dish)).scale = Vector3.ONE * 0.40
		else:
			var m := view._drawn(root, Items.mesh_of(carry[i]))
			view._fit_mesh(m, 0.24)
			m.position += Vector3((i - (carry.size() - 1) * 0.5) * 0.22, 0.0, 0.0)
	if carry.is_empty() and crew.act != "foam":      # the machine's own jug does that bit
		var m := view._drawn(root, ElectricLooks._cached("held_jug", jug.bind(Vector3.ZERO, 0.115)))
		m.position = Vector3(0.24, 0.03, 0.17) if String(crew.act).is_empty() else Vector3(0.28, 0.35, -0.13)      # at work it's over the counter
		m.rotation.y = PI


static func pose(c: Critter, crew: Dictionary, root: Node3D) -> void:
	var t := Clock.now
	match String(crew.act):
		"carry":
			return                                   # like anybody
		"grind":
			# Both paws on the machine, and it shakes them too.
			c.working = 0.98 + 0.05 * sin(t * 31.0)
			c.wave = Vector2(0.60 + 0.04 * sin(t * 27.0), 0.0)
		"pour":
			c.working = 1.0 + 0.03 * sin(t * 2.0)
			c.wave = Vector2(0.34, 0.0)
			c.head.rotation.x = -0.16
		"foam":
			c.working = 1.12 + 0.08 * sin(t * 6.0)
			c.wave = Vector2(0.40, 0.0)
			c.head.rotation.x = -0.16
		"draw":
			# Small careful rounds, nose close to the cup.
			c.working = 1.0 + 0.10 * sin(t * 5.2)
			c.wave = Vector2(0.42 + 0.06 * cos(t * 5.2), 0.10 * sin(t * 5.2))
			c.head.rotation.x = -0.26
			c.head.rotation.z = 0.10 * sin(t * 1.3)
			root.rotation.z = 0.35 + 0.10 * sin(t * 5.2)
			return
		_:
			c.working = 0.86
			c.wave = Vector2(0.30, 0.0)
	root.rotation.z = 0.0
