class_name GreatShow
extends Node3D
## What there is to see and hear on that one night, second by second (GreatTimes). Only made on
## computers with a screen, and gone again afterwards. Nothing in here decides anything.

const T := preload("res://src/great/great_times.gd")
const PIER := Vector3(0.0, Scenery.DECK, Scenery.PIER_END)
const NEAR := 130.0                # she looks at whoever is this close to the pier's end
const PLACES := [Vector3(-6.4, 0.55, -76.0), Vector3(2.4, 0.60, -82.0), Vector3(9.4, 0.50, -77.0)]
## From both sides of the pier and out past its end, with their backs out of the water. They dip
## once and come up where they stay.
const WAYS := [
	[Vector3(-36, -4.4, -61), Vector3(-25, -2.7, -57), Vector3(-15, -0.5, -55), Vector3(-7.5, 0.22, -57.5), Vector3(-5.2, 0.30, -63.5), Vector3(-5.8, -2.6, -68.6), Vector3(-6.3, -2.5, -73.4), Vector3(-6.4, 0.55, -76)],
	[Vector3(-24, -13, -73), Vector3(-15, -8, -71), Vector3(-7, -2.6, -69), Vector3(-1.5, 0.15, -70), Vector3(2.0, 0.34, -73), Vector3(2.7, -2.6, -75.4), Vector3(2.5, -2.5, -79.6), Vector3(2.4, 0.60, -82)],
	[Vector3(42, -4.6, -59), Vector3(30, -2.7, -56), Vector3(19, -0.5, -55), Vector3(10, 0.22, -57.5), Vector3(7.8, 0.30, -64), Vector3(8.6, -2.6, -69.6), Vector3(9.2, -2.5, -74.6), Vector3(9.4, 0.50, -77)],
]
const ORDER := [3, 9, 2, 8, 1, 10, 4, 7, 0, 11, 5, 6]        # which eye opens when

var world: World
var big := GreatBody.new(GreatBody.BIG)
var small: Array[GreatBody] = []
var t := 0.0
var _far: GreatPath                # along the horizon
var _near: GreatPath               # up, over and down to the pier
var _small_paths: Array[GreatPath] = []
var _gaze := Vector3(0, 0, -70)
var _head := Transform3D.IDENTITY
var _sound: GreatSound


func _ready() -> void:
	name = "Show"
	var low := float(Settings.now.distance) < 0.9
	big.coarse = low
	big.mirror = not low
	add_child(big)
	big.hide()
	for i in 3:
		var one := GreatBody.new(GreatBody.SMALL)
		one.coarse = true
		one.name = "Small%d" % i
		one.hide()
		add_child(one)
		small.append(one)
		_small_paths.append(GreatPath.new(WAYS[i], 0.35))
	_far = GreatPath.new(_horizon())
	_near = GreatPath.new([Vector3(-900, -140, 420), Vector3(-880, -140, 180), Vector3(-790, -140, -80), Vector3(-660, -140, -290), Vector3(-500, -120, -440), Vector3(-372, -50, -535), Vector3(-270, 100, -560), Vector3(-160, -50, -590),
		Vector3(20, -135, -610), Vector3(190, -140, -585), Vector3(290, -90, -505), Vector3(268, 130, -500), Vector3(160, 250, -430), Vector3(50, 130, -294), Vector3(-4, 62, -147)])
	_sound = GreatSound.new()
	_sound.show = self
	add_child(_sound)


static func _horizon() -> Array:
	var out := []
	for i in 34:
		var x := -2300.0 + i * 110.0
		out.append(Vector3(x, 0.0, -640.0 + 60.0 * pow(x / 900.0, 2.0)))
	return out


func _process(delta: float) -> void:
	if big.ready_to_show() and small.all(func(b: GreatBody) -> bool: return b.ready_to_show()):
		step(delta)


## Everything for this moment. Also called by hand, for pictures.
func step(delta: float) -> void:
	_air()
	_three()
	_her(delta)


# ------------------------------------------------------------------ the haze between here and there

func _air() -> void:
	var env := world.mood.env
	var wet := world.mood.depth > 0.0
	var low := env.fog_light_color.srgb_to_linear()
	var high := low if wet else (env.sky.sky_material as ProceduralSkyMaterial).sky_top_color.srgb_to_linear()
	for body: GreatBody in [big] + small:
		body.tell("haze", env.fog_density if wet else lerpf(0.00115, 0.00065, T.between(t, T.FAR_OUT, T.RISE, T.LEAN, T.FAN)))
		body.tell("haze_low", Vector3(low.r, low.g, low.b))
		body.tell("haze_high", Vector3(high.r, high.g, high.b))


# ------------------------------------------------------------------ the three

func _three() -> void:
	for i in 3:
		var body := small[i]
		var path := _small_paths[i]
		var go := T.ease(t, T.SMALL_OUT + i * 1.1 - 3.0, T.SMALL_PURR + 0.5 + i * 0.8)
		var sunk := T.ease(t, T.LAMPS + 1.0 + i * 0.7, T.OVER - 1.0 + i * 0.4)
		go *= 1.0 - 0.17 * sunk
		body.visible = go > 0.001 and sunk < 0.999
		if not body.visible:
			continue
		var far := lerpf(8.0, path.length(), go)
		var at := path.at(far)
		var here := Ocean.height(at.x, at.z)
		var lift := Vector3(0, here - 5.0 * sunk * sunk, 0)
		var way := path.way(minf(far, path.length() - 0.5))
		var up := path.up(far)
		# At rest they look up at her, and before that at the horizon.
		var spot := Vector3(-30, 6, -500).lerp(_head.origin, T.ease(t, T.RISE + 2.0, T.EYES)) if big.visible else Vector3(-30, 4, -400)
		var aim := (spot - at).normalized()
		var most := 0.55 * smoothstep(0.96, 1.0, go)
		way = way.slerp(aim, most).normalized()
		way = way.rotated(Vector3.UP, 0.05 * sin(t * 0.5 + i * 2.0))
		var head := Transform3D(Basis.looking_at(way, up if absf(way.dot(up)) < 0.98 else Vector3.UP), at + lift + Vector3(0, 0.05 * sin(t * 0.9 + i), 0))
		var calm := smoothstep(0.9, 1.0, go)
		body.lay(head, func(s: float) -> Array:
			var p := path.at(far - s)
			p += Vector3(0.20 * sin(s * 0.9 - t * 1.6 + i), 0.10 * sin(s * 1.1 - t * 1.3), 0) * smoothstep(0.0, 4.0, s) * (1.0 - 0.4 * calm)
			return [p + lift, path.up(far - s)])
		var purring := T.between(t, T.SMALL_PURR, T.SMALL_PURR + 2.5, T.HUSH - 1.5, T.HUSH) + 0.9 * T.between(t, T.SMALL_LOOK, T.SMALL_LOOK + 3.0, T.LEAVE, T.LEAVE + 6.0)
		body.lit = 0.45 + 0.55 * purring
		body.fold = 0.95 - 0.95 * T.ease(t, T.SMALL_PURR - 1.0 + i * 0.6, T.SMALL_PURR + 2.0 + i * 0.6) + 0.5 * T.between(t, T.HUSH, T.HUSH + 2.0, T.FAN, T.FAN + 4.0)
		for k in 12:
			body.lids[k] = 0.22 + 0.78 * _blink(t * 1.3 + i * 1.7 + (k % 6) * 0.05, 5.3)
		body.tell("purr", purring)
		body.look_at_spot(spot)
		body.show_state(t)


## 0 open, 1 shut, once in every `every` seconds.
static func _blink(at: float, every: float) -> float:
	var x := fposmod(at, every)
	return smoothstep(0.0, 0.16, x) * (1.0 - smoothstep(0.22, 0.52, x))


# ------------------------------------------------------------------ her

func _her(delta: float) -> void:
	var there := t > T.EBB and t < T.FAR_OUT + 4.0 or t > T.RISE - 1.0 and t < T.GONE + 2.0
	big.visible = there
	if not there:
		return
	if t < T.RISE - 1.0:
		_pass_by()
	else:
		_come(delta)
	big.show_state(t)


## Far out, from the left to the right. First one stripe, then the next, and it doesn't end.
func _pass_by() -> void:
	var far := 2300.0 + 60.0 + (t - T.FAR) * 21.0
	var sunk := -120.0 * (1.0 - T.ease(t, T.EBB, T.FAR)) - 130.0 * T.ease(t, T.FAR_OUT - 1.5, T.FAR_OUT + 4.0)
	var at := _far.at(far)
	_head = Transform3D(Basis.looking_at(_far.way(far), Vector3.UP), at + Vector3(0, sunk - 45.0, 0))
	# About half of it is out of the water, from one end to the other, in slow waves.
	big.lay(_head, func(s: float) -> Array:
		var r := GreatMeshes.radius(s / big.length(), big.kind.thick) * float(big.kind.unit)
		var p := _far.at(far - s)
		return [p + Vector3(0, sunk + r * (-0.52 + 0.36 * sin(p.x / 88.0 + 0.6)), 0), Vector3.UP])
	big.fold = 1.0
	big.dim = 0.0
	big.lids.fill(1.0)
	big.lit = 0.95 * (1.0 - smoothstep(T.FAR_OUT - 1.0, T.FAR_OUT + 1.0, t))
	big.tell("purr", 0.35)
	big.tell("fins", 0.10)
	# One, wait, another one, wait, and then faster and faster.
	var since := maxf(t - T.FAR, 0.0)
	var n := since * 0.62 + pow(maxf(since - 2.5, 0.0), 2.0) * 0.105
	# For whoever has blinking turned off they come up evenly instead of one by one.
	var lights := 0.0
	if since > 0.0:
		lights = 1.0 + (floorf(n) + smoothstep(0.0, 0.45, fposmod(n, 1.0)) if Settings.now.flashes else n)
	big.tell("window", Vector2(9.0, 9.0 + 6.2 * lights) if since > 0.0 else Vector2(-300, -290))


func _come(delta: float) -> void:
	var end := _near.length()
	var up_there := end - 372.0
	var far := lerpf(end - 830.0, up_there, T.ease(t, T.RISE - 2.0, T.EYES + 1.0))
	far = lerpf(far, end, T.ease(t, T.LEAN - 3.0, T.FAN + 1.0))
	var leaving := T.ease(t, T.LEAVE - 1.0, T.GONE + 11.0)
	far = lerpf(far, end - 830.0, leaving)
	var arch := 1.0 - T.ease(t, T.LEAVE, T.LEAVE + 11.0)
	var hump := T.ease(t, T.RISE + 6.0, T.EYES + 4.0) * (1.0 - T.ease(t, T.LEAVE + 2.0, T.LEAVE + 14.0))
	var there := T.ease(t, T.LEAN, T.FAN)           # how near she is
	var place := func(f: float) -> Vector3:
		var p := _near.at(f)
		# Low is just over the shelf inside, and deep outside of it: never through the rock.
		var r := Vector2(p.x, p.z).length()
		var low := minf(p.y, lerpf(64.0, -110.0, smoothstep(462.0, 562.0, r)))
		return Vector3(p.x, lerpf(low, p.y, arch if f > end - 900.0 else hump), p.z)
	var at: Vector3 = place.call(far)
	var way: Vector3 = (place.call(far + 9.0) - place.call(far - 9.0)).normalized()
	var up := _near.up(far)
	# What she looks at, and the head goes along with it a little.
	var spot := _what_she_sees(delta)
	# She keeps her face to us while she draws back, until the water has her.
	var keen := T.ease(t, T.EYES - 2.0, T.EYES + 5.0) * (1.0 - T.ease(t, T.LEAVE + 13.0, T.GONE))
	var close := there * there * (1.0 - T.ease(t, T.LEAVE, T.LEAVE + 7.0))
	# Not straight at it: the eyes are at the side, so she turns a cheek to what she looks at.
	var aim := (spot - at).normalized().rotated(Vector3.UP, -lerpf(0.95, 0.42, T.ease(t, T.LEAN, T.FAN)))
	# From high up she bends her whole head down to us. Close by that's for the eyes, or she would bump into the water.
	aim.y = lerpf(way.y, aim.y, lerpf(1.0, 0.35, close))
	aim = aim.normalized()
	var angle := way.angle_to(aim)
	if angle > 0.01:
		way = way.slerp(aim, minf(1.0, lerpf(1.15, 0.42, close) / angle) * keen * lerpf(0.94, 0.75, close)).normalized()
	at += Vector3(1.4 * sin(t * 0.31), 1.6 * sin(t * 0.43), 1.0 * sin(t * 0.27)) * there
	at.y -= 3.0 * T.between(t, T.SMALL_LOOK, T.SMALL_LOOK + 3.0, T.BREATH - 1.0, T.BREATH + 2.0)
	var roll := 0.09 * there + 0.05 * sin(t * 0.23) + 0.10 * T.between(t, T.SMALL_LOOK, T.SMALL_LOOK + 2.5, T.EACH, T.EACH + 3.0)
	up = up.lerp(Vector3.UP, 0.9 * keen).normalized()              # chin down, whichever way the neck is turned
	var basis := Basis.looking_at(way, up if absf(way.dot(up)) < 0.98 else Vector3.UP)
	_head = Transform3D(basis * Basis(Vector3.BACK, roll), at)
	big.lay(_head, func(s: float) -> Array:
		var p: Vector3 = place.call(far - s)
		p += Vector3(3.0 * sin(s * 0.012 - t * 0.35), 2.2 * sin(s * 0.016 - t * 0.41), 0) * smoothstep(60.0, 260.0, s) * smoothstep(-40.0, 30.0, p.y)
		return [p, _near.up(far - s)])
	# Black until the last eye is open.
	big.dim = T.ease(t, T.LEAN - 1.0, T.LEAN + 10.0) * (1.0 - 0.75 * T.ease(t, T.LEAVE + 4.0, T.GONE))
	big.tell("gleam", 1.5 * (1.0 - T.ease(t, T.LEAN + 1.0, T.LEAN + 13.0)) if t < T.FAN else 0.0)
	var warm := 0.18 * T.ease(t, T.LEAN - 2.0, T.LEAN + 6.0) + 0.30 * there + 0.47 * T.ease(t, T.FAN, T.FAN + 6.0)
	big.lit = warm * (1.0 - T.ease(t, T.LEAVE + 7.0, T.GONE - 1.0))
	big.tell("window", Vector2(-300.0, 1000.0))
	big.tell("fins", 1.0)
	big.tell("purr", T.ease(t, T.SMALL_LOOK, T.SMALL_LOOK + 4.0))
	big.fold = 1.0 - T.ease(t, T.FAN, T.FAN + 8.5) + T.ease(t, T.LEAVE - 2.0, T.LEAVE + 7.0)
	big.tell("push", Vector3(0, 1.2, -4.5) * T.between(t, T.BREATH, T.BREATH + 1.2, T.BREATH + 4.0, T.BREATH + 6.5))
	big.tell("pupil", lerpf(0.10, 0.24, T.ease(t, T.SMALL_LOOK, T.SMALL_LOOK + 3.0)))
	var last := smoothstep(T.BLINK, T.BLINK + 1.5, t) * (1.0 - smoothstep(T.BLINK + 2.8, T.BLINK + 4.8, t))
	for i in 12:
		var k: int = ORDER[i]
		var open := T.ease(t, T.EYES + i * 0.62, T.EYES + i * 0.62 + 1.1)
		# Wide open at first, then as usual.
		var shut := 1.0 - open * lerpf(1.25, 0.90, T.ease(t, T.LEAN + 4.0, T.FAN))
		var row := k % 6
		if t > T.LEAN:
			shut = maxf(shut, _blink((t - row * 0.16) * 0.55, 6.1))
		shut = maxf(shut, maxf(last, T.ease(t, T.LEAVE + 3.0 + row * 0.5, T.LEAVE + 6.0 + row * 0.5)))
		big.lids[k] = shut
	big.look_at_spot(spot)


## The pier, the three, then everybody who's near for a moment each. The eyes take a while from one to the next.
func _what_she_sees(delta: float) -> Vector3:
	var want := PIER + Vector3(0, 1, -6)
	if t > T.SMALL_LOOK and t < T.BREATH:
		want = PLACES[mini(int((t - T.SMALL_LOOK) / 2.0), 2)]
	elif t > T.EACH and t < T.BLINK:
		var close := near_ones()
		if not close.is_empty():
			var each := (T.BLINK - T.EACH) / clampi(close.size(), 1, 6)
			want = close[int((t - T.EACH) / each) % close.size()]
	_gaze = want if _gaze.distance_to(want) > 200.0 else _gaze.lerp(want, 1.0 - exp(-3.2 * delta))
	return _gaze


## Where everybody stands who's close to the pier's end, always in the same order.
func near_ones() -> PackedVector3Array:
	var ids: Array = world.players.keys()
	ids.sort()
	var out := PackedVector3Array()
	for id: int in ids:
		var p: Player = world.players[id]
		if p.global_position.distance_to(PIER) < NEAR:
			out.append(p.global_position + Vector3.UP * 1.2)
	return out
