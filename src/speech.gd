class_name Speech
extends Node
## One line at a time, at a head in the world or in the character preview.
## The words come with the voice and stay: whoever looks up late can still read all of it.

const SUNG := -6.0                 # sung words carry further than babbled ones
const LINGER := 1.5                # seconds a bubble stays when the voice is over
const READING := 0.05              # and this much more for every letter

var head: Node3D
var critter: Critter
var speaker: Player
var compact := false
var wordless := false              # a laugh has a voice, but nothing to read
var bubble: SpeechBubble
var _line: Talk.Phrase
var _out: Node
var _playback: AudioStreamPlaybackPolyphonic
var _time := 0.0
var _next := 0
var _db := 0.0
var _page := 0                     # the page that's up, since when, and how far the voice has got
var _page_at := 0.0
var _said: Talk.Beat
var _sung := false


func _ready() -> void:
	set_process(false)


func say(text: String, look: Dictionary, db: float) -> void:
	stop()
	if speaker != null and (not Talk.chat_on() or not Talk.nearby(speaker.world, speaker)):
		return
	var line := Talk.phrase(text, look)
	if line.beats.is_empty():
		return
	_line = line
	_db = db
	_time = 0.0
	_next = 0
	_page = 0
	_page_at = 0.0
	_said = null
	_sung = false
	if head != null and Settings.now.bubbles and not wordless:
		_make_bubble()
	set_process(true)
	# The next tick also lets a new spatial stream register with the mixer.
	if _audible():
		_open_audio()
		if line.song != null:
			Talk.make(line.song)


## Is the voice still going? The words stay longer than that.
func voicing() -> bool:
	return _line != null and _time < _line.duration


func _audible() -> bool:
	return Talk.enabled() and (speaker == null or speaker.local or Settings.person(Net.name_of(speaker.id)) > 0.0)


func _open_audio() -> void:
	if _out == null:
		if head == null:
			_out = AudioStreamPlayer.new()
			add_child(_out)
		else:
			var spatial := AudioStreamPlayer3D.new()
			spatial.unit_size = 6.0
			spatial.max_db = 0.0
			if speaker != null and speaker.local:
				spatial.position.y = Player.EYE
			head.add_child(spatial)
			_out = spatial
		_out.set("bus", Talk.BUS)
		_out.set("stream", Talk.polyphonic())
	if _out is AudioStreamPlayer3D:
		(_out as AudioStreamPlayer3D).max_distance = Talk.reach()
	_out.call("play")
	_playback = _out.call("get_stream_playback") as AudioStreamPlaybackPolyphonic


func _make_bubble() -> void:
	if bubble != null:
		return
	bubble = SpeechBubble.make(get_parent(), 2.25 if compact else 2.62)


func stop() -> void:
	set_process(false)
	_quiet()
	_line = null
	if bubble != null:
		bubble.hide()
		bubble.text = ""


func _quiet() -> void:
	if _out != null:
		_out.call("stop")
	_playback = null
	if critter != null:
		critter.talking = 0.0


func _process(delta: float) -> void:
	if speaker != null and (not Talk.chat_on() or not Talk.nearby(speaker.world, speaker)):
		stop()
		return
	if _playback != null and not _audible():
		_out.call("stop")
		_playback = null
	if _line.song != null and _playback != null and not _sung:
		if not _line.song.ready():
			return
		_sung = true
		_playback.play_stream(_line.song.clip, _time, _db + SUNG)
	var beat: Talk.Beat
	while _next < _line.beats.size() and _line.beats[_next].at <= _time + 0.0001:
		beat = _line.beats[_next]
		_next += 1
		if not beat.words.is_empty():
			_said = beat
	if beat != null and _playback != null and beat.slot >= 0:
		_playback.play_stream(Talk.clip_for(_line.animal, beat.slot), 0.0, _db + beat.db, beat.pitch)
	if voicing():
		if critter != null and _next > 0:
			var current := _line.beats[_next - 1]
			var phase := clampf((_time - current.at) / current.length, 0.0, 1.0)
			critter.talking = sin(phase * PI) * current.loud
	elif _playback != null or critter != null and critter.talking > 0.0:
		_quiet()
	if bubble == null or wordless:
		if not voicing():
			stop()
			return
	elif not _read():
		stop()
		return
	_time += delta


## The bubble at this moment. False when there's been time to read all of it.
func _read() -> bool:
	var last := _line.pages.size() - 1
	var heard := last if not voicing() else (_said.page if _said != null else 0)
	if _page < heard and _time >= _page_at + 0.5 + READING * _line.pages[_page].length():      # not before this one can have been read
		_page += 1
		_page_at = _time
	var whole := _line.pages[_page]
	var so_far := _said.words if voicing() and _said != null and _said.page == _page else whole
	bubble.whole = whole
	bubble.text = so_far
	bubble.visible = Settings.now.bubbles and not Controls.clean and not so_far.is_empty()
	return _page < last or _time < maxf(_line.duration, _page_at) + LINGER + READING * whole.length()
