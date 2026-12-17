class_name RoomPaint
## Old paint still uses the whole mesh until a main or trim coat is applied.

static var _meshes := {}


static func trim_color(p: Base.Piece) -> Color:
	var dye: Variant = p.data.get("paint_trim")
	if dye is not int or dye < 0 or dye >= Items.FLOWERS.size():
		return Color(1, 1, 1, 0)
	var color: Color = Items.LIST[Items.FLOWERS[dye]].flower
	color.a = 0.88
	return color


static func apply(mi: MeshInstance3D, kind: String, color: Color) -> void:
	if mi.mesh == null or mi.get_meta("keep_color", false):
		return
	if not mi.has_meta("room_trim"):
		var source := mi.mesh
		var signature := [kind, source]
		if not _meshes.has(signature):
			_meshes[signature] = _tagged(source, kind)
		mi.mesh = _meshes[signature]
		mi.set_meta("room_trim", true)
	mi.set_instance_shader_parameter("paint_trim", color)


static func _tagged(source: Mesh, kind: String) -> Mesh:
	if source is not ArrayMesh or source.get_surface_count() != 1 or source.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0:
		return source
	var arrays := source.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if colors.is_empty():
		return source
	var marks := PackedFloat32Array()
	marks.resize(colors.size() * 4)
	for i in colors.size():
		var c := colors[i]
		var accent := c.v < 0.58 or c.s > 0.58
		if kind == "door":
			accent = c.is_equal_approx(Pieces.DARK) or c.g < 0.51 and c.b > 0.45 or c.r > 0.95
		if kind == "window_seat":
			accent = c.b > c.r * 0.75
		marks[i * 4] = 1.0 if accent else 0.0
		marks[i * 4 + 3] = -11.0
	arrays[Mesh.ARRAY_CUSTOM0] = marks
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return result
