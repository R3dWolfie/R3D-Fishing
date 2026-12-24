class_name LittleShape
extends RefCounted
## How they're built, as sums. `grown` runs from 0 to 4 and everything follows from it: small
## ones are nearly all head, big ones long and calm. The middle of the head is at 0, 0, 0 and
## they look along -Z. A place on the skin is two angles seen from the nose, x to the side and
## y up; past a quarter turn it's how many half heads further back.

const LONG := [0.5, 2.5, 6.0, 12.0, 18.0]            # metres from nose to tail
const HEAD := [0.128, 0.40, 0.74, 1.10, 1.42]         # half a head
const SNOUT := [0.92, 1.06, 1.36, 1.62, 1.70]
const WIDE := [1.10, 1.07, 1.02, 0.98, 0.96]
const HIGH := [0.96, 0.94, 0.88, 0.84, 0.82]
const FAN := [0.23, 0.215, 0.19, 0.165, 0.155]        # of the whole length
const DROP := [0.00, 0.05, 0.14, 0.20, 0.22]          # how far the nose hangs below the middle
const EYE := [0.345, 0.300, 0.235, 0.170, 0.150]
const EYE_X := [0.76, 0.84, 0.98, 1.10, 1.12]
const EYE_Y := [0.16, 0.20, 0.32, 0.38, 0.40]
## How thick the body is, from the head to the tail, in half heads.
const BODY := [
	[1.0, 0.97, 0.88, 0.70, 0.46, 0.24, 0.13],
	[1.0, 0.93, 0.90, 0.80, 0.58, 0.31, 0.12],
	[1.0, 0.90, 0.92, 0.88, 0.69, 0.40, 0.12],
	[1.0, 0.88, 0.93, 0.92, 0.76, 0.46, 0.12],
	[1.0, 0.88, 0.94, 0.94, 0.80, 0.50, 0.12],
]
## The other eyes of a row: place next to the big one, how big, and when they open.
const MORE := [[0.42, 0.10, 0.72, 1.5], [-0.33, -0.02, 0.62, 2.35], [0.76, 0.17, 0.54, 2.5], [-0.58, -0.07, 0.44, 2.65]]
## Soft bumps on the head: where, how wide, how far out.
const BUMPS := [[0.74, -0.34, 0.36, 0.30, 0.075], [0.21, -0.27, 0.22, 0.17, 0.060], [0.0, -0.66, 0.34, 0.20, 0.050], [0.0, 0.04, 0.17, 0.13, 0.030]]

var grown := 0.0
var long := 0.5
var h := 0.13
var snout := 1.0
var wide := 1.0
var high := 1.0
var drop := 0.0
var fan := 0.1
var back := 0.3              # where the body ends and the tail fin begins
var eye := 0.3
var eye_at := Vector2.ZERO
var _body: Array[float] = []


func _init(how_grown: float) -> void:
	grown = clampf(how_grown, 0.0, 4.0)
	long = of(LONG)
	h = of(HEAD)
	snout = of(SNOUT)
	wide = of(WIDE)
	high = of(HIGH)
	drop = of(DROP)
	fan = of(FAN) * long
	back = long - snout * h - fan * 0.86
	eye = of(EYE)
	eye_at = Vector2(of(EYE_X), of(EYE_Y))
	for i in BODY[0].size():
		_body.append(of(BODY.map(func(row: Array) -> float: return row[i])))


## The value between two sizes.
func of(list: Array) -> float:
	var i := mini(int(grown), list.size() - 2)
	return lerpf(list[i], list[i + 1], grown - i)


## How thick the body is at `s`, 0 behind the head to 1 at the root of the tail.
func thick(s: float) -> float:
	var f := clampf(s, 0.0, 1.0) * (_body.size() - 1)
	var i := mini(int(f), _body.size() - 2)
	return cubic_interpolate(_body[i], _body[i + 1], _body[maxi(i - 1, 0)], _body[mini(i + 2, _body.size() - 1)], f - i)


## The skin at `far` from the nose (a quarter turn is the widest place of the head) and `a` round
## it, 0 to the right and a quarter turn up.
func at(far: float, a: float) -> Vector3:
	var round_ := Vector2(cos(a), sin(a))
	var out := Vector3(round_.x, round_.y, 0.0)
	var p: Vector3
	var front := far < PI * 0.5
	if front:
		var blunt := lerpf(0.86, 0.66, clampf(grown / 3.0, 0.0, 1.0))
		var k := pow(maxf(sin(far), 0.0), blunt)
		var ahead := pow(maxf(cos(far), 0.0), blunt)
		# Longer snouts are slimmer in front.
		var slim := 1.0 - (snout - 0.92) * 0.40 * ahead
		p = Vector3(round_.x * wide * k * slim, round_.y * high * k * slim - drop * ahead * ahead, -snout * ahead)
		out = Vector3(round_.x * sin(far), round_.y * sin(far), -cos(far))
	else:
		var z := (far - PI * 0.5) * h
		var s := z / back
		var r := thick(s)
		# A round belly hangs a little, and the root of the tail is flat like a fish's.
		var flat := smoothstep(0.55, 1.0, s)
		var belly := 1.0 + 0.10 * sin(PI * clampf(s * 1.25, 0.0, 1.0)) * maxf(-round_.y, 0.0)
		p = Vector3(round_.x * r * wide * lerpf(1.0, 0.62, flat), round_.y * r * high * belly * lerpf(1.0, 1.35, flat), z / h)
	var f := Vector2(absf(round_.x), round_.y) * far
	var more := 0.0
	for b: Array in BUMPS:
		var d := Vector2((f.x - b[0]) / b[2], (f.y - b[1]) / b[3])
		more += b[4] * exp(-d.length_squared())
	return (p + out * more) * h


func skin(f: Vector2) -> Vector3:
	return at(f.length(), f.angle())


## Which way is out, there.
func out(f: Vector2) -> Vector3:
	var e := 0.02
	var n := (skin(f + Vector2(e, 0)) - skin(f - Vector2(e, 0))).cross(skin(f + Vector2(0, e)) - skin(f - Vector2(0, e))).normalized()
	return n if n.dot(skin(f) - Vector3(0, 0, maxf(skin(f).z, 0.0))) > 0.0 else -n


## All eyes on one side: [place, which way it looks, size, how far it has grown in].
func eyes() -> Array:
	var list := [[eye_at, eye, 1.0]]
	for m: Array in MORE:
		var here := clampf((grown - m[3]) / 0.45, 0.0, 1.0)
		if here > 0.0:
			list.append([eye_at + Vector2(m[0], m[1]), eye * m[2], here])
	return list


## Where the lowest point is under the middle line, for lying down. `s` below 0 is the head.
func under(s: float) -> float:
	return -at(PI * 0.5 + maxf(s, 0.0) * back / h, -PI * 0.5).y


## And the highest over it.
func top(s: float) -> float:
	return at(PI * 0.5 + maxf(s, 0.0) / h, PI * 0.5).y
