extends Node
## Plays the sounds in assets/sounds by name.

const NAMES := ["spin", "router", "print", "brush", "squeak", "song", "drip", "build", "chop", "clink", "crumble", "door", "eat", "pickup", "pour", "saw", "treefall", "bite", "cast", "chomp", "click", "coin", "creak", "gasp", "jingle", "plop", "reel", "roar", "snap", "splash", "step", "tick"]

var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _next := 0
var _waves := AudioStreamPlayer.new()
var _deep := AudioStreamPlayer.new()
var _heart := AudioStreamPlayer.new()
var _tunes := {"calm_day": AudioStreamPlayer.new(), "calm_night": AudioStreamPlayer.new(), "calm_deep": AudioStreamPlayer.new()}


func _ready() -> void:
	for n: String in NAMES:
		_streams[n] = load("res://assets/sounds/%s.wav" % n)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_flat.append(p)
	for pair: Array in [[_waves, "waves"], [_deep, "deep"], [_heart, "heart"], [_tunes.calm_day, "calm_day"], [_tunes.calm_night, "calm_night"], [_tunes.calm_deep, "calm_deep"]]:
		var s: AudioStreamWAV = load("res://assets/sounds/%s.wav" % pair[1])
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		pair[0].stream = s
		pair[0].volume_db = -60.0
		add_child(pair[0])
		pair[0].play()
	set_volume(Save.volume)


func set_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))


func play(sound: String, db := 0.0, pitch := 1.0) -> void:
	var p := _flat[_next]
	_next = (_next + 1) % _flat.size()
	p.stream = _streams[sound]
	p.volume_db = db - 4.0
	p.pitch_scale = pitch
	p.play()


func play_at(sound: String, at: Vector3, db := 0.0, pitch := 1.0, reach := 40.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _streams[sound]
	p.volume_db = db
	p.pitch_scale = pitch
	p.max_distance = reach
	p.unit_size = reach * 0.25
	p.position = at
	p.finished.connect(p.queue_free)
	get_tree().current_scene.add_child(p)
	p.play()


## Called every frame: how deep the listener is, and how scared they should be.
func ambience(depth: float, fear: float, delta: float) -> void:
	var k := 1.0 - exp(-4.0 * delta)
	_waves.volume_db = lerpf(_waves.volume_db, -60.0 if depth > 0.0 else -19.0, k)
	_deep.volume_db = lerpf(_deep.volume_db, lerpf(-20.0, -9.0, clampf(depth / 45.0, 0.0, 1.0)) if depth > 0.0 else -60.0, k)
	_heart.volume_db = lerpf(_heart.volume_db, lerpf(-40.0, -5.0, fear) if fear > 0.02 else -60.0, k)


## Quiet music for where you are. Fades slowly from one to the next.
func music(tune: String, delta: float) -> void:
	var level := -60.0 if Save.music <= 0.01 else linear_to_db(Save.music) - 13.0
	for t: String in _tunes:
		_tunes[t].volume_db = move_toward(_tunes[t].volume_db, level if t == tune else -60.0, delta * (9.0 if t != tune else 14.0))
