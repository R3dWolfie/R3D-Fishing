class_name HomeLooks
## Rounder, chubbier models for the first things everybody puts in a home: the bed, the table
## and the lamp. Same size, same heights to sleep, set things down and hang a light at.

const OAK := Homely.OAK
const HONEY := Homely.HONEY
const BARK := Homely.BARK
const CREAM := Homely.CREAM
const MILK := Homely.MILK
const QUILT := Color("e2604f")
const BRASS := Homely.BRASS
const STONE := Color("a49a9e")
const KINDS := ["bed", "table", "lamp", "lamp_post", "lamp_top", "lamp_glow"]


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"bed":
			_bed(k)
		"table":
			_table(k)
		"lamp":
			_lamp_post(k)
			_lamp_top(k)
		"lamp_post":
			_lamp_post(k)
		"lamp_top":
			_lamp_top(k)
		"lamp_glow":
			k.blob(Vector3(0, 1.34, 0), Vector3(0.105, 0.13, 0.105), MeshKit.glow(Color("ffcf7a"), 1.0), 6, 10)
		_:
			return false
	return true


## The head is at -Z. The quilt top stays where sleepers have always lain.
static func _bed(k: MeshKit) -> void:
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.98, 0.98]:
			k.blob(Vector3(x, 0.07, z), Vector3(0.1, 0.08, 0.1), BARK, 5, 10)
	Homely._soft(k, Vector3(0, 0.2, 0.03), Vector3(1.2, 0.2, 2.1), 0.085, OAK)
	Homely._cushion(k, Vector3(0, 0.35, 0.04), Vector3(1.08, 0.2, 2.0), MILK)
	Homely._cushion(k, Vector3(0, 0.43, 0.36), Vector3(1.17, 0.17, 1.4), QUILT)
	Homely._cushion(k, Vector3(0, 0.475, -0.33), Vector3(1.15, 0.11, 0.2), Color("f7e9c8"))
	for x: float in [-0.33, 0.0, 0.33]:
		for z: float in [0.08, 0.5, 0.92]:
			k.blob(Vector3(x, 0.515, z), Vector3(0.034, 0.018, 0.034), Color("f7e9c8"), 4, 8)
	Homely._cushion(k, Vector3(0, 0.53, -0.72), Vector3(0.74, 0.18, 0.4), Color.WHITE, Basis(Vector3.RIGHT, -0.12))
	# An arched headboard between two posts with round knobs.
	Homely._soft(k, Vector3(0, 0.6, -1.06), Vector3(1.04, 0.66, 0.09), 0.04, HONEY)
	k.blob(Vector3(0, 0.92, -1.06), Vector3(0.5, 0.2, 0.045), HONEY, 6, 16)
	k.blob(Vector3(0, 0.75, -1.0), Vector3(0.12, 0.1, 0.03), CREAM, 5, 10)
	for x: float in [-0.56, 0.56]:
		k.rod(Vector3(x, 0.12, -1.06), Vector3(x, 0.95, -1.06), 0.06, 0.055, 10, OAK)
		k.blob(Vector3(x, 1.0, -1.06), Vector3.ONE * 0.075, OAK.lightened(0.08), 5, 10)
		k.rod(Vector3(x, 0.12, 1.06), Vector3(x, 0.5, 1.06), 0.055, 0.05, 10, OAK)
		k.blob(Vector3(x, 0.54, 1.06), Vector3.ONE * 0.065, OAK.lightened(0.08), 5, 10)
	k.rod(Vector3(-0.53, 0.43, 1.07), Vector3(0.53, 0.43, 1.07), 0.045, 0.045, 9, HONEY)


static func _table(k: MeshKit) -> void:
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.37, 0.37]:
			k.blob(Vector3(x, 0.045, z), Vector3(0.07, 0.05, 0.07), BARK, 5, 9)
			k.rod(Vector3(x, 0.07, z), Vector3(x, 0.3, z), 0.042, 0.055, 9, OAK)
			k.blob(Vector3(x, 0.36, z), Vector3(0.075, 0.09, 0.075), OAK.lightened(0.06), 5, 10)
			k.rod(Vector3(x, 0.42, z), Vector3(x, 0.68, z), 0.05, 0.045, 9, OAK)
	Homely._soft(k, Vector3(0, 0.65, 0), Vector3(1.32, 0.09, 0.84), 0.04, OAK.darkened(0.08))
	Homely._soft(k, Vector3(0, 0.745, 0), Vector3(1.5, 0.1, 1.0), 0.05, HONEY)
	Homely._soft(k, Vector3(0, 0.79, 0), Vector3(1.38, 0.012, 0.88), 0.005, HONEY.lightened(0.08))


## A lantern on a hook, on a post with a round stone foot. The lantern swings from 1.64.
static func _lamp_post(k: MeshKit) -> void:
	k.blob(Vector3(-0.16, 0.06, 0), Vector3(0.2, 0.09, 0.18), STONE, 6, 12)
	k.rod(Vector3(-0.16, 0.1, 0), Vector3(-0.16, 1.6, 0), 0.05, 0.038, 9, BARK)
	for y: float in [0.16, 0.9]:
		Homely._hoop(k, Vector3(-0.16, y, 0), 0.052, 0.016, BRASS, Basis.IDENTITY, 12)
	Homely._path(k, [Vector3(-0.16, 1.58, 0), Vector3(-0.15, 1.68, 0), Vector3(-0.06, 1.71, 0), Vector3(0.0, 1.66, 0)], 0.026, BARK)
	k.blob(Vector3(-0.16, 1.62, 0), Vector3.ONE * 0.048, BRASS, 4, 8)


static func _lamp_top(k: MeshKit) -> void:
	k.rod(Vector3(0, 1.64, 0), Vector3(0, 1.53, 0), 0.012, 0.012, 6, BRASS)
	Homely._hoop(k, Vector3(0, 1.645, 0), 0.03, 0.008, BRASS, Basis(Vector3.RIGHT, PI * 0.5), 8)
	k.blob(Vector3(0, 1.5, 0), Vector3(0.155, 0.065, 0.155), OAK, 5, 12)
	k.blob(Vector3(0, 1.55, 0), Vector3(0.05, 0.035, 0.05), BRASS, 4, 8)
	k.blob(Vector3(0, 1.18, 0), Vector3(0.135, 0.05, 0.135), OAK, 5, 12)
	Homely._hoop(k, Vector3(0, 1.2, 0), 0.115, 0.014, BRASS, Basis.IDENTITY, 12)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var v := Vector3(cos(a), 0, sin(a))
		Homely._path(k, [Vector3(0, 1.19, 0) + v * 0.1, Vector3(0, 1.34, 0) + v * 0.15, Vector3(0, 1.48, 0) + v * 0.11], 0.016, BRASS.darkened(0.12))
