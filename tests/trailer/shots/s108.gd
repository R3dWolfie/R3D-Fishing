extends "res://tests/trailer/shot.gd"
## Bar 8, first half, your own eyes: the last blow with the axe, the palm goes over, a coconut hops at you.

const HIT := 0.12
var palm := -1
var nut := MeshInstance3D.new()
var fly := Vector3.ZERO
var hopped := false
var eye := Vector3.INF                   # where they look, and how fast that goes
var eye_v := Vector3.ZERO


func _init() -> void:
	seconds = 2.2
	still = 0.6
	part = 0.44
	eyes = true
	warm = 6
	runs_up = 24


func build() -> void:
	s.bay(1)
	var best := INF
	for i in world.harvest.kinds.size():
		if world.harvest.kinds[i] == "palm" and world.harvest.is_there(i):
			var far := world.harvest.spots[i].distance_to(Vector3(-9.0, 1.0, -26.0))
			if far < best:
				best = far
				palm = i
	var spot := world.harvest.spots[palm]
	print("NOTE  palm at ", spot)
	Save.tools = ["rod", "axe", "pick", "hammer", "can"]
	Save.hotbar = ["rod", "axe", "pick", "hammer", "can", "coconut", "", "", ""]
	Save.pack = {"wood": 18, "coconut": 4}
	Save.hot = 1
	Settings.put("chat", false)
	Settings.put("bubbles", false)
	var stand: Vector3 = s.ground(spot.x + 0.7, spot.z + 1.9)
	await s.own_eyes(stand + Vector3.UP * 0.05, spot + Vector3.UP * 1.6)
	s.me().hold("axe")
	world.harvest._hp[palm] = 1
	nut.mesh = Items.mesh_of("coconut")
	nut.material_override = Scenery.material()
	nut.add_to_group("trailer")
	world.add_child(nut)
	nut.scale = Vector3.ONE * 0.62
	nut.hide()
	UiKit.clear(s.main.hud._feed)


func play(t: float, delta: float) -> void:
	var me: Player = s.me()
	var spot := world.harvest.spots[palm]
	if delta <= 0.0:
		s.face(spot + Vector3.UP * 1.5)
		return
	if t >= HIT - 0.1 and t < HIT - 0.084:
		me.swing()
	if t >= HIT and t < HIT + 0.0166:
		world.harvest.strike(world.harvest._nodes[palm].get_child(0), spot + Vector3.UP * 1.2, true)
		me.shake = 0.9
	if t >= HIT + 0.12 and t < HIT + 0.1366:
		world.harvest._set_there(palm, false)
		nut.show()
		nut.global_position = spot + Vector3(0.2, 4.6, 0.5)
		fly = Vector3(0.25, 0.5, 0.9)
	if nut.visible:
		fly.y -= 21.0 * delta
		nut.global_position += fly * delta
		nut.rotate(Vector3(0.8, 0.1, 0.5).normalized(), 9.0 * delta)
		var ground := world.terrain.height(nut.global_position.x, nut.global_position.z) + 0.10
		if nut.global_position.y < ground and fly.y < 0.0:
			nut.global_position.y = ground
			fly.y = 2.6 if hopped else 7.6
			fly += (me.eye() - nut.global_position) * Vector3(1.0, 0.0, 1.0) * 1.15
			hopped = true
	# After the tree with your eyes, then the nut, and back a step.
	var up := smoothstep(HIT + 0.05, 0.6, t)
	var see := (spot + Vector3.UP * lerpf(1.5, 3.4, up)).lerp(nut.global_position, smoothstep(0.45, 0.85, t) if nut.visible else 0.0)
	if not eye.is_finite():
		eye = see
	eye_v += ((see - eye) * 190.0 - eye_v * 19.0) * delta
	eye += eye_v * delta
	s.face(eye)
	if t > 0.85:
		me.shake = maxf(me.shake, 0.25)
