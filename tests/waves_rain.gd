extends Weather
## The rain for waves_stage: no houses, only the ground and the planks.

var terrain: Terrain


func _ready() -> void:
	super()
	set_process(false)


func _update_heights(at: Vector3) -> void:
	var center := Vector2i(roundi(at.x / 3.0) * 3, roundi(at.z / 3.0) * 3)
	var origin := center - Vector2i.ONE * (SIDE / 2)
	if origin == _origin:
		return
	_origin = origin
	for z in SIDE:
		for x in SIDE:
			var p := Vector2(origin.x + x, origin.y + z)
			var high := terrain.height(p.x, p.y)
			if absf(p.x) <= 1.6 and p.y > Scenery.PIER_END - 0.5 and p.y < Scenery.PIER_START:
				high = Scenery.DECK
			_map.set_pixel(x, z, Color(high, 0, 0))
	if _heights == null:
		_heights = ImageTexture.create_from_image(_map)
		_rain_mat.set_shader_parameter("rain_floor", _heights)
		_veil_mat.set_shader_parameter("rain_floor", _heights)
	else:
		_heights.update(_map)
	_rain_mat.set_shader_parameter("rain_origin", Vector2(origin))
	_veil_mat.set_shader_parameter("rain_origin", Vector2(origin))
