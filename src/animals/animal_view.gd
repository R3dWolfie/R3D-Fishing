class_name AnimalView
## One mesh per duck or otter. Their joints and the bees move in shaders.

const SOUND_REACH := 9.0
const BEE_COUNT := 8
const ENTRANCE := Vector3(0, 0.89, 0.64)

static var _motion: ShaderMaterial
static var _skin: ShaderMaterial
static var _glass: StandardMaterial3D


static func _home_mat() -> ShaderMaterial:
	if _motion == null:
		_motion = ShaderMaterial.new()
		_motion.shader = preload("res://shaders/animal_home.gdshader")
	return _motion


static func _pet_mat() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://shaders/animal_pose.gdshader")
	return _skin


static func _decor(base: Base, root: Node3D, mesh: ArrayMesh, motion: Vector3) -> MeshInstance3D:
	var part := base._mesh(root, mesh, _home_mat())
	part.set_instance_shader_parameter("home_motion", motion)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = 0.7
	return part


static func _solid(body: StaticBody3D, center: Vector3, radius: float, height: float, depth := 1.0) -> void:
	Homely._round_solid(body, center, radius, height, depth)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var kind := p.kind
	if kind == "wax_lily":
		_decor(base, root, Pieces.plain(kind), Vector3.RIGHT)
	elif kind == BeeHouse.KIND:
		p.parts["house"] = base._mesh(root, BeeHouse.mesh(BeeHouse.boxes(p), BeeHouse.paint(p)))
		p.parts["shown_house"] = Vector2i(BeeHouse.boxes(p), BeeHouse.paint(p))
	else:
		base._mesh(root, Pieces.plain(kind))
	match kind:
		"duck_house":
			_solid(body, Vector3(0, 0.78, -0.22), 0.84, 1.43, 0.92)
			base._block(body, Vector3(0, 0.20, 0.84), Vector3(0.63, 0.12, 0.78), Basis(Vector3.RIGHT, 0.34))
			p.parts["tokens"] = []
			for i in 6:
				var egg := base._mesh(root, AnimalModels.mesh("nest_egg", _egg))
				var a := i * TAU / 6.0
				egg.position = Vector3(0.46 + cos(a) * 0.12, 0.42, 0.32 + sin(a) * 0.106)
				egg.rotation = Vector3(0.24 * sin(a), a, 0.32 * cos(a))
				p.parts.tokens.append(egg)
		"otter_den":
			_solid(body, Vector3(0, 0.55, -0.72), 1.06, 1.05, 0.50)
			_decor(base, root, AnimalModels.mesh("den_pool", AnimalModels.pool), Vector3.BACK)
			_solid(body, Vector3(0, 0.104, 0.60), 1.02, 0.21, 0.64)
			var gift := base._mesh(root, null)
			gift.position = Vector3(-0.90, 0.36, 0.48)
			gift.scale = Vector3.ONE * 0.34
			p.parts["gift"] = gift
			var offer := base._mesh(root, null)
			offer.position = Vector3(0.76, 0.366, 0.37)
			offer.rotation = Vector3(0, 0.32, PI * 0.5)
			offer.scale = Vector3.ONE * 0.57
			p.parts["offer"] = offer
		"bee_hive":
			_solid(body, Vector3(0, 0.70, 0), 0.52, 1.40)
			_solid(body, Vector3(0, 1.66, 0), 0.69, 0.24, 0.92)
			p.parts["tokens"] = []
			for i in 3:
				var comb := base._mesh(root, null)
				comb.position = Vector3((i - 1) * 0.124, 0.678, 0.454)
				p.parts.tokens.append(comb)
			_swarm(root, p)
		"bee_house":
			_solid(body, Vector3(0, BeeHouse.STAND * 0.5, 0), 0.46, BeeHouse.STAND, 0.92)
			p.parts["body"] = body
			p.parts["walls"] = 0
			_house_walls(p)
			p.parts["tokens"] = []
			for i in BeeHouse.COMBS + BeeHouse.PER_BOX * BeeHouse.MAX_BOXES:
				var comb := base._mesh(root, null)
				comb.position = BeeHouse.comb_spot(i)
				comb.scale = Vector3.ONE * 0.9
				comb.hide()
				p.parts.tokens.append(comb)
			_swarm(root, p)
		_:
			var float_on := float(kind == "wax_lily")
			_solid(body, Vector3(0, 0.096 if float_on else 0.29, 0), 0.32, 0.33 if float_on else 0.58)
			if float_on:
				# Aim at the bowl even as the wave passes above the pick shape.
				body.collision_layer = 0
				var pick := Area3D.new()
				pick.collision_layer = Trees.PICK_LAYER
				pick.collision_mask = 0
				pick.set_meta("piece", p.id)
				var shape := CollisionShape3D.new()
				var ball := SphereShape3D.new()
				ball.radius = 0.37
				shape.shape = ball
				pick.position.y = 0.085
				pick.add_child(shape)
				root.add_child(pick)
			if kind == "wax_lantern":
				_lantern_glass(base, root)
			p.parts["flame"] = _decor(base, root, AnimalModels.mesh("fire_" + kind, AnimalModels.fire.bind(kind), true), Vector3(float_on, 1, 0))
			p.parts["light"] = base._glow(root, Vector3.UP * (0.24 if float_on else 0.40), Color("ffc27c"), 4.1 if float_on else 5.1, 0.62 if float_on else 0.91)


static func _lantern_glass(base: Base, root: Node3D) -> void:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(1.0, 0.84, 0.57, 0.14)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.16
	var cover := base._mesh(root, AnimalModels.mesh("lantern_glass", AnimalModels.lantern_glass), _glass)
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _egg(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.064, 0.088, 0.062), Color("fff2d9"), 6, 10, 0.0, null, Color("d9e6cd"))


static func bees_of(p: Base.Piece) -> int:
	return BEE_COUNT + walkers_of(p)


static func walkers_of(p: Base.Piece) -> int:
	return BeeHouse.QUEUE if p.kind == BeeHouse.KIND else 0


## A solid for every box, added as the house grows.
static func _house_walls(p: Base.Piece) -> void:
	var body: StaticBody3D = p.parts.body
	while int(p.parts.walls) < BeeHouse.boxes(p) + 1:
		var n: int = p.parts.walls
		_solid(body, Vector3(0, BeeHouse.STAND + BeeHouse.BOX * (n + 0.5), 0), 0.44, BeeHouse.BOX, 0.9)
		p.parts.walls = n + 1


static func _comb(k: MeshKit, grade: int, taste := Honey.PLAIN) -> void:
	var tint: Color = [Color("ffd570"), Color("eea444"), Color("cf7137")][grade]
	if taste != Honey.PLAIN:
		tint = Honey.TINT[taste].lerp(tint, 0.25 * grade)
		if taste == "glowcap_honey":
			tint = MeshKit.glow(tint, 0.5)
	k.rod(Vector3(0, 0, -0.006), Vector3(0, 0, 0.039), 0.041, 0.045, 6, tint)
	k.rod(Vector3(0, 0, 0.039), Vector3(0, 0, 0.044), 0.028, 0.027, 6, MeshKit.glow(tint.lightened(0.17), 0.32))


static func _swarm(root: Node3D, p: Base.Piece) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bees.gdshader")
	var group := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = AnimalModels.mesh("bee", AnimalModels.bee, true)
	mm.instance_count = bees_of(p)
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	if p.kind == BeeHouse.KIND:
		mat.set_shader_parameter("entrance", BeeHouse.DOOR)
	group.multimesh = mm
	group.material_override = mat
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.custom_aabb = AABB(Vector3(-20, -6, -20), Vector3(40, 14, 40))
	Settings.draw_until(group, 44.0)
	root.add_child(group)
	group.hide()
	p.parts["swarm"] = group


static func dress(p: Base.Piece) -> void:
	if not is_instance_valid(p.node):
		return
	match p.kind:
		"duck_house":
			var eggs: int = p.data.get("eggs", 0) + p.data.get("hatching", []).size()
			var tokens: Array = p.parts.tokens
			for i in tokens.size():
				tokens[i].visible = i < eggs
		"otter_den":
			var gift: String = p.data.get("gift", "")
			if p.parts.get("shown_gift", "") != gift:
				p.parts.gift.mesh = Items.mesh_of(gift) if gift else null
				p.parts["shown_gift"] = gift
			var fish: String = p.data.get("offering", {}).get("id", "")
			if p.parts.get("shown_fish", "") != fish:
				var species := FishDB.ids().find(fish)
				p.parts.offer.mesh = FishMesh.get_mesh(species) if species >= 0 else null
				p.parts["shown_fish"] = fish
		"bee_hive", "bee_house":
			if p.kind == BeeHouse.KIND:
				var shown := Vector2i(BeeHouse.boxes(p), BeeHouse.paint(p))
				if p.parts.get("shown_house") != shown:
					p.parts["shown_house"] = shown
					p.parts.house.mesh = BeeHouse.mesh(shown.x, shown.y)
					_house_walls(p)
			var combs: Array = p.data.combs
			var tastes: Array = p.data.get("tastes", [])
			var tokens: Array = p.parts.tokens
			for i in tokens.size():
				tokens[i].visible = i < combs.size()
				if i < combs.size():
					var grade: int = combs[i]
					var taste: String = tastes[i] if i < tastes.size() and tastes[i] is String and Honey.TINT.has(tastes[i]) else Honey.PLAIN
					var tag := "comb%d" % grade if taste == Honey.PLAIN else "comb_%s" % taste
					tokens[i].mesh = AnimalModels.mesh(tag, _comb.bind(grade, taste))
			var paths: PackedVector3Array = p.data.get("flowers", PackedVector3Array())
			var group: MultiMeshInstance3D = p.parts.swarm
			if paths != p.parts.get("flown"):
				p.parts["flown"] = paths
				var walkers := walkers_of(p)
				var home := BeeHouse.DOOR if p.kind == BeeHouse.KIND else ENTRANCE
				for i in group.multimesh.instance_count:
					var target := p.node.to_local(paths[i % paths.size()]) if not paths.is_empty() else home
					group.multimesh.set_instance_custom_data(i, Color(target.x, target.y, target.z, 2.0 if i < walkers else 1.0))
		_:
			var on: bool = p.data.get("on", true)
			p.parts.flame.visible = on
			p.parts.light.visible = on


static func swarm(p: Base.Piece, fly: bool, now: float, player: Player) -> void:
	var group: MultiMeshInstance3D = p.parts.swarm
	var mat: ShaderMaterial = group.material_override
	var smoky := now < float(p.data.get("smoke", -100.0)) + 2.8 and now >= float(p.data.get("smoke", -100.0))
	var angry := fly and player != null and now < float(p.data.get("grumpy", -1.0)) and not smoky
	var paths: PackedVector3Array = p.data.get("flowers", PackedVector3Array())
	group.visible = smoky or fly
	var walkers := walkers_of(p)
	group.multimesh.visible_instance_count = BEE_COUNT + walkers if smoky or angry or not paths.is_empty() else 2 + walkers
	mat.set_shader_parameter("grumpy", angry)
	if smoky != group.has_meta("puffs"):
		if smoky:
			group.set_meta("puffs", true)
		else:
			group.remove_meta("puffs")
		group.multimesh.mesh = AnimalModels.mesh("smoke_puffs", AnimalModels.smoke, true) if smoky else AnimalModels.mesh("bee", AnimalModels.bee, true)
	mat.set_shader_parameter("smoking", smoky)
	if angry:
		mat.set_shader_parameter("bothered_head", p.node.to_local(player.eye()))


static func actor(p: Base.Piece, pet: Dictionary) -> MeshInstance3D:
	var feather := MeshInstance3D.new()
	var otter := p.kind == "otter_den"
	feather.material_override = _pet_mat()
	feather.set_instance_shader_parameter("otter", otter)
	feather.extra_cull_margin = 0.38
	feather.name = "Otter" if otter else "Duck"
	feather.top_level = true
	feather.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Settings.draw_until(feather, 34.0)
	shape(p, feather, pet)
	return feather


static func shape(p: Base.Piece, feather: MeshInstance3D, pet: Dictionary) -> void:
	var seed: int = pet.seed
	var chick := p.kind == "duck_house" and AnimalHome.young(pet)
	var look := Vector2i(seed, int(chick))
	if feather.get_meta("coat", Vector2i(-1, -1)) == look:
		return
	feather.set_meta("coat", look)
	if p.kind == "otter_den":
		feather.mesh = AnimalModels.mesh("pond_otter", AnimalModels.otter, true)
		feather.set_meta("scale", 1.0)
	else:
		var palette := posmod(seed, AnimalModels.DUCK_COATS.size())
		feather.mesh = AnimalModels.mesh("duck_%d_%d" % [palette, int(chick)], AnimalModels.duck.bind(palette, chick), true)
		feather.set_meta("scale", (0.62 if chick else 1.0) * lerpf(0.89, 1.11, AnimalHome.roll(seed, 31)))


static func pose(p: Base.Piece, actor_node: MeshInstance3D, i: int, now: float) -> void:
	var transform := AnimalMotion.pose(p, i, now)
	var size: float = actor_node.get_meta("scale")
	transform.basis = transform.basis.scaled(Vector3.ONE * size)
	actor_node.global_transform = transform


static func posture(actor_node: MeshInstance3D, seed: int, mode: int, pet_at := -100.0, reaction := 0) -> void:
	var motion := Vector4(mode, posmod(seed, 997) * 0.113, pet_at, reaction)
	if actor_node.get_meta("motion", Vector4.ZERO) != motion:
		actor_node.set_meta("motion", motion)
		actor_node.set_instance_shader_parameter("posture", motion)
