extends "res://tests/trailer/shot.gd"
## Down the pier and in, one after the other. The camera waits on the water.

const EDGE := -61.3
const FROM := -50.0
const PACE := 7.2                 # Player.RUN
const LEAP := 6.2                 # Player.JUMP
const FALL := 16.0                # Player.GRAVITY
## Who comes when, and in which lane.
const WHO := {"otter": [0.0, -0.75], "dragon": [0.55, 0.2], "fox": [1.12, 0.75], "sheep": [1.45, -0.55]}


func _init() -> void:
	seconds = 5.5
	still = 2.66
	part = 0.545
	path = [[0.0, Vector3(-5.6, 0.95, -73.2), Vector3(-0.5, 1.75, -64.6), 46.0], [5.5, Vector3(-5.2, 0.9, -73.6), Vector3(-0.5, 1.6, -65.0), 46.0]]


func build() -> void:
	s.bay(2)
	for who: String in WHO:
		s.friend(who, Vector3(WHO[who][1], 1.31, FROM), 0.0)


func play(t: float, _delta: float) -> void:
	for who: String in WHO:
		var p: Player = world.players[int(s.CAST[who][0])]
		var z := FROM - PACE * maxf(0.0, t - float(WHO[who][0]))
		var at := Vector3(WHO[who][1], 1.31, z)
		var air := (EDGE - z) / PACE
		if air > 0.0:
			at.y += LEAP * air - FALL * 0.5 * air * air
		var top := Ocean.height(at.x, at.z)
		if air > 0.0 and at.y < top - 0.9 or p.swimming:
			# In, a little way down, and up again.
			p.swimming = true
			var since := maxf(0.0, air - 1.0)
			at.z = EDGE - PACE * 1.0 - 1.6 * (1.0 - exp(-2.0 * since))
			at.y = top - 1.0 - 1.1 * exp(-1.6 * since) * minf(1.0, since * 5.0)
			p.yaw = lerp_angle(p.yaw, PI + 0.35, 0.05)          # and turns round to see the next one
		p.net_position = at
		p.global_position = p.global_position.lerp(at, 0.5) if t > 0.0 else at
