extends "res://tests/trailer/shots/s06.gd"
## Not for the film: is there a wake? As the game has it.

var above := false                  # drawn after the sea, like everything else that lies on it


func _init() -> void:
	super()
	still = 4.0
	warm = 30


func build() -> void:
	await super()
	if above:
		(ship._wake.draw_pass_1 as Mesh).surface_get_material(0).render_priority = 2


func play(t: float, delta: float) -> void:
	super(t, delta)
	if is_equal_approx(t, still):
		print("NOTE  wake: on %s, how much %.2f, motion %.1f, water %.2f, ship %.2f, foam at %v" % [ship._wake.emitting, ship._wake.amount_ratio, ship.motion.length(), ship.waterline(ship.global_position), ship.global_position.y, ship._wake.global_position])


func look(_t: float) -> Array:
	var back := ship.global_basis.z.normalized()
	var side := ship.global_basis.x.normalized()
	return [ship.global_position + back * 9.0 + side * 4.0 + Vector3.UP * 4.2, ship.global_position + back * 2.5 + Vector3.UP * 0.4, 48.0]
