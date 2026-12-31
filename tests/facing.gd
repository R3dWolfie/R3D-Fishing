extends Newcomer
## Every shape has an outside. A triangle whose corners go round the wrong way is only drawn from
## behind, so a tube made like that looks like a flat plate. This goes through everything you can
## build or hold, and says what faces the wrong way.

const MOST := 0.03                 # of the surface. A pinched tip here and there is nothing

var bad := 0
var done := {}


func _ready() -> void:
	quiet = true
	await start()
	var n := 0
	for kind: String in Pieces.LIST:
		n += look("piece %s" % kind, Pieces.sample(kind))
	for id: String in Items.LIST:
		n += look("item %s" % id, Items.mesh_of(id))
	for i in ScoopLooks.RINGS.size():
		n += look("swim ring %d" % i, ScoopLooks.ring(i, 0.35))
	for title: String in OddThings.shapes():
		n += look(title, OddThings.shapes()[title])
	for title: String in Outings.shapes():
		n += look(title, Outings.shapes()[title])
	for title: String in ToyLooks.shapes():
		n += look(title, ToyLooks.shapes()[title])
	for title: String in GoodsLooks.shapes():
		n += look(title, GoodsLooks.shapes()[title])
	var printed := PrinterLooks.shapes()
	for title: String in printed:
		n += look(title, printed[title])
	for animal: String in Wardrobe.ANIMALS:
		n += dressed(animal, {})
	for id: String in Wardrobe.CLOTHES:
		n += dressed("cat", {Wardrobe.CLOTHES[id].slot: [id, 3]})
	for one: Array in BalloonModel.shapes():
		n += look(one[0], one[1])
	for title: String in DawnBoatModel.shapes():
		n += look(title, DawnBoatModel.shapes()[title])
	for shape: ArrayMesh in DawnView.gull() + [DawnView.small_fish(), DawnBoatModel.hat([]).mesh]:
		n += look("a gull, a small fish, a straw hat", shape)
	# Fish, corals and stones, which aren't drawn without a screen. Sea grass and kelp are
	# left out: their leaves all look up on purpose, to catch the light.
	for i in FishDB.LIST.size():
		n += look("fish %s" % FishDB.get_species(i).id, FishMesh.get_mesh(i))
	for kind: ReefModels.Kind in ReefModels.Kind.values():
		if not kind in [ReefModels.Kind.GRASS, ReefModels.Kind.KELP, ReefModels.Kind.ARCH]:
			n += look("reef %d" % kind, ReefModels.make(kind, RandomNumberGenerator.new()))
	for i in 3:
		n += look("sea stone %d" % i, ReefModels.stone(i))
	for kind: String in ["manta", "turtle", "whale"]:
		n += look(kind, Sealife.mesh_of(kind))
	# And everything that is out there on the first morning.
	Net.play_solo()
	await wait(2.0)
	for node: Node in main.find_children("*", "MeshInstance3D", true, false):
		n += seen_one(node, node.mesh)
	for node: Node in main.find_children("*", "MultiMeshInstance3D", true, false):
		if node.multimesh != null:
			n += seen_one(node, node.multimesh.mesh)
	print("%d shapes looked at" % n)
	# Plants people grow themselves: every crop in every shape, in the bed, in the paw, as a seat.
	for title: String in OwnPlantLooks.shapes():
		n += look(title, OwnPlantLooks.shapes()[title])
	# What the fish do on a line: knots, wheels, halves, stars, hats on the water.
	for kind: Array in [["knot", TrickLooks.knot()], ["dizzy stars", TrickLooks.stars()], ["puff", TrickLooks.puff()], ["hole", TrickLooks.hole()], ["left half", TrickLooks.half(-1.0)], ["right half", TrickLooks.half(1.0)], ["wheel", TrickLooks.wheel()], ["cord", TrickLooks.cord()], ["letter of a snore", TrickLooks.zed()], ["sleepy eye", LegendView._eye()]]:
		n += look("trick " + kind[0], kind[1])
	for i in LegendLooks.HATS:
		n += look("stolen hat %d" % i, LegendLooks.hat_mesh(i))
	check(n > 1500, "there was enough to look at")
	check(bad == 0, "%d face the wrong way" % bad)
	Net.leave()
	await get_tree().process_frame
	finish()


func dressed(animal: String, wear: Dictionary) -> int:
	var c := Critter.new()
	c.look = Wardrobe.of_animal(animal)
	c.look.wear = wear
	add_child(c)
	var n := 0
	for m: Node in c.find_children("*", "MeshInstance3D", true, false):
		n += look("%s %s %s" % [animal, "" if wear.is_empty() else wear.values()[0][0], m.name], m.mesh)
	c.queue_free()
	return n


func seen_one(node: GeometryInstance3D, mesh: Mesh) -> int:
	if mesh == null or done.has(mesh):
		return 0
	done[mesh] = true
	for m: Material in [node.material_override, mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null]:
		if m is ShaderMaterial and m.shader != null and (m.shader.code.contains("cull_disabled") or m.shader.code.contains("cull_front")):
			return 0
		if m is BaseMaterial3D and m.cull_mode != BaseMaterial3D.CULL_BACK:
			return 0
	return look(str(main.get_path_to(node)), mesh)


func look(title: String, mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var wrong := 0.0
	var all := 0.0
	var box := AABB()
	var cols := {}
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_NORMAL] == null:
			continue
		var norm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx := PackedInt32Array()
		if a[Mesh.ARRAY_INDEX] != null:
			idx = a[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx.resize(v.size())
			for i in v.size():
				idx[i] = i
		for t in range(0, idx.size() - 2, 3):
			var p := v[idx[t]]
			var side := (v[idx[t + 2]] - p).cross(v[idx[t + 1]] - p)      # clockwise is the front
			var area := side.length()
			all += area
			var out := norm[idx[t]] + norm[idx[t + 1]] + norm[idx[t + 2]]
			if side.dot(out) < -0.05 * area:
				if wrong == 0.0:
					box = AABB(p, Vector3.ZERO)
				box = box.expand(p).expand(v[idx[t + 1]]).expand(v[idx[t + 2]])
				wrong += area
				if a[Mesh.ARRAY_COLOR] != null:
					var c: String = (a[Mesh.ARRAY_COLOR] as PackedColorArray)[idx[t]].to_html(false)
					cols[c] = cols.get(c, 0.0) + area
	if all > 0.0 and wrong / all > MOST:
		bad += 1
		var names := cols.keys()
		names.sort_custom(func(x: String, y: String) -> bool: return cols[x] > cols[y])
		print("  BAD  %s: %.0f%% faces the wrong way, at %s size %s, %s" % [title, 100.0 * wrong / all, box.get_center().snappedf(0.01), box.size.snappedf(0.01), ", ".join(names.slice(0, 3))])
	return 1
