class_name GreatSound
extends Node
## The sounds of that night. They start where they should be by now, so somebody who comes late
## hears the same as the others.

const T := preload("res://src/great/great_times.gd")
const FOLDER := "res://assets/sounds/"
## Name, when, how loud, how high, and what to write down for people with captions on.
const ONCE := [
	["great_water", T.EBB, -13.0, 0.80, "the water goes out"],
	["great_water", T.RISE + 1.0, -8.0, 0.62, "a lot of water runs off something"],
	["great_rustle", T.FAN, -3.0, 1.0, "something opens like a fan"],
	["great_breath", T.BREATH - 0.6, -2.0, 1.0, "a long warm breath"],
	["great_rustle", T.LEAVE - 1.0, -10.0, 0.86, ""],
	["great_water", T.GONE - 9.0, -12.0, 0.66, "something sinks"],
	["great_water", T.WAVE + 2.6, -5.0, 1.12, "the sea comes back"],
]

var show: GreatShow
var _purr := AudioStreamPlayer.new()
var _small := AudioStreamPlayer3D.new()
var _seen := -1.0
var _last_words := -99.0


func _ready() -> void:
	_purr.stream = _loop("great_purr")
	_purr.bus = "Effects"
	_purr.volume_db = -80.0
	add_child(_purr)
	_small.stream = _loop("great_small")
	_small.bus = "Effects"
	_small.volume_db = -80.0
	_small.unit_size = 14.0
	_small.max_distance = 260.0
	_small.position = Vector3(2, 1, -78)
	add_child(_small)


static func _loop(sound: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = load(FOLDER + sound + ".wav").duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s


func _process(_delta: float) -> void:
	var t := show.t
	# First so far off that you only wonder, then in everything.
	var purr := 0.16 * T.between(t, T.FAR - 2.0, T.FAR + 8.0, T.FAR_OUT - 1.0, T.FAR_OUT + 2.0) + 0.10 * T.between(t, T.LEAN, T.FAN, T.SMALL_LOOK, T.SMALL_LOOK + 4.0) \
		+ 0.80 * T.between(t, T.SMALL_LOOK - 0.5, T.SMALL_LOOK + 5.0, T.LEAVE + 4.0, T.GONE)
	purr *= 1.0 - 0.55 * T.between(t, T.BREATH - 0.5, T.BREATH + 0.6, T.BREATH + 3.4, T.BREATH + 5.0)
	_level(_purr, purr)
	_level(_small, 0.75 * T.between(t, T.SMALL_PURR, T.SMALL_PURR + 3.0, T.HUSH - 1.2, T.HUSH) + 0.42 * T.between(t, T.SMALL_LOOK + 1.0, T.SMALL_LOOK + 4.0, T.LEAVE, T.LEAVE + 5.0))
	for row: Array in ONCE:
		if t >= row[1] and (_seen < row[1] and _seen >= 0.0 or _seen < 0.0 and t < float(row[1]) + 5.0):
			_play(row, t - float(row[1]))
	for row: Array in [[T.SMALL_PURR, "something purrs"], [T.HUSH, "silence"], [T.FAR + 3.0, "something purrs, far away and very low"], [T.SMALL_LOOK, "it purrs, right through you"]]:
		if t >= row[0] and _seen < row[0] and _seen >= 0.0:
			show.world.great.write_down(row[1])
	_seen = t
	var me := show.world.me
	if me != null and purr > 0.4:
		me.shake = maxf(me.shake, 0.18 * purr)


func _level(player: Node, share: float) -> void:
	if share < 0.004:
		player.volume_db = -80.0
		if player.playing:
			player.stop()
		return
	if not player.playing:
		player.play(fposmod(show.t, 8.0))
	player.volume_db = linear_to_db(share)


func _play(row: Array, late: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load(FOLDER + str(row[0]) + ".wav")
	p.bus = "Effects"
	p.volume_db = row[2]
	p.pitch_scale = row[3]
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play(minf(late * float(row[3]), p.stream.get_length() - 0.05))
	if row[4]:
		show.world.great.write_down(row[4])
