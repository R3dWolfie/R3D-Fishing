extends "res://tests/trailer/shot.gd"
## Bar 11, quiet, your own eyes: at the wheel of the house that swims, into the evening sun. A little boat
## comes the other way and somebody in it waves.

const Willow := preload("res://tests/trailer/willow.gd")
const SUN := Vector3(-0.875, 0, -0.485)
const FROM := Vector3(40, 0, -96)
var ship: Ship
var other: Ship
var heading := atan2(0.875, 0.485) + 0.16
var way := Vector3.ZERO
const Film := preload("res://tests/trailer/film_shot.gd")
var film := Film.new()
var eye := Vector3.INF                   # where we look, and how fast that goes
var eye_v := Vector3.ZERO


func _init() -> void:
	seconds = 3.2
	still = 0.8
	part = 0.642
	eyes = true
	warm = 40
	runs_up = 40


func build() -> void:
	s.bay(2)
	way = Vector3(-sin(heading), 0, -cos(heading))
	Save.tools = ["rod", "axe", "pick", "hammer", "can"]
	Save.hotbar = ["rod", "axe", "pick", "hammer", "can", "", "", "", ""]
	Save.hot = 6
	Settings.put("chat", false)
	Settings.put("bubbles", false)
	ship = Willow.launch(s, FROM, heading)
	other = world.shipyard._new_ship(40, FROM + way * 24.0, heading + PI, Ship.ACORN)
	other.title = "Peanut"
	other.looks = {"hull": 4, "trim": 5, "pattern": 1, "leaf": 1, "figure": 1, "flag": 2, "flag_main": 3, "flag_trim": 1, "flowers": 1, "bunting": 1, "cushions": 5, "lantern": 1}
	other.lamp = true
	other.look_finished()
	s.crew(other, {"fox": 0, "dragon": 3})
	film.s = s
	film.world = world
	var hazel := film.rider("fox", world.players[3], heading + PI, 1.1) as Film.Actor
	var moss := film.rider("dragon", world.players[4], heading + PI, 0.85) as Film.Actor
	hazel.seat = INF
	moss.seat = INF
	hazel.eyes = other.global_position - way * 30.0
	moss.eyes = hazel.eyes
	# She has seen us; he only sees that she waves.
	hazel.when(0.06, func() -> void: hazel.eyes = s.me(); s.gesture(hazel.p, Gestures.WAVE))
	moss.when(0.30, func() -> void: moss.eyes = hazel.p)
	moss.when(0.58, func() -> void: moss.eyes = s.me())
	moss.when(0.72, func() -> void: s.gesture(moss.p, Gestures.WAVE); moss.bow = -0.12)
	var me: Player = s.me()
	await s.own_eyes(ship.global_position + Vector3.UP * 2.0, ship.global_position + way * 20.0)
	ship.crew[0] = me.id
	world.shipyard.riders[me.id] = ship
	me.hold("hand")
	s.main.hud._prompt.modulate.a = 0.0          # "Get out" is not what this is about
	UiKit.clear(s.main.hud._feed)


func play(t: float, delta: float) -> void:
	var me: Player = s.me()
	var side := way.cross(Vector3.UP)
	var here := FROM + way * 3.6 * t
	here.y = Ocean.height(here.x, here.z)
	ship.global_position = here
	ship.motion = way * 3.6
	ship.rotation = Vector3(0.022 * sin(t * 1.7), heading, 0.030 * sin(t * 1.3 + 0.6))
	var there := FROM + way * (10.5 - 5.2 * t) + side * 5.4
	there.y = Ocean.height(there.x, there.z)
	other.global_position = there
	other.motion = -way * 4.6
	other.rotation = Vector3(0.06 * sin(t * 2.6), heading + PI, 0.07 * sin(t * 2.1))
	film.steps(t, delta)
	for id in [3, 4]:
		CritterMoods.of(world.players[id]._critter).be_glad(0.2 if t > (0.1 if id == 3 else 0.6) else 0.0)
	# Over the bow into the sun, then along with them as they go by.
	var ahead := here + way * 12.0 + Vector3.UP * 2.4
	var them := there + Vector3.UP * 1.3
	var see := ahead.lerp(them, 0.92 * float(t > 0.30))
	if not eye.is_finite():
		eye = see
	eye_v += ((see - eye) * 34.0 - eye_v * 10.5) * delta
	eye += eye_v * delta
	s.face(eye)
