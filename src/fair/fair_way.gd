class_name FairWay
extends ScoopWay
## The way from the sea to the wheel's ticket stand or to a cabinet, and back. It is the ice cream
## counter's way with a queue that begins somewhere else.

var first := Vector3(0, 0, 2.3)     # where the first one stands, in the piece's own space


func _front(p: Base.Piece, turn := 0.0) -> Vector3:
	return _foot(p.pos + first.rotated(Vector3.UP, p.yaw)) if turn == 0.0 else Vector3.INF


## Somebody walks these few steps first and then goes on along `trail`.
static func after(steps: PackedVector3Array, trail: Dictionary) -> Dictionary:
	var points := steps.duplicate()
	var times := PackedFloat32Array([0.0])
	for i in range(1, steps.size()):
		times.append(times[-1] + maxf(0.02, steps[i - 1].distance_to(steps[i]) / WALK))
	var later := times[-1] + maxf(0.02, steps[-1].distance_to(trail.points[0]) / WALK)
	for i in trail.points.size():
		points.append(trail.points[i])
		times.append(later + trail.times[i])
	var wet: Vector2 = trail.wet
	var hop_: Vector2 = trail.hop
	return {"points": points, "times": times, "wet": wet + Vector2.ONE * later, "hop": hop_ + Vector2.ONE * later if hop_.x >= 0.0 else hop_}
