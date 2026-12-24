class_name Speech
extends Node
## One line at a time, at a head in the world or in the character preview.

var head: Node3D
var critter: Critter
var speaker: Player
var compact := false
var wordless := false              # a laugh has a voice, but nothing to read
var bubble: SpeechBubble
var _page_of := {}                # words said so far: the whole page they grow into
var _line: Talk.Phrase
var _out: Node
var _playback: AudioStreamPlaybackPolyphonic
var _time := 0.0
var _next := 0
var _db := 0.0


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
	if head != null and Settings.now.bubbles and not wordless:
		_make_bubble()
		_pages(line)
	set_process(true)
	# The next tick also lets a new spatial stream register with the mixer.
	if _audible():
		_open_audio()


## A page fills word by word; each step is the start of the last one.
func _pages(line: Talk.Phrase) -> void:
	_page_of.clear()
	var steps: Array[String] = []
	for beat: Talk.Beat in line.beats:
		if beat.words.is_empty():
			continue
		if not steps.is_empty() and not beat.words.begins_with(steps[-1]):
			for step in steps:
				_page_of[step] = steps[-1]
			steps.clear()
		steps.append(beat.words)
	for step in steps:
		_page_of[step] = steps[-1]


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
	if _out != null:
		_out.call("stop")
	_playback = null
	_line = null
	if bubble != null:
		bubble.hide()
		bubble.text = ""
	if critter != null:
		critter.talking = 0.0


func _process(delta: float) -> void:
	if speaker != null and (not Talk.chat_on() or not Talk.nearby(speaker.world, speaker)):
		stop()
		return
	if _playback != null and not _audible():
		_out.call("stop")
		_playback = null
	var beat: Talk.Beat
	while _next < _line.beats.size() and _line.beats[_next].at <= _time + 0.0001:
		beat = _line.beats[_next]
		_next += 1
		if bubble != null and not wordless and not beat.words.is_empty():
			bubble.whole = _page_of.get(beat.words, beat.words)
			bubble.text = beat.words
	if beat != null and _playback != null:
		_playback.play_stream(Talk.clip_for(_line.animal, beat.slot), 0.0, _db + beat.db, beat.pitch)
	if critter != null and _next > 0:
		var current := _line.beats[_next - 1]
		var phase := clampf((_time - current.at) / current.length, 0.0, 1.0)
		critter.talking = sin(phase * PI) * current.loud
	if bubble != null:
		bubble.visible = Settings.now.bubbles and not Controls.clean and not bubble.text.is_empty()
	if _time >= _line.duration + (0.9 if head != null else 0.0):
		stop()
		return
	_time += delta
