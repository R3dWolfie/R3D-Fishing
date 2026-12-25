extends "res://tests/trailer/shots/s12.gd"
## Bars 21 and 22, quiet: two on the old turtle. The sun really goes down, three gulls come over and out to
## it, a splash of sea makes the two laugh, and then one leans on the other.

const Film := preload("res://tests/trailer/film_shot.gd")
var film := Film.new()
var from := Vector3.ZERO
var washed := 0
var gulls: Array[MeshInstance3D] = []
var last := Film.Last.new()
var now_ := 0.0


func _init() -> void:
	super()
	seconds = 5.2
	still = 1.4
	part = 0.650
	runs_up = 24
	warm = 40
	holds = [["Olive", "Crumpet"], ["Clover", "Crumpet"], ["Olive", "Clover"]]


func build() -> void:
	film.s = s
	film.world = world
	film.base = base
	await super()
	s.add_child(film.lens)
	from = c.global_position
	for i in 3:
		var g := MeshInstance3D.new()
		g.mesh = CrumpetModel._gull()
		g.material_override = Scenery.material()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_to_group("trailer")
		world.add_child(g)
		gulls.append(g)
	var seat := atan2(-SUN.x, -SUN.z)
	var olive := film.rider("otter", world.players[2], seat, 0.9) as Film.Actor
	var clover := film.rider("sheep", world.players[5], seat, 1.05) as Film.Actor
	# The gulls first. Then the sea, then each other, then only the sun.
	olive.eyes = from + SUN * 40.0 + Vector3.UP * 3.0
	clover.eyes = olive.eyes
	clover.when(0.15, func() -> void: clover.eyes = gulls[0]; clover.bow = -0.10)
	olive.when(0.52, func() -> void: olive.eyes = gulls[1])
	clover.when(1.16, func() -> void: clover.bow = 0.22; clover.eyes = null)
	olive.when(1.24, func() -> void: olive.bow = -0.16; olive.eyes = null)
	clover.when(1.62, func() -> void: clover.bow = -0.06; clover.eyes = olive.p)
	olive.when(1.86, func() -> void: olive.bow = 0.05; olive.eyes = clover.p)
	olive.when(2.45, func() -> void: olive.eyes = from + SUN * 60.0 + Vector3.UP * 1.5; olive.bow = 0.0)
	clover.when(2.25, func() -> void: clover.eyes = from + SUN * 60.0 + Vector3.UP * 1.0; clover.bow = 0.0)
	last.calls.append(_lean)
	s.add_child(last)


func play(t: float, delta: float) -> void:
	now_ = t
	Clock.now = Clock.DAY * (day + (film.key(t, [[0.0, 0.649], [3.9, 0.672]]) as float))
	for i in gulls.size():
		var k := t * 0.42 - 0.10 - 0.09 * i
		var line := SUN * lerpf(-13.0, 32.0, k) + SUN.cross(Vector3.UP).normalized() * (-8.2 + 1.7 * i + 2.0 * k)
		var way_ := SUN + SUN.cross(Vector3.UP).normalized() * 0.05
		gulls[i].global_position = from + line + Vector3.UP * (5.6 + 0.7 * i + 2.2 * k + 0.25 * sin(t * 5.0 + i))
		gulls[i].global_basis = Basis.looking_at(way_.normalized()) * Basis(Vector3.BACK, 0.38 * sin(t * 8.5 + i * 1.7))
	if from != Vector3.ZERO:
		var way := (SUN * Vector3(1, 0, 1)).normalized()
		var here := from + way * 2.6 * t
		var dip := -1.35 * pow(sin(clampf((t - 0.9) / 2.3, 0.0, 1.0) * PI), 2.0)
		c.global_position = Vector3(here.x, from.y + dip + 0.10 * sin(t * 1.5), here.z)
		c.rotation.x = 0.05 * sin(t * 1.5 + 0.8) - 0.05 * sin(clampf((t - 0.9) / 2.3, 0.0, 1.0) * TAU)
		c.rotation.z = 0.035 * sin(t * 1.1)
		c.motion = way * 2.6
	super(t, delta)
	film.steps(t, delta)
	for i in 2:
		var p: Player = world.players[[2, 5][i]]
		var m := CritterMoods.of(p._critter)
		var wet := t > 1.55 and t < 2.9
		m.be_glad(0.2 if t > 1.5 else 0.0)
		m.fall = 0.75 if wet and i == 1 else 0.0
		if t > 1.6 and t < 2.0 and not m.laughs():
			m.laugh(0.9)
	if from != Vector3.ZERO and t > 1.05 and washed < 7 and t > 1.05 + 0.12 * washed:
		var mid := c.deck_pose((spots[0] + spots[1]) * 0.5, true)
		var side := (washed % 3 - 1) * 1.1
		var at_ := mid.origin + SUN.cross(Vector3.UP).normalized() * side - SUN * (0.9 - 0.35 * washed)
		at_.y = Ocean.height(at_.x, at_.z)
		world.together.plunge.splash(at_, 0.75 + 0.2 * (washed % 3))
		washed += 1


## Slowly, until a wet head lies on a shoulder.
func _lean() -> void:
	var on := smoothstep(2.15, 3.0, now_)
	var sheep: Critter = world.players[5]._critter
	var otter: Critter = world.players[2]._critter
	sheep.rotation.z = -0.20 * on
	sheep.head.rotation.z = -0.24 * on
	otter.rotation.z = 0.05 * on
	otter.head.rotation.z = 0.14 * on


func look(t: float) -> Array:
	var mid := c.global_transform * ((spots[0] + spots[1]) * 0.5)
	var side := SUN.cross(Vector3.UP).normalized()
	# From their side, where you see their faces, and soon round to where they look.
	var a: float = film.key(t, [[0.0, 1.42], [1.20, 2.42], [3.9, 2.74]])
	var far: float = film.key(t, [[0.0, 6.4], [1.2, 5.3], [3.9, 4.1]])
	film.at = mid + SUN * cos(a) * far - side * sin(a) * far + Vector3.UP * film.key(t, [[0.0, 1.15], [1.9, 1.35], [3.9, 1.6]])
	film.at.y = maxf(film.at.y, Ocean.height(film.at.x, film.at.z) + 0.40)
	film.aim = mid + Vector3.UP * film.key(t, [[0.0, 0.75], [3.9, 1.15]]) + SUN * film.key(t, [[0.0, 0.3], [1.3, 1.9], [3.9, 2.6]])
	if t <= 0.0:
		film.cut()
	film.zoom = 50.0
	film.quick = 7.0
	film.turns = 9.0
	film.hand = 0.9
	return film.look(t)
