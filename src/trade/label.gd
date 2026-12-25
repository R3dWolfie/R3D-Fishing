class_name GoodsLabel
extends RefCounted
## A company's label: round paper of 24 x 24 dots, each one of eight colours or bare paper. It travels and
## is saved as 288 bytes, two dots in each. On a jar it's laid on in little coloured patches of the
## jar's own shape, so it shows wherever the jar does: in a paw, in a crate, in the pack.

const SIDE := 24
const BYTES := SIDE * SIDE / 2
const PAPER := Color("fff6e0")
## Paint number 1 to 8. 0 is paper.
const PAINTS := [Color("3b2f3f"), Color("96603c"), Color("e2412f"), Color("f58a2b"), Color("fbd23c"), Color("57ad58"), Color("3c93d6"), Color("f78bb4")]
const GLOW := 0.10                  # so that a drawing can be read in the shade too
const PIECE := 3                    # the widest patch, in dots: more wouldn't follow a round jar

static var _cuts := {}              # hash of the dots -> [[x, y, wide, high, paint], ...]


static func blank() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BYTES)
	return out


static func on_paper(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < SIDE and y < SIDE and Vector2(x + 0.5 - SIDE * 0.5, y + 0.5 - SIDE * 0.5).length() <= SIDE * 0.5 - 0.1


static func dot(dots: PackedByteArray, x: int, y: int) -> int:
	var i := y * SIDE + x
	return dots[i >> 1] >> (4 if i & 1 else 0) & 15


static func set_dot(dots: PackedByteArray, x: int, y: int, paint: int) -> void:
	if on_paper(x, y):
		var i := y * SIDE + x
		dots[i >> 1] = dots[i >> 1] & 15 | paint << 4 if i & 1 else dots[i >> 1] & 240 | paint


## Whatever somebody sends: exactly as long as a label is, and nothing in it but our paints.
static func fits(dots: Variant) -> bool:
	if dots is not PackedByteArray or dots.size() != BYTES:
		return false
	for b: int in dots:
		if b & 15 > PAINTS.size() or b >> 4 > PAINTS.size():
			return false
	return true


static func empty(dots: PackedByteArray) -> bool:
	for b in dots:
		if b != 0:
			return false
	return true


static func color(paint: int) -> Color:
	return PAPER if paint <= 0 or paint > PAINTS.size() else PAINTS[paint - 1]


## The picture for a window: one pixel a dot.
static func image(dots: PackedByteArray) -> Image:
	var out := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			out.set_pixel(x, y, color(dot(dots, x, y)) if on_paper(x, y) else Color(0, 0, 0, 0))
	return out


# ------------------------------------------------------------------ on a thing

## Same dots side by side are one patch, then the same runs below each other.
static func cuts(dots: PackedByteArray) -> Array:
	var key := hash(dots)
	if _cuts.has(key):
		return _cuts[key]
	var out: Array = []
	var open := {}                   # Vector3i(x, wide, paint) -> its place in `out`, still growing down
	for y in SIDE:
		var now := {}
		var x := 0
		while x < SIDE:
			if not on_paper(x, y):
				x += 1
				continue
			var paint := dot(dots, x, y)
			var wide := 1
			while wide < PIECE and (x + wide) % PIECE != 0 and on_paper(x + wide, y) and dot(dots, x + wide, y) == paint:
				wide += 1
			var run := Vector3i(x, wide, paint)
			if open.has(run):
				out[open[run]][3] += 1
				now[run] = open[run]
			else:
				now[run] = out.size()
				out.append([x, y, wide, 1, paint])
			x += wide
		open = now
	if _cuts.size() > 80:
		_cuts.clear()
	_cuts[key] = out
	return out


## Lays the label on something. `at` gives the place for (u, v) from -1 to 1, right and up, and `out` is a
## point behind it, so that everything faces away from there. A rim of card holds the edge.
static func lay(k: MeshKit, dots: PackedByteArray, at: Callable, inside: Vector3, rim := Color("e3cb9d")) -> void:
	var step := 2.0 / SIDE
	for cut: Array in cuts(dots if fits(dots) else blank()):
		var u0: float = -1.0 + cut[0] * step
		var v0: float = 1.0 - cut[1] * step
		var u1: float = u0 + cut[2] * step
		var v1: float = v0 - cut[3] * step
		k.quad_out(at.call(u0, v0, 0.0), at.call(u1, v0, 0.0), at.call(u1, v1, 0.0), at.call(u0, v1, 0.0), MeshKit.glow(color(cut[4]), GLOW), inside)
	var round_ := 40
	for i in round_:
		var a := TAU * i / round_
		var b := TAU * (i + 1) / round_
		var ring: Array = []
		for r: Array in [[0.93, 0.010], [1.0, 0.026], [1.07, 0.0]]:
			ring.append([at.call(cos(a) * r[0], sin(a) * r[0], r[1]), at.call(cos(b) * r[0], sin(b) * r[0], r[1])])
		for j in 2:
			k.quad_out(ring[j][0], ring[j][1], ring[j + 1][1], ring[j + 1][0], rim, inside)
