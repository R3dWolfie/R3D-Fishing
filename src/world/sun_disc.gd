class_name SunDisc
extends MeshInstance3D
## The sun one sees. Where the light comes from is Mood's business: it never gets lower than twelve
## degrees, or the shadows would be as long as the island. This one goes down into the sea in the evening
## and comes out of it in the morning, bigger and redder the lower it is.

const SETS := -5.0                   # so many degrees under the horizon it's gone
const LOW_CORE := Color("ffb066")
const LOW_SHINE := Color("ff8f5c")
const HIGH_CORE := Color("fff4d2")
const HIGH_SHINE := Color("fffaf0")

var _look := ShaderMaterial.new()


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh = quad
	_look.shader = preload("res://shaders/sun_disc.gdshader")
	_look.render_priority = -100                    # before the sea, the clouds and everything else one sees through
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	layers = HookView.NOT_OURS                      # not in the little picture from under water


## How many degrees over the horizon it is drawn. `s` is Clock.sun(), `light` how high the light stands.
static func high(s: float, light: float) -> float:
	return lerpf(SETS, light, smoothstep(-0.10, 0.36, s))


func follow(light: DirectionalLight3D, s: float, tint: Color, much: float) -> void:
	var up := high(s, -light.rotation_degrees.x)
	visible = much > 0.01 and up > SETS + 0.5
	if not visible:
		return
	var low := 1.0 - smoothstep(3.0, 38.0, up)
	_look.set_shader_parameter("to_sun", Basis.from_euler(Vector3(deg_to_rad(-up), light.rotation.y, 0.0)).z)
	_look.set_shader_parameter("wide", tan(deg_to_rad(lerpf(2.1, 4.3, low))))
	_look.set_shader_parameter("core", HIGH_CORE.lerp(LOW_CORE, low) * tint)
	_look.set_shader_parameter("shine", HIGH_SHINE.lerp(LOW_SHINE, low) * tint)
	_look.set_shader_parameter("strong", much)
