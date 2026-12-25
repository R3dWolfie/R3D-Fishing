extends "res://tests/waves_stage.gd"
## Pictures of the small boat by itself: --only=NAME[@PART of the day][~full]
## NAME: side, front, back, above, seat, low.

const AT := Vector3(-120.0, 0.0, -380.0)

var boat := Node3D.new()
var parts := {}


func _picture(what: String) -> void:
	if parts.is_empty():
		view.add_child(boat)
		parts = DawnBoatModel.dress(boat)
		for l: Label3D in parts.names.slice(0, 2):
			l.text = "Hazel"
	var name_ := what.get_slice("@", 0)
	var part := what.get_slice("@", 1).get_slice("~", 0).to_float() if what.contains("@") else 0.45
	_day(part, false)
	parts.sail.material_override.set_shader_parameter("full", what.get_slice("~", 1).to_float() if what.contains("~") else 1.0)
	var spots := {"side": [Vector3(4.6, 1.7, -1.2), Vector3(0, 0.9, 0)], "left": [Vector3(-4.0, 1.5, -2.6), Vector3(0, 0.8, 0)], "front": [Vector3(0.9, 1.3, -4.6), Vector3(0, 0.9, 0)],
		"back": [Vector3(-1.6, 2.1, 4.2), Vector3(0, 0.8, 0)], "above": [Vector3(0.6, 4.6, 1.6), Vector3(0, 0.2, -0.1)], "seat": [Vector3(0, 1.30, 0.86), Vector3(0, 1.22, -2)], "low": [Vector3(0, 1.30, 0.86), Vector3(-0.05, 0.3, -0.9)], "down": [Vector3(0, 1.30, 0.86), Vector3(-0.6, 0.55, 0.2)]}
	for i in 4:
		boat.position = AT + Vector3.UP * Ocean.height(AT.x, AT.z)
		var row: Array = spots[name_]
		cam.near = 0.05
		cam.fov = 78.0 if name_ in ["seat", "low", "down"] else 60.0
		cam.look_at_from_position(boat.position + row[0], boat.position + row[1])
		ocean.position = Vector3(snappedf(cam.position.x, 8.0), 0, snappedf(cam.position.z, 8.0))
		mood.apply(cam.global_position, true, 0.0, false, 0.0)
		weather.draw(0.05, cam.global_position, true, Clock.now, 0.0)
		ocean.mat.set_shader_parameter("rain_amount", 0.0)
		RenderingServer.global_shader_parameter_set("wind", Wind.weather(Clock.now, Clock.DAY))
		ocean.tell()
		ocean.light()
		await RenderingServer.frame_post_draw
	_save(what.replace("@", "_").replace("~", "_"))
	print("PICTURE  ", what)
