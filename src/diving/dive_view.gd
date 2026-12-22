class_name DiveView
extends Node3D
## Moving parts on the diver, with shared-time bobbing and bubbles.

var player: Player
var _prop: MeshInstance3D
var _wash: MeshInstance3D
var _snout: MeshInstance3D
var _ring: MeshInstance3D
var _kick: MeshInstance3D
var _watch: Node3D
var _words: Label3D
var _whirr: AudioStreamPlayer3D
var _ring_shape := 0
var _sand_after := 0.0
var _last := Vector3.ZERO
var _read_left := 0.0
var _depth_text := ""
static var _kick_mesh: Mesh
static var _watch_mesh: Mesh
static var _scooter_audio: AudioStreamWAV


static func tool_pose(who: Player, tool: MeshInstance3D) -> void:
	var local := who.local
	if who.held == "sea_scooter":
		tool.visible = not who.asleep and not who.frozen and (not local or not Controls.clean) and who.world.shipyard.aboard(who.id) == null
		tool.scale = Vector3.ONE * (0.67 if local else 0.83)
		var bob := sin(Clock.now * 3.0 + who.id) * 0.024
		if local:
			tool.position = Vector3(0.06, -0.42 + bob, -1.02)
			tool.rotation = Vector3(-0.055, -0.105, who.dive.bank * 0.74)
		else:
			tool.position = Vector3(-0.21, 0.08 + bob, -0.23)
			tool.rotation = Vector3(0.13, 0.0, who.dive.bank * 0.8)
	elif who.held == "item" and who.held_item == "air_bottle":
		tool.visible = not who.asleep and not who.frozen and (not local or not Controls.clean)
	elif DiveGear.WORN.has(who.held) or who.held == "swim_ring":
		tool.visible = false


static func light(who: Player) -> void:
	var mode := 2 if who.held == "sea_scooter" else (1 if who.dive.worn & DiveGear.HEAD_LAMP else 0)
	if mode == who.dive.light_mode:
		return
	who.dive.light_mode = mode
	var lamp := who._lamp
	var reach := Save.gear_value("lamp") if who.local else 34.0
	match mode:
		1:
			lamp.position = Vector3(0, 0.15, -0.04) if who.local else Vector3(0, 0.56, -0.40)
			lamp.light_energy = 5.7
			lamp.light_color = Color("ffdfa7")
			lamp.spot_range = reach * 0.88
		2:
			lamp.position = Vector3(0.03, -0.19, -0.63) if who.local else Vector3(0, 0.22, -0.62)
			lamp.light_energy = 6.8
			lamp.light_color = Color("ffdc94")
			lamp.spot_range = reach * 0.96
		_:
			lamp.position = Vector3(0.25, -0.2, 0) if who.local else Vector3(0, 0.4, -0.3)
			lamp.light_energy = 11.0
			lamp.light_color = Color("fff1cf")
			lamp.spot_range = reach


static func looking_at_watch(p: Player) -> bool:
	return p.local and p.dive.worn & DiveGear.WATCH != 0 and p.pitch < -0.77 and not Controls.clean and p.held != "sea_scooter" and p.line == Player.Line.NONE and not p.asleep


func sync(delta: float, tool: MeshInstance3D) -> void:
	var flying := player.held == "sea_scooter" and tool.visible
	if flying:
		_scooter(tool)
	elif _prop != null:
		_prop.hide()
		_wash.hide()
		_snout.hide()
		if _whirr.playing:
			_whirr.stop()
	if player.dive.showing():
		_float()
	elif _ring != null:
		_ring.hide()
	if player.dive.bubbles_until > Clock.now:
		_beat_picture()
	elif _kick != null:
		_kick.hide()
	if player.local:
		player.dive.line.picture()
		_read_left -= delta
		_check_watch()
	else:
		_sand_steps(delta)


func _scooter(tool: MeshInstance3D) -> void:
	if _prop == null:
		_prop = MeshInstance3D.new()
		_prop.mesh = DiveLooks.propeller()
		_prop.material_override = Scenery.material()
		_prop.layers = tool.layers
		_prop.cast_shadow = tool.cast_shadow
		_prop.position.z = 0.53
		tool.add_child(_prop)
		_snout = MeshInstance3D.new()
		var glass := SphereMesh.new()
		glass.radius = 0.10
		glass.height = 0.15
		glass.radial_segments = 10
		glass.rings = 7
		_snout.mesh = glass
		_snout.position = Vector3(0, 0.35, -0.792)
		_snout.scale.z = 0.23
		_snout.layers = tool.layers
		var warm := StandardMaterial3D.new()
		warm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		warm.albedo_color = Color("ffdb8f")
		_snout.material_override = warm
		tool.add_child(_snout)
		_wash = DiveLooks.bubbles(tool, 0.72, 0.43)
		_wash.position = Vector3(0.0, -0.045, 0.57)
		_wash.layers = tool.layers
		_whirr = AudioStreamPlayer3D.new()
		if _scooter_audio == null:
			_scooter_audio = load("res://assets/sounds/scooter_whirr.wav")
			_scooter_audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
			_scooter_audio.loop_end = int(_scooter_audio.get_length() * _scooter_audio.mix_rate)
		_whirr.stream = _scooter_audio
		_whirr.bus = "Effects"
		_whirr.volume_db = -21.0
		_whirr.max_distance = 17.0
		_whirr.unit_size = 2.3
		add_child(_whirr)
	_prop.show()
	_snout.visible = player.lamp
	_prop.rotation.z = fposmod(Clock.now * (29.0 if player.dive.motor else 0.65), TAU)
	_wash.visible = player.dive.motor
	_wash.scale = Vector3.ONE * (0.64 if player.local else 0.82)
	if player.dive.motor != _whirr.playing:
		if player.dive.motor:
			_whirr.play()
		else:
			_whirr.stop()


func _float() -> void:
	if _ring == null:
		_ring = MeshInstance3D.new()
		_ring.top_level = true
		_ring.material_override = Critter.felt()
		add_child(_ring)
	if _ring_shape != player.dive.ring:
		_ring_shape = player.dive.ring
		_ring.mesh = DiveLooks.ring(_ring_shape)
	_ring.show()
	var at := player.get_global_transform_interpolated().origin
	var y := player.world.base.water_level(at)
	_ring.global_position = Vector3(at.x, y + 0.06, at.z)
	_ring.rotation = Vector3(sin(Clock.now * 2.2 + player.id) * 0.07, player.yaw,
		cos(Clock.now * 1.7 + player.id) * 0.063)


func _sand_steps(delta: float) -> void:
	_sand_after -= delta
	if _sand_after > 0.0:
		return
	_sand_after = 0.29
	var at := player.global_position
	var moved := _last.distance_squared_to(at)
	_last = at
	if player.dive.weighted and player.swimming and moved > 0.20 and moved < 13.0 and player.world.me != null and player.world.me.global_position.distance_squared_to(at) < 784.0:
		if absf(player.world.terrain.height(at.x, at.z) - at.y) < 0.28:
			puff(player, at + Vector3.UP * 0.06)


func _beat_picture() -> void:
	if _kick == null:
		_kick = MeshInstance3D.new()
		if _kick_mesh == null:
			var k := MeshKit.new()
			for i in 16:
				var a := i * TAU / 16.0
				k.blob(Vector3(cos(a) * 0.51, 0, sin(a) * 0.51), Vector3.ONE * (0.035 + 0.013 * (i % 3)), MeshKit.glow(Color("c6f0ed"), 0.51), 5, 7)
			_kick_mesh = k.commit()
		_kick.mesh = _kick_mesh
		_kick.material_override = Scenery.material()
		_kick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_kick)
	_kick.show()
	var t := clampf(1.0 - (player.dive.bubbles_until - Clock.now) / 0.55, 0.0, 1.0)
	_kick.position = Vector3(0, 0.51 + 0.5 * t, 0.28).rotated(Vector3.UP, player.yaw if player.local else 0.0)
	_kick.scale = Vector3.ONE * lerpf(0.52, 1.75, t)


func _check_watch() -> void:
	if not looking_at_watch(player):
		if _watch != null:
			_watch.hide()
		return
	if _watch == null:
		_make_watch()
	_watch.show()
	_watch.position = player._paws._at[0] + Vector3(0.038, 0.071, 0.039)
	_watch.rotation.z = sin(Clock.now * 2.9 + player.id) * 0.032
	if _read_left <= 0.0:
		_read_left = 0.13
		var at := player.dive.line.first()
		if not at.is_finite():
			at = Scenery.SPAWN
		var to := at - player.global_position
		var angle := angle_difference(player.yaw, atan2(-to.x, -to.z))
		var way := "↑" if absf(angle) < 0.32 else ("←" if angle > 0.0 else "→")
		if absf(angle) > 2.7:
			way = "↓"
		if to.length() < 2.0:
			way = "•"
		_depth_text = "%d m   %ds\n%s %s" % [roundi(maxf(player.depth, 0.0)), ceili(DepthWords.seconds_left(player)), way,
			"Line" if player.dive.line.attached() else "Pier"]
		_words.text = _depth_text


func _make_watch() -> void:
	_watch = Node3D.new()
	player._grip.add_child(_watch)
	var mi := MeshInstance3D.new()
	if _watch_mesh == null:
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3(0.127, 0.102, 0.048), DiveLooks.BRASS, 9, 16)
		k.blob(Vector3(0, 0, 0.036), Vector3(0.112, 0.081, 0.022), DiveLooks.DARK, 8, 16)
		k.blob(Vector3(0, -0.086, -0.012), Vector3(0.091, 0.035, 0.039), DiveLooks.TEAL, 8, 12)
		_watch_mesh = k.commit()
	mi.mesh = _watch_mesh
	mi.layers = RodModel.HELD_LAYER
	mi.material_override = Scenery.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_watch.add_child(mi)
	_words = Label3D.new()
	_words.layers = RodModel.HELD_LAYER
	_words.font_size = 42
	_words.outline_size = 0
	_words.modulate = Color("ccf5d4")
	_words.pixel_size = 0.00073
	_words.position = Vector3(0, 0, 0.063)
	_words.no_depth_test = true
	_watch.add_child(_words)


static func glint(root: Node3D, i: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.49
	m.mesh = quad
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/diving/dive_glint.gdshader")
	mat.set_shader_parameter("phase", i * 0.71)
	m.material_override = mat
	root.add_child(m)
	m.hide()
	return m


static func puff(who: Player, at: Vector3) -> void:
	var m := DiveLooks.bubbles(who.world.diving, 0.34, 0.51)
	m.global_position = at
	(m.material_override as ShaderMaterial).set_shader_parameter("tint", Color(0.83, 0.68, 0.45, 0.48))
	who.get_tree().create_timer(0.75).timeout.connect(m.queue_free)
