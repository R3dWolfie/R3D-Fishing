extends "res://tests/trailer/film_shot.gd"
## Bar 10. Out of the splash chute of the glass house, one after the other, head over heels, into a heap.

const C := Vector3i(52, -6, -12)
const OUT := [0.12, 0.55, 0.98, 1.38]
const WHO := ["fox", "sheep", "dragon", "otter"]
const SLIDE := 0.30
var at_mouth: Transform3D
var next := 1
var spots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var speeds: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var spins := [0.0, 0.0, 0.0, 0.0]
var turns_ := [0.0, 0.0, 0.0, 0.0]
var shot := {}


func _init() -> void:
	super()
	seconds = 3.0
	still = 1.2
	part = 0.42


func put(kind: String, c: Vector3i, dir := 0, data := {}) -> int:
	var why := base.why_not(kind, c, dir, Vector3.ZERO, 0.0)
	if why:
		print("REFUSED  %s %s: %s" % [kind, c, why])
	base._add(next, kind, c, dir, Vector3.ZERO, 0.0, data, false)
	next += 1
	return next - 1


func build() -> void:
	super()
	put("pod", C)
	put("pod", C + Vector3i(1, 0, 0))
	put("bubble_window", C + Vector3i(1, 0, 0), 3)
	var chute := put("splash_chute", C, 3)
	base.power.rebuild()
	await s._pass(0.2)
	at_mouth = ReefWays.frame(base.pieces[chute], base)
	for name_: String in WHO:
		s.friend(name_, at_mouth * Vector3(0, 0.1, 1.2))
	shoal(0, 6.0, func(t: float) -> Vector3: return at_mouth * Vector3(5.5 - 2.4 * t, 1.2 + 0.5 * sin(t), -9.0 - 1.6 * maxf(t - 0.4, 0.0)))


## Each comes out with speed and a spin of their own; the water brakes both, and whoever is in the way
## gets pushed on.
func play(t: float, delta: float) -> void:
	_t = t
	var facing := s.toward(Vector3.ZERO, -at_mouth.basis.z) as float
	for i in 4:
		var p := who(int(s.CAST[WHO[i]][0]))
		var u := t - float(OUT[i])
		if u < -SLIDE:
			p.swimming = false
			# Waiting for their turn; then two steps, and in.
			var waits := at_mouth * Vector3(0.62 * (i % 2 * 2 - 1), 0.05, 1.5 + 1.45 * int(i > 1))
			var in_ := smoothstep(-SLIDE - 0.34, -SLIDE, u)
			spots[i] = waits.lerp(at_mouth * (ReefWays.along(0.0) - Vector3(0, 0.50, 0)), in_) + Vector3.UP * (0.35 * sin(in_ * PI) + (hops(t, 0.31 + 0.05 * i, 0.16, i) as float) * (1.0 - in_))
			go(p, spots[i], facing, 0.75 * in_)
			continue
		if u < 0.0:
			var k := 1.0 + u / SLIDE
			p.sitting = true
			spots[i] = at_mouth * (ReefWays.along(k * k) - Vector3(0, 0.50, 0))
			turns_[i] = 0.75
			go(p, spots[i], facing, 0.75)
			moods(p).fall = 0.9
			moods(p).oops = i % 2 == 1
			continue
		if not shot.has(i):
			shot[i] = true
			speeds[i] = at_mouth.basis * Vector3(0, 0.2, [-9.4, -9.0, -11.0, -9.4][i])
			spins[i] = [9.5, -7.0, 11.0, 6.5][i]
			puff(at_mouth * Vector3(0, 0.5, -3.4))
			puff(at_mouth * Vector3(0, 0.3, -4.2))
			bump(at_mouth.basis * Vector3(0.6, 0.4, -2.0))
		# Straight out of the pipe, and only when the feet are out as well to the side that is theirs.
		if u > 0.10 and u < 0.30:
			speeds[i] += at_mouth.basis * Vector3([-5.4, 6.2, -1.0, 2.0][i], [0.9, 1.4, 2.6, 5.4][i], 0) * delta / 0.2
		speeds[i] *= exp(-2.5 * delta)
		speeds[i] += Vector3(0.25 * sin(t * 2.1 + i * 2.0), 0.35 * sin(t * 1.7 + i), 0.2 * cos(t * 1.9 + i)) * delta * 3.0
		for j in 4:
			if j != i and shot.has(j):
				var gap := spots[i] - spots[j]
				if gap.length() < 1.45:
					var push := gap.normalized() * (1.45 - gap.length())
					speeds[i] += push * 70.0 * delta
					if gap.length() < 0.95 and u > 0.1:
						spins[i] += 5.0 * delta * signf(push.x + 0.01)
		spots[i] += speeds[i] * delta
		# Off the sand again like a ball. Upside down the head is the lowest part.
		var sand := world.terrain.height(spots[i].x, spots[i].z) + 0.22 + 0.80 * (1.0 - cos(turns_[i]))
		if spots[i].y < sand and u > 0.1:
			spots[i].y = lerpf(spots[i].y, sand, 1.0 - exp(-22.0 * delta))
			if speeds[i].y < 0.4:
				speeds[i].y = maxf(-speeds[i].y * 0.6, 1.1)
		# Turning over slower and slower, and upright in the end.
		turns_[i] += spins[i] * smoothstep(0.03, 0.16, u) * delta
		spins[i] *= exp(-1.9 * delta)
		if u > 0.55:
			turns_[i] = lerp_angle(turns_[i], 0.0, 1.0 - exp(-3.2 * delta))
		p.sitting = u < 0.45
		p.swimming = u >= 0.45
		var mid := (spots[0] + spots[1] + spots[2]) / 3.0 if t > 1.2 else spots[(i + 1) % 4 if shot.has((i + 1) % 4) else i] + Vector3.FORWARD * 0.01
		var look_at := s.toward(spots[i], mid.lerp(at, 0.45)) as float
		go(p, spots[i], lerp_angle(p.rotation.y, look_at, 1.0 - exp(-(4.0 + i) * delta)) if u > 0.3 else facing + 0.5 * spins[i] * 0.05, turns_[i])
		moods(p).fall = 0.95 if u < 0.6 else 0.0
		if u > 0.35 + 0.12 * i:
			moods(p).be_glad(0.2)
		if u > 0.8 and not moods(p).laughs():
			moods(p).laugh(1.2)
	at = at_mouth * Vector3(key(t, [[0.0, 1.9], [2.3, 1.9]]), key(t, [[0.0, 0.55], [2.3, 1.35]]), key(t, [[0.0, -7.6], [0.9, -9.6], [2.3, -11.9]]))
	aim = at_mouth * Vector3(key(t, [[0.0, 0.0], [0.5, 0.0]]), 0.95, key(t, [[0.0, -3.0], [0.7, -4.4], [2.3, -6.0]]))
	zoom = 62.0
	tilt = 0.09 * sin(t * 2.6)
	hand = 1.8
