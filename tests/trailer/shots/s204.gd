extends "res://tests/trailer/toys_shot.gd"
## The crab walks along, out goes the scissor arm: snip, and into the basket.


func _init() -> void:
	super()
	seconds = 8.5
	still = 2.0
	part = 0.4
	runs_up = 40


func build() -> void:
	super()
	await farm(["tomato", "carrot", "tomato", "tomato", "carrot", "tomato"], [0.8, 0.7, 0.8, 0.9, 0.6, 0.9], 500.0, 0.6)
	on(0.2, func() -> void:
		ripe(5)
		job(crab, 0))


func play(t: float, delta: float) -> void:
	super(t, delta)
	at = ground(-1.7 + 0.05 * t, 2.9 - 0.05 * t, 1.3)
	aim = ground(0.5 - 0.03 * t, 0.7, 0.62)
	zoom = 43.0
	hand = 0.45
