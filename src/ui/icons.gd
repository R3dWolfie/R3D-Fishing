class_name Icons
extends Node
## Little pictures of items and building pieces, each drawn once from its model.

var _made := {}


func texture(id: String) -> Texture2D:
	if not _made.has(id):
		_made[id] = _draw(id)
	return _made[id].get_texture()


func _draw(id: String) -> SubViewport:
	var mesh: Mesh
	var turn := Vector3(0.45, 0.6, 0)
	if id.begins_with("piece:"):
		var kind := id.trim_prefix("piece:")
		mesh = Pieces.sample(kind) if kind != "turbine" else Pieces.plain("turbine_icon")       # its pole is so long, the blades got lost
	elif id.begins_with("ship:"):
		mesh = null                       # more than one mesh, see ShipPicture
	elif id == "lens":
		mesh = Goal.lens_mesh()
	elif id.begins_with("bit:"):
		mesh = Cute.bit_sample(id.trim_prefix("bit:").to_int())
	else:
		mesh = Items.mesh_of(id)
		if id.begins_with("fish:"):
			turn = Vector3(0.2, PI / 2 + 0.35, 0)
		elif not OwnDish.key_in(id).is_empty():
			turn = Vector3(1.0, 0.35, 0)                  # from above: what's in it is the point
		elif NightCards.hangs(id):
			turn = Vector3(0.12, 0.18, 0)                 # a picture faces you
		elif id == SnowThings.TRAY:
			turn = Vector3(1.05, 0.55, 0)                 # from above, or it's only a rim
		elif id == PlayThings.KITE or id.begins_with("kite:"):
			turn = Vector3(0.10, 0.12, 0)
	var vp := SubViewport.new()
	vp.size = Vector2i(72, 72)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var span := 0.0
	if mesh == null:
		span = ShipPicture.into(vp, id.trim_prefix("ship:"))
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Scenery.material()
		mi.material_override.set_shader_parameter("glow_strength", 0.8)
		var box := mesh.get_aabb()
		mi.basis = Basis.from_euler(turn)
		mi.position = -(mi.basis * box.get_center())
		span = box.size.length() * (0.86 if not id.begins_with("fish:") else 0.95)
		vp.add_child(mi)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.65
	var cam := Camera3D.new()
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = span
	cam.position = Vector3(0, 0, 20)
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	vp.add_child(sun)
	add_child(vp)
	return vp


func rect(id: String, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture(id)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Cookbook.serving(id):
		var grade := preload("res://src/cooking/stars.gd").new()
		grade.stars = Items.LIST[id].stars
		grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(grade)
		grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return t



func rod_rect(id: String, size: Vector2) -> TextureRect:
	var key := "rod:" + id
	if not _made.has(key):
		_made[key] = _draw_rod(id)
	var t := TextureRect.new()
	t.texture = _made[key].get_texture()
	t.custom_minimum_size = size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _draw_rod(id: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(152, 74)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var rod := RodModel.new()
	rod.rotation_degrees = Vector3(17, 65, 2)
	rod.position = -(rod.basis * Vector3(0, 0, 0.14 - Rods.LIST[id].look.length * 0.5))
	vp.add_child(rod)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.82
	var cam := Camera3D.new()
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.32
	cam.position.z = 5.0
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 20, 0)
	sun.light_energy = 0.85
	vp.add_child(sun)
	add_child(vp)
	rod.dress({"rod": id})
	rod.set_process(false)
	return vp
