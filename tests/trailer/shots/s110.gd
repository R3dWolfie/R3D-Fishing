extends "res://tests/trailer/film_shot.gd"
## Bar 10. Out of the splash chute of the glass house, one after the other, head over heels, into a heap.

const C := Vector3i(52, -6, -12)
const OUT := [0.12, 0.55, 0.98, 1.38]
const WHO := ["fox", "sheep", "dragon", "otter"]
const SLIDE := 0.30
const HEAP := [Vector3(-0.85, 0.35, -6.3), Vector3(0.75, 0.25, -6.0), Vector3(-0.05, 1.15, -6.4), Vector3(0.25, 0.05, -5.3)]
var at_mouth: Transform3D
var next := 1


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


func play(t: float, _delta: float) -> void:
	for i in 4:
		var p := who(int(s.CAST[WHO[i]][0]))
		var u := t - float(OUT[i])
		var facing := s.toward(Vector3.ZERO, -at_mouth.basis.z) as float
		if u < -SLIDE:
			p.sitting = false
			p.swimming = false
			go(p, at_mouth * Vector3(0.7 * (i % 2 * 2 - 1), 0.05, 1.4), facing)
			continue
		if u < 0.0:
			# On its back through the tube.
			var k := 1.0 + u / SLIDE
			p.sitting = true
			go(p, at_mouth * (ReefWays.along(k * k) - Vector3(0, 0.62, 0)), facing, 0.75)
			moods(p).fall = 0.9
			moods(p).oops = i % 2 == 1
			continue
		if now(t, float(OUT[i])):
			puff(at_mouth * Vector3(0, 0.5, -3.4))
			puff(at_mouth * Vector3(0, 0.3, -4.2))
			bump((at_mouth.basis * Vector3(0.6, 0.4, -2.0)))
		# Shot out, turning over, slower and slower, and everybody who comes later pushes the others on.
		var push := Vector3.ZERO
		for j in range(i + 1, 4):
			var later := t - float(OUT[j]) - 0.24
			if later > 0.0:
				push += Vector3(HEAP[i].x * 0.55, 0.10 * (1 if i % 2 else -1), -0.75) * (1.0 - exp(-4.0 * later))
		var went := 1.0 - exp(-4.2 * u)
		var mouth := Vector3(0, 0.10, -3.0)
		p.sitting = u < 0.5
		p.swimming = u >= 0.5
		var spot := at_mouth * (mouth.lerp(HEAP[i], went) + push + Vector3(0, 0.10 * sin(t * 3.0 + i), 0))
		spot.y = maxf(spot.y, world.terrain.height(spot.x, spot.z) + (0.75 if u < 0.5 else 0.15))
		go(p, spot, facing + 1.1 * (HEAP[i].x) * went + 0.4 * sin(t * 2.0 + i), 0.75 + TAU * went if u < 0.9 else 0.0)
		moods(p).fall = 0.9 if u < 0.55 else 0.0
		if u > 0.35:
			moods(p).be_glad(0.2)
	at = at_mouth * Vector3(key(t, [[0.0, 1.9], [2.3, 1.9]]), key(t, [[0.0, 0.55], [2.3, 1.35]]), key(t, [[0.0, -7.6], [0.9, -9.6], [2.3, -11.9]]))
	aim = at_mouth * Vector3(key(t, [[0.0, 0.0], [0.5, 0.0]]), 0.95, key(t, [[0.0, -3.0], [0.7, -4.4], [2.3, -6.0]]))
	zoom = 62.0
	tilt = 0.09 * sin(t * 2.6)
	hand = 1.8
