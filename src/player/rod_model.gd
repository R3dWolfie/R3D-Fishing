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
var _shown := 0.0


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
		parent = joint
	tip.position = Vector3(0, 0, -PART_LENGTH)
	parent.add_child(tip)


func _process(delta: float) -> void:
	_shown = lerpf(_shown, bend, 1.0 - exp(-14.0 * delta))
	for i in range(1, PARTS):
		_joints[i].rotation.x = -_shown * 0.11 * (1.0 + i * 0.35)
