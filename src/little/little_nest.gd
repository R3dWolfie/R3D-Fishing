class_name LittleNest
extends RefCounted
## What their nests look like: a basket with a blanket for the small ones, and a raft that gets a
## cushion, then a ring of warm stones, then a harbour with lanterns. A bowl for each of them.

const WIDE := [1.75, 1.95, 2.55, 3.9]            # from the raft's middle to where the water is free
const WICKER := Color("c99a5e")
const WICKER_DARK := Color("a87743")
const BLANKET := Color("8fb8c9")
const QUILT := Color("e9ad92")
const LINEN := Color("fbf0dc")
const LOG := Color("b98a5c")
const ROPE := Color("e6d6ae")
const STONE := Color("7a5a5e")
const FLOAT := Color("e98b6d")
const EMBER := Color("ffb066")
const CUSHION := Color("5fa3a0")
const PILLOWS := [[Color("fbf0dc"), Color("e98b6d")], [Color("e98b6d"), Color("fbf0dc")], [Color("f2c46f"), Color("fbf0dc")]]
const FLOATS := 0.15                             # how high the middle of its logs is
const BOWLS := {"bold": Color("ef7f3e"), "curious": Color("a64a2c"), "sleepy": Color("f4c98d")}

static var _bowl_meshes := {}
static var _crumb: SphereMesh


# ------------------------------------------------------------------ places in them

## Where each one's bowl stands: in front of the basket, on the edge of the raft.
static func bowl_at(p: Base.Piece, n: int) -> Vector3:
	return p.pos + _bowl_place(p.kind, n).rotated(Vector3.UP, p.yaw)


static func _bowl_place(kind: String, n: int) -> Vector3:
	if kind == LittleCare.BASKET:
		return Vector3([-0.40, 0.0, 0.40][n], 0.0, [0.60, 0.70, 0.60][n])
	var a := n * TAU / 3.0 + 0.5
	return Vector3(sin(a) * 1.28, FLOATS + 0.17, cos(a) * 1.28)


## Curled up in the basket, one beside the other.
static func nap_at(p: Base.Piece, n: int) -> Vector3:
	var a := n * TAU / 3.0 + 0.9
	return p.pos + Vector3(sin(a) * 0.20, 0.13 + 0.03 * n, cos(a) * 0.20).rotated(Vector3.UP, p.yaw)


## At the foot end of a bed, over the quilt.
static func on_bed(bed: Base.Piece, n: int) -> Vector3:
	var size: Vector3 = Pieces.LIST[bed.kind].size
	return bed.pos + Vector3(size.x * [0.17, -0.24, 0.02][n % 3], Bedding.TOP + 0.015, size.z * [0.36, 0.33, 0.20][n % 3]).rotated(Vector3.UP, bed.yaw)


# ------------------------------------------------------------------ building it

static func build(k: MeshKit, kind: String) -> bool:
	if kind == LittleCare.BASKET:
		_basket(k)
	elif kind == LittleCare.RAFT:
		_raft(k)
	else:
		return false
	k.soften()
	return true


static func _basket(k: MeshKit) -> void:
	k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.05, 0), 0.50, 0.53, 24, WICKER_DARK)
	# Row on row of wicker, a little wider each time.
	for i in 5:
		k.hoop(Vector3(0, 0.055 + i * 0.048, 0), 0.515 + 0.012 * i, 0.036, WICKER if i % 2 else WICKER_DARK.lightened(0.08), Basis.IDENTITY, 30, 8)
	for i in 15:
		var a := TAU * i / 15.0
		var out := Vector3(sin(a), 0, cos(a))
		k.rod(out * 0.535 + Vector3.UP * 0.03, out * 0.585 + Vector3.UP * 0.27, 0.024, 0.024, 6, WICKER.lightened(0.10))
	k.hoop(Vector3(0, 0.292, 0), 0.578, 0.047, WICKER.lightened(0.06), Basis.IDENTITY, 30, 8)
	# A quilted cushion, and a blanket over the rim on one side.
	k.blob(Vector3(0, 0.060, 0), Vector3(0.52, 0.055, 0.52), QUILT.darkened(0.12), 6, 20)
	for i in 10:
		var a := TAU * i / 10.0
		_puff(k, Vector3(sin(a) * 0.25, 0.095, cos(a) * 0.25), Vector3(0.082, 0.052, 0.25), a, LINEN if i % 2 else QUILT)
	k.blob(Vector3(0, 0.135, 0), Vector3(0.045, 0.02, 0.045), PILLOWS[1][0], 4, 10)
	for i in 5:
		var a := -2.5 + i * 0.21
		var out := Vector3(sin(a), 0, cos(a))
		k.blob(out * 0.56 + Vector3.UP * 0.30, Vector3(0.105, 0.052, 0.105), BLANKET.lightened(0.05 * (i % 2)), 5, 9)
		k.blob(out * 0.625 + Vector3.UP * 0.235, Vector3(0.09, 0.075, 0.09), BLANKET.lightened(0.05 * (i % 2)), 5, 9)


## A blob that's turned round.
static func _puff(k: MeshKit, at: Vector3, radii: Vector3, yaw: float, c: Color) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var on := func(ring: int, side: int) -> Vector3:
		var t := PI * ring / 6.0
		var a := TAU * side / 12.0
		return at + turn * (Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a)) * radii)
	for ring in 6:
		for side in 12:
			k.quad_out(on.call(ring, side), on.call(ring, side + 1), on.call(ring + 1, side + 1), on.call(ring + 1, side), c, at)


static func _raft(k: MeshKit) -> void:
	# Logs side by side, each one cut to make it round. They float high, or it's all foam.
	for i in 9:
		var x := (i - 4) * 0.355
		var half := sqrt(maxf(1.68 * 1.68 - x * x, 0.2))
		var c := LOG.lightened(0.05 * (i % 3)).darkened(0.04 * (i % 2))
		k.rod(Vector3(x, FLOATS, -half), Vector3(x, FLOATS, half), 0.185, 0.185, 10, c)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(x, FLOATS, half * s), Vector3(0.178, 0.178, 0.07), Color("e7c793"), 5, 10)
	for z: float in [-0.86, 0.86]:
		for i in 9:
			var x := (i - 4) * 0.355
			k.hoop(Vector3(x, FLOATS, z), 0.190, 0.026, ROPE, Basis(Vector3.RIGHT, PI * 0.5), 12, 6)


## A square pillow, thin at the seam and with ears at the corners.
static func _pillow(k: MeshKit, at: Vector3, half: Vector3, turn: Basis, c: Color, trim: Color) -> void:
	const N := 10
	var on := func(i: int, j: int, side: float) -> Vector3:
		var u := i * 2.0 / N - 1.0
		var v := j * 2.0 / N - 1.0
		var fat := sqrt(maxf((1.0 - pow(u, 4.0)) * (1.0 - pow(v, 4.0)), 0.0))
		return at + turn * Vector3(half.x * u * (1.0 - 0.10 * (1.0 - v * v)), half.y * fat * side, half.z * v * (1.0 - 0.10 * (1.0 - u * u)))
	for i in N:
		for j in N:
			var stripe := trim if j in [2, 7] else c
			for side: float in [-1.0, 1.0]:
				k.quad_out(on.call(i, j, side), on.call(i + 1, j, side), on.call(i + 1, j + 1, side), on.call(i, j + 1, side), stripe, at)
	for i in N:
		for edge: Array in [[i, 0, i + 1, 0], [i, N, i + 1, N], [0, i, 0, i + 1], [N, i, N, i + 1]]:
			k.rod(on.call(edge[0], edge[1], 0.0), on.call(edge[2], edge[3], 0.0), 0.020, 0.020, 5, trim)


## What it got since: a cushion, warm stones, a harbour.
static func _stage(k: MeshKit, stage: int) -> void:
	if stage < 1:
		return
	# One big quilted cushion, and three pillows.
	var deck := FLOATS + 0.17
	k.blob(Vector3(0, deck + 0.09, 0), Vector3(0.98, 0.15, 0.98), CUSHION.darkened(0.10), 8, 26)
	for i in 12:
		var a := TAU * i / 12.0
		_puff(k, Vector3(sin(a) * 0.52, deck + 0.17, cos(a) * 0.52), Vector3(0.150, 0.115, 0.50), a, CUSHION if i % 2 else CUSHION.lightened(0.16))
	k.hoop(Vector3(0, deck + 0.10, 0), 0.985, 0.030, LINEN, Basis.IDENTITY, 36, 7)
	k.blob(Vector3(0, deck + 0.265, 0), Vector3(0.105, 0.040, 0.105), LINEN, 5, 12)
	for i in 3:
		var a := i * TAU / 3.0 + 1.55
		var out := Vector3(sin(a), 0, cos(a))
		var big := 1.0 if stage >= 2 or i == 0 else 0.0
		if big > 0.0:
			_pillow(k, out * 0.80 + Vector3.UP * (deck + 0.36), Vector3(0.36, 0.13, 0.27), Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.55), PILLOWS[i][0], PILLOWS[i][1])
	if stage < 2:
		return
	# Warm stones all round, on a ring of rope. The same ones that lie in the deep.
	k.hoop(Vector3(0, 0.09, 0), 2.14, 0.105, ROPE.darkened(0.08), Basis.IDENTITY, 44, 8)
	for i in 14:
		var a := TAU * (i + 0.5) / 14.0
		var big := 0.255 * (1.0 + 0.13 * sin(i * 2.4))
		var at := Vector3(sin(a) * 2.14, 0.22, cos(a) * 2.14)
		var lie := Basis(Vector3.UP, i * 1.7) * Basis(Vector3.BACK, 0.12)
		k.blob(at, Vector3(big, big * 0.72, big), STONE, 8, 14)
		k.hoop(at - Vector3.UP * big * 0.08, big * 0.965, big * 0.10, MeshKit.glow(Color("ff9440"), 0.6), lie, 18, 6)
		k.blob(at + Vector3.UP * big * 0.30, Vector3(big * 0.80, big * 0.46, big * 0.80), STONE.lightened(0.16), 7, 14)
	if stage < 3:
		return
	# Two arms of a little harbour, with posts, ropes and lanterns.
	for s: float in [0.0, PI]:
		for i in 11:
			var a := s - 1.02 + i * 0.204
			var out := Vector3(sin(a), 0, cos(a))
			var across := Vector3(out.z, 0, -out.x)
			k.rod(out * 3.28 - across * 0.02 + Vector3.UP * 0.12, out * 3.28 + across * 0.02 + Vector3.UP * 0.12, 0.13, 0.13, 6, LOG)
			k.rod(out * 2.88 + Vector3.UP * 0.20, out * 3.66 + Vector3.UP * 0.20, 0.215, 0.235, 8, LOG.lightened(0.06 * (i % 3)))
		for i in 5:
			var a := s - 1.02 + i * 0.51
			var foot := Vector3(sin(a), 0, cos(a)) * 3.78
			# Each post stands in a fat cork float, and a round stone on a rope keeps it upright.
			k.rod(foot + Vector3.DOWN * 0.05, foot + Vector3.UP * 0.74, 0.115, 0.10, 9, LOG.darkened(0.18))
			k.blob(foot + Vector3.UP * 0.12, Vector3(0.36, 0.23, 0.36), FLOAT, 8, 16)
			k.hoop(foot + Vector3.UP * 0.15, 0.352, 0.034, LINEN, Basis.IDENTITY, 20, 6)
			var hang := foot + Vector3.DOWN * 0.08
			for j in 6:
				var sway := Vector3(0.05 * sin(i * 2.1 + j), 0, 0.05 * cos(i * 1.3 + j))
				var to_ := foot + Vector3.DOWN * (0.45 + 0.36 * j) + sway
				k.rod(hang, to_, 0.022, 0.022, 6, ROPE.darkened(0.15))
				hang = to_
			k.blob(hang + Vector3.DOWN * 0.15, Vector3(0.23, 0.18, 0.21), STONE.darkened(0.1), 7, 12)
			k.hoop(hang + Vector3.DOWN * 0.13, 0.215, 0.026, ROPE.darkened(0.2), Basis(Vector3.UP, i) * Basis(Vector3.RIGHT, PI * 0.5), 14, 5)
			k.blob(foot + Vector3.UP * 0.76, Vector3(0.125, 0.075, 0.125), ROPE, 5, 9)
			if i < 4:
				var b := s - 1.02 + (i + 1) * 0.51
				var next := Vector3(sin(b), 0, cos(b)) * 3.78
				for j in 4:
					var from := foot.lerp(next, j / 4.0) + Vector3.UP * (0.60 - 0.30 * sin(PI * j / 4.0) * 0.7)
					var to := foot.lerp(next, (j + 1) / 4.0) + Vector3.UP * (0.60 - 0.30 * sin(PI * (j + 1) / 4.0) * 0.7)
					k.rod(from, to, 0.026, 0.026, 6, ROPE)
		for i: int in [0, 4]:
			var a := s - 1.02 + i * 0.51
			var top := Vector3(sin(a), 0, cos(a)) * 3.78
			k.rod(top + Vector3.UP * 0.7, top + Vector3.UP * 1.62, 0.06, 0.045, 8, LOG.darkened(0.12))
			k.blob(top + Vector3.UP * 1.80, Vector3(0.19, 0.22, 0.19), MeshKit.glow(Color("ffd98a"), 0.85), 8, 13)
			k.blob(top + Vector3.UP * 2.02, Vector3(0.15, 0.05, 0.15), LOG.darkened(0.2), 4, 9)
			k.blob(top + Vector3.UP * 1.59, Vector3(0.12, 0.04, 0.12), LOG.darkened(0.2), 4, 9)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, Pieces.plain(p.kind))
	if p.kind == LittleCare.BASKET:
		base._block(body, Vector3(0, 0.12, 0), Vector3(1.02, 0.24, 1.02))
	else:
		base._block(body, Vector3(0, FLOATS, 0), Vector3(2.9, 0.38, 2.3))
		base._block(body, Vector3(0, FLOATS, 0), Vector3(2.0, 0.38, 3.2))


## The bowls and what's in them, and how far the raft has come.
static func dress(p: Base.Piece, little: Little) -> void:
	if p.node == null:
		return
	if p.kind == LittleCare.RAFT and int(p.parts.get("nap_stage", 0)) != little.stage:
		p.parts["nap_stage"] = little.stage
		if is_instance_valid(p.parts.get("nap_more")):
			p.parts.nap_more.queue_free()
		var more := Node3D.new()
		p.node.add_child(more)
		p.parts["nap_more"] = more
		if little.stage > 0:
			little.world.base._mesh(more, Pieces._cached("nap_stage%d" % little.stage, func(k: MeshKit) -> void:
				_stage(k, little.stage)
				k.soften()))
		if little.stage >= 2 and not Net.dedicated:
			var warm := little.world.base._glow(more, Vector3(0, 1.0, 0), Color("ffb877"), 8.0, 0.7)
			warm.shadow_enabled = false
	for n in 3:
		var here := n < little.ones.size() and little.nest_of(little.ones[n]) == p
		var bowl: Node3D = p.parts.get("nap_bowl%d" % n)
		if not here:
			if is_instance_valid(bowl):
				bowl.queue_free()
			p.parts.erase("nap_bowl%d" % n)
			continue
		var who := little.ones[n].who
		if not is_instance_valid(bowl):
			bowl = little.world.base._mesh(p.node, _bowl(who))
			bowl.position = _bowl_place(p.kind, n)
			if p.kind == LittleCare.RAFT:
				bowl.scale = Vector3.ONE * 1.7
			p.parts["nap_bowl%d" % n] = bowl
			# On a slope each one stands on the ground it has.
			var spot := bowl_at(p, n)
			var land := little.world.terrain.height(spot.x, spot.z)
			if p.kind == LittleCare.BASKET and absf(p.pos.y - little.world.terrain.height(p.pos.x, p.pos.z)) < 0.12:
				bowl.position.y = clampf(land - p.pos.y, -0.2, 0.25)
		_fill(bowl, little.ones[n].record.meals)


static func _bowl(who: String) -> ArrayMesh:
	if not _bowl_meshes.has(who):
		var k := MeshKit.new()
		var c: Color = BOWLS[who]
		k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.055, 0), 0.105, 0.150, 18, c)
		k.hoop(Vector3(0, 0.060, 0), 0.146, 0.017, c.lightened(0.25), Basis.IDENTITY, 22, 7)
		k.rod(Vector3(0, 0.050, 0), Vector3(0, 0.0565, 0), 0.128, 0.134, 18, LINEN)
		k.soften()
		_bowl_meshes[who] = k.commit()
	return _bowl_meshes[who]


static func _fill(bowl: Node3D, meals: Array) -> void:
	for child: Node in bowl.get_children():
		child.queue_free()
	if Net.dedicated:
		return
	if _crumb == null:
		_crumb = SphereMesh.new()
		_crumb.radius = 0.5
		_crumb.height = 1.0
		_crumb.radial_segments = 12
		_crumb.rings = 7
	for i in meals.size():
		var item: String = meals[i][0]
		var on := MeshInstance3D.new()
		var a := i * TAU / 3.0 + 0.4
		if LittleCare.is_fish(item):
			on.mesh = FishMesh.get_mesh(Cookbook.fish_index(item))
			var long := maxf(on.mesh.get_aabb().size.z, 0.01)
			on.scale = Vector3.ONE * 0.19 / long
			on.rotation = Vector3(0, a, 1.3)
			on.material_override = Scenery.material()
		else:
			on.mesh = _crumb
			on.scale = Vector3(0.105, 0.075, 0.095)
			var paint := StandardMaterial3D.new()
			paint.albedo_color = LittleCare.crumbs(item)
			paint.roughness = 1.0
			on.material_override = paint
		on.position = Vector3(sin(a) * 0.05, 0.078 + 0.012 * i, cos(a) * 0.05)
		bowl.add_child(on)
