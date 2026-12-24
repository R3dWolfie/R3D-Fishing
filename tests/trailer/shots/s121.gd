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
	last.calls.append(_lean)
	s.add_child(last)


func play(t: float, delta: float) -> void:
	now_ = t
	Clock.now = Clock.DAY * (day + (film.key(t, [[0.0, 0.648], [3.9, 0.674]]) as float))
	for i in gulls.size():
		var k := t * 0.42 - 0.10 - 0.09 * i
		var line := SUN * lerpf(-13.0, 46.0, k) + SUN.cross(Vector3.UP).normalized() * (-3.2 + 2.3 * i + 3.0 * k)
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
	# From in front of the old head, where you see their faces, round to where they look.
	var a: float = film.key(t, [[0.0, 0.62], [3.9, 2.95]])
	var far: float = film.key(t, [[0.0, 8.6], [1.9, 6.6], [3.9, 4.2]])
	film.at = mid + SUN * cos(a) * far - side * sin(a) * far + Vector3.UP * film.key(t, [[0.0, 0.9], [1.9, 1.25], [3.9, 1.6]])
	film.at.y = maxf(film.at.y, Ocean.height(film.at.x, film.at.z) + 0.40)
	film.aim = mid + Vector3.UP * film.key(t, [[0.0, 0.75], [3.9, 1.15]]) + SUN * film.key(t, [[1.9, 0.0], [3.9, 2.6]])
	if t <= 0.0:
		film.cut()
	film.zoom = 50.0
	film.quick = 7.0
	film.turns = 9.0
	film.hand = 0.9
	return film.look(t)
