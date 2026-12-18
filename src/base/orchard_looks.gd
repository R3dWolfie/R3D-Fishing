class_name OrchardLooks
## Fruit trees in every season, the fruit itself, and fruit tumbling down when shaken.
## Each tree is one shared mesh per kind, stage, season and fruit count, so a whole
## orchard costs a handful of meshes. It sways in the wind on the GPU.

const BARK := Color("8c6146")
const BARK_LIGHT := Color("a87a55")
const TWIGS := Color("9b7b66")
const SNOW := Color("f4f8ff")
const LEAVES := {
	"tree_apple": [Color("8cc45a"), Color("5f9e4a"), Color("e0a23c"), Color("5f9e4a")],
	"tree_cherry": [Color("93c766"), Color("5b9a55"), Color("d6643f"), Color("5b9a55")],
	"tree_lemon": [Color("4f9a52"), Color("3f8a4a"), Color("468e4c"), Color("3d7f4b")],
}
const BLOOM := {"tree_apple": [Color("fff8f4"), Color("f8d6dc")], "tree_cherry": [Color("f7b5c9"), Color("fbd8e3")], "tree_lemon": [Color("fffbea"), Color("f5ecc2")]}
const FRUIT_COLOR := {"apple": Color("e0473c"), "cherry": Color("b3223a"), "lemon": Color("f6d34a")}
const SIZES := [1.0, 0.42, 0.7, 1.0]
const RANGE := 150.0
## The crown, from the foot of the trunk.
const CROWN_AT := Vector3(0, 1.75, 0)
const CROWN := Vector3(0.98, 0.8, 0.98)

static var _meshes := {}
static var _sway: ShaderMaterial


static func material() -> ShaderMaterial:
	if _sway == null:
		_sway = Scenery.material(0.016)
		_sway.set_shader_parameter("wind_anchor", 0.7)
	return _sway


## `stage` 0 is the sapling. Young trees share the leafy crown without fruit.
static func mesh(kind: String, stage: int, season: int, fruit: int) -> ArrayMesh:
	var young := stage < 3
	var shape := "sapling" if stage == 0 else ("young" if young else "grown")
	var key := "%s/%s/%d/%d" % [kind, shape, 0 if stage == 0 else season, 0 if young else fruit]
	if not _meshes.has(key):
		var k := MeshKit.new()
		if stage == 0:
			sapling(k, kind)
		else:
			_tree(k, kind, season, 0 if young else fruit, not young)
		_meshes[key] = k.commit()
	return _meshes[key]


## Pieces.plain and the pack icon: the sapling.
static func build(k: MeshKit, kind: String) -> bool:
	if not Orchard.is_tree(kind):
		return false
	sapling(k, kind)
	return true


static func sapling(k: MeshKit, kind: String) -> void:
	var leaf: Color = LEAVES[kind][1].lightened(0.08)
	k.blob(Vector3(0, 0.04, 0), Vector3(0.27, 0.09, 0.23), Color("79563e"), 4, 8)
	var top := Vector3(0.02, 0.52, 0)
	k.rod(Vector3(0, 0.06, 0), top, 0.032, 0.018, 6, BARK_LIGHT)
	# A little stake keeps it straight while it finds its feet.
	k.rod(Vector3(-0.09, 0.0, 0.03), Vector3(-0.08, 0.46, 0.02), 0.016, 0.014, 5, Color("c9a06c"))
	k.rod(Vector3(-0.085, 0.3, 0.025), Vector3(0.012, 0.31, 0.005), 0.012, 0.012, 4, Color("e7ce9a"))
	var soft := Soft.new()
	for i in 5:
		var a := i * 2.4
		var at := top.lerp(Vector3(0, 0.2, 0), float(i) / 5.0 * 0.6)
		var out := Vector3(cos(a), 0.35, sin(a)).normalized()
		soft.ball(at + out * 0.08, Vector3(0.05, 0.016, 0.09), leaf.lightened(0.05 * (i % 2)), Basis.looking_at(out, Vector3.UP), 5)
	var bud: Color = BLOOM[kind][0] if kind != "tree_lemon" else Color("f6d34a")
	soft.ball(top + Vector3(0, 0.03, 0), Vector3.ONE * 0.04, bud, Basis.IDENTITY, 6)
	GardenLooks._merge(k, soft)


static func _tree(k: MeshKit, kind: String, season: int, fruit: int, grown: bool) -> void:
	var bare := season == Seasons.WINTER and kind != "tree_lemon"
	var soft := Soft.new()
	_trunk(k, soft, kind)
	if bare:
		_bare(k, soft)
	else:
		_crown(soft, kind, season)
	if grown and season == Seasons.SPRING:
		_blossom(soft, kind)
	if season == Seasons.WINTER:
		_snow(soft, bare)
	for i in fruit:
		fruit_model(soft, Orchard.FRUIT[kind], spot(i), 1.0)
	# Petals and snow settle round the foot.
	if grown and season == Seasons.SPRING:
		for i in 9:
			var a := i * 2.4
			var r := 0.5 + 0.12 * (i % 3)
			soft.ball(Vector3(cos(a) * r, 0.015, sin(a) * r), Vector3(0.05, 0.008, 0.04), BLOOM[kind][i % 2], Basis(Vector3.UP, a), 4)
	elif season == Seasons.WINTER:
		for i in 7:
			var a := i * TAU / 7.0
			soft.ball(Vector3(cos(a) * 0.42, 0.01, sin(a) * 0.42), Vector3(0.22, 0.035, 0.16), SNOW, Basis(Vector3.UP, -a), 5)
	GardenLooks._merge(k, soft)


## A short, chubby trunk that flares at the foot, and three boughs into the crown.
static func _trunk(k: MeshKit, soft: Soft, kind: String) -> void:
	var lean := 0.06 if kind == "tree_cherry" else (-0.04 if kind == "tree_apple" else 0.0)
	var fork := Vector3(lean, 1.02 if kind != "tree_lemon" else 0.86, 0)
	soft.limb(Vector3(0, 0.0, 0), fork, 0.19, 0.12, BARK, true, 10)
	soft.ball(Vector3(0, 0.06, 0), Vector3(0.3, 0.1, 0.28), BARK.darkened(0.08), Basis.IDENTITY, 6)
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		var tip := fork + Vector3(cos(a) * 0.42, 0.55, sin(a) * 0.42)
		soft.limb(fork, tip, 0.1, 0.06, BARK_LIGHT if i == 1 else BARK, true, 8)


static func _crown(soft: Soft, kind: String, season: int) -> void:
	var c: Color = LEAVES[kind][season]
	var lemon := kind == "tree_lemon"
	soft.ball(CROWN_AT, CROWN, c, Basis.IDENTITY, 10)
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		var lift := 0.12 * (i % 2) - 0.12
		var at := CROWN_AT + Vector3(cos(a) * 0.62, lift, sin(a) * 0.62)
		var tint := c.lightened(0.07) if i % 2 else c.darkened(0.04)
		if season == Seasons.AUTUMN and not lemon:
			tint = c.lerp(Color("e8763a") if i % 3 == 0 else Color("f1c447"), 0.35 * float(i % 3))
		soft.ball(at, Vector3(0.52, 0.46, 0.52), tint, Basis.IDENTITY, 8)
	soft.ball(CROWN_AT + Vector3(0.05, 0.52, -0.04), Vector3(0.55, 0.38, 0.55), c.lightened(0.12), Basis.IDENTITY, 8)
	if lemon:
		# Glossy leaves catch the light.
		for i in 7:
			var dir := Vector3(cos(i * 2.4), 0.5 - 0.15 * (i % 3), sin(i * 2.4)).normalized()
			soft.ball(CROWN_AT + dir * CROWN * 0.98, Vector3(0.12, 0.05, 0.2), c.lightened(0.25), Basis.looking_at(dir, Vector3.UP), 5)


## Big soft puffs of blossom over a fresh green crown.
static func _blossom(soft: Soft, kind: String) -> void:
	var two: Array = BLOOM[kind]
	for i in 46:
		var a := i * 2.399
		var y := 0.92 - 1.55 * float(i) / 46.0
		var dir := Vector3(cos(a) * sqrt(1.0 - y * y * 0.6), y, sin(a) * sqrt(1.0 - y * y * 0.6)).normalized()
		var at := CROWN_AT + dir * CROWN * 1.06
		var r := 0.17 + 0.06 * float(i % 3)
		soft.ball(at, Vector3(r, r * 0.85, r), two[i % 2] if i % 4 else two[0].lerp(two[1], 0.5), Basis.IDENTITY, 6)
		if i % 3 == 0:
			soft.ball(at + dir * r * 0.7, Vector3.ONE * r * 0.35, Color("f7d77a") if kind != "tree_cherry" else Color("f08aa8"), Basis.IDENTITY, 4)


## Winter apple and cherry trees: bare twigs reaching up.
static func _bare(_k: MeshKit, soft: Soft) -> void:
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		var from := CROWN_AT + Vector3(cos(a) * 0.3, -0.3 + 0.12 * (i % 2), sin(a) * 0.3)
		var to := from + Vector3(cos(a) * 0.42, 0.42 + 0.1 * (i % 2), sin(a) * 0.42)
		soft.limb(Vector3(0, CROWN_AT.y - 0.6, 0), from, 0.085, 0.07, BARK, true, 8)
		soft.limb(from, to, 0.07, 0.045, BARK_LIGHT, true, 8)
		var twig := to.lerp(from, 0.35) + Vector3(cos(a + 1.3) * 0.2, 0.16, sin(a + 1.3) * 0.2)
		soft.limb(to.lerp(from, 0.35), twig, 0.04, 0.028, BARK_LIGHT, true, 6)
		soft.ball(to, Vector3.ONE * 0.05, BARK_LIGHT.lightened(0.1), Basis.IDENTITY, 5)
	# Fine twigs make a soft round outline, the way a sleeping tree looks from afar.
	for i in 34:
		var a := i * 2.399
		var y := 0.7 - 1.25 * float(i) / 34.0
		var dir := Vector3(cos(a), y, sin(a)).normalized()
		var r := 0.07 + 0.03 * float(i % 3)
		soft.ball(CROWN_AT + dir * CROWN * 0.86, Vector3(r, r * 0.8, r), TWIGS.lightened(0.06 * float(i % 2)), Basis.IDENTITY, 4)


static func _snow(soft: Soft, bare: bool) -> void:
	if bare:
		for i in 34:
			var a := i * 2.399
			var y := 0.7 - 1.25 * float(i) / 34.0
			var dir := Vector3(cos(a), y, sin(a)).normalized()
			if y > -0.05:
				soft.ball(CROWN_AT + dir * CROWN * 0.86 + Vector3.UP * 0.06, Vector3(0.1, 0.045, 0.1), SNOW, Basis.IDENTITY, 5)
		for i in 6:
			var a := i * TAU / 6.0 + 0.3
			var from := CROWN_AT + Vector3(cos(a) * 0.3, -0.3 + 0.12 * (i % 2), sin(a) * 0.3)
			var to := from + Vector3(cos(a) * 0.42, 0.42 + 0.1 * (i % 2), sin(a) * 0.42)
			soft.ball(from.lerp(to, 0.45) + Vector3.UP * 0.06, Vector3(0.1, 0.045, 0.1), SNOW, Basis.IDENTITY, 6)
			soft.ball(to + Vector3.UP * 0.05, Vector3(0.07, 0.04, 0.07), SNOW, Basis.IDENTITY, 5)
		soft.ball(Vector3(0, CROWN_AT.y - 0.58, 0), Vector3(0.15, 0.05, 0.15), SNOW, Basis.IDENTITY, 5)
		return
	soft.ball(CROWN_AT + Vector3(0.05, 0.76, -0.04), Vector3(0.5, 0.14, 0.5), SNOW, Basis.IDENTITY, 7)
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		soft.ball(CROWN_AT + Vector3(cos(a) * 0.6, 0.38 + 0.12 * (i % 2) - 0.12, sin(a) * 0.6), Vector3(0.3, 0.09, 0.3), SNOW, Basis.IDENTITY, 6)


## Where fruit hangs, round the lower and outer crown. The same spots every time.
static func spot(i: int) -> Vector3:
	var a := i * 2.399 + 0.7
	var y := -0.5 + 0.11 * float(i % 5)
	var dir := Vector3(cos(a), y, sin(a)).normalized()
	return CROWN_AT + dir * CROWN * 1.08


## One fruit, about `size` times its usual size, hanging at `at`.
static func fruit_model(soft: Soft, id: String, at: Vector3, size: float) -> void:
	var c: Color = FRUIT_COLOR[id]
	match id:
		"apple":
			soft.ball(at, Vector3(0.14, 0.13, 0.14) * size, c, Basis.IDENTITY, 7)
			soft.ball(at + Vector3(-0.045, 0.045, 0.07) * size, Vector3(0.04, 0.032, 0.025) * size, c.lightened(0.35), Basis.IDENTITY, 4)
			soft.limb(at + Vector3(0, 0.11, 0) * size, at + Vector3(0.01, 0.19, 0) * size, 0.015 * size, 0.011 * size, BARK, true, 5)
			soft.ball(at + Vector3(0.05, 0.17, 0) * size, Vector3(0.06, 0.016, 0.032) * size, Color("6fae4f"), Basis(Vector3.BACK, 0.4), 4)
		"cherry":
			for side: float in [-1.0, 1.0]:
				var berry := at + Vector3(side * 0.06, -0.03, 0.012 * side) * size
				soft.ball(berry, Vector3.ONE * 0.075 * size, c.lightened(0.04 if side > 0 else 0.0), Basis.IDENTITY, 6)
				soft.ball(berry + Vector3(-0.02, 0.028, 0.05) * size, Vector3.ONE * 0.02 * size, c.lightened(0.45), Basis.IDENTITY, 3)
				soft.limb(berry + Vector3(0, 0.06, 0) * size, at + Vector3(0, 0.17, 0) * size, 0.01 * size, 0.008 * size, Color("6a8a3f"), true, 4)
		"lemon":
			soft.ball(at, Vector3(0.1, 0.1, 0.14) * size, c, Basis(Vector3.UP, 0.6), 7)
			soft.ball(at + Vector3(0.055, 0, 0.087) * size, Vector3.ONE * 0.033 * size, c.darkened(0.08), Basis.IDENTITY, 4)
			soft.ball(at + Vector3(-0.03, 0.055, 0.0) * size, Vector3(0.04, 0.026, 0.04) * size, c.lightened(0.3), Basis.IDENTITY, 4)


## Pack and hand.
static func item(k: MeshKit, id: String) -> bool:
	if not FRUIT_COLOR.has(id):
		return false
	var soft := Soft.new()
	match id:
		"apple":
			fruit_model(soft, "apple", Vector3(0, -0.06, 0), 3.6)
		"cherry":
			fruit_model(soft, "cherry", Vector3(-0.12, -0.1, 0.02), 3.2)
			fruit_model(soft, "cherry", Vector3(0.16, -0.04, -0.06), 2.8)
		"lemon":
			fruit_model(soft, "lemon", Vector3(0, -0.04, 0), 3.8)
	GardenLooks._merge(k, soft)
	return true


# ------------------------------------------------------------------ in the world

static func dress(base: Base, p: Base.Piece) -> void:
	var stage := Trees.stage(p)
	var season := int(p.data.get("season", Orchard.season_at(Clock.now)))
	var fruit := Orchard.fruit_on(p)
	var look := [stage, season, fruit]
	var tree: MeshInstance3D = p.parts.get("tree")
	var before: Array = p.parts.get("look", [])
	if tree == null:
		tree = base._mesh(p.node, null)
		Settings.draw_until(tree, RANGE)
		tree.extra_cull_margin = 2.5
		p.parts["tree"] = tree
	if look != before:
		p.parts["look"] = look
		tree.mesh = mesh(p.kind, stage, season, fruit)
		tree.material_override = Scenery.moving(Scenery.Motion.STEM, 0.1) if stage == 0 else material()
		base._wind_mesh(p, tree)
		var rest := Vector3.ONE * float(SIZES[stage])
		var grow: Tween = p.parts.get("stretch")
		if grow != null:
			grow.kill()
		if not before.is_empty() and stage > int(before[0]):
			tree.scale = rest * Vector3(1.0, 0.82, 1.0)
			p.parts["stretch"] = tree.create_tween()
			p.parts.stretch.tween_property(tree, "scale", rest, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		else:
			tree.scale = rest
		if before.is_empty() or stage != int(before[0]):
			_collide(p, stage)
	_shaken(base, p, before)


## The trunk stops players once it is a real tree. Looking at the crown finds it too.
static func _collide(p: Base.Piece, stage: int) -> void:
	var body: StaticBody3D = p.parts.body
	for old in body.get_children():
		old.queue_free()
	var pick: Area3D = p.parts.get("pick")
	if pick != null:
		pick.queue_free()
	pick = Area3D.new()
	pick.set_meta("piece", p.id)
	pick.collision_layer = Trees.PICK_LAYER
	pick.collision_mask = 0
	pick.monitoring = false
	pick.monitorable = false
	var size: float = SIZES[stage]
	var shape := CollisionShape3D.new()
	if stage == 0:
		var box := BoxShape3D.new()
		box.size = Vector3(0.4, 0.6, 0.4)
		shape.shape = box
		shape.position = Vector3.UP * 0.3
	else:
		var ball := SphereShape3D.new()
		ball.radius = CROWN.x * size
		shape.shape = ball
		shape.position = CROWN_AT * size
	pick.add_child(shape)
	p.node.add_child(pick)
	p.parts["pick"] = pick
	if stage >= 2:
		var trunk := CollisionShape3D.new()
		var post := CylinderShape3D.new()
		post.radius = 0.17 * size
		post.height = 1.2 * size
		trunk.shape = post
		trunk.position = Vector3.UP * 0.6 * size
		body.add_child(trunk)


## The fruit that was on the tree tumbles down, rolls a little and hops to whoever shook it.
static func _shaken(base: Base, p: Base.Piece, before: Array) -> void:
	var shook: Array = p.data.get("shaken", [])
	if shook.size() < 3 or is_equal_approx(float(p.parts.get("shaken_at", -1.0)), float(shook[0])):
		return
	p.parts["shaken_at"] = float(shook[0])
	var tree: MeshInstance3D = p.parts.get("tree")
	if before.is_empty() or Clock.now - float(shook[0]) > 4.0 or tree == null or base.world == null or base.world.me == null:
		return
	if base.world.me.eye().distance_squared_to(p.pos) > 45.0 * 45.0:
		return
	Sfx.play_at("brush", p.pos + Vector3.UP * 1.6, -4.0, 0.7, 25.0)
	var wobble := tree.create_tween()
	for i in 4:
		wobble.tween_property(tree, "rotation:z", 0.05 * (1.0 - i * 0.25) * (1.0 if i % 2 == 0 else -1.0), 0.09)
	wobble.tween_property(tree, "rotation:z", 0.0, 0.1)
	var who: Player = base.world.players.get(int(shook[2]))
	var id: String = Orchard.FRUIT[p.kind]
	var n := mini(int(shook[1]), 10)
	var one := item_mesh(id)
	for i in n:
		var drop := MeshInstance3D.new()
		drop.mesh = one
		drop.material_override = base._wood
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.node.add_child(drop)
		var from := spot(i)
		drop.position = from
		var away := Vector3(from.x, 0, from.z).normalized().rotated(Vector3.UP, 0.4 * (i % 3) - 0.4)
		var rest := away * (1.0 + 0.25 * (i % 3)) + Vector3.UP * 0.07
		var t := drop.create_tween()
		t.tween_interval(0.05 * i)
		t.tween_property(drop, "position:y", 0.07, 0.42 + 0.03 * i).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(drop, "position:x", from.x * 0.7, 0.4)
		t.parallel().tween_property(drop, "position:z", from.z * 0.7, 0.4)
		t.tween_property(drop, "position", rest, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(drop, "rotation", Vector3(away.z, 0, -away.x) * 4.0, 0.45)
		t.tween_interval(0.35)
		if who != null and is_instance_valid(who):
			var to := p.node.to_local(who.global_position + Vector3.UP * 0.9)
			t.tween_property(drop, "position", to, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			t.parallel().tween_property(drop, "scale", Vector3.ONE * 0.3, 0.3)
		else:
			t.tween_property(drop, "scale", Vector3.ONE * 0.05, 0.3)
		t.tween_callback(drop.queue_free)
	Sfx.play_at("plop", p.pos + Vector3.UP * 0.3, -6.0, 1.2, 20.0)


## A fruit at its real size, for tumbling.
static func item_mesh(id: String) -> ArrayMesh:
	var key := "loose/" + id
	if not _meshes.has(key):
		var soft := Soft.new()
		fruit_model(soft, id, Vector3.ZERO, 1.2)
		_meshes[key] = soft.commit()
	return _meshes[key]
