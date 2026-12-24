class_name GreatPlanks
extends Node3D
## A wave runs over the pier. The water is pressed up between the planks, runs over them up to
## the knees with foam in front, pours off at the sides, and leaves them wet with puddles that
## dry. When it comes and how high follows from the rings (GreatShores.washes).

const FROM := Scenery.PIER_END - 0.12
const LONG := Scenery.PIER_START - FROM + 0.6
const HALF := Scenery.PIER_HALF + 0.05
const FAST := 12.5                   # metres a second when it comes onto the planks
const PUSH := 0.27                   # so far it moves whoever stands there

var coarse := false
var _mats: Array[ShaderMaterial] = []
var _shown: Array[MeshInstance3D] = []
var _pushed := -1.0


func _ready() -> void:
	name = "Planks"
	position = Vector3(0, Scenery.DECK, FROM)
	for part in 3:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/great_planks.gdshader")
		m.set_shader_parameter("part", part)
		m.set_shader_parameter("long", LONG)
		m.set_shader_parameter("half_", HALF)
		m.set_shader_parameter("fast", FAST)
		m.render_priority = 1 + part % 2
		_mats.append(m)
		var mi := MeshInstance3D.new()
		mi.mesh = _top() if part == 0 else _falls() if part == 1 else _jets()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-4, -3, -3), Vector3(8, 8, LONG + 6))
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mi)
		_shown.append(mi)
	hide()


static func _grid(kit: Dictionary, a: Vector3, u: Vector3, v: Vector3, many_u: int, many_v: int, id := 0.0, late := 0.0) -> void:
	var start: int = kit.verts.size()
	for j in many_v + 1:
		for i in many_u + 1:
			kit.verts.append(a + u * (float(i) / many_u) + v * (float(j) / many_v))
			kit.norms.append(Vector3.UP)
			kit.uv.append(Vector2(float(i) / many_u, float(j) / many_v))
			kit.uv2.append(Vector2(id, late))
	for j in many_v:
		for i in many_u:
			var k := start + j * (many_u + 1) + i
			kit.index.append_array([k, k + 1, k + many_u + 1, k + 1, k + many_u + 2, k + many_u + 1])


static func _kit() -> Dictionary:
	return {"verts": PackedVector3Array(), "norms": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "index": PackedInt32Array()}


static func _mesh(kit: Dictionary) -> ArrayMesh:
	return GreatMeshes._mesh(kit.verts, kit.norms, kit.uv, kit.uv2, kit.index)


func _top() -> ArrayMesh:
	var kit := _kit()
	_grid(kit, Vector3(-HALF, 0, 0), Vector3(HALF * 2.0, 0, 0), Vector3(0, 0, LONG), 6, 70 if coarse else 150)
	return _mesh(kit)


## Off both sides and off the end.
func _falls() -> ArrayMesh:
	var kit := _kit()
	for side: float in [-1.0, 1.0]:
		_grid(kit, Vector3(side * HALF, 0, 0), Vector3(0, 0, LONG), Vector3(side * 0.5, -1.6, 0), 70 if coarse else 150, 5, side)
	return _mesh(kit)


## One low fence of water in each gap between two planks.
func _jets() -> ArrayMesh:
	var kit := _kit()
	var n := 0
	var z := 0.12
	while z < LONG - 1.0:
		_grid(kit, Vector3(-HALF, 0, z), Vector3(HALF * 2.0, 0, 0), Vector3(0, 1, 0), 1, 1, n, z / 15.0)
		n += 1
		z += 1.0 if coarse else 0.5
	return _mesh(kit)


func show_state(t: float) -> void:
	var list := PackedVector4Array()
	var shores := GreatSea.shores
	if shores != null and shores.ready:
		for w in shores.washes:
			var since: float = t - w.x
			if since > -1.0 and since < 40.0:
				list.append(Vector4(w.x, w.y, 0, 0))
	visible = not list.is_empty()
	if not visible:
		return
	while list.size() > 4:
		list.remove_at(0)
	var many := list.size()
	while list.size() < 4:
		list.append(Vector4.ZERO)
	for m in _mats:
		m.set_shader_parameter("now", t)
		m.set_shader_parameter("washes", list)
		m.set_shader_parameter("many", many)
	_push(t, list, many)


## How far onto the pier a wave of that height gets.
static func reach(high: float) -> float:
	return 5.0 + 25.0 * clampf((high - 0.8) / 1.5, 0.0, 1.0)


## Whoever stands there gets wet, and is moved by half a step.
func _push(t: float, list: PackedVector4Array, many: int) -> void:
	var show := get_parent().get_parent() as GreatShow
	var me: Player = show.world.me if show != null and show.world != null else null
	if me == null or me.riding != null or me.swimming or me.sitting:
		return
	var at := me.global_position
	if absf(at.x) > HALF or absf(at.y - Scenery.DECK) > 0.6 or not me.is_on_floor():
		return
	for i in many:
		var w := list[i]
		if w.y < 2.0 or _pushed > 0.0 and absf(w.x - _pushed) > 0.01 and absf(w.x - _pushed) < 9.0:
			continue                     # only a big one, and not one after the other
		var far := reach(w.y)
		var along := (at.z - FROM) / far
		if along < 0.0 or along > 0.95:
			continue
		var since := t - w.x + far / FAST * log(1.0 - along)
		if since < 0.0 or since > 0.7:
			continue
		var hard := clampf((w.y - 0.8) / 1.2, 0.0, 1.0) * (1.0 - along * 0.6)
		me.move_and_collide(Vector3(0, 0, PUSH * hard * (since if since < 0.35 else 0.7 - since) / 0.1225 * get_process_delta_time()))
		if _pushed != w.x:
			_pushed = w.x
			for k in 3:
				WaterLooks.splash(show, at + Vector3(0.3 * (k - 1), 0.1 + 0.25 * k, -0.35), 0.5 + 0.35 * hard)
