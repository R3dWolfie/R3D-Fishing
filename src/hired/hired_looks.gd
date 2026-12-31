class_name HiredLooks
## The bunk bed, and the sack somebody carries home.

const LIE := [0.58, 1.76]          # how high a sleeper lies, below and above
const QUILTS := [Color("4f8fa8"), Color("d98a4e")]


static func build(k: MeshKit, kind: String) -> bool:
	if kind != HiredData.BUNK:
		return false
	var oak := HomeLooks.OAK
	var honey := HomeLooks.HONEY
	for x: float in [-0.57, 0.57]:
		for z: float in [-1.05, 1.05]:
			k.blob(Vector3(x, 0.06, z), Vector3(0.1, 0.07, 0.1), HomeLooks.BARK, 5, 10)
			k.rod(Vector3(x, 0.08, z), Vector3(x, 2.3, z), 0.062, 0.055, 10, oak)
			k.blob(Vector3(x, 2.36, z), Vector3.ONE * 0.08, oak.lightened(0.08), 6, 12)
	for tier in 2:
		var y := bed(tier)
		Homely._soft(k, Vector3(0, y + 0.16, 0), Vector3(1.16, 0.26, 2.1), 0.09, oak)
		Homely._cushion(k, Vector3(0, y + 0.35, 0.0), Vector3(1.04, 0.2, 2.0), HomeLooks.MILK)
		Homely._cushion(k, Vector3(0, y + 0.43, 0.33), Vector3(1.08, 0.17, 1.36), QUILTS[tier])
		Homely._cushion(k, Vector3(0, y + 0.475, -0.33), Vector3(1.06, 0.11, 0.2), Color("f7e9c8"))
		Homely._cushion(k, Vector3(0, y + 0.53, -0.72), Vector3(0.72, 0.17, 0.38), Color.WHITE, Basis(Vector3.RIGHT, -0.12))
		for z: float in [-1.05, 1.05]:
			Homely._soft(k, Vector3(0, y + 0.52, z), Vector3(1.04, 0.42, 0.08), 0.036, honey)
	# A rail so nobody falls out, open where the ladder is.
	k.rod(Vector3(-0.57, 2.08, -1.05), Vector3(-0.57, 2.08, 1.05), 0.036, 0.036, 9, honey)
	k.rod(Vector3(0.57, 2.08, -1.05), Vector3(0.57, 2.08, 0.36), 0.036, 0.036, 9, honey)
	k.rod(Vector3(0.57, 1.54, 0.36), Vector3(0.57, 2.11, 0.36), 0.034, 0.034, 9, honey)
	k.rod(Vector3(0.6, 0.06, 0.42), Vector3(0.6, 1.64, 0.42), 0.034, 0.034, 8, honey)
	k.rod(Vector3(0.6, 0.06, 0.88), Vector3(0.6, 1.64, 0.88), 0.034, 0.034, 8, honey)
	for i in 4:
		k.rod(Vector3(0.6, 0.32 + i * 0.32, 0.40), Vector3(0.6, 0.32 + i * 0.32, 0.90), 0.03, 0.03, 8, oak.lightened(0.1))
	return true


## How far this mattress is above that of an ordinary bed.
static func bed(tier: int) -> float:
	return LIE[clampi(tier, 0, 1)] - 0.54


static func lies_at(p: Base.Piece, tier: int) -> Vector3:
	return p.pos + Vector3(0.0, LIE[clampi(tier, 0, 1)] - 0.12, 0.29).rotated(Vector3.UP, p.yaw)


## A sack on the back, with a bit of what's in it looking out.
static func sack(k: MeshKit) -> void:
	var cloth := Color("c9a978")
	k.blob(Vector3(0, 0, 0), Vector3(0.25, 0.27, 0.19), cloth, 10, 18)
	k.blob(Vector3(0, -0.13, 0.01), Vector3(0.27, 0.17, 0.20), cloth.darkened(0.06), 9, 18)
	k.blob(Vector3(0, 0.25, 0), Vector3(0.15, 0.05, 0.12), cloth.lightened(0.1), 6, 14)
	k.rod(Vector3(-0.13, 0.205, 0), Vector3(0.13, 0.205, 0), 0.10, 0.10, 12, Color("8a5a44"))
