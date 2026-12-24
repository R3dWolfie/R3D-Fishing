extends "res://tests/trailer/shots/s11.gd"
## Bar 18: orders pop up all over the restaurant, the camera whips from one to the next.

const Film := preload("res://tests/trailer/film_shot.gd")
const POPS := [0.132, 0.276, 0.42, 0.565, 0.709, 0.853, 0.997, 1.141]         # sixteenths, counted from the cut
var film := Film.new()
var waiting: Array = []
var asked := 0


func _init() -> void:
	super()
	seconds = 2.2
	still = 0.8
	runs_up = 24
	warm = 20
	path = []


func build() -> void:
	film.s = s
	film.world = world
	film.base = base
	await super()
	Settings.put("names", false)
	Controls.clean = false
	s.main.hud._root.hide()


## Nobody has a plate yet, and nobody has said what they want.
func _guest(who: String, n: int) -> void:
	var cafe := world.cafe
	var row: Dictionary = cafe.site(sign_id).places[n]
	var v: Dictionary = cafe.guests._new_visit(sign_id, who, row)
	v.way = {"kind": "foot", "land": row.rest, "dock": row.rest, "sea": row.rest}
	var plan := NeighbourPose.still(row.rest, NeighbourPose.SIT, row.seat, row.face)
	plan.start = float(plan.start) - 3.0 / Clock.DAY
	plan["rest"] = row.rest
	v.dish = ["crab_cakes", "honey_custard"][n % 2]
	v.asked = Clock.now
	cafe.guests._go(v, "looking", plan)
	waiting.append([v, plan, row.rest])


func play(t: float, _delta: float) -> void:
	# Everybody wants something at once, and there is only one of her.
	var sheep: Player = world.players[5]
	var x := film.run(t, [[0.0, 8.7], [1.7, 14.6]]) as float
	film.go(sheep, Vector3(x, Y + 0.09 * absf(sin(t * 15.0)), -40.7 + 0.35 * sin(t * 4.0)), -PI * 0.5 + 0.55 * sin(t * 6.5), -0.10)
	CritterMoods.of(sheep._critter).oops = true
	sheep._critter.talking = 0.6 + 0.3 * sin(t * 17.0)
	while asked < mini(POPS.size(), waiting.size()) and t >= float(POPS[asked]):
		var v: Dictionary = waiting[asked][0]
		v.asked = Clock.now
		world.cafe.guests._go(v, "waiting", waiting[asked][1])
		asked += 1


func look(t: float) -> Array:
	var n := clampi(asked - 1, 0, waiting.size() - 1)
	var spot: Vector3 = waiting[n][2]
	film.at = Vector3(5.2 + 1.5 * t, 3.05 - 0.25 * t, -40.9 + 0.35 * t)
	film.aim = Vector3(9.5, 2.2, -43.4).lerp(spot + Vector3.UP * 1.9, 0.55)
	if t <= 0.0:
		film.cut()
	film.zoom = 58.0
	film.turns = 13.0
	film.quick = 8.0
	film.tilt = 0.06 * sin(t * 6.0)
	return film.look(t)
