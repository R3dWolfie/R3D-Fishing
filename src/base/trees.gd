class_name Trees
## Trees stand on the ground and grow with the rest of the base.

## Fruit trees grow by game days instead, in orchard.gd; they're here so they plant like the rest.
const SECONDS := {"tree_palm": 480.0, "tree_pine": 600.0, "tree_apple": 0.0, "tree_cherry": 0.0, "tree_lemon": 0.0}
const SPACING := 1.6
const TRUNK_HEIGHT := 4.0
const PICK_LAYER := 4
const YOUNG := ["just planted", "half grown", "nearly grown"]
const SIZES := [1.0, 0.27, 0.6, 1.0]


static func species(kind: String) -> String:
	return kind.trim_prefix("tree_")


static func stage(p: Base.Piece) -> int:
	return Base.stage_of(p.data.get("grown", 0.0))


static func near(a: Vector3, b: Vector3, reach: float) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() < reach and absf(a.y - b.y) < 6.0


static func why_not(base: Base, pos: Vector3) -> String:
	var terrain := base.world.terrain
	if maxf(absf(pos.x), absf(pos.z)) >= Terrain.HALF or terrain.is_cut(pos.x, pos.z):
		return "Trees need soil"
	var above := pos + Vector3.UP * 0.1
	if absf(pos.y - terrain.height(pos.x, pos.z)) > 0.08 or base.is_room(Pieces.cell_of(above)) or base.in_dug(above):
		return "Trees need soil"
	if base.is_wet(pos):
		return "Too wet for a tree"
	if base.world.harvest.covers(pos, SPACING, true):
		return "Too close to another tree"
	for p: Base.Piece in base.pieces.values():
		if SECONDS.has(p.kind) and near(pos, p.pos, SPACING):
			return "Too close to another tree"
	if base.world.harvest.covers(pos, 0.6):
		return "Something is in the way"
	return _near_building(base, pos)


## Check from the trunk to the face of each nearby wall or floor.
static func _near_building(base: Base, pos: Vector3) -> String:
	var c := Pieces.cell_of(pos)
	var top := Pieces.cell_of(pos + Vector3.UP * (TRUNK_HEIGHT + 1.0)).y
	var half := Pieces.CELL * 0.5
	for y in range(c.y - 1, top + 1):
		for x in range(c.x - 1, c.x + 2):
			for z in range(c.z - 1, c.z + 2):
				for slot: int in [0, 2, 3]:
					var k := Vector4i(x, y, z, slot)
					if not base.slots.has(k):
						continue
					var at := Pieces.center(Vector3i(x, y, z)) if slot == 0 else Base._edge_mid(k)
					var dx := maxf(0.0, absf(pos.x - at.x) - (0.1 if slot == 2 else half))
					var dz := maxf(0.0, absf(pos.z - at.z) - (0.1 if slot == 3 else half))
					if slot == 0 and dx == 0.0 and dz == 0.0 and absf(pos.y - at.y) < 0.1:
						return "Trees need soil"
					var high := at.y + (0.0 if slot == 0 else Pieces.LEVEL)
					var low := at.y - (0.16 if slot == 0 else 0.0)
					var dy := maxf(0.0, maxf(pos.y - high, low - pos.y - TRUNK_HEIGHT))
					if Vector3(dx, dy, dz).length_squared() < 1.0:
						return "Too close to a wall or floor"
	return ""


static func blocks_floor(p: Base.Piece, at: Vector3) -> bool:
	var delta := (p.pos - at).abs()
	var half := Pieces.CELL * 0.5 + 0.3
	return delta.x < half and delta.z < half and at.y >= p.pos.y - Base.MAX_CUT and at.y <= p.pos.y + TRUNK_HEIGHT


static func dress(base: Base, p: Base.Piece) -> void:
	if Orchard.is_tree(p.kind):
		OrchardLooks.dress(base, p)
		return
	var next := stage(p)
	var before: int = p.parts.get("stage", -1)
	if before == next:
		return
	p.parts["stage"] = next
	var kind := species(p.kind)
	var mesh := Pieces.sample(p.kind) if next == 0 else Harvest.tree_mesh(kind, Harvest.nuts_at(p.pos) if next == 3 else 0)
	var tree: MeshInstance3D = p.parts.get("tree")
	if tree == null:
		tree = base._mesh(p.node, mesh)
		Settings.draw_until(tree, Harvest.KINDS[kind].range)
		tree.extra_cull_margin = 2.5
		p.parts["tree"] = tree
	tree.mesh = mesh
	tree.material_override = Scenery.moving(Scenery.Motion.STEM, 0.10) if next == 0 else Scenery.tree_material(kind)
	base._wind_mesh(p, tree)
	var size: float = SIZES[next]
	var rest := Vector3.ONE * size
	tree.scale = rest
	var growth: Tween = p.parts.get("stretch")
	if growth != null:
		growth.kill()
	if before >= 0 and next > before:
		tree.scale.y *= 0.82
		p.parts["stretch"] = tree.create_tween()
		p.parts.stretch.tween_property(tree, "scale", rest, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var body: StaticBody3D = p.parts.body
	for old in body.get_children():
		old.queue_free()
	var pick: Area3D = p.parts.get("pick")
	if pick != null:
		pick.queue_free()
		p.parts.erase("pick")
	if next >= 2:
		body.add_child(Harvest.tree_trunk(size))
	else:
		# The ray can find a young tree without blocking a player.
		pick = Area3D.new()
		pick.set_meta("piece", p.id)
		pick.collision_layer = PICK_LAYER
		pick.collision_mask = 0
		pick.monitoring = false
		pick.monitorable = false
		var bounds := mesh.get_aabb()
		var box := BoxShape3D.new()
		box.size = bounds.size * size
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = bounds.get_center() * size
		pick.add_child(shape)
		p.node.add_child(pick)
		p.parts["pick"] = pick
