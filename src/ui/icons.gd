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
		mesh = Pieces.sample(kind)
	elif id.begins_with("bit:"):
		mesh = Cute.bit_sample(id.trim_prefix("bit:").to_int())
	else:
		mesh = Items.mesh_of(id)
		if id.begins_with("fish:"):
			turn = Vector3(0.2, PI / 2 + 0.35, 0)
	var vp := SubViewport.new()
	vp.size = Vector2i(72, 72)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Scenery.material()
	mi.material_override.set_shader_parameter("glow_strength", 0.8)
	var box := mesh.get_aabb()
	mi.basis = Basis.from_euler(turn)
	mi.position = -(mi.basis * box.get_center())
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
	cam.size = box.size.length() * (0.86 if not id.begins_with("fish:") else 0.95)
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
	return t
