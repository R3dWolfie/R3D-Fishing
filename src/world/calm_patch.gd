class_name CalmPatch
extends Node3D
## One place at sea where the water lies still as glass, by night with the stars in it. It can be
## anywhere: the host says where, how far it reaches and when it comes and goes, by the world's
## clock, so everybody sees the same. Ocean.height() asks rough(), and
## shaders/calm_patch.gdshaderinc draws the same place. There's no wind in it either.
##
##     world.calm.lay(Vector2(30, -345), 200.0)     comes over the next eight seconds
##     world.calm.lift()                            and the waves come back

static var place := Vector4.ZERO      # x, z, how far it reaches, how much of it there is
static var near := 0.0                # how still it is where we look from
static var windless := 0.0            # the wind can go before the waves do

const STARS_COME := 9.0
const NONE := {"at": Vector2.ZERO, "reach": 1.0, "from": 0.0, "comes": 1.0, "until": INF, "goes": 1.0, "stars": INF, "low": Vector4.ZERO, "low_from": INF, "glim": INF, "flick": INF}

var world: World
var now := NONE.duplicate()
var shiver := 0.0                     # rings over the mirror round its middle
var _stars: MeshInstance3D
var _look: ShaderMaterial
var _out := 0.0                       # so much of the star dust can be seen
var _dust: StarDust
var _dust_low: StarDust


## How much of the usual waves there is at a spot: 1 outside, 0 in the middle.
static func rough(x: float, z: float) -> float:
	if place.w <= 0.0:
		return 1.0
	var dx := x - place.x
	var dz := z - place.y
	var a := atan2(dz, dx)
	var r := sqrt(dx * dx + dz * dz) / place.z + 0.045 * sin(a * 3.0 + 0.7) + 0.030 * sin(a * 5.0 - 1.9)
	return 1.0 - place.w * (1.0 - smoothstep(0.72, 1.04, r))


## Puts it there at once, without a clock. For pictures and tests.
static func put(at: Vector2, reach: float, much := 1.0) -> void:
	place = Vector4(at.x, at.y, maxf(reach, 0.1), clampf(much, 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("sea_calm", place)


func _ready() -> void:
	name = "Calm"
	process_priority = 80                 # after the camera has moved


func _exit_tree() -> void:
	reset()


func reset() -> void:
	now = NONE.duplicate()
	near = 0.0
	windless = 0.0
	shiver = 0.0
	_out = 0.0
	Mood.starlit = 0.0
	put(Vector2.ZERO, 1.0, 0.0)
	_tell_low(0.0, 0.0, 0.0)
	for node: Node3D in [_stars, _dust, _dust_low]:
		if node != null:
			node.visible = false


## Host: the water lies down round there. By night, from the world time `stars` on, very many small
## stars come out as well, over some seconds (StarDust). `low` is where it's a little darker (x, z, which way it's
## turned) from the second `low_from` on, `glim` and `flick` are world times, too.
func lay(at: Vector2, reach: float, comes := 8.0, more := {}) -> void:
	var next := NONE.duplicate()
	next.merge({"at": at, "reach": reach, "from": Clock.now, "comes": comes}, true)
	next.merge(more, true)
	_is.rpc(next)


## Host: the waves come back.
func lift(goes := 6.0) -> void:
	if there():
		var next := now.duplicate()
		next.until = Clock.now
		next.goes = goes
		_is.rpc(next)


func there() -> bool:
	return now.from > 0.0 or now.from < 0.0


func send_to(peer: int) -> void:
	if there():
		_is.rpc_id(peer, now)


@rpc("authority", "reliable", "call_local")
func _is(next: Dictionary) -> void:
	if float(next.get("from", 0.0)) == 0.0:
		reset()                           # none any more, at once
		return
	now = NONE.duplicate()
	now.merge(next, true)


func _process(_delta: float) -> void:
	if not there():
		if place.w > 0.0 or near > 0.0:
			_mirror()                     # somebody put() it there
		return
	show_state(Clock.now)


## Everything as it is at that world time.
func show_state(t: float) -> void:
	var come := smoothstep(0.0, 1.0, (t - float(now.from)) / maxf(now.comes, 0.01))
	var gone := smoothstep(0.0, 1.0, (t - float(now.until)) / maxf(now.goes, 0.01)) if is_finite(now.until) else 0.0
	if gone >= 1.0:
		reset()
		return
	# It begins in the middle and runs outwards.
	var reach := float(now.reach)
	put(now.at, exp(lerpf(log(minf(24.0, reach * 0.3)), log(reach), come)), smoothstep(0.0, 0.35, come) * (1.0 - gone))
	_out = clampf((t - float(now.stars)) / STARS_COME, 0.0, 1.0) * (1.0 - gone) if is_finite(now.stars) else 0.0
	Mood.starlit = smoothstep(0.0, 0.8, _out) * near
	var dark := smoothstep(0.0, 5.0, t - float(now.low_from)) * (1.0 - gone) if is_finite(now.low_from) else 0.0
	var lit := smoothstep(0.0, 2.2, t - float(now.glim)) * (1.0 - gone) if is_finite(now.glim) else 0.0
	_tell_low(dark, lit, 1.0 - flick_at(t - float(now.flick)) if is_finite(now.flick) else 1.0)
	_mirror()


## 1 while it's out, for a moment.
static func flick_at(since: float) -> float:
	return smoothstep(0.0, 0.16, since) * (1.0 - smoothstep(0.34, 0.72, since))


func _tell_low(dark: float, lit: float, open: float) -> void:
	var low: Vector4 = now.low
	RenderingServer.global_shader_parameter_set("sea_calm_low", Vector4(low.x, low.y, low.z, dark))
	RenderingServer.global_shader_parameter_set("sea_calm_glim", Vector4(lit, open, 0, 0))


## The stars in it, and how still it is round our eyes.
func _mirror() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		var me := world.me if world != null else null
		near = 1.0 - rough(me.global_position.x, me.global_position.z) if me != null else 0.0
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	near = 1.0 - rough(eye.x, eye.z)
	var mood: Mood = get_parent().get_node_or_null("Mood")
	var on := mood != null and place.w > 0.3 and mood.star_glow > 0.02 and eye.y > Ocean.level.x and Vector2(eye.x - place.x, eye.z - place.y).length() < place.z + 260.0
	if _stars == null:
		if not on:
			return
		_look = ShaderMaterial.new()
		_look.shader = preload("res://shaders/calm_stars.gdshader")
		_look.render_priority = 3             # after the water they lie in
		_stars = MeshInstance3D.new()
		_stars.mesh = mood.stars.mesh
		_stars.material_override = _look
		_stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stars.extra_cull_margin = 16000.0
		add_child(_stars)
	_stars.visible = on
	if _dust == null and _out > 0.0:
		_dust = StarDust.new()
		add_child(_dust)
		_dust_low = StarDust.new(true)
		add_child(_dust_low)
	if _dust != null:
		_dust.out = _out
		_dust.show_state(mood, eye, mood.star_glow)
		_dust_low.out = _out if on else 0.0
		_dust_low.show_state(mood, eye, mood.star_glow * place.w, Ocean.level.x, Vector4(place.x, place.y, shiver, 0))
	if not on:
		return
	_stars.global_transform = Transform3D(mood.stars.basis, eye)
	_look.set_shader_parameter("glow_strength", mood.star_glow * place.w)
	_look.set_shader_parameter("rows", mood.star_mat.get_shader_parameter("rows"))
	_look.set_shader_parameter("level", Ocean.level.x)
	_look.set_shader_parameter("shiver", Vector4(place.x, place.y, shiver, 0))
