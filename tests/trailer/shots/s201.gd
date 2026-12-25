extends "res://tests/trailer/toys_shot.gd"
## Early morning. The crab is asleep in its nightcap. Hazel comes and turns the key.


func _init() -> void:
	super()
	seconds = 6.0
	still = 2.6
	part = 0.06
	runs_up = 40


func build() -> void:
	super()
	await farm(["tomato", "radish", "radish", "carrot", "radish", "carrot"], [0.6, 0.7, 0.6, 0.35, 0.8, 0.3], 0.0, 0.5)
	var hazel := act("fox", ground(-1.6, 3.3), s.toward(ground(-1.6, 3.3), crab.pos))
	hazel.eyes = ground(0.35, 0.8, 0.6)
	hazel.to(ground(-0.76, 1.1), Player.WALK * 0.8)
	hazel.when(1.4, func() -> void: hazel.faces = ground(0.75, 0.0))
	hazel.when(1.7, func() -> void: hazel.bow = 0.1)
	hazel.when(3.4, func() -> void: hazel.bow = 0.0)
	on(2.0, func() -> void: base.tidy._wind(crab, hazel.p))
	on(3.5, func() -> void: hazel.moods().be_glad(1.6))


func play(t: float, delta: float) -> void:
	super(t, delta)
	at = ground(1.75 - 0.06 * t, -0.5 + 0.03 * t, 1.2)
	aim = ground(0.1, 1.1, 0.74)
	zoom = key(t, [[0.0, 46.0], [2.0, 42.0], [5.0, 38.0]])
	hand = 0.45
