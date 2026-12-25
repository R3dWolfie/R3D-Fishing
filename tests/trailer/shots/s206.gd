extends "res://tests/trailer/toys_shot.gd"
## Evening. One after the other nods off. Good night.


func _init() -> void:
	super()
	seconds = 6.0
	still = 4.5
	part = 0.677
	runs_up = 40


func build() -> void:
	super()
	await farm(["tomato", "tomato", "tomato", "tomato", "carrot", "tomato"], [0.3, 0.9, 0.2, 0.3, 0.8, 0.2])
	base.tidy._night = 0
	var hazel := act("fox", ground(-2.4, 0.95), s.toward(ground(-2.4, 0.95), crab.pos))
	hazel.eyes = crab.pos + Vector3.UP * 0.6
	hazel.when(3.1, func() -> void:
		hazel.eyes = mole.pos + Vector3.UP * 0.7
		hazel.faces = mole.pos)
	on(4.0, func() -> void: base.tidy.toys.petted(mole.id, hazel.p.id))
	on(4.7, func() -> void: hazel.moods().be_glad(2.0))


func play(t: float, delta: float) -> void:
	super(t, delta)
	at = ground(-1.45 - 0.02 * t, -3.6 - 0.06 * t, 1.35 + 0.03 * t)
	aim = ground(-0.35, 0.1, 0.62)
	zoom = 43.0
	hand = 0.4
