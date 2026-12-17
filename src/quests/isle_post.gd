class_name IslePost
extends Node3D
## A gull with an envelope. The approach and departure use the shared clock.

var _start := 0.0
var _wings: Array[MeshInstance3D] = []


func _ready() -> void:
	_start = Clock.now
	var shell := MeshKit.new()
	shell.blob(Vector3.ZERO, Vector3(0.23, 0.20, 0.34), Color("f3ecdb"), 6, 10)
	shell.blob(Vector3(0, 0.17, -0.24), Vector3(0.16, 0.17, 0.16), Color("fff1de"), 6, 10)
	shell.rod(Vector3(0, 0.13, -0.36), Vector3(0, 0.12, -0.58), 0.061, 0.013, 7, Color("e9ae66"))
	for side: float in [-1.0, 1.0]:
		shell.blob(Vector3(side * 0.114, 0.21, -0.32), Vector3.ONE * 0.031, Color("55475a"), 4, 7)
		var wing := MeshKit.new()
		wing.blob(Vector3(side * 0.24, 0.03, 0.01), Vector3(0.35, 0.053, 0.19), Color("ced9cb"), 5, 10)
		wing.blob(Vector3(side * 0.49, 0.01, 0.08), Vector3(0.29, 0.042, 0.12), Color("827f8e"), 5, 9)
		_wings.append(_mesh(wing))
	shell.box(Vector3(0, 0.06, -0.48), Vector3(0.25, 0.034, 0.17), Color("f3d8a3"), Basis(Vector3.UP, 0.23))
	_mesh(shell)


func _mesh(k: MeshKit) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = k.commit()
	node.material_override = Scenery.material()
	add_child(node)
	return node


func _process(_delta: float) -> void:
	var t := Clock.now - _start
	if t > 5.2 or t < 0.0:
		queue_free()
		return
	var a := TAU * (t / 5.2 - 0.5)
	var spot := Vector3(sin(a) * 3.2, 2.25 + (1.0 - cos(a)) * 2.6, cos(a) * 3.2)
	var dock: Vector3 = get_meta("dock")
	position = dock + spot
	rotation.y = atan2(-cos(a), sin(a))
	var flap := sin(t * 13.6) * 0.68
	_wings[0].rotation.z = -flap
	_wings[1].rotation.z = flap
