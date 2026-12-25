class_name GreatFar
extends Node3D
## Some evenings after that night, for whoever looks southwest just then: far out beside the gate she leaps, and
## all of her goes through the air behind her head. Nobody says a word about it. Only to look at, on every
## screen by itself, and gone after half a minute.

const PACE := 96.0                   # metres a second
const FALLS := 7.0                   # seconds until her head hits the water again: that's what one hears
const ARC := [Vector3(-470, -84, 0), Vector3(-350, -72, 0), Vector3(-215, -26, 0), Vector3(-105, 70, 0), Vector3(0, 116, 0), Vector3(105, 70, 0), Vector3(215, -26, 0), Vector3(350, -72, 0), Vector3(470, -84, 0)]
const OUT := 790.0                   # so far from home
const ASIDE := 0.47                  # and so far beside the gate, as one sees it from there

var world: World
var big := GreatBody.new(GreatBody.BIG)
var t := -0.5
var _path := GreatPath.new(ARC, 8.0)
var _at := PackedVector4Array()
var _up := PackedVector4Array()
var _spray: Array = []               # [node, second, how big]


func _init(in_world: World) -> void:
	world = in_world
	name = "Far"


func _ready() -> void:
	var way := Vector3(SeaGate.AT.x, 0, SeaGate.AT.z).normalized().rotated(Vector3.UP, ASIDE)
	transform = Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way), way * OUT)
	_at.resize(GreatBody.BONES)
	_up.resize(GreatBody.BONES)
	big.coarse = true
	add_child(big)
	big.top_level = true
	big.global_transform = Transform3D.IDENTITY
	big.hide()
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color(1, 1, 1, 0.55))
	soft.gradient.set_color(1, Color(1, 1, 1, 0.0))
	# Water that goes up where she comes out and where she goes in.
	for i in 9:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.albedo_texture = soft
		mat.render_priority = 3
		var mi := MeshInstance3D.new()
		mi.mesh = QuadMesh.new()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.hide()
		add_child(mi)
		var in_ := i >= 4
		_spray.append([mi, (FALLS if in_ else begins()) + 0.35 * (i % 4), Vector3((178.0 if in_ else -178.0) + 16.0 * sin(i * 2.4), 0, 8.0 * cos(i * 1.7)), 0.8 + 0.25 * (i % 3)])


## The second her nose comes up.
static func begins() -> float:
	return FALLS - 390.0 / PACE


func _process(delta: float) -> void:
	if not big.ready_to_show():
		return
	t += delta
	show_state(t)
	if t > FALLS + (GreatMotion.LONG + 90.0) / PACE + 5.0:
		queue_free()


func show_state(now: float) -> void:
	# Her head has come as far as this along the way, and the rest follows.
	var head := _path.length() * 0.5 + (now - FALLS) * PACE + 195.0
	big.visible = now > begins() - 2.0
	var tail := head - GreatMotion.LONG
	for i in GreatBody.BONES:
		var s := head - (i - 1) * GreatMotion.GAP
		var p := global_transform * _path.at(s)
		var u := global_basis * (_path.up(s) if s > 0.0 and s < _path.length() else Vector3.UP)
		_at[i] = Vector4(p.x, p.y, p.z, 1.0)
		_up[i] = Vector4(u.x, u.y, u.z, 0.0)
	var way := global_basis * _path.way(head)
	var up := global_basis * (_path.up(head) if head > 0.0 and head < _path.length() else Vector3.UP)
	big.pose(Transform3D(Basis.looking_at(way, up), global_transform * _path.at(head)), _at, _up)
	var env := world.mood.env
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	big.air(env.fog_light_color.srgb_to_linear(), sky.sky_top_color.srgb_to_linear(), lerpf(0.0004, env.fog_density, 0.14), world.mood.depth > 0.0)
	var day := smoothstep(-0.12, 0.28, Clock.sun())
	var sun := world.mood.sun.light_color.srgb_to_linear() * world.mood.sun.light_energy * 1.9
	big.tell("MOON", world.mood.sun.global_basis.z)
	big.tell("MOONLIGHT", Vector3(0.58, 0.76, 1.0).lerp(Vector3(sun.r, sun.g, sun.b), day))
	big.lit = 1.15 - 0.35 * day
	big.tell("travel", 900.0)
	big.tell("pulse", fposmod(now, 5.0) / 5.0 * 1700.0)
	big.show_state(now)
	var pale := env.fog_light_color.lerp(Color.WHITE, 0.70)
	for row: Array in _spray:
		var mi: MeshInstance3D = row[0]
		var since := now - float(row[1])
		# As long as some of her comes out there, or goes in, water flies.
		var long := maxf((float(row[1]) + GreatMotion.LONG / PACE - now) / (GreatMotion.LONG / PACE), 0.0)
		var much := smoothstep(0.0, 0.5, since) * (0.35 + 0.65 * exp(-maxf(since, 0.0) * 0.7)) * smoothstep(-0.15, 0.10, long)
		mi.visible = much > 0.01
		var high := (44.0 + 34.0 * exp(-maxf(since - 0.8, 0.0) * 0.8)) * float(row[3]) * much
		mi.position = (row[2] as Vector3) + Vector3.UP * high * 0.22
		mi.scale = Vector3(high * 1.5, high * 1.7, 1.0)
		(mi.material_override as StandardMaterial3D).albedo_color = Color(pale.r, pale.g, pale.b, 0.95 * much)
