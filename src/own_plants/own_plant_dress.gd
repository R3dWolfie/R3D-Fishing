class_name OwnPlantDress
## What stands in a bed because of plants of one's own: the sign beside one that has no name yet,
## a little light where one glows, and the sounds of those that hum, purr or squeak.

const SIGN := "own_sign"
const LIGHT := "own_light"
const HUM := "own_hum"
const SPLASH := 0.14                 # that much damper at once was a can or the rain

static var _sign: ArrayMesh


## The plant itself: its own paint, and its front towards whoever stands on its side of the bed.
static func plant(node: MeshInstance3D, p: Base.Piece, i: int) -> void:
	node.material_override = OwnPlantLooks.material()
	node.extra_cull_margin = 1.0
	node.rotation.y = 0.0 if p.kind == GrowShelf.KIND else (PI if i < 3 else 0.0) + 0.14 * (i % 3 - 1)


## After every change of a bed.
static func bed(base: Base, p: Base.Piece) -> void:
	signs(base, p)
	var d := p.data
	var was: float = p.parts.get("own_damp", d.moisture)
	p.parts["own_damp"] = d.moisture
	var glow := Vector3.ZERO
	var lit := 0
	var tune := false
	var tint := Color.WHITE
	for i in mini(Garden.PLACES, d.plots.size()):
		var crop: String = d.plots[i].get("crop", "")
		if not OwnPlants.is_own(crop) or not OwnGarden.ripe(d.plots[i]):
			continue
		match OwnPlants.quirk(crop):
			OwnPlants.Quirk.GLOWS:
				glow += Garden.center(i, p.kind)
				tint = OwnPlants.color(crop).lerp(Color.WHITE, 0.25)
				lit += 1
			OwnPlants.Quirk.HUMS:
				tune = true
			OwnPlants.Quirk.PURRS:
				if d.moisture > was + SPLASH and p.parts.garden_plants.has(i):
					p.parts.garden_plants[i].set_instance_shader_parameter("watered", Clock.now)
					Sfx.play_at("own_purr", Garden.at(p, i), -9.0, randf_range(0.92, 1.12), 14.0)
	_light(p, glow / maxf(1.0, lit), lit, tint)
	_tune(p, tune)


static func _light(p: Base.Piece, at: Vector3, lit: int, tint: Color) -> void:
	var lamp: OmniLight3D = p.parts.get(LIGHT)
	if lit == 0:
		if lamp != null:
			lamp.queue_free()
			p.parts.erase(LIGHT)
		return
	if lamp == null:
		lamp = OmniLight3D.new()
		lamp.shadow_enabled = false
		lamp.omni_attenuation = 1.4
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 22.0
		lamp.distance_fade_length = 8.0
		lamp.light_specular = 0.0
		p.node.add_child(lamp)
		p.parts[LIGHT] = lamp
	lamp.position = at + Vector3.UP * 0.55
	lamp.light_color = tint
	lamp.light_energy = 0.34 + 0.08 * lit
	lamp.omni_range = 2.7


static func _tune(p: Base.Piece, on: bool) -> void:
	var voice: AudioStreamPlayer3D = p.parts.get(HUM)
	if not on:
		if voice != null:
			voice.queue_free()
			p.parts.erase(HUM)
		return
	if voice != null or Net.dedicated:
		return
	voice = AudioStreamPlayer3D.new()
	var sound: AudioStreamWAV = preload("res://assets/sounds/own_hum.wav").duplicate()
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = int(sound.get_length() * sound.mix_rate)
	voice.stream = sound
	voice.volume_db = -19.0
	voice.unit_size = 1.6
	voice.max_distance = 9.0
	voice.pitch_scale = 0.9 + 0.05 * (p.id % 5)
	voice.position = Vector3.UP * 0.7
	p.node.add_child(voice)
	p.parts[HUM] = voice
	voice.play(fposmod(Clock.now, 6.0))


## One picked: it squeaks when it's that kind. The bed still remembers what stood there.
static func picked(p: Base.Piece, i: int, at: Vector3) -> void:
	var node: MeshInstance3D = p.parts.get("garden_plants", {}).get(i)
	if node == null or not node.has_meta("garden_skin"):
		return
	if OwnPlants.quirk(str(node.get_meta("garden_skin")[0])) == OwnPlants.Quirk.SQUEAKS:
		Sfx.play_at("squeak", at, -4.0, randf_range(0.9, 1.25), 18.0)


# ------------------------------------------------------------------ the sign

static func signs(base: Base, p: Base.Piece) -> void:
	var at := -1
	var plots: Array = p.data.get("plots", [])
	for i in mini(Garden.PLACES, plots.size()):
		if at < 0 and OwnGarden.ripe(plots[i]) and OwnGarden.wants_name(plots[i].get("crop")):
			at = i
	var board: MeshInstance3D = p.parts.get(SIGN)
	if at < 0:
		if board != null:
			board.queue_free()
			p.parts.erase(SIGN)
		return
	if board == null:
		board = base._mesh(p.node, sign_mesh())
		Settings.draw_until(board, 60.0)
		p.parts[SIGN] = board
		board.scale = Vector3.ONE * 0.1
		board.create_tween().tween_property(board, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var back := at < 3 and p.kind != GrowShelf.KIND
	var spot := Garden.center(at, p.kind)
	if p.kind == "planter":
		# On the rim in front of it, between two places: there it stands in nobody's way.
		spot = Vector3(spot.x + (0.265 if at % 3 < 2 else -0.265), Garden.SOIL + 0.035, -0.43 if back else 0.43)
	else:
		spot += Vector3(-0.21 if back else 0.21, 0.0, -0.13 if back else 0.13)
	board.position = spot
	board.rotation.y = (PI if back else 0.0) - 0.18


## A little board on a stick, with a question mark painted on both sides.
static func sign_mesh() -> ArrayMesh:
	if _sign == null:
		var s := Soft.new()
		s.limb(Vector3(0, -0.02, 0), Vector3(0, 0.25, 0), 0.013, 0.012, GardenLooks.WOOD, true, 8)
		s.ball(Vector3(0, 0.285, 0), Vector3(0.088, 0.074, 0.018), Color("f0d9ab"), Basis.IDENTITY, 10)
		s.ring(Vector3(0, 0.285, 0), Vector2(0.084, 0.070), 0.009, GardenLooks.WOOD, Basis(Vector3.RIGHT, PI * 0.5), 1.0)
		for side: float in [1.0, -1.0]:
			var to := Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0, 0.285, 0))
			var ink := Color("a4523f")
			var points: Array = []
			var thin: Array = []
			for q: Vector2 in [Vector2(-0.021, 0.020), Vector2(-0.014, 0.034), Vector2(0.002, 0.039), Vector2(0.018, 0.031), Vector2(0.020, 0.015), Vector2(0.007, 0.002), Vector2(0.001, -0.012)]:
				points.append(to * Vector3(q.x, q.y, 0.019))
				thin.append(0.0058)
			s.chain(points, thin, func(_i: int) -> Color: return ink)
			s.ball(to * Vector3(0.001, -0.033, 0.017), Vector3.ONE * 0.0078, ink, Basis.IDENTITY, 6)
		_sign = s.commit()
	return _sign
