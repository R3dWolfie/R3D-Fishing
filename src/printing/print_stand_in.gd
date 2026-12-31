class_name PrintStandIn
## STAND-IN for the printer piece, only so the shop can be built and tested without it. Goes when the real one comes,
## together with its two lines in src/base/pieces.gd.

const PIECES := {
	PrintData.PRINTER: {"name": "Shop printer", "tab": "Work", "slot": "free", "cost": {"plank": 4, "copper": 3, "gear": 2}, "size": Vector3(0.9, 1.2, 0.8), "dry": true, "about": "Prints what people order. It wobbles"},
}


static func build(k: MeshKit, kind: String) -> bool:
	if kind != PrintData.PRINTER:
		return false
	Homely._soft(k, Vector3(0, 0.40, 0), Vector3(0.86, 0.80, 0.72), 0.12, Color("d9b483"))
	Homely._soft(k, Vector3(0, 0.84, 0), Vector3(0.70, 0.08, 0.58), 0.03, Color("5a8f92"))
	for x: float in [-0.32, 0.32]:
		k.rod(Vector3(x, 0.84, -0.12), Vector3(x, 1.14, -0.12), 0.04, 0.04, 10, Color("e8705c"))
	k.rod(Vector3(-0.34, 1.14, -0.12), Vector3(0.34, 1.14, -0.12), 0.045, 0.045, 10, Color("e8705c"))
	return true
