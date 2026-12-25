class_name GreatMusic
extends Node
## The music of that night (tools/make_great_music.py). Which piece plays and where in it we are
## follows from the act and the second in it, so somebody who comes late falls into step. The
## pieces are as loud as they should be against each other, so here they only fade.

const T := preload("res://src/great/great_times.gd")
const LOUD := 0.0
const OTHERS := ["Effects", "Nature"]            # what makes room for it
const TUNES := ["great_call", "great_leap", "great_face", "great_face_round", "great_ride", "great_goodbye"]
const ROUND := "great_face_round"     # goes round for as long as they like, face to face

var great: Great
var under := 1.0                     # how much of all the other sounds is left beside the tune
var _players := {}
var _want := {}                      # name -> [how loud 0 to 1, how much of that in a second]
var _level := {}
var _limiter: AudioEffectHardLimiter
var _room: AudioEffectAmplify         # on everything that isn't music


func _ready() -> void:
	name = "Music"
	for tune: String in TUNES:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		add_child(p)
		_players[tune] = p
		_level[tune] = 0.0
		_want[tune] = [0.0, 0.6]


## However much falls into the sea at once: a limiter on everything while that night lasts.
func _limit(on: bool) -> void:
	if on == (_limiter != null):
		return
	if on:
		_limiter = AudioEffectHardLimiter.new()
		_limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, _limiter)
		_room = AudioEffectAmplify.new()
		for bus: String in OTHERS:
			AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), _room, 0)
		return
	for bus: int in [0] + OTHERS.map(func(n: String) -> int: return AudioServer.get_bus_index(n)):
		for i in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
			if AudioServer.get_bus_effect(bus, i) in [_limiter, _room]:
				AudioServer.remove_bus_effect(bus, i)
	_limiter = null
	_room = null


func _exit_tree() -> void:
	_limit(false)


func _stream(tune: String) -> AudioStream:
	var p: AudioStreamPlayer = _players[tune]
	if p.stream == null:
		var s: AudioStreamOggVorbis = load("res://assets/sounds/%s.ogg" % tune).duplicate()
		s.loop = tune == ROUND
		p.stream = s
	return p.stream


## This piece now, `at` seconds into it. `quick` is how many seconds it takes to come up.
func _on(tune: String, at: float, quick := 0.05, loud := 1.0) -> void:
	_want[tune] = [loud, 1.0 / maxf(quick, 0.01)]
	var p: AudioStreamPlayer = _players[tune]
	var long := _stream(tune).get_length()
	if at < 0.0:
		return
	var looped := tune == ROUND
	# What starts now is heard a moment later: by then it has to be where the picture is.
	var where := at + ahead()
	where = fposmod(where, long) if looped else where
	if not p.playing:
		if where < long - 0.05 and loud > 0.0:
			p.play(where)
			if where > 0.3:
				_level[tune] = 0.0
			elif quick <= 0.05:
				_level[tune] = loud
		return
	if where > long - 0.1:
		return
	# Where it's heard to be, against where the picture is. A little off: a touch faster or slower,
	# too little to hear. Far off (the clock was put right, or the computer slept): jump there.
	var now := p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	var off := (fposmod(at, long) if looped else at) - now
	if looped:
		off = wrapf(off, -long * 0.5, long * 0.5)
	if absf(off) > 0.25:
		p.seek(where)
		p.pitch_scale = 1.0
	else:
		p.pitch_scale = 1.0 + clampf(off * 0.10, -0.004, 0.004) if absf(off) > 0.012 else 1.0


## Seconds from "play" to the ear.
static func ahead() -> float:
	return AudioServer.get_time_to_next_mix() + AudioServer.get_output_latency()


func _off(tune: String, slow := 1.6) -> void:
	_want[tune] = [0.0, 1.0 / slow]


func _process(delta: float) -> void:
	for tune: String in _players:
		_off(tune, 1.5)
	_limit(great.showing())
	under = 1.0
	if great.showing():
		_follow()
		_room.volume_db = linear_to_db(under if float(Settings.now.music) > 0.01 else 1.0)
	elif great.den.near() > 0.0:
		_on(ROUND, Clock.now, 4.0, 0.55 * great.den.near() * (1.0 if great.den.she else 0.5))      # very quietly, where she lives
	for tune: String in _players:
		var p: AudioStreamPlayer = _players[tune]
		_level[tune] = move_toward(_level[tune], _want[tune][0], delta * _want[tune][1])
		if p.playing:
			p.volume_db = LOUD + linear_to_db(maxf(_level[tune], 0.0001))
			if _level[tune] <= 0.0 and _want[tune][0] <= 0.0:
				p.stop()


func _follow() -> void:
	var t := great.t
	# How much room the tune leaves, and when something is loud enough to be heard over all of it:
	# [when, how much, for how long, and how long it takes to go down again].
	var room := 1.0
	var loud: Array = []
	match great.act:
		T.Act.CALL, T.Act.ANSWER:
			_on("great_call", t if great.act == T.Act.CALL else T.CALL_LASTS + t)
			room = 0.38
		T.Act.LEAP:
			_on("great_call", T.CALL_LASTS + T.ANSWER_LASTS + t)
			_on("great_leap", t)
			room = _between(t, [[0.0, 0.9], [3.5, 0.55], [8.0, 0.28], [12.3, 0.28], [12.9, 0.30], [14.5, 0.21], [24.7, 0.21], [26.0, 0.17], [35.0, 0.13]])
			loud = [[GreatLeap.BURST, 0.85, 0.35, 0.55], [GreatLeap.DIVE, 0.38, 0.2, 0.5], [GreatLeap.SLAP + 0.2, 0.9, 0.40, 0.6], [GreatLeap.WAVE, 0.36, 0.4, 0.8], [GreatLeap.UP, 0.42, 0.35, 0.6]]
		T.Act.FACE:
			_on("great_leap", T.LEAP_LASTS + t)
			_on("great_face", t)
			if t > T.ROUND - 0.1:
				_on(ROUND, maxf(t - T.ROUND, 0.0))
			room = 0.15
			loud = [[0.0, 0.42, 0.3, 0.5]]
		T.Act.RIDE:
			_on("great_face", T.ROUND + t)            # it rings out
			_on("great_ride", t)
			room = _between(t, [[0.0, 0.20], [5.0, 0.26], [29.0, 0.26], [31.0, 0.40], [35.0, 0.40], [36.5, 0.24], [57.0, 0.24], [60.0, 0.18], [66.0, 0.18]])
			loud = [[GreatFlight.DOWN, 0.5, 0.3, 0.6], [GreatFlight.SKIM, 0.55, 0.3, 0.6], [GreatFlight.SPLASH, 0.6, 0.4, 0.7]]
		T.Act.BYE:
			_on("great_ride", T.RIDE_LASTS + t)
			_on("great_goodbye", t)
			room = _between(t, [[0.0, 0.16], [9.0, 0.16], [12.0, 0.11], [15.0, 0.16], [20.0, 1.0]])
	under = room
	for hit: Array in loud:
		var since: float = t - float(hit[0]) + 0.04
		if since > 0.0:
			under = maxf(under, float(hit[1]) * (1.0 if since < float(hit[2]) else exp(-(since - float(hit[2])) / float(hit[3]))))


static func _between(t: float, row: Array) -> float:
	for i in row.size() - 1:
		if t < row[i + 1][0]:
			return lerpf(row[i][1], row[i + 1][1], clampf((t - row[i][0]) / (row[i + 1][0] - row[i][0]), 0.0, 1.0))
	return row[-1][1]
