class_name SnowFigure
extends Figure
## The shape under a snow animal's hat and scarf: a ball with a head on it. The Wardrobe's clothes
## are sewn round a Figure, so with this one they fit.

const WIDE := 0.43                  # of the body, before it's made as big as it was rolled
const HIGH := 0.36
const MIDDLE_AT := 0.36
const SKULL_WIDE := 0.42


func _init() -> void:
	super("ball")
	round = WIDE
	skull = Vector3(SKULL_WIDE, 0.385, 0.40)
	shoulders = [Vector3(-0.36, 0.50, 0), Vector3(0.36, 0.50, 0)]


func girth(y: float) -> Vector2:
	var t := clampf((y - MIDDLE_AT) / HIGH, -1.0, 1.0)
	var r := WIDE * sqrt(maxf(0.0, 1.0 - t * t))
	return Vector2(r, r)


## Straight out from the ball, also underneath.
func on_body(a: float, y: float, out: float, _even := false) -> Vector3:
	var p := body_at(a, clampf(y, 0.02, 0.70))
	var n := Vector3(p.x / (WIDE * WIDE), (p.y - MIDDLE_AT) / (HIGH * HIGH), p.z / (WIDE * WIDE)).normalized()
	return p + n * out
