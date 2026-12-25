class_name Wildlife
extends Node3D
## Small company: butterflies by day, fireflies by night, gulls overhead and
## crabs on the beach. Only for show, and only on this player's screen.

const BUTTERFLIES := 12
const FIREFLIES := 26
const GULLS := 8                 # more of them the further the bay has come, see Bay.gulls
const CRABS := 5

var world: World
var _wings: Array[Node3D] = []
var _sparks: Array[MeshInstance3D] = []
var _gulls: Array[Node3D] = []
var _crabs: Array[Node3D] = []
var _homes := {}                 # node -> where it lives
var _t := 0.0
var _place_left := 0.0


func _ready() -> void:
	var paint := Scenery.material()
	for i in BUTTERFLIES:
		var c: Color = [Color("f7c23a"), Color("f58fb0"), Color("8fc4f0"), Color("fbf6ea"), Color("e88a4a")][i % 5]
		var node := Node3D.new()
		for s: float in [-1.0, 1.0]:
			var k := MeshKit.new()
			k.fin(Vector3(0, 0, -0.05), Vector3(0.13 * s, 0, -0.11), Vector3(0.11 * s, 0, 0.02), c)
			k.fin(Vector3(0, 0, 0.0), Vector3(0.1 * s, 0, 0.03), Vector3(0.05 * s, 0, 0.1), c.darkened(0.12))
			node.add_child(_mesh(k, paint, 45.0))
		_wings.append(node)
	for i in FIREFLIES:
		var k := MeshKit.new()
		k.box(Vector3.ZERO, Vector3.ONE * 0.05, MeshKit.glow(Color("e8ff8a"), 1.0))
		_sparks.append(_mesh(k, paint, 50.0))
	for i in GULLS:
		var node := Node3D.new()
		var body := MeshKit.new()
		body.blob(Vector3.ZERO, Vector3(0.12, 0.11, 0.32), Color("fbf8f2"), 4, 6)
		body.rod(Vector3(0, 0, -0.3), Vector3(0, -0.02, -0.46), 0.04, 0.0, 4, Color("f7a53a"))
		node.add_child(_mesh(body, paint, 400.0))
		for s: float in [-1.0, 1.0]:
			var k := MeshKit.new()
			k.fin(Vector3(0.05 * s, 0, -0.12), Vector3(0.55 * s, 0.06, -0.05), Vector3(0.05 * s, 0, 0.12), Color("e3e6ea"))
			k.fin(Vector3(0.55 * s, 0.06, -0.05), Vector3(1.05 * s, 0.0, 0.14), Vector3(0.3 * s, 0.03, 0.05), Color("aab4bf"))
			node.add_child(_mesh(k, paint, 400.0))
		_gulls.append(node)
	for i in CRABS:
		var k := MeshKit.new()
		var c := Color("ef7a52")
		k.blob(Vector3(0, 0.09, 0), Vector3(0.15, 0.07, 0.11), c, 4, 7)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(0.17 * s, 0.1, -0.11), Vector3(0.06, 0.045, 0.06), c.lightened(0.1), 4, 5)
			k.box(Vector3(0.05 * s, 0.18, -0.07), Vector3(0.03, 0.05, 0.03), Color("2a2233"))
			for j in 3:
				k.rod(Vector3(0.1 * s, 0.08, -0.04 + j * 0.05), Vector3(0.22 * s, 0.0, -0.06 + j * 0.07), 0.015, 0.01, 4, c.darkened(0.15))
		_crabs.append(_mesh(k, paint, 40.0))
	for n: Node3D in _wings + _sparks + _gulls + _crabs:
		add_child(n) if n.get_parent() == null else null
		n.visible = false


func _mesh(k: MeshKit, mat: Material, far: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	mi.material_override = mat
	Settings.draw_until(mi, far)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A spot on dry land near the camera, within these heights. INF if there's none.
func _ground(near: Vector3, far: float, low: float, high: float) -> Vector3:
	for attempt in 6:
		var a := randf() * TAU
		var r := randf_range(3.0, far)
		var p := Vector3(near.x + cos(a) * r, 0, near.z + sin(a) * r)
		p.y = world.terrain.height(p.x, p.z)
		if p.y > low and p.y < high and not world.terrain.is_cut(p.x, p.z):
			return p
	return Vector3.INF


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or DisplayServer.get_name() == "headless":
		return
	visible = Settings.now.wildlife
	if not visible:
		return
	_t += delta
	var eye := cam.global_position
	var under := world.mood.depth > 0.5 or world.cover_at(eye) > 0.4
	var day := Clock.sun() > 0.02
	_place_left -= delta
	if _place_left <= 0.0:
		_place_left = 0.35
		_settle(_wings, eye, not under and day, 24.0, 1.6, 30.0)
		var flies := Seasons.fireflies(SeasonSky.weights, FIREFLIES)
		_settle(_sparks.slice(0, flies), eye, not under and Seasons.firefly_time(SeasonSky.weights), 26.0, 1.2, 30.0)
		_settle(_sparks.slice(flies), eye, false, 26.0, 1.2, 30.0)
		_settle(_crabs, eye, not under and day, 22.0, 0.25, 1.3)
	for i in _wings.size():
		if _wings[i].visible:
			var home: Vector3 = _homes[_wings[i]]
			var s := _t * 0.6 + i * 2.1
			var p := home + Vector3(sin(s) * 1.6 + sin(s * 2.3) * 0.5, 0.55 + sin(s * 3.1) * 0.25, cos(s * 0.8) * 1.6)
			p.y = maxf(p.y, world.terrain.height(p.x, p.z) + 0.3)
			p = _shy(p, eye, 2.6)
			var way := p - _wings[i].position
			_wings[i].position = p
			if Vector2(way.x, way.z).length() > 0.001:
				_wings[i].rotation.y = atan2(-way.x, -way.z)
			var flap := sin(_t * 17.0 + i) * 0.95
			_wings[i].get_child(0).rotation.z = flap
			_wings[i].get_child(1).rotation.z = -flap
	for i in _sparks.size():
		if _sparks[i].visible:
			var s := _t * 0.35 + i * 1.7
			_sparks[i].position = _shy(_homes[_sparks[i]] + Vector3(sin(s) * 1.2, 0.8 + sin(s * 1.7) * 0.5, cos(s * 1.3) * 1.2), eye, 1.5)
			_sparks[i].scale = Vector3.ONE * clampf(sin(_t * 1.6 + i * 2.4) * 1.6, 0.0, 1.0)
	for i in _crabs.size():
		if _crabs[i].visible:
			var home: Vector3 = _homes[_crabs[i]]
			var p := home + Vector3(clampf(sin(_t * 0.5 + i * 1.9) * 2.2, -1.0, 1.0) * 1.3, 0, 0)
			p.y = world.terrain.height(p.x, p.z)
			_crabs[i].position = p
	var gulls := world.bay.gulls()
	for i in _gulls.size():
		_gulls[i].visible = not under and day and i < gulls
		var a := _t * 0.12 + i * TAU / gulls
		var r := 34.0 + i * 7.0
		_gulls[i].position = Vector3(cos(a) * r, 17.0 + i * 2.5 + sin(_t * 0.4 + i) * 1.5, sin(a) * r - 20.0)
		_gulls[i].rotation = Vector3(0, -a + PI, 0.25)
		var flap := sin(_t * 4.0 + i * 1.3) * 0.35 * smoothstep(-0.2, 0.5, sin(_t * 0.35 + i))
		_gulls[i].get_child(1).rotation.z = -flap
		_gulls[i].get_child(2).rotation.z = flap


## They fly round our head, never through it: right in front of the eyes a wing is only a big splinter.
static func _shy(p: Vector3, eye: Vector3, room: float) -> Vector3:
	var away := p - eye
	return p if away.length() > room else eye + (away.normalized() if away.length() > 0.01 else Vector3.RIGHT) * room


func _settle(list: Array, eye: Vector3, wanted: bool, far: float, low: float, high: float) -> void:
	for n: Node3D in list:
		if not wanted:
			n.visible = false
		elif not n.visible or _homes[n].distance_to(eye) > far + 10.0:
			var p := _ground(eye, far, low, high)
			n.visible = p != Vector3.INF
			if n.visible:
				_homes[n] = p
				n.position = p
			return          # one at a time, so they don't all pop in together
