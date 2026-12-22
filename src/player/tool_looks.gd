class_name ToolLooks
## Rounder tools for the hand and the hotbar: the hammer, the axes, the hoe and the sand
## bucket's spade. The handle runs up Y with the head near the top, as before, so they sit
## in the paw the same way.

const WOOD := Color("c4986a")
const GRIP := Color("d0604f")
const STEEL := Color("9aa6b8")
const SHINE := Color("cdd6e2")
const COPPER := Color("e08a4f")
const BRASS := Color("e0b060")
const KINDS := ["hammer", "axe", "copper_axe", "pick", "copper_pick", "hoe", "bucket"]


## Returns false if it doesn't know this tool.
static func build(k: MeshKit, id: String) -> bool:
	match id:
		"hammer":
			_handle(k)
			_hammer(k)
		"axe", "copper_axe":
			_handle(k)
			_axe(k, COPPER if id == "copper_axe" else STEEL)
		"pick", "copper_pick":
			_handle(k)
			_pick(k, COPPER if id == "copper_pick" else STEEL)
		"hoe":
			_handle(k)
			_hoe(k)
		"bucket":
			_bucket(k)
		_:
			return false
	return true


## A tapered handle with a soft wrapped grip and a round end.
static func _handle(k: MeshKit) -> void:
	k.rod(Vector3(0, -0.44, 0), Vector3(0, 0.38, 0), 0.052, 0.042, 10, WOOD)
	k.blob(Vector3(0, -0.465, 0), Vector3(0.068, 0.05, 0.068), WOOD.darkened(0.15), 5, 10)
	k.rod(Vector3(0, -0.41, 0), Vector3(0, -0.12, 0), 0.06, 0.057, 10, GRIP)
	for y: float in [-0.41, -0.12]:
		Homely._hoop(k, Vector3(0, y, 0), 0.058, 0.014, GRIP.darkened(0.15), Basis.IDENTITY, 12)
	for i in 3:
		Homely._hoop(k, Vector3(0, -0.34 + i * 0.1, 0), 0.06, 0.008, GRIP.lightened(0.15), Basis(Vector3.BACK, 0.18), 12)


## A round steel head with a domed face and a curled claw behind.
static func _hammer(k: MeshKit) -> void:
	var y := 0.33
	k.rod(Vector3(-0.06, y, 0), Vector3(0.19, y, 0), 0.1, 0.1, 14, STEEL)
	k.rod(Vector3(0.19, y, 0), Vector3(0.25, y, 0), 0.1, 0.118, 14, STEEL.lightened(0.05))
	k.blob(Vector3(0.25, y, 0), Vector3(0.035, 0.118, 0.118), SHINE, 5, 14)
	Homely._hoop(k, Vector3(0.12, y, 0), 0.1, 0.014, COPPER, Basis(Vector3.BACK, PI * 0.5), 14)
	k.blob(Vector3(-0.06, y, 0), Vector3(0.05, 0.1, 0.1), STEEL, 5, 12)
	for s: float in [-1.0, 1.0]:
		var tip: Array[Vector3] = [Vector3(-0.08, y + 0.02, s * 0.035), Vector3(-0.2, y + 0.01, s * 0.045), Vector3(-0.29, y - 0.05, s * 0.05), Vector3(-0.32, y - 0.13, s * 0.05)]
		var radii: Array[float] = [0.055, 0.042, 0.028, 0.014]
		for i in 3:
			k.rod(tip[i], tip[i + 1], radii[i], radii[i + 1], 8, STEEL.darkened(0.04))
			k.blob(tip[i + 1], Vector3.ONE * radii[i + 1], STEEL.darkened(0.04), 3, 8)
	Homely._hoop(k, Vector3(0, 0.23, 0), 0.052, 0.018, COPPER, Basis.IDENTITY, 12)
	k.blob(Vector3(0, y + 0.1, 0), Vector3(0.035, 0.02, 0.035), BRASS, 4, 8)


## A plump oval blade with a bright edge, a round eye round the handle and a knob behind.
static func _axe(k: MeshKit, head: Color) -> void:
	k.rod(Vector3(0, 0.3, -0.065), Vector3(0, 0.3, 0.065), 0.08, 0.08, 14, head.darkened(0.1))
	for z: float in [-0.065, 0.065]:
		k.blob(Vector3(0, 0.3, z), Vector3(0.08, 0.08, 0.02), head.darkened(0.06), 4, 14)
	k.blob(Vector3(-0.08, 0.3, 0), Vector3(0.045, 0.06, 0.05), head.darkened(0.1), 5, 10)
	k.rod(Vector3(0.05, 0.3, 0), Vector3(0.14, 0.3, 0), 0.07, 0.1, 12, head)
	k.blob(Vector3(0.2, 0.3, 0), Vector3(0.13, 0.2, 0.034), head, 7, 18)
	k.blob(Vector3(0.27, 0.3, 0), Vector3(0.075, 0.185, 0.038), head.lightened(0.3), 6, 18)
	Homely._hoop(k, Vector3(0, 0.19, 0), 0.05, 0.016, BRASS, Basis.IDENTITY, 12)


## Two curved points that thin to round tips, over a plump middle.
static func _pick(k: MeshKit, head: Color) -> void:
	k.blob(Vector3(0, 0.34, 0), Vector3(0.09, 0.08, 0.075), head.darkened(0.08), 5, 12)
	for s: float in [-1.0, 1.0]:
		var arc: Array[Vector3] = [Vector3(0, 0.34, 0), Vector3(s * 0.15, 0.35, 0), Vector3(s * 0.29, 0.3, 0), Vector3(s * 0.4, 0.2, 0)]
		var radii: Array[float] = [0.072, 0.055, 0.035, 0.016]
		for i in 3:
			k.rod(arc[i], arc[i + 1], radii[i], radii[i + 1], 9, head)
			k.blob(arc[i + 1], Vector3.ONE * radii[i + 1], head if i < 2 else head.lightened(0.3), 3, 9)
	Homely._hoop(k, Vector3(0, 0.25, 0), 0.05, 0.016, BRASS, Basis.IDENTITY, 12)


## A bent neck to a round-cornered blade.
static func _hoe(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.36, 0), Vector3(0.07, 0.09, 0.07), STEEL.darkened(0.08), 5, 12)
	Homely._path(k, [Vector3(0, 0.38, 0), Vector3(0.14, 0.42, 0), Vector3(0.27, 0.37, 0), Vector3(0.33, 0.29, 0)], 0.032, STEEL)
	RoundLooks._board(k, Vector3(0.35, 0.18, 0), Vector3(0.28, 0.05, 0.28), 0.08, 0.022, SHINE, Basis(Vector3.BACK, PI * 0.5 - 0.25))
	Homely._hoop(k, Vector3(0, 0.27, 0), 0.05, 0.016, BRASS, Basis.IDENTITY, 12)


## The sand bucket with its little spade.
static func _bucket(k: MeshKit) -> void:
	k.rod(Vector3(-0.1, -0.34, 0), Vector3(-0.1, 0.1, 0), 0.2, 0.28, 14, Color("e2604f"))
	k.blob(Vector3(-0.1, -0.34, 0), Vector3(0.2, 0.03, 0.2), Color("c9503f"), 4, 14)
	Homely._hoop(k, Vector3(-0.1, 0.1, 0), 0.285, 0.035, Color("f7c23a"), Basis.IDENTITY, 18)
	k.blob(Vector3(-0.1, 0.1, 0), Vector3(0.26, 0.09, 0.26), Color("f0dca8"), 5, 14)
	var handle: Array[Vector3] = []
	for i in 11:
		var a := PI * i / 10.0
		handle.append(Vector3(-0.1 - cos(a) * 0.27, 0.08 + sin(a) * 0.34, 0))
	Homely._path(k, handle, 0.016, Color("4fa3a5"))
	k.rod(Vector3(0.3, 0.42, 0.1), Vector3(0.3, 0.0, 0.1), 0.032, 0.03, 8, Color("4fa3a5"))
	k.blob(Vector3(0.3, 0.44, 0.1), Vector3.ONE * 0.045, Color("4fa3a5").lightened(0.1), 4, 8)
	RoundLooks._board(k, Vector3(0.3, -0.16, 0.1), Vector3(0.2, 0.04, 0.32), 0.08, 0.016, Color("4fa3a5"), Basis(Vector3.RIGHT, PI * 0.5))
