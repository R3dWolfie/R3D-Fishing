class_name Figure
extends RefCounted
## The shape under the fur: how round somebody is and where the surface lies, so that
## paint and clothes fit everybody.

const SIZES := {"slim": 0.25, "normal": 0.29, "chubby": 0.33, "rounder": 0.37, "ball": 0.42}
const MIDDLE := Vector3(0, 0.35, 0)         # of the belly, in body space
const HEAD := Vector3(0, 0.34, 0)           # of the head, in head space
const SKULL := Vector3(0.44, 0.37, 0.39)
const NECK := 0.615

var round := 0.33
var skull := SKULL
var shoulders: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]     # from the shoulder
var hip := 0.135


func _init(size: String, head := Vector3.ONE) -> void:
	round = SIZES.get(size, 0.33)
	skull = SKULL * head
	hip = 0.07 + round * 0.2
	var x := girth(0.53).x - 0.035
	shoulders = [Vector3(-x, 0.53, 0), Vector3(x, 0.53, 0)]
	hands = [Vector3(-0.1 - round * 0.1, -0.175, -0.05), Vector3(0.05, -0.085, -0.24 - round * 0.1)]


## Half width and half depth of the body at a height.
func girth(y: float) -> Vector2:
	var t := (y - MIDDLE.y) / (0.42 if y > MIDDLE.y else 0.235)
	var r := round * sqrt(maxf(0.0, 1.0 - t * t))
	return Vector2(r, r * 0.94)


## A point on the body, `a` around from the front, `out` away from it. Below `hang`
## cloth falls straight down instead of tucking in.
func body_at(a: float, y: float, out := 0.0, hang := 0.0) -> Vector3:
	var g := girth(maxf(y, hang)) + Vector2.ONE * out
	return Vector3(sin(a) * g.x, y, -cos(a) * g.y)


## The same for paint: `out` is straight away from the surface, also under the belly.
func on_body(a: float, y: float, out: float, even := false) -> Vector3:
	y = clampf(y, 0.12, 0.68)
	# Towards the ends a degree is less wide, so go further round to keep the shape.
	if even:
		a *= clampf(round / maxf(girth(y).x, 0.001), 1.0, 2.2)
	var p := body_at(a, y)
	var high := 0.42 if y > MIDDLE.y else 0.235
	var n := Vector3(p.x / (round * round), (y - MIDDLE.y) / (high * high), p.z / (round * round * 0.88))
	return p + n.normalized() * out


## A point on the head: `yaw` around from the front, `pitch` up.
func head_at(yaw: float, pitch: float, out := 0.0) -> Vector3:
	var d := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	# Cheeks: fuller below the eyes.
	var cheek := exp(-pow((pitch + 0.32) / 0.42, 2.0))
	var p := d * skull
	p.x *= 1.0 + 0.085 * cheek
	p.z *= 1.0 + 0.03 * cheek
	return HEAD + p + d * out


## Stands on the head there, looking outwards (-Z), Y up.
func on_head(yaw: float, pitch: float, out := 0.0) -> Transform3D:
	var p := head_at(yaw, pitch, out)
	var d := (p - HEAD) / (skull * skull)
	return Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), p)
