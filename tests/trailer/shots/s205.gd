extends "res://tests/trailer/toys_shot.gd"
## Off they go to the chest, in a nutshell.


func _init() -> void:
	super()
	seconds = 4.2
	still = 1.2
	part = 0.5
	runs_up = 40


func build() -> void:
	super()
	await farm(["tomato", "carrot", "tomato", "tomato", "carrot", "tomato"], [0.8, 0.7, 0.8, 0.6, 0.6, 0.9], 500.0, 0.6, true)
	on(0.1, func() -> void: base.tidy._send(crab.id, chest.id, {"tomato": 6}, []))


func play(t: float, delta: float) -> void:
	super(t, delta)
	at = ground(1.1 + 0.42 * t, 3.5, 1.3)
	aim = ground(0.9 + 0.7 * minf(t, 2.4), 0.9, 0.85)
	zoom = 44.0
	hand = 0.45
