class_name StingRay
extends RefCounted
## A sand patch and a short response to a swimmer. The host picks the response.

const CYCLE := 54.0
const GLIDE := 31.0
const BURY := 38.0
const FLEE_TIME := 4.0
const FOOD_TIME := 10.0
const FLEE_SPEED := 1.65

var home := Vector3.ZERO
var loop := PackedVector2Array()
var phase := 0.0
var terrain: Terrain
var since := -100.0
var from := Vector3.ZERO
var to := Vector3.ZERO
var fed := false
var fish_peer := 0
var fed_until := -100.0
var puff_at := -100.0


func setup(nav: RayRoutes, index: int) -> void:
	terrain = nav.world.terrain
	loop.clear()
	since = -100.0
	var rng := RandomNumberGenerator.new()
	rng.seed = RayLook.mix(index, 385)
	phase = rng.randf() * CYCLE
	var start: Vector2 = RayRoutes.NURSERIES[index]
	for attempt in 85:
		var middle := start + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 4.0 + 0.37 * attempt)
		var radius := rng.randf_range(3.0, 5.3) if attempt < 54 else rng.randf_range(2.5, 3.6)
		var spots := PackedVector2Array()
		for j in 32:
			var xy := middle + Vector2.from_angle(j * TAU / 32.0) * radius
			var p := Vector3(xy.x, terrain.height(xy.x, xy.y), xy.y)
			if not nav.sand(p, 1.95):
				break
			spots.append(xy)
		if spots.size() == 32:
			home = Vector3(middle.x, terrain.height(middle.x, middle.y), middle.y)
			loop = spots
			return


func clear_patch(nav: RayRoutes) -> bool:
	for xy in loop:
		var p := Vector3(xy.x, terrain.height(xy.x, xy.y), xy.y)
		if not nav.sand(p, 1.95):
			return false
	return not loop.is_empty()


func stage(now: float) -> String:
	if now >= since and now < response_ends():
		return "fed" if fed else "startled"
	if now >= since and now < response_ends() + 8.0:
		return "gliding"
	var t := fposmod(now + phase, CYCLE)
	return "gliding" if t < GLIDE else ("settling" if t < BURY else "buried")


func progress(now: float) -> float:
	return fposmod(now + phase, CYCLE)


func _around(now: float) -> Vector2:
	var t := progress(now)
	var step := clampf(t / GLIDE, 0.0, 1.0)
	var wheel := TAU * (step - sin(step * TAU) / TAU)
	var i := wheel / TAU * loop.size()
	var start := floori(i) % loop.size()
	return loop[start].lerp(loop[(start + 1) % loop.size()], fposmod(i, 1.0))


func place(now: float, span: float) -> Vector3:
	if loop.is_empty():
		return home
	var p := _around(now)
	var t := progress(now)
	var low := smoothstep(0.0, 2.7, t) * (1.0 - smoothstep(GLIDE, BURY, t))
	var height := lerpf(-0.034, 0.31, low) * span
	var gap := now - since
	var duration := response_ends() - since
	if gap >= 0.0 and gap < duration + 8.0:
		var retreat := smoothstep(0.0, 8.0, gap - duration)
		var path := from.lerp(to, smoothstep(0.0, minf(3.2, duration * 0.85), gap))
		p = RayRoutes.flat(path).lerp(p, retreat)
		var ground := terrain.height(path.x, path.z)
		var raised := from.y - terrain.height(from.x, from.z)
		var swim := maxf(0.15 * span, path.y - ground)
		height = lerpf(lerpf(raised, swim, smoothstep(0.0, 0.85, gap)), height, retreat)
	var at := Vector3(p.x, terrain.height(p.x, p.y) + height, p.y)
	# Two small scoops of the fins as it beds into the sand.
	at.y += span * 0.043 * sin((t - GLIDE) * 7.0) * sin(PI * smoothstep(GLIDE, BURY, t))
	return at


func pose(now: float, span: float) -> Transform3D:
	var at := place(now, span)
	var direction: Vector3
	if now >= since and now < response_ends() + 2.0:
		direction = Vector3(to.x - from.x, 0, to.z - from.z)
	else:
		var step := _around(now + 0.3) - _around(now - 0.3)
		direction = Vector3(step.x, 0, step.y)
		if step.length_squared() < 0.001:
			var radial := RayRoutes.flat(at - home)
			direction = Vector3(-radial.y, 0, radial.x)
	if direction.length_squared() < 0.001:
		direction = Vector3.FORWARD
	var facing := Basis.looking_at(direction.normalized())
	var lean := terrain.lean(at.x, at.z, maxf(0.25, span * 0.38))
	return Transform3D(lean * facing, at)


func destination(nav: RayRoutes, at: Vector3, dir: Vector3, span: float, distance: float) -> Vector3:
	for angle: float in [0.0, -0.5, 0.5, -1.05, 1.05, -1.65, 1.65]:
		var travel := dir.rotated(Vector3.UP, angle)
		var end := at
		for i in range(1, 9):
			var at_step := at + travel * (distance * i / 8.0)
			var ground := nav.world.terrain.height(at_step.x, at_step.z)
			at_step.y = ground
			if not nav.sand(at_step, span * 0.57):
				break
			end = at_step + Vector3.UP * (span * 0.30 + 0.38)
		if end.distance_to(at) > distance * 0.45:
			return end
	return at + Vector3.UP * 0.38


func response_ends() -> float:
	return fed_until if fed else since + FLEE_TIME


func respond(start: Vector3, end: Vector3, when: float, finished: float, who: int) -> void:
	from = start
	to = end
	since = when
	fed = who != 0
	fed_until = finished
	fish_peer = who
