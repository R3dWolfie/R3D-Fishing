class_name Mood
extends Node3D
## Sky, sun and fog. Everything shifts with how deep this player's camera is.

const SURFACE_FOG := Color("bfe3ee")
const NIGHT_TOP := Color("0b1636")
const NIGHT_LOW := Color("26365e")

var env := Environment.new()
var sun := DirectionalLight3D.new()
var stars := MeshInstance3D.new()
var disc := SunDisc.new()
var depth := 0.0
var veiled := 1.0                 # how much of the sun gets through the clouds of a storm
var mask_clarity := false
var night_eyes := 0.0            # extra light in the dark, from lantern soup
var season_arc := 62.0           # how high the noon sun climbs, set by SeasonSky
var season_tint := Color.WHITE
var fog_bank := 0.0              # morning fog over the sea, 0 to 1
static var starlit := 0.0        # 1 where nothing is left but stars: a darker sky (CalmPatch)
static var night_held := 0.0     # 1 keeps it night, whatever the clock says
var _sky := ProceduralSkyMaterial.new()
var star_mat: ShaderMaterial
var star_glow := 0.0             # how bright the stars are, 0 by day


func _ready() -> void:
	_sky.sky_curve = 0.18
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_make_stars()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.volumetric_fog_length = 40.0
	env.volumetric_fog_ambient_inject = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	add_child(disc)
	apply(Vector3(0, 5, 0))


## The player's own picture settings.
func _settle() -> void:
	var o: Dictionary = Settings.now
	env.glow_enabled = o.glow
	env.adjustment_enabled = o.brightness != 1.0 or o.contrast != 1.0 or o.colour != 1.0
	env.adjustment_brightness = o.brightness
	env.adjustment_contrast = o.contrast
	env.adjustment_saturation = o.colour
	sun.shadow_enabled = o.shadows > 0
	sun.directional_shadow_max_distance = [40.0, 45.0, 90.0, 170.0][o.shadows] * (1.8 if Settings.farther > 1.0 and o.shadows == 2 else 1.0)       # the trees down there keep theirs
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if o.shadows == 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


## `dry` means the camera is in air, `cover` is how much rock is overhead, `glass`
## means we're in a pod and looking out into the water.
func apply(camera_at: Vector3, dry := true, cover := 0.0, glass := false, rain := 0.0) -> void:
	depth = Ocean.height(camera_at.x, camera_at.z) - camera_at.y
	_settle()
	env.fog_height_density = 0.0
	if depth <= 0.0 or dry and not glass:
		Undersea.leave()
	var s := lerpf(Clock.sun(), -0.75, night_held)
	# day is 1 in full light, 0 at night; dusk peaks while the sun crosses the horizon.
	var day := smoothstep(-0.12 - Seasons.evening(SeasonSky.weights), 0.28, s)
	var dusk := exp(-pow((s - 0.05) / (0.22 + Seasons.evening(SeasonSky.weights)), 2.0))
	_sky.sky_top_color = NIGHT_TOP.lerp(Color("5aa9d6"), day)
	_sky.sky_horizon_color = NIGHT_LOW.lerp(Color("ffe3bd"), day).lerp(Color("ff9a6b"), dusk * 0.75)
	_sky.sky_top_color = _sky.sky_top_color.lerp(Color("abbfd1"), rain * (0.10 + day * 0.44))
	_sky.sky_horizon_color = _sky.sky_horizon_color.lerp(Color("f0d9c9"), rain * day * 0.36)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = Color("0a1a2c").lerp(Color("3b8ba0"), day)
	stars.visible = day < 0.6
	stars.position = camera_at
	star_glow = 2.2 * (1.0 - day) * (1.0 - 0.85 * smoothstep(0.1, 0.5, rain))
	star_mat.set_shader_parameter("glow_strength", star_glow)
	stars.basis = StarData.turn()
	var p := Clock.part()
	var swing := clampf(p / Clock.NIGHT_AT, 0.0, 1.0)
	if day > 0.02 and s > -0.1:
		sun.rotation_degrees = Vector3(-lerpf(12.0, season_arc, maxf(s, 0.0)), lerpf(80.0, -80.0, swing) - 45.0, 0)
		sun.light_color = Color("ff9d66").lerp(Color("ffe9c7"), smoothstep(0.05, 0.5, s)) * season_tint
	else:
		sun.rotation_degrees = Vector3(-50, 120, 0)      # the moon
		sun.light_color = Color("9db8ff")
	# The engine's sky only draws the moon; the sun is ours.
	var daytime := day > 0.02 and s > -0.1
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY if daytime else DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	disc.follow(sun, s, season_tint, float(daytime and depth <= 0.0) * (1.0 - 0.9 * rain) * (1.0 - 0.75 * fog_bank))
	var bright := lerpf(0.16, 1.0, day)
	if depth <= 0.0:
		RenderingServer.global_shader_parameter_set("daylight", bright)
		sun.light_energy = 1.15 * bright * (1.0 - rain * 0.24)
		sun.light_angular_distance = rain * 3.0
		env.ambient_light_color = Color("5a76b8").lerp(Color("a9c9e8"), day)
		env.ambient_light_energy = lerpf(0.3, 0.75, day)
		env.fog_light_color = NIGHT_LOW.lerp(SURFACE_FOG, day).lerp(Color("f0a58a"), dusk * 0.5)
		env.ambient_light_color = env.ambient_light_color.lerp(Color("d3cabc"), rain * day * 0.33)
		env.fog_density = 0.0016 + rain * 0.0012
		env.fog_sky_affect = 0.0
		# A fog bank lies low on the water and thins out higher up.
		env.fog_height = 3.0
		env.fog_height_density = 0.12 * fog_bank
		env.fog_density += fog_bank * 0.0075
		env.fog_sky_affect = fog_bank * 0.6
		env.fog_light_color = env.fog_light_color.lerp(Color("dfe6ea").lerp(NIGHT_LOW, 1.0 - day), fog_bank * 0.7)
		env.volumetric_fog_enabled = false
		SeasonSky.dress(env, _sky, day, dusk, rain)
		_storm(rain, day)
		_only_stars(day)
		_far_sea(camera_at.y)
		_go_under_rock(cover, true)
		return
	if dry and not glass:
		# Air, below the level of the sea: a cave or a dug room.
		RenderingServer.global_shader_parameter_set("daylight", 0.0)
		_go_under_rock(1.0, true)
		return
	var light := exp(-depth * 0.06) * lerpf(0.22, 1.0, day)
	RenderingServer.global_shader_parameter_set("daylight", light)
	# More from the sun and less from all sides, so things have a light and a dark side.
	sun.light_energy = 1.15 * light
	sun.light_color = sun.light_color.lerp(Color("c4e8d8"), 0.38 * smoothstep(0.0, 14.0, depth) * day)        # the red goes first
	env.ambient_light_color = Color("bcdcd8").lerp(Color("3f63a6"), smoothstep(2.0, 38.0, depth)).lerp(Color("3a5aa8"), 1.0 - day)
	env.ambient_light_energy = 0.15 + 0.48 * light + night_eyes
	Undersea.dress(env, depth, day, dusk)
	env.fog_density *= 1.0 - 0.45 * minf(night_eyes * 2.0, 1.0)
	if mask_clarity and not dry:
		env.fog_density *= 0.59
		env.ambient_light_energy += 0.09
		env.fog_light_color = env.fog_light_color.lerp(Color("5285a7"), 0.13)
	# Thin haze deep down, and at night right up to the top, so lamps get a cone and glowing
	# things a halo.
	var gloom := maxf(smoothstep(8.0, 25.0, depth), (1.0 - smoothstep(0.08, 0.45, day)) * smoothstep(0.0, 1.5, depth) * 0.85)
	env.volumetric_fog_enabled = gloom > 0.001 and Settings.now.haze
	env.volumetric_fog_density = 0.02 * gloom
	if mask_clarity and not dry:
		env.volumetric_fog_density *= 0.72
	env.volumetric_fog_albedo = Color("8fb8d8")
	_go_under_rock(cover, false)


## From high up you look past the end of the sea. What shows there, under the horizon, has the
## colour of the haze the sea ends in, so it goes on as far as you can see.
func _far_sea(high: float) -> void:
	var much := smoothstep(4.0, 16.0, high)
	if much <= 0.0:
		return
	_sky.ground_horizon_color = _sky.ground_horizon_color.lerp(env.fog_light_color, much)
	_sky.ground_bottom_color = _sky.ground_bottom_color.lerp(env.fog_light_color, much)


## A light shower leaves the sky as it is. In a heavy one it hangs dark and low, and only along the
## horizon, behind the rain, there's light left (shaders/storm_sky.gdshader draws the clouds).
func _storm(rain: float, day: float) -> void:
	var heavy := smoothstep(0.55, 0.92, rain)
	veiled = 1.0 - 0.66 * heavy
	if heavy <= 0.0:
		return
	var light := lerpf(0.16, 1.0, day)
	_sky.sky_top_color = _sky.sky_top_color.lerp(Color(0.27, 0.33, 0.40) * light, heavy)
	_sky.sky_horizon_color = _sky.sky_horizon_color.lerp(Color(0.64, 0.70, 0.72) * light, heavy * 0.92)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.ground_bottom_color = _sky.ground_bottom_color.lerp(Color(0.20, 0.27, 0.32) * light, heavy)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.54, 0.61, 0.65) * light, heavy * 0.9)
	env.fog_density += heavy * 0.0010
	env.ambient_light_color = env.ambient_light_color.lerp(Color(0.52, 0.60, 0.70), heavy * 0.8)
	env.ambient_light_energy *= 1.0 - 0.18 * heavy
	sun.light_energy *= veiled
	RenderingServer.global_shader_parameter_set("daylight", light * (1.0 - 0.22 * heavy))


## Far from every lamp, when our eyes are used to it, the night sky is nearly black behind the stars.
func _only_stars(day: float) -> void:
	var much := starlit * (1.0 - day)
	if much <= 0.0:
		return
	_sky.sky_top_color = _sky.sky_top_color.lerp(Color("060a1e"), much)
	_sky.sky_horizon_color = _sky.sky_horizon_color.lerp(Color("172344"), much)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	env.fog_light_color = env.fog_light_color.lerp(Color("172344"), much)
	env.ambient_light_energy *= 1.0 - 0.30 * much
	sun.light_energy *= 1.0 - 0.35 * much


## Inside the Coconut the air is clear and warm, at any depth. The light is that of the water
## outside, and the windows draw the water themselves (shaders/coco_glass.gdshader), so half a
## window can be under the waves. Floating, our eyes go up and down past the waterline: it all
## changes slowly from one to the other.
func aboard(camera_at: Vector3, cover: float, rain: float) -> void:
	var level := Ocean.height(camera_at.x, camera_at.z)
	var deep := level - camera_at.y
	apply(Vector3(camera_at.x, level + 1.0, camera_at.z), true, cover, false, rain)
	var above := [sun.light_energy, env.ambient_light_color, env.ambient_light_energy, env.fog_light_color, env.fog_density, env.fog_sky_affect]
	apply(Vector3(camera_at.x, level - maxf(deep, 0.5), camera_at.z), true, cover, true, rain)
	CocoModel.water_is(Undersea.ahead, Undersea.thickness * 0.45)
	var w := smoothstep(-0.4, 2.2, deep)
	sun.light_energy = lerpf(above[0], sun.light_energy, w)
	env.ambient_light_color = (above[1] as Color).lerp(env.ambient_light_color, w).lerp(Color("ffe6c4"), 0.60 - 0.34 * CocoLooks.hush)
	env.ambient_light_energy = clampf(lerpf(above[2], env.ambient_light_energy, w), 0.30, 0.72) * (1.0 - 0.42 * CocoLooks.hush)
	env.fog_light_color = above[3]
	env.fog_density = float(above[4]) * (1.0 - w)
	env.fog_sky_affect = float(above[5]) * (1.0 - w)
	Undersea.leave()
	env.volumetric_fog_enabled = false
	depth = deep


## Takes the daylight away with the amount of rock overhead.
func _go_under_rock(cover: float, air: bool) -> void:
	if cover <= 0.0:
		return
	sun.light_energy *= 1.0 - cover
	env.ambient_light_color = env.ambient_light_color.lerp(Color("b7a6c4"), cover)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.34 + night_eyes, cover)
	env.fog_light_color = env.fog_light_color.lerp(Color("1c1a2c") if air else Color("0a2236"), cover)
	if air:
		env.fog_density = lerpf(env.fog_density, 0.012, cover)
		env.volumetric_fog_enabled = false
	else:
		env.fog_density = lerpf(env.fog_density, 0.034, cover)          # in a flooded cave there's no veil


## All round, also under the horizon, as they turn. See StarData.
func _make_stars() -> void:
	star_mat = ShaderMaterial.new()
	star_mat.shader = preload("res://shaders/star_glow.gdshader")
	stars.mesh = StarData.field()
	stars.material_override = star_mat
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stars)
