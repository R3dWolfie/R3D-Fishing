class_name Speech
extends Node
## One line at a time, at a head in the world or in the character preview.

var head: Node3D
var critter: Critter
var speaker: Player
var compact := false
var bubble: Label3D
var _paper: Sprite3D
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
	if head != null and Settings.now.bubbles:
		_make_bubble()
	set_process(true)
	# The next tick also lets a new spatial stream register with the mixer.
	if _audible():
		_open_audio()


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
	_paper = Sprite3D.new()
	_paper.texture = Talk.paper
	_paper.pixel_size = 0.013 if compact else 0.021
	_paper.render_priority = -1
	_paper.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_paper.position.y = 2.19 if compact else 2.50
	_paper.visible = false
	get_parent().add_child(_paper)
	bubble = Label3D.new()
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.position.y = 2.25 if compact else 2.59
	bubble.font_size = 38
	bubble.outline_size = 0
	bubble.pixel_size = 0.0035 if compact else 0.005
	bubble.width = 460
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.modulate = Color("213345")
	bubble.render_priority = 1
	bubble.visible = false
	get_parent().add_child(bubble)


func stop() -> void:
	set_process(false)
	if _out != null:
		_out.call("stop")
	_playback = null
	_line = null
	if bubble != null:
		bubble.hide()
		bubble.text = ""
		_paper.hide()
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
		if bubble != null and not beat.words.is_empty():
			bubble.text = beat.words
	if beat != null and _playback != null:
		_playback.play_stream(Talk.clip_for(_line.animal, beat.slot), 0.0, _db + beat.db, beat.pitch)
	if critter != null and _next > 0:
		var current := _line.beats[_next - 1]
		var phase := clampf((_time - current.at) / current.length, 0.0, 1.0)
		critter.talking = sin(phase * PI) * current.loud
	if bubble != null:
		bubble.visible = Settings.now.bubbles and not Controls.clean and not bubble.text.is_empty()
		_paper.visible = bubble.visible
	if _time >= _line.duration + (0.9 if head != null else 0.0):
		stop()
		return
	_time += delta
