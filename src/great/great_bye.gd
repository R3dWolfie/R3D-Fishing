class_name GreatBye
extends GreatMotion
## Goodbye, in seconds from when the last one is on the pier again. She stays a moment, shuts all
## her eyes once, for a long time, lifts her chin off, and the sea closes over her.

const BLINK := 3.6
const LIFT := 6.4
const SINK := 8.6
const GONE := 15.0
const LAST := 20.0

var _way: GreatPath
var _from := 0.0
var _flew := false


## `after` 1: she comes from the ride, 0: she has lain there all the time.
func _init(after := 0) -> void:
	_flew = after == 1


func _plan() -> PackedFloat32Array:
	begin = 0.0
	if _flew:
		var places := GreatFlight.WAY.slice(38)
		places.reverse()
		places.append_array([Vector3(200, -70, -255), Vector3(224, -70, -330), Vector3(120, -70, -436), Vector3(0, -70, -520), Vector3(0, -70, -700)])
		_way = GreatPath.new(places, 4.0, false)
	else:
		_way = GreatPath.new(GreatFace.REST, 4.0, false)
	var out := PackedFloat32Array()
	out.resize(int(LAST / STEP) + 1)
	return out


func _goal(t: float, _d: float, _fast: float) -> Transform3D:
	var here := GreatFace.REST[0] + Vector3(0.35 * sin(t * 0.23), 0.42 * sin(t * 0.86), 0)
	var lift := smoothstep(LIFT, LIFT + 1.8, t)
	var sink := pow(clampf((t - SINK) / (GONE - SINK), 0.0, 1.0), 1.7)
	here += GreatFace.AHEAD * (-16.0 * lift - 60.0 * sink) + Vector3.UP * (7.0 * lift - 125.0 * sink)
	# Her nose goes under last.
	return Transform3D(_facing((GreatFace.AHEAD + Vector3.UP * (0.12 * lift + 0.62 * smoothstep(0.0, 0.5, sink))).normalized(), 0.03 * sin(t * 0.37)), here)


func _piece(_i: int, s: float, t: float, _d: float) -> Vector3:
	var p := _way.at(NECK + s)
	if _flew:
		p.y -= 150.0 * smoothstep(330.0, 760.0, s)
	var share := clampf(s / LONG, 0.0, 1.0)
	var r := GreatMeshes.radius(share, GreatBody.BIG.thick) * 10.5
	p.y += (50.0 - r) * smoothstep(-80.0, -58.0, p.y) * (1.0 - smoothstep(-40.0, -20.0, p.y)) * smoothstep(260.0, 420.0, s)
	# The arch goes down first, then the rest, from the tail to the neck.
	var late := t - SINK + 2.6 * share
	p.y -= 130.0 * smoothstep(0.0, 5.5, late)
	p -= GreatFace.AHEAD * 60.0 * smoothstep(0.0, 6.0, late) * (1.0 - share)
	return p


func _ray(k: int, way: Vector3, t: float, _fast: float) -> float:
	var i := k % 8
	return lerpf(0.11 + 0.07 * sin(t * 0.86 - i * 0.35) + 0.55 * clampf(-way.y * 1.3 - 0.1, 0.0, 1.0), 1.0, smoothstep(LIFT + 0.6, SINK + 1.8, t - i * 0.05))


func _own_hits() -> Array:
	# The sea closes over her, it doesn't burst: low and in strings, not a wall.
	var shut := hit(Vector2(-30, -124), SINK + 2.4, 2.9, 19.0, Vector2(56, 26), atan2(GreatFace.AHEAD.z, GreatFace.AHEAD.x), 60.0, 3.0)
	shut["sheet"] = 0.5
	return [shut]


func swell(_t: float) -> Array:
	return [Vector4.ZERO, Vector4(34, 34, 34, 0)]
