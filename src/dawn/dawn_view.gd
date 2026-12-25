class_name DawnView
extends Node3D
## What there is to see and hear while a world begins: the light far off, gulls that fly home, a
## fish that jumps, many that dart away, one short line of words now and then, and all the sounds
## that belong to the small boat. Each computer draws it for itself from what the host has said.

const GULLS := 4
const SHOAL := 96
const SOUNDS := ["dawn_oar1", "dawn_oar2", "dawn_flap", "dawn_rush", "dawn_out", "dawn_low", "dawn_gulls", "dawn_aboard"]       # the ones Sfx plays
const LOOPS := {"planks": "Nature", "wind": "Nature", "rattle": "Effects", "tune": "Music", "shore": "Nature"}
const JUMP_EVERY := 8.5
const JUMP := 1.25
const DART_LONG := 5.0

var dawn: Dawn
var _layer := CanvasLayer.new()
var _black := ColorRect.new()
var _line: Label
var _skip: Label
var _ring := HoldRing.new()
var _dark := 0.0
var _dark_from := 0.0                     # opening our eyes at the very start
var _said := ""
var _said_left := 0.0
var _loops := {}
var _level := {}
var _light: MeshInstance3D
var _gulls: Array[Node3D] = []
var _gulls_off := 0.0
var _fish: MeshInstance3D                 # the one that jumps, or lies on the boards
var _dart: MultiMeshInstance3D
var _dart_skin: ShaderMaterial
var _dart_from := Vector3.INF
var _jumped := -1
var _wet := false
var _heard := {}
var _stroke := 0.0
var _climbing := {}                       # who -> seconds since they took hold of the side
var _thrown: Array = []                   # [node, from, to, seconds]
var _night := 0.0
var _drip := 4.0
var _clouds := 1.0
var _shone := false
static var _gull: Array[ArrayMesh] = []
var _going := -1.0                        # seen once more, and nearly over


func _ready() -> void:
	process_priority = 85                    # after everybody has moved, before the rings are drawn
	_layer.layer = 12
	add_child(_layer)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.color = Color(0.004, 0.006, 0.016, 0.0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)
	_line = UiKit.label("", 27, UiKit.FOAM)
	_line.set_anchors_preset(Control.PRESET_FULL_RECT)
	_line.anchor_top = 0.80
	_line.anchor_bottom = 0.80
	_line.offset_left = 60
	_line.offset_right = -60
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_line)
	_skip = UiKit.label("", 18, Color(UiKit.FOAM, 0.75))
	_skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.offset_left = -420
	_skip.offset_right = -24
	_skip.offset_top = -42
	_skip.offset_bottom = -16
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_skip)
	_layer.add_child(_ring)
	_ring.show_value(-1.0)
	var look := UiKit.theme()
	for c in _layer.get_children():
		(c as Control).theme = look
	_layer.visible = false
	for key: String in LOOPS:
		var p := AudioStreamPlayer.new()
		p.bus = LOOPS[key]
		p.volume_db = -60.0
		add_child(p)
		_loops[key] = p
		_level[key] = 0.0


func rest() -> void:
	if not Net.active:
		_going = -1.0
	_said = ""
	_said_left = 0.0
	_heard.clear()
	_climbing.clear()
	_night = 0.0
	_dart_from = Vector3.INF
	_jumped = -1
	_gulls_off = 0.0
	for row: Array in _thrown:
		row[0].queue_free()
	_thrown.clear()
	for node: Node3D in _gulls + [_light, _fish, _dart]:
		if node != null:
			node.queue_free()
	_gulls.clear()
	_light = null
	_fish = null
	_dart = null
	for key: String in _level:
		_level[key] = 0.0
	_show_clouds(1.0)
	if _shone:
		_shone = false
		dawn.world.ocean.mat.set_shader_parameter("lantern_glow", 0.0)


## A new part of it begins.
func part(was: Dawn.Step, to: Dawn.Step) -> void:
	if was == Dawn.Step.NONE:
		_night = _night_at(to, dawn.at())
		_make_far()
		if DisplayServer.get_name() != "headless":
			StarDust.field()                  # now, while it's dark, and not when they come out
	match to:
		Dawn.Step.ROW:
			say(_row_words(), 13.0)
		Dawn.Step.FISH:
			if was != to:
				_jumped = -1
				say("Hold %s to cast. Press it again when the float goes under" % Controls.key("reel"), 14.0)
		Dawn.Step.AFTER, Dawn.Step.HUSH:
			_said_left = minf(_said_left, 0.6)


func _row_words() -> String:
	if dawn.boat.rider(dawn.world.me.id) > 0:
		return "Look round with the mouse. Look at the stick and press %s to steer" % Controls.key("interact")
	return "Look round with the mouse. %s goes ahead, %s and %s steer" % [Controls.key("forward"), Controls.key("left"), Controls.key("right")]


func say(text: String, seconds: float) -> void:
	_said = text
	_said_left = seconds


func open_eyes(seconds: float) -> void:
	_dark_from = seconds


func climbs(peer: int) -> void:
	_climbing[peer] = 0.0
	var p: Player = dawn.world.players.get(peer)
	if p != null and dawn.boat != null:
		Sfx.play_at("dawn_aboard", dawn.boat.global_position, -3.0, 1.0, 30.0)
		WaterLooks.splash(self, dawn.boat.global_position + dawn.boat.global_basis * Vector3(1.2, 0.1, 0.1), 2.0)
	if p != null and p.local:
		_dark_from = 1.2


## Somebody lets a fish go: from their paws in a small bow over the side.
func toss(peer: int, species: int) -> void:
	var p: Player = dawn.world.players.get(peer)
	if p == null:
		return
	var way := p.look_basis() * Vector3.FORWARD
	way.y = 0.0
	var node := _one_fish(species, 0.55)
	var to := p.global_position + way.normalized() * 2.6
	to.y = 0.0
	_thrown.append([node, p.eye() + way.normalized() * 0.7 + Vector3.DOWN * 0.25, to, 0.0])


func _one_fish(species: int, size: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = FishMesh.get_mesh(species)
	mi.material_override = FishLook.skin()
	FishMesh.animate(mi, species)
	mi.set_instance_shader_parameter("swim_amount", 0.16)
	mi.scale = Vector3.ONE * size
	add_child(mi)
	return mi


func _make_far() -> void:
	if _light != null:
		return
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.width = 64
	soft.height = 64
	soft.gradient = Gradient.new()
	soft.gradient.offsets = PackedFloat32Array([0.0, 0.16, 0.32, 1.0])
	soft.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 0.95, 0.8, 0.95), Color(1, 0.78, 0.46, 0.26), Color(1, 0.70, 0.38, 0.0)])
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.albedo_texture = soft
	skin.albedo_color = Color(1.9, 1.45, 0.85)
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	skin.disable_fog = true
	skin.render_priority = 4
	var quad := QuadMesh.new()
	quad.size = Vector2(9.5, 9.5)
	_light = MeshInstance3D.new()
	_light.mesh = quad
	_light.material_override = skin
	_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_light)
	_light.global_position = Dawn.HOME + Vector3.UP * 5.2
	var paint := Scenery.material()
	if _gull.is_empty():
		_gull = gull()
	for i in GULLS:
		var node := Node3D.new()
		for shape: ArrayMesh in _gull:
			var mi := MeshInstance3D.new()
			mi.mesh = shape
			mi.material_override = paint
			node.add_child(mi)
		add_child(node)
		_gulls.append(node)


## Its body and its two wings.
static func gull() -> Array[ArrayMesh]:
	var k := Soft.new()
	k.ball(Vector3.ZERO, Vector3(0.12, 0.11, 0.30), Color("fbf8f2"))
	k.ball(Vector3(0, 0.05, -0.27), Vector3(0.085, 0.08, 0.10), Color("fbf8f2"))
	k.drop(Vector3(0, 0.04, -0.33), Vector3(0, 0.02, -0.48), 0.030, 0.026, Color("f7a53a"))
	k.drop(Vector3(0, 0.02, 0.20), Vector3(0, 0.03, 0.48), 0.10, 0.03, Color("e3e6ea"), true, Vector3.UP)
	var out: Array[ArrayMesh] = [k.commit()]
	for s: float in [-1.0, 1.0]:
		var w := Soft.new()
		w.drop(Vector3(0.04 * s, 0, 0.02), Vector3(0.62 * s, 0.02, -0.02), 0.14, 0.03, Color("eef0f2"), true, Vector3.UP)
		w.drop(Vector3(0.50 * s, 0.02, -0.02), Vector3(1.08 * s, 0.0, 0.12), 0.10, 0.022, Color("aab4bf"), false, Vector3.UP)
		out.append(w.commit())
	return out


## One of the many that dart off.
static func small_fish() -> ArrayMesh:
	var kit := Soft.new()
	kit.ball(Vector3(0, 0, -0.02), Vector3(0.055, 0.075, 0.19), Color("5f8fae"))
	kit.ball(Vector3(0, -0.022, -0.02), Vector3(0.052, 0.058, 0.175), Color("dff0f2"))
	kit.drop(Vector3(0, 0, 0.13), Vector3(0, 0.085, 0.29), 0.05, 0.02, Color("4f7d9c"), true, Vector3.RIGHT)
	kit.drop(Vector3(0, 0, 0.13), Vector3(0, -0.075, 0.28), 0.05, 0.02, Color("4f7d9c"), true, Vector3.RIGHT)
	kit.drop(Vector3(0, 0.05, -0.02), Vector3(0, 0.12, 0.07), 0.05, 0.015, Color("4f7d9c"), false, Vector3.RIGHT)
	for s: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.043 * s, 0.018, -0.13), Vector3.ONE * 0.016, Color("20242c"), Basis.IDENTITY, 5)
	return kit.commit()


# ------------------------------------------------------------------ every picture

func _process(delta: float) -> void:
	var on := dawn.running() and dawn.boat != null and dawn.world.me != null
	var mine := dawn.bare
	_layer.visible = mine or _dark > 0.01 or _going >= 0.0
	_show_words(delta, mine)
	_sounds(delta, on and mine)
	if not on:
		return
	var t := dawn.at()
	var boat := dawn.boat
	# The evening goes over into the night at its own pace.
	_night = move_toward(_night, _night_at(dawn.step, t), delta * 0.085)
	Mood.night_held = _night if mine else 0.0
	var calm := smoothstep(0.0, 3.6, t) if dawn.step == Dawn.Step.HUSH else float(dawn.step > Dawn.Step.HUSH)
	CalmPatch.windless = calm if mine else 0.0
	boat.wind = 1.0 - calm
	boat.lit = 1.0 - smoothstep(Dawn.LAMP_OUT, Dawn.LAMP_OUT + 1.3, t) if dawn.step == Dawn.Step.HUSH else float(dawn.step < Dawn.Step.HUSH)
	var hum := 0.0
	if dawn.step == Dawn.Step.STILL:
		hum = smoothstep(Dawn.HUM + 0.6, Dawn.HUM + 3.0, t)
	elif dawn.step == Dawn.Step.DARK and not dawn.more.get("skipped", false):
		hum = 1.0 - smoothstep(3.0, 5.0, t)
	boat.stir = hum
	dawn.world.calm.shiver = 0.5 * hum
	_show_clouds(1.0 - smoothstep(0.25, 0.60, _night))
	if mine:
		# Names hang in front of the stars.
		for peer: int in boat.crew:
			var p: Player = dawn.world.players.get(peer) if peer > 0 else null
			if p != null and not p.local and dawn.step >= Dawn.Step.HUSH:
				p._name_tag.visible = false
		_shine()
	_far_things(delta, t, calm)
	_jumping(delta, t)
	_darting(t)
	_throw(delta)
	_climb(delta)


static func _night_at(step: Dawn.Step, t: float) -> float:
	match step:
		Dawn.Step.ROW: return 0.0
		Dawn.Step.FISH: return 0.16 * smoothstep(4.0, 45.0, t)
		Dawn.Step.AFTER: return lerpf(0.16, 0.66, smoothstep(0.0, 8.0, t))
	return 0.72


func _show_clouds(much: float) -> void:
	if is_equal_approx(much, _clouds):
		return
	_clouds = much
	for cloud: Node3D in get_tree().get_nodes_in_group("clouds"):
		if not cloud.has_meta("size"):
			cloud.set_meta("size", cloud.scale)
		cloud.visible = much > 0.03
		cloud.scale = (cloud.get_meta("size") as Vector3) * maxf(much, 0.03)


func _show_words(delta: float, mine: bool) -> void:
	_said_left -= delta
	var me := dawn.world.me
	if mine and me != null and dawn.running():
		if dawn.step == Dawn.Step.ROW:
			_said = _row_words()                  # somebody else may have the stick by now
		# It has said what it's for: whoever does it already needn't read it any longer.
		if dawn.step == Dawn.Step.ROW and dawn.boat.rowed > 3.0 and dawn.boat.crew[0] == me.id:
			_said_left = minf(_said_left, 1.5)
		if dawn.step == Dawn.Step.FISH and me.line in [Player.Line.BITE, Player.Line.FIGHT]:
			_said_left = minf(_said_left, 0.3)
	if _said_left > 0.0:
		_line.text = _said
	_line.modulate.a = move_toward(_line.modulate.a, float(_said_left > 0.0 and mine and not Controls.menu_open and not Controls.clean), delta * 1.6)
	var early := dawn.step == Dawn.Step.ROW and dawn.at() > 2.5 and dawn.at() < 16.0 or dawn.ring() >= 0.0 or dawn.wants.x > 0
	_skip.text = ("Hold %s to skip" if dawn.wants.x <= 0 else "%d of %d want to skip. Hold %%s too" % [dawn.wants.x, dawn.wants.y]) % Controls.key("up")
	_skip.modulate.a = move_toward(_skip.modulate.a, float(early and mine and not Controls.menu_open and not Controls.clean), delta * 1.5)
	_ring.show_value(dawn.ring() if mine else -1.0)
	# Eyes shut.
	_dark_from = maxf(_dark_from - delta, 0.0)
	var dark := smoothstep(0.0, 1.8, _dark_from)
	if dawn.step == Dawn.Step.DARK:
		dark = smoothstep(0.0, 0.9 if dawn.more.get("skipped", false) else 3.4, dawn.at())
	dark = maxf(dark, dawn.beach.shut())
	_dark = dark if mine else move_toward(_dark, 0.0, delta)
	if _going >= 0.0:
		_going += delta
		_dark = smoothstep(6.0, 7.5, _going)
		if _going > 7.7:
			_going = -1.0
			Net.leave.call_deferred()
	_black.color.a = _dark


## The lamp lies on the water in a long broken streak, like every lantern at sea.
func _shine() -> void:
	var mat := dawn.world.ocean.mat
	var lamp: Node3D = dawn.boat.parts.lamp.light
	var spots := PackedVector3Array([lamp.global_position])
	while spots.size() < 8:
		spots.append(Vector3(0, -900, 0))
	mat.set_shader_parameter("lanterns", spots)
	mat.set_shader_parameter("lantern_glow", dawn.boat.lit * smoothstep(0.35, 0.95, 1.0 - Ocean.daytime(dawn.world.mood)) * 1.25)
	_shone = true


## The light at home, and gulls on their way there: that's where to go.
func _far_things(delta: float, t: float, calm: float) -> void:
	var skin := _light.material_override as StandardMaterial3D
	var there := 1.0 - (smoothstep(8.0, 12.0, t) if dawn.step == Dawn.Step.HUSH else float(dawn.step > Dawn.Step.HUSH))
	skin.albedo_color.a = there * (0.90 + 0.10 * sin(Ocean.clock * 1.1))
	_light.visible = there > 0.01
	if dawn.step >= Dawn.Step.AFTER:
		_gulls_off += delta * 7.0
	var from := dawn.boat.global_position
	var to := Dawn.HOME - from
	to.y = 0.0
	to = to.normalized()
	var side := to.cross(Vector3.UP)
	for i in _gulls.size():
		var g := _gulls[i]
		var now := Ocean.clock * 0.16 + i * 1.9
		var at := from + to * (26.0 + 9.0 * i + 13.0 * sin(now) + _gulls_off) + side * (15.0 * cos(now * 0.83) + 3.0 * i - 4.0) + Vector3.UP * (7.0 + 1.6 * i + 1.3 * sin(now * 1.7))
		if not g.has_meta("at"):
			g.set_meta("at", at)
		var was: Vector3 = g.get_meta("at")
		at = was.lerp(at, 1.0 - exp(-1.5 * delta))
		g.set_meta("at", at)
		var way := at - was
		if way.length_squared() > 0.000001:
			var want := Basis.looking_at(way.normalized(), Vector3.UP)
			g.basis = g.basis.orthonormalized().slerp(want, 1.0 - exp(-3.0 * delta))
		g.position = at
		g.visible = _gulls_off < 260.0 and calm < 0.99
		var beat := sin(Ocean.clock * (5.2 + 0.4 * i) + i) * smoothstep(-0.25, 0.45, sin(Ocean.clock * 0.45 + i * 2.0)) * 0.50 + 0.12
		g.get_child(1).rotation.z = -beat
		g.get_child(2).rotation.z = beat


## Beside the boat, again and again, until somebody throws a line. And once right into it.
func _jumping(delta: float, t: float) -> void:
	if dawn.step != Dawn.Step.FISH:
		if _fish != null:
			_fish.visible = false
		return
	if _fish == null:
		_fish = _one_fish(FishDB.ids().find(Dawn.EASY), 0.62)
	var boat := dawn.boat
	var hop := float(dawn.more.get("hop", INF))
	if is_finite(hop):
		_aboard(Clock.now - hop, float(dawn.more.get("off", INF)))
		return
	var n := int(t / JUMP_EVERY)
	var into := (t - n * JUMP_EVERY) / JUMP
	_fish.visible = into < 1.0 and (n == 0 or dawn.world.me.line == Player.Line.NONE) and not dawn.caught
	if not _fish.visible:
		return
	if n != _jumped:
		_jumped = n
		# Where one is looking anyway, first on one side, then on the other.
		var me := dawn.world.me
		var a := me.yaw + (0.42 if n % 2 == 0 else -0.5)
		var ahead := Vector3(-sin(a), 0, -cos(a))
		var from := boat.global_position + ahead * (4.6 + 0.8 * (n % 3))
		_fish.set_meta("from", from)
		_fish.set_meta("way", ahead.cross(Vector3.UP) * (1.0 if n % 2 == 0 else -1.0))
		_plunge(from, -7.0)
		_wet = false
	var from: Vector3 = _fish.get_meta("from")
	var way: Vector3 = _fish.get_meta("way")
	_bow(_fish, from, from + way * 2.5, into, 1.35)
	if into > 0.93 and not _wet:
		_wet = true
		_plunge(from + way * 2.5, -5.0)


## One jump from one place to another: nose first out of the water and nose first in again.
func _bow(node: Node3D, from: Vector3, to: Vector3, part_: float, high: float) -> void:
	var at := from.lerp(to, part_)
	var low := lerpf(from.y if from.y > 0.3 else Ocean.height(at.x, at.z), to.y if to.y > 0.3 else Ocean.height(at.x, at.z), part_)
	at.y = low - 0.10 + high * 4.0 * part_ * (1.0 - part_)
	var way := (to - from) + Vector3.UP * high * 4.0 * (1.0 - 2.0 * part_)
	node.global_transform = Transform3D(Basis.looking_at(way.normalized(), Vector3.UP).scaled(node.scale), at)
	node.set_instance_shader_parameter("swim_phase", Ocean.clock * 21.0)


func _plunge(at: Vector3, db: float) -> void:
	at.y = Ocean.height(at.x, at.z)
	Sfx.play_at("splash", at, db, randf_range(1.15, 1.35), 40.0)
	WaterLooks.splash(self, at + Vector3.UP * 0.05, 1.5)


## It lands on the bundle, wriggles there for a while and gets back out by itself, or with some help.
func _aboard(here: float, off: float) -> void:
	var hull: Transform3D = dawn.boat.drawn()
	var spot := hull * Vector3(0.18, 0.545, -0.52)
	var side := hull * Vector3(2.7, 0.0, 0.2)
	_fish.visible = true
	if here < JUMP:
		if not _heard.has("hop"):
			_heard["hop"] = true
			_plunge(side, -4.0)
		_bow(_fish, side, spot, here / JUMP, 1.5)
		return
	if Clock.now > off:
		var into := (Clock.now - off) / JUMP
		_bow(_fish, spot, hull * Vector3(-2.8, 0.0, -0.3), minf(into, 1.0), 1.5)
		if into >= 1.0:
			_fish.visible = false
			if not _heard.has("off"):
				_heard["off"] = true
				_plunge(hull * Vector3(-2.8, 0.0, -0.3), -5.0)
		return
	if not _heard.has("thump"):
		_heard["thump"] = true
		Sfx.play_at("walnut_wood", spot, -8.0, 1.5, 20.0)
	var fit := smoothstep(0.1, 0.8, sin(here * 4.3))
	var turn := hull.basis * Basis(Vector3.UP, 1.1 + 0.5 * sin(here * 1.7)) * Basis(Vector3.BACK, 1.35)
	_fish.global_transform = Transform3D(turn.orthonormalized().scaled(Vector3.ONE * 0.62), spot + Vector3.UP * (0.10 * absf(sin(here * 11.0)) * fit))
	_fish.set_instance_shader_parameter("swim_phase", here * (6.0 + 20.0 * fit))
	_fish.set_instance_shader_parameter("swim_amount", 0.10 + 0.20 * fit)
	_fish.set_instance_shader_parameter("bend", 0.9 * sin(here * 13.0) * fit)
	if not _heard.has("drip%d" % int(here * 1.4)) and fit > 0.6:
		_heard["drip%d" % int(here * 1.4)] = true
		Sfx.play_at("plop", spot, -16.0, 1.6, 14.0)


## Everything that swims under us, off at once and all one way.
func _darting(t: float) -> void:
	var into := t - Dawn.DART if dawn.step == Dawn.Step.HUSH else INF
	if into < 0.0 or into > DART_LONG:
		if _dart != null:
			_dart.visible = false
		return
	if _dart == null:
		_make_dart()
	if not _dart_from.is_finite():
		_dart_from = dawn.boat.global_position
		Sfx.play_at("dawn_rush", _dart_from, 0.0, 1.0, 60.0)
	_dart.visible = true
	var a := float(dawn.more.get("way", 0.0))
	var way := Vector3(cos(a), 0, sin(a))
	_dart.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), Vector3(_dart_from.x, 0.0, _dart_from.z))
	_dart_skin.set_shader_parameter("since", into)
	# The ones right below the surface leave a line on it.
	for i in 7:
		var row := _dart.multimesh.get_instance_custom_data(i)
		var s := into - row.r * 1.9
		if s > 0.0 and s < 2.4:
			var along := -9.0 + s * (9.0 + 5.0 * row.g) + 2.2 * s * s
			var at := _dart.global_transform * Vector3((row.b - 0.5) * 11.0, 0, -along)
			if SeaRipples.now != null and SeaRipples.now.on:
				SeaRipples.now._add(Vector2(at.x, at.z), 0.17, 6.5, 0.12, Vector2(way.x, way.z) * 11.0, 0.10)


func _make_dart() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = small_fish()
	many.instance_count = SHOAL
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in SHOAL:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0.02 if i < 7 else rng.randf()))
	_dart = MultiMeshInstance3D.new()
	_dart.multimesh = many
	_dart_skin = ShaderMaterial.new()
	_dart_skin.shader = preload("res://shaders/dawn_dart.gdshader")
	_dart.material_override = _dart_skin
	_dart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dart.custom_aabb = AABB(Vector3(-20, -4, -60), Vector3(40, 6, 90))
	add_child(_dart)


func _throw(delta: float) -> void:
	for row: Array in _thrown.duplicate():
		row[3] += delta / 0.85
		_bow(row[0], row[1], row[2], minf(row[3], 1.0), 0.7)
		if row[3] >= 1.0:
			_plunge(row[2], -6.0)
			row[0].queue_free()
			_thrown.erase(row)


## Who comes later comes out of the water, over the side.
func _climb(delta: float) -> void:
	for peer: int in _climbing.keys():
		_climbing[peer] += delta
		if _climbing[peer] > 2.2:
			_climbing.erase(peer)
			continue
		var p: Player = dawn.world.players.get(peer)
		if p != null and not p.local:
			p._critter.position += p.global_basis.inverse() * _over_the_side(peer)


func _over_the_side(peer: int) -> Vector3:
	var t: float = _climbing.get(peer, 9.0)
	var boat := dawn.boat
	var side := 1.0 if boat.rider(peer) != 2 else -1.0
	var up := smoothstep(0.0, 1.25, t)
	var in_ := smoothstep(0.85, 2.0, t)
	return boat.global_basis * Vector3(side * 1.25 * (1.0 - in_), -1.15 * (1.0 - up) + 0.42 * sin(PI * in_), 0.0)


func eyes(p: Player) -> void:
	if _climbing.has(p.id) and dawn.boat != null:
		p.camera.global_position += _over_the_side(p.id)


# ------------------------------------------------------------------ what it sounds like

func _sounds(delta: float, on: bool) -> void:
	var want := {"planks": 0.0, "wind": 0.0, "rattle": 0.0, "tune": 0.0, "shore": 0.0}
	if dawn.beach.waking:
		want.shore = 1.0
	if on:
		var t := dawn.at()
		var boat := dawn.boat
		var still := CalmPatch.near
		want.planks = (0.55 + 0.45 * clampf(boat.motion.length() / DawnBoat.PACE, 0.0, 1.0)) * (1.0 - still)
		want.wind = (0.35 + 0.65 * clampf(boat.motion.length() / DawnBoat.PACE, 0.0, 1.0)) * (1.0 - CalmPatch.windless)
		want.rattle = boat.stir * float(dawn.step != Dawn.Step.DARK) * 0.8 + 0.3 * boat.stir
		want.tune = float(dawn.step in [Dawn.Step.ROW, Dawn.Step.FISH]) if dawn.at() > 1.5 or dawn.step == Dawn.Step.FISH else 0.0
		if dawn.world.me.line in [Player.Line.BITE, Player.Line.FIGHT]:
			want.tune *= 0.45
		_oar(boat)
		_once("gulls", dawn.step == Dawn.Step.ROW and t > 5.0, "dawn_gulls", -15.0, 1.06)
		_once("flap", dawn.step == Dawn.Step.HUSH and t > 0.8, "dawn_flap", -5.0)
		_once("out", dawn.step == Dawn.Step.HUSH and t > Dawn.LAMP_OUT, "dawn_out", -9.0)
		_once("hum", dawn.step == Dawn.Step.STILL and t > Dawn.HUM, "dawn_low", 0.0)
		if dawn.step == Dawn.Step.STILL and t < Dawn.HUM:
			# Nearly nothing: a drop runs off the paddle now and then.
			_drip -= delta
			if _drip <= 0.0:
				_drip = randf_range(2.6, 4.2)
				var at: Vector3 = (boat.parts.helm.blade as Node3D).global_position + boat.global_basis * Vector3(0, -0.5, 0.35)
				Sfx.play_at("drip", at, -12.0, randf_range(0.9, 1.15), 22.0)
				SeaRipples.touch(at, 0.16, -9.0)
	for key: String in want:
		var p: AudioStreamPlayer = _loops[key]
		_level[key] = move_toward(_level[key], want[key], delta * (0.30 if key == "tune" else 0.9 if key != "wind" else 0.6))
		if _level[key] > 0.005 and not p.playing:
			if p.stream == null:
				p.stream = load("res://assets/sounds/dawn_%s.wav" % key)
				if key != "tune":
					var s := p.stream as AudioStreamWAV
					s.loop_mode = AudioStreamWAV.LOOP_FORWARD
					s.loop_begin = 0
					s.loop_end = int(s.get_length() * s.mix_rate)
			if key != "tune" or not _heard.has("tune"):
				_heard[key] = true
				p.play()
		elif _level[key] <= 0.005 and p.playing:
			p.stop()
		p.volume_db = linear_to_db(maxf(_level[key], 0.0005)) + {"planks": -7.0, "wind": -13.0, "rattle": -12.0, "tune": -7.5, "shore": -9.0}[key]


## A stroke to one side, a stroke to the other.
func _oar(boat: DawnBoat) -> void:
	var now := sin(boat._phase)
	if absf(boat.rowing) > 0.3 and signf(now) != signf(_stroke) and _stroke != 0.0:
		Sfx.play_at("dawn_oar%d" % (1 if now > 0.0 else 2), boat.global_position + boat.global_basis * Vector3(0, 0.3, 1.4), -9.0, randf_range(0.94, 1.06), 26.0)
	_stroke = now


func _once(key: String, when: bool, sound: String, db: float, pitch := 1.0) -> void:
	if when and not _heard.has(key):
		_heard[key] = true
		Sfx.play(sound, db, pitch)


## Whoever only wanted to see it once more has a look round the beach, and is back at the title.
func close_again() -> void:
	_going = 0.0
