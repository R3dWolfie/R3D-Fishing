class_name PetLooks
## Attachment points are in the model's own space so their size follows the animal.

static var _fish_fits: Dictionary = {}
static var _heart_mesh: ArrayMesh
static var _catch_mat: StandardMaterial3D


static func sea_hat(kind: String, look: RayLook) -> Transform3D:
	if look != null:
		var along := 0.28 if look.sting else 0.24
		var surface := look._point(0.0, along, 1.0, 1.0)
		return Transform3D(Basis.from_scale(Vector3.ONE * (0.093 if look.sting else 0.090)), surface)
	if kind == "turtle":
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.094), Vector3(0, 0.113, -0.472))
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.18), Vector3(0, 0.095, -0.214))


static func land_hat(otter: bool) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * (0.21 if otter else 0.195)),
		Vector3(0, 0.514, 0.285) if otter else Vector3(0, 0.729, 0.180))


static func fish_hat(species: int) -> Transform3D:
	var key := FishDB.get_species(species)
	var id: String = key.id
	if _fish_fits.has(id):
		return _fish_fits[id]
	var body := FishMesh.get_mesh(species)
	var box := body.get_aabb()
	var triangles := body.get_faces()
	var best := Vector3.ZERO
	var height := -INF
	# A narrow band behind the mouth leaves room for eyes and dorsal fins. Flat fish,
	# far wider than tall, wear it on the crown behind their eyes instead.
	var flat := box.size.x > box.size.y * 2.5
	var bands: Array = [0.38, 0.34, 0.42, 0.30] if flat else [0.16, 0.20, 0.12, 0.25, 0.09, 0.30]
	for proportion: float in bands:
		var z := box.position.z + box.size.z * proportion
		for i in range(0, triangles.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(0, box.end.y + 0.2, z),
				Vector3.DOWN, triangles[i], triangles[i + 1], triangles[i + 2])
			if hit is Vector3 and hit.y > height:
				best = hit
				height = hit.y
		if height > -INF:
			break
	# Sized for the head: a flat fish's width is its wings.
	var width := clampf(box.size.x * 0.12, 0.069, 0.11) if flat else clampf(box.size.x * 0.23, 0.069, 0.17)
	var fit := Transform3D(Basis.from_scale(Vector3.ONE * width), best)
	_fish_fits[id] = fit
	return fit


static func land_dress(actor: MeshInstance3D, p: Base.Piece, pet: Dictionary) -> void:
	var otter := p.kind == "otter_den"
	var fit := land_hat(otter)
	PetHats.put(actor, pet.get("hat", ""), fit.origin, fit.basis.x.length(), PI)
	if otter:
		prize(actor, p.data.get("pet_hunt", {}), Vector3(0.04, 0.26, 0.50), 0.38)


static func land_pose(actor: MeshInstance3D, otter: bool, mode: int, now: float, seen: Vector2) -> void:
	var cap: MeshInstance3D = actor.get_node_or_null("PetHat")
	if cap != null:
		var fit := land_hat(otter)
		var seed: Vector2i = actor.get_meta("coat")
		var pivot := Vector3(0, 0.29, 0.171) if otter else Vector3(0, 0.405, 0.137)
		var t := now + posmod(seed.x, 997) * 0.113
		var since := now - seen.x
		var reaction := posmod(int(seen.y), 3)
		var hungry := float(seen.y >= 3.0) # Same head motion as the feather and fur shader.
		var touch := (1.0 - smoothstep(0.19 + hungry * 0.25, 1.3 + hungry * 0.9, since)) if since >= 0.0 else 0.0
		var sleep := float(mode == AnimalMotion.Mode.SLEEP)
		var wet := float(mode in [AnimalMotion.Mode.SEA, AnimalMotion.Mode.POND, AnimalMotion.Mode.FLOAT, AnimalMotion.Mode.SHELL])
		var walk := float(mode == AnimalMotion.Mode.WALK)
		var shake := float(mode == AnimalMotion.Mode.SHAKE)
		var dip := 0.075 * sin(t * 2.6) + 0.12 * walk * cos(t * 8.0)
		dip += touch * (0.46 if reaction == 0 else 0.27) + shake * sin(t * 32.0) * 0.2
		var turn := -sin(t * 1.18) * (0.07 if walk > 0.0 else 0.27) * (1.0 - sleep)
		turn -= sleep * (0.98 if otter else 2.7) + 0.28 * touch * sin(since * 7.0)
		var neck := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, dip)
		var at := pivot + neck * (fit.origin - pivot)
		at.y -= sleep * (0.05 if otter else 0.105)
		if otter and mode in [AnimalMotion.Mode.FLOAT, AnimalMotion.Mode.SHELL]:
			var lowered := pivot - Vector3.UP * 0.21
			var tip := Basis(Vector3.RIGHT, 0.30)
			at = lowered + tip * (at - pivot)
			neck = tip * neck
		var tilt := sin(t * 6.1) * walk * 0.085 + sin(t * 30.0) * shake * 0.14
		var lean := Basis(Vector3.BACK, tilt)
		at = lean * at
		var bob := sin(t * 4.3) * 0.022 * wet + walk * absf(sin(t * 12.1)) * 0.030
		bob += 0.068 * sin(since * TAU) * touch * float(reaction == 2)
		at.y = (at.y + bob) * (1.0 - sleep * 0.30) * (1.0 + sin(t * 2.25) * (0.014 + sleep * 0.016))
		cap.transform = Transform3D(lean * neck * Basis(Vector3.UP, PI) * fit.basis, at)
	var held: MeshInstance3D = actor.get_node_or_null("HuntPrize")
	if held != null:
		held.visible = now >= float(held.get_meta("show_at", INF))


static func prize(parent: Node3D, job: Dictionary, at: Vector3, size: float, delay := 0.0) -> void:
	var found: MeshInstance3D = parent.get_node_or_null("HuntPrize")
	var gift: Dictionary = job.get("gift", {})
	var fish: Array = gift.get("fish", [])
	var items: Dictionary = gift.get("items", {})
	if fish.is_empty() and items.is_empty():
		if found != null:
			parent.remove_child(found)
			found.queue_free()
		return
	if found == null:
		found = MeshInstance3D.new()
		found.name = "HuntPrize"
		found.material_override = Scenery.material()
		parent.add_child(found)
	var key: String = fish[0].id if not fish.is_empty() else items.keys().front()
	var species := FishDB.ids().find(key)
	if found.get_meta("item", "") != key:
		found.mesh = FishMesh.get_mesh(maxi(0, species)) if not fish.is_empty() else Items.mesh_of(key)
		found.set_meta("item", key)
	found.set_meta("show_at", float(job.start) + float(job.time) - delay)
	found.position = at
	found.rotation = Vector3(0.15, PI * 0.5, 0.22)
	var length := 0.47
	if not fish.is_empty() and species >= 0:
		length = float(FishDB.get_species(species).length) * FishDB.scale_of(species, fish[0].weight)
	var parent_scale := maxf(0.005, parent.global_basis.x.length())
	found.scale = Vector3.ONE * minf(size, length / parent_scale)
	found.visible = Clock.now >= float(found.get_meta("show_at"))


static func hearts(world: World, at: Vector3, variant: int) -> void:
	var camera := world.get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(at) > 16.0 ** 2 or Controls.clean:
		return
	if _heart_mesh == null:
		var k := MeshKit.new()
		var rose := Color("fe929f")
		k.blob(Vector3(-0.23, 0.15, 0), Vector3(0.32, 0.32, 0.18), rose, 5, 9)
		k.blob(Vector3(0.23, 0.15, 0), Vector3(0.32, 0.32, 0.18), rose, 5, 9)
		k.blob(Vector3(0, -0.10, 0), Vector3(0.36, 0.30, 0.18), rose, 5, 9)
		k.blob(Vector3(0, -0.29, 0), Vector3(0.17, 0.23, 0.13), rose, 5, 8)
		_heart_mesh = k.commit()
		_catch_mat = StandardMaterial3D.new()
		_catch_mat.vertex_color_use_as_albedo = true
		_catch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_catch_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	for i in 2 + (variant % 2):
		var heart := MeshInstance3D.new()
		heart.mesh = _heart_mesh
		heart.material_override = _catch_mat
		heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(heart)
		heart.global_position = at + Vector3((i - 1) * 0.16, i * 0.13, 0)
		heart.scale = Vector3.ONE * 0.035
		var trail := heart.create_tween().set_parallel()
		trail.tween_property(heart, "position", heart.position + Vector3((i - 1) * 0.22, 0.67 + 0.12 * i, 0), 1.2)
		trail.tween_property(heart, "scale", Vector3.ONE * (0.17 - i * 0.023), 0.24)
		trail.chain().tween_property(heart, "scale", Vector3.ZERO, 0.27)
		trail.chain().tween_callback(heart.queue_free)
