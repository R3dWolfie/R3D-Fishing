extends "res://tests/trailer/film_shot.gd"
## Bar 14. On the back of a manta through the arch: Clover ducks, and throws up her paws when they're
## through. Hazel has hold of its tail and Moss of Hazel, and both are swung about like a flag.

const Clip := preload("res://tests/trailer/clip.gd")
const SPAN := 4.2
const THROUGH := 1.12                 # the second it's under the arch
## Found by _search(): which arch, how high over its floor, how far to the side, and which way through.
const WAY := {"arch": 1, "high": 1.6, "aside": 0.3, "back": -1.0}
var arch: Transform3D
var level := -9.0
var flag: Array[Vector3] = []         # where the two behind are, and
var flag_was: Array[Vector3] = []     # were a moment ago
var beat := 0.0


func _init() -> void:
	super()
	seconds = 3.2
	still = 1.0
	part = 0.34
	warm = 30
	holds = [["Hazel", "Clover's manta"], ["Moss", "Hazel"], ["Clover", "Clover's manta"]]


func build() -> void:
	super()
	arch = world.reef.arches[WAY.arch].at
	level = world.reef.arches[WAY.arch].floor + float(WAY.high)
	clear_away(Vector3(54.9, -12.6, 88.0), 2.5)          # one kelp stands right in the way in
	if OS.get_cmdline_user_args().has("--check") and OS.get_cmdline_user_args().has("--search"):
		await _search()
	var p: Player = s.friend("sheep", _on(0.0))
	p.swimming = true
	p.set_companion({"kind": "manta", "name": "Pancake", "span": SPAN, "look_seed": RayLook.mix(3, 1), "body": 0, "lights": 0}, _on(0.0), (_on(0.05) - _on(0.0)).normalized())
	p.companion.mounted = true
	for name_: String in ["fox", "dragon"]:
		s.friend(name_, _on(-0.4 - 0.25 * flag.size())).swimming = true
		flag.append(_on(-0.42 - 0.24 * flag.size()))
		flag_was.append(_on(-0.42 - 0.24 * (flag.size() - 1) - 1.0 / 60.0))
	for i in 90:                      # the string is taut before we see it
		_string(-1.5 + i / 60.0, 1.0 / 60.0)
	play(0.0, 0.0)
	p.companion.global_position = p.companion.net_at


## How far it has come by then: strokes of its wings, faster out of the arch than into it.
func _far(t: float) -> float:
	return 6.0 * t + 1.1 * t * t * float(t > 0.0) + 0.22 * sin(t * 5.2)


func _on(t: float) -> Vector3:
	var z := (_far(THROUGH) - _far(t)) * float(WAY.back)
	# Round a bend towards it, straight through, and away to the other side.
	var out := maxf(absf(z) - 3.2, 0.0)
	var at_ := arch * Vector3(float(WAY.aside) + 0.030 * out * out * signf(z), 0, z)
	at_.y = level + 0.10 * sin(t * 5.2 + 0.7) + 0.04 * out * out
	return at_


## Two on a string: what's in front pulls, everything else is their own weight.
func _string(t: float, delta: float) -> Vector3:
	var way := (_on(t + 0.04) - _on(t - 0.04)).normalized()
	var hold := _on(t) - way * (SPAN * 0.60) + Vector3.DOWN * 0.10
	var long := [1.0, 1.65]
	if delta <= 0.0:
		return hold
	for i in 2:
		var speed := (flag[i] - flag_was[i]) * exp(-0.9 * delta)
		flag_was[i] = flag[i]
		flag[i] += speed + Vector3(0.9 * sin(t * 4.1 + i * 2.0), 1.1 * sin(t * 6.3 + i), 0.9 * cos(t * 3.7 + i)) * delta * delta * 6.0
		var from := hold if i == 0 else flag[0]
		var gap := flag[i] - from
		flag[i] = from + gap.normalized() * minf(gap.length(), long[i])
	return hold


func play(t: float, delta: float) -> void:
	_t = t
	var clover := who(5)
	var way := (_on(t + 0.04) - _on(t - 0.04)).normalized()
	var later := (_on(t + 0.34) - _on(t + 0.26)).normalized()
	var mount: Companion = clover.companion
	mount.net_at = _on(t)
	mount.net_heading = way
	mount.net_bank = clampf(-way.cross(later).y * 2.6, -0.55, 0.55)
	clover.net_position = _on(t) + Vector3.UP * mount.drop()
	clover.yaw = atan2(-way.x, -way.z)
	# Eyes up, then the stone comes: down flat, and up again with everything she has.
	var duck := smoothstep(THROUGH - 0.34, THROUGH - 0.12, t) * (1.0 - smoothstep(THROUGH + 0.12, THROUGH + 0.36, t))
	clover.pitch = lerpf(0.42, 0.62, duck)              # flat down, but her face stays up
	clover._critter.rotation.x = -0.52 * duck + 0.22 * smoothstep(THROUGH + 0.25, THROUGH + 0.5, t)
	clover._critter.holding = 1.1 * duck
	moods(clover).fall = 1.0 if t > THROUGH + 0.32 else 0.0
	moods(clover).oops = false
	moods(clover).be_glad(0.2 if duck < 0.3 else 0.0)
	var hold := _string(t, delta)
	for i in 2:
		var q := who([3, 4][i])
		var from := (hold if i == 0 else flag[0]) as Vector3
		var ahead := (from - flag[i]).normalized()
		go(q, flag[i], atan2(-ahead.x, -ahead.z))
		q.pitch = clampf(asin(clampf(ahead.y, -1.0, 1.0)), -0.6, 0.6)
		q._critter.holding = 1.45
		moods(q).oops = i == 1
		q._critter.talking = 0.9 if i == 1 and t > 0.5 else 0.0
		moods(q).be_glad(0.2 if i == 0 else 0.0)
	if delta > 0.0 and int(t / 0.17) != int((t - delta) / 0.17):
		puff(flag[1] + Vector3.UP * 0.4)
	_film(t, way, clover)


## Beside them, then low in front so that the stone goes over us too, and a look after them.
func _film(t: float, way: Vector3, clover: Player) -> void:
	var mid := _on(t)
	var right := way.cross(Vector3.UP).normalized() * float(WAY.back)
	var ahead := key(t, [[0.0, 3.6], [THROUGH, 4.6], [2.2, 0.4]]) as float
	at = mid + way * ahead + right * (key(t, [[0.0, 3.2], [THROUGH, 1.2], [2.2, -4.4]]) as float) + Vector3.UP * (key(t, [[0.0, 1.3], [THROUGH, 0.25], [2.2, 1.1]]) as float)
	at.y = maxf(at.y, world.terrain.height(at.x, at.z) + 0.55)
	aim = mid + Vector3.UP * 0.75 - way * 0.4
	zoom = key(t, [[0.0, 56.0], [THROUGH, 66.0], [2.2, 58.0]])
	tilt = key(t, [[0.0, 0.08], [THROUGH, -0.08], [2.2, 0.05]])
	quick = 9.0
	turns = 11.0
	hand = 1.3


## Which arch has the most room, and where. Only with --search.
func _search() -> void:
	var clip := Clip.new(s, "search")
	var best := -1.0
	for n in world.reef.arches.size():
		var one: Transform3D = world.reef.arches[n].at
		s.see(one * Vector3(0, 3.0, 5.0), one * Vector3(0, 2.0, 0), 60.0)
		for i in 60:
			await s.get_tree().process_frame
		clip._bodies = []
		clip._what(s.cam)
		for high: float in [0.8, 1.0, 1.2, 1.4, 1.6, 1.9]:
			for aside: float in [-1.0, -0.6, -0.3, 0.0, 0.3, 0.6, 1.0]:
				var hits := 0
				var worst := ""
				for z in range(-9, 10):
					var here := one * Vector3(aside, 0, z)
					here.y = world.reef.arches[n].floor + high
					for end: Vector3 in [Vector3(-SPAN * 0.52, 0.35, 0), Vector3(SPAN * 0.52, 0.35, 0), Vector3(-SPAN * 0.52, -0.35, 0), Vector3(SPAN * 0.52, -0.35, 0), Vector3(0, 2.25, 0), Vector3(0.6, 1.9, 0), Vector3(-0.6, 1.9, 0), Vector3(0, -0.6, 0), Vector3(0, 0.4, 1.2), Vector3(0, 0.4, -1.2)]:
						var to := here + one.basis * end
						if world.terrain.height(to.x, to.z) > to.y - 0.05:
							hits += 1
						for thing: Dictionary in clip._things:
							if (thing.box as AABB).intersects_segment(here + Vector3.UP * 0.2, to) and not clip._net(thing.mesh).intersect_segment(thing.back * (here + Vector3.UP * 0.2), thing.back * to).is_empty():
								hits += 1
								worst = clip._named(thing)
				var good := 100.0 - hits
				if good > best:
					best = good
					print("NOTE  arch %d high %.1f aside %.1f: %d in the way, last %s" % [n, high, aside, hits, worst])
	Clip._nets.clear()
