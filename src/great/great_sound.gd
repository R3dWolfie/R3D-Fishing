class_name GreatSound
extends Node
## The sounds of that night. They start where they should be by now, so somebody who comes late
## hears the same as the others. Nothing ever stops short: it rings out or fades. What's written
## down for people with captions on names the sound, never what makes it.

const T := preload("res://src/great/great_times.gd")
const FOLDER := "res://assets/sounds/"

var show: GreatShow
var _loops := {}                     # name -> player
var _level_now := {}
var _act := -1
var _before := -1.0


func _ready() -> void:
	for sound: String in ["great_purr", "great_rumble", "great_rush"]:
		_loops[sound] = _loop(sound, AudioStreamPlayer.new())
	for sound: String in ["great_small", "great_thunder", "great_thunder2"]:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 14.0 if sound == "great_small" else 75.0
		p.max_distance = 260.0 if sound == "great_small" else 900.0
		p.attenuation_filter_cutoff_hz = 9000.0
		_loops[sound] = _loop(sound.trim_suffix("2"), p)
	_loops.great_thunder2.pitch_scale = 0.88


func _loop(sound: String, player: Node) -> Node:
	var s: AudioStreamWAV = load(FOLDER + sound + ".wav").duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	player.stream = s
	player.bus = "Effects"
	player.volume_db = -80.0
	add_child(player)
	return player


## What happens once in an act: the sound, when, how loud, how high, and what to write down.
func _once() -> Array:
	var m := show.great.motion
	if m == null:
		return []
	match show.great.act:
		T.Act.LEAP:
			var leap := m as GreatLeap
			return [
				["great_burst", GreatLeap.BURST, -3.5, 0.92, "the sea bursts open"],
				["great_rustle", 14.2, -4.0, 1.35, ""],
				["great_water", 15.4, -13.0, 0.92, ""],
				["great_burst", GreatLeap.DIVE, -5.5, 0.80, "the sea falls back down"],
				["great_water", 18.6, -9.0, 0.85, ""],
				["great_burst", leap.tail_out + 0.1, -10.0, 1.15, ""],
				["great_slap", leap.slap, -2.0, 0.94, "a crack, and a huge splash"],
				["great_water", GreatLeap.WAVE - 2.0, -2.5, 0.96, "a wave runs over the planks"],
				["great_drips", 26.6, -4.0, 1.0, "rain, and everything drips"],
				["great_burst", GreatLeap.UP, -6.0, 0.98, "the sea opens"],
				["great_water", GreatLeap.UP + 1.4, -7.0, 0.82, "a lot of water runs off"],
				["great_rush", GreatLeap.ENDS + GreatFace.SHAKE, -5.0, 1.5, "a storm of drops"],
			]
		T.Act.FACE:
			return [
				["great_water", GreatFace.LIES - 2.4, -6.0, 0.9, "water laps at the pier"],
				["great_rustle", 0.0, 0.0, 1.9, "something snaps open like a fan"],
				["great_breath", 1.4, -2.0, 1.0, "a long warm breath"],
				["great_drips", 1.0, -6.0, 0.92, ""],
				["great_breath", 11.0, -8.0, 0.94, ""],
			]
		T.Act.RIDE:
			return [
				["great_water", 0.4, -3.0, 0.8, "a lot of water runs off"],
				["great_rush", 7.2, -9.0, 1.05, "wind"],
				["great_rush", GreatFlight.GATE - 0.55, -4.0, 1.45, "rock rushes past"],
				["great_rush", GreatFlight.CLOUDS - 0.2, -12.0, 0.8, ""],
				["great_breath", 31.5, -6.0, 0.92, "a slow breath"],
				["great_rush", GreatFlight.DOWN, -3.0, 1.15, "wind"],
				["great_burst", GreatFlight.SKIM - 0.2, -7.0, 1.2, "spray"],
				["great_rush", GreatFlight.COIL - 0.5, -5.0, 1.3, ""],
				["great_burst", GreatFlight.SPLASH, -5.0, 0.95, "the sea opens"],
				["great_water", GreatFlight.LAND - 2.0, -7.0, 0.95, "water laps at the pier"],
				["great_drips", 60.5, -7.0, 1.0, ""],
			]
		T.Act.BYE:
			return [
				["great_breath", 5.8, -5.0, 0.9, "a long warm breath"],
				["great_rustle", GreatBye.LIFT + 0.4, -8.0, 1.2, ""],
				["great_water", GreatBye.SINK, -3.0, 0.75, "the sea closes"],
				["great_water", GreatBye.SINK + 4.2, -8.0, 0.95, ""],
				["great_drips", 13.0, -10.0, 0.95, ""],
			]
	return []


func _process(delta: float) -> void:
	var g := show.great
	var t := g.t
	var wells := GreatSea.wells
	var up: bool = show.world.me != null and show.world.shipyard.aboard(show.world.me.id) == g.ride
	var rumble := 0.0
	var rush := 0.0
	match g.act:
		T.Act.LEAP:
			# Coming nearer; and then, for half a breath, nothing at all.
			rumble = (0.20 * smoothstep(4.2, 5.6, t) + 0.52 * smoothstep(6.0, 9.4, t)) * (1.0 - smoothstep(11.9, 12.5, t)) + 0.30 * T.between(t, 13.4, 14.4, 23.0, 25.5) + 0.40 * T.between(t, 28.4, 30.2, 30.8, 32.5)
			rush = 0.60 * T.between(t, 13.9, 14.8, 22.8, 24.4)
		T.Act.RIDE:
			var fast := g.motion.fast(t) if g.motion != null else 0.0
			rush = clampf(fast / 125.0, 0.0, 1.0) * (0.60 if up else 0.35 * (1.0 - smoothstep(8.0, 14.0, t)))
			rumble = 0.35 * T.between(t, 0.3, 1.2, 3.5, 6.0)
		T.Act.BYE:
			rumble = 0.4 * T.between(t, GreatBye.SINK, GreatBye.SINK + 1.5, GreatBye.GONE - 2.0, GreatBye.GONE + 1.0)
	if g.motion != null:
		_loops.great_rush.pitch_scale = clampf(lerpf(0.70, 1.06, g.motion.fast(t) / 230.0), 0.6, 1.2)
	_level("great_rumble", rumble, delta)
	_level("great_rush", rush, delta)
	_level("great_purr", 0.60 * show.purr, delta)
	var way := show.world.little.way
	var there := way.heads()
	if not there.is_empty():
		_loops.great_small.position = there[1]
	_level("great_small", (0.75 if g.act == T.Act.CALL else 0.28) * way.purr if g.act != T.Act.LEAP else 0.0, delta)
	for i in 2:
		var p: AudioStreamPlayer3D = _loops[["great_thunder", "great_thunder2"][i]]
		p.position = Vector3(wells[i].x, 5.0, wells[i].y)
		_level(["great_thunder", "great_thunder2"][i], 0.55 * clampf(wells[i].z / 3.4, 0.0, 1.0) if GreatSea.on else 0.0, delta)
	if g.act != _act:
		_act = g.act
		_before = t if t > 1.5 else -0.01        # an act that has only just begun is heard from its beginning
		if t > 1.5:
			_before = -1.0
	if t >= 0.0 and g.motion != null:
		for row: Array in _once():
			# It's heard a moment after it's started, so it starts a moment before.
			var when: float = float(row[1]) - GreatMusic.ahead()
			if t >= when and (_before < when and _before > -1.0 or _before <= -1.0 and t < when + 4.0):
				play(row, t - when)
		var said: Array = []
		match g.act:
			T.Act.LEAP: said = [[6.2, "a deep rumble, coming nearer"], [12.5, "silence"]]
			T.Act.FACE: said = [[4.0, "a deep purr"]]
			T.Act.BYE: said = [[0.6, "a deep purr"]]
		for row: Array in said:
			if t >= row[0] and _before < row[0] and _before > -1.0:
				g.write_down(row[1])
		_before = t
	if g.act == T.Act.CALL and t > 8.0 and t < 8.2 and not g._said("small purr"):
		g.write_down("three small purrs")


## Up and down softly, so nothing is ever cut off.
func _level(sound: String, share: float, delta: float) -> void:
	var player: Node = _loops[sound]
	var now: float = move_toward(_level_now.get(sound, 0.0), share, delta * 2.2)
	_level_now[sound] = now
	if now < 0.002:
		player.volume_db = -80.0
		if player.playing:
			player.stop()
		return
	if not player.playing:
		player.play(fposmod(maxf(show.t, 0.0), player.stream.get_length() - 0.1))
	player.volume_db = linear_to_db(now)


func play(row: Array, late := 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load(FOLDER + str(row[0]) + ".wav")
	p.bus = "Effects"
	p.volume_db = row[2]
	p.pitch_scale = row[3]
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play(minf(late * float(row[3]), p.stream.get_length() - 0.05) if late > 0.04 else 0.0)
	if row[4]:
		show.great.write_down(row[4])
