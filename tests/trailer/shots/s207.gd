extends "res://tests/trailer/toys_shot.gd"
## The next one lands on its eyes.


func _init() -> void:
	super()
	seconds = 5.6
	still = 3.4
	part = 0.42
	runs_up = 40


func build() -> void:
	super()
	await farm(["tomato", "carrot", "tomato", "tomato", "carrot", ""], [0.8, 0.7, 0.8, 0.9, 0.6, 0.0], 500.0, 0.6)
	on(0.1, func() -> void:
		ripe(3)
		job(crab, 1))


func play(t: float, delta: float) -> void:
	super(t, delta)
	at = ground(1.7 - 0.04 * t, 0.98, 1.05)
	aim = ground(-0.45, 1.0, 0.66)
	zoom = 38.0
	hand = 0.45
