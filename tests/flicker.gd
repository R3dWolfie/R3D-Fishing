extends Bot
## Two faces of one mesh in the same plane, looking the same way and coloured differently,
## flicker: the graphics card can't tell which is in front. Looks through every piece and
## the scenery. MeshKit gives boxes and rods a hair's difference, so this finds the rest.

const NEAR := 0.00004        # closer than this in depth, metres
const LIMIT := 0.06          # square metres of it nobody notices
## Undersides and hairlines between shingles, never in sight.
const HIDDEN := {"boathouse": 0.7, "keepsake_shelf": 0.45, "flower_bed": 0.16}


func _ready() -> void:
	await start()
	Net.play_solo()
	await wait(0.4)
	var bad: Array[String] = []
	var seen := 0
	for kind: String in Pieces.LIST:
		if Pieces.LIST[kind].slot == "cable":
			continue
		seen += 1
		var area := _shared(Pieces.sample(kind))
		if area > float(HIDDEN.get(kind, LIMIT)):
			bad.append("%s %.2f m2" % [kind, area])
	check(bad.is_empty() and seen > 120, "no piece flickers, of %d: %s" % [seen, bad])
	bad.clear()
	seen = 0
	for node: Node in world.scenery.get_children():
		var part := node as MeshInstance3D
		if part == null or part.mesh is not ArrayMesh or part.mesh.get_faces().size() > 24000:
			continue
		seen += 1
		var area := _shared(part.mesh)
		if area > LIMIT:
			bad.append("at %v %.2f m2" % [part.global_position.round(), area])
	check(bad.is_empty() and seen > 4, "nor the shop, the pier or the lighthouse, %d parts: %s" % [seen, bad])
	# The Coconut is a home of many meshes of its own.
	bad.clear()
	seen = 0
	var hull := Node3D.new()
	var model := CocoModel.dress(hull)
	for part: MeshInstance3D in [model.fixed, model.inner, model.top, model.rings, model.boards, model.hatch, model.cushions]:
		seen += 1
		var area := _shared(part.mesh)
		if area > LIMIT:
			bad.append("part %d %.2f m2" % [seen, area])
	hull.free()
	check(bad.is_empty(), "nor the Coconut, %d parts: %s" % [seen, bad])
	bad.clear()
	var printed := PrinterLooks.shapes()
	for title: String in printed:
		var area := _shared(printed[title])
		if area > LIMIT * 0.1:
			bad.append("%s %.3f m2" % [title, area])
	check(bad.is_empty(), "nor the shop's printers and what they print, %d shapes: %s" % [printed.size(), bad])
	finish()


func _tris(m: Mesh) -> Array:
	var out := []
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if order.is_empty():
			order = PackedInt32Array(range(v.size()))
		for i in range(0, order.size() - 2, 3):
			out.append([v[order[i]], v[order[i + 1]], v[order[i + 2]], c[order[i]] if c.size() else Color.WHITE])
	return out


## Square metres of the mesh where two colours share one plane.
func _shared(m: Mesh) -> float:
	var groups := {}
	for t: Array in _tris(m):
		var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0])
		if n.length() < 0.0004:
			continue
		n = n.normalized()
		groups.get_or_add(Vector3i((n * 40.0).round()), []).append([n, n.dot(t[0]), t])
	var area := 0.0
	for g: Array in groups.values():
		g.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
		for i in g.size():
			var a: Array = g[i][2]
			for j in range(i + 1, g.size()):
				if g[j][1] - g[i][1] > NEAR:
					break
				var b: Array = g[j][2]
				if (a[3] as Color).is_equal_approx(b[3]) or (g[i][0] as Vector3).dot(g[j][0]) < 0.9995:
					continue
				var x := (a[1] - a[0] as Vector3).normalized()
				var y := (g[i][0] as Vector3).cross(x)
				var flat := func(t: Array) -> PackedVector2Array:
					return PackedVector2Array([Vector2(x.dot(t[0]), y.dot(t[0])), Vector2(x.dot(t[1]), y.dot(t[1])), Vector2(x.dot(t[2]), y.dot(t[2]))])
				for p: PackedVector2Array in Geometry2D.intersect_polygons(flat.call(a), flat.call(b)):
					var twice := 0.0
					for k in p.size():
						twice += p[k].cross(p[(k + 1) % p.size()])
					area += absf(twice) * 0.5
	return area
