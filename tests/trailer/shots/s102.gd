extends "res://tests/trailer/film_shot.gd"
## Bar 2. A furious Grumpfish shoots out of the sea, turns over and hits the fox in the arms. The fox
## staggers back three steps, the sheep jumps out of the way, and up goes the fish.

const OUT := Vector3(-1.1, 0.1, -64.6)
const UP := 0.14                     # it leaves the water
const HIT := UP + FishFlight.TIME
const DECK := 1.31
var kind := FishDB.ids().find("grumpfish")
var line_end := OUT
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
	var fox: Player = s.friend("fox", Vector3(-0.1, DECK, -61.35), 0.18, "rod")
	s.friend("sheep", Vector3(0.35, DECK, -57.7), 2.6, "can")
	s.friend("dragon", Vector3(-0.4, DECK, -48.0), 0.0)
	fox.line = Player.Line.FIGHT
	fox.bobber = OUT
	fox.hook = OUT
	angry = fish(world, "grumpfish")


func play(t: float, _delta: float) -> void:
	var fox := who(3)
	var sheep := who(5)
	var dragon := who(4)
	# Pulled forward, leaning back, both feet against it.
	if t < UP:
		fox.tension = 1.0
		fox._critter.talking = 0.9 + 0.1 * sin(t * 30.0)          # and it says so
		var sea := Ocean.height(OUT.x, OUT.z)
		angry.global_transform = Transform3D(Basis(Vector3.UP, 2.35 + 0.25 * sin(t * 19.0)) * Basis(Vector3.RIGHT, 0.75), Vector3(OUT.x, sea + 0.02 + 1.6 * t, OUT.z)).scaled_local(angry.scale)
		angry.set_instance_shader_parameter("swim_phase", t * 40.0)
		line_end = OUT + Vector3(0.5 * sin(t * 16.0), -0.25, 0.3 * cos(t * 13.0))
		fox.hook = line_end
		fox.bobber = line_end
		go(fox, Vector3(-0.1, DECK, -61.35 - 0.10 * absf(sin(t * 14.0))), 0.18, 0.50 + 0.10 * sin(t * 22.0))
	elif t < HIT:
		go(fox, Vector3(-0.1, DECK, -61.40 + 0.25 * (t - UP) / 0.5), 0.10, key(t, [[UP, 0.50], [HIT - 0.1, 0.12]]))
	else:
		# Three steps back, each one shorter, with a wobble that dies away.
		var u := t - HIT
		var z: float = -61.15 + 2.75 * (1.0 - exp(-2.7 * u))
		var hop := absf(sin(u * PI / 0.27)) * 0.10 * exp(-1.6 * u)
		var wobble := 0.62 * exp(-2.6 * u) + 0.26 * sin(u * 10.5) * exp(-1.9 * u)
		var joy := absf(sin(maxf(u - 1.05, 0.0) * 9.0)) * 0.20 if u > 1.05 else 0.0
		go(fox, Vector3(-0.1 + 0.32 * sin(u * 6.4) * exp(-1.0 * u), DECK + hop + joy, z), 0.10 + 0.35 * sin(u * 5.0) * exp(-1.2 * u), wobble)
	if now(t, UP):
		angry.hide()
		fox._critter.talking = 0.0
		world.shoal._scooped(3, 2, OUT, 3)
		fox.line = Player.Line.NONE
		world.shoal._tell_catch(3, kind, FishDB.get_species(kind).weight.y)
		world.together.plunge.splash(Vector3(OUT.x, Ocean.height(OUT.x, OUT.z), OUT.z), 1.25)
	if now(t, UP + 0.10):
		lens.splash(0.62)
	if now(t, HIT):
		bump(Vector3(0.9, -1.5, 0.7))
	# The sheep waters nothing in particular, hears it, turns, and gets out of the way.
	var jump := clampf((t - 0.80) / 0.40, 0.0, 1.0)
	var side := Vector3(0.35 + 0.95 * smoothstep(0.0, 1.0, jump), DECK + 0.62 * sin(jump * PI), -57.7 + 0.5 * jump)
	go(sheep, side, key(t, [[0.30, 2.6], [0.62, 0.25], [1.2, 0.75]]), 0.30 * sin(jump * PI))
	moods(sheep).fall = 0.95 if t > 0.78 and t < 1.30 else 0.0
	moods(sheep).oops = true
	if now(t, 0.70):
		s.hold(sheep, "")
	if t > 1.36:
		moods(sheep).be_glad(0.2)
	if now(t, 1.45):
		s.gesture(sheep, Gestures.CLAP)
	# And the dragon comes running to see it.
	var far := run(t, [[0.0, -48.5], [1.45, -56.0], [1.7, -56.3]]) as float
	go(dragon, Vector3(-0.75, DECK, far), key(t, [[1.4, 0.0], [1.8, -0.3]]), key(t, [[1.25, -0.16], [1.5, 0.28], [1.85, 0.0]]))
	if t > 1.45:
		moods(dragon).be_glad(0.2)
	_film(t, fox)


## Low over the water where it comes out, up with the fish, then after the fox as it goes backwards.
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
		at = Vector3(-2.2, 1.55, -63.4).lerp(Vector3(-1.65, 1.95, -61.4), smoothstep(HIT, HIT + 1.1, t))
		aim = chest + Vector3(0.12, 0.42, 0.25)
		zoom = key(t, [[HIT, 60.0], [HIT + 1.2, 50.0]])
		tilt = key(t, [[HIT, -0.10], [HIT + 0.35, 0.07], [HIT + 0.9, 0.0]])
		quick = 6.0
		turns = 9.0
