class_name GreatPath
extends RefCounted
## A way through the sea and the air, for something so long that its tail is still arriving when
## its head has been there for a while. Every part follows the head along the same line.

var step := 8.0                    # metres between two points kept
var _at := PackedVector3Array()
var _up := PackedVector3Array()


## A soft line near these places, first the start. Where it bends in the air the belly is on the inside.
func _init(places: Array, every := 8.0, backs := true) -> void:
	step = every
	var rough := PackedVector3Array()
	var p := PackedVector3Array(places)
	p.insert(0, p[0] * 2.0 - p[1])
	p.append(p[-1] * 2.0 - p[-2])
	for i in p.size() - 3:
		for k in 24:
			var t := k / 24.0
			rough.append((p[i] * pow(1.0 - t, 3.0) + p[i + 1] * (3.0 * t * t * t - 6.0 * t * t + 4.0) + p[i + 2] * (-3.0 * t * t * t + 3.0 * t * t + 3.0 * t + 1.0) + p[i + 3] * t * t * t) / 6.0)
	var left := 0.0
	_at.append(rough[0])
	for i in rough.size() - 1:
		var far := rough[i].distance_to(rough[i + 1])
		while left + far >= step:
			var share := (step - left) / far
			rough[i] = rough[i].lerp(rough[i + 1], share)
			_at.append(rough[i])
			far = rough[i].distance_to(rough[i + 1])
			left = 0.0
		left += far
	if backs:
		_turn_over()


func length() -> float:
	return (_at.size() - 1) * step


func _way(i: int) -> Vector3:
	return (_at[mini(i + 1, _at.size() - 1)] - _at[maxi(i - 1, 0)]).normalized()


## Which way its back is at each point: carried along without twisting, then turned slowly to
## the outside of the bends. The end, where the head comes to rest, has its back up.
func _turn_over() -> void:
	var n := _at.size()
	var carried := PackedVector3Array()
	carried.resize(n)
	var up := Vector3.UP
	for i in range(n - 1, -1, -1):
		var way := _way(i)
		up = (up - way * up.dot(way)).normalized()
		carried[i] = up
	var bend := PackedVector3Array()
	for i in n:
		var sum := Vector3.ZERO
		for k in range(-14, 15):
			var j := clampi(i + k, 1, n - 2)
			sum += (_way(j + 1) - _way(j - 1)) * (15.0 - absf(k))
		bend.append(sum)
	var most := 0.0
	for b in bend:
		most = maxf(most, b.length())
	var turn := PackedFloat32Array()
	turn.resize(n)
	var known := PackedInt32Array([])
	for i in n:
		var side := _way(i).cross(carried[i])
		turn[i] = atan2(-bend[i].dot(side), -bend[i].dot(carried[i]))
		if _at[i].y > -35.0 and bend[i].length() > most * 0.12 and i < n - 10:
			known.append(i)
	turn[n - 1] = 0.0
	known.append(n - 1)
	# Between the bends that show, straight on from one to the next.
	for k in range(known.size() - 2, -1, -1):
		var a := known[k]
		var b := known[k + 1]
		turn[a] = turn[b] + wrapf(turn[a] - turn[b], -PI, PI)
		for i in range(a + 1, b):
			turn[i] = lerpf(turn[a], turn[b], float(i - a) / (b - a))
	for i in known[0]:
		turn[i] = turn[known[0]]
	for i in n:
		var sum := 0.0
		var all := 0.0
		for k in range(-12, 13):
			var w := 13.0 - absf(k)
			sum += turn[clampi(i + k, 0, n - 1)] * w
			all += w
		var angle := sum / all if i < n - 1 else 0.0
		_up.append(carried[i].rotated(_way(i), angle))


## So many metres from the start. Before the start and after the end it goes straight on.
func at(far: float) -> Vector3:
	var f := far / step
	var last := _at.size() - 1
	if f <= 0.0:
		return _at[0] + (_at[0] - _at[1]).normalized() * -far
	if f >= last:
		return _at[last] + (_at[last] - _at[last - 1]).normalized() * (far - last * step)
	var i := int(f)
	return _at[i].lerp(_at[i + 1], f - i)


func up(far: float) -> Vector3:
	var last := _at.size() - 1
	var f := clampf(far / step, 0.0, last - 0.001)
	var i := int(f)
	return _up[i].lerp(_up[i + 1], f - i).normalized()


func way(far: float) -> Vector3:
	return (at(far + step * 0.75) - at(far - step * 0.75)).normalized()
