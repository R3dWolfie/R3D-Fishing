class_name Mood
extends Node3D
## Sky, sun and fog. Everything shifts with how deep this player's camera is.

const SURFACE_FOG := Color("bfe3ee")
const SHALLOW_FOG := Color("2f9aa6")
const MID_FOG := Color("0d4a6b")
const DEEP_FOG := Color("030a18")

var env := Environment.new()
var sun := DirectionalLight3D.new()
var depth := 0.0


func _ready() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("5aa9d6")
	sky_mat.sky_horizon_color = Color("ffe3bd")
	sky_mat.ground_horizon_color = Color("ffe3bd")
	sky_mat.ground_bottom_color = Color("3b8ba0")
	sky_mat.sky_curve = 0.18
	var sky := Sky.new()
	sky.sky_material = sky_mat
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
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_color = Color("ffe9c7")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	apply(Vector3(0, 5, 0))


func apply(camera_at: Vector3) -> void:
	depth = Ocean.height(camera_at.x, camera_at.z) - camera_at.y
	if depth <= 0.0:
		RenderingServer.global_shader_parameter_set("daylight", 1.0)
		sun.light_energy = 1.15
		env.ambient_light_color = Color("a9c9e8")
		env.ambient_light_energy = 0.75
		env.fog_light_color = SURFACE_FOG
		env.fog_density = 0.0016
		env.fog_sky_affect = 0.0
		env.volumetric_fog_enabled = false
		return
	var light := exp(-depth * 0.06)
	RenderingServer.global_shader_parameter_set("daylight", light)
	sun.light_energy = 0.9 * light
	env.ambient_light_color = Color("7fc6d8").lerp(Color("3a5c9a"), smoothstep(0.0, 35.0, depth))
	env.ambient_light_energy = 0.07 + 0.85 * light
	var fog := SHALLOW_FOG.lerp(MID_FOG, smoothstep(0.0, 16.0, depth)).lerp(DEEP_FOG, smoothstep(14.0, 42.0, depth))
	env.fog_light_color = fog
	env.fog_density = lerpf(0.024, 0.042, smoothstep(0.0, 45.0, depth))
	env.fog_sky_affect = 1.0
	# Thin haze deep down, so lamps and glowing things get a halo.
	env.volumetric_fog_enabled = depth > 8.0
	env.volumetric_fog_density = 0.02 * smoothstep(8.0, 25.0, depth)
	env.volumetric_fog_albedo = Color("8fb8d8")
