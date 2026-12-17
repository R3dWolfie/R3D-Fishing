class_name RodModel
extends Node3D
## A fishing rod that bends. Points along -Z; `bend` is 0..1.

const PARTS := 6
const PART_LENGTH := 0.3

const HELD_LAYER := 2        # the owner's lamp skips this layer, or the rod glares

var bend := 0.0
var held := false            # seen from behind by its owner: thinner
var tip := Node3D.new()
var _joints: Array[Node3D] = []
var _skins: Array[MeshInstance3D] = []
var _charms: Array[Node3D] = []
var _swing := Vector2.ZERO
var _speed := Vector2.ZERO
var _was := Vector3.INF
var _look := {}
var _gear_look := Vector2i.ZERO
var _new_reel: MeshInstance3D
var _guide: MeshInstance3D
var _shown := 0.0
var _flex := HandSway.Spring.new()


static var _meshes := {}
static var _charm_meshes := {}
static var _glass: StandardMaterial3D
var rod_id := Rods.FIRST
var special := ""
var _growth := 0
var _shells: Array[MeshInstance3D] = []
var _prism: MeshInstance3D
var _prism_mat: StandardMaterial3D


func _ready() -> void:
	var mat := Scenery.material()
	var parent: Node3D = self
	for i in PARTS:
		var joint := Node3D.new()
		parent.add_child(joint)
		_joints.append(joint)
		_skins.append(_skin(joint, mat))
		parent = joint
	parent.add_child(tip)
	_shape(rod_id, 0)


func _skin(parent: Node3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = mat
	if held:
		mi.layers = HELD_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _shape(id: String, growth: int) -> void:
	rod_id = id
	_growth = growth
	var rod: Dictionary = Rods.LIST[id]
	special = rod.get("special", "")
	var spec: Dictionary = rod.look
	var shape: String = spec.shape
	var length: float = spec.get("length", PARTS * PART_LENGTH) / PARTS
	var fat := 0.57 if held else 1.0
	var key := [id, held, growth]
	if not _meshes.has(key):
		var parts: Array[ArrayMesh] = []
		for i in PARTS:
			parts.append(_part(spec, i, length, fat, growth))
		_meshes[key] = parts
	for i in PARTS:
		_joints[i].position.z = 0.0 if i == 0 else -length
		_skins[i].mesh = _meshes[key][i]
	tip.position = _curve(shape, PARTS) * fat + Vector3(0, 0, -length)
	if _prism != null:
		_prism.visible = shape == "glass"
		for shell in _shells:
			shell.visible = shape == "glass"
	if shape == "glass":
		_make_glass(length, fat)


func gear(reel: int, strength: int) -> void:
	if _gear_look == Vector2i(reel, strength):
		return
	_gear_look = Vector2i(reel, strength)
	if _new_reel == null:
		_new_reel = _skin(_joints.front(), Scenery.material())
		_new_reel.scale = Vector3.ONE * (0.28 if held else 0.35)
		_new_reel.position = Vector3(0.051, -0.105, 0.02)
		_new_reel.rotation_degrees.y = 72.0
		_guide = _skin(_joints[3], Scenery.material())
		_guide.position.z = -0.12
		_guide.scale = Vector3.ONE * (0.57 if held else 0.76)
	_new_reel.visible = reel > 0
	if reel > 0:
		_new_reel.mesh = TackleLooks.reel_mesh(reel)
	_guide.visible = strength > 0
	if strength > 0:
		_guide.mesh = TackleLooks.guide_mesh(strength)


func wind(delta: float, speed: float) -> void:
	if _new_reel != null and _new_reel.visible and speed != 0.0:
		_new_reel.rotate_object_local(Vector3.BACK, delta * speed)


func _make_glass(length: float, fat: float) -> void:
	if _prism != null:
		return
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color("9ff9fc4c")
		_glass.roughness = 0.17
		_glass.metallic = 0.17
	for i in PARTS:
		var pipe := MeshKit.new()
		var r := lerpf(0.06, 0.035, float(i) / PARTS) * fat
		pipe.rod(Vector3(0, 0, -0.025), Vector3(0, 0, -length + 0.022), r, r * 0.9, 5, Color.WHITE)
		var shell := _skin(_joints[i], _glass)
		shell.mesh = pipe.commit()
		_shells.append(shell)
	_prism_mat = StandardMaterial3D.new()
	_prism_mat.emission_enabled = true
	_prism_mat.emission_energy_multiplier = 0.9
	var gem := MeshKit.new()
	gem.blob(tip.position + Vector3(0, 0, 0.045), Vector3(0.041 * fat, 0.041 * fat, 0.083), Color.WHITE, 2, 5)
	_prism = _skin(_joints.back(), _prism_mat)
	_prism.mesh = gem.commit()
	prism_light(Color("72ddd6"))


func prism_light(color: Color) -> void:
	if special == "prism" and _prism_mat.albedo_color != color:
		_prism_mat.albedo_color = color
		_prism_mat.emission = color


static func _curve(shape: String, joint: int) -> Vector3:
	var t := float(joint) / PARTS
	match shape:
		"bamboo": return Vector3(0, -0.27 * pow(t, 3), 0)
		"wood": return Vector3(0.032 * sin(joint * 1.35), 0.06 * sin(joint * 1.2), 0)
		"coral": return Vector3(0, 0.17 * sin(PI * t), 0)
		"bone": return Vector3(0, 0.13 * sin(PI * t * 0.84), 0)
	return Vector3.ZERO


static func _part(spec: Dictionary, i: int, length: float, fat: float, growth: int) -> ArrayMesh:
	var k := MeshKit.new()
	var shape: String = spec.shape
	var start := _curve(shape, i) * fat + Vector3(0, 0, 0.024)
	var end := _curve(shape, i + 1) * fat + Vector3(0, 0, -length)
	var shaft: Color = spec.shaft
	var trim: Color = spec.trim
	var r := lerpf(0.034, 0.01, float(i) / PARTS) * fat
	match shape:
		"faithful":
			r = lerpf(0.028, 0.009, float(i) / PARTS) * (0.5 if fat < 1.0 else 1.0)
			k.rod(start, end, r, r * 0.8, 5, trim if i % 2 else shaft)
		"bamboo":
			k.rod(start, end, r * 1.3, r, 6, shaft)
			k.rod(start.lerp(end, 0.06), start.lerp(end, 0.16), r * 1.6, r * 1.42, 6, trim)
		"wood":
			k.rod(start, end, r * 1.45, r, 5, shaft.lightened(0.045 * (i % 3)))
			if i in [1, 2, 5]:
				var twig := start.lerp(end, 0.25)
				var fork := end + Vector3(0, 0.16 if i == 5 else 0.085, 0.025)
				k.rod(twig, fork, r * 0.83, r * 0.3, 5, shaft)
				k.blob(twig.lerp(fork, 0.65), Vector3(0.032, 0.036, 0.071) * fat, trim, 3, 5)
				if i == 5 and growth > 0:
					k.blob(fork + Vector3(0, 0.045, -0.035), Vector3(0.028, 0.063, 0.067) * fat, Color("9ac35b"), 3, 5)
					if growth > 1:
						_flower(k, fork + Vector3(0, 0.11, 0), fat)
		"pocket":
			k.rod(start, end, r * 1.53, r * 1.28, 7, shaft if i % 2 == 0 else trim)
			if i in [1, 5]:
				k.blob(start.lerp(end, 0.7), Vector3(0.055, 0.05, 0.06) * fat, trim, 3, 6)
		"coral":
			k.rod(start, end, r * 1.29, r, 5, shaft)
			if i >= 2:
				for branch in 2:
					var root := start.lerp(end, 0.18 + branch * 0.32)
					var elbow := root + Vector3((branch - 0.5) * 0.065, 0.095, -0.035)
					var peak := elbow + Vector3(0, 0.045 + 0.03 * branch, -0.105)
					k.rod(root, elbow, r * 0.85, r * 0.6, 4, shaft)
					k.rod(elbow, peak, r * 0.6, r * 0.23, 4, trim)
		"lantern":
			k.rod(start, end, r, r * 0.87, 5, shaft)
			k.rod(start, start.lerp(end, 0.14), r * 1.45, r * 1.4, 5, trim)
			if i == PARTS - 1:
				_lantern(k, end, fat, trim)
		"double":
			for side: float in [-1.0, 1.0]:
				var spacing := Vector3(0, side * 0.058 * fat, 0)
				k.rod(start + spacing, end + spacing, r * 0.82, r * 0.7, 5, shaft if side > 0 else trim)
			k.rod(start + Vector3(0, -0.061 * fat, 0), start + Vector3(0, 0.061 * fat, 0), r, r, 4, trim)
		"glass":
			k.rod(start, end, r * 0.68, r * 0.53, 4, MeshKit.glow(shaft, 0.42))
			k.rod(start, start.lerp(end, 0.13), r * 1.7, r * 1.6, 5, trim)
		"copper":
			k.rod(start, end, r * 1.2, r * 0.86, 4, shaft)
			k.rod(start.lerp(end, 0.07), start.lerp(end, 0.24), r * 1.5, r * 1.42, 4, trim)
			if i in [1, 2]:
				k.rod(start, end + Vector3(0, 0.1, 0.02), r * 0.6, r * 0.48, 4, trim)
				k.rod(start.lerp(end, 0.6), end + Vector3(0, 0.1, 0.02), r * 0.6, r * 0.48, 4, shaft)
		"bone":
			k.loft([[start.z, r, r, start.y], [end.z + 0.13, r * 1.7, r, end.y],
				[end.z, r * 0.86, r * 0.8, end.y]], 6, shaft, shaft.darkened(0.18))
			for side: float in [-1.0, 1.0]:
				for notch in 3:
					var point := start.lerp(end, 0.27 + notch * 0.12)
					point.x = side * r * 0.87
					k.rod(point, point + Vector3(0, r * 0.96, -0.023), 0.006 * fat, 0.004 * fat, 4, trim.darkened(0.36), false)
		_:
			k.rod(start, end, r, r * 0.82, 5, shaft if i % 2 == 0 else trim)
	if i == 0:
		_handle(k, spec, length, fat)
	elif shape != "faithful" and (i % 2 == 1 or shape == "double"):
		var eye := end + Vector3(0, -0.038 * fat, 0.026)
		_ring(k, eye, minf(r * 1.1, 0.024 * fat) + 0.012, 0.0055 * fat, trim)
	return k.commit()


static func _ring(k: MeshKit, center: Vector3, radius: float, wire: float, color: Color) -> void:
	for i in 6:
		var a := Vector2.from_angle(i * TAU / 6) * radius
		var b := Vector2.from_angle((i + 1) * TAU / 6) * radius
		k.rod(center + Vector3(a.x, a.y, 0), center + Vector3(b.x, b.y, 0), wire, wire, 4, color, false)


static func _handle(k: MeshKit, spec: Dictionary, length: float, fat: float) -> void:
	var shape: String = spec.shape
	var grip: Color = spec.grip
	var trim: Color = spec.trim
	if shape == "faithful":
		var slim := 0.5 if fat < 1.0 else 1.0
		k.rod(Vector3(0, 0, 0.35), Vector3(0, 0, -0.02), 0.038 * slim, 0.034 * slim, 6, grip)
		k.blob(Vector3(0, -0.09, 0.02), Vector3(0.05, 0.075, 0.075), Color("8d98a8"), 4, 7)
		return
	var butt := minf(0.39, length + 0.06)
	var wide := (0.078 if shape == "pocket" else 0.055) * fat
	k.loft([[-0.075, wide * 0.77, wide * 0.77, 0], [0.065, wide, wide, 0],
		[butt - 0.08, wide * 0.88, wide * 0.88, 0], [butt, wide * 0.73, wide * 0.73, 0]], 7, grip, grip.darkened(0.18))
	var wraps := 2 if shape in ["wood", "coral"] else 4
	for i in wraps:
		var z := butt - 0.025 - i * 0.045
		k.rod(Vector3(0, 0, z), Vector3(0, 0, z - 0.013), wide * 0.96, wide * 0.98, 7, trim, false)
	var reel := Vector3(0, -0.097, 0.027)
	match shape:
		"bamboo":
			k.rod(reel + Vector3(-0.10, 0, 0), reel + Vector3(0.1, 0, 0), 0.028, 0.028, 6, trim)
			k.rod(reel + Vector3(-0.087, 0, 0), reel + Vector3(-0.07, 0, 0), 0.067, 0.067, 8, grip)
			k.rod(reel + Vector3(0.07, 0, 0), reel + Vector3(0.087, 0, 0), 0.067, 0.067, 8, grip)
		"wood", "coral":
			k.blob(reel, Vector3(0.066, 0.087, 0.101), trim, 3, 7)
			k.rod(reel + Vector3(0.038, 0, 0), reel + Vector3(0.085, -0.07, 0.045), 0.013, 0.019, 5, grip)
		"pocket":
			k.blob(reel, Vector3(0.098, 0.114, 0.111), trim, 4, 7)
			k.rod(reel, reel + Vector3(0.106, 0, 0), 0.068, 0.049, 7, Color("ffbf59"))
		"double":
			for x: float in [-0.052, 0.052]:
				var at := reel + Vector3(x, 0, 0)
				k.rod(at - Vector3(0.023, 0, 0), at + Vector3(0.023, 0, 0), 0.075, 0.075, 7, trim if x > 0 else grip)
		"glass", "lantern":
			k.loft([[reel.z - 0.105, 0.026, 0.028, reel.y], [reel.z, 0.085, 0.071, reel.y],
				[reel.z + 0.105, 0.023, 0.03, reel.y]], 5, trim, grip)
			k.blob(reel, Vector3(0.084, 0.059, 0.061), MeshKit.glow(spec.shaft.lightened(0.35), 0.4), 3, 6)
		"copper", "bone":
			k.rod(reel - Vector3(0.058, 0, 0), reel + Vector3(0.058, 0, 0), 0.084, 0.084, 8, grip)
			for x: float in [-0.061, 0.061]:
				k.rod(reel + Vector3(x, 0, 0), reel + Vector3(x * 1.2, 0, 0), 0.108, 0.097, 8, trim)
			k.rod(reel + Vector3(0.079, 0, 0), reel + Vector3(0.095, -0.08, 0.047), 0.013, 0.025, 5, spec.shaft)


static func _lantern(k: MeshKit, tip_at: Vector3, fat: float, trim: Color) -> void:
	var center := tip_at + Vector3(0, -0.093, 0.052)
	k.rod(tip_at, center, 0.016 * fat, 0.023 * fat, 5, trim)
	k.blob(center, Vector3(0.061 * fat, 0.075, 0.06), MeshKit.glow(Color("ffd480"), 0.93), 3, 6)
	for y: float in [-0.059, 0.056]:
		var at := center + Vector3(0, y, 0)
		k.rod(at, at + Vector3(0, 0.019, 0), 0.063 * fat, 0.053 * fat, 6, trim)
	for i in 3:
		var a := i * TAU / 3.0
		var rim := center + Vector3(cos(a) * 0.058 * fat, 0, sin(a) * 0.058)
		k.rod(rim - Vector3.UP * 0.055, rim + Vector3.UP * 0.058, 0.008, 0.008, 4, trim)


static func _flower(k: MeshKit, at: Vector3, fat: float) -> void:
	for i in 5:
		var offset := Vector2.from_angle(i * TAU / 5) * 0.043
		k.blob(at + Vector3(0, offset.x, offset.y), Vector3(0.019 * fat, 0.033, 0.033), Color("f6abb7"), 2, 5)
	k.blob(at + Vector3(0.022 * fat, 0, 0), Vector3(0.023, 0.024, 0.024), Color("f8cb5f"), 2, 5)


## Paint and charms. `look` comes from Save.look(), ours or a friend's.
func dress(look: Dictionary) -> void:
	var picked: String = look.get("rod", Rods.FIRST)
	var growth: int = look.get("growth", 0)
	if picked != rod_id or growth != _growth:
		_shape(picked, growth)
	if look.get("charms", []) == _look.get("charms", []) and look.get("paint", ["", ""]) == _look.get("paint", ["", ""]):
		return
	_look = look.duplicate(true)
	var colors: Array = look.get("paint", ["", ""])
	for i in _skins.size():
		var id: String = str(colors[i % 2]) if colors.size() == 2 else ""
		var c := Color(1, 1, 1, 0)
		if id in Items.FLOWERS:
			c = Items.LIST[id].flower
			c.a = 1.0
		_skins[i].set_instance_shader_parameter("paint", c)
	for c in _charms:
		_joints[0].remove_child(c)
		c.queue_free()
	_charms.clear()
	var list: Array = look.get("charms", [])
	for i in mini(list.size(), 3):
		if not Items.LIST.has(list[i]) or not Items.LIST[list[i]].has("charm"):
			continue
		var pivot := Node3D.new()
		pivot.position = Vector3(0, -0.015, -0.16 - 0.1 * i)
		_joints[0].add_child(pivot)
		var mi := _skin(pivot, _skins[0].material_override)
		mi.mesh = _charm_mesh(Items.LIST[list[i]].charm)
		mi.scale = Vector3.ONE * (0.85 if held else 1.6)
		_charms.append(pivot)


static func _charm_mesh(kind: String) -> ArrayMesh:
	if not _charm_meshes.has(kind):
		var kit := MeshKit.new()
		kit.rod(Vector3.ZERO, Vector3(0, -0.05, 0), 0.004, 0.004, 4, Color("f3ead8"))
		Cute.charm(kit, kind, true)
		_charm_meshes[kind] = kit.commit()
	return _charm_meshes[kind]


## Charms hang straight down and swing when the rod moves.
func _dangle(delta: float) -> void:
	if _charms.is_empty() or not is_visible_in_tree():
		return
	var at := _joints[0].global_position
	var moved := Vector3.ZERO if _was == Vector3.INF else (at - _was) / maxf(delta, 0.001)
	_was = at
	var local := global_basis.inverse() * moved
	delta = minf(delta, 0.05)
	_speed += (-_swing * 46.0 - _speed * 3.2 + Vector2(local.z, -local.x).limit_length(9.0) * 1.4) * delta
	_swing = (_swing + _speed * delta).limit_length(1.2)
	var t := Time.get_ticks_msec() * 0.001
	for i in _charms.size():
		_charms[i].global_basis = Basis(Vector3.UP, global_rotation.y + 0.5 * sin(t * 0.9 + i)) * Basis.from_euler(Vector3(_swing.x + 0.05 * sin(t * 1.7 + i), 0, _swing.y * (1.0 - 0.15 * i)))


## Update the joints before the player draws the line from the tip.
func flex(delta: float, nod := 0.0, turn := Vector2.ZERO, amount := 1.0) -> void:
	_dangle(delta)
	var whip := _flex.step(Vector3(nod, 0, 0), delta, 26.0, 0.40).limit_length(0.24) * amount
	_flex.speed += Vector3(turn.y * 0.025, turn.x * 0.027, 0) * (26.0 * 26.0)
	_shown = lerpf(_shown, bend, 1.0 - exp(-14.0 * delta))
	for i in range(1, _joints.size()):
		var loose := float(i) / (_joints.size() - 1)
		_joints[i].rotation.x = -_shown * 0.11 * (1.0 + i * 0.35) + whip.x * loose
		_joints[i].rotation.y = whip.y * loose
