extends "res://tests/trailer/shots/s117.gd"
## Bar 17, second half: somebody pushes a hot cup into wet paws, and leans against them.

var cup := MeshInstance3D.new()


func _init() -> void:
	super()
	still = 0.6


func build() -> void:
	s.add_child(lens)
	room()
	await s._pass(0.3)
	s.friend("fox", o + Vector3(1.55, 0.12, -1.75), -1.35)
	s.friend("sheep", o + Vector3(3.0, 0.12, -1.7), 1.6)
	s.friend("otter", o + Vector3(-1.2, 0.12, -2.6), -1.9)
	var mug := Soft.new()
	CosyLooks.cup(mug, Vector3.ZERO, Color("f2ece0"), 0.6)
	cup.mesh = mug.commit()
	cup.material_override = Critter.felt()
	cup.scale = Vector3.ONE * 2.1
	cup.add_to_group("trailer")
	world.add_child(cup)


func play(t: float, _delta: float) -> void:
	var fox := who(3)
	var sheep := who(5)
	var otter := who(2)
	var near := smoothstep(0.0, 0.32, t)
	var given := smoothstep(0.34, 0.52, t)
	var lean := smoothstep(0.62, 0.95, t)
	var shiver := 0.05 * sin(t * 70.0) * (1.0 - given)
	go(fox, o + Vector3(1.38 + 0.05 * lean + shiver * 0.3, 0.12, -1.75), -2.25 - 0.10 * lean, 0.04 + 0.05 * sin(t * 9.0) * given)
	go(sheep, o + Vector3(3.05 - 0.66 * near - 0.06 * lean, 0.12 + 0.05 * absf(sin(t * 14.0)) * (1.0 - near), -1.7 + 0.10 * lean), 2.25 + 0.10 * lean, -0.10 * near)
	go(otter, o + Vector3(-1.2 + 1.3 * smoothstep(0.35, 1.0, t), 0.12 + 0.07 * absf(sin(t * 12.0)), -2.7), -1.5)
	fox._critter.holding = 1.15 * smoothstep(0.18, 0.36, t)
	sheep._critter.holding = 1.25 * (1.0 - smoothstep(0.55, 0.8, t))
	var from := sheep._critter.to_global(Vector3(0.0, 0.62, -0.50))
	var to := fox._critter.to_global(Vector3(0.0, 0.62 + 0.14 * smoothstep(0.75, 1.0, t), -0.46))
	cup.global_position = from.lerp(to, given)
	cup.rotation = Vector3(0.10 * sin(t * 13.0), t * 0.4, 0.0)
	moods(sheep).be_glad(0.2)
	moods(fox).be_glad(0.2 if t > 0.42 else 0.0)
	moods(otter).be_glad(0.2)
	at = o + Vector3(key(t, [[0.0, 2.3], [1.15, 1.9]]), key(t, [[0.0, 1.15], [1.15, 1.25]]), key(t, [[0.0, 0.55], [1.15, 0.05]]))
	aim = o + Vector3(key(t, [[0.0, 2.25], [0.5, 1.95], [1.15, 1.88]]), 0.98, -1.75)
	zoom = 50.0
	tilt = key(t, [[0.0, -0.05], [1.1, 0.05]])
	hand = 1.2
