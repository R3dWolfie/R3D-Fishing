extends "res://tests/trailer/film_shot.gd"
## Bar 2. A furious Grumpfish shoots out of the sea, turns over and hits Hazel in the arms, who stumbles back
## from it, step by step, and holds it up. Clover hears it, turns, and gets out of the way just in time.
## Moss comes running to see it and nearly doesn't stop.

const OUT := Vector3(-1.1, 0.1, -64.6)
const UP := 0.14                     # it leaves the water
const HIT := UP + FishFlight.TIME
const DECK := 1.31
var kind := FishDB.ids().find("grumpfish")
var angry: MeshInstance3D              # its face, before it flies


func _init() -> void:
	super()
	seconds = 3.2
	still = 0.85
	part = 0.50
	warm = 30


func build() -> void:
	super()
	s.bay(1)
	var hazel := act("fox", Vector3(-0.35, DECK, -61.35), 0.18, "rod")
	var clover := act("sheep", Vector3(0.45, DECK, -57.3), 2.5, "can", 1.05)
	var moss := act("dragon", Vector3(-0.35, DECK, -48.6), 0.0, "", 0.95)
	hazel.p.line = Player.Line.FIGHT
	hazel.p.bobber = OUT
	hazel.p.hook = OUT
	hazel.eyes = OUT + Vector3.UP * 0.4
	hazel.bow = -0.50
	angry = fish(world, "grumpfish")
	hazel.when(UP, _leaps)
	hazel.when(HIT, func() -> void: hazel.hit(Vector3(0.35, 1.7, 5.4)); hazel.bow = -0.34; hazel.eyes = Vector3(-3.4, 1.7, -65.5); hazel.faces = OUT + Vector3.UP; bump(Vector3(0.9, -1.5, 0.7)))
	hazel.when(HIT + 0.30, func() -> void: hazel.to(Vector3(0.25, DECK, -58.9), 3.3); hazel.bow = -0.16)
	hazel.when(HIT + 0.78, func() -> void: hazel.stay(); hazel.bow = 0.10; hazel.eyes = Vector3(-3.0, 2.2, -64.0); hazel.faces = Vector3(-3.0, 2.2, -64.0))
	hazel.when(HIT + 1.02, func() -> void: hazel.bow = -0.08; hazel.jump(2.7))
	clover.eyes = Vector3(1.6, 0.6, -56.0)
	clover.when(0.34, func() -> void: clover.eyes = hazel.p)
	clover.when(0.80, func() -> void: s.hold(clover.p, ""); clover.jump(3.7, Vector3(1.15, 0, 1.2)); clover.moods().oops = true)
	clover.when(1.30, func() -> void: clover.eyes = hazel.p)
	clover.when(1.62, func() -> void: s.gesture(clover.p, Gestures.CLAP))
	moss.eyes = hazel.p
	moss.to(Vector3(-0.75, DECK, -56.2), Player.RUN)
	moss.vel = Vector3(0, 0, -Player.RUN)
	moss.when(1.75, func() -> void: moss.jump(3.0))


func _leaps() -> void:
	var hazel: Actor = cast.fox
	angry.hide()
	world.shoal._scooped(3, 2, OUT, 3)
	hazel.p.line = Player.Line.NONE
	world.shoal._tell_catch(3, kind, FishDB.get_species(kind).weight.y)
	world.together.plunge.splash(Vector3(OUT.x, Ocean.height(OUT.x, OUT.z), OUT.z), 1.25)
	hazel.bow = -0.15
	# Up after it, but not so far that from down here only a chin is left of her.
	hazel.eyes = func() -> Vector3:
		var flies := FishFlight.way(OUT, cast.fox.at + Vector3.UP * 1.9, clampf((_t - UP) / FishFlight.TIME, 0.0, 1.0))
		return Vector3(minf(flies.x, -0.9), minf(flies.y, 3.2), minf(flies.z, -63.2))


func play(t: float, delta: float) -> void:
	_t = t
	var hazel: Actor = cast.fox
	if t < UP:
		# It pulls, and pulls again, harder.
		var tug := absf(sin(t * 23.0)) * sin(t * 61.0)
		hazel.bow = -0.50 - 0.10 * tug
		hazel.p.tension = 1.0
		hazel.p._critter.talking = 0.9 + 0.1 * tug
		hazel.p.hook = OUT + Vector3(0.4 * sin(t * 16.0), -0.25, 0.3 * cos(t * 13.0))
		hazel.p.bobber = hazel.p.hook
		var sea := Ocean.height(OUT.x, OUT.z)
		angry.global_transform = Transform3D(Basis(Vector3.UP, 2.35 + 0.25 * sin(t * 19.0)) * Basis(Vector3.RIGHT, 0.75), Vector3(OUT.x, sea + 0.02 + 1.6 * t, OUT.z)).scaled_local(angry.scale)
		angry.set_instance_shader_parameter("swim_phase", t * 40.0)
	elif t < UP + 0.02:
		hazel.p._critter.talking = 0.0
	steps(t, delta)
	cast.sheep.moods().fall = 0.95 if cast.sheep.air else 0.0
	cast.sheep.moods().be_glad(0.2 if t > 1.35 else 0.0)
	cast.dragon.moods().be_glad(0.2 if t > 1.5 else 0.0)
	if now(t, UP + 0.10):
		lens.splash(0.62)
	_film(t, hazel.p)


## Low over the water where it comes out, up with the fish, then after Hazel as she goes backwards.
func _film(t: float, fox: Player) -> void:
	var chest := fox.global_position + Vector3.UP * 1.15
	if t < HIT:
		var part_ := clampf((t - UP) / FishFlight.TIME, 0.0, 1.0)
		var flies := FishFlight.way(OUT, fox.global_position + Vector3.UP * 1.9, part_)
		at = Vector3(-2.75, 0.66, -65.75).lerp(Vector3(-2.75, 1.25, -64.7), smoothstep(UP, HIT, t))
		aim = (OUT + Vector3(0.62, 0.95, 1.1)).lerp(flies, smoothstep(UP - 0.05, UP + 0.14, t)).lerp(chest, 0.35 * part_)
		zoom = 64.0
		tilt = lerpf(0.05, -0.12, part_)
		quick = 10.0
		turns = 15.0
	else:
		at = Vector3(-2.2, 1.55, -63.4).lerp(Vector3(-1.75, 1.95, -61.6), smoothstep(HIT, HIT + 1.1, t))
		aim = chest + Vector3(0.12, 0.42, 0.25)
		zoom = key(t, [[HIT, 60.0], [HIT + 1.2, 50.0]])
		tilt = key(t, [[HIT, -0.10], [HIT + 0.35, 0.07], [HIT + 0.9, 0.0]])
		quick = 6.0
		turns = 9.0
