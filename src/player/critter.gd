class_name Critter
extends Node3D
## The little animal everyone plays. Feet at the origin, facing -Z.

const COLORS := [Color("c98a55"), Color("e2604f"), Color("5a9bd4"), Color("7fb34f"), Color("a77bd1"), Color("f0d9b0")]

var look := Wardrobe.plain()       # set before adding it, or call dress() later
var fur := Color("c98a55")
var head := Node3D.new()
var hand := Node3D.new()
var pace := 0.0          # how fast the legs go
var swimming := false
var riding := false
var asleep := false
var sitting := false
var _body := Node3D.new()
var _legs: Array[MeshInstance3D] = []
var _tail: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	var mat := Scenery.material()
	var cream := fur.lerp(Color("fff3df"), 0.75)
	var dark := Color("2a2233")
	add_child(_body)

	var torso := MeshKit.new()
	torso.blob(Vector3(0, 0.62, 0), Vector3(0.34, 0.42, 0.3), fur, 5, 8)
	torso.blob(Vector3(0, 0.58, -0.09), Vector3(0.24, 0.32, 0.24), cream, 5, 8)
	torso.rod(Vector3(-0.28, 0.82, 0), Vector3(-0.46, 0.48, -0.08), 0.09, 0.08, 5, fur)
	torso.box(Vector3(0, 0.95, 0), Vector3(0.42, 0.1, 0.38), Color("f2c14e"))
	_mesh(torso, mat, _body)

	var arm := MeshKit.new()
	arm.rod(Vector3(0.28, 0.82, 0), Vector3(0.38, 0.62, -0.32), 0.09, 0.08, 5, fur)
	_mesh(arm, mat, _body)
	hand.position = Vector3(0.38, 0.64, -0.36)
	_body.add_child(hand)

	for x: float in [-0.15, 0.15]:
		var leg := MeshKit.new()
		leg.rod(Vector3.ZERO, Vector3(0, -0.26, 0), 0.11, 0.1, 5, fur)
		leg.box(Vector3(0, -0.28, -0.06), Vector3(0.2, 0.09, 0.3), fur.darkened(0.2))
		var node := _mesh(leg, mat, _body)
		node.position = Vector3(x, 0.32, 0)
		_legs.append(node)

	var tail := MeshKit.new()
	tail.rod(Vector3.ZERO, Vector3(0, 0.12, 0.35), 0.1, 0.12, 6, fur)
	tail.rod(Vector3(0, 0.12, 0.35), Vector3(0, 0.3, 0.62), 0.12, 0.02, 6, cream)
	_tail = _mesh(tail, mat, _body)
	_tail.position = Vector3(0, 0.42, 0.22)

	head.position = Vector3(0, 1.0, 0)
	_body.add_child(head)
	var h := MeshKit.new()
	h.blob(Vector3(0, 0.24, 0), Vector3(0.36, 0.31, 0.33), fur, 5, 9)
	h.blob(Vector3(0, 0.15, -0.24), Vector3(0.18, 0.12, 0.14), cream, 4, 7)
	h.box(Vector3(0, 0.22, -0.385), Vector3(0.09, 0.06, 0.05), dark)
	for s: float in [-1.0, 1.0]:
		h.rod(Vector3(0.21 * s, 0.42, 0.02), Vector3(0.27 * s, 0.66, 0.04), 0.12, 0.02, 4, fur)
		h.box(Vector3(0.15 * s, 0.29, -0.3), Vector3(0.075, 0.12, 0.05), dark)
		h.box(Vector3(0.135 * s, 0.32, -0.33), Vector3(0.03, 0.035, 0.02), Color.WHITE)
	_mesh(h, mat, head)


## Changes who this is and what they wear, at any time.
func dress(with: Dictionary) -> void:
	look = Wardrobe.tidy(with)


func _mesh(kit: MeshKit, mat: Material, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _process(delta: float) -> void:
	_t += delta * (4.0 + pace * 2.2)
	var lean := -0.92 if riding else (-1.15 if swimming else (1.5 if asleep else 0.0))
	_body.rotation.x = lerp_angle(_body.rotation.x, lean, 1.0 - exp(-8.0 * delta))
	_body.position.y = lerpf(_body.position.y, 0.04 if riding else (0.55 if swimming else absf(sin(_t)) * 0.06 * minf(pace, 4.0) / 4.0), 1.0 - exp(-12.0 * delta))
	var swing := 0.5 if swimming else 0.75 * clampf(pace / 4.0, 0.0, 1.0)
	_legs[0].rotation.x = 1.45 if sitting or riding else sin(_t) * swing
	_legs[1].rotation.x = 1.45 if sitting or riding else -sin(_t) * swing
	_tail.rotation.y = sin(_t * 0.6) * 0.4
