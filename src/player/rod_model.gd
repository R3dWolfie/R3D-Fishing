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
var _shown := 0.0
var _flex := HandSway.Spring.new()


func _ready() -> void:
	var mat := Scenery.material()
	var parent: Node3D = self
	var fat := 0.5 if held else 1.0
	for i in PARTS:
		var joint := Node3D.new()
		joint.position = Vector3.ZERO if i == 0 else Vector3(0, 0, -PART_LENGTH)
		parent.add_child(joint)
		var kit := MeshKit.new()
		var r := lerpf(0.028, 0.009, float(i) / PARTS) * fat
		kit.rod(Vector3(0, 0, 0.03), Vector3(0, 0, -PART_LENGTH), r, r * 0.8, 5, Color("e2604f") if i % 2 else Color("f3ead8"))
		if i == 0:
			kit.rod(Vector3(0, 0, 0.35), Vector3(0, 0, -0.02), 0.038 * fat, 0.034 * fat, 6, Color("5b4636"))
			kit.blob(Vector3(0, -0.09, 0.02), Vector3(0.05, 0.075, 0.075), Color("8d98a8"), 4, 7)
		var mi := MeshInstance3D.new()
		mi.mesh = kit.commit()
		mi.material_override = mat
		if held:
			mi.layers = HELD_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		joint.add_child(mi)
		_joints.append(joint)
		_skins.append(mi)
		parent = joint
	tip.position = Vector3(0, 0, -PART_LENGTH)
	parent.add_child(tip)


## Paint and charms. `look` comes from Save.look(), ours or a friend's.
func dress(look: Dictionary) -> void:
	if look == _look:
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
		c.queue_free()
	_charms.clear()
	var list: Array = look.get("charms", [])
	for i in mini(list.size(), 3):
		if not Items.LIST.has(list[i]) or not Items.LIST[list[i]].has("charm"):
			continue
		var pivot := Node3D.new()
		pivot.position = Vector3(0, -0.015, -0.16 - 0.1 * i)
		_joints[0].add_child(pivot)
		var kit := MeshKit.new()
		kit.rod(Vector3.ZERO, Vector3(0, -0.05, 0), 0.004, 0.004, 4, Color("f3ead8"))
		Cute.charm(kit, Items.LIST[list[i]].charm)
		var mi := MeshInstance3D.new()
		mi.mesh = kit.commit()
		mi.material_override = _skins[0].material_override
		mi.scale = Vector3.ONE * (0.85 if held else 1.6)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if held:
			mi.layers = HELD_LAYER
		pivot.add_child(mi)
		_charms.append(pivot)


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
