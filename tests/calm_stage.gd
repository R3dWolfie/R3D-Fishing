extends "res://tests/waves_stage.gd"
## Pictures of a place where the sea lies still, the sea alone: --only=c.NAME@PART[~SECONDS]
## NAME is boat, down, ahead, around1..3, top, day. SECONDS since it began (12 if left out).

const AT := Vector3(-120.0, 0.0, -380.0)

var calm := CalmPatch.new()


func _picture(what: String) -> void:
	if not what.begins_with("c."):
		await super(what)
		return
	if calm.get_parent() == null:
		view.add_child(calm)
		calm.set_process(false)
	var name_ := what.get_slice("@", 0).trim_prefix("c.")
	var part := what.get_slice("@", 1).get_slice("~", 0).to_float()
	var since := what.get_slice("~", 1).to_float() if what.contains("~") else 12.0
	_day(part, false)
	calm.now = CalmPatch.NONE.duplicate()
	calm.now.merge({"at": Vector2(AT.x, AT.z), "reach": 260.0, "from": Clock.now - since, "comes": 8.0, "low": Vector4(AT.x + 6.0, AT.z + 34.0, PI, 0), "low_from": Clock.now - since + 5.0, "glim": Clock.now - since + 6.0}, true)
	for i in 4:
		var eye := AT + Vector3.UP * (1.45 + Ocean.height(AT.x, AT.z))
		match name_:
			"boat": cam.look_at_from_position(eye, AT + Vector3(2, 0.4, 14))
			"down": cam.look_at_from_position(eye, AT + Vector3(1, -0.2, 3.4))
			"ahead": cam.look_at_from_position(eye, AT + Vector3(3, 1.45, 30))
			"sun":
				var to := mood.sun.global_basis.z
				cam.look_at_from_position(eye, eye + Vector3(to.x, -0.12, to.z) * 20.0)
			"around1": cam.look_at_from_position(eye, AT + Vector3(30, 1.0, 0))
			"around2": cam.look_at_from_position(eye, AT + Vector3(0, 1.0, -30))
			"around3": cam.look_at_from_position(eye, AT + Vector3(-30, 1.0, 0))
			"top": cam.look_at_from_position(AT + Vector3(0, 70, -10), AT + Vector3(0, 0, 14))
			"high": cam.look_at_from_position(AT + Vector3(20, 14, -30), AT + Vector3(0, 0, 10))
		ocean.position = Vector3(snappedf(cam.position.x, 8.0), 0, snappedf(cam.position.z, 8.0))
		mood.apply(cam.global_position, true, 0.0, false, 0.0)
		weather.draw(0.05, cam.global_position, true, Clock.now, 0.0)
		ocean.mat.set_shader_parameter("rain_amount", 0.0)
		calm.show_state(Clock.now)
		var air := Wind.weather(Clock.now, Clock.DAY)
		air.z *= 1.0 - CalmPatch.near
		RenderingServer.global_shader_parameter_set("wind", air)
		ocean.tell()
		ocean.light()
		await RenderingServer.frame_post_draw
	_save(what.replace("@", "_").replace("~", "_"))
	print("PICTURE  ", what, " night ", snappedf(mood.star_glow, 0.01), " near ", CalmPatch.near)
