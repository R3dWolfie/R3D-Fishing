class_name FridgeLooks
extends RefCounted
## A tall round-cornered fridge. Its front is a frame with glass in it, and light behind that.

const DOOR_Z := 0.375
const HINGE := Vector3(-0.56, 1.04, 0.33)
const HALF := Vector2(0.60, 0.965)      # of the door
const PANE := Vector2(0.505, 0.850)
const MID := Vector3(0, 1.075, 0)
const SHELL := Color("f0a88c")


static func build(k: MeshKit) -> void:
	body(k)
	lamp(k)
	door(k)


static func body(k: MeshKit) -> void:
	for x: float in [-0.44, 0.44]:
		for z: float in [-0.24, 0.24]:
			k.blob(Vector3(x, 0.045, z), Vector3(0.10, 0.055, 0.10), LivelyLooks.BARK, 6, 12)
	# Three walls, a floor and a roof, all with fat round edges, so the inside is really hollow.
	Homely._soft(k, MID + Vector3(0, 0, -0.335), Vector3(1.20, 1.96, 0.12), 0.055, SHELL)
	for s: float in [-1.0, 1.0]:
		Homely._soft(k, MID + Vector3(s * 0.555, 0, -0.02), Vector3(0.105, 1.95, 0.70), 0.050, SHELL)
	Homely._soft(k, MID + Vector3(0, 0.935, -0.02), Vector3(1.19, 0.115, 0.71), 0.055, SHELL)
	Homely._soft(k, MID + Vector3(0, -0.895, -0.02), Vector3(1.19, 0.190, 0.71), 0.055, SHELL)
	for y: float in BigFridge.SHELVES:
		RoundLooks._board(k, Vector3(0, y - 0.017, -0.01), Vector3(1.02, 0.018, 0.50), 0.05, 0.007, Color("d8ecef"))
		k.rod(Vector3(-0.50, y - 0.012, 0.245), Vector3(0.50, y - 0.012, 0.245), 0.011, 0.011, 8, LivelyLooks.BRASS)


## The pale back wall and a lamp in the roof.
static func lamp(k: MeshKit) -> void:
	Homely._soft(k, MID + Vector3(0, 0.02, -0.262), Vector3(1.03, 1.74, 0.030), 0.013, MeshKit.glow(Color("d9f1f5"), 0.34))
	k.rod(Vector3(-0.34, 1.930, 0.12), Vector3(0.34, 1.930, 0.12), 0.019, 0.019, 10, MeshKit.glow(Color("fffbe9"), 0.92))


## In the piece's own space, shut. It turns round HINGE.
static func door(k: MeshKit) -> void:
	ElectricLooks._frame(k, Vector3(0, MID.y, DOOR_Z), HALF, PANE, 0.080, LivelyLooks.CREAM)
	Homely._path(k, [Vector3(0.545, 1.33, 0.410), Vector3(0.550, 1.31, 0.470), Vector3(0.550, 0.90, 0.470), Vector3(0.545, 0.88, 0.410)], 0.021, LivelyLooks.BRASS)
	CafeLooks.scallop(k, Vector3(0, 1.960, 0.416), 0.060, 0.010, LivelyLooks.CORAL)


static func glass(k: MeshKit) -> void:
	var ring := ElectricLooks._ring(Vector3(0, MID.y, DOOR_Z + 0.005), PANE + Vector2.ONE * 0.01, 0.06)
	for i in ring.size():
		k.tri_out(Vector3(0, MID.y, DOOR_Z + 0.005), ring[i], ring[(i + 1) % ring.size()], Color.WHITE, Vector3(0, MID.y, 0))


## Where the snail is on the frame at some time of the day: x, y and which way is up for it.
static func round_the_frame(part: float) -> Vector3:
	var w := (HALF.x + PANE.x) * 0.5 - 0.008
	var h := (HALF.y + PANE.y) * 0.5
	var s := fposmod(part, 1.0) * 4.0 * (w + h)
	if s < 2.0 * w:
		return Vector3(-w + s, MID.y - h, 0.0)
	s -= 2.0 * w
	if s < 2.0 * h:
		return Vector3(w, MID.y - h + s, PI * 0.5)
	s -= 2.0 * h
	if s < 2.0 * w:
		return Vector3(w - s, MID.y + h, PI)
	return Vector3(-w, MID.y + h - (s - 2.0 * w), -PI * 0.5)


## A small tin snail with a magnet in it. It creeps towards +X.
static func snail(k: MeshKit) -> void:
	Homely._soft(k, Vector3(0.004, -0.014, 0.0), Vector3(0.066, 0.014, 0.018), 0.006, LivelyLooks.HONEY)
	k.blob(Vector3(0.036, -0.004, 0.0), Vector3(0.010, 0.013, 0.009), LivelyLooks.HONEY, 5, 9)
	for z: float in [-0.004, 0.005]:
		k.rod(Vector3(0.038, 0.004, z), Vector3(0.044, 0.018, z * 1.6), 0.0018, 0.0016, 5, LivelyLooks.HONEY)
		k.blob(Vector3(0.044, 0.019, z * 1.6), Vector3.ONE * 0.0032, LivelyLooks.INK, 4, 6)
	k.blob(Vector3(-0.004, 0.006, 0.0), Vector3(0.022, 0.021, 0.012), LivelyLooks.TEAL, 7, 13)
	k.blob(Vector3(-0.004, 0.007, 0.009), Vector3(0.011, 0.010, 0.006), LivelyLooks.CREAM, 5, 10)
