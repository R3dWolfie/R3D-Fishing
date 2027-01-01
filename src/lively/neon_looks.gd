class_name NeonLooks
extends RefCounted
## The board a neon sign is on, and the drawing as round glass tubes.

const CELL := 0.0655
const TUBE := 0.0165
const MID := 1.46                   # how high the middle hangs
const LEG := 0.52
const BOARD := Color("3d3350")
const EDGE := Color("e7b877")

static var _tubes := {}


static func face(feet: bool) -> Vector3:
	return Vector3(0, MID, 0.085 if feet else -0.050)


static func build(k: MeshKit, feet: bool) -> void:
	board(k, feet)
	_draw(k, NeonSign.fish(), face(feet))


static func board(k: MeshKit, feet: bool) -> void:
	var at := face(feet) - Vector3(0, 0, 0.052)
	CafeLooks._plank(k, at - Vector3(0, 0, 0.012), Vector3(1.60, 0.96, 0.052), 0.20, EDGE)
	CafeLooks._plank(k, at + Vector3(0, 0, 0.010), Vector3(1.52, 0.88, 0.046), 0.17, BOARD)
	# A box for the sparks, with a wire to the tubes.
	Homely._soft(k, at + Vector3(0.0, -0.535, -0.010), Vector3(0.26, 0.095, 0.080), 0.034, LivelyLooks.CREAM)
	k.blob(at + Vector3(0.080, -0.535, 0.032), Vector3(0.016, 0.016, 0.009), LivelyLooks.CORAL, 5, 11)
	for x: float in [-0.07, 0.02]:
		k.rod(at + Vector3(x, -0.50, 0.012), at + Vector3(x, -0.462, 0.012), 0.012, 0.012, 7, LivelyLooks.INK)
	if feet:
		for s: float in [-1.0, 1.0]:
			k.rod(Vector3(s * LEG, 0.05, 0), Vector3(s * LEG, 1.02, 0), 0.040, 0.034, 12, LivelyLooks.WOOD)
			k.blob(Vector3(s * LEG, 1.02, 0.0), Vector3(0.046, 0.040, 0.046), LivelyLooks.HONEY, 6, 12)
			Homely._soft(k, Vector3(s * LEG, 0.045, 0), Vector3(0.12, 0.075, 0.330), 0.034, LivelyLooks.BARK)
			k.rod(Vector3(s * LEG, 0.98, 0.012), Vector3(s * LEG, 1.30, 0.012), 0.024, 0.020, 9, LivelyLooks.WOOD)
		k.rod(Vector3(-LEG, 0.34, 0), Vector3(LEG, 0.34, 0), 0.024, 0.024, 9, LivelyLooks.HONEY)
	else:
		for s: float in [-1.0, 1.0]:
			k.rod(at + Vector3(s * 0.45, 0.47, -0.01), at + Vector3(s * 0.45, 0.535, -0.03), 0.010, 0.010, 7, LivelyLooks.BRASS)
			k.blob(at + Vector3(s * 0.45, 0.54, -0.03), Vector3.ONE * 0.020, LivelyLooks.BRASS, 5, 10)


static func spot(x: int, y: int) -> Vector3:
	return Vector3((x - (NeonSign.WIDE - 1) * 0.5) * CELL, ((NeonSign.HIGH - 1) * 0.5 - y) * CELL, 0)


static func tubes(dots: PackedByteArray) -> ArrayMesh:
	var key := hash(dots)
	if not _tubes.has(key):
		if _tubes.size() > 40:
			_tubes.clear()
		var k := MeshKit.new()
		_draw(k, dots, Vector3.ZERO)
		k.soften()
		_tubes[key] = k.commit() if not k.verts.is_empty() else null
	return _tubes[key]


## A round joint on every dot, and a tube to each dot of its colour beside it. Slanted only where
## there's no way round the corner, so a filled patch is a grid and not a net.
static func _draw(k: MeshKit, dots: PackedByteArray, at: Vector3) -> void:
	for y in NeonSign.HIGH:
		for x in NeonSign.WIDE:
			var paint := NeonSign.dot(dots, x, y)
			if paint == 0:
				continue
			var col := MeshKit.glow(NeonSign.PAINTS[paint - 1], 0.94)
			var here := at + spot(x, y)
			var alone := true
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				if NeonSign.dot(dots, x + d.x, y + d.y) != paint:
					continue
				if d.x != 0 and d.y != 0 and (NeonSign.dot(dots, x + d.x, y) == paint or NeonSign.dot(dots, x, y + d.y) == paint):
					continue
				k.rod(here, at + spot(x + d.x, y + d.y), TUBE, TUBE, 8, col, false)
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					alone = alone and (dx == 0 and dy == 0 or NeonSign.dot(dots, x + dx, y + dy) != paint)
			k.blob(here, Vector3.ONE * TUBE * (1.55 if alone else 1.02), col, 5, 8)


## The light it throws on the floor in front of it.
static func tint(dots: PackedByteArray) -> Color:
	var sum := Color(0, 0, 0)
	var n := 0
	for y in NeonSign.HIGH:
		for x in NeonSign.WIDE:
			var paint := NeonSign.dot(dots, x, y)
			if paint > 0:
				sum += NeonSign.PAINTS[paint - 1]
				n += 1
	return Color(sum.r / n, sum.g / n, sum.b / n).lerp(Color.WHITE, 0.15) if n > 0 else Color.WHITE
