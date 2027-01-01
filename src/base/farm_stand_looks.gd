class_name FarmStandLooks
## The farm stand: a wooden counter with three baskets, a striped awning that flutters,
## the goods piled in the baskets, the coin tin, and a buyer dropping by.

const WOOD := Color("c79063")
const WOOD_DARK := Color("9e6b45")
const PALE := Color("e8c592")
const CREAM := Color("f7eedb")
const CORAL := Color("e86f5e")
const BASKET := Color("d9a75f")
const BASKET_DARK := Color("b5803f")
const TIN := Color("93b8bd")
const GOLD := Color("f2c24c")
const TOP := 0.9                     # the counter
const SPOTS := [Vector3(-0.56, TOP + 0.05, -0.1), Vector3(0.0, TOP + 0.05, -0.12), Vector3(0.56, TOP + 0.05, -0.1)]
const TIN_AT := Vector3(0.74, TOP, 0.3)
## Buyers come from the front.
const WALK_FROM := Vector3(0.9, 0.0, -3.6)
const STAND_AT := Vector3(0.0, 0.0, -1.05)


## Pieces.plain: the whole stand for icons, or its parts for the world.
static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		FarmStand.KIND:
			_stall(k)
			_awning(k)
		"farm_stand_body":
			_stall(k)
		"farm_stand_awning":
			k.parts = true
			_awning(k)
		_:
			return false
	return true


static func _stall(k: MeshKit) -> void:
	var soft := Soft.new()
	# Chubby feet and a counter of planks with a round front edge.
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.36, 0.36]:
			soft.ball(Vector3(x, 0.06, z), Vector3(0.09, 0.07, 0.09), WOOD_DARK, Basis.IDENTITY, 6)
	k.box(Vector3(0, TOP - 0.03, 0), Vector3(1.78, 0.08, 0.86), PALE)
	soft.limb(Vector3(-0.9, TOP - 0.03, -0.43), Vector3(0.9, TOP - 0.03, -0.43), 0.055, 0.055, WOOD, true, 10)
	for i in 7:
		var x := -0.78 + i * 0.26
		k.box(Vector3(x, 0.5, -0.4), Vector3(0.245, 0.74, 0.05), WOOD if i % 2 else WOOD.lightened(0.07))
	for side: float in [-1.0, 1.0]:
		for i in 3:
			k.box(Vector3(side * 0.87, 0.5, -0.27 + i * 0.27), Vector3(0.05, 0.74, 0.26), WOOD.darkened(0.04 * (i % 2)))
	k.box(Vector3(0, 0.5, 0.41), Vector3(1.74, 0.74, 0.04), WOOD_DARK)
	k.box(Vector3(0, 0.15, 0), Vector3(1.7, 0.05, 0.8), WOOD_DARK.darkened(0.08))
	# Posts up to the awning, the front ones a little lower so it slopes toward you.
	for x: float in [-0.86, 0.86]:
		soft.limb(Vector3(x, TOP, -0.38), Vector3(x, 1.78, -0.42), 0.045, 0.04, WOOD, true, 8)
		soft.limb(Vector3(x, TOP, 0.38), Vector3(x, 2.0, 0.4), 0.045, 0.04, WOOD, true, 8)
		soft.ball(Vector3(x, 1.8, -0.42), Vector3.ONE * 0.06, PALE, Basis.IDENTITY, 6)
		soft.ball(Vector3(x, 2.02, 0.4), Vector3.ONE * 0.06, PALE, Basis.IDENTITY, 6)
	# Three round woven baskets.
	for at: Vector3 in SPOTS:
		_basket(k, soft, at)
	# The coin tin, with a slot in the lid.
	soft.limb(TIN_AT, TIN_AT + Vector3.UP * 0.13, 0.085, 0.085, TIN, true, 12)
	soft.ball(TIN_AT + Vector3.UP * 0.13, Vector3(0.09, 0.025, 0.09), TIN.lightened(0.15), Basis.IDENTITY, 8)
	k.box(TIN_AT + Vector3(0, 0.155, 0), Vector3(0.07, 0.008, 0.016), Color("3d4b52"))
	soft.ball(TIN_AT + Vector3(0, 0.07, -0.085), Vector3(0.04, 0.03, 0.006), GOLD, Basis.IDENTITY, 5)
	# A round sign with a painted apple, hanging from the front of the awning.
	soft.limb(Vector3(-0.12, 1.74, -0.5), Vector3(-0.1, 1.6, -0.5), 0.008, 0.008, Color("e7ce9a"), true, 4)
	soft.limb(Vector3(0.12, 1.74, -0.5), Vector3(0.1, 1.6, -0.5), 0.008, 0.008, Color("e7ce9a"), true, 4)
	soft.ring(Vector3(0, 1.5, -0.5), Vector2(0.15, 0.15), 0.03, WOOD_DARK, Basis(Vector3.RIGHT, PI * 0.5), 1.0)
	soft.ball(Vector3(0, 1.5, -0.5), Vector3(0.14, 0.14, 0.02), CREAM, Basis.IDENTITY, 8)
	soft.ball(Vector3(0, 1.49, -0.52), Vector3(0.065, 0.06, 0.012), Color("e0473c"), Basis.IDENTITY, 6)
	soft.ball(Vector3(0.03, 1.56, -0.525), Vector3(0.03, 0.012, 0.006), Color("6fae4f"), Basis(Vector3.BACK, 0.4), 4)
	# A crate with a pumpkin by the side, for company.
	k.box(Vector3(1.12, 0.17, -0.1), Vector3(0.36, 0.3, 0.34), WOOD.lightened(0.05), Basis(Vector3.UP, 0.25))
	soft.ball(Vector3(1.12, 0.42, -0.1), Vector3(0.15, 0.11, 0.15), Color("f39a39"), Basis.IDENTITY, 8)
	soft.limb(Vector3(1.12, 0.51, -0.1), Vector3(1.14, 0.58, -0.1), 0.02, 0.014, Color("6a7d3f"), true, 5)
	GardenLooks._merge(k, soft)


static func _basket(k: MeshKit, soft: Soft, at: Vector3) -> void:
	# An open round bowl: sides, a rolled rim and a dark inside.
	soft.limb(at - Vector3.UP * 0.04, at + Vector3.UP * 0.1, 0.18, 0.23, BASKET, false, 14)
	soft.ball(at - Vector3.UP * 0.035, Vector3(0.18, 0.02, 0.18), BASKET_DARK, Basis.IDENTITY, 8)
	soft.ring(at + Vector3.UP * 0.1, Vector2(0.23, 0.23), 0.03, BASKET_DARK, Basis.IDENTITY, 1.0)
	soft.ball(at + Vector3.UP * 0.02, Vector3(0.19, 0.01, 0.19), BASKET_DARK.darkened(0.25), Basis.IDENTITY, 8)
	for i in 8:
		var a := i * TAU / 8.0
		k.box(at + Vector3(cos(a) * 0.205, 0.03, sin(a) * 0.205), Vector3(0.03, 0.12, 0.012), BASKET_DARK, Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.2))


## Cream and coral stripes over a soft arch, with a scalloped edge that flutters.
static func _awning(k: MeshKit) -> void:
	var stripes := 8
	var steps := 7
	for s in stripes:
		var x0 := -1.0 + 2.0 * s / stripes
		var x1 := -1.0 + 2.0 * (s + 1) / stripes
		var c := CREAM if s % 2 == 0 else CORAL
		for i in steps:
			var t0 := float(i) / steps
			var t1 := float(i + 1) / steps
			var a := _canopy(x0, t0)
			var b := _canopy(x1, t0)
			var cc := _canopy(x1, t1)
			var d := _canopy(x0, t1)
			k.fin(a, b, cc, c)
			k.fin(a, cc, d, c.darkened(0.03))
		# Each stripe ends in a round flap along the front.
		var left := _canopy(x0, 1.0)
		var right := _canopy(x1, 1.0)
		var middle := (left + right) * 0.5
		var phase := 0.15 + 0.1 * s
		for j in 5:
			var a0 := PI * j / 5.0
			var a1 := PI * (j + 1) / 5.0
			var r := (x1 - x0) * 0.5
			var p0 := middle + Vector3(cos(a0) * r, -sin(a0) * r * 1.1, 0)
			var p1 := middle + Vector3(cos(a1) * r, -sin(a1) * r * 1.1, 0)
			k.cloth(p0, p1, middle, Vector3(0, -0.01, -0.07), phase, c.darkened(0.06))
	# A rolled edge along the back.
	for s in stripes:
		var x := -1.0 + 2.0 * (s + 0.5) / stripes
		k.rod(_canopy(x - 0.125, 0.0), _canopy(x + 0.125, 0.0), 0.04, 0.04, 6, CREAM if s % 2 == 0 else CORAL)


## A point on the awning: x across, t from the back (0) to the front edge (1).
static func _canopy(x: float, t: float) -> Vector3:
	return Vector3(x, lerpf(2.06, 1.8, t) + 0.16 * sin(PI * t), lerpf(0.46, -0.6, t))


# ------------------------------------------------------------------ in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, Pieces.plain("farm_stand_body"))
	var cloth := base._mesh(root, Pieces.plain("farm_stand_awning"), Scenery.moving(Scenery.Motion.CLOTH))
	base._wind_mesh(p, cloth)
	base._block(body, Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 0.88))
	for x: float in [-0.86, 0.86]:
		base._block(body, Vector3(x, 1.4, 0), Vector3(0.1, 0.9, 0.9))
	var goods := Node3D.new()
	root.add_child(goods)
	p.parts["goods"] = goods


static func dress(base: Base, p: Base.Piece) -> void:
	var goods: Node3D = p.parts.get("goods")
	if goods == null:
		return
	var baskets := FarmStand.baskets_of(p)
	var tin: Dictionary = p.data.get("tin", {})
	var coins := 0
	for owner: String in tin:
		coins += int(tin[owner])
	var look := [baskets.map(func(b: Dictionary) -> Array: return [b.get("item", ""), mini(int(b.get("n", 0)), 6)]), mini(coins / 8, 5)]
	if look != p.parts.get("goods_look", []):
		p.parts["goods_look"] = look
		for old in goods.get_children():
			old.queue_free()
		for i in FarmStand.BASKETS:
			var b: Dictionary = baskets[i]
			for j in mini(int(b.get("n", 0)), 6):
				var one := base._mesh(goods, Items.mesh_of(b.item))
				one.scale = Vector3.ONE * 0.17
				var a := j * 2.4
				one.position = SPOTS[i] + Vector3(cos(a) * 0.09 * mini(j, 1), 0.1 + 0.07 * (j / 3), sin(a) * 0.08 * mini(j, 1))
				one.rotation.y = a
		var shine := mini(coins, 1) + mini(coins / 8, 4)
		for j in shine:
			var coin := base._mesh(goods, _coin())
			coin.position = TIN_AT + Vector3(-0.2 + 0.04 * (j % 2), 0.012 + 0.022 * j, 0.02 * (j % 3))
	_visit(base, p)


static var _coin_mesh: ArrayMesh


static func _coin() -> ArrayMesh:
	if _coin_mesh == null:
		var soft := Soft.new()
		soft.limb(Vector3.ZERO, Vector3.UP * 0.02, 0.05, 0.05, GOLD, true, 12)
		soft.ball(Vector3.UP * 0.021, Vector3(0.03, 0.004, 0.03), GOLD.lightened(0.2), Basis.IDENTITY, 6)
		_coin_mesh = soft.commit()
	return _coin_mesh


## When something sells to a passer-by, they walk up, wave, pay and go. Somebody who is here anyway
## stands in front of it already (StandBuyers), so it's only the coin.
static func _visit(base: Base, p: Base.Piece) -> void:
	var sale: Array = p.data.get("sale", [])
	var first := not p.parts.has("sale_at")
	if first:
		p.parts["sale_at"] = float(sale[0]) if sale.size() >= 4 else -1.0
	if sale.size() < 4 or is_equal_approx(float(p.parts.sale_at), float(sale[0])):
		return
	p.parts["sale_at"] = float(sale[0])
	if Net.dedicated or Clock.now - float(sale[0]) > 6.0 or base.world == null or base.world.me == null:
		return
	var who := str(sale[3])
	if not NeighbourPeople.PEOPLE.has(who):
		Sfx.play_at("coin", p.pos + TIN_AT.rotated(Vector3.UP, p.yaw), -10.0, 1.15, 14.0)
		return
	if base.world.me.eye().distance_squared_to(p.pos) > 40.0 * 40.0 or is_instance_valid(p.parts.get("buyer")):
		return
	var buyer := Critter.new()
	buyer.look = NeighbourPeople.outfit(who)
	buyer.scale = Vector3.ONE * 0.8
	p.node.add_child(buyer)
	p.parts["buyer"] = buyer
	var from := WALK_FROM * Vector3(-1.0 if who.hash() % 2 else 1.0, 1.0, 1.0)
	buyer.position = from
	buyer.rotation.y = atan2(from.x - STAND_AT.x, from.z - STAND_AT.z)
	buyer.pace = 3.4
	var t := buyer.create_tween()
	t.tween_property(buyer, "position", STAND_AT, 1.5)
	t.tween_callback(func() -> void:
		buyer.pace = 0.0
		buyer.rotation.y = PI
		buyer.wave = Vector2(0.55, 0.25))
	t.tween_interval(0.7)
	t.tween_callback(func() -> void:
		buyer.wave = Vector2.ZERO
		Sfx.play_at("coin", p.pos + TIN_AT, -10.0, 1.15, 14.0))
	t.tween_interval(0.6)
	t.tween_callback(func() -> void:
		buyer.pace = 3.4
		buyer.rotation.y = atan2(STAND_AT.x - from.x, STAND_AT.z - from.z))
	t.tween_property(buyer, "position", from, 1.5)
	t.tween_callback(buyer.queue_free)
