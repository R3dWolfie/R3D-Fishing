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
	var me: Player = s.me()
	await s.own_eyes(ship.global_position + Vector3.UP * 2.0, ship.global_position + way * 20.0)
	ship.crew[0] = me.id
	world.shipyard.riders[me.id] = ship
	me.hold("hand")
	s.main.hud._prompt.modulate.a = 0.0          # "Get out" is not what this is about
	UiKit.clear(s.main.hud._feed)


func play(t: float, _delta: float) -> void:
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
	for id in [3, 4]:
		var p: Player = world.players[id]
		p.yaw = s.toward(p.global_position, me.global_position)
		CritterMoods.of(p._critter).be_glad(0.2)
	if t >= 0.10 and t < 0.1166:
		s.gesture(world.players[3], Gestures.WAVE)
		s.gesture(world.players[4], Gestures.WAVE)
	# Over the bow into the sun, then along with them as they go by.
	var ahead := here + way * 12.0 + Vector3.UP * 2.4
	var them := there + Vector3.UP * 1.3
	s.face(ahead.lerp(them, smoothstep(0.15, 0.80, t) * 0.92))
