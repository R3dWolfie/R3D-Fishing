extends "res://tests/trailer/film_shot.gd"
## Bar 9. The little boat goes up a real wave, comes off the top of it and lands. Spray over everybody.

const FROM := Vector3(-172, 0, -106)       # _search() found these
const HEADING := 2.5133
const FALLS := 9.0
const KICK := 1.75
const PACE := 11.0
var ship: Ship
var way := Vector3.ZERO
var spot := FROM
var rise := 0.0
var high := INF
var nose := 0.0
var flying := false
var up_at := -1.0
var landed := -9.0
var heading := HEADING
var last := Last.new()
var d := 0.0


func _init() -> void:
	super()
	seconds = 5.0
	still = 1.6
	part = 0.50
	warm = 40


func build() -> void:
	super()
	if OS.get_cmdline_user_args().has("--search"):
		_search()
	_again(FROM, HEADING)
	ship = world.shipyard._new_ship(40, FROM, HEADING, Ship.ACORN)
	ship.title = "Peanut"
	ship.looks = {"hull": 2, "trim": 5, "pattern": 1, "leaf": 3, "leaf_tint": 0, "figure": 1, "flag": 4, "flag_main": 5, "flag_trim": 1, "flowers": 1, "bunting": 1, "cushions": 5, "lantern": 1}
	ship.look_finished()
	world.shipyard.set_physics_process(false)
	world.play.kites._hang([91, 0, 0, 4.6, "x".sha256_text(), "Hazel", 0, 40, Kites.stern(ship)])
	s.crew(ship, {"fox": 0, "otter": 1, "dragon": 3})
	last.calls.append(_crew)
	s.add_child(last)
	var hazel := rider("fox", who(3), HEADING, 1.1)
	var olive := rider("otter", who(2), HEADING, 0.95)
	var moss := rider("dragon", who(4), HEADING, 0.85)
	for a: Actor in cast.values():
		a.eyes = func() -> Vector3: return ship.global_position + way * 9.0 + Vector3.UP * (1.2 + 3.0 * nose)
	olive.bow = -0.10
	moss.bow = -0.05                      # under the sail
	hazel.loose = 0.75
	olive.loose = 0.75
	moss.loose = 0.45


## The sea under bow, middle and stern.
func under(at_: Vector3) -> Vector3:
	return Vector3(Ocean.height(at_.x + way.x * 1.3, at_.z + way.z * 1.3), Ocean.height(at_.x, at_.z), Ocean.height(at_.x - way.x * 1.3, at_.z - way.z * 1.3))


## One step of the boat. 1 when it takes off, 2 when it lands.
func _step(t: float, delta: float) -> int:
	spot += way * PACE * delta
	var sea := under(spot)
	var rides := (sea.x + sea.y * 2.0 + sea.z) * 0.25
	if not is_finite(high):
		high = rides
	var was := high
	var what := 0
	if flying:
		rise -= FALLS * delta
		high += rise * delta
		if high <= rides:
			high = rides
			flying = false
			landed = t
			what = 2
	elif delta > 0.0:
		high = lerpf(high, rides, 1.0 - exp(-22.0 * delta))
		var climbs := (high - was) / delta
		# Over the top faster than the wave falls away: off it goes, with a good kick.
		if t - landed > 0.5 and rise > 1.0 and climbs < rise - 0.25:
			flying = true
			up_at = t
			rise *= KICK
			high = maxf(high, rides) + 0.03
			what = 1
		else:
			rise = lerpf(rise, climbs, 0.35)
	var slope := atan2(sea.x - sea.z, 2.6)
	nose = lerpf(nose, 0.20 - 0.75 * (t - up_at) if flying else slope * 1.15, 1.0 - exp(-(5.0 if flying else 12.0) * delta))
	return what


func _again(from: Vector3, turn: float) -> void:
	spot = from
	heading = turn
	way = Vector3(-sin(turn), 0, -cos(turn))
	high = INF
	rise = 0.0
	nose = 0.0
	flying = false
	up_at = -1.0
	landed = -9.0


## Tries many places and ways for a wave that throws the boat up early and high. Run with --views=waves.
func _search() -> void:
	var best := 0.0
	var start := Clock.now
	var seen := Vector4.ZERO
	for part_: float in [0.44, 0.50, 0.545]:
		for spot_ in 14:
			for turn in 10:
				_again(Vector3(-150 - 11.0 * spot_, 0, -120 + 7.0 * spot_), turn * TAU / 10.0)
				var top := 0.0
				var air := 0.0
				var up := -1.0
				for i in 100:
					Ocean.stir(Clock.DAY * (day + part_) + i / 60.0)
					var what := _step(i / 60.0, 1.0 / 60.0)
					if what == 1 and up < 0.0:
						up = i / 60.0
					if flying:
						air += 1.0 / 60.0
						top = maxf(top, high - Ocean.height(spot.x, spot.z))
					if what == 2:
						break
				seen = Vector4(maxf(seen.x, top), maxf(seen.y, up), maxf(seen.z, Ocean.lively), maxf(seen.w, high))
				var good := top if up > 0.10 and up < 0.75 and landed > 0.0 and landed < 1.45 else 0.0
				if good > best:
					best = good
					print("NOTE  wave: part %.3f from %v turn %.4f: up at %.2f, down at %.2f, %.2f m high, %.2f s in the air, lively %.2f" % [part_, Vector3(-150 - 11.0 * spot_, 0, -120 + 7.0 * spot_), turn * TAU / 10.0, up, landed, top, air, Ocean.lively])
	Ocean.stir(start)
	print("NOTE  highest %.2f, latest %.2f, liveliest %.2f, %.2f" % [seen.x, seen.y, seen.z, seen.w])


func play(t: float, delta: float) -> void:
	var what := _step(t, delta)
	if what == 1:
		print("NOTE  up at %.2f with %.1f m/s" % [t, rise])
	elif what == 2:
		_lands(t)
	ship.global_position = Vector3(spot.x, high, spot.z)
	ship.rotation = Vector3(nose, heading, 0.10 * sin(t * 2.7))
	ship.motion = way * PACE
	d = delta
	_t = t
	for id in [2, 3, 4]:
		var p := who(id)
		moods(p).fall = move_toward(moods(p).fall, 1.0 if flying or t - landed < 0.35 else 0.0, 0.12)
		moods(p).oops = id == 4 and t < landed + 0.4
		if id != 4 or t > landed + 0.4 and landed > 0.0:
			moods(p).be_glad(0.2)
	_film(t)


## After the boat has put them in their seats.
func _crew() -> void:
	steps(_t, d)


func _lands(t: float) -> void:
	print("NOTE  lands at %.2f with %.1f m/s, %.2f s in the air" % [t, rise, t - up_at])
	# One after the other they find out that they're still there.
	var hazel: Actor = cast.fox
	var olive: Actor = cast.otter
	var moss: Actor = cast.dragon
	hazel.when(t + 0.22, func() -> void: hazel.eyes = olive.p; hazel.bow = -0.10)
	hazel.when(t + 0.40, func() -> void: hazel.moods().laugh(1.4))
	olive.when(t + 0.34, func() -> void: olive.eyes = hazel.p; olive.bow = 0.10)
	olive.when(t + 0.55, func() -> void: olive.moods().laugh(1.2))
	moss.when(t + 0.30, func() -> void: moss.moods().shake_off(); moss.bow = -0.08)
	rise = 0.0
	var side := way.cross(Vector3.UP)
	for k: float in [-1.0, 1.0]:
		for i in 4:
			var wet := ship.global_position + side * k * (1.0 + 0.22 * i) + way * (2.6 - 0.8 * i)
			wet.y = Ocean.height(wet.x, wet.z)
			world.together.plunge.splash(wet, 1.9 - 0.25 * i)
	bump(Vector3(0.0, 2.4, 0.0))
	lens.splash(0.8, 0.12)


## Beside it, low, as fast as it goes. Under the bow when it's up, and right in the spray when it lands.
func _film(t: float) -> void:
	var side := way.cross(Vector3.UP)
	var mid := Vector3(spot.x, 0.0, spot.z)
	# Falls back while the boat comes over the top, so that it flies right past.
	at = mid + way * key(t, [[0.0, 5.6], [0.5, 4.4], [1.4, 1.9], [2.4, 1.2]]) + side * key(t, [[0.0, -4.2], [1.4, -3.5], [2.4, -4.0]])
	at.y = maxf(Ocean.height(at.x, at.z) + 0.40, key(t, [[0.0, 1.1], [0.9, 0.1], [1.4, 0.6], [2.4, 1.3]]))
	aim = Vector3(spot.x, high + 1.15, spot.z) - way * 0.3
	zoom = key(t, [[0.0, 62.0], [1.2, 70.0], [2.4, 58.0]])
	tilt = 0.10 * sin(t * 2.0 + 0.6)
	hand = 2.0
	quick = 26.0
	turns = 16.0
