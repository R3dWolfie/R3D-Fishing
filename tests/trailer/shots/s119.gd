extends "res://tests/trailer/shots/s11.gd"
## Bar 19: the plates go round in their nutshells, the camera rides against them, close over the counter.

const Film := preload("res://tests/trailer/film_shot.gd")
var film := Film.new()


func _init() -> void:
	super()
	seconds = 2.2
	still = 0.6
	runs_up = 24
	warm = 20
	path = []


func build() -> void:
	film.s = s
	film.world = world
	film.base = base
	await super()


func play(_t: float, _delta: float) -> void:
	pass


func look(t: float) -> Array:
	# Outside, where the shells open, against the way they go.
	var here := CafeBelt.place_at(CafeBelt.KIND, 0.30 - 0.16 * t, 0.0)
	var ahead := CafeBelt.place_at(CafeBelt.KIND, 0.36 - 0.13 * t, 0.0)
	film.at = BELT + here.origin * Vector3(1.0, 0, 1.0) + here.origin.normalized() * Vector3(1, 0, 1) * 1.05 + Vector3.UP * 1.62
	film.aim = BELT + ahead.origin * Vector3(0.96, 1, 0.96) + Vector3.UP * 0.10
	if t <= 0.0:
		film.cut()
	film.zoom = 46.0
	film.quick = 20.0
	film.turns = 12.0
	film.hand = 0.7
	film.tilt = -0.07
	return film.look(t)
