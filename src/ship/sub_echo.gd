class_name SubEcho
extends Node
## The echo shell hums by itself every few seconds. A ring of sound goes out, and what's
## worth finding nearby answers with a glimmer in its own colour. The nearest of each kind
## says how far it is. Only for those aboard, and worked out on their own computers.

const REACH := 42.0
const SPEED := 16.0                     # metres a second the ring travels
const STAYS := 13.0
const EVERY := 14.0
const MOST := 40
const KINDS := {
	"copper": ["Copper", Color("ffab6b")], "scrap": ["Ship scrap", Color("c3d3e6")], "crystal": ["Crystal", Color("d4b4ff")],
	DeepData.STONE: ["Warm stones", Color("ff8f5e")], DeepData.PEARL_NODE: ["A wish shell", Color("f6ecff")],
	"find": ["Something lost", Color("ffe08a")], "cave": ["A cave", Color("8fe3d2")], "home": ["Home", Color("ffd9a0")],
}

var yard: Shipyard
var answers: Array = []                 # [place, kind, seconds until it answers]
var _left := 1.5
var _age := INF
var _from := Vector3.ZERO
var _batch: MultiMeshInstance3D
var _wave: MeshInstance3D
var _labels: Array[Label3D] = []


func _init(on: Shipyard) -> void:
	yard = on
	name = "Echo"


## Every so often, as long as we're in a submarine that has one and out in the water.
func _listen_again() -> void:
	var me := yard.world.me
	var ship := yard.aboard(me.id) if me != null else null
	if ship == null or not ship.has_fit("echo") or ship.berth != Ship.Berth.FREE or ship.global_position.y > -1.2:
		return
	var at := ship.global_position
	_left = EVERY
	Sfx.play_at("echo_hum", at, -17.0, 1.0, 30.0)
	answers = listen(yard.world, at)
	_from = at
	_age = 0.0
	_show()


## Everything that answers from here, nearest first.
static func listen(world: World, at: Vector3) -> Array:
	var out: Array = []
	var h := world.harvest
	var c := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	var wide := ceili(REACH / 8.0)
	for dx in range(-wide, wide + 1):
		for dz in range(-wide, wide + 1):
			for i: int in h._near.get(c + Vector2i(dx, dz), []):
				if KINDS.has(h.kinds[i]) and h.is_there(i) and h.spots[i].y < 0.0:
					_add(out, at, h.middle(i), h.kinds[i])
	for r: Dictionary in world.finds.records.values():
		if r.get("kind", "") in ["chest", "bottle", "wash", "pot"]:
			_add(out, at, world.finds.position(r), "find")
	for run: PackedVector3Array in world.caves.runs:
		for mouth: Vector3 in [run[0], run[-1]]:
			if mouth.y < -2.0 and world.caves.cover(mouth) < 0.75:
				_add(out, at, mouth, "cave")
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	return out.slice(0, MOST)


static func _add(out: Array, from: Vector3, at: Vector3, kind: String) -> void:
	var far := from.distance_to(at)
	if far < REACH:
		out.append([at, kind, far / SPEED])


func _show() -> void:
	if _batch == null:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://shaders/sub_echo.gdshader")
		skin.render_priority = 19
		quad.material = skin
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.use_custom_data = true
		many.mesh = quad
		many.instance_count = MOST
		_batch = MultiMeshInstance3D.new()
		_batch.multimesh = many
		_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_batch.custom_aabb = AABB(Vector3.ONE * -REACH, Vector3.ONE * REACH * 2.0)
		add_child(_batch)
		_wave = MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radial_segments = 40
		ball.rings = 20
		_wave.mesh = ball
		var film := ShaderMaterial.new()
		film.shader = preload("res://shaders/sub_wave.gdshader")
		_wave.material_override = film
		_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_wave)
		for i in 5:
			var l := Label3D.new()
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.render_priority = 21             # over the glass and the water
			l.outline_render_priority = 20
			l.fixed_size = true
			l.pixel_size = 0.0013
			l.font_size = 40
			l.outline_size = 10
			l.offset = Vector2(0, 46)
			l.outline_modulate = Color(UiKit.INK, 0.9)
			add_child(l)
			_labels.append(l)
	_batch.global_position = _from
	_wave.global_position = _from
	var many := _batch.multimesh
	many.visible_instance_count = answers.size()
	for i in answers.size():
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, answers[i][0] - _from))
		many.set_instance_color(i, KINDS[answers[i][1]][1])
		many.set_instance_custom_data(i, Color(answers[i][2], fposmod(i * 0.618, 1.0), 0, 0))
	_batch.visible = true
	var named := {}
	var n := 0
	for a: Array in answers:
		if named.has(a[1]) or n >= _labels.size():
			continue
		named[a[1]] = true
		_labels[n].set_meta("at", a[0])
		_labels[n].modulate = (KINDS[a[1]][1] as Color).lightened(0.3)
		_labels[n].set_meta("kind", KINDS[a[1]][0])
		_labels[n].set_meta("wait", a[2])
		n += 1
	for i in _labels.size():
		_labels[i].visible = false
		_labels[i].set_meta("used", i < n)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = 1.0
		if not Net.dedicated and Net.active:
			_listen_again()
	if _age > STAYS + 4.0:
		return
	_age += delta
	var ship := yard.aboard(yard.world.me.id) if yard.world.me != null else null
	var over := _age > STAYS or ship == null or not ship.has_fit("echo")
	_batch.multimesh.mesh.material.set_shader_parameter("age", _age)
	_batch.multimesh.mesh.material.set_shader_parameter("stays", STAYS)
	var wide := minf(_age * SPEED, REACH)
	_wave.visible = _age * SPEED < REACH
	_wave.scale = Vector3.ONE * maxf(0.1, wide * 2.0)
	_wave.material_override.set_shader_parameter("fade", 1.0 - wide / REACH)
	if over:
		_batch.visible = false
	var eye := yard.world.me.eye() if yard.world.me != null else _from
	for l: Label3D in _labels:
		var to: Vector3 = l.get_meta("at", eye) - eye
		l.visible = l.get_meta("used", false) and not over and _age > float(l.get_meta("wait", 0.0)) and to.length_squared() > 9.0
		if l.visible:
			# Held close, in the right direction, so dark water doesn't swallow the words.
			l.global_position = eye + to.normalized() * 2.4
			l.text = "%s  %d m" % [l.get_meta("kind"), roundi(to.length())]
			l.modulate.a = clampf((STAYS - _age) * 0.6, 0.0, 1.0)
			l.outline_modulate.a = l.modulate.a * 0.9
	if over:
		_age = INF
