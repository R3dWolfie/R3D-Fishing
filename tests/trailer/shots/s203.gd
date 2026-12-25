extends "res://tests/trailer/toys_shot.gd"
## The mole goes down in its tub, looks out of the wrong place, and then plants in the right one.


func _init() -> void:
	super()
	seconds = 6.6
	still = 2.4
	part = 0.27
	runs_up = 40
	warm = 40


func build() -> void:
	super()
	await farm(["tomato", "tomato", "tomato", "", "", "tomato"], [0.8, 0.9, 0.6, 0.0, 0.0, 0.9])
	bed.data.plots[4]["was"] = "carrot"
	base._tell(bed)
	on(0.25, job.bind(mole, 1, 3))


func play(t: float, delta: float) -> void:
	super(t, delta)
	at = ground(-0.9 + 0.08 * t, 2.55, 1.2)
	aim = ground(-0.45, 0.1, 0.55)
	zoom = 45.0
	hand = 0.45
