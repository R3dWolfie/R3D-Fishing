class_name GreatCompany
extends Node3D
## What there is to see and hear when she comes up beside somebody far out (GreatVisit). Made of the same
## parts as on that night, only on computers with a screen, and gone again when she is.

const T := preload("res://src/great/great_times.gd")

var great: Great
var visit: GreatVisit
var big := GreatBody.new(GreatBody.BIG)
var splash := GreatSplash.new()
var glow := GreatGlow.new()
var _at := PackedVector4Array()
var _up := PackedVector4Array()
var _gaze := Vector3.ZERO
var _light := OmniLight3D.new()
var _buoy: Node3D
var _lamp: Node3D
var _loops := {}
var _level_now := {}
var _before := -0.01
var _task := -1


func _ready() -> void:
	name = "Company"
	_task = WorkerThreadPool.add_task(GreatRide.survey)          # for what lies on her head
	var low := float(Settings.now.distance) < 0.9
	big.coarse = low
	big.mirror = not low
	splash.coarse = low
	glow.coarse = low
	_at.resize(GreatBody.BONES)
	_up.resize(GreatBody.BONES)
	for part: Node3D in [big, splash, glow]:
		add_child(part)
	big.hide()
	_light.light_color = Color("ffa85a")
	_light.omni_attenuation = 0.0
	_light.light_specular = 0.12
	_light.omni_range = 150.0
	_light.light_cull_mask = 0xFFFFFFFF & ~GreatBody.LAYER
	_light.hide()
	add_child(_light)
	for sound: String in ["great_purr", "great_rumble"]:
		var player := AudioStreamPlayer.new()
		var s: AudioStreamWAV = load(GreatSound.FOLDER + sound + ".wav").duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		player.stream = s
		player.bus = "Effects"
		player.volume_db = -80.0
		add_child(player)
		_loops[sound] = player


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(delta: float) -> void:
	big.ready_to_show()
	step(delta)


## Everything for this moment. Also called by hand, for pictures.
func step(delta: float) -> void:
	var t := visit.t
	big.visible = big.made and visit.lit > 0.001 or t > 6.0 and big.made and not visit.over()
	if not big.visible:
		splash.hide()
		glow.hide()
		_light.hide()
		return
	visit.lay(t, _at, _up)
	visit.fold(t, big.rays)
	visit.whiskers(t, big.hair)
	big.lit = visit.lit
	big.pose(visit.head(), _at, _up)
	_eyes(delta)
	_day()
	big.tell("pulse", _pulse())
	big.tell("travel", 700.0 if visit.kind == GreatVisit.Kind.LIGHTS else 40.0 + 26.0 * maxf(t - GreatVisit.UP + 2.0, 0.0))
	big.tell("fan", 0.6)
	big.tell("foam_high", lerpf(1.3, 5.0, clampf(visit.speed / 25.0, 0.0, 1.0)))
	big.show_state(t)
	splash.show_state(t, visit, big, visit.lit)
	glow.show_state(t, T.Act.NONE, big, visit.lit, _pulse(), -1000.0, splash.eye_wet, visit.well())
	_round_us()
	_carried(t)
	_hear(t, delta)


func _pulse() -> float:
	return fposmod(visit.t - 1.0, 4.2) / 4.2 * 1900.0 - 150.0


## At the one in the boat, and now and then at somebody else who's there.
func _eyes(delta: float) -> void:
	var t := visit.t
	var close := PackedVector3Array()
	var ids: Array = great.world.players.keys()
	ids.sort()
	for id: int in ids:
		var p: Player = great.world.players[id]
		if visit.gap(p.global_position) < 90.0:
			close.append(p.global_position + Vector3.UP)
	var want := visit.goal_at + Vector3.UP
	if not close.is_empty():
		want = close[posmod(int(t / 4.6), close.size())]
	_gaze = want if _gaze.distance_to(want) > 200.0 else _gaze.lerp(want, 1.0 - exp(-5.0 * delta))
	var petted := minf(visit._petted(), 1.0)
	for i in 12:
		var row := i % 6
		var x := fposmod((t - 3.0) * 0.55 - row * 0.11, 6.1)
		var shut := smoothstep(0.0, 0.16, x) * (1.0 - smoothstep(0.22, 0.52, x))
		shut = maxf(shut, 0.55 * petted)
		# She comes up with her eyes shut, and opens them one after the other.
		shut = maxf(shut, 1.0 - smoothstep(GreatVisit.UP - 1.5 + row * 0.14, GreatVisit.UP - 1.1 + row * 0.14, t) if visit.kind != GreatVisit.Kind.HOME else 0.0)
		if visit.kind == GreatVisit.Kind.ASLEEP:
			# Somebody scratches her chin: one eye opens a little, and falls shut again.
			shut = 1.0 - (0.55 * petted if row == 2 else 0.0)
		for at: float in great.outside.waved:
			shut = maxf(shut, T.between(t, at + 0.35 + row * 0.05, at + 0.95 + row * 0.05, at + 1.25 + row * 0.05, at + 2.1 + row * 0.05))
		big.lids[i] = shut
	big.look_at_spot(_gaze)
	big.tell("gleam", 0.30 * smoothstep(GreatVisit.UP - 1.5, GreatVisit.UP, t) * (1.0 - smoothstep(GreatVisit.UP + 6.0, GreatVisit.UP + 14.0, t)))
	big.tell("pupil", 0.17 + 0.10 * minf(visit.purr, 1.0))


## By day the sun is on her, and the sky of that hour.
func _day() -> void:
	var mood := great.world.mood
	var env := mood.env
	var under := mood.depth > 0.0
	var s := lerpf(Clock.sun(), -0.75, Mood.night_held)
	var day := smoothstep(-0.12, 0.28, s)
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	var low := env.fog_light_color.srgb_to_linear()
	var high := low if under else sky.sky_top_color.srgb_to_linear()
	big.air(low, high, env.fog_density if under else lerpf(0.00075, env.fog_density, day), under)
	splash.eye_wet = float(under)
	if day <= 0.0:
		return
	var sun := mood.sun.light_color.srgb_to_linear() * mood.sun.light_energy * 1.9
	var top := sky.sky_top_color.srgb_to_linear()
	big.tell("MOON", mood.sun.global_basis.z)
	big.tell("MOONLIGHT", Vector3(0.58, 0.76, 1.0).lerp(Vector3(sun.r, sun.g, sun.b), day))
	big.tell("NIGHT", Vector3(0.055, 0.082, 0.185).lerp(Vector3(top.r, top.g, top.b) * 0.75 + Vector3(0.14, 0.13, 0.11), day))


## Her light on us, and the purr one feels in the planks.
func _round_us() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var near := 1.0 - smoothstep(45.0, 160.0, visit.gap(cam.global_position))
	var h := visit.head()
	var dark := 1.0 - smoothstep(-0.05, 0.25, Clock.sun())
	_light.visible = near > 0.0 and visit.here() and dark > 0.02
	if _light.visible:
		_light.global_position = h * Vector3(-30.0 * visit.turn, 16.0, -30.0)
		_light.light_energy = 0.16 * visit.lit * near * dark
	var me := great.world.me
	if me != null:
		me.shake = maxf(me.shake, 0.030 * visit.purr * near)


# ------------------------------------------------------------------ what she brings along

## A buoy somebody lost, on her nose. It wobbles, and she minds that it doesn't fall.
func _carried(t: float) -> void:
	if visit.kind != GreatVisit.Kind.BUOY or GreatRide._ground.is_empty():
		return
	if _buoy == null:
		_buoy = GreatThings.buoy()
		_lamp = GreatThings._lamp(_buoy)
		add_child(_buoy)
	var h := visit.head()
	# On the edge of her snout on our side, or one would only see its lamp.
	var spot := Vector3(7.4 * visit.turn, GreatRide.height(7.0 * visit.turn, -55.0), -55.0)
	var lean := Basis(Vector3.BACK, -0.14 * visit.turn + 0.13 * sin(t * 1.15) + 0.05 * sin(t * 2.3)) * Basis(Vector3.RIGHT, 0.09 * sin(t * 0.9 + 1.0))
	var up := Basis(h.basis.get_rotation_quaternion())
	_buoy.global_transform = Transform3D(up * lean, h * spot)
	_buoy.visible = visit.t < visit.ends + 6.0
	_lamp.visible = fposmod(t, 3.2) < 1.3            # it still does what it was made for


## Where one of the three lies while she brings it along: on the brow before her first eye, on the
## side where the boat is, looking down at us.
func bed() -> Transform3D:
	var h := visit.head()
	var at := Vector3(10.6 * visit.turn, 0.0, -46.0)
	at.y = GreatRide.height(9.6 * visit.turn, at.z)
	return Transform3D(h.basis * Basis(Vector3.UP, -1.30 * visit.turn), h * at)


# ------------------------------------------------------------------ what one hears

func _once() -> Array:
	var ends := visit.ends
	match visit.kind:
		GreatVisit.Kind.LIGHTS:
			return [["great_breath", 15.0, -22.0, 0.70, ""]]
		GreatVisit.Kind.HOME:
			return [["great_water", GreatVisit.BUMP - 1.6, -9.0, 0.95, "the sea opens"], ["great_breath", GreatVisit.BUMP + 1.0, -9.0, 1.05, "a warm breath"], ["great_water", GreatVisit.BUMP + 2.0, -14.0, 1.1, ""], ["great_water", ends + 3.0, -10.0, 0.80, "the sea closes"]]
		GreatVisit.Kind.ASLEEP:
			return [["great_water", 6.5, -13.0, 0.80, "water runs off something"], ["great_breath", 20.0, -12.0, 0.80, "something snores"], ["great_breath", 30.2, -13.0, 0.78, ""], ["great_breath", 40.3, -12.0, 0.80, ""], ["great_breath", 50.5, -13.0, 0.78, ""], ["great_water", ends + 5.0, -11.0, 0.75, "the sea closes"]]
	return [["great_water", GreatVisit.UP - 4.0, -8.0, 0.88, "a lot of water runs off"], ["great_drips", GreatVisit.UP - 0.5, -12.0, 0.95, ""], ["great_breath", GreatVisit.UP + 2.5, -8.0, 0.95, "a long warm breath"], ["great_breath", 34.0, -11.0, 1.0, ""], ["great_water", ends + 4.0, -9.0, 0.78, "the sea closes"]]


func _hear(t: float, delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var near := 1.0 - smoothstep(60.0, 260.0, visit.gap(cam.global_position)) if cam != null else 0.0
	_level("great_purr", 0.50 * visit.purr * near, delta)
	_level("great_rumble", 0.30 * near * T.between(t, 1.5, 6.0, GreatVisit.UP, GreatVisit.UP + 3.0) * float(visit.kind != GreatVisit.Kind.ASLEEP), delta)
	if _before < -0.5 or t - _before > 1.5:
		_before = t                              # came in the middle: what has been has been
	for row: Array in _once():
		if t >= float(row[1]) and _before < float(row[1]) and near > 0.02:
			var p := AudioStreamPlayer.new()
			p.stream = load(GreatSound.FOLDER + str(row[0]) + ".wav")
			p.bus = "Effects"
			p.volume_db = float(row[2]) + linear_to_db(near)
			p.pitch_scale = row[3]
			p.finished.connect(p.queue_free)
			add_child(p)
			p.play()
			if row[4]:
				great.write_down(row[4])
	if t >= GreatVisit.UP + 5.0 and _before < GreatVisit.UP + 5.0 and near > 0.02 and visit.kind != GreatVisit.Kind.HOME:
		great.write_down("a deep purr")
	_before = t


func _level(sound: String, share: float, delta: float) -> void:
	var player: AudioStreamPlayer = _loops[sound]
	var now: float = move_toward(_level_now.get(sound, 0.0), share, delta * 0.8)
	_level_now[sound] = now
	if now < 0.002:
		if player.playing:
			player.stop()
		return
	if not player.playing:
		player.play()
	player.volume_db = linear_to_db(now)
