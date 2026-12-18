class_name WillowRain
extends RefCounted
## Rain and snow stop at a houseboat's roofs. Ashore a height map around the camera keeps
## the drops out of roofed rooms, but a boat moves, turns and bobs, so the rain shader gets
## the few roofed boats nearby as they are this frame: each one's own space and which of its
## cells have a roof. A drop over one of them ends at the roof. Nothing here is per drop or
## per piece, and a boat with no roof costs nothing.

const MOST := 8                    # boats the rain shader looks at, the nearest ones
const NEAR := 30.0                 # drops fall within 21 m of the camera, a boat is 8 m long
## Where drops end: just under the top of the roof, above its underside everywhere. Over a
## sloping edge they end a little early, for a frame or so.
const ROOF_TOP := WillowModel.DECK_Y + Cabin.TALL + Pieces.ROOF_RISE * Cabin.ROOF_LOOK.y - 0.02


## The roofed houseboats near `center`: [three rows each, world to the boat's space,
## padded to MOST boats; a bit for each roofed cell, row * COLS + column; how many].
static func gather(world: World, center: Vector3) -> Array:
	var near: Array = []           # [distance, ship's space as drawn, cells]
	if world != null and world.shipyard != null:
		for ship: Ship in world.shipyard.ships.values():
			if ship.cabin == null or ship.cabin.roof_cells == 0 or ship.berth == Ship.Berth.BUILDING:
				continue
			var pose := ship.get_global_transform_interpolated() if ship.is_inside_tree() else ship.global_transform
			var away := Vector2(pose.origin.x - center.x, pose.origin.z - center.z).length_squared()
			if away < NEAR * NEAR:
				near.append([away, pose * ship._body.transform, ship.cabin.roof_cells])
	if near.size() > MOST:
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		near.resize(MOST)
	var rows := PackedVector4Array()
	var roofs := PackedInt32Array()
	rows.resize(MOST * 3)
	roofs.resize(MOST)
	for n in near.size():
		var inv: Transform3D = (near[n][1] as Transform3D).affine_inverse()
		for i in 3:
			rows[n * 3 + i] = Vector4(inv.basis.x[i], inv.basis.y[i], inv.basis.z[i], inv.origin[i])
		roofs[n] = near[n][2]
	return [rows, roofs, near.size()]


## Hands them to the rain. Called each frame the rain is drawn.
static func cover(world: World, mat: ShaderMaterial, center: Vector3) -> void:
	var found := gather(world, center)
	var was: Variant = mat.get_shader_parameter("boat_count")
	if found[2] == 0 and (was == null or was == 0):
		return
	mat.set_shader_parameter("boat_rows", found[0])
	mat.set_shader_parameter("boat_roofs", found[1])
	mat.set_shader_parameter("boat_count", found[2])
	mat.set_shader_parameter("boat_grid", Vector4(-Cabin.CELL, Cabin.FRONT, Cabin.CELL, ROOF_TOP))
	mat.set_shader_parameter("boat_cells", Vector2i(Cabin.COLS, Cabin.ROWS))


## Where rain falling at this spot stops on a boat roof, -INF where none is over it.
## The same sum as roof_stop() in shaders/rain.gdshader, so tests can check it.
static func stop(found: Array, at: Vector2) -> float:
	var rows: PackedVector4Array = found[0]
	var roofs: PackedInt32Array = found[1]
	var top := -INF
	for i: int in found[2]:
		var rx := rows[i * 3]
		var ry := rows[i * 3 + 1]
		var rz := rows[i * 3 + 2]
		if absf(ry.y) < 0.2:
			continue
		# Where the drop's fall line meets the roof, in the world and in the boat's space.
		var h := (ROOF_TOP - ry.x * at.x - ry.z * at.y - ry.w) / ry.y
		var p := Vector4(at.x, h, at.y, 1.0)
		var cx := floori((rx.dot(p) + Cabin.CELL) / Cabin.CELL)
		var cz := floori((rz.dot(p) - Cabin.FRONT) / Cabin.CELL)
		if cx >= 0 and cz >= 0 and cx < Cabin.COLS and cz < Cabin.ROWS and roofs[i] >> (cz * Cabin.COLS + cx) & 1:
			top = maxf(top, h)
	return top
