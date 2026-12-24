class_name GreatShow
extends Node3D
## What there is to see and hear on that one night, second by second. Only made on computers with
## a screen, and gone again afterwards. How she moves is in GreatMotion, what the sea does in
## GreatSea; nothing in here decides anything.

const T := preload("res://src/great/great_times.gd")
const PIER := Vector3(0.0, Scenery.DECK, Scenery.PIER_END)
const NEAR := 130.0                # she looks at whoever is this close to the pier's end
const MOON := Vector3(0.557, 0.766, -0.321)

var great: Great
var world: World
var big := GreatBody.new(GreatBody.BIG)
var splash := GreatSplash.new()
var glow := GreatGlow.new()
var lanterns := GreatLanterns.new()
var boats := GreatBoats.new()
var clouds := GreatClouds.new()
var wind := GreatWind.new()
var t := 0.0                       # seconds in the act
var lit := 0.0
var purr := 0.0                    # how loud she purrs: planks and stripes tremble with it
var _at := PackedVector4Array()
var _up := PackedVector4Array()
var _gaze := PIER
var _sound: GreatSound
var _lights: Array[OmniLight3D] = []
var _calls: Array[MeshInstance3D] = []


func _ready() -> void:
	name = "Show"
	var low := float(Settings.now.distance) < 0.9
	big.coarse = low
	big.mirror = not low
	splash.coarse = low
	glow.coarse = low
	lanterns.coarse = low
	_at.resize(GreatBody.BONES)
	_up.resize(GreatBody.BONES)
	add_child(big)
	add_child(splash)
	add_child(glow)
	clouds.coarse = low
	boats.coarse = low
	for part: Node3D in [lanterns, boats, clouds, wind]:
		add_child(part)
	big.hide()
	for i in 2:
		var light := OmniLight3D.new()
		light.light_color = Color("ffa85a")
		light.omni_attenuation = 0.0
		light.light_specular = 0.12
		light.omni_range = 190.0
		light.light_cull_mask = 0xFFFFFFFF & ~GreatBody.LAYER
		light.hide()
		add_child(light)
		_lights.append(light)
	_sound = GreatSound.new()
	_sound.show = self
	add_child(_sound)


func _process(delta: float) -> void:
	big.ready_to_show()
	step(delta)


## Everything for this moment. Also called by hand, for pictures.
func step(delta: float) -> void:
	t = great.t
	var m := great.motion
	_three(m)
	_calling()
	_lanterns()
	big.visible = big.made and m != null and t > m.begin - 0.02 and t < m.finish
	if not big.visible:
		splash.hide()
		glow.hide()
		for light in _lights:
			light.hide()
		great.gust = 0.0
		great.wet = 0.0
		purr = 0.0
		return
	world.ocean.widen(true, 14 if big.coarse else 30)
	m.lay(t, _at, _up)
	m.fold(t, big.rays)
	m.whiskers(t, big.hair)
	_flow()
	_glow()
	big.pose(great.head_now(), _at, _up)
	_eyes(m, delta)
	_air()
	big.tell("travel", _run_off(m))
	var fan := 0.12
	if great.act == T.Act.LEAP:
		fan = lerpf(1.0, 0.12, smoothstep(GreatLeap.SLAP + 1.2, GreatLeap.SLAP + 2.6, t))
	elif great.act == T.Act.RIDE:
		fan = lerpf(0.12, 1.0, smoothstep(10.0, 14.0, t))
	big.tell("fan", fan)
	big.tell("lit_from", _lit_from())
	big.tell("foam_high", lerpf(1.6, 11.0, clampf(absf(m.fast(t)) / 45.0, 0.0, 1.0)))
	big.show_state(t)
	splash.show_state(t, m, big, lit, _pulse())
	glow.show_state(t, great.act, big, lit, _pulse(), _lit_from(), splash.eye_wet)
	clouds.show_state(t if great.act == T.Act.RIDE else 0.0, great.head_now().origin, lit)
	_blow(m)
	_round_us(m)


## The wind of the ride, for those who sit on her and those who look at them.
func _blow(m: GreatMotion) -> void:
	var rides := great.act == T.Act.RIDE and world.me != null
	var h := great.head_now()
	var fast := m.fast(t) if rides else 0.0
	var up := rides and world.shipyard.aboard(world.me.id) == great.ride
	var way := (m as GreatFlight).way_there(m.come(t)) if rides else Vector3.FORWARD
	var low := smoothstep(40.0, 28.0, h.origin.y) * float(t > 8.0) * (1.0 - smoothstep(58.0, 60.0, t))
	var cam := get_viewport().get_camera_3d()
	wind.show_state(cam.global_position if cam != null else PIER, way, fast if up else 0.0, m.come(t) if rides else 0.0, low)
	var blow := smoothstep(14.0, 85.0, fast)
	for p: Player in world.players.values():
		if p._critter != null and (world.shipyard.aboard(p.id) == great.ride or p._critter.blown > 0.0):
			wind.ruffle(p._critter, way, blow if world.shipyard.aboard(p.id) == great.ride else 0.0)


var _shown := -1                   # the act whose pictures we last drew
var _last: Array = []              # how she lay then: bones, backs, mane, whiskers
var _from: Array = []

## One act flows into the next: for a moment she's still partly as she lay at the end of the last.
func _flow() -> void:
	if _shown != great.act:
		_from = _last.map(func(a: Variant) -> Variant: return a.duplicate()) if _shown >= T.Act.FACE and great.act > _shown else []
		_shown = great.act
	if t < Great.FLOWS and _from.size() == 4:
		var k := smoothstep(0.0, Great.FLOWS, t)
		for i in GreatBody.BONES:
			_at[i] = (_from[0][i] as Vector4).lerp(_at[i], k)
			_up[i] = (_from[1][i] as Vector4).lerp(_up[i], k)
		for i in big.rays.size():
			big.rays[i] = lerpf(_from[2][i], big.rays[i], k)
		for i in big.hair.size():
			big.hair[i] = (_from[3][i] as Vector3).lerp(big.hair[i], k)
	_last = [_at.duplicate(), _up.duplicate(), big.rays.duplicate(), big.hair.duplicate()] if t > 1.5 or _last.is_empty() else _last


## How far she has come out of the water, for the wet on her skin. It dries while she's with us.
func _run_off(m: GreatMotion) -> float:
	match great.act:
		T.Act.LEAP:
			if t > GreatLeap.SLAP + 2.0:
				# Under water again, and from here on it runs off for good.
				return 40.0 + 60.0 * maxf(t - GreatLeap.UP, 0.0)
			return m.come(t)
		T.Act.FACE: return 316.0 + 40.0 * t
		T.Act.RIDE: return 900.0 - 700.0 * T.between(t, 57.0, 57.6, 60.0, 66.0)
	return 700.0


## Laid out while she lies with her chin on the pier, when nothing else happens, and lit in the ride.
func _lanterns() -> void:
	if great.act < T.Act.FACE or great.act == T.Act.BYE and not great._flew:
		return
	if not lanterns.built and GreatMotion.ready_for(T.Act.RIDE) and (great.act != T.Act.FACE or t > 9.0):
		var way := GreatMotion.made(T.Act.RIDE) as GreatFlight
		lanterns.build(world, way)
		boats.build(world)
		clouds.build(way)
	var rides := t if great.act == T.Act.RIDE else 99.0 if great.act == T.Act.BYE else 0.0
	var gone := t if great.act == T.Act.BYE else -1.0
	var cam := get_viewport().get_camera_3d()
	lanterns.show_state(rides, gone)
	boats.show_state(rides, gone, cam.global_position if cam != null else PIER, great.head_now().origin)


# ------------------------------------------------------------------ calling

## A band of light over the water for everybody who joins, from the pier out to the horizon.
func _calling() -> void:
	var on := great.act in [T.Act.CALL, T.Act.ANSWER]
	if not on:
		for mi in _calls:
			mi.queue_free()
		_calls.clear()
		return
	var since := t if great.act == T.Act.CALL else t + great.call_took
	for who: int in great.joined:
		var row: Array = great.joined[who]
		while _calls.size() <= row[0]:
			var mi := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(1, 1)
			plane.subdivide_width = 24
			plane.subdivide_depth = 60
			mi.mesh = plane
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/great_call.gdshader")
			mat.render_priority = 2
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(-700, -20, -900), Vector3(1400, 60, 1000))
			add_child(mi)
			_calls.append(mi)
		var mat: ShaderMaterial = _calls[row[0]].material_override
		mat.set_shader_parameter("since", since - float(row[1]))
		mat.set_shader_parameter("way", deg_to_rad([0.0, 24.0, -22.0, 41.0, -39.0, 11.0, -10.0, 32.0][int(row[0]) % 8] + int(row[0]) / 8 * 3.0))
		mat.set_shader_parameter("meet", smoothstep(0.6, 5.4, t) if great.act == T.Act.ANSWER else 0.0)
		mat.set_shader_parameter("tune", float(row[0]))
	purr = 0.0


# ------------------------------------------------------------------ the three

## They're the ones from the raft, and LittleWay moves them. Here is only what they do tonight.
func _three(m: GreatMotion) -> void:
	var way := world.little.way
	way.open = 0.6
	way.glow = 0.85
	way.purr = 0.0
	way.look = Vector3(-30, 4, -400)
	match great.act:
		T.Act.CALL:
			var many := clampf(great.joined.size() / 4.0, 0.25, 1.0)
			way.purr = smoothstep(7.0, 9.0, t) * (0.45 + 0.55 * many)
			way.open = 0.05 + 0.95 * T.ease(t, 7.0, 9.5)
			way.look = great.near_pier()[int(t / 3.0) % great.near_pier().size()].eye() if not great.near_pier().is_empty() else way.look
		T.Act.ANSWER:
			# They stop, and turn to where they came from.
			way.purr = 1.0 - smoothstep(0.0, 1.4, t)
			way.open = 1.0 - 0.6 * smoothstep(0.5, 2.0, t)
		T.Act.LEAP:
			way.open = 0.4 + 0.6 * maxf(T.between(t, 13.2, 14.0, 24.0, 28.0), smoothstep(GreatLeap.UP, GreatLeap.UP + 0.6, t))
			if m != null and t > GreatLeap.BURST:
				way.look = m.head_at(minf(t, 18.0) if t < GreatLeap.SLAP + 1.0 else t).origin
		_:
			way.open = 0.85
			way.purr = 0.7
			way.look = big.head.global_position if big.visible else way.look


# ------------------------------------------------------------------ her

func _glow() -> void:
	var flashes: bool = Settings.now.flashes
	match great.act:
		T.Act.LEAP:
			# Her stripes light up all at once, far out. Just before she comes they go dark for a breath.
			var quick := 0.35 if flashes else 1.4
			lit = smoothstep(T.LIGHT, T.LIGHT + quick, t)
			lit *= 1.0 - 0.90 * T.between(t, T.HOLD, T.HOLD + quick, GreatLeap.BURST - 0.15, GreatLeap.BURST + quick)
			if flashes:
				lit += 0.5 * T.between(t, GreatLeap.BURST, GreatLeap.BURST + 0.25, GreatLeap.BURST + 0.8, GreatLeap.BURST + 2.4)
			if t > GreatLeap.SLAP:
				# Below, on the way back to us, they glow low, and brighter as she comes up.
				lit = lerpf(lit, 0.45 + 0.75 * T.between(t, 28.6, GreatLeap.UP - 0.2, GreatLeap.UP + 0.4, GreatLeap.UP + 2.0) + 0.45 * smoothstep(GreatLeap.UP + 0.4, GreatLeap.LOOK, t), smoothstep(GreatLeap.SLAP + 0.4, GreatLeap.SLAP + 2.0, t))
			purr = 0.35 * smoothstep(GreatLeap.LOOK, GreatLeap.ENDS, t)
		T.Act.FACE:
			lit = 0.9
			purr = maxf(0.35, _petted())
			# Somebody plays: she hums along, and her stripes go with it.
			if world.play.band.near:
				purr = maxf(purr, 0.6)
				lit += 0.30 * sin(t * TAU / 0.6) * float(flashes) + 0.1
			lit *= 1.0 + 0.28 * purr * sin(t * 3.4)
		T.Act.RIDE:
			lit = 0.95 + 0.25 * sin(t * 1.7) * float(flashes)
			purr = 0.3 * (1.0 - smoothstep(1.0, 4.0, t)) + 0.4 * smoothstep(64.0, 66.0, t)
		T.Act.BYE:
			lit = 0.9 * (1.0 - smoothstep(GreatBye.SINK + 1.0, GreatBye.GONE - 1.0, t))
			purr = 0.75 * T.between(t, 0.0, 1.5, 5.6, 7.6)
	big.lit = lit
	big.tell("pulse", _pulse())


func _petted() -> float:
	var much := 0.0
	for row: Array in great.petted:
		much = maxf(much, T.between(t, row[0], row[0] + 0.7, row[0] + 2.6, row[0] + 5.0))
	return much


## Where on her a wave of light is that runs from the head to the tail: in the leap it sets off
## with each beat of the heart, and then with each bar.
func _pulse() -> float:
	if great.act != T.Act.LEAP:
		return fposmod(t - 1.0, 4.2) / 4.2 * 1900.0 - 150.0
	var since := fposmod(t - GreatLeap.BURST, 1.5)
	if t < GreatLeap.BURST:
		since = 9.0
		for beat: float in GreatLeap.BEATS:
			if t >= beat:
				since = t - beat
	return since / 1.5 * 1900.0 - 60.0


## The first lights: one stretch of her after the other, from the far end up to the head, with the
## three notes. So many metres behind the head it's still dark in front of.
func _lit_from() -> float:
	if great.act != T.Act.LEAP or t > 7.0:
		return -1000.0
	var from := 1700.0
	for row: Array in [[4.0, 700.0], [4.55, 520.0], [5.10, 300.0], [5.70, -200.0]]:
		from = lerpf(from, row[1], smoothstep(0.0, 0.40, t - float(row[0])))
	return from


func _eyes(m: GreatMotion, delta: float) -> void:
	# At those who stand there, one after the other.
	var want := PIER + Vector3(0, 1, -6)
	var close := near_ones()
	var each := 3.4 if great.act == T.Act.LEAP else 4.6
	if not close.is_empty():
		var n := int((t - 14.6) / 3.4 * mini(close.size(), 4)) if great.act == T.Act.LEAP else posmod(int(t / each), close.size())
		want = close[clampi(n, 0, close.size() - 1)]
	if great.act == T.Act.LEAP and t > GreatLeap.UP and not close.is_empty():
		want = close[posmod(int((t - GreatLeap.UP) / 2.6), close.size())]
	if great.act == T.Act.RIDE and t > 2.0 and t < 62.0:
		want = big.head.global_position - big.head.global_basis.z.normalized() * 400.0
	if great.act == T.Act.FACE and t > GreatFace.LIES:
		# When one of the three speaks up in the music, she looks at that one.
		var heads := world.little.way.heads()
		for i in heads.size():
			for note: float in LittleWay.NOTES:
				var since := fposmod(t, T.ROUND) - note - i * 0.4
				if since > 0.05 and since < (0.45 if i < 2 else 1.2):
					want = heads[i]
	_gaze = want if _gaze.distance_to(want) > 200.0 else _gaze.lerp(want, 1.0 - exp(-7.0 * delta))
	var gleam := 0.0
	for i in 12:
		var row := i % 6
		var late := row * 0.05
		var shut := 0.0
		match great.act:
			T.Act.LEAP:
				shut = lerpf(0.9, 0.0, smoothstep(13.15 + late, 13.5 + late, t))
				# From the burst until she's nearly in again she has us in view, all eyes open.
				shut = maxf(shut, 0.8 * T.between(t, 17.0, 17.4, 26.0, 26.6))
				# Shut while the water runs off, then one after the other.
				shut = maxf(shut, T.between(t, 28.0, 28.6, 32.4 + row * 0.11, 32.7 + row * 0.11))
				shut = maxf(shut, 0.7 * T.between(t, 33.28, 33.4, 34.3, 34.6))
				gleam = 0.45 * T.between(t, 13.2, 13.8, 17.0, 17.6) + 0.30 * smoothstep(32.4, 33.2, t)
			T.Act.FACE:
				gleam = 0.30 * (1.0 - smoothstep(3.0, 6.0, t))
			T.Act.BYE:
				shut = T.between(t, GreatBye.BLINK + late * 2.0, GreatBye.BLINK + 0.8 + late * 2.0, GreatBye.BLINK + 1.7 + late * 2.0, GreatBye.BLINK + 2.7 + late * 2.0)
				shut = maxf(shut, smoothstep(GreatBye.SINK + 1.6, GreatBye.SINK + 3.0, t))
		if great.act != T.Act.LEAP:
			# Never as an act begins, nor as she lays her chin down: 3 seconds in, and every 11 from there.
			var x := fposmod((t - 3.0) * 0.55 - row * 0.11, 6.1)
			shut = maxf(shut, smoothstep(0.0, 0.16, x) * (1.0 - smoothstep(0.22, 0.52, x)))
			# Half shut when she's petted, and a slow blink back at whoever waves.
			shut = maxf(shut, 0.55 * minf(_petted(), 1.0))
			for at: float in great.waved:
				shut = maxf(shut, T.between(t, at + 0.35 + late, at + 0.95 + late, at + 1.25 + late, at + 2.1 + late))
		big.lids[i] = shut
	big.look_at_spot(_gaze)
	big.tell("gleam", gleam)
	big.tell("pupil", 0.17 + 0.10 * minf(purr, 1.0))


## The haze between here and there.
func _air() -> void:
	var env := world.mood.env
	var under := world.mood.depth > 0.0
	# From high up one looks past the end of the water: what lies behind it has its colour.
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.global_position.y > 12.0:
		var sky: ProceduralSkyMaterial = env.sky.sky_material
		var much := smoothstep(12.0, 60.0, cam.global_position.y)
		sky.ground_bottom_color = sky.ground_bottom_color.lerp(env.fog_light_color, much)
		sky.ground_horizon_color = sky.ground_horizon_color.lerp(env.fog_light_color, much)
	var low := env.fog_light_color.srgb_to_linear()
	var high := low if under else (env.sky.sky_material as ProceduralSkyMaterial).sky_top_color.srgb_to_linear()
	# In a cloud one sees as far as one's paw and her ears.
	var mist := GreatClouds.inside(t) if great.act == T.Act.RIDE and world.me != null and world.shipyard.aboard(world.me.id) == great.ride else 0.0
	if mist > 0.0:
		env.fog_density = lerpf(env.fog_density, 0.020, mist)
		env.fog_light_color = env.fog_light_color.lerp(Color(0.24, 0.30, 0.44), mist)
		env.fog_sky_affect = maxf(env.fog_sky_affect, 0.92 * mist)
		low = env.fog_light_color.srgb_to_linear()
		high = high.lerp(low, mist)
	big.tell("haze", env.fog_density if under else lerpf(0.00075, 0.016, mist))
	big.tell("haze_low", Vector3(low.r, low.g, low.b))
	big.tell("haze_high", Vector3(high.r, high.g, high.b))
	big.tell("eye_wet", float(under))
	splash.eye_wet = float(under)


# ------------------------------------------------------------------ what it's like to be there

func _round_us(m: GreatMotion) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var up := world.me != null and world.shipyard.aboard(world.me.id) == great.ride
	var from := Vector2(at.x, at.z).distance_to(Vector2(PIER.x, PIER.z))
	var near := 1.0 - smoothstep(120.0, 420.0, from)
	var here := at if up else PIER
	# Her light, from the two places on her that are nearest.
	var best := [INF, INF]
	var spots := [Vector3.ZERO, Vector3.ZERO]
	var shade := 0.0
	for i in GreatBody.BONES:
		var p := big.bone(i)
		if p.y < 6.0:
			continue
		var share := clampf((i - 1.0) / (GreatBody.BONES - 4), 0.0, 1.0)
		var thick := GreatMeshes.radius(share, big.kind.thick) * 10.5
		var far := Vector2(p.x - here.x, p.z - here.z).length()
		var which := 0 if i % 2 == 0 else 1
		if far < best[which]:
			best[which] = far
			spots[which] = p + Vector3.DOWN * thick * 0.9
		# Between us and the moon?
		if i < 3 and up:
			continue
		var to := p - at
		var along := to.dot(MOON)
		if along > 0.0:
			shade = maxf(shade, 1.0 - smoothstep(thick * 0.75, thick * 1.15, (to - MOON * along).length()))
	for k in 2:
		var light := _lights[k]
		var energy: float = 0.17 * lit * (1.0 - smoothstep(90.0, 170.0, best[k]))
		if up:
			# On her nose the light comes from behind: her eyes, the mane and the first stripe.
			energy = 0.11 * lit
			spots[k] = great.head_now() * Vector3(-16.0 + 32.0 * k, 34.0, -34.0)
		elif great.act != T.Act.LEAP and k == 1:
			# Her face beside the pier: the warm light of her eyes.
			energy = maxf(energy, 0.16 * smoothstep(0.0, 4.0, t) * lit)
			spots[k] = great.head_now() * Vector3(30.0, 14.0, -28.0)
		light.visible = energy > 0.003
		if light.visible:
			light.global_position = spots[k]
			var beat := 1.0 + (0.30 * sin(m.come(t) * TAU / 66.0) if Settings.now.flashes and great.act == T.Act.LEAP else 0.0)
			light.light_energy = energy * beat
	world.mood.sun.light_energy *= 1.0 - 0.85 * shade * float(at.y > 0.0)
	var hard := 0.03 * purr
	great.gust = 0.0
	great.wet = 0.0
	match great.act:
		T.Act.LEAP:
			var leap := m as GreatLeap
			# The air she drags along. What falls out of the sky is in GreatSea.
			great.gust = maxf(0.5 * T.between(t, 8.6, 9.6, 11.4, 12.2), T.between(t, 13.7, 14.4, 22.5, 24.0)) * near
			great.gust = maxf(great.gust, 0.8 * T.between(t, leap.slap, leap.slap + 0.4, leap.slap + 1.0, leap.slap + 3.5) * near)
			great.gust = maxf(great.gust, 0.5 * T.between(t, GreatLeap.UP + 0.2, GreatLeap.UP + 0.8, GreatLeap.UP + 1.5, GreatLeap.UP + 3.5) * near)
			hard = 0.26 * smoothstep(6.0, 9.0, t) * (1.0 - smoothstep(12.0, 12.4, t)) + 0.24 * T.between(t, 13.5, 14.3, 22.0, 24.0)
			hard = _blows(hard, [[GreatLeap.BURST, 0.66], [GreatLeap.DIVE, 0.50], [leap.slap, 0.72], [GreatLeap.UP, 0.34]])
		T.Act.FACE:
			great.gust = 0.6 * T.between(t, 0.0, 0.2, 0.6, 2.2) * near
			great.wet = 0.14 * T.between(t, 0.0, 1.5, 3.0, 9.0)
			hard = _blows(hard, [[0.0, 0.16], [GreatFace.LIES - 0.5, 0.22]])
		T.Act.RIDE:
			var fast := m.fast(t)
			great.gust = smoothstep(15.0, 90.0, fast) if up else 0.8 * T.between(t, 1.5, 3.0, 9.0, 13.0) * near
			if up:
				hard = maxf(hard, 0.20 * smoothstep(60.0, 125.0, fast))
				hard = _blows(hard, [[GreatFlight.DOWN, 0.25], [GreatFlight.SKIM, 0.34], [GreatFlight.SPLASH, 0.50]])
			else:
				hard = _blows(hard, [[1.0, 0.30], [GreatFlight.SPLASH + 0.6, 0.25]])
		T.Act.BYE:
			hard = _blows(hard, [[GreatBye.SINK + 1.5, 0.25]])
	great.gust = clampf(great.gust, 0.0, 1.0)
	great.wet = clampf(great.wet, 0.0, 1.0) * (1.0 if up else 1.0 - smoothstep(110.0, 230.0, from))
	if world.me != null:
		world.me.shake = maxf(world.me.shake, hard * (1.0 if up else near))


func _blows(hard: float, list: Array) -> float:
	for hit: Array in list:
		var since: float = t - float(hit[0]) - 0.15
		if since > 0.0:
			hard = maxf(hard, float(hit[1]) * exp(-since * 0.9))
	return hard


## Where everybody stands who's close to the pier's end, always in the same order.
func near_ones() -> PackedVector3Array:
	var ids: Array = world.players.keys()
	ids.sort()
	var out := PackedVector3Array()
	for id: int in ids:
		var p: Player = world.players[id]
		if p.global_position.distance_to(PIER) < NEAR:
			out.append(p.global_position + Vector3.UP * 1.2)
	return out
